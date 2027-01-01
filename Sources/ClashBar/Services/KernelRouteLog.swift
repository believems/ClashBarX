import Foundation

// MARK: - 匹配行

/// mihomo 内核日志的连接匹配行（件O O1 的主证据通道）。
/// 实测格式（V2-10，/tmp/cbx-v2-10/evidence/ws_log_info.jsonl）：
/// `[TCP] 127.0.0.1:56616 --> echo-direct.test:18010 match Domain(echo-direct.test) using DIRECT`，
/// 经代理组时 `using` 为 `组名` 或 `组名[节点名]`。
struct KernelRouteMatchLine: Equatable, Sendable {
    let sourceAddress: String
    let sourcePort: Int
    let targetHost: String
    let targetPort: Int
    let ruleType: String?
    let rulePayload: String?
    /// `using` 后的完整出口串（DIRECT／REJECT／REJECT-DROP／组名／组名[节点名]）。
    let exit: String

    /// 解析一行日志载荷；非 `[TCP]` 匹配行一律返回 nil（不猜测）。
    static func parse(_ payload: String) -> KernelRouteMatchLine? {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #/^\[TCP\]\s+(?<s>\S+)\s+-->\s+(?<t>\S+)(?:\s+match\s+(?<r>.*?)\s+)?using\s+(?<u>\S.*)$/#
        guard let match = trimmed.firstMatch(of: pattern),
              let source = Self.splitHostPort(String(match.output.s)),
              let target = Self.splitHostPort(String(match.output.t))
        else { return nil }

        let ruleText = match.output.r.map { String($0).trimmingCharacters(in: .whitespaces) }
        let (ruleType, rulePayload) = Self.splitRule(ruleText)

        return KernelRouteMatchLine(
            sourceAddress: source.host,
            sourcePort: source.port,
            targetHost: target.host,
            targetPort: target.port,
            ruleType: ruleType,
            rulePayload: rulePayload,
            exit: String(match.output.u).trimmingCharacters(in: .whitespaces))
    }

    /// `host:port`／`[v6]:port` 形态拆分；无端口或端口非数字返回 nil。
    private static func splitHostPort(_ text: String) -> (host: String, port: Int)? {
        if text.hasPrefix("[") {
            guard let close = text.firstIndex(of: "]") else { return nil }
            let host = String(text[text.index(after: text.startIndex)..<close])
            let rest = text[text.index(after: close)...]
            guard rest.hasPrefix(":"),
                  let port = Int(rest.dropFirst()),
                  (1...65535).contains(port)
            else { return nil }
            return (host, port)
        }
        guard let colon = text.lastIndex(of: ":"), colon != text.startIndex else { return nil }
        let host = String(text[..<colon])
        guard let port = Int(text[text.index(after: colon)...]),
              (1...65535).contains(port),
              !host.isEmpty
        else { return nil }
        return (host, port)
    }

    /// `规则类型(载荷)`／`规则类型`／无规则文本拆分。
    private static func splitRule(_ ruleText: String?) -> (type: String?, payload: String?) {
        guard let ruleText, !ruleText.isEmpty else { return (nil, nil) }
        guard let open = ruleText.firstIndex(of: "("), ruleText.hasSuffix(")") else {
            return (ruleText, nil)
        }
        let type = String(ruleText[..<open]).trimmingCharacters(in: .whitespaces)
        let payload = String(ruleText[ruleText.index(after: open)..<ruleText.index(before: ruleText.endIndex)])
        return (type.isEmpty ? nil : type, payload.isEmpty ? nil : payload)
    }
}

/// 收到时间戳与匹配行（时间窗关联用；内核日志载荷本身不带时间）。
struct TimestampedKernelRouteLine: Equatable, Sendable {
    let receivedAt: Date
    let line: KernelRouteMatchLine
}

// MARK: - 出口归类

/// 检测请求的实际路径归类（O1：直连／已拒绝／经代理／未知）。
enum ExitRouteKind: Equatable, Hashable, Sendable {
    case direct
    case rejected
    case proxied(group: String, node: String?)
    case unknown

    /// `using` 出口串归类：DIRECT／REJECT／REJECT-DROP／`组名[节点名]`／`组名`；形态不识别归未知。
    static func classify(using exit: String) -> ExitRouteKind {
        let trimmed = exit.trimmingCharacters(in: .whitespaces)
        switch trimmed {
        case "DIRECT":
            return .direct
        case "REJECT", "REJECT-DROP":
            return .rejected
        case "":
            return .unknown
        default:
            guard let open = trimmed.firstIndex(of: "["), trimmed.hasSuffix("]"),
                  open < trimmed.index(before: trimmed.endIndex)
            else {
                return .proxied(group: trimmed, node: nil)
            }
            let group = String(trimmed[..<open]).trimmingCharacters(in: .whitespaces)
            let node = String(trimmed[trimmed.index(after: open)..<trimmed.index(before: trimmed.endIndex)])
            guard !group.isEmpty else { return .unknown }
            return .proxied(group: group, node: node.isEmpty ? nil : node)
        }
    }
}

// MARK: - 请求记录与关联

/// 一次检测请求的关联记录：自持连接带源端口（精确关联），URLSession 请求按主机＋时间窗关联。
/// `startedAt` 为 nil 表示本次未发起（此前判「已拒绝」而跳过）。
struct ExitCheckRequestRecord: Equatable, Sendable {
    let siteKey: String
    let host: String
    let startedAt: Date?
    let endedAt: Date?
    let sourcePort: Int?
}

/// 请求与匹配行的关联（纯函数）：源端口优先，无端口按目标主机＋时间窗；无匹配行判未知。
enum ExitRouteCorrelator {
    /// 时间窗容差：行可能略早于记录的请求开始（线程时钟抖动）或略晚于结束（投递延迟）。
    static let leadingTolerance: TimeInterval = 0.05
    static let trailingTolerance: TimeInterval = 0.5

    static func resolve(
        records: [ExitCheckRequestRecord],
        lines: [TimestampedKernelRouteLine]) -> [String: ExitRouteKind]
    {
        var resolved: [String: ExitRouteKind] = [:]
        for record in records {
            resolved[record.siteKey] = self.resolve(record: record, lines: lines)
        }
        return resolved
    }

    static func resolve(record: ExitCheckRequestRecord, lines: [TimestampedKernelRouteLine]) -> ExitRouteKind {
        guard let startedAt = record.startedAt, let endedAt = record.endedAt else {
            return .rejected
        }

        if let sourcePort = record.sourcePort {
            let matched = lines.first { line in
                line.line.sourcePort == sourcePort
                    && Self.sameHost(line.line.targetHost, record.host)
            }
            return matched.map { ExitRouteKind.classify(using: $0.line.exit) } ?? .unknown
        }

        let windowed = lines.filter { line in
            Self.sameHost(line.line.targetHost, record.host)
                && line.receivedAt.timeIntervalSince(startedAt) >= -Self.leadingTolerance
                && line.receivedAt.timeIntervalSince(endedAt) <= Self.trailingTolerance
        }
        guard !windowed.isEmpty else { return .unknown }
        let kinds = Set(windowed.map { ExitRouteKind.classify(using: $0.line.exit) })
        return kinds.count == 1 ? kinds.first! : .unknown
    }

    private static func sameHost(_ lhs: String, _ rhs: String) -> Bool {
        lhs.caseInsensitiveCompare(rhs) == .orderedSame
    }
}

// MARK: - 连接记录交叉印证

/// `/connections` chains（叶节点在前、组在后）与日志路径的一致性判定（辅助证据；不一致以日志为准）。
/// 单元素 chains（直连节点、REJECT、DIRECT）按字面对应；空 chains 不算分歧
/// （短命请求在连接表基本不可见，缺证据≠矛盾）。
enum ExitRouteAgreement {
    static func disagrees(chains: [String], kind: ExitRouteKind) -> Bool {
        guard !chains.isEmpty else { return false }
        switch kind {
        case .direct:
            return chains != ["DIRECT"]
        case .rejected:
            return chains != ["REJECT"]
        case let .proxied(group, node):
            if chains.count == 1 {
                guard node == nil, chains[0] == group else { return true }
                return false
            }
            if let node {
                return chains.first != node || chains.last != group
            }
            return chains.last != group
        case .unknown:
            return false
        }
    }
}

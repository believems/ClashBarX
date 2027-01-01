import CryptoKit
import Darwin
import Foundation
import Yams

// v1.5 件B2「内核能力适配」（CORE_UPGRADE_SPEC r6）：目标内核不认识的配置项在运行时
// 自动降级。本文件承载纯逻辑层——能力状态存储、smart 归因判据与 smart→url-test 的
// 两条写路径；合成链接入与启动链自愈在 AppViewModel+RuleOverride / +Lifecycle。

/// v1.5 件B2：`smart` 归因判据（与件B 第 4 步试跑共用）。只有明确的类型错误
/// `unsupported type: smart` 才归因——`smart-*` 等前缀类型名（smart-assist／smarturl）
/// 不是 smart 类型本身，不得误命中（件B2 事务要求）。不按固定组号，内核报错形如
/// `proxy group[3]: unsupported type: smart`。
enum CoreCapabilityAttribution {
    static let smartUnsupportedMarker = "unsupported type: smart"

    static func isSmartUnsupportedFailure(_ output: String) -> Bool {
        var searchRange = output.startIndex..<output.endIndex
        while let found = output.range(of: Self.smartUnsupportedMarker, range: searchRange) {
            let after = found.upperBound
            // marker 之后紧跟标识字符（字母／数字／连字符）＝前缀类型名，不是 smart 本身。
            if after < output.endIndex {
                let next = output[after]
                if next.isLetter || next.isNumber || next == "-" {
                    searchRange = after..<output.endIndex
                    continue
                }
            }
            return true
        }
        return false
    }
}

/// 单条内核能力记录：值＝该内核是否认识 `smart` 策略组；version 与 recordedAt
/// 仅供日志与诊断展示（合成链取不到「即将启动内核」的版本串，故可为 nil）。
struct CoreCapabilityRecord: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let supportsSmartGroups: Bool
    var version: String?
    let recordedAt: Date

    init(supportsSmartGroups: Bool, version: String?, recordedAt: Date = Date()) {
        self.schemaVersion = Self.currentSchemaVersion
        self.supportsSmartGroups = supportsSmartGroups
        self.version = version
        self.recordedAt = recordedAt
    }
}

/// 内核能力状态存储：`~/.config/clashbarx/state/core-capabilities.json`。
/// 键＝托管内核二进制文件内容的 SHA256——第三方内核常沿用上游版本号自报，同一版本串
/// 可能一官方一第三方，按版本串作键会互相串用记录；内容哈希天然区分不同构建。
/// 哈希按「inode＋大小＋修改时间（纳秒精度）」进程内缓存：件B 原子交换换的是 inode，
/// 交换后必然未命中而重算；回滚换回旧 inode 后命中旧哈希，正好对应旧二进制的记录。
@MainActor
final class CoreCapabilityStore {
    private struct StateFile: Codable {
        let schemaVersion: Int
        var records: [String: CoreCapabilityRecord]
    }

    /// 文件身份指纹：inode＋大小＋修改时间（纳秒）。
    private struct BinaryFingerprint: Hashable, Sendable {
        let inode: UInt64
        let size: Int64
        let modificationSeconds: Int64
        let modificationNanoseconds: Int32
    }

    let stateFileURL: URL
    private let fileManager: FileManager
    private var cachedHashes: [BinaryFingerprint: String] = [:]
    private var sha256Computations = 0
    private var didEmitDiagnostic = false

    /// 状态文件损坏、写入失败等一次性日志出口（AppViewModel 装配时接到 appendLog）。
    var onDiagnostic: (@MainActor (String) -> Void)?

    init(workingDirectoryManager: WorkingDirectoryManager, fileManager: FileManager = .default) {
        self.stateFileURL = workingDirectoryManager.stateDirectoryURL
            .appendingPathComponent("core-capabilities.json", isDirectory: false)
        self.fileManager = fileManager
    }

    /// 测试观测：实际执行 SHA256 计算的次数（未命中缓存时递增）。
    var sha256ComputationCount: Int { self.sha256Computations }

    /// 该二进制的能力记录；二进制不存在或无记录（含状态文件缺失/损坏）返回 nil。
    func record(forBinaryAt url: URL) -> CoreCapabilityRecord? {
        guard let fingerprint = Self.fingerprint(of: url),
              let key = self.cachedSHA256(for: fingerprint, at: url)
        else { return nil }
        return self.loadRecords()[key]
    }

    /// 记录结果（件B 事务要求显式处理）：区分「新写入／已存在且结论一致（沿用成功）／
    /// 已存在但结论相反（同一内容出现两个结论，未能保证重启一致）／读写失败」。
    enum RecordResult: Equatable, Sendable {
        case written
        case reused
        case inconsistent
        case ioFailure
        case unavailable

        /// 新写入或已有一致记录沿用＝生效；其余（结论相反／读写失败／不可用）＝未生效。
        var isEffective: Bool {
            self == .written || self == .reused
        }
    }

    /// 记录「不支持 smart」；新写入或已有一致记录沿用均视为生效返回 true，
    /// 结论相反或读写失败返回 false（事务据此中止）。
    @discardableResult
    func recordSmartGroupsUnsupported(binaryURL: URL, version: String?) -> Bool {
        self.recordSmartGroupsSupportState(supportsSmartGroups: false, binaryURL: binaryURL, version: version)
            .isEffective
    }

    /// 记录「支持 smart」（件B 通道切换试跑通过且配置含 smart 组时写入）。
    @discardableResult
    func recordSmartGroupsSupported(binaryURL: URL, version: String?) -> Bool {
        self.recordSmartGroupsSupportState(supportsSmartGroups: true, binaryURL: binaryURL, version: version)
            .isEffective
    }

    /// 详细结果入口（件B 事务用：区分「沿用」「不一致」「I/O 失败」并分别处置）。
    func recordSmartGroupsSupportState(
        supportsSmartGroups: Bool, binaryURL: URL, version: String?) -> RecordResult
    {
        guard let fingerprint = Self.fingerprint(of: binaryURL),
              let key = self.cachedSHA256(for: fingerprint, at: binaryURL)
        else { return .unavailable }
        var records = self.loadRecords()
        if let existing = records[key] {
            // 同一二进制内容出现相反结论：键不可信或状态被外部改写，未能保证重启一致。
            return existing.supportsSmartGroups == supportsSmartGroups ? .reused : .inconsistent
        }
        records[key] = CoreCapabilityRecord(
            supportsSmartGroups: supportsSmartGroups,
            version: version,
            recordedAt: Date())
        do {
            try self.save(records)
            return .written
        } catch {
            self.diagnoseOnce("\(error)")
            return .ioFailure
        }
    }

    // MARK: - Records I/O

    /// 状态文件缺失按无记录（正常态，不记日志）；无法解析按无记录并记一次日志，不阻断。
    private func loadRecords() -> [String: CoreCapabilityRecord] {
        guard let data = try? Data(contentsOf: self.stateFileURL) else { return [:] }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let state = try decoder.decode(StateFile.self, from: data)
            guard state.schemaVersion == CoreCapabilityRecord.currentSchemaVersion else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return state.records.filter { $0.value.schemaVersion == CoreCapabilityRecord.currentSchemaVersion }
        } catch {
            self.diagnoseOnce("\(error)")
            return [:]
        }
    }

    private func save(_ records: [String: CoreCapabilityRecord]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(
            StateFile(schemaVersion: CoreCapabilityRecord.currentSchemaVersion, records: records))
        try self.fileManager.createDirectory(
            at: self.stateFileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true)
        try data.write(to: self.stateFileURL, options: .atomic)
    }

    private func diagnoseOnce(_ reason: String) {
        guard !self.didEmitDiagnostic else { return }
        self.didEmitDiagnostic = true
        self.onDiagnostic?(reason)
    }

    // MARK: - SHA256 with in-process cache

    private func cachedSHA256(for fingerprint: BinaryFingerprint, at url: URL) -> String? {
        if let cached = self.cachedHashes[fingerprint] { return cached }
        guard let data = try? Data(contentsOf: url) else { return nil }
        self.sha256Computations += 1
        let digest = SHA256.hash(data: data)
            .map { String(format: "%02x", $0) }
            .joined()
        self.cachedHashes[fingerprint] = digest
        return digest
    }

    private static func fingerprint(of url: URL) -> BinaryFingerprint? {
        var st = stat()
        guard stat(url.path, &st) == 0 else { return nil }
        return BinaryFingerprint(
            inode: UInt64(st.st_ino),
            size: Int64(st.st_size),
            modificationSeconds: Int64(st.st_mtimespec.tv_sec),
            modificationNanoseconds: Int32(st.st_mtimespec.tv_nsec))
    }
}

// MARK: - Smart group adaptation

/// 降级结果：产物文本、被降级的组名与被丢弃的未识别字段名（供告警日志）。
struct SmartGroupAdaptation: Equatable, Sendable {
    let yaml: String
    let degradedGroupNames: [String]
    let droppedFieldNames: [String]
}

enum SmartGroupAdaptationOutcome: Equatable, Sendable {
    /// 配置不含 smart 组，无需降级。
    case notNeeded
    case adapted(SmartGroupAdaptation)
    /// 无法安全改写（整段 flow 序列等形态）：保真优先，保持原样交由合成产物校验把关。
    case unable(reason: String)
}

/// smart→url-test 降级器。合成产物有两种形态，两条写路径都要覆盖（沿用进程覆写的
/// 双路径做法）：无锚点时走 Yams 树改写重排产物；含 anchor/merge key 的（lsr 产物
/// 常态）走字符串级改写，只动 smart 组条目，其余段落（含锚点定义与引用）原样保留。
/// 降级保留 name／proxies／use／url／interval／lazy／disable-udp／filter／hidden／icon，
/// 以及改变成员或空池语义的通用字段（exclude-filter／include-all*／empty-fallback，
/// 「不得扩大路由」：url-test 同样支持这些字段，保留即保真）；`<<` 合并键保真保留
/// （显式 type: url-test 覆盖其合并值）；其余未识别字段丢弃。降级前后按成员语义键
/// 核对（verify），不能保真即判 unable 拒绝变更。
enum SmartGroupAdapter {
    static let retainedFieldKeys: Set<String> = [
        "name", "proxies", "use", "url", "interval", "lazy", "disable-udp", "filter", "hidden", "icon",
        "exclude-filter", "include-all", "include-all-proxies", "include-all-providers", "empty-fallback",
    ]
    /// 成员与空池语义键：降级前后逐组核对，防止改写扩大或收窄候选池。
    static let membershipSemanticsKeys: [String] = [
        "proxies", "use", "filter", "exclude-filter",
        "include-all", "include-all-proxies", "include-all-providers", "empty-fallback",
    ]
    private static let smartTypeName = "smart"
    static let fallbackTypeName = "url-test"
    private static let mergeKeyName = "<<"

    enum AdaptationError: Error, CustomStringConvertible {
        case unparseable(String)
        case unsupportedForm(String)

        var description: String {
            switch self {
            case let .unparseable(reason):
                "cannot parse config: \(reason)"
            case let .unsupportedForm(reason):
                "cannot rewrite config safely: \(reason)"
            }
        }
    }

    static func adapt(_ yaml: String) -> SmartGroupAdaptationOutcome {
        guard let groups = semanticGroups(in: yaml) else { return .notNeeded }
        let smartIndices = groups.indices.filter {
            (groups[$0]["type"] as? String)?.lowercased() == Self.smartTypeName
        }
        guard !smartIndices.isEmpty else { return .notNeeded }

        let parser: Yams.Parser
        let root: Node
        do {
            parser = try Yams.Parser(yaml: yaml)
            root = try parser.singleRoot() ?? Node([(Node, Node)]())
        } catch {
            return .unable(reason: AdaptationError.unparseable("\(error)").description)
        }
        // Yams 节点对解析器的锚点表持弱引用，使用期间须保其存活（同 ProcessSource）。
        defer { withExtendedLifetime(parser) {} }

        guard root.mapping != nil, let items = root["proxy-groups"]?.array(),
              items.count == groups.count
        else {
            return .unable(reason: AdaptationError.unsupportedForm("proxy-groups is not a plain sequence").description)
        }

        do {
            if Self.isSafeForTreeRewrite(root) {
                return try Self.adaptTree(root: root, items: items, smartIndices: smartIndices, originalGroups: groups)
            }
            guard Self.hasNoDuplicateKeys(root) else {
                throw AdaptationError.unsupportedForm("duplicate mapping keys")
            }
            return try Self.adaptLines(
                yaml: yaml, items: items, smartIndices: smartIndices, originalGroups: groups)
        } catch {
            return .unable(reason: "\(error)")
        }
    }

    // MARK: - Detection & verification

    /// 语义层策略组（Yams.load 解析 merge key 后的形态）；无 proxy-groups 或不可解析返回 nil。
    private static func semanticGroups(in yaml: String) -> [[String: Any]]? {
        guard let loaded = try? Yams.load(yaml: yaml) as? [String: Any] else { return nil }
        return loaded["proxy-groups"] as? [[String: Any]]
    }

    /// 降级产物核验：可解析、组数不变、不再含 smart 组、被降级组的成员与空池语义
    /// 与原配置逐组一致（「不得扩大路由」）。
    private static func verify(
        _ yaml: String,
        expectedGroupCount: Int,
        originalGroups: [[String: Any]],
        smartIndices: [Int]) -> Bool
    {
        guard let groups = semanticGroups(in: yaml), groups.count == expectedGroupCount,
              groups.allSatisfy({ ($0["type"] as? String)?.lowercased() != Self.smartTypeName })
        else {
            return false
        }
        for index in smartIndices where index < groups.count && index < originalGroups.count {
            guard Self.membershipSignature(ofGroup: groups[index])
                == Self.membershipSignature(ofGroup: originalGroups[index]) else { return false }
        }
        return true
    }

    /// 成员语义签名：按固定键序拼接单键值描述（数组按元素顺序）。
    private static func membershipSignature(ofGroup group: [String: Any]) -> String {
        self.membershipSemanticsKeys.sorted().compactMap { key in
            group[key].map { "\(key)=\(Self.describeValue($0))" }
        }.joined(separator: ";")
    }

    private static func describeValue(_ value: Any) -> String {
        if let array = value as? [Any] {
            return "[" + array.map(self.describeValue).joined(separator: ", ") + "]"
        }
        return String(describing: value)
    }

    private static func groupName(of item: Node, index: Int) -> String {
        item["name"]?.string ?? "#\(index)"
    }

    // MARK: - Path 1: Yams tree rewrite (no anchors / merge keys)

    private static func adaptTree(
        root: Node,
        items: [Node],
        smartIndices: [Int],
        originalGroups: [[String: Any]]) throws -> SmartGroupAdaptationOutcome
    {
        var nextItems = items
        var degradedNames: [String] = []
        var droppedFields: [String] = []
        for index in smartIndices {
            guard let pairs = items[index].mapping else {
                throw AdaptationError.unsupportedForm("group is not a mapping")
            }
            var nextPairs: [(Node, Node)] = []
            for (key, value) in pairs {
                let keyName = key.string ?? ""
                if keyName == "type" {
                    nextPairs.append((key, Node(Self.fallbackTypeName)))
                } else if Self.retainedFieldKeys.contains(keyName) {
                    nextPairs.append((key, value))
                } else {
                    droppedFields.append(keyName)
                }
            }
            degradedNames.append(Self.groupName(of: items[index], index: index))
            nextItems[index] = Node(nextPairs)
        }
        var nextRoot = root
        nextRoot["proxy-groups"] = Node(nextItems)
        let output = try Yams.serialize(node: nextRoot, width: -1, allowUnicode: true)
        guard Self.verify(
            output, expectedGroupCount: items.count, originalGroups: originalGroups, smartIndices: smartIndices)
        else {
            throw AdaptationError.unsupportedForm("tree rewrite failed verification")
        }
        return .adapted(SmartGroupAdaptation(
            yaml: output,
            degradedGroupNames: degradedNames,
            droppedFieldNames: droppedFields))
    }

    // MARK: - Path 2: string-level rewrite (anchors / merge keys preserved)

    private static func adaptLines(
        yaml: String,
        items: [Node],
        smartIndices: [Int],
        originalGroups: [[String: Any]]) throws -> SmartGroupAdaptationOutcome
    {
        let lines = yaml.components(separatedBy: "\n")

        // 各条目起始行（mark 为 1-based 行号，转 0-based 下标）。
        var starts: [Int] = []
        for item in items {
            guard let mark = item.mark, mark.line >= 1, mark.line - 1 < lines.count else {
                throw AdaptationError.unsupportedForm("group entry has no source mark")
            }
            starts.append(mark.line - 1)
        }

        // `-\n  key:` 形态（短横线单独成行）时 mark 指向首个键行：向上吸收属于本条目的
        // 孤儿短横线行。深缩进的 `-` 是上一条目的嵌套空列表项，不吸收。
        for (index, start) in starts.enumerated() {
            var line = start
            while line >= 1, let dashIndent = Self.dashOnlyLineIndent(lines[line - 1]),
                  dashIndent < Self.indentWidth(lines[line])
            {
                line -= 1
            }
            starts[index] = line
        }

        // 同一行容纳多个条目＝整段 flow 序列，字符串级无法安全改写。
        guard zip(starts, starts.dropFirst()).allSatisfy({ $0 < $1 }) else {
            throw AdaptationError.unsupportedForm("multiple group entries share one line")
        }

        let ends = starts.indices.map { index in
            index + 1 < starts.count ? starts[index + 1] - 1 : Self.sectionEnd(from: starts[index], in: lines)
        }

        var degradedNames: [String] = []
        var rewritten = lines
        // 倒序替换，保证前面的行号不被位移。
        for index in smartIndices.reversed() {
            let entryLines = Array(lines[starts[index]...ends[index]])
            let entry: [String] = if Self.isFlowEntry(entryLines) {
                try Self.rewriteFlowEntry(entryLines)
            } else {
                try Self.rewriteBlockEntry(entryLines)
            }
            rewritten.replaceSubrange(starts[index]...ends[index], with: entry)
            degradedNames.append(Self.groupName(of: items[index], index: index))
        }

        let output = rewritten.joined(separator: "\n")
        guard Self.verify(
            output, expectedGroupCount: items.count, originalGroups: originalGroups, smartIndices: smartIndices)
        else {
            throw AdaptationError.unsupportedForm("string rewrite failed verification")
        }
        return .adapted(SmartGroupAdaptation(
            yaml: output,
            degradedGroupNames: degradedNames.reversed(),
            droppedFieldNames: Self.collectDroppedFields(from: items, smartIndices: smartIndices)))
    }

    private static func sectionEnd(from start: Int, in lines: [String]) -> Int {
        var index = start + 1
        while index < lines.count {
            let line = lines[index]
            if Self.indentWidth(line) == 0, !Self.isBlankOrComment(line) {
                if line.hasPrefix("---") || line.hasPrefix("...") { break }
                if !line.hasPrefix("-") { break }
            }
            index += 1
        }
        return index - 1
    }

    /// 字符串路径的丢弃字段＝组条目里物理存在且不在保留名单的键（合并键 `<<` 带入的
    /// 未知字段无法逐字段丢弃、仍随锚点保留，故不计入——见回报取舍）。
    private static func collectDroppedFields(from items: [Node], smartIndices: [Int]) -> [String] {
        var dropped: [String] = []
        for index in smartIndices {
            for key in items[index].mapping?.compactMap(\.key.string) ?? []
                where key != "type" && key != Self.mergeKeyName && !Self.retainedFieldKeys.contains(key)
            {
                dropped.append(key)
            }
        }
        return dropped
    }

    // MARK: - Block entry rewrite

    private static func rewriteBlockEntry(_ entryLines: [String]) throws -> [String] {
        guard let first = entryLines.first else {
            throw AdaptationError.unsupportedForm("empty group entry")
        }
        let dashOnly = Self.dashOnlyLineIndent(first) != nil
        let dashRest = dashOnly ? nil : Self.dashLineRest(first)
        guard dashOnly || dashRest != nil else {
            throw AdaptationError.unsupportedForm("group entry does not start with a dash")
        }

        // 键行＝与首键同缩进的非空行（首键在短横线上或其下一行）。
        let pairIndent: Int
        if let dashRest {
            pairIndent = dashRest.column
        } else {
            guard let firstPairLine = entryLines.dropFirst().first(where: { !Self.isBlankOrComment($0) }),
                  Self.indentWidth(firstPairLine) > Self.indentWidth(first)
            else { throw AdaptationError.unsupportedForm("dash-only entry has no indented keys") }
            pairIndent = Self.indentWidth(firstPairLine)
        }

        var pairLineOffsets: [Int] = []
        for (offset, line) in entryLines.enumerated() where offset > 0 {
            guard !Self.isBlankOrComment(line), Self.indentWidth(line) == pairIndent else { continue }
            pairLineOffsets.append(offset)
        }
        let keyLineOffsets = dashRest != nil ? [0] + pairLineOffsets : pairLineOffsets
        guard !keyLineOffsets.isEmpty else {
            throw AdaptationError.unsupportedForm("group entry has no field keys")
        }

        var blocks: [(key: String, lines: [String])] = []
        for (position, lineOffset) in keyLineOffsets.enumerated() {
            let blockEnd = position + 1 < keyLineOffsets.count
                ? keyLineOffsets[position + 1] - 1
                : entryLines.count - 1
            guard let key = Self.pairKey(of: entryLines[lineOffset]) else {
                throw AdaptationError.unsupportedForm("cannot parse group field key")
            }
            blocks.append((key: key, lines: Array(entryLines[lineOffset...blockEnd])))
        }

        var kept: [[String]] = []
        var hasType = false
        for block in blocks {
            if block.key == "type" {
                kept.append([Self.retypedLine(block.lines[0])])
                hasType = true
            } else if Self.retainedFieldKeys.contains(block.key) || block.key == Self.mergeKeyName {
                kept.append(block.lines)
            }
        }
        if !hasType {
            // smart 来自合并键：显式 type 覆盖合并值。
            kept.insert([String(repeating: " ", count: pairIndent) + "type: \(Self.fallbackTypeName)"], at: 0)
        }
        guard var firstBlock = kept.first, !firstBlock.isEmpty else {
            throw AdaptationError.unsupportedForm("smart group has no rewritable fields")
        }

        let dashIndent = String(first.prefix(Self.indentWidth(first)))
        firstBlock[0] = dashIndent + "- " + firstBlock[0].dropFirst(pairIndent)
        kept[0] = firstBlock
        return kept.flatMap(\.self)
    }

    /// 短横行解析：`INDENT- rest` → (rest, rest 首列)；`INDENT-` 单独成行返回 nil。
    private static func dashLineRest(_ line: String) -> (rest: String, column: Int)? {
        let indent = Self.indentWidth(line)
        let afterDash = line.dropFirst(indent)
        guard afterDash.hasPrefix("-") else { return nil }
        let rest = afterDash.dropFirst()
        let leading = rest.prefix { $0 == " " || $0 == "\t" }
        let content = rest.dropFirst(leading.count)
        guard !content.isEmpty else { return nil }
        return (String(content), indent + 1 + leading.count)
    }

    /// 短横线单独成行（内容在下一行）时的行首缩进；非该形态返回 nil。
    private static func dashOnlyLineIndent(_ line: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed == "-" else { return nil }
        return Self.indentWidth(line)
    }

    private static func pairKey(of line: String) -> String? {
        var text = line.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("- ") { text = String(text.dropFirst(2)) }
        guard text != "-", let colon = text.firstIndex(of: ":") else { return nil }
        let key = text[..<colon].trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return nil }
        return Self.unquoted(key)
    }

    private static func retypedLine(_ line: String) -> String {
        guard let colon = line.firstIndex(of: ":") else { return line }
        return "\(line[..<colon]): \(Self.fallbackTypeName)"
    }

    // MARK: - Flow entry rewrite

    private static func isFlowEntry(_ entryLines: [String]) -> Bool {
        guard let first = entryLines.first else { return false }
        return Self.dashLineRest(first)?.rest.hasPrefix("{") ?? false
    }

    private static func rewriteFlowEntry(_ entryLines: [String]) throws -> [String] {
        let joined = entryLines.joined(separator: " ")
        guard let open = joined.firstIndex(of: "{"), let close = joined.lastIndex(of: "}") else {
            throw AdaptationError.unsupportedForm("flow entry braces not found")
        }
        let indent = String(joined.prefix(Self.indentWidth(joined)))
        let body = joined[joined.index(after: open)..<close]

        var keptTokens: [String] = []
        var hasType = false
        for rawToken in Self.splitFlowTokens(body) {
            let token = rawToken.trimmingCharacters(in: .whitespaces)
            guard let colon = Self.flowTopLevelColon(in: token) else {
                throw AdaptationError.unsupportedForm("flow entry token has no key")
            }
            let key = Self.unquoted(token[..<colon].trimmingCharacters(in: .whitespaces))
            if key == "type" {
                keptTokens.append("type: \(Self.fallbackTypeName)")
                hasType = true
            } else if Self.retainedFieldKeys.contains(key) || key == Self.mergeKeyName {
                keptTokens.append(token)
            }
        }
        if !hasType {
            // smart 来自合并键：显式 type 覆盖合并值。
            keptTokens.insert("type: \(Self.fallbackTypeName)", at: 0)
        }
        guard !keptTokens.isEmpty else {
            throw AdaptationError.unsupportedForm("flow entry has no rewritable fields")
        }
        return [indent + "- { " + keptTokens.joined(separator: ", ") + " }"]
    }

    /// flow 映射体按顶层逗号切分（忽略嵌套 `[]{}` 与引号内的逗号）。
    private static func splitFlowTokens(_ body: Substring) -> [Substring] {
        var tokens: [Substring] = []
        var depth = 0
        var quote: Character?
        var tokenStart = body.startIndex
        var index = body.startIndex
        while index < body.endIndex {
            let character = body[index]
            if let activeQuote = quote {
                if character == "\\" {
                    index = body.index(after: index)
                } else if character == activeQuote {
                    quote = nil
                }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "[" || character == "{" {
                depth += 1
            } else if character == "]" || character == "}" {
                depth -= 1
            } else if character == ",", depth == 0 {
                tokens.append(body[tokenStart..<index])
                tokenStart = body.index(after: index)
            }
            index = body.index(after: index)
        }
        if tokenStart < body.endIndex {
            tokens.append(body[tokenStart..<body.endIndex])
        }
        return tokens
    }

    /// flow token 内首个顶层冒号（引号与嵌套内的冒号不算）。
    private static func flowTopLevelColon(in token: String) -> String.Index? {
        var depth = 0
        var quote: Character?
        for index in token.indices {
            let character = token[index]
            if let activeQuote = quote {
                if character == "\\" { continue }
                if character == activeQuote { quote = nil }
                continue
            }
            switch character {
            case "\"", "'":
                quote = character
            case "[", "{":
                depth += 1
            case "]", "}":
                depth -= 1
            case ":" where depth == 0:
                return index
            default:
                break
            }
        }
        return nil
    }

    // MARK: - Structure gates（沿用 ProcessSource 的双路径门）

    private static func isSafeForTreeRewrite(_ node: Node) -> Bool {
        guard node.anchor == nil else { return false }
        switch node {
        case .alias:
            return false
        case .scalar:
            return true
        case let .sequence(values):
            return values.allSatisfy(Self.isSafeForTreeRewrite)
        case let .mapping(pairs):
            var keys = Set<Node>()
            return pairs.allSatisfy { key, value in
                key.string != Self.mergeKeyName && keys.insert(key).inserted
                    && Self.isSafeForTreeRewrite(key) && Self.isSafeForTreeRewrite(value)
            }
        }
    }

    /// 字符串路径的结构门：只拒重复键（YAML 语义未定义）；anchor／alias／merge key 放行。
    private static func hasNoDuplicateKeys(_ node: Node) -> Bool {
        switch node {
        case .alias, .scalar:
            return true
        case let .sequence(values):
            return values.allSatisfy(Self.hasNoDuplicateKeys)
        case let .mapping(pairs):
            var keys = Set<Node>()
            return pairs.allSatisfy { key, value in
                keys.insert(key).inserted && Self.hasNoDuplicateKeys(key) && Self.hasNoDuplicateKeys(value)
            }
        }
    }

    // MARK: - Line helpers

    private static func indentWidth(_ line: String) -> Int {
        line.prefix { $0 == " " || $0 == "\t" }.count
    }

    private static func isBlankOrComment(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.hasPrefix("#")
    }

    private static func unquoted(_ value: String) -> String {
        guard value.count >= 2, let first = value.first, first == "\"" || first == "'", value.last == first else {
            return value
        }
        return String(value.dropFirst().dropLast())
    }
}

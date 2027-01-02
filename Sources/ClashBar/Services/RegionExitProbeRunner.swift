import Darwin
import Foundation

// v1.5 件L L2.2 第 4～5 条（CORE_UPGRADE_SPEC r14）：逐节点出口核验与批次调度。
// 只请求可信 HTTPS 回显与地区数据：IPv4 用 IPv4 专用回显，IPv6 用仅 AAAA 回显（可回退
// api6.ipify.org）；验证实际返回为相应地址族的有效公网地址，再按该地址经 HTTPS 查国家。
// 不得把双栈服务任意一次响应当两族证明；禁止明文或无关目标；限流按服务指示退避，
// 超过本轮预算停止，不以换节点（或换服务）方式规避限制。判定：每个已启用的地址族都
// 必须有同国正面证据；异国为不合格；超时、无响应、重定向异常、限流、认证失败、错误
// 地址族、服务冲突均为未知。批次：单批上限 64（非总数上限）、跨批并发不超过 4、单探测
// 超时 8 秒；大订阅进度回调、可取消；失败不把未检测的尾部节点当合格，也不跳过第 65 个。

// MARK: - 服务目标

/// 回显与地区服务常量（全部 HTTPS）。
enum RegionExitProbeServiceConfig {
    static let ipv4EchoURLString = "https://ipv4.icanhazip.com"
    static let ipv6EchoURLString = "https://ipv6.icanhazip.com"
    /// v6 主源失败（非限流）时的设计内回退。
    static let ipv6EchoFallbackURLString = "https://api6.ipify.org"
    /// 按地址查国家（{ip} 占位；经该节点监听发出）。
    static let countryLookupURLTemplate = "https://ipinfo.io/{ip}/json"
    /// 回显与地区查询不应反复跳转；超限即重定向异常。
    static let redirectLimit = 3
}

// MARK: - 地址族与公网校验

enum RegionProbeAddressFamily: String, Equatable, Sendable {
    case ipv4
    case ipv6
}

/// 地址族与公网有效性（纯函数）：回显返回必须是相应族的有效公网地址。
enum RegionProbeAddressValidator {
    /// 有效公网 IPv4（排除回环／私网／CGNAT／链路本地／组播／保留与文档段）。
    static func parsePublicIPv4(_ text: String) -> String? {
        var v4 = in_addr()
        guard inet_pton(AF_INET, text, &v4) == 1 else { return nil }
        let ip = UInt32(bigEndian: v4.s_addr)
        guard Self.isPublicIPv4(ip) else { return nil }
        return text
    }

    /// 有效公网 IPv6（2000::/3 全局单播；排除文档段）。
    static func parsePublicIPv6(_ text: String) -> String? {
        var v6 = in6_addr()
        guard inet_pton(AF_INET6, text, &v6) == 1, Self.isPublicIPv6(&v6) else { return nil }
        return text
    }

    static func isIPv6Literal(_ text: String) -> Bool {
        var v6 = in6_addr()
        return inet_pton(AF_INET6, text, &v6) == 1
    }

    static func isIPv4Literal(_ text: String) -> Bool {
        var v4 = in_addr()
        return inet_pton(AF_INET, text, &v4) == 1
    }

    static func isPublicIPv4(_ ip: UInt32) -> Bool {
        let exclusions: [(mask: UInt32, value: UInt32)] = [
            (0xFF00_0000, 0x0000_0000), // 0/8
            (0xFF00_0000, 0x0A00_0000), // 10/8
            (0xFFC0_0000, 0x6440_0000), // 100.64/10 (CGNAT)
            (0xFF00_0000, 0x7F00_0000), // 127/8
            (0xFFFF_0000, 0xA9FE_0000), // 169.254/16
            (0xFFF0_0000, 0xAC10_0000), // 172.16/12
            (0xFFFF_FF00, 0xC000_0000), // 192.0.0/24
            (0xFFFF_FF00, 0xC000_0200), // 192.0.2/24
            (0xFFFF_0000, 0xC0A8_0000), // 192.168/16
            (0xFFFE_0000, 0xC612_0000), // 198.18/15
            (0xFFFF_FF00, 0xC633_6400), // 198.51.100/24
            (0xFFFF_FF00, 0xCB00_7100), // 203.0.113/24
            (0xF000_0000, 0xE000_0000), // 224/4 组播
            (0xF000_0000, 0xF000_0000), // 240/4 保留
        ]
        if ip == 0xFFFF_FFFF { return false }
        return !exclusions.contains { ip & $0.mask == $0.value }
    }

    static func isPublicIPv6(_ address: inout in6_addr) -> Bool {
        withUnsafeBytes(of: &address) { bytes in
            // 全局单播 2000::/3（二进制前缀 001）。
            guard (bytes[0] & 0xE0) == 0x20 else { return false }
            // 2001:db8::/32 文档段。
            guard !(bytes[0] == 0x20 && bytes[1] == 0x01 && bytes[2] == 0x0D && bytes[3] == 0xB8) else {
                return false
            }
            return true
        }
    }
}

// MARK: - 证据与判定

/// 单地址族证据（不含原始 IP：只保留国家结论与状态；IP 只在进程内用于按地址查国家）。
struct RegionNodeFamilyEvidence: Equatable, Sendable {
    let family: RegionProbeAddressFamily

    enum State: Equatable, Sendable {
        /// 同国正面证据。
        case sameCountry(country: String)
        /// 异国（不合格证据）。
        case differentCountry(country: String)
        case unknown(RegionProbeUnknownReason)
    }

    let state: State
    /// r19 B39①：连接类失败的细分（URLError 码短名或拨号错误类别；不含地址值）。
    let failureDetail: String?

    init(family: RegionProbeAddressFamily, state: State, failureDetail: String? = nil) {
        self.family = family
        self.state = state
        self.failureDetail = failureDetail
    }
}

/// 单节点核验结果（探测层产出；不含原始 IP 与探测凭据）。
struct RegionNodeProbeOutcome: Equatable, Sendable {
    let nodeName: String
    let identity: String
    /// 合格／不合格／未知（探测层不产生「不适用」——须由调用方证明该族不可用且已有效禁用）。
    let status: RegionAdmissionStatus
    /// 用户关闭 IPv6 验证后为 true（仅核验 IPv4，不显示双栈合格）。
    let ipv4Only: Bool
    let ipv4Evidence: RegionNodeFamilyEvidence?
    let ipv6Evidence: RegionNodeFamilyEvidence?
    let sampledAt: Date
    /// 端口提示（账本回写用；本次探测实际使用的监听端口）。
    let port: Int?
    /// r19 B39：未知原因细分（URLError 码短名或探测核拨号错误类别；只存类别不存地址；
    /// 核侧拨号类别覆盖应用侧 URLError 短码）。运行器收尾按组名回填。
    var unknownReasonDetail: String?

    /// 未知原因落账值（v1.5 件L L2.3c2）：仅状态为 unknown 时取首个未知证据的原因
    /// rawValue（v4 优先）；合格／不合格／不适用不落原因（判定本身不变，只加字段）。
    var unknownReasonRawValue: String? {
        guard self.status == .unknown else { return nil }
        for evidence in [self.ipv4Evidence, self.ipv6Evidence] {
            if case let .unknown(reason)? = evidence?.state { return reason.rawValue }
        }
        return nil
    }

    /// 首个未知证据的细分（v4 优先；仅 unknown 状态取值）。
    var firstUnknownFailureDetail: String? {
        guard self.status == .unknown else { return nil }
        for evidence in [self.ipv4Evidence, self.ipv6Evidence] {
            if case .unknown = evidence?.state, let detail = evidence?.failureDetail { return detail }
        }
        return nil
    }
}

/// 判定（L2.2.5 纯函数）：每个已启用的地址族都必须有同国正面证据；任一族异国＝不合格；
/// 其余（超时／无响应／重定向异常／限流／认证失败／错误地址族／服务冲突／证据缺失）＝未知。
enum RegionExitProbeJudgment {
    static func verdict(
        ipv4: RegionNodeFamilyEvidence?,
        ipv6: RegionNodeFamilyEvidence?,
        ipv6Enabled: Bool) -> (status: RegionAdmissionStatus, ipv4Only: Bool)
    {
        let ipv4Only = !ipv6Enabled
        // 仅 v4 模式只看 v4 证据（v6 已被用户关闭，不参与判定）。
        let considered: [RegionNodeFamilyEvidence?] = ipv4Only ? [ipv4] : [ipv4, ipv6]

        // 任一族异国 → 不合格（异国是负面证据，优先于未知）。
        for evidence in considered.compactMap(\.self) {
            if case .differentCountry = evidence.state {
                return (.unqualified, ipv4Only)
            }
        }
        // 每个已启用的地址族都必须有同国正面证据（证据缺失≠合格）。
        func isPositive(_ evidence: RegionNodeFamilyEvidence?) -> Bool {
            if case .sameCountry = evidence?.state { return true }
            return false
        }
        if isPositive(ipv4), ipv4Only || isPositive(ipv6) {
            return (.qualified, ipv4Only)
        }
        return (.unknown, ipv4Only)
    }
}

// MARK: - 限流预算

/// 本轮共享限流预算：429 按服务指示（Retry-After 优先，缺省常数）退避并重试一次；
/// 累计退避超出预算即耗尽——停止本轮，不以换节点（或换服务）方式规避限制。
final class RegionProbeRateBudget: @unchecked Sendable {
    private let lock = NSLock()
    private let maxTotalBackoff: TimeInterval
    private let maxSingleBackoff: TimeInterval
    private let defaultBackoff: TimeInterval
    private var consumedBackoff: TimeInterval = 0
    private var exhausted = false

    init(
        maxTotalBackoff: TimeInterval = 30,
        maxSingleBackoff: TimeInterval = 10,
        defaultBackoff: TimeInterval = 2)
    {
        self.maxTotalBackoff = maxTotalBackoff
        self.maxSingleBackoff = maxSingleBackoff
        self.defaultBackoff = defaultBackoff
    }

    var isExhausted: Bool {
        self.lock.withLock { self.exhausted }
    }

    var totalBackoffConsumed: TimeInterval {
        self.lock.withLock { self.consumedBackoff }
    }

    /// 规划一次退避：返回应等待秒数；nil＝预算耗尽（本轮停止）。
    func planBackoff(indicatedSeconds: TimeInterval?) -> TimeInterval? {
        self.lock.withLock {
            guard !self.exhausted else { return nil }
            let seconds = min(indicatedSeconds ?? self.defaultBackoff, self.maxSingleBackoff)
            guard seconds > 0 else { return 0 }
            if self.consumedBackoff + seconds > self.maxTotalBackoff {
                self.exhausted = true
                return nil
            }
            self.consumedBackoff += seconds
            return seconds
        }
    }
}

/// 回显请求的一次结果（纯函数释义的产物）。r19 B39①：connectionFailed＝连接类
/// 失败（携带 URLError 码短名；noResponse 只表示空响应体）。
enum RegionProbeEchoOutcome: Equatable, Sendable {
    case address(String)
    case rateLimited
    case failed(RegionProbeUnknownReason)
    case connectionFailed(detail: String?)
}

/// 地区查询的一次结果。
enum RegionProbeCountryOutcome: Equatable, Sendable {
    case country(String)
    case failed(RegionProbeUnknownReason)
    case connectionFailed(detail: String?)
}

// MARK: - 未知原因细分（r19 B39①②③）

/// ① URLError → 未知原因与细分短码（只存码不存地址；timedOut／cancelled 已足够
/// 具体，不带细分）。非超时／非取消的 URLError 一律 connectionFailed。
enum RegionProbeTransportFailureClassifier {
    static func reason(for code: URLError.Code) -> RegionProbeUnknownReason {
        switch code {
        case .timedOut:
            .timedOut
        case .cancelled:
            .cancelled
        default:
            .connectionFailed
        }
    }

    static func detailToken(for code: URLError.Code) -> String? {
        switch code {
        case .timedOut, .cancelled:
            nil
        case .cannotConnectToHost:
            "cannotConnectToHost"
        case .cannotFindHost:
            "cannotFindHost"
        case .networkConnectionLost:
            "networkConnectionLost"
        case .dnsLookupFailed:
            "dnsLookupFailed"
        case .secureConnectionFailed:
            "secureConnectionFailed"
        case .serverCertificateUntrusted:
            "serverCertificateUntrusted"
        case .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            "serverCertificateInvalid"
        default:
            "URLError\(code.rawValue)"
        }
    }
}

/// ② 探测核拨号错误类别（E5 实证格式；只存类别不存地址）。
enum RegionProbeDialErrorCategory: String, Equatable, Sendable {
    /// connect: connection refused。
    case refused
    /// i/o timeout。
    case timeout
    /// dns resolve failed。
    case resolveFailed
    /// TLS 拨号失败。
    case tls

    /// 落账细分短码。
    var detailToken: String { "dial:" + self.rawValue }
}

/// ② 探测核拨号错误行解析（E5 实测格式）：`[TCP] dial <组名> <源> --> <目标>
/// error: <节点地址> connect error: …`——含会话内单成员组名，可经 groupByNode
/// 反查节点；407 等应用侧判定不会出现在探测核日志，仅拨号错误类生效。
enum RegionProbeDialErrorLineParser {
    struct Finding: Equatable, Sendable {
        let groupName: String
        let category: RegionProbeDialErrorCategory
    }

    static func findings(in lines: [String]) -> [Finding] {
        var findings: [Finding] = []
        for line in lines {
            guard let dialRange = line.range(of: "[TCP] dial "), line.contains(" error: ") else { continue }
            let remainder = line[dialRange.upperBound...]
            guard let groupEnd = remainder.firstIndex(of: " ") else { continue }
            let groupName = String(remainder[..<groupEnd])
            let errorRange = line.range(of: " error: ")!
            if let category = Self.category(in: String(line[errorRange.upperBound...])) {
                findings.append(Finding(groupName: groupName, category: category))
            }
        }
        return findings
    }

    private static func category(in errorText: String) -> RegionProbeDialErrorCategory? {
        if errorText.contains("dns resolve failed") { return .resolveFailed }
        if errorText.contains("connection refused") { return .refused }
        if errorText.contains("i/o timeout") { return .timeout }
        if errorText.contains("tls") { return .tls }
        return nil
    }
}

/// ③ 探测核日志脱敏（规则写死，B39③）：IPv4／IPv6 字面量、域名、任何凭据形态
/// 一律替换为占位符，只保留错误类别与组名序号。
enum RegionProbeLogSanitizer {
    static func sanitize(_ lines: [String]) -> [String] {
        lines.map(self.sanitizeLine)
    }

    static func sanitizeLine(_ line: String) -> String {
        var text = line
        // 凭据形态：URL userinfo（scheme://user:pass@）与 Bearer/Basic 令牌。
        text = Self.replace(
            pattern: #"[A-Za-z][A-Za-z0-9+.-]*://[^\s/:@]+:[^\s/@]+@"#,
            text: text,
            replacement: "<credentials>@")
        text = Self.replace(pattern: #"(?:Bearer|Basic)\s+[A-Za-z0-9+/=._-]{8,}"#, text: text, replacement: "<token>")
        // IPv6 字面量（[addr]:port 与裸全写形态）。
        text = Self.replace(pattern: #"\[[0-9A-Fa-f:.]+\](?::\d+)?"#, text: text, replacement: "<address>")
        text = Self.replace(
            pattern: #"(?:[0-9A-Fa-f]{1,4}:){7}[0-9A-Fa-f]{1,4}(?::\d+)?"#,
            text: text,
            replacement: "<address>")
        // 压缩形 IPv6（含 `::`、zone 后缀与尾随冒号端口；如 2001:db8::1、::1、
        // fe80::1%en0）。依赖：Go 日志对 IPv6 目的采用方括号形态，裸压缩形由本规则
        // 兜底；单标签主机名（如 localhost:443）不含 `::` 且带非十六进制字母，
        // 不在本规则覆盖范围。
        text = Self.replace(
            pattern: #"[0-9A-Fa-f:]*::[0-9A-Fa-f:]*(?:%[0-9A-Za-z]+)?"#,
            text: text,
            replacement: "<address>")
        // IPv4 字面量（含 :port；四段点分数字不与版本号混淆）。
        text = Self.replace(pattern: #"(?:\d{1,3}\.){3}\d{1,3}(?::\d+)?"#, text: text, replacement: "<address>")
        // 域名（含 :port；至少一个点且 TLD 为字母，不含无点单词与组名）。
        text = Self.replace(
            pattern: #"(?:[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\.)+[A-Za-z]{2,}(?::\d+)?"#,
            text: text,
            replacement: "<address>")
        return text
    }

    private static func replace(pattern: String, text: String, replacement: String) -> String {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return expression.stringByReplacingMatches(
            in: text, options: [], range: range, withTemplate: replacement)
    }
}

// MARK: - 单节点核验

/// 单节点核验器：v4 专用回显 → 按地址查国家；v6 仅 AAAA 回显（非限流失败可回退一次）
/// → 查国家。全部经该节点监听（带凭据）发出，只经该节点；探测客户端只向本机代理
/// 响应认证，不向目标站点转发凭据。
struct RegionNodeProber {
    let entry: RegionProbeNodeEntry
    let expectedCountry: String
    let ipv6Enabled: Bool
    let fetcher: any ExitRegionFetching
    let rateBudget: RegionProbeRateBudget
    let requestTimeout: TimeInterval

    /// 探测请求只经该节点的本机监听发出（取数器由工厂按入口配代理）；在请求上预置
    /// 逐跳 Proxy-Authorization（本内核 407 不带 Proxy-Authenticate，挑战式不可用；
    /// Proxy-* 为逐跳头，只发给本机监听，不会进入隧道到达目标站点）。
    private var proxyAuthorization: String? {
        self.entry.credential.proxyAuthorizationHeader
    }

    func probe() async -> RegionNodeProbeOutcome {
        let sampledAt = Date()
        let ipv4 = await self.familyEvidence(family: .ipv4)
        let ipv6 = self.ipv6Enabled ? await self.familyEvidence(family: .ipv6) : nil
        let verdict = RegionExitProbeJudgment.verdict(
            ipv4: ipv4,
            ipv6: ipv6,
            ipv6Enabled: self.ipv6Enabled)
        let outcome = RegionNodeProbeOutcome(
            nodeName: self.entry.nodeName,
            identity: self.entry.identity,
            status: verdict.status,
            ipv4Only: verdict.ipv4Only,
            ipv4Evidence: ipv4,
            ipv6Evidence: ipv6,
            sampledAt: sampledAt,
            port: self.entry.port)
        // B39①：细分只随未知状态落账（首个未知证据，v4 优先）。
        var detailed = outcome
        detailed.unknownReasonDetail = outcome.firstUnknownFailureDetail
        return detailed
    }

    static func unknownOutcome(
        entry: RegionProbeNodeEntry,
        reason: RegionProbeUnknownReason,
        ipv6Enabled: Bool,
        port: Int?) -> RegionNodeProbeOutcome
    {
        RegionNodeProbeOutcome(
            nodeName: entry.nodeName,
            identity: entry.identity,
            status: .unknown,
            ipv4Only: !ipv6Enabled,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(reason)),
            ipv6Evidence: nil,
            sampledAt: Date(),
            port: port)
    }

    // MARK: 证据

    private func familyEvidence(family: RegionProbeAddressFamily) async -> RegionNodeFamilyEvidence {
        let echo = await self.fetchEchoAddress(family: family)
        switch echo {
        case let .address(address):
            let country = await self.lookupCountry(for: address)
            switch country {
            case let .country(code):
                let normalized = code.uppercased()
                let state: RegionNodeFamilyEvidence.State =
                    normalized == self.expectedCountry.uppercased()
                    ? .sameCountry(country: normalized)
                    : .differentCountry(country: normalized)
                return RegionNodeFamilyEvidence(family: family, state: state)
            case let .failed(reason):
                return RegionNodeFamilyEvidence(family: family, state: .unknown(reason))
            case let .connectionFailed(detail):
                return RegionNodeFamilyEvidence(
                    family: family,
                    state: .unknown(.connectionFailed),
                    failureDetail: detail)
            }
        case .rateLimited:
            return RegionNodeFamilyEvidence(family: family, state: .unknown(.rateLimited))
        case let .failed(reason):
            return RegionNodeFamilyEvidence(family: family, state: .unknown(reason))
        case let .connectionFailed(detail):
            return RegionNodeFamilyEvidence(family: family, state: .unknown(.connectionFailed), failureDetail: detail)
        }
    }

    // MARK: 回显

    private func fetchEchoAddress(family: RegionProbeAddressFamily) async -> RegionProbeEchoOutcome {
        let primary = family == .ipv4
            ? RegionExitProbeServiceConfig.ipv4EchoURLString
            : RegionExitProbeServiceConfig.ipv6EchoURLString
        let result = await self.echoRequest(urlString: primary, family: family)
        switch result {
        case .address, .rateLimited:
            return result
        case .failed, .connectionFailed:
            guard family == .ipv6 else { return result }
            // v6 主源失败（非限流）：按设计回退一次 api6.ipify.org；回退也失败时
            // 保留主源结论（含 B39① 连接类失败及其细分）。
            let fallback = await self.echoRequest(
                urlString: RegionExitProbeServiceConfig.ipv6EchoFallbackURLString,
                family: family)
            switch fallback {
            case .address:
                return fallback
            case .rateLimited:
                return .rateLimited
            case .failed, .connectionFailed:
                return result
            }
        }
    }

    private func echoRequest(urlString: String, family: RegionProbeAddressFamily) async -> RegionProbeEchoOutcome {
        guard let url = URL(string: urlString) else { return .failed(.invalidResponse) }
        let request = Self.makeRequest(
            url: url,
            timeout: self.requestTimeout,
            proxyAuthorization: self.proxyAuthorization)
        do {
            let response = try await self.fetch(request)
            if let outcome = Self.interpretEchoResponse(response, family: family) {
                return outcome
            }
            // 429：按服务指示退避并重试一次；预算耗尽即停（不以换服务/换节点规避）。
            guard let backoff = self.rateBudget.planBackoff(
                indicatedSeconds: Self.retryAfterSeconds(from: response.headers))
            else { return .rateLimited }
            if backoff > 0 {
                try? await Task.sleep(for: .seconds(backoff))
            }
            if Task.isCancelled { return .failed(.cancelled) }
            let retried = try await self.fetch(request)
            return Self.interpretEchoResponse(retried, family: family) ?? .rateLimited
        } catch is CancellationError {
            return .failed(.cancelled)
        } catch let error as ExitRegionFetchError {
            // 跳转超限与跳向明文同为重定向异常（Min-3）：明文即取消任务抛
            // insecureRedirect，与超限一样不换地址重试。
            return .failed(
                error == .redirectLimitExceeded || error == .insecureRedirect ? .redirectAnomaly : .invalidResponse)
        } catch {
            let failure = Self.transportFailure(for: error)
            switch failure.reason {
            case .timedOut:
                return .failed(.timedOut)
            case .cancelled:
                return .failed(.cancelled)
            default:
                return .connectionFailed(detail: failure.detail)
            }
        }
    }

    /// 回显响应释义（纯函数）：200＋相应族有效公网地址＝地址；429＝nil（走限流路径）；
    /// 其余按原因归未知。禁止转向明文（最终落点非 https＝重定向异常）。
    static func interpretEchoResponse(
        _ response: ExitRegionFetchResponse,
        family: RegionProbeAddressFamily) -> RegionProbeEchoOutcome?
    {
        if response.statusCode == 429 { return nil }
        guard response.statusCode == 200 else {
            if [401, 403, 407].contains(response.statusCode) { return .failed(.authFailed) }
            if (500...599).contains(response.statusCode) { return .failed(.serviceConflict) }
            return .failed(.invalidResponse)
        }
        guard response.finalURL.scheme?.lowercased() == "https" else {
            return .failed(.redirectAnomaly)
        }
        guard let text = String(data: response.body, encoding: .utf8) else {
            return .failed(.invalidResponse)
        }
        let candidate = text
            .split(whereSeparator: \.isNewline)
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        guard !candidate.isEmpty else { return .failed(.noResponse) }
        switch family {
        case .ipv4:
            if let address = RegionProbeAddressValidator.parsePublicIPv4(candidate) {
                return .address(address)
            }
            if RegionProbeAddressValidator.isIPv6Literal(candidate) {
                return .failed(.wrongAddressFamily)
            }
            return .failed(.invalidResponse)
        case .ipv6:
            if let address = RegionProbeAddressValidator.parsePublicIPv6(candidate) {
                return .address(address)
            }
            if RegionProbeAddressValidator.isIPv4Literal(candidate) {
                return .failed(.wrongAddressFamily)
            }
            return .failed(.invalidResponse)
        }
    }

    // MARK: 国家

    private func lookupCountry(for address: String) async -> RegionProbeCountryOutcome {
        let urlString = RegionExitProbeServiceConfig.countryLookupURLTemplate
            .replacingOccurrences(of: "{ip}", with: address)
        guard let url = URL(string: urlString) else { return .failed(.invalidResponse) }
        let request = Self.makeRequest(
            url: url,
            timeout: self.requestTimeout,
            proxyAuthorization: self.proxyAuthorization)
        do {
            let response = try await self.fetch(request)
            if let outcome = Self.interpretCountryResponse(response) {
                return outcome
            }
            guard let backoff = self.rateBudget.planBackoff(
                indicatedSeconds: Self.retryAfterSeconds(from: response.headers))
            else { return .failed(.rateLimited) }
            if backoff > 0 {
                try? await Task.sleep(for: .seconds(backoff))
            }
            if Task.isCancelled { return .failed(.cancelled) }
            let retried = try await self.fetch(request)
            return Self.interpretCountryResponse(retried) ?? .failed(.rateLimited)
        } catch is CancellationError {
            return .failed(.cancelled)
        } catch let error as ExitRegionFetchError {
            // 跳转超限与跳向明文同为重定向异常（Min-3）：明文即取消任务抛
            // insecureRedirect，与超限一样不换地址重试。
            return .failed(
                error == .redirectLimitExceeded || error == .insecureRedirect ? .redirectAnomaly : .invalidResponse)
        } catch {
            let failure = Self.transportFailure(for: error)
            switch failure.reason {
            case .timedOut:
                return .failed(.timedOut)
            case .cancelled:
                return .failed(.cancelled)
            default:
                return .connectionFailed(detail: failure.detail)
            }
        }
    }

    /// B39①：传输层错误归类——超时／取消保持原类，其余（无法连接／连接中断／
    /// 解析失败／TLS 失败等）归 connectionFailed 并携带 URLError 码短名（不含地址）。
    private static func transportFailure(for error: Error) -> (reason: RegionProbeUnknownReason, detail: String?) {
        guard let urlError = error as? URLError else { return (.connectionFailed, nil) }
        return (
            RegionProbeTransportFailureClassifier.reason(for: urlError.code),
            RegionProbeTransportFailureClassifier.detailToken(for: urlError.code))
    }

    private struct CountryPayload: Decodable {
        let country: String?
    }

    /// 地区查询释义（纯函数）：200＋两位国家码＝国家；429＝nil（走限流路径）；其余归未知。
    static func interpretCountryResponse(_ response: ExitRegionFetchResponse) -> RegionProbeCountryOutcome? {
        if response.statusCode == 429 { return nil }
        guard response.statusCode == 200 else {
            if [401, 403, 407].contains(response.statusCode) { return .failed(.authFailed) }
            if (500...599).contains(response.statusCode) { return .failed(.serviceConflict) }
            return .failed(.invalidResponse)
        }
        guard response.finalURL.scheme?.lowercased() == "https" else {
            return .failed(.redirectAnomaly)
        }
        guard let payload = try? JSONDecoder().decode(CountryPayload.self, from: response.body),
              let code = payload.country?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .uppercased(),
              code.count == 2
        else { return .failed(.invalidResponse) }
        return .country(code)
    }

    /// Retry-After 指示：秒数或 HTTP-date（RFC 7231 IMF-fixdate，相对 now 折算；
    /// 过去时间折为 0＝立即重试）。
    static func retryAfterSeconds(from headers: [String: String], now: Date = Date()) -> TimeInterval? {
        for (key, value) in headers where key.lowercased() == "retry-after" {
            let text = value.trimmingCharacters(in: .whitespaces)
            if let seconds = TimeInterval(text) {
                return max(0, seconds)
            }
            if let date = Self.httpDate(text) {
                return max(0, date.timeIntervalSince(now))
            }
            return nil
        }
        return nil
    }

    private static func httpDate(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter.date(from: text)
    }

    private func fetch(_ request: URLRequest) async throws -> ExitRegionFetchResponse {
        try await self.fetcher.fetch(
            request,
            redirectLimit: RegionExitProbeServiceConfig.redirectLimit)
    }

    private static func makeRequest(
        url: URL,
        timeout: TimeInterval,
        proxyAuthorization: String?) -> URLRequest
    {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("ClashBarX-RegionProbe", forHTTPHeaderField: "User-Agent")
        if let proxyAuthorization {
            request.setValue(proxyAuthorization, forHTTPHeaderField: "Proxy-Authorization")
        }
        return request
    }
}

// MARK: - 批次调度

/// 一轮核验的参数。
struct RegionExitProbeRunOptions: Sendable {
    /// 单批上限（原 64 个是单批上限而非总数上限）。
    var batchSize = 64
    /// 探测并发上限（跨批并发不超过 4）。
    var maxConcurrentProbes = 4
    /// 单探测超时（8 秒）。
    var probeTimeout: TimeInterval = 8
    /// 回显／地区查询单次请求超时。
    var requestTimeout: TimeInterval = 4
    /// 本轮限流退避预算（累计上限）。
    var rateBudgetMaxTotalBackoff: TimeInterval = 30
    /// IPv6 出口核验（D13：默认同时校验 IPv4 与 IPv6）。
    var ipv6Enabled = true
    /// r19 D34：探测核出站绑定网卡判定（每轮探测开始时调用一次、不跨轮缓存；
    /// 默认按 SCDynamicStore 判「IPv4 全局主接口须为以太网／Wi-Fi 硬件口」；
    /// 测试注入固定值覆盖有／无两态，不依赖运行机网卡）。
    var resolveEgressInterface: @Sendable () -> String? = {
        RegionProbeEgressInterfaceResolver.hardwareDefaultInterfaceName()
    }
}

/// 一轮完整核验的汇总。
struct RegionExitProbeRunResult: Equatable, Sendable {
    let outcomes: [RegionNodeProbeOutcome]
    /// 本轮是否完整跑完（false＝取消或限流预算耗尽中断；未检测的尾部节点均为未知，
    /// 绝不当合格）。
    let didComplete: Bool
    let interruption: Interruption?
    /// 启动类失败与合成适配的诊断（l4-probe-dns：预检内核错误行／剔除的 rule-set: 键数；
    /// 供编排层留痕，不影响节点判定）。
    var startupDiagnostics: RegionProbeStartupDiagnostics?
    /// r19 D34：本轮探测实际绑定的出站网卡（nil＝未绑定；摘要行显示「未绑定」）。
    var egressInterfaceName: String?
    /// r19 B39③：本轮探测核的 warning／error 日志行（原始内容仅内存传递，
    /// 落盘前经脱敏；仅最近一轮，全实测即删）。
    var probeCoreLogLines: [String] = []

    init(
        outcomes: [RegionNodeProbeOutcome],
        didComplete: Bool,
        interruption: Interruption?,
        startupDiagnostics: RegionProbeStartupDiagnostics? = nil,
        egressInterfaceName: String? = nil,
        probeCoreLogLines: [String] = [])
    {
        self.outcomes = outcomes
        self.didComplete = didComplete
        self.interruption = interruption
        self.startupDiagnostics = startupDiagnostics
        self.egressInterfaceName = egressInterfaceName
        self.probeCoreLogLines = probeCoreLogLines
    }

    enum Interruption: Equatable, Sendable {
        case cancelled
        case rateBudgetExhausted
    }
}

/// 逐节点核验调度：按稳定顺序分批（单批 ≤ batchSize、覆盖全部节点，不跳过第 65 个），
/// 每批起一个隔离探测会话；批内并发 ≤ maxConcurrentProbes；单探测 probeTimeout 秒超时；
/// 等价性不可证时整批按未知（environmentUnequivalent）报告、不发请求；进度回调可取消。
struct RegionExitProbeRunner: Sendable {
    let binary: URL
    let expectedCountry: String
    let mainEnvironment: RegionProbeEnvironmentSummary?
    let fetcherFactory: @Sendable (RegionProbeNodeEntry) -> any ExitRegionFetching
    let dependencies: RegionProbeSessionDependencies
    let sessionOptions: RegionProbeSessionOptions
    let options: RegionExitProbeRunOptions
    let onProgress: @Sendable (_ completed: Int, _ total: Int) -> Void

    init(
        binary: URL,
        expectedCountry: String,
        mainEnvironment: RegionProbeEnvironmentSummary?,
        fetcherFactory: (@Sendable (RegionProbeNodeEntry) -> any ExitRegionFetching)? = nil,
        dependencies: RegionProbeSessionDependencies = .live,
        sessionOptions: RegionProbeSessionOptions = RegionProbeSessionOptions(),
        options: RegionExitProbeRunOptions = RegionExitProbeRunOptions(),
        onProgress: @escaping @Sendable (_ completed: Int, _ total: Int) -> Void = { _, _ in })
    {
        self.binary = binary
        self.expectedCountry = expectedCountry
        self.mainEnvironment = mainEnvironment
        self.fetcherFactory = fetcherFactory
            ?? RegionExitProbeRunner.makeLiveFetcherFactory(requestTimeout: options.requestTimeout)
        self.dependencies = dependencies
        self.sessionOptions = sessionOptions
        self.options = options
        self.onProgress = onProgress
    }

    /// 生产取数器工厂：为单个节点入口构造经该监听（带凭据）的取数器。
    /// 凭据只发往 127.0.0.1 探测监听（代理字典＋认证挑战应答），绝不写入目标站点请求。
    static func makeLiveFetcherFactory(
        requestTimeout: TimeInterval) -> @Sendable (RegionProbeNodeEntry) -> any ExitRegionFetching
    {
        { entry in
            let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
                timeoutIntervalForRequest: requestTimeout,
                timeoutIntervalForResource: requestTimeout * 2,
                httpMaximumConnectionsPerHost: 2))
            configuration.connectionProxyDictionary = [
                kCFNetworkProxiesHTTPEnable: true,
                kCFNetworkProxiesHTTPProxy: "127.0.0.1",
                kCFNetworkProxiesHTTPPort: entry.port,
                kCFNetworkProxiesHTTPSEnable: true,
                kCFNetworkProxiesHTTPSProxy: "127.0.0.1",
                kCFNetworkProxiesHTTPSPort: entry.port,
                kCFProxyUsernameKey: entry.credential.username,
                kCFProxyPasswordKey: entry.credential.password,
            ]
            return URLSessionExitRegionFetcher(
                configuration: configuration,
                proxyAuthentication: ExitRegionProxyAuthentication(
                    host: "127.0.0.1",
                    port: entry.port,
                    username: entry.credential.username,
                    password: entry.credential.password),
                rejectInsecureRedirects: true)
        }
    }

    func run(nodes: [RegionProbeTargetNode]) async -> RegionExitProbeRunResult {
        // 异常中断后按身份清理残留（进程标识＋临时目录名）。
        _ = await RegionProbeOrphanCleaner.cleanOrphans()

        // r19 D34：每轮探测开始时重新判定出站网卡（不跨轮缓存）；取不到不绑定。
        let egressInterfaceName = self.options.resolveEgressInterface()
        var sessionOptions = self.sessionOptions
        sessionOptions.egressInterfaceName = egressInterfaceName

        let total = nodes.count
        // 本轮限流预算：跨批共享（超过本轮预算即停止整轮）。
        let rateBudget = RegionProbeRateBudget(maxTotalBackoff: self.options.rateBudgetMaxTotalBackoff)
        let collector = RegionProbeOutcomeCollector()
        var interruption: RegionExitProbeRunResult.Interruption?
        let progress = RegionProbeProgressBox()
        self.onProgress(0, total)

        var remaining = nodes
        var startupDiagnostics: RegionProbeStartupDiagnostics?
        var probeCoreLogLines: [String] = []
        var dialDetailsByNode: [String: String] = [:]
        while !remaining.isEmpty {
            let batch = Array(remaining.prefix(self.options.batchSize))
            remaining = Array(remaining.dropFirst(self.options.batchSize))

            let session: RegionExitProbeSession?
            do {
                session = try await RegionExitProbeSession.start(
                    nodes: batch,
                    binary: self.binary,
                    mainEnvironment: self.mainEnvironment,
                    dependencies: self.dependencies,
                    options: sessionOptions)
            } catch is CancellationError {
                interruption = .cancelled
                break
            } catch {
                session = nil
            }
            guard let session else {
                // 启动类失败已按 unknown(startupFailed) 报告；此处防御性兜底。
                for node in batch {
                    collector.append(RegionNodeProber.unknownOutcome(
                        entry: RegionProbeNodeEntry(
                            nodeName: node.name,
                            identity: node.identity,
                            groupName: "",
                            listenerName: "",
                            port: 0,
                            credential: RegionProbeCredential(username: "", password: "")),
                        reason: .startupFailed,
                        ipv6Enabled: self.options.ipv6Enabled,
                        port: nil))
                }
                continue
            }
            if !session.startupDiagnostics.isEmpty {
                startupDiagnostics = Self.merged(
                    existing: startupDiagnostics, adding: session.startupDiagnostics)
            }
            await self.probeBatch(session: session, rateBudget: rateBudget) { outcome in
                collector.append(outcome)
                self.onProgress(progress.increment(), total)
            }
            // B39②③：收批即读探测核 warning／error 行（close 会删除临时目录）——
            // 拨号错误按组名反查节点，行原文随结果外发（落盘前脱敏）。
            let logLines = session.collectProbeCoreLogLines()
            probeCoreLogLines.append(contentsOf: logLines)
            let nodeByGroup = Dictionary(
                uniqueKeysWithValues: session.entries.map { ($0.groupName, $0.nodeName) })
            for finding in RegionProbeDialErrorLineParser.findings(in: logLines) {
                if let nodeName = nodeByGroup[finding.groupName] {
                    dialDetailsByNode[nodeName] = finding.category.detailToken
                }
            }
            await session.close()

            if Task.isCancelled { interruption = .cancelled }
            if rateBudget.isExhausted { interruption = .rateBudgetExhausted }
            if interruption != nil { break }
        }

        // 未检测的尾部节点不为合格：补齐未知结果。
        var outcomes = collector.values
        let probed = Set(outcomes.map(\.identity))
        for node in nodes where !probed.contains(node.identity) {
            let reason: RegionProbeUnknownReason = interruption == .rateBudgetExhausted ? .rateLimited : .cancelled
            outcomes.append(RegionNodeProber.unknownOutcome(
                entry: RegionProbeNodeEntry(
                    nodeName: node.name,
                    identity: node.identity,
                    groupName: "",
                    listenerName: "",
                    port: 0,
                    credential: RegionProbeCredential(username: "", password: "")),
                reason: reason,
                ipv6Enabled: self.options.ipv6Enabled,
                port: nil))
        }
        // B39②：核侧拨号类别覆盖应用侧 URLError 短码（仅未知状态节点）。
        for index in outcomes.indices {
            if outcomes[index].status == .unknown, let detail = dialDetailsByNode[outcomes[index].nodeName] {
                outcomes[index].unknownReasonDetail = detail
            }
        }
        // 稳定顺序：按输入节点顺序整理（并发完成顺序不影响报告顺序）。
        let position = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element.identity, $0.offset) })
        outcomes.sort { left, right in
            (position[left.identity] ?? nodes.count) < (position[right.identity] ?? nodes.count)
        }
        self.onProgress(outcomes.count, total)
        return RegionExitProbeRunResult(
            outcomes: outcomes,
            didComplete: interruption == nil,
            interruption: interruption,
            startupDiagnostics: startupDiagnostics,
            egressInterfaceName: egressInterfaceName,
            probeCoreLogLines: probeCoreLogLines)
    }

    /// 跨批合并启动诊断（多批共享同一轮探测的留痕口径）：错误行按序去重（I2：同一错误
    /// 行逐批重复出现只保留一条）、剔除键数取最大、缺失 geodata 取并集。
    private static func merged(
        existing: RegionProbeStartupDiagnostics?,
        adding: RegionProbeStartupDiagnostics) -> RegionProbeStartupDiagnostics
    {
        guard var existing else { return adding }
        for line in adding.preflightCoreErrorLines
            where !existing.preflightCoreErrorLines.contains(line)
        {
            existing.preflightCoreErrorLines.append(line)
        }
        existing.droppedRuleSetPolicyKeyCount = max(
            existing.droppedRuleSetPolicyKeyCount, adding.droppedRuleSetPolicyKeyCount)
        for name in adding.missingGeodataFileNames
            where !existing.missingGeodataFileNames.contains(name)
        {
            existing.missingGeodataFileNames.append(name)
        }
        return existing
    }

    /// 批内核验：等价性不可证 → 全部未知（不发请求）；否则有界并发探测。
    private func probeBatch(
        session: RegionExitProbeSession,
        rateBudget: RegionProbeRateBudget,
        onOutcome: @escaping @Sendable (RegionNodeProbeOutcome) -> Void) async
    {
        // 非就绪节点（不可判定／端口耗尽／冲突／启动失败／等价性不可证）同样有结果：
        // 绝不缺报（等价性不可证的节点由会话记 environmentUnequivalent，不发请求）。
        for report in session.nodeReports {
            if case .ready = report.state { continue }
            onOutcome(RegionNodeProber.unknownOutcome(
                entry: RegionProbeNodeEntry(
                    nodeName: report.node.name,
                    identity: report.node.identity,
                    groupName: "",
                    listenerName: "",
                    port: 0,
                    credential: RegionProbeCredential(username: "", password: "")),
                reason: Self.reason(for: report.state),
                ipv6Enabled: self.options.ipv6Enabled,
                port: nil))
        }

        let entries = session.entries
        let counter = RegionProbeWorkCounter(total: entries.count)
        let workerCount = max(1, min(self.options.maxConcurrentProbes, entries.count))
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<workerCount {
                group.addTask {
                    while let index = counter.takeNext() {
                        if Task.isCancelled || rateBudget.isExhausted { return }
                        let outcome = await self.probeEntry(entries[index], rateBudget: rateBudget)
                        onOutcome(outcome)
                    }
                }
            }
        }
    }

    private static func reason(for state: RegionProbeNodeStartupState) -> RegionProbeUnknownReason {
        switch state {
        case .ready:
            .timedOut
        case .indeterminable:
            .indeterminable
        case let .unknown(reason):
            reason
        }
    }

    /// 单节点探测（带 8 秒看门狗：到期取消底层请求并归未知）。
    private func probeEntry(
        _ entry: RegionProbeNodeEntry,
        rateBudget: RegionProbeRateBudget) async -> RegionNodeProbeOutcome
    {
        let prober = RegionNodeProber(
            entry: entry,
            expectedCountry: self.expectedCountry,
            ipv6Enabled: self.options.ipv6Enabled,
            fetcher: self.fetcherFactory(entry),
            rateBudget: rateBudget,
            requestTimeout: self.options.requestTimeout)
        let deadlineSeconds = self.options.probeTimeout
        return await withTaskGroup(of: RegionNodeProbeOutcome?.self) { group in
            group.addTask { await prober.probe() }
            group.addTask {
                try? await Task.sleep(for: .seconds(deadlineSeconds))
                return nil
            }
            var result: RegionNodeProbeOutcome?
            var timedOut = false
            for await completion in group {
                if completion == nil {
                    if result == nil, !Task.isCancelled {
                        timedOut = true
                        group.cancelAll()
                    }
                } else if result == nil, !timedOut {
                    result = completion
                    group.cancelAll()
                }
            }
            if let result { return result }
            let reason: RegionProbeUnknownReason = Task.isCancelled ? .cancelled : .timedOut
            return RegionNodeProber.unknownOutcome(
                entry: entry,
                reason: reason,
                ipv6Enabled: self.options.ipv6Enabled,
                port: entry.port)
        }
    }
}

/// 批内取号器（有界并发工作池共用，稳定顺序）。
final class RegionProbeWorkCounter: @unchecked Sendable {
    private let lock = NSLock()
    private let total: Int
    private var next = 0

    init(total: Int) {
        self.total = total
    }

    func takeNext() -> Int? {
        self.lock.withLock {
            guard self.next < self.total else { return nil }
            defer { self.next += 1 }
            return self.next
        }
    }
}

/// 跨工作者进度计数。
final class RegionProbeProgressBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    func increment() -> Int {
        self.lock.withLock {
            self.value += 1
            return self.value
        }
    }
}

/// 跨工作者结果收集（有界并发工作池共用）。
final class RegionProbeOutcomeCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var outcomes: [RegionNodeProbeOutcome] = []

    func append(_ outcome: RegionNodeProbeOutcome) {
        self.lock.withLock { self.outcomes.append(outcome) }
    }

    var values: [RegionNodeProbeOutcome] {
        self.lock.withLock { self.outcomes }
    }
}

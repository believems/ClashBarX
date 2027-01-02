import Foundation

// MARK: - 结果模型

/// AI 服务地区可用性三态；`unknown` 不携带任何载荷（R8：取不到判据时归未知而非受限）。
enum AIRegionStatus: Equatable, Sendable {
    case available(region: String?)
    case restricted(region: String?)
    case unknown
}

/// 一次出口与 AI 地区检测的完整结果。
struct ExitRegionCheckReport: Equatable, Sendable {
    struct ExitInfo: Equatable, Sendable {
        var ip: String?
        var country: String?
        var city: String?
        var org: String?
        var isHosting: Bool?

        static let empty = ExitInfo()
    }

    var exitInfo: ExitInfo
    var chatgpt: AIRegionStatus
    var claude: AIRegionStatus
    var gemini: AIRegionStatus
    var checkedAt: Date

    /// 件O O1：各站点实际路径（键：内置站点＝主机名，自定义站点＝归一化 URL 字符串），
    /// 由调用方在检测结束后经 `ExitRouteCorrelator` 关联回填。
    var routePaths: [String: ExitRouteKind] = [:]
    /// 出口信息的数据来源主机（展示行标注该来源的路径；无来源为 nil）。
    var exitInfoSourceHost: String?
    /// 自定义站点结果（路径经 routePaths 按站点 URL 字符串取）。
    var customSiteResults: [ExitCheckSiteResult] = []
    /// 本次检测的请求记录（源端口／时间窗关联输入）。
    var requestRecords: [ExitCheckRequestRecord] = []
    /// 自持连接期间 /connections 命中的 chains（辅助交叉印证；键同 routePaths）。
    var routeChainsEvidence: [String: [String]] = [:]
    /// r20 修订 B：Claude 落点为 claude.ai 且 403 且正文含 Cloudflare 验证标志
    /// （仅此场景置 true）。
    var claudeChallengeRequired: Bool = false

    /// 不发起任何请求时的整项未知（无可用本地代理端口等情形）。
    static func allUnknown(checkedAt: Date = Date()) -> ExitRegionCheckReport {
        ExitRegionCheckReport(
            exitInfo: .empty,
            chatgpt: .unknown,
            claude: .unknown,
            gemini: .unknown,
            checkedAt: checkedAt)
    }

    /// Gemini 归未知时由视图层提示可能触发了 Google 人机验证。
    var needsGeminiVerificationHint: Bool {
        if case .unknown = self.gemini { return true }
        return false
    }

    /// 可复制的纯文本摘要；本地化文案经 `t` 注入，`timestamp` 为已格式化的检测时间，
    /// `regionLockedHosts` 为被地区锁定阻断的 AI 站点主机（该行与面板同文案）。
    /// 文本只包含上表字段，不包含任何跳转地址（Gemini 跳转地址可能携带出口 IP）。
    func copyableText(
        t: (String) -> String,
        timestamp: String?,
        regionLockedHosts: Set<String> = []) -> String
    {
        let unknown = t("ui.exit_region.status.unknown")
        var lines: [String] = []

        lines.append("\(t("ui.exit_region.label.ip")): \(self.exitInfo.ip ?? unknown)")
        let location = [self.exitInfo.country, self.exitInfo.city]
            .compactMap(\.self)
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        lines.append("\(t("ui.exit_region.label.location")): \(location.isEmpty ? unknown : location)")
        lines.append("\(t("ui.exit_region.label.org")): \(self.exitInfo.org ?? unknown)")
        let hostingText = self.exitInfo.isHosting.map { value in
            t(value ? "ui.exit_region.hosting.yes" : "ui.exit_region.hosting.no")
        } ?? unknown
        lines.append("\(t("ui.exit_region.label.hosting")): \(hostingText)")

        func aiStatusText(_ status: AIRegionStatus, host: String?, challenge: Bool = false) -> String {
            Self.statusText(
                status,
                t: t,
                regionLocked: host.map { regionLockedHosts.contains($0) } ?? false,
                challenge: challenge)
        }
        let chatgptStatus = aiStatusText(self.chatgpt, host: ExitRegionCheckConfig.chatgptHost)
        let claudeStatus = aiStatusText(
            self.claude, host: ExitRegionCheckConfig.claudeHost, challenge: self.claudeChallengeRequired)
        let geminiStatus = aiStatusText(self.gemini, host: ExitRegionCheckConfig.geminiHost)
        lines.append("\(t("ui.exit_region.label.chatgpt")): \(chatgptStatus)")
        lines.append("\(t("ui.exit_region.label.claude")): \(claudeStatus)")
        lines.append("\(t("ui.exit_region.label.gemini")): \(geminiStatus)")

        for site in self.customSiteResults {
            let value = site.ip ?? unknown
            let route = Self.routeDisplayText(self.routePaths[site.urlString], t: t)
            lines.append("\(site.host): \(value) (\(route))")
        }
        for (host, kind) in Self.builtinSiteRouteRows(of: self) {
            lines.append("\(host): \(Self.routeDisplayText(kind, t: t))")
        }

        if self.needsGeminiVerificationHint {
            lines.append(t("ui.exit_region.gemini.hint"))
        }
        if let timestamp {
            lines.append("\(t("ui.exit_region.label.checked_at")): \(timestamp)")
        }
        return lines.joined(separator: "\n")
    }

    /// 内置站点的路径行（主机名排序，稳定性供复制文本与展示共用）。
    static func builtinSiteRouteRows(of report: ExitRegionCheckReport) -> [(host: String, kind: ExitRouteKind)] {
        let keys = [
            ExitRegionCheckConfig.primaryIPHost,
            ExitRegionCheckConfig.fallbackIPHost,
            ExitRegionCheckConfig.chatgptHost,
            ExitRegionCheckConfig.claudeHost,
            ExitRegionCheckConfig.geminiHost,
        ].compactMap(\.self)
        return keys
            .compactMap { host in report.routePaths[host].map { (host, $0) } }
            .sorted { $0.host < $1.host }
    }

    static func routeDisplayText(_ kind: ExitRouteKind?, t: (String) -> String) -> String {
        switch kind {
        case .direct:
            return t("ui.exit_region.route.direct")
        case .rejected:
            return t("ui.exit_region.route.rejected")
        case let .proxied(group, node):
            let exit = node.map { "\(group)[\($0)]" } ?? group
            return t("ui.exit_region.route.proxied") + exit
        case .unknown, nil:
            return t("ui.exit_region.status.unknown")
        }
    }

    private static func statusText(
        _ status: AIRegionStatus, t: (String) -> String, regionLocked: Bool = false, challenge: Bool = false) -> String
    {
        switch status {
        case let .available(region):
            let key = challenge ? "ui.exit_region.status.available_challenge" : "ui.exit_region.status.available"
            return region.map { "\(t(key)) (\($0))" } ?? t(key)
        case let .restricted(region):
            return region
                .map { "\(t("ui.exit_region.status.restricted")) (\($0))" } ?? t("ui.exit_region.status.restricted")
        case .unknown:
            if regionLocked {
                return t("ui.exit_region.status.region_locked")
            } else {
                return t("ui.exit_region.status.unknown")
            }
        }
    }
}

// MARK: - 入口判定

enum ExitRegionCheckAction: Equatable, Sendable {
    case run
    case unavailableNoLocalPort
    case unavailableRemoteTarget
}

/// 入口判定（纯函数）：仅本机且有本地代理端口时才发起检测（R9：仅点击触发，无后台探测）。
enum ExitRegionCheckEntry {
    static func resolveAction(hasLocalPort: Bool, isRemoteTarget: Bool) -> ExitRegionCheckAction {
        if isRemoteTarget { return .unavailableRemoteTarget }
        return hasLocalPort ? .run : .unavailableNoLocalPort
    }
}

/// B40：无报告分支文案判定（纯函数）——首次检测（无报告）且检测中用「正在检测中…」
/// 占位（与有报告分支的占位同 key），非检测中保持「尚未检测」提示；有报告走
/// reportRows、远程不显示，均归 nil。返回带语义的 Display（key＋isChecking），
/// 视图按 isChecking 取色，不比对 key 字符串（key 改名不静默失效）。
enum ExitRegionEmptyState {
    struct Display: Equatable {
        let key: String
        let isChecking: Bool
    }

    static func display(hasReport: Bool, isChecking: Bool, isRemoteTarget: Bool) -> Display? {
        guard !hasReport, !isRemoteTarget else { return nil }
        return isChecking
            ? Display(key: "ui.exit_region.checking", isChecking: true)
            : Display(key: "ui.exit_region.empty", isChecking: false)
    }
}

// MARK: - 探测目标与判定清单（常量表，便于增减）

enum ExitRegionCheckConfig {
    /// 出口信息主源与回退源。
    static let primaryIPURLString = "http://ip-api.com/json/?fields=status,query,countryCode,city,as,org,hosting"
    static let fallbackIPURLString = "https://ipinfo.io/json"

    /// ChatGPT 出口地区码来源（Cloudflare trace 端点）。
    static let chatgptTraceURLString = "https://chatgpt.com/cdn-cgi/trace"

    /// Claude 首页：带浏览器 UA 跟随跳转，按最终落点三态判定。
    static let claudeEntryURLString = "https://claude.ai/"
    static let claudeRestrictedLanding = "https://www.anthropic.com/app-unavailable-in-region"

    /// Gemini 应用页（页面反复跳转，跳转地址可能携带出口 IP）。
    static let geminiAppURLString = "https://gemini.google.com/app"

    /// 件O O1：内置检测站点主机（路径标注与「已拒绝不再请求」的键）。
    static var primaryIPHost: String? { URL(string: primaryIPURLString)?.host }
    static var fallbackIPHost: String? { URL(string: fallbackIPURLString)?.host }
    static var chatgptHost: String? { URL(string: chatgptTraceURLString)?.host }
    static var claudeHost: String? { URL(string: claudeEntryURLString)?.host }
    static var geminiHost: String? { URL(string: geminiAppURLString)?.host }

    /// 隐私说明中列出的全部内置查询域名（主源、回退源与三项 AI 服务）。
    static var builtInQueryHosts: [String] {
        [
            primaryIPHost,
            fallbackIPHost,
            chatgptHost,
            claudeHost,
            geminiHost,
        ].compactMap(\.self)
    }

    /// 单次探测允许的最大跳转次数。
    static let redirectLimit = 5

    /// 浏览器 UA（Claude 与 Gemini 的页面判定依赖真实浏览器形态）。
    static let browserUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
        + "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    /// ChatGPT 支持地区清单（ISO 3166-1 alpha-2），**补集＝受限**。
    /// 来源：OpenAI 官方「OpenAI API supported countries and territories」
    /// help.openai.com/en/articles/5347006（2027-01 快照，共 208 项）。
    static let chatgptSupportedRegions: Set<String> = [
        "AF", "AX", "AL", "DZ", "AD", "AO", "AG", "AR", "AM", "AW",
        "AU", "AT", "AZ", "BS", "BH", "BD", "BB", "BE", "BZ", "BM",
        "BJ", "BT", "BA", "BW", "BR", "BN", "BG", "BF", "BI", "CV",
        "KH", "CM", "CA", "KY", "CF", "TD", "CL", "CO", "KM", "CG",
        "CD", "CR", "CI", "HR", "CY", "CZ", "DK", "DJ", "DM", "DO",
        "EC", "EG", "SV", "GQ", "ER", "EE", "SZ", "ET", "FO", "FJ",
        "FI", "FR", "GF", "PF", "TF", "GA", "GM", "GE", "DE", "GH",
        "GR", "GD", "GL", "GT", "GP", "GN", "GW", "GY", "HT", "VA",
        "HN", "HU", "IS", "IN", "ID", "IQ", "IE", "IL", "IT", "JM",
        "JP", "JE", "JO", "KZ", "KE", "KI", "KW", "KG", "LA", "LV",
        "LB", "LS", "LR", "LY", "LI", "LT", "LU", "MG", "MW", "MY",
        "MV", "ML", "MT", "MH", "MQ", "MR", "MU", "YT", "MX", "FM",
        "MD", "MC", "MN", "ME", "MA", "MZ", "MM", "NA", "NR", "NP",
        "NL", "NC", "NZ", "NI", "NE", "NG", "MK", "NO", "OM", "PK",
        "PW", "PS", "PA", "PG", "PE", "PH", "PL", "PT", "QA", "RE",
        "RO", "RW", "BL", "SH", "KN", "LC", "MF", "PM", "VC", "WS",
        "SM", "ST", "SA", "SN", "RS", "SC", "SL", "SG", "SK", "SI",
        "SB", "SO", "ZA", "KR", "SS", "ES", "LK", "SR", "SE", "CH",
        "SD", "SJ", "TW", "TJ", "TZ", "TH", "TL", "TG", "TO", "TT",
        "TN", "TR", "TM", "TV", "UG", "UA", "AE", "GB", "US", "UY",
        "UZ", "VU", "VN", "WF", "YE", "ZM", "ZW",
    ]

    /// Gemini 页面地区标志判定用的受限地区（ISO 3166-1 alpha-3）。
    static let geminiBlockedRegions: Set<String> = ["CHN", "HKG", "MAC", "RUS", "BLR", "IRN", "PRK", "SYR", "CUB"]
}

// MARK: - 网络层

struct ExitRegionFetchResponse: Sendable {
    let statusCode: Int
    let body: Data

    /// 跟随跳转后的最终落点，仅用于落点判定。
    /// Gemini 的跳转地址可能携带出口 IP：此值不得展示、写入日志或进入报告文本。
    let finalURL: URL

    /// 响应头（键原样保留；供读取 Retry-After 等限流指示，v1.5 件L L2.2）。
    let headers: [String: String]

    init(statusCode: Int, body: Data, finalURL: URL, headers: [String: String] = [:]) {
        self.statusCode = statusCode
        self.body = body
        self.finalURL = finalURL
        self.headers = headers
    }
}

/// 代理认证（v1.5 件L L2.2）：只应答 host＋port 精确匹配的本机代理的认证挑战，
/// 凭据绝不发给目标站点（原始服务器挑战走默认处理）。
struct ExitRegionProxyAuthentication: Equatable, Sendable {
    let host: String
    let port: Int
    let username: String
    let password: String
}

enum ExitRegionFetchError: Error, Equatable {
    case redirectLimitExceeded
    case invalidResponse
    /// v1.5 件L L2.2：开启 rejectInsecureRedirects 时拒绝跳向明文目标。
    case insecureRedirect
}

/// 网络层（协议注入）：跟随跳转发回最终响应，跳转次数由参数限制。
protocol ExitRegionFetching: Sendable {
    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse
}

/// URLSession 实现。会话配置构造后只读共享（`@unchecked Sendable` 的依据），
/// 每次请求用独立会话与跳转计数 delegate。
final class URLSessionExitRegionFetcher: ExitRegionFetching, @unchecked Sendable {
    private let configuration: URLSessionConfiguration
    private let proxyAuthentication: ExitRegionProxyAuthentication?
    /// v1.5 件L L2.2：开启后跳向明文（非 https）即取消任务并抛 insecureRedirect
    /// （探测请求不先跟随再判定）；默认 false＝件E 既有行为。
    private let rejectInsecureRedirects: Bool

    init(
        configuration: URLSessionConfiguration,
        proxyAuthentication: ExitRegionProxyAuthentication? = nil,
        rejectInsecureRedirects: Bool = false)
    {
        self.configuration = configuration
        self.proxyAuthentication = proxyAuthentication
        self.rejectInsecureRedirects = rejectInsecureRedirects
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        let delegate = RedirectLimitDelegate(
            limit: redirectLimit,
            proxyAuthentication: self.proxyAuthentication,
            rejectInsecureRedirects: self.rejectInsecureRedirects)
        let session = URLSession(configuration: self.configuration, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, let finalURL = http.url ?? request.url else {
                throw ExitRegionFetchError.invalidResponse
            }
            let headers = (http.allHeaderFields as? [String: String]) ?? [:]
            return ExitRegionFetchResponse(
                statusCode: http.statusCode,
                body: data,
                finalURL: finalURL,
                headers: headers)
        } catch {
            // 跳转超限以取消任务收尾（URLSession 异步 data 在「拒绝跟随」路径上会
            // 重复恢复 continuation，取消是安全收敛方式），此处统一映射为超限错误。
            if delegate.exceededRedirectLimit {
                throw ExitRegionFetchError.redirectLimitExceeded
            }
            if delegate.rejectedInsecureRedirect {
                throw ExitRegionFetchError.insecureRedirect
            }
            throw error
        }
    }
}

/// 跳转计数：超过限制即取消任务停止跟随，由 fetch 映射为超限错误。
/// 代理认证挑战（host＋port 精确匹配本机代理）用注入凭据应答；其余挑战默认处理。
private final class RedirectLimitDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private let limit: Int
    private let proxyAuthentication: ExitRegionProxyAuthentication?
    private let rejectInsecureRedirects: Bool
    private var counts: [ObjectIdentifier: Int] = [:]
    private var exceeded = false
    private var rejectedInsecure = false

    init(
        limit: Int,
        proxyAuthentication: ExitRegionProxyAuthentication? = nil,
        rejectInsecureRedirects: Bool = false)
    {
        self.limit = limit
        self.proxyAuthentication = proxyAuthentication
        self.rejectInsecureRedirects = rejectInsecureRedirects
    }

    var exceededRedirectLimit: Bool {
        self.lock.withLock { self.exceeded }
    }

    var rejectedInsecureRedirect: Bool {
        self.lock.withLock { self.rejectedInsecure }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void)
    {
        Self.answerProxyChallenge(
            challenge,
            proxyAuthentication: self.proxyAuthentication,
            completionHandler: completionHandler)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void)
    {
        Self.answerProxyChallenge(
            challenge,
            proxyAuthentication: self.proxyAuthentication,
            completionHandler: completionHandler)
    }

    private static func answerProxyChallenge(
        _ challenge: URLAuthenticationChallenge,
        proxyAuthentication: ExitRegionProxyAuthentication?,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void)
    {
        guard let proxy = proxyAuthentication,
              challenge.protectionSpace.host == proxy.host,
              challenge.protectionSpace.port == proxy.port,
              challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodHTTPBasic
              || challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodHTTPDigest
        else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        completionHandler(
            .useCredential,
            URLCredential(user: proxy.username, password: proxy.password, persistence: .none))
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void)
    {
        let shouldFollow = self.lock.withLock { () -> Bool in
            let key = ObjectIdentifier(task)
            let count = self.counts[key, default: 0] + 1
            self.counts[key] = count
            if count > self.limit {
                self.exceeded = true
                return false
            }
            return true
        }
        // 拒绝跳向明文（探测请求）：取消任务停止跟随，由 fetch 映射为 insecureRedirect。
        if shouldFollow, self.rejectInsecureRedirects,
           let scheme = request.url?.scheme?.lowercased(), scheme != "https"
        {
            self.lock.lock()
            self.rejectedInsecure = true
            self.lock.unlock()
            task.cancel()
            completionHandler(nil)
            return
        }
        if shouldFollow {
            completionHandler(request)
        } else {
            task.cancel()
            completionHandler(nil)
        }
    }
}

// MARK: - 同主机串行与请求记录

/// 同一主机同时只允许一个在途检测请求（主机＋时间窗关联的前提；自持连接同样受管，
/// 避免与走 URL 请求的同主机检测并发产生多条匹配行）。
actor ExitCheckHostGate {
    private var waiters: [String: [CheckedContinuation<Void, Never>]] = [:]

    private func acquire(host: String) async {
        if self.waiters[host] == nil {
            self.waiters[host] = []
            return
        }
        await withCheckedContinuation { continuation in
            self.waiters[host, default: []].append(continuation)
        }
    }

    private func release(host: String) {
        guard var queue = self.waiters[host] else { return }
        if queue.isEmpty {
            self.waiters.removeValue(forKey: host)
            return
        }
        let next = queue.removeFirst()
        self.waiters[host] = queue
        next.resume()
    }

    func perform<T: Sendable>(_ host: String, _ operation: @Sendable () async throws -> T) async rethrows -> T {
        await self.acquire(host: host)
        do {
            let result = try await operation()
            self.release(host: host)
            return result
        } catch {
            self.release(host: host)
            throw error
        }
    }
}

/// 请求记录的线程安全收集盒（并发探测各自登记）。
final class ExitCheckRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var records: [ExitCheckRequestRecord] = []

    func append(_ record: ExitCheckRequestRecord) {
        self.lock.lock()
        self.records.append(record)
        self.lock.unlock()
    }

    var collected: [ExitCheckRequestRecord] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.records
    }
}

/// 一次检测的请求通道上下文（同主机串行门＋记录＋跳过清单）。
struct ExitCheckRequestContext: Sendable {
    let gate: ExitCheckHostGate
    let recorder: ExitCheckRecorder
    let skipHosts: Set<String>
}

// MARK: - 服务主体

/// 出口与 AI 地区检测（R8：判据取不到归未知；R9：仅由用户点击触发，不做后台探测）。
/// 件O O1：检测期间登记每条请求的主机与起止时间（自持连接另带源端口），交由调用方
/// 与短时日志订阅的匹配行做路径关联；`skipHosts` 为此前判「已拒绝」而跳过的主机。
enum ExitRegionCheckService {
    static func run(
        fetcher: any ExitRegionFetching,
        customSites: [String] = [],
        siteProber: (any ExitCheckSiteProbing)? = nil,
        proxyPort: Int? = nil,
        skipHosts: Set<String> = [],
        routeCrossChecker: (@Sendable (TunnelProbeEvidence) async -> [String]?)? = nil) async -> ExitRegionCheckReport
    {
        let context = ExitCheckRequestContext(
            gate: ExitCheckHostGate(),
            recorder: ExitCheckRecorder(),
            skipHosts: skipHosts)

        async let exitInfo = self.fetchExitInfo(fetcher, context: context)
        async let chatgpt = self.probeChatGPT(fetcher, context: context)
        async let claude = self.probeClaude(fetcher, context: context)
        async let gemini = self.probeGemini(fetcher, context: context)
        async let customSitesOutcome = self.probeCustomSites(
            sites: customSites,
            prober: siteProber,
            proxyPort: proxyPort,
            context: context,
            routeCrossChecker: routeCrossChecker)

        let (exitInfoValue, chatgptValue, claudeValue, geminiValue, customValue) = await (
            exitInfo, chatgpt, claude, gemini, customSitesOutcome)

        return ExitRegionCheckReport(
            exitInfo: exitInfoValue.info,
            chatgpt: chatgptValue,
            claude: claudeValue.status,
            gemini: geminiValue,
            checkedAt: Date(),
            exitInfoSourceHost: exitInfoValue.sourceHost,
            customSiteResults: customValue.results,
            requestRecords: context.recorder.collected,
            routeChainsEvidence: customValue.chains,
            claudeChallengeRequired: claudeValue.challengeRequired)
    }

    /// 一条检测请求的统一入口：同主机串行＋起止时间记录＋「已拒绝」跳过。
    /// 起止时间在串行门获准后、紧贴请求发起前后记录（I-3：排队等待不计入时间窗）。
    private static func gatedFetch(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext,
        siteKey: String,
        host: String,
        request: URLRequest) async -> ExitRegionFetchResponse?
    {
        if context.skipHosts.contains(host) {
            context.recorder.append(ExitCheckRequestRecord(
                siteKey: siteKey,
                host: host,
                startedAt: nil,
                endedAt: nil,
                sourcePort: nil))
            return nil
        }
        let started = try? await context.gate.perform(host) { () async throws -> (
            response: ExitRegionFetchResponse,
            startedAt: Date) in
            // 排队获准后先响应取消（M5），再开时间窗发请求。
            try Task.checkCancellation()
            let startedAt = Date()
            let response = try await fetcher.fetch(request, redirectLimit: ExitRegionCheckConfig.redirectLimit)
            return (response: response, startedAt: startedAt)
        }
        let endedAt = Date()
        context.recorder.append(
            ExitCheckRequestRecord(
                siteKey: siteKey,
                host: host,
                startedAt: started?.startedAt ?? endedAt,
                endedAt: endedAt,
                sourcePort: nil))
        return started?.response
    }

    // MARK: 判定（纯函数，供单测直测）

    /// ChatGPT：trace 的 `loc=` 两字码在支持清单内＝可用，**补集＝受限**；取不到归未知。
    static func chatgptStatus(traceText: String?) -> AIRegionStatus {
        guard let traceText,
              let loc = chatgptRegionCode(from: traceText)
        else { return .unknown }
        if ExitRegionCheckConfig.chatgptSupportedRegions.contains(loc) {
            return .available(region: loc)
        }
        return .restricted(region: loc)
    }

    /// Claude：按最终落点＋状态码＋验证标志判定（r20 修订 B）——claude.ai 落点（任意
    /// 路径，含 /login）2xx＝可用（登录页内嵌验证组件不参与判定）；claude.ai 落点 403 且
    /// 正文含 Cloudflare 验证标志＝可用但需人机验证；403 无标志、429、5xx、超时、落点为
    /// 其他域名、无响应归未知；官方受限页＝受限。
    static func claudeStatus(landingURL: String?, statusCode: Int?, body: String?)
        -> (status: AIRegionStatus, challengeRequired: Bool)
    {
        guard let landingURL else { return (status: .unknown, challengeRequired: false) }
        if landingURL == ExitRegionCheckConfig.claudeRestrictedLanding {
            return (status: .restricted(region: nil), challengeRequired: false)
        }
        guard let landingHost = URL(string: landingURL)?.host?.lowercased(),
              landingHost == ExitRegionCheckConfig.claudeHost,
              let statusCode
        else { return (status: .unknown, challengeRequired: false) }
        if (200...299).contains(statusCode) {
            return (status: .available(region: nil), challengeRequired: false)
        }
        if statusCode == 403, Self.claudeBodyContainsChallengeMarker(body) {
            return (status: .available(region: nil), challengeRequired: true)
        }
        return (status: .unknown, challengeRequired: false)
    }

    /// Cloudflare 人机验证页标志（r20 修订 B）：只判布尔，正文片段不进报告与日志。
    static let claudeChallengeMarkers = ["cf-chl", "cf_chl_opt", "Just a moment", "challenge-platform"]

    private static func claudeBodyContainsChallengeMarker(_ body: String?) -> Bool {
        guard let body else { return false }
        return Self.claudeChallengeMarkers.contains { body.range(of: $0, options: .caseInsensitive) != nil }
    }

    /// Gemini：读取应用页里的地区标志（三字码 + 可用标志 + 拒绝文案），
    /// 返回前经 `geminiAlpha2Code(from:)` 把三字码归一为两字码（r20 修订 C）。
    static func geminiStatus(statusCode: Int?, html: String?) -> AIRegionStatus {
        guard let statusCode, statusCode == 200,
              let html, !html.isEmpty
        else { return .unknown }

        let unescaped = html.replacingOccurrences(of: #"\""#, with: "\"")

        // 页面数据段的地区三字码（形如 `,2,1,200,"USA"`）；出现多个不同值视为取不到。
        let regionPattern = #/,\s*2\s*,\s*1\s*,\s*200\s*,\s*"([A-Z]{3})"/#
        let regions = Set(unescaped.matches(of: regionPattern).map { String($0.output.1) })
        let region = regions.count == 1 ? regions.first : nil
        // r20 修订 C：返回前把三字码归一为两字码（blocked 清单与哨兵码判定
        // 仍用原始三字码）。
        let normalizedRegion = region.map { Self.geminiAlpha2Code(from: $0) }

        let denial = "(?i)Gemini\\s*(?:(?:currently\\s+)?is(?:n't| (?:currently )?not)\\s+"
            + "(?:(?:currently|yet)\\s+)?(?:supported|available)\\s+in\\s+your\\s+(?:country|region|location))"
        if unescaped.range(of: denial, options: .regularExpression) != nil {
            return .restricted(region: normalizedRegion)
        }
        if let region, ExitRegionCheckConfig.geminiBlockedRegions.contains(region) {
            return .restricted(region: normalizedRegion)
        }
        if let region, !["ZZZ", "XXX", "UNK"].contains(region) {
            let negativeFlag = #"(?:\b45631641\s*,\s*null\s*,\s*false\b|"45631641"\s*:\s*false\b)"#
            if unescaped.range(of: negativeFlag, options: .regularExpression) != nil {
                return .restricted(region: normalizedRegion)
            }
            return .available(region: normalizedRegion)
        }
        return .unknown
    }

    /// ISO 3166-1 alpha-3 → alpha-2 对照（r20 修订 C；官方表 2027-01 快照，覆盖 AI
    /// 服务常用国家与地区约 53 项，含 `geminiBlockedRegions` 全部三字码；查不到则
    /// 原样保留三字码）。
    static let geminiAlpha3ToAlpha2: [String: String] = [
        "USA": "US", "GBR": "GB", "JPN": "JP", "KOR": "KR", "TWN": "TW", "SGP": "SG",
        "DEU": "DE", "FRA": "FR", "NLD": "NL", "CAN": "CA", "AUS": "AU", "HKG": "HK",
        "IND": "IN", "BRA": "BR", "ITA": "IT", "ESP": "ES", "SWE": "SE", "CHE": "CH",
        "AUT": "AT", "BEL": "BE", "IRL": "IE", "DNK": "DK", "NOR": "NO", "FIN": "FI",
        "POL": "PL", "PRT": "PT", "CZE": "CZ", "GRC": "GR", "HUN": "HU", "ROU": "RO",
        "ISR": "IL", "ARE": "AE", "SAU": "SA", "TUR": "TR", "MEX": "MX", "ARG": "AR",
        "CHL": "CL", "COL": "CO", "IDN": "ID", "MYS": "MY", "PHL": "PH", "THA": "TH",
        "VNM": "VN", "NZL": "NZ", "ZAF": "ZA", "CHN": "CN", "RUS": "RU", "BLR": "BY",
        "MAC": "MO", "IRN": "IR", "PRK": "KP", "SYR": "SY", "CUB": "CU",
    ]

    /// 三字码归一为两字码（纯函数）：非三字码与查不到的三字码原样返回。
    static func geminiAlpha2Code(from code: String) -> String {
        guard code.count == 3 else { return code }
        return self.geminiAlpha3ToAlpha2[code] ?? code
    }

    // MARK: 探测

    private static func fetchExitInfo(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> (info: ExitRegionCheckReport.ExitInfo, sourceHost: String?)
    {
        if let info = await self.fetchPrimaryIPInfo(fetcher, context: context) {
            return (info, ExitRegionCheckConfig.primaryIPHost)
        }
        let fallbackInfo = await self.fetchFallbackIPInfo(fetcher, context: context)
        if fallbackInfo.ip != nil || fallbackInfo.country != nil {
            return (fallbackInfo, ExitRegionCheckConfig.fallbackIPHost)
        }
        // 双源都没拿到数据：主源被跳过时标注回退源，否则标注实际尝试过的主源。
        if let primaryHost = ExitRegionCheckConfig.primaryIPHost, context.skipHosts.contains(primaryHost) {
            return (.empty, ExitRegionCheckConfig.fallbackIPHost)
        }
        return (.empty, ExitRegionCheckConfig.primaryIPHost)
    }

    private static func fetchPrimaryIPInfo(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> ExitRegionCheckReport.ExitInfo?
    {
        struct Payload: Decodable {
            let status: String?
            let query: String?
            let countryCode: String?
            let city: String?
            let `as`: String?
            let org: String?
            let hosting: Bool?
        }

        guard let url = URL(string: ExitRegionCheckConfig.primaryIPURLString),
              let host = url.host,
              let response = await self.gatedFetch(
                  fetcher,
                  context: context,
                  siteKey: host,
                  host: host,
                  request: URLRequest(url: url)),
              response.statusCode == 200,
              let payload = try? JSONDecoder().decode(Payload.self, from: response.body),
              payload.status == "success"
        else { return nil }
        return ExitRegionCheckReport.ExitInfo(
            ip: payload.query,
            country: payload.countryCode,
            city: payload.city,
            org: payload.as ?? payload.org,
            isHosting: payload.hosting)
    }

    private static func fetchFallbackIPInfo(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> ExitRegionCheckReport.ExitInfo
    {
        struct Payload: Decodable {
            let ip: String?
            let country: String?
            let city: String?
            let org: String?
        }

        guard let url = URL(string: ExitRegionCheckConfig.fallbackIPURLString),
              let host = url.host,
              let response = await self.gatedFetch(
                  fetcher,
                  context: context,
                  siteKey: host,
                  host: host,
                  request: URLRequest(url: url)),
              response.statusCode == 200,
              let payload = try? JSONDecoder().decode(Payload.self, from: response.body)
        else { return .empty }
        return ExitRegionCheckReport.ExitInfo(
            ip: payload.ip,
            country: payload.country,
            city: payload.city,
            org: payload.org,
            isHosting: nil)
    }

    private static func probeChatGPT(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> AIRegionStatus
    {
        guard let url = URL(string: ExitRegionCheckConfig.chatgptTraceURLString),
              let host = url.host else { return .unknown }
        var request = URLRequest(url: url)
        request.setValue(ExitRegionCheckConfig.browserUserAgent, forHTTPHeaderField: "User-Agent")

        guard let response = await self.gatedFetch(
            fetcher, context: context, siteKey: host, host: host, request: request),
            response.statusCode == 200,
            let text = String(data: response.body, encoding: .utf8)
        else { return .unknown }
        return self.chatgptStatus(traceText: text)
    }

    private static func probeClaude(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> (status: AIRegionStatus, challengeRequired: Bool)
    {
        guard let url = URL(string: ExitRegionCheckConfig.claudeEntryURLString),
              let host = url.host else { return (status: .unknown, challengeRequired: false) }
        var request = URLRequest(url: url)
        request.setValue(ExitRegionCheckConfig.browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

        guard let response = await self.gatedFetch(
            fetcher, context: context, siteKey: host, host: host, request: request)
        else { return (status: .unknown, challengeRequired: false) }
        // 只把状态码、正文与最终落点交给判定函数；落点地址与正文片段
        // 不进入报告与日志。
        let body = String(data: response.body, encoding: .utf8)
        return self.claudeStatus(
            landingURL: response.finalURL.absoluteString,
            statusCode: response.statusCode,
            body: body)
    }

    private static func probeGemini(
        _ fetcher: any ExitRegionFetching,
        context: ExitCheckRequestContext) async -> AIRegionStatus
    {
        guard let url = URL(string: ExitRegionCheckConfig.geminiAppURLString),
              let host = url.host else { return .unknown }
        var request = URLRequest(url: url)
        request.setValue(ExitRegionCheckConfig.browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")

        guard let response = await self.gatedFetch(
            fetcher, context: context, siteKey: host, host: host, request: request),
            let html = String(data: response.body, encoding: .utf8)
        else { return .unknown }
        return self.geminiStatus(statusCode: response.statusCode, html: html)
    }

    /// 自定义站点（O2）：经自持连接探测（拿源端口做精确关联），同主机串行，
    /// 探测期间由 `routeCrossChecker` 取 /connections 做辅助交叉印证。
    private static func probeCustomSites(
        sites: [String],
        prober: (any ExitCheckSiteProbing)?,
        proxyPort: Int?,
        context: ExitCheckRequestContext,
        routeCrossChecker: (@Sendable (TunnelProbeEvidence) async -> [String]?)?) async
        -> (results: [ExitCheckSiteResult], chains: [String: [String]])
    {
        guard !sites.isEmpty, let proxyPort, let prober else { return ([], [:]) }

        let gate = context.gate
        let recorder = context.recorder
        let skipHosts = context.skipHosts

        let chainsBox = LockedDict()
        let ordered = sites.enumerated().compactMap { entry -> (
            index: Int,
            urlString: String,
            url: URL,
            host: String)? in
            guard let url = URL(string: entry.element),
                  let host = url.host?.trimmedNonEmpty, !host.isEmpty
            else { return nil }
            return (entry.offset, entry.element, url, host)
        }
        var indexed: [(index: Int, result: ExitCheckSiteResult)] = []

        await withTaskGroup(of: (Int, ExitCheckSiteResult).self) { group in
            for entry in ordered {
                let (index, urlString, url, host) = entry
                group.addTask {
                    if skipHosts.contains(host) {
                        recorder.append(
                            ExitCheckRequestRecord(
                                siteKey: urlString, host: host, startedAt: nil, endedAt: nil, sourcePort: nil))
                        return (index, ExitCheckSiteResult(urlString: urlString, host: host, ip: nil))
                    }

                    let request = ExitCheckSiteRequest(url: url, proxyPort: proxyPort)
                    let started: (outcome: ExitCheckSiteProbeOutcome, startedAt: Date)?
                    do {
                        started = try await gate.perform(host) {
                            () async throws -> (outcome: ExitCheckSiteProbeOutcome, startedAt: Date) in
                            // 排队获准后先响应取消（M5），再开时间窗探测（I-3 同款口径）。
                            try Task.checkCancellation()
                            let startedAt = Date()
                            let outcome = await prober.probe(request) { evidence in
                                guard let routeCrossChecker else { return }
                                await chainsBox.set(siteKey: urlString, chains: routeCrossChecker(evidence))
                            }
                            return (outcome: outcome, startedAt: startedAt)
                        }
                    } catch {
                        started = nil
                    }
                    let outcome = started?.outcome
                        ?? ExitCheckSiteProbeOutcome(kind: .failed, body: nil, sourcePort: nil)
                    let endedAt = Date()
                    recorder.append(
                        ExitCheckRequestRecord(
                            siteKey: urlString,
                            host: host,
                            startedAt: started?.startedAt ?? endedAt,
                            endedAt: endedAt,
                            sourcePort: outcome.sourcePort))
                    let ip: String? = outcome.body.flatMap { ExitCheckSiteResponseParser.ip(from: $0) }
                    return (index, ExitCheckSiteResult(urlString: urlString, host: host, ip: ip))
                }
            }
            for await (index, result) in group {
                indexed.append((index, result))
            }
        }

        let results = indexed.sorted { $0.index < $1.index }.map(\.result)
        return (results, chainsBox.collected)
    }

    private static func chatgptRegionCode(from text: String) -> String? {
        for line in text.components(separatedBy: .newlines) {
            guard line.hasPrefix("loc=") else { continue }
            let value = line.dropFirst(4).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard value.count == 2, value != "XX" else { return nil }
            return value
        }
        return nil
    }
}

// MARK: - 交叉印证证据盒

/// 站点 chains 证据的线程安全收集盒（键＝站点 URL 字符串）。
private final class LockedDict: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [String: [String]] = [:]

    func set(siteKey: String, chains: [String]?) {
        guard let chains else { return }
        self.lock.lock()
        self.stored[siteKey] = chains
        self.lock.unlock()
    }

    var collected: [String: [String]] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.stored
    }
}

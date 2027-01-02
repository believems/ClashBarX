import Foundation
import XCTest
@testable import ClashBar

// MARK: - ExitRegionDecisionTests

/// 件E 判定纯函数：ChatGPT 支持地区清单、Claude 三态落点、Gemini 页面标志。
final class ExitRegionDecisionTests: XCTestCase {
    // MARK: ChatGPT

    func testChatGPTSupportedRegionIsAvailable() {
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "fl=abc\nloc=US\ncolo=LAX\n"),
            .available(region: "US"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=jp\n"),
            .available(region: "JP"))
    }

    /// 支持地区清单的补集＝受限（R8：清单外地区判受限，解析失败才归未知）。
    func testChatGPTUnsupportedRegionIsRestricted() {
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=CN\n"),
            .restricted(region: "CN"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=RU\n"),
            .restricted(region: "RU"))
        XCTAssertEqual(
            ExitRegionCheckService.chatgptStatus(traceText: "loc=HK\n"),
            .restricted(region: "HK"))
    }

    /// 取不到地区码（无 loc 行、占位值、长度不符）一律归「未知」而非「受限」。
    func testChatGPTTraceParsingFailuresAreUnknown() {
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: nil), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: ""), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "fl=abc\ncolo=LAX\n"), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "loc=XX\n"), .unknown)
        XCTAssertEqual(ExitRegionCheckService.chatgptStatus(traceText: "loc=USA\n"), .unknown)
    }

    /// 支持地区清单与 OpenAI 官方支持国家与地区列表一致（2027-01 快照）。
    func testChatGPTSupportedRegionListCoversKnownRegions() {
        let regions = ExitRegionCheckConfig.chatgptSupportedRegions
        for expected in ["US", "GB", "JP", "DE", "TW", "SG", "AF", "AX"] {
            XCTAssertTrue(regions.contains(expected), "支持清单应包含 \(expected)")
        }
        for unexpected in ["CN", "RU", "HK", "MO", "BY", "IR", "KP", "SY", "CU"] {
            XCTAssertFalse(regions.contains(unexpected), "支持清单不应包含 \(unexpected)")
        }
        XCTAssertGreaterThanOrEqual(regions.count, 180)
    }

    // MARK: Claude

    func testClaudeLandingAtHomeIsAvailable() {
        XCTAssertEqual(
            ExitRegionCheckService.claudeStatus(landingURL: "https://claude.ai/"),
            .available(region: nil))
    }

    func testClaudeLandingAtUnavailablePageIsRestricted() {
        XCTAssertEqual(
            ExitRegionCheckService.claudeStatus(
                landingURL: "https://www.anthropic.com/app-unavailable-in-region"),
            .restricted(region: nil))
    }

    /// 其余任何落点（含落点缺失）归「未知」，不判成受限。
    func testClaudeLandingElsewhereOrMissingIsUnknown() {
        XCTAssertEqual(
            ExitRegionCheckService.claudeStatus(landingURL: "https://claude.ai/login"),
            .unknown)
        XCTAssertEqual(
            ExitRegionCheckService.claudeStatus(landingURL: "https://example.com/"),
            .unknown)
        XCTAssertEqual(ExitRegionCheckService.claudeStatus(landingURL: nil), .unknown)
    }

    // MARK: Gemini

    func testGeminiRegionFlagIsAvailable() {
        let html = #"data=[,2,1,200,"USA",45631641,null,true,]"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .available(region: "USA"))
    }

    func testGeminiDenialTextIsRestricted() {
        let html = #"<div>Gemini isn't currently supported in your country</div>"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .restricted(region: nil))
    }

    func testGeminiBlockedThreeLetterRegionIsRestricted() {
        let html = #"data=[,2,1,200,"CHN",45631641,null,true,]"#
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 200, html: html),
            .restricted(region: "CHN"))
    }

    /// 取不到页面标志（空页、非 200）归「未知」，由视图层提示可能触发了 Google 验证。
    func testGeminiUnparseablePageIsUnknown() {
        XCTAssertEqual(ExitRegionCheckService.geminiStatus(statusCode: 200, html: nil), .unknown)
        XCTAssertEqual(ExitRegionCheckService.geminiStatus(statusCode: 200, html: ""), .unknown)
        XCTAssertEqual(
            ExitRegionCheckService.geminiStatus(statusCode: 403, html: "<html>sorry</html>"),
            .unknown)
    }
}

// MARK: - ExitRegionCheckServiceTests

/// 件E 服务主体：网络经协议注入替身驱动，不访问真实网络。
final class ExitRegionCheckServiceTests: XCTestCase {
    /// 任何请求失败：三项 AI 判定与出口信息全部归「未知」（R8 失败不判受限）。
    func testAllFetchFailuresYieldUnknown() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.fail(host: "ipinfo.io")
        fetcher.fail(host: "chatgpt.com")
        fetcher.fail(host: "claude.ai")
        fetcher.fail(host: "gemini.google.com")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.chatgpt, .unknown)
        XCTAssertEqual(report.claude, .unknown)
        XCTAssertEqual(report.gemini, .unknown)
        XCTAssertEqual(report.exitInfo, .empty)
    }

    func testExitInfoParsesIPAPIPayload() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(
                #"{"status":"success","query":"203.0.113.7","countryCode":"US","city":"Los Angeles","as":"AS14061 DigitalOcean","hosting":true}"#
                    .utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(
            report.exitInfo,
            ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: "Los Angeles",
                org: "AS14061 DigitalOcean",
                isHosting: true))
        // 四项探测并行发起，主机顺序不定；主源成功时不得请求回退源。
        XCTAssertFalse(fetcher.requestedHosts.contains("ipinfo.io"))
    }

    /// ip-api 失败时回退 ipinfo.io；ipinfo 无机房字段。
    func testExitInfoFallsBackToIPInfoWhenPrimaryFails() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.route(
            host: "ipinfo.io",
            body: Data(#"{"ip":"198.51.100.9","country":"SG","city":"Singapore","org":"AS9 Example Corp"}"#.utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(
            report.exitInfo,
            ExitRegionCheckReport.ExitInfo(
                ip: "198.51.100.9",
                country: "SG",
                city: "Singapore",
                org: "AS9 Example Corp",
                isHosting: nil))
        XCTAssertEqual(fetcher.requestedHosts.filter { $0 == "ipinfo.io" }.count, 1, "主源失败后应恰好回退一次")
    }

    func testExitInfoIsEmptyWhenBothProvidersFail() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.fail(host: "ipinfo.io")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.exitInfo, .empty)
    }

    /// ChatGPT 与 Claude 判定接通服务主体（含受限与未知路径）。
    func testServiceYieldsChatGPTAndClaudeStatuses() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(host: "chatgpt.com", body: Data("loc=CN\n".utf8))
        fetcher.route(host: "claude.ai", body: Data("<html></html>".utf8), finalURL: "https://claude.ai/")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.chatgpt, .restricted(region: "CN"))
        XCTAssertEqual(report.claude, .available(region: nil))
    }

    /// 无可用本地代理端口：整项置为「未知」，不发起任何请求。
    func testNoLocalPortYieldsAllUnknownReport() {
        let report = ExitRegionCheckReport.allUnknown()
        XCTAssertEqual(report.chatgpt, .unknown)
        XCTAssertEqual(report.claude, .unknown)
        XCTAssertEqual(report.gemini, .unknown)
        XCTAssertEqual(report.exitInfo, .empty)
    }

    /// 结果复制文本生成：出口信息、三项 AI 状态与时间戳全部进入文本。
    func testCopyableTextContainsAllFields() {
        let report = ExitRegionCheckReport(
            exitInfo: ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: "Los Angeles",
                org: "AS14061 DigitalOcean",
                isHosting: true),
            chatgpt: .available(region: "US"),
            claude: .restricted(region: nil),
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000))

        let text = report.copyableText(t: { $0 }, timestamp: "T0")

        XCTAssertTrue(text.contains("203.0.113.7"))
        XCTAssertTrue(text.contains("US · Los Angeles"))
        XCTAssertTrue(text.contains("AS14061 DigitalOcean"))
        XCTAssertTrue(text.contains("ui.exit_region.label.ip"))
        XCTAssertTrue(text.contains("ui.exit_region.label.hosting"))
        XCTAssertTrue(text.contains("ui.exit_region.hosting.yes"))
        XCTAssertTrue(text.contains("ui.exit_region.label.chatgpt"))
        XCTAssertTrue(text.contains("ui.exit_region.status.available"))
        XCTAssertTrue(text.contains("ui.exit_region.label.claude"))
        XCTAssertTrue(text.contains("ui.exit_region.status.restricted"))
        XCTAssertTrue(text.contains("ui.exit_region.label.gemini"))
        XCTAssertTrue(text.contains("ui.exit_region.status.unknown"))
        XCTAssertTrue(text.contains("ui.exit_region.gemini.hint"))
        XCTAssertTrue(text.contains("T0"))
    }

    /// 复制文本的地区锁定阻断行：被阻断主机的未知行改显「已被地区锁定阻断」，
    /// 其余行不受影响。
    func testCopyableTextMarksRegionLockedHosts() {
        let chatgptHost = ExitRegionCheckConfig.chatgptHost ?? ""
        let report = ExitRegionCheckReport(
            exitInfo: ExitRegionCheckReport.ExitInfo(
                ip: "203.0.113.7",
                country: "US",
                city: nil,
                org: "AS64512 Example",
                isHosting: false),
            chatgpt: .unknown,
            claude: .available(region: "US"),
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000))

        let text = report.copyableText(
            t: { $0 },
            timestamp: "T0",
            regionLockedHosts: [chatgptHost])

        XCTAssertTrue(text.contains("ui.exit_region.status.region_locked"), "阻断行应改显阻断文案")
        XCTAssertTrue(text.contains("ui.exit_region.status.available"), "有结论的行不受影响")
        // 出口信息各行有值（不贡献 unknown）；仅未入集合的 gemini 行保持未知文案。
        XCTAssertEqual(
            text.components(separatedBy: "ui.exit_region.status.unknown").count - 1, 1,
            "仅未入集合的 gemini 行保持未知文案")
    }

    /// Gemini 跳转地址携带的出口 IP 不得出现在报告任何输出文本里（出口信息自身的 IP 允许展示）。
    func testGeminiRedirectAddressIPNeverAppearsInOutputs() async {
        let fetcher = StubExitRegionFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"198.51.100.1","countryCode":"US"}"#.utf8))
        // 模拟 Gemini 反复跳转后落在带出口 IP 的地址且页面无地区标志。
        fetcher.route(
            host: "gemini.google.com",
            body: Data("<html>consent</html>".utf8),
            finalURL: "https://gemini.google.com/unavailable?ip=203.0.113.99")

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.gemini, .unknown)
        let text = report.copyableText(t: { $0 }, timestamp: "T0")
        XCTAssertTrue(text.contains("198.51.100.1"), "出口信息 IP 应允许展示")
        XCTAssertFalse(text.contains("203.0.113.99"), "Gemini 跳转地址里的出口 IP 不得外泄")
        if case .available = report.gemini { XCTFail("Gemini 应归未知") }
        if case let .restricted(payload) = report
            .gemini { XCTFail("Gemini 应归未知，实际受限载荷：\(String(describing: payload))") }
    }
}

// MARK: - ExitRegionEntryTests

/// 入口判定：仅本机且有本地端口时才发起检测。
final class ExitRegionEntryTests: XCTestCase {
    func testResolveActionRequiresLocalPort() {
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: true, isRemoteTarget: false),
            .run)
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: false, isRemoteTarget: false),
            .unavailableNoLocalPort)
    }

    /// 远程目标下不可用（检测的是本机出口）。
    func testResolveActionRejectsRemoteTarget() {
        XCTAssertEqual(
            ExitRegionCheckEntry.resolveAction(hasLocalPort: true, isRemoteTarget: true),
            .unavailableRemoteTarget)
    }
}

// MARK: - ExitRegionEmptyStateTests

/// B40：无报告分支的占位判定——首次检测（无报告）＋检测中必须用「正在检测中…」
/// 占位 key 且 isChecking 语义为真（视图据此取三级色），不得停留在「尚未检测」提示；
/// 非检测中保持原文；有报告或远程不显示。
final class ExitRegionEmptyStateTests: XCTestCase {
    func testNoReportWhileCheckingUsesCheckingPlaceholder() {
        let display = ExitRegionEmptyState.display(hasReport: false, isChecking: true, isRemoteTarget: false)
        XCTAssertEqual(display, ExitRegionEmptyState.Display(key: "ui.exit_region.checking", isChecking: true))
        XCTAssertEqual(display?.isChecking, true, "检测中语义须随值返回，视图取色不比对 key 字符串")
    }

    func testNoReportIdleKeepsEmptyPrompt() {
        let display = ExitRegionEmptyState.display(hasReport: false, isChecking: false, isRemoteTarget: false)
        XCTAssertEqual(display, ExitRegionEmptyState.Display(key: "ui.exit_region.empty", isChecking: false))
        XCTAssertEqual(display?.isChecking, false)
    }

    func testReportOrRemoteSuppressesEmptyState() {
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: true, isChecking: true, isRemoteTarget: false))
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: false, isChecking: true, isRemoteTarget: true))
        XCTAssertNil(
            ExitRegionEmptyState.display(hasReport: false, isChecking: false, isRemoteTarget: true))
    }
}

// MARK: - URLSessionExitRegionFetcherTests

/// URLSession 实现层：跳转次数限制（Gemini 反复跳转场景），经 URLProtocol 桩驱动。
final class URLSessionExitRegionFetcherTests: XCTestCase {
    /// 跳转次数超限必须抛错（上层归「未知」），不得无限跟随。
    func testFetchThrowsWhenRedirectChainExceedsLimit() async throws {
        RedirectChainStubProtocol.configure(hopLimit: 20)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectChainStubProtocol.self]
        let fetcher = URLSessionExitRegionFetcher(configuration: configuration)

        let request = try URLRequest(url: XCTUnwrap(URL(string: "https://gemini.google.com/hop1")))
        do {
            _ = try await fetcher.fetch(request, redirectLimit: 2)
            XCTFail("跳转链超过限制应抛错")
        } catch {
            XCTAssertTrue(error is ExitRegionFetchError, "应抛 ExitRegionFetchError，实际 \(error)")
        }
    }
}

// MARK: - Stubs

/// 按主机路由的内存替身：记录请求顺序，按配置返回响应或抛错。
private final class StubExitRegionFetcher: ExitRegionFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: ExitRegionFetchResponse] = [:]
    private var failures: Set<String> = []
    private var requested: [String] = []

    func route(host: String, body: Data, finalURL: String) {
        let response = ExitRegionFetchResponse(
            statusCode: 200,
            body: body,
            finalURL: URL(string: finalURL)!)
        self.lock.withLock { self.responses[host] = response }
    }

    func route(host: String, body: Data) {
        self.route(host: host, body: body, finalURL: "https://\(host)/")
    }

    func fail(host: String) {
        self.lock.withLock { _ = self.failures.insert(host) }
    }

    var requestedHosts: [String] {
        self.lock.withLock { self.requested }
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        guard let host = request.url?.host else { throw URLError(.badURL) }
        return try self.lock.withLock {
            self.requested.append(host)
            if self.failures.contains(host) { throw URLError(.notConnectedToInternet) }
            if let response = self.responses[host] { return response }
            throw URLError(.notConnectedToInternet)
        }
    }
}

/// 对 gemini.google.com 逐跳 302 的重定向链桩；其余主机返回 404。
private final class RedirectChainStubProtocol: URLProtocol {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var hopLimit = 20

    static func configure(hopLimit: Int) {
        self.lock.withLock { Self.hopLimit = hopLimit }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let hopLimit = Self.lock.withLock { Self.hopLimit }

        if url.host == "gemini.google.com", let number = Int(url.lastPathComponent.dropFirst(3)),
           number <= hopLimit
        {
            let next = URL(string: "https://gemini.google.com/hop\(number + 1)")!
            let response = HTTPURLResponse(
                url: url, statusCode: 302, httpVersion: "HTTP/1.1",
                headerFields: ["Location": next.absoluteString])!
            client.urlProtocol(self, wasRedirectedTo: URLRequest(url: next), redirectResponse: response)
            client.urlProtocolDidFinishLoading(self)
            return
        }

        let response = HTTPURLResponse(
            url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: ["Content-Length": "0"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

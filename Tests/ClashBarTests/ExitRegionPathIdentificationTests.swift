import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O：服务级路径识别——请求记录（源端口／时间窗输入）、跳过主机不再请求、
/// 自定义站点探测与交叉印证、同主机串行。网络全部经替身驱动，不访问真实网络。
final class ExitRegionPathIdentificationTests: XCTestCase {
    private func recordHosts(_ records: [ExitCheckRequestRecord]) -> [String] {
        records.map(\.host)
    }

    /// 内置四路探测都登记请求记录（主源成功时不请求回退源），记录带起止时间、无源端口。
    func testRecordsBuiltInRequestWindows() async {
        let fetcher = PathScriptedFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7","countryCode":"US"}"#.utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(
            Set(self.recordHosts(report.requestRecords)),
            ["ip-api.com", "chatgpt.com", "claude.ai", "gemini.google.com"])
        for record in report.requestRecords {
            XCTAssertNotNil(record.startedAt, "\(record.host) 应有请求开始时间")
            XCTAssertNotNil(record.endedAt)
            XCTAssertNil(record.sourcePort)
        }
        XCTAssertEqual(report.exitInfoSourceHost, "ip-api.com")
        XCTAssertFalse(fetcher.requestedHosts.contains("ipinfo.io"), "主源成功不得请求回退源")
        XCTAssertTrue(report.customSiteResults.isEmpty)
    }

    /// 主源失败回退：来源主机为回退源，两源都有请求记录。
    func testRecordsFallbackSourceHost() async {
        let fetcher = PathScriptedFetcher()
        fetcher.fail(host: "ip-api.com")
        fetcher.route(
            host: "ipinfo.io",
            body: Data(#"{"ip":"198.51.100.9","country":"SG"}"#.utf8))

        let report = await ExitRegionCheckService.run(fetcher: fetcher)

        XCTAssertEqual(report.exitInfoSourceHost, "ipinfo.io")
        XCTAssertEqual(Set(self.recordHosts(report.requestRecords)).count, 5)
        XCTAssertEqual(fetcher.requestedHosts.filter { $0 == "ipinfo.io" }.count, 1)
    }

    /// 跳过主机（此前判「已拒绝」）：不发起请求，记录 startedAt＝nil（关联时归「已拒绝」）。
    func testSkippedHostsAreNotRequested() async throws {
        let fetcher = PathScriptedFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))

        let report = await ExitRegionCheckService.run(
            fetcher: fetcher,
            skipHosts: ["chatgpt.com", "claude.ai"])

        XCTAssertFalse(fetcher.requestedHosts.contains("chatgpt.com"))
        XCTAssertFalse(fetcher.requestedHosts.contains("claude.ai"))
        XCTAssertEqual(report.chatgpt, .unknown)
        XCTAssertEqual(report.claude, .unknown)
        let chatgptRecord = report.requestRecords.first { $0.host == "chatgpt.com" }
        XCTAssertNotNil(chatgptRecord)
        XCTAssertNil(chatgptRecord?.startedAt)
        XCTAssertNil(chatgptRecord?.endedAt)
        XCTAssertEqual(
            try ExitRouteCorrelator.resolve(records: [XCTUnwrap(chatgptRecord)], lines: [])["chatgpt.com"],
            .rejected)
    }

    /// 自定义站点：自持连接带源端口的记录＋三形态解析（此处纯文本 IP）。
    func testCustomSiteProbedWithSourcePortRecord() async {
        let fetcher = PathScriptedFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))
        let prober = PathScriptedSiteProber()
        prober.route(
            host: "echo.test",
            outcome: ExitCheckSiteProbeOutcome(
                kind: .responded(statusCode: 200),
                body: Data("198.51.100.9".utf8),
                sourcePort: 55555))

        let report = await ExitRegionCheckService.run(
            fetcher: fetcher,
            customSites: ["https://echo.test/ip"],
            siteProber: prober,
            proxyPort: 7890)

        XCTAssertEqual(report.customSiteResults.count, 1)
        XCTAssertEqual(report.customSiteResults[0].host, "echo.test")
        XCTAssertEqual(report.customSiteResults[0].ip, "198.51.100.9")
        let record = report.requestRecords.first { $0.siteKey == "https://echo.test/ip" }
        XCTAssertEqual(record?.sourcePort, 55555)
        XCTAssertEqual(record?.host, "echo.test")
    }

    /// 自定义站点重定向：不跟随、不产出 IP，但请求记录仍在（路径仍可关联）。
    func testCustomSiteRedirectYieldsNoIP() async {
        let fetcher = PathScriptedFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))
        let prober = PathScriptedSiteProber()
        prober.route(
            host: "echo.test",
            outcome: ExitCheckSiteProbeOutcome(kind: .redirected(statusCode: 302), body: nil, sourcePort: 55556))

        let report = await ExitRegionCheckService.run(
            fetcher: fetcher,
            customSites: ["https://echo.test/ip"],
            siteProber: prober,
            proxyPort: 7890)

        XCTAssertEqual(report.customSiteResults[0].ip, nil)
        XCTAssertEqual(report.requestRecords.first { $0.siteKey == "https://echo.test/ip" }?.sourcePort, 55556)
    }

    /// 交叉印证通道：探测期间取到的 chains 进入报告（键＝站点 URL 字符串）。
    func testCustomSiteCrossCheckerChainsCollected() async {
        let fetcher = PathScriptedFetcher()
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))
        let prober = PathScriptedSiteProber()

        let report = await ExitRegionCheckService.run(
            fetcher: fetcher,
            customSites: ["https://echo.test/ip"],
            siteProber: prober,
            proxyPort: 7890,
            routeCrossChecker: { _ in ["MockNode", "PROXY"] })

        XCTAssertEqual(report.routeChainsEvidence["https://echo.test/ip"], ["MockNode", "PROXY"])
    }

    /// 同一主机同时只允许一个在途检测请求：自定义站点与内置主源同主机时串行。
    func testSameHostRequestsAreSerialized() async {
        let tracker = HostConcurrencyTracker()
        let fetcher = PathScriptedFetcher(tracker: tracker)
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))
        let prober = PathScriptedSiteProber(tracker: tracker)
        prober.route(
            host: "ip-api.com",
            outcome: ExitCheckSiteProbeOutcome(
                kind: .responded(statusCode: 200),
                body: Data("198.51.100.9".utf8),
                sourcePort: 55555))

        _ = await ExitRegionCheckService.run(
            fetcher: fetcher,
            customSites: ["https://ip-api.com/custom"],
            siteProber: prober,
            proxyPort: 7890)

        XCTAssertEqual(tracker.maxInFlight(for: "ip-api.com"), 1, "同主机并发在途请求必须为 1")
        XCTAssertEqual(fetcher.requestedHosts.filter { $0 == "ip-api.com" }.count, 1)
    }

    /// I-3：时间窗起点贴请求而非排队——同主机先行长请求（300ms）排队后，
    /// 自定义站点记录的 startedAt 不早于先行请求释放前 50ms。
    func testWindowStartExcludesQueueWait() async throws {
        let fetcher = PathScriptedFetcher(tracker: HostConcurrencyTracker())
        fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7"}"#.utf8))
        fetcher.setDelay(host: "ip-api.com", nanoseconds: 300_000_000)
        let prober = PathScriptedSiteProber()
        prober.route(
            host: "ip-api.com",
            outcome: ExitCheckSiteProbeOutcome(
                kind: .responded(statusCode: 200),
                body: Data("198.51.100.9".utf8),
                sourcePort: 55555))

        let report = await ExitRegionCheckService.run(
            fetcher: fetcher,
            customSites: ["https://ip-api.com/custom"],
            siteProber: prober,
            proxyPort: 7890)

        let record = try XCTUnwrap(report.requestRecords.first { $0.siteKey == "https://ip-api.com/custom" })
        let enter = try XCTUnwrap(fetcher.enterTimestamp(for: "ip-api.com"))
        let exit = try XCTUnwrap(fetcher.exitTimestamp(for: "ip-api.com"))
        XCTAssertGreaterThanOrEqual(exit.timeIntervalSince(enter), 0.25, "先行请求应至少占用 250ms 形成排队")
        XCTAssertGreaterThanOrEqual(
            record.startedAt?.timeIntervalSince(exit) ?? -1, -0.05,
            "排队后的时间窗起点不得早于占用释放前 50ms")
    }

    /// 关联回填后报告的 routePaths 驱动复制文本中的路径行。
    func testCopyableTextIncludesRouteRows() {
        var report = ExitRegionCheckReport(
            exitInfo: .empty,
            chatgpt: .unknown,
            claude: .unknown,
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 1000))
        report.exitInfoSourceHost = "ip-api.com"
        report.routePaths = [
            "ip-api.com": .proxied(group: "PROXY", node: "MockNode"),
            "claude.ai": .rejected,
            "https://echo.test/ip": .direct,
        ]
        report.customSiteResults = [ExitCheckSiteResult(
            urlString: "https://echo.test/ip",
            host: "echo.test",
            ip: "198.51.100.9")]

        let text = report.copyableText(t: { $0 }, timestamp: "T0")

        XCTAssertTrue(text.contains("claude.ai: ui.exit_region.route.rejected"))
        XCTAssertTrue(text.contains("ip-api.com: ui.exit_region.route.proxiedPROXY[MockNode]"))
        XCTAssertTrue(text.contains("echo.test: 198.51.100.9 (ui.exit_region.route.direct)"))
    }
}

// MARK: - 替身

/// 按主机路由的取数替身：记录请求顺序，可选跟踪同主机并发在途。
private final class PathScriptedFetcher: ExitRegionFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: Data] = [:]
    private var failures: Set<String> = []
    private var requested: [String] = []
    private let tracker: HostConcurrencyTracker?
    /// 每次请求注入的延时（串行化验证用）。
    private let perRequestDelay: UInt64
    /// 按主机覆盖延时（I-3 排队验证用：长占用同一主机的先行请求）。
    private var perHostDelay: [String: UInt64] = [:]
    /// 请求实际发起／返回的时刻（I-3：窗口起点应贴请求而非排队）。
    private var enterTimestamps: [String: Date] = [:]
    private var exitTimestamps: [String: Date] = [:]

    init(tracker: HostConcurrencyTracker? = nil, perRequestDelayNanoseconds: UInt64 = 50_000_000) {
        self.tracker = tracker
        self.perRequestDelay = perRequestDelayNanoseconds
    }

    func setDelay(host: String, nanoseconds: UInt64) {
        self.lock.lock()
        self.perHostDelay[host] = nanoseconds
        self.lock.unlock()
    }

    func enterTimestamp(for host: String) -> Date? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.enterTimestamps[host]
    }

    func exitTimestamp(for host: String) -> Date? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.exitTimestamps[host]
    }

    func route(host: String, body: Data) {
        self.lock.lock()
        self.responses[host] = body
        self.lock.unlock()
    }

    func fail(host: String) {
        self.lock.lock()
        _ = self.failures.insert(host)
        self.lock.unlock()
    }

    var requestedHosts: [String] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.requested
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        guard let host = request.url?.host else { throw URLError(.badURL) }
        let (shouldFail, body, delay): (Bool, Data?, UInt64) = self.lock.withLock {
            self.requested.append(host)
            self.enterTimestamps[host] = Date()
            return (self.failures.contains(host), self.responses[host], self.perHostDelay[host] ?? self.perRequestDelay)
        }

        self.tracker?.enter(host: host)
        defer { self.tracker?.exit(host: host) }
        try? await Task.sleep(nanoseconds: delay)
        self.lock.withLock {
            self.exitTimestamps[host] = Date()
        }

        if shouldFail { throw URLError(.notConnectedToInternet) }
        guard let body else { throw URLError(.notConnectedToInternet) }
        return ExitRegionFetchResponse(
            statusCode: 200,
            body: body,
            finalURL: URL(string: "https://\(host)/")!)
    }
}

/// 站点探测器替身：按主机回放结果，可选跟踪并发与触发交叉印证。
private struct PathScriptedSiteProber: ExitCheckSiteProbing {
    private final class Store: @unchecked Sendable {
        let lock = NSLock()
        var outcomes: [String: ExitCheckSiteProbeOutcome] = [:]
        let tracker: HostConcurrencyTracker?
        let perRequestDelay: UInt64

        init(tracker: HostConcurrencyTracker?, perRequestDelay: UInt64) {
            self.tracker = tracker
            self.perRequestDelay = perRequestDelay
        }
    }

    private let store: Store

    init(tracker: HostConcurrencyTracker? = nil, perRequestDelayNanoseconds: UInt64 = 50_000_000) {
        self.store = Store(tracker: tracker, perRequestDelay: perRequestDelayNanoseconds)
    }

    func route(host: String, outcome: ExitCheckSiteProbeOutcome) {
        self.store.lock.lock()
        self.store.outcomes[host] = outcome
        self.store.lock.unlock()
    }

    func probe(
        _ request: ExitCheckSiteRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> ExitCheckSiteProbeOutcome
    {
        let host = request.url.host ?? ""
        let outcome: ExitCheckSiteProbeOutcome = self.store.lock.withLock {
            self.store.outcomes[host]
                ?? ExitCheckSiteProbeOutcome(kind: .failed, body: nil, sourcePort: nil)
        }

        self.store.tracker?.enter(host: host)
        defer { self.store.tracker?.exit(host: host) }
        try? await Task.sleep(nanoseconds: self.store.perRequestDelay)

        await duringTunnel(
            TunnelProbeEvidence(
                sourceAddress: "127.0.0.1",
                sourcePort: outcome.sourcePort ?? 0,
                targetHost: host,
                targetPort: 443,
                network: "tcp"))
        return outcome
    }
}

/// 同主机并发在途计数（跨 fetcher 与 site prober 共享）。
private final class HostConcurrencyTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var inFlight: [String: Int] = [:]
    private var peak: [String: Int] = [:]

    func enter(host: String) {
        self.lock.lock()
        let current = self.inFlight[host, default: 0] + 1
        self.inFlight[host] = current
        self.peak[host] = max(self.peak[host, default: 0], current)
        self.lock.unlock()
    }

    func exit(host: String) {
        self.lock.lock()
        self.inFlight[host] = max(0, (self.inFlight[host] ?? 1) - 1)
        self.lock.unlock()
    }

    func maxInFlight(for host: String) -> Int {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.peak[host, default: 0]
    }
}

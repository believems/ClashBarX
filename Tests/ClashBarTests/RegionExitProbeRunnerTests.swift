import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L2.2 第 4～5 条：逐节点出口核验——地址族与公网校验、判定（v4 合格＋v6
/// 未知→未知；异国→不合格；仅 v4 模式标注）、回显释义、限流退避与预算停止、批次
/// 覆盖全部节点且不跳过第 65 个、并发不超过 4、取消后无残留、等价性不可证不发请求。
final class RegionExitProbeRunnerTests: XCTestCase {
    private var stub: StubNodeFetcher!
    private let fixedCredential = RegionProbeCredential(username: "fixeduser", password: "fixedpass")

    override func setUp() {
        super.setUp()
        self.stub = StubNodeFetcher()
    }

    override func tearDown() {
        self.stub = nil
        super.tearDown()
    }

    // MARK: - 地址族与公网校验（纯函数）

    func testAddressValidatorFamilies() {
        XCTAssertEqual(RegionProbeAddressValidator.parsePublicIPv4("8.8.8.8"), "8.8.8.8")
        XCTAssertEqual(RegionProbeAddressValidator.parsePublicIPv4("1.2.3.4"), "1.2.3.4")
        // 私网／回环／CGNAT／链路本地／组播／文档段均非有效公网地址。
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("10.1.2.3"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("192.168.1.5"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("172.16.0.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("127.0.0.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("100.64.0.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("169.254.1.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("224.0.0.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("203.0.113.1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("2606:4700::1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv4("not-an-ip"))

        XCTAssertEqual(RegionProbeAddressValidator.parsePublicIPv6("2606:4700:6810::1"), "2606:4700:6810::1")
        XCTAssertEqual(RegionProbeAddressValidator.parsePublicIPv6("2620:0:2d0:200::7"), "2620:0:2d0:200::7")
        // 非全局单播：回环／链路本地／ULA／v4 映射／文档段。
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("::1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("fe80::1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("fd00::1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("::ffff:8.8.8.8"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("2001:db8::1"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("8.8.8.8"))
        XCTAssertNil(RegionProbeAddressValidator.parsePublicIPv6("not-an-ip"))

        XCTAssertTrue(RegionProbeAddressValidator.isIPv6Literal("::1"))
        XCTAssertTrue(RegionProbeAddressValidator.isIPv4Literal("8.8.8.8"))
    }

    // MARK: - 判定（纯函数）

    func testJudgmentCombinesFamilies() {
        let v4Same = RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US"))
        let v6Same = RegionNodeFamilyEvidence(family: .ipv6, state: .sameCountry(country: "US"))
        let v6Unknown = RegionNodeFamilyEvidence(family: .ipv6, state: .unknown(.timedOut))
        let v4Different = RegionNodeFamilyEvidence(family: .ipv4, state: .differentCountry(country: "JP"))
        let v6Different = RegionNodeFamilyEvidence(family: .ipv6, state: .differentCountry(country: "JP"))

        // 双栈同国 → 合格。
        XCTAssertEqual(
            RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: v6Same, ipv6Enabled: true).status,
            .qualified)
        // v4 合格＋v6 未知 → 未知（v6 未知不冒充通过）。
        XCTAssertEqual(
            RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: v6Unknown, ipv6Enabled: true).status,
            .unknown)
        // 异国（任一族）→ 不合格。
        XCTAssertEqual(
            RegionExitProbeJudgment.verdict(ipv4: v4Different, ipv6: v6Same, ipv6Enabled: true).status,
            .unqualified)
        XCTAssertEqual(
            RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: v6Different, ipv6Enabled: true).status,
            .unqualified)
        // 证据缺失 → 未知。
        XCTAssertEqual(RegionExitProbeJudgment.verdict(ipv4: nil, ipv6: v6Same, ipv6Enabled: true).status, .unknown)
        XCTAssertEqual(RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: nil, ipv6Enabled: true).status, .unknown)
        // 仅 v4 模式：v4 同国 → 合格＋仅核验 IPv4 标注。
        let ipv4Only = RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: nil, ipv6Enabled: false)
        XCTAssertEqual(ipv4Only.status, .qualified)
        XCTAssertTrue(ipv4Only.ipv4Only)
        XCTAssertEqual(
            RegionExitProbeJudgment.verdict(ipv4: v4Different, ipv6: v6Different, ipv6Enabled: false).status,
            .unqualified)
        XCTAssertEqual(RegionExitProbeJudgment.verdict(ipv4: nil, ipv6: nil, ipv6Enabled: false).status, .unknown)
        // 双栈合格不标注仅 v4。
        XCTAssertFalse(RegionExitProbeJudgment.verdict(ipv4: v4Same, ipv6: v6Same, ipv6Enabled: true).ipv4Only)
    }

    // MARK: - 回显与地区释义（纯函数）

    func testInterpretEchoResponse() {
        let v4OK = Self.response(status: 200, body: "8.8.8.8\n")
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(v4OK, family: .ipv4),
            .address("8.8.8.8"))
        // 错误地址族：v4 专用回显返回 IPv6。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 200, body: "2606:4700::1\n"), family: .ipv4),
            .failed(.wrongAddressFamily))
        // 非公网地址＝无效响应。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 200, body: "192.168.1.5\n"), family: .ipv4),
            .failed(.invalidResponse))
        // 空响应体。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 200, body: "\n"), family: .ipv4),
            .failed(.noResponse))
        // 限流走 nil（退避重试路径）。
        XCTAssertNil(RegionNodeProber.interpretEchoResponse(Self.response(status: 429, body: ""), family: .ipv4))
        // 认证失败／服务冲突／无效状态。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 403, body: ""), family: .ipv4),
            .failed(.authFailed))
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 502, body: ""), family: .ipv4),
            .failed(.serviceConflict))
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 302, body: ""), family: .ipv4),
            .failed(.invalidResponse))
        // 转向明文＝重定向异常（禁止明文目标）。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(
                Self.response(status: 200, body: "8.8.8.8\n", finalURL: "http://ipv4.icanhazip.com/"),
                family: .ipv4),
            .failed(.redirectAnomaly))
        // v6 侧对称。
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(
                Self.response(status: 200, body: "2606:4700::6810\n"),
                family: .ipv6),
            .address("2606:4700::6810"))
        XCTAssertEqual(
            RegionNodeProber.interpretEchoResponse(Self.response(status: 200, body: "8.8.8.8\n"), family: .ipv6),
            .failed(.wrongAddressFamily))
    }

    func testInterpretCountryResponse() {
        let ok = Self.response(status: 200, body: #"{"ip":"8.8.8.8","country":"US","city":"LA"}"#)
        XCTAssertEqual(RegionNodeProber.interpretCountryResponse(ok), .country("US"))
        XCTAssertNil(RegionNodeProber.interpretCountryResponse(Self.response(status: 429, body: "")))
        XCTAssertEqual(
            RegionNodeProber.interpretCountryResponse(Self.response(status: 200, body: #"{"country":"usa"}"#)),
            .failed(.invalidResponse))
        XCTAssertEqual(
            RegionNodeProber.interpretCountryResponse(Self.response(status: 200, body: "not-json")),
            .failed(.invalidResponse))
        XCTAssertEqual(
            RegionNodeProber.interpretCountryResponse(Self.response(status: 200, body: #"{}"#)),
            .failed(.invalidResponse))
        XCTAssertEqual(
            RegionNodeProber.interpretCountryResponse(Self.response(status: 403, body: "")),
            .failed(.authFailed))
    }

    func testRetryAfterSecondsParsing() {
        XCTAssertEqual(RegionNodeProber.retryAfterSeconds(from: ["Retry-After": "7"]), 7)
        XCTAssertEqual(RegionNodeProber.retryAfterSeconds(from: ["retry-after": " 12 "]), 12)
        XCTAssertNil(RegionNodeProber.retryAfterSeconds(from: ["Content-Type": "text/plain"]))
        XCTAssertNil(RegionNodeProber.retryAfterSeconds(from: ["Retry-After": "soon"]))
    }

    /// Retry-After 的 HTTP-date 形态（相对 now 折算；过去时间折为 0）。
    func testRetryAfterHTTPDateParsing() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-01T12:00:00Z"))
        XCTAssertEqual(
            RegionNodeProber.retryAfterSeconds(
                from: ["Retry-After": "Fri, 01 Jan 2027 12:00:07 GMT"],
                now: now),
            7)
        XCTAssertEqual(
            RegionNodeProber.retryAfterSeconds(
                from: ["Retry-After": "Fri, 01 Jan 2027 11:59:50 GMT"],
                now: now),
            0, "过去时间＝立即重试")
        XCTAssertNil(
            RegionNodeProber.retryAfterSeconds(
                from: ["Retry-After": "not-a-date"],
                now: now))
    }

    /// M-5：探测取数器拒绝跳向明文——rejectInsecureRedirects 开启时跳 http 即
    /// insecureRedirect；关闭时维持件E 既有跟随行为。
    func testFetcherRejectsInsecureRedirectWhenEnabled() async throws {
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: 2,
            timeoutIntervalForResource: 4))
        configuration.protocolClasses = [InsecureRedirectStubProtocol.self]
        do {
            _ = try await URLSessionExitRegionFetcher(
                configuration: configuration,
                rejectInsecureRedirects: true)
                .fetch(URLRequest(url: XCTUnwrap(URL(string: "https://redirect.test/"))), redirectLimit: 2)
            XCTFail("expected insecureRedirect")
        } catch let error as ExitRegionFetchError {
            XCTAssertEqual(error, .insecureRedirect)
        }
        // 开关关闭（件E 既有行为）：跟随跳转到明文目标。
        let followed = try await URLSessionExitRegionFetcher(
            configuration: configuration)
            .fetch(URLRequest(url: XCTUnwrap(URL(string: "https://redirect.test/"))), redirectLimit: 2)
        XCTAssertEqual(followed.statusCode, 200)
        XCTAssertEqual(followed.finalURL.absoluteString, "http://insecure.example/")
    }

    /// 生产取数器取消归因：URLError.cancelled → .cancelled（M-11）。
    func testProberCancelledURLErrorMapsToCancelled() async {
        self.stub.cancel(url: "https://ipv4.icanhazip.com")
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .unknown)
        if case .unknown(.cancelled) = outcome.ipv4Evidence?.state {} else {
            XCTFail("expected cancelled, got \(String(describing: outcome.ipv4Evidence))")
        }
    }

    /// Min-3：跳向明文（insecureRedirect）与跳转超限同归 redirectAnomaly。
    func testProberInsecureRedirectMapsToRedirectAnomaly() async {
        self.stub.insecureRedirect(url: "https://ipv4.icanhazip.com")
        let outcome = await self.probe(ipv6Enabled: false)
        XCTAssertEqual(outcome.status, .unknown)
        if case .unknown(.redirectAnomaly) = outcome.ipv4Evidence?.state {} else {
            XCTFail("expected redirectAnomaly, got \(String(describing: outcome.ipv4Evidence))")
        }
    }

    // MARK: - 单节点核验（替身取数器）

    /// 双栈同国：v4 与 v6 分别请求各自的专用回显（不得把双栈服务一次响应当两族证明）。
    func testProberQualifiedBothFamiliesUsesDistinctHosts() async {
        self.routeQualifiedPath()
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .qualified)
        XCTAssertFalse(outcome.ipv4Only)
        let hosts = Set(self.stub.requestedURLs.compactMap { URL(string: $0)?.host })
        XCTAssertTrue(hosts.contains("ipv4.icanhazip.com"))
        XCTAssertTrue(hosts.contains("ipv6.icanhazip.com"))
        XCTAssertTrue(hosts.contains("ipinfo.io"))
        // 端口提示回写。
        XCTAssertEqual(outcome.port, 17920)
    }

    /// v4 合格＋v6 未知 → 未知（v6 未知不冒充通过）。
    func testProberV4QualifiedV6UnknownIsUnknown() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .unknown)
        // B39①：未路由 URL 抛 URLError(.notConnectedToInternet)＝连接类失败，
        // 归 connectionFailed（旧实现笼统归 noResponse；noResponse 只表示空响应体）。
        if case let .unknown(reason) = outcome.ipv6Evidence?.state {
            XCTAssertEqual(reason, .connectionFailed)
        } else {
            XCTFail("v6 evidence should be unknown, got \(String(describing: outcome.ipv6Evidence))")
        }
    }

    /// 异国 → 不合格（v6 侧异国同样不合格）。
    func testProberV6DifferentCountryIsUnqualified() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.route(url: "https://ipv6.icanhazip.com", body: "2606:4700:6810::1\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        self.stub.route(url: "https://ipinfo.io/2606:4700:6810::1/json", body: #"{"country":"JP"}"#)
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .unqualified)
    }

    /// 错误地址族（v4 回显返回 IPv6 文本）→ 未知。
    func testProberWrongFamilyFromV4EchoIsUnknown() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "2606:4700::1\n")
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .unknown)
        if case let .unknown(reason) = outcome.ipv4Evidence?.state {
            XCTAssertEqual(reason, .wrongAddressFamily)
        } else {
            XCTFail("v4 evidence should be wrongAddressFamily")
        }
    }

    /// v6 主源失败（非限流）→ 设计内回退 api6.ipify.org 一次。
    func testProberUsesV6FallbackWhenPrimaryFails() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.fail(url: "https://ipv6.icanhazip.com")
        self.stub.route(url: "https://api6.ipify.org", body: "2606:4700:6810::1\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        self.stub.route(url: "https://ipinfo.io/2606:4700:6810::1/json", body: #"{"country":"US"}"#)
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .qualified)
        XCTAssertTrue(self.stub.requestedURLs.contains("https://api6.ipify.org"))
    }

    /// 限流时不换服务规避：v6 主源 429 直接按限流处理，不回退 api6。
    func testProberDoesNotFallbackOnRateLimit() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.route(url: "https://ipv6.icanhazip.com", statusCode: 429, body: "")
        self.stub.route(url: "https://api6.ipify.org", body: "2606:4700:6810::1\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .unknown)
        if case let .unknown(reason) = outcome.ipv6Evidence?.state {
            XCTAssertEqual(reason, .rateLimited)
        } else {
            XCTFail("v6 evidence should be rateLimited")
        }
        XCTAssertFalse(self.stub.requestedURLs.contains("https://api6.ipify.org"))
    }

    /// 429 按服务指示（Retry-After: 0）退避并重试一次后成功。
    func testProberRetriesOnceAfterRateLimitBackoff() async {
        self.stub.sequence(url: "https://ipv4.icanhazip.com", responses: [
            Self.response(status: 429, body: "", headers: ["Retry-After": "0"]),
            Self.response(status: 200, body: "8.8.8.8\n"),
        ])
        self.stub.route(url: "https://ipv6.icanhazip.com", body: "2606:4700:6810::1\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        self.stub.route(url: "https://ipinfo.io/2606:4700:6810::1/json", body: #"{"country":"US"}"#)
        let outcome = await self.probe(ipv6Enabled: true)
        XCTAssertEqual(outcome.status, .qualified)
        XCTAssertEqual(self.stub.requestedCount(url: "https://ipv4.icanhazip.com"), 2)
    }

    /// 用户关闭 IPv6 验证：只请求 v4 链路，结果标注仅核验 IPv4。
    func testProberIPv4OnlySkipsV6Requests() async {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        let outcome = await self.probe(ipv6Enabled: false)
        XCTAssertEqual(outcome.status, .qualified)
        XCTAssertTrue(outcome.ipv4Only)
        XCTAssertNil(outcome.ipv6Evidence)
        XCTAssertFalse(self.stub.requestedURLs.contains { $0.contains("ipv6") })
    }

    // MARK: - 调度（批次／并发／取消／预算／等价性）

    /// 65 个节点（单批 64）：分两批覆盖全部，不跳过第 65 个；进度回调到齐。
    func testRunnerCoversAllNodesIncludingTheSixtyFifth() async {
        let harness = RegionProbeHarness(
            nodeNames: (0..<65).map { "Node\($0)" },
            fixedCredential: self.fixedCredential,
            deriveControllerFromConfig: true)
        self.routeQualifiedPath()
        let progress = RegionProbeProgressRecorder()
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            onProgress: { completed, total in progress.record(completed, total) })
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 65)
        XCTAssertTrue(result.outcomes.allSatisfy { $0.status == .qualified })
        // 第 65 个节点（index 64）不缺席。
        XCTAssertEqual(result.outcomes.last?.nodeName, "Node64")
        XCTAssertEqual(result.outcomes.last?.status, .qualified)
        XCTAssertTrue(result.didComplete)
        XCTAssertEqual(progress.last?.completed, 65)
        XCTAssertEqual(progress.last?.total, 65)
        // 两批＝两次起核。
        XCTAssertEqual(harness.processLog.totalLaunchCount, 2)
    }

    /// l4-probe-dns：启动类失败的诊断外发（替身）——预检内核错误行与合成配置剔除的
    /// rule-set: 键数随 RegionExitProbeRunResult 外发（供编排层留痕 WARNING），节点仍按未知归账。
    func testRunnerCarriesStartupDiagnosticsFromSession() async {
        let harness = RegionProbeHarness(nodeNames: ["NodeA"], fixedCredential: self.fixedCredential)
        let coreErrorLines = [#"time="2027-01-02T15:36:12+08:00" level=error msg="not found rule-set: ai""#]
        harness.processLog.launchError = RegionProbeCoreProcessError.preflightFailed(coreErrorLines: coreErrorLines)
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                nameserverPolicy: ["rule-set:ai": ["rcode://success"], "example.com": ["198.51.100.53"]]),
            corpProxy: .absent)
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 1)
        XCTAssertEqual(result.outcomes.first?.status, .unknown)
        XCTAssertEqual(result.outcomes.first?.nodeName, "NodeA")
        XCTAssertEqual(result.startupDiagnostics?.preflightCoreErrorLines, coreErrorLines)
        XCTAssertEqual(result.startupDiagnostics?.droppedRuleSetPolicyKeyCount, 1)
    }

    /// I2（复验）：同一内核错误行跨批合并去重（65 节点分两批、两批预检失败同错误行，
    /// 诊断只保留一条）。
    func testRunnerMergesDuplicateCoreErrorLinesAcrossBatches() async {
        let harness = RegionProbeHarness(
            nodeNames: (0..<65).map { "Node\($0)" },
            fixedCredential: self.fixedCredential,
            deriveControllerFromConfig: true)
        let coreErrorLines = [#"time="2027-01-02T15:36:12+08:00" level=error msg="not found rule-set: ai""#]
        harness.processLog.launchError = RegionProbeCoreProcessError.preflightFailed(coreErrorLines: coreErrorLines)
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(harness.processLog.processes.count, 2, "两批各尝试一次起核")
        XCTAssertEqual(result.startupDiagnostics?.preflightCoreErrorLines, coreErrorLines, "同错误行跨批不重复")
    }

    /// C1（复验）：配置引用 geosite 而主核目录无 geodata（替身供给为空）→ 诊断随
    /// RunResult 外发（供编排层 info 留痕）；节点核验照常（替身）。
    func testRunnerCarriesMissingGeodataDiagnostics() async {
        let harness = RegionProbeHarness(nodeNames: ["NodeA"], fixedCredential: self.fixedCredential)
        self.routeQualifiedPath()
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                nameserverPolicy: ["geosite:cn": ["192.0.2.53"]]),
            corpProxy: .absent)
        var sessionOptions = RegionProbeSessionOptions()
        sessionOptions.geodataDirectory = URL(fileURLWithPath: "/nonexistent-geodata")
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            sessionOptions: sessionOptions)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 1)
        XCTAssertEqual(result.outcomes.first?.status, .qualified)
        XCTAssertEqual(result.startupDiagnostics?.missingGeodataFileNames, ["GeoSite.dat"])
    }

    /// 批内并发不超过 4。
    func testRunnerConcurrencyBoundedByFour() async {
        let harness = RegionProbeHarness(nodeNames: (0..<9).map { "Node\($0)" }, fixedCredential: self.fixedCredential)
        self.routeQualifiedPath()
        self.stub.delay = 0.12
        var options = RegionExitProbeRunOptions()
        options.ipv6Enabled = false
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            options: options)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 9)
        XCTAssertTrue(result.outcomes.allSatisfy { $0.status == .qualified })
        XCTAssertLessThanOrEqual(self.stub.maxConcurrentRequests, 4, "并发探测不得超过 4")
        XCTAssertGreaterThan(self.stub.maxConcurrentRequests, 1, "应有并行探测")
    }

    /// 取消：尾部未检测节点不判合格（未知），探测进程全部终止（无残留）。
    func testRunnerCancellationMarksTailUnknownAndClosesSession() async {
        let harness = RegionProbeHarness(nodeNames: (0..<12).map { "Node\($0)" }, fixedCredential: self.fixedCredential)
        self.routeQualifiedPath()
        self.stub.delay = 0.15
        var options = RegionExitProbeRunOptions()
        options.ipv6Enabled = false
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            options: options)
        let nodes = harness.nodes
        // M-12：用栅栏驱动取消时序——首个探测请求挂起等 release，主侧确认在途后取消。
        let gate = RequestGate()
        self.stub.attachGate(gate)
        let task = Task { () -> RegionExitProbeRunResult in
            await runner.run(nodes: nodes)
        }
        await gate.awaitArrived()
        task.cancel()
        gate.release()
        let result = await task.value
        XCTAssertFalse(result.didComplete)
        XCTAssertEqual(result.interruption, .cancelled)
        // 每个节点都有结果：合格（取消前完成）或取消未知，绝无把未检测节点当合格。
        let qualified = result.outcomes.filter { $0.status == .qualified }
        let cancelledUnknown = result.outcomes.filter { outcome in
            guard outcome.status == .unknown else { return false }
            if case .unknown(.cancelled) = outcome.ipv4Evidence?.state { return true }
            return false
        }
        XCTAssertEqual(qualified.count + cancelledUnknown.count, 12)
        // 取消后探测会话进程全部终止（无残留）。
        XCTAssertTrue(harness.processLog.processes.allSatisfy { !$0.isRunning })
        XCTAssertTrue(harness.processLog.processes.contains { $0.terminatedCount > 0 })
    }

    /// 单探测超时（测试内缩短到 0.3 秒）：到期归未知。
    func testRunnerProbeTimeoutMarksUnknown() async {
        let harness = RegionProbeHarness(nodeNames: ["NodeA"], fixedCredential: self.fixedCredential)
        self.routeQualifiedPath()
        // 看门狗 0.3 秒对 30 秒延迟：唯一结局是超时取消（可休眠原语，取消即返回）。
        self.stub.delay = 30
        var options = RegionExitProbeRunOptions()
        options.probeTimeout = 0.3
        options.ipv6Enabled = false
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            options: options)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 1)
        XCTAssertEqual(result.outcomes.first?.status, .unknown)
        if case .unknown(.timedOut) = result.outcomes.first?.ipv4Evidence?.state {} else {
            XCTFail("expected timedOut evidence, got \(String(describing: result.outcomes.first?.ipv4Evidence))")
        }
    }

    /// 限流预算耗尽：停止本轮（不以换节点规避），未检测节点未知（rateLimited）。
    func testRunnerRateBudgetExhaustionStopsRound() async {
        let harness = RegionProbeHarness(nodeNames: (0..<6).map { "Node\($0)" }, fixedCredential: self.fixedCredential)
        self.stub.route(url: "https://ipv4.icanhazip.com", statusCode: 429, body: "")
        var options = RegionExitProbeRunOptions()
        options.rateBudgetMaxTotalBackoff = 1
        options.ipv6Enabled = false
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: harness.environment,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            options: options)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertFalse(result.didComplete)
        XCTAssertEqual(result.interruption, .rateBudgetExhausted)
        // 全部未知；预算耗尽后不再发后续节点的请求（不换节点规避限制）。
        XCTAssertTrue(result.outcomes.allSatisfy { $0.status == .unknown })
        XCTAssertLessThanOrEqual(self.stub.requestedURLs.count, 8)
    }

    /// 等价性不可证：整批未知（environmentUnequivalent），一个请求都不发。
    func testRunnerUnequivalentEnvironmentMakesNoRequests() async {
        let harness = RegionProbeHarness(nodeNames: ["NodeA", "NodeB"], fixedCredential: self.fixedCredential)
        self.routeQualifiedPath()
        var options = RegionExitProbeRunOptions()
        options.ipv6Enabled = false
        let runner = RegionExitProbeRunner(
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            expectedCountry: "US",
            mainEnvironment: nil,
            fetcherFactory: { [stub] _ in stub },
            dependencies: harness.dependencies,
            options: options)
        let result = await runner.run(nodes: harness.nodes)
        XCTAssertEqual(result.outcomes.count, 2)
        XCTAssertTrue(result.outcomes.allSatisfy { $0.status == .unknown })
        if case .unknown(.environmentUnequivalent) = result.outcomes.first?.ipv4Evidence?.state {} else {
            XCTFail("expected environmentUnequivalent evidence")
        }
        XCTAssertTrue(self.stub.requestedURLs.isEmpty)
    }

    // MARK: - 辅助

    private func probe(ipv6Enabled: Bool) async -> RegionNodeProbeOutcome {
        let prober = RegionNodeProber(
            entry: RegionProbeNodeEntry(
                nodeName: "NodeA",
                identity: "id-NodeA",
                groupName: "CBX-RP-G0",
                listenerName: "CBX-RP-L0",
                port: 17920,
                credential: self.fixedCredential),
            expectedCountry: "US",
            ipv6Enabled: ipv6Enabled,
            fetcher: self.stub,
            rateBudget: RegionProbeRateBudget(maxTotalBackoff: 30, defaultBackoff: 0),
            requestTimeout: 1)
        return await prober.probe()
    }

    private func routeQualifiedPath() {
        self.stub.route(url: "https://ipv4.icanhazip.com", body: "8.8.8.8\n")
        self.stub.route(url: "https://ipv6.icanhazip.com", body: "2606:4700:6810::1\n")
        self.stub.route(url: "https://ipinfo.io/8.8.8.8/json", body: #"{"country":"US"}"#)
        self.stub.route(url: "https://ipinfo.io/2606:4700:6810::1/json", body: #"{"country":"US"}"#)
    }

    private static func response(
        status: Int,
        body: String,
        finalURL: String = "https://probe.example/",
        headers: [String: String] = [:]) -> ExitRegionFetchResponse
    {
        ExitRegionFetchResponse(
            statusCode: status,
            body: Data(body.utf8),
            finalURL: URL(string: finalURL)!,
            headers: headers)
    }
}

// MARK: - 替身

/// 按完整 URL 路由的取数器替身：记录请求（顺序／计数／最大并发），可配延迟、
/// 序列响应（限流后成功）与指定 URL 失败。
final class StubNodeFetcher: ExitRegionFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var routes: [String: ExitRegionFetchResponse] = [:]
    private var sequences: [String: [ExitRegionFetchResponse]] = [:]
    private var failures: Set<String> = []
    private var requested: [String] = []
    private var inFlight = 0
    private var peakInFlight = 0
    var delay: TimeInterval = 0

    func route(url: String, statusCode: Int = 200, body: String, headers: [String: String] = [:]) {
        let response = ExitRegionFetchResponse(
            statusCode: statusCode,
            body: Data(body.utf8),
            finalURL: URL(string: url)!,
            headers: headers)
        self.lock.withLock { self.routes[url] = response }
    }

    func sequence(url: String, responses: [ExitRegionFetchResponse]) {
        self.lock.withLock { self.sequences[url] = responses }
    }

    func fail(url: String) {
        self.lock.withLock { _ = self.failures.insert(url) }
    }

    /// 抛 URLError(.cancelled) 的 URL（M-11 归因测试）。
    func cancel(url: String) {
        self.lock.withLock { _ = self.cancelled.insert(url) }
    }

    /// 抛 ExitRegionFetchError.insecureRedirect 的 URL（Min-3 归因测试）。
    func insecureRedirect(url: String) {
        self.lock.withLock { _ = self.insecureRedirects.insert(url) }
    }

    /// 门闩（M-12）：首个请求挂起等 release（started 用于确定性取消时序）。
    func attachGate(_ gate: RequestGate) {
        self.lock.withLock {
            self.gate = gate
            self.gateRemaining = 1
        }
    }

    private var cancelled: Set<String> = []
    private var insecureRedirects: Set<String> = []
    private var gate: RequestGate?
    private var gateRemaining = 0

    var requestedURLs: [String] {
        self.lock.withLock { self.requested }
    }

    var maxConcurrentRequests: Int {
        self.lock.withLock { self.peakInFlight }
    }

    func requestedCount(url: String) -> Int {
        self.lock.withLock { self.requested.filter { $0 == url }.count }
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        guard let key = request.url?.absoluteString else { throw URLError(.badURL) }
        self.beginRequest()
        defer { self.endRequest() }
        if let gate = self.lock.withLock({ self.gate }), self.lock.withLock({ self.gateRemaining }) > 0 {
            self.lock.withLock { self.gateRemaining -= 1 }
            await gate.arrived()
            await gate.awaitRelease()
        }
        if self.delay > 0 {
            try await Task.sleep(for: .seconds(self.delay))
        }
        return try self.lock.withLock {
            self.requested.append(key)
            if self.cancelled.contains(key) { throw URLError(.cancelled) }
            if self.insecureRedirects.contains(key) { throw ExitRegionFetchError.insecureRedirect }
            if self.failures.contains(key) { throw URLError(.notConnectedToInternet) }
            if var sequence = self.sequences[key], !sequence.isEmpty {
                let response = sequence.removeFirst()
                self.sequences[key] = sequence.isEmpty ? nil : sequence
                return response
            }
            if let response = self.routes[key] { return response }
            throw URLError(.notConnectedToInternet)
        }
    }

    private func beginRequest() {
        self.lock.withLock {
            self.inFlight += 1
            self.peakInFlight = max(self.peakInFlight, self.inFlight)
        }
    }

    private func endRequest() {
        self.lock.withLock { self.inFlight -= 1 }
    }
}

/// 进度记录盒。
final class RegionProbeProgressRecorder: @unchecked Sendable {
    struct Snapshot: Equatable {
        let completed: Int
        let total: Int
    }

    private let lock = NSLock()
    private var latest: Snapshot?

    func record(_ completed: Int, _ total: Int) {
        self.lock.withLock { self.latest = Snapshot(completed: completed, total: total) }
    }

    var last: Snapshot? {
        self.lock.withLock { self.latest }
    }
}

/// 请求门闩（M-12）：取数器替身在首个请求处挂起，主侧确认在途后取消再放行。
final class RequestGate: @unchecked Sendable {
    private let lock = NSLock()
    private var arrivedWaiters: [CheckedContinuation<Void, Never>] = []
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
    private var didArrive = false
    private var didRelease = false

    /// 取数器侧：报告已到达挂起点。
    func arrived() async {
        let waiters: [CheckedContinuation<Void, Never>] = self.lock.withLock {
            self.didArrive = true
            let pending = self.arrivedWaiters
            self.arrivedWaiters = []
            return pending
        }
        waiters.forEach { $0.resume() }
    }

    /// 主侧：等到取数器到达挂起点。
    func awaitArrived() async {
        let resumeNow = self.lock.withLock { self.didArrive }
        if resumeNow { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let resumeNow = self.lock.withLock {
                if self.didArrive { return true }
                self.arrivedWaiters.append(continuation)
                return false
            }
            if resumeNow { continuation.resume() }
        }
    }

    /// 取数器侧：挂起等 release。
    func awaitRelease() async {
        let resumeNow = self.lock.withLock { self.didRelease }
        if resumeNow { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let resumeNow = self.lock.withLock {
                if self.didRelease { return true }
                self.releaseWaiters.append(continuation)
                return false
            }
            if resumeNow { continuation.resume() }
        }
    }

    /// 主侧：放行。
    func release() {
        let waiters: [CheckedContinuation<Void, Never>] = self.lock.withLock {
            self.didRelease = true
            let pending = self.releaseWaiters
            self.releaseWaiters = []
            return pending
        }
        waiters.forEach { $0.resume() }
    }
}

/// 302 跳向明文目标的桩协议：https://redirect.test/ → http://insecure.example/（200）。
final class InsecureRedirectStubProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        if url.absoluteString == "https://redirect.test/" {
            let next = URL(string: "http://insecure.example/")!
            let response = HTTPURLResponse(
                url: url, statusCode: 302, httpVersion: "HTTP/1.1",
                headerFields: ["Location": next.absoluteString])!
            client.urlProtocol(self, wasRedirectedTo: URLRequest(url: next), redirectResponse: response)
            client.urlProtocolDidFinishLoading(self)
            return
        }
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Length": "2"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Data("ok".utf8))
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

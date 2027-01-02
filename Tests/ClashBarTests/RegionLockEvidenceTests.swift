import AppKit
import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.3d「主核纠偏取证」单元测试（不启动内核、不联网）：
/// 合成器取证回环监听生成（成功产物生成／拒绝产物不生成／无端口不生成／核对断言／
/// 同名占用拒绝／note 编解码往返）；端口分配避让；取证执行器三态判定（一致／偏离／
/// 回显服务异常／凭据被拒／监听不可达／链不符／关联不到）与关联口径；状态机
/// evidenceSettled 处置（状态更新／偏离撤销＋清连＋重合成／无法定位隔离／保护未确认／
/// 过期作废）；接线（链尾带入口、解锁清会话、取证回填闭环）。
@MainActor
final class RegionLockEvidenceTests: XCTestCase {
    private var home: URL!
    private var workingDirectory: URL!
    private let configID = "/tmp/wt-l3d.yaml"

    /// 每测试目录夹具（沿用 RegionLockOrchestrationTests 的无 setUp 覆盖形态：
    /// @MainActor 测试类不覆盖非隔离的 setUp／tearDown）。
    private func makeFixture() throws {
        self.home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.workingDirectory = self.home.appendingPathComponent("wd")
        try FileManager.default.createDirectory(at: self.workingDirectory, withIntermediateDirectories: true)
        self.addTeardownBlock {
            try? FileManager.default.removeItem(at: self.home)
        }
    }

    // MARK: - 夹具（全合成，占位名与文档段地址）

    private let providerSub = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: US-B, type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    private let baseYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      sub:
        type: file
        path: sub.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, 日本AI, 新加坡AI]
      - name: 美国AI
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
        hidden: true
      - name: 日本AI
        type: fallback
        use: [sub]
        filter: "JP"
        hidden: true
      - name: 新加坡AI
        type: fallback
        use: [sub]
        filter: "SG"
        hidden: true
      - name: 代理连接
        type: select
        proxies: [美国AI, 日本AI, DIRECT]
    rules:
      - MATCH,国外AI
      - MATCH,代理连接
    """

    private func writeProvider() throws {
        try XCTUnwrap(self.providerSub.data(using: .utf8))?.write(
            to: self.workingDirectory.appendingPathComponent("sub.yaml"), options: .atomic)
    }

    private func makePolicy(
        group: String = "国外AI",
        option: String = "美国AI",
        country: String = "US") -> RegionLockPolicyRecord
    {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = group
        policy.option = option
        policy.country = country
        policy.alignGeneralExit = false
        return policy
    }

    private func makeCatalog(_ yaml: String) -> RegionCandidateCatalog {
        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        return RegionCandidateResolver.resolve(configID: self.configID, yaml: yaml, providers: providers)
    }

    private func usAdmission(_ yaml: String, hasEvidence: Bool = true) -> RegionAdmissionInput {
        let catalog = self.makeCatalog(yaml)
        var marks: Set<String> = []
        for name in ["US-A", "US-B"] {
            if let identity = catalog.nodes[name]?.first?.identity { marks.insert(identity) }
        }
        return RegionAdmissionInput(qualifiedIdentities: marks, hasEvidence: hasEvidence)
    }

    private let listenerCredential = RegionProbeCredential(username: "ev-user", password: "ev-pass")
    private let listenerPort = 17890

    private func buildWithListener(
        _ yaml: String,
        policy: RegionLockPolicyRecord? = nil,
        admission: RegionAdmissionInput? = nil) throws -> RegionRestrictedConfigResult
    {
        try RegionRestrictedConfigBuilder.build(
            yaml: yaml,
            policy: policy ?? self.makePolicy(),
            admission: admission ?? self.usAdmission(yaml),
            catalog: self.makeCatalog(yaml),
            manualSelections: [:],
            verificationListenerPort: self.listenerPort,
            verificationListenerCredential: self.listenerCredential)
    }

    private func restrictedBranch(of note: RegionRestrictionNote) -> String {
        note.replacements.first(where: { $0.kind == "restricted" })?.branchName ?? ""
    }

    private func listeners(of yaml: String) -> [[String: Any]] {
        let root = (try? Yams.load(yaml: yaml) as? [String: Any]) ?? [:]
        return root["listeners"] as? [[String: Any]] ?? []
    }

    // MARK: - 合成器：取证回环监听生成

    func testVerificationListenerAppendedForRestrictedProduct() throws {
        try self.makeFixture()
        try self.writeProvider()
        let result = try self.buildWithListener(self.baseYAML)
        let branch = self.restrictedBranch(of: result.note)
        XCTAssertFalse(branch.isEmpty, "restricted branch must exist")

        // note 摘要恰为端口／分支／用户名（密码不入 note）。
        XCTAssertEqual(result.note.verificationListener?.port, self.listenerPort)
        XCTAssertEqual(result.note.verificationListener?.branch, branch)
        XCTAssertEqual(result.note.verificationListener?.username, "ev-user")

        // 产物监听恰为预期形态：mixed＋127.0.0.1＋受限分支＋users 逐监听凭据。
        let entries = self.listeners(of: result.yaml)
        XCTAssertEqual(entries.count, 1, "product must carry exactly the verification listener")
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry["name"] as? String, RegionRestrictedConfigBuilder.verificationListenerName)
        XCTAssertEqual(entry["type"] as? String, "mixed")
        XCTAssertEqual(entry["listen"] as? String, "127.0.0.1")
        XCTAssertEqual(entry["port"] as? Int, self.listenerPort)
        XCTAssertEqual(entry["proxy"] as? String, branch, "listener must bind the restricted branch only")
        let users = try XCTUnwrap(entry["users"] as? [[String: Any]])
        XCTAssertEqual(users.count, 1)
        XCTAssertEqual(users.first?["username"] as? String, "ev-user")
        XCTAssertEqual(users.first?["password"] as? String, "ev-pass")
    }

    func testVerificationListenerNotGeneratedWithoutPortOrCredential() throws {
        try self.makeFixture()
        try self.writeProvider()
        let result = try RegionRestrictedConfigBuilder.build(
            yaml: self.baseYAML,
            policy: self.makePolicy(),
            admission: self.usAdmission(self.baseYAML),
            catalog: self.makeCatalog(self.baseYAML),
            manualSelections: [:])
        XCTAssertNil(result.note.verificationListener)
        XCTAssertTrue(self.listeners(of: result.yaml).isEmpty, "no listener without caller-provided port")
    }

    func testVerificationListenerNotGeneratedForRejectedProduct() throws {
        try self.makeFixture()
        try self.writeProvider()
        // 无证据＝首次启用／冷启动：受保护路径显式拒绝，不为主核开入口。
        let result = try self.buildWithListener(
            self.baseYAML, admission: RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: false))
        XCTAssertTrue(result.note.rejected)
        XCTAssertNil(result.note.verificationListener, "rejected product must not open an entry")
        XCTAssertTrue(self.listeners(of: result.yaml).isEmpty)
    }

    func testVerificationListenerRejectsForeignNameOccupancy() throws {
        try self.makeFixture()
        try self.writeProvider()
        let collision = self.baseYAML + "\n" + """
        listeners:
          - name: \(RegionRestrictedConfigBuilder.verificationListenerName)
            type: mixed
            listen: 127.0.0.1
            port: 17891
            proxy: 代理连接
        """
        XCTAssertThrowsError(try self.buildWithListener(collision)) { error in
            guard case RegionRestrictedConfigBuilder.BuildError.verificationFailed = error else {
                return XCTFail("expected verificationFailed, got \(error)")
            }
        }
    }

    func testVerificationListenerPreservesOriginalListenersWithRenames() throws {
        try self.makeFixture()
        try self.writeProvider()
        let withOriginal = self.baseYAML + "\n" + """
        listeners:
          - name: user-entry
            type: mixed
            listen: 127.0.0.1
            port: 17891
            proxy: 日本AI
        """
        let result = try self.buildWithListener(withOriginal)
        let entries = self.listeners(of: result.yaml)
        XCTAssertEqual(entries.count, 2, "original listener preserved (renamed proxy) + verification entry")
        XCTAssertEqual(entries.first?["name"] as? String, "user-entry")
        XCTAssertEqual(entries.first?["port"] as? Int, 17891)
        // 原监听引用的组被改名（收窄成员被移除时共享副本），核对不因新增取证条目误报。
        let renamedProxy = entries.first?["proxy"] as? String
        XCTAssertNotEqual(renamedProxy, "日本AI", "original listener proxy must follow the rename map")
        XCTAssertEqual(entries.last?["name"] as? String, RegionRestrictedConfigBuilder.verificationListenerName)
    }

    func testVerificationListenerNoteCodableRoundTrip() throws {
        try self.makeFixture()
        try self.writeProvider()
        let result = try self.buildWithListener(self.baseYAML)
        let data = try JSONEncoder().encode(result.note)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(text.contains("ev-pass"), "password must never enter the note encoding")
        let decoded = try JSONDecoder().decode(RegionRestrictionNote.self, from: data)
        XCTAssertEqual(decoded, result.note)

        // 旧形态（无该键）解码兼容：verificationListener 为 nil。
        let legacyData = try JSONEncoder().encode(self.makeLegacyNote())
        let legacy = try JSONDecoder().decode(RegionRestrictionNote.self, from: legacyData)
        XCTAssertNil(legacy.verificationListener)
    }

    private func makeLegacyNote() -> RegionRestrictionNote {
        RegionRestrictionNote(
            lockedGroup: "国外AI", lockedOption: "美国AI", lockedCountry: "US",
            rejected: false, rejectReason: nil, originalOptions: ["美国AI"],
            replacements: [], generalGroups: [], conflicts: [],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [], inlineProviderName: "", storeSelectedDisabled: true, nameMapping: [:])
    }

    // MARK: - 端口窗口与分配

    func testPortAllocationAvoidsTakenAndUnbindable() {
        let taken: Set = [17890, 17892]
        let unbindable: Set = [17891]
        let port = RegionLockEvidencePortPlanner.allocate(
            taken: taken,
            isLocallyAvailable: { !unbindable.contains($0) })
        XCTAssertEqual(port, 17893, "must skip taken and unbindable ports in window order")
    }

    func testPortAllocationExhaustedReturnsNil() {
        let port = RegionLockEvidencePortPlanner.allocate(
            taken: [],
            isLocallyAvailable: { _ in false })
        XCTAssertNil(port)
        XCTAssertEqual(RegionLockEvidencePortPlanner.window.base, 17890)
        XCTAssertEqual(RegionLockEvidencePortPlanner.window.upperBound, 17900, "window 17890-17899 only")
    }

    func testProductionPortsParsing() {
        let yaml = """
        mixed-port: 17890
        port: 9091
        external-controller: '127.0.0.1:9090'
        listeners:
          - name: a
            port: 17895
        proxies: []
        """
        let ports = RegionLockEvidencePortPlanner.productionPorts(yaml: yaml)
        XCTAssertEqual(ports, [17890, 9091, 9090, 17895])
        XCTAssertEqual(RegionLockEvidencePortPlanner.productionPorts(yaml: "proxies: []"), [] as Set<Int>)
    }

    // MARK: - 取证执行器三态判定

    /// 回环回显替身（值语义）：可延迟应答（飞行中关联轮询需要请求在途）。
    private struct StubEchoFetcher: ExitRegionFetching {
        enum Stub: Sendable {
            case status(Int, Data)
            case failureCode(URLError.Code)
        }

        let stub: Stub
        let delay: TimeInterval

        init(stub: Stub, delay: TimeInterval = 0.2) {
            self.stub = stub
            self.delay = delay
        }

        func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
            if self.delay > 0 {
                try? await Task.sleep(for: .seconds(self.delay))
            }
            switch self.stub {
            case let .status(code, body):
                return ExitRegionFetchResponse(
                    statusCode: code, body: body, finalURL: URL(string: "https://ip-api.com/")!)
            case let .failureCode(code):
                throw URLError(code)
            }
        }
    }

    private let echoHost = "ip-api.com"
    private let branchName = "美国AI [L2:abc]"
    private let leafName = "US-A"

    private nonisolated static func makeSnapshot(
        chains: [String], inboundName: String?, host: String?, type: String? = "HTTP")
        -> ConnectionRoutesSnapshot
    {
        ConnectionRoutesSnapshot(connections: [
            ConnectionRoutesSnapshot.Route(
                id: "c1",
                chains: chains,
                type: type,
                metadata: ConnectionMetadata(
                    network: "tcp",
                    sourceIP: "127.0.0.1",
                    destinationIP: "203.0.113.9",
                    host: host,
                    sniffHost: nil,
                    process: nil,
                    processPath: nil,
                    sourcePort: 51000,
                    type: type,
                    destinationPort: 80,
                    inboundName: inboundName)),
        ])
    }

    private func makeEvidenceRequest(expectedCountry: String = "US") -> RegionLockEvidenceRequest {
        RegionLockEvidenceRequest(
            port: 17890,
            branch: self.branchName,
            username: "ev-user",
            password: "ev-pass",
            expectedCountry: expectedCountry)
    }

    private func makeVerifier(
        fetcher: StubEchoFetcher,
        snapshot: ConnectionRoutesSnapshot?) -> RegionLockEvidenceVerifier
    {
        RegionLockEvidenceVerifier(
            fetcher: fetcher,
            connections: {
                if let snapshot { return snapshot }
                return ConnectionRoutesSnapshot(connections: [])
            },
            requestTimeout: 2,
            pollInterval: 0.02)
    }

    private let usPayload = Data(#"{"status":"success","query":"203.0.113.9","countryCode":"US"}"#.utf8)
    private let jpPayload = Data(#"{"status":"success","query":"198.51.100.7","countryCode":"JP"}"#.utf8)

    func testVerifierConsistent() async {
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .status(200, self.usPayload)),
            snapshot: Self.makeSnapshot(
                chains: [self.leafName, self.branchName],
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName,
                host: self.echoHost))
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        XCTAssertEqual(verdict, .consistent(country: "US"))
    }

    func testVerifierDeviatedCarriesLeafNode() async {
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .status(200, self.jpPayload)),
            snapshot: Self.makeSnapshot(
                chains: [self.leafName, self.branchName],
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName,
                host: self.echoHost))
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        XCTAssertEqual(
            verdict,
            .deviated(country: "JP", leafNodeName: self.leafName, chains: [self.leafName, self.branchName]))
    }

    func testVerifierEchoServiceFailureIsUnknown() async {
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .failureCode(.timedOut)),
            snapshot: nil)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        guard case let .echoUnknown(reason) = verdict else {
            return XCTFail("expected echoUnknown, got \(verdict)")
        }
        XCTAssertFalse(reason.isEmpty)
    }

    func testVerifierCredentialsRejectedIsProtectionUnconfirmed() async {
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .status(403, Data())),
            snapshot: nil)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        guard case .protectionUnconfirmed = verdict else {
            return XCTFail("expected protectionUnconfirmed, got \(verdict)")
        }
    }

    func testVerifierListenerUnreachableIsProtectionUnconfirmed() async {
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .failureCode(.cannotConnectToHost)),
            snapshot: nil)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        guard case let .protectionUnconfirmed(reason) = verdict else {
            return XCTFail("expected protectionUnconfirmed, got \(verdict)")
        }
        XCTAssertTrue(reason.contains("unreachable"))
    }

    func testVerifierChainMismatchIsProtectionUnconfirmed() async {
        // 链不含受限分支（主核入口未按预期绑定受限分支）。
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .status(200, self.usPayload)),
            snapshot: Self.makeSnapshot(
                chains: ["US-A", "其他组"],
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName,
                host: self.echoHost))
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        guard case .protectionUnconfirmed = verdict else {
            return XCTFail("expected protectionUnconfirmed, got \(verdict)")
        }
    }

    func testVerifierRetryCorrelationReusesSucceededEchoSource() async {
        // I3：主源 5xx → 回退源成功但首轮快照漏抓 → 补抓重试必须复用回退源（回打
        // 故障主源会把「漏抓」误判成回显再次失败 → 保护未确认）。
        let router = StubEchoSequenceRouter()
        let gate = TimedConnectionsGate(
            emptyWindow: 0.4,
            filled: Self.makeSnapshot(
                chains: [self.leafName, self.branchName],
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName,
                host: "ipinfo.io"))
        let verifier = RegionLockEvidenceVerifier(
            fetcher: router,
            connections: { gate.snapshot() },
            requestTimeout: 5,
            pollInterval: 0.02)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        XCTAssertEqual(verdict, .consistent(country: "US"))
        XCTAssertEqual(
            router.requestedURLs,
            [
                ExitRegionCheckConfig.primaryIPURLString,
                ExitRegionCheckConfig.fallbackIPURLString,
                ExitRegionCheckConfig.fallbackIPURLString,
            ],
            "retry must reuse the succeeded echo source, not the failing primary")
    }

    /// 请求序回显替身（NSLock 测试替身：跨调用翻转序号并记录 URL——值语义闭包无法
    /// 跨调用携带状态；同款形态见 ServedPrimaryFlag）。
    /// 第 1 次（主源）：503 服务异常；第 2 次（回退源）：200 快速应答（漏抓窗口）；
    /// 第 3 次起（重试，复用回退源 URL）：200 慢速应答（重试轮轮询可抓到链）。
    private final class StubEchoSequenceRouter: ExitRegionFetching, @unchecked Sendable {
        private let lock = NSLock()
        private var served = 0
        private(set) var requestedURLs: [String] = []

        private static let fallbackBody = Data(#"{"ip":"203.0.113.9","country":"US"}"#.utf8)

        func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
            let index = self.lock.withLock {
                self.served += 1
                self.requestedURLs.append(request.url?.absoluteString ?? "")
                return self.served
            }
            switch index {
            case 1:
                return ExitRegionFetchResponse(
                    statusCode: 503, body: Data(), finalURL: request.url ?? URL(string: "https://ip-api.com/")!)
            case 2:
                try? await Task.sleep(for: .seconds(0.05))
                return ExitRegionFetchResponse(
                    statusCode: 200, body: Self.fallbackBody,
                    finalURL: request.url ?? URL(string: "https://ipinfo.io/")!)
            default:
                try? await Task.sleep(for: .seconds(0.8))
                return ExitRegionFetchResponse(
                    statusCode: 200, body: Self.fallbackBody,
                    finalURL: request.url ?? URL(string: "https://ipinfo.io/")!)
            }
        }
    }

    /// 时间窗快照替身（NSLock 测试替身：轮询子任务并发读取）：前 emptyWindow 秒返回
    /// 空快照（模拟首轮漏抓——快照时机错过短命连接），之后返回注入快照。
    private final class TimedConnectionsGate: @unchecked Sendable {
        private let lock = NSLock()
        private let startedAt = Date()
        private let emptyWindow: TimeInterval
        private let filled: ConnectionRoutesSnapshot

        init(emptyWindow: TimeInterval, filled: ConnectionRoutesSnapshot) {
            self.emptyWindow = emptyWindow
            self.filled = filled
        }

        func snapshot() -> ConnectionRoutesSnapshot {
            self.lock.withLock {
                Date().timeIntervalSince(self.startedAt) < self.emptyWindow
                    ? ConnectionRoutesSnapshot(connections: [])
                    : self.filled
            }
        }
    }

    func testVerifierNoCorrelationIsProtectionUnconfirmedAfterRetry() async {
        // 回显成功但 /connections 始终关联不到（补一轮仍取不到）→ 保护未确认。
        let verifier = self.makeVerifier(
            fetcher: StubEchoFetcher(stub: .status(200, self.usPayload)),
            snapshot: nil)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        guard case .protectionUnconfirmed = verdict else {
            return XCTFail("expected protectionUnconfirmed, got \(verdict)")
        }
    }

    func testVerifierFallsBackToSecondaryEchoService() async {
        // 主源 5xx（服务异常档）→ 回退源 ipinfo JSON（件E 回退源形态）。
        let fallbackPayload = Data(#"{"ip":"203.0.113.9","country":"US"}"#.utf8)
        let flag = ServedPrimaryFlag()
        let chains = [self.leafName, self.branchName]
        let verifier = RegionLockEvidenceVerifier(
            fetcher: StubFallbackRouter(
                primaryStatus: 503,
                primaryBody: Data(),
                fallback: StubEchoFetcher(stub: .status(200, fallbackPayload)),
                flag: flag),
            connections: {
                Self.makeSnapshot(
                    chains: chains,
                    inboundName: RegionRestrictedConfigBuilder.verificationListenerName,
                    host: "ipinfo.io")
            },
            requestTimeout: 2,
            pollInterval: 0.02)
        let verdict = await verifier.verify(request: self.makeEvidenceRequest())
        XCTAssertEqual(verdict, .consistent(country: "US"))
        XCTAssertTrue(flag.hasServed, "primary echo must be tried before the fallback")
    }

    /// 一次性标志盒（NSLock 测试替身；协议要求 Sendable，值语义闭包无法跨调用翻转）。
    private final class ServedPrimaryFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false

        var hasServed: Bool {
            self.lock.withLock { self.value }
        }

        func markServed() {
            self.lock.withLock { self.value = true }
        }
    }

    /// 主源／回退源路由替身：首次请求主源（返回 5xx），其后回退源。
    private struct StubFallbackRouter: ExitRegionFetching {
        let primaryStatus: Int
        let primaryBody: Data
        let fallback: StubEchoFetcher
        let flag: ServedPrimaryFlag

        func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
            if !self.flag.hasServed {
                self.flag.markServed()
                return ExitRegionFetchResponse(
                    statusCode: self.primaryStatus,
                    body: self.primaryBody,
                    finalURL: URL(string: "https://ip-api.com/")!)
            }
            return try await self.fallback.fetch(request, redirectLimit: redirectLimit)
        }
    }

    // MARK: - 关联口径（纯函数）

    func testCorrelationMatchingRules() {
        let name = RegionRestrictedConfigBuilder.verificationListenerName
        let matching = Self.makeSnapshot(chains: ["US-A"], inboundName: name, host: self.echoHost).connections[0]
        XCTAssertTrue(RegionLockEvidenceVerifier.matches(route: matching, host: self.echoHost))

        // 嗅探主机同样可作为关联键（HTTPS 无 host 字段时；入站名仍为主键）。
        let sniffed = ConnectionRoutesSnapshot.Route(
            id: "c2", chains: ["US-A"], type: "HTTP",
            metadata: ConnectionMetadata(
                network: "tcp", sourceIP: "127.0.0.1", destinationIP: "203.0.113.9",
                host: nil, sniffHost: "ip-api.com",
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName))
        XCTAssertTrue(RegionLockEvidenceVerifier.matches(route: sniffed, host: self.echoHost))

        // IP 字面量目标（mihomo 不记 host，实测空串）：按目标 IP 兜底关联。
        let ipTarget = ConnectionRoutesSnapshot.Route(
            id: "c3", chains: ["US-A"], type: "HTTPS",
            metadata: ConnectionMetadata(
                network: "tcp", sourceIP: "127.0.0.1", destinationIP: "127.0.0.1",
                host: "", sniffHost: nil,
                inboundName: RegionRestrictedConfigBuilder.verificationListenerName))
        XCTAssertTrue(RegionLockEvidenceVerifier.matches(route: ipTarget, host: "127.0.0.1"))
        XCTAssertFalse(RegionLockEvidenceVerifier.matches(route: ipTarget, host: self.echoHost))

        let noInbound = Self.makeSnapshot(chains: ["US-A"], inboundName: nil, host: self.echoHost).connections[0]
        XCTAssertFalse(RegionLockEvidenceVerifier.matches(route: noInbound, host: self.echoHost))

        let inner = Self.makeSnapshot(
            chains: ["US-A"], inboundName: name, host: self.echoHost, type: "Inner").connections[0]
        XCTAssertFalse(RegionLockEvidenceVerifier.matches(route: inner, host: self.echoHost))

        let otherHost = Self.makeSnapshot(chains: ["US-A"], inboundName: name, host: "other.example").connections[0]
        XCTAssertFalse(RegionLockEvidenceVerifier.matches(route: otherHost, host: self.echoHost))
    }

    func testEchoCountryParsing() {
        XCTAssertEqual(
            RegionLockEvidenceVerifier.parsePrimaryCountry(
                Data(#"{"status":"success","query":"203.0.113.9","countryCode":"us"}"#.utf8)), "US")
        XCTAssertNil(
            RegionLockEvidenceVerifier.parsePrimaryCountry(
                Data(#"{"status":"fail","query":"203.0.113.9"}"#.utf8)))
        XCTAssertNil(RegionLockEvidenceVerifier.parsePrimaryCountry(Data("not json".utf8)))
        XCTAssertEqual(
            RegionLockEvidenceVerifier.parseFallbackCountry(Data(#"{"ip":"1.1.1.1","country":"JP"}"#.utf8)), "JP")
        XCTAssertNil(RegionLockEvidenceVerifier.parseFallbackCountry(Data(#"{"ip":"1.1.1.1"}"#.utf8)))
    }

    // MARK: - 状态机 evidenceSettled 处置

    private func makeRunningNote(policy: RegionLockPolicyRecord) throws -> RegionRestrictionNote {
        try self.buildWithListener(self.baseYAML, policy: policy).note
    }

    private func makeWorld(
        policy: RegionLockPolicyRecord,
        note: RegionRestrictionNote?,
        now: Date = Date(timeIntervalSince1970: 1_700_000_000)) -> RegionLockWorld
    {
        RegionLockWorld(
            configID: self.configID,
            policy: policy,
            evidence: {
                var evidence = RegionLockWorld.Evidence()
                evidence.qualified = 2
                evidence.hasEvidence = true
                return evidence
            }(),
            isRemoteTarget: false,
            isRemoteOnly: false,
            isCoreRunning: true,
            runningNote: note,
            originalOptions: note?.originalOptions ?? [],
            optionCandidateCounts: [:],
            now: now,
            submitSequence: 0)
    }

    private func step(
        _ outcome: RegionLockEvidenceOutcome,
        control: inout RegionLockControlState,
        runtime: inout RegionLockRuntimeState,
        world: RegionLockWorld) -> [RegionLockIntent]
    {
        RegionLockCoordinator.step(event: .evidenceSettled(outcome), control: &control, runtime: &runtime, world: world)
    }

    func testCoordinatorEvidenceConsistentUpdatesStateAndRecoversPhase() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .protectionUnconfirmed)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let world = self.makeWorld(policy: policy, note: note, now: now)

        let intents = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .consistent(country: "US"),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)

        XCTAssertTrue(runtime.measuredCountries.contains("US"))
        XCTAssertEqual(runtime.lastVerifiedAt, now)
        XCTAssertEqual(runtime.phase, .locked, "consistent evidence must recover the phase")
        // 离开保护未确认 → 撤下告警通知。
        XCTAssertTrue(intents.contains(.retractProtectionNotice))
    }

    func testCoordinatorEvidenceDeviatedRevokesAdmissionAndCleansConnections() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
        let world = self.makeWorld(policy: policy, note: note)

        let intents = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .deviated(
                    country: "JP",
                    leafNodeName: "US-A",
                    chains: ["US-A", XCTUnwrap(note.verificationListener?.branch)]),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: "identity-us-a"),
            control: &control,
            runtime: &runtime,
            world: world)

        // 撤销准入（unqualified、country＝实测）→ 清经该节点的连接 → 重合成提交。
        guard case let .recordAdmissions(entries) = intents.first else {
            return XCTFail("first intent must be recordAdmissions, got \(intents)")
        }
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.identity, "identity-us-a")
        XCTAssertEqual(entries.first?.country, "JP")
        XCTAssertEqual(entries.first?.status, .unqualified)
        XCTAssertTrue(intents.contains(.cleanupDriftConnections(nodeNames: ["US-A"])))
        XCTAssertTrue(intents.contains(.applyRestricted(reason: .driftRevocation)))
        // D14 默认档：提示并自动重测（重测由产物应用回填消费）。
        XCTAssertTrue(control.pendingDriftRecheck)
        XCTAssertEqual(runtime.drifts.count, 1)
        XCTAssertEqual(runtime.drifts.first?.measuredCountry, "JP")
        XCTAssertTrue(runtime.measuredCountries.contains("JP"))
    }

    func testCoordinatorEvidenceDeviatedWithoutIdentityIsolatesPath() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
        let world = self.makeWorld(policy: policy, note: note)

        let intents = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .deviated(
                    country: "JP",
                    leafNodeName: nil,
                    chains: ["未知叶子", XCTUnwrap(note.verificationListener?.branch)]),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)

        // 无法定位节点 → 隔离该受保护路径（最小拒绝产物）。
        XCTAssertTrue(intents.contains(.applyRejectProduct))
        XCTAssertFalse(intents.contains(where: { if case .recordAdmissions = $0 { return true }; return false }))
        XCTAssertEqual(runtime.drifts.first?.nodeName, "?")
        XCTAssertTrue(control.pendingDriftRecheck)
    }

    func testCoordinatorEvidenceEchoUnknownLeavesStateAlone() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
        runtime.measuredCountries = ["US"]
        let world = self.makeWorld(policy: policy, note: note)

        let intents = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .echoUnknown(reason: "echo timedOut"),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)

        XCTAssertEqual(runtime.phase, .locked)
        XCTAssertEqual(runtime.measuredCountries, ["US"])
        XCTAssertNil(runtime.lastVerifiedAt)
        XCTAssertEqual(intents.count, 1, "log notice only")
        guard case let .notice(notice) = intents.first else {
            return XCTFail("expected a log notice, got \(intents)")
        }
        XCTAssertEqual(notice.key, "log.region_lock.evidence_unknown")
    }

    func testCoordinatorEvidenceDeviatedDriftActionTiers() throws {
        // M1：三档与探测侧（handleProbeSettled）对齐——仅提示不排重测；重测档排重测；
        // 重测并保持阻断档同时置 awaitingDriftConfirmation（证据偏离同样须重测通过＋
        // 手工确认才恢复）。
        try self.makeFixture()
        try self.writeProvider()
        let tiers: [(RegionLockDriftAction, recheck: Bool, awaiting: Bool)] = [
            (.notifyOnly, false, false),
            (.notifyAndRecheck, true, false),
            (.notifyRecheckAndBlock, true, true),
        ]
        for tier in tiers {
            var policy = self.makePolicy()
            policy.driftAction = tier.0
            let note = try self.makeRunningNote(policy: policy)
            var control = RegionLockControlState()
            var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
            let world = self.makeWorld(policy: policy, note: note)
            _ = try self.step(
                RegionLockEvidenceOutcome(
                    verdict: .deviated(
                        country: "JP",
                        leafNodeName: "US-A",
                        chains: ["US-A", XCTUnwrap(note.verificationListener?.branch)]),
                    branch: XCTUnwrap(note.verificationListener?.branch),
                    port: XCTUnwrap(note.verificationListener?.port),
                    expectedCountry: policy.country,
                    identity: "identity-us-a"),
                control: &control,
                runtime: &runtime,
                world: world)
            XCTAssertEqual(control.pendingDriftRecheck, tier.recheck, "tier \(tier.0)")
            XCTAssertEqual(control.awaitingDriftConfirmation, tier.awaiting, "tier \(tier.0)")
            XCTAssertEqual(runtime.drifts.count, 1)
        }
    }

    func testCoordinatorEvidenceProtectionUnconfirmed() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
        let world = self.makeWorld(policy: policy, note: note)

        let intents = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .protectionUnconfirmed(reason: "credentials rejected (403)"),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)

        XCTAssertEqual(runtime.phase, .protectionUnconfirmed)
        XCTAssertTrue(intents.contains(.notifyUser(
            titleKey: "app.region_lock.protection_unconfirmed_notice_title",
            bodyKey: "app.region_lock.protection_unconfirmed_notice_body",
            arguments: ["credentials rejected (403)"])))
    }

    func testCoordinatorEvidenceDiscardsStaleOutcome() throws {
        try self.makeFixture()
        try self.writeProvider()
        let policy = self.makePolicy()
        let note = try self.makeRunningNote(policy: policy)
        var control = RegionLockControlState()
        var runtime = RegionLockRuntimeState(policy: policy, phase: .locked)
        let world = self.makeWorld(policy: policy, note: note)

        // 分支不符（飞行期间产物已换）→ 过期作废。
        let stale = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .protectionUnconfirmed(reason: "x"),
                branch: "别的分支",
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)
        XCTAssertEqual(runtime.phase, .locked)
        guard case let .notice(notice) = stale.first else {
            return XCTFail("expected discard notice, got \(stale)")
        }
        XCTAssertEqual(notice.key, "log.region_lock.evidence_discarded")

        // 期望国家不符（策略已换）→ 同样作废。
        let changedCountry = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .consistent(country: "US"),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: "JP",
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: world)
        XCTAssertEqual(changedCountry.count, 1)

        // 运行产物无取证入口 → 作废。
        var bareNote = note
        bareNote = RegionRestrictionNote(
            lockedGroup: note.lockedGroup, lockedOption: note.lockedOption, lockedCountry: note.lockedCountry,
            rejected: note.rejected, rejectReason: note.rejectReason, originalOptions: note.originalOptions,
            replacements: note.replacements, generalGroups: note.generalGroups, conflicts: note.conflicts,
            sniffer: note.sniffer, readback: note.readback, inlineProviderName: note.inlineProviderName,
            storeSelectedDisabled: note.storeSelectedDisabled, nameMapping: note.nameMapping,
            flattenedSubGroups: note.flattenedSubGroups)
        let noListener = try self.step(
            RegionLockEvidenceOutcome(
                verdict: .consistent(country: "US"),
                branch: XCTUnwrap(note.verificationListener?.branch),
                port: XCTUnwrap(note.verificationListener?.port),
                expectedCountry: policy.country,
                identity: nil),
            control: &control,
            runtime: &runtime,
            world: self.makeWorld(policy: policy, note: bareNote))
        XCTAssertEqual(noListener.count, 1)
        XCTAssertEqual(runtime.measuredCountries, [] as Set<String>)
    }

    // MARK: - 接线（链尾入口、解锁清理、取证回填闭环）

    private func preparedModel() throws -> (AppViewModel, URL) {
        try self.makeFixture()
        _ = NSApplication.shared
        let directories = WorkingDirectoryManager(homeDirectory: self.home)
        try directories.bootstrapDirectories()
        try FileManager.default.createDirectory(
            at: directories.configDirectoryURL, withIntermediateDirectories: true)
        // 布局沿用 RegionLockOrchestrationTests：配置入受管配置目录（configID 派生），
        // file 提供者相对运行目录解析。
        let configURL = directories.configDirectoryURL.appendingPathComponent("wt-l3d.yaml")
        try XCTUnwrap(self.baseYAML.data(using: .utf8))?.write(to: configURL, options: .atomic)
        try XCTUnwrap(self.providerSub.data(using: .utf8))?.write(
            to: directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: StaticLifecycleTestCore(isRunning: true),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:17895"
        model.externalControllerDisplay = model.controller
        model.configService.setConfigDirectory(directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(configURL)
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        return (model, configURL)
    }

    /// 播种合格准入（链尾合成走账本视图：无记录＝拒绝产物，自然无取证入口）。
    /// 身份取模型侧目录（身份标记含 configID，须与运行输入同一来源）。
    private func seedQualifiedAdmissions(model: AppViewModel, configID: String, policy: RegionLockPolicyRecord) {
        guard let catalog = model.regionLockCurrentCatalog() else { return }
        for name in ["US-A", "US-B"] {
            guard let identity = catalog.nodes[name]?.first?.identity else { continue }
            model.regionAdmissionStore.record(
                configID: configID,
                group: policy.group,
                entry: RegionAdmissionEntry(
                    identity: identity,
                    country: "US",
                    status: .qualified,
                    ipv4Only: true,
                    sampledAt: Date(),
                    validUntil: Date().addingTimeInterval(3600),
                    portHint: nil,
                    policyFingerprint: policy.judgmentFingerprint))
        }
    }

    func testRegionLockedProductFilePermissionsAreTightened() throws {
        // I1：受限产物 YAML 因内核 users 认证需要必然包含取证凭据——文件 0600、运行
        // 产物目录 0700（内核以当前用户运行，读取不受影响）。
        let (model, configURL) = try self.preparedModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let policy = self.makePolicy()
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, policy))
        self.seedQualifiedAdmissions(model: model, configID: configID, policy: policy)
        let launch = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        XCTAssertNotNil(launch.regionLockMapping, "restricted product expected")

        let fileAttributes = try FileManager.default.attributesOfItem(atPath: launch.path)
        XCTAssertEqual(fileAttributes[.posixPermissions] as? Int, 0o600, "product file must be 0600")

        let runtimeDirectory = (launch.path as NSString).deletingLastPathComponent
        let directoryAttributes = try FileManager.default.attributesOfItem(atPath: runtimeDirectory)
        XCTAssertEqual(directoryAttributes[.posixPermissions] as? Int, 0o700, "runtime directory must be 0700")

        // 口径实证：密码随产物 YAML 落盘（内核 users 认证需要）——故权限收紧是必要手段；
        // note 持久化编码不含密码由编解码往返用例另行断言。
        let content = try String(contentsOfFile: launch.path, encoding: .utf8)
        if let password = model.regionLockEvidenceCredential?.password {
            XCTAssertTrue(content.contains(password), "kernel users auth requires the credential in the product")
        }
    }

    func testChainTailSynthesisCarriesVerificationListenerAndUnlockClearsSession() throws {
        let (model, configURL) = try self.preparedModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let policy = self.makePolicy()
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, policy))
        self.seedQualifiedAdmissions(model: model, configID: configID, policy: policy)

        let launch = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        XCTAssertTrue(launch.isRegionLocked)
        let note = try XCTUnwrap(launch.regionLockMapping)
        let listener = try XCTUnwrap(note.verificationListener, "chain tail must carry the evidence entry")
        XCTAssertEqual(listener.username, model.regionLockEvidenceCredential?.username)
        XCTAssertEqual(listener.port, model.regionLockEvidenceListenerPort)
        // 会话凭据稳定复用（产物逐字稳定）。
        let sessionCredential = model.regionLockEvidenceCredential
        let again = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        XCTAssertEqual(again.regionLockMapping?.verificationListener?.port, listener.port)
        XCTAssertEqual(again.regionLockMapping?.verificationListener?.branch, listener.branch)
        XCTAssertEqual(again.regionLockMapping?.verificationListener?.username, listener.username)
        XCTAssertEqual(model.regionLockEvidenceCredential, sessionCredential, "session credential stays stable")

        // 解除（策略停用）→ 链尾不再带入口，会话清理（解锁清理）。
        model.regionLockPolicyStore.removePolicy(configID: configID)
        let unlocked = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        XCTAssertFalse(unlocked.isRegionLocked)
        XCTAssertNil(model.regionLockEvidenceCredential)
        XCTAssertNil(model.regionLockEvidenceListenerPort)
    }

    func testSessionPortAllocationAvoidsConfiguredProductionPorts() throws {
        let (model, _) = try self.preparedModel()
        let yaml = self.baseYAML + "\nmixed-port: 17890\n"
        // 控制器 17895（preparedModel 设置）与 mixed 17890 都须避让。
        let first = try XCTUnwrap(model.regionLockEnsureVerificationListenerInput(yaml: yaml))
        XCTAssertEqual(first.port, 17891)
        // 会话内稳定复用（同一凭据、同一端口）。
        let second = model.regionLockEnsureVerificationListenerInput(yaml: yaml)
        XCTAssertEqual(second?.port, 17891)
        XCTAssertEqual(second?.credential.username, first.credential.username)
        XCTAssertEqual(second?.credential.password, first.credential.password)
    }

    func testWiringFeedsEvidenceOutcomeIntoStateMachine() async throws {
        let (model, configURL) = try self.preparedModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let policy = self.makePolicy()
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, policy))
        self.seedQualifiedAdmissions(model: model, configID: configID, policy: policy)
        let launch = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        let note = try XCTUnwrap(launch.regionLockMapping)
        let listener = try XCTUnwrap(note.verificationListener)
        model.recordRunningLaunch(launch: launch, sourcePath: configURL.path, content: nil)

        // 取证结论替身（一致）；偏离路径经状态机直测覆盖（见上）。
        model.regionLockEvidenceVerdictOverride = { request in
            XCTAssertEqual(request.branch, listener.branch)
            XCTAssertEqual(request.port, listener.port)
            XCTAssertEqual(request.expectedCountry, "US")
            return .consistent(country: "US")
        }
        model.regionLockVerifyEffectiveExit(reason: .manualExitCheck)
        await self.waitUntil("evidence outcome must settle into runtime state") {
            model.regionLockState.measuredCountries.contains("US")
                && model.regionLockState.lastVerifiedAt != nil
        }
    }

    func testWiringDeviatedRevokesLedgerAndResolvesIdentityFromCatalog() async throws {
        let (model, configURL) = try self.preparedModel()
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let policy = self.makePolicy()
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: configID, policy))
        self.seedQualifiedAdmissions(model: model, configID: configID, policy: policy)
        let launch = try model.applyRegionLockPolicyIfNeeded(
            CoreLaunchConfig(path: configURL.path, workingDirectory: nil),
            sourceConfigPath: configURL.path)
        let note = try XCTUnwrap(launch.regionLockMapping)
        let listener = try XCTUnwrap(note.verificationListener)
        model.recordRunningLaunch(launch: launch, sourcePath: configURL.path, content: nil)

        // 叶子名来自原始候选目录（US-A 的身份可解析）。
        model.regionLockEvidenceVerdictOverride = { _ in
            .deviated(country: "JP", leafNodeName: "US-A", chains: ["US-A", listener.branch])
        }
        // 副作用走替身效果（提交失败即可收敛：偏离撤销轮的收窄方向会走拒绝产物兜底，
        // 兜底提交同样失败 → 保护未确认，链路终止于告警）。
        model.regionLockEffectsOverride = self.makeStubEffects(failSubmit: true)
        model.regionLockVerifyEffectiveExit(reason: .admissionRound)
        await self.waitUntil("deviated evidence must revoke the admission ledger") {
            model.regionAdmissionStore.records(configID: configID, group: policy.group)
                .contains { $0.status == .unqualified && $0.country == "JP" }
                && !model.regionLockState.drifts.isEmpty
        }

        let record = try XCTUnwrap(
            model.regionAdmissionStore.records(configID: configID, group: policy.group)
                .first { $0.country == "JP" && $0.status == .unqualified })
        XCTAssertFalse(record.identity.isEmpty, "identity must be resolved from the original catalog")
        XCTAssertTrue(model.regionLockState.drifts.contains { $0.measuredCountry == "JP" })
    }

    /// 替身效果集（副作用不触网）：提交恒失败（收敛于保护未确认）；时钟固定。
    private func makeStubEffects(failSubmit: Bool) -> RegionLockEffects {
        RegionLockEffects(
            synthesize: {
                throw RegionLockApplicationError.productUnreadable("")
            },
            runningProductContent: { nil },
            submit: { _ in
                failSubmit ? .failed(reason: "stub") : .submitted
            },
            readback: { _ in .consistent },
            probe: { _, _ in
                RegionExitProbeRunResult(outcomes: [], didComplete: true, interruption: nil)
            },
            prepareCleanupScopes: { _ in [] },
            performCleanup: { _ in },
            closeDriftConnections: { _ in },
            postRegionLockNotice: { _, _ in },
            retractRegionLockNotice: {},
            groupSelection: { _ in .unavailable },
            now: { Date() })
    }

    private func waitUntil(
        _ message: String,
        timeout: TimeInterval = 30,
        condition: @MainActor () -> Bool) async
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail(message)
    }
}

/// 测试替身：恒定生命周期状态（与 RegionLockOrchestrationTests 的同款形态；private
/// 作用域不可跨文件复用，本文件持私有副本）。
private final class StaticLifecycleTestCore: MihomoControlling, @unchecked Sendable {
    /// @unchecked Sendable 说明：测试替身类，全部成员为不可变常量与无副作用方法。
    private let running: Bool

    init(isRunning: Bool) {
        self.running = isRunning
    }

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.running ? .running(pid: 99) : .stopped }
    var isRunning: Bool { self.running }
    var currentLaunchGeneration: UInt64 { 0 }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}

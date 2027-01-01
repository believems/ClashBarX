import AppKit
import Foundation
import XCTest
import Yams
@testable import ClashBar

/// 件B2 候选上下文（CORE_UPGRADE_SPEC r10）：归因只认明确的 `unsupported type: smart`
/// 类型错误（`smart-*` 前缀不误命中）；降级不得扩大路由——丢失会改变成员或空池语义的
/// 字段（`exclude-filter`、`include-all*`、`empty-fallback`）须保留并核对成员；
/// 合成链末环按传入二进制路径取能力记录（候选试跑用候选、不用托管文件）。
@MainActor
final class CoreCapabilityCandidateContextTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    @discardableResult
    private func makeEnvironment() throws -> URL {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        return home
    }

    // MARK: - Attribution precision

    /// 只有明确的类型错误才归因；`smart-assist` 等前缀名不得命中。
    func testSmartStarPrefixedTypeNameIsNotAttributed() {
        XCTAssertTrue(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[0]: unsupported type: smart"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[0]: unsupported type: smart-assist"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[1]: unsupported type: smart-group"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[2]: unsupported type: smarturl"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[3]: unsupported type: smart-1"))
        XCTAssertTrue(
            CoreCapabilityAttribution.isSmartUnsupportedFailure(
                "proxy group[0]: unsupported type: smart, extra context"),
            "smart 后跟分隔符仍视为命中")
        XCTAssertTrue(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[0]: unsupported type: smart."))
    }

    // MARK: - Membership-preserving adaptation

    private let membershipYAML = """
    mixed-port: 7890
    proxy-groups:
    - name: SmartPool
      type: smart
      use:
      - link1
      filter: "^US"
      exclude-filter: "TRIAL|TEST"
      empty-fallback: REJECT
      include-all-providers: true
      url: http://www.gstatic.com/generate_204
      interval: 300
      tolerance: 50
    rules:
    - MATCH,SmartPool
    """

    /// 「不得扩大路由」：成员与空池语义字段保留、成员核对一致；其余未识别字段照旧丢弃告警。
    func testAdaptationRetainsMembershipAndEmptyPoolFields() throws {
        let outcome = SmartGroupAdapter.adapt(self.membershipYAML)
        guard case let .adapted(result) = outcome else {
            return XCTFail("应可降级，实际：\(outcome)")
        }

        let groups = try Yams.load(yaml: result.yaml) as? [String: Any]
        let smartPool = try XCTUnwrap((groups?["proxy-groups"] as? [[String: Any]])?.first)
        XCTAssertEqual(smartPool["type"] as? String, "url-test")
        XCTAssertEqual(smartPool["filter"] as? String, "^US")
        XCTAssertEqual(smartPool["exclude-filter"] as? String, "TRIAL|TEST", "排除约束必须保留")
        XCTAssertEqual(smartPool["empty-fallback"] as? String, "REJECT", "空池拒绝语义必须保留")
        XCTAssertEqual(smartPool["include-all-providers"] as? Bool, true, "全量引入开关必须保留")
        XCTAssertEqual(smartPool["use"] as? [String], ["link1"], "成员来源核对一致")
        XCTAssertNil(smartPool["tolerance"], "不影响成员语义的未识别字段照旧丢弃")
        XCTAssertTrue(result.droppedFieldNames.contains("tolerance"))
        XCTAssertFalse(result.droppedFieldNames.contains("exclude-filter"))
        XCTAssertFalse(result.droppedFieldNames.contains("empty-fallback"))
    }

    private let includeAllYAML = """
    proxy-groups:
    - name: AllSmart
      type: smart
      include-all: true
    rules:
    - MATCH,AllSmart
    """

    func testAdaptationRetainsIncludeAllFamily() throws {
        let outcome = SmartGroupAdapter.adapt(self.includeAllYAML)
        guard case let .adapted(result) = outcome else {
            return XCTFail("应可降级，实际：\(outcome)")
        }
        let groups = try Yams.load(yaml: result.yaml) as? [String: Any]
        let allSmart = try XCTUnwrap((groups?["proxy-groups"] as? [[String: Any]])?.first)
        XCTAssertEqual(allSmart["include-all"] as? Bool, true)
        XCTAssertEqual(allSmart["type"] as? String, "url-test")
    }

    /// 含锚点（lsr 产物常态）的成员字段同样保留。
    func testAnchorFormRetainsEmptyPoolSemantics() throws {
        let yaml = """
        x-base: &base { type: smart, use: [link1], empty-fallback: REJECT, exclude-filter: 'TRIAL' }
        proxy-groups:
          - { <<: *base, name: Merged, interval: 300 }
        rules:
          - 'MATCH,Merged'
        """
        let outcome = SmartGroupAdapter.adapt(yaml)
        guard case let .adapted(result) = outcome else {
            return XCTFail("合并键带入的 smart 组应可降级，实际：\(outcome)")
        }
        let groups = try Yams.load(yaml: result.yaml) as? [String: Any]
        let merged = try XCTUnwrap((groups?["proxy-groups"] as? [[String: Any]])?.first)
        XCTAssertEqual(merged["type"] as? String, "url-test")
        XCTAssertEqual(merged["empty-fallback"] as? String, "REJECT", "合并键带入的空池语义保留")
        XCTAssertEqual(merged["exclude-filter"] as? String, "TRIAL")
    }

    // MARK: - Candidate context in the launch chain

    private func makeModel() throws -> AppViewModel {
        let core = IdleCandidateCore()
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: core,
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: self.directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: self.directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: self.directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        return model
    }

    /// `applyCoreCapabilityAdaptationToLaunch` 按传入的二进制路径取能力记录：
    /// 候选试跑用候选二进制的记录，固定查托管文件的旧行为在无参数调用时保持。
    func testLaunchAdaptationUsesCandidateBinaryContext() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        let candidateBinary = self.home.appendingPathComponent("candidate-mihomo")
        try Data("candidate-build".utf8).write(to: candidateBinary)
        let managedBinary = self.directories.managedMihomoBinaryURL
        try Data("managed-build".utf8).write(to: managedBinary)

        let config = self.directories.configDirectoryURL.appendingPathComponent("smart.yaml")
        try self.membershipYAML.data(using: .utf8)?.write(to: config, options: .atomic)

        // 只有候选有「不支持」记录：无参数（托管）不降级，按候选降级。
        XCTAssertTrue(model.coreCapabilityStore.recordSmartGroupsUnsupported(
            binaryURL: candidateBinary, version: "v1.19.36"))

        var launch = CoreLaunchConfig(path: config.path, workingDirectory: nil, overrideContent: nil)
        let managedAdapted = model.applyCoreCapabilityAdaptationToLaunch(launch)
        XCTAssertFalse(managedAdapted.isCapabilityAdapted, "托管二进制无记录时不降级（旧行为保持）")

        launch = CoreLaunchConfig(path: config.path, workingDirectory: nil, overrideContent: nil)
        let candidateAdapted = model.applyCoreCapabilityAdaptationToLaunch(
            launch, binaryURL: candidateBinary)
        XCTAssertTrue(candidateAdapted.isCapabilityAdapted, "按候选二进制记录降级")
    }

    /// 候选记录写入失败必须显式暴露（返回 false），不得假定已写成功。
    func testCandidateRecordWriteFailureIsExplicit() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        let candidateBinary = self.home.appendingPathComponent("candidate-mihomo")
        try Data("candidate-build".utf8).write(to: candidateBinary)

        // 把状态文件位置占成目录：保存必然失败。
        let stateFile = model.coreCapabilityStore.stateFileURL
        try FileManager.default.createDirectory(at: stateFile, withIntermediateDirectories: true)

        XCTAssertFalse(
            model.coreCapabilityStore.recordSmartGroupsUnsupported(binaryURL: candidateBinary, version: nil),
            "写入失败显式返回 false")
    }
}

private final class IdleCandidateCore: MihomoControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var currentStatus: CoreLifecycleStatus = .stopped

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.lock.withLock { self.currentStatus } }
    var isRunning: Bool {
        if case .running = self.status { return true }
        return false
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.lock.withLock { self.currentStatus = .running(pid: 99) }
        return .running(pid: 99)
    }

    func stop() { self.lock.withLock { self.currentStatus = .stopped } }
    func stopAsync() async { self.lock.withLock { self.currentStatus = .stopped } }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.startAsync(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }
}

import AppKit
import CryptoKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件B/C 编排层：升级互斥（写锁覆盖本地写事务中间态、查询不占锁）、本地与远程
/// 分流、首装独占落位（不覆盖并发放入的文件）、通道请求值与生效值分离（失败回退）、
/// toggleSystemProxy 互斥守卫、退出协调（可取消段取消并等待收尾、切换后等安全点）。
/// 网络经 URLProtocol 桩驱动；不读写 ~/.config/clashbarx 真实目录。
@MainActor
final class CoreTransactionOrchestrationTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!
    private var stub: TransactionStubProtocol!
    /// @AppStorage 落在 UserDefaults.standard：测试不得写入用户默认偏好——
    /// 用例前记原值、teardown 恢复（不存在的 key 移除）。
    private let observedDefaultKeys = [
        "clashbar.core.release.channel.requested",
        "clashbar.core.release.channel.effective",
        "clashbar.core.last.verified.version",
    ]
    private var savedDefaults: [String: Any?] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        for key in self.observedDefaultKeys {
            self.savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
        TransactionStubProtocol.resetStaticState()
    }

    override func tearDownWithError() throws {
        for (key, value) in self.savedDefaults {
            if let value {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        try super.tearDownWithError()
    }

    @discardableResult
    private func makeEnvironment() throws -> URL {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        self.stub = TransactionStubProtocol()
        return home
    }

    private func makeModel() throws -> AppViewModel {
        let core = TransactionTestCore()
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
        model.coreInstallationService = CoreInstallationService(session: self.stub.makeSession())
        return model
    }

    /// 官方稳定版 release JSON（资产摘要与 exeGz 夹具一致）。
    private func routeStableRelease() throws {
        let gz = Self.exeGz
        let sha = Self.sha256Hex(gz)
        self.stub.route(
            "api.github.com/repos/MetaCubeX/mihomo/releases/latest",
            json: [
                "tag_name": "v1.19.36", "prerelease": false,
                "assets": [
                    [
                        "name": "mihomo-darwin-arm64-v1.19.36.gz",
                        "digest": "sha256:\(sha)",
                        "browser_download_url":
                            "https://github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
                    ],
                ],
            ])
        self.stub.route(
            "github.com/MetaCubeX/mihomo/releases/download/v1.19.36/mihomo-darwin-arm64-v1.19.36.gz",
            data: gz)
    }

    // MARK: - Mutual exclusion（件C 统一互斥）

    func testUpgradeInFlightCoversLocalWriteTransactionPhases() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        for state in [
            CoreUpgradeState.downloading(version: "v1", progress: nil), .verifying(version: nil),
            .installing, .restoring, .rollingBack, .running,
        ] {
            model.coreUpgradeState = state
            XCTAssertTrue(model.isCoreUpgradeInFlight, "写事务中间态应占锁：\(state)")
        }

        // 查询提示与终态不占写锁；恢复失败保留提示也不算在途。
        for state in [
            CoreUpgradeState.idle, .checking, .succeeded, .alreadyLatest(version: nil),
            .cancelled(message: nil), .failed(message: "x"), .rolledBack(message: nil),
            .recoveryFailed(message: "x"),
        ] {
            model.coreUpgradeState = state
            XCTAssertFalse(model.isCoreUpgradeInFlight, "该状态不应占写锁：\(state)")
        }

        // 写锁标志独立于状态（事务首个 await 前占用，即使状态还是 checking）。
        model.coreUpgradeState = .checking
        model.coreTransactionWriteLockHeld = true
        XCTAssertTrue(model.isCoreUpgradeInFlight)
        model.coreTransactionWriteLockHeld = false
    }

    func testUpgradeCoreReturnsImmediatelyWhileTransactionInFlight() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        model.coreTransactionWriteLockHeld = true
        model.coreUpgradeState = .installing

        let before = model.coreUpgradeState
        Task { await model.upgradeCore() }

        XCTAssertEqual(model.coreUpgradeState, before, "在途事务时 upgradeCore 直接返回")
        XCTAssertTrue(self.stub.requestedPaths.isEmpty, "不应发起任何网络请求")
    }

    // MARK: - Local routing（B1）

    /// 本地目标走本地事务（只访问官方 API），不调用远程 POST /upgrade。
    func testUpgradeCoreLocalTargetDoesNotCallRemoteAPI() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        self.stub.route("api.github.com/repos/MetaCubeX/mihomo/releases/latest", status: 403, data: Data())

        await model.upgradeCore()

        guard case .failed = model.coreUpgradeState else {
            return XCTFail("本地事务失败应置 failed，实际：\(model.coreUpgradeState)")
        }
        XCTAssertEqual(
            self.stub.requestedPaths, ["/repos/MetaCubeX/mihomo/releases/latest"],
            "本地目标只访问官方发布 API，不触发远程 /upgrade")
    }

    // MARK: - First install（B1 行 1，D3）

    func testFirstInstallDownloadsAndPlacesExclusively() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        try self.routeStableRelease()
        let model = try self.makeModel()

        await model.upgradeCore()

        XCTAssertEqual(model.coreUpgradeState, .succeeded)
        let managed = self.directories.managedMihomoBinaryURL
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: managed.path), "独占落位后可执行")
        XCTAssertEqual(try Data(contentsOf: managed).count, Self.exeGzPayloadSize)
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.core_upgrade.installed") },
            "安装成功与启动成功分开显示")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.core_upgrade.need_config") },
            "无配置时提示导入")
        XCTAssertEqual(model.managedCoreAvailability, .installedNotRunning)
        XCTAssertEqual(model.effectiveCoreChannel, .stable)
        XCTAssertEqual(model.lastVerifiedCoreVersion, "v1.19.36")
    }

    /// 首装绝不覆盖：目标已存在（并发放入）时中止并保留用户文件。
    func testFirstInstallRefusesExistingManagedFile() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        try self.routeStableRelease()
        let model = try self.makeModel()
        let managed = self.directories.managedMihomoBinaryURL
        try Data("user-placed-core".utf8).write(to: managed, options: .atomic)

        await model.upgradeCore()

        XCTAssertEqual(
            try String(contentsOf: managed, encoding: .utf8), "user-placed-core", "并发放入的文件必须保留")
        guard case .failed = model.coreUpgradeState else {
            return XCTFail("目标已存在应中止：\(model.coreUpgradeState)")
        }
    }

    // MARK: - Channel split（件C）

    /// 失败不写新通道：请求值回退到生效值，生效通道保持。
    func testFailedTransactionDoesNotWriteNewChannel() async throws {
        let home = try self.makeEnvironment()
        let model = try self.makeModel()
        self.stub.route("api.github.com/repos/MetaCubeX/mihomo/releases/latest", status: 403, data: Data())
        model.effectiveCoreChannelRaw = CoreReleaseChannel.stable.rawValue

        model.setCoreReleaseChannel(.alpha)
        try await Self.waitForTerminalUpgradeState(model)

        XCTAssertEqual(model.effectiveCoreChannel, .stable, "失败不写新通道（生效值）")
        XCTAssertEqual(model.requestedCoreChannel, .stable, "失败后请求值回退到生效值")
    }

    /// 轮询等待事务到达终态（避免 coreTransactionTask 赋值前的竞态）。
    private static func waitForTerminalUpgradeState(_ model: AppViewModel) async throws {
        for _ in 0..<100 {
            switch model.coreUpgradeState {
            case .failed, .succeeded, .alreadyLatest, .cancelled, .rolledBack, .recoveryFailed:
                return
            default:
                try await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        XCTFail("事务未在预期时间内到达终态：\(model.coreUpgradeState)")
    }

    // MARK: - Guard on system proxy（件C 互斥表）

    func testToggleSystemProxyBlockedDuringLocalTransaction() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        model.coreTransactionWriteLockHeld = true
        model.coreUpgradeState = .installing

        await model.toggleSystemProxy(true)

        XCTAssertFalse(model.isProxySyncing, "在途写事务时本地系统代理写入返回忙（不进入同步）")
    }

    // MARK: - Exit coordination（B4）

    func testExitCoordinationCancelsCancellablePhaseAndWaits() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        let finished = LockedFlag()
        model.coreTransactionTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            finished.set()
        }
        model.coreUpgradeState = .downloading(version: "v1.19.36", progress: nil)

        await model.coordinatedShutdownForApplicationTermination()

        XCTAssertTrue(finished.value, "可取消段取消并等待收尾")
    }

    /// 切换段（不可取消）：退出协调等待任务到安全点（不取消）。
    func testExitCoordinationWaitsForNonCancellablePhase() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        let completed = LockedFlag()
        let work = Task {
            // 模拟不可取消段：忽略取消，跑到安全点。
            try? await Task.sleep(nanoseconds: 150_000_000)
            completed.set()
        }
        model.coreTransactionTask = work
        model.coreUpgradeState = .installing

        await model.coordinatedShutdownForApplicationTermination()

        XCTAssertTrue(completed.value, "切换后等待安全点（不提前取消）")
        XCTAssertFalse(work.isCancelled, "切换段不得被退出协调取消")
    }

    /// 取消入口只作用于可取消段：切换段调用取消是 no-op。
    func testCancelLocalTransactionIsNoOpInNonCancellablePhase() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        let cancelled = LockedFlag()
        let work = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            cancelled.set()
        }
        model.coreTransactionTask = work
        model.coreUpgradeState = .installing

        model.cancelLocalCoreTransaction()
        try? await Task.sleep(nanoseconds: 80_000_000)

        XCTAssertFalse(cancelled.value, "切换段取消入口为 no-op")
        work.cancel()
    }

    // MARK: - Availability（件C）

    func testRefreshManagedCoreAvailabilityDistinguishesStates() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()

        await model.refreshManagedCoreAvailability()
        XCTAssertEqual(model.managedCoreAvailability, .missing)

        let managed = self.directories.managedMihomoBinaryURL
        try Data("core".utf8).write(to: managed, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: managed.path)
        await model.refreshManagedCoreAvailability()
        XCTAssertEqual(model.managedCoreAvailability, .installedNotRunning)

        // 符号链接按文件异常诊断，不当缺失覆盖。
        try? FileManager.default.removeItem(at: managed)
        try Data("core".utf8).write(to: self.home.appendingPathComponent("real-core"), options: .atomic)
        try FileManager.default.createSymbolicLink(
            at: managed, withDestinationURL: self.home.appendingPathComponent("real-core"))
        await model.refreshManagedCoreAvailability()
        XCTAssertEqual(model.managedCoreAvailability, .irregular(reasonKey: "symbolic_link"))
    }

    // MARK: - Readiness version matching（B3 步 6）

    func testMatchesExpectedCoreVersion() {
        XCTAssertTrue(AppViewModel.matchesExpectedCoreVersion(running: "1.19.36", expected: "v1.19.36"))
        XCTAssertTrue(AppViewModel.matchesExpectedCoreVersion(running: "v1.19.36", expected: "1.19.36"))
        XCTAssertFalse(AppViewModel.matchesExpectedCoreVersion(running: "1.19.34", expected: "v1.19.36"))
        XCTAssertTrue(AppViewModel.matchesExpectedCoreVersion(running: "alpha-65f9593", expected: "alpha-65f9593"))
        XCTAssertFalse(AppViewModel.matchesExpectedCoreVersion(running: "alpha-aaaaaaa", expected: "alpha-65f9593"))
        XCTAssertFalse(AppViewModel.matchesExpectedCoreVersion(running: "1.19.36", expected: "alpha-65f9593"))
    }

    // MARK: - Helpers

    private static let exeGz = Data(
        base64Encoded: "H4sIAAAAAAAC/zv/6+0/HgYGRgYgYGIYBaNgFIwCBChIrMzJT0yhkAIALTngHWYEAAA=")!
    private static let exeGzPayloadSize = 1126

    private static func sha256Hex(_ data: Data) -> String {
        CryptoKit.SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

private final class LockedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var stored = false

    var value: Bool {
        self.lock.withLock { self.stored }
    }

    func set() {
        self.lock.withLock { self.stored = true }
    }
}

private final class TransactionTestCore: MihomoControlling, @unchecked Sendable {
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

private final class TransactionStubProtocol: URLProtocol {
    private struct Route {
        let status: Int
        let data: Data
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var routes: [String: Route] = [:]
    private nonisolated(unsafe) static var requested: [String] = []

    static func resetStaticState() {
        self.lock.withLock {
            Self.routes.removeAll()
            Self.requested.removeAll()
        }
    }

    var requestedPaths: [String] {
        Self.lock.withLock { Self.requested }
    }

    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TransactionStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    func route(_ hostAndPath: String, status: Int = 200, data: Data) {
        Self.lock.withLock { Self.routes[hostAndPath] = Route(status: status, data: data) }
    }

    func route(_ hostAndPath: String, json: [String: Any]) {
        // swiftlint:disable:next force_try
        self.route(hostAndPath, data: try! JSONSerialization.data(withJSONObject: json))
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let key = "\(url.host ?? "")\(url.path)"
        let route = Self.lock.withLock { () -> Route? in
            Self.requested.append(url.path)
            return Self.routes[key]
        }
        let response = HTTPURLResponse(
            url: url, statusCode: route?.status ?? 404, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Length": String(route?.data.count ?? 0)])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if let data = route?.data, !data.isEmpty {
            client.urlProtocol(self, didLoad: data)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

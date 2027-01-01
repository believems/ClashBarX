import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// 件J J1：删除正在连接的远程机后，会话必须离开这台机器——
/// 预览模式切回本地；纯远程仪表盘模式接到列表里的下一台（没有则清空）。
/// 修复前只清了存储里的活动目标，界面回到本地语义，数据仍连着已删除的机器。
@MainActor
final class RemoteMachineRemovalTests: XCTestCase {
    func testRemovingActiveMachineInPreviewModeSwitchesSessionBackToLocal() async throws {
        let (model, home) = try Self.makeModel()
        defer { Self.tearDown(model, home: home) }
        let machine = RemoteMachine(name: "A", host: "10.0.0.1")
        model.remoteMachineStore.addMachine(machine)
        model.activateRemoteDashboard(machine)
        XCTAssertTrue(model.isRemoteTarget)

        await model.removeRemoteMachine(machine)

        XCTAssertFalse(model.remoteMachineStore.machines.contains { $0.id == machine.id })
        XCTAssertTrue(model.remoteMachineStore.activeTarget.isLocal)
        XCTAssertFalse(model.isRemoteTarget)
        XCTAssertEqual(model.controller, model.localExternalControllerDisplay)
    }

    /// 纯远程仪表盘模式没有本地可切：删掉当前机器后接到下一台。
    func testRemovingActiveMachineInDashboardModeFallsBackToRemainingMachine() async throws {
        let (model, home) = try Self.makeModel()
        defer { Self.tearDown(model, home: home) }
        model.remoteMachineStore.startupMode = .dashboard
        model.isRemoteOnly = true
        let first = RemoteMachine(name: "A", host: "10.0.0.1")
        let second = RemoteMachine(name: "B", host: "10.0.0.2")
        model.remoteMachineStore.addMachine(first)
        model.remoteMachineStore.addMachine(second)
        model.activateRemoteDashboard(first)

        await model.removeRemoteMachine(first)

        XCTAssertEqual(model.remoteMachineStore.activeTarget, .remote(second))
        XCTAssertEqual(model.controller, second.controllerAddress)
        XCTAssertTrue(model.showsDashboard)
    }

    /// 纯远程仪表盘模式删掉最后一台：会话清空，不残留已删除机器的地址。
    func testRemovingLastMachineInDashboardModeClearsSession() async throws {
        let (model, home) = try Self.makeModel()
        defer { Self.tearDown(model, home: home) }
        model.remoteMachineStore.startupMode = .dashboard
        model.isRemoteOnly = true
        let only = RemoteMachine(name: "A", host: "10.0.0.1")
        model.remoteMachineStore.addMachine(only)
        model.activateRemoteDashboard(only)

        await model.removeRemoteMachine(only)

        XCTAssertTrue(model.remoteMachineStore.machines.isEmpty)
        XCTAssertEqual(model.controller, "")
    }

    /// 切回本地与其他核心操作互斥：切不动时不能删，否则会话仍连着已不存在的机器。
    func testRemovingActiveMachineIsBlockedWhileMachineSwitchIsNotAllowed() async throws {
        let (model, home) = try Self.makeModel()
        defer { Self.tearDown(model, home: home) }
        let machine = RemoteMachine(name: "A", host: "10.0.0.1")
        model.remoteMachineStore.addMachine(machine)
        model.activateRemoteDashboard(machine)
        model.coreActionState = .restarting
        XCTAssertFalse(model.canSwitchMachine)

        await model.removeRemoteMachine(machine)

        XCTAssertTrue(model.remoteMachineStore.machines.contains { $0.id == machine.id }, "切换被阻塞时不应删除")
        XCTAssertTrue(model.isRemoteTarget)

        model.coreActionState = .idle
        await model.removeRemoteMachine(machine)
        XCTAssertFalse(model.remoteMachineStore.machines.contains { $0.id == machine.id }, "阻塞解除后应可删除")
    }

    /// 删的不是当前机器：会话不动。
    func testRemovingInactiveMachineKeepsCurrentSession() async throws {
        let (model, home) = try Self.makeModel()
        defer { Self.tearDown(model, home: home) }
        let current = RemoteMachine(name: "A", host: "10.0.0.1")
        let other = RemoteMachine(name: "B", host: "10.0.0.2")
        model.remoteMachineStore.addMachine(current)
        model.remoteMachineStore.addMachine(other)
        model.activateRemoteDashboard(current)

        await model.removeRemoteMachine(other)

        XCTAssertFalse(model.remoteMachineStore.machines.contains { $0.id == other.id })
        XCTAssertEqual(model.remoteMachineStore.activeTarget, .remote(current))
        XCTAssertEqual(model.controller, current.controllerAddress)
    }

    private static func makeModel() throws -> (AppViewModel, URL) {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let suiteName = "test.remote.removal.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: RemovalStubCore(status: .stopped),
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
                session: session, defaults: suite,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.localExternalControllerDisplay = "127.0.0.1:1"
        return (model, home)
    }

    private static func tearDown(_ model: AppViewModel, home: URL) {
        model.cancelPolling()
        model.startupRefreshTask?.cancel()
        model.apiClient = nil
        try? FileManager.default.removeItem(at: home)
    }
}

private final class RemovalStubCore: MihomoControlling, @unchecked Sendable {
    private let currentStatus: CoreLifecycleStatus
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.currentStatus }
    var isRunning: Bool {
        if case .running = self.currentStatus { return true }
        return false
    }

    init(status: CoreLifecycleStatus) {
        self.currentStatus = status
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.currentStatus
    }

    func stop() {}

    func stopAsync() async {}

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        false
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.currentStatus
    }
}

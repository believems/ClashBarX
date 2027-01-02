import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// 件L3（上游 Sitoi/ClashBar PR #134 适配）流量流看门狗与唤醒路径：
/// WS 缺失或长时间无新数据时强制重建并刷新网络监视器、恢复日志 10 分钟节流、
/// 看门狗随流量流生命周期启停（面板收起且纯图标不留守）、系统唤醒重建监视器
/// 并重算采集策略。不读写真实 ~/.config/clashbarx（临时目录隔离）；
/// 涉及 @AppStorage 键在 setUp 记录、tearDown 恢复。
@MainActor
final class TrafficStreamWatchdogTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!
    private var core: WatchdogTestCore!
    private var monitorFactory: PathMonitorFactory!
    private let clock = MutableClock()
    private var savedDefaults: [String: Any?] = [:]

    private let observedDefaultKeys = [
        "clashbar.statusbar.display.mode",
    ]

    override func setUp() async throws {
        try await super.setUp()
        try self.setUpEnvironment()
    }

    override func tearDown() async throws {
        self.tearDownEnvironment()
        try await super.tearDown()
    }

    @MainActor
    private func setUpEnvironment() throws {
        for key in self.observedDefaultKeys {
            self.savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        self.core = WatchdogTestCore()
        self.monitorFactory = PathMonitorFactory()
    }

    @MainActor
    private func tearDownEnvironment() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        for (key, value) in self.savedDefaults {
            if let value {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        self.home = nil
        self.directories = nil
        self.core = nil
        self.monitorFactory = nil
    }

    private func makeModel() -> AppViewModel {
        guard let directories = self.directories,
              let core = self.core,
              let monitorFactory = self.monitorFactory
        else {
            fatalError("测试环境未初始化")
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: core,
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(
                monitorFactory: { monitorFactory.make() }),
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
        let clock = self.clock
        model.streamCoordinator.now = { clock.current }
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return model
    }

    // MARK: - 看门狗判定

    func test_enforce_rebuilds_traffic_stream_when_websocket_missing() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.startTrafficStream()
        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"])

        model.cancelStream(.traffic)
        XCTAssertNil(model.streamCoordinator.streamWebSocketTasks["traffic"])

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"])
        model.cancelPolling()
    }

    func test_enforce_rebuilds_traffic_stream_when_stale() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.startTrafficStream()
        let startedAt = model.streamCoordinator.streamStartedAt["traffic"]
        XCTAssertNotNil(startedAt)

        self.clock.advance(20)
        model.enforceTrafficStreamFreshnessIfNeeded()

        let rebuiltAt = model.streamCoordinator.streamStartedAt["traffic"]
        XCTAssertNotNil(rebuiltAt)
        XCTAssertNotEqual(rebuiltAt, startedAt, "15 秒无新数据应强制重建流量流")
        XCTAssertEqual(rebuiltAt, self.clock.current)
        model.cancelPolling()
    }

    func test_enforce_skips_when_traffic_data_is_fresh() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.startTrafficStream()
        self.clock.advance(20)
        // 模拟最近一帧收包（receiveLoop 收包后更新 streamLastPayloadAt）。
        model.streamCoordinator.streamLastPayloadAt["traffic"] = self.clock.current
        let startedAt = model.streamCoordinator.streamStartedAt["traffic"]

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertEqual(model.streamCoordinator.streamStartedAt["traffic"], startedAt, "数据持续更新不应重建")
        model.cancelPolling()
    }

    func test_enforce_skips_when_panel_hidden_and_icon_only() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = false
        XCTAssertEqual(model.statusBarDisplayMode, .iconOnly)

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertNil(model.streamCoordinator.streamWebSocketTasks["traffic"])
        XCTAssertTrue(self.monitorFactory.created.isEmpty)
    }

    func test_enforce_skips_when_core_stopped() {
        let model = self.makeModel()
        model.isPanelPresented = true
        XCTAssertFalse(self.core.isRunning)
        XCTAssertFalse(model.isRemoteTarget)

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertNil(model.streamCoordinator.streamWebSocketTasks["traffic"])
        XCTAssertTrue(self.monitorFactory.created.isEmpty)
    }

    // MARK: - 恢复时刷新网络监视器

    func test_enforce_reactivates_network_monitor_when_not_monitoring() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.cancelStream(.traffic)

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertEqual(self.monitorFactory.created.count, 1)
        XCTAssertTrue(model.isNetworkReachabilityMonitoring)
        model.cancelPolling()
    }

    func test_enforce_restarts_network_monitor_when_already_monitoring() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateNetworkReachabilityMonitoringState()
        XCTAssertEqual(self.monitorFactory.created.count, 1)
        let first = self.monitorFactory.created[0]
        model.cancelStream(.traffic)

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertEqual(self.monitorFactory.created.count, 2, "看门狗恢复时应刷新网络监视器")
        XCTAssertEqual(first.cancelCallCount, 1)
        model.cancelPolling()
    }

    // MARK: - 恢复日志节流

    func test_recovery_log_is_throttled() {
        let model = self.makeModel()
        let recoveryMessage = model.tr("log.stream.traffic_recovered")

        model.logTrafficStreamRecoveryThrottled()
        model.logTrafficStreamRecoveryThrottled()

        XCTAssertEqual(model.errorLogs.filter { $0.message == recoveryMessage }.count, 1)

        model.trafficWatchdogLogThrottleInterval = 0
        model.logTrafficStreamRecoveryThrottled()

        XCTAssertEqual(model.errorLogs.filter { $0.message == recoveryMessage }.count, 2)
    }

    // MARK: - 系统唤醒路径

    func test_handleSystemDidWake_restarts_monitor_and_recalculates_policy() async throws {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateNetworkReachabilityMonitoringState()
        XCTAssertEqual(self.monitorFactory.created.count, 1)
        let first = self.monitorFactory.created[0]

        model.handleSystemDidWake()

        XCTAssertEqual(self.monitorFactory.created.count, 2, "唤醒应重建网络可达监视器")
        XCTAssertEqual(first.cancelCallCount, 1)
        // 重建后原 handler 仍注册：新监视器派发的状态直达模型。
        self.monitorFactory.created[1].simulate(.online)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(model.networkReachabilityStatus, .online)
        // 采集策略已重算：流量流启用时看门狗任务随策略建立。
        XCTAssertNotNil(model.trafficWatchdogTask)
        model.cancelPolling()
    }

    func test_handleSystemDidWake_flushes_pending_traffic_snapshot() {
        let model = self.makeModel()
        model.pendingTrafficPayload = Data(#"{"up":11,"down":22}"#.utf8)

        model.handleSystemDidWake()

        XCTAssertEqual(model.traffic.up, 11)
        XCTAssertEqual(model.traffic.down, 22)
        model.cancelPolling()
    }

    // MARK: - 看门狗周期任务

    func test_watchdog_periodic_task_rebuilds_missing_traffic_stream() async throws {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.trafficWatchdogIntervalNanoseconds = 50_000_000
        model.updateDataAcquisitionPolicy()
        XCTAssertNotNil(model.trafficWatchdogTask)
        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"])

        model.cancelStream(.traffic)
        XCTAssertNil(model.streamCoordinator.streamWebSocketTasks["traffic"])

        for _ in 0..<100 {
            if model.streamCoordinator.streamWebSocketTasks["traffic"] != nil { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"], "看门狗应自动重建缺失的流量流")
        model.cancelPolling()
    }

    func test_watchdog_task_stops_when_traffic_stream_policy_disabled() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateDataAcquisitionPolicy()
        XCTAssertNotNil(model.trafficWatchdogTask)

        model.isPanelPresented = false
        model.updateDataAcquisitionPolicy()

        // 面板收起且纯图标：流量流停，看门狗不留守。
        XCTAssertNil(model.trafficWatchdogTask)
        model.cancelPolling()
    }

    func test_cancelPolling_stops_watchdog() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateDataAcquisitionPolicy()
        XCTAssertNotNil(model.trafficWatchdogTask)

        model.cancelPolling()

        XCTAssertNil(model.trafficWatchdogTask)
    }
}

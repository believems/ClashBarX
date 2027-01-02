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
        // 重建后原 handler 仍注册：新监视器派发的状态直达模型
        // （有界轮询等待主 actor 消化回调）。
        self.monitorFactory.created[1].simulate(.online)
        for _ in 0..<100 {
            if model.networkReachabilityStatus == .online { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(model.networkReachabilityStatus, .online, "1 秒内有界轮询未观察到 online")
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

        // 看门狗 5 秒巡检一轮；上限取三倍周期，高负载下不让调度延迟误判为未重建。
        for _ in 0..<300 {
            if model.streamCoordinator.streamWebSocketTasks["traffic"] != nil { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertNotNil(
            model.streamCoordinator.streamWebSocketTasks["traffic"], "看门狗应自动重建缺失的流量流")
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

    // MARK: - 评审修正（I-1/M-1/M-2）

    func test_handleSystemDidWake_does_not_start_monitor_in_remote_only_mode() {
        let model = self.makeModel()
        model.isRemoteOnly = true

        model.handleSystemDidWake()

        XCTAssertTrue(
            self.monitorFactory.created.isEmpty, "纯远程模式本地监视链按设计挂起，唤醒不得拉起")
        XCTAssertFalse(model.isNetworkReachabilityMonitoring)
        model.cancelPolling()
    }

    func test_enforce_does_not_reactivate_monitor_in_remote_only_mode() {
        let model = self.makeModel()
        model.isRemoteOnly = true
        self.core.forceRunning()
        model.isPanelPresented = true
        model.cancelStream(.traffic)

        model.enforceTrafficStreamFreshnessIfNeeded()

        XCTAssertTrue(self.monitorFactory.created.isEmpty, "看门狗恢复也不得拉起本地监视器")
        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"], "流量流重建不受影响")
        model.cancelPolling()
    }

    func test_enforce_throttles_network_monitor_reactivation() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateNetworkReachabilityMonitoringState()
        XCTAssertEqual(self.monitorFactory.created.count, 1)
        model.cancelStream(.traffic)

        model.enforceTrafficStreamFreshnessIfNeeded()
        XCTAssertEqual(self.monitorFactory.created.count, 2)

        // 时钟推进 59 秒（不足 60 秒节流间隔）：看门狗再次恢复时不重建监视器。
        self.clock.advance(59)
        model.cancelStream(.traffic)
        model.enforceTrafficStreamFreshnessIfNeeded()
        XCTAssertEqual(self.monitorFactory.created.count, 2, "60 秒内不应重复重建监视器")
        XCTAssertNotNil(model.streamCoordinator.streamWebSocketTasks["traffic"], "流量流本身仍被重建")

        // 时钟再推进 1 秒（累计 60 秒）：恢复路径可再重建监视器。
        self.clock.advance(1)
        model.cancelStream(.traffic)
        model.enforceTrafficStreamFreshnessIfNeeded()
        XCTAssertEqual(self.monitorFactory.created.count, 3)
        model.cancelPolling()
    }

    func test_handleSystemDidWake_ignores_monitor_reactivation_throttle() {
        let model = self.makeModel()
        self.core.forceRunning()
        model.isPanelPresented = true
        model.updateNetworkReachabilityMonitoringState()
        XCTAssertEqual(self.monitorFactory.created.count, 1)

        model.handleSystemDidWake()
        XCTAssertEqual(self.monitorFactory.created.count, 2)

        self.clock.advance(1)
        model.handleSystemDidWake()
        XCTAssertEqual(
            self.monitorFactory.created.count, 3, "唤醒路径不受 60 秒节流，每次都取新鲜状态")
        model.cancelPolling()
    }

    /// 评审 M-2（重修，按发起来源）：仅看门狗发起的那次重建尝试的错误日志最多每 10 分钟
    /// 一条（注入时钟推进窗口）；非看门狗路径与非 traffic 流一律照常；标记在错误判定
    /// 与不带参调用时消费。测试方法保持同步——真 WS 的异步失败在断言后才派发，不污染计数。
    func test_traffic_stream_error_log_throttling_by_initiation_source() {
        let model = self.makeModel()
        model.configureStreamCoordinator()

        // 看门狗发起的重建尝试：置标记。
        model.startTrafficStream(initiatedByWatchdog: true)
        XCTAssertTrue(model.trafficStreamErrorLogWatchdogAttempt)

        // 首条错误照常记录，并开启 10 分钟窗口；标记在首次错误判定后消费。
        model.streamCoordinator.onStartError("traffic", NSError(domain: "test", code: 1))
        XCTAssertEqual(model.errorLogs.count, 1)
        XCTAssertFalse(model.trafficStreamErrorLogWatchdogAttempt)

        // 窗口内后续看门狗尝试的错误不记。
        model.startTrafficStream(initiatedByWatchdog: true)
        model.streamCoordinator.onDisconnect("traffic", "connection lost")
        XCTAssertEqual(model.errorLogs.count, 1)

        // 非看门狗路径即使处于窗口内也照常记录（不带参调用即清标记）。
        model.startTrafficStream()
        XCTAssertFalse(model.trafficStreamErrorLogWatchdogAttempt)
        model.streamCoordinator.onDisconnect("traffic", "connection lost")
        XCTAssertEqual(model.errorLogs.count, 2)

        // 非 traffic 流不受 traffic 标记影响。
        model.startTrafficStream(initiatedByWatchdog: true)
        model.streamCoordinator.onStartError("logs", NSError(domain: "test", code: 1))
        XCTAssertEqual(model.errorLogs.count, 3)
        XCTAssertTrue(model.trafficStreamErrorLogWatchdogAttempt, "非 traffic 错误不消费 traffic 标记")

        // 窗口过后（注入时钟推进 10 分钟）看门狗尝试可再记。
        self.clock.advance(601)
        model.streamCoordinator.onDisconnect("traffic", "connection lost")
        XCTAssertEqual(model.errorLogs.count, 4)
        model.cancelPolling()
    }

    /// 第四笔：首包到达清看门狗错误日志标记——抽出的收包处理方法使该路径可直测。
    func test_first_traffic_payload_clears_watchdog_error_log_flag() {
        let model = self.makeModel()
        model.configureStreamCoordinator()

        // 看门狗发起尝试 + 窗口内已有看门狗错误时间戳（标记若未清，后续错误将被抑制）。
        model.startTrafficStream(initiatedByWatchdog: true)
        model.lastTrafficStreamWatchdogErrorLogAt = model.streamCoordinator.now()

        model.handleTrafficStreamPayload(Data(#"{"up":3,"down":5}"#.utf8))
        XCTAssertFalse(model.trafficStreamErrorLogWatchdogAttempt, "首包到达即清看门狗标记")

        // 随后的 traffic 错误不再被抑制（窗口虽开启，但来源已非看门狗）。
        model.streamCoordinator.onDisconnect("traffic", "connection lost")
        XCTAssertEqual(model.errorLogs.count, 1)
        model.cancelPolling()
    }
}

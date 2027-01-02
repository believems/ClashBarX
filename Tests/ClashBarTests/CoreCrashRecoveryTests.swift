import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件G（CORE_UPGRADE_SPEC r11）：内核异常退出退避自启的编排层。
/// 退出回调身份与代次核对（旧进程的延迟回调不改写新会话）、单一恢复任务、
/// 启动前计次与失败消费（启动抛错／握手超时不依赖再收到一次退出回调）、
/// 各抑制条件（含临时互斥结束后重新判定、用户主动停止后不恢复）、
/// 预算耗尽与连续失败后的最终提示、旧状态无法安全恢复保持停止。
/// 网络经 URLProtocol 桩驱动；不读写 ~/.config/clashbarx 真实目录；
/// @AppStorage／defaults 涉及键在 setUp 记录、tearDown 恢复。
@MainActor
final class CoreCrashRecoveryTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!
    private var stub: CrashStubProtocol!
    private var core: CrashRecoveryTestCore!
    /// 评审 M11：非模态弹窗呈现探针记录（断言「弹过恰好一次」）。
    private let alertProbe = NonModalAlertProbeBox()
    private let observedDefaultKeys = [
        "clashbar.last.success.config.path",
        "clashbar.settings.editable.snapshot.v1",
        "clashbar.memoryguard.thresholdmb",
        "clashbar.tun.stack",
        // 评审 I4：选择配置路径时 resolveSelectedConfigPath 会写入该键。
        "clashbar.config.selected.filename",
        // 评审 M3：resolveSelectedConfigPath 的 legacy 迁移分支会永久删除该键。
        "clashbar.config.selected",
    ]
    private nonisolated(unsafe) var savedDefaults: [String: Any?] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        for key in self.observedDefaultKeys {
            self.savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
        CrashStubProtocol.resetStaticState()
    }

    override func tearDownWithError() throws {
        for (key, value) in self.savedDefaults {
            if let value {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        try super.tearDownWithError()
    }

    /// 每用例独立环境（临时 home 目录、桩与替身内核）。
    private func makeEnvironment() throws {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        self.stub = CrashStubProtocol()
        self.core = CrashRecoveryTestCore()
    }

    private func makeModel() -> AppViewModel {
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: self.core,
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
        let probe = self.alertProbe
        model.nonModalAlertPresentedHandler = { kind in
            probe.record(kind)
        }
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: self.stub.makeSession())
        // 测试节奏：极小退避与轮询间隔；就绪握手超时缩短。
        model.coreCrashRecoveryTiming = .test
        model.coreCrashRestartPolicy = CoreCrashRestartPolicy(retryDelays: [0.05, 0.05, 0.05])
        return model
    }

    /// 有选中配置的环境（就绪握手经 /version 桩返回成功）。
    private func installSelectedConfig(model: AppViewModel) throws {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        let config = self.directories.configDirectoryURL.appendingPathComponent("plain.yaml")
        try Data("""
        mixed-port: 7890
        proxy-groups:
        - name: Picker
          type: select
          proxies:
          - DIRECT
        rules:
        - MATCH,Picker
        """.utf8).write(to: config, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(config)
        self.stub.route("127.0.0.1/version", json: ["version": "v1.19.34"])
    }

    /// 登记一个运行中的受管会话（模拟此前已成功启动的内核）。
    private func makeRunningSession(model: AppViewModel, pid: Int32, generation: UInt64) {
        self.core.forceRunning(pid: pid, generation: generation)
        model.registerManagedCoreSession(startStatus: .running(pid: pid))
    }

    /// 模拟受管内核异常退出：进程已死（真实 CoreService 在回调送达前已清理进程），
    /// 随后退出上报到达 MainActor。
    private func crashManagedCore(model: AppViewModel, pid: Int32, generation: UInt64, code: Int32 = 1) {
        self.core.simulateExit()
        model.handleManagedCoreTermination(self.terminationReport(pid: pid, generation: generation, code: code))
    }

    private func terminationReport(pid: Int32, generation: UInt64, code: Int32 = 1) -> ManagedCoreTerminationReport {
        ManagedCoreTerminationReport(exitCode: code, pid: pid, startTime: nil, launchGeneration: generation)
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 30,
        _ condition: () -> Bool) async -> Bool
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return condition()
    }

    // MARK: - 身份与代次核对（R7：旧进程的延迟回调不改写新会话）

    /// 旧 pid 的延迟回调不清洗新会话状态（状态、任务均不动）。
    func testStaleTerminationReportFromOldPidDoesNotTouchNewSession() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        model.statusText = "Running"
        model.apiStatus = .healthy
        self.makeRunningSession(model: model, pid: 100, generation: 2)
        model.statusText = "Running"
        model.apiStatus = .healthy

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        XCTAssertEqual(model.statusText, "Running", "旧 pid 的延迟回调不得改写新会话状态")
        XCTAssertEqual(model.apiStatus, .healthy)
        XCTAssertNil(model.coreCrashRecoveryTask, "旧 pid 回调不得安排恢复任务")

        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "旧 pid 回调不得触发自启")
    }

    /// 旧代次的延迟回调（pid 复用场景）同样被忽略。
    func testStaleTerminationReportFromOldGenerationDoesNotTouchNewSession() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        self.makeRunningSession(model: model, pid: 99, generation: 2)
        model.statusText = "Running"
        model.apiStatus = .healthy

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        XCTAssertEqual(model.statusText, "Running")
        XCTAssertEqual(model.apiStatus, .healthy)
        XCTAssertNil(model.coreCrashRecoveryTask)

        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(self.core.startCalls, 0)
    }

    /// 无登记会话（防御路径）：保留既有清理与告警，但不安排自启。
    func testReportWithoutRegisteredSessionKeepsLegacyCleanupWithoutRecovery() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        XCTAssertEqual(model.statusText, "Failed")
        XCTAssertEqual(model.apiStatus, .failed)
        XCTAssertEqual(model.lastCoreFailureAlertKey, "core-process-terminated", "防御路径保留既有告警")
        XCTAssertNil(model.coreCrashRecoveryTask, "无登记会话不安排恢复")

        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(self.core.startCalls, 0)
    }

    // MARK: - 单一恢复任务与自启

    /// 匹配的异常退出安排单一恢复任务并自启成功（内部步骤、就绪握手、引导完成）。
    func testMatchingReportSchedulesSingleRecoveryTaskAndRestartsCore() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let restarted = await self.waitUntil {
            self.core.startCalls == 1 && model.statusText == "Running" && self.core.isRunning
        }
        XCTAssertTrue(restarted, "恢复任务应经内部启动步骤完成自启")
        XCTAssertEqual(model.coreCrashRestartPolicy.state.consecutiveFailures, 0, "成功结束本次重试")
        XCTAssertEqual(model.coreCrashRestartPolicy.state.launchTimes.count, 1, "成功不清空滚动记录")
        XCTAssertEqual(model.managedCoreSession, ManagedCoreSessionRecord(pid: 200, launchGeneration: 2))
        XCTAssertNotEqual(
            model.lastCoreFailureAlertKey,
            "core-process-terminated",
            "可恢复阶段不弹每轮失败弹窗")

        // 单一任务：不再重复启动。
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 1, "单一恢复任务（R7）")
    }

    /// 评审 I5：件G 自启链就绪后登记运行产物（源路径＝选中配置；无进程账本时
    /// 无 /rules 核验，就绪即登记——startCore 形态）。
    func testCrashRecoveryRegistersRunningLaunchAfterReadiness() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        let configPath = try XCTUnwrap(model.configService.selectedConfig?.path)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let restarted = await self.waitUntil {
            model.statusText == "Running" && model.runningLaunch != nil
        }
        XCTAssertTrue(restarted, "自启完成并登记运行产物")
        XCTAssertEqual(model.runningLaunch?.sourcePath, configPath, "登记的源路径＝选中配置")
        XCTAssertEqual(model.runningLaunch?.launch.path, configPath, "无账本时原配置按路径提交")
        XCTAssertNil(model.runningLaunch?.content)
    }

    /// 评审 I3/I5：自启链 /rules 核验失败不登记（口径同统一提交点——未生效产物
    /// 不得被当作「已确认产物」；/rules 桩不可达即核验失败路径）。
    func testCrashRecoveryDoesNotRegisterWhenProcessRulesVerificationFails() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        // 启用中的进程账本：自启产物 isProcessOverridden → 走 /rules 核验。
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let finished = await self.waitUntil {
            model.statusText == "Running" && model.managedCoreSession != nil
        }
        XCTAssertTrue(finished, "核验失败不阻断自启完成（指纹作废＋日志提示）")
        XCTAssertNil(model.runningLaunch, "核验失败不得登记运行产物")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message == model.tr("process.unverified") },
            "核验失败有日志提示")
    }

    /// 启动抛错由恢复任务消费：按退避序列重试三次后停止并给出最终一次提示。
    func testLaunchThrowIsConsumedAndRetriesThenStops() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        self.core.startError = MihomoBinaryResolutionError.binaryNotFound(expectedDirectory: "/tmp/none")

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let stopped = await self.waitUntil {
            self.core.startCalls == 3
                && model.lastCoreFailureAlertKey == "core-crash-recovery-stopped"
        }
        XCTAssertTrue(stopped, "退避三次后停止并提示（实际启动尝试 3 次，得到 \(self.core.startCalls)）")
        XCTAssertEqual(model.coreCrashRestartPolicy.state.consecutiveFailures, 3)
        XCTAssertNil(model.managedCoreSession, "停止后撤销会话登记")

        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(self.core.startCalls, 3, "停止后不再发起第四次自启")
    }

    /// 握手超时由恢复任务消费（不依赖再收到一次退出回调）。
    func testHandshakeTimeoutIsConsumedByRecoveryTask() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.core.forceRunning(pid: 99, generation: 1)
        model.registerManagedCoreSession(startStatus: .running(pid: 99))
        // 已就绪路径经 /version 桩；握手超时路径不给 /version 路由（404）。
        CrashStubProtocol.resetStaticState()

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let stopped = await self.waitUntil(timeout: 30) {
            self.core.startCalls == 3
                && model.lastCoreFailureAlertKey == "core-crash-recovery-stopped"
        }
        XCTAssertTrue(stopped, "握手超时按失败消费并退避三次后停止（实际 \(self.core.startCalls) 次）")
    }

    /// 旧状态无法安全恢复（配置校验失败）：保持停止；带详情的校验弹窗只弹一次，
    /// 不安全收尾降为状态栏横幅＋日志（评审 I2），不回退未保护配置。
    func testUnsafeConfigKeepsStoppedWithPrompt() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.core.validationError = MihomoConfigValidationError.failed(
            exitCode: 1, details: "proxy group[0]: unsupported type: unknown")
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let finished = await self.waitUntil {
            model.statusItemBanner != nil && model.managedCoreSession == nil
        }
        XCTAssertTrue(finished, "配置无法安全恢复时保持停止并以横幅提示")
        XCTAssertEqual(self.core.startCalls, 0, "不得回退到未经保护的配置（不启动）")
        XCTAssertNil(model.managedCoreSession)
        XCTAssertEqual(model.statusText, "Failed")
        XCTAssertNotEqual(
            model.lastCoreFailureAlertKey,
            "core-crash-recovery-unsafe",
            "校验失败已弹过带详情的窗，不安全收尾不再弹第二次窗（评审 I2）")
        // 评审 M11：以呈现探针断言「配置校验失败窗弹过恰好一次」（原先只能证明
        // 没弹第二次窗）。
        XCTAssertEqual(
            self.alertProbe.count("config-validation-failed"),
            1,
            "配置校验失败窗恰好呈现一次")
        XCTAssertEqual(
            model.statusItemBanner?.primaryDetail,
            model.tr("app.config.validation_failed.startup", "plain.yaml"),
            "横幅保留失败详情")
    }

    /// 无选中配置：旧状态无法安全恢复，保持停止并提示。
    func testMissingConfigKeepsStoppedWithPrompt() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let finished = await self.waitUntil {
            model.lastCoreFailureAlertKey == "core-crash-recovery-unsafe"
        }
        XCTAssertTrue(finished)
        XCTAssertEqual(self.core.startCalls, 0)
        XCTAssertNil(model.managedCoreSession)
    }

    // MARK: - 熔断（D8 预算）

    /// 滚动窗口预算耗尽：不再自启，最终一次提示。
    func testBudgetExhaustedRefusesWithFinalPrompt() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        let now = CoreCrashClock.now()
        model.coreCrashRestartPolicy.state.launchTimes = [now - 10, now - 5, now - 1]

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        let refused = await self.waitUntil {
            model.lastCoreFailureAlertKey == "core-crash-recovery-stopped"
        }
        XCTAssertTrue(refused, "窗口内预算耗尽后停止并提示")
        XCTAssertEqual(self.core.startCalls, 0)
        XCTAssertNil(model.managedCoreSession)
    }

    // MARK: - 抑制条件（只推迟，结束后重新判定）

    /// 升级写事务在途：不并发拉起；事务结束后由恢复任务重新判定并自启。
    func testRecoverySuppressedDuringUpgradeTransactionAndResumesAfter() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        model.coreTransactionWriteLockHeld = true

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "升级事务在途时不并发拉起")

        model.coreTransactionWriteLockHeld = false
        let resumed = await self.waitUntil { self.core.startCalls == 1 }
        XCTAssertTrue(resumed, "临时互斥结束后由唯一负责人重新判定并恢复")
    }

    /// 内核操作进行中（重启中）：不并发拉起；结束后恢复。
    func testRecoverySuppressedDuringCoreActionAndResumesAfter() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        model.coreActionState = .restarting

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "启动／重启进行中不并发拉起")

        model.coreActionState = .idle
        let resumed = await self.waitUntil { self.core.startCalls == 1 }
        XCTAssertTrue(resumed)
    }

    /// 内存守护已熔断：不并发拉起；解除后恢复。
    func testRecoverySuppressedWhileMemoryGuardTrippedAndResumesAfter() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        var engine = MemoryGuardEngine(thresholdBytes: 500 * 1_048_576)
        engine.state.tripped = true
        model.memoryGuardEngine = engine

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "内存守护熔断期间不拉起")

        var untripped = MemoryGuardEngine(thresholdBytes: 500 * 1_048_576)
        untripped.state.tripped = false
        model.memoryGuardEngine = untripped
        let resumed = await self.waitUntil { self.core.startCalls == 1 }
        XCTAssertTrue(resumed)
    }

    /// 网络恢复流程已接管：不并发拉起；接管结束后恢复。
    func testRecoverySuppressedWhileNetworkRecoveryOwnsRestart() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        model.shouldResumeCoreAfterNetworkRecovery = true

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "网络恢复流程接管期间不并发拉起")

        model.shouldResumeCoreAfterNetworkRecovery = false
        let resumed = await self.waitUntil { self.core.startCalls == 1 }
        XCTAssertTrue(resumed)
    }

    /// 远程目标（预览／纯远程）：不并发拉起；切回本地后恢复。
    func testRecoverySuppressedWhileDashboardShownAndResumesAfter() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        // 本地崩溃（任务已安排）后再切到远程目标：任务被抑制（推迟）。
        self.crashManagedCore(model: model, pid: 99, generation: 1)
        model.isRemoteOnly = true

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "切机期间不并发拉起（不把一次切机当永久停止）")

        model.isRemoteOnly = false
        let resumed = await self.waitUntil { self.core.startCalls == 1 }
        XCTAssertTrue(resumed, "切回本地后由唯一负责人重新判定")
    }

    /// 崩溃发生时已在远程目标：沿用既有行为（不清理也不安排本地自启）。
    func testCrashWhileDashboardShownDoesNotScheduleRecovery() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        model.isRemoteOnly = true

        self.core.simulateExit()
        model.statusText = "Running"
        model.handleManagedCoreTermination(self.terminationReport(pid: 99, generation: 1))

        XCTAssertNil(model.coreCrashRecoveryTask, "远程目标下的退出不安排本地自启")
        XCTAssertEqual(model.statusText, "Running", "沿用既有仪表盘行为（不清理本地状态）")

        model.isRemoteOnly = false
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "没有恢复任务，切回本地也不自动拉起")
    }

    /// 未完成的升级恢复待对账：不并发拉起；对账收尾后恢复。
    func testRecoverySuppressedWhileTransactionPendingReconciliation() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        let store = CoreTransactionRecordStore(stateDirectory: self.directories.stateDirectoryURL)
        try store.save(CoreTransactionRecord(
            transactionID: "g1",
            startedAt: Date(),
            channel: .stable,
            version: "v1.19.36",
            wasRunning: true,
            isFirstInstall: false,
            oldFile: CoreTransactionDigest(contentSHA256: "old", size: 10),
            newFile: CoreTransactionDigest(contentSHA256: "new", size: 10),
            stagedPath: "/tmp/stage",
            managedPath: "/tmp/managed",
            phase: .switching,
            outcome: nil))

        self.crashManagedCore(model: model, pid: 99, generation: 1)

        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "未完成的升级恢复待对账时不拉起")
        XCTAssertNotNil(store.load(), "对账记录保留（测试期间无消费方）")
    }

    // MARK: - 运行意愿撤销（绝不自动恢复）

    /// 用户手动停止后不恢复（旧任务的退避等待被停止收尾打断）。
    func testManualStopCancelsRecovery() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        model.coreCrashRestartPolicy = CoreCrashRestartPolicy(retryDelays: [0.5, 0.5, 0.5])
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)
        await model.stopCore(trigger: .manual)

        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "用户主动停止绝不能被自动恢复")
        XCTAssertNil(model.managedCoreSession)
    }

    /// 退出应用取消恢复任务。
    func testQuitCancelsRecovery() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        model.coreCrashRestartPolicy = CoreCrashRestartPolicy(retryDelays: [0.5, 0.5, 0.5])
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)
        model.cancelOwnedTasks()

        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "退出应用取消恢复任务")
    }

    /// 新会话已在跑（外部启动成功）：旧任务不再恢复。
    func testRunningCoreStopsOldRecoveryTask() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        model.coreCrashRestartPolicy = CoreCrashRestartPolicy(retryDelays: [0.5, 0.5, 0.5])
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)

        self.crashManagedCore(model: model, pid: 99, generation: 1)
        // 外部启动成功（如网络恢复／手动启动）：登记新会话并运行。
        self.makeRunningSession(model: model, pid: 100, generation: 2)

        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(self.core.startCalls, 0, "已有新会话在跑，旧恢复任务不再自启")
    }

    // MARK: - 重置（D8：手动启动／重启／主动切换配置）

    /// 主动切换配置重置退避与滚动窗口记录（走 launchSelectedCore 完整链）。
    func testConfigSwitchResetsCrashRestartPolicy() async throws {
        try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: self.home) }
        let model = self.makeModel()
        try self.installSelectedConfig(model: model)
        self.makeRunningSession(model: model, pid: 99, generation: 1)
        let now = CoreCrashClock.now()
        model.coreCrashRestartPolicy.state.launchTimes = [now - 10, now - 5, now - 1]
        model.coreCrashRestartPolicy.state.consecutiveFailures = 3

        await model.launchSelectedCore(trigger: .configSwitch)

        XCTAssertEqual(
            model.coreCrashRestartPolicy.state,
            CoreCrashRestartPolicy.State(),
            "主动切换配置重置退避与窗口记录")
        // 完整重启链已走到内部启动段（测试环境下 teardown 重建的 apiClient 不经
        // 注入桩，就绪握手必然超时进失败收尾——会话登记断言由
        // testMatchingReportSchedulesSingleRecoveryTaskAndRestartsCore 覆盖）。
        XCTAssertEqual(self.core.startCalls, 1, "切换配置经内部启动步骤启动新会话")
    }
}

// MARK: - Test doubles

/// 评审 M11：非模态弹窗呈现记录盒（测试注入的只读探针）。
final class NonModalAlertProbeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var kinds: [String] = []

    func record(_ kind: String) {
        self.lock.withLock { self.kinds.append(kind) }
    }

    func count(_ kind: String) -> Int {
        self.lock.withLock { self.kinds.filter { $0 == kind }.count }
    }
}

private final class CrashRecoveryTestCore: MihomoControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var currentStatus: CoreLifecycleStatus = .stopped
    private var generation: UInt64 = 0
    private var startCallCount = 0
    private var nextPid: Int32 = 199

    /// 注入的启动错误（启动抛错路径）。
    var startError: Error?
    /// 注入的校验错误（旧状态无法安全恢复路径）。
    var validationError: Error?

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.lock.withLock { self.currentStatus } }
    var isRunning: Bool {
        if case .running = self.status { return true }
        return false
    }

    var currentLaunchGeneration: UInt64 { self.lock.withLock { self.generation } }
    var startCalls: Int { self.lock.withLock { self.startCallCount } }

    func forceRunning(pid: Int32, generation: UInt64) {
        self.lock.withLock {
            self.currentStatus = .running(pid: pid)
            self.generation = generation
            self.nextPid = max(self.nextPid, pid)
        }
    }

    /// 模拟进程死亡（代次保留——旧代次的延迟回调仍可构造）。
    func simulateExit() {
        self.lock.withLock { self.currentStatus = .stopped }
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {
        if let validationError {
            throw validationError
        }
    }

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.lock.withLock {
            self.startCallCount += 1
            self.generation += 1
            self.nextPid += 1
        }
        if let startError {
            throw startError
        }
        self.lock.withLock {
            self.currentStatus = .running(pid: self.nextPid)
        }
        return self.status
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

private final class CrashStubProtocol: URLProtocol {
    private struct Route {
        let status: Int
        let data: Data
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var routes: [String: Route] = [:]

    static func resetStaticState() {
        self.lock.withLock {
            Self.routes.removeAll()
        }
    }

    func route(_ hostAndPath: String, json: [String: Any]) {
        // swiftlint:disable:next force_try
        let data = try! JSONSerialization.data(withJSONObject: json)
        Self.lock.withLock {
            Self.routes[hostAndPath] = Route(status: 200, data: data)
        }
    }

    func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CrashStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    // swiftlint:disable:next static_over_final_class
    override class func canInit(with request: URLRequest) -> Bool { true }
    // swiftlint:disable:next static_over_final_class
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let key = "\(url.host ?? "")\(url.path)"
        let route = Self.lock.withLock { Self.routes[key] }
        let response = HTTPURLResponse(
            url: url,
            statusCode: route?.status ?? 404,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Length": String(route?.data.count ?? 0)])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if let data = route?.data, !data.isEmpty {
            client.urlProtocol(self, didLoad: data)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

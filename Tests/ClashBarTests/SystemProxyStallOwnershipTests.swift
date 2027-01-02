import AppKit
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// v1.5 件M（CORE_UPGRADE_SPEC r13）：系统代理所有权凭据与内核停摆处置。
/// 覆盖 V1-M：凭据写入后强退重载对账、关闭开关与释放删凭据、凭据目标与系统
/// 不符删凭据且不写系统、未确认写入按读回判定、凭据写入失败保留内存保护并告警、
/// 三条停摆路径与抑制窗口、D23／D24 两态行为与恢复意愿、释放失败凭据保留并
/// 持续提示、凭据损坏不自动清理、横幅显示期间切换开关不追溯已完成的处置。
/// 系统代理读写全部经替身；不触碰真实系统代理设置与 Helper。
@MainActor
final class SystemProxyStallOwnershipTests: XCTestCase {
    private struct ApplyCall: Equatable {
        let enabled: Bool
        let host: String
        let ports: SystemProxyPorts
    }

    /// 系统代理服务替身：configured＝系统当前是否为凭据目标，enabled＝系统当前
    /// 是否有任何代理生效，snapshot＝系统实际快照（启动对账按它与凭据比对）。
    /// applyError／configuredError 注入「写入未确认」与「读回失败」故障。
    private final class StallRecordingSystemProxyService: SystemProxyServicing, @unchecked Sendable {
        private let lock = NSLock()
        private var configured: Bool
        private var enabled: Bool
        private var snapshot: SystemProxySnapshot
        private var applyError: (any Error)?
        private var configuredError: (any Error)?
        private var snapshotError: (any Error)?
        private var applyCalls: [ApplyCall] = []
        private var clearBlockingCalls = 0
        private var installCalls = 0

        init(
            configured: Bool,
            enabled: Bool,
            snapshot: SystemProxySnapshot = SystemProxySnapshot(configurations: []))
        {
            self.configured = configured
            self.enabled = enabled
            self.snapshot = snapshot
        }

        var calls: [ApplyCall] { self.lock.withLock { self.applyCalls } }
        var clearBlockingCallCount: Int { self.lock.withLock { self.clearBlockingCalls } }
        var installOrUpdateHelperCallCount: Int { self.lock.withLock { self.installCalls } }

        func setConfigured(_ value: Bool) { self.lock.withLock { self.configured = value } }
        func setApplyError(_ error: (any Error)?) { self.lock.withLock { self.applyError = error } }
        func setConfiguredError(_ error: (any Error)?) { self.lock.withLock { self.configuredError = error } }
        func setSnapshotError(_ error: (any Error)?) { self.lock.withLock { self.snapshotError = error } }

        func readSnapshot() throws -> SystemProxySnapshot {
            if let snapshotError = self.lock.withLock({ self.snapshotError }) {
                throw snapshotError
            }
            return self.lock.withLock { self.snapshot }
        }

        func apply(enabled: Bool, host: String, ports: SystemProxyPorts) async throws {
            self.lock.withLock {
                self.applyCalls.append(ApplyCall(enabled: enabled, host: host, ports: ports))
                self.enabled = enabled
            }
            if let applyError = self.lock.withLock({ self.applyError }) {
                throw applyError
            }
        }

        func isEnabled() async throws -> Bool { self.lock.withLock { self.enabled } }

        func readActiveDisplay() async throws -> String? { nil }

        func readExceptionsList() async throws -> [String] { [] }

        func setExceptionsList(_ exceptions: [String]) async throws {}

        func installOrUpdateHelper() async throws -> HelperInstallOutcome {
            self.lock.withLock { self.installCalls += 1 }
            return .confirmed
        }

        func readHelperHealthSnapshot() async -> SystemProxyHelperHealthSnapshot {
            SystemProxyHelperHealthSnapshot(
                helperInstalled: true,
                processRunning: true,
                installedVersion: ProxyHelperConstants.helperVersion,
                expectedVersion: ProxyHelperConstants.helperVersion,
                failureReason: nil,
                rawMessage: nil)
        }

        func isConfigured(host: String, ports: SystemProxyPorts) async throws -> Bool {
            if let configuredError = self.lock.withLock({ self.configuredError }) {
                throw configuredError
            }
            return self.lock.withLock { self.configured }
        }

        func clearBlocking(timeout: TimeInterval) -> Bool {
            self.lock.withLock {
                self.clearBlockingCalls += 1
                return true
            }
        }
    }

    /// 停止态内核替身（M2 谓词要求内核不在运行；凭据写入用例另行使用
    /// SelectionTestSupport 的运行态替身）。
    private final class StoppedStubCore: MihomoControlling, @unchecked Sendable {
        var detectedBinaryPath: String? { nil }
        var status: CoreLifecycleStatus { .stopped }
        var isRunning: Bool { false }

        func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

        func startAsync(
            configPath: String,
            workingDirectory: URL?,
            controller: String) async throws -> CoreLifecycleStatus
        {
            .running(pid: 4321)
        }

        func stop() {}

        func stopAsync() async {}

        func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
            true
        }

        func restartAsync(
            configPath: String,
            workingDirectory: URL?,
            controller: String) async throws -> CoreLifecycleStatus
        {
            .running(pid: 4321)
        }
    }

    private var home: URL?

    /// 涉及的 defaults 键（凭据、迁移源、退出恢复、两个停摆开关）：用例首次
    /// makeModel 时逐键快照并清零、addTeardownBlock 恢复（FailoverWiringTests
    /// 的写法），不污染真实 UserDefaults。同用例后续 makeModel 不再清零——
    /// 「写凭据后强退重建模型」场景需要键跨模型存活（XCTest 每用例独立实例，
    /// 标志无需复位）。
    private static let observedDefaultKeys = [
        "clashbar.system_proxy.ownership.v1",
        "clashbar.system_proxy.expected_target.v1",
        "clashbar.system_proxy.enabled_on_quit",
        "clashbar.systemproxy.keep_when_core_stops",
        "clashbar.systemproxy.keep_dangling_on_launch",
    ]

    private var defaultsIsolated = false

    private func isolateDefaultsOnce() {
        guard !self.defaultsIsolated else { return }
        self.defaultsIsolated = true
        let saved = Self.observedDefaultKeys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        for key in Self.observedDefaultKeys {
            UserDefaults.standard.removeObject(forKey: key)
        }
        self.addTeardownBlock {
            for (key, value) in saved {
                if let value {
                    UserDefaults.standard.set(value, forKey: key)
                } else {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
            SelectionRouterURLProtocol.reset()
        }
    }

    private func makeModel(
        systemProxyService: SystemProxyServicing,
        core: (any MihomoControlling)? = nil) throws -> AppViewModel
    {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.home = home
        self.addTeardownBlock {
            try? FileManager.default.removeItem(at: home)
        }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let configPath = directories.configDirectoryURL.appendingPathComponent("sample.yaml")
        try Data("mode: rule\n".utf8).write(to: configPath)

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)

        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
            configImportService: ConfigImportService())
        configService.setConfigDirectory(directories.configDirectoryURL)

        let dependencies = AppDependencies(
            processManager: core ?? StoppedStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
            systemProxyService: systemProxyService,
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
            clashbarLogStore: AppLogStore(
                logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(
                logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        self.isolateDefaultsOnce()
        // 生产路径在 startLocalSession 装载凭据；测试不经完整启动链，显式装载。
        model.loadSystemProxyOwnershipFromPersistence()
        return model
    }

    /// 与凭据目标（host＋三端口一致）完全匹配的系统快照。
    private static func matchingSnapshot(host: String, port: Int) -> SystemProxySnapshot {
        let dictionary: [String: Any] = [
            "HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
            "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port,
            "SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port,
        ]
        return SystemProxySnapshot(configurations: [
            SystemProxySnapshot.Configuration(dictionary: dictionary),
        ])
    }

    /// 他方代理快照（用户手动设置的第三方代理）。
    private static func foreignSnapshot() -> SystemProxySnapshot {
        SystemProxySnapshot(configurations: [
            SystemProxySnapshot.Configuration(dictionary: [
                "HTTPEnable": 1, "HTTPProxy": "10.0.0.9", "HTTPPort": 9999,
            ]),
        ])
    }

    private static func allPorts(_ port: Int) -> SystemProxyPorts {
        SystemProxyPorts(httpPort: port, httpsPort: port, socksPort: port)
    }

    /// 运行态内核＋可通过的 API 桩（凭据写入需要控制器可用）。
    private func makeRunningModel(systemProxyService: SystemProxyServicing) throws -> AppViewModel {
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7890}".utf8)))
        }
        return try self.makeModel(systemProxyService: systemProxyService, core: RunningStubCore())
    }

    private func writeStamp(_ model: AppViewModel) -> SystemProxyWriteStamp {
        SystemProxyWriteStamp(client: model.apiClient!, controller: model.controller)
    }

    private func hasWarningLog(_ model: AppViewModel) -> Bool {
        model.errorLogs.contains { $0.level == "warning" || $0.level == "error" }
    }

    // MARK: - M1 凭据持久化与写入路径

    /// 凭据写入后强退（重新构造模型模拟重启）：凭据可读，内存所有权以凭据为准，
    /// 不改写系统（D24 默认开档）。
    func testCredentialSurvivesForceQuitAndReadoptsOnLaunch() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let writer = try self.makeRunningModel(systemProxyService: service)
        try await writer.applySystemProxy(
            enabled: true, host: "127.0.0.1", ports: Self.allPorts(7890), stamp: self.writeStamp(writer))
        XCTAssertNotNil(writer.systemProxyOwnershipRecord)
        XCTAssertNotNil(
            UserDefaults.standard.data(forKey: writer.systemProxyOwnershipKey),
            "凭据应已落盘（defaults 键）")

        // 强退：不执行任何 forget，直接丢弃旧模型；新模型模拟下次启动。
        let reloader = StallRecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: reloader)

        await model.reconcileSystemProxyOwnershipOnLaunch()

        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7890))
        XCTAssertEqual(
            model.systemProxyExpectedTarget,
            SystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890)))
        XCTAssertNotNil(model.systemProxyOwnershipRecord)
        XCTAssertEqual(model.systemProxyStallNotice, .dangling, "D24 默认开：启动横幅提示遗留代理")
        XCTAssertTrue(reloader.calls.isEmpty, "对账一致时不得改写系统")
    }

    /// 凭据目标与系统实际不符（用户已改用别的代理）：删凭据、不触碰系统设置。
    func testLaunchReconcileDropsCredentialWhenSystemDiffers() async throws {
        let service = StallRecordingSystemProxyService(
            configured: false, enabled: true, snapshot: Self.foreignSnapshot())
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.reconcileSystemProxyOwnershipOnLaunch()

        XCTAssertNil(model.systemProxyOwnershipRecord, "系统已是他方代理：凭据应删除")
        XCTAssertNil(model.managedSystemProxy)
        XCTAssertNil(model.systemProxyStallNotice)
        XCTAssertTrue(service.calls.isEmpty, "不触碰系统设置")
    }

    /// 系统代理已全部关闭（用户手动关闭）：同样删凭据、不写系统。
    func testLaunchReconcileDropsCredentialWhenSystemProxyDisabled() async throws {
        let service = StallRecordingSystemProxyService(configured: false, enabled: false)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.reconcileSystemProxyOwnershipOnLaunch()

        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertNil(model.systemProxyStallNotice)
        XCTAssertTrue(service.calls.isEmpty)
    }

    /// 读不回系统实际（SCPreferences 失败）：凭据保留、不装内存所有权、无横幅。
    func testLaunchReconcileKeepsCredentialWhenReadFails() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        service.setSnapshotError(SystemProxyServiceError.configurationUnavailable)

        await model.reconcileSystemProxyOwnershipOnLaunch()

        XCTAssertNotNil(model.systemProxyOwnershipRecord, "无法证伪时凭据保留")
        XCTAssertNil(model.managedSystemProxy)
        XCTAssertTrue(service.calls.isEmpty)
    }

    /// 应用内关闭开关（applySystemProxy(enabled: false)）成功：同步删除凭据。
    func testDisableViaApplyDeletesCredential() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        try await model.applySystemProxy(enabled: false, host: "127.0.0.1", ports: .disabled)

        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertNil(UserDefaults.standard.data(forKey: model.systemProxyOwnershipKey))
        XCTAssertNil(model.managedSystemProxy)
    }

    /// 释放（releaseManagedSystemProxy）的早退分支（系统已非本库目标）：
    /// 内存所有权置空的同时删除凭据，不触碰系统。
    func testReleaseEarlyExitDeletesCredential() async throws {
        let service = StallRecordingSystemProxyService(configured: false, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        let wasEnabled = try await model.releaseManagedSystemProxy()

        XCTAssertFalse(wasEnabled)
        XCTAssertNil(model.systemProxyOwnershipRecord, "置空内存所有权的路径同步删凭据")
        XCTAssertNil(model.managedSystemProxy)
        XCTAssertTrue(service.calls.isEmpty, "系统已非本库目标：不写系统")
    }

    /// 释放成功（走 applySystemProxy(enabled: false)）：删凭据。
    func testReleaseSuccessDeletesCredential() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        let wasEnabled = try await model.releaseManagedSystemProxy()

        XCTAssertTrue(wasEnabled)
        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertEqual(service.calls, [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)])
    }

    // MARK: - M1 未确认写入的读回判定

    /// 写入未确认（XPC 失败）但系统仍是本库目标：保留凭据并标「未确认」。
    func testUnconfirmedWriteKeepsCredentialMarkedUnconfirmed() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeRunningModel(systemProxyService: service)
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))

        do {
            try await model.applySystemProxy(
                enabled: true, host: "127.0.0.1", ports: Self.allPorts(7890), stamp: self.writeStamp(model))
            XCTFail("写入未确认应向上抛出")
        } catch {
            // 预期：错误向上传播，由调用方按失败处置。
        }

        let record = model.systemProxyOwnershipRecord
        XCTAssertNotNil(record)
        XCTAssertEqual(record?.target, SystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890)))
        XCTAssertEqual(record?.unconfirmed, true)
        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1", "内存保护保留")
    }

    /// 写入未确认且系统并非本库目标（写入未生效）：删凭据、放下内存所有权。
    func testUnconfirmedWriteDropsCredentialWhenSystemDiffers() async throws {
        let service = StallRecordingSystemProxyService(configured: false, enabled: false)
        let model = try self.makeRunningModel(systemProxyService: service)
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))

        do {
            try await model.applySystemProxy(
                enabled: true, host: "127.0.0.1", ports: Self.allPorts(7890), stamp: self.writeStamp(model))
            XCTFail("写入未确认应向上抛出")
        } catch {}

        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertNil(model.managedSystemProxy)
    }

    /// 凭据写入失败（持久化不可用）：保留内存保护并记告警日志。
    func testCredentialPersistFailureKeepsMemoryGuardAndWarns() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeRunningModel(systemProxyService: service)
        model.systemProxyOwnershipPersistHook = { _ in false }

        try await model.applySystemProxy(
            enabled: true, host: "127.0.0.1", ports: Self.allPorts(7890), stamp: self.writeStamp(model))

        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1", "内存保护保留")
        XCTAssertNotNil(model.systemProxyOwnershipRecord, "内存中的凭据仍在")
        XCTAssertTrue(self.hasWarningLog(model), "写入失败应记告警日志")
    }

    // MARK: - M2 三条停摆路径与抑制窗口

    /// 启动失败收尾（reconcileCoreAfterFailedLaunch）：三条件成立出横幅，凭据保留。
    func testFailedLaunchSettlementShowsDanglingBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .stopped, previousAPIStatus: .unknown)

        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
        XCTAssertNotNil(model.systemProxyOwnershipRecord, "D23 默认开：凭据保留")
        XCTAssertTrue(service.calls.isEmpty, "保留档不释放系统代理")
    }

    /// 配置校验失败拒绝启动（handleConfigValidationFailure）：出横幅。
    func testConfigValidationFailureShowsDanglingBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.handleConfigValidationFailure(configPath: "/tmp/sample.yaml", details: "boom")

        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
    }

    /// 放弃自启（finishCoreCrashRecoveryRefused）：出横幅。
    func testCrashRecoveryRefusedShowsDanglingBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.finishCoreCrashRecoveryRefused(reason: .consecutiveFailuresExhausted)

        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
    }

    /// 件G 重试期间（恢复任务在途）：不出横幅。
    func testRecoveryTaskInFlightSuppressesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        let gateTask = Task<Void, Never> { try? await Task.sleep(for: .seconds(60)) }
        model.coreCrashRecoveryTask = gateTask
        defer { gateTask.cancel() }

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .stopped, previousAPIStatus: .unknown)

        XCTAssertNil(model.systemProxyStallNotice, "重试期间不出横幅")
    }

    /// 待重新判定期间（会自动拉起内核的活跃流程在）：不出横幅。
    func testAutomaticRevivalFlowsSuppressBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        model.shouldResumeCoreAfterNetworkRecovery = true
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertNil(model.systemProxyStallNotice, "网络恢复接管期间不出横幅")

        model.shouldResumeCoreAfterNetworkRecovery = false
        model.coreTransactionWriteLockHeld = true
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertNil(model.systemProxyStallNotice, "升级写事务期间不出横幅")
        model.coreTransactionWriteLockHeld = false
    }

    /// 无凭据（正常关闭过）或内核仍在运行：不出横幅。
    func testNoCredentialOrRunningCoreSuppressesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)

        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertNil(model.systemProxyStallNotice, "无凭据不出横幅")

        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        let runningModel = try self.makeRunningModel(systemProxyService: service)
        runningModel.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        await runningModel.reconcileSystemProxyAfterCoreStall()
        XCTAssertNil(runningModel.systemProxyStallNotice, "内核运行中不出横幅")
    }

    // MARK: - D23／D24 两态行为

    /// D23 关闭：停摆处置释放系统代理、删凭据、记恢复意愿，横幅提示已关闭直连。
    func testKeepWhenCoreStopsDisabledReleasesAndPendsRecovery() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertEqual(service.calls, [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)])
        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertEqual(model.pendingCoreFeatureRecoveryState?.systemProxyEnabled, true, "恢复意愿已记")
        XCTAssertEqual(model.systemProxyStallNotice, .released)
    }

    /// D23 关闭记下的恢复意愿在内核就绪后重新开启系统代理。
    func testRecoveryIntentReopensSystemProxyAfterCoreReady() async throws {
        let service = StallRecordingSystemProxyService(configured: false, enabled: false)
        let model = try self.makeRunningModel(systemProxyService: service)
        model.pendingCoreFeatureRecoveryState = CoreFeatureRecoveryState(
            systemProxyEnabled: true, tunEnabled: false)

        await model.restoreCoreFeaturesAfterStartupIfNeeded()

        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: true, host: "127.0.0.1", ports: Self.allPorts(7890))],
            "内核就绪后应重新开启系统代理")
        XCTAssertNil(model.pendingCoreFeatureRecoveryState)
    }

    /// D24 关闭：启动对账时释放遗留代理、记恢复意愿，横幅提示就绪后重新开启。
    func testKeepDanglingOnLaunchDisabledReleasesOnLaunch() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepDanglingSystemProxyOnLaunch = false

        await model.reconcileSystemProxyOwnershipOnLaunch()

        XCTAssertEqual(service.calls, [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)])
        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertEqual(model.pendingCoreFeatureRecoveryState?.systemProxyEnabled, true)
        XCTAssertEqual(model.systemProxyStallNotice, .releasedOnLaunch)
    }

    /// 横幅显示期间切换开关不追溯已完成的处置（两个方向）。
    func testSwitchingTogglesDuringBannerDoesNotRetract() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertEqual(model.systemProxyStallNotice, .dangling)

        model.keepSystemProxyWhenCoreStops = false
        XCTAssertEqual(model.systemProxyStallNotice, .dangling, "保留档已定：切开关不追溯补释放")
        XCTAssertTrue(service.calls.isEmpty)

        let releasedModel = try self.makeModel(systemProxyService: service)
        releasedModel.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        releasedModel.keepSystemProxyWhenCoreStops = false
        await releasedModel.reconcileSystemProxyAfterCoreStall()
        XCTAssertEqual(releasedModel.systemProxyStallNotice, .released)

        releasedModel.keepSystemProxyWhenCoreStops = true
        XCTAssertEqual(releasedModel.systemProxyStallNotice, .released, "释放档已定：切开关不追溯重开")
        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)],
            "切换开关不得额外改写系统")
    }

    /// 内核就绪后横幅消失（「重启内核」成功的收尾）。
    func testCoreReadyClearsStallNotice() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertNotNil(model.systemProxyStallNotice)

        model.clearSystemProxyStallNoticeOnCoreReady()

        XCTAssertNil(model.systemProxyStallNotice)
    }

    // MARK: - M5 释放失败

    /// 释放失败（写入未确认、系统仍是本库目标）：凭据保留，横幅改为
    /// 「无法确认系统代理状态，可能仍指向 host:port」。
    func testReleaseFailureKeepsCredentialAndNotifiesUnconfirmed() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertEqual(model.systemProxyStallNotice, .releaseFailed(host: "127.0.0.1", port: 7890))
        XCTAssertNotNil(model.systemProxyOwnershipRecord, "释放失败凭据保留")
    }

    /// 释放失败后重试成功：释放、删凭据、横幅转「已关闭，当前流量直连」。
    func testRetryAfterReleaseFailureSucceeds() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertEqual(model.systemProxyStallNotice, .releaseFailed(host: "127.0.0.1", port: 7890))

        service.setApplyError(nil)
        await model.retryStalledSystemProxyRelease()

        XCTAssertEqual(
            service.calls.last,
            ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled))
        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertEqual(model.systemProxyStallNotice, .released)
    }

    /// 释放未确认且读回也失败：凭据保留、横幅为无法确认档。
    func testReleaseFailureWithUnreadableStateKeepsCredential() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))
        service.setSnapshotError(SystemProxyServiceError.configurationUnavailable)

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertEqual(model.systemProxyStallNotice, .releaseFailed(host: "127.0.0.1", port: 7890))
        XCTAssertNotNil(model.systemProxyOwnershipRecord)
    }

    // MARK: - M6 凭据损坏

    /// 凭据记录损坏：不自动清理系统代理，横幅提示归属无法确认；
    /// 退出清理（clearBlocking 兜底）也不得动系统。
    func testCorruptedCredentialDoesNotClearSystemProxy() async throws {
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        // 注入损坏的凭据数据并重跑装载（模拟下次启动 decode 失败）。
        UserDefaults.standard.set(Data("not-a-record".utf8), forKey: model.systemProxyOwnershipKey)
        model.loadSystemProxyOwnershipFromPersistence()

        XCTAssertTrue(model.systemProxyOwnershipCorrupted, "损坏应被识别")
        await model.reconcileSystemProxyOwnershipOnLaunch()
        XCTAssertEqual(model.systemProxyStallNotice, .ownershipUnknown)

        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 0, "凭据损坏时不得自动清理系统代理")
    }

    /// 归属无法确认时经应用内关闭开关（全局清理）终结损坏态：横幅清除。
    func testOwnershipUnknownResolvedByManualToggleOff() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7890}".utf8)))
        }
        let model = try self.makeModel(systemProxyService: service)
        UserDefaults.standard.set(Data("not-a-record".utf8), forKey: model.systemProxyOwnershipKey)
        model.loadSystemProxyOwnershipFromPersistence()
        await model.reconcileSystemProxyOwnershipOnLaunch()
        XCTAssertEqual(model.systemProxyStallNotice, .ownershipUnknown)

        await model.toggleSystemProxy(false)

        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)],
            "手动关闭走应用内关闭开关的全局清理")
        XCTAssertNil(model.systemProxyStallNotice)
        XCTAssertFalse(model.systemProxyOwnershipCorrupted, "损坏态终结")
    }

    /// 退出清理成功（clearBlocking）删凭据；未确认（返回 false）保留凭据由 M3 接管。
    func testShutdownClearOutcomeDrivesCredential() throws {
        let clearedService = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let clearedModel = try self.makeModel(systemProxyService: clearedService)
        clearedModel.hasStartedLocalSession = true
        clearedModel.isSystemProxyEnabled = true
        clearedModel.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        // clearBlocking 替身恒返回成功（代表系统侧确认已清）。
        clearedModel.shutdownForTermination()
        XCTAssertNil(clearedModel.systemProxyOwnershipRecord, "清理成功删凭据")

        // clearBlocking 未确认的形态：内存所有权在场但系统读回不匹配时保留凭据。
        let keptService = StallRecordingSystemProxyService(
            configured: false, enabled: true, snapshot: Self.foreignSnapshot())
        let keptModel = try self.makeModel(systemProxyService: keptService)
        keptModel.hasStartedLocalSession = true
        keptModel.isSystemProxyEnabled = true
        keptModel.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        keptModel.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        keptModel.shutdownForTermination()
        XCTAssertNotNil(keptModel.systemProxyOwnershipRecord, "未确认时凭据保留，由下次启动 M3 接管")
    }

    // MARK: - 旧记录迁移

    /// 旧版登记目标（expected_target.v1）升级迁移：读为凭据，目标口径不变。
    func testLegacyTargetRecordMigratesToOwnershipCredential() async throws {
        let legacy = SystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        let service = StallRecordingSystemProxyService(
            configured: true, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        try UserDefaults.standard.set(JSONEncoder().encode(legacy), forKey: model.systemProxyTargetKey)
        model.loadSystemProxyOwnershipFromPersistence()

        XCTAssertEqual(model.systemProxyExpectedTarget, legacy, "旧登记目标应迁移为凭据目标")
        await model.reconcileSystemProxyOwnershipOnLaunch()
        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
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

    /// 部分匹配快照（C1）：服务 A 完全匹配本库目标，服务 B 的 SOCKS 被外部改动
    /// （HTTP/HTTPS 仍指向本库）——对账与清理判定按「任一服务匹配」算本库条目。
    private static func partialMatchSnapshot(host: String, port: Int) -> SystemProxySnapshot {
        let matching: [String: Any] = [
            "HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
            "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port,
            "SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port,
        ]
        let partiallyAltered: [String: Any] = [
            "HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
            "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port,
            "SOCKSEnable": 1, "SOCKSProxy": "10.0.0.9", "SOCKSPort": 9999,
        ]
        return SystemProxySnapshot(configurations: [
            SystemProxySnapshot.Configuration(dictionary: matching),
            SystemProxySnapshot.Configuration(dictionary: partiallyAltered),
        ])
    }

    // MARK: - C1 释放前置判定与对账口径一致

    /// 部分匹配（仅 HTTP/HTTPS 匹配、SOCKS 被外部改动）驱动释放：前置判定按
    /// 对账同一口径（partial 仍属本库）执行清理，不因 Helper 全匹配口径早退。
    func testPartialMatchReleaseStillClearsSystemProxy() async throws {
        // isConfigured 返回 false＝Helper 侧全匹配口径会判「非本库」（旧实现的
        // 早退路径）；修正后前置判定走 readSnapshot 口径，释放照常执行。
        let service = StallRecordingSystemProxyService(
            configured: false, enabled: true, snapshot: Self.partialMatchSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        let wasEnabled = try await model.releaseManagedSystemProxy()

        XCTAssertTrue(wasEnabled, "部分匹配仍是本库条目：不早退")
        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)],
            "部分匹配应执行选择性清理")
        XCTAssertNil(model.systemProxyOwnershipRecord)
    }

    /// 停摆释放的早退分支（系统已非本库目标）：横幅不得谎称「已关闭直连」，
    /// 按 M5 释放失败档处置（C1 分流）。
    func testEarlyExitReleaseClearsNoticeWhenUnmanaged() async throws {
        let service = StallRecordingSystemProxyService(
            configured: false, enabled: true, snapshot: Self.foreignSnapshot())
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false

        await model.reconcileSystemProxyAfterCoreStall()

        // 释放时发现系统代理已非本应用设置：凭据已删、无物可释，清停摆横幅并
        // 记日志，不走释放失败档（复审 4）。
        XCTAssertNil(model.systemProxyStallNotice)
        XCTAssertNil(model.systemProxyOwnershipRecord)
        XCTAssertTrue(service.calls.isEmpty, "系统已非本库目标：不触碰系统设置")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message == model.tr("log.system_proxy.stall_release_not_owned") },
            "早退应记「已非本应用管理」日志")
    }

    // MARK: - 复审 1：回滚失败日志参数序

    /// 回滚失败日志的备份目录在前、原因在后（合并曾把参数抄反——本用例防回归）。
    func testRollbackFailedLogPutsBackupDirectoryBeforeReason() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)

        await model.abortSystemProxyToggleAfterInstallOutcome(
            .rollbackFailed(reason: "script exited 1", backupDirectory: "/Library/PrivilegedHelperTools/.bk"))

        let expected = model.tr(
            "log.system_proxy.helper_install_rollback_failed",
            "/Library/PrivilegedHelperTools/.bk",
            "script exited 1")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message == expected },
            "日志应为「备份目录在前、原因在后」的参数序")
    }

    // MARK: - 复审 5：速度位警示文字

    /// 停摆期速度位（speedOnly 与 iconAndSpeed 的文字区）换为简短警示文案，
    /// 恢复后速度文字回来；远程目标不换（本机警示不出）。
    func testMenuBarSpeedLinesShowWarningTextWhenStalled() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        XCTAssertEqual(model.menuBarSpeedLines.up, "0K↑")

        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertEqual(model.menuBarSpeedLines.up, model.tr("ui.menubar.proxy_stall_warning"))
        XCTAssertEqual(model.menuBarSpeedLines.down, "")

        model.clearSystemProxyStallNoticeOnCoreReady()
        XCTAssertEqual(model.menuBarSpeedLines.up, "0K↑", "恢复后速度文字回来")
    }

    // MARK: - m6 释放路径不触发助手安装

    /// 停摆自动释放（D23 关闭档）与释放未确认的补偿读回都不触发助手安装：
    /// Helper 就绪自愈只属于用户显式开关与恢复写入路径。
    func testStallReleaseDoesNotTriggerHelperInstall() async throws {
        let service = StallRecordingSystemProxyService(
            configured: false, enabled: true, snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        model.keepSystemProxyWhenCoreStops = false
        service.setApplyError(SystemProxyServiceError.helperConnectionFailed("xpc"))

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertEqual(model.systemProxyStallNotice, .releaseFailed(host: "127.0.0.1", port: 7890))
        XCTAssertEqual(
            service.installOrUpdateHelperCallCount, 0,
            "释放前置、清理与补偿读回均不得触发助手安装授权")
    }

    // MARK: - I1 状态行（菜单栏警示与系统通知）

    /// 停摆横幅挂出期间菜单栏状态项显示持续警示，横幅清除后恢复。
    func testMenuBarShowsProxyStallWarningWhileNoticeActive() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertNotNil(model.systemProxyStallNotice)
        XCTAssertTrue(model.menuBarDisplaySnapshot.showsProxyStallWarning, "横幅在期间菜单栏警示在")

        model.clearSystemProxyStallNoticeOnCoreReady()
        XCTAssertNil(model.systemProxyStallNotice)
        XCTAssertFalse(model.menuBarDisplaySnapshot.showsProxyStallWarning, "清除后警示消失")
    }

    /// 系统通知按事件粒度只发一次：横幅挂出时置位、档位切换不重发、
    /// 横幅清除（内核就绪）复位。
    func testStallNoticeNotificationArmedOncePerEvent() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        XCTAssertFalse(model.systemProxyStallNoticePosted)
        await model.reconcileSystemProxyAfterCoreStall()
        XCTAssertTrue(model.systemProxyStallNoticePosted, "事件首次出现已发通知")

        model.systemProxyStallNotice = .released
        XCTAssertTrue(model.systemProxyStallNoticePosted, "同事件档位切换不重发")

        model.clearSystemProxyStallNoticeOnCoreReady()
        XCTAssertFalse(model.systemProxyStallNoticePosted, "事件结束复位已发标记")
    }

    // MARK: - I2 恢复任务退出后补报横幅

    /// 恢复任务在「登记已撤销且内核未运行」时退出：退出路径补评估停摆处置，
    /// 横幅补出（手动启动失败被在途判定挡下的场景）。
    func testRecoveryTaskExitAfterRevocationSurfacesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        // 登记已撤销（手动停止／会话清理后）且进程停止：恢复任务首个复核直接退出。
        XCTAssertNil(model.managedCoreSession)

        XCTAssertTrue(model.ensureCoreCrashRecoveryTask())
        let surfaced = await self.waitUntil(timeout: 30) {
            model.systemProxyStallNotice != nil
        }
        XCTAssertTrue(surfaced, "任务退出路径应补报停摆横幅")
        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
    }

    // MARK: - I3 不安全状态收尾补报

    /// 放弃自启的不安全状态收尾（配置被移走等）同样触发停摆处置。
    func testUnsafeStateFinishSurfacesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.finishCoreCrashRecoveryUnsafeState(
            message: "config missing", alertAlreadyReported: true)

        XCTAssertEqual(model.systemProxyStallNotice, .dangling)
    }

    // MARK: - m3 豁免与挡位的真实驱动

    /// finishingRecoveryTask 豁免由真实在途任务驱动：任务非 nil 仍出横幅。
    func testFinishingRecoveryTaskExemptionWithLiveTask() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        let gateTask = Task<Void, Never> { try? await Task.sleep(for: .seconds(60)) }
        model.coreCrashRecoveryTask = gateTask
        defer { gateTask.cancel() }

        await model.reconcileSystemProxyAfterCoreStall(finishingRecoveryTask: true)

        XCTAssertEqual(model.systemProxyStallNotice, .dangling, "收尾豁免在途任务判定")
    }

    /// 内存守护熔断（tripped）期间不出横幅。
    func testMemoryGuardTrippedSuppressesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.memoryGuardEngine = MemoryGuardEngine(thresholdBytes: 1024)
        model.memoryGuardEngine?.state.tripped = true

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertNil(model.systemProxyStallNotice, "熔断期间不出横幅")
    }

    /// 远程目标不出本机横幅（I4：本地 notice 状态保留，不追加新横幅）。
    func testRemoteTargetSuppressesStallBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        model.controller = machine.controllerAddress
        XCTAssertTrue(model.isRemoteTarget)

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertNil(model.systemProxyStallNotice, "远程目标不出本机停摆横幅")
    }

    /// 待对账升级记录在场（自动拉起仍可能发生）不出横幅。
    func testPendingTransactionRecordSuppressesBanner() async throws {
        let service = StallRecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))
        model.pendingCoreTransactionRecordCached = true

        await model.reconcileSystemProxyAfterCoreStall()

        XCTAssertNil(model.systemProxyStallNotice, "待对账记录期间不出横幅")
    }
}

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
    /// 环境装配时记原值（每用例的 makeEnvironment 都会先清），
    /// teardown 恢复（不存在的 key 移除）。
    private let observedDefaultKeys = [
        "clashbar.core.release.channel.requested",
        "clashbar.core.release.channel.effective",
        "clashbar.core.last.verified.version",
        "clashbar.config.selected",
    ]

    @discardableResult
    private func makeEnvironment() throws -> URL {
        TransactionStubProtocol.resetStaticState()
        _ = NSApplication.shared
        let defaults = UserDefaults.standard
        let savedDefaults: [String: Any?] = self.observedDefaultKeys.reduce(into: [:]) { partial, key in
            partial[key] = defaults.object(forKey: key)
        }
        for key in self.observedDefaultKeys {
            defaults.removeObject(forKey: key)
        }
        self.addTeardownBlock {
            for (key, value) in savedDefaults {
                if let value {
                    UserDefaults.standard.set(value, forKey: key)
                } else {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
        }
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        self.stub = TransactionStubProtocol()
        return home
    }

    private func makeModel() throws -> AppViewModel {
        try self.makeModelWithCore().0
    }

    private func makeModelWithCore() throws -> (AppViewModel, TransactionTestCore) {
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
        return (model, core)
    }

    /// 有选中配置的环境（供候选试跑路径）。
    private func installSelectedConfig(model: AppViewModel) throws {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        let config = self.directories.configDirectoryURL.appendingPathComponent("plain.yaml")
        try """
        mixed-port: 7890
        proxy-groups:
        - name: Picker
          type: select
          proxies:
          - DIRECT
        rules:
        - MATCH,Picker
        """.data(using: .utf8)!.write(to: config, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(config)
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
            model.errorLogs.contains { $0.message.contains(model.tr("log.core_upgrade.installed", "v1.19.36")) },
            "安装成功与启动成功分开显示")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message == model.tr("log.core_upgrade.need_config") },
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

    /// 复审观察 1（I1 闭包拦截分支）：入口判定通过后、重载闭包执行前升级开始
    /// （取数挂起期间翻转升级状态——竞态窗口），闭包内命中升级在途并入待办，
    /// 结果 .skipped、不发生本地提交。
    func testProviderReloadDefersWhenUpgradeStartsDuringFetch() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        // 选中配置含 proxy-providers（入口的 yaml 判定通过）。
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        let config = self.directories.configDirectoryURL.appendingPathComponent("provider.yaml")
        let providerYAML = """
        mixed-port: 7890
        proxy-providers:
          p1:
            type: file
            path: ./p1.yaml
        rules:
        - MATCH,DIRECT
        """
        try Data(providerYAML.utf8).write(to: config, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(config)
        // 启用中的进程账本（合并后规则有变化 → 到达重载闭包）。
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        model.processBook = book

        let fetchModel = model
        await model.refreshProcessProviders(
            fetch: {
                // 取数期间升级开始（入口判定已通过）。
                fetchModel.coreUpgradeState = .running
                let node = ProviderProxyNode(name: "node-p1")
                let detail = ProviderDetail(
                    name: "p1", vehicleType: "file", testUrl: nil, timeout: nil,
                    updatedAt: nil, ruleCount: nil, subscriptionInfo: nil, proxies: [node])
                let listed = ProxyGroup(
                    name: "node-p1", type: "Shadowsocks", now: nil, all: [],
                    testUrl: nil, timeout: nil, icon: nil, hidden: nil, fixed: nil,
                    delayHistory: [])
                return (
                    ProviderSummary(providers: ["p1": detail]),
                    ProxyGroupsResponse(proxies: ["node-p1": listed]))
            },
            validate: { _ in })

        XCTAssertTrue(
            model.pendingConfigReloadAfterUpgrade,
            "取数期间升级开始时，重载闭包内的拦截并入待办（不静默跳过）")
        XCTAssertFalse(
            self.stub.requestedPaths.contains("/configs"),
            "被拦的重载不发生本地提交：\(self.stub.requestedPaths)")
        XCTAssertNotEqual(model.processMessage, model.tr("process.failed"), ".skipped 不走失败分支")
    }

    /// 评审 I1：升级在途时进程提供者刷新的重载并入待办（入口与 run 闭包两处
    /// 拦截同口径），不静默跳过。
    func testProviderRefreshDefersReloadDuringUpgradeTransaction() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        try self.installSelectedConfig(model: model)
        model.coreUpgradeState = .running

        await model.refreshProcessProviders()

        XCTAssertTrue(model.pendingConfigReloadAfterUpgrade, "升级在途时提供者刷新的重载并入待办")
        XCTAssertFalse(model.processMessage == model.tr("process.failed"), "未走失败分支")
    }

    /// 评审 M4：远程升级收尾同样执行 flush——远程目标下待办被清（不重算本地
    /// 重载、不发本地 PUT），本地分支的正向重算由
    /// testUpgradeTransactionFinishFlushesPendingConfigReload 覆盖。
    func testRemoteUpgradeFinishClearsPendingReloadWithoutLocalSubmit() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        try self.installSelectedConfig(model: model)
        model.statusText = "Running"
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        XCTAssertTrue(model.isRemoteTarget)

        // 升级在途时重载被拦记待办。
        model.coreUpgradeState = .running
        let outcome = await model.reloadConfig()
        XCTAssertEqual(outcome, .busy)
        XCTAssertTrue(model.pendingConfigReloadAfterUpgrade)

        // 远程升级失败收尾（无 apiClient → 请求抛错 → failed 终态）后 flush：
        // 远程目标不重算本地重载，待办清除。
        model.coreUpgradeState = .idle
        await model.upgradeCore()

        guard case .failed = model.coreUpgradeState else {
            return XCTFail("远程升级失败应置 failed：\(model.coreUpgradeState)")
        }
        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade, "远程收尾后待办清除（不重算本地重载）")
        XCTAssertFalse(
            self.stub.requestedPaths.contains("/configs"),
            "远程目标不得发生本地提交：\(self.stub.requestedPaths)")
    }

    /// 升级事务收尾（含失败收尾）重算被拦下的重载待办（T01：写锁释放后 flush）。
    func testUpgradeTransactionFinishFlushesPendingConfigReload() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        self.stub.route("127.0.0.1/configs", json: ["mode": "rule", "mixed-port": 7890])
        self.stub.route("api.github.com/repos/MetaCubeX/mihomo/releases/latest", status: 403, data: Data())
        let model = try self.makeModel()
        try self.installSelectedConfig(model: model)
        model.statusText = "Running"
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: self.stub.makeSession())

        // 升级在途时重载被拦记待办（只记一次）。
        model.coreUpgradeState = .running
        let outcome = await model.reloadConfig()
        XCTAssertEqual(outcome, .busy)
        XCTAssertTrue(model.pendingConfigReloadAfterUpgrade)

        // 事务失败收尾（403）后写锁释放：待办被重算（PUT /configs 发出、待办清空）。
        model.coreUpgradeState = .idle
        await model.upgradeCore()

        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade, "收尾后待办清空")
        XCTAssertTrue(
            self.stub.requestedPaths.contains("/configs"),
            "被拦下的重载在事务收尾后重算：\(self.stub.requestedPaths)")
    }

    /// 失败不写新通道：请求值回退到生效值，生效通道保持。
    func testFailedTransactionDoesNotWriteNewChannel() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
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
        // 上限 30 秒：高负载下避免假失败
        for _ in 0..<600 {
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

    // MARK: - I1 mutual exclusion on core actions

    /// 写事务在途时用户主动启核／重启／TUN／切模式被拦且给提示，不静默丢弃。
    func testCoreActionsRejectedWhileUpgradeInFlight() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        model.coreTransactionWriteLockHeld = true
        model.coreUpgradeState = .downloading(version: "v1.19.36", progress: nil)

        await model.startCore(trigger: .manual)
        await model.restartCore()
        await model.toggleTunMode(true)
        await model.switchMode(to: .global)

        XCTAssertTrue(
            model.errorLogs.contains {
                $0.message == model.tr("log.core_upgrade.busy", model.tr("app.primary.start"))
            },
            "被拦的操作给出「内核升级进行中」提示")

        XCTAssertFalse(model.isPrimaryCoreActionEnabled, "电源按钮在事务期间不可用")
        XCTAssertFalse(model.isTunToggleEnabled)
        XCTAssertFalse(model.isModeSwitchEnabled)
        XCTAssertFalse(model.canEnableSystemProxy)
    }

    // MARK: - I4 stage cleanup on internal failure

    /// 试跑失败（resolveStagedCandidate 内部抛出）时暂存目录由 defer 兜底清理。
    func testStagedDirectoryCleanedWhenCandidateValidationFails() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        try self.routeStableRelease()
        let (model, core) = try self.makeModelWithCore()
        try self.installSelectedConfig(model: model)
        let managed = self.directories.managedMihomoBinaryURL
        try Data("old-core".utf8).write(to: managed, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: managed.path)
        core.validationError = MihomoConfigValidationError.failed(
            exitCode: 1, details: "proxy group[0]: unsupported type: urltest")

        await model.upgradeCore()

        guard case .failed = model.coreUpgradeState else {
            return XCTFail("试跑失败应置 failed：\(model.coreUpgradeState)")
        }
        let rootChildren = try FileManager.default.contentsOfDirectory(
            atPath: self.directories.coreDirectoryURL.deletingLastPathComponent().path)
        XCTAssertFalse(
            rootChildren.contains { $0.hasPrefix("core-upgrade-stage-") },
            "试跑失败后暂存目录必须清理（I4）：\(rootChildren)")
        XCTAssertEqual(try String(contentsOf: managed, encoding: .utf8), "old-core", "旧核不动")
    }

    // MARK: - I5 baseline re-verification

    /// 下载完成、试跑通过后旧内核意外退出：基线复核中止本次升级（零次交换），
    /// 不吞退出事件（不自动恢复启动、不覆盖退出状态）。
    func testOldCoreExitDuringDownloadAbortsBeforeSwap() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        try self.routeStableRelease()
        let (model, core) = try self.makeModelWithCore()
        try self.installSelectedConfig(model: model)
        let managed = self.directories.managedMihomoBinaryURL
        try Data("old-core".utf8).write(to: managed, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: managed.path)
        core.simulateExit()

        await model.upgradeCore()

        guard case .failed = model.coreUpgradeState else {
            return XCTFail("旧核退出应中止事务：\(model.coreUpgradeState)")
        }
        XCTAssertEqual(try String(contentsOf: managed, encoding: .utf8), "old-core", "零次交换")
        let rootChildren = try FileManager.default.contentsOfDirectory(
            atPath: self.directories.coreDirectoryURL.deletingLastPathComponent().path)
        XCTAssertFalse(rootChildren.contains { $0.hasPrefix("core-upgrade-stage-") }, "暂存已清理")
        XCTAssertFalse(core.isRunning, "不自动恢复启动（退出事件不被吞掉）")
    }

    // MARK: - I2 restoration verification

    /// 关键状态恢复读回判定：期望 TUN 开启而运行时读回关闭 → 恢复失败（触发回滚的判定面）。
    func testVerificationDetectsTunRestoreFailure() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, _) = try self.makeModelWithCore()
        self.stub.route(
            "127.0.0.1/configs",
            json: ["mode": "rule", "tun": ["enable": false]])
        model.apiClient = MihomoAPIService(
            controller: model.controller, secret: nil, session: self.stub.makeSession())

        let failed = await model.verifyRestoredCoreFeatures(
            expectedTunEnabled: true, expectedSystemProxyEnabled: false)
        XCTAssertTrue(failed.tunRestoreFailed, "TUN 读回失败必须判定为恢复失败")

        let notExpected = await model.verifyRestoredCoreFeatures(
            expectedTunEnabled: false, expectedSystemProxyEnabled: false)
        XCTAssertFalse(notExpected.tunRestoreFailed)
        XCTAssertFalse(notExpected.systemProxyRestoreFailed)
    }

    // MARK: - I3 / C1 reconciliation with identity checks

    /// 未提交的交换（托管=新核、暂存侧=旧核、记录 outcome 为空）：启动对账按身份
    /// 核对后交换回一次，托管恢复旧核并写 rolledBack。
    func testReconciliationSwapsBackAndVerifiesIdentities() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        let managed = self.directories.managedMihomoBinaryURL
        let store = CoreTransactionRecordStore(stateDirectory: self.directories.stateDirectoryURL)
        try FileManager.default.createDirectory(
            at: managed.deletingLastPathComponent(),
            withIntermediateDirectories: true)

        // 交换后状态：托管=新核、暂存目录内=旧核。
        try Data("new-core".utf8).write(to: managed, options: .atomic)
        let stageDirectory = self.directories.coreDirectoryURL.deletingLastPathComponent()
            .appendingPathComponent("core-upgrade-stage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: stageDirectory, withIntermediateDirectories: true)
        let stagedOld = stageDirectory.appendingPathComponent("mihomo")
        try Data("old-core".utf8).write(to: stagedOld, options: .atomic)
        try store.save(CoreTransactionRecord(
            transactionID: "t1", startedAt: Date(), channel: .stable, version: "v1.19.36",
            wasRunning: false, isFirstInstall: false,
            oldFile: CoreTransactionDigest(
                contentSHA256: CoreUpgradeService.contentSHA256(atPath: stagedOld.path) ?? "", size: 8),
            newFile: CoreTransactionDigest(
                contentSHA256: CoreUpgradeService.contentSHA256(atPath: managed.path) ?? "", size: 8),
            stagedPath: stageDirectory.path, managedPath: managed.path,
            phase: .verifying, outcome: nil))

        await model.reconcilePendingCoreUpgradeTransactionIfNeeded()

        XCTAssertEqual(
            try String(contentsOf: managed, encoding: .utf8), "old-core", "对账交换回旧核")
        XCTAssertNil(store.load(), "交换回成功后记录收尾")
        XCTAssertFalse(FileManager.default.fileExists(atPath: stageDirectory.path), "暂存目录清理")
    }

    /// 暂存侧身份与记录不符：对账保留现场（不动托管文件、不删暂存）并提示。
    func testReconciliationKeepsSceneWhenStagedIdentityMismatches() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = try self.makeModel()
        let managed = self.directories.managedMihomoBinaryURL
        let store = CoreTransactionRecordStore(stateDirectory: self.directories.stateDirectoryURL)
        try FileManager.default.createDirectory(
            at: managed.deletingLastPathComponent(),
            withIntermediateDirectories: true)

        try Data("new-core".utf8).write(to: managed, options: .atomic)
        let stageDirectory = self.directories.coreDirectoryURL.deletingLastPathComponent()
            .appendingPathComponent("core-upgrade-stage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: stageDirectory, withIntermediateDirectories: true)
        let stagedForeign = stageDirectory.appendingPathComponent("mihomo")
        try Data("foreign-file".utf8).write(to: stagedForeign, options: .atomic)
        try store.save(CoreTransactionRecord(
            transactionID: "t2", startedAt: Date(), channel: .stable, version: "v1.19.36",
            wasRunning: false, isFirstInstall: false,
            oldFile: CoreTransactionDigest(
                contentSHA256: CoreUpgradeService.contentSHA256(atPath: managed.path) ?? "", size: 8),
            newFile: CoreTransactionDigest(
                contentSHA256: CoreUpgradeService.contentSHA256(atPath: managed.path) ?? "", size: 8),
            stagedPath: stageDirectory.path, managedPath: managed.path,
            phase: .verifying, outcome: nil))

        await model.reconcilePendingCoreUpgradeTransactionIfNeeded()

        XCTAssertEqual(
            try String(contentsOf: managed, encoding: .utf8), "new-core", "身份不符不动托管文件")
        XCTAssertTrue(FileManager.default.fileExists(atPath: stageDirectory.path), "暂存现场保留")
        XCTAssertNotNil(store.load(), "记录保留待人工处理")
        XCTAssertTrue(model.didAttemptAutoStart, "无法判定时停止自动动作")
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

    /// 注入的校验错误（候选试跑失败路径）。
    var validationError: Error?

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {
        if let validationError {
            throw validationError
        }
    }

    func simulateExit() {
        self.lock.withLock { self.currentStatus = .stopped }
    }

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

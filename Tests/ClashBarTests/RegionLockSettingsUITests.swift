import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L2.3c1（CORE_UPGRADE_SPEC 件L L3/L5）：AI 出口地区锁定界面层的可测逻辑——
/// 设置变化的生效判定（产物字段重合成／探测周期字段仅写策略）、改锁确认取消零写入、
/// 空池地区不可新选、远程禁用写入口、开启确认取消不开、严格模式关闭确认、
/// 相位徽标文案映射、账号地区不一致判定、候选提示生命周期、新增文案 key 成对。
/// 不启动内核、不联网：提交／读回／探测经 RegionLockEffects 替身注入。
@MainActor
final class RegionLockSettingsUITests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    private let configYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      sub:
        type: file
        path: sub.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, 日本AI, 空池地区]
      - name: 美国AI
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
      - name: 日本AI
        type: fallback
        use: [sub]
        filter: "JP"
      - name: 空池地区
        type: select
        proxies: []
      - name: 代理连接
        type: select
        proxies: [美国AI, 日本AI, DIRECT]
    rules:
      - RULE-SET,ai,国外AI
      - MATCH,代理连接
    """

    private let providerYAML = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: US-B, type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    /// 远程类型提供者夹具（path 指向 providers/link1.yaml 的本地缓存；缓存缺失时
    /// 「缓存缺失地区」不可判定，「美国AI」缓存就位后可锁定；「空池地区」为真空池对照）。
    private let remoteMissYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      link1:
        type: http
        url: https://provider.example.invalid/sub.yaml
        path: providers/link1.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, 缓存缺失地区, 空池地区]
      - name: 美国AI
        type: fallback
        use: [link1]
        filter: "US"
      - name: 缓存缺失地区
        type: fallback
        use: [link1]
        filter: "JP"
      - name: 空池地区
        type: select
        proxies: []
    rules:
      - MATCH,国外AI
    """

    // MARK: - 环境

    private func makeEnvironment() throws {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        try FileManager.default.createDirectory(
            at: self.directories.configDirectoryURL, withIntermediateDirectories: true)
        try self.configYAML.data(using: .utf8)?
            .write(to: self.configURL, options: .atomic)
        try self.providerYAML.data(using: .utf8)?
            .write(to: self.directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
    }

    /// UserDefaults 隔离沿用编排测试先例（argumentDomain 快照恢复式）。
    private func makeModel(coreRunning: Bool = true) -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: RegionLockSettingsTestCore(isRunning: coreRunning),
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
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        // 远程机器登记与目标选择会写入 UserDefaults 持久域：收尾恢复干净态，
        // 防止远程态泄漏到后续用例（argumentDomain 快照恢复覆盖不到持久域写入）。
        self.addTeardownBlock {
            for machine in model.remoteMachineStore.machines {
                model.remoteMachineStore.removeMachine(id: machine.id)
            }
            model.remoteMachineStore.resetActiveTarget()
        }
        return model
    }

    private var configURL: URL {
        self.directories.configDirectoryURL.appendingPathComponent("wt-l3c1.yaml")
    }

    private func preparedModel(coreRunning: Bool = true) throws -> (AppViewModel, String) {
        try self.makeEnvironment()
        let model = self.makeModel(coreRunning: coreRunning)
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(self.configURL)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        return (model, configID)
    }

    private func waitUntil(
        _ message: String = "condition not met",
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

    // MARK: - 效果替身

    @MainActor
    private final class Recorder {
        var submittedLaunches: [CoreLaunchConfig] = []
        var submittedContents: [String] = []
        var readbackExpectations: [[RegionRestrictionNote.ReadbackExpectation]] = []
        var probeRequests: [RegionLockProbeRequest] = []
        /// 提交结果队列（逐次消费，空则成功）。
        var submitOutcomes: [RegionLockSubmitEffectOutcome] = []
        /// 提交钩子（优先于结果队列；可挂起制造在途窗口）。
        var submitHandler: (@MainActor (CoreLaunchConfig) async -> RegionLockSubmitEffectOutcome)?
        var now = Date()

        func effects(for model: AppViewModel) -> RegionLockEffects {
            RegionLockEffects(
                synthesize: { [weak model] in
                    guard let model, let path = model.configService.selectedConfig?.path else {
                        throw RegionLockApplicationError.productUnreadable("")
                    }
                    return try model.prepareCoreLaunchConfig(configPath: path)
                },
                runningProductContent: { [weak self] in self?.submittedContents.last },
                submit: { [weak self] launch in
                    self?.submittedLaunches.append(launch)
                    if let content = try? String(contentsOfFile: launch.path, encoding: .utf8) {
                        self?.submittedContents.append(content)
                    }
                    if let handler = self?.submitHandler {
                        return await handler(launch)
                    }
                    if let outcomes = self?.submitOutcomes, !outcomes.isEmpty {
                        return self?.submitOutcomes.removeFirst() ?? .submitted
                    }
                    return .submitted
                },
                readback: { [weak self] expectations in
                    self?.readbackExpectations.append(expectations)
                    return .consistent
                },
                probe: { [weak self] request, _ in
                    self?.probeRequests.append(request)
                    return Self.qualifiedResult(for: request, at: self?.now ?? Date())
                },
                prepareCleanupScopes: { _ in [] },
                performCleanup: { _ in },
                closeDriftConnections: { _ in },
                postRegionLockNotice: { _, _ in },
                retractRegionLockNotice: {},
                groupSelection: { group in .selection("changed-\(group)") },
                now: { [weak self] in self?.now ?? Date() })
        }

        nonisolated static func qualifiedResult(
            for request: RegionLockProbeRequest, at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }
    }

    private func enableUntilLocked(
        _ model: AppViewModel, recorder: Recorder,
        group: String = "国外AI", option: String = "美国AI", country: String = "US") async
    {
        await model.enableRegionLock(group: group, option: option, country: country)
        await self.waitUntil("启用流程应完成到 locked") {
            model.regionLockState.phase == .locked
        }
    }

    // MARK: - 设置变化的生效判定

    func testResynthesisJudgmentCoversProductFields() {
        let base = RegionLockPolicyRecord.defaults()
        // 产物字段：任一变化都须重合成。
        var sticky = base
        sticky.sticky.toggle()
        var align = base
        align.alignGeneralExit.toggle()
        var blockEmpty = base
        blockEmpty.generalBlockWhenEmpty.toggle()
        var excluded = base
        excluded.generalExcludedGroups = ["代理连接"]
        var strict = base
        strict.strict.toggle()
        var ipv6 = base
        ipv6.probeIPv6.toggle()
        var country = base
        country.country = "JP"
        for changed in [sticky, align, blockEmpty, excluded, strict, ipv6, country] {
            XCTAssertTrue(
                AppViewModel.regionLockSettingsRequireResynthesis(old: base, new: changed),
                "产物字段变化须重合成：\(changed)")
        }
        // 仅探测周期／本地比较字段：只写策略。
        var interval = base
        interval.probeIntervalHours = 0
        var drift = base
        drift.driftAction = .notifyOnly
        var account = base
        account.accountRegion = "US"
        var firstCheck = base
        firstCheck.firstCheckDone = true
        for changed in [interval, drift, account, firstCheck] {
            XCTAssertFalse(
                AppViewModel.regionLockSettingsRequireResynthesis(old: base, new: changed),
                "非产物字段变化不应重合成：\(changed)")
        }
        XCTAssertFalse(AppViewModel.regionLockSettingsRequireResynthesis(old: base, new: base))
    }

    func testProbeOnlySettingsWritePolicyWithoutResynthesis() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitsBefore = recorder.submittedLaunches.count
        let readbacksBefore = recorder.readbackExpectations.count

        await model.updateRegionLockSettings { $0.probeIntervalHours = 12 }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.probeIntervalHours, 12)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore, "仅探测周期字段不重合成提交")
        XCTAssertEqual(recorder.readbackExpectations.count, readbacksBefore)

        await model.updateRegionLockSettings { $0.driftAction = .notifyOnly }
        await model.updateRegionLockSettings { $0.accountRegion = "JP" }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.driftAction, .notifyOnly)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.accountRegion, "JP")
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)
    }

    func testStickySettingsChangeResynthesizesAndReadsBack() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitsBefore = recorder.submittedLaunches.count

        await model.updateRegionLockSettings { $0.sticky = false }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.sticky, false)
        XCTAssertGreaterThan(recorder.submittedLaunches.count, submitsBefore, "粘性变化须重合成提交")
        await self.waitUntil("设置应用后应回到 locked") {
            model.regionLockState.phase == .locked
        }
    }

    func testFingerprintSettingsChangeReprobesAfterApply() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let probesBefore = recorder.probeRequests.count

        // IPv6 校验改变判定指纹：旧结论作废，应用后重新核验。
        await model.updateRegionLockSettings { $0.probeIPv6 = false }
        await self.waitUntil("指纹变化后应重新探测并回到 locked") {
            recorder.probeRequests.count > probesBefore && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.probeIPv6, false)
        let recheck = try XCTUnwrap(recorder.probeRequests.last)
        XCTAssertFalse(recheck.ipv6Enabled)
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        XCTAssertFalse(records.isEmpty)
        for record in records {
            XCTAssertTrue(record.ipv4Only)
            XCTAssertEqual(
                record.policyFingerprint,
                model.regionLockPolicyStore.policy(configID: configID)?.judgmentFingerprint)
        }
    }

    func testSettingsChangeWithCoreStoppedPersistsIntentOnly() async throws {
        let (model, configID) = try self.preparedModel(coreRunning: false)
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        await model.updateRegionLockSettings { $0.sticky = false }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.sticky, false)
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "停核只写意愿不提交")
        XCTAssertTrue(recorder.probeRequests.isEmpty)
    }

    // MARK: - 改锁确认（D16：取消零写入）

    func testChangeRequestCancelWritesNothing() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitsBefore = recorder.submittedLaunches.count

        model.requestRegionLockChange(option: "日本AI")
        let request = try XCTUnwrap(model.regionLockChangeRequest)
        XCTAssertEqual(request.oldOption, "美国AI")
        XCTAssertEqual(request.newOption, "日本AI")
        model.cancelRegionLockChange()
        XCTAssertNil(model.regionLockChangeRequest)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.option, "美国AI")
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore, "取消零写入")
    }

    func testChangeRequestConfirmMovesLock() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        model.requestRegionLockChange(option: "日本AI")
        XCTAssertNotNil(model.regionLockChangeRequest)
        // 「日本AI」经组名推导为 JP，请求携带推导值；空国家码不推进，选择国家码后才可确认。
        model.confirmRegionLockChange(country: "")
        XCTAssertNotNil(model.regionLockChangeRequest, "空国家码不推进")
        model.confirmRegionLockChange(country: "jp")
        XCTAssertNil(model.regionLockChangeRequest)
        await self.waitUntil("改锁应完成到 locked") {
            model.regionLockState.phase == .locked
                && model.regionLockPolicyStore.policy(configID: configID)?.option == "日本AI"
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.option, "日本AI")
        XCTAssertEqual(policy.country, "JP")
    }

    func testEmptyPoolRegionCannotBeRequested() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        let options = model.regionLockLockedRegionOptions()
        let emptyPool = try XCTUnwrap(options.first { $0.name == "空池地区" })
        XCTAssertTrue(emptyPool.isEmptyPool)
        let normal = try XCTUnwrap(options.first { $0.name == "日本AI" })
        XCTAssertFalse(normal.isEmptyPool)

        model.requestRegionLockChange(option: "空池地区")
        XCTAssertNil(model.regionLockChangeRequest, "空池地区不可新选")
        model.requestRegionLockChange(option: "不存在的地区")
        XCTAssertNil(model.regionLockChangeRequest, "原始目录外不可新选")
        // 同目标无变化不弹确认。
        model.requestRegionLockChange(option: "美国AI")
        XCTAssertNil(model.regionLockChangeRequest)
    }

    // MARK: - 远程禁用

    func testRemoteBlocksEnableAndSettingsWrites() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        let machine = RemoteMachine(name: "远端", host: "remote.example.com", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.selectTarget(.remote(machine))

        model.requestRegionLockEnable()
        XCTAssertFalse(model.isRegionLockEnableSheetVisible, "远程不提供本地锁定写入口")
        model.requestRegionLockChange(option: "日本AI")
        XCTAssertNil(model.regionLockChangeRequest)
        await model.updateRegionLockSettings { $0.sticky = false }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.sticky, true)
        XCTAssertTrue(recorder.submittedLaunches.isEmpty)
        XCTAssertFalse(model.regionLockSnifferRewritePerformed, "远程不显示上一台机器的检测结果")
    }

    // MARK: - 开启确认（取消＝不开）

    func testEnableCancelLeavesPolicyDisabled() throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        model.requestRegionLockEnable()
        XCTAssertTrue(model.isRegionLockEnableSheetVisible)
        XCTAssertEqual(model.regionLockEnableDraftSuggestion?.group, "国外AI")
        model.cancelRegionLockEnable()
        XCTAssertFalse(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "取消＝不开")
    }

    func testEnableConfirmEnablesWithChosenTarget() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "us")
        XCTAssertFalse(model.isRegionLockEnableSheetVisible)
        await self.waitUntil("确认后应启用并核验到 locked") {
            model.regionLockState.phase == .locked
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(policy.enabled)
        XCTAssertEqual(policy.country, "US")
        // 空目标不推进。
        model.confirmRegionLockEnable(group: "", option: "", country: "")
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.group, "国外AI")
    }

    // MARK: - 严格模式关闭（解除锁定转仅提醒）

    func testStrictOffCancelKeepsLockAndConfirmUnlocks() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        model.regionLockStrictOffConfirmationProbe = { false }
        model.applyRegionLockStrictToggle(false)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.enabled, true)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.strict, true)
        XCTAssertNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID))

        model.regionLockStrictOffConfirmationProbe = { true }
        model.applyRegionLockStrictToggle(false)
        await self.waitUntil("确认关闭严格模式应解除锁定并转仅提醒") {
            model.regionLockPolicyStore.policy(configID: configID) == nil
                && model.regionLockState.phase == .idle
                && model.regionLockPolicyStore.notifyOnlyRecord(configID: configID) != nil
        }
        // 仅提醒记录＝解除前的锁定目标；与策略同文件持久化（新实例可读回）。
        let record = RegionLockNotifyOnlyRecord(group: "国外AI", option: "美国AI", country: "US")
        XCTAssertEqual(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID), record)
        let reopened = RegionLockPolicyStore(stateDirectory: self.directories.stateDirectoryURL)
        XCTAssertEqual(reopened.notifyOnlyRecord(configID: configID), record)
        XCTAssertNil(reopened.policy(configID: configID))
    }

    func testNormalUnlockClearsNotifyOnlyRecord() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.regionLockPolicyStore.setNotifyOnlyRecord(
            configID: configID,
            RegionLockNotifyOnlyRecord(group: "国外AI", option: "美国AI", country: "US"))

        // 普通解除不保留仅提醒：记录随策略删除一并清除。
        await model.disableRegionLock()
        await self.waitUntil("普通解除应完成") {
            model.regionLockState.phase == .idle
        }
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID))
    }

    // MARK: - 仅提醒评估（只比较主动检测结果）

    private func seedNotifyOnly(_ model: AppViewModel, configID: String, country: String = "JP") {
        model.regionLockPolicyStore.setNotifyOnlyRecord(
            configID: configID,
            RegionLockNotifyOnlyRecord(group: "国外AI", option: "美国AI", country: country))
    }

    private func exitReport(country: String?) -> ExitRegionCheckReport {
        ExitRegionCheckReport(
            exitInfo: .init(country: country),
            chatgpt: .unknown,
            claude: .unknown,
            gemini: .unknown,
            checkedAt: Date())
    }

    func testNotifyOnlyEvaluationMismatchNotifiesOnce() throws {
        let (model, configID) = try self.preparedModel()
        self.seedNotifyOnly(model, configID: configID)
        var notices: [(title: String, body: String)] = []
        model.regionLockNotifyOnlyNoticeSink = { title, body in notices.append((title, body)) }

        // 实测与期望不一致：一次提醒＋行内提示状态。
        model.evaluateRegionLockNotifyOnly(after: self.exitReport(country: "US"))
        XCTAssertEqual(notices.count, 1)
        XCTAssertEqual(notices[0].title, L10n.t("app.regionlock.notifier.drift.title", language: model.uiLanguage))
        XCTAssertEqual(
            notices[0].body,
            L10n.t("app.regionlock.drift", language: model.uiLanguage, args: ["JP", "US"]))
        XCTAssertEqual(
            model.regionLockNotifyOnlyMismatch,
            RegionLockNotifyOnlyMismatch(expected: "JP", measured: "US"))

        // 再次主动检测一致：清除提示，不再发通知。
        model.evaluateRegionLockNotifyOnly(after: self.exitReport(country: "JP"))
        XCTAssertEqual(notices.count, 1)
        XCTAssertNil(model.regionLockNotifyOnlyMismatch)
    }

    func testNotifyOnlyEvaluationEmptyCountrySilent() throws {
        let (model, configID) = try self.preparedModel()
        self.seedNotifyOnly(model, configID: configID)
        var notices: [(title: String, body: String)] = []
        model.regionLockNotifyOnlyNoticeSink = { title, body in notices.append((title, body)) }

        // 实测为空（检测失败／未知）：不提示。
        model.evaluateRegionLockNotifyOnly(after: self.exitReport(country: nil))
        model.evaluateRegionLockNotifyOnly(after: self.exitReport(country: "  "))
        XCTAssertTrue(notices.isEmpty)
        XCTAssertNil(model.regionLockNotifyOnlyMismatch)

        // 锁定生效期间不评估（锁定优先）。
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.evaluateRegionLockNotifyOnly(after: self.exitReport(country: "US"))
        XCTAssertTrue(notices.isEmpty)
        XCTAssertNil(model.regionLockNotifyOnlyMismatch)
    }

    func testNotifyOnlyNoBackgroundProbe() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        model.regionLockStrictOffConfirmationProbe = { true }
        model.applyRegionLockStrictToggle(false)
        await self.waitUntil("应解除并转仅提醒") {
            model.regionLockPolicyStore.notifyOnlyRecord(configID: configID) != nil
                && model.regionLockState.phase == .idle
        }
        let probesAfterUnlock = recorder.probeRequests.count
        XCTAssertNil(model.regionLockScheduledCheckTask, "解除后排定任务必须取消")

        // 仅提醒期间任何编排触发源都不产生后台探测。
        for event in [RegionLockEvent.coreReady, .externalInputChanged, .periodicDue, .wake] {
            await model.regionLockHandle(event, effects: recorder.effects(for: model))
        }
        XCTAssertEqual(recorder.probeRequests.count, probesAfterUnlock)
        XCTAssertNil(model.regionLockControl.activeProbe)
        XCTAssertNil(model.regionLockScheduledCheckTask)
    }

    func testNotifyOnlyReenableUsesRecord() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID, country: "US")
        model.regionLockNotifyOnlyReenableConfirmationProbe = { true }

        model.applyRegionLockNotifyOnlyReenable()
        await self.waitUntil("重开严格应按记录启用并核验到 locked") {
            model.regionLockState.phase == .locked
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.group, "国外AI")
        XCTAssertEqual(policy.option, "美国AI")
        XCTAssertEqual(policy.country, "US")
        XCTAssertTrue(policy.strict)
        XCTAssertNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID), "启用成功清除记录")
    }

    func testNotifyOnlyReenableCancelKeepsRecord() throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID)
        model.regionLockNotifyOnlyReenableConfirmationProbe = { false }

        model.applyRegionLockNotifyOnlyReenable()
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertNotNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID))
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "取消零写入")
    }

    func testNotifyOnlyReenableFailureRestoresReminder() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID, country: "US")
        recorder.submitOutcomes = [.failed(reason: "test submit failure")]
        model.regionLockNotifyOnlyReenableConfirmationProbe = { true }

        model.applyRegionLockNotifyOnlyReenable()
        await self.waitUntil("启用失败应撤销并恢复仅提醒形态") {
            model.regionLockState.phase == .applyFailed
                && model.regionLockPolicyStore.notifyOnlyRecord(configID: configID) != nil
        }
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID), "首次启用不成功明确撤销")
        XCTAssertEqual(
            model.regionLockPolicyStore.notifyOnlyRecord(configID: configID),
            RegionLockNotifyOnlyRecord(group: "国外AI", option: "美国AI", country: "US"))
    }

    // MARK: - 实测频率变更重排（补充B）

    func testProbeIntervalChangeToManualCancelsSchedule() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        XCTAssertNotNil(model.regionLockScheduledCheckTask)
        XCTAssertNotNil(model.regionLockState.nextRecheckAt)
        let probesBefore = recorder.probeRequests.count

        await model.updateRegionLockSettings { $0.probeIntervalHours = 0 }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.probeIntervalHours, 0)
        XCTAssertNil(model.regionLockScheduledCheckTask, "改仅手动必须取消已排定任务")
        XCTAssertNil(model.regionLockState.nextRecheckAt)
        XCTAssertEqual(recorder.probeRequests.count, probesBefore, "不静默发请求")
    }

    func testProbeIntervalChangeFromManualSchedules() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        await model.updateRegionLockSettings { $0.probeIntervalHours = 0 }
        XCTAssertNil(model.regionLockScheduledCheckTask)

        await model.updateRegionLockSettings { $0.probeIntervalHours = 6 }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.probeIntervalHours, 6)
        XCTAssertNotNil(model.regionLockScheduledCheckTask, "0→6h 应按新频率排程")
        XCTAssertEqual(
            model.regionLockState.nextRecheckAt,
            recorder.now.addingTimeInterval(6 * 3600),
            "基准取上次核验时间")
    }

    func testProbeIntervalChangeReschedules() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        XCTAssertEqual(
            model.regionLockState.nextRecheckAt,
            recorder.now.addingTimeInterval(6 * 3600))

        await model.updateRegionLockSettings { $0.probeIntervalHours = 12 }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.probeIntervalHours, 12)
        XCTAssertNotNil(model.regionLockScheduledCheckTask)
        XCTAssertEqual(
            model.regionLockState.nextRecheckAt,
            recorder.now.addingTimeInterval(12 * 3600),
            "6h→12h 按新值重排")
    }

    // MARK: - 相位徽标文案映射

    func testGroupBadgeKeyMapping() {
        XCTAssertNil(AppViewModel.regionLockGroupBadgeKey(
            phase: .idle, blockedReason: nil, ipv4Only: false, hasManualConflict: false))
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .pendingVerification, blockedReason: nil, ipv4Only: false, hasManualConflict: false),
            "ui.proxy.region_lock_pending")
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .locked, blockedReason: nil, ipv4Only: false, hasManualConflict: false),
            "ui.proxy.region_lock_badge")
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .locked, blockedReason: nil, ipv4Only: true, hasManualConflict: false),
            "ui.proxy.region_lock_ipv4_only")
        // 拒绝产物（锁定分组只剩 REJECT）统一「已阻断」文案，不再细分「出口未知」。
        for reason in [RegionLockBlockedReason.unknown, .unverified, .deviated, .unavailable, .optionInvalid] {
            XCTAssertEqual(
                AppViewModel.regionLockGroupBadgeKey(
                    phase: .blocked, blockedReason: reason, ipv4Only: false, hasManualConflict: false),
                "ui.proxy.region_lock_reject_blocked")
        }
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .applyFailed, blockedReason: nil, ipv4Only: false, hasManualConflict: false),
            "ui.proxy.region_lock_apply_failed")
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .protectionUnconfirmed, blockedReason: nil, ipv4Only: false, hasManualConflict: false),
            "ui.proxy.region_lock_inactive")
        // 保护未生效或阻断优先于冲突提示。
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .protectionUnconfirmed, blockedReason: nil, ipv4Only: false, hasManualConflict: true),
            "ui.proxy.region_lock_inactive")
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .locked, blockedReason: nil, ipv4Only: false, hasManualConflict: true),
            "ui.proxy.region_lock_conflict")
    }

    /// 出口面板 AI 行的「已被地区锁定阻断」归因：仅未知行、锁定生效且满足拒绝产物
    /// 或该主机请求被锁定拒绝之一时成立。
    func testExitRegionAIBlockedByRegionLockJudgment() throws {
        let (model, configID) = try self.preparedModel()
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        let chatgptHost = try XCTUnwrap(ExitRegionCheckConfig.chatgptHost)

        var report = ExitRegionCheckReport.allUnknown()
        report.routePaths = [chatgptHost: .rejected]
        model.exitRegionReport = report

        // 拒绝产物（锁定分组只剩 REJECT）：未知行归因，有结论行不归因。
        model.regionLockState.phase = .blocked
        XCTAssertTrue(model.isExitRegionAIBlockedByRegionLock(status: .unknown, host: chatgptHost))
        XCTAssertFalse(model.isExitRegionAIBlockedByRegionLock(status: .available(region: "US"), host: chatgptHost))
        XCTAssertFalse(model.isExitRegionAIBlockedByRegionLock(status: .restricted(region: nil), host: chatgptHost))

        // 非阻断相但请求被锁定拒绝（route=rejected）：归因。
        model.regionLockState.phase = .pendingVerification
        XCTAssertTrue(model.isExitRegionAIBlockedByRegionLock(status: .unknown, host: chatgptHost))

        // 非阻断相且该主机无拒绝证据：不归因（不把网络未知说成锁定阻断）。
        model.exitRegionReport?.routePaths = [:]
        XCTAssertFalse(model.isExitRegionAIBlockedByRegionLock(status: .unknown, host: chatgptHost))
        XCTAssertFalse(model.isExitRegionAIBlockedByRegionLock(status: .unknown, host: nil))

        // 锁定未启用：即便未知与拒绝也不归因。
        model.exitRegionReport?.routePaths = [chatgptHost: .rejected]
        model.regionLockPolicyStore.removePolicy(configID: configID)
        XCTAssertFalse(model.isExitRegionAIBlockedByRegionLock(status: .unknown, host: chatgptHost))
    }

    // MARK: - 账号地区不一致（D18，仅本地比较）

    func testAccountRegionMismatchJudgment() throws {
        let (model, configID) = try self.preparedModel()
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        policy.accountRegion = "JP"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        // 尚无实测：不提示（不把未经检测的选择显示成已核验出口）。
        model.regionLockState.measuredCountries = []
        XCTAssertFalse(model.regionLockAccountRegionMismatch)
        // 实测与账号地区不一致：提示。
        model.regionLockState.measuredCountries = ["US"]
        XCTAssertTrue(model.regionLockAccountRegionMismatch)
        // 实测含账号地区：不提示。
        model.regionLockState.measuredCountries = ["JP", "US"]
        XCTAssertFalse(model.regionLockAccountRegionMismatch)
        // 账号地区可清空：清空后不提示。
        model.regionLockPolicyStore.replacePolicy(configID: configID, {
            var cleared = policy
            cleared.accountRegion = nil
            return cleared
        }())
        model.regionLockState.measuredCountries = ["US"]
        XCTAssertFalse(model.regionLockAccountRegionMismatch)
    }

    // MARK: - 候选提示生命周期（D12）

    func testCandidateSuggestionLifecycle() throws {
        let (model, configID) = try self.preparedModel()
        let names = ["国外AI", "美国AI", "日本AI", "空池地区", "代理连接"]
        model.updateRegionLockCandidateSuggestion(currentGroupNames: names, configID: configID)
        XCTAssertEqual(model.regionLockCandidateSuggestion?.group, "国外AI")

        // 启用后不再提示一键开启。
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        model.updateRegionLockCandidateSuggestion(currentGroupNames: names, configID: configID)
        XCTAssertNil(model.regionLockCandidateSuggestion)

        // 远程不提示。
        model.regionLockPolicyStore.removePolicy(configID: configID)
        let machine = RemoteMachine(name: "远端", host: "remote.example.com", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.selectTarget(.remote(machine))
        model.updateRegionLockCandidateSuggestion(currentGroupNames: names, configID: configID)
        XCTAssertNil(model.regionLockCandidateSuggestion)
    }

    // MARK: - 评审修复（I1/I2/M1/M2/M3）

    func testEnableConfirmClearsNotifyOnlyRecord() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID, country: "US")
        model.regionLockNotifyOnlyMismatch = RegionLockNotifyOnlyMismatch(expected: "US", measured: "JP")

        // 主开关路径与专用重开按钮同口径：启用成功清除记录与行内提示。
        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("主开关启用应完成到 locked") {
            model.regionLockState.phase == .locked
        }
        XCTAssertNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID))
        XCTAssertNil(model.regionLockNotifyOnlyMismatch)
    }

    func testEnableConfirmFailureRestoresNotifyOnlyRecord() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID, country: "US")
        recorder.submitOutcomes = [.failed(reason: "test submit failure")]

        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("启用失败应撤销并恢复仅提醒记录") {
            model.regionLockState.phase == .applyFailed
                && model.regionLockPolicyStore.notifyOnlyRecord(configID: configID) != nil
        }
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(
            model.regionLockPolicyStore.notifyOnlyRecord(configID: configID),
            RegionLockNotifyOnlyRecord(group: "国外AI", option: "美国AI", country: "US"))
    }

    func testStaleSettingsRecheckNotConsumedAfterDisableReenable() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let probesBefore = recorder.probeRequests.count

        // 指纹变化应用被取代（superseded）：待重测标记必须作废，不得遗留。
        recorder.submitHandler = { _ in .superseded }
        await model.updateRegionLockSettings { $0.probeIPv6 = false }
        recorder.submitHandler = nil
        XCTAssertFalse(model.regionLockControl.pendingSettingsRecheck)

        // 解除→重开：不得消费陈旧标记发起未经用户请求的全量探测。
        await model.disableRegionLock()
        await self.waitUntil("解除应完成") { model.regionLockState.phase == .idle }
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("重开应核验到 locked") { model.regionLockState.phase == .locked }
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(
            recorder.probeRequests.count, probesBefore + 1,
            "只应有重开自身的一轮探测，无陈旧标记引发的额外全量探测")
        XCTAssertNil(model.regionLockControl.activeProbe)
    }

    func testCountryOnlyChangeAllowedWhenLockedRegionEmpty() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 订阅更新后已锁地区变空（:330 仍可查看、改锁、解锁）。
        try "proxies:\n  - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}\n"
            .data(using: .utf8)?
            .write(to: self.directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
        let options = model.regionLockLockedRegionOptions()
        XCTAssertTrue(options.first { $0.name == "美国AI" }?.isEmptyPool == true)

        // 同选项仅改期望国家：豁免空池守卫。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "JP")
        XCTAssertNotNil(model.regionLockChangeRequest)
        model.cancelRegionLockChange()
        // 同选项无国家草稿／改选其他空池：仍拦截。
        model.requestRegionLockChange(option: "美国AI")
        XCTAssertNil(model.regionLockChangeRequest)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.option, "美国AI")

        // 端到端：确认后编排层同样豁免——国家变更落盘、提交产物含新国家、
        // 无合格成员由准入账本保持阻断（不静默拒绝）。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "JP")
        model.confirmRegionLockChange(country: "JP")
        await self.waitUntil("同选项改国家应落定（空池保持阻断）") {
            model.regionLockPolicyStore.policy(configID: configID)?.country == "JP"
                && model.regionLockState.phase == .blocked
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.option, "美国AI")
        XCTAssertEqual(policy.country, "JP")
        let product = try XCTUnwrap(recorder.submittedLaunches.last?.regionLockMapping)
        XCTAssertEqual(product.lockedCountry, "JP")
        XCTAssertEqual(product.lockedOption, "美国AI")
        XCTAssertTrue(product.rejected, "无合格成员保持阻断")
    }

    func testLockChangeFailureRestoreSkipsWriteWhenPolicyGone() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 改锁提交挂起期间策略被外部删除：失败恢复不得整份回写旧快照复活策略。
        let (gate, continuation) = AsyncStream.makeStream(of: Void.self)
        recorder.submitHandler = { launch in
            if launch.regionLockMapping?.lockedOption == "日本AI" {
                var iterator = gate.makeAsyncIterator()
                _ = await iterator.next()
                return .failed(reason: "test submit failure")
            }
            return .submitted
        }
        let changeTask = Task { await model.changeRegionLock(option: "日本AI", country: "JP") }
        await self.waitUntil("改锁产物应已送提交") {
            recorder.submittedLaunches.contains { $0.regionLockMapping?.lockedOption == "日本AI" }
        }
        let submitsAtGate = recorder.submittedLaunches.count
        model.regionLockPolicyStore.removePolicy(configID: configID)
        continuation.yield(())
        await changeTask.value
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID), "不得复活已删除的策略")
        XCTAssertEqual(model.regionLockState.phase, .pendingVerification)
        XCTAssertEqual(model.regionLockState.lockedOption, "美国AI")
        XCTAssertEqual(recorder.submittedLaunches.count, submitsAtGate, "不回写旧快照、不再提交")
        // 此分支未回写任何策略：提示须用「保护未恢复」专用文案，不得复用「已恢复旧锁」。
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.change_failed_policy_gone") })
        XCTAssertFalse(
            model.errorLogs.contains { $0.message.contains("log.region_lock.change_failed_restored") })
    }

    func testChangeConfirmBlockedWhenSameOptionSameCountry() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitsBefore = recorder.submittedLaunches.count

        // 同选项：草稿改回原国家（A=B 幂等）不可确认。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "JP")
        let request = try XCTUnwrap(model.regionLockChangeRequest)
        XCTAssertFalse(AppViewModel.regionLockChangeConfirmable(request: request, country: "US"))
        XCTAssertFalse(AppViewModel.regionLockChangeConfirmable(request: request, country: " us "))
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(request: request, country: "JP"))
        model.confirmRegionLockChange(country: "US")
        XCTAssertNotNil(model.regionLockChangeRequest, "同选项同国家不推进")
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore, "幂等请求不得走重合成提交")
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")
        model.cancelRegionLockChange()

        // 换选项同国家：仍是有效改锁，可确认并完成。
        model.requestRegionLockChange(option: "日本AI")
        let switchRequest = try XCTUnwrap(model.regionLockChangeRequest)
        XCTAssertTrue(AppViewModel.regionLockChangeConfirmable(request: switchRequest, country: "US"))
        model.confirmRegionLockChange(country: "US")
        await self.waitUntil("换选项同国家应完成改锁") {
            model.regionLockPolicyStore.policy(configID: configID)?.option == "日本AI"
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")
    }

    // MARK: - 期望国家白名单校验（国家选择器设计稿 §3.4）

    /// 启用确认只接受白名单内两位码：小写／首尾空白转大写后放行；别名（中文名）
    /// 不再是确认输入形态（选择器输出两位码），防御层忽略。
    func testEnableConfirmAcceptsWhitelistedCodeOnly() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: " us ")
        await self.waitUntil("小写带空白两位码应转大写经白名单放行并启用到 locked") {
            model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")

        // 中文别名不是确认输入形态：防御层忽略，不写入策略。
        let (aliasModel, aliasConfigID) = try self.preparedModel()
        let aliasRecorder = Recorder()
        aliasModel.regionLockEffectsOverride = aliasRecorder.effects(for: aliasModel)
        aliasModel.requestRegionLockEnable()
        aliasModel.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "美国")
        XCTAssertFalse(aliasModel.isRegionLockEnableSheetVisible)
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertNil(aliasModel.regionLockPolicyStore.policy(configID: aliasConfigID))
        XCTAssertTrue(aliasRecorder.submittedLaunches.isEmpty)
    }

    /// 防御层（国家选择器设计稿 §3.4）：启用确认只接受白名单内两位码；非法输入关闭
    /// 弹层、零写入、清提示并记一条 debug 日志（不用 fatalError）。
    func testEnableConfirmDefenseIgnoresNonWhitelistCountry() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        model.requestRegionLockEnable()
        XCTAssertTrue(model.isRegionLockEnableSheetVisible)
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "US, JP")
        XCTAssertFalse(model.isRegionLockEnableSheetVisible, "非法输入关闭弹层")
        XCTAssertNil(model.regionLockSettingsNotice, "防御层清除提示")
        XCTAssertTrue(model.errorLogs.contains { $0.level == "debug" }, "记一条 debug 日志")
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID), "非法输入不写入策略")
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "不发起确认后的流程")

        // 修正为合法两位码后确认成功（小写转大写经白名单放行）。
        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "us")
        XCTAssertFalse(model.isRegionLockEnableSheetVisible)
        await self.waitUntil("合法输入确认后应启用到 locked") {
            model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")
        XCTAssertNil(model.regionLockSettingsNotice)
    }

    func testChangeConfirmAcceptsWhitelistedCode() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        model.requestRegionLockChange(option: "日本AI")
        XCTAssertNotNil(model.regionLockChangeRequest)
        model.confirmRegionLockChange(country: " jp ")
        await self.waitUntil("改锁应完成到 locked") {
            model.regionLockState.phase == .locked
                && model.regionLockPolicyStore.policy(configID: configID)?.option == "日本AI"
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "JP")
    }

    /// 防御层：改锁确认非法输入不推进、请求保持、清提示、记 debug 日志；空国家码
    /// 同判不推进；修正为合法两位码后推进。
    func testChangeConfirmDefenseIgnoresInvalidCountry() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitsBefore = recorder.submittedLaunches.count

        model.requestRegionLockChange(option: "日本AI")
        let request = try XCTUnwrap(model.regionLockChangeRequest)
        model.confirmRegionLockChange(country: "US, JP")
        XCTAssertEqual(model.regionLockChangeRequest, request, "非法输入后请求保持")
        XCTAssertNil(model.regionLockSettingsNotice, "防御层清除提示")
        XCTAssertTrue(model.errorLogs.contains { $0.level == "debug" }, "记一条 debug 日志")
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore, "不改锁不提交")

        model.confirmRegionLockChange(country: "火星")
        XCTAssertEqual(model.regionLockChangeRequest, request)
        XCTAssertNil(model.regionLockSettingsNotice)
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)

        // 空国家码不推进（确认按钮非空口径）。
        model.confirmRegionLockChange(country: "")
        XCTAssertEqual(model.regionLockChangeRequest, request)

        // 修正后确认推进。
        model.confirmRegionLockChange(country: "jp")
        XCTAssertNil(model.regionLockChangeRequest)
        await self.waitUntil("修正后改锁应完成") {
            model.regionLockState.phase == .locked
                && model.regionLockPolicyStore.policy(configID: configID)?.option == "日本AI"
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "JP")
    }

    /// 请求层白名单校验：同选项同国家幂等不弹；合法两位码弹确认且携带规范码与新
    /// 选项推导三态；非法草稿忽略请求、清提示、记 debug 日志。
    func testChangeRequestWhitelistAndSuggestion() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 现值 US、同选项草稿「US」：幂等无变化不弹。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "US")
        XCTAssertNil(model.regionLockChangeRequest, "同选项同国家幂等不弹")
        XCTAssertNil(model.regionLockSettingsNotice)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")

        // 草稿「JP」：弹确认，proposedCountry 携带两位码，countrySuggestion 为该选项推导值。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "JP")
        let request = try XCTUnwrap(model.regionLockChangeRequest)
        XCTAssertEqual(request.proposedCountry, "JP")
        XCTAssertEqual(request.countrySuggestion, .derived(code: "US"), "「美国AI」组名推导 US")
        model.cancelRegionLockChange()

        // 换选项：请求携带新选项的推导三态与推导预选值。
        model.requestRegionLockChange(option: "日本AI")
        let switchRequest = try XCTUnwrap(model.regionLockChangeRequest)
        XCTAssertEqual(switchRequest.countrySuggestion, .derived(code: "JP"))
        XCTAssertEqual(switchRequest.proposedCountry, "JP")
        model.cancelRegionLockChange()

        // 草稿「US, JP」：不在白名单，忽略请求、清提示、记 debug 日志。
        model.requestRegionLockChange(option: "美国AI", proposedCountry: "US, JP")
        XCTAssertNil(model.regionLockChangeRequest)
        XCTAssertNil(model.regionLockSettingsNotice)
        XCTAssertTrue(model.errorLogs.contains { $0.level == "debug" })
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.country, "US")
    }

    /// 拦截提示清除点：防御层非法输入／取消启用／取消改锁／确认成功／重新打开
    /// 启用弹层都不得残留过期拦截文案（自由文本归一失败提示已随选择器移除）。
    func testRegionLockNoticeClearedOnDefenseCancelSuccessAndReopen() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        // 防御层：非法输入清提示并关闭弹层。
        model.requestRegionLockEnable()
        model.regionLockSettingsNotice = "stale notice"
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "US, JP")
        XCTAssertFalse(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockSettingsNotice, "防御层非法输入清除提示")

        // 取消启用：清除残留提示。
        model.requestRegionLockEnable()
        model.regionLockSettingsNotice = "stale notice"
        model.cancelRegionLockEnable()
        XCTAssertFalse(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockSettingsNotice, "取消启用清除提示")

        // 取消改锁：清除残留提示。
        await self.enableUntilLocked(model, recorder: recorder)
        model.requestRegionLockChange(option: "日本AI")
        XCTAssertNotNil(model.regionLockChangeRequest)
        model.regionLockSettingsNotice = "stale notice"
        model.cancelRegionLockChange()
        XCTAssertNil(model.regionLockChangeRequest)
        XCTAssertNil(model.regionLockSettingsNotice, "取消改锁清除提示")

        // 确认成功：清除残留提示。
        model.requestRegionLockChange(option: "日本AI")
        model.regionLockSettingsNotice = "stale notice"
        model.confirmRegionLockChange(country: "JP")
        await self.waitUntil("确认后改锁应完成") {
            model.regionLockState.phase == .locked
                && model.regionLockPolicyStore.policy(configID: configID)?.option == "日本AI"
        }
        XCTAssertNil(model.regionLockSettingsNotice, "确认成功清除提示")

        // 重新打开启用弹层：解除不清除，重开即清。
        model.regionLockSettingsNotice = "stale notice"
        await model.disableRegionLock()
        await self.waitUntil("解除应完成") { model.regionLockState.phase == .idle }
        XCTAssertNotNil(model.regionLockSettingsNotice, "解除本身不清除（残留待打开弹层时清）")
        model.requestRegionLockEnable()
        XCTAssertTrue(model.isRegionLockEnableSheetVisible)
        XCTAssertNil(model.regionLockSettingsNotice, "重新打开启用弹层清除残留提示")
        model.cancelRegionLockEnable()
    }

    func testNotifyOnlyRestoreSkippedWhenRevisionChanged() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        self.seedNotifyOnly(model, configID: configID, country: "US")

        // 启用挂起期间用户主动清除仅提醒（修订号变化）：失败后不得复活旧记录。
        let (gate, continuation) = AsyncStream.makeStream(of: Void.self)
        recorder.submitHandler = { _ in
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            return .failed(reason: "test submit failure")
        }
        model.requestRegionLockEnable()
        model.confirmRegionLockEnable(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("启用产物应已送提交") { recorder.submittedLaunches.count == 1 }
        model.clearRegionLockNotifyOnly()
        continuation.yield(())
        await self.waitUntil("启用失败应撤销") { model.regionLockState.phase == .applyFailed }
        try? await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertNil(model.regionLockPolicyStore.notifyOnlyRecord(configID: configID), "修订号已变，不恢复旧记录")
    }

    func testSettingsNoticeClearedOnExternalInputAndSwitchBack() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        model.regionLockSettingsNotice = "stale notice"
        model.regionLockNoteExternalInputChanged()
        XCTAssertNil(model.regionLockSettingsNotice, "外部输入变化即清除拦截提示")

        model.regionLockSettingsNotice = "stale notice"
        model.regionLockNoteRemoteTargetChanged(isRemote: true)
        XCTAssertNotNil(model.regionLockSettingsNotice, "预览远程方向不清除")
        model.regionLockNoteRemoteTargetChanged(isRemote: false)
        XCTAssertNil(model.regionLockSettingsNotice, "切回本地即清除拦截提示")
        try? await Task.sleep(nanoseconds: 100_000_000)
    }

    func testEnableRejectedForEmptyPoolOrUnknownOption() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)

        // 与改锁同款空池复核：空池地区与目录外选项都不得启用。
        await model.enableRegionLock(group: "国外AI", option: "空池地区", country: "US")
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(recorder.submittedLaunches.isEmpty)
        XCTAssertEqual(model.regionLockState.phase, .idle)

        await model.enableRegionLock(group: "国外AI", option: "不存在的地区", country: "US")
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(recorder.submittedLaunches.isEmpty)
    }

    /// 远程提供者缓存缺失的选项：启用按「不可判定」拒绝（不是空池文案）。
    func testEnableRejectedForUndeterminableOptionLogsUndeterminableReason() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        try self.selectRemoteMissConfig(model)

        await model.enableRegionLock(group: "国外AI", option: "缓存缺失地区", country: "US")

        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID), "不可判定不启用")
        XCTAssertTrue(recorder.submittedLaunches.isEmpty)
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "warning" && $0.message.contains("log.region_lock.enable_rejected_undeterminable")
            },
            "拒绝原因＝不可判定")
        XCTAssertFalse(
            model.errorLogs.contains { $0.message.contains("log.region_lock.enable_rejected_empty_pool") },
            "不可判定不得记空池文案")
    }

    /// 装配层：地区选项的候选数区分「不可判定（nil）」与「空池（0）」。
    func testRegionOptionsAssemblyDistinguishesUndeterminableFromEmptyPool() throws {
        let (model, _) = try self.preparedModel()
        try self.selectRemoteMissConfig(model)

        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let options = AppViewModel.regionLockRegionOptions(
            names: ["缓存缺失地区", "空池地区"], catalog: catalog)

        XCTAssertEqual(options.map(\.candidateCount), [nil, 0] as [Int?], "不可判定 nil 与空池 0 分列")
        XCTAssertEqual(options.first?.isEmptyPool, false, "nil 不是空池")
    }

    /// 改锁到不可判定选项：按「不可判定」拒绝（不是空池文案），零写入。
    func testChangeLockRejectedForUndeterminableOptionLogsUndeterminableReason() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        let providersDir = self.directories.rootDirectoryURL.appendingPathComponent("providers")
        try FileManager.default.createDirectory(at: providersDir, withIntermediateDirectories: true)
        try self.providerYAML.data(using: .utf8)?
            .write(to: providersDir.appendingPathComponent("link1.yaml"), options: .atomic)
        try self.selectRemoteMissConfig(model)
        await self.enableUntilLocked(model, recorder: recorder)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let policyBefore = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        let submitCount = recorder.submittedLaunches.count

        try FileManager.default.removeItem(at: providersDir.appendingPathComponent("link1.yaml"))

        await model.changeRegionLock(option: "缓存缺失地区", country: "US")

        XCTAssertEqual(
            model.regionLockPolicyStore.policy(configID: configID)?.option, policyBefore.option, "拒绝零写入")
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount, "不合成新产物")
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "warning" && $0.message.contains("log.region_lock.change_rejected_undeterminable")
            },
            "拒绝原因＝不可判定")
        XCTAssertFalse(
            model.errorLogs.contains { $0.message.contains("log.region_lock.change_rejected_empty_pool") },
            "不可判定不得记空池文案")
    }

    /// 候选目录 issues 留痕：warning 级记一次，同一组 issues 不重复刷屏。
    func testCatalogIssuesLoggedOnceAsWarning() throws {
        let (model, _) = try self.preparedModel()
        try self.selectRemoteMissConfig(model)

        let catalog = model.regionLockCurrentCatalog()
        XCTAssertNotNil(catalog)
        let warningLogs = model.errorLogs.filter { $0.message.contains("log.region_lock.catalog_issues") }
        XCTAssertEqual(warningLogs.count, 1, "目录 issues 留痕到日志一次")
        XCTAssertEqual(warningLogs.first?.level, "warning")

        _ = model.regionLockCurrentCatalog()
        XCTAssertEqual(
            model.errorLogs.filter { $0.message.contains("log.region_lock.catalog_issues") }.count, 1,
            "同一组 issues 不重复刷屏")
    }

    /// 选择远程缓存缺失夹具配置（写盘＋切换选中）。
    private func selectRemoteMissConfig(_ model: AppViewModel) throws {
        let url = self.directories.configDirectoryURL.appendingPathComponent("remote-miss.yaml")
        try self.remoteMissYAML.data(using: .utf8)?.write(to: url, options: .atomic)
        model.configService.selectConfig(url)
    }

    /// 已锁地区候选不可判定时，同选项仅改期望国家的请求照常可发（与空池守卫同豁免）。
    func testCountryOnlyChangeAllowedWhenLockedOptionUndeterminable() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        let providersDir = self.directories.rootDirectoryURL.appendingPathComponent("providers")
        try FileManager.default.createDirectory(at: providersDir, withIntermediateDirectories: true)
        try self.providerYAML.data(using: .utf8)?
            .write(to: providersDir.appendingPathComponent("link1.yaml"), options: .atomic)
        try self.selectRemoteMissConfig(model)
        await self.enableUntilLocked(model, recorder: recorder)

        try FileManager.default.removeItem(at: providersDir.appendingPathComponent("link1.yaml"))

        // 前提钉桩：删缓存后已锁地区候选确为不可判定（nil），防目录计算引入缓存后
        // 测试静默失去判别力。
        XCTAssertNil(
            model.regionLockLockedRegionOptions().first { $0.name == "美国AI" }?.candidateCount,
            "已锁地区候选应为不可判定")

        model.requestRegionLockChange(option: "美国AI", proposedCountry: "JP")

        let request = try XCTUnwrap(
            model.regionLockChangeRequest, "同选项仅改期望国家不被不可判定拦截")
        XCTAssertEqual(request.newOption, "美国AI")
        XCTAssertEqual(request.proposedCountry, "JP")
        XCTAssertEqual(request.oldOption, "美国AI")
    }

    func testChangeRequestUndeterminableCatalogShowsNotice() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        // 登记运行产物（原始目录来自 note），随后配置目录不可解析 → 候选数 nil。
        let launch = try XCTUnwrap(recorder.submittedLaunches.last)
        model.recordRunningLaunch(launch: launch, sourcePath: self.configURL.path, content: nil)
        try FileManager.default.removeItem(at: self.configURL)

        model.requestRegionLockChange(option: "日本AI")
        XCTAssertNil(model.regionLockChangeRequest, "不可判定不得送协调器静默拒绝")
        XCTAssertNotNil(model.regionLockSettingsNotice, "界面须有无法判定提示")
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.option, "美国AI")
    }

    func testLockChangeSupersededClearsRestorePolicy() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        recorder.submitHandler = { launch in
            launch.regionLockMapping?.lockedOption == "日本AI" ? .superseded : .submitted
        }

        await model.changeRegionLock(option: "日本AI", country: "JP")
        XCTAssertNil(model.regionLockControl.pendingRestorePolicy, "被取代的改锁不得遗留恢复暂存")
        XCTAssertFalse(model.regionLockControl.pendingSettingsRecheck)
    }

    func testLockChangeFailureRestoreKeepsWindowSettings() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 改锁提交挂起期间，仅写策略的设置变化（账号地区）先落盘。
        let (gate, continuation) = AsyncStream.makeStream(of: Void.self)
        recorder.submitHandler = { launch in
            if launch.regionLockMapping?.lockedOption == "日本AI" {
                var iterator = gate.makeAsyncIterator()
                _ = await iterator.next()
                return .failed(reason: "test submit failure")
            }
            return .submitted
        }
        let changeTask = Task { await model.changeRegionLock(option: "日本AI", country: "JP") }
        await self.waitUntil("改锁产物应已送提交") {
            recorder.submittedLaunches.contains { $0.regionLockMapping?.lockedOption == "日本AI" }
        }
        await model.updateRegionLockSettings { $0.accountRegion = "JP" }
        continuation.yield(())
        await changeTask.value
        await self.waitUntil("失败恢复应回到旧目标且保留窗口内设置") {
            model.regionLockState.phase == .locked
                && model.regionLockPolicyStore.policy(configID: configID)?.option == "美国AI"
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.option, "美国AI")
        XCTAssertEqual(policy.country, "US")
        XCTAssertEqual(policy.accountRegion, "JP", "只回滚 option/country，不回滚整份旧快照")
    }

    // MARK: - 文案 key 成对

    func testNewLocalizationKeysPairedAndNonEmpty() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Resources/Localization", isDirectory: true)
        func table(_ language: String) throws -> [String: String] {
            let url = root
                .appendingPathComponent("\(language).lproj", isDirectory: true)
                .appendingPathComponent("Localizable.strings")
            let data = try Data(contentsOf: url)
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            return try XCTUnwrap(plist as? [String: String])
        }
        let zh = try table("zh-Hans")
        let en = try table("en")
        let keys = [
            "ui.section.region_lock",
            "ui.settings.region_lock_enabled",
            "ui.settings.region_lock_enabled.help",
            "ui.settings.region_lock_group",
            "ui.settings.region_lock_group.help",
            "ui.settings.region_lock_region",
            "ui.settings.region_lock_region.help",
            "ui.settings.region_lock_probe_interval",
            "ui.settings.region_lock_probe_interval.manual",
            "ui.settings.region_lock_probe_interval.hours",
            "ui.settings.region_lock_drift_action",
            "ui.settings.region_lock_drift_action.notify_only",
            "ui.settings.region_lock_drift_action.notify_recheck",
            "ui.settings.region_lock_drift_action.notify_recheck_block",
            "ui.settings.region_lock_sticky",
            "ui.settings.region_lock_sticky.help",
            "ui.settings.region_lock_strict",
            "ui.settings.region_lock_strict.help",
            "ui.settings.region_lock_strict_off_confirm",
            "ui.settings.region_lock_probe_ipv6",
            "ui.settings.region_lock_probe_ipv6.help",
            "ui.settings.region_lock_align_general_exit",
            "ui.settings.region_lock_align_general_exit.help",
            "ui.settings.region_lock_general_block_when_empty",
            "ui.settings.region_lock_general_block_when_empty.help",
            "ui.settings.region_lock_general_exclude.help",
            "ui.settings.region_lock_account_region",
            "ui.settings.region_lock_account_region.none",
            "ui.settings.region_lock_account_region.help",
            "ui.settings.region_lock_empty_pool",
            "ui.settings.region_lock_expected_country",
            "ui.settings.region_lock_last_verified",
            "ui.settings.region_lock_next_recheck",
            "ui.settings.region_lock_drift_pending",
            "ui.settings.region_lock_blocked_reason.environment",
            "ui.settings.region_lock_blocked_reason.pending",
            "ui.settings.region_lock_advanced_title",
            "ui.settings.region_lock_advanced_modified",
            "ui.settings.region_lock_probe_interval.explain",
            "ui.settings.region_lock_probe_ipv6.explain",
            "ui.settings.region_lock_drift_action.explain",
            "ui.settings.region_lock_sticky.explain",
            "ui.settings.region_lock_strict.explain",
            "ui.settings.region_lock_align_general_exit.explain",
            "ui.settings.region_lock_general_groups_header",
            "ui.settings.region_lock_general_groups_hint",
            "ui.settings.region_lock_general_groups_empty",
            "ui.settings.region_lock_general_groups_all_on",
            "ui.settings.region_lock_general_groups_all_off",
            "ui.settings.region_lock_general_block_when_empty.explain",
            "ui.settings.region_lock_general_block_when_empty.disabled",
            "ui.settings.region_lock_account_region.explain",
            "ui.settings.region_lock_verify_subtitle",
            "ui.settings.region_lock_never_verified",
            "ui.proxy.region_lock_pending_progress",
            "ui.settings.region_lock_blocked_reason.unknown",
            "ui.settings.region_lock_blocked_reason.deviated",
            "ui.settings.region_lock_blocked_reason.unavailable",
            "ui.settings.region_lock_blocked_reason.option_invalid",
            "ui.settings.region_lock_status_apply_failed_hint",
            "ui.settings.region_lock_status_unconfirmed_hint",
            "ui.settings.region_lock_preflight_block_title",
            "ui.settings.region_lock_preflight_env_body",
            "ui.settings.region_lock_preflight_binary_body",
            "ui.settings.region_lock_preflight_continue_hint",
            "ui.settings.region_lock_enable_confirm_despite_block",
            "ui.settings.region_lock_boundary_title",
            "ui.settings.region_lock_boundary",
            "ui.settings.region_lock_enable_notice",
            "ui.settings.region_lock_enable_confirm",
            "ui.settings.region_lock_expected_country.help",
            "ui.settings.region_lock_probe_notice",
            "ui.proxy.region_lock_badge",
            "ui.proxy.region_lock_switch_confirm",
            "ui.proxy.region_lock_pending",
            "ui.proxy.region_lock_reject_blocked",
            "ui.proxy.region_lock_ipv4_only",
            "ui.proxy.region_lock_conflict",
            "ui.proxy.region_lock_apply_failed",
            "ui.proxy.region_lock_inactive",
            "ui.proxy.region_lock_recheck",
            "ui.proxy.region_lock_unlock",
            "ui.proxy.region_lock_change",
            "ui.proxy.region_lock_confirm_recovery",
            "ui.proxy.region_lock_candidate_notice",
            "ui.proxy.region_lock_enable_now",
            "ui.proxy.region_lock_account_mismatch",
            "ui.proxy.region_lock_sniffer_hint",
            "ui.proxy.region_lock_change_region",
            "ui.proxy.region_lock_locked_help",
            "app.regionlock.general_passthrough",
            "app.regionlock.general_narrowed",
            "app.regionlock.general_blocked",
            "app.regionlock.general_excluded",
            "app.regionlock.manual_conflict",
            "app.regionlock.manual_target_unavailable",
            "app.regionlock.locked",
            "app.regionlock.drift",
            "app.regionlock.all_unusable",
            "app.regionlock.notifier.drift.title",
            "app.regionlock.notifier.all_unusable.title",
            "log.region_lock.settings_deferred_to_core_start",
            "ui.settings.region_lock_notify_only",
            "ui.settings.region_lock_notify_only_hint",
            "ui.settings.region_lock_notify_only_reenable",
            "ui.settings.region_lock_notify_only_reenable_confirm",
            "ui.settings.region_lock_notify_only_clear",
            "ui.settings.region_lock_remote_unavailable",
            "ui.settings.region_lock_change_undeterminable",
            "log.region_lock.enable_rejected_empty_pool",
            "log.region_lock.enable_rejected_undeterminable",
            "log.region_lock.change_rejected_undeterminable",
            "log.region_lock.catalog_issues",
            "log.region_lock.environment_unprovable",
            "ui.settings.region_lock_undeterminable",
            "log.region_lock.change_failed_policy_gone",
            "ui.proxy.region_lock_country_change_confirm",
            "app.regionlock.environment_product_unreadable",
            "app.regionlock.environment_yaml_unparsable",
            "app.regionlock.environment_field_not_address_list",
            "app.regionlock.environment_field_not_address_or_list",
            "app.regionlock.environment_corp_node_missing",
            "app.regionlock.environment_corp_node_incomplete",
            "ui.exit_region.status.region_locked",
            "ui.settings.region_lock_country_pick_placeholder",
            "ui.settings.region_lock_country_pick_search_placeholder",
            "ui.settings.region_lock_country_pick_clear_search",
            "ui.settings.region_lock_country_pick_no_match",
            "ui.settings.region_lock_country_pick_current",
            "ui.settings.region_lock_country_pick_none",
            "ui.settings.region_lock_country_pick_hint_derived",
            "ui.settings.region_lock_country_pick_hint_ambiguous",
            "ui.settings.region_lock_country_pick_hint_unresolved",
        ]
        for key in keys {
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "zh-Hans 缺 key：\(key)")
            XCTAssertFalse(en[key]?.isEmpty ?? true, "en 缺 key：\(key)")
        }
        // 自由文本入口移除后，三个旧 key 两份语言包均不得残留。
        for removed in [
            "ui.settings.region_lock_country_placeholder",
            "ui.settings.region_lock_country_unrecognized",
            "ui.settings.region_lock_country_multiple",
            "ui.settings.region_lock_measured_country",
            "ui.settings.region_lock_progress",
        ] {
            XCTAssertNil(zh[removed], "zh-Hans 残留旧 key：\(removed)")
            XCTAssertNil(en[removed], "en 残留旧 key：\(removed)")
        }
    }
}

/// 测试内核替身：不可变常量 final 类，直接 Sendable（不用 @unchecked）。
private final class RegionLockSettingsTestCore: MihomoControlling, Sendable {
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

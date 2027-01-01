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
        timeout: TimeInterval = 5,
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
                    return .submitted
                },
                readback: { [weak self] expectations in
                    self?.readbackExpectations.append(expectations)
                    return .consistent
                },
                probe: { [weak self] request in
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
        // 「日本AI」不在国家码建议表：必须手选国家码后才可确认。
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

    // MARK: - 严格模式关闭（明确解除锁定）

    func testStrictOffCancelKeepsLockAndConfirmUnlocks() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        model.regionLockStrictOffConfirmationProbe = { false }
        model.applyRegionLockStrictToggle(false)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.enabled, true)
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.strict, true)

        model.regionLockStrictOffConfirmationProbe = { true }
        model.applyRegionLockStrictToggle(false)
        await self.waitUntil("确认关闭严格模式应解除锁定") {
            model.regionLockPolicyStore.policy(configID: configID) == nil
                && model.regionLockState.phase == .idle
        }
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
        XCTAssertEqual(
            AppViewModel.regionLockGroupBadgeKey(
                phase: .blocked, blockedReason: .unknown, ipv4Only: false, hasManualConflict: false),
            "ui.proxy.region_lock_unknown")
        for reason in [RegionLockBlockedReason.unverified, .deviated, .unavailable, .optionInvalid] {
            XCTAssertEqual(
                AppViewModel.regionLockGroupBadgeKey(
                    phase: .blocked, blockedReason: reason, ipv4Only: false, hasManualConflict: false),
                "ui.proxy.region_lock_blocked")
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
            "ui.settings.region_lock_measured_country",
            "ui.settings.region_lock_last_verified",
            "ui.settings.region_lock_next_recheck",
            "ui.settings.region_lock_progress",
            "ui.settings.region_lock_drift_pending",
            "ui.settings.region_lock_boundary_title",
            "ui.settings.region_lock_boundary",
            "ui.settings.region_lock_enable_notice",
            "ui.settings.region_lock_enable_confirm",
            "ui.settings.region_lock_country_placeholder",
            "ui.settings.region_lock_probe_notice",
            "ui.proxy.region_lock_badge",
            "ui.proxy.region_lock_switch_confirm",
            "ui.proxy.region_lock_pending",
            "ui.proxy.region_lock_unknown",
            "ui.proxy.region_lock_blocked",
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
        ]
        for key in keys {
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "zh-Hans 缺 key：\(key)")
            XCTAssertFalse(en[key]?.isEmpty ?? true, "en 缺 key：\(key)")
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

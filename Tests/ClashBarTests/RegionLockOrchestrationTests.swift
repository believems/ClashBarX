import AppKit
import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L L2.3）：地区锁定状态机与编排——纯逻辑测试
/// （不启动内核、不联网）：提交／读回／时钟／清连经 RegionLockEffects 闭包替身注入，
/// 探测结果与延迟由替身控制；合成走真实链（临时目录合成夹具，无网络）。
/// 覆盖：启用成功／提交失败撤销／控制器失联；准入完成只读回不重载（产物相同）与
/// 重载（产物不同）；代次过期结果作废；重复触发合并；周期 0 不自动探测但失效仍撤销；
/// 偏离三档；改锁成功／失败恢复旧锁／空池拒绝；解除（内核运行／未运行／失败恢复）；
/// 远程目标不启任务、切回核对；读回不一致→保护未确认；候选发现与两张数据表；
/// 环境摘要采集口径；探测目标装配。
@MainActor
final class RegionLockOrchestrationTests: XCTestCase {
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

    /// 单区域建议组形态（候选发现的正例：首成员是地区名「美国」）。
    private let suggestionYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-groups:
      - name: AI
        type: select
        proxies: [美国, 代理连接]
      - name: 美国
        type: select
        proxies: [直连静态]
      - name: 代理连接
        type: select
        proxies: [美国, DIRECT]
    rules:
      - MATCH,AI
    """

    // MARK: - 环境

    @discardableResult
    private func makeEnvironment() throws -> URL {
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
        return home
    }

    /// UserDefaults 隔离沿用 RegionLockChainTests 先例（argumentDomain 快照恢复式）：
    /// 防止 @AppStorage 读到宿主环境值；本批不改任何键，仅在 teardown 原样恢复。
    private func makeModel(coreRunning: Bool = true, configName: String = "wt-l3a.yaml") -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: StaticLifecycleTestCore(isRunning: coreRunning),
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
        // 测试收尾：停掉编排后台任务（在途探测与周期排程）。
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        return model
    }

    private var configURL: URL {
        self.directories.configDirectoryURL.appendingPathComponent("wt-l3a.yaml")
    }

    private func installAndSelect(_ model: AppViewModel) {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(self.configURL)
    }

    /// 选中测试配置并返回配置稳定 ID。
    private func preparedModel(coreRunning: Bool = true) throws -> (AppViewModel, String) {
        try self.makeEnvironment()
        let model = self.makeModel(coreRunning: coreRunning)
        self.installAndSelect(model)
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

    // MARK: - 探测与效果替身

    /// 全部记录可查、结果可控的效果替身（提交／读回结果按队列消费，空则用默认值）。
    @MainActor
    private final class Recorder {
        var submitOutcomes: [RegionLockSubmitEffectOutcome] = []
        var readbackOutcomes: [RegionLockReadbackEffectOutcome] = []
        var probeHandler: (@MainActor (RegionLockProbeRequest) async -> RegionExitProbeRunResult)?
        /// 逐次探测结果队列（偏离一轮后自动重测等场景：首轮弹出、之后回退默认）。
        var probeHandlerQueue: [@MainActor (RegionLockProbeRequest) async -> RegionExitProbeRunResult] = []
        /// D36③ 修正批：轮收尾复采样读回计数（作废轮／无受监片段轮不得发起）。
        var resampleCounts = 0
        /// 复采样结果覆盖（缺省 nil＝复采样失败）。
        var resampleHandler: (@MainActor () -> RegionProbeProxySnapshot?)?
        var submittedLaunches: [CoreLaunchConfig] = []
        var submittedContents: [String] = []
        var readbackExpectations: [[RegionRestrictionNote.ReadbackExpectation]] = []
        var probeRequests: [RegionLockProbeRequest] = []
        var cleanupScopeGroups: [[String]] = []
        var performedCleanups: [[FailoverForcedCleanupScope]] = []
        var driftCleanupNodeNames: [[String]] = []
        /// 组名 → 当前选择（groupSelection 替身返回值；缺省＝已换选择）。
        var groupSelections: [String: String] = [:]
        /// 全部组的选择保持快照值（模拟「产物变化但选择未变」——清连应全部跳过）。
        var selectionsUnchanged = false
        /// 全组回查结果覆盖（次要1：.unavailable＝传输错误全跳过；.missing＝组不存在）。
        var groupSelectionLookup: RegionLockGroupSelectionLookup?
        /// 通知事件顺序（重要2：发送与撤下同队列串行）：「post:<标题>」／「retract」。
        var noticeTrace: [String] = []
        var now = Date()
        /// 偏离场景推进时钟用。
        var clockAdvance: TimeInterval = 0

        var runningContentOverride: (@MainActor () -> String?)?

        func effects(for model: AppViewModel) -> RegionLockEffects {
            var effects = RegionLockEffects(
                synthesize: { [weak model] in
                    guard let model, let path = model.configService.selectedConfig?.path else {
                        throw RegionLockApplicationError.productUnreadable("")
                    }
                    return try model.prepareCoreLaunchConfig(configPath: path)
                },
                runningProductContent: { [weak self] in
                    if let override = self?.runningContentOverride { return override() }
                    return self?.submittedContents.last
                },
                submit: { [weak self] launch in
                    guard let self else { return .failed(reason: "recorder gone") }
                    self.submittedLaunches.append(launch)
                    if let content = try? String(contentsOfFile: launch.path, encoding: .utf8) {
                        self.submittedContents.append(content)
                    }
                    if !self.submitOutcomes.isEmpty {
                        return self.submitOutcomes.removeFirst()
                    }
                    return .submitted
                },
                readback: { [weak self] expectations in
                    guard let self else { return .inconsistent(detail: "recorder gone") }
                    self.readbackExpectations.append(expectations)
                    if !self.readbackOutcomes.isEmpty {
                        return self.readbackOutcomes.removeFirst()
                    }
                    return .consistent
                },
                probe: { [weak self] request, _ in
                    guard let self else {
                        return RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
                    }
                    self.probeRequests.append(request)
                    if !self.probeHandlerQueue.isEmpty {
                        return await self.probeHandlerQueue.removeFirst()(request)
                    }
                    if let handler = self.probeHandler {
                        return await handler(request)
                    }
                    return Self.qualifiedResult(for: request, at: self.currentNow())
                },
                prepareCleanupScopes: { [weak self] groups in
                    self?.cleanupScopeGroups.append(groups)
                    // 真实形态的 scope（旧选择快照），供「仅当选择已被撤销」过滤与断言。
                    return groups.map { group in
                        FailoverForcedCleanupScope(
                            group: group,
                            revokedSelection: "revoked-\(group)",
                            savedConnectionIDs: [])
                    }
                },
                performCleanup: { [weak self] scopes in
                    self?.performedCleanups.append(scopes)
                },
                closeDriftConnections: { [weak self] nodeNames in
                    self?.driftCleanupNodeNames.append(nodeNames)
                },
                postRegionLockNotice: { [weak self] title, _ in
                    self?.noticeTrace.append("post:\(title)")
                },
                retractRegionLockNotice: { [weak self] in
                    self?.noticeTrace.append("retract")
                },
                groupSelection: { [weak self] group in
                    // 缺省模拟「选择已被撤销」（now ≠ 快照 revoked）；selectionsUnchanged
                    // 或 groupSelections 覆盖可模拟选择未变；groupSelectionLookup
                    // 覆盖整组回查结果（传输错误／组不存在）。
                    if let lookup = self?.groupSelectionLookup { return lookup }
                    if self?.selectionsUnchanged == true { return .selection("revoked-\(group)") }
                    return .selection(self?.groupSelections[group] ?? "changed-\(group)")
                },
                now: { [weak self] in self?.currentNow() ?? Date() })
            // D36③ 修正批：复采样计数＋可控结果（缺省 nil＝复采样失败，与测试
            // 控制器不可达同形）。
            effects.resampleProxySnapshot = { [weak self] in
                guard let self else { return nil }
                self.resampleCounts += 1
                if let handler = self.resampleHandler { return handler() }
                return nil
            }
            return effects
        }

        func currentNow() -> Date {
            self.now.addingTimeInterval(self.clockAdvance)
        }

        /// 全员同国合格（实测＝期望国家）。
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

        /// 全员异国（实测落别国）。
        nonisolated static func deviatedResult(
            for request: RegionLockProbeRequest, measured: String, at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: .unqualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .differentCountry(country: measured)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 混合：指定节点异国，其余合格。
        nonisolated static func mixedResult(
            for request: RegionLockProbeRequest,
            deviatedNodeNames: Set<String>,
            measured: String,
            at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                let deviated = deviatedNodeNames.contains(node.name)
                return RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: deviated ? .unqualified : .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: deviated
                            ? .differentCountry(country: measured)
                            : .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 全员未知（零实测证据；D35 阶梯登记口径）。
        nonisolated static func zeroEvidenceResult(
            for request: RegionLockProbeRequest,
            at sampledAt: Date,
            interruption: RegionExitProbeRunResult.Interruption? = nil) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                RegionNodeProber.unknownOutcome(
                    entry: RegionProbeNodeEntry(
                        nodeName: node.name,
                        identity: node.identity,
                        groupName: "",
                        listenerName: "",
                        port: 0,
                        credential: RegionProbeCredential(username: "", password: "")),
                    reason: .noResponse,
                    ipv6Enabled: request.ipv6Enabled,
                    port: nil)
            }
            return RegionExitProbeRunResult(
                outcomes: outcomes,
                didComplete: interruption == nil,
                interruption: interruption)
        }
    }

    /// 完整启用并核验到已锁定（默认全员同国合格）。
    private func enableUntilLocked(
        _ model: AppViewModel, recorder: Recorder, group: String = "国外AI",
        option: String = "美国AI", country: String = "US") async
    {
        await model.regionLockHandle(
            .enable(group: group, option: option, country: country),
            effects: recorder.effects(for: model))
        await self.waitUntil("enable 流程应完成到 locked") {
            model.regionLockState.phase == .locked
        }
    }

    // MARK: - 启用

    func testEnableSucceedsThroughRejectProductThenProbeToLocked() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "us")

        // 意愿先落（小写国家码在策略边界归一化为大写）。
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(policy.enabled)
        XCTAssertEqual(policy.group, "国外AI")
        XCTAssertEqual(policy.option, "美国AI")
        XCTAssertEqual(policy.country, "US")
        // 冷启动无准入 → 拒绝产物先提交（新核首次载入就带保护）。
        XCTAssertEqual(recorder.submittedLaunches.count, 1)
        XCTAssertTrue(recorder.submittedLaunches[0].isRegionLocked)
        XCTAssertTrue(recorder.submittedLaunches[0].regionLockMapping?.rejected ?? false)
        // 读回核对：锁定组 REJECT 期望。
        let enableReadback = recorder.readbackExpectations.first ?? []
        XCTAssertTrue(enableReadback.contains {
            $0.group == "国外AI" && $0.expectedAll == ["REJECT"] && $0.expectedNow == "REJECT"
        })

        await self.waitUntil("探测完成后应进入 locked") {
            model.regionLockState.phase == .locked
        }
        // 探测：锁定选项子树全部候选，期望国家大写。
        XCTAssertEqual(recorder.probeRequests.count, 1)
        XCTAssertEqual(recorder.probeRequests[0].nodes.map(\.name), ["US-A", "US-B"])
        XCTAssertEqual(recorder.probeRequests[0].expectedCountry, "US")
        // 准入落账：指纹＝策略判定指纹，ipv4Only＝!probeIPv6，有效期＝复核周期上限。
        let fingerprint = policy.judgmentFingerprint
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        XCTAssertEqual(Set(records.map(\.identity)), Set(recorder.probeRequests[0].nodes.map(\.identity)))
        for record in records {
            XCTAssertEqual(record.status, .qualified)
            XCTAssertEqual(record.country, "US")
            XCTAssertEqual(record.ipv4Only, false)
            XCTAssertEqual(record.policyFingerprint, fingerprint)
            XCTAssertEqual(record.validUntil, recorder.currentNow().addingTimeInterval(6 * 3600))
        }
        // 准入后重合成 → 产物变化 → 重载（第二次提交），读回一致 → locked。
        XCTAssertEqual(recorder.submittedLaunches.count, 2)
        XCTAssertFalse(recorder.submittedLaunches[1].regionLockMapping?.rejected ?? true)
        // 运行态：期望与实测分列。
        let state = model.regionLockState
        XCTAssertEqual(state.phase, .locked)
        XCTAssertEqual(state.lockedGroup, "国外AI")
        XCTAssertEqual(state.expectedCountry, "US")
        XCTAssertEqual(state.measuredCountries, ["US"])
        XCTAssertNotNil(state.lastVerifiedAt)
        XCTAssertNotNil(state.nextRecheckAt)
        XCTAssertEqual(state.blockedReason, nil)
    }

    func testEnableWithCoreNotRunningPersistsIntentOnly() async throws {
        let (model, configID) = try self.preparedModel(coreRunning: false)
        let recorder = Recorder()
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(policy.enabled)
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "内核未运行不提交")
        XCTAssertEqual(recorder.probeRequests.count, 0, "内核未运行不探测")
        XCTAssertEqual(model.regionLockState.phase, .pendingVerification)
    }

    func testEnableSubmitFailureRevokesPolicy() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        XCTAssertEqual(model.regionLockState.phase, .applyFailed)
        // 首次启用不成功明确撤销（不显示已锁定）。
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(recorder.probeRequests.count, 0)
    }

    func testEnableControllerUnreachableKeepsPolicyAsProtectionUnconfirmed() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        recorder.submitOutcomes = [.unreachable(reason: "connection refused")]
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        XCTAssertEqual(model.regionLockState.phase, .protectionUnconfirmed)
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(policy.enabled, "失联保留意愿，重试入口仍在")
    }

    /// l4-probe-dns（BOSS 2027-01-02 拍板）：默认只影响 AI 分组——首次启用（无既有记录）后
    /// 策略记录 alignGeneralExit 为 false，受限产物不收窄任何通用组（「代理连接」保持原成员）。
    func testFirstEnableDefaultsGeneralGroupsUnaligned() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertFalse(policy.alignGeneralExit, "默认只影响 AI 分组（BOSS 2027-01-02）")
        // 全部提交产物都不收窄通用组（映射无通用组状态）。
        for launch in recorder.submittedLaunches {
            XCTAssertTrue(
                launch.regionLockMapping?.generalGroups.isEmpty ?? true,
                "默认不收窄通用组，实际 \(launch.regionLockMapping?.generalGroups ?? [])")
        }
        // 「代理连接」保持原组名与成员结构（成员指向受限共享副本，组本身不换名、
        // 不收窄为同国分支）。
        let content = try XCTUnwrap(recorder.submittedContents.last)
        let root = try XCTUnwrap(Yams.load(yaml: content) as? [String: Any])
        let groups: [String: [String: Any]] = (root["proxy-groups"] as? [[String: Any]] ?? [])
            .reduce(into: [:]) { map, entry in
                if let name = entry["name"] as? String { map[name] = entry }
            }
        let general = try XCTUnwrap(groups["代理连接"], "通用组保持原组名（不换名）")
        let members = general["proxies"] as? [String] ?? []
        XCTAssertEqual(members.count, 3, "成员结构不变（未收窄），实际 \(members)")
        XCTAssertEqual(members.last, "DIRECT")
        XCTAssertTrue(
            members.dropLast().allSatisfy { $0.contains("美国AI") || $0.contains("日本AI") },
            "成员仍指向原选项的受限共享副本，实际 \(members)")
    }

    /// l4-probe-dns：节点核验启动失败诊断留痕——预检失败的内核错误行与剔除的 rule-set:
    /// 策略键数经 RunResult 外发，编排层记 WARNING（文案含内核错误行）；同一内容不重复记。
    func testProbeStartupDiagnosticsLoggedOnceAsWarning() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        let coreErrorLines = [#"time="2027-01-02T15:36:12+08:00" level=error msg="not found rule-set: ai""#]
        recorder.probeHandler = { request in
            var result = Recorder.qualifiedResult(for: request, at: recorder.currentNow())
            result.startupDiagnostics = RegionProbeStartupDiagnostics(
                preflightCoreErrorLines: coreErrorLines,
                droppedRuleSetPolicyKeyCount: 2,
                missingGeodataFileNames: ["GeoSite.dat"])
            return result
        }
        await self.enableUntilLocked(model, recorder: recorder)

        let warnings = model.errorLogs.filter {
            $0.level == "warning" && $0.message.contains("log.region_lock.probe_preflight_failed")
        }
        XCTAssertEqual(warnings.count, 1, "预检失败须记一次 WARNING，实际 \(model.errorLogs)")
        // 剔除键数与缺失 geodata 同轮留痕（info 级，非失败）。
        XCTAssertTrue(model.errorLogs.contains {
            $0.level == "info" && $0.message.contains("log.region_lock.probe_ruleset_policy_dropped")
        })
        XCTAssertTrue(model.errorLogs.contains {
            $0.level == "info" && $0.message.contains("log.region_lock.probe_geodata_missing")
        })

        // 去重口径（直接调用，确定性）：同一内容重复投递不重复记；内容变化再记；
        // 空诊断复位后同内容可再记（与环境不可证同一口径）。测试环境文案回退为 key，
        // 以 key 计数。
        let diagnostics = RegionProbeStartupDiagnostics(
            preflightCoreErrorLines: coreErrorLines,
            droppedRuleSetPolicyKeyCount: 2,
            missingGeodataFileNames: ["GeoSite.dat"])
        func warningCount() -> Int {
            model.errorLogs
                .filter { $0.message.contains("log.region_lock.probe_preflight_failed") }.count
        }
        model.regionLockLogProbeStartupDiagnostics(diagnostics)
        XCTAssertEqual(warningCount(), 1, "同一诊断内容不重复记")
        var changed = diagnostics
        changed.preflightCoreErrorLines.append(#"level=error msg="another failure""#)
        model.regionLockLogProbeStartupDiagnostics(changed)
        XCTAssertEqual(warningCount(), 2, "诊断内容变化须再记")
        model.regionLockLogProbeStartupDiagnostics(nil)
        model.regionLockLogProbeStartupDiagnostics(diagnostics)
        XCTAssertEqual(warningCount(), 3, "无诊断复位后同内容可再记")
        // M1（复验）：仅内核 time= 时间戳不同的同内容失败不重复记。
        var timeShifted = diagnostics
        timeShifted.preflightCoreErrorLines = [
            #"time="2027-01-02T18:00:00+08:00" level=error msg="not found rule-set: ai""#,
        ]
        model.regionLockLogProbeStartupDiagnostics(timeShifted)
        XCTAssertEqual(warningCount(), 3, "仅时间戳不同视为同一内容")
    }

    // MARK: - 准入完成：产物相同只读回不重载

    func testAdmissionUnchangedProductReloadsNothing() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submittedCount = recorder.submittedLaunches.count
        let readbackCount = recorder.readbackExpectations.count
        XCTAssertEqual(submittedCount, 2)

        // 第二轮核验（手动）：同证据 → 产物逐字相同 → 不重载、只读回。
        let scopeCount = recorder.cleanupScopeGroups.count
        let performedCount = recorder.performedCleanups.count
        await model.regionLockRequestManualProbe()
        await self.waitUntil("第二轮核验应完成") {
            recorder.probeRequests.count == 2
        }
        await self.waitUntil("第二轮应用应完成") {
            recorder.readbackExpectations.count > readbackCount
        }
        XCTAssertEqual(recorder.submittedLaunches.count, submittedCount, "产物相同不得重载")
        XCTAssertEqual(recorder.cleanupScopeGroups.count, scopeCount, "产物相同轮次不做件F 快照")
        XCTAssertEqual(recorder.performedCleanups.count, performedCount, "产物相同轮次不执行件F 清连")
        XCTAssertEqual(model.regionLockState.phase, .locked)
    }

    func testAdmissionChangedProductReloadsAndCleansUp() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submittedCount = recorder.submittedLaunches.count
        let cleanupCount = recorder.performedCleanups.count
        let scopeCount = recorder.cleanupScopeGroups.count

        // 第二轮：US-B 落别国（此前合格身份偏离）。
        let sampledAt = recorder.currentNow()
        recorder.probeHandler = { request in
            Recorder.mixedResult(
                for: request,
                deviatedNodeNames: ["US-B"],
                measured: "JP",
                at: sampledAt)
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离后的重载应发生") {
            recorder.submittedLaunches.count > submittedCount
        }
        await self.waitUntil("偏离处置应完成") {
            model.regionLockState.phase != .pendingVerification && recorder.performedCleanups.count > cleanupCount
        }
        // 产物变化 → 重载；件F 清理范围含锁定组与受限分支。
        XCTAssertGreaterThan(recorder.submittedLaunches.count, submittedCount)
        XCTAssertGreaterThan(recorder.cleanupScopeGroups.count, scopeCount)
        XCTAssertTrue(recorder.cleanupScopeGroups.last?.contains("国外AI") ?? false)
        // 选择确已被撤销（now ≠ 快照 revoked）→ 清连执行且 scope 非空。
        XCTAssertGreaterThan(recorder.performedCleanups.count, cleanupCount)
        XCTAssertFalse(recorder.performedCleanups.last?.isEmpty ?? true, "选择已换时清连 scope 不为空")
        // 偏离连接清理按节点名（chains 精确判定由生产实现承载，替身只记录入参）。
        XCTAssertEqual(recorder.driftCleanupNodeNames, [["US-B"]])
        // US-A 仍合格 → locked；偏离记录在状态里（期望与实测分列）。
        XCTAssertEqual(model.regionLockState.phase, .locked)
        XCTAssertEqual(model.regionLockState.drifts.count, 1)
        XCTAssertEqual(model.regionLockState.drifts.first?.measuredCountry, "JP")
        XCTAssertTrue(model.regionLockState.measuredCountries.contains("JP"))
    }

    // MARK: - 代次与合并

    func testStaleProbeGenerationDiscarded() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitCount = recorder.submittedLaunches.count
        let recordCount = model.regionAdmissionStore.records(configID: configID, group: "国外AI").count

        // 错误代次：作废。
        await model.regionLockHandle(.probeSettled(generation: 999, result: Recorder.qualifiedResult(
            for: recorder.probeRequests[0], at: recorder.currentNow())))
        XCTAssertEqual(
            model.regionAdmissionStore.records(configID: configID, group: "国外AI").count,
            recordCount)
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount)

        // 有效代次但期间有提交（外部重载插队，沿用 configSubmitSequence）：过期作废。
        recorder.probeHandler = { request in
            try? await Task.sleep(nanoseconds: 150_000_000)
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockHandle(.manualProbeRequested(identities: nil), effects: recorder.effects(for: model))
        // 在途期间模拟外部提交（提交代次快照已取自发起时）。
        model.configSubmitSequence += 1
        await self.waitUntil("在途探测应完成") { model.regionLockControl.activeProbe == nil }
        XCTAssertEqual(
            model.regionAdmissionStore.records(configID: configID, group: "国外AI").count,
            recordCount,
            "提交代次已变化的结果必须作废")
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount)
    }

    func testRepeatedTriggersMergeIntoSingleProbe() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        // 直接写策略（跳过 enable），模拟已启用状态。
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        try model.regionLockPolicyStore.replacePolicy(configID: XCTUnwrap(model.manualSelectionConfigID), policy)

        recorder.probeHandler = { request in
            try? await Task.sleep(nanoseconds: 150_000_000)
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        await model.regionLockHandle(.externalInputChanged, effects: recorder.effects(for: model))
        await self.waitUntil("探测应完成") { model.regionLockControl.activeProbe == nil }
        // 每代单任务：三次触发合并为一轮（自己的流程不再触发同一轮全量扫描）。
        XCTAssertEqual(recorder.probeRequests.count, 1)
    }

    // MARK: - 周期 0（仅手动）

    func testManualOnlyIntervalZeroNoAutoProbeButRevokesOnExternalChange() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        policy.probeIntervalHours = 0
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        // 播种已过期的合格记录（失效证据）。
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identity = try XCTUnwrap(catalog.nodes["US-A"]?.first?.identity)
        let past = recorder.currentNow().addingTimeInterval(-10 * 3600)
        model.regionAdmissionStore.record(configID: configID, group: "国外AI", entry: RegionAdmissionEntry(
            identity: identity,
            country: "US",
            status: .qualified,
            ipv4Only: false,
            sampledAt: past,
            validUntil: past.addingTimeInterval(3600),
            portHint: nil,
            policyFingerprint: policy.judgmentFingerprint))

        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        XCTAssertEqual(recorder.probeRequests.count, 0, "仅手动模式启动不自动探测")

        await model.regionLockHandle(.externalInputChanged, effects: recorder.effects(for: model))
        await self.waitUntil("撤销后拒绝产物应提交") { !recorder.submittedContents.isEmpty }
        // 不静默发请求；撤销旧准入并提交拒绝产物。
        XCTAssertEqual(recorder.probeRequests.count, 0)
        XCTAssertTrue(
            model.regionAdmissionStore.records(configID: configID, group: "国外AI").isEmpty,
            "外部输入变化应撤销旧准入")
        XCTAssertEqual(model.regionLockState.phase, .blocked)
    }

    // MARK: - 偏离三档（D14）

    private func enablePolicyWithDriftAction(
        _ model: AppViewModel, configID: String, action: RegionLockDriftAction) async throws -> RegionLockPolicyRecord
    {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        policy.driftAction = action
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        return model.regionLockPolicyStore.policy(configID: configID)!
    }

    func testDriftNotifyOnlyDoesNotRecheck() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        _ = try await self.enablePolicyWithDriftAction(model, configID: configID, action: .notifyOnly)

        let sampledAt = recorder.currentNow()
        recorder.probeHandler = { request in
            Recorder.deviatedResult(for: request, measured: "JP", at: sampledAt)
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离处置应完成（无重测）") {
            model.regionLockState.phase == .blocked && recorder.probeRequests.count == 2
        }
        // 仅提示：不再发起额外重测；D17 仍执行（无合格成员 → 拒绝产物）。
        XCTAssertEqual(recorder.probeRequests.count, 2, "仅提示档不得发起额外重测")
        XCTAssertEqual(model.regionLockState.phase, .blocked)
        XCTAssertEqual(model.regionLockState.blockedReason, .deviated)
        XCTAssertEqual(model.regionLockState.drifts.count, 2)
    }

    func testDriftNotifyAndRecheckRecoversWithNewEvidence() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        // 默认即 notifyAndRecheck；显式写一遍保证可读。
        _ = try await self.enablePolicyWithDriftAction(model, configID: configID, action: .notifyAndRecheck)

        // 第一轮（手动）全员异国；自动重测（新证据）回退默认合格。
        let sampledAt = recorder.currentNow()
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: sampledAt)
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离后应自动重测") { recorder.probeRequests.count == 3 }
        await self.waitUntil("重测通过（新证据）应恢复 locked") {
            model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockState.drifts.count, 2)
    }

    func testDriftNotifyRecheckAndBlockRequiresManualConfirmation() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        _ = try await self.enablePolicyWithDriftAction(model, configID: configID, action: .notifyRecheckAndBlock)

        let sampledAt = recorder.currentNow()
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: sampledAt)
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离后应自动重测") { recorder.probeRequests.count == 3 }
        let submitCountAtBlocked = recorder.submittedLaunches.count

        // 重测通过（默认合格结果）：仍保持阻断至手工确认（不自动回 locked、不重建产物）。
        await self.waitUntil("重测完成后应标记待确认") {
            model.regionLockState.driftPendingConfirmation
        }
        XCTAssertEqual(model.regionLockState.phase, .blocked, "重测通过也须手工确认")
        XCTAssertEqual(recorder.submittedLaunches.count, submitCountAtBlocked, "确认前不得重建产物")

        await model.confirmRegionLockDriftRecovery()
        await self.waitUntil("确认后应恢复") { model.regionLockState.phase == .locked }
        XCTAssertFalse(model.regionLockState.driftPendingConfirmation)
    }

    // MARK: - 改锁（D16）

    func testChangeLockSucceedsToNewCountry() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        await model.changeRegionLock(option: "日本AI", country: "jp")
        await self.waitUntil("改锁后新路径核验应完成") {
            model.regionLockState.phase == .locked && model.regionLockState.expectedCountry == "JP"
        }
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.option, "日本AI")
        XCTAssertEqual(policy.country, "JP")
        // 新路径核验：日本AI 子树候选。
        let lastRequest = recorder.probeRequests.last
        XCTAssertEqual(lastRequest?.nodes.map(\.name), ["JP-C"])
        XCTAssertEqual(lastRequest?.expectedCountry, "JP")
        // 全程不对锁定组发任何改选请求：无代理选择调用（替身层面＝无 putConfigs 之外的
        // 选择请求路径；改选只经 performProxySelection，本编排不触及）。
        XCTAssertEqual(model.regionLockState.expectedCountry, "JP")
        XCTAssertEqual(model.regionLockState.lockedOption, "日本AI")
    }

    func testChangeLockTechnicalFailureRestoresOldLock() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let policyBefore = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        let submitCount = recorder.submittedLaunches.count
        let probeCount = recorder.probeRequests.count

        // 第一笔改锁提交失败，后续恢复提交成功。
        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        await model.changeRegionLock(option: "日本AI", country: "JP")
        await self.waitUntil("恢复旧锁的重载应完成") {
            recorder.submittedLaunches.count > submitCount + 1
        }
        await self.waitUntil("恢复后应回到 locked") {
            model.regionLockState.phase == .locked
        }
        let policyAfter = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policyAfter.option, policyBefore.option, "技术提交失败恢复旧策略")
        XCTAssertEqual(policyAfter.country, policyBefore.country)
        XCTAssertEqual(recorder.probeRequests.count, probeCount, "改锁失败不得进入新路径核验")
    }

    func testChangeLockRejectsUnknownOptionAndEmptyPool() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let policyBefore = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        let submitCount = recorder.submittedLaunches.count

        await model.changeRegionLock(option: "不在目录里的选项", country: "US")
        await model.changeRegionLock(option: "空池地区", country: "US")
        let policyAfter = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policyAfter.option, policyBefore.option, "取消／拒绝零写入")
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount)
    }

    // MARK: - 解除

    func testDisableWithCoreRunningRemovesLockImmediately() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitCount = recorder.submittedLaunches.count
        // 登记确认运行记录，解除读回才有「L 专属分支消失」的核对基准。
        let sourcePath = model.configService.selectedConfig?.path
        if let launch = recorder.submittedLaunches.last, let content = recorder.submittedContents.last {
            model.recordRunningLaunch(launch: launch, sourcePath: sourcePath, content: content)
        }

        await model.disableRegionLock()
        XCTAssertEqual(model.regionLockState.phase, .idle)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        // 按最新未受限输入重合成并立即重载（不等下一次偶然重载）。
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount + 1)
        XCTAssertFalse(recorder.submittedLaunches.last?.isRegionLocked ?? true)
        // 读回核对：锁定组恢复原始成员（L 专属分支消失）。
        let unlockReadback = recorder.readbackExpectations.last ?? []
        XCTAssertTrue(unlockReadback.contains {
            $0.group == "国外AI" && $0.expectedAll == ["美国AI", "日本AI", "空池地区"]
        })
        XCTAssertEqual(model.regionLockState.lockedGroup, "")
        XCTAssertNil(model.regionLockState.nextRecheckAt)
    }

    func testDisableWithCoreNotRunningPersistsIntentForNextStart() async throws {
        let (model, configID) = try self.preparedModel(coreRunning: false)
        let recorder = Recorder()
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        await model.disableRegionLock()
        XCTAssertEqual(model.regionLockState.phase, .idle)
        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "内核未运行不提交")
    }

    func testDisableFailureKeepsPreviousState() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        await model.disableRegionLock()
        XCTAssertEqual(model.regionLockState.phase, .locked, "失败保留原状态")
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertTrue(policy.enabled, "失败恢复策略意愿")
        XCTAssertEqual(policy.group, "国外AI")
    }

    // MARK: - 远程

    func testRemoteTargetCancelsProbeAndSkipsLocalTasks() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        recorder.probeHandler = { request in
            try? await Task.sleep(nanoseconds: 300_000_000)
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        let generation = try XCTUnwrap(model.regionLockControl.activeProbe?.generation)
        await self.waitUntil("在途探测应已启动") { recorder.probeRequests.count == 1 }

        // 预览远程：取消本机探测任务、不触发重载。
        let machine = RemoteMachine(name: "远端", host: "remote.example.com", port: 9090)
        model.remoteMachineStore.selectTarget(.remote(machine))
        await model.regionLockHandle(.remoteTargetChanged(isRemote: true))
        XCTAssertNil(model.regionLockControl.activeProbe, "远程切换作废在途探测")

        // 远程期间不启任务。
        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        XCTAssertEqual(recorder.probeRequests.count, 1)

        // 旧回包不得重锁：迟到结果按代次作废。
        await model.regionLockHandle(.probeSettled(
            generation: generation,
            result: Recorder.qualifiedResult(
                for: recorder.probeRequests[0], at: recorder.currentNow())))
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        XCTAssertTrue(records.isEmpty, "迟到探测结果必须作废")

        // 切回本地：先读实况再核对（读回，必要时重合成）——用替身效果，不触网。
        let submitCount = recorder.submittedLaunches.count
        model.remoteMachineStore.resetActiveTarget()
        await model.regionLockHandle(
            .remoteTargetChanged(isRemote: false),
            effects: recorder.effects(for: model))
        await self.waitUntil("切回应触发核对应用") {
            recorder.readbackExpectations.count > 1 || recorder.submittedLaunches.count > submitCount
        }
    }

    // MARK: - D35 零证据退避重试（端到端）

    /// 启用后首轮零证据→登记 30 秒档；到期 .periodicDue 以 zeroEvidenceRetry 发轮；
    /// 再零证据→第 2 档；后续任一轮取得实测证据→结束阶梯并撤提示。
    func testZeroEvidenceRetryLadderThroughOrchestration() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        recorder.probeHandler = { request in
            Recorder.zeroEvidenceResult(for: request, at: recorder.currentNow())
        }
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("首轮零证据应登记 30 秒档") {
            model.regionLockState.zeroEvidenceRetryCount == 1
        }
        let base = recorder.currentNow()
        XCTAssertEqual(
            (model.regionLockState.pendingZeroEvidenceRetryAt?.timeIntervalSince(base) ?? -1),
            30,
            accuracy: 1.5)
        XCTAssertEqual(model.regionLockState.nextRecheckAt, model.regionLockState.pendingZeroEvidenceRetryAt)
        // 提示行派生：已排程自动重试（第 1/5 次）。
        XCTAssertEqual(
            AppViewModel.regionLockZeroEvidencePrompt(state: model.regionLockState),
            try .retryScheduled(at: XCTUnwrap(model.regionLockState.pendingZeroEvidenceRetryAt), attempt: 1))

        // 推进时钟越过重试时刻：.periodicDue 以 zeroEvidenceRetry 发轮（不清计数）。
        recorder.clockAdvance = 31
        await model.regionLockHandle(.periodicDue, effects: recorder.effects(for: model))
        await self.waitUntil("重试轮应已发出") {
            model.regionLockControl.activeProbe?.reason == .zeroEvidenceRetry
        }
        await self.waitUntil("重试轮零证据应登记第 2 档") {
            model.regionLockState.zeroEvidenceRetryCount == 2
        }
        XCTAssertEqual(
            (model.regionLockState.pendingZeroEvidenceRetryAt?.timeIntervalSince(recorder.currentNow()) ?? -1),
            120,
            accuracy: 1.5)

        // 后续任一轮取得实测证据：结束阶梯、撤提示。
        recorder.probeHandler = { request in
            Recorder.qualifiedResult(for: request, at: Date())
        }
        recorder.clockAdvance += 130
        await model.regionLockHandle(.periodicDue, effects: recorder.effects(for: model))
        await self.waitUntil("证据轮收尾应结束阶梯") {
            model.regionLockState.zeroEvidenceRetryCount == 0
        }
        XCTAssertNil(model.regionLockState.pendingZeroEvidenceRetryAt)
        XCTAssertNil(AppViewModel.regionLockZeroEvidencePrompt(state: model.regionLockState))
        XCTAssertEqual(model.regionLockState.phase, .locked)
    }

    /// 仅手动模式零证据：不排程、提示「可手动重新核验」。
    func testZeroEvidenceManualOnlyModePromptsWithoutScheduling() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        policy.probeIntervalHours = 0
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        recorder.probeHandler = { request in
            Recorder.zeroEvidenceResult(for: request, at: recorder.currentNow())
        }
        // 仅手动模式：周期为 0 不自动发轮；用户手动轮零证据→提示可手动重验。
        await model.regionLockRequestManualProbe()
        await self.waitUntil("仅手动零证据轮应完成") {
            model.regionLockState.zeroEvidenceManualOnly
        }
        XCTAssertEqual(model.regionLockState.zeroEvidenceRetryCount, 0, "不自动重试")
        XCTAssertNil(model.regionLockState.pendingZeroEvidenceRetryAt)
        XCTAssertNil(model.regionLockState.nextRecheckAt)
        XCTAssertEqual(
            AppViewModel.regionLockZeroEvidencePrompt(state: model.regionLockState),
            .manualOnly)
    }

    /// D36③ 夹具：带 proxy-server 通道「#直接连接」片段的配置＋选中 DIRECT 的轮首
    /// 快照（dnsFragments 参数控制是否带出口片段——false 时 DNS 段只有普通
    /// nameserver，用于「无受监片段」对照）。
    @discardableResult
    private func preparedDNSFragmentedModel(dnsFragments: Bool = true) throws
    -> (model: AppViewModel, configID: String, recorder: Recorder) {
        try self.makeEnvironment()
        let model = self.makeModel()
        // 配置原文带出口片段的 DNS 段（BOSS 形态）；运行产物内容回退选中配置原文。
        let fragmentChannel = dnsFragments
            ? """
              proxy-server-nameserver:
                - 'udp://192.0.2.11:5300#直接连接&h3=true'
            """
            : ""
        let dnsYAML = self.configYAML + """

        dns:
          enable: true
          nameserver: [192.0.2.53]
        \(fragmentChannel)
        """
        let dnsURL = self.directories.configDirectoryURL.appendingPathComponent("wt-l4-dns.yaml")
        try dnsYAML.data(using: .utf8)?.write(to: dnsURL, options: .atomic)
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(dnsURL)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        // 轮首快照：「直接连接」＝多成员 selector、当前选中 DIRECT → 直连等价、轮可证。
        model.proxyGroups = [
            ProxyGroup(name: "直接连接", type: "select", now: "DIRECT", all: ["DIRECT", "REJECT", "美国AI"]),
        ]
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)
        return (model, configID, recorder)
    }

    /// D36③ 真机更正（轮收尾复采样收口接线）：运行产物带 proxy-server 通道
    /// 「#直接连接」片段、轮首快照判直连等价（now=DIRECT）→ 轮收尾经本机控制器
    /// 复采样 /proxies；复采样失败（测试控制器不可达）→ 本轮全部节点结果改
    /// unknown（environmentUnequivalent），不据此放行任何节点，warning 留痕。
    func testProbeRoundSealedWhenDNSResampleFails() async throws {
        let (model, configID, recorder) = try self.preparedDNSFragmentedModel()
        // 替身探测默认返回全员合格；封口后不得据此放行任何节点。
        await model.regionLockRequestManualProbe()
        await self.waitUntil("复采样失败的封口轮应登记零证据阶梯") {
            model.regionLockState.zeroEvidenceRetryCount == 1
        }
        XCTAssertEqual(recorder.probeRequests.count, 1)
        XCTAssertEqual(recorder.probeRequests[0].nodes.map(\.name), ["US-A", "US-B"])
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        XCTAssertEqual(records.count, 2)
        for record in records {
            XCTAssertEqual(record.status, .unknown, "封口轮不据此放行任何节点")
            XCTAssertEqual(record.unknownReason, RegionProbeUnknownReason.environmentUnequivalent.rawValue)
        }
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "warning" && $0.message.contains("log.region_lock.probe_dns_resample_failed")
            },
            "复采样失败应留痕 warning：\(model.errorLogs.map(\.message))")
    }

    /// D36③ 修正批（Important-1）：作废／取消轮收尾不得封口——不发起复采样、不写
    /// 「复采样失败／选中项变化」留痕（取消不是环境不可证），结果由 probeSettled 的
    /// 代次守卫按既有作废路径丢弃。
    func testCancelledProbeRoundSkipsSealWithoutResample() async throws {
        let (model, _, recorder) = try self.preparedDNSFragmentedModel()
        recorder.probeHandler = { request in
            // 真实取消路径（regionLockCancelForTermination 形态）：取消探测任务＋
            // 作废代次（activeProbe 清空、代次序列递增）。
            model.regionLockCancelForTermination()
            return Recorder.qualifiedResult(for: request, at: recorder.currentNow())
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("作废轮收尾应走结果作废分支") {
            model.errorLogs.contains { $0.message.contains("log.region_lock.probe_result_discarded") }
        }
        XCTAssertEqual(recorder.resampleCounts, 0, "作废／取消轮不得发起复采样")
        XCTAssertFalse(
            model.errorLogs.contains { $0.message.contains("log.region_lock.probe_dns_resample_failed") },
            "取消不是环境不可证，不得写复采样失败留痕：\(model.errorLogs.map(\.message))")
        XCTAssertFalse(
            model.errorLogs.contains { $0.message.contains("log.region_lock.probe_dns_selection_changed") },
            "作废轮不得写选中项变化留痕：\(model.errorLogs.map(\.message))")
    }

    /// D36③ 修正批（Minor-3）：无受监片段（proxy-server 通道无出口片段）的轮不发起
    /// 复采样，结论按原样保留（全员合格落账）。
    func testProbeRoundWithoutWatchedFragmentsDoesNotResample() async throws {
        let (model, configID, recorder) = try self.preparedDNSFragmentedModel(dnsFragments: false)
        await model.regionLockRequestManualProbe()
        await self.waitUntil("无受监片段的轮应正常完成并锁定") {
            model.regionLockControl.activeProbe == nil
        }
        XCTAssertEqual(recorder.resampleCounts, 0, "无受监片段＝无需收口，不发起复采样")
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        XCTAssertEqual(records.count, 2)
        for record in records {
            XCTAssertEqual(record.status, .qualified, "无受监片段的轮结论原样保留")
        }
    }

    // MARK: - 保护未确认

    func testAdmissionApplyReadbackInconsistentGivesProtectionUnconfirmed() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        // 启用读回一致；准入更新后的读回不一致。
        recorder.readbackOutcomes = [.consistent, .inconsistent(detail: "locked group members")]
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("准入应用读回不一致应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }
        XCTAssertEqual(model.regionLockState.phase, .protectionUnconfirmed)
    }

    // MARK: - 周期与唤醒

    func testWakeCatchesUpDueRecheck() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        XCTAssertEqual(recorder.probeRequests.count, 1)

        // 未到期：唤醒不触发。
        await model.regionLockHandle(.wake, effects: recorder.effects(for: model))
        XCTAssertEqual(recorder.probeRequests.count, 1)

        // 到期（时钟推进 7 小时）：唤醒补到期检查。
        recorder.clockAdvance = 7 * 3600
        await model.regionLockHandle(.wake, effects: recorder.effects(for: model))
        await self.waitUntil("到期唤醒应触发核验") { recorder.probeRequests.count == 2 }
    }

    // MARK: - 评审修复（C1／I1～I5／M2／M4）

    /// C1：产物变化但组选择仍是快照值（未被撤销）→ 件F 清连全部跳过。
    func testCleanupSkippedWhenSelectionStillRevokedSnapshot() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let scopeCount = recorder.cleanupScopeGroups.count

        // 模拟「重载提交成功但内核选择仍是快照旧值」（如提交实际未生效）。
        let performedCount = recorder.performedCleanups.count
        recorder.selectionsUnchanged = true
        recorder.probeHandlerQueue = [{ request in
            Recorder.mixedResult(
                for: request,
                deviatedNodeNames: ["US-B"],
                measured: "JP",
                at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离重载应发生") {
            recorder.cleanupScopeGroups.count > scopeCount
        }
        await self.waitUntil("偏离处置应完成") { model.regionLockState.phase == .locked }
        // 快照做了，但清连因「选择未被撤销」全部跳过（一次 perform 都不执行）。
        XCTAssertEqual(
            recorder.performedCleanups.count,
            performedCount,
            "选择未变时不得清连（宁可漏关不误关）")
    }

    /// I1-1：扩充方向（admissionUpdate 无撤销）提交失败 → 保持 locked＋告警。
    func testAdmissionExpandSubmitFailureKeepsLocked() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitCount = recorder.submittedLaunches.count

        // 强制扩充轮真实提交（运行产物内容与合成产物不同），提交失败。
        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("扩充轮提交失败应回填") {
            recorder.probeRequests.count == 2
        }
        await self.waitUntil("失败告警应记录") {
            model.errorLogs.contains { $0.message.contains("log.region_lock.expand_apply_failed") }
        }
        XCTAssertEqual(model.regionLockState.phase, .locked, "扩充方向旧产物仍安全，保持锁定")
        // 不触发拒绝产物兜底（无收窄）。
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount + 1, "只有扩充轮那一笔提交")
        XCTAssertTrue(model.regionAdmissionStore.records(configID: configID, group: "国外AI").count > 0)
    }

    /// I1-2：收窄方向（偏离撤销）提交失败 → 先提交「仅锁定组 REJECT」的最小拒绝产物。
    /// 钉在仅提示档（notifyOnly）以聚焦兜底本身；重测档位由次要2 专项用例覆盖。
    func testDriftRevocationSubmitFailureFallsBackToRejectProduct() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        var policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        policy.driftAction = .notifyOnly
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        // 第一笔（收窄轮）失败，第二笔（拒绝产物）成功；混合偏离（US-B 落别国、
        // US-A 仍合格）＝次要3 的「尚有合格成员但提交失败」场景。
        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        recorder.probeHandlerQueue = [{ request in
            Recorder.mixedResult(
                for: request,
                deviatedNodeNames: ["US-B"],
                measured: "JP",
                at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("拒绝产物兜底应完成") {
            recorder.readbackExpectations.count >= 3
        }
        // 第二笔提交的产物＝最小拒绝产物：锁定组 REJECT 读回期望。
        let rejectReadback = recorder.readbackExpectations.last ?? []
        XCTAssertTrue(rejectReadback.contains {
            $0.group == "国外AI" && $0.expectedAll == ["REJECT"] && $0.expectedNow == "REJECT"
        }, "兜底产物应为仅锁定组 REJECT 的最小拒绝产物")
        XCTAssertEqual(model.regionLockState.phase, .blocked)
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.reject_product_applied") })
        // 次要3：偏离撤销轮「尚有合格成员但提交失败」走兜底后按偏离显示，非选项失效。
        XCTAssertEqual(model.regionLockState.blockedReason, .deviated)
    }

    /// I1-3：拒绝产物也提交失败 → 保护未确认。
    func testRejectProductFailureGivesProtectionUnconfirmed() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 强制两轮都真实提交（运行产物内容与合成产物不同）。
        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.failed(reason: "kernel rejected"), .failed(reason: "kernel rejected")]
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("拒绝产物失败应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }
        XCTAssertEqual(model.regionLockState.phase, .protectionUnconfirmed)
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.protection_unconfirmed") })
    }

    /// I2：v4 同国、v6 异国 → 实测国家取异国证据。
    func testMeasuredCountryPrefersDeviatedFamily() {
        let outcome = RegionNodeProbeOutcome(
            nodeName: "US-A",
            identity: "id",
            status: .unqualified,
            ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .differentCountry(country: "JP")),
            sampledAt: Date(),
            port: nil)
        XCTAssertEqual(RegionLockCoordinator.measuredCountry(of: outcome), "JP")
    }

    /// I3：首启全员异国（此前无合格）→ blocked(.unavailable)，不是偏离。
    func testFirstEnableAllDeviatedCountsAsUnavailable() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: recorder.currentNow())
        }]
        await model.enableRegionLock(group: "国外AI", option: "美国AI", country: "US")
        await self.waitUntil("首启全员异国应完成") {
            model.regionLockState.phase == .blocked
        }
        XCTAssertEqual(model.regionLockState.blockedReason, .unavailable, "首启即异国＝不可用，非偏离")
        XCTAssertTrue(model.regionLockState.drifts.isEmpty, "此前无合格身份，不记偏离")
    }

    /// I5：停核时改锁只写新意愿，不提交；下次启动生效。
    func testChangeLockWithCoreNotRunningPersistsIntentOnly() async throws {
        let (model, configID) = try self.preparedModel(coreRunning: false)
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        await model.changeRegionLock(option: "日本AI", country: "jp")
        let updated = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(updated.option, "日本AI")
        XCTAssertEqual(updated.country, "JP")
        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "内核未运行不提交")
        XCTAssertEqual(recorder.probeRequests.count, 0, "内核未运行不探测")
        XCTAssertEqual(model.regionLockState.phase, .pendingVerification)
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.change_deferred_to_core_start") })
    }

    /// M2：探测进度节流——中间值不逐节点发布，终值与新轮发布。
    /// B41 守卫后进度只在有在途探测时受理：先登记一轮探测再投递。
    func testProbeProgressPublishesThrottled() throws {
        let (model, configID) = try self.preparedModel()
        model.regionLockControl.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1,
            reason: .manual,
            configID: configID,
            policyFingerprint: "",
            submitBaseline: 0,
            identities: nil)
        model.regionLockNoteProbeProgress(generation: 1, completed: 1, total: 100)
        XCTAssertEqual(model.regionLockState.progress?.completed, 1, "首个进度发布")
        model.regionLockNoteProbeProgress(generation: 1, completed: 5, total: 100)
        XCTAssertEqual(model.regionLockState.progress?.completed, 1, "中间进度节流不发布")
        model.regionLockNoteProbeProgress(generation: 1, completed: 26, total: 100)
        XCTAssertEqual(model.regionLockState.progress?.completed, 26, "跨步长发布")
        model.regionLockNoteProbeProgress(generation: 1, completed: 100, total: 100)
        XCTAssertEqual(model.regionLockState.progress?.completed, 100, "终值发布")
        model.regionLockNoteProbeProgress(generation: 1, completed: 2, total: 50)
        XCTAssertEqual(model.regionLockState.progress?.completed, 2, "新轮（total 变化）发布")
    }

    /// B41：收尾后到达的终值进度必须丢弃——AsyncStream 回投是独立任务，终值 (6,6)
    /// 可能晚于 probeSettled 收尾；无在途探测时不得写回「核验中 6/6」残留。
    func testLateTerminalProgressAfterSettleIsDiscarded() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        XCTAssertNil(model.regionLockState.progress)
        model.regionLockNoteProbeProgress(generation: 1, completed: 6, total: 6)
        XCTAssertNil(model.regionLockState.progress, "无在途探测时终值进度必须丢弃")
    }

    /// B41：过期收尾（提交代次插队）走 reducer 作废分支，不清 progress——
    /// 任务体收尾后仍无在途探测时须显式清空，残留不得永久显示。
    func testStaleProbeSettleClearsResidualProgress() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        recorder.probeHandler = { request in
            try? await Task.sleep(nanoseconds: 150_000_000)
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockHandle(
            .manualProbeRequested(identities: nil), effects: recorder.effects(for: model))
        XCTAssertNotNil(model.regionLockControl.activeProbe, "手动重测应登记在途探测")
        let generation = try XCTUnwrap(model.regionLockControl.activeProbe?.generation)
        model.regionLockNoteProbeProgress(generation: generation, completed: 6, total: 6)
        XCTAssertEqual(model.regionLockState.progress?.completed, 6, "在途进度正常发布")
        model.configSubmitSequence += 1
        await self.waitUntil("在途探测应完成") { model.regionLockControl.activeProbe == nil }
        XCTAssertNil(model.regionLockState.progress, "过期收尾后进度必须显式清空")
    }

    /// B41 窄窗口：收尾→新一轮已开始（activeProbe 重新非 nil）→上一轮终值才投递。
    /// 仅「无在途即丢弃」守卫挡不住此窗口——进度事件须与探测代次绑定，旧代次终值
    /// 不得污染新轮进度。
    func testOldGenerationTerminalProgressDoesNotPolluteNewRound() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        recorder.probeHandler = { request in
            try? await Task.sleep(nanoseconds: 150_000_000)
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        // 第一轮（旧代次）在途并发布进度。
        await model.regionLockHandle(
            .manualProbeRequested(identities: nil), effects: recorder.effects(for: model))
        let oldGeneration = try XCTUnwrap(model.regionLockControl.activeProbe?.generation)
        model.regionLockNoteProbeProgress(generation: oldGeneration, completed: 3, total: 6)
        XCTAssertEqual(model.regionLockState.progress?.completed, 3)
        // 旧轮收尾（进度清空）后立刻开新轮。
        await self.waitUntil("旧轮探测应完成") { model.regionLockControl.activeProbe == nil }
        await model.regionLockHandle(
            .manualProbeRequested(identities: nil), effects: recorder.effects(for: model))
        let newGeneration = try XCTUnwrap(model.regionLockControl.activeProbe?.generation)
        XCTAssertNotEqual(newGeneration, oldGeneration)
        // 旧代次终值此刻才投递：必须丢弃，新轮进度保持为空。
        model.regionLockNoteProbeProgress(generation: oldGeneration, completed: 6, total: 6)
        XCTAssertNil(model.regionLockState.progress, "旧代次终值不得污染新轮进度")
        // 新代次进度正常受理。
        model.regionLockNoteProbeProgress(generation: newGeneration, completed: 1, total: 6)
        XCTAssertEqual(model.regionLockState.progress?.completed, 1, "新代次进度正常发布")
        await self.waitUntil("新轮探测应完成") { model.regionLockControl.activeProbe == nil }
    }

    /// B41 忙循环交错：主循环忙→「切远程预览」先入队→probeSettled 后入队；任务体
    /// 此刻检查 activeProbe 仍非 nil（切换尚未消化）跳过清空，循环随后先消化切换
    /// （远程预览只清 activeProbe、保留受限产物与相位，无下游 idle 复位）再消化 settle
    /// 走作废分支——作废路径若不连带清进度，「核验中 6/6」永久残留。覆盖 :640 切远程
    /// 作废点（共用函数同时收口解除／settle 作废／设置指纹变更三处）。白盒置
    /// regionLockProcessing 模拟忙碌，隔离 reducer 路径（不启真实探测任务）。
    func testBusyLoopRemoteSwitchBeforeSettleClearsProgress() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        // 登记一轮在途探测并发布终值进度。
        let generation = model.regionLockControl.probeGenerationSequence + 1
        model.regionLockControl.probeGenerationSequence = generation
        model.regionLockControl.activeProbe = RegionLockControlState.ActiveProbe(
            generation: generation,
            reason: .manual,
            configID: configID,
            policyFingerprint: "",
            submitBaseline: model.configSubmitSequence,
            identities: nil)
        model.regionLockNoteProbeProgress(generation: generation, completed: 6, total: 6)
        XCTAssertEqual(model.regionLockState.progress?.completed, 6)
        // 忙循环：切远程与 settle 依次入队（FIFO），任务体的收尾清空在此刻被跳过。
        model.regionLockProcessing = true
        await model.regionLockHandle(.remoteTargetChanged(isRemote: true))
        await model.regionLockHandle(
            .probeSettled(generation: generation, result: Recorder.qualifiedResult(
                for: recorder.probeRequests[0], at: recorder.currentNow())))
        XCTAssertEqual(model.regionLockPendingEvents.count, 2, "忙碌时两事件应入队待消化")
        model.regionLockProcessing = false
        // 以过期代次 settle 作驱动事件，FIFO 消化「切远程→settle 作废」。
        await model.regionLockHandle(
            .probeSettled(generation: 999, result: Recorder.qualifiedResult(
                for: recorder.probeRequests[0], at: recorder.currentNow())))
        XCTAssertNil(model.regionLockControl.activeProbe)
        XCTAssertNil(model.regionLockState.progress, "切远程先消化、settle 走作废分支后进度不得残留")
    }

    /// M4：意愿落盘失败（state 目录只读）→ 拒绝推进，运行态回到策略实际状态。
    func testPolicyWriteFailureRejectsProgress() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let submitCount = recorder.submittedLaunches.count
        let stateDirectory = self.directories.stateDirectoryURL
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o555], ofItemAtPath: stateDirectory.path)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: stateDirectory.path)
        }

        await model.changeRegionLock(option: "日本AI", country: "jp")
        XCTAssertEqual(recorder.submittedLaunches.count, submitCount, "写策略失败即拒绝推进后续意图")
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        XCTAssertEqual(policy.option, "美国AI", "策略保持实际状态（未写成新意愿）")
        XCTAssertEqual(model.regionLockState.lockedOption, "美国AI", "运行态回到策略实际状态")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.policy_write_failed") })
    }

    // MARK: - 复评修复（重要1／重要2／次要1～3）

    /// 重要1a：仅策略文件写盘失败（预置同名目录）而产物目录可写——writePolicy 失败后
    /// 本轮后续意图立即中止（不合成、不提交、不探测），已排队的用户事件不被丢弃。
    func testPolicyWriteFailureSkipsRemainingIntentsAndQueuesPendingEvent() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        // 策略文件路径预置为同名目录：只让策略写盘失败（启用路径不经 removePolicy）。
        let policyPath = self.directories.stateDirectoryURL
            .appendingPathComponent("region-lock-policy.json")
        try FileManager.default.createDirectory(at: policyPath, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: policyPath) }

        var effects = recorder.effects(for: model)
        let baseNow = effects.now
        var nowCalls = 0
        effects.now = {
            nowCalls += 1
            if nowCalls == 2 {
                // 写盘失败回填的世界快照时刻：模拟用户恰在此间提交新的启用意愿——
                // 应进待处理队列随后被消化，而不是随失败被静默丢弃。
                model.regionLockPendingEvents.append(.enable(group: "国外AI", option: "美国AI", country: "US"))
            }
            return baseNow()
        }
        await model.regionLockHandle(.enable(group: "国外AI", option: "美国AI", country: "US"), effects: effects)

        XCTAssertTrue(recorder.submittedLaunches.isEmpty, "写盘失败不提交")
        XCTAssertTrue(recorder.probeRequests.isEmpty, "写盘失败不探测")
        XCTAssertEqual(
            model.errorLogs.filter { $0.message.contains("log.region_lock.policy_write_failed") }.count,
            2, "排队的用户事件未被丢弃（第二次启用照常处理，再次写盘失败再告警）")
        XCTAssertEqual(model.regionLockState.phase, .idle)
    }

    /// 重要1b：解除失败的「恢复写盘」也失败——策略已删但运行产物仍是受限版
    /// （:331 失败保留原状态）：相位与作用域字段原样保留，不置 idle。
    func testUnlockRestoreWriteFailureKeepsPhase() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        // 登记「已确认运行产物」＝受限版：解除失败时它仍在运行（world.runningNote）。
        let confirmedLaunch = try XCTUnwrap(recorder.submittedLaunches.last)
        model.recordRunningLaunch(
            launch: confirmedLaunch,
            sourcePath: model.configService.selectedConfig?.path,
            content: nil)

        let stateDirectory = self.directories.stateDirectoryURL
        var effects = recorder.effects(for: model)
        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        let baseSubmit = effects.submit
        effects.submit = { launch in
            let outcome = await baseSubmit(launch)
            if case .failed = outcome {
                // 提交失败后置只读（产物本轮已写完）：只让「恢复写盘」失败。
                try? FileManager.default.setAttributes(
                    [.posixPermissions: 0o555], ofItemAtPath: stateDirectory.path)
            }
            return outcome
        }
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: stateDirectory.path)
        }
        await model.regionLockHandle(.disable, effects: effects)

        XCTAssertNil(model.regionLockPolicyStore.policy(configID: configID), "策略已删（removePolicy 先于失败）")
        XCTAssertEqual(model.regionLockState.phase, .locked, "运行产物仍受限，相位保留不置 idle")
        XCTAssertEqual(model.regionLockState.lockedOption, "美国AI", "作用域字段保留")
        XCTAssertTrue(model.errorLogs.contains { $0.message.contains("log.region_lock.policy_write_failed") })
    }

    /// 重要2：改锁恢复（离开保护未确认）→ 撤下持续告警通知。
    func testChangeLockRecoveryRetractsProtectionNotice() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        // 入「保护未确认」：扩充轮提交失联（admissionUpdate→controllerUnreachable）。
        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }
        XCTAssertEqual(recorder.noticeTrace.filter { $0.hasPrefix("post:") }.count, 1, "进入即发通知")

        // 改锁成功（提交恢复）→ 离开保护未确认 → 撤下通知。
        recorder.submitOutcomes = []
        await model.changeRegionLock(option: "日本AI", country: "jp")
        await self.waitUntil("改锁应完成") { model.regionLockState.phase != .protectionUnconfirmed }
        XCTAssertEqual(recorder.noticeTrace.last, "retract", "离开保护未确认应撤下告警通知")
        XCTAssertEqual(recorder.noticeTrace.filter { $0 == "retract" }.count, 1)
    }

    /// 重要2：手动重试（重发探测）离开保护未确认 → 撤下通知。
    func testManualRetryRetractsProtectionNotice() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }

        recorder.submitOutcomes = []
        await model.regionLockRequestManualProbe()
        await self.waitUntil("重试应恢复锁定") { model.regionLockState.phase == .locked }
        XCTAssertEqual(recorder.noticeTrace.last, "retract", "手动重试离开保护未确认应撤下通知")
    }

    /// 重要2：内核重启（coreReady 核对推导恢复锁定）离开保护未确认 → 撤下通知。
    func testCoreReadyRetractsProtectionNotice() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }

        recorder.submitOutcomes = []
        await model.regionLockHandle(.coreReady, effects: recorder.effects(for: model))
        await self.waitUntil("coreReady 应恢复锁定") { model.regionLockState.phase == .locked }
        XCTAssertEqual(recorder.noticeTrace.last, "retract", "内核重启核对恢复应撤下通知")
    }

    /// 重要2：解除（applyUnrestricted 成功回 idle）离开保护未确认 → 撤下通知。
    func testDisableRetractsProtectionNotice() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }

        recorder.submitOutcomes = []
        await model.disableRegionLock()
        await self.waitUntil("解除应完成") { model.regionLockState.phase == .idle }
        XCTAssertEqual(recorder.noticeTrace.last, "retract", "解除离开保护未确认应撤下通知")
    }

    /// 重要2：离开又进入——撤下先于新发（同队列串行），最终保留新通知。
    func testLeaveAndReenterProtectionKeepsNewNotice() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }

        recorder.submitOutcomes = []
        await model.regionLockRequestManualProbe()
        await self.waitUntil("重试应恢复锁定") { model.regionLockState.phase == .locked }

        recorder.submitOutcomes = [.unreachable(reason: "controller gone again")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应再次进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }

        let posts = recorder.noticeTrace.filter { $0.hasPrefix("post:") }
        XCTAssertEqual(posts.count, 2, "两次进入各发一次")
        XCTAssertEqual(recorder.noticeTrace.filter { $0 == "retract" }.count, 1, "一次离开撤下一次")
        XCTAssertEqual(recorder.noticeTrace.first, posts.first, "首次进入先发")
        XCTAssertEqual(recorder.noticeTrace[1], "retract", "恢复时撤下先于再次进入的新发")
        XCTAssertEqual(recorder.noticeTrace.last, posts.last, "最终保留新通知")
    }

    /// 次要1：组选择回查传输错误 → 跳过该 scope（宁可漏关不误关），不清连。
    func testGroupSelectionTransportErrorSkipsCleanup() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let performedCount = recorder.performedCleanups.count

        recorder.groupSelectionLookup = .unavailable
        recorder.probeHandlerQueue = [{ request in
            Recorder.mixedResult(
                for: request,
                deviatedNodeNames: ["US-B"],
                measured: "JP",
                at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离处置应完成") { model.regionLockState.phase == .locked }
        XCTAssertEqual(recorder.performedCleanups.count, performedCount, "传输错误跳过清理，不误关活连接")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.region_lock.group_lookup_unavailable") },
            "跳过应可观测（记日志）")
    }

    /// 次要1：组已不存在（明确 404）→ 按已撤销处理，照常清连。
    func testGroupSelectionMissingTreatedAsRevoked() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        let performedCount = recorder.performedCleanups.count

        recorder.groupSelectionLookup = .missing
        recorder.probeHandlerQueue = [{ request in
            Recorder.mixedResult(
                for: request,
                deviatedNodeNames: ["US-B"],
                measured: "JP",
                at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离处置应完成") { model.regionLockState.phase == .locked }
        XCTAssertGreaterThan(recorder.performedCleanups.count, performedCount, "组消失按已撤销执行清连")
    }

    /// 次要2：兜底成功不吞 D14 重测——偏离撤销轮提交失败走拒绝产物后仍排重测（默认档）。
    func testRejectProductStillSchedulesDriftRecheck() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)

        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("拒绝产物兜底应完成") {
            model.errorLogs.contains { $0.message.contains("log.region_lock.reject_product_applied") }
        }
        await self.waitUntil("兜底成功后排偏离重测") { recorder.probeRequests.count >= 3 }
        await self.waitUntil("重测合格应恢复锁定") { model.regionLockState.phase == .locked }
    }

    /// 次要2：仅提示档（notifyOnly）兜底成功后不排重测，保持阻断。
    func testRejectProductNotifyOnlySkipsDriftRecheck() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        var policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        policy.driftAction = .notifyOnly
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("拒绝产物兜底应完成") {
            model.errorLogs.contains { $0.message.contains("log.region_lock.reject_product_applied") }
        }
        XCTAssertEqual(recorder.probeRequests.count, 2, "仅提示档不排重测：只有启用与手动两轮")
        XCTAssertEqual(model.regionLockState.phase, .blocked)
    }

    /// 次要2：提示＋重测并保持阻断档——兜底后排重测，重测通过仍保持阻断待手工确认。
    func testRejectProductRecheckAndBlockStaysBlocked() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await self.enableUntilLocked(model, recorder: recorder)
        var policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        policy.driftAction = .notifyRecheckAndBlock
        model.regionLockPolicyStore.replacePolicy(configID: configID, policy)

        recorder.submitOutcomes = [.failed(reason: "kernel rejected")]
        recorder.probeHandlerQueue = [{ request in
            Recorder.deviatedResult(for: request, measured: "JP", at: recorder.currentNow())
        }]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("拒绝产物兜底应完成") {
            model.errorLogs.contains { $0.message.contains("log.region_lock.reject_product_applied") }
        }
        await self.waitUntil("兜底成功后排偏离重测") { recorder.probeRequests.count >= 3 }
        XCTAssertEqual(model.regionLockState.phase, .blocked, "保持阻断至手工确认")
        XCTAssertTrue(model.regionLockState.driftPendingConfirmation, "重测通过待手工确认")
    }

    // MARK: - 候选发现与数据表

    func testPatternTableMatchesAIGroupsOnly() throws {
        let table = try XCTUnwrap(AIExitGroupPatternTable.load())
        XCTAssertTrue(table.matches(name: "国外AI"))
        XCTAssertTrue(table.matches(name: "AI"))
        XCTAssertTrue(table.matches(name: "海外AI加速"))
        XCTAssertTrue(table.matches(name: "ChatGPT"))
        XCTAssertTrue(table.matches(name: "Claude"))
        XCTAssertTrue(table.matches(name: "Gemini"))
        XCTAssertTrue(table.matches(name: "🤖 AI"))
        XCTAssertFalse(table.matches(name: "美国AI"))
        XCTAssertFalse(table.matches(name: "美国"))
        XCTAssertFalse(table.matches(name: "代理连接"))
        XCTAssertFalse(table.matches(name: ""))
    }

    func testCountryTableSuggestsCommonRegions() throws {
        let table = try XCTUnwrap(RegionCountryTable.load())
        XCTAssertEqual(table.countryCode(for: "美国"), "US")
        XCTAssertEqual(table.countryCode(for: "美國"), "US")
        XCTAssertEqual(table.countryCode(for: "US"), "US")
        XCTAssertEqual(table.countryCode(for: " United States "), "US")
        XCTAssertEqual(table.countryCode(for: "日本"), "JP")
        XCTAssertEqual(table.countryCode(for: "新加坡"), "SG")
        XCTAssertEqual(table.countryCode(for: "韩国"), "KR")
        XCTAssertEqual(table.countryCode(for: "台湾"), "TW")
        XCTAssertEqual(table.countryCode(for: "德国"), "DE")
        XCTAssertEqual(table.countryCode(for: "英国"), "GB")
        XCTAssertEqual(table.countryCode(for: "香港"), "HK")
        XCTAssertNil(table.countryCode(for: "美国AI"), "名称变化不猜，须手选")
        XCTAssertNil(table.countryCode(for: "火星"))
    }

    func testDetectRegionLockCandidatesFindsFirstSelectGroup() throws {
        let (model, _) = try self.preparedModel()
        let suggestion = model.detectRegionLockCandidates()
        XCTAssertEqual(suggestion.group, "国外AI")
        XCTAssertEqual(suggestion.option, "美国AI")
        XCTAssertEqual(suggestion.suggestedCountry, "US", "「美国AI」经选项名推导建议 US")
    }

    func testDetectRegionLockCandidatesSuggestsCountryForRegionMember() throws {
        _ = try self.makeEnvironment()
        try self.suggestionYAML.data(using: .utf8)?
            .write(to: self.directories.configDirectoryURL.appendingPathComponent("suggest.yaml"), options: .atomic)
        let model = self.makeModel()
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(
            self.directories.configDirectoryURL.appendingPathComponent("suggest.yaml"))
        let suggestion = model.detectRegionLockCandidates()
        XCTAssertEqual(suggestion.group, "AI")
        XCTAssertEqual(suggestion.option, "美国")
        XCTAssertEqual(suggestion.suggestedCountry, "US")
    }

    /// 节点名兜底（设计稿 §3.5）：组名不命中或有歧义、组内节点名一致时，代理页
    /// 候选建议同样给出该国家（与弹层／链路图同口径）。
    func testDetectRegionLockCandidatesNodeNameFallback() throws {
        _ = try self.makeEnvironment()
        let unresolvedYAML = """
        proxies:
          - {name: 🇯🇵 东京A, type: socks5, server: 10.0.0.1, port: 1080}
          - {name: 🇯🇵 东京B, type: socks5, server: 10.0.0.2, port: 1080}
        proxy-groups:
          - name: AI
            type: select
            proxies: [专线, 代理连接]
          - name: 专线
            type: select
            proxies: [🇯🇵 东京A, 🇯🇵 东京B]
          - name: 代理连接
            type: select
            proxies: [专线, DIRECT]
        rules:
          - MATCH,AI
        """
        try unresolvedYAML.data(using: .utf8)?
            .write(
                to: self.directories.configDirectoryURL.appendingPathComponent("nodefallback.yaml"),
                options: .atomic)
        let model = self.makeModel()
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(
            self.directories.configDirectoryURL.appendingPathComponent("nodefallback.yaml"))
        let suggestion = model.detectRegionLockCandidates()
        XCTAssertEqual(suggestion.group, "AI")
        XCTAssertEqual(suggestion.option, "专线")
        XCTAssertEqual(suggestion.suggestedCountry, "JP", "组名不中、节点名一致建议 JP")

        // 组名歧义、节点名一致：同样给出该值。
        let ambiguousYAML = """
        proxies:
          - {name: 🇯🇵 东京A, type: socks5, server: 10.0.0.1, port: 1080}
          - {name: 🇯🇵 东京B, type: socks5, server: 10.0.0.2, port: 1080}
        proxy-groups:
          - name: AI
            type: select
            proxies: [美国/日本, 代理连接]
          - name: 美国/日本
            type: select
            proxies: [🇯🇵 东京A, 🇯🇵 东京B]
          - name: 代理连接
            type: select
            proxies: [美国/日本, DIRECT]
        rules:
          - MATCH,AI
        """
        try ambiguousYAML.data(using: .utf8)?
            .write(
                to: self.directories.configDirectoryURL.appendingPathComponent("nodefallback2.yaml"),
                options: .atomic)
        let model2 = self.makeModel()
        model2.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model2.configService.reloadConfigs()
        model2.configService.selectConfig(
            self.directories.configDirectoryURL.appendingPathComponent("nodefallback2.yaml"))
        let suggestion2 = model2.detectRegionLockCandidates()
        XCTAssertEqual(suggestion2.option, "美国/日本")
        XCTAssertEqual(suggestion2.suggestedCountry, "JP", "组名歧义、节点名一致建议 JP")
    }

    /// 选项名推导（suggestedCountryCode）：代理组选项名带后缀／装饰的降级推导与
    /// 歧义口径——旗帜表情优先，其次精确，词边界与包含匹配合并判歧义。
    func testSuggestedCountryCodeDerivesFromDecoratedOptionNames() throws {
        let table = try XCTUnwrap(RegionCountryTable.load())
        let cases: [(option: String, expected: String?)] = [
            // 中文后缀与装饰（包含匹配层）
            ("美国AI", "US"),
            ("美国 01", "US"),
            ("新加坡 02", "SG"),
            ("日本|故障转移", "JP"),
            // 旗帜表情（最高优先级）
            ("🇺🇸 美国 01", "US"),
            ("🇯🇵 东京", "JP"),
            ("🇺🇸 US", "US"),
            ("🇺🇸 日本", "US"),
            ("🇪🇺 德国", "DE"),
            ("🇺🇳", nil),
            // 英文与代码类词边界
            ("US-ChatGPT", "US"),
            ("US01", "US"),
            ("united states", "US"),
            ("United States 2", "US"),
            ("United Kingdom 3", "GB"),
            // 两位码形态约束（宁漏勿错）：全大写或与数字原文连写才采信，
            // 与普通英文单词同形的首字母大写（In/It/My）与全小写（in）一律拒绝。
            ("US 01", "US"),
            ("IN 01", "IN"),
            ("us01", "US"),
            ("U.S. 01", "US"),
            ("Do It", nil),
            ("Check In", nil),
            ("Node In", nil),
            ("Media In 01", nil),
            ("In 01", nil),
            ("My AI", nil),
            ("My 02", nil),
            // 最长匹配吸收（印度 ⊂ 印度尼西亚）
            ("印度", "IN"),
            ("印度尼西亚", "ID"),
            // 精确名仍命中
            ("俄罗斯", "RU"),
            // 歧义与不命中
            ("香港/日本", nil),
            ("美国/日本", nil),
            ("美国AI 日本", nil),
            ("美国AI|日本", nil),
            ("香港HK 新加坡", nil),
            ("AI-Pool", nil),
            ("RUS", nil),
            ("rus", nil),
            ("Plus", nil),
            ("🇺🇸🇯🇵", nil),
            // 随包表补入阿联酋键后整名精确命中 AE（原 nil 期望绑定补键前的数据缺口）。
            ("阿拉伯联合酋长国", "AE"),
            ("火星", nil),
        ]
        for testCase in cases {
            XCTAssertEqual(
                table.suggestedCountryCode(forOption: testCase.option), testCase.expected,
                "选项「\(testCase.option)」推导期望 \(testCase.expected ?? "nil")")
        }
    }

    /// 包含匹配层的最长匹配吸收：短键命中区间被长键覆盖时不再独立计歧义
    /// （「中国」⊂「中国台湾」不误报）；吸收后多国仍歧义。
    func testSuggestedCountryCodeAbsorbsOverlappingContainedKeys() {
        let table = RegionCountryTable(
            regions: ["中国": "CN", "台湾": "TW", "中国台湾": "TW", "美国": "US"])
        XCTAssertEqual(table.suggestedCountryCode(forOption: "中国台湾延迟"), "TW")
        XCTAssertEqual(table.suggestedCountryCode(forOption: "中国 02"), "CN")
        XCTAssertNil(table.suggestedCountryCode(forOption: "中国/台湾"), "两地区并列歧义")
        XCTAssertNil(table.suggestedCountryCode(forOption: "中国美国"), "互不覆盖的两命中歧义")
    }

    func testDetectRegionLockCandidatesEmptyWithoutMatch() throws {
        _ = try self.makeEnvironment()
        let yaml = """
        proxies:
          - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-groups:
          - name: 代理连接
            type: select
            proxies: [直连静态]
        rules:
          - MATCH,代理连接
        """
        try yaml.data(using: .utf8)?
            .write(to: self.directories.configDirectoryURL.appendingPathComponent("plain.yaml"), options: .atomic)
        let model = self.makeModel()
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(
            self.directories.configDirectoryURL.appendingPathComponent("plain.yaml"))
        XCTAssertEqual(model.detectRegionLockCandidates(), .empty)
    }

    // MARK: - 探测目标装配与环境摘要

    func testProbeTargetCollectorGathersOptionSubtree() throws {
        let (model, _) = try self.preparedModel()
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let targets = RegionLockProbeTargetCollector.collect(
            option: "美国AI", catalog: catalog, portHints: ["hint": 1])
        XCTAssertEqual(targets.map(\.name), ["US-A", "US-B"])
        for target in targets {
            XCTAssertFalse(target.identity.isEmpty)
            XCTAssertNotNil(target.nodeJSON)
            XCTAssertTrue(target.nodeJSON.contains(target.name), "nodeJSON 应携带节点定义")
            XCTAssertNil(target.portHint, "无账本端口提示时不臆造")
        }
        XCTAssertEqual(RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog), 2)
        XCTAssertEqual(RegionLockProbeTargetCollector.candidateCount(option: "日本AI", catalog: catalog), 1)
        XCTAssertEqual(RegionLockProbeTargetCollector.candidateCount(option: "空池地区", catalog: catalog), 0)
    }

    func testEnvironmentSamplerProvabilityRules() {
        // 无 dns 段：系统解析，等价可证（isEnabled=false）。
        let plain = "proxies:\n  - {name: n, type: socks5, server: 127.0.0.1, port: 1080}\n"
        let plainSummary = RegionLockEnvironmentSampler.sample(
            yaml: plain, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertEqual(plainSummary.summary?.dns?.isEnabled, false)
        XCTAssertEqual(plainSummary.summary?.dns?.nameservers, [])
        XCTAssertEqual(plainSummary.summary?.corpProxy, .absent)
        XCTAssertNil(plainSummary.failure)

        // 字符串标量形态的 DNS：可证（单地址归一为单元素列表）。
        let scalarDNS = """
        dns:
          enable: true
          nameserver: [223.5.5.5, system]
          proxy-server-nameserver: [system]
          nameserver-policy:
            "geosite:cn": system
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let scalarSummary = RegionLockEnvironmentSampler.sample(
            yaml: scalarDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertEqual(scalarSummary.summary?.dns?.isEnabled, true)
        XCTAssertEqual(scalarSummary.summary?.dns?.nameservers, ["223.5.5.5", "system"])
        XCTAssertEqual(scalarSummary.summary?.dns?.proxyServerNameservers, ["system"])
        XCTAssertEqual(scalarSummary.summary?.dns?.nameserverPolicy, ["geosite:cn": ["system"]])
        XCTAssertNil(scalarSummary.failure)

        // 标量与列表混用的按域策略（BOSS 形态的近邻）：逐键按各自形态归一。
        let mixedPolicyDNS = """
        dns:
          enable: true
          nameserver: [223.5.5.5]
          nameserver-policy:
            "geosite:cn": system
            "rule-set:private": [rcode://success]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let mixedSummary = RegionLockEnvironmentSampler.sample(
            yaml: mixedPolicyDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertEqual(mixedSummary.summary?.dns?.nameserverPolicy, [
            "geosite:cn": ["system"],
            "rule-set:private": ["rcode://success"],
        ])

        // 列表值含非字符串元素：不可证并携带字段级原因（不含地址值）。
        let nonStringPolicyDNS = """
        dns:
          enable: true
          nameserver: [223.5.5.5]
          nameserver-policy:
            "geosite:cn": [system, 223.5.5.5, 53]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let nonStringPolicy = RegionLockEnvironmentSampler.sample(
            yaml: nonStringPolicyDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertNil(nonStringPolicy.summary)
        XCTAssertEqual(
            nonStringPolicy.failure,
            .dnsField(field: "dns.nameserver-policy", shape: .notAddressOrAddressList))

        // 非字符串 nameserver 条目：不可证并携带字段级原因。
        let oddDNS = "dns:\n  enable: true\n  nameserver:\n    - {server: 1.1.1.1}\n"
        let odd = RegionLockEnvironmentSampler.sample(
            yaml: oddDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertNil(odd.summary)
        XCTAssertEqual(odd.failure, .dnsField(field: "dns.nameserver", shape: .notAddressList))

        // 非字符串 proxy-server-nameserver 条目：不可证并携带字段级原因。
        let oddChannelDNS = "dns:\n  enable: true\n  nameserver: [223.5.5.5]\n  proxy-server-nameserver: [53]\n"
        let oddChannel = RegionLockEnvironmentSampler.sample(
            yaml: oddChannelDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertNil(oddChannel.summary)
        XCTAssertEqual(
            oddChannel.failure,
            .dnsField(field: "dns.proxy-server-nameserver", shape: .notAddressList))

        // 企业代理节点在场：active 摘要。
        let corpYAML = """
        proxies:
          - {name: corp, type: http, server: proxy.example.com, port: 8080, username: u, password: p}
        dns:
          enable: false
        """
        let corpSummary = RegionLockEnvironmentSampler.sample(
            yaml: corpYAML, corpProxyNodeName: "corp", corpProxyExpected: true)
        guard case let .active(corp)? = corpSummary.summary?.corpProxy else {
            return XCTFail("应产出 active 企业代理摘要")
        }
        XCTAssertEqual(corp.host, "proxy.example.com")
        XCTAssertEqual(corp.port, 8080)
        XCTAssertEqual(corp.username, "u")

        // 预期注入却找不到节点：不可证并携带原因。
        let missingCorp = RegionLockEnvironmentSampler.sample(
            yaml: plain, corpProxyNodeName: "corp", corpProxyExpected: true)
        XCTAssertNil(missingCorp.summary)
        XCTAssertEqual(missingCorp.failure, .corpProxyNodeMissing)

        // 企业代理节点定义缺 server/port：不可证并携带原因。
        let incompleteCorpYAML = """
        proxies:
          - {name: corp, type: http, port: 8080}
        dns:
          enable: false
        """
        let incompleteCorp = RegionLockEnvironmentSampler.sample(
            yaml: incompleteCorpYAML, corpProxyNodeName: "corp", corpProxyExpected: true)
        XCTAssertNil(incompleteCorp.summary)
        XCTAssertEqual(incompleteCorp.failure, .corpProxyNodeIncomplete)

        // YAML 无法解析为映射：不可证并携带原因。
        let unparsable = RegionLockEnvironmentSampler.sample(
            yaml: "[not, a, mapping]", corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertNil(unparsable.summary)
        XCTAssertEqual(unparsable.failure, .yamlUnparsable)
    }

    /// 按域策略值为地址列表（单元素列表、多元素列表、YAML 锚点别名解析出的列表）
    /// 时应产出摘要且等价性可证（l4-envsummary：列表值不再误判不可证）。
    func testEnvironmentSamplerListPolicyValuesProvability() {
        // 单元素列表值（如 rcode 形态）。
        let singleElementDNS = """
        dns:
          enable: true
          nameserver: [192.0.2.53]
          nameserver-policy:
            "geosite:cn": [system]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let singleSummary = RegionLockEnvironmentSampler.sample(
            yaml: singleElementDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertEqual(
            singleSummary.summary?.dns?.nameserverPolicy, ["geosite:cn": ["system"]])
        XCTAssertTrue(RegionProbeEquivalence.assess(main: singleSummary.summary).isProven)

        // 多元素列表值与锚点别名解析出的列表（nameserver／通道／策略共用同一锚点）。
        let anchoredDNS = """
        dns:
          enable: true
          nameserver: &dns-pool
            - 192.0.2.53
            - 198.51.100.53
          proxy-server-nameserver: *dns-pool
          nameserver-policy:
            "geosite:cn": *dns-pool
            "rule-set:private": [rcode://success]
          proxy-server-nameserver-policy:
            "geosite:cn": *dns-pool
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let anchoredSummary = RegionLockEnvironmentSampler.sample(
            yaml: anchoredDNS, corpProxyNodeName: "corp", corpProxyExpected: false)
        XCTAssertEqual(anchoredSummary.summary?.dns?.nameserverPolicy, [
            "geosite:cn": ["192.0.2.53", "198.51.100.53"],
            "rule-set:private": ["rcode://success"],
        ])
        XCTAssertEqual(
            anchoredSummary.summary?.dns?.proxyServerNameserverPolicy, ["geosite:cn": ["192.0.2.53", "198.51.100.53"]])
        XCTAssertTrue(RegionProbeEquivalence.assess(main: anchoredSummary.summary).isProven)
    }

    /// 环境采样不可证时：WARNING 日志如实记录字段名与形态（不含地址值）、运行态留因
    /// 供状态区提示、同一原因不重复刷屏、采样恢复可证后原因复位。
    func testEnvironmentSampleFailureLogsWarningAndRecordsReason() throws {
        let (model, _) = try self.preparedModel()
        let badPolicyYAML = """
        dns:
          enable: true
          nameserver: [192.0.2.53]
          nameserver-policy:
            "geosite:cn": [system, 53]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let badURL = self.directories.configDirectoryURL.appendingPathComponent("bad-policy.yaml")
        try badPolicyYAML.data(using: .utf8)?.write(to: badURL, options: .atomic)
        model.configService.reloadConfigs()
        model.configService.selectConfig(badURL)

        let sample = model.regionLockProbeEnvironmentSample()
        XCTAssertNil(sample.summary)
        XCTAssertEqual(
            model.regionLockState.environmentUnequivalenceReason,
            .dnsField(field: "dns.nameserver-policy", shape: .notAddressOrAddressList))
        let warnings = model.errorLogs.filter { $0.level == "warning" }
        XCTAssertEqual(warnings.count, 1, "不可证应记一条 WARNING")
        // 测试进程语言包不可得（文案 key 直通），断言记入的 key 正确；字段名渲染另行单测。
        XCTAssertTrue(
            warnings.first?.message.contains("log.region_lock.environment_unprovable") == true,
            "WARNING 应走 environment_unprovable key：\(warnings.first?.message ?? "")")

        // 同一原因再次采样不重复刷屏。
        _ = model.regionLockProbeEnvironmentSample()
        XCTAssertEqual(model.errorLogs.filter { $0.level == "warning" }.count, 1)

        // 恢复为可摘要形态（列表值）：原因复位、不再新增日志。
        let goodPolicyYAML = """
        dns:
          enable: true
          nameserver: [192.0.2.53]
          nameserver-policy:
            "geosite:cn": [system, 192.0.2.53]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let goodURL = self.directories.configDirectoryURL.appendingPathComponent("good-policy.yaml")
        try goodPolicyYAML.data(using: .utf8)?.write(to: goodURL, options: .atomic)
        model.configService.reloadConfigs()
        model.configService.selectConfig(goodURL)

        let recovered = model.regionLockProbeEnvironmentSample()
        XCTAssertNotNil(recovered.summary)
        XCTAssertNil(model.regionLockState.environmentUnequivalenceReason)
        XCTAssertEqual(model.errorLogs.filter { $0.level == "warning" }.count, 1)
    }

    /// 回 idle 清「同一原因只记一次」的去重记忆（VM 本体的两个去重字段）：
    /// 解除锁定后重新激活，同一失败原因应能再次留痕，不被上一锁定期的去重吞掉。
    func testDisableResetsEnvironmentFailureLogDedup() async throws {
        let (model, _) = try self.preparedModel(coreRunning: false)
        let badPolicyYAML = """
        dns:
          enable: true
          nameserver: [192.0.2.53]
          nameserver-policy:
            "geosite:cn": [system, 53]
        proxies:
          - {name: n, type: socks5, server: 127.0.0.1, port: 1080}
        """
        let badURL = self.directories.configDirectoryURL.appendingPathComponent("bad-policy-dedup.yaml")
        try badPolicyYAML.data(using: .utf8)?.write(to: badURL, options: .atomic)
        model.configService.reloadConfigs()
        model.configService.selectConfig(badURL)
        let activeConfigID = try XCTUnwrap(model.manualSelectionConfigID)

        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: activeConfigID, policy)
        // 模拟已启用的运行态（直接写策略不经 enable，须手动置相位）。
        model.regionLockState.phase = .blocked

        _ = model.regionLockProbeEnvironmentSample()
        XCTAssertEqual(model.errorLogs.filter { $0.level == "warning" }.count, 1)
        XCTAssertNotNil(model.regionLockLastLoggedEnvironmentFailure)
        model.regionLockLastLoggedCatalogIssues = "signature-for-reset"

        await model.disableRegionLock()
        XCTAssertEqual(model.regionLockState.phase, .idle)
        XCTAssertNil(model.regionLockLastLoggedEnvironmentFailure, "回 idle 应清环境失败去重记忆")
        XCTAssertNil(model.regionLockLastLoggedCatalogIssues, "回 idle 应清目录 issues 去重记忆")

        // 重新激活后同一原因能再次留痕。
        model.regionLockState.phase = .blocked
        model.regionLockPolicyStore.replacePolicy(configID: activeConfigID, policy)
        _ = model.regionLockProbeEnvironmentSample()
        XCTAssertEqual(
            model.errorLogs.filter { $0.level == "warning" }.count, 2,
            "重新激活后同一原因应再记一条 WARNING")
    }

    /// 不可证原因的字段级文案渲染：字段名作为参数进入文案（不含地址值），
    /// 形态各自走独立 key。
    func testEnvironmentFailureReasonTextCarriesFieldName() {
        let cases: [(RegionLockEnvironmentSampleFailure, String, [String])] = [
            (
                .dnsField(field: "dns.nameserver-policy", shape: .notAddressOrAddressList),
                "app.regionlock.environment_field_not_address_or_list",
                ["dns.nameserver-policy"]),
            (
                .dnsField(field: "dns.nameserver", shape: .notAddressList),
                "app.regionlock.environment_field_not_address_list",
                ["dns.nameserver"]),
            (.productUnreadable, "app.regionlock.environment_product_unreadable", []),
            (.yamlUnparsable, "app.regionlock.environment_yaml_unparsable", []),
            (
                .dnsRoutingViaNonDirectGroup(group: "代理DNS"),
                "app.regionlock.environment_dns_via_non_direct_group",
                ["代理DNS"]),
            (.corpProxyNodeMissing, "app.regionlock.environment_corp_node_missing", []),
            (.corpProxyNodeIncomplete, "app.regionlock.environment_corp_node_incomplete", []),
        ]
        for (failure, expectedKey, expectedArgs) in cases {
            var capturedKeys: [String] = []
            var capturedArgs: [[CVarArg]] = []
            let text = failure.reasonText(t: { key, args in
                capturedKeys.append(key)
                capturedArgs.append(args)
                return key
            })
            XCTAssertEqual(text, expectedKey)
            XCTAssertEqual(capturedKeys, [expectedKey])
            XCTAssertEqual(capturedArgs.count, 1)
            XCTAssertEqual(capturedArgs.first?.count, expectedArgs.count)
            for (argument, expected) in zip(capturedArgs.first ?? [], expectedArgs) {
                XCTAssertEqual(argument as? String, expected, "字段名应作为文案参数")
            }
        }
    }

    func testProbeRunnerInjectedThroughDependencies() async throws {
        // 注入点冒烟：AppDependencies.regionExitProbing 落到 AppViewModel（生产效果闭包消费它）。
        _ = try self.makeEnvironment()
        let runner = RecordingProbeRunner()
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: StaticLifecycleTestCore(isRunning: false),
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
                .appendingPathComponent("core.log")),
            regionExitProbing: runner)
        let model = AppViewModel(dependencies: dependencies)
        let request = RegionLockProbeRequest(
            nodes: [],
            expectedCountry: "US",
            environment: nil,
            binary: self.directories.managedMihomoBinaryURL,
            ipv6Enabled: true)
        _ = await model.regionExitProbing.run(request) { _, _ in }
        XCTAssertEqual(runner.requestCount, 1)
    }

    // MARK: - 替身

    /// 探测运行器协议替身（AppDependencies 注入点冒烟用；NSLock 保护请求计数——
    /// 硬约束允许的带锁测试替身形态）。
    private final class RecordingProbeRunner: RegionExitProbeRunning, @unchecked Sendable {
        private let lock = NSLock()
        private var requests = 0

        var requestCount: Int {
            self.lock.withLock { self.requests }
        }

        func run(
            _ request: RegionLockProbeRequest,
            onProgress: @escaping @Sendable (_ completed: Int, _ total: Int) -> Void) async -> RegionExitProbeRunResult
        {
            self.lock.withLock { self.requests += 1 }
            return RegionExitProbeRunResult(outcomes: [], didComplete: true, interruption: nil)
        }
    }
}

/// 固定生命周期的测试核（isRunning 常量；无锁，纯不可变替身）。
private final class StaticLifecycleTestCore: MihomoControlling, @unchecked Sendable {
    /// @unchecked Sendable 说明：测试替身类，全部成员为不可变常量与无副作用方法，
    /// 与 RegionLockChainTests 的 IdleRegionLockTestCore 同款形态。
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

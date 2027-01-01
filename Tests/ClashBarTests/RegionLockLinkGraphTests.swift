import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L2.3c2（CORE_UPGRADE_SPEC 件L L2.3）：链路图视图的数据装配、单节点重测、
/// 账本未知原因与复制报告脱敏——纯逻辑测试（不启动内核、不联网）：提交／读回／时钟
/// 经 RegionLockEffects 闭包替身注入，探测结果由替身控制；夹具全合成（节点甲／乙／丙）。
/// 覆盖：行模型目录顺序与账本拼接、未核验／过期不得显示已核验、地址族三态、通用组
/// 状态、改锁空池不可选与取消零写入、单节点重测过滤与落账、拒绝时过滤器不泄漏、
/// 未知原因落账与旧记录解码兼容、报告仅用户点击复制且不含 IP／凭据／订阅地址。
@MainActor
final class RegionLockLinkGraphTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    /// 合成夹具：锁定组「国外AI」，地区选项「美国」（节点甲／乙）、「日本」（提供者
    /// 节点丙）、「空池地区」（空池）；payload 携带合成服务器地址与凭据供脱敏断言。
    private let configYAML = """
    proxies:
      - {name: 节点甲, type: socks5, server: 10.9.0.1, port: 1080, username: secret-user, password: secret-pass}
      - {name: 节点乙, type: socks5, server: 10.9.0.2, port: 1080}
    proxy-providers:
      sub:
        type: inline
        payload:
          - {name: 节点丙, type: socks5, server: 10.9.0.3, port: 1080, password: secret-uuid}
      remote:
        type: http
        url: https://sub.example.com/secret-token
        path: remote.yaml
        interval: 3600
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国, 日本, 空池地区]
      - name: 美国
        type: select
        proxies: [节点甲, 节点乙]
      - name: 日本
        type: select
        use: [sub]
      - name: 空池地区
        type: select
        proxies: []
      - name: 代理连接
        type: select
        proxies: [美国, 日本, DIRECT]
    rules:
      - MATCH,代理连接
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
        return home
    }

    /// UserDefaults 隔离沿用 RegionLockOrchestrationTests 先例（argumentDomain 快照恢复式）。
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
            processManager: LinkGraphStaticCore(isRunning: coreRunning),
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
        return model
    }

    private var configURL: URL {
        self.directories.configDirectoryURL.appendingPathComponent("wt-l3c2.yaml")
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

    /// 合成目录（inline 提供者，无文件 IO）。
    private func makeCatalog() -> RegionCandidateCatalog {
        RegionCandidateResolver.resolve(
            configID: "cfg-linkgraph",
            yaml: self.configYAML,
            providers: RegionProviderContentLoader.load(yaml: self.configYAML, workingDirectory: nil))
    }

    /// 锁定选项子树目标（目录 nodes 按节点名索引；子树成员须按选项遍历取得）。
    private func subtreeTargets(
        _ catalog: RegionCandidateCatalog, option: String = "美国") -> [RegionProbeTargetNode]
    {
        RegionLockProbeTargetCollector.collect(option: option, catalog: catalog, portHints: [:])
    }

    /// 直接从源文件装载 zh-Hans 文案表（xctest 宿主不解析资源 bundle，L10n 查表
    /// 退化为键名——与 LocalizationFilesTests 同款口径；报告断言用确定性文案）。
    private func zhLocalizationTable() throws -> [String: String] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Resources/Localization/zh-Hans.lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }

    private func fileBackedT(_ table: [String: String]) -> (String, [CVarArg]) -> String {
        { key, args in
            let format = table[key] ?? key
            guard !args.isEmpty else { return format }
            return String(format: format, locale: Locale(identifier: "zh_Hans_CN"), arguments: args)
        }
    }

    private func makeRecord(
        identity: String,
        country: String? = "US",
        status: RegionAdmissionStatus = .qualified,
        ipv4Only: Bool = false,
        sampledAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
        validUntil: Date? = Date(timeIntervalSince1970: 1_800_021_600),
        unknownReason: String? = nil) -> RegionAdmissionRecord
    {
        RegionAdmissionRecord(
            schemaVersion: RegionAdmissionRecord.currentSchemaVersion,
            identity: identity,
            country: country,
            status: status,
            ipv4Only: ipv4Only,
            sampledAt: sampledAt,
            validUntil: validUntil,
            portHint: nil,
            policyFingerprint: "fp",
            unknownReason: unknownReason)
    }

    // MARK: - 效果替身

    @MainActor
    private final class Recorder {
        var probeHandler: (@MainActor (RegionLockProbeRequest) async -> RegionExitProbeRunResult)?
        /// 读回替身（缺省一致）；挂起读回可制造 applyRestricted 的 await 间隙（评审 I1 测试）。
        var readbackHandler: (@MainActor ([RegionRestrictionNote.ReadbackExpectation]) async
            -> RegionLockReadbackEffectOutcome)?
        var probeRequests: [RegionLockProbeRequest] = []
        var submittedLaunches: [CoreLaunchConfig] = []
        var submittedContents: [String] = []
        /// 与真实时钟同域（链尾 admissionView 用真实 Date() 判时钟倒退；
        /// 固定未来时间会被判「采样晚于当前」而作废——沿用编排测试口径）。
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
                submit: { [weak self, weak model] launch in
                    guard let self else { return .failed(reason: "recorder gone") }
                    self.submittedLaunches.append(launch)
                    let content = try? String(contentsOfFile: launch.path, encoding: .utf8)
                    if let content {
                        self.submittedContents.append(content)
                    }
                    // 与生产统一提交点同口径：提交成功即登记确认运行记录
                    // （链路图经 confirmedRunningLaunchForCurrentSource 消费映射说明）。
                    if let model {
                        model.recordRunningLaunch(
                            launch: launch,
                            sourcePath: model.configService.selectedConfig?.path,
                            content: content)
                    }
                    return .submitted
                },
                readback: { [weak self] expectations in
                    if let handler = self?.readbackHandler {
                        return await handler(expectations)
                    }
                    return .consistent
                },
                probe: { [weak self] request in
                    guard let self else {
                        return RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
                    }
                    self.probeRequests.append(request)
                    if let handler = self.probeHandler {
                        return await handler(request)
                    }
                    return Self.qualifiedResult(for: request, at: self.now)
                },
                prepareCleanupScopes: { groups in
                    groups.map { group in
                        FailoverForcedCleanupScope(
                            group: group, revokedSelection: "revoked-\(group)", savedConnectionIDs: [])
                    }
                },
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
                        family: .ipv4, state: .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 指定身份未知（携带未知原因），其余合格。
        nonisolated static func mixedResult(
            for request: RegionLockProbeRequest,
            unknownIdentities: Set<String>,
            reason: RegionProbeUnknownReason,
            at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                let unknown = unknownIdentities.contains(node.identity)
                return RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: unknown ? .unknown : .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: unknown
                            ? .unknown(reason)
                            : .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 指定身份异国（偏离），其余合格。
        nonisolated static func deviatedResult(
            for request: RegionLockProbeRequest,
            deviatedIdentities: Set<String>,
            measured: String,
            at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                let deviated = deviatedIdentities.contains(node.identity)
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
    }

    /// 探测门（@MainActor 替身内部用；挂起首轮探测模拟在途）。
    @MainActor
    private final class ProbeGate {
        private var waiters: [CheckedContinuation<Void, Never>] = []
        private(set) var isWaiting = false

        func wait() async {
            await withCheckedContinuation { continuation in
                self.waiters.append(continuation)
                self.isWaiting = true
            }
        }

        func open() {
            self.isWaiting = false
            let pending = self.waiters
            self.waiters = []
            for waiter in pending {
                waiter.resume()
            }
        }
    }

    private func enableUntilLocked(_ model: AppViewModel, recorder: Recorder) async {
        // 生产入口（regionLockRequestManualProbe 等）消费 regionLockEffectsOverride；
        // 注入替身使后续手动重测同样走替身效果（不触网、不起核）。
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await model.regionLockHandle(
            .enable(group: "国外AI", option: "美国", country: "US"),
            effects: recorder.effects(for: model))
        await self.waitUntil("enable 流程应完成到 locked") {
            model.regionLockState.phase == .locked
        }
    }

    // MARK: - 行模型装配（纯逻辑）

    func testRowsFollowCatalogOrderAndJoinLedger() {
        let catalog = self.makeCatalog()
        let candidates = self.subtreeTargets(catalog)
        XCTAssertEqual(candidates.map(\.name), ["节点甲", "节点乙"])
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                self.makeRecord(identity: candidates[1].identity, status: .unknown, unknownReason: "timedOut"),
                self.makeRecord(identity: candidates[0].identity),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(rows.map(\.displayName), ["节点甲", "节点乙"], "行序按目录顺序，不按账本顺序")
        XCTAssertEqual(rows.map(\.identity), candidates.map(\.identity))
        XCTAssertEqual(rows[0].status, .qualified)
        XCTAssertEqual(rows[0].measuredCountry, "US")
        XCTAssertEqual(rows[0].expectedCountry, "US", "期望与实测分列")
        XCTAssertEqual(rows[1].status, .unknown)
        XCTAssertEqual(rows[1].unknownReason, "timedOut")
        XCTAssertTrue(rows[0].isVerified)
        XCTAssertFalse(rows[1].isVerified, "未知不是已核验")
    }

    func testUnverifiedAndExpiredRowsNeverShownAsVerified() {
        let catalog = self.makeCatalog()
        let candidates = self.subtreeTargets(catalog)
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                // 节点甲：无记录（未核验）；节点乙：记录已到期。
                self.makeRecord(
                    identity: candidates[1].identity,
                    sampledAt: Date(timeIntervalSince1970: 1_799_990_000),
                    validUntil: Date(timeIntervalSince1970: 1_800_000_000)),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertNil(rows[0].status, "无账本记录＝未核验，不得伪装成任何已核验状态")
        XCTAssertFalse(rows[0].isVerified)
        XCTAssertNil(rows[0].sampledAt)
        XCTAssertEqual(rows[0].addressFamily, .unknown)
        XCTAssertFalse(rows[1].isRecordUsable, "到期记录不可沿用")
        XCTAssertFalse(rows[1].isVerified)
        XCTAssertEqual(rows[1].status, .qualified, "原始状态如实保留，展示侧按过期标注")
    }

    func testAddressFamilyStates() {
        let catalog = self.makeCatalog()
        let candidates = self.subtreeTargets(catalog)
        let now = Date(timeIntervalSince1970: 1_800_010_000)
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [
                self.makeRecord(identity: candidates[0].identity, ipv4Only: true),
                self.makeRecord(identity: candidates[1].identity, status: .unknown),
            ],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(rows[0].addressFamily, .ipv4Only, "关闭 IPv6 验证只显示仅 IPv4")
        XCTAssertEqual(rows[1].addressFamily, .unknown, "未知状态不冒充双栈")
        let dualRows = RegionLockLinkGraphAssembler.rows(
            option: "美国",
            catalog: catalog,
            records: [self.makeRecord(identity: candidates[0].identity)],
            expectedCountry: "US",
            now: now)
        XCTAssertEqual(dualRows[0].addressFamily, .dualStack)
    }

    func testSubtreeRowsIncludeNestedGroupCandidates() {
        let yaml = """
        proxies:
          - {name: 节点甲, type: socks5, server: 10.9.0.1, port: 1080}
          - {name: 节点乙, type: socks5, server: 10.9.0.2, port: 1080}
        proxy-groups:
          - name: 锁定组
            type: select
            proxies: [地区]
          - name: 地区
            type: select
            proxies: [子组, 节点乙]
          - name: 子组
            type: select
            proxies: [节点甲]
        rules:
          - MATCH,锁定组
        """
        let catalog = RegionCandidateResolver.resolve(configID: "cfg", yaml: yaml, providers: [:])
        let rows = RegionLockLinkGraphAssembler.rows(
            option: "地区", catalog: catalog, records: [], expectedCountry: "US", now: Date())
        XCTAssertEqual(rows.map(\.displayName), ["节点甲", "节点乙"], "子树候选按目录顺序展开")
    }

    // MARK: - 通用组与改锁选项（纯逻辑）

    func testGeneralGroupRowsCoverStatesAndManualTarget() {
        let note = RegionRestrictionNote(
            lockedGroup: "国外AI",
            lockedOption: "美国",
            lockedCountry: "US",
            rejected: false,
            rejectReason: nil,
            originalOptions: ["美国", "日本", "空池地区"],
            replacements: [],
            generalGroups: [
                .init(
                    group: "收窄组",
                    manualTarget: "节点甲",
                    sameCountryPathAvailable: true,
                    blocked: false,
                    excluded: false,
                    narrowed: true,
                    narrowedBranchName: "收窄组-受限"),
                .init(
                    group: "未同国组",
                    manualTarget: "节点乙",
                    sameCountryPathAvailable: false,
                    blocked: false,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "阻断组",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: true,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "豁免组",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: true,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "保留组",
                    manualTarget: "节点丙",
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
            ],
            conflicts: [
                .init(
                    group: "收窄组",
                    manualTarget: "节点丁",
                    lockedTarget: "美国",
                    reason: "targetRemovedByRestriction"),
            ],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [],
            inlineProviderName: "inline",
            storeSelectedDisabled: true,
            nameMapping: [:])
        let hints = [RegionLockHint(kind: .manualTargetUnavailable, group: "收窄组", detail: "节点丁")]
        let rows = RegionLockLinkGraphAssembler.generalGroupRows(note: note, hints: hints)
        XCTAssertEqual(rows.map(\.group), ["收窄组", "未同国组", "阻断组", "豁免组", "保留组"])
        XCTAssertEqual(rows[0].state, .manualTargetUnavailable, "手选目标被剔除优先呈现")
        XCTAssertEqual(rows[0].manualTarget, "节点甲")
        XCTAssertEqual(rows[1].state, .notSameCountry)
        XCTAssertEqual(rows[2].state, .blocked)
        XCTAssertEqual(rows[3].state, .excluded)
        XCTAssertEqual(rows[4].state, .kept)
        XCTAssertTrue(RegionLockLinkGraphAssembler.generalGroupRows(note: nil, hints: []).isEmpty)
    }

    func testChangeLockOptionsEmptyPoolNotSelectable() {
        let catalog = self.makeCatalog()
        let table = RegionCountryTable(regions: ["美国": "US", "日本": "JP"])
        let options = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["美国", "日本", "空池地区"],
            catalog: catalog,
            lockedOption: "美国",
            countryTable: table)
        XCTAssertEqual(options.map(\.option), ["美国", "日本", "空池地区"])
        XCTAssertEqual(options.map(\.candidateCount), [2, 1, 0])
        XCTAssertEqual(options.map(\.country), ["US", "JP", nil] as [String?])
        XCTAssertTrue(options[0].isCurrent)
        XCTAssertTrue(options[0].isSelectable)
        XCTAssertTrue(options[1].isSelectable)
        XCTAssertFalse(options[2].isSelectable, "空池地区不可新选")
        // 已锁地区变空仍可查看（在列），只是不可作为新目标重复确认。
        let emptyLocked = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["空池地区"],
            catalog: catalog,
            lockedOption: "空池地区",
            countryTable: table)
        XCTAssertEqual(emptyLocked.count, 1, "已锁地区变空仍可查看")
        XCTAssertTrue(emptyLocked[0].isCurrent)
        XCTAssertFalse(emptyLocked[0].isSelectable)
        // 无国家建议的选项不可确认（须手选国家，属系统页能力）。
        let noCountry = RegionLockLinkGraphAssembler.changeLockOptions(
            originalOptions: ["美国"], catalog: catalog, lockedOption: "", countryTable: nil)
        XCTAssertFalse(noCountry[0].isSelectable)
    }

    func testChangeLockDraftConfirmability() {
        let draft = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "日本", newCountry: "JP", isSelectable: true)
        XCTAssertTrue(draft.isConfirmable)
        let emptyPool = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "空池地区", newCountry: "", isSelectable: false)
        XCTAssertFalse(emptyPool.isConfirmable, "空池不可确认")
        let sameTarget = RegionLockLinkGraphChangeLockDraft(
            oldOption: "美国", oldCountry: "US", newOption: "美国", newCountry: "US", isSelectable: true)
        XCTAssertFalse(sameTarget.isConfirmable, "与当前目标相同无需改锁")
    }

    // MARK: - 未知原因

    func testUnknownReasonRawValueExtraction() {
        let qualified = RegionNodeProbeOutcome(
            nodeName: "节点甲", identity: "id-a", status: .qualified, ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: nil, sampledAt: Date(), port: nil)
        XCTAssertNil(qualified.unknownReasonRawValue)
        let unknown = RegionNodeProbeOutcome(
            nodeName: "节点乙", identity: "id-b", status: .unknown, ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(.rateLimited)),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .unknown(.timedOut)),
            sampledAt: Date(), port: nil)
        XCTAssertEqual(unknown.unknownReasonRawValue, "rateLimited", "取首个未知证据原因")
        let deviated = RegionNodeProbeOutcome(
            nodeName: "节点丙", identity: "id-c", status: .unqualified, ipv4Only: false,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .differentCountry(country: "JP")),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .unknown(.timedOut)),
            sampledAt: Date(), port: nil)
        XCTAssertNil(deviated.unknownReasonRawValue, "非未知状态不落未知原因")
    }

    func testRecordDecodesMissingUnknownReasonAsNil() throws {
        let legacy = """
        {"schemaVersion":1,"identity":"id-a","country":"US","status":"qualified","ipv4Only":false,
         "sampledAt":"2027-01-01T00:00:00Z","validUntil":"2027-01-01T06:00:00Z","portHint":17920,
         "policyFingerprint":"fp"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let record = try decoder.decode(RegionAdmissionRecord.self, from: Data(legacy.utf8))
        XCTAssertNil(record.unknownReason, "旧记录缺字段视为 nil")
        let entry = RegionAdmissionEntry(
            identity: "id-a", country: "US", status: .qualified, ipv4Only: false,
            sampledAt: Date(), validUntil: nil, portHint: nil, policyFingerprint: nil)
        XCTAssertNil(entry.unknownReason, "既有构造点缺省 nil 保持兼容")
    }

    func testUnknownReasonDisplayText() throws {
        let table = try self.zhLocalizationTable()
        let t: (String) -> String = { table[$0] ?? $0 }
        XCTAssertEqual(
            RegionLockLinkGraphText.unknownReasonText("timedOut", t: t),
            table["ui.regionlock.linkgraph.unknown_reason.timed_out"])
        XCTAssertNil(RegionLockLinkGraphText.unknownReasonText(nil, t: t))
        XCTAssertEqual(
            RegionLockLinkGraphText.unknownReasonText("notAReason", t: t),
            table["ui.regionlock.linkgraph.unknown_reason.generic"],
            "无法识别的原因回退通用未知文案")
    }

    // MARK: - 单节点重测（编排级）

    func testSingleNodeProbeFiltersTargetsAndOnlyRecordsThatNode() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = self.subtreeTargets(catalog)
        let identityA = candidates[0].identity
        let sampledBefore = try XCTUnwrap(model.regionAdmissionStore.records(configID: configID, group: "国外AI")
            .first { $0.identity == candidates[1].identity }).sampledAt
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("单节点重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        let request = try XCTUnwrap(recorder.probeRequests.last)
        XCTAssertEqual(request.nodes.map(\.identity), [identityA], "只探测请求的身份")
        XCTAssertNil(model.regionLockControl.activeProbe, "本轮探测登记已收束")
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        let recordA = try XCTUnwrap(records.first { $0.identity == identityA })
        let recordB = try XCTUnwrap(records.first { $0.identity == candidates[1].identity })
        XCTAssertEqual(recordA.sampledAt, recorder.now, "请求节点落新账")
        XCTAssertEqual(recordB.sampledAt, sampledBefore, "未请求节点账本不动")
    }

    func testSingleNodeProbeEmptyIdentitiesFallsBackToWholeGroup() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        await model.regionLockRequestManualProbe(identities: [])
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "空身份集等价整组重测")
    }

    func testRejectedSingleNodeRequestDoesNotNarrowInFlightRound() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(self.subtreeTargets(catalog).first?.identity)
        // 挂起一轮整组探测（在途），期间的单节点请求被状态机拒绝。
        let gate = ProbeGate()
        recorder.probeHandler = { request in
            await gate.wait()
            return Recorder.qualifiedResult(for: request, at: recorder.now)
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("首轮探测应在途") { gate.isWaiting }
        let requestsBefore = recorder.probeRequests.count
        await model.regionLockRequestManualProbe(identities: [identityA])
        // 评审 I1：事件级绑定——被拒的单节点请求不收窄在途整组轮（无共享过滤器可泄漏）。
        XCTAssertNil(model.regionLockControl.activeProbe?.identities, "在途整组轮 identities 恒 nil")
        XCTAssertEqual(recorder.probeRequests.count, requestsBefore, "被拒请求未发起新探测")
        XCTAssertTrue(model.regionLockLinkGraphModel().isProbeInFlight, "评审 I2：在途标记暴露")
        gate.open()
        await self.waitUntil("在途探测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "在途整组轮不受单节点请求影响")
        // 后续整组重测同样不受影响。
        recorder.probeHandler = nil
        await model.regionLockRequestManualProbe()
        await self.waitUntil("后续整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2)
        XCTAssertFalse(model.regionLockLinkGraphModel().isProbeInFlight, "收束后在途标记复位")
    }

    // MARK: - 评审修复（I1 事件级绑定／I2 在途反馈／I3 缓存／M1 组级时间／M2 偏离落点）

    /// 纯状态机世界快照（协调器级测试用）。
    private func makeWorld(now: Date = Date()) -> RegionLockWorld {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国"
        policy.country = "US"
        return RegionLockWorld(
            configID: "cfg",
            policy: policy,
            evidence: RegionLockWorld.Evidence(),
            isRemoteTarget: false,
            isRemoteOnly: false,
            isCoreRunning: true,
            runningNote: nil,
            originalOptions: ["美国"],
            optionCandidateCounts: ["美国": 2],
            now: now,
            submitSequence: 0)
    }

    /// I1：挂起 applyRestricted 期间发起单节点请求，偏离重测轮仍整组、随后手动轮只探子集。
    func testDriftRecheckRoundStaysWholeGroupDespitePendingSingleNodeRequest() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(self.subtreeTargets(catalog).first?.identity)
        // 偏离轮：节点甲落别国（默认 driftAction notifyAndRecheck → 应用后自动重测）。
        recorder.probeHandler = { request in
            Recorder.deviatedResult(
                for: request, deviatedIdentities: [identityA], measured: "JP", at: recorder.now)
        }
        // 挂起读回制造 applyRestricted 的 await 间隙。
        let gate = ProbeGate()
        recorder.readbackHandler = { _ in
            await gate.wait()
            return .consistent
        }
        await model.regionLockRequestManualProbe()
        await self.waitUntil("偏离轮读回应挂起") { gate.isWaiting }
        // 间隙内发起单节点请求（并入待处理队列，随后被在途的偏离重测轮拒绝）。
        await model.regionLockRequestManualProbe(identities: [identityA])
        gate.open()
        recorder.readbackHandler = nil
        await self.waitUntil("偏离重测轮应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        // probeRequests＝启用轮＋偏离轮＋偏离重测轮（被拒单节点请求未发起探测）。
        XCTAssertEqual(recorder.probeRequests.count, 3, "被拒单节点请求未发起探测")
        XCTAssertEqual(recorder.probeRequests.last?.nodes.count, 2, "偏离重测轮仍整组（未被单节点请求收窄）")
        // M2：偏离明细落点（节点甲期望 US 实测 JP）。
        let drifts = model.regionLockLinkGraphModel().drifts
        XCTAssertTrue(
            drifts.contains { $0.nodeName == "节点甲" && $0.expectedCountry == "US" && $0.measuredCountry == "JP" },
            "链路图模型携带偏离明细")
        // 随后的手动单节点轮只探子集。
        recorder.probeHandler = nil
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("手动单节点轮应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(recorder.probeRequests.last?.nodes.map(\.identity), [identityA], "随后手动轮只探子集")
    }

    /// I2：在途时手动重测被拒给 probe_busy 提示，且在途登记不被收窄。
    func testManualProbeBusyNoticeWhenInFlight() {
        var control = RegionLockControlState()
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1, reason: .periodic, configID: "cfg",
            policyFingerprint: "fp", submitBaseline: 0, identities: nil)
        var runtime = RegionLockRuntimeState()
        let intents = RegionLockCoordinator.step(
            event: .manualProbeRequested(identities: ["x"]),
            control: &control, runtime: &runtime, world: self.makeWorld())
        XCTAssertEqual(intents.count, 1, "被拒手动轮只产出提示意图")
        guard case let .notice(notice) = intents.first else {
            return XCTFail("应产出日志提示意图")
        }
        XCTAssertEqual(notice.key, "log.region_lock.probe_busy")
        XCTAssertNil(control.activeProbe?.identities, "在途整组登记不被单节点请求收窄")
    }

    /// I2：自动轮（周期）在途被拒仍静默合并，不发 probe_busy。
    func testAutomaticProbeRejectedSilentlyWhenInFlight() {
        var control = RegionLockControlState()
        control.activeProbe = RegionLockControlState.ActiveProbe(
            generation: 1, reason: .manual, configID: "cfg",
            policyFingerprint: "fp", submitBaseline: 0, identities: nil)
        var runtime = RegionLockRuntimeState()
        runtime.nextRecheckAt = Date(timeIntervalSince1970: 0)
        let intents = RegionLockCoordinator.step(
            event: .periodicDue, control: &control, runtime: &runtime, world: self.makeWorld())
        let hasBusy = intents.contains { intent in
            if case let .notice(notice) = intent { return notice.key == "log.region_lock.probe_busy" }
            return false
        }
        XCTAssertFalse(hasBusy, "自动轮被拒静默合并，不发忙碌提示")
    }

    /// I3：无关键点变化重复读模型不重算目录；关键点后重算一次。
    func testLinkGraphModelCatalogCachedAcrossReads() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        _ = model.regionLockLinkGraphModel()
        let baseline = model.regionLockLinkGraphCatalogBuildCount
        _ = model.regionLockLinkGraphModel()
        _ = model.regionLockLinkGraphModel()
        _ = model.regionLockLinkGraphModel()
        XCTAssertEqual(model.regionLockLinkGraphCatalogBuildCount, baseline, "无关键点变化重复读模型不重算目录")
        await model.regionLockRequestManualProbe()
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        _ = model.regionLockLinkGraphModel()
        XCTAssertEqual(model.regionLockLinkGraphCatalogBuildCount, baseline + 1, "关键点后目录重算一次")
    }

    /// M1：单节点重测不刷新组级「上次核验」；整组重测刷新。
    /// 时钟取过去域（链尾 admissionView 用真实 Date() 判时钟倒退，未来采样会被作废）。
    func testSingleNodeRetestDoesNotRefreshGroupLastVerifiedAt() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        recorder.now = Date().addingTimeInterval(-3600)
        await self.enableUntilLocked(model, recorder: recorder)
        let groupVerifiedAt = try XCTUnwrap(model.regionLockState.lastVerifiedAt)
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let identityA = try XCTUnwrap(self.subtreeTargets(catalog).first?.identity)
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe(identities: [identityA])
        await self.waitUntil("单节点重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockState.lastVerifiedAt, groupVerifiedAt, "单节点重测不刷新组级时间")
        recorder.now = recorder.now.addingTimeInterval(60)
        await model.regionLockRequestManualProbe()
        await self.waitUntil("整组重测应收束") {
            model.regionLockControl.activeProbe == nil && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockState.lastVerifiedAt, recorder.now, "整组重测刷新组级时间")
    }

    func testUnknownReasonWrittenToLedgerOnProbe() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = self.subtreeTargets(catalog)
        recorder.probeHandler = { request in
            Recorder.mixedResult(
                for: request,
                unknownIdentities: [candidates[1].identity],
                reason: .timedOut,
                at: recorder.now)
        }
        await self.enableUntilLocked(model, recorder: recorder)
        let records = model.regionAdmissionStore.records(configID: configID, group: "国外AI")
        let recordA = try XCTUnwrap(records.first { $0.identity == candidates[0].identity })
        let recordB = try XCTUnwrap(records.first { $0.identity == candidates[1].identity })
        XCTAssertEqual(recordA.status, .qualified)
        XCTAssertNil(recordA.unknownReason)
        XCTAssertEqual(recordB.status, .unknown)
        XCTAssertEqual(recordB.unknownReason, "timedOut", "未知原因随落账写入")
        // 链路图行模型消费该原因。
        let graph = model.regionLockLinkGraphModel()
        XCTAssertEqual(graph.rows.first { $0.identity == candidates[1].identity }?.unknownReason, "timedOut")
    }

    // MARK: - 改锁取消零写入与空池拒绝（编排级）

    func testChangeLockCancelWritesNothingAndEmptyPoolRejected() async throws {
        let (model, configID) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let policyBefore = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))
        let submitsBefore = recorder.submittedLaunches.count
        // 取消路径＝视图仅清空草稿、不调用任何编排入口：意愿与产物零写入。
        let graph = model.regionLockLinkGraphModel()
        let japan = try XCTUnwrap(graph.options.first { $0.option == "日本" })
        let draft = RegionLockLinkGraphChangeLockDraft(
            oldOption: graph.lockedOption, oldCountry: graph.expectedCountry,
            newOption: japan.option, newCountry: japan.country ?? "", isSelectable: japan.isSelectable)
        XCTAssertTrue(draft.isConfirmable)
        // （取消：不调用 changeRegionLock）
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID), policyBefore)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)
        // 空池新选被状态机拒绝，意愿不变。
        await model.changeRegionLock(option: "空池地区", country: "US")
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID), policyBefore)
        XCTAssertEqual(recorder.submittedLaunches.count, submitsBefore)
        // 确认后改锁成功（对照：确认路径才写入）。
        await model.changeRegionLock(option: "日本", country: "JP")
        await self.waitUntil("改锁应完成") {
            model.regionLockState.lockedOption == "日本" && model.regionLockState.phase == .locked
        }
        XCTAssertEqual(model.regionLockPolicyStore.policy(configID: configID)?.option, "日本")
    }

    // MARK: - 空态与入口

    func testEmptyStateAndSheetEntry() throws {
        let (model, _) = try self.preparedModel()
        let graph = model.regionLockLinkGraphModel()
        XCTAssertTrue(graph.isEmpty, "未启用＝空态")
        XCTAssertTrue(graph.rows.isEmpty)
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible)
        model.presentRegionLockLinkGraph()
        XCTAssertTrue(model.isRegionLockLinkGraphSheetVisible)
        model.dismissRegionLockLinkGraph()
        XCTAssertFalse(model.isRegionLockLinkGraphSheetVisible)
    }

    func testGraphModelExposesRuntimeFacts() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        await self.enableUntilLocked(model, recorder: recorder)
        let graph = model.regionLockLinkGraphModel()
        XCTAssertEqual(graph.phase, .locked)
        XCTAssertEqual(graph.lockedGroup, "国外AI")
        XCTAssertEqual(graph.lockedOption, "美国")
        XCTAssertEqual(graph.expectedCountry, "US")
        XCTAssertEqual(graph.rows.count, 2)
        XCTAssertEqual(graph.lastVerifiedAt, recorder.now)
        XCTAssertFalse(graph.isRemoteTarget)
        XCTAssertEqual(graph.options.map(\.option), ["美国", "日本", "空池地区"])
    }

    // MARK: - 复制报告（仅用户点击、脱敏）

    func testReportCopyIsUserTriggeredAndSanitized() async throws {
        let (model, _) = try self.preparedModel()
        let recorder = Recorder()
        let catalog = try XCTUnwrap(model.regionLockCurrentCatalog())
        let candidates = self.subtreeTargets(catalog)
        recorder.probeHandler = { request in
            Recorder.mixedResult(
                for: request,
                unknownIdentities: [candidates[1].identity],
                reason: .timedOut,
                at: recorder.now)
        }
        await self.enableUntilLocked(model, recorder: recorder)
        let table = try self.zhLocalizationTable()
        let t = self.fileBackedT(table)
        let pasteboard = try XCTUnwrap(NSPasteboard.withUniqueName())
        defer { pasteboard.releaseGlobally() }
        // 装配与展示不复制：只有用户点击复制入口才写剪贴板。
        _ = model.regionLockLinkGraphModel()
        let text = model.regionLockLinkGraphReportText(t: t)
        XCTAssertNil(pasteboard.string(forType: .string), "后台不复制")
        // 事实要素：机器、时间、锁定目标、节点状态／国家／地址族／时间／未知原因、通用组。
        let machineName = Host.current().localizedName ?? t("ui.regionlock.linkgraph.report.local_machine", [])
        XCTAssertTrue(text.contains(machineName))
        XCTAssertTrue(text.contains(ValueFormatter.dateTime(recorder.now)), "检测时间＝上次核验时间")
        XCTAssertTrue(text.contains("国外AI"))
        XCTAssertTrue(text.contains("美国"))
        XCTAssertTrue(text.contains("US"))
        XCTAssertTrue(text.contains("节点甲"))
        XCTAssertTrue(text.contains("节点乙"))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.qualified", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.unknown", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.unknown_reason.timed_out", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.family.dual_stack", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.family.unknown", [])), "未知节点地址族如实标未知")
        XCTAssertTrue(text.contains("代理连接"), "通用组状态在报告内")
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.boundary.routing", [])))
        // 脱敏：原始 IP、凭据、订阅地址、节点服务器地址一律不入报告。
        XCTAssertFalse(text.contains("10.9.0."), "不得含服务器地址")
        XCTAssertFalse(text.contains("secret-user"))
        XCTAssertFalse(text.contains("secret-pass"))
        XCTAssertFalse(text.contains("secret-uuid"))
        XCTAssertFalse(text.contains("sub.example.com"))
        XCTAssertFalse(text.contains("secret-token"))
        XCTAssertFalse(text.contains("https://"))
        XCTAssertFalse(text.contains("http://"))
        XCTAssertFalse(text.contains("1080"), "端口亦不入报告")
        // 用户点击复制入口：写入剪贴板的内容与报告文本一致。
        model.copyRegionLockLinkGraphReport(to: pasteboard)
        XCTAssertEqual(pasteboard.string(forType: .string), model.regionLockLinkGraphReportText())
    }

    func testReportTextMarksUnverifiedNodesHonestly() throws {
        let table = try self.zhLocalizationTable()
        let t = self.fileBackedT(table)
        let row = RegionLockLinkGraphRow(
            identity: "id-x", displayName: "节点甲", provider: nil, status: nil, isRecordUsable: false,
            measuredCountry: nil, expectedCountry: "US", addressFamily: .unknown,
            sampledAt: nil, validUntil: nil, unknownReason: nil)
        let model = RegionLockLinkGraphModel(
            phase: .pendingVerification, lockedGroup: "国外AI", lockedOption: "美国", expectedCountry: "US",
            measuredCountries: [], progress: nil, lastVerifiedAt: nil, nextRecheckAt: nil,
            blockedReason: nil, driftPendingConfirmation: false, drifts: [],
            rows: [row], generalGroups: [], options: [], isRemoteTarget: false, isProbeInFlight: false)
        let text = RegionLockLinkGraphReportBuilder.text(
            model: model, machineName: "测试机", timestamp: "2027-01-02 10:00:00", t: t)
        XCTAssertTrue(text.contains("测试机"))
        XCTAssertTrue(text.contains("2027-01-02 10:00:00"))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.status.unverified", [])))
        XCTAssertTrue(text.contains(t("ui.regionlock.linkgraph.report.not_verified", [])))
        XCTAssertFalse(
            text.contains(t("ui.regionlock.linkgraph.status.qualified", [])),
            "未核验节点不得在报告中显示成合格")
    }
}

/// 固定生命周期的测试核（不可变常量替身；final＋不可变存储属性隐式 Sendable）。
private final class LinkGraphStaticCore: MihomoControlling {
    private let running: Bool

    init(isRunning: Bool) {
        self.running = isRunning
    }

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.running ? .running(pid: 99) : .stopped }
    var isRunning: Bool { self.running }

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

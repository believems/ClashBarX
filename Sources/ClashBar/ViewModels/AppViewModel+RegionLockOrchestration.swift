import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L L2.3）：AI 出口地区锁定的运行态模型与编排执行。
// 运行态（RegionLockPhase 等，不持久化）存 AppViewModel 本体（@Published regionLockState，
// 供 L2.3c 读取）；决策在 RegionLockCoordinator（纯状态机），本文件只执行副作用：
// 合成、提交、读回、清连（件F）、落账（RegionAdmissionStore）、日志与通知。
// 意愿持久化在 RegionLockPolicyStore（AppViewModel 长生命周期持有）。
// 探测运行器经 AppDependencies.regionExitProbing 注入；提交／读回／时钟经
// RegionLockEffects 闭包注入（生产默认实现，测试给替身）——不启动内核、不联网
// 即可驱动全部流程。

// MARK: - 运行态模型（L2.3b/c 按此消费；枚举名与 case 固定）

/// 锁定运行态五相（:325「待核验、已锁定、已阻断、应用失败互斥」＋:343「保护未确认」）。
enum RegionLockPhase: Equatable, Sendable {
    /// 未启用。
    case idle
    /// 待核验：已启用、准入未完成或无证据（含核验进行中）。
    case pendingVerification
    /// 已锁定：读回与准入一致，仅有有效成员且实际路径通过。
    case locked
    /// 已阻断：无合格成员、不可判定或选项失效 → 拒绝产物。
    case blocked
    /// 应用失败：提交或读回失败且已回退（首次启用不成功明确撤销）。
    case applyFailed
    /// 保护未确认：控制器失联或拒绝产物无法验证，持续告警。
    case protectionUnconfirmed
}

/// 「已阻断」的原因细分（:326「区分未知、偏离和不可用」）。
enum RegionLockBlockedReason: Equatable, Sendable {
    /// 尚无准入（首次启用／冷启动），受保护路径先显式拒绝。
    case unverified
    /// 证据未知（回显失败等），不把一次服务异常说成整组全挂。
    case unknown
    /// 实测偏离（此前合格身份落到别国）。
    case deviated
    /// 有证据但无合格成员（不可用）。
    case unavailable
    /// 锁定组不可判定或选项失效（有合格成员却仍拒绝）。
    case optionInvalid
}

/// 偏离记录（期望与实测地区、按节点身份；实测未知如实记未知）。
struct RegionLockDriftRecord: Equatable, Sendable {
    let identity: String
    let nodeName: String
    let expectedCountry: String
    /// nil＝实测未知（回显失败），不是不合格。
    let measuredCountry: String?
    let occurredAt: Date
}

/// 核验进度（已核／总数）。
struct RegionLockProgress: Equatable, Sendable {
    let completed: Int
    let total: Int
}

/// 提示集合（取自 RegionRestrictionNote.generalGroups 与 conflicts）。
struct RegionLockHint: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// 手选与拟锁目标矛盾（lockedOptionMismatch）。
        case manualConflict
        /// 手选目标被准入剔除（不可用）。
        case manualTargetUnavailable
        /// 通用组已收窄（原组名整组换名）。
        case generalGroupNarrowed
        /// 通用组空池阻断。
        case generalGroupBlocked
        /// 通用组未同国（保留原路径并提醒）。
        case generalGroupNotSameCountry
        /// 通用组逐组例外（不改写）。
        case generalGroupExcluded
    }

    let kind: Kind
    let group: String
    /// 手选目标或受限分支名（供展示）。
    let detail: String?
}

/// 地区锁定运行态（全部字段不持久化；状态机独占写）。
struct RegionLockRuntimeState: Equatable, Sendable {
    static let maxDriftRecords = 20

    var phase: RegionLockPhase = .idle
    var lockedGroup = ""
    var lockedOption = ""
    /// 期望国家（策略记录的国家码，大写）。
    var expectedCountry = ""
    /// 实测国家（与期望分列展示；合格与偏离实测国家集合）。
    var measuredCountries: Set<String> = []
    var progress: RegionLockProgress?
    /// 上次核验时间。
    var lastVerifiedAt: Date?
    /// 下次复核时间（仅自动模式）。
    var nextRecheckAt: Date?
    var drifts: [RegionLockDriftRecord] = []
    var hints: [RegionLockHint] = []
    var blockedReason: RegionLockBlockedReason?
    /// 环境摘要最近一次采集的不可证原因（nil＝可证或尚未采集）；供状态区阻断
    /// 提示行如实显示「检测环境无法与主核一致」的字段级原因。
    var environmentUnequivalenceReason: RegionLockEnvironmentSampleFailure?
    /// D14 第三档：重测通过仍保持阻断，等待手工确认。
    var driftPendingConfirmation = false
    /// r19 D35：零证据退避重试阶梯计数（0～5，不持久化；0＝无待重试）。
    var zeroEvidenceRetryCount = 0
    /// r19 D35：待发的零证据重试时刻（nil＝无待重试；与 nextRecheckAt 同值）。
    var pendingZeroEvidenceRetryAt: Date?
    /// r19 D35：重试封顶提示在位（后续任一轮取得实测证据／手动轮／解除／改锁撤下）。
    var zeroEvidenceRetryExhausted = false
    /// r19 D35：仅手动模式零证据提示在位（撤下条件同上）。
    var zeroEvidenceManualOnly = false

    init() {}

    init(policy: RegionLockPolicyRecord, phase: RegionLockPhase) {
        self.phase = phase
        self.lockedGroup = policy.group
        self.lockedOption = policy.option
        self.expectedCountry = policy.country
    }

    /// 策略字段回填（配置组／选项／期望国家），不清运行证据。
    mutating func syncPolicyFields(_ policy: RegionLockPolicyRecord?) {
        guard let policy, policy.enabled, !policy.group.isEmpty else { return }
        self.lockedGroup = policy.group
        self.lockedOption = policy.option
        self.expectedCountry = policy.country
    }

    /// 回到 idle 时清作用域字段。
    mutating func resetScopedFields() {
        self.lockedGroup = ""
        self.lockedOption = ""
        self.expectedCountry = ""
        self.measuredCountries = []
        self.progress = nil
        self.lastVerifiedAt = nil
        self.nextRecheckAt = nil
        self.drifts = []
        self.hints = []
        self.blockedReason = nil
        self.environmentUnequivalenceReason = nil
        self.driftPendingConfirmation = false
        self.zeroEvidenceRetryCount = 0
        self.pendingZeroEvidenceRetryAt = nil
        self.zeroEvidenceRetryExhausted = false
        self.zeroEvidenceManualOnly = false
    }

    /// 追加偏离记录（封顶保留最近若干条）并合并实测国家。
    mutating func appendDrifts(_ findings: [RegionLockDriftFinding], now: Date) {
        let records = findings.map { finding in
            RegionLockDriftRecord(
                identity: finding.identity,
                nodeName: finding.nodeName,
                expectedCountry: finding.expectedCountry,
                measuredCountry: finding.measuredCountry,
                occurredAt: now)
        }
        self.drifts = Array((self.drifts + records).suffix(Self.maxDriftRecords))
        for finding in findings {
            if let country = finding.measuredCountry {
                self.measuredCountries.insert(country.uppercased())
            }
        }
    }
}

// MARK: - 零证据提示（r19 D35；设置区状态行与链路图摘要共用）

/// 零证据提示三态：已排程自动重试（时刻＋第 k/5 次）／自动重试已停止／仅手动。
/// 两种提示在后续任一轮取得实测证据、用户手动轮开始、解除或改锁时撤下。
enum RegionLockZeroEvidencePrompt: Equatable, Sendable {
    case retryScheduled(at: Date, attempt: Int)
    case retryExhausted
    case manualOnly
}

extension AppViewModel {
    /// 零证据提示行派生（nil＝无提示）：pending 优先，其次封顶提示，再次仅手动提示。
    nonisolated static func regionLockZeroEvidencePrompt(state: RegionLockRuntimeState)
    -> RegionLockZeroEvidencePrompt? {
        if let pending = state.pendingZeroEvidenceRetryAt {
            return .retryScheduled(at: pending, attempt: state.zeroEvidenceRetryCount)
        }
        if state.zeroEvidenceRetryExhausted { return .retryExhausted }
        if state.zeroEvidenceManualOnly { return .manualOnly }
        return nil
    }

    /// r19 B39④：未知节点按原因分列（reason[细分]×数，键序稳定）。
    nonisolated static func regionLockProbeUnknownBreakdown(_ outcomes: [RegionNodeProbeOutcome]) -> String {
        var counts: [String: Int] = [:]
        for outcome in outcomes where outcome.status == .unknown {
            let reason = outcome.unknownReasonRawValue ?? "?"
            let key = outcome.unknownReasonDetail.map { "\(reason)[\($0)]" } ?? reason
            counts[key, default: 0] += 1
        }
        return counts.keys.sorted().map { "\($0)×\(counts[$0]!)" }.joined(separator: "、")
    }

    /// r19 B39④：每轮一条摘要行（出站网卡或「未绑定」／节点数／合格／不合格／
    /// 未知按原因分列／耗时／重试序号）。t 注入文案（测试可替换）。
    nonisolated static func regionLockProbeSummaryMessage(
        interfaceName: String?,
        outcomes: [RegionNodeProbeOutcome],
        duration: TimeInterval,
        retryOrdinal: Int,
        t: (String, [CVarArg]) -> String) -> String
    {
        let qualified = outcomes.filter { $0.status == .qualified }.count
        let unqualified = outcomes.filter { $0.status == .unqualified }.count
        let unknown = outcomes.filter { $0.status == .unknown }.count
        let interfaceText = interfaceName ?? t("log.region_lock.probe_interface_unbound", [])
        return t(
            "log.region_lock.probe_summary",
            [
                interfaceText,
                outcomes.count,
                qualified,
                unqualified,
                unknown,
                Self.regionLockProbeUnknownBreakdown(outcomes),
                duration,
                retryOrdinal,
            ])
    }

    /// r19 B39③：保留／删除最近一轮探测核日志（脱敏后落盘 0600；存在未知节点且
    /// 有 warning／error 行才写，否则删——仅最近一轮，全实测即删）。
    nonisolated static func regionLockPersistProbeCoreLog(
        outcomes: [RegionNodeProbeOutcome],
        lines: [String],
        to logsDirectory: URL,
        fileManager: FileManager = .default)
    {
        let url = logsDirectory.appendingPathComponent("region-probe-last.log", isDirectory: false)
        let hasUnknownNodes = outcomes.contains { $0.status == .unknown }
        guard hasUnknownNodes, !lines.isEmpty else {
            try? fileManager.removeItem(at: url)
            return
        }
        let sanitized = RegionProbeLogSanitizer.sanitize(lines)
        do {
            try fileManager.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
            try sanitized.joined(separator: "\n").appending("\n").data(using: .utf8)?
                .write(to: url, options: .atomic)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            // 落盘失败不影响探测结论（诊断辅助文件，静默跳过）。
        }
    }

    /// r19 D36：节点服务器全为 IP 字面量时无需 DNS（摘要留痕判定；payload JSON 的
    /// server 字段全部为 v4／v6 字面量）。
    nonisolated static func regionLockAllNodeServersAreIPLiterals(_ nodes: [RegionProbeTargetNode]) -> Bool {
        guard !nodes.isEmpty else { return false }
        for node in nodes {
            guard let data = node.nodeJSON.data(using: .utf8),
                  let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let server = payload["server"] as? String,
                  RegionProbeAddressValidator.isIPv4Literal(server)
                  || RegionProbeAddressValidator.isIPv6Literal(server)
            else { return false }
        }
        return true
    }
}

// MARK: - 副作用边界（生产默认实现；测试替身）

/// 提交效果结果。
enum RegionLockSubmitEffectOutcome: Equatable, Sendable {
    case submitted
    case failed(reason: String)
    case unreachable(reason: String)
    /// 被同代后续提交取代（0.7 身份核对拦截）。
    case superseded
}

/// 读回效果结果。
enum RegionLockReadbackEffectOutcome: Equatable, Sendable {
    case consistent
    case inconsistent(detail: String)
    case unreachable(reason: String)
}

/// 组当前选择回查结果（件F「仅当选择确已被撤销」过滤的查询口径）：
/// missing＝组已不存在（控制器明确 404，按已撤销处理）；selection＝组在、当前选择如值；
/// unavailable＝传输错误（跳过该 scope 不清理，宁可漏关不误关——瞬时失败不动活连接）。
enum RegionLockGroupSelectionLookup: Equatable, Sendable {
    case missing
    case selection(String)
    case unavailable
}

/// 编排副作用闭包集合（全部 @MainActor；全局 actor 隔离的结构体隐式 Sendable）。
/// 生产默认由 regionLockLiveEffects() 装配；测试注入替身即可脱离网络与内核驱动全流程。
@MainActor
struct RegionLockEffects {
    /// 合成受限／解除产物（链尾含地区锁定；读文件、不联网）。
    var synthesize: @MainActor () throws -> CoreLaunchConfig
    /// 当前运行产物内容（逐字比对「只有有效产物变化才重载」）。
    var runningProductContent: @MainActor () -> String?
    /// 经统一提交点提交（0.7 身份与代次核对）。
    var submit: @MainActor (CoreLaunchConfig) async -> RegionLockSubmitEffectOutcome
    /// 逐组读回核对（note.readback；经本机上下文客户端）。
    var readback: @MainActor ([RegionRestrictionNote.ReadbackExpectation]) async -> RegionLockReadbackEffectOutcome
    /// 运行一轮探测（经 AppDependencies 注入的运行器）；generation 为本轮探测代次，
    /// 进度回投须携带它做代次绑定（B41：旧代次终值不得污染新轮）。
    var probe: @MainActor (RegionLockProbeRequest, _ generation: Int) async -> RegionExitProbeRunResult
    /// 件F 清理范围准备（重载前快照旧路径与连接）。
    var prepareCleanupScopes: @MainActor ([String]) async -> [FailoverForcedCleanupScope]
    /// 件F 强制清理执行（不受普通开关控制）。
    var performCleanup: @MainActor ([FailoverForcedCleanupScope]) async -> Void
    /// 偏离节点连接清理（按 chains 精确；经本机上下文客户端）。
    var closeDriftConnections: @MainActor ([String]) async -> Void
    /// 保护未确认通知发送（顺序执行：与撤下同在编排队列串行，先离开的撤下先于
    /// 后续任何新发——「离开又进入」时最终保留新通知，不竞态）。
    var postRegionLockNotice: @MainActor (_ title: String, _ body: String) async -> Void
    /// 保护未确认通知撤下（离开该相位时执行）。
    var retractRegionLockNotice: @MainActor () async -> Void
    /// 查询组当前选择（清连前重查「选择是否已被撤销」，区分组不存在与传输错误）。
    var groupSelection: @MainActor (String) async -> RegionLockGroupSelectionLookup
    /// 轮收尾复采样（r19 D36③ 真机更正修正批）：经本机控制器读 /proxies 装配代理
    /// 快照；nil＝复采样失败（控制器不可达等）。缺省 fail-closed（恒 nil）——生产由
    /// regionLockLiveEffects 装配 live 实现；测试注入计数替身。
    var resampleProxySnapshot: @MainActor () async -> RegionProbeProxySnapshot? = { nil }
    /// 时钟注入。
    var now: @MainActor () -> Date
}

// MARK: - 编排执行

@MainActor
extension AppViewModel {
    // MARK: 生产入口（L2.3c 消费）

    /// 启用地区锁定（确认交互属 L2.3c；本入口为确认后调用）。
    func enableRegionLock(group: String, option: String, country: String) async {
        await self.regionLockHandle(
            .enable(group: group, option: option, country: country),
            effects: self.regionLockEffectsOverride)
    }

    /// 改锁（D16；确认弹窗属 L2.3c，本入口为经确认后调用）。
    func changeRegionLock(option: String, country: String) async {
        await self.regionLockHandle(
            .changeLock(option: option, country: country),
            effects: self.regionLockEffectsOverride)
    }

    /// 解除锁定。
    func disableRegionLock() async {
        await self.regionLockHandle(.disable, effects: self.regionLockEffectsOverride)
    }

    /// D14 第三档：手工确认偏离恢复。
    func confirmRegionLockDriftRecovery() async {
        await self.regionLockHandle(.confirmDriftRecovery, effects: self.regionLockEffectsOverride)
    }

    /// 手动发起一轮核验（含必要的主核复核；过期后不静默续期）。
    func regionLockRequestManualProbe() async {
        await self.regionLockHandle(.manualProbeRequested(identities: nil), effects: self.regionLockEffectsOverride)
    }

    /// 候选发现（供 L2.3c 一键开启提示）：按名称匹配候选模式表的第一个 select 组
    /// （配置声明顺序）；锁定地区默认＝该组当前选中项；期望国家仅取建议表。
    /// 无匹配由用户手选（返回空）。
    func detectRegionLockCandidates() -> RegionLockCandidateSuggestion {
        guard let context = self.regionLockCatalogContext(),
              let root = RegionProviderContentLoader.parse(context.yaml),
              let table = AIExitGroupPatternTable.load()
        else { return .empty }
        let groupOrder = (root["proxy-groups"] as? [[String: Any]] ?? [])
            .compactMap { $0["name"] as? String }
        guard !groupOrder.isEmpty else { return .empty }
        // 模式表只认 select 组（锁定分组交互前提）。
        let catalog = RegionCandidateResolver.resolve(
            configID: self.manualSelectionConfigID ?? "",
            yaml: context.yaml,
            providers: RegionProviderContentLoader.load(
                yaml: context.yaml, workingDirectory: context.workingDirectory, language: self.uiLanguage),
            language: self.uiLanguage)
        let selectGroups = groupOrder.filter {
            RegionCandidateResolver.normalizedGroupType(catalog.groups[$0]?.type) == "select"
        }
        guard let group = selectGroups.first(where: { table.matches(name: $0) }) else {
            return .empty
        }
        // 当前选中项：优先 /proxies 快照的 now；缺失时取首个非内置成员。
        let snapshotNow = self.proxyGroups
            .first { $0.name == group }?
            .now?
            .trimmedNonEmpty
        let fallbackMember = catalog.groups[group]?.members
            .first { !RegionCandidateResolver.builtinPolicyNames.contains($0.displayName) }?
            .displayName
        let option = snapshotNow ?? fallbackMember
        let country = option.flatMap {
            RegionLockCountryDerivation.suggest(
                option: $0, catalog: catalog, table: RegionCountryTable.load()).derivedCode
        }
        return RegionLockCandidateSuggestion(group: group, option: option, suggestedCountry: country)
    }

    // MARK: 触发源接线（app 内部调用；fire-and-forget 不阻塞调用方）

    /// 内核就绪（completeCoreBootstrap 末段）：启动后立即核验与状态推导。
    func regionLockNoteCoreBootstrapComplete() {
        Task { [weak self] in
            await self?.regionLockHandle(.coreReady, effects: self?.regionLockEffectsOverride)
            // v1.5 件L L2.3d：内核就绪后主核取证（:341 重载／就绪触发；无取证入口时静默）。
            self?.regionLockVerifyEffectiveExit(reason: .reloadOrCoreReady)
        }
    }

    /// 订阅／provider 更新、外部重载完成。
    func regionLockNoteExternalInputChanged() {
        // v1.5 件L L2.3c1 评审 Minor-4：输入已变化，目录不可判定等拦截提示随之失效。
        self.regionLockSettingsNotice = nil
        Task { [weak self] in
            await self?.regionLockHandle(
                .externalInputChanged, effects: self?.regionLockEffectsOverride)
            // v1.5 件L L2.3d：重载后主核取证（:341；无取证入口时静默）。
            self?.regionLockVerifyEffectiveExit(reason: .reloadOrCoreReady)
        }
    }

    /// 唤醒补到期检查。
    func regionLockNoteSystemWake() {
        Task { [weak self] in
            await self?.regionLockHandle(.wake, effects: self?.regionLockEffectsOverride)
        }
    }

    /// 远程目标切换（预览远程／切回本地；isRemote 取切换后的当前值）。
    func regionLockNoteRemoteTargetChanged(isRemote: Bool) {
        // v1.5 件L L2.3c1 评审 Minor-4：切回本地后目录按本机配置重判，旧拦截提示清除。
        if !isRemote {
            self.regionLockSettingsNotice = nil
        } else {
            // 协同评审次要修正1：预览远程即关闭链路图 sheet——sheet 挂在设置区容器上，
            // 远程分支只替换容器内部内容不会自动收起；远程态不得继续展示上一台机器
            // 的检测结果（切回本地不强制打开）。
            self.isRegionLockLinkGraphSheetVisible = false
        }
        Task { [weak self] in
            await self?.regionLockHandle(
                .remoteTargetChanged(isRemote: isRemote),
                effects: self?.regionLockEffectsOverride)
        }
    }

    // MARK: 事件循环（测试同入口注入替身效果）

    /// 事件入口：快照世界 → 状态机决策 → 执行副作用 → 回填事件循环。
    /// 单飞行（重入事件并入待处理队列，由当前循环统一消化，避免并发循环交错）。
    func regionLockHandle(_ event: RegionLockEvent, effects: RegionLockEffects? = nil) async {
        if self.regionLockProcessing {
            self.regionLockPendingEvents.append(event)
            return
        }
        let effects = effects ?? self.regionLockLiveEffects()
        self.regionLockProcessing = true
        defer { self.regionLockProcessing = false }
        var queue = [event]
        // 不变量（M1）：回填事件要么在本循环内被消化，要么以新的 handle 调用进入；
        // 退出条件同时覆盖队列与待处理回填——处理中异步追加的回填不遗留。
        while !queue.isEmpty || !self.regionLockPendingEvents.isEmpty {
            if queue.isEmpty {
                while let pending = self.regionLockPendingEvents.first {
                    self.regionLockPendingEvents.removeFirst()
                    queue.append(pending)
                }
            }
            let current = queue.removeFirst()
            while let pending = self.regionLockPendingEvents.first {
                self.regionLockPendingEvents.removeFirst()
                queue.append(pending)
            }
            // v1.5 件L L2.3c1 评审 M2：仅 enable 事件装配启用空池复核事实
            // （按 select 组遍历候选，常规事件不付这份开销）。
            var includeEnableCounts = false
            if case .enable = current { includeEnableCounts = true }
            let world = self.regionLockWorld(
                now: effects.now(), includeEnableCandidateCounts: includeEnableCounts)
            let probeActivityBefore = self.regionLockControl.activeProbe.map(\.generation)
            let phaseBefore = self.regionLockState.phase
            let intents = RegionLockCoordinator.step(
                event: current,
                control: &self.regionLockControl,
                runtime: &self.regionLockState,
                world: world)
            // 回 idle：一并清「同一问题只记一次」的去重记忆——去重字段在 VM 本体
            // （resetScopedFields 只能清运行态字段），回到 idle 后重新激活时同一
            // 原因应能再次留痕。
            if phaseBefore != .idle, self.regionLockState.phase == .idle {
                self.regionLockLastLoggedEnvironmentFailure = nil
                self.regionLockLastLoggedCatalogIssues = nil
                self.regionLockLastLoggedDNSFragmentStrips = nil
            }
            for (index, intent) in intents.enumerated() {
                let followUps = await self.executeRegionLockIntent(intent, effects: effects)
                if followUps.contains(.policyWriteFailed) {
                    // M4（重要1）：意愿落盘失败——立即中止本轮后续意图（不合成、不提交、
                    // 不探测）；已排队的用户事件不丢弃（随后照常消化），仅追加失败回填。
                    // 协同修正（次要5）：中止前把剩余意图中的撤下通知意图执行掉——状态机
                    // 统一出口追加的撤下（改锁、恢复旧锁等离开「保护未确认」的路径）不随
                    // 中断丢弃，其余意图照旧丢弃。
                    for remaining in intents[(index + 1)...] where remaining == .retractProtectionNotice {
                        _ = await self.executeRegionLockIntent(remaining, effects: effects)
                    }
                    queue.append(.policyWriteFailed)
                    break
                }
                queue.append(contentsOf: followUps)
            }
            // v1.5 件L L2.3c2 评审 I3：编排关键点失效链路图缓存——整页模型每事件失效，
            // 目录在配置／证据关键点失效（装配移出 View 热路径，body 只读缓存）。
            self.regionLockLinkGraphNoteEventDigested(current)
            // 复验 Minor-1：driftRecheck 轮被接受时 phase 不变、progress 已为 nil，无
            // @Published 变化——activeProbe 登记／清退（代次变化）立即推进发布代次，
            // 在途禁用态不必等首个进度回调刷新。
            if self.regionLockControl.activeProbe.map(\.generation) != probeActivityBefore {
                self.regionLockProbeActivityTick += 1
            }
        }
    }

    /// 停止编排后台任务（测试收尾用；生路径由状态机的取消意图覆盖）。
    func cancelRegionLockBackgroundTasksForTesting() {
        self.regionLockProbeTask?.cancel()
        self.regionLockProbeTask = nil
        self.regionLockFoldResetTask?.cancel()
        self.regionLockFoldResetTask = nil
        self.cancelRegionLockScheduledCheck()
        // v1.5 件L L2.3d：一并停取证任务（在途结论由对象指纹比对作废）。
        self.regionLockCancelEvidenceTaskForTesting()
    }

    /// 应用退出：取消在途探测并作废代次（旧回包不得在下次会话前重锁）。
    func regionLockCancelForTermination() {
        self.regionLockProbeTask?.cancel()
        self.regionLockProbeTask = nil
        self.regionLockControl.probeGenerationSequence += 1
        self.regionLockControl.activeProbe = nil
        self.cancelRegionLockScheduledCheck()
        // v1.5 件L L2.3d：一并停取证任务（在途结论不得在下次会话前回填），飞行中
        // 合并的待重跑标记一并清零（防新任务凭陈旧标记空转一轮）。
        self.regionLockEvidenceTask?.cancel()
        self.regionLockEvidenceTask = nil
        self.regionLockEvidenceRerunPending = false
    }

    // MARK: 意图执行

    private func executeRegionLockIntent(
        _ intent: RegionLockIntent, effects: RegionLockEffects) async -> [RegionLockEvent]
    {
        switch intent {
        case .writePolicy, .removePolicy, .setNotifyOnly, .markPostUnlockReplay:
            return self.executeRegionLockPolicyStoreIntent(intent)
        case .applyRestricted, .applyUnrestricted, .applyRejectProduct:
            return await self.executeRegionLockApplyIntent(intent, effects: effects)
        case .retractProtectionNotice:
            // 重要2：撤下与发送同在编排队列串行执行（不走 Task 脱离主循环）——
            // 「离开又进入」时撤下先于新发，最终保留新通知，不竞态。
            await effects.retractRegionLockNotice()
            return []
        case .cancelActiveProbe:
            self.regionLockProbeTask?.cancel()
            self.regionLockProbeTask = nil
            return []
        case let .startProbe(reason):
            return await self.regionLockStartProbe(reason: reason, effects: effects)
        case let .recordAdmissions(entries):
            guard let configID = self.manualSelectionConfigID,
                  let policy = self.regionLockPolicyStore.policy(configID: configID),
                  policy.enabled, !policy.group.isEmpty
            else { return [] }
            for entry in entries {
                self.regionAdmissionStore.record(configID: configID, group: policy.group, entry: entry)
            }
            return []
        case let .cleanupDriftConnections(nodeNames):
            await effects.closeDriftConnections(nodeNames)
            return []
        case let .notice(notice):
            self.appendLog(
                level: notice.level,
                message: L10n.t(notice.key, language: self.uiLanguage, args: notice.arguments))
            return []
        case let .notifyUser(titleKey, bodyKey, arguments):
            let title = L10n.t(titleKey, language: self.uiLanguage)
            let body = L10n.t(bodyKey, language: self.uiLanguage, args: arguments)
            // 重要2：发送与撤下同队列串行（顺序可测、可复现）。
            await effects.postRegionLockNotice(title, body)
            return []
        case let .scheduleCheck(at: date):
            self.scheduleRegionLockCheck(at: date)
            return []
        case .cancelScheduledCheck:
            self.cancelRegionLockScheduledCheck()
            return []
        case .invalidateAdmissionScope:
            guard let configID = self.manualSelectionConfigID,
                  let policy = self.regionLockPolicyStore.policy(configID: configID),
                  policy.enabled, !policy.group.isEmpty
            else { return [] }
            self.regionAdmissionStore.invalidateScope(configID: configID, group: policy.group)
            return []
        }
    }

    /// 策略存储类意图（写意愿／删意愿／写「解除后待回放」标记）：共用 configID 守卫与
    /// 状态文件写入入口（同文件、同一次原子提交）。写意愿失败回填 policyWriteFailed
    /// 由状态机拒绝推进；标记写失败仅经诊断出口告警（解除意愿已成立——removePolicy
    /// 已生效，不因标记写失败回滚）。
    private func executeRegionLockPolicyStoreIntent(_ intent: RegionLockIntent) -> [RegionLockEvent] {
        guard let configID = self.manualSelectionConfigID else { return [] }
        switch intent {
        case let .writePolicy(record):
            if !self.regionLockPolicyStore.replacePolicy(configID: configID, record) {
                // M4：意愿落盘失败——回填状态机并由其拒绝推进（持久化失败不静默续跑）。
                return [.policyWriteFailed]
            }
            return []
        case let .removePolicy(notifyOnly):
            self.regionLockPolicyStore.removePolicy(configID: configID, notifyOnly: notifyOnly)
            return []
        case let .setNotifyOnly(record):
            self.regionLockPolicyStore.setNotifyOnlyRecord(configID: configID, record)
            return []
        case .markPostUnlockReplay:
            // 协同修正（重要2 持久化）：与策略记录同文件原子提交；写失败仅经诊断出口
            // 告警（解除意愿已成立——removePolicy 已生效，不因标记写失败回滚）。
            self.regionLockPolicyStore.markPostUnlockReplayPending(configID: configID)
            return []
        default:
            return []
        }
    }

    // MARK: 产物应用（合成 → 比对 → 提交 → 读回 → 件F 清连）

    /// 产物类意图的分派（拆出以控制 executeRegionLockIntent 的圈复杂度）。
    private func executeRegionLockApplyIntent(
        _ intent: RegionLockIntent, effects: RegionLockEffects) async -> [RegionLockEvent]
    {
        switch intent {
        case let .applyRestricted(reason):
            await self.regionLockApplyRestricted(reason: reason, effects: effects)
        case .applyUnrestricted:
            await self.regionLockApplyUnrestricted(effects: effects)
        case .applyRejectProduct:
            await self.regionLockApplyMinimalRejectProduct(effects: effects)
        default:
            []
        }
    }

    /// 受限产物应用：经 prepareCoreLaunchConfig 重合成；产物与当前运行产物逐字相同
    /// 则不重载、只读回（:327「只有有效产物变化才重载」），也不做件F 快照与清理
    /// （C1：产物未变＝选择未被撤销，清连只会误伤活连接）；不同才快照旧路径（提交前
    /// 取旧选择与连接 ID）→ 提交（统一提交点，0.7 身份与代次核对）→ 读回核对
    /// note.readback → 件F 强制清连（仅清「选择确已被撤销」的范围）。
    private func regionLockApplyRestricted(
        reason: RegionLockApplyReason, effects: RegionLockEffects) async -> [RegionLockEvent]
    {
        let launch: CoreLaunchConfig
        do {
            launch = try effects.synthesize()
        } catch {
            return [.applySettled(
                reason: reason,
                outcome: RegionLockApplyOutcome(result: .productUnavailable(reason: error.localizedDescription)))]
        }
        guard launch.isRegionLocked, let note = launch.regionLockMapping else {
            // 策略启用但链尾未产出受限产物（配置缺失或链首被跳过）：不能安装保护。
            return [.applySettled(
                reason: reason,
                outcome: RegionLockApplyOutcome(
                    result: .productUnavailable(reason: self.tr("log.region_lock.product_not_generated"))))]
        }
        return await self.regionLockSubmitAndVerify(
            launch: launch,
            note: note,
            reason: reason,
            effects: effects)
    }

    /// 解除产物应用：按最新未受限输入重合成并立即重载（不等下一次偶然重载）；
    /// 读回确认 L 专属分支消失（锁定组恢复原始成员）。
    private func regionLockApplyUnrestricted(effects: RegionLockEffects) async -> [RegionLockEvent] {
        let launch: CoreLaunchConfig
        do {
            launch = try effects.synthesize()
        } catch {
            return [.applySettled(
                reason: .unlock,
                outcome: RegionLockApplyOutcome(result: .productUnavailable(reason: error.localizedDescription)))]
        }
        guard !launch.isRegionLocked else {
            // 策略已删但产物仍受限：无法确认解除。
            return [.applySettled(
                reason: .unlock,
                outcome: RegionLockApplyOutcome(
                    result: .productUnavailable(reason: self.tr("log.region_lock.product_not_generated"))))]
        }
        // 读回核对：锁定组恢复原始成员（L 专属分支消失）；now 不核对（手选回放属 L2.3b）。
        let previousNote = self.confirmedRunningLaunchForCurrentSource?.launch.regionLockMapping
        let expectations: [RegionRestrictionNote.ReadbackExpectation] = if let previousNote,
                                                                           !previousNote.originalOptions.isEmpty
        {
            [RegionRestrictionNote.ReadbackExpectation(
                group: previousNote.lockedGroup,
                expectedAll: previousNote.originalOptions,
                expectedNow: nil)]
        } else {
            []
        }
        let events = await self.regionLockSubmitAndVerify(
            launch: launch,
            note: nil,
            reason: .unlock,
            effects: effects,
            readbackExpectations: expectations)
        // 协同修正（重要2 持久化）：解除读回通过 → 写「解除后待回放」持久化标记——
        // 锁期 store-selected=false 关闭了内核选择缓存，解除重载后锁期内的手选不按
        // 原名回放一轮会静默丢失（设计稿 :331「保留原手选」）；标记随策略状态文件
        // 持久化（跨重启可见），快照消费阶段回放收束后清除。
        if let event = events.first,
           case let .applySettled(_, outcome) = event,
           outcome.result == .applied,
           let configID = self.manualSelectionConfigID
        {
            self.regionLockPolicyStore.markPostUnlockReplayPending(configID: configID)
        }
        return events
    }

    /// 收窄方向技术失败后的最小拒绝产物（I1，:343「先对受保护路径提交并验证拒绝
    /// 产物」）：空准入合成——锁定组显式 REJECT、其余业务照常；不经完整合成链
    /// （收窄场景下完整链产物本身无法产出或提交失败，此兜底直接从上游产物构建）。
    private func regionLockApplyMinimalRejectProduct(effects: RegionLockEffects) async -> [RegionLockEvent] {
        guard let configID = self.manualSelectionConfigID,
              let policy = self.regionLockPolicyStore.policy(configID: configID),
              policy.enabled, !policy.group.isEmpty,
              let configPath = self.configService.selectedConfig?.path
        else {
            return [.applySettled(
                reason: .rejectProduct,
                outcome: RegionLockApplyOutcome(
                    result: .productUnavailable(reason: self.tr("log.region_lock.product_not_generated"))))]
        }
        do {
            let launch = try self.prepareCoreLaunchConfigUpToRegionLock(configPath: configPath)
            guard let content = try? String(contentsOfFile: launch.path, encoding: .utf8) else {
                return [.applySettled(
                    reason: .rejectProduct,
                    outcome: RegionLockApplyOutcome(
                        result: .productUnavailable(reason: self.tr(
                            "log.region_lock.product_unreadable",
                            launch.path))))]
            }
            let workingDirectory = launch.workingDirectory
                ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: configPath)
            let providers = RegionProviderContentLoader.load(
                yaml: content, workingDirectory: workingDirectory, language: self.uiLanguage)
            let catalog = RegionCandidateResolver.resolve(
                configID: configID, yaml: content, providers: providers, language: self.uiLanguage)
            let manualSelections = self.manualSelectionStore.records(configID: configID)
                .filter { $0.value.origin == .user }
                .mapValues { $0.target }
            let result = try RegionRestrictedConfigBuilder.build(
                yaml: content,
                policy: policy,
                admission: RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: true),
                catalog: catalog,
                manualSelections: manualSelections)
            let target = try self.writeRegionLockedProduct(result.yaml, forOriginal: launch.path)
            var derived = launch
            derived.path = target.path
            derived.isRegionLocked = true
            derived.regionLockMapping = result.note
            return await self.regionLockSubmitAndVerify(
                launch: derived,
                note: result.note,
                reason: .rejectProduct,
                effects: effects)
        } catch {
            return [.applySettled(
                reason: .rejectProduct,
                outcome: RegionLockApplyOutcome(result: .productUnavailable(reason: error.localizedDescription)))]
        }
    }

    /// 提交并读回核对（受限／解除／最小拒绝产物共用后半段）：
    /// - 产物与当前运行产物逐字相同 → 只读回，不做件F 快照与清理（C1）；
    /// - 不同 → 提交前快照旧路径（件F scope：旧选择＋旧连接 ID）→ 提交 → 读回；
    /// - 件F 清理只对「选择确已被撤销」的 scope 执行：重查组当前选择，组仍在且
    ///   now 仍是快照的 revokedSelection（＝选择没被撤销）则跳过——宁可漏关不误关
    ///   （提交失败／超时未换产物时同样跳过，与件F 既有故障切换语义一致，不改件F 本体）。
    private func regionLockSubmitAndVerify(
        launch: CoreLaunchConfig,
        note: RegionRestrictionNote?,
        reason: RegionLockApplyReason,
        effects: RegionLockEffects,
        readbackExpectations: [RegionRestrictionNote.ReadbackExpectation]? = nil) async -> [RegionLockEvent]
    {
        guard let content = try? String(contentsOfFile: launch.path, encoding: .utf8) else {
            return [.applySettled(
                reason: reason,
                outcome: RegionLockApplyOutcome(
                    result: .productUnavailable(reason: self.tr("log.region_lock.product_unreadable", launch.path))))]
        }
        let expectations = readbackExpectations ?? note?.readback ?? []
        let running = effects.runningProductContent()
        let previousNote = self.confirmedRunningLaunchForCurrentSource?.launch.regionLockMapping
        var scopes: [FailoverForcedCleanupScope] = []
        var didSubmit = false
        if running == nil || running != content {
            // 快照只在确要提交时做（产物相同轮次零件F 调用，C1）。
            scopes = await effects.prepareCleanupScopes(
                Self.regionLockCleanupGroups(current: note, previous: previousNote))
            switch await effects.submit(launch) {
            case .submitted:
                didSubmit = true
            case let .failed(failure):
                await self.regionLockCleanupIfRevoked(scopes, effects: effects)
                return [.applySettled(
                    reason: reason,
                    outcome: RegionLockApplyOutcome(result: .submitFailed(reason: failure)))]
            case let .unreachable(failure):
                await self.regionLockCleanupIfRevoked(scopes, effects: effects)
                return [.applySettled(
                    reason: reason,
                    outcome: RegionLockApplyOutcome(result: .controllerUnreachable(reason: failure)))]
            case .superseded:
                return [.applySettled(reason: reason, outcome: RegionLockApplyOutcome(result: .superseded))]
            }
        }
        let readback = await effects.readback(expectations)
        await self.regionLockCleanupIfRevoked(scopes, effects: effects)
        if didSubmit {
            self.appendLog(
                level: "info",
                message: self.tr("log.region_lock.product_reloaded", note?.lockedGroup ?? ""))
        }
        switch readback {
        case .consistent:
            // v1.5 件L L2.3d：每轮准入完成且提交读回通过后（:341）对主核生效组独立核验。
            // didSubmit 门：产物逐字相同（未重载）的核验轮不再触发——同轮偏离证据只
            // 撤销一次，防「同账本反复撤销→重读回→再取证」的循环。
            if didSubmit, let note, note.verificationListener != nil {
                self.regionLockVerifyEffectiveExit(reason: .admissionRound)
            }
            return [.applySettled(reason: reason, outcome: RegionLockApplyOutcome(result: .applied, note: note))]
        case let .inconsistent(detail):
            return [.applySettled(
                reason: reason,
                outcome: RegionLockApplyOutcome(result: .readbackInconsistent(detail: detail)))]
        case let .unreachable(failure):
            return [.applySettled(
                reason: reason,
                outcome: RegionLockApplyOutcome(result: .controllerUnreachable(reason: failure)))]
        }
    }

    /// 件F 清理的「仅当选择已被撤销」过滤（C1＋次要1）：逐 scope 重查组当前选择——
    /// 组仍存在且 now 仍是快照的 revokedSelection（选择没被撤销）时跳过；组消失
    /// （明确 404，真撤销含换名）或选择已换才交给件F 执行；传输错误跳过该 scope
    /// （宁可漏关不误关，瞬时失败不动活连接）并记日志。
    /// 协同修正（次要4）：本代回放计划内的组延后到回放确认轮之后判撤销——回放恢复
    /// 前重查 now 可能把用户刚建立的新选择连接误关；延后范围由确认轮收尾统一执行。
    private func regionLockCleanupIfRevoked(
        _ scopes: [FailoverForcedCleanupScope], effects: RegionLockEffects) async
    {
        guard !scopes.isEmpty else { return }
        var revoked: [FailoverForcedCleanupScope] = []
        for scope in scopes {
            if self.isKernelGroupInCurrentRegionLockReplayPlan(scope.group) {
                self.regionLockDeferCleanupScope(scope)
                continue
            }
            switch await effects.groupSelection(scope.group) {
            case .missing:
                // 组已消失（真撤销，含换名）。
                revoked.append(scope)
            case let .selection(now):
                if now != scope.revokedSelection {
                    revoked.append(scope)
                }
            case .unavailable:
                self.appendLog(
                    level: "warning",
                    message: L10n.t(
                        "log.region_lock.group_lookup_unavailable",
                        language: self.uiLanguage,
                        args: [scope.group]))
            }
        }
        guard !revoked.isEmpty else { return }
        await effects.performCleanup(revoked)
    }

    /// 协同修正（次要4）：清连延后入列口（回放计划内的组由清连判定转入延后范围）。
    /// 协同复验（次要建议2）：范围封顶，超限丢弃最旧条目并记 warning（防异常形态下
    /// 无界增长——正常形态下延后范围＝组数量级，远低于上限）。
    static let regionLockDeferredCleanupScopeLimit = 128

    func regionLockDeferCleanupScope(_ scope: FailoverForcedCleanupScope) {
        if self.regionLockDeferredCleanupScopes.count >= Self.regionLockDeferredCleanupScopeLimit {
            self.regionLockDeferredCleanupScopes.removeFirst()
            self.appendLog(
                level: "warning",
                message: self.tr(
                    "log.region_lock.deferred_cleanup_overflow",
                    Self.regionLockDeferredCleanupScopeLimit))
        }
        self.regionLockDeferredCleanupScopes.append(scope)
    }

    /// 协同修正（次要4）：回放确认轮收尾执行延后的清连判定（按确认后的最终 now 判
    /// 撤销）；会话代次已变（确认后中途重载）则丢弃——旧范围的撤销判定对新内核不作
    /// 数（宁可漏关不误关）。任务句柄留存供测试收束。
    func regionLockRunDeferredCleanupAfterReplayConfirmation() {
        let scopes = self.regionLockDeferredCleanupScopes
        guard !scopes.isEmpty else { return }
        self.regionLockDeferredCleanupScopes = []
        let generation = self.proxySelectionSessionGeneration
        let effects = self.regionLockEffectsOverride ?? self.regionLockLiveEffects()
        self.regionLockDeferredCleanupTask = Task { [weak self, effects] in
            guard let self, self.proxySelectionSessionGeneration == generation else { return }
            await self.regionLockCleanupIfRevoked(scopes, effects: effects)
        }
    }

    /// 件F 清理范围：锁定组＋受限分支（当前与上一次的 replacements／D20 收窄分支）。
    static func regionLockCleanupGroups(
        current: RegionRestrictionNote?, previous: RegionRestrictionNote?) -> [String]
    {
        var names: [String] = []
        for note in [current, previous].compactMap(\.self) {
            names.append(note.lockedGroup)
            names.append(contentsOf: note.replacements.compactMap(\.branchName))
            names.append(contentsOf: note.generalGroups.compactMap(\.narrowedBranchName))
        }
        var seen: Set<String> = []
        return names.filter { seen.insert($0).inserted }
    }

    /// 偏离节点连接清理：按 chains 精确（连接链上出现被撤销节点名即关闭，
    /// 宁可漏关不误关——不关经其他节点的连接）。
    func regionLockCleanupDriftConnections(nodeNames: [String]) async {
        guard !nodeNames.isEmpty, let client = self.regionLockLocalControllerClientOrNil() else { return }
        let controllerAtStart = self.controller
        let snapshot: ConnectionRoutesSnapshot
        do {
            snapshot = try await client.request(.connections(interval: nil))
        } catch {
            return
        }
        guard self.controller == controllerAtStart else { return }
        let names = Set(nodeNames)
        let ids = snapshot.connections
            .filter { route in
                guard route.type != "Inner" else { return false }
                return !route.chains.filter { names.contains($0) }.isEmpty
            }
            .map(\.id)
        guard !ids.isEmpty else { return }
        let failures = await Self.closeConnections(ids, using: client)
        if failures > 0 {
            self.appendLog(
                level: "warning",
                message: self.tr("log.connection.close_partial_failure", failures, ids.count))
        } else {
            self.appendLog(
                level: "info",
                message: self.tr("log.region_lock.drift_connections_closed", ids.count))
        }
    }

    // MARK: 探测启动（目标装配＋环境摘要）

    private func regionLockStartProbe(
        reason: RegionLockProbeReason, effects: RegionLockEffects) async -> [RegionLockEvent]
    {
        guard let configID = self.manualSelectionConfigID,
              let policy = self.regionLockPolicyStore.policy(configID: configID),
              policy.enabled, !policy.group.isEmpty,
              let active = self.regionLockControl.activeProbe
        else { return [] }
        let generation = active.generation
        // v1.5 件L L2.3c2 评审 I1：过滤身份取自本轮探测登记（事件级绑定）——非手动轮
        // （偏离重测／周期／启动等）identities 恒 nil＝整组，不会被单节点请求收窄。
        let identityFilter = active.identities
        let context = self.regionLockCatalogContext()
        let providers = context.map {
            RegionProviderContentLoader.load(
                yaml: $0.yaml, workingDirectory: $0.workingDirectory, language: self.uiLanguage)
        } ?? [:]
        let catalog = context.map {
            RegionCandidateResolver.resolve(
                configID: configID, yaml: $0.yaml, providers: providers, language: self.uiLanguage)
        } ?? RegionCandidateCatalog.empty()
        let targets = RegionLockProbeTargetCollector.collect(
            option: policy.option,
            catalog: catalog,
            portHints: self.regionAdmissionStore.portHints(configID: configID, group: policy.group),
            identities: identityFilter)
        let environmentSample = self.regionLockProbeEnvironmentSample()
        let environment = environmentSample.summary
        // r19 D36③ 真机更正：轮首判直连等价的 proxy-server 通道片段（轮可证 ⇒ 该
        // 集合内片段当时全部直连等价）→ 轮收尾复采样收口的受监名单；轮不可证时
        // 无收口必要（节点已全按 environmentUnequivalent 归未知，无证据可保护）。
        let watchedFragments = environment == nil ? [] : environmentSample.dnsFragmentStrips
            .compactMap { strip -> String? in
                guard RegionProbeDNSChannel(rawValue: strip.channel)?.isProxyServerChannel == true else {
                    return nil
                }
                return strip.fragmentName
            }
        let request = RegionLockProbeRequest(
            nodes: targets,
            expectedCountry: policy.country,
            environment: environment,
            binary: self.workingDirectoryManager.managedMihomoBinaryURL,
            ipv6Enabled: policy.probeIPv6,
            // C1（复验）：主核 -d 目录＝geodata 供给源（与内核同目录约定）。
            geodataDirectory: context?.workingDirectory)
        // r19 D36：节点服务器全为 IP 字面量时无需 DNS，摘要留痕。
        if Self.regionLockAllNodeServersAreIPLiterals(request.nodes) {
            self.appendLog(level: "info", message: self.tr("log.region_lock.probe_nodes_ip_only"))
        }
        // r19 B39④：本轮重试序号（发轮时刻的阶梯计数；证据轮／手动轮清零后恒 0）。
        let retryOrdinal = self.regionLockState.zeroEvidenceRetryCount
        self.regionLockProbeTask = Task { [weak self, effects] in
            let probeStartedAt = Date()
            let result = await effects.probe(request, generation)
            let duration = Date().timeIntervalSince(probeStartedAt)
            guard let self else { return }
            // r19 D36③ 真机更正：轮收尾复采样收口（先封口再留痕——摘要与落账用
            // 封口后的结果；作废／取消轮跳过封口）。
            let sealedResult = await self.regionLockSealProbeRound(
                result, watchedFragments: watchedFragments, generation: generation, effects: effects)
            self.regionLockLogProbeStartupDiagnostics(sealedResult.startupDiagnostics)
            self.regionLockLogProbeSummary(
                result: sealedResult, duration: duration, retryOrdinal: retryOrdinal)
            // r19 B39③：存在未知节点时保留脱敏后的探测核 warning／error 行（仅最近一轮）。
            Self.regionLockPersistProbeCoreLog(
                outcomes: sealedResult.outcomes,
                lines: sealedResult.probeCoreLogLines,
                to: self.workingDirectoryManager.logsDirectoryURL)
            await self.regionLockHandle(
                .probeSettled(generation: generation, result: sealedResult),
                effects: effects)
            // B41 双保险：过期收尾走 reducer 作废分支不清进度——收尾后仍无在途
            // 探测时显式清空，避免「核验中 6/6」残留。
            if self.regionLockControl.activeProbe == nil, self.regionLockState.progress != nil {
                self.regionLockState.progress = nil
                self.regionLockLinkGraphModelCache = nil
            }
        }
        return []
    }

    /// 探测进度回投（生产效果内经 AsyncStream 转回主线程）。M2：@Published 不逐节点
    /// 发布（高频数据纪律）——只在终值（completed == total）、新轮（total 变化）或
    /// 距上次发布推进 ≥25 个节点时发布。
    func regionLockNoteProbeProgress(generation: Int, completed: Int, total: Int) {
        // B41：终值回投可能晚于 probeSettled 收尾（独立任务）——无在途探测即丢弃；
        // 且只受理与在途探测同代次的事件——收尾后新一轮已开始时，旧代次终值不得污染新轮。
        guard self.regionLockControl.activeProbe?.generation == generation, total > 0 else { return }
        if let current = self.regionLockState.progress,
           current.total == total,
           completed != total,
           completed - current.completed < Self.regionLockProgressPublishStride
        {
            return
        }
        self.regionLockState.progress = RegionLockProgress(completed: completed, total: total)
        // v1.5 件L L2.3c2 评审 I3：进度变化失效整页模型缓存（目录缓存不动，重建零合成）。
        self.regionLockLinkGraphModelCache = nil
    }

    /// 进度发布步长（M2 节流）。
    static let regionLockProgressPublishStride = 25

    // MARK: 轮收尾复采样收口（r19 D36③ 真机更正）

    /// 轮收尾复采样收口：受监片段（轮首判直连等价的 proxy-server 通道剥离登记）
    /// 所在分组按复采样的 now 重判；任一不再直连等价，或复采样失败（控制器不可达
    /// 等）→ 本轮全部节点结果改 unknown（environmentUnequivalent），不据此放行任何
    /// 节点，并留痕（warning，只含片段名，不含地址值）。无受监片段＝无需收口
    /// （不发起复采样）。作废／取消轮不封口（复采样无意义，且取消中的控制器请求
    /// 只会产出误导性的「复采样失败」留痕）——结果由 probeSettled 的代次守卫按既有
    /// 作废路径丢弃。复采样经效果边界注入（生产 live／测试计数替身）。
    private func regionLockSealProbeRound(
        _ result: RegionExitProbeRunResult,
        watchedFragments: [String],
        generation: Int,
        effects: RegionLockEffects) async -> RegionExitProbeRunResult
    {
        // 对照进度回投的代次绑定守卫（B41）：任务已取消或代次已过（activeProbe 为
        // nil 或已换新代）即跳过封口。
        guard !Task.isCancelled, self.regionLockControl.activeProbe?.generation == generation,
              !watchedFragments.isEmpty else { return result }
        let endSnapshot = await effects.resampleProxySnapshot()
        let verdict = RegionProbeDNSRoundSeal.verify(
            watchedFragments: watchedFragments, endSnapshot: endSnapshot)
        guard !verdict.isStable else { return result }
        if let changedFragment = verdict.changedFragment {
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.probe_dns_selection_changed", changedFragment))
        } else {
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.probe_dns_resample_failed"))
        }
        return RegionProbeDNSRoundSeal.invalidate(result)
    }

    /// 轮收尾复采样：经本机控制器读取 /proxies 装配快照（控制器会话不经系统代理，
    /// 见 MihomoAPIService.makeSession）；不可达等失败返回 nil＝按不可证处置。
    private func regionLockResampleProxySnapshot() async -> RegionProbeProxySnapshot? {
        guard let client = try? self.regionLockLocalControllerClient(),
              let response: ProxyGroupsResponse = try? await client.request(.proxies) else { return nil }
        return RegionProbeProxySnapshot.from(response: response)
    }

    // MARK: 周期排程

    private func scheduleRegionLockCheck(at date: Date) {
        self.regionLockScheduledCheckTask?.cancel()
        let interval = max(0, date.timeIntervalSince(self.currentDateApproximate()))
        self.regionLockScheduledCheckTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.regionLockHandle(.periodicDue)
        }
    }

    private func cancelRegionLockScheduledCheck() {
        self.regionLockScheduledCheckTask?.cancel()
        self.regionLockScheduledCheckTask = nil
    }

    private func currentDateApproximate() -> Date {
        Date()
    }

    // MARK: 世界快照装配

    func regionLockWorld(now: Date, includeEnableCandidateCounts: Bool = false) -> RegionLockWorld {
        let configID = self.manualSelectionConfigID
        let policy = configID.flatMap { self.regionLockPolicyStore.policy(configID: $0) }
        var evidence = RegionLockWorld.Evidence()
        var originalOptions: [String] = []
        var optionCandidateCounts: [String: Int?] = [:]
        var enableOptionCandidateCounts: [String: [String: Int?]] = [:]
        let runningNote = self.confirmedRunningLaunchForCurrentSource?.launch.regionLockMapping
        let catalog = self.regionLockCurrentCatalog()

        if let configID, let policy, policy.enabled, !policy.group.isEmpty {
            let records = self.regionAdmissionStore.records(configID: configID, group: policy.group)
            evidence.hasEvidence = !records.isEmpty
            let validQualified: Set<String> = switch self.regionAdmissionStore.admissionView(
                configID: configID,
                group: policy.group,
                expectedCountry: policy.country,
                policyFingerprint: policy.judgmentFingerprint,
                now: now)
            {
            case let .loaded(view):
                view.qualifiedIdentities
            case .noRecords, .damaged:
                []
            }
            for record in records where record.policyFingerprint == policy.judgmentFingerprint {
                if validQualified.contains(record.identity) {
                    evidence.qualified += 1
                    if let country = record.country {
                        evidence.measuredCountries.insert(country.uppercased())
                    }
                }
                switch record.status {
                case .qualified:
                    evidence.previouslyQualifiedIdentities.insert(record.identity)
                case .unqualified:
                    // I3：不合格计为不可用；「此前合格的身份落到别国」的偏离由
                    // runtime.drifts（settle 时刻以落账前快照判定）承载。
                    evidence.unavailable += 1
                    if let country = record.country {
                        evidence.measuredCountries.insert(country.uppercased())
                    }
                case .unknown:
                    evidence.unknown += 1
                case .notApplicable:
                    break
                }
            }
            if let runningNote {
                originalOptions = runningNote.originalOptions
            } else if let catalog, policy.enabled, let info = catalog.groups[policy.group] {
                originalOptions = info.members.map(\.displayName)
            }
            if let catalog {
                for option in originalOptions {
                    optionCandidateCounts[option] = RegionLockProbeTargetCollector.candidateCount(
                        option: option, catalog: catalog)
                }
            }
        }

        // v1.5 件L L2.3c1 评审 M2：启用空池复核事实——未启用时按 select 组装配
        // 成员候选数（目录不可解析为空，handleEnable 按不可判定拒绝）。
        if includeEnableCandidateCounts, let catalog {
            for (name, info) in catalog.groups
                where RegionCandidateResolver.normalizedGroupType(info.type) == "select"
            {
                var counts: [String: Int?] = [:]
                for member in info.members {
                    counts[member.displayName] = RegionLockProbeTargetCollector.candidateCount(
                        option: member.displayName, catalog: catalog)
                }
                enableOptionCandidateCounts[name] = counts
            }
        }

        return RegionLockWorld(
            configID: configID,
            policy: policy,
            evidence: evidence,
            isRemoteTarget: self.isRemoteTarget,
            isRemoteOnly: self.isRemoteOnly,
            isCoreRunning: self.processManager.isRunning,
            runningNote: runningNote,
            originalOptions: originalOptions,
            optionCandidateCounts: optionCandidateCounts,
            enableOptionCandidateCounts: enableOptionCandidateCounts,
            now: now,
            submitSequence: self.configSubmitSequence)
    }

    // MARK: 候选目录与环境摘要采集

    /// 候选目录上下文（地区锁定收尾之前的原始组图，否则首次拒绝后再也发现不了新节点）。
    func regionLockCatalogContext() -> RegionLockCatalogContext? {
        guard !self.isRemoteTarget, let configPath = self.configService.selectedConfig?.path,
              let launch = try? self.prepareCoreLaunchConfigUpToRegionLock(configPath: configPath),
              let content = try? String(contentsOfFile: launch.path, encoding: .utf8)
        else { return nil }
        let workingDirectory = launch.workingDirectory
            ?? MihomoProcessManager.resolveWorkingDirectoryURL(configPath: configPath)
        return RegionLockCatalogContext(yaml: content, workingDirectory: workingDirectory)
    }

    func regionLockCurrentCatalog() -> RegionCandidateCatalog? {
        guard let configID = self.manualSelectionConfigID,
              let context = self.regionLockCatalogContext()
        else { return nil }
        let providers = RegionProviderContentLoader.load(
            yaml: context.yaml, workingDirectory: context.workingDirectory, language: self.uiLanguage)
        let catalog = RegionCandidateResolver.resolve(
            configID: configID, yaml: context.yaml, providers: providers, language: self.uiLanguage)
        self.logRegionLockCatalogIssues(catalog.issues, configID: configID)
        return catalog
    }

    /// 候选目录 issues 留痕（warning 级）：检出问题不静默——提供者内容不可得等如实
    /// 进日志；同一配置同一组 issues 只记一次（与上次相同则不记），issues 清空即复位。
    private func logRegionLockCatalogIssues(_ issues: [String], configID: String) {
        guard !issues.isEmpty else {
            self.regionLockLastLoggedCatalogIssues = nil
            return
        }
        let signature = configID + "｜" + issues.joined(separator: "｜")
        if self.regionLockLastLoggedCatalogIssues == signature { return }
        self.regionLockLastLoggedCatalogIssues = signature
        self.appendLog(
            level: "warning",
            message: self.tr("log.region_lock.catalog_issues", issues.joined(separator: "；")))
    }

    /// 主核有效运行配置（当前 CoreLaunchConfig.path 指向的产物内容）→ 环境摘要；
    /// 采不成（无法摘要的字段形态、企业代理节点缺失等）即 nil＝等价性不可证。
    func regionLockProbeEnvironmentSummary() -> RegionProbeEnvironmentSummary? {
        self.regionLockProbeEnvironmentSample().summary
    }

    /// 环境采样（纯读，无副作用）：取运行产物内容→采样；取不到内容＝产物不可读。
    /// 启用前检查只用本版本，不改写运行态、不记日志。r19 D36：从 /proxies 轮询数据
    /// 带上代理快照（分组选中项与成员表，归一化直连等价判定用）。
    func regionLockEnvironmentSample() -> RegionLockEnvironmentSample {
        guard let content = self.regionLockRunningProductContent() else {
            return RegionLockEnvironmentSample(summary: nil, failure: .productUnreadable)
        }
        let corpInjected = self.confirmedRunningLaunchForCurrentSource?.launch.isCorpInjected ?? false
        return RegionLockEnvironmentSampler.sample(
            yaml: content,
            corpProxyNodeName: CorpProxyInjector.proxyName,
            corpProxyExpected: corpInjected,
            proxySnapshot: RegionProbeProxySnapshot.from(proxyGroups: self.proxyGroups))
    }

    /// 环境采样（带不可证原因）：先纯读采样，失败时如实把字段级原因写进运行态（状态区
    /// 阻断提示行消费）并记 WARNING 日志（同一原因只记一次，成功即复位）；r19 D36：
    /// 剥离的 DNS 出口片段按 info 留痕（只含通道名与片段名，同一集合只记一次）。
    func regionLockProbeEnvironmentSample() -> RegionLockEnvironmentSample {
        let sample = self.regionLockEnvironmentSample()
        self.regionLockState.environmentUnequivalenceReason = sample.failure
        self.logRegionLockDNSFragmentStrips(sample.dnsFragmentStrips)
        guard let failure = sample.failure else {
            self.regionLockLastLoggedEnvironmentFailure = nil
            return sample
        }
        if self.regionLockLastLoggedEnvironmentFailure != failure {
            self.regionLockLastLoggedEnvironmentFailure = failure
            self.appendLog(
                level: "warning",
                message: self.tr(
                    "log.region_lock.environment_unprovable",
                    failure.reasonText(t: { key, args in L10n.t(key, language: self.uiLanguage, args: args) })))
        }
        return sample
    }

    /// r19 D36②：剥离登记 info 留痕（只含通道名与片段名，不含地址值；同一集合只记
    /// 一次，无剥离即复位）。
    private func logRegionLockDNSFragmentStrips(_ strips: [RegionProbeDNSFragmentStrip]) {
        guard !strips.isEmpty else {
            self.regionLockLastLoggedDNSFragmentStrips = nil
            return
        }
        let signature = strips.map { "\($0.channel)#\($0.fragmentName)" }.sorted().joined(separator: "、")
        guard self.regionLockLastLoggedDNSFragmentStrips != signature else { return }
        self.regionLockLastLoggedDNSFragmentStrips = signature
        self.appendLog(
            level: "info",
            message: self.tr("log.region_lock.probe_dns_fragment_stripped", signature))
    }

    /// r19 B39④：探测每轮一条摘要（出站网卡或「未绑定」／节点数／合格／不合格／
    /// 未知按原因分列／耗时／重试序号）。
    private func regionLockLogProbeSummary(
        result: RegionExitProbeRunResult,
        duration: TimeInterval,
        retryOrdinal: Int)
    {
        let message = Self.regionLockProbeSummaryMessage(
            interfaceName: result.egressInterfaceName,
            outcomes: result.outcomes,
            duration: duration,
            retryOrdinal: retryOrdinal,
            t: { key, args in L10n.t(key, language: self.uiLanguage, args: args) })
        self.appendLog(level: "info", message: message)
    }

    /// 节点核验启动类诊断留痕（l4-probe-dns）：预检失败记 WARNING（含内核 -t 的
    /// level=error 行，让下次失败时日志里能直接看到内核的拒绝原因），合成配置剔除的
    /// rule-set: 策略键数与缺失的 geodata 记 info（不静默）；同一诊断内容只记一次
    /// （M1：错误行剥离内核时间戳后比对），无诊断即复位（与环境不可证同一口径）。
    /// 节点级结果不受影响（仍按 startupFailed 归未知）。
    func regionLockLogProbeStartupDiagnostics(_ diagnostics: RegionProbeStartupDiagnostics?) {
        guard let diagnostics, !diagnostics.isEmpty else {
            self.regionLockLastLoggedProbeStartupDiagnostic = nil
            return
        }
        guard self.regionLockLastLoggedProbeStartupDiagnostic != diagnostics.logDeduplicationSignature
        else { return }
        self.regionLockLastLoggedProbeStartupDiagnostic = diagnostics.logDeduplicationSignature
        if !diagnostics.preflightCoreErrorLines.isEmpty {
            self.appendLog(
                level: "warning",
                message: self.tr(
                    "log.region_lock.probe_preflight_failed",
                    diagnostics.preflightCoreErrorLines.joined(separator: "；")))
        }
        if diagnostics.droppedRuleSetPolicyKeyCount > 0 {
            self.appendLog(
                level: "info",
                message: self.tr(
                    "log.region_lock.probe_ruleset_policy_dropped",
                    diagnostics.droppedRuleSetPolicyKeyCount))
        }
        if !diagnostics.missingGeodataFileNames.isEmpty {
            self.appendLog(
                level: "info",
                message: self.tr(
                    "log.region_lock.probe_geodata_missing",
                    diagnostics.missingGeodataFileNames.joined(separator: "、")))
        }
    }

    /// 当前运行产物内容（有确认运行记录用记录内容；否则退回选中配置原文）。
    func regionLockRunningProductContent() -> String? {
        if let confirmed = self.confirmedRunningLaunchForCurrentSource {
            if let content = confirmed.content { return content }
            return try? String(contentsOfFile: confirmed.launch.path, encoding: .utf8)
        }
        guard let path = self.configService.selectedConfig?.path else { return nil }
        return try? String(contentsOfFile: path, encoding: .utf8)
    }

    // MARK: 生产效果装配

    func regionLockLiveEffects() -> RegionLockEffects {
        var effects = RegionLockEffects(
            synthesize: { [weak self] in
                guard let self, let configPath = self.configService.selectedConfig?.path else {
                    throw RegionLockApplicationError.productUnreadable("")
                }
                return try self.prepareCoreLaunchConfig(configPath: configPath)
            },
            runningProductContent: { [weak self] in
                self?.regionLockRunningProductContent()
            },
            submit: { [weak self] launch in
                guard let self else { return .failed(reason: "model unavailable") }
                do {
                    let client = try self.regionLockLocalControllerClient()
                    let outcome = try await self.submitCoreLaunchConfig(launch, client: client)
                    switch outcome {
                    case .applied:
                        return .submitted
                    case let .unverified(reason):
                        // 结果不明：读回能证实即按成功，否则按失败交由状态机处置。
                        return .failed(reason: reason)
                    }
                } catch is CancellationError {
                    return .superseded
                } catch {
                    if Self.isControllerUnreachable(error) {
                        return .unreachable(reason: error.localizedDescription)
                    }
                    return .failed(reason: error.localizedDescription)
                }
            },
            readback: { [weak self] expectations in
                guard let self, !expectations.isEmpty else { return .consistent }
                do {
                    let client = try self.regionLockLocalControllerClient()
                    for expectation in expectations {
                        let detail: ProxyGroup = try await client.request(.proxyDetail(name: expectation.group))
                        guard detail.all == expectation.expectedAll else {
                            return .inconsistent(detail: "\(expectation.group) members")
                        }
                        // 协同修正（次要3）：本代回放计划内的组只核对成员——合成→提交窗口
                        // 内账本改选＋首份快照抢先时，回放 PUT 会改 now，now 的核对交给
                        // 回放确认轮（避免误入保护未确认）。
                        if let expectedNow = expectation.expectedNow, detail.now != expectedNow,
                           !self.isKernelGroupInCurrentRegionLockReplayPlan(expectation.group)
                        {
                            return .inconsistent(detail: "\(expectation.group) selection")
                        }
                    }
                    return .consistent
                } catch is CancellationError {
                    return .unreachable(reason: "cancelled")
                } catch {
                    if Self.isControllerUnreachable(error) {
                        return .unreachable(reason: error.localizedDescription)
                    }
                    return .inconsistent(detail: error.localizedDescription)
                }
            },
            probe: { [weak self] request, generation in
                guard let self else {
                    return RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
                }
                // 进度回投：runner 的 onProgress 是 @Sendable，经 AsyncStream 转回主线程；
                // 元素携带本轮代次（B41：收尾后旧代次终值不得污染新轮进度）。
                let (stream, continuation) = AsyncStream<(Int, Int, Int)>.makeStream()
                let progressTask = Task { @MainActor [weak self] in
                    for await (progressGeneration, completed, total) in stream {
                        self?.regionLockNoteProbeProgress(
                            generation: progressGeneration, completed: completed, total: total)
                    }
                }
                defer {
                    continuation.finish()
                    progressTask.cancel()
                }
                return await self.regionExitProbing.run(request) { completed, total in
                    continuation.yield((generation, completed, total))
                }
            },
            prepareCleanupScopes: { [weak self] groups in
                await self?.prepareForcedCleanupScopes(groups: groups) ?? []
            },
            performCleanup: { [weak self] scopes in
                await self?.performForcedFailoverCleanup(scopes)
            },
            closeDriftConnections: { [weak self] nodeNames in
                await self?.regionLockCleanupDriftConnections(nodeNames: nodeNames)
            },
            postRegionLockNotice: { title, body in
                await ProxyGuardNotifier.postRegionLockNotice(title: title, body: body)
            },
            retractRegionLockNotice: {
                await ProxyGuardNotifier.retractRegionLockNotice()
            },
            groupSelection: { [weak self] group in
                guard let self else { return .unavailable }
                do {
                    let client = try self.regionLockLocalControllerClient()
                    let detail: ProxyGroup = try await client.request(.proxyDetail(name: group))
                    // now 缺失按已撤销处理（与旧口径一致：不等于快照即清）。
                    return .selection(detail.now ?? "")
                } catch let error as APIError {
                    // 明确 404＝组不在列表（按已撤销处理）；其余按传输错误跳过。
                    if case let .statusCode(code, _) = error, code == 404 { return .missing }
                    return .unavailable
                } catch {
                    return .unavailable
                }
            },
            now: { Date() })
        // D36③ 修正批：轮收尾复采样（生产 live 实现；效果边界注入）。
        effects.resampleProxySnapshot = { [weak self] in
            await self?.regionLockResampleProxySnapshot()
        }
        return effects
    }

    /// 控制器失联判定（连接类网络错误；超时按结果不明由读回兜底，此处不细分）。
    static func isControllerUnreachable(_ error: Error) -> Bool {
        guard let urlError = error as? URLError else { return false }
        switch urlError.code {
        case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet,
             .dnsLookupFailed, .timedOut:
            return true
        default:
            return false
        }
    }

    /// 本机上下文控制器客户端：预览远程期间 apiClient 已指向远端，提交／读回一律
    /// 用只属于本机的控制器（件M 先例 localControllerBeforePreview）。
    func regionLockLocalControllerClient() throws -> MihomoAPIService {
        if self.isRemoteTarget {
            if self.processManager.isRunning, let local = self.localControllerBeforePreview {
                return MihomoAPIService(controller: local.address, secret: local.secret)
            }
            throw RegionLockControllerUnavailableError()
        }
        return try self.clientOrThrow()
    }

    private func regionLockLocalControllerClientOrNil() -> MihomoAPIService? {
        try? self.regionLockLocalControllerClient()
    }
}

/// 候选目录上下文（原始组图＋工作目录）。
struct RegionLockCatalogContext {
    let yaml: String
    let workingDirectory: URL?
}

/// 控制器不可用（预览远程且本机内核未运行等）。
struct RegionLockControllerUnavailableError: Error, LocalizedError {
    var errorDescription: String? {
        "Local controller unavailable for region-lock verification."
    }
}

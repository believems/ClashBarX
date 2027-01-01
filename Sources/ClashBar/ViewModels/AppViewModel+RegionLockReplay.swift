import Foundation

// v1.5 件L L2.3b（CORE_UPGRADE_SPEC :333/:335）：启动后回放手选＋受限分支名称映射表消费。
// 受限产物关闭了内核选择缓存（store-selected=false），内核不再替用户记住手动选择——
// 每次内核就绪／配置重载／回滚后（会话代次推进），取得首份分组快照先按手选账本回放
// 来源为 user 的记录，再建立选择基线，然后才允许代理守护、首次外部改选识别等自动流程
// 读取该快照。回放经统一选择写入口下发（origin＝.recovery：不新建 user、不改既有
// user，沿用 0.7 的在途登记与身份／代次核对）。回放轮发出的 PUT 会改变内核状态，
// 本轮快照不作基线（否则回放结果会被误识别为外部改选），下一份快照读回确认后再建。
//
// 回滚（件B 事务恢复）路径结论（单测 RegionLockReplayTests.testTransactionPath…钉住）：
// teardownManagedCoreOnce 不调用 clearProxyPresentation、不推进选择会话代次，事务的
// 选择恢复由 restoreProxySelectionSnapshotIfDrifted 承担（停核前以内核组名取快照、
// 新核就绪后经统一写入口以 origin＝.recovery 恢复，不写任何手选账本）；因此事务路径
// 会话代次未变且已回放 → 不再触发回放。唤醒路径同理：内核进程未曾退出时无
// clearProxyPresentation、无配置提交，代次未变即不回放（单测
// testSameGenerationSnapshotsDoNotReplayAgain 证明）。
//
// 「重载输入代次早于账本最新记录」的判定口径（评审 I4，时钟无关）：运行产物登记时
// （recordRunningLaunch）快照账本 user 记录的修订号（RunningLaunchConfig.
// manualSelectionRevisions，键＝账本原组名键）＝本次运行输入消费的账本代次；回放时
// 账本修订号晚于快照（或快照无该组而账本有）即判「输入早于账本」→ 延后一组、保留
// 内核默认选择，下一份快照重试（:333「待下一轮快照重试」——延后重试轮按当前账本
// 回放，不丢手选；不再使用墙钟比较，跨进程时钟偏移不影响判定）。
//
// 映射表（r16）：受限产物合成时随 RegionRestrictionNote 带出完整「受限组名 → 原组名」
// 映射（nameMapping 字段，L2.3b 增：applyRenames 后全量导出，覆盖受限分支、共享副本、
// D20 收窄分支与受限树内部换名子组），面板展示、通知文案、代理守护的改选范围与手选
// 账本（含外部改选识别与固定 pin 的落账）都以原组名为键，经映射表解析后再与内核通信；
// 无法解析的条目按原名处理（未收窄、已解除锁定）或跳过并记日志。
// 运行中的产物经 RunningLaunchStore.runningLaunch 取得；当前运行产物没有映射（nil）
// 即视为未启用地区锁定，本文件所有逻辑原样退化为既有行为。

/// 受限组名（内核名）↔ 原组名双向解析表。
/// 存储方向为「受限组名 → 原组名」（单射）：同名原组被受限分支与共享副本同时使用时
/// （如锁定选项同时被通用组引用），正向「原组名 → 受限组名」是一对多、单值字典必丢
/// 一侧，反向则完整；正向解析经反转成多值候选、再按目标组当前成员消歧。
/// 提取规则：优先消费 note.nameMapping（合成器全量导出，含受限树内部换名子组）；
/// nameMapping 为空时兜底从 replacements（restricted＝锁定选项的 AI 受限分支、
/// sharedCopy＝锁定组兄弟成员的按代换名副本）与 generalGroups（narrowed＝D20 原组整组
/// 换名）推导——兜底不含受限树内部子组（正式链路始终由合成器全量导出）。
/// 锁定组自身不换名（成员换名）；removed／resolvableViaProvider 与未收窄的组按原名。
struct RegionLockNameMapping: Equatable, Sendable {
    /// 受限组名（内核名） → 原组名（完整反查，供界面显示与账本键）。
    let kernelToOriginal: [String: String]
    /// 原组名 → 全部受限组名（反转多值，供正向解析消歧；候选按稳定字典序）。
    let originalToKernels: [String: [String]]

    /// 从受限产物映射说明提取；note 为 nil 或无可映射条目时返回 nil
    /// （当前运行产物没有映射＝未启用地区锁定）。
    static func from(_ note: RegionRestrictionNote?) -> RegionLockNameMapping? {
        guard let note else { return nil }
        var kernelToOriginal: [String: String] = [:]
        // 优先：合成器全量导出的完整映射（受限组名 → 原组名）。
        for (kernel, original) in note.nameMapping {
            kernelToOriginal[kernel] = original
        }
        // 兜底：旧形态（nameMapping 为空）从 replacements／generalGroups 反向推导。
        for replacement in note.replacements {
            if let branchName = replacement.branchName {
                kernelToOriginal[branchName] = replacement.originalGroup
            }
        }
        for status in note.generalGroups where status.narrowed {
            if let branchName = status.narrowedBranchName {
                kernelToOriginal[branchName] = status.group
            }
        }
        guard !kernelToOriginal.isEmpty else { return nil }
        var originalToKernels: [String: [String]] = [:]
        for (kernel, original) in kernelToOriginal {
            originalToKernels[original, default: []].append(kernel)
        }
        for key in originalToKernels.keys {
            originalToKernels[key]?.sort()
        }
        return RegionLockNameMapping(kernelToOriginal: kernelToOriginal, originalToKernels: originalToKernels)
    }

    /// 原组名 → 内核受限组名。members 提供时按目标组当前成员消歧（同名原组映射到
    /// 受限分支与共享副本两个受限名时，取属于该组当前成员的那个；原始名本身在成员内
    /// 时按原名——锁定期以内核名落账的遗留条目）。无消歧命中回退首个候选（稳定序）。
    /// 未映射按原名（该组未被收窄或已解除锁定）。
    func kernelName(_ original: String, members: [String]? = nil) -> String {
        let candidates = self.originalToKernels[original] ?? [original]
        if let members {
            if let hit = candidates.first(where: { members.contains($0) }) {
                return hit
            }
            if members.contains(original) {
                return original
            }
        }
        return candidates.first ?? original
    }

    /// 原组名 → 全部内核候选（同名双映射时都在列；供记录重键等多值消费）。
    func kernelNames(_ original: String) -> [String] {
        self.originalToKernels[original] ?? [original]
    }

    /// 内核受限组名 → 原组名（界面与通知显示、账本键；未映射按内核名显示）。
    func originalName(_ kernel: String) -> String {
        self.kernelToOriginal[kernel] ?? kernel
    }
}

@MainActor
extension AppViewModel {
    // MARK: - 映射表消费

    /// 当前运行产物的名称映射：无映射（未启用／已解除锁定／纯远程）时为 nil，
    /// 全部按原名处理。运行产物变化（recordRunningLaunch／clearRunningLaunch）即重新取。
    var regionLockNameMapping: RegionLockNameMapping? {
        guard !self.isRemoteTarget else { return nil }
        return RegionLockNameMapping.from(self.runningLaunch?.launch.regionLockMapping)
    }

    /// 原组名 → 内核名（组与目标通用；members 提供时按目标组当前成员消歧；未映射按原名）。
    func regionLockKernelName(_ original: String, members: [String]? = nil) -> String {
        self.regionLockNameMapping?.kernelName(original, members: members) ?? original
    }

    /// 原组名 → 全部内核候选（多值消费：记录重键等）。
    func regionLockKernelNames(_ original: String) -> [String] {
        self.regionLockNameMapping?.kernelNames(original) ?? [original]
    }

    /// 内核名 → 原组名（界面与通知显示；未映射按内核名）。
    func regionLockDisplayName(_ kernel: String) -> String {
        self.regionLockNameMapping?.originalName(kernel) ?? kernel
    }

    /// 账本记录查询（地区锁定期间账本以原组名为键）：按传入名反查原组名优先、
    /// 传入名兜底（外部识别在锁定期以内核组名落账的遗留条目仍可查到）。
    func manualRecord(forGroup group: String) -> ManualSelectionRecord? {
        guard let configID = self.manualSelectionConfigID else { return nil }
        let records = self.manualSelectionStore.records(configID: configID)
        return records[self.regionLockDisplayName(group)] ?? records[group]
    }

    /// YAML default-selected 以原组名／原成员名为键——供 D10 外部改选识别按内核组名
    /// 消费前经映射解析；无映射时原样返回。评审 M5：键按当前快照存在性消歧、值按
    /// 组当前成员消歧（与目标解析同口径——同名双映射取存在于组图的那一个实例）。
    func regionLockAdaptedDefaultSelectedForDetector(
        _ defaults: [String: String], current: [String: ManualSelectionGroupBaseline]) -> [String: String]
    {
        guard self.regionLockNameMapping != nil else { return defaults }
        var adapted: [String: String] = [:]
        for (group, declared) in defaults {
            let candidates = self.regionLockKernelNames(group)
            let kernelGroup = candidates.first { current[$0] != nil } ?? candidates.first ?? group
            adapted[kernelGroup] = self.regionLockKernelName(
                declared, members: current[kernelGroup]?.members)
        }
        return adapted
    }

    /// 协同修正（次要6）：被压平子组 → 宿主分支（原组名键；无映射／未压平为空）。
    /// D20「手选目标为子组」时该子组整树压平进收窄分支，其账本记录已由宿主分支承载。
    var regionLockFlattenedSubGroups: [String: String] {
        self.runningLaunch?.launch.regionLockMapping?.flattenedSubGroups ?? [:]
    }

    // MARK: - 回放状态机（代次判据、回放轮／确认轮／延后重试轮）

    /// 本代次回放尚未确认（回放任务在途或待确认组非空）：代理守护本轮不得改选任何组。
    /// 协同修正（重要2 持久化）：解除后的原名回放轮同样封禁（映射已失效，须按持久化
    /// 标记判据）。
    var isRegionLockReplayConfirmationPending: Bool {
        let postUnlockPending = self.manualSelectionConfigID.map {
            self.regionLockPolicyStore.isPostUnlockReplayPending(configID: $0)
        } ?? false
        return (self.regionLockNameMapping != nil || postUnlockPending)
            && (self.regionLockReplayTaskInFlight || !self.regionLockReplayPendingConfirmations.isEmpty)
    }

    /// 协同修正（次要3／次要4共用）：内核组是否在本代回放计划内（待确认命中或延后
    /// 集合的内核候选命中）——计划内的组产物读回只核成员（now 交给回放确认轮）、
    /// 强制清连延后到确认轮之后判撤销。
    func isKernelGroupInCurrentRegionLockReplayPlan(_ kernelGroup: String) -> Bool {
        if self.regionLockReplayPendingConfirmations[kernelGroup] != nil { return true }
        if !self.regionLockReplayDeferredGroups.isEmpty {
            for original in self.regionLockReplayDeferredGroups
                where self.regionLockKernelNames(original).contains(kernelGroup)
            {
                return true
            }
        }
        return false
    }

    /// 快照消费的回放阶段（consumeProxyGroupsSnapshot 在既有消费之前调用）。
    enum RegionLockReplaySnapshotStage: Equatable {
        /// 正常消费（无映射／本代次已回放并确认、无延后组）。
        case normal
        /// 触发轮、延后重试轮或回放任务在途：本快照被回放占用——不识别固定与外部改选、
        /// 不建基线、首检提示延后（快照仍转投件F：回放换选后按开关清旧连接与既有行为一致）。
        case replayOccupied
        /// 确认轮：待确认组已逐组读回比对，基线从本快照重建（previous 为 nil，
        /// 外部改选识别天然不触发），下一份快照起恢复正常消费。
        case confirmedBaselineOnly
    }

    /// 回放轮组条目：账本原组名（标记与通知键）＋ 内核组名／目标（通信键）。
    private struct RegionLockReplayEntry {
        let originalGroup: String
        let kernelGroup: String
        let kernelTarget: String
    }

    func regionLockReplayStageForSnapshot(
        current: [String: ManualSelectionGroupBaseline],
        configID: String?) -> RegionLockReplaySnapshotStage
    {
        guard self.regionLockNameMapping != nil else {
            // 协同修正（重要2 持久化）：解除后待回放——标记随策略状态文件持久化（停核
            // 解除、跨重启均可见），按原名回放一轮（无映射时内核名即原名），复用回放轮／
            // 确认轮机制与 .recovery 来源；回放收束（确认完成或整轮跳过）后清除并落盘。
            // 锁期 store-selected=false 关闭了内核选择缓存，解除重载后锁期内的手选
            // 不回放会静默丢失（设计稿 :331「保留原手选」）。
            if let configID, self.regionLockPolicyStore.isPostUnlockReplayPending(configID: configID) {
                if self.regionLockReplayTaskInFlight { return .replayOccupied }
                if !self.regionLockReplayPendingConfirmations.isEmpty {
                    self.confirmRegionLockReplayRound(current: current)
                    self.regionLockPolicyStore.clearPostUnlockReplayPending(configID: configID)
                    return .confirmedBaselineOnly
                }
                if self.beginPostUnlockRegionLockReplayRound(current: current, configID: configID) {
                    return .replayOccupied
                }
                self.regionLockPolicyStore.clearPostUnlockReplayPending(configID: configID)
            }
            // 评审 M2：映射失效（解除锁定／产物不含映射／纯远程）时清零回放痕迹
            // （「未恢复」标记与连续失败计数不跨锁定期残留），幂等无副作用。
            self.resetRegionLockReplayStateForInactiveMapping()
            return .normal
        }
        if let configID, self.regionLockPolicyStore.isPostUnlockReplayPending(configID: configID) {
            // 协同修正（重要2 持久化）：解除后未及回放又重新进入锁定期——映射回放已
            // 覆盖手选恢复，持久化标记一并清除（落盘）。
            self.regionLockPolicyStore.clearPostUnlockReplayPending(configID: configID)
        }
        let generation = self.proxySelectionSessionGeneration
        if self.regionLockReplayedSessionGeneration != generation {
            // 触发判据＝本次快照所属的会话代次尚未回放过：就绪（启动／自启／重启——
            // startCore 与 launchCore 在登记运行产物前推进）、重载（统一提交点）与
            // 切配置（clearProxyPresentation）都推进代次；唤醒不推进（内核进程未曾
            // 退出）→ 不回放。整轮跳过（无记录／损坏）同样记为已回放。
            self.regionLockReplayedSessionGeneration = generation
            // 新代次先清旧轮残留（会话切换通常已清；staleController 自愈复位代次标记后
            // 的下一份快照在此兜底，避免旧轮在途标记滞留卡住守护闸）。
            self.cancelRegionLockReplayForSessionChange()
            if self.beginRegionLockReplayRound(current: current, configID: configID) {
                return .replayOccupied
            }
            return .normal
        }
        if self.regionLockReplayTaskInFlight { return .replayOccupied }
        if !self.regionLockReplayPendingConfirmations.isEmpty {
            self.confirmRegionLockReplayRound(current: current)
            // 评审 I4：延后组在确认后的本份快照直接重试（:333「待下一轮快照重试」）。
            if self.beginDeferredRegionLockReplayRound(current: current, configID: configID) {
                return .replayOccupied
            }
            return .confirmedBaselineOnly
        }
        if !self.regionLockReplayDeferredGroups.isEmpty {
            // 触发轮全部延后（无 PUT）或前一轮确认后未及重试：本份快照重试延后组。
            if self.beginDeferredRegionLockReplayRound(current: current, configID: configID) {
                return .replayOccupied
            }
        }
        return .normal
    }

    /// 组条目解析（触发轮与延后重试轮共用）：同名原组映射到多个受限名（受限分支＋
    /// 共享副本）时逐候选取「目标仍在该组当前成员内」的那个；组不在快照返回 nil
    /// （组缺失），候选在而目标不在返回 nil 且经 caller 记目标缺失日志。
    private func regionLockReplayEntry(
        forGroup group: String,
        record: ManualSelectionRecord,
        current: [String: ManualSelectionGroupBaseline]) -> RegionLockReplayEntry?
    {
        let kernelCandidates = self.regionLockKernelNames(group).filter { current[$0] != nil }
        guard !kernelCandidates.isEmpty else { return nil }
        return kernelCandidates.compactMap { kernelGroup -> RegionLockReplayEntry? in
            let members = current[kernelGroup]?.members ?? []
            let kernelTarget = self.regionLockKernelName(record.target, members: members)
            guard members.contains(kernelTarget) else { return nil }
            return RegionLockReplayEntry(
                originalGroup: group, kernelGroup: kernelGroup, kernelTarget: kernelTarget)
        }.first
    }

    /// 组缺失／目标缺失的跳过日志（触发轮与延后重试轮共用；组在快照＝目标缺失）。
    /// 协同修正（次要6）：组或目标为被压平子组时判定「已由宿主分支承载」——静默跳过，
    /// 不记误导性跳过日志（D20 手选目标为子组时子组整树已并入宿主收窄分支，其选择
    /// 无法也无需独立回放）。
    private func logRegionLockReplaySkip(
        group: String,
        record: ManualSelectionRecord?,
        current: [String: ManualSelectionGroupBaseline])
    {
        if self.regionLockFlattenedSubGroups[group] != nil { return }
        if let target = record?.target, self.regionLockFlattenedSubGroups[target] != nil { return }
        let hasKernelGroup = self.regionLockKernelNames(group).contains { current[$0] != nil }
        let key = hasKernelGroup ? "log.region_lock.replay_target_missing" : "log.region_lock.replay_group_missing"
        self.appendLog(level: "info", message: self.tr(key, group))
    }

    /// 协同修正（重要2）：解除后按原名回放一轮（无映射时内核名即原名）。复用触发轮
    /// 的账本口径（来源 user）与回放任务机制（.recovery 不记账、目标须在该组当前
    /// 成员内）；账本损坏整轮跳过并告警一次；纯远程不回放。无修订比较——解除重载
    /// 输入即最新账本，无「输入早于账本」的歧义。
    private func beginPostUnlockRegionLockReplayRound(
        current: [String: ManualSelectionGroupBaseline],
        configID: String?) -> Bool
    {
        guard let configID, !self.isRemoteTarget else { return false }
        if self.manualSelectionStore.isLedgerCorrupted {
            if !self.regionLockReplayLedgerCorruptionAlerted {
                self.regionLockReplayLedgerCorruptionAlerted = true
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.replay_ledger_corrupted"))
            }
            return false
        }
        let records = self.manualSelectionStore.records(configID: configID)
        var plan: [RegionLockReplayEntry] = []
        for (group, record) in records.sorted(by: { $0.key < $1.key }) where record.origin == .user {
            guard let members = current[group]?.members, members.contains(record.target) else {
                self.logRegionLockReplaySkip(group: group, record: record, current: current)
                continue
            }
            plan.append(RegionLockReplayEntry(
                originalGroup: group, kernelGroup: group, kernelTarget: record.target))
        }
        return self.spawnRegionLockReplayTask(plan: plan)
    }

    /// 触发轮：按手选账本（来源 user）逐组解析并下发回放。返回 false＝本轮无需占用
    /// 快照（无记录／全部延后——正常消费照旧）。目标须在该组当前成员内才回放（组外
    /// 目标由内核成员约束拒绝，此处直接跳过）；已被准入剔除的手选目标跳过并记日志
    /// （不含节点地址）；纯远程不回放；账本损坏时整轮跳过并告警一次，不修复不重建。
    /// 评审 I4：账本修订晚于运行输入快照（或快照无该组而账本有）→ 延后一组、
    /// 保留内核默认选择，下一份快照重试（不丢手选）。
    private func beginRegionLockReplayRound(
        current: [String: ManualSelectionGroupBaseline],
        configID: String?) -> Bool
    {
        if self.manualSelectionStore.isLedgerCorrupted {
            if !self.regionLockReplayLedgerCorruptionAlerted {
                self.regionLockReplayLedgerCorruptionAlerted = true
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.replay_ledger_corrupted"))
            }
            return false
        }
        guard let configID, !self.isRemoteTarget else { return false }
        let records = self.manualSelectionStore.records(configID: configID)
        let inputRevisions = self.runningLaunch?.manualSelectionRevisions ?? [:]
        var plan: [RegionLockReplayEntry] = []
        for (group, record) in records.sorted(by: { $0.key < $1.key }) where record.origin == .user {
            // 评审 I4（时钟无关）：账本修订晚于本次运行输入快照 → 输入早于账本——
            // 延后一组，下一份快照重试（:333），不在本代放弃。
            if let inputRevision = inputRevisions[group] {
                if record.revision > inputRevision {
                    self.regionLockReplayDeferredGroups.insert(group)
                    self.appendLog(
                        level: "info",
                        message: self.tr("log.region_lock.replay_deferred_record", group))
                    continue
                }
            } else {
                // 快照无该组而账本有：记录晚于本次运行输入（合成后才写入）。
                self.regionLockReplayDeferredGroups.insert(group)
                self.appendLog(
                    level: "info",
                    message: self.tr("log.region_lock.replay_deferred_record", group))
                continue
            }
            guard let entry = self.regionLockReplayEntry(forGroup: group, record: record, current: current) else {
                self.logRegionLockReplaySkip(group: group, record: record, current: current)
                continue
            }
            plan.append(entry)
        }
        return self.spawnRegionLockReplayTask(plan: plan)
    }

    /// 延后重试轮（评审 I4）：上一轮因「账本修订晚于运行输入」延后的组，在下一份
    /// 快照按当前账本与快照重试——输入代次不再阻拦（重试的目的正是把更新后的意图
    /// 回放，:333「待下一轮快照重试」）。记录已不存在（取消保持）或组／目标缺失则
    /// 记日志后放弃该组。
    private func beginDeferredRegionLockReplayRound(
        current: [String: ManualSelectionGroupBaseline],
        configID: String?) -> Bool
    {
        guard let configID else {
            self.regionLockReplayDeferredGroups.removeAll()
            return false
        }
        let records = self.manualSelectionStore.records(configID: configID)
        var plan: [RegionLockReplayEntry] = []
        for group in self.regionLockReplayDeferredGroups.sorted() {
            guard let record = records[group], record.origin == .user else {
                self.regionLockReplayDeferredGroups.remove(group)
                continue
            }
            guard let entry = self.regionLockReplayEntry(forGroup: group, record: record, current: current) else {
                self.logRegionLockReplaySkip(group: group, record: record, current: current)
                self.regionLockReplayDeferredGroups.remove(group)
                continue
            }
            plan.append(entry)
        }
        self.regionLockReplayDeferredGroups.removeAll()
        return self.spawnRegionLockReplayTask(plan: plan)
    }

    /// 生成回放任务（触发轮与延后重试轮共用）：plan 为空不占用快照。
    private func spawnRegionLockReplayTask(plan: [RegionLockReplayEntry]) -> Bool {
        guard !plan.isEmpty else { return false }
        let roundID = UUID()
        self.regionLockReplayRoundID = roundID
        self.regionLockReplayPendingConfirmations = Dictionary(
            uniqueKeysWithValues: plan.map { ($0.kernelGroup, $0.kernelTarget) })
        self.regionLockReplayTaskInFlight = true
        self.appendLog(level: "info", message: self.tr("log.region_lock.replay_round_started", plan.count))
        self.regionLockReplayTask = Task { [weak self] in
            await self?.runRegionLockReplayRound(plan: plan, roundID: roundID)
        }
        return true
    }

    /// 逐组经统一选择写入口下发（origin＝.recovery：不记账；在途互斥与身份／代次核对
    /// 由写入口承担）。请求失败不立即定失败：待确认组保留期望目标，由下一份快照读回
    /// 判定（证实不一致才标「选择未恢复」）。控制器身份变化（staleController，事务停核
    /// 重启等未推进代次的路径）时中止本轮并复位代次标记，待下一份快照重新触发。
    private func runRegionLockReplayRound(plan: [RegionLockReplayEntry], roundID: UUID) async {
        defer {
            if self.regionLockReplayRoundID == roundID {
                self.regionLockReplayTaskInFlight = false
            }
        }
        for entry in plan {
            guard !Task.isCancelled, self.regionLockReplayRoundID == roundID else { return }
            do {
                let result = try await self.performProxySelection(
                    group: entry.kernelGroup,
                    target: entry.kernelTarget,
                    origin: .recovery)
                switch result {
                case .confirmed:
                    self.appendLog(
                        level: "info",
                        message: self.tr("log.region_lock.replay_group_restored", entry.originalGroup))
                case let .diverged(actual):
                    self.appendLog(
                        level: "warning",
                        message: self.tr(
                            "log.region_lock.replay_group_diverged", entry.originalGroup, actual))
                }
            } catch ProxySelectionError.staleController {
                if self.regionLockReplayRoundID == roundID {
                    // 评审 M4：中止即收尾在途标记（defer 按轮标识核对，复位移后不重复置否），
                    // 复位代次标记待下一份快照重新触发。
                    self.regionLockReplayRoundID = UUID()
                    self.regionLockReplayTaskInFlight = false
                    self.regionLockReplayPendingConfirmations = [:]
                    self.regionLockReplayedSessionGeneration = self.proxySelectionSessionGeneration - 1
                }
                return
            } catch {
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.replay_group_request_failed", entry.originalGroup))
            }
        }
    }

    /// 确认轮：逐组读回比对——目标一致清除「未恢复」标记并清零连续失败计数；不一致
    /// （含请求失败后的读回）标「选择未恢复」并累计连续失败；同一组连续两次回放失败
    /// 纳入通知中心汇总提示（同标识符相互替换不堆叠）。评审 M1：连续失败按轮次
    /// 累计——同轮内同名原组的多个受限分支（双映射）各失败一次只计一次。回放失败
    /// 不改变锁定状态（本批不触碰锁定状态，仅作标记与提示）。
    private func confirmRegionLockReplayRound(current: [String: ManualSelectionGroupBaseline]) {
        let pending = self.regionLockReplayPendingConfirmations
        var failedOriginals: Set<String> = []
        for (kernelGroup, expectedTarget) in pending.sorted(by: { $0.key < $1.key }) {
            let originalGroup = self.regionLockDisplayName(kernelGroup)
            let actual = current[kernelGroup]?.now?.trimmedNonEmpty
            if actual == expectedTarget {
                self.regionLockSelectionNotRestored.remove(originalGroup)
                self.regionLockReplayConsecutiveFailures[originalGroup] = nil
                self.appendLog(
                    level: "info",
                    message: self.tr("log.region_lock.replay_group_confirmed", originalGroup))
            } else {
                self.regionLockSelectionNotRestored.insert(originalGroup)
                failedOriginals.insert(originalGroup)
                self.appendLog(
                    level: "warning",
                    message: self.tr(
                        "log.region_lock.replay_group_failed", originalGroup, actual ?? self.tr("ui.common.na")))
            }
        }
        self.regionLockReplayPendingConfirmations = [:]
        // 协同修正（次要4）：确认轮收尾执行延后的清连判定（回放确认后按最终 now 判定；
        // 若确认后随即发起延后重试轮，重试计划内的组会被清连判定重新延后，不误关）。
        self.regionLockRunDeferredCleanupAfterReplayConfirmation()
        for original in failedOriginals {
            self.regionLockReplayConsecutiveFailures[original, default: 0] += 1
        }
        let repeated = failedOriginals
            .filter { (self.regionLockReplayConsecutiveFailures[$0] ?? 0) >= 2 }
            .map { self.regionLockDisplayName($0) }
            .sorted()
        guard !repeated.isEmpty else { return }
        self.postRegionLockReplayUnrestoredNotice(
            title: self.tr("app.regionlock.notifier.replay_failed.title"),
            body: self.tr("app.regionlock.notifier.replay_failed.body", repeated.joined(separator: ", ")))
    }

    /// 会话代次切换时取消在途回放（旧代次的回放对旧内核发出，结果不再作数），延后组
    /// 清空（新代次重新判定输入与账本的新旧关系）；「未恢复」标记与连续失败计数
    /// 跨轮保留（按原组名键，待下一轮确认或清除）。
    /// 协同修正（次要4）：延后清连范围一并作废——旧范围的撤销判定对新内核不作数。
    func cancelRegionLockReplayForSessionChange() {
        self.regionLockReplayTask?.cancel()
        self.regionLockReplayTask = nil
        self.regionLockReplayTaskInFlight = false
        self.regionLockReplayPendingConfirmations = [:]
        self.regionLockReplayDeferredGroups = []
        self.regionLockDeferredCleanupScopes = []
    }

    /// 评审 M2：映射失效（解除锁定／运行产物不含映射／纯远程）时清零回放痕迹——
    /// 「未恢复」标记与连续失败计数不跨锁定期残留（徽标随映射即刻消失）。
    /// 幂等：无残留时零副作用。
    func resetRegionLockReplayStateForInactiveMapping() {
        guard !self.regionLockReplayConsecutiveFailures.isEmpty
            || !self.regionLockSelectionNotRestored.isEmpty
            || !self.regionLockReplayPendingConfirmations.isEmpty
            || !self.regionLockReplayDeferredGroups.isEmpty
            || self.regionLockReplayTaskInFlight
        else { return }
        self.cancelRegionLockReplayForSessionChange()
        self.regionLockReplayConsecutiveFailures = [:]
        self.regionLockSelectionNotRestored = []
    }

    /// 回放未恢复汇总通知：生产走 ProxyGuardNotifier（同标识符相互替换不堆叠）；
    /// 测试经注入出口记录 identifier／title／body。
    func postRegionLockReplayUnrestoredNotice(title: String, body: String) {
        if let sink = self.regionLockReplayNoticeSink {
            sink(regionLockReplayUnrestoredNotificationIdentifier, title, body)
        } else {
            Task {
                await ProxyGuardNotifier.postRegionLockReplayUnrestored(title: title, body: body)
            }
        }
    }
}

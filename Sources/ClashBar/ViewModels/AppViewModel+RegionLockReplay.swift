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
// 「重载输入代次早于账本最新记录」的判定口径：仓库没有账本修订与重载输入的严格关联
// 字段（账本只有 revision／recordedAt，会话只有代次），无法严格判定，采用可证明的
// 保守口径——会话代次推进时刻早于该记录修订时刻（recordedAt）即跳过该组、保留内核
// 默认选择，待下一轮回放重试（合成链读账本发生在会话推进之前，窗口内新写的记录必然
// 晚于本次输入，跳过是保守正确的）。
//
// 映射表（r16）：受限产物合成时随 RegionRestrictionNote 带出「原组名 → 受限组名」，
// 面板展示、通知文案、代理守护的改选范围与手选账本都以原组名为键，经映射表解析后
// 再与内核通信；无法解析的条目按原名处理（未收窄、已解除锁定）或跳过并记日志。
// 运行中的产物经 RunningLaunchStore.runningLaunch 取得；当前运行产物没有映射（nil）
// 即视为未启用地区锁定，本文件所有逻辑原样退化为既有行为。

/// 原组名 ↔ 受限组名（内核名）双向解析表。
/// 提取规则（覆盖 AI 受限分支与 D20 通用收窄分支）：
/// - replacements 中带受限组名的条目：kind＝restricted（锁定选项的 AI 受限分支）与
///   sharedCopy（锁定组兄弟成员的按代换名副本）——originalGroup → branchName；
/// - generalGroups 中 narrowed 且带 narrowedBranchName 的条目（D20 原组整组换名）；
/// - 锁定组自身不换名（成员换名）；removed／resolvableViaProvider 与未收窄的组按原名。
struct RegionLockNameMapping: Equatable, Sendable {
    /// 原组名 → 内核受限组名。
    let forward: [String: String]
    /// 内核受限组名 → 原组名（反查，供界面与通知显示）。
    let reverse: [String: String]

    /// 从受限产物映射说明提取；note 为 nil 或无可映射条目时返回 nil
    /// （当前运行产物没有映射＝未启用地区锁定）。
    static func from(_ note: RegionRestrictionNote?) -> RegionLockNameMapping? {
        guard let note else { return nil }
        var forward: [String: String] = [:]
        for replacement in note.replacements where replacement.branchName != nil {
            forward[replacement.originalGroup] = replacement.branchName
        }
        for status in note.generalGroups where status.narrowed {
            if let branchName = status.narrowedBranchName {
                forward[status.group] = branchName
            }
        }
        guard !forward.isEmpty else { return nil }
        let reverse = Dictionary(uniqueKeysWithValues: forward.map { ($0.value, $0.key) })
        return RegionLockNameMapping(forward: forward, reverse: reverse)
    }

    /// 原组名 → 内核受限组名（组名与目标名通用；未映射按原名——该组未被收窄或已解除锁定）。
    func kernelName(_ original: String) -> String {
        self.forward[original] ?? original
    }

    /// 内核受限组名 → 原组名（界面与通知显示；未映射按内核名显示）。
    func originalName(_ kernel: String) -> String {
        self.reverse[kernel] ?? kernel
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

    /// 原组名 → 内核名（组与目标通用；未映射按原名）。
    func regionLockKernelName(_ original: String) -> String {
        self.regionLockNameMapping?.kernelName(original) ?? original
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

    // MARK: - 回放状态机（代次判据、回放轮／确认轮）

    /// 本代次回放尚未确认（回放任务在途或待确认组非空）：代理守护本轮不得改选任何组。
    var isRegionLockReplayConfirmationPending: Bool {
        self.regionLockNameMapping != nil
            && (self.regionLockReplayTaskInFlight || !self.regionLockReplayPendingConfirmations.isEmpty)
    }

    /// 快照消费的回放阶段（consumeProxyGroupsSnapshot 在既有消费之前调用）。
    enum RegionLockReplaySnapshotStage: Equatable {
        /// 正常消费（无映射／本代次已回放并确认）。
        case normal
        /// 触发轮或回放任务在途：本快照被回放占用——不识别固定与外部改选、不建基线、
        /// 首检提示延后（快照仍转投件F：回放换选后按开关清旧连接与既有行为一致）。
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
        guard self.regionLockNameMapping != nil else { return .normal }
        let generation = self.proxySelectionSessionGeneration
        if self.regionLockReplayedSessionGeneration != generation {
            // 触发判据＝本次快照所属的会话代次尚未回放过：就绪（启动／自启）、重载
            // （统一提交点）与切配置（clearProxyPresentation）都推进代次；唤醒不推进
            // （内核进程未曾退出）→ 不回放。整轮跳过（无记录／损坏）同样记为已回放。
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
            return .confirmedBaselineOnly
        }
        return .normal
    }

    /// 触发轮：按手选账本（来源 user）逐组解析并下发回放。返回 false＝本轮无需占用
    /// 快照（无映射外的正常消费照旧）。目标须在该组当前成员内才回放（组外目标由内核
    /// 成员约束拒绝，此处直接跳过）；已被准入剔除的手选目标跳过并记日志（不含节点地址）；
    /// 纯远程不回放；账本损坏时整轮跳过并告警一次，不修复不重建。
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
        let sessionChangedAt = self.proxySelectionSessionChangedAt
        var plan: [RegionLockReplayEntry] = []
        for (group, record) in records.sorted(by: { $0.key < $1.key }) where record.origin == .user {
            // 保守口径（见文件头）：记录晚于本代会话推进 → 该组跳过、保留内核默认选择。
            if let sessionChangedAt, record.recordedAt > sessionChangedAt {
                self.appendLog(
                    level: "info",
                    message: self.tr("log.region_lock.replay_stale_record", group))
                continue
            }
            let kernelGroup = self.regionLockKernelName(group)
            guard let baseline = current[kernelGroup] else {
                self.appendLog(
                    level: "info",
                    message: self.tr("log.region_lock.replay_group_missing", group))
                continue
            }
            let kernelTarget = self.regionLockKernelName(record.target)
            guard baseline.members.contains(kernelTarget) else {
                self.appendLog(
                    level: "info",
                    message: self.tr("log.region_lock.replay_target_missing", group))
                continue
            }
            plan.append(RegionLockReplayEntry(
                originalGroup: group, kernelGroup: kernelGroup, kernelTarget: kernelTarget))
        }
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
                    self.regionLockReplayRoundID = UUID()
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
    /// 纳入通知中心汇总提示（同标识符相互替换不堆叠）。回放失败不改变锁定状态
    /// （本批不触碰锁定状态，仅作标记与提示）。
    private func confirmRegionLockReplayRound(current: [String: ManualSelectionGroupBaseline]) {
        let pending = self.regionLockReplayPendingConfirmations
        var failedOriginals: [String] = []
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
                let count = (self.regionLockReplayConsecutiveFailures[originalGroup] ?? 0) + 1
                self.regionLockReplayConsecutiveFailures[originalGroup] = count
                failedOriginals.append(originalGroup)
                self.appendLog(
                    level: "warning",
                    message: self.tr(
                        "log.region_lock.replay_group_failed", originalGroup, actual ?? self.tr("ui.common.na")))
            }
        }
        self.regionLockReplayPendingConfirmations = [:]
        let repeated = failedOriginals
            .filter { (self.regionLockReplayConsecutiveFailures[$0] ?? 0) >= 2 }
            .map { self.regionLockDisplayName($0) }
            .sorted()
        guard !repeated.isEmpty else { return }
        self.postRegionLockReplayUnrestoredNotice(
            title: self.tr("app.regionlock.notifier.replay_failed.title"),
            body: self.tr("app.regionlock.notifier.replay_failed.body", repeated.joined(separator: ", ")))
    }

    /// 会话代次切换时取消在途回放（旧代次的回放对旧内核发出，结果不再作数）；
    /// 「未恢复」标记与连续失败计数跨轮保留（按原组名键，待下一轮确认或清除）。
    func cancelRegionLockReplayForSessionChange() {
        self.regionLockReplayTask?.cancel()
        self.regionLockReplayTask = nil
        self.regionLockReplayTaskInFlight = false
        self.regionLockReplayPendingConfirmations = [:]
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

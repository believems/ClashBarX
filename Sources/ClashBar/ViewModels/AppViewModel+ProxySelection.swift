import Foundation

// v1.5 件L L1（CORE_UPGRADE_SPEC r10）：统一选择写入口与手动选择恒定的状态接线。
// - `performProxySelection`：从 switchProxy 提取的可抛错、可读回的核心操作
//   （登记在途 → 下发 → 同代读回确认 → 清在途）；UI 包装保留交互反馈并调用它。
// - 外部改选识别：/proxies 快照按同代消费一次，非默认项记 user，回默认清除推断记录。
// - 首次迁移核对：候选 AI 分组首次出现且无组记录时代理页提示「保留／改选」。

/// 选择来源：user＝应用内选择；auto＝守护改选；recovery＝升级/重启/重载/进程事务恢复。
/// 恢复操作不新建 user、也不把既有 user 改成 auto。
enum ProxySelectionOrigin: Equatable, Sendable {
    case user
    case auto
    case recovery
}

/// 选择操作失败原因（错误文案由调用方按上下文本地化）。
enum ProxySelectionError: Error, Equatable {
    /// 内核升级事务进行中：返回忙，不静默丢弃。
    case busy
    /// 同组已有在途选择。
    case inFlight
    /// 远程目标不走本地账本。
    case remoteTarget
    /// 读回期间控制器已切换，结果不明。
    case staleController
}

enum ProxySelectionResult: Equatable, Sendable {
    /// 同代读回证实生效（超时路径只有在读回证实时才归为此档）。
    case confirmed
    /// PUT 被接受但内核保留其他选择（如 url-test/fallback 对死亡节点）：不记切换、保留原意图。
    case diverged(actual: String)
}

/// 代理页首次迁移核对提示条内容。
struct ManualSelectionFirstCheckPrompt: Equatable, Sendable {
    let group: String
    let currentSelection: String
}

@MainActor
extension AppViewModel {
    // MARK: - 统一选择写入口

    /// 可抛错、可读回的选择核心操作。成功路径登记在途 → PUT → 同代读回 → 清在途 → 记账；
    /// 失败、取消、超时（未经读回证实）均收束在途并保留原意图。
    /// transactionAuthority 仅事务内部恢复链使用（评审 I2：凭证与当前在途事务
    /// 一致且 origin 为恢复操作才放行升级互斥；普通调用方不传凭证，一律按忙拒绝；
    /// 非恢复 origin 即便凭证匹配也拒绝——旁路只服务恢复语义）。
    /// v1.5 件L L2.3b：地区锁定期间账本与界面以原组名／原目标名为键、与内核通信用
    /// 受限名——group／target 传内核名，账本记账键由映射表反查派生（未映射按内核名，
    /// 与原组名一致）。
    @discardableResult
    func performProxySelection(
        group: String,
        target: String,
        origin: ProxySelectionOrigin,
        transactionAuthority: CoreTransactionAuthority? = nil) async throws -> ProxySelectionResult
    {
        if self.isCoreUpgradeInFlight {
            guard origin == .recovery, let transactionAuthority,
                  transactionAuthority == self.coreTransactionAuthorityStore.current
            else {
                throw ProxySelectionError.busy
            }
        }
        if self.isRemoteTarget {
            throw ProxySelectionError.remoteTarget
        }

        let client = try self.clientOrThrow()
        let controllerAtStart = self.controller
        let configID = self.manualSelectionConfigID
        let sessionGeneration = self.proxySelectionSessionGeneration
        let requestID = UUID()
        let ledgerGroupKey = self.regionLockDisplayName(group)
        let previousRecord = configID.flatMap { self.manualSelectionStore.records(configID: $0)[ledgerGroupKey] }
        let previousNow = self.proxyGroups.first { $0.name == group }?.now

        if let configID {
            let entry = ManualSelectionInFlight(
                group: group,
                target: target,
                origin: originMapForLedger(origin),
                requestID: requestID,
                previousTarget: previousRecord?.target ?? previousNow,
                sessionGeneration: sessionGeneration,
                startedAt: Date())
            guard self.manualSelectionStore.registerInFlight(configID: configID, entry: entry) else {
                throw ProxySelectionError.inFlight
            }
        }
        defer {
            if let configID {
                self.manualSelectionStore.clearInFlight(configID: configID, group: group, requestID: requestID)
            }
        }

        do {
            try await client.requestNoResponse(.switchProxy(name: group, target: target))
        } catch let error as URLError where error.code == .timedOut {
            // 超时不代表内核拒绝了切换；只有同代新鲜读回证实后才记成功。
            guard let readBack = try? await self.readBackProxyGroup(
                group: group,
                client: client,
                controller: controllerAtStart),
                readBack.now == target
            else { throw error }
            self.finishProxySelection(
                configID: configID,
                group: group,
                target: target,
                readBackGroup: readBack,
                origin: origin)
            return .confirmed
        }

        let readBack = try await self.readBackProxyGroup(group: group, client: client, controller: controllerAtStart)
        guard let readBackGroup = readBack else {
            // 组在读回中消失（配置已变）：结果不明，保留原意图。
            throw ProxySelectionError.staleController
        }
        self.finishProxySelection(
            configID: configID,
            group: group,
            target: target,
            readBackGroup: readBackGroup,
            origin: origin)
        if readBackGroup.now == target {
            return .confirmed
        }
        return .diverged(actual: readBackGroup.now ?? target)
    }

    /// 下发后的同代读回：客户端与控制器任一变化即视为结果不明。
    private func readBackProxyGroup(
        group: String,
        client: MihomoAPIService,
        controller: String) async throws -> ProxyGroup?
    {
        let response: ProxyGroupsResponse = try await client.request(.proxies)
        guard client === self.apiClient, self.controller == controller else {
            throw ProxySelectionError.staleController
        }
        return response.proxies[group]
    }

    /// 读回后的收尾：确认生效才记账（恢复操作不记账），并把该组基线推进到读回值，
    /// 避免下一轮快照把本地写入误判为外部变化。v1.5 件L L2.3b：记账按账本键
    /// （原组名，目标同名反查），基线按内核组名推进（与快照组名对齐）。
    private func finishProxySelection(
        configID: String?,
        group: String,
        target: String,
        readBackGroup: ProxyGroup?,
        origin: ProxySelectionOrigin)
    {
        // v1.5 件O O4：改选确认（含守护自动改选）即路由变化，出口检测结果过期（仅静态提示）。
        self.noteExitRegionRouteInvalidation()
        if let configID, readBackGroup?.now == target {
            // v1.5 件L L2.3b：账本键（组与目标）由内核名经映射反查派生（未映射＝原名）。
            let ledgerGroup = self.regionLockDisplayName(group)
            let ledgerTarget = self.regionLockDisplayName(target)
            switch origin {
            case .user:
                self.manualSelectionStore.record(
                    configID: configID,
                    group: ledgerGroup,
                    target: ledgerTarget,
                    origin: .user,
                    inferred: false)
            case .auto:
                self.manualSelectionStore.record(
                    configID: configID,
                    group: ledgerGroup,
                    target: ledgerTarget,
                    origin: .auto,
                    inferred: false)
            case .recovery:
                break
            }
        }
        if let readBackGroup, var baseline = self.manualSelectionBaseline {
            baseline[group] = Self.groupBaseline(from: readBackGroup)
            self.manualSelectionBaseline = baseline
        }
    }

    // MARK: - 手选账本查询与操作

    /// 本地配置稳定 ID：配置文件规范化绝对路径——不同目录的同名配置隔离，
    /// 配置内容更新（同路径）不抹掉手选。
    var manualSelectionConfigID: String? {
        guard !self.isRemoteTarget, let url = self.configService.selectedConfig else { return nil }
        return url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    /// 该组是否被用户明确保持（user 来源记录）。v1.5 件L L2.3b：地区锁定期间账本以
    /// 原组名为键——传入内核组名或原组名都可命中（经映射反查）。
    func isManualGroupKept(_ group: String) -> Bool {
        self.manualRecord(forGroup: group)?.origin == .user
    }

    /// 组行右键「保持此选择」：按当前实际选择记 user（等于默认项也记）。
    /// v1.5 件L L2.3b：账本按原组名记账（组与目标经映射反查；未映射按传入名）。
    func keepManualSelection(group: String) {
        guard let configID = self.manualSelectionConfigID,
              let now = self.proxyGroups.first(where: { $0.name == group })?.now?.trimmedNonEmpty
        else { return }
        self.manualSelectionStore.record(
            configID: configID,
            group: self.regionLockDisplayName(group),
            target: self.regionLockDisplayName(now),
            origin: .user,
            inferred: false)
    }

    /// 组行右键「取消保持」（地区锁优先级由 L2 承接）。
    /// v1.5 件L L2.3b：按原组名键移除（传入内核组名或原组名都可命中）。
    func releaseManualSelection(group: String) {
        guard let configID = self.manualSelectionConfigID else { return }
        let ledgerGroup = self.regionLockDisplayName(group)
        self.manualSelectionStore.removeRecord(configID: configID, group: ledgerGroup)
        if ledgerGroup != group {
            self.manualSelectionStore.removeRecord(configID: configID, group: group)
        }
        self.manualSelectionDismissedFirstChecks.remove(group)
    }

    // MARK: - 代理页徽标

    enum ManualSelectionBadge: Equatable {
        /// 被保持且当前不可用（最新测速样本为 0）。
        case unavailableKept
        /// 手选目标已从成员中移除：记录目标缺失，不改选其他节点。
        case targetMissing
        /// v1.5 件L L2.3b：回放后选择未恢复（地区锁定期间连续读回不一致；仅映射
        /// 有效期间展示，回放失败不弹窗、不改变锁定状态）。
        case selectionNotRestored
    }

    /// 手选徽标（评审 M1）：先看目标是否仍在组内——不在（含成员清空的组，
    /// 订阅更新后常见）记「手选目标已移除」；在组内且是当前选择、最新测速为 0
    /// 记「不可用·已保持」。成员为空不压制徽标。
    /// v1.5 件L L2.3b：账本以原组名为键——按内核组名反查原组名再取记录，目标经
    /// 映射正向解析后比对成员；「选择未恢复」标记同样以原组名记。
    func manualSelectionBadge(for group: ProxyGroup) -> ManualSelectionBadge? {
        if self.regionLockNameMapping != nil,
           self.regionLockSelectionNotRestored.contains(self.regionLockDisplayName(group.name))
        {
            return .selectionNotRestored
        }
        guard let record = self.manualRecord(forGroup: group.name), record.origin == .user else { return nil }
        let kernelTarget = self.regionLockKernelName(record.target, members: group.all)
        if !group.all.contains(kernelTarget) {
            return .targetMissing
        }
        if group.now == kernelTarget,
           let latest = self.delaySamples(group: group.name, node: kernelTarget).last,
           latest == 0
        {
            return .unavailableKept
        }
        return nil
    }

    // MARK: - 首次迁移核对提示

    /// 提示条「保留」：确认当前选择记 user；「改选」：本会话隐藏提示条，
    /// 该组在产生组记录前仍暂停自动改选。v1.5 件L L2.3b：落账以原组名／原目标名
    /// 为键（经映射反查；提示条自身仍以内核组名为键，与快照组名一致）。
    func confirmManualSelectionFirstCheck(keep: Bool) {
        guard let prompt = self.manualSelectionFirstCheckPrompt else { return }
        if keep {
            if let configID = self.manualSelectionConfigID {
                self.manualSelectionStore.record(
                    configID: configID,
                    group: self.regionLockDisplayName(prompt.group),
                    target: self.regionLockDisplayName(prompt.currentSelection),
                    origin: .user,
                    inferred: false)
            }
        } else {
            self.manualSelectionDismissedFirstChecks.insert(prompt.group)
        }
        self.manualSelectionFirstCheckPrompt = nil
    }

    /// 待核对（提示条挂起或已按「改选」但仍无组记录）的组：守护不自动改选。
    /// v1.5 件L L2.3b 评审 I2：锁定期账本以原组名为键——按内核组名反查原组名后查
    /// 记录（集合本身仍存内核组名，与快照组名一致），否则该组恒在 pending、守护
    /// 永不自动改选。
    var manualSelectionPendingFirstCheckGroups: Set<String> {
        guard let configID = self.manualSelectionConfigID else { return [] }
        let records = self.manualSelectionStore.records(configID: configID)
        var pending: Set<String> = []
        if let prompt = self.manualSelectionFirstCheckPrompt {
            pending.insert(prompt.group)
        }
        for group in self.manualSelectionDismissedFirstChecks
            where records[self.regionLockDisplayName(group)] == nil
        {
            pending.insert(group)
        }
        return pending
    }

    private static func isAICandidateGroup(name: String, type: String?) -> Bool {
        guard ManualSelectionChangeDetector.isSelector(type) else { return false }
        // 最简识别（完整模式表留给地区锁定批次）：名称含「AI」或「国外AI」。
        let lower = name.lowercased()
        return lower.contains("ai") || name.contains("国外AI")
    }

    private func updateManualSelectionFirstCheckPrompt(
        current: [String: ManualSelectionGroupBaseline],
        configID: String?)
    {
        guard let configID else {
            if self.manualSelectionFirstCheckPrompt != nil {
                self.manualSelectionFirstCheckPrompt = nil
            }
            return
        }
        let records = self.manualSelectionStore.records(configID: configID)
        let inFlight = self.manualSelectionStore.inFlightGroups(
            configID: configID,
            sessionGeneration: self.proxySelectionSessionGeneration)

        var candidate: (group: String, selection: String)?
        for (name, baseline) in current.sorted(by: { $0.key < $1.key }) {
            // v1.5 件L L2.3b：账本以原组名为键——按内核组名反查原组名后查记录
            // （原组名键的既有记录不再误触发首检提示）。
            guard Self.isAICandidateGroup(name: name, type: baseline.type),
                  records[self.regionLockDisplayName(name)] == nil,
                  !inFlight.contains(name),
                  !self.manualSelectionDismissedFirstChecks.contains(name)
            else { continue }
            if let now = baseline.now?.trimmedNonEmpty {
                // 提示条键与快照组名一致（内核名）；文案显示原组名（设计稿 :335）。
                candidate = (name, self.regionLockDisplayName(now))
                break
            }
        }

        if let candidate {
            if self.manualSelectionFirstCheckPrompt?.group != candidate.group {
                self.manualSelectionFirstCheckPrompt = ManualSelectionFirstCheckPrompt(
                    group: candidate.group,
                    currentSelection: candidate.selection)
            }
        } else if self.manualSelectionFirstCheckPrompt != nil {
            self.manualSelectionFirstCheckPrompt = nil
        }
    }

    // MARK: - 快照消费（外部改选识别 + 固定自动组 + 首检提示）

    /// 以取数令牌消费一次 /proxies 快照：同令牌（含延迟 provider 补全的重复投递）
    /// 只消费一次；令牌回退（乱序响应）不消费。
    func consumeProxyGroupsSnapshot(_ response: ProxyGroupsResponse, fetchToken: Int) {
        guard fetchToken > self.manualSelectionLastConsumedFetchToken else { return }
        self.manualSelectionLastConsumedFetchToken = fetchToken

        let current = Self.groupBaselines(from: response)
        let configID = self.manualSelectionConfigID

        // v1.5 件L L2.3b：地区锁定回放轮／确认轮先于固定识别、外部改选识别、基线建立
        // 与首检提示消费本快照（设计稿 :333「先回放、再建立选择基线，然后才允许代理
        // 守护、首次外部改选识别等自动流程读取该快照」）；确认轮从本快照重建基线
        // （previous 为 nil，外部改选识别天然不触发），下一份快照起恢复正常消费。
        // 无映射（未启用／已解除锁定／纯远程）时零影响。
        switch self.regionLockReplayStageForSnapshot(current: current, configID: configID) {
        case .normal:
            break
        case .replayOccupied:
            self.consumeFailoverSnapshot(current: current, fetchToken: fetchToken)
            return
        case .confirmedBaselineOnly:
            self.manualSelectionBaseline = current
            self.consumeFailoverSnapshot(current: current, fetchToken: fetchToken)
            return
        }

        if let configID {
            // 自动组显式固定：固定值是手选证据（不覆盖已有显式 user）。
            // v1.5 件L L2.3b：账本以原组名为键——组与固定值经映射反查后落账。
            let pins = ManualSelectionChangeDetector.fixedAutoGroupPins(current)
            for (group, fixed) in pins.sorted(by: { $0.key < $1.key }) {
                self.manualSelectionStore.record(
                    configID: configID,
                    group: self.regionLockDisplayName(group),
                    target: self.regionLockDisplayName(fixed),
                    origin: .user,
                    inferred: true)
            }

            let inFlight = self.manualSelectionStore.inFlightGroups(
                configID: configID,
                sessionGeneration: self.proxySelectionSessionGeneration)
            let input = ManualSelectionChangeDetector.Input(
                previous: self.manualSelectionBaseline,
                current: current,
                inFlightGroups: inFlight,
                recoveryPeriod: self.isManualSelectionRecoveryPeriod,
                defaultSelected: self.regionLockAdaptedDefaultSelectedForDetector(
                    self.currentManualSelectionDefaults(), current: current))

            // v1.5 件L L2.3b：外部改选识别落账与「回默认清除」同样以原组名为键，
            // 日志与推断记录的目标显示原组名（设计稿 :335）。
            for change in ManualSelectionChangeDetector.externalChanges(input) {
                let ledgerGroup = self.regionLockDisplayName(change.group)
                if change.returnsToDefault {
                    self.manualSelectionStore.clearInferredRecord(configID: configID, group: ledgerGroup)
                    self.appendLog(
                        level: "info",
                        message: self.tr("app.manual_selection.external_reset", ledgerGroup))
                } else {
                    self.manualSelectionStore.record(
                        configID: configID,
                        group: ledgerGroup,
                        target: self.regionLockDisplayName(change.newSelection),
                        origin: .user,
                        inferred: true)
                    self.appendLog(
                        level: "info",
                        message: self.tr(
                            "app.manual_selection.external_detected",
                            ledgerGroup,
                            self.regionLockDisplayName(change.newSelection)))
                }
            }
        }

        self.updateManualSelectionFirstCheckPrompt(current: current, configID: configID)
        // v1.5 件L L2.3c1（D12）：候选一键开启提示随快照更新（组名签名变化才重算）。
        self.updateRegionLockCandidateSuggestion(currentGroupNames: Array(current.keys), configID: configID)
        self.manualSelectionBaseline = current
        // v1.5 件F：同一快照转投故障切换判定（令牌独立去重；第一次采样只建基线）。
        self.consumeFailoverSnapshot(current: current, fetchToken: fetchToken)
    }

    /// 恢复期（守护恢复进行中、本地会话恢复、内核操作/升级/引导进行中）：不识别外部改选。
    var isManualSelectionRecoveryPeriod: Bool {
        self.proxyGuardRecoveryInFlight
            || self.restoringLocalSession != nil
            || self.isCoreActionProcessing
            || self.isCoreUpgradeInFlight
            || self.isCoreBootstrapInFlight
    }

    /// /proxies 取数令牌（取数时递增，投递侧只消费单调递增的令牌）。
    func nextProxyGroupsFetchToken() -> Int {
        self.proxyGroupsFetchTokenSequence += 1
        return self.proxyGroupsFetchTokenSequence
    }

    /// 会话代次切换（切机、内核停止/重启/重载都会清空组快照）：旧代在途登记不作数，基线重建。
    func noteProxySelectionSessionChanged() {
        self.proxySelectionSessionGeneration += 1
        self.manualSelectionStore.dropStaleInFlight(sessionGeneration: self.proxySelectionSessionGeneration)
        self.manualSelectionBaseline = nil
        self.manualSelectionFirstCheckPrompt = nil
        // v1.5 件L L2.3b：旧代次的回放对旧内核发出，结果不再作数（在途回放取消，
        // 延后组清空——新代次重新判定输入与账本的新旧关系）。
        self.cancelRegionLockReplayForSessionChange()
        self.noteFailoverSessionChanged()
        // v1.5 件O O4：选择会话变化即路由变化，出口检测结果过期（仅静态提示）。
        self.noteExitRegionRouteInvalidation()
    }

    /// 选中配置的 default-selected 只读缓存（文件签名变化时重读）。
    private func currentManualSelectionDefaults() -> [String: String] {
        guard let url = self.configService.selectedConfig else { return [:] }
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        let signature = ConfigFileSignature(url: url)
        if path == self.manualSelectionDefaultsSourcePath,
           self.manualSelectionDefaultsSourceSignature == signature
        {
            return self.manualSelectionDefaultSelectedMap
        }
        guard let yaml = try? String(contentsOfFile: path, encoding: .utf8) else {
            self.manualSelectionDefaultSelectedMap = [:]
            self.manualSelectionDefaultsSourcePath = path
            self.manualSelectionDefaultsSourceSignature = signature
            return [:]
        }
        self.manualSelectionDefaultSelectedMap = ProxyGroupYAMLDefaults.defaultSelectedMap(yaml: yaml)
        self.manualSelectionDefaultsSourcePath = path
        self.manualSelectionDefaultsSourceSignature = signature
        return self.manualSelectionDefaultSelectedMap
    }

    static func groupBaseline(from group: ProxyGroup) -> ManualSelectionGroupBaseline {
        ManualSelectionGroupBaseline(
            now: group.now,
            members: group.all,
            type: group.type,
            fixed: group.fixed,
            delayHistory: group.delayHistory)
    }

    static func groupBaselines(from response: ProxyGroupsResponse) -> [String: ManualSelectionGroupBaseline] {
        var baselines: [String: ManualSelectionGroupBaseline] = [:]
        for (name, group) in response.proxies {
            baselines[name] = self.groupBaseline(from: group)
        }
        return baselines
    }
}

/// 账本在途来源只在 user/auto 之间取值（恢复操作也登记在途，但不写账本）。
private func originMapForLedger(_ origin: ProxySelectionOrigin) -> ManualSelectionOrigin {
    switch origin {
    case .user, .recovery:
        .user
    case .auto:
        .auto
    }
}

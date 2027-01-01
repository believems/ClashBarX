import Foundation

// v1.5 件L L2.3c1（CORE_UPGRADE_SPEC 件L L3/L5）：AI 出口地区锁定的界面消费层——
// 设置变化生效入口（产物字段重合成提交读回／探测周期字段仅写策略）、开启与改锁的
// 确认交互状态（取消零写入）、严格模式关闭确认、相位徽标与账号地区不一致等纯判定。
// 探测／合成／账本逻辑不在本批改动；编排执行沿用 AppViewModel+RegionLockOrchestration。

/// 锁定地区选项（原始目录名＋子树候选数；0＝空池不可新选，nil＝目录不可用无法判定）。
struct RegionLockRegionOption: Equatable, Sendable {
    let name: String
    let candidateCount: Int?

    var isEmptyPool: Bool {
        self.candidateCount == 0
    }
}

/// 改锁确认请求（D16：先显示旧目标和新目标，取消零写入；经确认后才调 changeRegionLock）。
struct RegionLockChangeRequest: Equatable, Sendable, Identifiable {
    let id: UUID
    let group: String
    let oldOption: String
    let oldCountry: String
    let newOption: String
    /// 建议国家码（地区名→国家码建议表；无匹配为空，必须手选）。
    let proposedCountry: String

    init(
        group: String,
        oldOption: String,
        oldCountry: String,
        newOption: String,
        proposedCountry: String)
    {
        self.id = UUID()
        self.group = group
        self.oldOption = oldOption
        self.oldCountry = oldCountry
        self.newOption = newOption
        self.proposedCountry = proposedCountry
    }
}

@MainActor
extension AppViewModel {
    // MARK: - 策略读取与设置变化生效

    /// 当前本地配置的策略记录（无记录／损坏／远程按未启用处理）。
    var regionLockPolicy: RegionLockPolicyRecord? {
        guard let configID = self.manualSelectionConfigID else { return nil }
        return self.regionLockPolicyStore.policy(configID: configID)
    }

    /// 设置变化生效判定：会改变受限产物的字段（粘性／同国收窄／空池阻断／排除组／
    /// 严格模式／IPv6 校验〔影响判定指纹〕／期望国家）须重合成并提交读回；
    /// 仅影响探测周期或本地比较的字段（频率／偏离处置／账号地区／首检标记）只写策略。
    static func regionLockSettingsRequireResynthesis(
        old: RegionLockPolicyRecord, new: RegionLockPolicyRecord) -> Bool
    {
        old.sticky != new.sticky
            || old.alignGeneralExit != new.alignGeneralExit
            || old.generalBlockWhenEmpty != new.generalBlockWhenEmpty
            || old.generalExcludedGroups != new.generalExcludedGroups
            || old.strict != new.strict
            || old.probeIPv6 != new.probeIPv6
            || old.country != new.country
    }

    /// 设置变化入口（系统页「AI 出口」各行写入）：意愿先行落盘，产物字段变化经编排
    /// 重合成提交读回（settingsChanged 事件）；组／选项变化不走本入口（启用走 enable、
    /// 改锁走 D16 确认后的 changeRegionLock）。远程目标不提供本地锁定写入口。
    func updateRegionLockSettings(_ mutate: (inout RegionLockPolicyRecord) -> Void) async {
        guard let configID = self.manualSelectionConfigID,
              let current = self.regionLockPolicyStore.policy(configID: configID),
              current.enabled, !current.group.isEmpty,
              !self.isRemoteTarget, !self.isRemoteOnly
        else { return }
        var updated = current
        mutate(&updated)
        updated.normalizeCountryCase()
        guard updated != current,
              updated.group == current.group, updated.option == current.option
        else { return }
        if Self.regionLockSettingsRequireResynthesis(old: current, new: updated) {
            await self.regionLockHandle(
                .settingsChanged(record: updated), effects: self.regionLockEffectsOverride)
        } else if !self.regionLockPolicyStore.replacePolicy(configID: configID, updated) {
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.policy_write_failed", updated.group))
        }
        self.regionLockPolicyRevision += 1
    }

    // MARK: - 开启确认（系统页开关与代理页一键开启共用）

    /// 打开开启确认弹层：默认组／地区／国家取候选发现；无匹配由用户手选。取消＝不开。
    func requestRegionLockEnable() {
        guard !self.isRemoteTarget, !self.isRemoteOnly,
              self.regionLockPolicy?.enabled != true
        else { return }
        self.regionLockEnableDraftSuggestion = self.detectRegionLockCandidates()
        self.isRegionLockEnableSheetVisible = true
    }

    /// 开启确认后才调编排启用入口（读回成功才标记生效由编排保证）。
    func confirmRegionLockEnable(group: String, option: String, country: String) {
        self.isRegionLockEnableSheetVisible = false
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !group.isEmpty, !option.isEmpty, !normalized.isEmpty else { return }
        // 开启即收掉候选提示条（不等下一份快照）。
        self.regionLockCandidateSuggestion = nil
        self.regionLockCandidateSignature = nil
        Task { await self.enableRegionLock(group: group, option: option, country: normalized) }
    }

    /// 取消开启：零写入。
    func cancelRegionLockEnable() {
        self.isRegionLockEnableSheetVisible = false
    }

    // MARK: - 改锁确认（D16）

    /// 发起改锁确认：新选项须在原始目录内且非空池；同目标无变化不弹。
    /// proposedCountry 供期望国家编辑入口传入草稿；缺省取国家码建议表（无匹配为空须手选）。
    func requestRegionLockChange(option: String, proposedCountry: String? = nil) {
        guard let policy = self.regionLockPolicy, policy.enabled, !policy.group.isEmpty,
              !self.isRemoteTarget, !self.isRemoteOnly
        else { return }
        let options = self.regionLockLockedRegionOptions()
        guard let target = options.first(where: { $0.name == option }), !target.isEmptyPool else { return }
        if option == policy.option {
            guard let proposedCountry,
                  proposedCountry.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() != policy.country
            else { return }
        }
        let country = proposedCountry ?? self.regionLockSuggestedCountry(for: option) ?? ""
        self.regionLockChangeRequest = RegionLockChangeRequest(
            group: policy.group,
            oldOption: policy.option,
            oldCountry: policy.country,
            newOption: option,
            proposedCountry: country)
    }

    /// 确认改锁：国家码非空才推进（无建议必须手选）；确认后调编排改锁入口。
    func confirmRegionLockChange(country: String) {
        guard let request = self.regionLockChangeRequest else { return }
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        self.regionLockChangeRequest = nil
        Task { await self.changeRegionLock(option: request.newOption, country: normalized) }
    }

    /// 取消改锁：零写入。
    func cancelRegionLockChange() {
        self.regionLockChangeRequest = nil
    }

    // MARK: - 严格模式（D17：关闭明确解除锁定）

    /// 严格模式开关写入：开启走设置入口；关闭须明确确认解除锁定——编排无「仅提醒」
    /// 形态（仅提醒不是锁定，设计稿 :283），关闭严格模式等同解除锁定，帮助文案已说明。
    func applyRegionLockStrictToggle(_ on: Bool) {
        if on {
            Task { await self.updateRegionLockSettings { $0.strict = true } }
        } else if self.confirmRegionLockStrictOff() {
            Task { await self.disableRegionLock() }
        }
    }

    /// 关闭严格模式确认（确认类弹窗沿用 runModalAlert 先例；测试注入探针）。
    func confirmRegionLockStrictOff() -> Bool {
        if let probe = self.regionLockStrictOffConfirmationProbe { return probe() }
        return self.runModalAlert(
            style: .warning,
            message: self.tr("ui.settings.region_lock_strict_off_confirm"),
            informative: self.tr("ui.settings.region_lock_strict.help"),
            buttons: [self.tr("ui.action.cancel"), self.tr("ui.proxy.region_lock_unlock")])
            == .alertSecondButtonReturn
    }

    // MARK: - 目录查询（弹层打开时按需计算，不进高频 body）

    /// 可选锁定分组（配置声明顺序的 select 组；候选模式表匹配项排前供核对）。
    func regionLockSelectableGroups() -> [String] {
        guard let context = self.regionLockCatalogContext(),
              let root = RegionProviderContentLoader.parse(context.yaml)
        else { return [] }
        let order = (root["proxy-groups"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        let catalog = RegionCandidateResolver.resolve(
            configID: self.manualSelectionConfigID ?? "",
            yaml: context.yaml,
            providers: RegionProviderContentLoader.load(
                yaml: context.yaml, workingDirectory: context.workingDirectory))
        let selectGroups = order.filter {
            RegionCandidateResolver.normalizedGroupType(catalog.groups[$0]?.type) == "select"
        }
        guard let table = AIExitGroupPatternTable.load() else { return selectGroups }
        let candidates = selectGroups.filter { table.matches(name: $0) }
        return candidates + selectGroups.filter { !candidates.contains($0) }
    }

    /// 指定分组的锁定地区选项（原始目录成员，剔除内置策略；空池标注）。
    func regionLockRegionOptions(group: String) -> [RegionLockRegionOption] {
        guard let catalog = self.regionLockCurrentCatalog(),
              let info = catalog.groups[group]
        else { return [] }
        let names = info.members.map(\.displayName)
            .filter { !RegionCandidateResolver.builtinPolicyNames.contains($0) }
        return Self.regionLockRegionOptions(names: names, catalog: catalog)
    }

    /// 锁定期间的地区选项：优先当前运行产物的原始目录（D16：不能从收窄后的 all 取），
    /// 运行产物缺失时退回候选目录。
    func regionLockLockedRegionOptions() -> [RegionLockRegionOption] {
        guard let policy = self.regionLockPolicy, policy.enabled, !policy.group.isEmpty else { return [] }
        let catalog = self.regionLockCurrentCatalog()
        let names = self.runningLaunch?.launch.regionLockMapping?.originalOptions
            ?? catalog?.groups[policy.group]?.members.map(\.displayName)
            ?? []
        return Self.regionLockRegionOptions(names: names, catalog: catalog)
    }

    /// 地区选项装配（纯函数）：逐选项取子树候选数；目录不可用为 nil（无法判定空池，
    /// 编排侧改锁仍会复核）。
    static func regionLockRegionOptions(
        names: [String], catalog: RegionCandidateCatalog?) -> [RegionLockRegionOption]
    {
        names.map { name in
            RegionLockRegionOption(
                name: name,
                candidateCount: catalog.map {
                    RegionLockProbeTargetCollector.candidateCount(option: name, catalog: $0)
                })
        }
    }

    /// 地区名→国家码建议（仅建议；无匹配必须手选）。
    func regionLockSuggestedCountry(for option: String) -> String? {
        RegionCountryTable.load()?.countryCode(for: option)
    }

    // MARK: - 界面判定（纯逻辑）

    /// 该组是否为锁定组（内核受限名或原组名入参均可；远程不认领）。
    func isRegionLockedGroup(_ kernelOrOriginalName: String) -> Bool {
        guard let policy = self.regionLockPolicy, policy.enabled, !policy.group.isEmpty,
              !self.isRemoteTarget
        else { return false }
        return self.regionLockDisplayName(kernelOrOriginalName) == policy.group
    }

    /// 相位徽标文案 key（互斥状态独立取文案；保护未生效或阻断优先于冲突提示；
    /// 不将未经检测的选择显示成已核验出口）。locked 的文案参数为期望国家。
    static func regionLockGroupBadgeKey(
        phase: RegionLockPhase,
        blockedReason: RegionLockBlockedReason?,
        ipv4Only: Bool,
        hasManualConflict: Bool) -> String?
    {
        switch phase {
        case .idle:
            return nil
        case .protectionUnconfirmed:
            return "ui.proxy.region_lock_inactive"
        case .applyFailed:
            return "ui.proxy.region_lock_apply_failed"
        case .blocked:
            return blockedReason == .unknown
                ? "ui.proxy.region_lock_unknown"
                : "ui.proxy.region_lock_blocked"
        case .pendingVerification, .locked:
            if hasManualConflict { return "ui.proxy.region_lock_conflict" }
            if phase == .pendingVerification { return "ui.proxy.region_lock_pending" }
            return ipv4Only ? "ui.proxy.region_lock_ipv4_only" : "ui.proxy.region_lock_badge"
        }
    }

    /// 账号地区不一致（D18，仅本地比较）：已填写且已有实测、实测不含账号地区才提示；
    /// 尚无实测不提示（不把未经检测的选择显示成已核验出口）。
    var regionLockAccountRegionMismatch: Bool {
        guard let policy = self.regionLockPolicy, policy.enabled,
              let account = policy.accountRegion?.trimmedNonEmpty
        else { return false }
        let measured = self.regionLockState.measuredCountries
        return !measured.isEmpty && !measured.contains(account.uppercased())
    }

    /// D21 嗅探改写已发生（运行产物映射说明；远程不显示上一台机器的检测结果）。
    var regionLockSnifferRewritePerformed: Bool {
        guard !self.isRemoteTarget else { return false }
        return self.runningLaunch?.launch.regionLockMapping?.sniffer.performed == true
    }

    /// 通用组提示文案（hints → 本地化文本；展示原组名与手选目标／豁免原因）。
    func regionLockHintText(_ hint: RegionLockHint) -> String {
        switch hint.kind {
        case .generalGroupNarrowed:
            self.tr("app.regionlock.general_narrowed", hint.group)
        case .generalGroupNotSameCountry:
            self.tr("app.regionlock.general_passthrough", hint.group)
        case .generalGroupBlocked:
            self.tr("app.regionlock.general_blocked", hint.group)
        case .generalGroupExcluded:
            self.tr("app.regionlock.general_excluded", hint.group)
        case .manualConflict:
            self.tr("app.regionlock.manual_conflict", hint.group, hint.detail ?? "")
        case .manualTargetUnavailable:
            self.tr("app.regionlock.manual_target_unavailable", hint.group, hint.detail ?? "")
        }
    }

    // MARK: - 候选提示（D12：代理页一键开启）

    /// 快照消费时更新候选提示：组名签名变化才重算（候选发现要解析原始配置，不逐快照跑）；
    /// 已启用／远程不提示。
    func updateRegionLockCandidateSuggestion(currentGroupNames: [String], configID: String?) {
        guard let configID, !self.isRemoteTarget, !self.isRemoteOnly,
              self.regionLockPolicy?.enabled != true
        else {
            self.regionLockCandidateSuggestion = nil
            self.regionLockCandidateSignature = nil
            return
        }
        let signature = configID + "|" + currentGroupNames.sorted().joined(separator: "\u{1}")
        guard signature != self.regionLockCandidateSignature else { return }
        self.regionLockCandidateSignature = signature
        let suggestion = self.detectRegionLockCandidates()
        self.regionLockCandidateSuggestion = suggestion.group == nil ? nil : suggestion
    }
}

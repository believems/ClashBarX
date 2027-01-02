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

extension RegionLockRegionOption {
    /// 选项行显示文案：不可判定（nil）与空池（0）分别标注，不冒充（与链路图改锁口径一致）。
    func labelText(t: (String) -> String) -> String {
        if self.candidateCount == nil {
            return "\(self.name) (\(t("ui.settings.region_lock_undeterminable")))"
        }
        if self.isEmptyPool {
            return "\(self.name) (\(t("ui.settings.region_lock_empty_pool")))"
        }
        return self.name
    }

    /// 选项行可选性：空池与不可判定均不可新选。
    var isSelectable: Bool {
        !self.isEmptyPool && self.candidateCount != nil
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

/// v1.5 件L L2.3c1：仅提醒评估发现的不一致（期望与实测；供代理页行内提示持续展示）。
struct RegionLockNotifyOnlyMismatch: Equatable, Sendable {
    let expected: String
    let measured: String
}

/// 件L 追加D：确认弹层期望国家解析结果——能推导只读展示，推导不出才手填。
struct RegionLockCountryResolution: Equatable, Sendable {
    /// 只读展示的国家码（nil＝建议表无此地区，须手填）。
    let displayedCountry: String?
    /// 手填草稿（输入态使用）。
    let draft: String

    var isReadOnly: Bool {
        self.displayedCountry != nil
    }

    /// 确认传值：只读态取展示值，输入态取草稿。
    var effectiveCountry: String {
        self.displayedCountry ?? self.draft
    }

    /// 国家已填判定：只读态视为已填；输入态要求去空白后非空。
    var isCountryFilled: Bool {
        if self.displayedCountry != nil { return true }
        return !self.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
        // v1.5 件L L2.3c1（补充B）：实测频率变更必须重排已排定的周期任务——
        // 改「仅手动」后到点不得再静默发请求；改短／改长都按新值重排（落盘成功才推进）。
        if updated.probeIntervalHours != current.probeIntervalHours,
           self.regionLockPolicyStore.policy(configID: configID)?.probeIntervalHours == updated.probeIntervalHours
        {
            await self.regionLockHandle(
                .probeIntervalChanged(hours: updated.probeIntervalHours),
                effects: self.regionLockEffectsOverride)
        }
        self.regionLockPolicyRevision += 1
    }

    // MARK: - 开启确认（系统页开关与代理页一键开启共用）

    /// 打开开启确认弹层：默认组／地区／国家取候选发现；无匹配由用户手选。取消＝不开。
    /// 复验 F1：打开弹层即清残留的归一失败提示——新一轮开启意图使旧拦截提示失效。
    func requestRegionLockEnable() {
        guard !self.isRemoteTarget, !self.isRemoteOnly,
              self.regionLockPolicy?.enabled != true
        else { return }
        self.regionLockEnableDraftSuggestion = self.detectRegionLockCandidates()
        self.isRegionLockEnableSheetVisible = true
        self.regionLockSettingsNotice = nil
    }

    /// 开启确认后才调编排启用入口（读回成功才标记生效由编排保证）。
    /// 期望国家经多写法归一（v1.5 件L 易用性改进）：失败经持续提示拦截——弹层保持打开、
    /// 不写入策略、不发起确认后的流程；成功把两位码传给编排层。
    /// v1.5 件L L2.3c1 评审 I1：仅提醒记录与专用重开按钮同口径收敛——
    /// 启用成功清除记录（含行内提示），启用失败且记录被撤销路径清掉时恢复。
    func confirmRegionLockEnable(group: String, option: String, country: String) {
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !group.isEmpty, !option.isEmpty, !normalized.isEmpty else {
            self.isRegionLockEnableSheetVisible = false
            self.regionLockSettingsNotice = nil
            return
        }
        guard let resolvedCountry = self.resolveRegionLockCountryInput(country) else { return }
        self.isRegionLockEnableSheetVisible = false
        // 开启即收掉候选提示条（不等下一份快照）。
        self.regionLockCandidateSuggestion = nil
        self.regionLockCandidateSignature = nil
        self.regionLockSettingsNotice = nil
        Task {
            await self.enableRegionLockWithNotifyOnlyConvergence(
                group: group, option: option, country: resolvedCountry)
        }
    }

    /// 启用并收敛仅提醒记录（主开关与专用重开按钮共用）：成功清除；失败且记录已丢
    /// （编排「首次启用不成功明确撤销」会连带清记录）则恢复尝试前的仅提醒形态。
    /// 评审 Minor-3：恢复前比对策略修订号——窗口内记录被清除／改写（修订号变化）
    /// 时不恢复，避免复活用户已放弃的旧记录。
    private func enableRegionLockWithNotifyOnlyConvergence(
        group: String, option: String, country: String) async
    {
        let configID = self.manualSelectionConfigID
        let existing = configID.flatMap { self.regionLockPolicyStore.notifyOnlyRecord(configID: $0) }
        let capturedRevision = self.regionLockPolicyRevision
        await self.enableRegionLock(group: group, option: option, country: country)
        guard let configID else { return }
        if self.regionLockPolicy?.enabled == true {
            if existing != nil {
                self.clearRegionLockNotifyOnly()
            }
        } else if let existing,
                  self.regionLockPolicyRevision == capturedRevision,
                  self.regionLockPolicyStore.notifyOnlyRecord(configID: configID) == nil
        {
            self.regionLockPolicyStore.setNotifyOnlyRecord(configID: configID, existing)
            self.regionLockPolicyRevision += 1
        }
    }

    /// 取消开启：零写入。
    func cancelRegionLockEnable() {
        self.isRegionLockEnableSheetVisible = false
        self.regionLockSettingsNotice = nil
    }

    // MARK: - 改锁确认（D16）

    /// 发起改锁确认：新选项须在原始目录内且非空池；同目标无变化不弹。
    /// proposedCountry 供期望国家编辑入口传入草稿，按多写法口径归一（v1.5 件L 易用性
    /// 改进）——归一失败在请求层置持续提示且不弹；成功以两位码与现值比较，请求携带
    /// 规范码供确认弹层只读展示。缺省取国家码建议表（无匹配为空须手选）。
    /// v1.5 件L L2.3c1 评审 M1：已锁地区变空仍可仅改期望国家（:330）——同选项且
    /// 国家草稿归一后异于现值时豁免空池守卫，不可判定守卫同此豁免（状态机两类拒绝
    /// 均带换选项条件）。评审 M2：候选数 nil（目录不可判定）的非同选项请求在此
    /// 拦截并提示，不送协调器静默拒绝。
    func requestRegionLockChange(option: String, proposedCountry: String? = nil) {
        guard let policy = self.regionLockPolicy, policy.enabled, !policy.group.isEmpty,
              !self.isRemoteTarget, !self.isRemoteOnly
        else { return }
        let options = self.regionLockLockedRegionOptions()
        guard let target = options.first(where: { $0.name == option }) else { return }
        let trimmedProposed = proposedCountry?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedDraft: String?
        if trimmedProposed.isEmpty {
            resolvedDraft = nil
        } else if let country = self.resolveRegionLockCountryInput(trimmedProposed) {
            resolvedDraft = country
        } else {
            return
        }
        let countryOnlyChange = option == policy.option
            && resolvedDraft != nil
            && resolvedDraft != policy.country
        if !countryOnlyChange {
            guard !target.isEmptyPool else { return }
            guard target.candidateCount != nil else {
                self.regionLockSettingsNotice = self.tr("ui.settings.region_lock_change_undeterminable", option)
                return
            }
            if option == policy.option { return }
        }
        let country = resolvedDraft ?? self.regionLockSuggestedCountry(for: option) ?? ""
        self.regionLockSettingsNotice = nil
        self.regionLockChangeRequest = RegionLockChangeRequest(
            group: policy.group,
            oldOption: policy.option,
            oldCountry: policy.country,
            newOption: option,
            proposedCountry: country)
    }

    /// 改锁确认可推进判定（确认弹窗 disabled 与确认入口同口径）：国家码非空；
    /// v1.5 件L L2.3c1 第三轮复验：同选项且草稿国家与现值相同＝幂等无变化，
    /// 不可确认（换选项同国家仍是有效改锁）。
    static func regionLockChangeConfirmable(request: RegionLockChangeRequest, country: String) -> Bool {
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return false }
        if request.newOption == request.oldOption {
            return normalized != request.oldCountry
        }
        return true
    }

    /// 件L 追加D：改锁确认的国家解析——换选项按新选项建议推导只读；同选项只读沿用
    /// 请求草稿（设置页期望国家行已手填，弹层免重复输入；裁决点：保留仅改国家路径）。
    static func regionLockChangeCountryResolution(
        request: RegionLockChangeRequest,
        suggestedCountry: String?,
        draft: String) -> RegionLockCountryResolution
    {
        if request.newOption == request.oldOption {
            let proposed = request.proposedCountry.trimmingCharacters(in: .whitespacesAndNewlines)
            return RegionLockCountryResolution(
                displayedCountry: proposed.isEmpty ? nil : proposed,
                draft: draft)
        }
        return RegionLockCountryResolution(displayedCountry: suggestedCountry, draft: draft)
    }

    /// 件L 追加D：国家码展示文本——按界面语言取系统地区名（中文名＋代码）；
    /// 取不到名称回退纯代码。不用 localeIdentifier（en_US_POSIX 无地区 display name）。
    static func regionLockCountryDisplayText(_ code: String, language: AppLanguage) -> String {
        let locale = Locale(identifier: language == .zhHans ? "zh-Hans" : "en")
        guard let name = locale.localizedString(forRegionCode: code), !name.isEmpty, name != code else {
            return code
        }
        return "\(name) (\(code))"
    }

    /// 确认改锁：国家码非空且非同选项同国家的幂等无变化才推进；期望国家经多写法归一
    /// （v1.5 件L 易用性改进）——失败经持续提示拦截（确认弹层保持、不写入策略），
    /// 成功把两位码传给编排改锁入口。
    func confirmRegionLockChange(country: String) {
        guard let request = self.regionLockChangeRequest, Self.regionLockChangeConfirmable(
            request: request,
            country: country),
            let resolvedCountry = self.resolveRegionLockCountryInput(country) else { return }
        self.regionLockChangeRequest = nil
        self.regionLockSettingsNotice = nil
        Task { await self.changeRegionLock(option: request.newOption, country: resolvedCountry) }
    }

    /// 取消改锁：零写入。
    func cancelRegionLockChange() {
        self.regionLockChangeRequest = nil
        self.regionLockSettingsNotice = nil
    }

    // MARK: - 期望国家多写法归一（v1.5 件L 易用性改进）

    /// 期望国家输入归一：一个国家的多种写法（两位码／中文名／英文名／分隔符并列）
    /// 归一为唯一两位码返回；无法识别或指向多个国家时经 regionLockSettingsNotice 持续
    /// 提示并返回 nil（不写入策略、不发起确认后的流程）。空输入已被确认按钮的非空口径
    /// 拦截，能到这里的空形态只有纯分隔符输入，按无法识别提示。
    private func resolveRegionLockCountryInput(_ input: String) -> String? {
        switch RegionCountryTable.resolveCountryInput(input, table: RegionCountryTable.load()) {
        case let .resolved(country):
            return country
        case .empty:
            self.regionLockSettingsNotice = self.tr(
                "ui.settings.region_lock_country_unrecognized",
                input.trimmingCharacters(in: .whitespacesAndNewlines))
            return nil
        case let .unrecognized(segments):
            self.regionLockSettingsNotice = self.tr(
                "ui.settings.region_lock_country_unrecognized", segments.joined(separator: ", "))
            return nil
        case let .multipleCountries(countries):
            self.regionLockSettingsNotice = self.tr(
                "ui.settings.region_lock_country_multiple", countries.joined(separator: ", "))
            return nil
        }
    }

    // MARK: - 严格模式（D17：关闭明确解除锁定转仅提醒）

    /// 严格模式开关写入：开启走设置入口；关闭须明确确认「解除锁定并转为仅提醒」
    /// （设计稿 :296/:403——不存在「已锁定但放行」；仅提醒不是锁定，:283）。
    func applyRegionLockStrictToggle(_ on: Bool) {
        if on {
            Task { await self.updateRegionLockSettings { $0.strict = true } }
        } else if self.confirmRegionLockStrictOff() {
            Task {
                await self.disableRegionLockToNotifyOnly()
                self.regionLockPolicyRevision += 1
            }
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

    /// 解除锁定并转仅提醒（记录与策略删除同一次原子提交；解除失败恢复旧锁并撤下记录）。
    func disableRegionLockToNotifyOnly() async {
        await self.regionLockHandle(.disableToNotifyOnly, effects: self.regionLockEffectsOverride)
    }

    // MARK: - 仅提醒（v1.5 件L L2.3c1 补充A：不阻断、不改选、不后台探测）

    /// 当前配置的仅提醒记录（无记录／损坏／远程为 nil）。
    var regionLockNotifyOnlyRecord: RegionLockNotifyOnlyRecord? {
        guard let configID = self.manualSelectionConfigID else { return nil }
        return self.regionLockPolicyStore.notifyOnlyRecord(configID: configID)
    }

    /// 仅提醒评估（只在用户主动出口检测〔件E〕收尾调用）：实测国家与记录的期望国家
    /// 不一致→按 app.regionlock.drift 口径发一次系统通知＋行内提示；一致→清除提示；
    /// 实测为空（失败／未知）不提示。锁定生效期间不评估（锁定优先）。
    func evaluateRegionLockNotifyOnly(after report: ExitRegionCheckReport) {
        guard let configID = self.manualSelectionConfigID,
              self.regionLockPolicy?.enabled != true,
              let record = self.regionLockPolicyStore.notifyOnlyRecord(configID: configID)
        else {
            self.regionLockNotifyOnlyMismatch = nil
            return
        }
        guard let measured = report.exitInfo.country?.trimmedNonEmpty?.uppercased() else { return }
        let expected = record.country.uppercased()
        if measured == expected {
            self.regionLockNotifyOnlyMismatch = nil
            return
        }
        self.regionLockNotifyOnlyMismatch = RegionLockNotifyOnlyMismatch(expected: expected, measured: measured)
        let title = self.tr("app.regionlock.notifier.drift.title")
        let body = self.tr("app.regionlock.drift", expected, measured)
        if let sink = self.regionLockNotifyOnlyNoticeSink {
            sink(title, body)
        } else {
            Task { await ProxyGuardNotifier.postRegionLockNotice(title: title, body: body) }
        }
    }

    /// 重新开启严格模式：确认后按记录的组／选项／国家走启用流程（无合格成员按既有
    /// 流程阻断）；仅提醒记录收敛与主开关共用（成功清除／失败恢复）。
    func applyRegionLockNotifyOnlyReenable() {
        guard let record = self.regionLockNotifyOnlyRecord,
              self.confirmRegionLockNotifyOnlyReenable()
        else { return }
        Task {
            await self.enableRegionLockWithNotifyOnlyConvergence(
                group: record.group, option: record.option, country: record.country)
        }
    }

    /// 重开严格确认（测试注入探针）。
    func confirmRegionLockNotifyOnlyReenable() -> Bool {
        if let probe = self.regionLockNotifyOnlyReenableConfirmationProbe { return probe() }
        guard let record = self.regionLockNotifyOnlyRecord else { return false }
        return self.runModalAlert(
            style: .warning,
            message: self.tr(
                "ui.settings.region_lock_notify_only_reenable_confirm",
                record.group,
                record.option,
                record.country),
            informative: self.tr("ui.settings.region_lock_probe_notice"),
            buttons: [self.tr("ui.action.cancel"), self.tr("ui.settings.region_lock_enable_confirm")])
            == .alertSecondButtonReturn
    }

    /// 清除仅提醒记录（用户主动放弃提醒）。
    func clearRegionLockNotifyOnly() {
        guard let configID = self.manualSelectionConfigID else { return }
        self.regionLockPolicyStore.setNotifyOnlyRecord(configID: configID, nil)
        self.regionLockNotifyOnlyMismatch = nil
        self.regionLockPolicyRevision += 1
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

    /// 地区选项装配（纯函数）：逐选项取子树候选数；目录不可用或子树含不可判定组且无
    /// 候选时为 nil（不可判定，无法判定空池），0＝真空池——编排侧启用／改锁仍会复核。
    static func regionLockRegionOptions(
        names: [String], catalog: RegionCandidateCatalog?) -> [RegionLockRegionOption]
    {
        names.map { name in
            RegionLockRegionOption(
                name: name,
                candidateCount: catalog.flatMap {
                    RegionLockProbeTargetCollector.candidateCount(option: name, catalog: $0)
                })
        }
    }

    /// 地区名→国家码建议（供期望国家自动推导；带后缀／装饰的组名按旗帜、词边界、
    /// 包含降级推导，多国歧义或无匹配返回 nil 须手选）。
    func regionLockSuggestedCountry(for option: String) -> String? {
        RegionCountryTable.load()?.suggestedCountryCode(forOption: option)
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
    /// 不将未经检测的选择显示成已核验出口）。locked 的文案参数为期望国家；blocked
    /// （拒绝产物＝锁定分组只剩 REJECT）统一「已阻断：节点出口尚未核验通过」，细分
    /// 原因经 `regionLockBlockedReasonHintKey` 提示行呈现。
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
            return "ui.proxy.region_lock_reject_blocked"
        case .pendingVerification, .locked:
            if hasManualConflict { return "ui.proxy.region_lock_conflict" }
            if phase == .pendingVerification { return "ui.proxy.region_lock_pending" }
            return ipv4Only ? "ui.proxy.region_lock_ipv4_only" : "ui.proxy.region_lock_badge"
        }
    }

    /// 状态区阻断原因提示 key（nil＝不显示）：环境不一致（探测环境无法与主核一致）
    /// 优先，其次尚无核验记录；其余阻断原因不在状态区展开（链路图有细分文案）。
    static func regionLockBlockedReasonHintKey(
        blockedReason: RegionLockBlockedReason?,
        environmentUnequivalenceReason: RegionLockEnvironmentSampleFailure?) -> String?
    {
        guard environmentUnequivalenceReason != nil else {
            return blockedReason == .unverified
                ? "ui.settings.region_lock_blocked_reason.pending"
                : nil
        }
        return "ui.settings.region_lock_blocked_reason.environment"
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

import Foundation

// v1.5 件L L2.3c1（CORE_UPGRADE_SPEC 件L L3/L5）：AI 出口地区锁定的界面消费层——
// 设置变化生效入口（产物字段重合成提交读回／探测周期字段仅写策略）、开启与改锁的
// 确认交互状态（取消零写入）、严格模式关闭确认、相位徽标与账号地区不一致等纯判定。
// 探测／合成／账本逻辑不在本批改动；编排执行沿用 AppViewModel+RegionLockOrchestration。

/// 锁定地区选项（原始目录名＋子树候选数；0＝空池不可新选，nil＝目录不可用无法判定）。
struct RegionLockRegionOption: Equatable, Sendable {
    let name: String
    let candidateCount: Int?
    /// 期望国家推导三态（组名优先、节点名兜底；与候选计数同一遍遍历算出）。
    let countrySuggestion: RegionLockCountrySuggestion

    init(name: String, candidateCount: Int?, countrySuggestion: RegionLockCountrySuggestion = .unresolved) {
        self.name = name
        self.candidateCount = candidateCount
        self.countrySuggestion = countrySuggestion
    }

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
    /// 建议国家码（设置页刚选的新值或新选项推导值；无匹配为空，必须手选）。
    let proposedCountry: String
    /// 新选项的期望国家推导三态（创建请求时一并计算；弹层只读，不在 body 内推导）。
    let countrySuggestion: RegionLockCountrySuggestion

    init(
        group: String,
        oldOption: String,
        oldCountry: String,
        newOption: String,
        proposedCountry: String,
        countrySuggestion: RegionLockCountrySuggestion = .unresolved)
    {
        self.id = UUID()
        self.group = group
        self.oldOption = oldOption
        self.oldCountry = oldCountry
        self.newOption = newOption
        self.proposedCountry = proposedCountry
        self.countrySuggestion = countrySuggestion
    }
}

/// v1.5 件L L2.3c1：仅提醒评估发现的不一致（期望与实测；供代理页行内提示持续展示）。
struct RegionLockNotifyOnlyMismatch: Equatable, Sendable {
    let expected: String
    let measured: String
}

/// v1.5 件L L4：状态行颜色语义四档（正向／警示／危险／中性，与相位着色现状一致）。
enum RegionLockStatusTint: Equatable, Sendable {
    case positive
    case warning
    case critical
    case neutral
}

/// v1.5 件L L4：设置卡状态行（纯函数产出主文案／后缀／颜色／图标；提示行与操作由视图层渲染）。
struct RegionLockStatusLine: Equatable {
    let key: String
    let arguments: [String]
    let suffixKey: String?
    let tint: RegionLockStatusTint
    let symbol: String
}

/// v1.5 件L L4：阻断原因行（key＋参数；环境分支参数为 reasonText(t:) 输出，函数不自行本地化）。
struct RegionLockBlockedReasonLine: Equatable {
    let key: String
    let arguments: [String]
}

/// v1.5 件L L4：启用前检查判定结果（ok＝可正常启用；willBlock＝启用后 AI 将被阻断）。
enum RegionLockEnablePreflight: Equatable, Sendable {
    case ok
    case willBlock(reason: RegionLockEnableBlockReason)
}

/// v1.5 件L L4：启用后将被阻断的原因。
enum RegionLockEnableBlockReason: Equatable, Sendable {
    /// 探测环境无法与主核等价（字段级原因来自环境采样）。
    case environmentUnprovable(RegionLockEnvironmentSampleFailure)
    /// 本机没有可用于核验的内核程序。
    case probeBinaryMissing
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
        // 启用前检查（纯读采样，不改写运行态）：打开弹层前计算一次，弹层 onAppear 读取。
        self.regionLockEnablePreflight = Self.regionLockEnablePreflight(
            sample: self.regionLockEnvironmentSample(),
            probeBinaryAvailable: self.hasInstalledManagedMihomoCore())
        self.regionLockEnableDraftSuggestion = self.detectRegionLockCandidates()
        self.isRegionLockEnableSheetVisible = true
        self.regionLockSettingsNotice = nil
    }

    /// 开启确认后才调编排启用入口（读回成功才标记生效由编排保证）。
    /// 期望国家防御校验（国家选择器设计稿 §3.4）：只接受非空且在登记白名单内的两位码；
    /// 非法输入关闭弹层、零写入、清提示并记一条 debug 日志（程序调用传非法值不崩溃应用）。
    /// v1.5 件L L2.3c1 评审 I1：仅提醒记录与专用重开按钮同口径收敛——
    /// 启用成功清除记录（含行内提示），启用失败且记录被撤销路径清掉时恢复。
    func confirmRegionLockEnable(group: String, option: String, country: String) {
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !group.isEmpty, !option.isEmpty else {
            self.isRegionLockEnableSheetVisible = false
            self.regionLockSettingsNotice = nil
            return
        }
        guard RegionCountryTable.countryCodes.contains(normalized) else {
            self.isRegionLockEnableSheetVisible = false
            self.regionLockSettingsNotice = nil
            self.appendLog(level: "debug", message: "Region lock enable ignored invalid country input: \"\(country)\"")
            return
        }
        self.isRegionLockEnableSheetVisible = false
        // 开启即收掉候选提示条（不等下一份快照）。
        self.regionLockCandidateSuggestion = nil
        self.regionLockCandidateSignature = nil
        self.regionLockSettingsNotice = nil
        Task {
            await self.enableRegionLockWithNotifyOnlyConvergence(
                group: group, option: option, country: normalized)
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
    /// proposedCountry 供设置页期望国家选择器传入刚选的新值（两位码）——去空白后非空
    /// 且不在登记白名单内即忽略请求、清提示、记 debug 日志（国家选择器设计稿 §3.4）；
    /// 合法以两位码与现值比较。缺省取新选项的三态推导（derived 投影，无匹配为空须手选）。
    /// 请求一并携带新选项的推导三态供弹层提示行只读消费。
    /// v1.5 件L L2.3c1 评审 M1：已锁地区变空仍可仅改期望国家——同选项且国家草稿
    /// 异于现值时豁免空池守卫，不可判定守卫同此豁免。评审 M2：候选数 nil（目录不可
    /// 判定）的非同选项请求在此拦截并提示，不送协调器静默拒绝。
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
        } else {
            let uppercased = trimmedProposed.uppercased()
            guard RegionCountryTable.countryCodes.contains(uppercased) else {
                self.regionLockSettingsNotice = nil
                self.appendLog(
                    level: "debug",
                    message: "Region lock change request ignored invalid country input: \"\(trimmedProposed)\"")
                return
            }
            resolvedDraft = uppercased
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
        let country = resolvedDraft ?? target.countrySuggestion.derivedCode ?? ""
        self.regionLockSettingsNotice = nil
        self.regionLockChangeRequest = RegionLockChangeRequest(
            group: policy.group,
            oldOption: policy.option,
            oldCountry: policy.country,
            newOption: option,
            proposedCountry: country,
            countrySuggestion: target.countrySuggestion)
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

    /// 件L 追加D：国家码展示文本——按界面语言取系统地区名（中文名＋代码）；
    /// 取不到名称回退纯代码。不用 localeIdentifier（en_US_POSIX 无地区 display name）。
    static func regionLockCountryDisplayText(_ code: String, language: AppLanguage) -> String {
        let locale = Locale(identifier: language == .zhHans ? "zh-Hans" : "en")
        guard let name = locale.localizedString(forRegionCode: code), !name.isEmpty, name != code else {
            return code
        }
        return "\(name) (\(code))"
    }

    /// 确认改锁：国家码非空且非同选项同国家的幂等无变化才推进；期望国家防御校验
    /// （国家选择器设计稿 §3.4）——非法输入不推进、请求保持、清提示、记 debug 日志，
    /// 合法把两位码传给编排改锁入口。
    func confirmRegionLockChange(country: String) {
        guard let request = self.regionLockChangeRequest,
              Self.regionLockChangeConfirmable(request: request, country: country)
        else { return }
        let normalized = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard RegionCountryTable.countryCodes.contains(normalized) else {
            self.regionLockSettingsNotice = nil
            self.appendLog(level: "debug", message: "Region lock change ignored invalid country input: \"\(country)\"")
            return
        }
        self.regionLockChangeRequest = nil
        self.regionLockSettingsNotice = nil
        Task { await self.changeRegionLock(option: request.newOption, country: normalized) }
    }

    /// 取消改锁：零写入。
    func cancelRegionLockChange() {
        self.regionLockChangeRequest = nil
        self.regionLockSettingsNotice = nil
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
                yaml: context.yaml, workingDirectory: context.workingDirectory, language: self.uiLanguage),
            language: self.uiLanguage)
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

    /// 地区选项装配（纯函数）：逐选项一次遍历同时取子树候选数与期望国家推导三态
    /// （组名优先、节点名兜底）；目录不可用或子树含不可判定组且无候选时候选数为 nil
    /// （不可判定，无法判定空池），0＝真空池——编排侧启用／改锁仍会复核。
    static func regionLockRegionOptions(
        names: [String], catalog: RegionCandidateCatalog?) -> [RegionLockRegionOption]
    {
        let table = RegionCountryTable.load()
        return names.map { name in
            let subtree = catalog.map {
                RegionLockProbeTargetCollector.subtreeCandidates(option: name, catalog: $0)
            }
            return RegionLockRegionOption(
                name: name,
                candidateCount: subtree?.candidateCount,
                countrySuggestion: RegionLockCountryDerivation.suggest(
                    option: name, nodeNames: subtree?.nodeNames ?? [], table: table))
        }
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
    /// 原因经 `regionLockBlockedReasonLine` 提示行呈现。代理页徽标受宽度限制，locked
    /// 且 ipv4Only 时返回短文案；设置卡状态行另经 `regionLockSettingsStatusLine` 组装。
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

    /// 设置卡状态行（S3～S9）：相位→主文案 key＋参数＋后缀＋颜色＋图标。locked 主 key
    /// 恒为 badge（有意偏离徽标函数的 ipv4Only 短文案口径），ipv4Only 只决定是否追加后缀；
    /// 手选冲突优先于相位色（S5）；阻断统一文案（S6／S7 区分在视图层）。idle 返回 nil。
    static func regionLockSettingsStatusLine( // swiftlint:disable:this function_parameter_count
        phase: RegionLockPhase,
        blockedReason: RegionLockBlockedReason?,
        ipv4Only: Bool,
        hasManualConflict: Bool,
        progress: RegionLockProgress?,
        expectedCountry: String) -> RegionLockStatusLine?
    {
        switch phase {
        case .idle:
            return nil
        case .protectionUnconfirmed:
            return RegionLockStatusLine(
                key: "ui.proxy.region_lock_inactive",
                arguments: [],
                suffixKey: nil,
                tint: .warning,
                symbol: "exclamationmark.shield")
        case .applyFailed:
            return RegionLockStatusLine(
                key: "ui.proxy.region_lock_apply_failed",
                arguments: [],
                suffixKey: nil,
                tint: .critical,
                symbol: "xmark.octagon")
        case .blocked:
            return RegionLockStatusLine(
                key: "ui.proxy.region_lock_reject_blocked",
                arguments: [],
                suffixKey: nil,
                tint: .critical,
                symbol: "exclamationmark.octagon")
        case .pendingVerification, .locked:
            if hasManualConflict {
                return RegionLockStatusLine(
                    key: "ui.proxy.region_lock_conflict",
                    arguments: [],
                    suffixKey: nil,
                    tint: .warning,
                    symbol: "exclamationmark.circle")
            }
            if phase == .pendingVerification {
                if let progress {
                    return RegionLockStatusLine(
                        key: "ui.proxy.region_lock_pending_progress",
                        arguments: [String(progress.completed), String(progress.total)],
                        suffixKey: nil,
                        tint: .neutral,
                        symbol: "arrow.triangle.2.circlepath")
                }
                return RegionLockStatusLine(
                    key: "ui.proxy.region_lock_pending",
                    arguments: [],
                    suffixKey: nil,
                    tint: .neutral,
                    symbol: "arrow.triangle.2.circlepath")
            }
            return RegionLockStatusLine(
                key: "ui.proxy.region_lock_badge",
                arguments: [expectedCountry],
                suffixKey: ipv4Only ? "ui.proxy.region_lock_ipv4_only" : nil,
                tint: .positive,
                symbol: "lock.fill")
        }
    }

    /// 阻断原因行（阻断时必有）：环境不可证优先（参数为 reasonText(t:) 输出），其次按
    /// blockedReason 取细分文案。t 由调用方注入，函数本身不做本地化。
    static func regionLockBlockedReasonLine( // swiftlint:disable:this function_parameter_count
        blockedReason: RegionLockBlockedReason?,
        environmentUnequivalenceReason: RegionLockEnvironmentSampleFailure?,
        expectedCountry: String,
        measuredCountries: Set<String>,
        option: String,
        t: (String, [CVarArg]) -> String) -> RegionLockBlockedReasonLine?
    {
        if let failure = environmentUnequivalenceReason {
            return RegionLockBlockedReasonLine(
                key: "ui.settings.region_lock_blocked_reason.environment",
                arguments: [failure.reasonText(t: t)])
        }
        switch blockedReason {
        case .unverified:
            return RegionLockBlockedReasonLine(key: "ui.settings.region_lock_blocked_reason.pending", arguments: [])
        case .unknown:
            return RegionLockBlockedReasonLine(key: "ui.settings.region_lock_blocked_reason.unknown", arguments: [])
        case .deviated:
            return RegionLockBlockedReasonLine(
                key: "ui.settings.region_lock_blocked_reason.deviated",
                arguments: [expectedCountry, measuredCountries.sorted().joined(separator: ", ")])
        case .unavailable:
            return RegionLockBlockedReasonLine(
                key: "ui.settings.region_lock_blocked_reason.unavailable",
                arguments: [option, expectedCountry])
        case .optionInvalid:
            return RegionLockBlockedReasonLine(
                key: "ui.settings.region_lock_blocked_reason.option_invalid",
                arguments: [])
        case nil:
            return nil
        }
    }

    /// 高级层「已修改 n 项」：A1～A8 中与默认值不同的字段数（排除组非空计 1、账号地区非 nil 计 1）。
    static func regionLockAdvancedModifiedCount(_ policy: RegionLockPolicyRecord) -> Int {
        let defaults = RegionLockPolicyRecord()
        var count = 0
        if policy.probeIntervalHours != defaults.probeIntervalHours { count += 1 }
        if policy.probeIPv6 != defaults.probeIPv6 { count += 1 }
        if policy.driftAction != defaults.driftAction { count += 1 }
        if policy.sticky != defaults.sticky { count += 1 }
        if policy.strict != defaults.strict { count += 1 }
        if policy.alignGeneralExit != defaults.alignGeneralExit { count += 1 }
        if policy.generalBlockWhenEmpty != defaults.generalBlockWhenEmpty { count += 1 }
        if !policy.generalExcludedGroups.isEmpty { count += 1 }
        if policy.accountRegion != nil { count += 1 }
        return count
    }

    /// 启用前检查判定（纯函数）：环境不可证优先，其次内核缺失，其余 ok。
    static func regionLockEnablePreflight(
        sample: RegionLockEnvironmentSample,
        probeBinaryAvailable: Bool) -> RegionLockEnablePreflight
    {
        if let failure = sample.failure {
            return .willBlock(reason: .environmentUnprovable(failure))
        }
        if !probeBinaryAvailable {
            return .willBlock(reason: .probeBinaryMissing)
        }
        return .ok
    }

    /// 「全部参与／全部不参与」：一次性把当前全部分组设为参与／不参与（经设置入口触发重合成）。
    func setRegionLockGeneralGroupsAll(_ included: Bool) {
        let groups = self.runningLaunch?.launch.regionLockMapping?.generalGroups.map(\.group) ?? []
        guard !groups.isEmpty else { return }
        Task {
            await self.updateRegionLockSettings { record in
                if included {
                    record.generalExcludedGroups.removeAll { groups.contains($0) }
                } else {
                    for group in groups where !record.generalExcludedGroups.contains(group) {
                        record.generalExcludedGroups.append(group)
                    }
                }
            }
        }
    }

    /// 兜底 a：折叠头点击时冻结高度上报 0.5 秒（覆盖 spring 响应）；总开关关闭时为空操作。
    /// 复位经根视图观察标记 falling edge 显式补报缓存高度。
    func regionLockNoteFoldToggle() {
        guard Self.regionLockFoldHeightFreezeEnabled else { return }
        self.regionLockFoldAnimating = true
        self.regionLockFoldResetTask?.cancel()
        self.regionLockFoldResetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            self?.regionLockFoldAnimating = false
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

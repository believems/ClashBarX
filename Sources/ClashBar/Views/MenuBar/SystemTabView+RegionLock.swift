import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

// v1.5 件L L2.3c1（CORE_UPGRADE_SPEC 件L L3/L5）：设置页「AI 出口」区——启用确认、
// 策略设置行、持续状态区（不用短暂横幅）、能力边界折叠说明；远程预览／纯远程整区禁用
// 且不显示上一台机器的检测结果。行组件复用 SystemTabView 既有形态。

private struct RegionLockSelectionConfiguration<Option: Hashable> {
    let title: String
    let symbol: String
    let valueText: String
    let options: [Option]
    let optionTitle: (Option) -> String
    let isSelected: (Option) -> Bool
    var help: String?
    let onSelect: (Option) -> Void
}

extension SystemTabView {
    var regionLockSection: some View {
        let policy = self.appViewModel.regionLockPolicy
        let enabled = policy?.enabled == true
        let remote = self.appViewModel.showsDashboard
        // 仅写策略的设置变化也驱动刷新（低频修订号）。
        _ = self.appViewModel.regionLockPolicyRevision
        return self.settingsSection(self.tr("ui.section.region_lock")) {
            self.settingsToggleRow(
                self.tr("ui.settings.region_lock_enabled"),
                symbol: "lock.shield",
                isOn: self.regionLockEnabledBinding,
                isDisabled: remote,
                help: self.tr("ui.settings.region_lock_enabled.help"))

            if remote {
                // 远程不提供本地锁定写入口；状态区隐藏（不显示上一台机器的检测结果）。
                self.regionLockHintRow(
                    self.tr("ui.settings.region_lock_remote_unavailable"),
                    symbol: "network.badge.shield.half.filled")
            } else if enabled, let policy {
                if let notice = self.appViewModel.regionLockSettingsNotice {
                    self.regionLockHintRow(notice, symbol: "exclamationmark.circle")
                }
                self.regionLockConfigRows(policy)
                self.regionLockStatusArea(policy)
                RegionLockBoundaryView()
            } else if let notifyOnly = self.appViewModel.regionLockNotifyOnlyRecord {
                // v1.5 件L L2.3c1（补充A）：仅提醒形态——不阻断、不改选、不后台探测。
                self.regionLockNotifyOnlyArea(notifyOnly)
            }
        }
        .appSheet(isPresented: self.$appViewModel.isRegionLockLinkGraphSheetVisible) {
            RegionLockLinkGraphView()
        }
    }

    /// 仅提醒状态区：期望国家＋最近一次主动检测的不一致提示＋重开严格／清除入口。
    private func regionLockNotifyOnlyArea(_ record: RegionLockNotifyOnlyRecord) -> some View {
        VStack(alignment: .leading, spacing: T.space4) {
            self.regionLockHintRow(
                self.tr("ui.settings.region_lock_notify_only", record.country),
                symbol: "bell")
            self.regionLockHintRow(
                self.tr("ui.settings.region_lock_notify_only_hint"),
                symbol: "info.circle")
            if let mismatch = self.appViewModel.regionLockNotifyOnlyMismatch {
                self.regionLockHintRow(
                    self.tr("app.regionlock.drift", mismatch.expected, mismatch.measured),
                    symbol: "exclamationmark.circle")
            }
            HStack(spacing: T.space4) {
                Button {
                    self.appViewModel.applyRegionLockNotifyOnlyReenable()
                } label: {
                    Label(self.tr("ui.settings.region_lock_notify_only_reenable"), systemImage: "lock.shield")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Spacer(minLength: 0)

                Button {
                    self.appViewModel.clearRegionLockNotifyOnly()
                } label: {
                    Label(self.tr("ui.settings.region_lock_notify_only_clear"), systemImage: "xmark.circle")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
            .padding(.horizontal, T.space6)
        }
        .padding(.vertical, T.space4)
    }

    private var regionLockEnabledBinding: Binding<Bool> {
        Binding(
            get: { self.appViewModel.regionLockPolicy?.enabled == true },
            set: { on in
                if on {
                    // 开启先弹确认（请求对象、频率、失败行为），确认后才调编排启用。
                    self.appViewModel.requestRegionLockEnable()
                } else {
                    Task { await self.appViewModel.disableRegionLock() }
                }
            })
    }

    private func regionLockToggleBinding(
        _ keyPath: WritableKeyPath<RegionLockPolicyRecord, Bool>) -> Binding<Bool>
    {
        Binding(
            get: { self.appViewModel.regionLockPolicy?[keyPath: keyPath] ?? false },
            set: { value in
                Task { await self.appViewModel.updateRegionLockSettings { $0[keyPath: keyPath] = value } }
            })
    }

    private var regionLockStrictBinding: Binding<Bool> {
        Binding(
            get: { self.appViewModel.regionLockPolicy?.strict ?? false },
            set: { self.appViewModel.applyRegionLockStrictToggle($0) })
    }

    // MARK: - 设置行

    @ViewBuilder
    private func regionLockConfigRows(_ policy: RegionLockPolicyRecord) -> some View {
        // 锁定分组：锁定期间不可换组（先解除锁定）；候选＋手选在开启确认弹层完成。
        self.settingsMenuRow(
            self.tr("ui.settings.region_lock_group"),
            symbol: "rectangle.3.group",
            valueText: policy.group,
            help: self.tr("ui.settings.region_lock_group.help"))
        { dismiss in
            AttachedPopoverMenuItem(title: policy.group, selected: true) { dismiss() }
        }
        .disabled(true)

        // 锁定地区：选项来自当前运行产物的原始目录；空池标注且不可选；改锁走 D16 确认。
        self.settingsMenuRow(
            self.tr("ui.settings.region_lock_region"),
            symbol: "mappin.and.ellipse",
            valueText: policy.option,
            help: self.tr("ui.settings.region_lock_region.help"))
        { dismiss in
            ForEach(self.appViewModel.regionLockLockedRegionOptions(), id: \.name) { option in
                AttachedPopoverMenuItem(
                    title: option.labelText(t: { self.tr($0) }),
                    selected: option.name == policy.option)
                {
                    dismiss()
                    self.appViewModel.requestRegionLockChange(option: option.name)
                }
                .disabled(!option.isSelectable || option.name == policy.option)
            }
        }

        // 期望国家：国家选择器；国家是锁定目标的一部分，改选走改锁确认（D16 先确认后写入）。
        RegionLockCountryPickerRow(
            title: self.tr("ui.settings.region_lock_expected_country"),
            symbol: "flag",
            selection: policy.country.trimmedNonEmpty,
            placeholder: self.tr("ui.settings.region_lock_country_pick_placeholder"),
            help: self.tr("ui.settings.region_lock_expected_country.help"),
            onSelect: { code in
                guard let code, code != policy.country else { return }
                self.appViewModel.requestRegionLockChange(option: policy.option, proposedCountry: code)
            })

        self.regionLockSelectionRow(.init(
            title: self.tr("ui.settings.region_lock_probe_interval"),
            symbol: "timer",
            valueText: self.regionLockProbeIntervalText(policy.probeIntervalHours),
            options: [0, 6, 12, 24],
            optionTitle: { self.regionLockProbeIntervalText($0) },
            isSelected: { $0 == policy.probeIntervalHours },
            onSelect: { hours in
                Task { await self.appViewModel.updateRegionLockSettings { $0.probeIntervalHours = hours } }
            }))

        self.settingsToggleRow(
            self.tr("ui.settings.region_lock_probe_ipv6"),
            symbol: "6.circle",
            isOn: self.regionLockToggleBinding(\.probeIPv6),
            help: self.tr("ui.settings.region_lock_probe_ipv6.help"))

        self.regionLockSelectionRow(.init(
            title: self.tr("ui.settings.region_lock_drift_action"),
            symbol: "arrow.triangle.branch",
            valueText: self.regionLockDriftActionText(policy.driftAction),
            options: [RegionLockDriftAction.notifyOnly, .notifyAndRecheck, .notifyRecheckAndBlock],
            optionTitle: { self.regionLockDriftActionText($0) },
            isSelected: { $0 == policy.driftAction },
            onSelect: { action in
                Task { await self.appViewModel.updateRegionLockSettings { $0.driftAction = action } }
            }))

        self.settingsToggleRow(
            self.tr("ui.settings.region_lock_sticky"),
            symbol: "pin",
            isOn: self.regionLockToggleBinding(\.sticky),
            help: self.tr("ui.settings.region_lock_sticky.help"))

        self.settingsToggleRow(
            self.tr("ui.settings.region_lock_strict"),
            symbol: "shield.lefthalf.filled",
            isOn: self.regionLockStrictBinding,
            help: self.tr("ui.settings.region_lock_strict.help"))

        self.settingsToggleRow(
            self.tr("ui.settings.region_lock_align_general_exit"),
            symbol: "arrow.triangle.2.circlepath",
            isOn: self.regionLockToggleBinding(\.alignGeneralExit),
            help: self.tr("ui.settings.region_lock_align_general_exit.help"))

        // 逐组例外（D20）：开关＝参与同国收窄；关闭＝排除（不改写该组）。
        if policy.alignGeneralExit {
            let generalGroups = self.appViewModel.runningLaunch?.launch.regionLockMapping?.generalGroups ?? []
            ForEach(generalGroups, id: \.group) { status in
                self.settingsToggleRow(
                    status.group,
                    symbol: "rectangle.3.group",
                    isOn: self.regionLockGeneralGroupBinding(status.group, policy: policy),
                    help: self.tr("ui.settings.region_lock_general_exclude.help"))
            }
        }

        self.settingsToggleRow(
            self.tr("ui.settings.region_lock_general_block_when_empty"),
            symbol: "exclamationmark.octagon",
            isOn: self.regionLockToggleBinding(\.generalBlockWhenEmpty),
            help: self.tr("ui.settings.region_lock_general_block_when_empty.help"))

        // 账号所属地区：国家选择器（精简列表＋首位「不设置」）；可选、可清空；仅本地比较（D18）。
        RegionLockCountryPickerRow(
            title: self.tr("ui.settings.region_lock_account_region"),
            symbol: "person.text.rectangle",
            selection: policy.accountRegion,
            placeholder: self.tr("ui.settings.region_lock_account_region.none"),
            help: self.tr("ui.settings.region_lock_account_region.help"),
            usesTableList: true,
            allowsNone: true,
            onSelect: { code in
                Task { await self.appViewModel.updateRegionLockSettings { $0.accountRegion = code } }
            })
    }

    private func regionLockGeneralGroupBinding(
        _ group: String, policy: RegionLockPolicyRecord) -> Binding<Bool>
    {
        Binding(
            get: { !policy.generalExcludedGroups.contains(group) },
            set: { included in
                Task {
                    await self.appViewModel.updateRegionLockSettings { record in
                        if included {
                            record.generalExcludedGroups.removeAll { $0 == group }
                        } else if !record.generalExcludedGroups.contains(group) {
                            record.generalExcludedGroups.append(group)
                        }
                    }
                }
            })
    }

    private func regionLockProbeIntervalText(_ hours: Int) -> String {
        hours == 0
            ? self.tr("ui.settings.region_lock_probe_interval.manual")
            : self.tr("ui.settings.region_lock_probe_interval.hours", hours)
    }

    private func regionLockDriftActionText(_ action: RegionLockDriftAction) -> String {
        switch action {
        case .notifyOnly:
            self.tr("ui.settings.region_lock_drift_action.notify_only")
        case .notifyAndRecheck:
            self.tr("ui.settings.region_lock_drift_action.notify_recheck")
        case .notifyRecheckAndBlock:
            self.tr("ui.settings.region_lock_drift_action.notify_recheck_block")
        }
    }

    /// 下拉行（沿用 settingsSelectionRow 形态；该组件为文件私有，这里经 settingsMenuRow 复用）。
    private func regionLockSelectionRow(
        _ configuration: RegionLockSelectionConfiguration<some Hashable>) -> some View
    {
        self.settingsMenuRow(
            configuration.title,
            symbol: configuration.symbol,
            valueText: configuration.valueText,
            help: configuration.help)
        { dismiss in
            ForEach(configuration.options, id: \.self) { option in
                AttachedPopoverMenuItem(
                    title: configuration.optionTitle(option),
                    selected: configuration.isSelected(option))
                {
                    configuration.onSelect(option)
                    dismiss()
                }
            }
        }
    }

    // MARK: - 持续状态区

    @ViewBuilder
    private func regionLockStatusArea(_ policy: RegionLockPolicyRecord) -> some View {
        let state = self.appViewModel.regionLockState
        let hasConflict = state.hints.contains { $0.kind == .manualConflict && $0.group == policy.group }
        VStack(alignment: .leading, spacing: T.space4) {
            if let key = AppViewModel.regionLockGroupBadgeKey(
                phase: state.phase,
                blockedReason: state.blockedReason,
                ipv4Only: !policy.probeIPv6,
                hasManualConflict: hasConflict)
            {
                let text = key == "ui.proxy.region_lock_badge"
                    ? self.tr(key, state.expectedCountry)
                    : self.tr(key)
                HStack(spacing: T.space6) {
                    Image(systemName: self.regionLockPhaseSymbol(state.phase))
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(self.regionLockPhaseTint(state.phase))
                    Text(text)
                        .font(.app(size: T.FontSize.caption, weight: .medium))
                        .foregroundStyle(self.regionLockPhaseTint(state.phase))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, T.space6)
            }

            // 阻断（拒绝产物）时的原因提示行：环境不一致带字段级原因，其次尚无核验记录。
            if state.phase == .blocked,
               let hintKey = AppViewModel.regionLockBlockedReasonHintKey(
                   blockedReason: state.blockedReason,
                   environmentUnequivalenceReason: state.environmentUnequivalenceReason)
            {
                if let failure = state.environmentUnequivalenceReason {
                    self.regionLockHintRow(
                        self.tr(hintKey, failure.reasonText(t: { key, args in
                            L10n.t(key, language: self.appViewModel.uiLanguage, args: args)
                        })),
                        symbol: "exclamationmark.shield")
                } else {
                    self.regionLockHintRow(self.tr(hintKey), symbol: "exclamationmark.shield")
                }
            }

            self.regionLockValueRow(
                self.tr("ui.settings.region_lock_expected_country"),
                value: state.expectedCountry.isEmpty ? self.tr("ui.common.unknown") : state.expectedCountry)
            self.regionLockValueRow(
                self.tr("ui.settings.region_lock_measured_country"),
                value: state.measuredCountries.isEmpty
                    ? self.tr("ui.common.unknown")
                    : state.measuredCountries.sorted().joined(separator: ", "))
            self.regionLockValueRow(
                self.tr("ui.settings.region_lock_last_verified"),
                value: state.lastVerifiedAt.map { ValueFormatter.dateTime($0) } ?? self.tr("ui.common.unknown"))
            if policy.probeIntervalHours > 0 {
                self.regionLockValueRow(
                    self.tr("ui.settings.region_lock_next_recheck"),
                    value: state.nextRecheckAt.map { ValueFormatter.dateTime($0) } ?? self.tr("ui.common.unknown"))
            }
            if let progress = state.progress {
                self.regionLockHintRow(
                    self.tr("ui.settings.region_lock_progress", progress.completed, progress.total),
                    symbol: "arrow.triangle.2.circlepath")
            }
            if state.driftPendingConfirmation {
                self.regionLockHintRow(
                    self.tr("ui.settings.region_lock_drift_pending"),
                    symbol: "exclamationmark.shield")
            }

            HStack(spacing: T.space4) {
                Button {
                    Task { await self.appViewModel.regionLockRequestManualProbe() }
                } label: {
                    Label(self.tr("ui.proxy.region_lock_recheck"), systemImage: "arrow.clockwise")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                // 链路图入口（本按钮只在非远程分支渲染，远程态无此入口）。
                Button {
                    self.appViewModel.presentRegionLockLinkGraph()
                } label: {
                    Label(
                        self.tr("ui.proxy.region_lock_link_graph"),
                        systemImage: "point.3.connected.trianglepath.dotted")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                if state.driftPendingConfirmation {
                    Button {
                        Task { await self.appViewModel.confirmRegionLockDriftRecovery() }
                    } label: {
                        Label(self.tr("ui.proxy.region_lock_confirm_recovery"), systemImage: "checkmark.shield")
                    }
                    .appBorderedButtonStyle()
                    .controlSize(.small)
                }

                Spacer(minLength: 0)

                Button {
                    Task { await self.appViewModel.disableRegionLock() }
                } label: {
                    Label(self.tr("ui.proxy.region_lock_unlock"), systemImage: "lock.open")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
            .padding(.horizontal, T.space6)

            // 通用组提示：收窄／未同国／手选不可用／阻断／豁免（持续展示）。
            ForEach(Array(state.hints.enumerated()), id: \.offset) { _, hint in
                self.regionLockHintRow(self.appViewModel.regionLockHintText(hint), symbol: "info.circle")
            }
            if self.appViewModel.regionLockAccountRegionMismatch {
                self.regionLockHintRow(
                    self.tr(
                        "ui.proxy.region_lock_account_mismatch",
                        policy.accountRegion ?? "",
                        state.measuredCountries.sorted().joined(separator: ", ")),
                    symbol: "exclamationmark.circle")
            }
        }
        .padding(.vertical, T.space4)
    }

    private func regionLockValueRow(_ title: String, value: String) -> some View {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)
            Spacer(minLength: 0)
            Text(value)
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
        }
        .menuRowPadding(vertical: 0)
    }

    private func regionLockHintRow(_ text: String, symbol: String) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .foregroundStyle(nativeTertiaryLabel)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .menuRowPadding(vertical: T.space4)
    }

    private func regionLockPhaseSymbol(_ phase: RegionLockPhase) -> String {
        switch phase {
        case .idle: "lock.open"
        case .pendingVerification: "arrow.triangle.2.circlepath"
        case .locked: "lock.fill"
        case .blocked: "exclamationmark.octagon"
        case .applyFailed: "xmark.octagon"
        case .protectionUnconfirmed: "exclamationmark.shield"
        }
    }

    private func regionLockPhaseTint(_ phase: RegionLockPhase) -> Color {
        switch phase {
        case .locked: nativePositive.opacity(T.Opacity.solid)
        case .blocked, .applyFailed: nativeCritical.opacity(T.Opacity.solid)
        case .protectionUnconfirmed: nativeWarning.opacity(T.Opacity.solid)
        case .idle, .pendingVerification: nativeSecondaryLabel
        }
    }
}

// MARK: - 能力边界（L4 第 1／5／10／15／16 项口径，折叠文本）

private struct RegionLockBoundaryView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @State private var isExpanded = false

    var body: some View {
        Button {
            self.isExpanded.toggle()
        } label: {
            HStack(spacing: T.space8) {
                Text(self.tr("ui.settings.region_lock_boundary_title"))
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeSecondaryLabel)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeTertiaryLabel)
                    .rotationEffect(.degrees(self.isExpanded ? 90 : 0))
            }
            .menuRowPadding(vertical: T.space4)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())

        Text(self.tr("ui.settings.region_lock_boundary"))
            .font(.app(size: T.FontSize.caption, weight: .regular))
            .foregroundStyle(nativeSecondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            .menuRowPadding(vertical: T.space4)
            .frame(maxHeight: self.isExpanded ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(self.isExpanded ? 1 : 0)
            .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.isExpanded)
    }
}

// MARK: - 开启确认弹层（系统页开关与代理页一键开启共用）

struct RegionLockEnableConsentView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @State private var group = ""
    @State private var option = ""
    @State private var country = ""
    @State private var groupOptions: [String] = []
    @State private var regionOptions: [RegionLockRegionOption] = []

    /// 当前所选地区的期望国家推导三态（地区选项装配时算出，视图只读；切换地区随
    /// regionOptions 刷新）。
    private var countrySuggestion: RegionLockCountrySuggestion {
        self.regionOptions.first(where: { $0.name == self.option })?.countrySuggestion ?? .unresolved
    }

    private var canConfirm: Bool {
        guard !self.group.isEmpty,
              !self.option.isEmpty,
              !self.country.trimmed.isEmpty
        else { return false }
        // v1.5 件L L2.3c1 评审 M2：选项必须存在于当前区域列表、非空池且可判定
        // （目录不可解析时不可确认，与编排启用复核同口径）。
        guard let selected = self.regionOptions.first(where: { $0.name == self.option }) else { return false }
        return !selected.isEmptyPool && selected.candidateCount != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            // 评审 M3：文本行与组件行同起点（先例件E 弹层单一起点口径；组件行自带 6pt 不动）。
            Text(self.tr("ui.settings.region_lock_enabled"))
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(nativePrimaryLabel)
                .padding(.horizontal, T.space6)

            Text(self.tr("ui.settings.region_lock_enable_notice"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, T.space6)

            Text(self.tr("ui.settings.region_lock_probe_notice"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, T.space6)

            SettingsMenuRow(
                title: self.tr("ui.settings.region_lock_group"),
                symbol: "rectangle.3.group",
                valueText: self.group.isEmpty ? self.tr("ui.common.unknown") : self.group)
            { dismiss in
                ForEach(self.groupOptions, id: \.self) { name in
                    AttachedPopoverMenuItem(title: name, selected: name == self.group) {
                        self.selectGroup(name)
                        dismiss()
                    }
                }
            }

            SettingsMenuRow(
                title: self.tr("ui.settings.region_lock_region"),
                symbol: "globe",
                valueText: self.option.isEmpty ? self.tr("ui.common.unknown") : self.option)
            { dismiss in
                ForEach(self.regionOptions, id: \.name) { region in
                    AttachedPopoverMenuItem(
                        title: region.labelText(t: { self.tr($0) }),
                        selected: region.name == self.option)
                    {
                        self.selectOption(region.name)
                        dismiss()
                    }
                    .disabled(!region.isSelectable)
                }
            }

            RegionLockCountryPickerRow(
                title: self.tr("ui.settings.region_lock_expected_country"),
                symbol: "flag",
                selection: self.country.trimmedNonEmpty,
                placeholder: self.tr("ui.settings.region_lock_country_pick_placeholder"),
                help: self.tr("ui.settings.region_lock_expected_country.help"),
                onSelect: { code in self.country = code ?? "" })

            RegionLockCountryHintRow(suggestion: self.countrySuggestion, selection: self.country.trimmedNonEmpty)

            // 件L 接合点：其它拦截提示在弹层内可见（设置页区既有渲染保留）。
            if let notice = self.appViewModel.regionLockSettingsNotice {
                Text(notice)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, T.space6)
            }

            HStack(spacing: T.space4) {
                Button {
                    self.appViewModel.cancelRegionLockEnable()
                } label: {
                    Label(self.tr("ui.action.cancel"), systemImage: "xmark")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Spacer(minLength: 0)

                Button {
                    self.appViewModel.confirmRegionLockEnable(
                        group: self.group, option: self.option, country: self.country)
                } label: {
                    Label(self.tr("ui.settings.region_lock_enable_confirm"), systemImage: "lock.shield")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(!self.canConfirm)
            }
            .padding(.horizontal, T.space6)
            .padding(.top, T.space2)
        }
        .padding(T.space8)
        .frame(width: 340, alignment: .leading)
        .onAppear {
            let suggestion = self.appViewModel.regionLockEnableDraftSuggestion
            self.groupOptions = self.appViewModel.regionLockSelectableGroups()
            self.group = suggestion?.group ?? self.groupOptions.first ?? ""
            self.regionOptions = self.appViewModel.regionLockRegionOptions(group: self.group)
            self.option = suggestion?.option
                ?? self.regionOptions.first(where: { $0.isSelectable })?.name ?? ""
            self.country = suggestion?.suggestedCountry
                ?? self.regionOptions.first(where: { $0.name == self.option })?.countrySuggestion.derivedCode ?? ""
        }
    }

    private func selectGroup(_ name: String) {
        self.group = name
        self.regionOptions = self.appViewModel.regionLockRegionOptions(group: name)
        if !self.regionOptions.contains(where: { $0.name == self.option }) {
            self.option = self.regionOptions.first(where: { $0.isSelectable })?.name ?? ""
        }
        self.country = self.regionOptions.first(where: { $0.name == self.option })?.countrySuggestion.derivedCode ?? ""
    }

    private func selectOption(_ name: String) {
        self.option = name
        self.country = self.regionOptions.first(where: { $0.name == name })?.countrySuggestion.derivedCode ?? ""
    }
}

// MARK: - 改锁确认弹层（D16：先显示旧目标和新目标，取消零写入）

struct RegionLockChangeConfirmView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let request: RegionLockChangeRequest
    @State private var country = ""

    private var oldTargetText: String {
        self.request.oldCountry.isEmpty
            ? self.request.oldOption
            : "\(self.request.oldOption) (\(self.request.oldCountry))"
    }

    /// 同选项仅改期望国家时用专用文案（避免「X → X」的切换口径歧义）。
    private var confirmMessageText: String {
        if self.request.newOption == self.request.oldOption {
            let draft = self.country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            return self.tr(
                "ui.proxy.region_lock_country_change_confirm",
                self.request.oldOption,
                self.request.oldCountry,
                draft.isEmpty ? self.tr("ui.common.unknown") : draft)
        }
        return self.tr("ui.proxy.region_lock_switch_confirm", self.oldTargetText, self.request.newOption)
    }

    /// v1.5 件L L2.3c1 第三轮复验：同选项且已选国家与现值相同＝幂等无变化不可确认
    /// （换选项同国家不受影响）；空国家码同判（与确认入口同口径）。
    private var canConfirm: Bool {
        AppViewModel.regionLockChangeConfirmable(request: self.request, country: self.country)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            Text(self.confirmMessageText)
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(nativePrimaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, T.space6)

            RegionLockCountryPickerRow(
                title: self.tr("ui.settings.region_lock_expected_country"),
                symbol: "flag",
                selection: self.country.trimmedNonEmpty,
                placeholder: self.tr("ui.settings.region_lock_country_pick_placeholder"),
                help: self.tr("ui.settings.region_lock_expected_country.help"),
                onSelect: { code in self.country = code ?? "" })

            RegionLockCountryHintRow(
                suggestion: self.request.countrySuggestion, selection: self.country.trimmedNonEmpty)

            // 件L 接合点：其它拦截提示在弹层内可见（设置页区既有渲染保留）。
            if let notice = self.appViewModel.regionLockSettingsNotice {
                Text(notice)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, T.space6)
            }

            HStack(spacing: T.space4) {
                Button {
                    self.appViewModel.cancelRegionLockChange()
                } label: {
                    Label(self.tr("ui.action.cancel"), systemImage: "xmark")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Spacer(minLength: 0)

                Button {
                    guard self.canConfirm else { return }
                    self.appViewModel.confirmRegionLockChange(country: self.country)
                } label: {
                    Label(self.tr("ui.proxy.region_lock_change"), systemImage: "lock.rotation")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(!self.canConfirm)
            }
            .padding(.horizontal, T.space6)
            .padding(.top, T.space2)
        }
        .padding(T.space8)
        .frame(width: 340, alignment: .leading)
        .onAppear { self.country = self.request.proposedCountry }
    }
}

// MARK: - 期望国家提示行（推导三态 × 已选／未选，只显示一条）

private struct RegionLockCountryHintRow: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let suggestion: RegionLockCountrySuggestion
    let selection: String?

    private var ambiguousCodes: [String] {
        if case let .ambiguous(codes) = self.suggestion { return codes }
        return []
    }

    var body: some View {
        if let key = RegionLockCountryPickerState.hintKey(suggestion: self.suggestion, selection: self.selection) {
            let isDerived = key == "ui.settings.region_lock_country_pick_hint_derived"
            let text = key == "ui.settings.region_lock_country_pick_hint_ambiguous"
                ? self.tr(
                    key,
                    RegionLockCountryPickerState.ambiguousCandidateText(
                        codes: self.ambiguousCodes, language: self.language))
                : self.tr(key)
            HStack(spacing: T.space6) {
                Image(systemName: isDerived ? "info.circle" : "exclamationmark.triangle")
                    .foregroundStyle(isDerived ? nativeTertiaryLabel : nativeWarning)
                Text(text)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .menuRowPadding(vertical: T.space4)
        }
    }
}

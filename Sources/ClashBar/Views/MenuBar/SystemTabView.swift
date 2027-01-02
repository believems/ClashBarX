import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

private struct SettingsSelectionRowConfiguration<Option: Hashable> {
    let title: String
    let symbol: String
    let valueText: String
    let options: [Option]
    let optionTitle: (Option) -> String
    let isSelected: (Option) -> Bool
    let onSelect: (Option) -> Void
    var help: String?
}

struct SystemTabView: TranslatingView {
    /// 同一视图按 scope 渲染两个 tab：设置（应用偏好、内核设置与维护）与网络（代理端口与接管相关），
    /// 共享全部行组件，避免组件抽协议的成本。
    enum ContentScope {
        case appSettings
        case network
    }

    @EnvironmentObject var appViewModel: AppViewModel
    let scope: ContentScope
    @AppStorage("clashbar.proxy.traffic_overview.visible") var showTrafficOverview: Bool = true
    @State private var isExceptionsExpanded = false
    /// 件L L4：AI 出口高级设置折叠状态记忆（默认收起）。
    @AppStorage(RegionLockUIStateKeys.advancedExpanded) var isRegionLockAdvancedExpanded: Bool = false
    /// 件H：进程覆写管理面板切换。
    @State private var managingProcesses = false

    init(scope: ContentScope) {
        self.scope = scope
    }

    func settingsSection(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            Text(title)
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
                .padding(.leading, T.space8)
                .frame(minHeight: 22)

            VStack(spacing: 0) {
                content()
            }
            .groupedSection()
        }
    }

    /// 守护周期（秒）的字符串视图绑定：输入为 30–86400 的整数时回写。
    private var proxyGuardIntervalText: Binding<String> {
        Binding(
            get: { String(max(30, self.appViewModel.proxyGuardIntervalSeconds)) },
            set: { text in
                guard let value = Int(text.trimmingCharacters(in: .whitespaces)),
                      (30...86400).contains(value) else { return }
                self.appViewModel.proxyGuardIntervalSeconds = value
            })
    }

    private var corpProxyPortText: Binding<String> {
        Binding(
            get: { String(self.appViewModel.corpProxyPort) },
            set: { text in
                guard let value = Int(text.trimmingCharacters(in: .whitespaces)),
                      (1...65535).contains(value) else { return }
                self.appViewModel.corpProxyPort = value
            })
    }

    func settingsRowLabel(symbol: String, title: String) -> some View {
        SettingsRowLabel(symbol: symbol, title: title)
    }

    func settingsToggleRow(
        _ title: String,
        symbol: String,
        isOn: Binding<Bool>,
        isDisabled: Bool = false,
        help: String? = nil) -> some View
    {
        HStack(spacing: T.space8) {
            self.settingsRowLabel(symbol: symbol, title: title)
                .layoutPriority(1)
            Spacer(minLength: 0)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(isDisabled)
        }
        .settingsHelp(help)
        .menuRowPadding(vertical: T.space4)
    }

    private func settingsSelectionRow(
        _ configuration: SettingsSelectionRowConfiguration<some Hashable>) -> some View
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

    func systemProxyExceptionBinding(id: EditableSystemProxyException.ID) -> Binding<String> {
        Binding(
            get: {
                self.appViewModel.systemProxyExceptions.first(where: { $0.id == id })?.value ?? ""
            },
            set: { value in
                guard let index = self.appViewModel.systemProxyExceptions.firstIndex(where: { $0.id == id }) else {
                    return
                }
                self.appViewModel.systemProxyExceptions[index].value = value
            })
    }

    func systemProxyExceptionRow(_ exception: EditableSystemProxyException) -> some View {
        HStack(spacing: T.space4) {
            TextField(
                self.tr("ui.placeholder.system_proxy_exception"),
                text: self.systemProxyExceptionBinding(id: exception.id))
                .appTextField()

            Button {
                self.appViewModel.removeSystemProxyExceptionDraft(id: exception.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(IconButtonStyle(size: 22, destructive: true, showsRestingFill: false))
            .accessibilityLabel(self.tr("ui.action.remove_exception"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func maintenanceActionButton(_ title: String, symbol: String, action: @escaping () async -> Void) -> some View {
        Button {
            Task { await action() }
        } label: {
            Label {
                Text(title)
                    .lineLimit(1)
                    .multilineTextAlignment(.center)
            } icon: {
                Image(systemName: symbol)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBorderedButtonStyle()
        .controlSize(.small)
        .disabled(!self.maintenanceActionEnabled)
        .opacity(self.maintenanceActionEnabled ? 1 : 0.62)
    }

    func proxyGuardOutcomeRow(_ outcome: ProxyGuardProbeOutcome) -> some View {
        let isReachable = outcome == .reachable
        let symbol = isReachable ? "checkmark.circle" : "exclamationmark.triangle"
        let text = switch outcome {
        case .reachable:
            self.tr("ui.settings.proxy_guard_probe_ok")
        case let .failed(consecutiveCount):
            self.tr("ui.settings.proxy_guard_probe_failed", consecutiveCount)
        }
        return HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(isReachable ? nativePositive : nativeWarning)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .menuRowPadding(vertical: 0)
    }

    func settingsFeedbackBanner(text: String, color: Color, symbol: String) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(color)

            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .menuRowPadding(vertical: T.space4)
        .background {
            RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                .fill(nativeControlFill)
                .overlay {
                    RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                        .stroke(color.opacity(0.26), lineWidth: T.stroke)
                }
                .shadow(
                    color: self.nativeShadow.opacity(T.Shadow.standard.opacity),
                    radius: T.Shadow.standard.radius,
                    x: T.Shadow.standard.x,
                    y: T.Shadow.standard.y)
        }
    }

    func statusBarModeLabel(_ mode: StatusBarDisplayMode) -> String {
        switch mode {
        case .iconAndSpeed:
            self.tr("ui.settings.display_mode.icon_and_speed")
        case .iconOnly:
            self.tr("ui.settings.display_mode.icon_only")
        case .speedOnly:
            self.tr("ui.settings.display_mode.speed_only")
        }
    }

    func appearanceModeLabel(_ mode: AppAppearanceMode) -> String {
        switch mode {
        case .system:
            self.tr("ui.settings.appearance.system")
        case .light:
            self.tr("ui.settings.appearance.light")
        case .dark:
            self.tr("ui.settings.appearance.dark")
        }
    }

    var settingsMenuControlWidth: CGFloat {
        SettingsRowMetrics.menuControlWidth
    }

    var settingsPortFieldWidth: CGFloat {
        let contentWidth = T.panelWidth - (T.space8 * 2)
        return min(108, max(92, contentWidth * 0.30))
    }

    var maintenanceActionEnabled: Bool {
        SystemTabViewModel.maintenanceActionEnabled(session: self.appViewModel)
    }

    var geoUpdateActionEnabled: Bool {
        self.appViewModel.isRuntimeRunning && !self.appViewModel.isGeoUpdateInFlight
    }

    var geoUpdateFeedbackSymbol: String? {
        switch self.appViewModel.geoUpdateState {
        case .idle, .updating:
            nil
        case .succeeded:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        }
    }

    var geoUpdateFeedbackColor: Color {
        switch self.appViewModel.geoUpdateState {
        case .succeeded:
            nativePositive.opacity(T.Opacity.solid)
        case .failed:
            nativeCritical.opacity(T.Opacity.solid)
        default:
            nativeSecondaryLabel
        }
    }

    var isSystemProxyExceptionsSyncing: Bool {
        self.appViewModel.settingsSyncingKey == "system-proxy-exceptions"
    }

    var settingsFeedbackState: (message: String, color: Color, symbol: String)? {
        guard let feedback = SystemTabViewModel.feedbackState(session: appViewModel) else { return nil }
        let color: Color = switch feedback.kind {
        case .error:
            nativeCritical.opacity(T.Opacity.solid)
        case .warning:
            nativeWarning.opacity(T.Opacity.solid)
        case .success:
            nativePositive.opacity(T.Opacity.solid)
        }
        return (feedback.message, color, feedback.symbol)
    }

    func editableCoreSettingBinding(_ setting: AppViewModel.EditableCoreSetting) -> Binding<Bool> {
        Binding(
            get: { self.appViewModel.boolValue(for: setting) },
            set: { value in
                Task { await self.appViewModel.applyEditableCoreSetting(setting, to: value) }
            })
    }

    var body: some View {
        let isRemote = self.appViewModel.isRemoteTarget
        let proxyPortFields: [(titleKey: String, symbol: String, text: Binding<String>, help: String?)] = [
            (
                "ui.settings.port.port",
                "network",
                $appViewModel.settingsPort,
                self.tr("ui.settings.port.port.help")),
            (
                "ui.settings.port.socks",
                "wave.3.right",
                self.$appViewModel.settingsSocksPort,
                self.tr("ui.settings.port.socks.help")),
            (
                "ui.settings.port.mixed",
                "arrow.triangle.merge",
                self.$appViewModel.settingsMixedPort,
                self.tr("ui.settings.port.mixed.help")),
            (
                "ui.settings.port.redir",
                "arrowshape.turn.up.right",
                self.$appViewModel.settingsRedirPort,
                self.tr("ui.settings.port.redir.help")),
            (
                "ui.settings.port.tproxy",
                "shield.lefthalf.filled",
                self.$appViewModel.settingsTProxyPort,
                self.tr("ui.settings.port.tproxy.help")),
        ]
        let localOnlyItems: [(id: String, title: String, symbol: String, isOn: Binding<Bool>)] = [
            (
                "launch-at-login",
                tr("ui.settings.launch_at_login"),
                "person.crop.circle.badge.checkmark",
                Binding(
                    get: { self.appViewModel.launchAtLoginEnabled },
                    set: { self.appViewModel.applyLaunchAtLogin($0) })),
            (
                "auto-start-core",
                tr("ui.settings.auto_start_core"),
                "power.circle",
                Binding(
                    get: { self.appViewModel.autoStartCoreEnabled },
                    set: { self.appViewModel.autoStartCoreEnabled = $0 })),
        ]
        let autoEnableSystemProxyTitle = isRemote
            ? "\(tr("ui.settings.auto_enable_system_proxy")) (\(tr("ui.machine.local_label")))"
            : tr("ui.settings.auto_enable_system_proxy")
        // 件M M7（D23／D24）：两个停摆处置开关，本机设置，远程目标下带「（本机）」
        // 后缀且不可改。
        let keepWhenCoreStopsTitle = isRemote
            ? "\(tr("ui.settings.system_proxy_keep_when_core_stops")) (\(tr("ui.machine.local_label")))"
            : tr("ui.settings.system_proxy_keep_when_core_stops")
        let keepDanglingOnLaunchTitle = isRemote
            ? "\(tr("ui.settings.system_proxy_keep_dangling_on_launch")) (\(tr("ui.machine.local_label")))"
            : tr("ui.settings.system_proxy_keep_dangling_on_launch")
        let coreToggleItems: [(title: String, symbol: String, isOn: Binding<Bool>, help: String?)] = [
            (
                self.tr("ui.settings.allow_lan"),
                "network",
                self.editableCoreSettingBinding(.allowLan),
                self.tr("ui.settings.allow_lan.help")),
            (
                self.tr("ui.settings.ipv6"),
                "globe",
                self.editableCoreSettingBinding(.ipv6),
                self.tr("ui.settings.ipv6.help")),
            (
                self.tr("ui.settings.tcp_concurrent"),
                "point.3.connected.trianglepath.dotted",
                self.editableCoreSettingBinding(.tcpConcurrent),
                self.tr("ui.settings.tcp_concurrent.help")),
        ]
        let maintenanceActions: [(titleKey: String, symbol: String, action: @MainActor () async -> Void)] = [
            (
                "ui.action.flush_fakeip_cache",
                "externaldrive.badge.minus",
                { await self.appViewModel.flushFakeIPCache() }),
            (
                "ui.action.flush_dns_cache",
                "network.badge.shield.half.filled",
                { await self.appViewModel.flushDNSCache() }),
        ]
        let selectedLogLevel = self.appViewModel.stringValue(for: .logLevel)
        let systemProxyExceptionsTitle = isRemote
            ? "\(tr("ui.section.system_proxy_exceptions")) (\(tr("ui.machine.local_label")))"
            : self.tr("ui.section.system_proxy_exceptions")

        return VStack(alignment: .leading, spacing: T.space6) {
            if self.scope == .appSettings, self.managingProcesses {
                ProcessPanel { self.managingProcesses = false }
            }
            if self.scope == .appSettings, !self.managingProcesses {
                self.settingsSection(
                    isRemote ? self.tr("ui.section.local_app_settings") : self.tr("ui.section.basic_settings"))
                {
                    ForEach(localOnlyItems, id: \.id) { item in
                        self.settingsToggleRow(
                            isRemote ? "\(item.title) (\(self.tr("ui.machine.local_label")))" : item.title,
                            symbol: item.symbol,
                            isOn: item.isOn)
                    }
                    self.settingsToggleRow(
                        autoEnableSystemProxyTitle,
                        symbol: "arrow.triangle.branch",
                        isOn: self.$appViewModel.autoEnableSystemProxyOnLaunch,
                        help: self.tr("ui.settings.auto_enable_system_proxy.help"))
                    self.settingsToggleRow(
                        keepWhenCoreStopsTitle,
                        symbol: "pause.circle",
                        isOn: self.$appViewModel.keepSystemProxyWhenCoreStops,
                        isDisabled: isRemote,
                        help: self.tr("ui.settings.system_proxy_keep_when_core_stops.help"))
                    self.settingsToggleRow(
                        keepDanglingOnLaunchTitle,
                        symbol: "tray.and.arrow.down",
                        isOn: self.$appViewModel.keepDanglingSystemProxyOnLaunch,
                        isDisabled: isRemote,
                        help: self.tr("ui.settings.system_proxy_keep_dangling_on_launch.help"))
                    self.settingsSelectionRow(.init(
                        title: self.tr("ui.settings.app_mode"),
                        symbol: "rectangle.connected.to.line.below",
                        valueText: self.tr((self.appViewModel.remoteMachineStore.startupMode ?? .local).titleKey),
                        options: StartupMode.allCases,
                        optionTitle: { self.tr($0.titleKey) },
                        isSelected: { (self.appViewModel.remoteMachineStore.startupMode ?? .local) == $0 },
                        onSelect: { selection in
                            Task { await self.appViewModel.setAppMode(selection) }
                        }))
                        .disabled(!self.appViewModel.canSwitchMachine)
                    self.settingsSelectionRow(.init(
                        title: self.tr("ui.settings.menu_bar_style"),
                        symbol: "menubar.rectangle",
                        valueText: self.statusBarModeLabel(self.appViewModel.statusBarDisplayMode),
                        options: StatusBarDisplayMode.allCases,
                        optionTitle: self.statusBarModeLabel,
                        isSelected: { self.appViewModel.statusBarDisplayMode == $0 },
                        onSelect: { self.appViewModel.statusBarDisplayMode = $0 }))
                    self.settingsToggleRow(
                        self.tr("ui.settings.show_traffic_overview"),
                        symbol: "chart.xyaxis.line",
                        isOn: self.$showTrafficOverview)
                    self.settingsSelectionRow(.init(
                        title: self.tr("ui.settings.language"),
                        symbol: "character.book.closed",
                        valueText: self.appViewModel.uiLanguage == .zhHans ? self.tr("ui.language.zh_hans") : self
                            .tr("ui.language.en"),
                        options: AppLanguage.allCases,
                        optionTitle: { $0 == .zhHans ? self.tr("ui.language.zh_hans") : self.tr("ui.language.en") },
                        isSelected: { self.appViewModel.uiLanguage == $0 },
                        onSelect: self.appViewModel.setUILanguage))
                    self.settingsSelectionRow(.init(
                        title: self.tr("ui.settings.appearance"),
                        symbol: "circle.lefthalf.filled",
                        valueText: self.appearanceModeLabel(self.appViewModel.appearanceMode),
                        options: AppAppearanceMode.allCases,
                        optionTitle: self.appearanceModeLabel,
                        isSelected: { self.appViewModel.appearanceMode == $0 },
                        onSelect: self.appViewModel.setAppearanceMode))
                    self.processOverrideEntryCard
                }
                .task(id: self.appViewModel.processSourceKey) {
                    await self.appViewModel.openProcessSession()
                }
            }

            if self.scope == .network {
                self.settingsSection(
                    self.tr("ui.section.proxy_ports"))
                {
                    VStack(alignment: .leading, spacing: T.space4) {
                        ForEach(proxyPortFields, id: \.titleKey) { item in
                            self.settingsPortFieldRow(
                                self.tr(item.titleKey),
                                symbol: item.symbol,
                                text: item.text,
                                help: item.help)
                        }
                    }
                    .padding(.vertical, T.space4)
                }

                self.settingsSection(systemProxyExceptionsTitle) {
                    Button {
                        self.isExceptionsExpanded.toggle()
                    } label: {
                        HStack(spacing: T.space8) {
                            self.settingsRowLabel(
                                symbol: "arrowshape.turn.up.right.circle",
                                title: systemProxyExceptionsTitle)
                                .layoutPriority(1)
                            Spacer(minLength: 0)
                            HStack(spacing: T.space2) {
                                let count = self.appViewModel.systemProxyExceptions.count
                                if count > 0 {
                                    Text("\(count)")
                                        .foregroundStyle(nativeSecondaryLabel)
                                        .lineLimit(1)
                                }
                                Image(systemName: "chevron.right")
                                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                                    .foregroundStyle(nativeTertiaryLabel)
                                    .rotationEffect(.degrees(self.isExceptionsExpanded ? 90 : 0))
                            }
                            .font(.app(size: T.FontSize.caption, weight: .medium))
                        }
                        .menuRowPadding(vertical: T.space4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                    .help(self.tr("ui.section.system_proxy_exceptions.help"))

                    VStack(alignment: .leading, spacing: T.space4) {
                        Text(self.tr("ui.settings.system_proxy_exceptions_hint"))
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(nativeSecondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)

                        if self.appViewModel.systemProxyExceptions.isEmpty {
                            Text(self.tr("ui.settings.system_proxy_exceptions_empty"))
                                .font(.app(size: T.FontSize.body, weight: .regular))
                                .foregroundStyle(nativeSecondaryLabel)
                        } else {
                            VStack(alignment: .leading, spacing: T.space4) {
                                ForEach(self.appViewModel.systemProxyExceptions) { item in
                                    self.systemProxyExceptionRow(item)
                                }
                            }
                        }

                        HStack(spacing: T.space4) {
                            TextField(
                                self.tr("ui.placeholder.system_proxy_exception"),
                                text: self.$appViewModel.systemProxyNewException)
                                .appTextField()
                                .onSubmit {
                                    self.appViewModel.addSystemProxyExceptionDraft()
                                }

                            Button(self.tr("ui.action.add_exception")) {
                                self.appViewModel.addSystemProxyExceptionDraft()
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                            .disabled(!self.appViewModel.canAddSystemProxyException || self
                                .isSystemProxyExceptionsSyncing)
                        }

                        HStack(spacing: T.space4) {
                            Button {
                                self.appViewModel.restoreDefaultSystemProxyExceptionsDraft()
                            } label: {
                                Label(self.tr("ui.action.restore_defaults"), systemImage: "arrow.counterclockwise")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                            .disabled(self.isSystemProxyExceptionsSyncing)

                            Button {
                                Task { await self.appViewModel.saveSystemProxyExceptions() }
                            } label: {
                                Label(self.tr("ui.action.save_exceptions"), systemImage: "checkmark.circle")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                            .disabled(self.isSystemProxyExceptionsSyncing)
                        }
                    }
                    .menuRowPadding(vertical: T.space4)
                    .frame(maxHeight: self.isExceptionsExpanded ? .infinity : 0, alignment: .top)
                    .clipped()
                    .opacity(self.isExceptionsExpanded ? 1 : 0)
                }
                .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.isExceptionsExpanded)

                self.settingsSection(self.tr("ui.section.proxy_guard")) {
                    self.settingsToggleRow(
                        self.tr("ui.settings.proxy_guard_enabled"),
                        symbol: "shield.checkerboard",
                        isOn: self.$appViewModel.proxyGuardEnabled,
                        help: self.tr("ui.settings.proxy_guard_enabled.help"))

                    if self.appViewModel.proxyGuardEnabled {
                        VStack(alignment: .leading, spacing: T.space4) {
                            self.settingsPortFieldRow(
                                self.tr("ui.settings.proxy_guard_interval"),
                                symbol: "timer",
                                text: self.proxyGuardIntervalText,
                                help: self.tr("ui.settings.proxy_guard_interval.help"))

                            // v1.5 件L L1（D11）：手动选择恒定——手选组在节点不可用时只提示、不自动切换。
                            self.settingsToggleRow(
                                self.tr("ui.settings.proxy_guard_respect_manual"),
                                symbol: "hand.raised.fill",
                                isOn: self.$appViewModel.proxyGuardRespectManual,
                                help: self.tr("ui.settings.proxy_guard_respect_manual.help"))

                            // v1.5 件L L1（D19）：守护阈值设置项（判定与文案共用）。
                            self.settingsPortFieldRow(
                                self.tr("ui.settings.proxy_guard_failure_threshold"),
                                symbol: "exclamationmark.triangle",
                                text: self.proxyGuardFailureThresholdText)

                            self.settingsPortFieldRow(
                                self.tr("ui.settings.proxy_guard_dialerror_threshold"),
                                symbol: "wifi.exclamationmark",
                                text: self.proxyGuardDialErrorThresholdText)

                            Button {
                                Task { await self.appViewModel.proxyGuardProbe() }
                            } label: {
                                Label(
                                    self.appViewModel.isProxyGuardProbing
                                        ? self.tr("ui.action.proxy_guard_check_running")
                                        : self.tr("ui.action.proxy_guard_check_now"),
                                    systemImage: "bolt.badge.clock")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                            .disabled(!self.appViewModel.isRuntimeRunning || self.appViewModel.isProxyGuardProbing)
                            .padding(.horizontal, T.space6)

                            if let outcome = self.appViewModel.proxyGuardLastProbeOutcome {
                                self.proxyGuardOutcomeRow(outcome)
                            }
                        }
                        .padding(.vertical, T.space4)
                    } else {
                        HStack(spacing: T.space6) {
                            Image(systemName: "info.circle")
                                .foregroundStyle(nativeTertiaryLabel)
                            Text(self.tr("ui.settings.proxy_guard_disabled_hint"))
                                .font(.app(size: T.FontSize.caption, weight: .regular))
                                .foregroundStyle(nativeSecondaryLabel)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .menuRowPadding(vertical: T.space4)
                    }
                }
                .onChange(of: self.appViewModel.proxyGuardEnabled) { enabled in
                    if enabled {
                        self.appViewModel.startProxyGuardIfNeeded()
                    } else {
                        self.appViewModel.stopProxyGuard()
                    }
                }

                // 内核内存守护（MEMORY_GUARD_SPEC r3）：见文末 extension 的 memoryGuardSection。
                self.memoryGuardSection

                // 内网前置代理（Issue #2）：悬停开关行出功能说明，勾选启用后才展开字段，字段回车确认后重载生效。
                self.settingsSection(self.tr("ui.section.corp_proxy")) {
                    self.settingsToggleRow(
                        self.tr("ui.settings.corp_proxy_enabled"),
                        symbol: "building.columns",
                        isOn: self.$appViewModel.corpProxyEnabled,
                        help: self.tr("ui.settings.corp_proxy_hint"))

                    if self.appViewModel.corpProxyEnabled {
                        VStack(alignment: .leading, spacing: T.space4) {
                            HStack(spacing: T.space8) {
                                self.settingsRowLabel(
                                    symbol: "server.rack",
                                    title: self.tr("ui.settings.corp_proxy_host"))
                                    .layoutPriority(1)
                                Spacer(minLength: 0)
                                TextField(
                                    self.tr("ui.placeholder.corp_proxy_host"),
                                    text: self.$appViewModel.corpProxyHost)
                                    .appTextField()
                                    .frame(width: 180, alignment: .trailing)
                                    .onSubmit {
                                        Task { await self.appViewModel.reloadForCorpProxyChange() }
                                    }
                            }
                            .padding(.horizontal, T.space6)

                            self.settingsPortFieldRow(
                                self.tr("ui.settings.corp_proxy_port"),
                                symbol: "number",
                                text: self.corpProxyPortText)

                            HStack(spacing: T.space8) {
                                self.settingsRowLabel(
                                    symbol: "person.text.rectangle",
                                    title: self.tr("ui.settings.corp_proxy_username"))
                                    .layoutPriority(1)
                                Spacer(minLength: 0)
                                TextField(
                                    self.tr("ui.placeholder.corp_proxy_optional"),
                                    text: self.$appViewModel.corpProxyUsername)
                                    .appTextField()
                                    .frame(width: 180, alignment: .trailing)
                                    .onSubmit {
                                        Task { await self.appViewModel.reloadForCorpProxyChange() }
                                    }
                            }
                            .padding(.horizontal, T.space6)

                            HStack(spacing: T.space8) {
                                self.settingsRowLabel(
                                    symbol: "lock.rectangle",
                                    title: self.tr("ui.settings.corp_proxy_password"))
                                    .layoutPriority(1)
                                Spacer(minLength: 0)
                                SecureField(
                                    self.tr("ui.placeholder.corp_proxy_optional"),
                                    text: self.$appViewModel.corpProxyPassword)
                                    .appTextField()
                                    .frame(width: 180, alignment: .trailing)
                                    .onSubmit {
                                        Task { await self.appViewModel.reloadForCorpProxyChange() }
                                    }
                            }
                            .padding(.horizontal, T.space6)
                        }
                        .padding(.vertical, T.space4)
                    }
                }
                .onChange(of: self.appViewModel.corpProxyEnabled) { _ in
                    Task { await self.appViewModel.reloadForCorpProxyChange() }
                }

                ServiceChecksSectionView()

                // v1.5 件L L4（D-2）：AI 出口设置卡在上（状态摘要），检测块在下（核验明细）。
                self.regionLockSection

                // 件E（CORE_UPGRADE_SPEC r6）：出口 IP 与 AI 地区检测（吸收锁定核验子块）。
                ExitRegionSectionView()
            }

            if self.scope == .appSettings {
                self.settingsSection(
                    isRemote ? self.tr("ui.section.core_settings_remote") : self.tr("ui.section.core_settings"))
                {
                    ForEach(coreToggleItems, id: \.title) { item in
                        self.settingsToggleRow(
                            item.title,
                            symbol: item.symbol,
                            isOn: item.isOn,
                            isDisabled: self.appViewModel.isCoreSettingSyncing || self.appViewModel
                                .isCoreUpgradeInFlight,
                            help: item.help)
                    }
                    // Stored by the app, but it closes connections on whichever core is active, so it
                    // sits with the core settings rather than the local-only ones.
                    self.settingsToggleRow(
                        self.tr("ui.settings.close_connections_on_proxy_switch"),
                        symbol: "bolt.horizontal.circle",
                        isOn: self.$appViewModel.closeConnectionsOnProxySwitch,
                        help: self.tr("ui.settings.close_connections_on_proxy_switch.help"))
                    self.settingsSelectionRow(.init(
                        title: self.tr("ui.settings.log_level"),
                        symbol: "text.alignleft",
                        valueText: selectedLogLevel,
                        options: ConfigLogLevel.allCases,
                        optionTitle: \.rawValue,
                        isSelected: { selectedLogLevel.caseInsensitiveCompare($0.rawValue) == .orderedSame },
                        onSelect: { level in
                            Task { await self.appViewModel.applyEditableCoreSetting(.logLevel, to: level.rawValue) }
                        },
                        help: self.tr("ui.settings.log_level.help")))

                    // v1.5 件C：内核通道（稳定版／Alpha）。切换触发件B 本地事务；区分请求值
                    // 与生效值（失败、取消、回滚不写新通道）。仅在本地显示通道和安装动作。
                    if !isRemote {
                        self.settingsSelectionRow(.init(
                            title: self.tr("ui.settings.core_release_channel"),
                            symbol: "arrow.triangle.2.circlepath",
                            valueText: self.coreReleaseChannelValueText,
                            options: CoreReleaseChannel.allCases,
                            optionTitle: { self.coreReleaseChannelOptionTitle($0) },
                            isSelected: { $0 == self.appViewModel.requestedCoreChannel },
                            onSelect: { channel in
                                self.appViewModel.setCoreReleaseChannel(channel)
                            },
                            help: self.coreReleaseChannelHelp))
                    }
                }

                self.settingsSection(
                    self.tr("ui.section.maintenance"))
                {
                    VStack(alignment: .leading, spacing: T.space4) {
                        // 件L 追加A（BOSS 拍板）：升级入口重排——升级内核与更新面板并列首行，
                        // 原四个维护按钮顺延下方；底部小图标入口保留。
                        HStack(spacing: T.space6) {
                            self.coreUpgradeMaintenanceButton
                            self.dashboardUIMaintenanceButton
                        }

                        HStack(spacing: T.space6) {
                            ForEach(maintenanceActions, id: \.titleKey) { item in
                                self.maintenanceActionButton(self.tr(item.titleKey), symbol: item.symbol) {
                                    await item.action()
                                }
                            }
                        }

                        HStack(spacing: T.space6) {
                            Button {
                                Task { await self.appViewModel.upgradeGeo() }
                            } label: {
                                HStack(spacing: T.space4) {
                                    Group {
                                        if self.appViewModel.isGeoUpdateInFlight {
                                            ProgressView()
                                                .controlSize(.mini)
                                        } else if let symbol = self.geoUpdateFeedbackSymbol {
                                            Image(systemName: symbol)
                                                .foregroundStyle(self.geoUpdateFeedbackColor)
                                        } else {
                                            Image(systemName: "arrow.down.circle")
                                        }
                                    }
                                    .frame(width: 16, height: 16)
                                    Text(self.tr("ui.action.update_geo_database"))
                                }
                                .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                            .disabled(!self.geoUpdateActionEnabled)
                            .opacity(self.geoUpdateActionEnabled ? 1 : 0.62)

                            Button {
                                self.appViewModel.showCoreDirectoryInFinder()
                            } label: {
                                Label(self.tr("ui.action.open_core_directory"), systemImage: "folder")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                        }
                    }
                    .menuRowPadding(vertical: T.space4)
                }
            }
        }
        .overlay(alignment: .top) {
            if let feedback = settingsFeedbackState {
                self.settingsFeedbackBanner(
                    text: feedback.message,
                    color: feedback.color,
                    symbol: feedback.symbol)
            }
        }
    }
}

// MARK: - Type + ProcessOverrideEntryCard

extension SystemTabView {
    /// v1.5 件K：升级面板按钮的可用与反馈态（放 extension 以控制 struct 主体行数）。
    var dashboardUIUpgradeActionEnabled: Bool {
        self.appViewModel.isRuntimeRunning && !self.appViewModel.isDashboardUIUpgradeInFlight
    }

    // MARK: - v1.5 件C：内核通道

    /// 请求值与生效值分开显示：切换在途时请求已是新通道、生效仍是旧通道；
    /// 收尾后两者一致。事务失败／取消／回滚后请求值回退到生效值。
    var coreReleaseChannelValueText: String {
        self.coreReleaseChannelOptionTitle(self.appViewModel.requestedCoreChannel)
    }

    var coreReleaseChannelHelp: String? {
        let requested = self.appViewModel.requestedCoreChannel
        let effective = self.appViewModel.effectiveCoreChannel
        if self.appViewModel.isCoreUpgradeInFlight, requested != effective {
            return tr(
                "ui.settings.core_release_channel.help.switching",
                self.coreReleaseChannelOptionTitle(effective))
        }
        return tr("ui.settings.core_release_channel.help")
    }

    var coreReleaseChannelOptionTitle: (CoreReleaseChannel) -> String {
        { channel in
            tr("ui.settings.core_release_channel.\(channel.rawValue)")
        }
    }

    /// 件L 追加A：升级内核维护按钮——复用底部小图标的状态机（可用条件、在途进度、
    /// 结果反馈与帮助），形态与其余维护按钮一致；下载取消入口仍在底部小图标旁。
    var coreUpgradeMaintenanceButton: some View {
        Button {
            Task { await self.appViewModel.upgradeCore() }
        } label: {
            HStack(spacing: T.space4) {
                Group {
                    if self.appViewModel.isCoreUpgradeInFlight {
                        ProgressView()
                            .controlSize(.mini)
                    } else if let symbol = self.coreUpgradeButtonSymbolName {
                        Image(systemName: symbol)
                            .foregroundStyle(self.coreUpgradeButtonTint ?? nativeSecondaryLabel)
                    } else {
                        Image(systemName: "arrow.down.circle")
                    }
                }
                .frame(width: 16, height: 16)
                Text(self.coreUpgradeButtonTitle)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBorderedButtonStyle()
        .controlSize(.small)
        .disabled(!self.isCoreUpgradeActionEnabled)
        .opacity(self.isCoreUpgradeActionEnabled ? 1 : 0.62)
        .help(self.coreUpgradeButtonHelp)
    }

    /// 件L 追加A：更新面板维护按钮（原「升级面板」，从内核设置区移入系统维护区，
    /// 本地与远端共用入口、独立反馈不变）。
    var dashboardUIMaintenanceButton: some View {
        Button {
            Task { await self.appViewModel.upgradeDashboardUI() }
        } label: {
            HStack(spacing: T.space4) {
                Group {
                    if self.appViewModel.isDashboardUIUpgradeInFlight {
                        ProgressView()
                            .controlSize(.mini)
                    } else if let symbol = self.dashboardUIUpgradeFeedbackSymbol {
                        Image(systemName: symbol)
                            .foregroundStyle(self.dashboardUIUpgradeFeedbackColor)
                    } else {
                        Image(systemName: "square.and.arrow.down.on.square")
                    }
                }
                .frame(width: 16, height: 16)
                Text(self.tr("ui.action.upgrade_dashboard_ui"))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBorderedButtonStyle()
        .controlSize(.small)
        .disabled(!self.dashboardUIUpgradeActionEnabled)
        .opacity(self.dashboardUIUpgradeActionEnabled ? 1 : 0.62)
    }

    var dashboardUIUpgradeFeedbackSymbol: String? {
        switch self.appViewModel.dashboardUIUpgradeState {
        case .idle, .running:
            nil
        case .succeeded:
            "checkmark.circle"
        case .failed:
            "exclamationmark.triangle"
        }
    }

    var dashboardUIUpgradeFeedbackColor: Color {
        switch self.appViewModel.dashboardUIUpgradeState {
        case .succeeded:
            nativePositive.opacity(T.Opacity.solid)
        case .failed:
            nativeCritical.opacity(T.Opacity.solid)
        default:
            nativeSecondaryLabel
        }
    }

    /// 件H：进程覆写账本入口卡（上游 SystemTabView processCard 适配本仓行组件形态）。
    var processOverrideEntryCard: some View {
        let count = self.appViewModel.processBook.records.count
        let invalid = self.appViewModel.processSession?.invalid.count ?? 0
        return Button {
            self.managingProcesses = true
        } label: {
            HStack(spacing: T.space8) {
                self.settingsRowLabel(symbol: "app.badge", title: self.tr("process.title"))
                    .layoutPriority(1)
                Spacer(minLength: 0)
                HStack(spacing: T.space2) {
                    if self.appViewModel.isRemoteTarget {
                        Text(self.tr("process.local"))
                    } else {
                        if invalid > 0 {
                            Label(String(invalid), systemImage: "exclamationmark.triangle")
                                .foregroundStyle(nativeWarning)
                        }
                        Text(self.tr(self.appViewModel.processBook.enabled ? "process.on" : "process.off", count))
                    }
                    Image(systemName: "chevron.right")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(nativeTertiaryLabel)
                }
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuRowPadding(vertical: T.space4)
    }

    // MARK: - MemoryGuardSection

    /// 内存守护开关＝档位非零的布尔视图；开启时落最低档 500MB（用户随后可换档）。
    private var memoryGuardOn: Binding<Bool> {
        Binding(
            get: { self.appViewModel.memoryGuardThresholdMB > 0 },
            set: { on in
                self.appViewModel.memoryGuardThresholdMB = on ? 500 : 0
            })
    }

    /// 内存守护阈值档（MEMORY_GUARD_SPEC r3）：0=关（Menu 里不列，关闭走开关）。
    fileprivate struct MemoryGuardChoice {
        let mb: Int
        let key: String
    }

    private var memoryGuardChoices: [MemoryGuardChoice] {
        [
            MemoryGuardChoice(mb: 500, key: "ui.settings.memory_guard_threshold.500mb"),
            MemoryGuardChoice(mb: 1024, key: "ui.settings.memory_guard_threshold.1gb"),
            MemoryGuardChoice(mb: 2048, key: "ui.settings.memory_guard_threshold.2gb"),
            MemoryGuardChoice(mb: 5120, key: "ui.settings.memory_guard_threshold.5gb"),
        ]
    }

    /// 内核内存守护（MEMORY_GUARD_SPEC r3）：阈值档五选，默认关；开启后内存流常开（挂机也守护）。
    private var memoryGuardSection: some View {
        self.settingsSection(self.tr("ui.section.memory_guard")) {
            self.settingsToggleRow(
                self.tr("ui.settings.memory_guard_enabled"),
                symbol: "gauge.with.needle",
                isOn: self.memoryGuardOn,
                help: self.tr("ui.settings.memory_guard_enabled.help"))

            if self.appViewModel.memoryGuardThresholdMB > 0 {
                HStack(spacing: T.space8) {
                    self.settingsRowLabel(
                        symbol: "speedometer",
                        title: self.tr("ui.settings.memory_guard_threshold"))
                    Spacer(minLength: 0)
                    Menu {
                        ForEach(self.memoryGuardChoices, id: \.mb) { choice in
                            Button {
                                self.appViewModel.memoryGuardThresholdMB = choice.mb
                                self.appViewModel.startMemoryGuardIfNeeded()
                            } label: {
                                if choice.mb == self.appViewModel.memoryGuardThresholdMB {
                                    Label(self.tr(choice.key), systemImage: "checkmark")
                                } else {
                                    Text(self.tr(choice.key))
                                }
                            }
                        }
                    } label: {
                        Text(self.tr(self.memoryGuardChoices
                                .first(where: { $0.mb == self.appViewModel.memoryGuardThresholdMB })?
                                .key ?? "ui.settings.memory_guard_threshold.off"))
                            .foregroundStyle(nativeSecondaryLabel)
                    }
                    .fixedSize()
                }
                .settingsHelp(self.tr("ui.settings.memory_guard_threshold.help"))
                .menuRowPadding(vertical: T.space4)
            } else {
                HStack(spacing: T.space6) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(nativeTertiaryLabel)
                    Text(self.tr("ui.settings.memory_guard_disabled_hint"))
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .foregroundStyle(nativeSecondaryLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .menuRowPadding(vertical: T.space4)
            }
        }
        .onChange(of: self.appViewModel.memoryGuardThresholdMB) { mb in
            if mb > 0 {
                self.appViewModel.startMemoryGuardIfNeeded()
            } else {
                self.appViewModel.stopMemoryGuard()
            }
        }
    }
}

// MARK: - 通用设置行组件（放扩展以控制结构体主体长度）

extension SystemTabView {
    func settingsMenuRow(
        _ title: String,
        symbol: String,
        valueText: String,
        controlWidth: CGFloat? = nil,
        popoverWidth: CGFloat? = nil,
        help: String? = nil,
        @ViewBuilder options: @escaping (_ dismiss: @escaping () -> Void) -> some View) -> some View
    {
        SettingsMenuRow(
            title: title,
            symbol: symbol,
            valueText: valueText,
            controlWidth: controlWidth,
            popoverWidth: popoverWidth,
            help: help,
            options: options)
    }

    func settingsPortFieldRow(
        _ title: String,
        symbol: String,
        text: Binding<String>,
        help: String? = nil) -> some View
    {
        HStack(spacing: T.space8) {
            self.settingsRowLabel(symbol: symbol, title: title)
                .layoutPriority(1)

            Spacer(minLength: 0)

            TextField(self.tr("ui.placeholder.port"), text: text)
                .multilineTextAlignment(.trailing)
                .appTextField()
                .frame(width: self.settingsPortFieldWidth, alignment: .trailing)
                .onChange(of: text.wrappedValue) { _ in
                    self.appViewModel.scheduleProxyPortsAutoSaveIfNeeded()
                }
                .onSubmit {
                    Task { await self.appViewModel.applyProxyPorts(autoSaved: true) }
                }
        }
        .settingsHelp(help)
        // 件L 追加E：水平内边距与开关／菜单行同口径（起点一致）；纵向节奏仍由容器提供。
        .menuRowPadding(vertical: 0)
    }
}

// MARK: - v1.5 件L D19 守护阈值输入（放扩展以控制结构体主体长度）

extension SystemTabView {
    /// 连续失败次数阈值，只接受正整数，越界不生效（显示上次有效值）。
    private var proxyGuardFailureThresholdText: Binding<String> {
        Binding(
            get: { String(self.appViewModel.effectiveProxyGuardFailureThreshold) },
            set: { text in
                guard let value = ProxyGuardThresholdValidator.parse(text),
                      value != self.appViewModel.proxyGuardFailureThresholdSetting
                else { return }
                self.appViewModel.proxyGuardFailureThresholdSetting = value
                self.appViewModel.applyProxyGuardThresholdsChanged()
            })
    }

    /// 拨号错误阈值，只接受正整数，越界不生效。
    private var proxyGuardDialErrorThresholdText: Binding<String> {
        Binding(
            get: { String(self.appViewModel.effectiveProxyGuardDialErrorThreshold) },
            set: { text in
                guard let value = ProxyGuardThresholdValidator.parse(text),
                      value != self.appViewModel.proxyGuardDialErrorThresholdSetting
                else { return }
                self.appViewModel.proxyGuardDialErrorThresholdSetting = value
                self.appViewModel.applyProxyGuardThresholdsChanged()
            })
    }
}

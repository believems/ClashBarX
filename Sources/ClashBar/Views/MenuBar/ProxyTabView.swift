import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

struct ProxyTabView: TranslatingView {
    enum ProxyCommandCopyTarget: Equatable {
        case local
        case currentEndpoint
    }

    private struct ConfigMenuItemContext: Identifiable {
        let name: String
        let isRemote: Bool
        let isSelected: Bool
        let remoteState: RemoteConfigMenuState
        let remoteSubtitle: String?
        let boundSSIDs: [String]
        let currentSSID: String?
        let isCurrentSSIDBound: Bool
        let showsPermissionAction: Bool
        let remoteSubscriptionURL: String?
        let itemHelpText: String?
        let ssidBadgeText: String?
        let ssidBadgeHelpText: String?

        var id: String {
            self.name
        }

        var showsSSIDActions: Bool {
            self.currentSSID != nil || self.showsPermissionAction || !self.boundSSIDs.isEmpty
        }

        var showsRemoteCopyAction: Bool {
            self.remoteSubscriptionURL != nil
        }
    }

    @EnvironmentObject var appViewModel: AppViewModel
    @EnvironmentObject var proxyStore: ProxyStore
    @EnvironmentObject var trafficStore: TrafficStore
    @EnvironmentObject var connectionsStore: ConnectionsStore
    @ObservedObject var rootViewModel: ProxyGroupsViewModel

    @AppStorage("clashbar.proxy.group.sort_nodes_by_latency") var sortGroupNodesByLatency: Bool = false
    @AppStorage("clashbar.proxy.group.show_latency_history") var showLatencyHistory: Bool = false
    @AppStorage("clashbar.proxy.group.hide_hidden") var hideHiddenProxyGroups: Bool = true
    @AppStorage("clashbar.proxy.providers.collapsed") var isProxyProvidersCollapsed: Bool = false
    /// 节点页顶部流量概览（速率/总量/连接数/内存摘要）的总开关，设置页可切换。
    @AppStorage("clashbar.proxy.traffic_overview.visible") var showTrafficOverview: Bool = true

    @State var copiedProxyCommandTarget: ProxyCommandCopyTarget?
    @State var proxyCommandCopyResetTask: Task<Void, Never>?

    var body: some View {
        self.proxyTabBody
            .onDisappear {
                self.proxyCommandCopyResetTask?.cancel()
                self.proxyCommandCopyResetTask = nil
            }
    }

    func handleCopyProxyCommand(_ target: ProxyCommandCopyTarget, action: () -> Void) {
        action()

        self.proxyCommandCopyResetTask?.cancel()
        self.proxyCommandCopyResetTask = nil

        withAnimation(.snappy(duration: 0.16)) {
            self.copiedProxyCommandTarget = target
        }

        self.proxyCommandCopyResetTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 1_600_000_000)
            } catch {
                return
            }

            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.16)) {
                self.copiedProxyCommandTarget = nil
            }
            self.proxyCommandCopyResetTask = nil
        }
    }

    var quickRowTrailingColumnWidth: CGFloat {
        let contentWidth = T.panelWidth - (T.space8 * 2)
        return min(170, max(126, contentWidth * 0.44))
    }

    private func configMenuLeadingSymbol(for context: ConfigMenuItemContext) -> String {
        context.isRemote ? "link" : "doc.text"
    }

    private func configMenuLeadingTint(for context: ConfigMenuItemContext) -> Color {
        self.nativeSecondaryLabel
    }

    private func configMenuRemoteSubtitle(state: RemoteConfigMenuState) -> String? {
        ValueFormatter.remoteConfigMenuStatusLine(
            autoUpdateEnabled: state.autoUpdateEnabled,
            nextUpdateAt: state.nextUpdateAt,
            lastUpdateAt: state.updatedAt,
            language: self.appViewModel.uiLanguage)
            ?? state.updatedAt.map(ValueFormatter.dateTime)
            ?? "--"
    }

    private func configMenuSSIDBadgeText(for ssids: [String]) -> String? {
        guard !ssids.isEmpty else { return nil }
        let joined = ssids.joined(separator: ", ")
        if joined.count <= 22 {
            return joined
        }
        guard let firstSSID = ssids.first else { return nil }
        let remainingCount = ssids.count - 1
        guard remainingCount > 0 else { return firstSSID }
        return "\(firstSSID) +\(remainingCount)"
    }

    private func configMenuSSIDBadgeTint(for context: ConfigMenuItemContext) -> Color {
        context.isCurrentSSIDBound
            ? self.nativePositive.opacity(T.Opacity.solid)
            : self.nativeSecondaryLabel
    }

    private func configMenuItemHelpText(ssidHelpText: String?, remoteSubtitle: String?) -> String? {
        let parts = [ssidHelpText, remoteSubtitle]
            .compactMap { $0?.trimmedNonEmpty }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: "\n")
    }

    private func makeConfigMenuItemContext(for name: String) -> ConfigMenuItemContext {
        let remoteSubscription = self.appViewModel.remoteConfigSubscriptions[name]
        let isRemote = remoteSubscription != nil
        let remoteState = self.appViewModel.remoteConfigMenuState(for: name)
        let remoteSubtitle = isRemote ? self.configMenuRemoteSubtitle(state: remoteState) : nil
        let normalizedConfigFileName = name.trimmed
        let boundSSIDs = self.appViewModel.ssidStrategyRules
            .filter { $0.configFileName == normalizedConfigFileName }
            .map(\.ssid)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        let currentSSID = self.appViewModel.ssidStrategyCurrentSSID?.trimmedNonEmpty
        let isCurrentSSIDBound = currentSSID.map { boundSSIDs.contains($0) } ?? false
        let showsPermissionAction = self.appViewModel.ssidStrategyEnabled
            && currentSSID == nil
            && self.appViewModel.ssidStrategyAuthorizationStatus == .notDetermined
        let ssidBadgeHelpText = boundSSIDs.isEmpty
            ? nil
            : self.tr("ui.quick.ssid.bound_label", boundSSIDs.joined(separator: ", "))

        return ConfigMenuItemContext(
            name: name,
            isRemote: isRemote,
            isSelected: name == self.appViewModel.selectedConfigName,
            remoteState: remoteState,
            remoteSubtitle: remoteSubtitle,
            boundSSIDs: boundSSIDs,
            currentSSID: currentSSID,
            isCurrentSSIDBound: isCurrentSSIDBound,
            showsPermissionAction: showsPermissionAction,
            remoteSubscriptionURL: remoteSubscription?.urlString.trimmedNonEmpty,
            itemHelpText: self.configMenuItemHelpText(
                ssidHelpText: ssidBadgeHelpText,
                remoteSubtitle: remoteSubtitle),
            ssidBadgeText: self.configMenuSSIDBadgeText(for: boundSSIDs),
            ssidBadgeHelpText: ssidBadgeHelpText)
    }

    private func ssidStrategyMenuStatusText() -> String {
        self.appViewModel.isSSIDStrategyAuthorized
            ? self.appViewModel.ssidStrategyCurrentSSIDText()
            : self.appViewModel.ssidStrategyAuthorizationStatusText()
    }

    private func ssidStrategyMenuUsageHint() -> String {
        self.tr("ui.quick.ssid.usage_hint")
    }

    private func configMenuItemContexts() -> [ConfigMenuItemContext] {
        self.appViewModel.availableConfigFileNames
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { self.makeConfigMenuItemContext(for: $0) }
    }

    private func configMenuSectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.app(size: T.FontSize.caption, weight: .bold))
            .foregroundStyle(self.nativeSecondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, T.space6)
            .padding(.top, T.space2)
            .padding(.bottom, T.space1)
            .textCase(.uppercase)
    }

    private func configMenuItem(for context: ConfigMenuItemContext, dismiss: @escaping () -> Void) -> some View {
        ConfigMenuItemView(
            title: context.name,
            leadingSymbol: self.configMenuLeadingSymbol(for: context),
            leadingTint: self.configMenuLeadingTint(for: context),
            selected: context.isSelected,
            subtitle: context.isRemote ? context.remoteSubtitle : nil,
            itemHelpText: context.itemHelpText,
            ssidBadgeText: context.ssidBadgeText,
            ssidBadgeTint: self.configMenuSSIDBadgeTint(for: context),
            ssidBadgeHelpText: context.ssidBadgeHelpText,
            mergeBadgeText: self.appViewModel.hasSubscriptionMergeOverride(forConfigName: context.name)
                ? self.tr("ui.merge.badge")
                : nil,
            refreshPhase: context.isRemote ? context.remoteState.phase : nil,
            refreshHelpText: [self.tr("ui.action.refresh"), context.remoteSubtitle]
                .compactMap { $0?.trimmedNonEmpty }
                .joined(separator: "\n"),
            refreshingAccessibilityLabel: self.tr("ui.quick.remote.refreshing"),
            refreshFailedHelpText: self.tr("ui.quick.remote.refresh_failed"))
        {
            dismiss()
            Task { await self.appViewModel.selectConfigFile(named: context.name) }
        } onRefresh: {
            Task { await self.appViewModel.refreshRemoteConfigFile(named: context.name) }
        }
        .contextMenu {
            if let currentSSID = context.currentSSID {
                Button(
                    context.isCurrentSSIDBound
                        ? self.tr("ui.quick.ssid.unbind_current_named", currentSSID)
                        : self.tr("ui.quick.ssid.bind_current_named", currentSSID))
                {
                    self.appViewModel.toggleCurrentSSIDBinding(for: context.name)
                }
            } else if context.showsPermissionAction {
                Button(self.tr("ui.quick.ssid.request_permission")) {
                    self.appViewModel.refreshSSIDStrategyState(requestAuthorizationIfNeeded: true)
                }
            }

            ForEach(context.boundSSIDs, id: \.self) { ssid in
                Button(self.tr("ui.quick.ssid.unbind_named", ssid)) {
                    self.appViewModel.removeSSIDStrategyBinding(ssid: ssid)
                }
            }

            if context.showsSSIDActions {
                Divider()
            }

            if let urlString = context.remoteSubscriptionURL {
                Button(self.tr("ui.action.copy_subscription_url")) {
                    self.appViewModel.copyTextToPasteboard(urlString)
                }
            }

            if context.showsSSIDActions || context.showsRemoteCopyAction {
                Divider()
            }

            Button(self.tr("ui.merge.editor.open")) {
                dismiss()
                self.appViewModel.openSubscriptionMergeEditor(named: context.name)
            }

            Divider()
            Button(role: .destructive) {
                Task { await self.appViewModel.deleteConfigFile(named: context.name) }
            } label: {
                Text(self.tr("ui.action.delete"))
            }
        }
    }

    @ViewBuilder
    private func configMenuContent(dismiss: @escaping () -> Void) -> some View {
        let contexts = self.configMenuItemContexts()
        let localContexts = contexts.filter { !$0.isRemote }
        let remoteContexts = contexts.filter(\.isRemote)

        if !localContexts.isEmpty {
            self.configMenuSectionHeader(self.tr("ui.quick.configs.local_section"))
            ForEach(localContexts) { context in
                self.configMenuItem(for: context, dismiss: dismiss)
            }
        }

        if !remoteContexts.isEmpty {
            if !localContexts.isEmpty {
                AttachedPopoverMenuDivider()
            }
            self.configMenuSectionHeader(self.tr("ui.quick.configs.remote_section"))
            ForEach(remoteContexts) { context in
                self.configMenuItem(for: context, dismiss: dismiss)
            }
        }
        AttachedPopoverMenuDivider()
        AttachedPopoverMenuItem(
            title: self.tr("ui.quick.reload_config_list"),
            leadingSymbol: "arrow.clockwise",
            leadingTint: self.nativeSecondaryLabel)
        {
            dismiss()
            self.appViewModel.reloadConfigFileList()
        }
        AttachedPopoverMenuItem(
            title: self.tr("ui.quick.import_local_config"),
            leadingSymbol: "square.and.arrow.down",
            leadingTint: self.nativeSecondaryLabel)
        {
            dismiss()
            Task { [weak appViewModel = self.appViewModel] in await appViewModel?.importLocalConfigFile() }
        }
        AttachedPopoverMenuItem(
            title: self.tr("ui.quick.import_remote_config"),
            leadingSymbol: "link.badge.plus",
            leadingTint: self.nativeSecondaryLabel)
        {
            dismiss()
            Task { await self.appViewModel.importRemoteConfigFile() }
        }
        AttachedPopoverMenuItem(
            title: self.tr("ui.quick.update_remote_configs"),
            leadingSymbol: "arrow.triangle.2.circlepath",
            leadingTint: self.nativeSecondaryLabel)
        {
            dismiss()
            Task { await self.appViewModel.updateAllRemoteConfigFiles() }
        }
        AttachedPopoverMenuItem(
            title: self.tr("ui.quick.show_in_finder"),
            leadingSymbol: "folder",
            leadingTint: self.nativeSecondaryLabel)
        {
            dismiss()
            self.appViewModel.showSelectedConfigInFinder()
        }
        AttachedPopoverMenuDivider()
        AttachedPopoverMenuItem(
            title: self.appViewModel.ssidStrategyEnabled
                ? self.tr("ui.quick.ssid.disable_auto_switch")
                : self.tr("ui.quick.ssid.enable_auto_switch"),
            subtitle: self.ssidStrategyMenuUsageHint(),
            leadingSymbol: self.appViewModel.ssidStrategyEnabled ? "wifi.circle.fill" : "wifi.circle",
            leadingTint: self.appViewModel.ssidStrategyEnabled
                ? self.nativePositive.opacity(T.Opacity.solid)
                : self.nativeSecondaryLabel,
            trailingStatusText: self.ssidStrategyMenuStatusText(),
            trailingStatusTextColor: self.appViewModel.ssidStrategyEnabled
                ? self.nativePositive.opacity(T.Opacity.solid)
                : self.nativeSecondaryLabel)
        {
            self.appViewModel.ssidStrategyEnabled.toggle()
        }
    }

    var proxyTabBody: some View {
        VStack(alignment: .leading, spacing: T.space6) {
            if self.showTrafficOverview {
                self.trafficOverview
            }
            // v1.5 件L L1：候选 AI 分组首次出现的核对提示条（保留／改选；忽略不算确认）。
            if let prompt = self.appViewModel.manualSelectionFirstCheckPrompt {
                self.manualSelectionFirstCheckBar(prompt)
            }
            // v1.5 件L L2.3c1（D12）：未启用且检测到候选组时提示一键开启（进入开启确认，不自动开启）。
            if let suggestion = self.appViewModel.regionLockCandidateSuggestion,
               !self.appViewModel.showsDashboard
            {
                self.regionLockCandidateBar(suggestion)
            }
            // v1.5 评审 S1：手选账本写入降级的持续提示（内存保护仍在，磁盘未落盘）。
            if self.appViewModel.manualSelectionPersistenceDegraded {
                self.manualSelectionPersistenceBanner()
            }
            // 评审 I4/复审观察 3：账本损坏单独提示（旧手选未加载——写入降级文案的
            // 「当前会话保护仍在」对损坏场景是错误陈述）。与写入降级可并存
            // （损坏未修复期间再次写入失败），两条独立呈现、空态零占位。
            if self.appViewModel.manualSelectionLedgerCorrupted {
                self.manualLedgerCorruptedBanner()
            }
            // v1.5 件M M2/M3/M5/M6：内核停摆或启动对账后的系统代理持续横幅
            // （不依赖通知授权；不用自动消失的短横幅替代持续状态）。I4：远程
            // 目标下按钮守卫会静默拦下本机处置入口——横幅只在本地目标显示，
            // notice 状态保留在 VM，回切本地后继续显示。
            if let stallNotice = self.appViewModel.systemProxyStallNotice,
               !self.appViewModel.showsDashboard
            {
                self.systemProxyStallBanner(stallNotice)
            }
            self.proxyQuickRows
            if !self.proxyStore.sortedProxyProviderNames.isEmpty {
                proxyProvidersSection
            }
            proxyGroupsSection
            // v1.5 件L L2.3c1（D18／D21）：账号地区不一致与嗅探改写行内提示（不用横幅）。
            if let mismatch = self.regionLockAccountMismatchText {
                self.regionLockInlineHint(mismatch, symbol: "exclamationmark.circle")
            }
            if self.appViewModel.regionLockSnifferRewritePerformed {
                self.regionLockInlineHint(
                    self.tr("ui.proxy.region_lock_sniffer_hint"),
                    symbol: "network.badge.shield.half.filled")
            }
            // v1.5 件L L2.3c1（补充A）：仅提醒期间主动检测发现出口偏离的行内提示。
            if let mismatch = self.appViewModel.regionLockNotifyOnlyMismatch {
                self.regionLockInlineHint(
                    self.tr("app.regionlock.drift", mismatch.expected, mismatch.measured),
                    symbol: "exclamationmark.circle")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    func cornerMetric(
        symbol: String,
        value: String,
        color: Color,
        iconTrailing: Bool = false) -> some View
    {
        let icon = Image(systemName: symbol)
            .font(.app(size: T.FontSize.caption, weight: .semibold))
            .foregroundStyle(color)
        let text = Text(value)
            .font(.app(size: T.FontSize.body, weight: .regular))
            .foregroundStyle(nativeSecondaryLabel)
            .lineLimit(1)
            .minimumScaleFactor(T.minimumScale)

        return HStack(spacing: iconTrailing ? T.space1 : T.space2) {
            if iconTrailing {
                text; icon
            } else {
                icon; text
            }
        }
    }

    var trafficOverview: some View {
        VStack(spacing: T.space4) {
            HStack(spacing: T.space6) {
                self.trafficRateMetric(
                    symbol: "arrow.up",
                    rate: ValueFormatter.speed(self.trafficStore.traffic.up),
                    total: ValueFormatter.bytesOrDash(self.trafficStore.displayUpTotal),
                    color: trafficUploadTint)
                    .frame(maxWidth: .infinity, alignment: .leading)

                self.trafficRateMetric(
                    symbol: "arrow.down",
                    rate: ValueFormatter.speed(self.trafficStore.traffic.down),
                    total: ValueFormatter.bytesOrDash(self.trafficStore.displayDownTotal),
                    color: trafficDownloadTint)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            VStack(spacing: 0) {
                HStack(spacing: T.space6) {
                    self.cornerMetric(
                        symbol: "link",
                        value: "\(self.connectionsStore.connectionsCount)",
                        color: nativeIndigo)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    self.cornerMetric(
                        symbol: "arrow.up.circle",
                        value: ValueFormatter.speedAndTotal(
                            rate: self.trafficStore.traffic.up,
                            total: self.trafficStore.displayUpTotal),
                        color: nativeInfo,
                        iconTrailing: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            HStack(spacing: T.space8 + T.space6) {
                Text("\(self.tr("ui.tab.connections")) \(self.connectionsStore.connectionsCount)")
                Text(
                    "\(self.tr("app.stream.label.memory")) "
                        + "\(ValueFormatter.bytesInteger(self.trafficStore.memory.inuse))")
                Spacer(minLength: 0)
            }
            .font(.app(size: T.FontSize.caption))
            .monospacedDigit()
            .foregroundStyle(nativeSecondaryLabel)
            .lineLimit(1)
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space4)
        .groupedSection()
    }

    func trafficRateMetric(symbol: String, rate: String, total: String, color: Color) -> some View {
        HStack(spacing: T.space4) {
            Image(systemName: symbol)
                .font(.system(size: T.FontSize.caption, weight: .bold))
                .foregroundStyle(color)
            Text(rate)
                .font(.app(size: T.FontSize.callout, weight: .semibold))
                .foregroundStyle(nativePrimaryLabel)
            Text(total)
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeSecondaryLabel)
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(T.minimumScale)
    }

    var proxyQuickRows: some View {
        let localTargetDisplay = self.appViewModel.localProxyCommandTargetDisplay()
        let managedTargetDisplay = self.appViewModel.managedEndpointProxyCommandTargetDisplay()
        let showManagedTargetAction = localTargetDisplay != managedTargetDisplay

        return VStack(spacing: 0) {
            if self.appViewModel.isRemoteTarget {
                self.quickRowContent(
                    title: self.tr("ui.quick.switch_config"),
                    symbol: "doc.text",
                    foreground: nativeSecondaryLabel)
                {
                    Text(self.tr("ui.machine.remote_readonly"))
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .lineLimit(1)
                        .foregroundStyle(nativeSecondaryLabel)
                }
            } else {
                AttachedPopoverMenu(
                    onWillPresent: {
                        self.appViewModel.refreshRemoteConfigMenuStates()
                    },
                    label: { hovered in
                        self.quickRowContent(
                            title: self.tr("ui.quick.switch_config"),
                            symbol: "doc.text",
                            foreground: nativeSecondaryLabel)
                        {
                            HStack(spacing: T.space2) {
                                Text(self.appViewModel.selectedConfigName)
                                    .font(.app(size: T.FontSize.caption, weight: .regular))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .foregroundStyle(nativeSecondaryLabel)
                                Image(systemName: "chevron.right")
                                    .font(.app(size: T.FontSize.caption, weight: .medium))
                                    .foregroundStyle(nativeTertiaryLabel)
                            }
                        }
                        .background(self.nativeHoverRowBackground(hovered))
                    },
                    content: { dismiss in
                        self.configMenuContent(dismiss: dismiss)
                    })
            }

            self.quickRowSeparator
            self.systemProxyQuickToggleRow
            self.quickRowSeparator
            self.tunModeQuickToggleRow
            self.quickRowSeparator

            self.quickRowContent(
                title: self.tr("ui.quick.copy_terminal"),
                symbol: "terminal",
                foreground: nativeSecondaryLabel,
                trailingFitsContent: true)
            {
                HStack(spacing: T.space2) {
                    self.proxyCommandActionButton(
                        title: self.appViewModel.localProxyCommandHostDisplay(),
                        target: .local,
                        helpTitle: self.tr("ui.quick.copy_terminal"),
                        helpDetail: localTargetDisplay)
                    {
                        self.appViewModel.copyLocalProxyCommand()
                    }

                    if showManagedTargetAction {
                        self.proxyCommandActionButton(
                            title: self.appViewModel.managedEndpointProxyCommandHostDisplay(),
                            target: .currentEndpoint,
                            helpTitle: self.tr("ui.quick.copy_terminal_current_endpoint"),
                            helpDetail: managedTargetDisplay)
                        {
                            self.appViewModel.copyManagedEndpointProxyCommand()
                        }
                    }
                }
            }
        }
        .groupedSection()
    }

    var quickRowSeparator: some View {
        Rectangle()
            .fill(nativeSeparator.opacity(0.6))
            .frame(height: T.stroke)
            .padding(.leading, T.space8 + 18 + T.space8)
            .padding(.trailing, T.space8)
    }

    func proxyCommandActionButton(
        title: String,
        target: ProxyCommandCopyTarget,
        helpTitle: String,
        helpDetail: String,
        action: @escaping () -> Void) -> some View
    {
        let copied = self.copiedProxyCommandTarget == target

        return Button {
            self.handleCopyProxyCommand(target) {
                action()
            }
        } label: {
            HStack(spacing: T.space4) {
                Text(title)
                    .truncationMode(.middle)
                    .minimumScaleFactor(T.minimumScale)
                    .monospacedDigit()
                // Only the glyph turns green: white text on a solid green chip falls well below
                // the 4.5:1 contrast Apple's HIG asks for.
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: T.FontSize.caption - 1, weight: .semibold))
                    .foregroundStyle(copied ? self.nativePositive : self.nativePrimaryLabel)
            }
        }
        .buttonStyle(ChipButtonStyle())
        .help("\(helpTitle)\n\(helpDetail)")
    }

    var systemProxyRowDetailText: String? {
        if let failureHint = self.systemProxyInlineFailureText {
            return failureHint
        }

        return nil
    }

    func quickRowContent(
        title: String,
        symbol: String,
        foreground: Color,
        trailingWidth: CGFloat? = nil,
        trailingFitsContent: Bool = false,
        @ViewBuilder trailing: () -> some View) -> some View
    {
        HStack(spacing: T.space8) {
            self.quickIcon(symbol: symbol, foreground: foreground)
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(T.minimumScale)
            Spacer(minLength: 0)
            if trailingFitsContent {
                trailing()
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                trailing()
                    .frame(width: trailingWidth ?? self.quickRowTrailingColumnWidth, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .padding(.horizontal, T.space8)
        .contentShape(Rectangle())
    }

    var systemProxyRowTitle: String {
        if let scopeLabel = self.systemProxyScopeLabel {
            return "\(self.tr("ui.quick.system_proxy")) (\(scopeLabel))"
        }
        return self.tr("ui.quick.system_proxy")
    }

    var systemProxyRowDetailColor: Color {
        if self.systemProxyInlineFailureText != nil {
            return nativeWarning.opacity(T.Opacity.solid)
        }
        return nativeSecondaryLabel
    }

    var systemProxyQuickToggleRow: some View {
        HStack(spacing: T.space8) {
            self.systemProxyCompositeIcon
            HStack(spacing: T.space2) {
                Text(self.systemProxyRowTitle)
                    .font(.app(size: T.FontSize.body, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(T.minimumScale)

                if self.shouldShowSystemProxyRemoteWarning {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(nativeWarning.opacity(T.Opacity.solid))
                        .help(self.tr("ui.system_proxy.remote_target_warning"))
                        .accessibilityLabel(self.tr("ui.system_proxy.remote_target_warning"))
                }
            }

            if let detailText = self.systemProxyRowDetailText {
                Text(detailText)
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(self.systemProxyRowDetailColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .minimumScaleFactor(T.minimumScale)
            }

            Spacer(minLength: 0)
            Toggle("", isOn: Binding(
                get: { self.appViewModel.isSystemProxyEnabled },
                set: { value in
                    Task { await self.appViewModel.toggleSystemProxy(value) }
                }))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(self.proxyStore.isProxySyncing)
        }
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .padding(.horizontal, T.space8)
    }

    var systemProxyInlineFailureText: String? {
        guard !self.appViewModel.isSystemProxyEnabled else { return nil }
        return self.appViewModel.systemProxyOpenFailureHint?.trimmedNonEmpty
    }

    var systemProxyScopeLabel: String? {
        if self.appViewModel.isSystemProxyUsingRemoteCore {
            return self.tr("ui.machine.remote_label")
        }
        if self.appViewModel.isRemoteTarget {
            return self.tr("ui.machine.local_label")
        }
        return nil
    }

    var shouldShowSystemProxyRemoteWarning: Bool {
        self.appViewModel.isSystemProxyUsingRemoteCore
    }

    static let tunStackOptions = ["system", "gvisor", "mixed", "mips"]

    var tunModeQuickToggleRow: some View {
        self.quickRowContent(
            title: self.tr("ui.quick.tun_mode"),
            symbol: "shield.lefthalf.filled",
            foreground: nativeSecondaryLabel,
            trailingFitsContent: true)
        {
            HStack(spacing: T.space8) {
                self.tunStackMenu
                Toggle("", isOn: Binding(
                    get: { self.appViewModel.isTunEnabled },
                    set: { value in
                        Task { await self.appViewModel.toggleTunMode(value) }
                    }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .disabled(!self.appViewModel.isTunToggleEnabled)
            }
        }
    }

    /// Stack picker as a native pop-up: one compact control instead of four chips, and a deliberate
    /// two-step choice since switching the stack restarts TUN.
    var tunStackMenu: some View {
        let current = self.appViewModel.tunStack?.lowercased() ?? "mixed"

        return ChipMenu(title: current) {
            ForEach(Self.tunStackOptions, id: \.self) { option in
                let mipsUnsupported = option == "mips" && !self.appViewModel.isMipsStackSupported
                Button {
                    guard option != current else { return }
                    Task { await self.appViewModel.selectTunStack(option) }
                } label: {
                    if option == current {
                        Label(option, systemImage: "checkmark")
                    } else {
                        Text(mipsUnsupported
                            ? "\(option) ("
                            + self.tr("app.tun.mips_requires_upgrade", AppViewModel.mipsStackMinimumCoreVersion)
                            + ")"
                            : option)
                    }
                }
                .disabled(mipsUnsupported)
            }
        }
        .fixedSize()
        .disabled(!self.appViewModel.isTunToggleEnabled)
        .help(self.tr("ui.quick.tun_stack_switch_hint"))
    }

    func quickIcon(symbol: String, foreground: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: T.FontSize.body, weight: .regular))
            .foregroundStyle(foreground)
            .frame(width: 18, height: 18, alignment: .center)
    }

    var systemProxyCompositeIcon: some View {
        ZStack {
            self.systemProxyCompositeIconLayer(
                tint: self.systemProxyHelperInstalledTint,
                alignment: .leading)
            self.systemProxyCompositeIconLayer(
                tint: self.systemProxyHelperConnectionTint,
                alignment: .trailing)
        }
        .frame(width: 18, height: 18)
        .help(self.systemProxyCompositeIconHelp)
    }

    func systemProxyCompositeIconLayer(tint: Color, alignment: Alignment) -> some View {
        Image(systemName: "network")
            .font(.system(size: T.FontSize.body, weight: .regular))
            .foregroundStyle(tint)
            .frame(width: 18, height: 18)
            .mask(alignment: alignment) {
                Rectangle()
                    .frame(width: 9)
            }
    }

    var systemProxyHelperInstalledTint: Color {
        switch self.appViewModel.systemProxyHelperInstalled {
        case .some(true):
            nativeSecondaryLabel
        case .some(false):
            nativeCritical.opacity(T.Opacity.solid)
        case .none:
            nativeSecondaryLabel
        }
    }

    var systemProxyHelperConnectionTint: Color {
        switch self.appViewModel.systemProxyHelperReachable {
        case .some(true):
            nativeSecondaryLabel
        case .some(false):
            nativeWarning.opacity(T.Opacity.solid)
        case .none:
            nativeSecondaryLabel
        }
    }

    var systemProxyHelperInstalledHelp: String {
        let value = switch self.appViewModel.systemProxyHelperInstalled {
        case .some(true):
            self.tr("ui.system_proxy.helper_install.ready")
        case .some(false):
            self.tr("ui.system_proxy.helper_install.missing")
        case .none:
            self.tr("ui.common.unknown")
        }
        return "\(self.tr("ui.system_proxy.helper_install")): \(value)"
    }

    var systemProxyHelperConnectionHelp: String {
        let value = switch self.appViewModel.systemProxyHelperReachable {
        case .some(true):
            self.tr("ui.system_proxy.helper_connection.reachable")
        case .some(false):
            self.tr("ui.system_proxy.helper_connection.unreachable")
        case .none:
            self.tr("ui.common.unknown")
        }
        return "\(self.tr("ui.system_proxy.helper_connection")): \(value)"
    }

    var systemProxyCompositeIconHelp: String {
        "\(self.systemProxyHelperInstalledHelp)\n\(self.systemProxyHelperConnectionHelp)"
    }
}

/// v1.5 件L L1/评审 S1：代理页顶部提示条（结构体长度所限放文件末扩展）。
extension ProxyTabView {
    /// 评审 I4：账本损坏（旧手选未加载）单独提示，与写入降级分列。
    private func manualLedgerCorruptedBanner() -> some View {
        HStack(alignment: .center, spacing: T.space4) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: T.FontSize.callout, weight: .regular))
                .foregroundStyle(nativeWarning.opacity(T.Opacity.solid))

            Text(self.tr("ui.proxy.manual_ledger_corrupted"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space4)
        .groupedSection()
    }

    /// 评审 S1：账本写入降级——持续提示（不依赖通知授权，代理页常驻可见）。
    private func manualSelectionPersistenceBanner() -> some View {
        HStack(alignment: .center, spacing: T.space4) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: T.FontSize.callout, weight: .regular))
                .foregroundStyle(nativeWarning.opacity(T.Opacity.solid))

            Text(self.tr("ui.proxy.manual_persistence_degraded"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space4)
        .groupedSection()
    }

    /// 件M：停摆处置横幅的文案（按档位）。
    private func systemProxyStallNoticeText(_ notice: SystemProxyStallNotice) -> String {
        switch notice {
        case .dangling:
            self.tr("ui.proxy.system_proxy_dangling_notice")
        case .released:
            self.tr("ui.proxy.system_proxy_closed_notice")
        case .releasedOnLaunch:
            self.tr("ui.proxy.system_proxy_launch_closed_notice")
        case let .releaseFailed(host, port):
            self.tr("ui.proxy.system_proxy_release_failed_notice", "\(host):\(port)")
        case .ownershipUnknown:
            self.tr("ui.proxy.system_proxy_ownership_unknown_notice")
        }
    }

    /// 件M：内核停摆／启动对账／释放失败／凭据损坏的系统代理持续横幅。
    private func systemProxyStallBanner(_ notice: SystemProxyStallNotice) -> some View {
        HStack(alignment: .center, spacing: T.space4) {
            Image(systemName: "exclamationmark.shield")
                .font(.system(size: T.FontSize.callout, weight: .regular))
                .foregroundStyle(nativeWarning.opacity(T.Opacity.solid))

            Text(self.systemProxyStallNoticeText(notice))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            switch notice {
            case .dangling:
                Button {
                    Task { await self.appViewModel.performPrimaryCoreAction() }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_restart_core"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Button {
                    Task { await self.appViewModel.confirmTurnOffDanglingSystemProxy() }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_turn_off"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            case .released, .releasedOnLaunch:
                Button {
                    Task { await self.appViewModel.performPrimaryCoreAction() }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_restart_core"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            case .releaseFailed:
                Button {
                    Task { await self.appViewModel.retryStalledSystemProxyRelease() }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_retry"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Button {
                    self.appViewModel.openNetworkSystemSettings()
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_open_settings"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Button {
                    Task { await self.appViewModel.reinstallSystemProxyHelperAndRetryRelease() }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_reinstall_helper"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            case .ownershipUnknown:
                Button {
                    Task { await self.appViewModel.toggleSystemProxy(false) }
                } label: {
                    Text(self.tr("ui.proxy.system_proxy_stall_turn_off"))
                        .frame(minWidth: 36, alignment: .center)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space4)
        .groupedSection()
    }

    /// 首次迁移核对：确认前该组暂停自动改选，不把曾被守护误切的结果静默固化。
    private func manualSelectionFirstCheckBar(_ prompt: ManualSelectionFirstCheckPrompt) -> some View { HStack(
        alignment: .center,
        spacing: T.space4)
    {
        Image(systemName: "questionmark.circle")
            .font(.system(size: T.FontSize.callout, weight: .regular))
            .foregroundStyle(nativeWarning.opacity(T.Opacity.solid))

        Text(self.tr("ui.proxy.region_lock_first_check", prompt.currentSelection))
            .font(.app(size: T.FontSize.caption, weight: .regular))
            .foregroundStyle(nativePrimaryLabel)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

        Button {
            self.appViewModel.confirmManualSelectionFirstCheck(keep: true)
        } label: {
            Text(self.tr("ui.proxy.region_lock_first_check_keep"))
                .frame(minWidth: 36, alignment: .center)
        }
        .appBorderedButtonStyle()
        .controlSize(.small)

        Button {
            self.appViewModel.confirmManualSelectionFirstCheck(keep: false)
        } label: {
            Text(self.tr("ui.proxy.region_lock_first_check_change"))
                .frame(minWidth: 36, alignment: .center)
        }
        .appBorderedButtonStyle()
        .controlSize(.small)
    }
    .padding(.horizontal, T.space6)
    .padding(.vertical, T.space4)
    .groupedSection()
    }
}

private struct ConfigMenuItemView: View {
    let title: String
    let leadingSymbol: String?
    let leadingTint: Color
    let selected: Bool
    let subtitle: String?
    let itemHelpText: String?
    let ssidBadgeText: String?
    let ssidBadgeTint: Color
    let ssidBadgeHelpText: String?
    /// 订阅合并个性化徽标（Issue #3）：配置有覆写文件时显示。
    var mergeBadgeText: String?
    let refreshPhase: RemoteConfigRefreshPhase?
    let refreshHelpText: String
    let refreshingAccessibilityLabel: String
    let refreshFailedHelpText: String
    let onSelect: () -> Void
    let onRefresh: (() -> Void)?

    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .center, spacing: T.space6) {
            self.selectionButton

            if let refreshPhase, let onRefresh {
                self.refreshControl(phase: refreshPhase, onRefresh: onRefresh)
            }
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space2)
        .background(
            RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                .fill(self.rowBackground))
        .contentShape(Rectangle())
        .onHover { self.isHovered = $0 }
    }

    private var selectionButton: some View {
        Button(action: self.onSelect) {
            HStack(alignment: .center, spacing: T.space6) {
                if let leadingSymbol {
                    Image(systemName: leadingSymbol)
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(self.leadingSymbolForeground)
                        .frame(width: 12, alignment: .center)
                }

                VStack(alignment: .leading, spacing: T.space1) {
                    HStack(spacing: T.space4) {
                        Text(self.title)
                            .font(.app(size: T.FontSize.body, weight: self.selected ? .semibold : .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(self.primaryTextColor)
                            .layoutPriority(1)

                        if let ssidBadgeText {
                            ConfigSSIDBadge(
                                text: ssidBadgeText,
                                tint: self.ssidBadgeTint,
                                isHovered: self.isHovered)
                                .help(self.ssidBadgeHelpText ?? ssidBadgeText)
                        }

                        if let mergeBadgeText {
                            ConfigSSIDBadge(
                                text: mergeBadgeText,
                                tint: self.nativeSecondaryLabel,
                                isHovered: self.isHovered)
                                .help(mergeBadgeText)
                        }
                    }

                    if let subtitle = self.subtitle?.trimmedNonEmpty {
                        Text(subtitle)
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .monospacedDigit()
                            .foregroundStyle(self.secondaryTextColor)
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(self.itemHelpText ?? self.title)
    }

    private func refreshControl(
        phase: RemoteConfigRefreshPhase,
        onRefresh: @escaping () -> Void) -> some View
    {
        let failureTint = self.nativeCritical
        let isLoading = phase == .refreshing
        let helpText = switch phase {
        case .idle: self.refreshHelpText
        case .refreshing: self.refreshingAccessibilityLabel
        case .failed: self.refreshFailedHelpText
        }

        return CompactAsyncIconButton(
            symbol: "arrow.clockwise",
            style: IconButtonStyle(
                size: 22,
                tint: phase == .failed ? failureTint : (self.isHovered ? self.nativeSelectedMenuText : nil),
                showsRestingFill: false),
            role: nil,
            isLoading: isLoading,
            action: { onRefresh() })
            .help(helpText)
            .accessibilityLabel(helpText)
    }

    private var primaryTextColor: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText
        }
        return self.nativePrimaryLabel
    }

    private var secondaryTextColor: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText.opacity(0.88)
        }
        return self.selected ? self.nativePrimaryLabel.opacity(0.72) : self.nativeSecondaryLabel
    }

    private var leadingSymbolForeground: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText
        }
        return self.leadingTint
    }

    private var rowBackground: Color {
        if self.isHovered {
            return self.nativeMenuHighlightFill
        }
        if self.selected {
            return self.nativeMenuHighlightFill.opacity(0.34)
        }
        return .clear
    }
}

private struct ConfigSSIDBadge: View {
    let text: String
    let tint: Color
    let isHovered: Bool

    var body: some View {
        Text(self.text)
            .font(.app(size: T.FontSize.caption, weight: .medium))
            .lineLimit(1)
            .truncationMode(.middle)
            .foregroundStyle(self.foreground)
            .padding(.horizontal, T.space4)
            .padding(.vertical, T.space1)
            .background(
                Capsule(style: .continuous)
                    .fill(self.background))
            .overlay {
                Capsule(style: .continuous)
                    .stroke(self.border, lineWidth: T.stroke)
            }
            .frame(maxWidth: 132)
    }

    private var foreground: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText.opacity(0.96)
        }
        return self.tint
    }

    private var background: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText.opacity(0.14)
        }
        return self.tint.opacity(0.12)
    }

    private var border: Color {
        if self.isHovered {
            return self.nativeSelectedMenuText.opacity(0.18)
        }
        return self.tint.opacity(0.18)
    }
}

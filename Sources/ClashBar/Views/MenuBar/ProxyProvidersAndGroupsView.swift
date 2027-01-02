import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// B42 布局契约测量：名称列坐标空间内组名、徽标容器与名称列自身的 frame。
/// 布局单测经 onPreferenceChange 消费（列宽用实测值，不靠内边距 token 推导）；
/// 生产不读取，零视觉影响。
struct ProxyGroupNameColumnFrames: Equatable {
    static let coordinateSpaceName = "ProxyGroupNameColumn"
    var name: CGRect?
    var badges: CGRect?
    var column: CGRect?
}

struct ProxyGroupNameColumnFramesKey: PreferenceKey {
    static let defaultValue = ProxyGroupNameColumnFrames()
    static func reduce(value: inout ProxyGroupNameColumnFrames, nextValue: () -> ProxyGroupNameColumnFrames) {
        let next = nextValue()
        value.name = next.name ?? value.name
        value.badges = next.badges ?? value.badges
        value.column = next.column ?? value.column
    }
}

extension ProxyTabView {
    var proxyProvidersSection: some View {
        let providers = proxyStore.sortedProxyProviderNames

        return VStack(alignment: .leading, spacing: T.space2) {
            self.nodesSectionHeader(
                tr("ui.section.proxy_providers"),
                count: "\(providers.count)")
            {
                let label = tr(isProxyProvidersCollapsed ? "ui.action.expand" : "ui.action.collapse")
                HStack(spacing: T.space2) {
                    if !providers.isEmpty {
                        self.compactTopIcon(
                            "arrow.clockwise",
                            label: tr("ui.action.update_all_proxy_providers"),
                            isLoading: proxyStore.isProxyProvidersRefreshing,
                            size: 22)
                        {
                            await appViewModel.refreshAllProxyProviders()
                        }
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            isProxyProvidersCollapsed.toggle()
                        }
                    } label: {
                        Image(systemName: isProxyProvidersCollapsed ? "chevron.right" : "chevron.down")
                    }
                    .buttonStyle(IconButtonStyle(size: 22, showsRestingFill: false))
                    .accessibilityLabel(label)
                    .help(label)
                }
            }

            if providers.isEmpty {
                emptyCard(tr("ui.empty.proxy_providers"))
            } else if !isProxyProvidersCollapsed {
                VStack(spacing: T.space2) {
                    ForEach(providers, id: \.self) { name in
                        self.proxyProviderRow(name: name, detail: proxyStore.proxyProvidersDetail[name])
                    }
                }
                .groupedSection()
            }
        }
    }

    func proxyProviderRow(name: String, detail: ProviderDetail?) -> some View {
        let nodeCount = detail?.proxies?.count ?? 0
        let updatedText = ValueFormatter.relativeTime(from: detail?.updatedAt, language: language)
        let expireSeconds = detail?.subscriptionInfo?.expire
        let expireText = ValueFormatter.daysUntilExpiryShort(from: expireSeconds, language: language)
        let expiresSoon = expireSeconds
            .map { $0 > 0 && Double($0) - Date().timeIntervalSince1970 < 15 * 86400 } ?? false
        let expireColor: Color = expiresSoon ? nativeWarning : nativeSecondaryLabel
        let upload = detail?.subscriptionInfo?.upload
        let download = detail?.subscriptionInfo?.download
        let total = detail?.subscriptionInfo?.total
        let usedRatio: Double? = {
            guard let total, total > 0, let upload, let download else { return nil }
            let used = upload + download
            return min(max(Double(used) / Double(total), 0), 1)
        }()
        let rowHorizontalPadding = T.space6
        let isUpdating = proxyStore.providerUpdating.contains(name)
        let updateTimeWidth: CGFloat = 56

        let hasSubscription = detail?.subscriptionInfo != nil

        return VStack(alignment: .leading, spacing: T.space6) {
            HStack(alignment: .center, spacing: T.space6) {
                Image(systemName: "externaldrive")
                    .font(.system(size: T.FontSize.callout, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .frame(width: T.rowLeadingIcon, height: T.rowLeadingIcon)

                HStack(alignment: .center, spacing: T.space4) {
                    HStack(alignment: .center, spacing: T.space4) {
                        Text(name)
                            .font(.app(size: T.FontSize.body, weight: .semibold))
                            .foregroundStyle(nativePrimaryLabel)
                            .lineLimit(1)
                            .layoutPriority(1)

                        Text("\(nodeCount)")
                            .font(.app(size: T.FontSize.caption, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(nativeSecondaryLabel)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(updatedText)
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .foregroundStyle(nativeSecondaryLabel)
                        .lineLimit(1)
                        .frame(width: updateTimeWidth, alignment: .trailing)
                }
                .frame(maxWidth: .infinity)

                self.providerActionButton(.refresh, isLoading: isUpdating) {
                    await appViewModel.updateProxyProvider(name: name)
                }
            }

            if hasSubscription {
                VStack(alignment: .leading, spacing: T.space2) {
                    HStack(spacing: 0) {
                        Text(expireText)
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(expireColor)
                        Spacer(minLength: T.space4)
                        if let upload, let download, let total {
                            let used = upload + download
                            let quotaText =
                                "\(ValueFormatter.bytesCompactNoSpace(used)) / " +
                                "\(ValueFormatter.bytesCompactNoSpace(total))"
                            Text(quotaText)
                                .font(.app(size: T.FontSize.caption, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(nativeSecondaryLabel)
                                .lineLimit(1)
                        }
                    }

                    if let usedRatio {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(NeutralFill.track)
                                Capsule()
                                    .fill(usedRatio >= 0.9 ? nativeCritical.opacity(T.Opacity.solid)
                                        : usedRatio >= 0.75 ? nativeWarning.opacity(T.Opacity.solid)
                                        : nativeSecondaryLabel)
                                    .frame(width: geo.size.width * usedRatio)
                            }
                        }
                        .frame(height: T.space4)
                    }
                }
                .padding(.leading, T.rowLeadingIcon + T.space6)
                .padding(.trailing, 22 + T.space6)
            }
        }
        .padding(.horizontal, rowHorizontalPadding)
        .padding(.vertical, T.space4)
    }

    enum ProviderAction {
        case healthcheck
        case refresh

        var symbol: String {
            switch self {
            case .healthcheck: "bolt"
            case .refresh: "arrow.clockwise"
            }
        }

        var labelKey: String {
            switch self {
            case .healthcheck: "ui.action.test_latency"
            case .refresh: "ui.action.refresh"
            }
        }
    }

    func providerActionButton(
        _ kind: ProviderAction,
        isLoading: Bool = false,
        action: @escaping () async -> Void) -> some View
    {
        self.compactAsyncIconButton(
            symbol: kind.symbol,
            label: tr(kind.labelKey),
            isLoading: isLoading,
            size: 22,
            showsRestingFill: kind == .refresh,
            action: action)
    }

    var proxyGroupsSection: some View {
        let groups = rootViewModel.filteredProxyGroups
        let visibleNames = Set(groups.map(\.name))
        // 规则模式下生效链若只剩 GLOBAL（MATCH,GLOBAL 且 GLOBAL 直选节点），因 GLOBAL 行不随
        // 规则模式显示、生效路径也不经过任何可见分组，无标记是正确语义而非缺陷。
        let activeGroupName = appViewModel.activeProxyGroupChain.last(where: { visibleNames.contains($0) })

        return VStack(alignment: .leading, spacing: T.space2) {
            self.nodesSectionHeader(
                tr("ui.section.proxy_groups"),
                count: "\(groups.count)")
            {
                HStack(spacing: T.space2) {
                    self.compactTopIcon(
                        "arrow.up.arrow.down",
                        label: tr("ui.action.sort_nodes_by_latency"),
                        isOn: sortGroupNodesByLatency,
                        size: 22)
                    {
                        sortGroupNodesByLatency.toggle()
                    }

                    self.compactTopIcon(
                        "chart.bar",
                        label: tr("ui.action.show_latency_history"),
                        isOn: showLatencyHistory,
                        size: 22)
                    {
                        showLatencyHistory.toggle()
                    }

                    self.compactTopIcon(
                        "eye",
                        label: tr("ui.action.show_hidden_proxy_groups"),
                        isOn: !hideHiddenProxyGroups,
                        size: 22)
                    {
                        hideHiddenProxyGroups.toggle()
                    }

                    self.compactTopIcon(
                        "bolt",
                        label: tr("ui.action.test_latency"),
                        isLoading: proxyStore.isTestingAllGroupLatencies,
                        size: 22)
                    {
                        await appViewModel.refreshAllGroupLatencies(includeHiddenGroups: !hideHiddenProxyGroups)
                    }
                }
            }

            if groups.isEmpty {
                emptyCard(tr("ui.empty.proxy_groups"))
            } else {
                VStack(spacing: 0) {
                    ForEach(groups, id: \.name) { group in
                        self.proxyGroupInlineRow(group, activeGroupName: activeGroupName)
                    }
                }
                .groupedSection()
            }
        }
    }

    func proxyGroupInlineRow(_ group: ProxyGroup, activeGroupName: String?) -> some View {
        AttachedPopoverMenu(
            width: self.nodePopoverContentWidth(group),
            allowsKeyFocus: true,
            scrollsContent: false)
        { isHovered in
            self.proxyGroupRowLabel(group: group, activeGroupName: activeGroupName, isHovered: isHovered)
        } content: { dismiss in
            self.proxyGroupNodesPopoverContent(group: group, dismiss: dismiss)
        }
    }

    /// 组行标签（B42 从 proxyGroupInlineRow 抽出，函数体长度约束）：前导图标＋
    /// 名称列＋当前选择＋延迟＋测速槽。布局单测与离屏渲染直接复用此入口（不挂弹层宿主）。
    func proxyGroupRowLabel(group: ProxyGroup, activeGroupName: String?, isHovered: Bool) -> some View {
        // v1.5 件L L2.3b：受限组在界面上显示原组名、当前选择显示原名（经映射表反查，
        // 未映射按内核名）；延迟与测速状态仍按内核名查询。
        let currentKernelNode = group.now
        let currentNode = currentKernelNode.map { appViewModel.regionLockDisplayName($0) }
            ?? tr("ui.common.na")
        let delayLookupNode = currentKernelNode ?? currentNode
        let delaySamples = appViewModel.delaySamples(
            group: group.name,
            node: delayLookupNode,
            fallbackToGroupHistory: true)
        let delayValue = delaySamples.last
        let delayText = appViewModel.delayText(
            group: group.name,
            node: delayLookupNode,
            fallbackToGroupHistory: true)
        let iconURL = self.proxyGroupIconURL(group)
        let hasLeadingIcon = iconURL != nil
        let rowHorizontalPadding = T.space6
        let rowVerticalPadding: CGFloat = 2
        let isLatencyLoading = proxyStore.groupLatencyLoading.contains(group.name)
        let isActiveGroup = group.name == activeGroupName

        return GeometryReader { geo in
            let columns = self.proxyGroupMainColumnWidths(
                totalWidth: geo.size.width,
                hasLeadingIcon: hasLeadingIcon)
            HStack(spacing: T.space1) {
                if let iconURL {
                    self.proxyGroupLeadingIcon(iconURL)
                }

                self.proxyGroupNameColumn(
                    name: appViewModel.regionLockDisplayName(group.name),
                    isActiveGroup: isActiveGroup,
                    manualBadge: appViewModel.manualSelectionBadge(for: group),
                    lockBadge: self.regionLockGroupBadgeDisplay(for: group),
                    width: columns.name)

                Text(currentNode)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .minimumScaleFactor(T.minimumScale)
                    .frame(width: columns.current, alignment: .leading)

                Group {
                    if delayValue != nil {
                        delayBadge(
                            samples: delaySamples,
                            fallbackText: delayText,
                            showsHistory: showLatencyHistory)
                    } else {
                        Text(delayText)
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(latencyColor(delayValue))
                            .lineLimit(1)
                            .minimumScaleFactor(T.minimumScale)
                    }
                }
                // Dimmed while re-testing: the number shown is the previous result.
                .opacity(isLatencyLoading ? 0.45 : 1)
                .frame(width: columns.delay, alignment: .trailing)

                // Chevron at rest hints "opens node list"; hovering swaps in the latency test action.
                ZStack {
                    if isHovered || isLatencyLoading {
                        self.providerActionButton(.healthcheck, isLoading: isLatencyLoading) {
                            await appViewModel.refreshGroupLatency(group)
                        }
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.system(size: T.FontSize.caption - 1, weight: .semibold))
                            .foregroundStyle(nativeTertiaryLabel)
                    }
                }
                .frame(width: 22)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(height: 22)
        .padding(.leading, rowHorizontalPadding)
        .padding(.trailing, T.space1)
        .padding(.vertical, rowVerticalPadding)
        .background(nativeHoverRowBackground(isHovered))
        // v1.5 件L L1（D10）：组行右键「保持此选择／取消保持」。
        .contextMenu {
            if appViewModel.isManualGroupKept(group.name) {
                Button(tr("ui.proxy.release_selection")) {
                    appViewModel.releaseManualSelection(group: group.name)
                }
            } else if group.now?.trimmedNonEmpty != nil {
                Button(tr("ui.proxy.keep_selection")) {
                    appViewModel.keepManualSelection(group: group.name)
                }
            }
            // v1.5 件L L2.3c1（L5）：锁定组改锁／重新检测／解除入口。
            self.regionLockLockedGroupContextMenu(for: group)
        }
    }

    /// 名称列（B42）：组名＋手选徽标＋锁定徽标，定宽不溢出到当前选择列。
    /// frame 测量偏好供布局单测断言「组名完整在列内且与徽标不相交」。
    func proxyGroupNameColumn(
        name: String,
        isActiveGroup: Bool,
        manualBadge: AppViewModel.ManualSelectionBadge?,
        lockBadge: RegionLockGroupBadgeDisplay?,
        width: CGFloat) -> some View
    {
        let activeHelpText: String? = if isActiveGroup { tr("ui.proxy.active_group_help") } else { nil }
        return HStack(spacing: T.space2) {
            // B42：组名永不被盖——layoutPriority(1) 先拿到理想宽度（放不下才缩放
            // 截断），徽标只在其右侧剩余空间里排。
            Text(name)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(isActiveGroup ? nativePositive : nativePrimaryLabel)
                .help(activeHelpText ?? "")
                .accessibilityHint(isActiveGroup ? tr("ui.proxy.active_group_help") : "")
                .lineLimit(1)
                .truncationMode(.tail)
                .minimumScaleFactor(T.minimumScale)
                .layoutPriority(1)
                .background(self.reportNameColumnFrame(\.name))

            self.proxyGroupNameColumnBadges(manualBadge: manualBadge, lockBadge: lockBadge)
                .background(self.reportNameColumnFrame(\.badges))
        }
        .frame(width: width, alignment: .leading)
        .background(self.reportNameColumnFrame(\.column))
        // B42：名称列不得溢出到当前选择列；组名自身完整在列内，不会被裁。
        .clipped()
        .coordinateSpace(name: ProxyGroupNameColumnFrames.coordinateSpaceName)
    }

    /// 名称列徽标容器（B42）：手选徽标＋锁定徽标整体 ViewThatFits 自适应降级——
    /// 两枚全显 → 手选全显＋锁定仅图标 → 两枚仅图标（避免第一枚吃光剩余空间）；
    /// 仅图标形态保留 help 全文与 accessibilityLabel。单枚时全显 → 仅图标。
    @ViewBuilder
    func proxyGroupNameColumnBadges(
        manualBadge: AppViewModel.ManualSelectionBadge?,
        lockBadge: RegionLockGroupBadgeDisplay?) -> some View
    {
        if let manualBadge, let lockBadge {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: T.space2) {
                    self.manualSelectionBadgeView(manualBadge)
                    self.regionLockGroupBadgeView(lockBadge)
                }
                HStack(spacing: T.space2) {
                    self.manualSelectionBadgeView(manualBadge)
                    self.regionLockGroupBadgeView(lockBadge, showsText: false)
                }
                HStack(spacing: T.space2) {
                    self.manualSelectionBadgeView(manualBadge, showsText: false)
                    self.regionLockGroupBadgeView(lockBadge, showsText: false)
                }
            }
        } else if let manualBadge {
            ViewThatFits(in: .horizontal) {
                self.manualSelectionBadgeView(manualBadge)
                self.manualSelectionBadgeView(manualBadge, showsText: false)
            }
        } else if let lockBadge {
            ViewThatFits(in: .horizontal) {
                self.regionLockGroupBadgeView(lockBadge)
                self.regionLockGroupBadgeView(lockBadge, showsText: false)
            }
        }
    }

    private func reportNameColumnFrame(
        _ keyPath: WritableKeyPath<ProxyGroupNameColumnFrames, CGRect?>) -> some View
    {
        GeometryReader { proxy in
            var frames = ProxyGroupNameColumnFrames()
            frames[keyPath: keyPath] = proxy.frame(in: .named(ProxyGroupNameColumnFrames.coordinateSpaceName))
            return Color.clear.preference(key: ProxyGroupNameColumnFramesKey.self, value: frames)
        }
    }

    /// 组行节点弹层内容（v1.5 件L L2.3b 从 proxyGroupInlineRow 抽出，函数体长度约束）。
    /// v1.5 件L L2.3b：弹层组名与节点行标题显示原名（经映射反查）；选中比对与测速
    /// 仍按内核名；改选入口组名直传内核名、目标传原目标名（switchProxy 经映射解析
    /// 与成员消歧后与内核通信，账本键为原组名）。
    private func proxyGroupNodesPopoverContent(
        group: ProxyGroup, dismiss: @escaping () -> Void) -> some View
    {
        let nodes = sortGroupNodesByLatency
            ? self.sortedGroupNodes(group)
            : self.defaultGroupNodes(group)
        return ProxyGroupNodesPopoverContent(
            groupName: appViewModel.regionLockDisplayName(group.name),
            nodes: nodes,
            searchPlaceholder: tr("ui.placeholder.search_nodes"),
            clearSearchLabel: tr("ui.action.clear_search"),
            emptyText: tr("ui.common.na"),
            noMatchText: tr("ui.empty.proxy_nodes.no_match"),
            nodeType: { proxyStore.proxyNodeTypes[$0].trimmedNonEmpty },
            nodeDisplayName: { appViewModel.regionLockDisplayName($0) },
            dismiss: dismiss,
            leading: {
                if let iconURL = self.proxyGroupIconURL(group) {
                    self.proxyGroupLeadingIcon(iconURL)
                }
            },
            trailing: {
                self.providerActionButton(
                    .healthcheck,
                    isLoading: proxyStore.groupLatencyLoading.contains(group.name))
                {
                    await appViewModel.refreshGroupLatency(group)
                }
                .help(tr("ui.action.test_latency"))
            },
            row: { node in
                let nodeSamples = appViewModel.delaySamples(group: group.name, node: node)
                let nodeDelay = nodeSamples.last
                ProxyGroupPopoverNodeItem(
                    title: appViewModel.regionLockDisplayName(node),
                    typeText: proxyStore.proxyNodeTypes[node].trimmedNonEmpty,
                    delayText: appViewModel.delayText(group: group.name, node: node),
                    delaySamples: nodeSamples,
                    delayColor: latencyColor(nodeDelay),
                    isTesting: appViewModel.isProxyLatencyTesting(group: group.name, node: node),
                    selected: node == group.now,
                    testLatencyLabel: tr("ui.action.test_latency"),
                    onTestLatency: {
                        await appViewModel.refreshProxyLatency(group: group.name, node: node)
                    },
                    action: {
                        dismiss()
                        // v1.5 件L L2.3b：组名直传内核名（精确到行所在实例，同名原组的
                        // 受限分支与共享副本不混淆），目标传原目标名（switchProxy 按
                        // 组成员消歧后与内核通信，账本键为原组名）。
                        Task {
                            // v1.5 件L L2.3c1（D16）：锁定组改选走改锁确认（同目标无操作），
                            // 不直接调 switchProxy；取消零写入。
                            if appViewModel.isRegionLockedGroup(group.name) {
                                appViewModel.requestRegionLockChange(
                                    option: appViewModel.regionLockDisplayName(node))
                                return
                            }
                            await appViewModel.switchProxy(
                                group: group.name,
                                target: appViewModel.regionLockDisplayName(node))
                        }
                    })
            })
    }

    /// Width of the node popover, sized up front from the longest node name so the popover opens
    /// at its final width (a width that settles after opening made it jump sideways).
    func nodePopoverContentWidth(_ group: ProxyGroup) -> CGFloat {
        let nameFont = NSFont.systemFont(ofSize: T.FontSize.body, weight: .semibold)
        let typeFont = NSFont.systemFont(ofSize: T.FontSize.caption, weight: .medium)
        func textWidth(_ text: String, _ font: NSFont) -> CGFloat {
            ceil((text as NSString).size(withAttributes: [.font: font]).width)
        }

        var widest: CGFloat = 0
        for node in group.all {
            var rowWidth = textWidth(node, nameFont)
            if let type = proxyStore.proxyNodeTypes[node].trimmedNonEmpty {
                // Badge: text + horizontal padding + spacing before it.
                rowWidth += textWidth(type, typeFont) + T.space4 * 2 + T.space1
            }
            widest = max(widest, rowWidth)
        }

        // Row chrome: padding, selection mark, spacings, latency column and test slot.
        let chrome: CGFloat = T.space4 * 2 + 11 + T.space1 * 3 + 50 + T.space2 + 20
        let slack: CGFloat = 12
        return min(max(widest + chrome + slack, T.nodePopoverMinWidth), T.nodePopoverMaxWidth)
    }

    func proxyGroupMainColumnWidths(
        totalWidth: CGFloat,
        hasLeadingIcon: Bool) -> (name: CGFloat, current: CGFloat, delay: CGFloat)
    {
        let iconWidth: CGFloat = hasLeadingIcon ? T.rowLeadingIcon : 0
        let actionWidth: CGFloat = 22
        let spacingCount: CGFloat = hasLeadingIcon ? 4 : 3
        let spacing = T.space1 * spacingCount
        let available = max(0, totalWidth - iconWidth - actionWidth - spacing)
        let name = floor(available * 0.38)
        let delay = floor(available * 0.18)
        let current = max(0, available - name - delay)
        return (name, current, delay)
    }

    func proxyGroupLeadingIcon(_ iconURL: URL) -> some View {
        ProxyGroupIconView(url: iconURL)
            .frame(
                width: T.rowLeadingIcon,
                height: T.rowLeadingIcon,
                alignment: .center)
    }

    /// v1.5 件L L1：手选保护徽标——「不可用·已保持」与「手选目标已移除」；
    /// v1.5 件L L2.3b 新增「选择未恢复」（回放后读回不一致）。
    /// B42：showsText=false 为仅图标降级形态（空间不足时），help 与无障碍标签保留全文。
    func manualSelectionBadgeView(
        _ badge: AppViewModel.ManualSelectionBadge,
        showsText: Bool = true) -> some View
    {
        let text: String = switch badge {
        case .unavailableKept: tr("ui.proxy.region_lock_unavailable")
        case .targetMissing: tr("ui.proxy.target_missing")
        case .selectionNotRestored: tr("ui.proxy.region_lock_replay_not_restored")
        }
        let symbol = switch badge {
        case .unavailableKept: "exclamationmark.circle"
        case .targetMissing: "questionmark.circle"
        case .selectionNotRestored: "arrow.triangle.2.circlepath"
        }
        let tint: Color = switch badge {
        case .unavailableKept: nativeWarning.opacity(T.Opacity.solid)
        case .targetMissing: nativeWarning.opacity(T.Opacity.solid)
        case .selectionNotRestored: nativeWarning.opacity(T.Opacity.solid)
        }

        return HStack(spacing: T.space1) {
            Image(systemName: symbol)
                .font(.system(size: T.FontSize.caption - 2, weight: .semibold))
                .foregroundStyle(tint)
            if showsText {
                Text(text)
                    .font(.app(size: T.FontSize.caption - 1, weight: .medium))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .padding(.horizontal, T.space2)
        .padding(.vertical, T.space1)
        .background(nativeBadgeCapsule())
        .help(text)
        .accessibilityLabel(text)
    }

    func proxyGroupIconURL(_ group: ProxyGroup) -> URL? {
        guard let icon = group.icon else { return nil }
        return URL(string: icon)
    }

    func nodesSectionHeader(
        _ title: String,
        count: String? = nil,
        @ViewBuilder trailing: () -> some View = { EmptyView() }) -> some View
    {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)

            if let count {
                Text(count)
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(nativeSecondaryLabel)
                    .padding(.horizontal, T.space6)
                    .padding(.vertical, T.space1)
                    .background(nativeBadgeCapsule())
            }

            Spacer(minLength: 0)
            trailing()
        }
        .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
        .padding(.leading, T.space8)
        .padding(.trailing, T.space4)
    }

    func orderedUniqueNames(_ names: [String]) -> [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        ordered.reserveCapacity(names.count)
        for name in names where !name.isEmpty {
            if seen.insert(name).inserted {
                ordered.append(name)
            }
        }
        return ordered
    }

    func sortedGroupNodes(_ group: ProxyGroup) -> [String] {
        self.sortedNodes(names: group.all, latencyForNode: { appViewModel.delayValue(group: group.name, node: $0) })
    }

    func defaultGroupNodes(_ group: ProxyGroup) -> [String] {
        let unique = self.orderedUniqueNames(group.all)
        guard appViewModel.hideUnavailableProxyNodes else { return unique }
        return unique.filter { self.isProxyNodeAvailable(appViewModel.delayValue(group: group.name, node: $0)) }
    }

    private func sortedNodes(names: [String], latencyForNode: (String) -> Int?) -> [String] {
        let unique = self.orderedUniqueNames(names)
        let sorted = unique.sorted { lhs, rhs in
            let cmp = self.compareLatency(lhs: latencyForNode(lhs), rhs: latencyForNode(rhs), ascending: true)
            if cmp != .orderedSame {
                return cmp == .orderedAscending
            }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        guard appViewModel.hideUnavailableProxyNodes else { return sorted }
        return sorted.filter { self.isProxyNodeAvailable(latencyForNode($0)) }
    }
}

/// v1.5 件L L2.3b 评审 I1：节点搜索匹配——节点名（内核受限名）、显示名（经映射反查
/// 的原组名）与类型文本三口径任一命中（大小写不敏感）。抽出纯函数供弹层过滤与
/// 单测共用，与节点行标题同口径（按原名或受限名输入都能命中）。
enum ProxyNodeSearchFilter {
    static func matches(node: String, displayName: String, typeText: String?, tokens: [Substring]) -> Bool {
        tokens.allSatisfy { token in
            node.localizedCaseInsensitiveContains(token)
                || displayName.localizedCaseInsensitiveContains(token)
                || (typeText?.localizedCaseInsensitiveContains(token) == true)
        }
    }
}

private struct ProxyGroupNodesPopoverContent<Leading: View, Trailing: View, Row: View>: View {
    let groupName: String
    let searchPlaceholder: String
    let clearSearchLabel: String
    let emptyText: String
    let noMatchText: String
    let nodeType: (String) -> String?
    /// v1.5 件L L2.3b 评审 I1：节点显示名（经映射反查）——搜索过滤与节点行标题同口径
    /// （按原名或受限名输入都能命中）。
    let nodeDisplayName: (String) -> String
    let dismiss: () -> Void
    let leading: () -> Leading
    let trailing: () -> Trailing
    let row: (String) -> Row

    @State private var frozenNodes: [String]
    @State private var searchText: String = ""
    @State private var topChromeHeight: CGFloat = 0
    @State private var listContentHeight: CGFloat = 0
    @FocusState private var isSearchFocused: Bool

    init(
        groupName: String,
        nodes: [String],
        searchPlaceholder: String,
        clearSearchLabel: String,
        emptyText: String,
        noMatchText: String,
        nodeType: @escaping (String) -> String?,
        nodeDisplayName: @escaping (String) -> String = { $0 },
        dismiss: @escaping () -> Void,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder trailing: @escaping () -> Trailing,
        @ViewBuilder row: @escaping (String) -> Row)
    {
        self.groupName = groupName
        self.searchPlaceholder = searchPlaceholder
        self.clearSearchLabel = clearSearchLabel
        self.emptyText = emptyText
        self.noMatchText = noMatchText
        self.nodeType = nodeType
        self.nodeDisplayName = nodeDisplayName
        self.dismiss = dismiss
        self.leading = leading
        self.trailing = trailing
        self.row = row
        self._frozenNodes = State(initialValue: nodes)
    }

    private var searchTokens: [Substring] {
        self.searchText.trimmed.split(whereSeparator: \.isWhitespace)
    }

    private var isFiltering: Bool {
        !self.searchTokens.isEmpty
    }

    private var filteredNodes: [String] {
        let tokens = self.searchTokens
        guard !tokens.isEmpty else { return self.frozenNodes }
        return self.frozenNodes.filter { node in
            // v1.5 件L L2.3b 评审 I1：显示名与节点行标题同口径——按原名或受限名
            // 输入都能命中。
            ProxyNodeSearchFilter.matches(
                node: node,
                displayName: self.nodeDisplayName(node),
                typeText: self.nodeType(node),
                tokens: tokens)
        }
    }

    private var countBadgeText: String {
        if self.isFiltering {
            return "\(self.filteredNodes.count)/\(self.frozenNodes.count)"
        }
        return "\(self.frozenNodes.count)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                self.headerSection
                self.searchBarSection

                Divider()
                    .overlay(self.nativeSeparator)
                    .padding(.bottom, T.space1)
            }
            .reportHeight { height in
                self.topChromeHeight = height
                self.publishPreferredHeight()
            }

            ScrollView(.vertical) {
                self.nodesListContent
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .reportHeight { height in
                        self.listContentHeight = height
                        self.publishPreferredHeight()
                    }
            }
            .scrollIndicators(.never)
        }
        .onExitCommand {
            if !self.searchText.isEmpty {
                self.searchText = ""
            } else {
                self.dismiss()
            }
        }
    }

    private func publishPreferredHeight() {
        guard self.topChromeHeight > 0, self.listContentHeight > 0 else { return }
        SideAttachedPopoverFocus.updatePreferredContentHeight(self.topChromeHeight + self.listContentHeight)
    }

    private var headerSection: some View {
        HStack(spacing: T.space1) {
            self.leading()

            Text(self.groupName)
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(self.nativePrimaryLabel)
                .lineLimit(1)

            Text(self.countBadgeText)
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(self.nativeSecondaryLabel)
                .padding(.horizontal, T.space4)
                .padding(.vertical, T.space1)
                .background(self.nativeBadgeCapsule())

            Spacer(minLength: 0)

            self.trailing()
        }
        .padding(.horizontal, T.space4)
        .padding(.bottom, T.space4)
    }

    private var searchBarSection: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)

        return HStack(spacing: T.space4) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: T.FontSize.caption, weight: .medium))
                .foregroundStyle(self.nativeSecondaryLabel)
                .onTapGesture {
                    SideAttachedPopoverFocus.requestKeyFocus()
                    self.isSearchFocused = true
                }

            TextField(self.searchPlaceholder, text: self.$searchText)
                .textFieldStyle(.plain)
                .font(.app(size: T.FontSize.callout))
                .foregroundStyle(self.nativePrimaryLabel)
                .focused(self.$isSearchFocused)
                .onChange(of: self.isSearchFocused) { focused in
                    if focused {
                        SideAttachedPopoverFocus.requestKeyFocus()
                    }
                }

            if !self.searchText.isEmpty {
                Button {
                    self.searchText = ""
                    SideAttachedPopoverFocus.requestKeyFocus()
                    self.isSearchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: T.FontSize.caption, weight: .medium))
                        .foregroundStyle(self.nativeTertiaryLabel)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(self.clearSearchLabel)
                .help(self.clearSearchLabel)
            }
        }
        .padding(.horizontal, T.space6)
        .frame(height: 24)
        .background(shape.fill(NeutralFill.track))
        .overlay(
            shape.strokeBorder(
                self.isSearchFocused ? self.nativeAccent : NeutralFill.hairline,
                lineWidth: self.isSearchFocused ? 1.5 : T.stroke))
        .animation(.easeOut(duration: 0.12), value: self.isSearchFocused)
        .padding(.horizontal, T.space4)
        .padding(.bottom, T.space4)
    }

    @ViewBuilder
    private var nodesListContent: some View {
        let nodes = self.filteredNodes
        if nodes.isEmpty {
            Text(self.frozenNodes.isEmpty ? self.emptyText : self.noMatchText)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(self.nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, T.space6)
                .padding(.vertical, T.space4)
        } else {
            VStack(spacing: 0) {
                ForEach(nodes, id: \.self) { node in
                    self.row(node)
                }
            }
        }
    }
}

private struct ProxyGroupPopoverNodeItem: View {
    let title: String
    let typeText: String?
    let delayText: String
    let delaySamples: [Int]
    let delayColor: Color
    let isTesting: Bool
    let selected: Bool
    let testLatencyLabel: String
    let onTestLatency: () async -> Void
    let action: () -> Void

    @State private var isHovered = false
    @AppStorage("clashbar.proxy.group.show_latency_history") private var showLatencyHistory: Bool = false

    private var delayValue: Int? {
        self.delaySamples.last
    }

    var body: some View {
        HStack(spacing: T.space1) {
            Button(action: self.action) {
                HStack(spacing: T.space1) {
                    Image(systemName: self.selected ? "checkmark.circle.fill" : "circle")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(self
                            .selected ? self.nativeAccent : self.nativeTertiaryLabel)
                        .frame(width: 11, alignment: .center)

                    // Fixed popover width: long names truncate and scroll on hover instead of
                    // widening the popover (which shifted it sideways while it settled).
                    MarqueeText(
                        text: self.title,
                        font: .app(size: T.FontSize.body, weight: self.selected ? .semibold : .medium),
                        color: self.selected ? self.nativePrimaryLabel : self.nativeSecondaryLabel,
                        isActive: self.isHovered)

                    if let typeText = self.typeText {
                        Text(typeText)
                            .font(.app(size: T.FontSize.caption, weight: .medium))
                            .foregroundStyle(self.selected ? self.nativePrimaryLabel.opacity(0.72) : self
                                .nativeSecondaryLabel
                                .opacity(0.82))
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, T.space4)
                            .padding(.vertical, T.space1)
                            .background(
                                RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                                    .fill(Color(nsColor: .quaternaryLabelColor).opacity(self.selected ? 0.18 : 0.1)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())

            self.latencyControl
        }
        .frame(height: T.compactRowHeight)
        .padding(.horizontal, T.space4)
        .padding(.vertical, T.space1)
        .background(
            RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                .fill(self.rowBackground))
        .onHover { self.isHovered = $0 }
    }

    /// The latency stays visible; the test action sits in its own trailing slot (shown on hover)
    /// instead of replacing the number, so you can read the result while re-testing.
    var latencyControl: some View {
        HStack(spacing: T.space2) {
            self.delayMetricView
                .opacity(self.isTesting ? 0.45 : 1)
                .frame(width: 50, alignment: .trailing)

            ZStack {
                if self.isTesting {
                    ProgressView()
                        .controlSize(.mini)
                } else if self.isHovered {
                    Button {
                        Task { await self.onTestLatency() }
                    } label: {
                        Image(systemName: "bolt")
                    }
                    .buttonStyle(IconButtonStyle(size: 20, showsRestingFill: false))
                    .help(self.testLatencyLabel)
                    .accessibilityLabel(self.testLatencyLabel)
                }
            }
            .frame(width: 20, height: 20)
        }
    }

    var rowBackground: Color {
        if self.selected {
            return self.nativeAccent.opacity(T.Opacity.tint)
        }
        if self.isHovered {
            return InteractiveFill.neutral(hovered: true, pressed: false)
        }
        return .clear
    }

    @ViewBuilder
    var delayMetricView: some View {
        if self.delayValue != nil {
            self.delayBadge(
                samples: self.delaySamples,
                fallbackText: self.delayText,
                showsHistory: self.showLatencyHistory)
        } else {
            Text(self.delayText)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(self.delayColor)
                .lineLimit(1)
                .minimumScaleFactor(T.minimumScale)
        }
    }
}

extension View {
    fileprivate func delayBadge(samples: [Int], fallbackText: String, showsHistory: Bool) -> some View {
        let value = samples.last ?? 0
        return HStack(alignment: .center, spacing: 5) {
            LatencySignalBars(samples: samples, showsHistory: showsHistory)
            Text(value == 0 ? fallbackText : "\(value)")
                .font(.system(size: T.FontSize.caption, weight: .medium, design: .monospaced))
                .foregroundStyle(self.nativePrimaryLabel)
                .lineLimit(1)
        }
    }
}

private struct LatencySignalBars: View {
    let samples: [Int]
    let showsHistory: Bool

    private static let barCount = ProxyDelayHistory.limit
    private static let barWidth: CGFloat = 2
    private static let barSpacing: CGFloat = 1.5
    private static let maxHeight: CGFloat = 13
    /// 尚未测过的槽位：一个不显眼的矮桩，和「测速超时」的红色短柱区分开。
    private static let placeholderHeight: CGFloat = 2

    /// 样本右对齐，最右一根永远是最新的一次；不足 barCount 时左侧补空槽。
    /// 高度不再是固定的递增阶梯，而是每根各自由自己那次的延迟决定。
    private var visibleSamples: [Int?] {
        let recent = Array(self.samples.suffix(Self.barCount))
        let padding = max(0, Self.barCount - recent.count)
        let padded: [Int?] = Array(repeating: nil, count: padding) + recent.map { Optional($0) }
        return self.showsHistory ? padded : Array(padded.suffix(1))
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Self.barSpacing) {
            ForEach(Array(self.visibleSamples.enumerated()), id: \.offset) { _, sample in
                RoundedRectangle(cornerRadius: 0.75, style: .continuous)
                    .fill(self.barColor(sample))
                    .frame(width: Self.barWidth, height: self.barHeight(sample))
            }
        }
        .frame(height: Self.maxHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }

    /// 柱子高度直接对应延迟数值本身：越慢越高。旁边就印着毫秒数，把它读成一根柱状图
    /// 才符合直觉——若反过来让「低延迟更高」，数字小的柱子反而更长，两者互相打架。
    /// 好坏由颜色表达：矮而绿是好，高而红是差，超时按最差处理。
    private func barHeight(_ sample: Int?) -> CGFloat {
        guard let sample else { return Self.placeholderHeight }
        switch LatencyLevel(delay: sample) {
        case .excellent: return 5
        case .good: return 7.5
        case .fair: return 10
        case .poor, .timeout: return Self.maxHeight
        }
    }

    private func barColor(_ sample: Int?) -> Color {
        guard let sample else {
            return Color(nsColor: .quaternaryLabelColor).opacity(0.35)
        }
        return self.latencyColor(sample)
    }
}

import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// 网络页「出口与 AI 地区」区块：一键检测出口信息与三项 AI 可用性，
/// 仅用户点击触发（无后台探测）；件O：每站点标注实际路径（直连／已拒绝／
/// 经代理／未知）、首次检测前过隐私确认、站点可配与配置变化静态提示。
struct ExitRegionSectionView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    /// 件L 追加B／L4：检测面板可折叠（默认展开，状态记忆）；收起时只留标题行与立即检测按钮。
    @AppStorage(RegionLockUIStateKeys.exitCheckExpanded) private var isExpanded: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: T.space2) {
            self.header

            VStack(alignment: .leading, spacing: T.space2) {
                VStack(alignment: .leading, spacing: 0) {
                    self.content
                }
                .groupedSection()

                ExitCheckSitesPanelView(store: self.appViewModel.exitCheckSiteStore)
            }
            .frame(maxHeight: self.isExpanded ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(self.isExpanded ? 1 : 0)
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.isExpanded)
        .appSheet(isPresented: self.$appViewModel.isExitRegionPrivacySheetVisible) {
            ExitRegionPrivacyConsentView()
        }
    }

    private var header: some View {
        HStack(spacing: T.space4) {
            // 标题行点击折叠（沿用件L 能力边界折叠形态）；立即检测按钮不受折叠影响。
            Button {
                self.isExpanded.toggle()
                self.appViewModel.regionLockNoteFoldToggle()
            } label: {
                HStack(spacing: T.space2) {
                    Text(self.tr("ui.section.exit_region"))
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(nativeSecondaryLabel)
                    Image(systemName: "chevron.right")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(nativeTertiaryLabel)
                        .rotationEffect(.degrees(self.isExpanded ? 90 : 0))
                }
                .padding(.leading, T.space8)
                .frame(minHeight: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowButtonStyle())
            .help(self.tr("ui.exit_region.section_tooltip"))

            Spacer(minLength: 0)

            // 检测中按钮转为「停止」（M5）：取消传播到取数与自持连接探测，远程目标仍禁用。
            Button {
                if self.appViewModel.isExitRegionChecking {
                    self.appViewModel.cancelExitRegionCheck()
                } else {
                    self.appViewModel.requestExitRegionCheck()
                }
            } label: {
                Label(
                    self.appViewModel.isExitRegionChecking
                        ? self.tr("ui.exit_region.action.stop")
                        : self.tr("ui.exit_region.action.check"),
                    systemImage: self.appViewModel.isExitRegionChecking ? "stop.fill" : "globe")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
            .disabled(self.appViewModel.isRemoteTarget)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            if self.appViewModel.isRemoteTarget {
                self.hintRow(self.tr("ui.exit_region.remote_hint"), symbol: "network.badge.shield.half.filled")
            } else if let notice = self.appViewModel.exitRegionNotice {
                self.hintRow(notice, symbol: "exclamationmark.circle")
            }

            if self.appViewModel.exitRegionRouteStale {
                self.hintRow(self.tr("ui.exit_region.route.stale"), symbol: "arrow.triangle.2.circlepath")
            }

            if let report = self.appViewModel.exitRegionReport {
                if !self.appViewModel.isRemoteTarget,
                   !self.appViewModel.isSystemProxyEnabled, !self.appViewModel.isTunEnabled
                {
                    self.hintRow(self.tr("ui.exit_region.no_proxy_hint"), symbol: "person.crop.circle.badge.xmark")
                }
                self.reportRows(report)
            } else if let empty = ExitRegionEmptyState.display(
                hasReport: false,
                isChecking: self.appViewModel.isExitRegionChecking,
                isRemoteTarget: self.appViewModel.isRemoteTarget)
            {
                // B40：首次检测（无报告）进行中同样用占位文案，三级色与 reportRows 占位一致。
                Text(self.tr(empty.key))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(empty.isChecking ? nativeTertiaryLabel : nativeSecondaryLabel)
            }

            // 锁定核验子块：在报告分支之后同层独立渲染（有无检测报告都显示；远程不显示）。
            self.regionLockVerificationBlock
        }
        .menuRowPadding(vertical: T.space4)
    }

    /// 锁定核验子块（仅已启用且本地）：节点上次核验／下次自动核验＋重新核验节点／链路图＋
    /// 通用分组提示。不依赖检测报告——开启锁定不产出报告，入口须始终在位。
    @ViewBuilder
    private var regionLockVerificationBlock: some View {
        if self.appViewModel.regionLockPolicy?.enabled == true, !self.appViewModel.isRemoteTarget {
            let state = self.appViewModel.regionLockState
            HairlineSeparator()
            Text(self.tr("ui.settings.region_lock_verify_subtitle"))
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
            self.valueRow(
                self.tr("ui.settings.region_lock_last_verified"),
                value: state.lastVerifiedAt.map { ValueFormatter.dateTime($0) }
                    ?? self.tr("ui.settings.region_lock_never_verified"))
            if let policy = self.appViewModel.regionLockPolicy, policy.probeIntervalHours > 0 {
                self.valueRow(
                    self.tr("ui.settings.region_lock_next_recheck"),
                    value: state.nextRecheckAt.map { ValueFormatter.dateTime($0) } ?? self.tr("ui.common.unknown"))
            }
            // r19 D35：零证据提示行（重试已排程／封顶停止／仅手动；实测证据、手动轮、
            // 解除或改锁时撤下）。
            switch AppViewModel.regionLockZeroEvidencePrompt(state: state) {
            case let .retryScheduled(at, attempt):
                self.hintRow(
                    self.tr("ui.settings.region_lock_retry_scheduled", ValueFormatter.dateTime(at), attempt, 5),
                    symbol: "arrow.triangle.2.circlepath")
            case .retryExhausted:
                self.hintRow(
                    self.tr("ui.settings.region_lock_retry_exhausted"),
                    symbol: "exclamationmark.circle")
            case .manualOnly:
                self.hintRow(
                    self.tr("ui.settings.region_lock_zero_evidence_manual"),
                    symbol: "info.circle")
            case nil:
                EmptyView()
            }
            HStack(spacing: T.space4) {
                Button {
                    Task { await self.appViewModel.regionLockRequestManualProbe() }
                } label: {
                    Label(self.tr("ui.proxy.region_lock_recheck"), systemImage: "arrow.clockwise")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(self.regionLockProbeInFlight)

                Button {
                    self.appViewModel.presentRegionLockLinkGraph()
                } label: {
                    Label(
                        self.tr("ui.proxy.region_lock_link_graph"),
                        systemImage: "point.3.connected.trianglepath.dotted")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
            // 通用分组提示（收窄／未同国／阻断／排除）：核验结果对通用分组的影响，归明细。
            ForEach(Array(state.hints.enumerated()), id: \.offset) { _, hint in
                if Self.isGeneralGroupHint(hint.kind) {
                    self.hintRow(self.appViewModel.regionLockHintText(hint), symbol: "info.circle")
                }
            }
        }
    }

    private static func isGeneralGroupHint(_ kind: RegionLockHint.Kind) -> Bool {
        switch kind {
        case .generalGroupNarrowed, .generalGroupNotSameCountry, .generalGroupBlocked, .generalGroupExcluded:
            true
        case .manualConflict, .manualTargetUnavailable:
            false
        }
    }

    /// 核验在途（activeProbe 非发布）：读取探测活动发布代次驱动刷新，重测按钮在途禁用。
    private var regionLockProbeInFlight: Bool {
        _ = self.appViewModel.regionLockProbeActivityTick
        return self.appViewModel.regionLockControl.activeProbe != nil
    }

    @ViewBuilder
    private func reportRows(_ report: ExitRegionCheckReport) -> some View {
        let unknown = self.tr("ui.exit_region.status.unknown")
        // 检测进行中（l4-probe-dns）：通用出口与 AI 出口两块的行值用占位文案替代旧值
        // （旧 IP、旧 AI 出口、旧检测时间不得残留），完成后恢复显示新结果；行结构不变。
        let checking = self.appViewModel.isExitRegionChecking
        let checkingPlaceholder: String? = checking ? self.tr("ui.exit_region.checking") : nil
        let location = [report.exitInfo.country, report.exitInfo.city]
            .compactMap(\.self)
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        self.valueRow(
            self.tr("ui.exit_region.label.ip"),
            value: checkingPlaceholder ?? (report.exitInfo.ip ?? unknown),
            route: checking ? nil : report.routePaths[report.exitInfoSourceHost ?? ""],
            monospaced: !checking,
            isPlaceholder: checking)
        self.valueRow(
            self.tr("ui.exit_region.label.location"),
            value: checkingPlaceholder ?? (location.isEmpty ? unknown : location),
            isPlaceholder: checking)
        self.valueRow(
            self.tr("ui.exit_region.label.org"),
            value: checkingPlaceholder ?? (report.exitInfo.org ?? unknown),
            isPlaceholder: checking)
        self.valueRow(
            self.tr("ui.exit_region.label.hosting"),
            value: checkingPlaceholder ?? (report.exitInfo.isHosting.map { value in
                self.tr(value ? "ui.exit_region.hosting.yes" : "ui.exit_region.hosting.no")
            } ?? unknown),
            isPlaceholder: checking)

        // BOSS 目检修正：两块之间加发丝分隔，避免堆叠误读。
        HairlineSeparator()

        // 件L 追加C：AI 三行小标题——与上方通用出口信息区分（BOSS 误读实证）；字号与行标签一致。
        Text(self.tr("ui.exit_region.ai_subtitle"))
            .font(.app(size: T.FontSize.body, weight: .semibold))
            .foregroundStyle(nativeSecondaryLabel)

        if let checkingPlaceholder {
            self.valueRow(self.tr("ui.exit_region.label.chatgpt"), value: checkingPlaceholder, isPlaceholder: true)
            self.valueRow(self.tr("ui.exit_region.label.claude"), value: checkingPlaceholder, isPlaceholder: true)
            self.valueRow(self.tr("ui.exit_region.label.gemini"), value: checkingPlaceholder, isPlaceholder: true)
        } else {
            self.statusRow(
                self.tr("ui.exit_region.label.chatgpt"),
                status: report.chatgpt,
                route: report.routePaths[ExitRegionCheckConfig.chatgptHost ?? ""],
                regionLocked: self.appViewModel.isExitRegionAIBlockedByRegionLock(
                    status: report.chatgpt, host: ExitRegionCheckConfig.chatgptHost))
            self.statusRow(
                self.tr("ui.exit_region.label.claude"),
                status: report.claude,
                route: report.routePaths[ExitRegionCheckConfig.claudeHost ?? ""],
                regionLocked: self.appViewModel.isExitRegionAIBlockedByRegionLock(
                    status: report.claude, host: ExitRegionCheckConfig.claudeHost),
                challenge: report.claudeChallengeRequired)
            self.statusRow(
                self.tr("ui.exit_region.label.gemini"),
                status: report.gemini,
                route: report.routePaths[ExitRegionCheckConfig.geminiHost ?? ""],
                regionLocked: self.appViewModel.isExitRegionAIBlockedByRegionLock(
                    status: report.gemini, host: ExitRegionCheckConfig.geminiHost))
        }

        ForEach(report.customSiteResults, id: \.urlString) { site in
            self.valueRow(
                site.host,
                value: checkingPlaceholder ?? (site.ip ?? unknown),
                route: checking ? nil : report.routePaths[site.urlString],
                monospaced: !checking,
                isPlaceholder: checking)
        }

        // r20 修订 B：Claude 需人机验证时附提示（出口 IP 信誉信号说明）；检测中不显示
        // （与 Gemini 提示同款 !checking，不残留旧结论）。
        if report.claudeChallengeRequired, !checking {
            self.hintRow(self.tr("ui.exit_region.claude.challenge_hint"), symbol: "exclamationmark.circle")
        }

        // 被地区锁定阻断的未知行归因明确，不再叠加人机验证猜测提示；检测中不显示
        // 上一轮的猜测提示（旧结果占位期间不残留旧结论）。
        if report.needsGeminiVerificationHint,
           !checking,
           !self.appViewModel.isExitRegionAIBlockedByRegionLock(
               status: report.gemini, host: ExitRegionCheckConfig.geminiHost)
        {
            self.hintRow(self.tr("ui.exit_region.gemini.hint"), symbol: "questionmark.circle")
        }

        self.valueRow(
            self.tr("ui.exit_region.label.checked_at"),
            value: checkingPlaceholder ?? ValueFormatter.dateTime(report.checkedAt),
            isPlaceholder: checking)

        HStack(spacing: T.space4) {
            if self.appViewModel.rejectedExitCheckHosts.contains(
                where: { host in report.requestRecords.contains { $0.host == host } })
            {
                Button {
                    self.appViewModel.showConnectionsTabFromExitRegion()
                } label: {
                    Label(self.tr("ui.exit_region.action.view_connections"), systemImage: "list.bullet.rectangle")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(checking)
            }

            Spacer(minLength: 0)

            Button {
                self.appViewModel.copyExitRegionReport()
            } label: {
                Label(self.tr("ui.exit_region.action.copy"), systemImage: "doc.on.doc")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
            .disabled(checking)
        }
    }

    private func valueRow(
        _ title: String,
        value: String,
        route: ExitRouteKind? = nil,
        monospaced: Bool = false,
        isPlaceholder: Bool = false) -> some View
    {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)

            Spacer(minLength: 0)

            self.routeTag(route)

            // 值文本优先于路径标注（M7）：空间不足时截断标注、不截断值。
            // 占位（检测进行中）用次要以下的三级色，与实际值区分。
            Text(value)
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(isPlaceholder ? nativeTertiaryLabel : nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .monospaced(monospaced)
                .layoutPriority(1)
        }
    }

    private func statusRow(
        _ title: String,
        status: AIRegionStatus,
        route: ExitRouteKind? = nil,
        regionLocked: Bool = false,
        challenge: Bool = false) -> some View
    {
        HStack(spacing: T.space6) {
            Text(title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)

            Spacer(minLength: 0)

            self.routeTag(route)

            Text(self.statusTextText(status, regionLocked: regionLocked, challenge: challenge))
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(self.statusColor(status, regionLocked: regionLocked, challenge: challenge))
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
        }
    }

    /// 路径标注（件O O1）：空值（未关联）不显示，避免把未检测的选择误标成已核验。
    @ViewBuilder
    private func routeTag(_ kind: ExitRouteKind?) -> some View {
        if let kind {
            Text(self.routeText(kind))
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .foregroundStyle(self.routeColor(kind))
                .lineLimit(1)
                .truncationMode(.tail)
                .help(self.routeText(kind))
        }
    }

    private func routeText(_ kind: ExitRouteKind) -> String {
        switch kind {
        case .direct:
            return self.tr("ui.exit_region.route.direct")
        case .rejected:
            return self.tr("ui.exit_region.route.rejected")
        case let .proxied(group, node):
            let exit = node.map { "\(group)[\($0)]" } ?? group
            return self.tr("ui.exit_region.route.proxied") + exit
        case .unknown:
            return self.tr("ui.exit_region.status.unknown")
        }
    }

    private func routeColor(_ kind: ExitRouteKind) -> Color {
        switch kind {
        case .direct: nativePositive.opacity(T.Opacity.solid)
        case .rejected: nativeCritical.opacity(T.Opacity.solid)
        case .proxied: nativeSecondaryLabel
        case .unknown: nativeTertiaryLabel
        }
    }

    private func hintRow(_ text: String, symbol: String) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .foregroundStyle(nativeTertiaryLabel)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func statusTextText(
        _ status: AIRegionStatus, regionLocked: Bool = false, challenge: Bool = false) -> String
    {
        switch status {
        case let .available(region):
            let key = challenge ? "ui.exit_region.status.available_challenge" : "ui.exit_region.status.available"
            return region.map { "\(self.tr(key)) (\($0))" } ?? self.tr(key)
        case let .restricted(region):
            return region.map { "\(self.tr("ui.exit_region.status.restricted")) (\($0))" }
                ?? self.tr("ui.exit_region.status.restricted")
        case .unknown:
            if regionLocked {
                return self.tr("ui.exit_region.status.region_locked")
            } else {
                return self.tr("ui.exit_region.status.unknown")
            }
        }
    }

    private func statusColor(
        _ status: AIRegionStatus, regionLocked: Bool = false, challenge: Bool = false) -> Color
    {
        switch status {
        case .available:
            // 需人机验证用次要标签色，与纯可用的绿色区分（r20 修订 B）。
            challenge ? nativeSecondaryLabel : nativePositive.opacity(T.Opacity.solid)
        case .restricted: nativeCritical.opacity(T.Opacity.solid)
        case .unknown:
            regionLocked
                ? nativeCritical.opacity(T.Opacity.solid)
                : nativeTertiaryLabel
        }
    }
}

// MARK: - 隐私确认弹层（件O O3）

private struct ExitRegionPrivacyConsentView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            Text(self.tr("ui.exit_region.privacy.title"))
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(nativePrimaryLabel)

            Text(self.tr("ui.exit_region.privacy.body"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)

            Text(self.tr("ui.exit_region.privacy.domains_title"))
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .foregroundStyle(nativeSecondaryLabel)

            VStack(alignment: .leading, spacing: T.space2) {
                ForEach(self.appViewModel.exitRegionPrivacyPromptDomains, id: \.self) { domain in
                    Text(domain)
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .monospaced()
                        .foregroundStyle(nativePrimaryLabel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, T.space4)
            .padding(.vertical, T.space4)
            .background {
                RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous)
                    .fill(nativeControlFill)
            }

            HStack(spacing: T.space4) {
                Button {
                    self.appViewModel.cancelExitRegionPrivacyPrompt()
                } label: {
                    Label(self.tr("ui.exit_region.privacy.cancel"), systemImage: "xmark")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)

                Spacer(minLength: 0)

                Button {
                    self.appViewModel.confirmExitRegionPrivacyAndRunCheck()
                } label: {
                    Label(self.tr("ui.exit_region.privacy.confirm"), systemImage: "checkmark.shield")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
            .padding(.top, T.space2)
        }
        .padding(T.space8)
        .frame(width: 340, alignment: .leading)
    }
}

// MARK: - 检测站点管理（件O O2）

private struct ExitCheckSitesPanelView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @ObservedObject var store: ExitCheckSiteStore
    @State private var isExpanded = false
    @State private var draftURL = ""

    private var validatedDraft: String? {
        if case let .success(normalized) = ExitCheckSiteValidator.validate(
            draftURL,
            existing: self.store.siteURLStrings)
        {
            return normalized
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space2) {
            self.toggleRow

            VStack(alignment: .leading, spacing: 0) {
                if self.isExpanded {
                    self.expandedPanel
                }
            }
            .groupedSection()
            .frame(maxHeight: self.isExpanded ? .infinity : 0, alignment: .top)
            .clipped()
            .opacity(self.isExpanded ? 1 : 0)
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.isExpanded)
    }

    private var toggleRow: some View {
        Button {
            self.isExpanded.toggle()
        } label: {
            HStack(spacing: T.space4) {
                Text(self.tr("ui.exit_region.sites.title"))
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeSecondaryLabel)
                    .padding(.leading, T.space8)
                    .frame(minHeight: 22)
                    .help(self.tr("ui.exit_region.sites.tooltip"))

                Spacer(minLength: 0)

                HStack(spacing: T.space2) {
                    let count = self.store.sites.count
                    if count > 0 {
                        Text("\(count)")
                            .foregroundStyle(nativeSecondaryLabel)
                            .lineLimit(1)
                    }
                    Image(systemName: "chevron.right")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(nativeTertiaryLabel)
                        .rotationEffect(.degrees(self.isExpanded ? 90 : 0))
                }
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .padding(.trailing, T.space8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())
    }

    private var expandedPanel: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            Text(self.tr("ui.exit_region.sites.builtin_hint"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(ExitRegionCheckConfig.builtInQueryHosts, id: \.self) { host in
                HStack(spacing: T.space6) {
                    Image(systemName: "lock")
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .foregroundStyle(nativeTertiaryLabel)
                    Text(host)
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .monospaced()
                        .foregroundStyle(nativeSecondaryLabel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            if self.store.sites.isEmpty {
                Text(self.tr("ui.exit_region.sites.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
            } else {
                ForEach(self.store.sites) { site in
                    self.customSiteRow(site)
                }
            }

            HStack(spacing: T.space4) {
                TextField(
                    self.tr("ui.exit_region.sites.placeholder"),
                    text: self.$draftURL)
                    .appTextField()
                    .onSubmit(self.confirmDraft)

                Button {
                    self.confirmDraft()
                } label: {
                    Label(self.tr("ui.exit_region.sites.add"), systemImage: "plus")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(self.validatedDraft == nil)
            }

            if let error = self.store.validationError {
                Text(self.validationErrorText(error))
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeCritical.opacity(T.Opacity.solid))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(self.tr("ui.exit_region.sites.limit_hint"))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeTertiaryLabel)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                self.appViewModel.exitCheckSiteStore.resetPrivacyAcknowledgement()
            } label: {
                Label(self.tr("ui.exit_region.action.reset_privacy"), systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
        .menuRowPadding(vertical: T.space4)
    }

    private func customSiteRow(_ site: ExitCheckSite) -> some View {
        HStack(spacing: T.space4) {
            Button {
                self.store.moveSite(id: site.id, up: true)
            } label: {
                Image(systemName: "chevron.up")
            }
            .buttonStyle(IconButtonStyle(size: 22, showsRestingFill: false))
            .accessibilityLabel(self.tr("ui.exit_region.sites.action.move_up"))

            Button {
                self.store.moveSite(id: site.id, up: false)
            } label: {
                Image(systemName: "chevron.down")
            }
            .buttonStyle(IconButtonStyle(size: 22, showsRestingFill: false))
            .accessibilityLabel(self.tr("ui.exit_region.sites.action.move_down"))

            Text(site.urlString)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .monospaced()
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)

            Spacer(minLength: 0)

            Button {
                self.store.removeSite(id: site.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(IconButtonStyle(size: 22, destructive: true, showsRestingFill: false))
            .accessibilityLabel(self.tr("ui.exit_region.sites.action.remove"))
        }
    }

    private func confirmDraft() {
        guard let normalized = self.validatedDraft else { return }
        if self.store.addSite(urlString: normalized) {
            self.draftURL = ""
        }
    }

    private func validationErrorText(_ error: ExitCheckSiteValidationError) -> String {
        switch error {
        case .malformed:
            self.tr("ui.exit_region.sites.error.malformed")
        case .notHTTPS:
            self.tr("ui.exit_region.sites.error.not_https")
        case .containsCredentials:
            self.tr("ui.exit_region.sites.error.contains_credentials")
        case .containsFragment:
            self.tr("ui.exit_region.sites.error.contains_fragment")
        case .duplicate:
            self.tr("ui.exit_region.sites.error.duplicate")
        case .limitReached:
            self.tr("ui.exit_region.sites.error.limit_reached")
        }
    }
}

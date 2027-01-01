import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

// v1.5 件L L2.3c1（CORE_UPGRADE_SPEC 件L L3/L5）：代理页地区锁定消费——锁定组锁图标＋
// 相位徽标（持续状态）、候选一键开启提示条（D12）、账号地区不一致（D18）与嗅探改写
// （D21）行内提示。改锁确认与开启确认弹层挂根视图，两页共用。

/// 锁定组行徽标显示模型（文案、符号、色调与悬停说明）。
struct RegionLockGroupBadgeDisplay {
    let text: String
    let symbol: String
    let tint: Color
    let help: String
}

extension ProxyTabView {
    // MARK: - 锁定组徽标

    func regionLockGroupBadgeDisplay(for group: ProxyGroup) -> RegionLockGroupBadgeDisplay? {
        guard self.appViewModel.isRegionLockedGroup(group.name),
              let policy = self.appViewModel.regionLockPolicy
        else { return nil }
        let state = self.appViewModel.regionLockState
        let originalName = self.appViewModel.regionLockDisplayName(group.name)
        let hasConflict = state.hints.contains { $0.kind == .manualConflict && $0.group == originalName }
        guard let key = AppViewModel.regionLockGroupBadgeKey(
            phase: state.phase,
            blockedReason: state.blockedReason,
            ipv4Only: !policy.probeIPv6,
            hasManualConflict: hasConflict)
        else { return nil }
        let lockedText = self.tr("ui.proxy.region_lock_badge", state.expectedCountry)
        let text = key == "ui.proxy.region_lock_badge" ? lockedText : self.tr(key)
        let help = key == "ui.proxy.region_lock_ipv4_only"
            ? "\(lockedText) · \(text)"
            : text
        return RegionLockGroupBadgeDisplay(
            text: text,
            symbol: self.regionLockBadgeSymbol(key),
            tint: self.regionLockBadgeTint(phase: state.phase, key: key),
            help: help)
    }

    func regionLockGroupBadgeView(_ badge: RegionLockGroupBadgeDisplay) -> some View {
        HStack(spacing: T.space1) {
            Image(systemName: "lock.fill")
                .font(.system(size: T.FontSize.caption - 2, weight: .semibold))
                .foregroundStyle(badge.tint)
            Text(badge.text)
                .font(.app(size: T.FontSize.caption - 1, weight: .medium))
                .foregroundStyle(badge.tint)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, T.space2)
        .padding(.vertical, T.space1)
        .background(nativeBadgeCapsule())
        .help(badge.help)
        .accessibilityLabel(badge.help)
        .accessibilityHint(self.tr("ui.proxy.region_lock_locked_help"))
    }

    private func regionLockBadgeSymbol(_ key: String) -> String {
        switch key {
        case "ui.proxy.region_lock_pending": "arrow.triangle.2.circlepath"
        case "ui.proxy.region_lock_unknown": "questionmark.circle"
        case "ui.proxy.region_lock_blocked": "exclamationmark.octagon"
        case "ui.proxy.region_lock_ipv4_only": "4.circle"
        case "ui.proxy.region_lock_conflict": "exclamationmark.circle"
        case "ui.proxy.region_lock_apply_failed": "xmark.octagon"
        case "ui.proxy.region_lock_inactive": "exclamationmark.shield"
        default: "lock.fill"
        }
    }

    private func regionLockBadgeTint(phase: RegionLockPhase, key: String) -> Color {
        if key == "ui.proxy.region_lock_conflict" { return nativeWarning.opacity(T.Opacity.solid) }
        return switch phase {
        case .locked: nativePositive.opacity(T.Opacity.solid)
        case .blocked, .applyFailed: nativeCritical.opacity(T.Opacity.solid)
        case .protectionUnconfirmed: nativeWarning.opacity(T.Opacity.solid)
        case .idle, .pendingVerification: nativeSecondaryLabel
        }
    }

    // MARK: - 候选一键开启提示条（D12）

    func regionLockCandidateBar(_ suggestion: RegionLockCandidateSuggestion) -> some View {
        HStack(alignment: .center, spacing: T.space4) {
            Image(systemName: "lock.shield")
                .font(.system(size: T.FontSize.callout, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)

            Text(self.tr("ui.proxy.region_lock_candidate_notice", suggestion.group ?? ""))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativePrimaryLabel)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                // 进入开启确认流程（不自动开启）。
                self.appViewModel.requestRegionLockEnable()
            } label: {
                Text(self.tr("ui.proxy.region_lock_enable_now"))
                    .frame(minWidth: 36, alignment: .center)
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space4)
        .groupedSection()
    }

    // MARK: - 行内提示（D18／D21，不用横幅）

    func regionLockInlineHint(_ text: String, symbol: String) -> some View {
        HStack(spacing: T.space4) {
            Image(systemName: symbol)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeTertiaryLabel)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, T.space6)
    }

    var regionLockAccountMismatchText: String? {
        guard self.appViewModel.regionLockAccountRegionMismatch,
              let policy = self.appViewModel.regionLockPolicy
        else { return nil }
        return self.tr(
            "ui.proxy.region_lock_account_mismatch",
            policy.accountRegion ?? "",
            self.appViewModel.regionLockState.measuredCountries.sorted().joined(separator: ", "))
    }

    // MARK: - 锁定组右键菜单（改锁／重新检测／解除，L5 共用操作）

    @ViewBuilder
    func regionLockLockedGroupContextMenu(for group: ProxyGroup) -> some View {
        if self.appViewModel.isRegionLockedGroup(group.name) {
            Divider()
            Menu(self.tr("ui.proxy.region_lock_change_region")) {
                ForEach(self.appViewModel.regionLockLockedRegionOptions(), id: \.name) { option in
                    Button {
                        self.appViewModel.requestRegionLockChange(option: option.name)
                    } label: {
                        Text(option.isEmptyPool
                            ? "\(option.name) (\(self.tr("ui.settings.region_lock_empty_pool")))"
                            : option.name)
                    }
                    .disabled(option.isEmptyPool || option.name == self.appViewModel.regionLockPolicy?.option)
                }
            }
            Button(self.tr("ui.proxy.region_lock_recheck")) {
                Task { await self.appViewModel.regionLockRequestManualProbe() }
            }
            Button(self.tr("ui.proxy.region_lock_link_graph")) {
                self.appViewModel.presentRegionLockLinkGraph()
            }
            .disabled(self.appViewModel.showsDashboard)
            Button(self.tr("ui.proxy.region_lock_unlock")) {
                Task { await self.appViewModel.disableRegionLock() }
            }
        }
    }
}

import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// v1.5 件L L2.3c2（CORE_UPGRADE_SPEC 件L L2.3）：AI 出口地区锁定链路图（sheet）。
/// 锁定组 → 锁定地区 → 节点行（准入状态、期望／实测国家分列、地址族、核验时间与有效期、
/// 未知原因）；通用组状态区；单节点／整组重测、改锁（空池不可选、二次确认显示旧新目标、
/// 取消零写入）、解除锁定、偏离恢复确认；复制报告仅用户点击（脱敏）。入口按钮由 L2.3c1
/// 放置，经 isRegionLockLinkGraphSheetVisible 呈现本视图（先例：ExitRegionSectionView）。
struct RegionLockLinkGraphView: TranslatingView {
    /// 节点行高估算（评审 M6／复验 Important-2 及追加批）：纵向 padding 8＋标题 HStack 24
    /// （重测按钮 minHeight 主导）＋行距 2＋明细 11pt 最多 3 行（行高约 13.2）≈ 74，取 84
    /// 留余量。「3 行」来源（en 最坏口径，可复核）：明细最多 6 段——期望／实测国家、地址
    /// 族、上次核验、有效期至 5 个固定段＋可选未知原因段，" · " 连接；每段＝标签＋空格＋
    /// 值，值上限＝国家码 2／缺省 none 4、地址族文案 ≤14（"Family unknown"）、日期时间 19、
    /// 未知原因最长 49（"Probe environment not equivalent to the main core"）；固定段最坏约
    /// 130 字符（含标签与 4 个分隔符）。
    /// 明细宽约 372pt＝420（sheet 宽）− 2×8（sheet padding）− 2×6（节点区行水平 padding）
    /// − 2×4（分组 padding）− 2×6（节点行水平 padding），11pt 约合 60 字符／行 → 固定段
    /// 最坏约 3 行；含未知原因段（再＋约 67 字符）会触第 4 行，由 ScrollView 滚动呈现——
    /// 限高是近似，宁欠勿过（欠则滚动可及，过则常留白）。
    static let rowHeightEstimate: CGFloat = 84
    /// 节点区高度上限（行数多时改为滚动）。
    static let heightCap: CGFloat = 320

    @EnvironmentObject var appViewModel: AppViewModel
    /// 改锁二次确认草稿（nil＝未发起；取消仅清空草稿，不调用任何编排入口）。
    @State private var changeLockDraft: RegionLockLinkGraphChangeLockDraft?
    @State private var isUnlockConfirmationVisible = false

    var body: some View {
        let model = self.appViewModel.regionLockLinkGraphModel()
        VStack(alignment: .leading, spacing: T.space6) {
            self.header(model)
            if model.isEmpty {
                Text(self.tr("ui.regionlock.linkgraph.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .menuRowPadding(vertical: T.space4)
            } else {
                self.summary(model)
                self.driftSection(model)
                self.nodeSection(model)
                self.generalSection(model)
                self.actionRow(model)
                self.boundaryNotes
            }
            self.footer(model)
        }
        .padding(T.space8)
        .frame(width: 420, alignment: .leading)
        .alert(
            self.tr("ui.regionlock.linkgraph.change.confirm_title"),
            isPresented: self.changeLockAlertBinding,
            presenting: self.changeLockDraft)
        { draft in
            Button(self.tr("ui.regionlock.linkgraph.change.cancel"), role: .cancel) {
                self.changeLockDraft = nil
            }
            Button(self.tr("ui.regionlock.linkgraph.change.confirm")) {
                // 评审 M5：防御性守卫——不可确认（空池／无国家／与当前相同）零写入。
                guard draft.isConfirmable else { return }
                self.changeLockDraft = nil
                Task {
                    await self.appViewModel.changeRegionLock(option: draft.newOption, country: draft.newCountry)
                }
            }
            .disabled(!draft.isConfirmable)
        } message: { draft in
            Text(self.tr(
                "ui.regionlock.linkgraph.change.confirm_message",
                draft.oldOption,
                draft.oldCountry,
                draft.newOption,
                draft.newCountry))
        }
        .alert(
                self.tr("ui.regionlock.linkgraph.unlock.confirm_title"),
                isPresented: self.$isUnlockConfirmationVisible)
        {
            Button(self.tr("ui.regionlock.linkgraph.change.cancel"), role: .cancel) {}
            Button(self.tr("ui.regionlock.linkgraph.unlock.confirm"), role: .destructive) {
                Task { await self.appViewModel.disableRegionLock() }
            }
            } message: {
                Text(self.tr("ui.regionlock.linkgraph.unlock.confirm_message"))
            }
    }

    private var changeLockAlertBinding: Binding<Bool> {
        Binding(
            get: { self.changeLockDraft != nil },
            set: { visible in
                if !visible {
                    self.changeLockDraft = nil
                }
            })
    }

    // MARK: - 标题与概要

    private func header(_ model: RegionLockLinkGraphModel) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: "lock.shield")
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
            Text(self.tr("ui.regionlock.linkgraph.title"))
                .font(.app(size: T.FontSize.title3, weight: .semibold))
                .foregroundStyle(nativePrimaryLabel)
            Spacer(minLength: 0)
            if !model.isEmpty {
                Text(RegionLockLinkGraphText.phaseText(model.phase, t: { self.tr($0) }))
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(self.phaseColor(model.phase))
            }
        }
    }

    private func summary(_ model: RegionLockLinkGraphModel) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            self.summaryRow(self.tr("ui.regionlock.linkgraph.locked_group"), value: model.lockedGroup)
            self.summaryRow(self.tr("ui.regionlock.linkgraph.locked_option"), value: model.lockedOption)
            self.summaryRow(self.tr("ui.regionlock.linkgraph.expected_country"), value: model.expectedCountry)
            if !model.measuredCountries.isEmpty {
                self.summaryRow(
                    self.tr("ui.regionlock.linkgraph.measured_country"),
                    value: model.measuredCountries.joined(separator: " / "))
            }
            if let progress = model.progress {
                self.hintRow(
                    self.tr("ui.regionlock.linkgraph.progress", progress.completed, progress.total),
                    symbol: "hourglass",
                    color: nativeSecondaryLabel)
            }
            if let lastVerifiedAt = model.lastVerifiedAt {
                self.summaryRow(
                    self.tr("ui.regionlock.linkgraph.last_verified"),
                    value: ValueFormatter.dateTime(lastVerifiedAt))
            }
            if let nextRecheckAt = model.nextRecheckAt {
                self.summaryRow(
                    self.tr("ui.regionlock.linkgraph.next_recheck"),
                    value: ValueFormatter.dateTime(nextRecheckAt))
            }
            // r19 D35：零证据提示行（与设置区同口径；实测证据、手动轮、解除或改锁时撤下）。
            switch model.zeroEvidencePrompt {
            case let .retryScheduled(at, attempt):
                self.hintRow(
                    self.tr("ui.settings.region_lock_retry_scheduled", ValueFormatter.dateTime(at), attempt, 5),
                    symbol: "arrow.triangle.2.circlepath",
                    color: nativeWarning.opacity(T.Opacity.solid))
            case .retryExhausted:
                self.hintRow(
                    self.tr("ui.settings.region_lock_retry_exhausted"),
                    symbol: "exclamationmark.circle",
                    color: nativeWarning.opacity(T.Opacity.solid))
            case .manualOnly:
                self.hintRow(
                    self.tr("ui.settings.region_lock_zero_evidence_manual"),
                    symbol: "info.circle",
                    color: nativeTertiaryLabel)
            case nil:
                EmptyView()
            }
            if let blockedReason = model.blockedReason {
                self.hintRow(
                    RegionLockLinkGraphText.blockedReasonText(blockedReason, t: { self.tr($0) }),
                    symbol: "exclamationmark.triangle",
                    color: nativeWarning.opacity(T.Opacity.solid))
            }
            if model.driftPendingConfirmation {
                self.hintRow(
                    self.tr("ui.regionlock.linkgraph.drift_pending"),
                    symbol: "arrow.triangle.2.circlepath",
                    color: nativeWarning.opacity(T.Opacity.solid))
            }
        }
        .menuRowPadding(vertical: T.space4)
        .groupedSection()
    }

    private func summaryRow(_ title: String, value: String) -> some View {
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
    }

    // MARK: - 偏离明细（评审 M2：设计稿 :328「记录期望与实测地区」的链路图落点）

    @ViewBuilder
    private func driftSection(_ model: RegionLockLinkGraphModel) -> some View {
        if !model.drifts.isEmpty {
            VStack(alignment: .leading, spacing: T.space2) {
                Text(self.tr("ui.regionlock.linkgraph.drifts.title"))
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeSecondaryLabel)
                ForEach(model.drifts.indices, id: \.self) { index in
                    self.driftRow(model.drifts[index])
                }
            }
            .menuRowPadding(vertical: T.space4)
            .groupedSection()
        }
    }

    private func driftRow(_ drift: RegionLockDriftRecord) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            HStack(spacing: T.space6) {
                Text(self.appViewModel.regionLockDisplayName(drift.nodeName))
                    .font(.app(size: T.FontSize.body, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Text(ValueFormatter.dateTime(drift.occurredAt))
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeTertiaryLabel)
                    .lineLimit(1)
            }
            Text(self.driftDetailText(drift))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, T.space2)
    }

    /// 偏离明细：期望与实测分列；实测未知如实标未知（不是不合格）。
    private func driftDetailText(_ drift: RegionLockDriftRecord) -> String {
        let unknown = self.tr("ui.regionlock.linkgraph.status.unknown")
        return self.tr("ui.regionlock.linkgraph.expected_country") + " " + drift.expectedCountry
            + " · " + self.tr("ui.regionlock.linkgraph.measured_country") + " "
            + (drift.measuredCountry ?? unknown)
    }

    // MARK: - 节点行

    private func nodeSection(_ model: RegionLockLinkGraphModel) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            Text(self.tr("ui.regionlock.linkgraph.nodes.title"))
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
            if model.rows.isEmpty {
                Text(self.tr("ui.regionlock.linkgraph.nodes.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
            } else {
                // 评审 M6：节点区确定性限高——「行高估算×行数」与上限取 min，超出可滚动。
                // ScrollView 单独使用，不与 fixedSize(vertical:) 组合（避免高度抖动）。
                ScrollView {
                    VStack(alignment: .leading, spacing: T.space2) {
                        ForEach(model.rows, id: \.identity) { row in
                            self.nodeRow(row, model: model)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: min(CGFloat(model.rows.count) * Self.rowHeightEstimate, Self.heightCap))
            }
        }
        .menuRowPadding(vertical: T.space4)
        .groupedSection()
    }

    private func nodeRow(_ row: RegionLockLinkGraphRow, model: RegionLockLinkGraphModel) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            HStack(spacing: T.space6) {
                Text(row.displayName)
                    .font(.app(size: T.FontSize.body, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let provider = row.provider {
                    Text(provider)
                        .font(.app(size: T.FontSize.caption, weight: .regular))
                        .foregroundStyle(nativeTertiaryLabel)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 0)
                Text(RegionLockLinkGraphText.statusText(row, t: { self.tr($0) }))
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(self.rowStatusColor(row))
                    .lineLimit(1)
                Button {
                    Task { await self.appViewModel.regionLockRequestManualProbe(identities: [row.identity]) }
                } label: {
                    Text(self.tr("ui.regionlock.linkgraph.node.retest"))
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(model.isRemoteTarget || model.isProbeInFlight)
            }
            Text(self.nodeDetailText(row))
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, T.space4)
    }

    /// 节点明细：期望与实测分列、地址族、上次核验与有效期、未知原因（有则显示）。
    private func nodeDetailText(_ row: RegionLockLinkGraphRow) -> String {
        let none = self.tr("ui.regionlock.linkgraph.report.none")
        let notVerified = self.tr("ui.regionlock.linkgraph.report.not_verified")
        var parts: [String] = [
            self.tr("ui.regionlock.linkgraph.expected_country") + " " + row.expectedCountry,
            self.tr("ui.regionlock.linkgraph.measured_country") + " " + (row.measuredCountry ?? none),
            RegionLockLinkGraphText.familyText(row.addressFamily, t: { self.tr($0) }),
            self.tr("ui.regionlock.linkgraph.node.sampled_at") + " "
                + (row.sampledAt.map(ValueFormatter.dateTime) ?? notVerified),
            self.tr("ui.regionlock.linkgraph.node.valid_until") + " "
                + (row.validUntil.map(ValueFormatter.dateTime) ?? none),
        ]
        if let reason = RegionLockLinkGraphText.unknownReasonText(row.unknownReason, t: { self.tr($0) }) {
            parts.append(self.tr("ui.regionlock.linkgraph.node.unknown_reason") + " " + reason)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 通用组区

    /// 评审 M7「手选目标不可用」态覆盖域口径：该态仅覆盖通用出口组——手选目标被准入
    /// 剔除（映射说明 conflicts 的 targetRemovedByRestriction → 运行态 hints 的
    /// manualTargetUnavailable），按组名匹配后优先于该组其他状态呈现。锁定组自身的手选
    /// 冲突（lockedOptionMismatch）不属本区，属改锁确认流程；未被收窄／豁免／无证据的
    /// 通用组按「保留原路径」呈现，不冒充已核验出口。
    private func generalSection(_ model: RegionLockLinkGraphModel) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            Text(self.tr("ui.regionlock.linkgraph.general.title"))
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
            if model.generalGroups.isEmpty {
                Text(self.tr("ui.regionlock.linkgraph.general.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
            } else {
                ForEach(model.generalGroups, id: \.group) { group in
                    self.generalRow(group)
                }
            }
        }
        .menuRowPadding(vertical: T.space4)
        .groupedSection()
    }

    private func generalRow(_ group: RegionLockLinkGraphGeneralGroupRow) -> some View {
        VStack(alignment: .leading, spacing: T.space2) {
            HStack(spacing: T.space6) {
                Text(group.displayName)
                    .font(.app(size: T.FontSize.body, weight: .medium))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Text(RegionLockLinkGraphText.generalStateText(group.state, t: { self.tr($0) }))
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(self.generalStateColor(group.state))
                    .lineLimit(1)
            }
            if let manualTarget = group.manualTarget {
                Text(self.tr("ui.regionlock.linkgraph.general.manual_target") + " " + manualTarget)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(.vertical, T.space2)
    }

    // MARK: - 操作区

    private func actionRow(_ model: RegionLockLinkGraphModel) -> some View {
        HStack(spacing: T.space4) {
            Button {
                Task { await self.appViewModel.regionLockRequestManualProbe() }
            } label: {
                Label(self.tr("ui.regionlock.linkgraph.action.retest_all"), systemImage: "arrow.clockwise")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
            .disabled(model.isRemoteTarget || model.isProbeInFlight)

            ChipMenu(title: self.tr("ui.regionlock.linkgraph.action.change_lock"), symbol: "lock.rotation") {
                ForEach(model.options, id: \.option) { option in
                    Button {
                        self.changeLockDraft = RegionLockLinkGraphChangeLockDraft(
                            oldOption: model.lockedOption,
                            oldCountry: model.expectedCountry,
                            newOption: option.option,
                            newCountry: option.country ?? "",
                            isSelectable: option.isSelectable)
                    } label: {
                        Text(RegionLockLinkGraphText.changeOptionLabel(option, t: { self.tr($0) }))
                    }
                    .disabled(!option.isSelectable)
                }
            }
            .disabled(model.isRemoteTarget)

            Button {
                self.isUnlockConfirmationVisible = true
            } label: {
                Label(self.tr("ui.regionlock.linkgraph.action.unlock"), systemImage: "lock.open")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
            .disabled(model.isRemoteTarget)

            Spacer(minLength: 0)

            if model.driftPendingConfirmation {
                Button {
                    Task { await self.appViewModel.confirmRegionLockDriftRecovery() }
                } label: {
                    Label(self.tr("ui.regionlock.linkgraph.action.confirm_recovery"), systemImage: "checkmark.shield")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(model.isRemoteTarget)
            }
        }
    }

    // MARK: - 能力边界与页脚

    private var boundaryNotes: some View {
        VStack(alignment: .leading, spacing: T.space2) {
            ForEach([
                "ui.regionlock.linkgraph.boundary.routing",
                "ui.regionlock.linkgraph.boundary.node_name",
                "ui.regionlock.linkgraph.boundary.machine",
                "ui.regionlock.linkgraph.boundary.dns",
            ], id: \.self) { key in
                self.hintRow(self.tr(key), symbol: "info.circle", color: nativeTertiaryLabel)
            }
        }
    }

    private func footer(_ model: RegionLockLinkGraphModel) -> some View {
        HStack(spacing: T.space4) {
            if !model.isEmpty {
                Button {
                    self.appViewModel.copyRegionLockLinkGraphReport()
                } label: {
                    Label(self.tr("ui.regionlock.linkgraph.action.copy_report"), systemImage: "doc.on.doc")
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
            }
            Spacer(minLength: 0)
            Button {
                self.appViewModel.dismissRegionLockLinkGraph()
            } label: {
                Text(self.tr("ui.regionlock.linkgraph.close"))
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
    }

    private func hintRow(_ text: String, symbol: String, color: Color) -> some View {
        HStack(spacing: T.space6) {
            Image(systemName: symbol)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(color)
            Text(text)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 语义色

    private func phaseColor(_ phase: RegionLockPhase) -> Color {
        switch phase {
        case .idle: nativeTertiaryLabel
        case .pendingVerification: nativeSecondaryLabel
        case .locked: nativePositive.opacity(T.Opacity.solid)
        case .blocked: nativeCritical.opacity(T.Opacity.solid)
        case .applyFailed: nativeCritical.opacity(T.Opacity.solid)
        case .protectionUnconfirmed: nativeWarning.opacity(T.Opacity.solid)
        }
    }

    private func rowStatusColor(_ row: RegionLockLinkGraphRow) -> Color {
        guard let status = row.status else { return nativeTertiaryLabel }
        guard row.isRecordUsable else { return nativeWarning.opacity(T.Opacity.solid) }
        return switch status {
        case .qualified: nativePositive.opacity(T.Opacity.solid)
        case .unqualified: nativeCritical.opacity(T.Opacity.solid)
        case .unknown: nativeTertiaryLabel
        case .notApplicable: nativeSecondaryLabel
        }
    }

    private func generalStateColor(_ state: RegionLockLinkGraphGeneralGroupRow.State) -> Color {
        switch state {
        case .narrowed: nativePositive.opacity(T.Opacity.solid)
        case .notSameCountry: nativeWarning.opacity(T.Opacity.solid)
        case .blocked: nativeCritical.opacity(T.Opacity.solid)
        case .excluded: nativeSecondaryLabel
        case .manualTargetUnavailable: nativeWarning.opacity(T.Opacity.solid)
        case .kept: nativeSecondaryLabel
        }
    }
}

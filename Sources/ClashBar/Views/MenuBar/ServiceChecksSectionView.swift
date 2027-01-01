import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// 网络页「服务连通性」区块：单行紧凑展示通/不通与延迟，条目增删改/启停，
/// 面板打开期间的探测调度由 ServiceCheckStore 负责，视图只读状态不建任务。
struct ServiceChecksSectionView: TranslatingView {
    /// 条目多时区块内滚动，上限约 8 行高度，防止无上限条目撑爆面板。
    private static let listMaxHeight = CGFloat(8) * (T.compactRowHeight + T.space4)

    @EnvironmentObject var appViewModel: AppViewModel
    @EnvironmentObject var store: ServiceCheckStore

    @State private var isFormVisible = false
    @State private var editingEntryID: ServiceCheckEntry.ID?
    @State private var draftName = ""
    @State private var draftURL = ""
    @State private var copiedEntryID: ServiceCheckEntry.ID?
    @State private var copyFeedbackToken: UUID?

    private var validatedDraft: ServiceCheckEntry? {
        ServiceCheckEntry.validated(name: self.draftName, urlString: self.draftURL)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space2) {
            self.header

            VStack(alignment: .leading, spacing: 0) {
                self.content
            }
            .groupedSection()
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.isFormVisible)
        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: self.store.entries.map(\.id))
    }

    private var header: some View {
        HStack(spacing: T.space4) {
            Text(self.tr("ui.section.service_checks"))
                .font(.app(size: T.FontSize.caption, weight: .semibold))
                .foregroundStyle(nativeSecondaryLabel)
                .padding(.leading, T.space8)
                .frame(minHeight: 22)
                .help(self.tr("ui.service_checks.section_tooltip"))

            Spacer(minLength: 0)

            Button {
                self.beginAdding()
            } label: {
                Label(self.tr("ui.action.service_check.add"), systemImage: "plus")
            }
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            if self.store.entries.isEmpty {
                Text(self.tr("ui.service_checks.empty"))
                    .font(.app(size: T.FontSize.body, weight: .regular))
                    .foregroundStyle(nativeSecondaryLabel)
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: T.space4) {
                        ForEach(self.store.entries) { entry in
                            self.entryRow(entry)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: Self.listMaxHeight)
            }

            if self.isFormVisible {
                self.form
            }
        }
        .menuRowPadding(vertical: T.space4)
    }

    private func entryRow(_ entry: ServiceCheckEntry) -> some View {
        let status = self.store.statusFor(entry.id)

        return HStack(spacing: T.space6) {
            Circle()
                .fill(self.statusDotColor(status))
                .frame(width: 6, height: 6)

            Text(entry.name)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(entry.isEnabled ? nativePrimaryLabel : nativeTertiaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)

            Button {
                self.copyTestURL(entry)
            } label: {
                Image(systemName: self.copiedEntryID == entry.id ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(IconButtonStyle(size: 22, showsRestingFill: false))
            .accessibilityLabel(
                self.copiedEntryID == entry.id
                    ? self.tr("ui.service_checks.copied")
                    : self.tr("ui.action.service_check.copy"))
            .help(
                self.copiedEntryID == entry.id
                    ? self.tr("ui.service_checks.copied")
                    : self.tr("ui.action.service_check.copy"))

            Spacer(minLength: 0)

            self.statusText(status)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(self.statusTextColor(status))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 110, alignment: .trailing)
                .fixedSize(horizontal: true, vertical: false)

            Button {
                self.store.removeEntry(id: entry.id)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(IconButtonStyle(size: 22, destructive: true, showsRestingFill: false))
            .accessibilityLabel(self.tr("ui.action.service_check.remove"))
        }
        .opacity(entry.isEnabled ? 1 : 0.55)
        .contextMenu {
            Button {
                self.beginEditing(entry)
            } label: {
                Label(self.tr("ui.action.service_check.edit"), systemImage: "pencil")
            }

            Button {
                self.store.toggleEnabled(id: entry.id)
            } label: {
                Label(
                    entry.isEnabled
                        ? self.tr("ui.action.service_check.disable")
                        : self.tr("ui.action.service_check.enable"),
                    systemImage: entry.isEnabled ? "pause.circle" : "play.circle")
            }

            Button(role: .destructive) {
                self.store.removeEntry(id: entry.id)
            } label: {
                Label(self.tr("ui.action.service_check.remove"), systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func statusText(_ status: ServiceCheckStatus) -> some View {
        switch status {
        case let .ok(latencyMs):
            Text(self.tr("ui.common.latency_ms", latencyMs))
                .monospacedDigit()
        case let .failed(message):
            Text(message)
                .help(self.tr("ui.service_checks.error_tooltip", message))
        case .pending:
            Text(self.tr("ui.service_checks.pending"))
        case .disabled:
            Text(self.tr("ui.service_checks.disabled"))
        }
    }

    private func statusDotColor(_ status: ServiceCheckStatus) -> Color {
        switch status {
        case .ok: nativePositive.opacity(T.Opacity.solid)
        case .failed: nativeCritical.opacity(T.Opacity.solid)
        case .pending, .disabled: nativeTertiaryLabel
        }
    }

    private func statusTextColor(_ status: ServiceCheckStatus) -> Color {
        switch status {
        case .ok: nativeSecondaryLabel
        case .failed: nativeCritical.opacity(T.Opacity.solid)
        case .pending, .disabled: nativeTertiaryLabel
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: T.space4) {
            TextField(
                self.tr("ui.service_checks.name_placeholder"),
                text: self.$draftName)
                .appTextField()

            TextField(
                self.tr("ui.service_checks.url_placeholder"),
                text: self.$draftURL)
                .appTextField()
                .onSubmit(self.confirmDraft)

            HStack(spacing: T.space4) {
                if self.editingEntryID != nil {
                    Button {
                        self.dismissForm()
                    } label: {
                        Label(self.tr("ui.action.service_check.cancel"), systemImage: "xmark")
                    }
                    .appBorderedButtonStyle()
                    .controlSize(.small)
                }

                Spacer(minLength: 0)

                Button {
                    self.confirmDraft()
                } label: {
                    Label(self.confirmTitle, systemImage: self.confirmSymbol)
                }
                .appBorderedButtonStyle()
                .controlSize(.small)
                .disabled(self.validatedDraft == nil)
            }
        }
        .padding(.top, T.space4)
    }

    private var confirmTitle: String {
        self.editingEntryID == nil
            ? self.tr("ui.action.service_check.confirm")
            : self.tr("ui.action.service_check.save")
    }

    private var confirmSymbol: String {
        self.editingEntryID == nil ? "plus" : "checkmark"
    }

    private func copyTestURL(_ entry: ServiceCheckEntry) {
        let token = UUID()
        self.copiedEntryID = entry.id
        self.copyFeedbackToken = token
        ServiceCheckCopyFeedback.copyURL(entry)
        Task {
            let nanoseconds = UInt64(ServiceCheckCopyFeedback.feedbackDuration * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard self.copyFeedbackToken == token else { return }
            self.copiedEntryID = nil
            self.copyFeedbackToken = nil
        }
    }

    private func beginAdding() {
        self.editingEntryID = nil
        self.draftName = ""
        self.draftURL = ""
        self.isFormVisible = true
    }

    private func beginEditing(_ entry: ServiceCheckEntry) {
        self.editingEntryID = entry.id
        self.draftName = entry.name
        self.draftURL = entry.url.absoluteString
        self.isFormVisible = true
    }

    private func dismissForm() {
        self.isFormVisible = false
        self.editingEntryID = nil
        self.draftName = ""
        self.draftURL = ""
    }

    private func confirmDraft() {
        guard let draft = self.validatedDraft else { return }
        if let editingEntryID,
           let original = self.store.entries.first(where: { $0.id == editingEntryID })
        {
            // 编辑只改名称与 URL，启用状态沿用原条目，避免编辑动作顺带改变探测行为。
            self.store.updateEntry(
                ServiceCheckEntry(
                    id: editingEntryID,
                    name: draft.name,
                    url: draft.url,
                    isEnabled: original.isEnabled))
        } else {
            self.store.addEntry(draft)
        }
        self.dismissForm()
    }
}

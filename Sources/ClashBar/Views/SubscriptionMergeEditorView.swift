import AppKit
import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

/// 订阅个性化覆写编辑窗（Issue #3）：字段量超出菜单栏面板，独立窗口承载。
/// 草稿编辑复用 PlainTextEditor（等宽 + 关智能替换，YAML 安全）；
/// 保存后组装链重新合并——内核在跑时立即热重载。
struct SubscriptionMergeEditorView: View {
    @ObservedObject var appViewModel: AppViewModel
    @ObservedObject private var store: SubscriptionMergeStore

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
        self.store = appViewModel.subscriptionMergeStore
    }

    var body: some View {
        VStack(alignment: .leading, spacing: T.space6) {
            self.headerRow
            self.editor
            self.statusRow
            self.actionButtons
        }
        .padding(T.space8)
        .frame(minWidth: 600, minHeight: 520)
    }

    private var headerRow: some View {
        HStack(spacing: T.space6) {
            Image(systemName: "arrow.triangle.branch")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(self.tr("ui.merge.editor.title"))
                    .font(.app(size: T.FontSize.body, weight: .semibold))
                if let name = self.store.editorConfigName {
                    Text(name)
                        .font(.app(size: T.FontSize.caption))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if self.store.isEditorDirty {
                Text(self.tr("ui.merge.editor.unsaved"))
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(.orange)
            }
        }
    }

    private var editor: some View {
        PlainTextEditor(text: Binding(
            get: { self.store.editorDraft },
            set: { self.store.editorDraft = $0 }), fontSize: 12)
            .frame(maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(.quaternary.opacity(0.4)))
    }

    @ViewBuilder
    private var statusRow: some View {
        if let status = self.store.status {
            HStack(spacing: T.space4) {
                Image(systemName: status.isFailed ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(status.isFailed ? .red : .green)
                Text(status.displayText(language: self.appViewModel.uiLanguage))
                    .font(.app(size: T.FontSize.caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Spacer()
            }
        }
    }

    private var actionButtons: some View {
        HStack(spacing: T.space6) {
            Button(self.tr("ui.merge.editor.revert")) {
                self.store.editorDraft = self.store.editorSavedText
            }
            .disabled(!self.store.isEditorDirty)

            Spacer()

            Button(self.tr("ui.merge.editor.close")) {
                self.appViewModel.closeSubscriptionMergeEditor()
                SubscriptionMergeEditorWindowController.shared.close()
            }

            Button(self.tr("ui.merge.editor.save")) {
                Task { await self.appViewModel.saveSubscriptionMergeEditorDraft() }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!self.store.isEditorDirty || self.appViewModel.isRemoteTarget)
        }
    }

    private func tr(_ key: String) -> String {
        L10n.t(key, language: self.appViewModel.uiLanguage)
    }
}

// MARK: - Window management

/// 编辑窗单例控制器：窗口复用（关窗不销毁），identifier 标记为受管窗口
/// （AppDelegate 的窗口抑制逻辑会放行）。用户关窗时同步清理编辑草稿。
@MainActor
final class SubscriptionMergeEditorWindowController: NSObject, NSWindowDelegate {
    static let shared = SubscriptionMergeEditorWindowController()

    private var window: NSWindow?
    private weak var appViewModel: AppViewModel?

    func show(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
        if let window {
            window.makeKeyAndOrderFront(nil)
        } else {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 640, height: 560),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false)
            window.identifier = ClashBarAppDelegate.managedEditorWindowIdentifier
            window.title = L10n.t("ui.merge.editor.window_title", language: appViewModel.uiLanguage)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = NSHostingView(
                rootView: SubscriptionMergeEditorView(appViewModel: appViewModel))
            window.center()
            window.makeKeyAndOrderFront(nil)
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        self.window?.orderOut(nil)
    }

    nonisolated func windowWillClose(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.appViewModel?.closeSubscriptionMergeEditor()
        }
    }
}

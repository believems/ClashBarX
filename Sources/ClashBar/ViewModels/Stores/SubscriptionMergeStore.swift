import Foundation

enum SubscriptionMergeStatus: Equatable {
    case applied(configName: String, at: Date)
    case failed(message: String, at: Date)

    var isFailed: Bool {
        if case .failed = self {
            return true
        }
        return false
    }

    func displayText(language: AppLanguage) -> String {
        switch self {
        case let .applied(configName, at):
            L10n.t("ui.merge.status.applied", language: language, configName, ValueFormatter.dateTime(at))
        case let .failed(message, _):
            L10n.t("ui.merge.status.failed", language: language, message)
        }
    }
}

/// 订阅合并管道（Issue #3）的 UI 状态：编辑窗草稿与最近一次合并结果。
@MainActor
final class SubscriptionMergeStore: ObservableObject {
    /// 编辑窗当前编辑的配置名（nil = 未打开）。
    @Published var editorConfigName: String?
    @Published var editorDraft: String = ""
    /// 最近一次从磁盘读到 / 写入磁盘的覆写文本，用来判断草稿是否有未保存修改。
    @Published var editorSavedText: String = ""

    @Published var status: SubscriptionMergeStatus?

    var isEditorDirty: Bool {
        self.editorDraft != self.editorSavedText
    }
}

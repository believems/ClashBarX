import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

// 设置行共享组件：从 SystemTabView 抽出，供设置页与独立 sheet（地区锁定启用／改锁确认
// 弹层）复用同一行形态；SystemTabView 的既有方法转调这里，行为与外观不变。

extension View {
    /// 悬停提示（nil 时不注册 tooltip）——SDK 的 help 无 Optional 重载，这里条件挂载。
    @ViewBuilder
    func settingsHelp(_ text: String?) -> some View {
        if let text {
            self.help(text)
        } else {
            self
        }
    }
}

enum SettingsRowMetrics {
    /// 设置页菜单控件默认宽度：面板宽扣除区块内边距后的 43%，夹在 118–152。
    static var menuControlWidth: CGFloat {
        let contentWidth = T.panelWidth - (T.space8 * 2)
        return min(152, max(118, contentWidth * 0.43))
    }
}

struct SettingsRowLabel: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: T.space6) {
            Image(systemName: self.symbol)
                .font(.system(size: T.FontSize.callout, weight: .regular))
                .foregroundStyle(self.nativeSecondaryLabel)
                .frame(width: 16, alignment: .center)
            Text(self.title)
                .font(.app(size: T.FontSize.body, weight: .medium))
                .foregroundStyle(self.nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

struct SettingsMenuRow<Options: View>: View {
    let title: String
    let symbol: String
    let valueText: String
    let controlWidth: CGFloat?
    let popoverWidth: CGFloat?
    let help: String?
    let options: (_ dismiss: @escaping () -> Void) -> Options

    init(
        title: String,
        symbol: String,
        valueText: String,
        controlWidth: CGFloat? = nil,
        popoverWidth: CGFloat? = nil,
        help: String? = nil,
        @ViewBuilder options: @escaping (_ dismiss: @escaping () -> Void) -> Options)
    {
        self.title = title
        self.symbol = symbol
        self.valueText = valueText
        self.controlWidth = controlWidth
        self.popoverWidth = popoverWidth
        self.help = help
        self.options = options
    }

    var body: some View {
        let resolvedControlWidth = self.controlWidth ?? SettingsRowMetrics.menuControlWidth

        return HStack(spacing: T.space8) {
            SettingsRowLabel(symbol: self.symbol, title: self.title)
                .layoutPriority(1)
            Spacer(minLength: 0)
            AttachedPopoverMenu(width: self.popoverWidth ?? resolvedControlWidth) { _ in
                HStack(spacing: T.space2) {
                    Text(self.valueText)
                        .foregroundStyle(self.nativeSecondaryLabel)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Image(systemName: "chevron.right")
                        .font(.app(size: T.FontSize.caption, weight: .semibold))
                        .foregroundStyle(self.nativeTertiaryLabel)
                }
                .font(.app(size: T.FontSize.caption, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .trailing)
            } content: { dismiss in
                self.options(dismiss)
            }
            .frame(width: resolvedControlWidth, alignment: .trailing)
            .appBorderedButtonStyle()
            .controlSize(.small)
        }
        .settingsHelp(self.help)
        .menuRowPadding(vertical: T.space4)
    }
}

/// 只读值行（件L 追加D：期望国家推导态）——图标标签左＋值文本右，值样式取
/// 设置页持续状态区 valueRow 先例（body regular 主色、单行截断）。
struct SettingsValueRow: View {
    let symbol: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: T.space8) {
            SettingsRowLabel(symbol: self.symbol, title: self.title)
                .layoutPriority(1)
            Spacer(minLength: 0)
            Text(self.value)
                .font(.app(size: T.FontSize.body, weight: .regular))
                .foregroundStyle(self.nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .menuRowPadding(vertical: T.space4)
    }
}

struct SettingsTextFieldRow: View {
    let symbol: String
    let title: String
    let placeholder: String
    @Binding var text: String
    let fieldWidth: CGFloat
    var help: String?
    var onSubmit: (() -> Void)?

    var body: some View {
        HStack(spacing: T.space8) {
            SettingsRowLabel(symbol: self.symbol, title: self.title)
                .layoutPriority(1)
            Spacer(minLength: 0)
            TextField(self.placeholder, text: self.$text)
                .appTextField()
                .frame(width: self.fieldWidth, alignment: .trailing)
                .onSubmit { self.onSubmit?() }
        }
        .settingsHelp(self.help)
        .menuRowPadding(vertical: T.space4)
    }
}

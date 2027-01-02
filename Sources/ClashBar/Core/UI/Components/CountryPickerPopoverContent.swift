import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

// 国家选择器（国家选择器设计稿 §1～§2）：锚点控件沿用 SettingsMenuRow 外观，弹层为
// 附着式弹出菜单（顶部搜索框＋完整国家列表＋当前选中标记），三处接入与账号所属地区行
// 复用同一组件。弹层是独立面板，不参与菜单栏面板高度上报；设置页行高与文本行一致。

// MARK: - 提示行纯判定

/// 选择器提示行判定（§2.2 状态表）：推导三态 × 已选／未选决定提示 key；用户改选后
/// 不再提示。候选列表文案逐个取展示文本、以「、」连接、最多列 3 个。
@MainActor
enum RegionLockCountryPickerState {
    static func hintKey(suggestion: RegionLockCountrySuggestion, selection: String?) -> String? {
        let selected = selection.trimmedNonEmpty
        switch suggestion {
        case let .derived(code):
            return selected == code ? "ui.settings.region_lock_country_pick_hint_derived" : nil
        case .ambiguous:
            return selected == nil ? "ui.settings.region_lock_country_pick_hint_ambiguous" : nil
        case .unresolved:
            return selected == nil ? "ui.settings.region_lock_country_pick_hint_unresolved" : nil
        }
    }

    static func ambiguousCandidateText(codes: [String], language: AppLanguage) -> String {
        codes.prefix(3)
            .map { AppViewModel.regionLockCountryDisplayText($0, language: language) }
            .joined(separator: "、")
    }
}

// MARK: - 弹层内容

/// 选择器弹层内容：标题＋计数徽标、搜索框、分隔线、国家列表（高度由内容上报，
/// 顶边锚定不变）。已选国家不在条目集内时作为「当前值」条目始终保留首位。
private struct CountryPickerPopoverContent: View {
    let title: String
    let language: AppLanguage
    let entries: [RegionCountrySearchEntry]
    let current: RegionCountrySearchEntry?
    let selection: String?
    let allowsNone: Bool
    let noneTitle: String
    let searchPlaceholder: String
    let clearSearchLabel: String
    let noMatchText: String
    let currentLabel: String
    let onSelect: (String?) -> Void
    let dismiss: () -> Void

    @State private var searchText = ""
    @State private var topChromeHeight: CGFloat = 0
    @State private var listContentHeight: CGFloat = 0
    @FocusState private var isSearchFocused: Bool

    private static let noneItemID = "region-country-picker-none"

    private var searchTokens: [String] {
        RegionCountrySearchFilter.tokenize(self.searchText)
    }

    private var filteredEntries: [RegionCountrySearchEntry] {
        RegionCountrySearchFilter.pickerFilter(
            entries: self.entries, current: self.current, tokens: self.searchTokens)
    }

    private var totalCount: Int {
        self.entries.count + (self.current == nil ? 0 : 1)
    }

    private var countBadgeText: String {
        if self.searchTokens.isEmpty { return "\(self.totalCount)" }
        return "\(self.filteredEntries.count)/\(self.totalCount)"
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

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    self.listContent
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .reportHeight { height in
                            self.listContentHeight = height
                            self.publishPreferredHeight()
                        }
                }
                .scrollIndicators(.never)
                .onAppear {
                    guard self.searchText.isEmpty, let selection = self.selection.trimmedNonEmpty else { return }
                    DispatchQueue.main.async {
                        proxy.scrollTo(selection, anchor: .center)
                    }
                }
            }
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
            Text(self.title)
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
    private var listContent: some View {
        let filtered = self.filteredEntries
        VStack(spacing: 0) {
            if self.allowsNone {
                AttachedPopoverMenuItem(
                    title: self.noneTitle,
                    selected: self.selection.trimmedNonEmpty == nil)
                {
                    self.onSelect(nil)
                    self.dismiss()
                }
                .id(Self.noneItemID)
            }

            if filtered.isEmpty {
                Text(self.noMatchText)
                    .font(.app(size: T.FontSize.caption, weight: .regular))
                    .foregroundStyle(self.nativeSecondaryLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, T.space6)
                    .padding(.vertical, T.space4)
            } else {
                ForEach(filtered, id: \.code) { entry in
                    AttachedPopoverMenuItem(
                        title: AppViewModel.regionLockCountryDisplayText(entry.code, language: self.language),
                        trailingStatusText: entry.code == self.current?.code ? self.currentLabel : nil,
                        selected: entry.code == self.selection.trimmedNonEmpty)
                    {
                        self.onSelect(entry.code)
                        self.dismiss()
                    }
                    .id(entry.code)
                }
            }
        }
    }
}

// MARK: - 选择器行（锚点＋弹层）

/// 期望国家／账号所属地区选择器行：锚点沿用 SettingsMenuRow 外观（图标＋标题左、
/// 值文本＋右箭头右），弹层接键盘焦点、自带搜索与滚动。usesTableList 为真时列表取
/// 随包对照表覆盖的国家码（D-d 精简列表），allowsNone 为真时首位提供「不设置」项。
struct RegionLockCountryPickerRow: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    let title: String
    let symbol: String
    let selection: String?
    let placeholder: String
    var help: String?
    var usesTableList = false
    var allowsNone = false
    let onSelect: (String?) -> Void

    var body: some View {
        let entries = self.usesTableList
            ? RegionCountryCatalog.tableEntries(language: self.language)
            : RegionCountryCatalog.entries(language: self.language)
        let current = RegionCountryCatalog.extraEntry(
            selected: self.selection, entries: entries, language: self.language)
        let valueText = self.selection.trimmedNonEmpty.map {
            AppViewModel.regionLockCountryDisplayText($0, language: self.language)
        } ?? self.placeholder

        SettingsMenuRow(
            title: self.title,
            symbol: self.symbol,
            valueText: valueText,
            popoverWidth: 260,
            allowsKeyFocus: true,
            scrollsContent: false,
            maxHeight: 248,
            help: self.help)
        { dismiss in
            CountryPickerPopoverContent(
                title: self.title,
                language: self.language,
                entries: entries,
                current: current,
                selection: self.selection,
                allowsNone: self.allowsNone,
                noneTitle: self.tr("ui.settings.region_lock_country_pick_none"),
                searchPlaceholder: self.tr("ui.settings.region_lock_country_pick_search_placeholder"),
                clearSearchLabel: self.tr("ui.settings.region_lock_country_pick_clear_search"),
                noMatchText: self.tr("ui.settings.region_lock_country_pick_no_match"),
                currentLabel: self.tr("ui.settings.region_lock_country_pick_current"),
                onSelect: self.onSelect,
                dismiss: dismiss)
        }
    }
}

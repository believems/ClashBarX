import Foundation

// 国家选择器数据源与推导（国家选择器设计稿 §3）：完整列表取系统国家码（随包对照表
// 只作别名补充），搜索分层精确命中复用 resolveCountryInput，排序显式按界面语言 locale；
// 期望国家推导组名优先、节点名兜底（按 identity 去重的候选集合，占比达门槛且唯一最高
// 才采纳）。纯函数条目由调用方注入，不写死系统名称与数量。

// MARK: - 搜索条目

/// 选择器列表条目（一个国家的界面语言名、另一支持语言名、两位码与随包别名）。
struct RegionCountrySearchEntry: Equatable, Sendable {
    let code: String
    /// 界面语言名称；取不到名称时为代码。
    let localizedName: String
    let otherLanguageName: String
    /// 随包对照表中指向该码的全部键（装载时已归一：小写、去空白）。
    let aliases: [String]
}

// MARK: - 搜索分层（纯函数）

/// 国家搜索匹配（分词方式与代理页节点搜索先例一致；归一化、命中层级与别名匹配为
/// 本稿新逻辑）。命中层级数值小者优先：1 精确归一、2 界面语言名前缀、3 另一语言名
/// 前缀、4 界面语言名包含、5 另一语言名或别名包含；每个词都要命中同一条目。
enum RegionCountrySearchFilter {
    /// 分词：去首尾空白后按空白切分，空串丢弃。
    static func tokenize(_ text: String) -> [String] {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
    }

    /// 归一：去首尾空白 → 全角转半角 → 去变音符号 → 小写 → 去空格与制表符。
    static func normalize(_ text: String) -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let halfwidth = value.applyingTransform(.fullwidthToHalfwidth, reverse: false) {
            value = halfwidth
        }
        if let stripped = value.applyingTransform(.stripDiacritics, reverse: false) {
            value = stripped
        }
        return value
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\t", with: "")
    }

    /// 条目层级：取各词命中的最小层级；任一词无层级则不命中（空词返回 nil）。
    static func rank(entry: RegionCountrySearchEntry, tokens: [String]) -> Int? {
        var best: Int?
        for token in tokens {
            let normalized = self.normalize(token)
            guard !normalized.isEmpty, let level = self.rankToken(entry: entry, token: normalized) else {
                return nil
            }
            best = min(best ?? level, level)
        }
        return best
    }

    /// 筛选：层级升序，同层保持注入顺序（稳定）；空输入返回全部条目且保持原序。
    static func filter(entries: [RegionCountrySearchEntry], tokens: [String]) -> [RegionCountrySearchEntry] {
        let active = tokens.map { self.normalize($0) }.filter { !$0.isEmpty }
        guard !active.isEmpty else { return entries }
        var ranked: [(entry: RegionCountrySearchEntry, rank: Int, index: Int)] = []
        for (index, entry) in entries.enumerated() {
            if let rank = self.rank(entry: entry, tokens: active) {
                ranked.append((entry, rank, index))
            }
        }
        ranked.sort { lhs, rhs in
            if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
            return lhs.index < rhs.index
        }
        return ranked.map(\.entry)
    }

    /// 选择器列表筛选：不在条目集内的已选码作为额外条目始终保留首位，其余按搜索分层。
    static func pickerFilter(
        entries: [RegionCountrySearchEntry],
        current: RegionCountrySearchEntry?,
        tokens: [String]) -> [RegionCountrySearchEntry]
    {
        let filtered = self.filter(entries: entries, tokens: tokens)
        if let current { return [current] + filtered }
        return filtered
    }

    private static func rankToken(entry: RegionCountrySearchEntry, token: String) -> Int? {
        if self.exactResolves(token: token, entry: entry) { return 1 }
        let localName = self.normalize(entry.localizedName)
        let otherName = self.normalize(entry.otherLanguageName)
        if localName.hasPrefix(token) { return 2 }
        if otherName.hasPrefix(token) { return 3 }
        if localName.contains(token) { return 4 }
        if otherName.contains(token) { return 5 }
        if entry.aliases.contains(where: { $0.contains(token) }) { return 5 }
        return nil
    }

    /// 精确命中层：词经 resolveCountryInput 归一到该码（代码、中英文名、别名，
    /// 「US, 美国」这类并列写法同样命中）。按条目自身数据构表，不依赖系统名称。
    private static func exactResolves(token: String, entry: RegionCountrySearchEntry) -> Bool {
        var regions: [String: String] = [:]
        regions[self.normalize(entry.code)] = entry.code
        regions[self.normalize(entry.localizedName)] = entry.code
        regions[self.normalize(entry.otherLanguageName)] = entry.code
        for alias in entry.aliases {
            regions[alias] = entry.code
        }
        let table = RegionCountryTable(regions: regions)
        if case let .resolved(country) = RegionCountryTable.resolveCountryInput(token, table: table) {
            return country == entry.code
        }
        return false
    }
}

// MARK: - 条目集构建与缓存

/// 选择器条目集（系统国家码为列表来源，随包对照表作别名补充；按界面语言缓存，
/// 语言切换时重建）。名称口径与 regionLockCountryDisplayText 一致（不用
/// AppLanguage.localeIdentifier——en_US_POSIX 无地区 display name）。
@MainActor
enum RegionCountryCatalog {
    private static var cachedEntries: [AppLanguage: [RegionCountrySearchEntry]] = [:]
    private static var cachedTableEntries: [AppLanguage: [RegionCountrySearchEntry]] = [:]

    /// 完整条目集（系统全部国家码，按界面语言名排序）。
    static func entries(language: AppLanguage) -> [RegionCountrySearchEntry] {
        if let cached = self.cachedEntries[language] { return cached }
        let entries = self.buildEntries(codes: RegionCountryTable.countryCodes, language: language)
        self.cachedEntries[language] = entries
        return entries
    }

    /// 精简条目集（随包对照表覆盖的国家码；D-d 账号所属地区行）。
    static func tableEntries(language: AppLanguage) -> [RegionCountrySearchEntry] {
        if let cached = self.cachedTableEntries[language] { return cached }
        let codes: Set<String> = if let table = RegionCountryTable.load() {
            Set(table.regions.values)
        } else {
            []
        }
        let entries = self.buildEntries(codes: codes, language: language)
        self.cachedTableEntries[language] = entries
        return entries
    }

    /// 已选码不在条目集内时构建首位额外条目（名称取系统名，取不到用代码；别名为空）。
    static func extraEntry(
        selected: String?,
        entries: [RegionCountrySearchEntry],
        language: AppLanguage) -> RegionCountrySearchEntry?
    {
        guard let selected, !selected.isEmpty,
              !entries.contains(where: { $0.code == selected })
        else { return nil }
        return self.entry(code: selected, language: language)
    }

    /// 单条目构建（名称按界面语言取系统名，取不到回退代码）。
    static func entry(code: String, language: AppLanguage, aliases: [String] = []) -> RegionCountrySearchEntry {
        RegionCountrySearchEntry(
            code: code,
            localizedName: self.localizedName(code: code, language: language),
            otherLanguageName: self.localizedName(code: code, language: language == .zhHans ? .en : .zhHans),
            aliases: aliases)
    }

    /// 排序：按界面语言名（显式 locale，中文名拼音序），同名以代码决胜。
    static func sorted(
        _ entries: [RegionCountrySearchEntry], language: AppLanguage) -> [RegionCountrySearchEntry]
    {
        let locale = Locale(identifier: language == .zhHans ? "zh-Hans" : "en")
        return entries.sorted { lhs, rhs in
            let result = lhs.localizedName.compare(
                rhs.localizedName,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: nil,
                locale: locale)
            if result != .orderedSame { return result == .orderedAscending }
            return lhs.code < rhs.code
        }
    }

    private static func buildEntries(codes: Set<String>, language: AppLanguage) -> [RegionCountrySearchEntry] {
        var aliasesByCode: [String: [String]] = [:]
        for (alias, code) in RegionCountryTable.load()?.regions ?? [:] {
            aliasesByCode[code, default: []].append(alias)
        }
        let entries = codes.map { code in
            self.entry(code: code, language: language, aliases: (aliasesByCode[code] ?? []).sorted())
        }
        return self.sorted(entries, language: language)
    }

    private static func localizedName(code: String, language: AppLanguage) -> String {
        let locale = Locale(identifier: language == .zhHans ? "zh-Hans" : "en")
        guard let name = locale.localizedString(forRegionCode: code), !name.isEmpty, name != code else {
            return code
        }
        return name
    }
}

// MARK: - 期望国家推导（组名优先、节点名兜底）

/// 期望国家三态推导（设计稿 §3.5）：组名推导成功即结束（不读目录）；组名有歧义或
/// 推导不出时按组内节点名推导——候选唯一才计入某国（多国候选与无候选不计入），计入
/// 候选中同一国家占比达门槛（随包数据，缺省 80%）且唯一最高才采纳。
enum RegionLockCountryDerivation {
    /// 推导入口（目录驱动）：目录为 nil 或选项不在目录内 → unresolved。
    static func suggest(
        option: String,
        catalog: RegionCandidateCatalog?,
        table: RegionCountryTable?) -> RegionLockCountrySuggestion
    {
        if let table {
            let group = table.countrySuggestion(forOption: option)
            if group.derivedCode != nil { return group }
        }
        guard let catalog else { return .unresolved }
        let names = RegionLockProbeTargetCollector.subtreeCandidates(option: option, catalog: catalog).nodeNames
        return self.nodeSuggestion(nodeNames: names, table: table)
    }

    /// 推导入口（注入去重候选名，与候选计数共用同一遍遍历的产出）。
    static func suggest(
        option: String,
        nodeNames: [String],
        table: RegionCountryTable?) -> RegionLockCountrySuggestion
    {
        if let table {
            let group = table.countrySuggestion(forOption: option)
            if group.derivedCode != nil { return group }
        }
        return self.nodeSuggestion(nodeNames: nodeNames, table: table)
    }

    private static func nodeSuggestion(
        nodeNames: [String], table: RegionCountryTable?) -> RegionLockCountrySuggestion
    {
        guard let table else { return .unresolved }
        var votes: [String: Int] = [:]
        var counted = 0
        for name in nodeNames {
            let candidates = table.candidateCountries(forName: name)
            guard candidates.count == 1 else { continue }
            votes[candidates[0], default: 0] += 1
            counted += 1
        }
        guard counted > 0 else { return .unresolved }
        let ordered = votes.sorted { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value > rhs.value }
            return lhs.key < rhs.key
        }
        if ordered.count == 1 { return .derived(code: ordered[0].key) }
        let top = ordered[0]
        let uniqueTop = ordered[1].value < top.value
        if uniqueTop, top.value * 100 >= counted * table.thresholdPercent {
            return .derived(code: top.key)
        }
        return .ambiguous(codes: ordered.map(\.key))
    }
}

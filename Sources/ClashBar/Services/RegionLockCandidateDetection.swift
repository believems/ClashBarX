import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L 配置项表「锁定分组」）：候选分组发现。
// 锁定分组默认＝名称匹配候选模式表（数据文件 Resources/ConfigTemplates/
// ai-exit-group-patterns.json）的第一个 select 组；锁定地区默认＝该组当前选中项；
// 期望国家取 region-country-codes.json 的建议（选项名→国家码，旗帜优先、词边界与
// 包含匹配合并判歧义），无匹配或有歧义必须手选。无匹配由用户手选（返回空建议）。
// 模式表可更新（改数据文件即可）。

// MARK: - 候选模式表

/// AI 分流组候选模式表（正则列表，大小写不敏感、整名匹配）。
struct AIExitGroupPatternTable: Equatable, Sendable {
    let patterns: [String]

    struct LoadedFile: Decodable {
        let schemaVersion: Int
        let patterns: [String]
    }

    /// 模式设计：前缀段允许装饰字符（emoji／括号等非字母数字）与「国外／海外／国际」；
    /// 主体覆盖 `AI`、`OpenAI`、`ChatGPT`、`Claude`、`Gemini`、`Copilot`、`Grok`、
    /// `Perplexity`、`DeepSeek`、`NewBing`；后缀段允许「服务／加速／流量／专用／节点／
    /// 代理／出口／分组」及后随说明文字。
    static func load() -> AIExitGroupPatternTable? {
        guard let data = RegionLockDataTables.loadData(name: "ai-exit-group-patterns"),
              let file = try? JSONDecoder().decode(LoadedFile.self, from: data),
              file.schemaVersion == 1, !file.patterns.isEmpty
        else { return nil }
        return AIExitGroupPatternTable(patterns: file.patterns)
    }

    func matches(name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        for pattern in self.patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                continue
            }
            let range = NSRange(trimmed.startIndex..., in: trimmed)
            if regex.firstMatch(in: trimmed, options: [], range: range) != nil {
                return true
            }
        }
        return false
    }
}

// MARK: - 地区名→国家码建议表

/// 期望国家推导三态（国家选择器设计稿 §2.1）：组名优先、节点名兜底的推导结果。
enum RegionLockCountrySuggestion: Equatable, Sendable {
    /// 推导成功：唯一国家。
    case derived(code: String)
    /// 有歧义：识别出多个国家且无一个达到采纳条件。
    case ambiguous(codes: [String])
    /// 推导不出。
    case unresolved

    /// derived 投影（有歧义／推导不出为 nil）。
    var derivedCode: String? {
        if case let .derived(code) = self { return code }
        return nil
    }
}

/// 地区名→国家码建议表（键为归一化形式：小写、去空白；值为两位国家码大写）。
/// 仅作建议：无匹配或有歧义必须手选，名称变化不改锁。
struct RegionCountryTable: Equatable, Sendable {
    let regions: [String: String]
    /// 节点名推导采纳门槛（计入候选中最高票占比）；随包数据文件可选字段，缺省 0.8。
    let nodeCountryAdoptionRatio: Double

    init(regions: [String: String], nodeCountryAdoptionRatio: Double = 0.8) {
        self.regions = regions
        self.nodeCountryAdoptionRatio = nodeCountryAdoptionRatio
    }

    /// 采纳门槛整数百分比（四舍五入避免浮点表示误差被截断）；判定全程用整数乘法。
    var thresholdPercent: Int {
        Int((self.nodeCountryAdoptionRatio * 100).rounded())
    }

    struct LoadedFile: Decodable {
        let schemaVersion: Int
        let regions: [String: String]
        let nodeCountryAdoptionRatio: Double?
    }

    /// 评审 I3：建议表静态缓存（数据文件随包不变，首次装载后复用，避免视图热路径
    /// 每次读 JSON）。全部调用方均在 MainActor，缓存按 MainActor 隔离。
    @MainActor private static var cachedTable: RegionCountryTable?

    @MainActor
    static func load() -> RegionCountryTable? {
        if let cached = cachedTable { return cached }
        guard let data = RegionLockDataTables.loadData(name: "region-country-codes"),
              let table = Self.loaded(from: data)
        else { return nil }
        Self.cachedTable = table
        return table
    }

    /// 数据解码（纯函数，供装载与测试共用）：schemaVersion 须为 1 且 regions 非空；
    /// nodeCountryAdoptionRatio 为增量可选字段，缺省或不在 (0, 1] 区间按缺省 0.8 处理。
    static func loaded(from data: Data) -> RegionCountryTable? {
        guard let file = try? JSONDecoder().decode(LoadedFile.self, from: data),
              file.schemaVersion == 1, !file.regions.isEmpty
        else { return nil }
        var normalized: [String: String] = [:]
        for (name, code) in file.regions {
            normalized[Self.normalize(name)] = code.uppercased()
        }
        var ratio = 0.8
        if let raw = file.nodeCountryAdoptionRatio, raw > 0, raw <= 1 {
            ratio = raw
        }
        return RegionCountryTable(regions: normalized, nodeCountryAdoptionRatio: ratio)
    }

    /// 建议国家码（无匹配返回 nil，须手选）。
    func countryCode(for option: String) -> String? {
        self.regions[Self.normalize(option)]
    }

    /// 选项名推导国家码建议（三态）：旗帜表情 → 精确匹配（命中即短路）→ 英文与代码类
    /// 键词边界 ＋ 中文类键包含两层合并去重；唯一国家 derived、多国 ambiguous、皆无
    /// unresolved。组名常带后缀或装饰（「美国AI」「🇺🇸 美国 01」「US-ChatGPT」），不做
    /// 完全相等比对。
    func countrySuggestion(forOption option: String) -> RegionLockCountrySuggestion {
        let unique = Array(Set(self.candidateCountries(forName: option)))
        if unique.count == 1 { return .derived(code: unique[0]) }
        if unique.count > 1 { return .ambiguous(codes: unique.sorted()) }
        return .unresolved
    }

    /// 建议国家码（无匹配或有歧义返回 nil，须手选）——三态推导的 derived 投影。
    func suggestedCountryCode(forOption option: String) -> String? {
        self.countrySuggestion(forOption: option).derivedCode
    }

    /// 保留候选的变体（供节点名推导，internal）：旗帜层非空返回旗帜候选（去重）；
    /// 整名精确命中返回单元素；否则返回词边界层与包含层合并去重后的候选（两层合并后
    /// 再判，不被词边界层短路而丢失跨层候选——「US 日本」合并为 [US, JP]）；四层皆空
    /// 返回空数组。分层匹配规则与 suggestedCountryCode(forOption:) 完全一致。
    func candidateCountries(forName name: String) -> [String] {
        let flagCountries = Self.flagEmojiCountryCodes(in: name)
        if !flagCountries.isEmpty { return Array(Set(flagCountries)) }
        if let exact = self.regions[Self.normalize(name)] { return [exact] }
        var candidates = Self.wordBoundaryCountryCodes(in: name, regions: self.regions)
        candidates += Self.containedCJKCountryCodes(in: name, regions: self.regions)
        return Array(Set(candidates))
    }

    /// 旗帜表情推导：区域指示符（U+1F1E6～U+1F1FF）连续游程两两成对映射 ISO 两位
    /// 码（仅采信登记码，孤立不成对指示符忽略）；返回全部旗帜国家（可能多个，
    /// 由调用方判歧义）。
    static func flagEmojiCountryCodes(in option: String) -> [String] {
        var countries: [String] = []
        var run: [Unicode.Scalar] = []
        func flushRun() {
            var index = 0
            while index + 1 < run.count {
                let first = run[index].value - 0x1F1E6 + 0x41
                let second = run[index + 1].value - 0x1F1E6 + 0x41
                if let firstScalar = Unicode.Scalar(first), let secondScalar = Unicode.Scalar(second) {
                    let code = "\(Character(firstScalar))\(Character(secondScalar))"
                    if Self.registeredTwoLetterCodes.contains(code.lowercased()) {
                        countries.append(code)
                    }
                }
                index += 2
            }
            run.removeAll()
        }
        for scalar in option.unicodeScalars {
            if (0x1F1E6...0x1F1FF).contains(scalar.value) {
                run.append(scalar)
            } else {
                flushRun()
            }
        }
        flushRun()
        return countries
    }

    /// 词边界推导（英文与代码类键）：组名按「非字母非数字」切原始词（连字符、下
    /// 划线、竖线、斜杠、括号、emoji、空格一律为边界），词内再按字母段与数字段切
    /// token（保留原文大小写），对 token 连续窗口的拼接串查表（兼容「united
    /// states」拼为「unitedstates」的键形态；「U.S. 01」经单字符 token「U」「S」
    /// 拼接命中「us」是期望特性；「RUS」「Plus」整体不等于两位码键，不误命中）。
    /// 两位码键与普通英文单词同形（In／It／My／in），命中需满足形态约束之一：窗口
    /// 原文全大写（US、IN、U.S. 的 US），或窗口 token 所在原始词为字母数字混写
    /// （us01、US01 切出的段与数字连写）；其余形态一律拒绝——宁漏勿错，推导不出
    /// 的退回用户手选，不可认错国家。返回全部命中国家（由调用方判歧义）。
    static func wordBoundaryCountryCodes(in option: String, regions: [String: String]) -> [String] {
        struct Token {
            let text: String
            let gluedToNumber: Bool
        }
        var tokens: [Token] = []
        var current = ""
        var currentIsLetter = false
        var wordMixed = false
        func flushToken() {
            if !current.isEmpty {
                tokens.append(Token(text: current, gluedToNumber: wordMixed))
                current = ""
            }
        }
        for character in option {
            guard character.isLetter || character.isNumber else {
                flushToken()
                wordMixed = false
                continue
            }
            if !current.isEmpty, character.isLetter != currentIsLetter {
                wordMixed = true
                flushToken()
            }
            currentIsLetter = character.isLetter
            current.append(character)
        }
        flushToken()
        guard !tokens.isEmpty else { return [] }
        var countries: [String] = []
        for start in tokens.indices {
            var combinedLower = ""
            var combinedOriginal = ""
            var glued = false
            for end in start..<tokens.count {
                combinedLower += tokens[end].text.lowercased()
                combinedOriginal += tokens[end].text
                if tokens[end].gluedToNumber { glued = true }
                guard let code = regions[combinedLower] else { continue }
                let isTwoLetterCode = combinedLower.count == 2
                    && combinedLower.allSatisfy { $0.isASCII && $0.isLetter }
                let looksLikeCode = combinedOriginal == combinedOriginal.uppercased() || glued
                if !isTwoLetterCode || looksLikeCode {
                    countries.append(code)
                }
            }
        }
        return countries
    }

    /// 包含推导（中文类键，无词边界）：表中含非 ASCII 字符的键作为归一化组名的
    /// 子串出现即候选；短命中区间被更长命中区间完全覆盖时按最长匹配吸收（「印度」
    /// 在「印度尼西亚」中不误报歧义）。返回吸收后的命中国家，与词边界层命中合并
    /// 去重后统一判歧义（分层短路会掩盖「美国AI 日本」这类跨层歧义）。
    static func containedCJKCountryCodes(in option: String, regions: [String: String]) -> [String] {
        struct Hit {
            let range: Range<String.Index>
            let length: Int
            let country: String
        }
        let normalized = Self.normalize(option)
        guard !normalized.isEmpty else { return [] }
        var hits: [Hit] = []
        for (key, code) in regions where key.contains(where: { !$0.isASCII }) {
            if let range = normalized.range(of: key) {
                hits.append(Hit(
                    range: range,
                    length: normalized.distance(from: range.lowerBound, to: range.upperBound),
                    country: code))
            }
        }
        let longestFirst = hits.sorted(by: { $0.length > $1.length })
        var kept: [Hit] = []
        for hit in longestFirst {
            let covered = kept.contains { covering in
                covering.range.lowerBound <= hit.range.lowerBound
                    && hit.range.upperBound <= covering.range.upperBound
            }
            if !covered { kept.append(hit) }
        }
        return kept.map(\.country)
    }

    static func normalize(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\t", with: "")
    }
}

// MARK: - 期望国家输入归一（一个国家的多种写法）

/// 期望国家用户输入的归一结果（v1.5 件L 易用性改进）。
enum RegionLockCountryInputResolution: Equatable, Sendable {
    /// 全部写法归一为唯一国家（两位大写码）。
    case resolved(country: String)
    /// 无有效输入（空、纯空白或纯分隔符）。
    case empty
    /// 含无法识别的写法（携带原始段，供提示）。
    case unrecognized(segments: [String])
    /// 归一出多个不同国家（携带去重后的国家码，供提示）。
    case multipleCountries(countries: [String])
}

extension RegionCountryTable {
    /// 期望国家输入分隔符：英文／中文逗号、顿号、分号、斜杠、竖线与换行；
    /// 不按空格切分（英文名如 United States 含空格）。
    private static let inputSeparators: Set<Character> = [
        ",", "，", "、", ";", "；", "/", "／", "|", "｜", "\n", "\r",
    ]

    /// 期望国家多写法归一（纯函数）：按分隔符切段，每段先查建议表（normalize 口径：
    /// 小写、去空白），表内无匹配再按两位字母码大小写不敏感回退——仅 ISO 3166-1
    /// alpha-2 登记码放行（表外国家的合法登记码如 NZ 仍可用；未登记两位串属手误，
    /// 按无法识别报告、不静默入策略）；全部段归一后去重唯一才通过。含无法识别段或
    /// 归一出多个国家即失败（无法识别优先报告，修正后若仍多国再报多国）。table 缺失
    /// 时退化为仅两位码归一。
    static func resolveCountryInput(
        _ text: String, table: RegionCountryTable?) -> RegionLockCountryInputResolution
    {
        let segments = text
            .split(omittingEmptySubsequences: false, whereSeparator: { Self.inputSeparators.contains($0) })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !segments.isEmpty else { return .empty }
        var countries: [String] = []
        var unrecognized: [String] = []
        for segment in segments {
            if let country = table?.countryCode(for: segment) ?? Self.fallbackTwoLetterCode(segment) {
                if !countries.contains(country) { countries.append(country) }
            } else {
                unrecognized.append(segment)
            }
        }
        if !unrecognized.isEmpty { return .unrecognized(segments: unrecognized) }
        if countries.count > 1 { return .multipleCountries(countries: countries) }
        return .resolved(country: countries[0])
    }

    /// 两位码回退白名单：ISO 3166-1 alpha-2 登记码（Locale.Region.isoRegions，集合随
    /// 系统 CLDR 数据而定，本机实测 292 项；含用户自分配码 XK，TW/HK 为正式登记码，
    /// 无需另行显式补码）。异常保留码 UN／EU／EZ／QO／AC／CP／DG／EA／IC／TA 不是
    /// 国家、排除在外（避免手填或旗帜推导把它们当合法国家码写入策略）；集合中的
    /// 三位数字区域码（001／419 等）长度不同天然进不了两位码检查。统一小写存放——
    /// 回退检查用的是 normalize（小写）后的段；旗帜表情推导
    /// （suggestedCountryCode(forOption:)）同样采信此白名单，非国家的旗帜组合不作数。
    private static let exceptionallyReservedCodes: Set<String> = [
        "un", "eu", "ez", "qo", "ac", "cp", "dg", "ea", "ic", "ta",
    ]

    private static let registeredTwoLetterCodes: Set<String> =
        Set(Locale.Region.isoRegions.map { $0.identifier.lowercased() })
        .subtracting(exceptionallyReservedCodes)

    /// 登记国家码白名单（两位 ASCII 字母码转大写；三位数字区域串在定义处过滤）——
    /// 选择器列表过滤与确认／请求入口防御校验共用的单一定义（本机 251 项，数量随系统
    /// CLDR 数据而定，不写死）。
    static let countryCodes: Set<String> = Set(
        Self.registeredTwoLetterCodes
            .filter { $0.count == 2 && $0.allSatisfy { $0.isASCII && $0.isLetter } }
            .map { $0.uppercased() })

    /// 两位字母码回退（大小写不敏感，沿用 normalize 口径）：仅登记码按大写放行。
    private static func fallbackTwoLetterCode(_ segment: String) -> String? {
        let normalized = Self.normalize(segment)
        guard normalized.count == 2,
              normalized.allSatisfy({ $0.isASCII && $0.isLetter }),
              Self.registeredTwoLetterCodes.contains(normalized)
        else { return nil }
        return normalized.uppercased()
    }
}

// MARK: - 数据文件装载

/// ConfigTemplates 数据文件装载（资源根候选：模块 bundle 与主 bundle；兼容
/// SwiftPM .process 的目录形态差异——ConfigTemplates／扁平两级都试）。另含
/// swift-test 宿主探测：xctest 运行器的 Bundle.main 不是测试 bundle，模块资源
/// bundle 装在测试 bundle 的 Resources 内——按本镜像所属 bundle 兜底定位
/// （只作用于本数据装载，不改共享的文案定位行为）。
enum RegionLockDataTables {
    private static let moduleBundleName = "ClashBar_ClashBar.bundle"

    /// 宿主 bundle 探针（本镜像所属 bundle；应用进程内与应用主 bundle 一致）。
    private final class HostBundleToken: NSObject {}

    static func loadData(name: String) -> Data? {
        let relativeCandidates = [
            "ConfigTemplates/\(name).json",
            "\(name).json",
            "Resources/ConfigTemplates/\(name).json",
        ]
        var roots = AppResourceBundleLocator.candidateResourceRoots()
        if let hostRoot = Bundle(for: HostBundleToken.self).resourceURL {
            roots.append(hostRoot)
            if let moduleRoot = Bundle(
                url: hostRoot.appendingPathComponent(self.moduleBundleName, isDirectory: true))?.resourceURL
            {
                roots.append(moduleRoot)
            }
        }
        for root in roots {
            for relative in relativeCandidates {
                let url = root.appendingPathComponent(relative, isDirectory: false)
                if let data = try? Data(contentsOf: url) {
                    return data
                }
            }
        }
        return nil
    }
}

// MARK: - 候选建议

/// 候选发现结果（供 L2.3c 一键开启提示；空＝无匹配，由用户手选）。
struct RegionLockCandidateSuggestion: Equatable, Sendable {
    /// 名称匹配候选模式表的第一个 select 组。
    let group: String?
    /// 该组当前选中项（无快照时取首个非内置成员）。
    let option: String?
    /// 地区名→国家码建议（无匹配或有歧义为 nil，必须手选）。
    let suggestedCountry: String?

    static let empty = RegionLockCandidateSuggestion(group: nil, option: nil, suggestedCountry: nil)
}

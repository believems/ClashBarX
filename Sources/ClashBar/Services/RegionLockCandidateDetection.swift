import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L 配置项表「锁定分组」）：候选分组发现。
// 锁定分组默认＝名称匹配候选模式表（数据文件 Resources/ConfigTemplates/
// ai-exit-group-patterns.json）的第一个 select 组；锁定地区默认＝该组当前选中项；
// 期望国家仅取 region-country-codes.json 的建议（地区名→国家码建议表），无匹配或
// 有歧义必须手选。无匹配由用户手选（返回空建议）。模式表可更新（改数据文件即可）。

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

/// 地区名→国家码建议表（键为归一化形式：小写、去空白；值为两位国家码大写）。
/// 仅作建议：无匹配或有歧义必须手选，名称变化不改锁。
struct RegionCountryTable: Equatable, Sendable {
    let regions: [String: String]

    struct LoadedFile: Decodable {
        let schemaVersion: Int
        let regions: [String: String]
    }

    /// 评审 I3：建议表静态缓存（数据文件随包不变，首次装载后复用，避免视图热路径
    /// 每次读 JSON）。全部调用方均在 MainActor，缓存按 MainActor 隔离。
    @MainActor private static var cachedTable: RegionCountryTable?

    @MainActor
    static func load() -> RegionCountryTable? {
        if let cached = cachedTable { return cached }
        guard let data = RegionLockDataTables.loadData(name: "region-country-codes"),
              let file = try? JSONDecoder().decode(LoadedFile.self, from: data),
              file.schemaVersion == 1, !file.regions.isEmpty
        else { return nil }
        var normalized: [String: String] = [:]
        for (name, code) in file.regions {
            normalized[Self.normalize(name)] = code.uppercased()
        }
        let table = RegionCountryTable(regions: normalized)
        Self.cachedTable = table
        return table
    }

    /// 建议国家码（无匹配返回 nil，须手选）。
    func countryCode(for option: String) -> String? {
        self.regions[Self.normalize(option)]
    }

    static func normalize(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\t", with: "")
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

import Foundation
import Yams

/// 订阅合并管道（Issue #3）：远程模板订阅作 base，本地覆写层（merge-overrides/<配置名>.yaml）
/// 与之合并生成运行时配置。组装链每次生效前重跑——订阅更新 / 切换 / 启动共用一条管道，
/// 个性化永不丢失，模板更新中未被覆写的部分自动吸收。
///
/// 覆写文件与模板同为顶层 YAML 结构，总原则「覆写优先，未覆写跟随模板」：
/// 覆写文件里的任意顶层 key 替换 / 新增模板同名节——providers 重定向即整节接管
/// `proxy-providers`，锚点重写即覆写 `area` / `use` / `download` 等顶层锚点定义，
/// 分组 / DNS 等结构性个性化直接整节替换。`enabled: false` 关闭管道；
/// `inject-rulesets` 是追加段（不做替换），每个规则集在六处联动注入：
/// rule-providers / rules / sub-rules / dns.fake-ip-filter / dns.nameserver-policy /
/// sniffer.skip-domain。
///
/// 合并走文本拼接：先删模板中被覆写的同名顶层块，再把覆写块追加到模板尾部，
/// 然后对全文做一次 compose——锚点与 merge key（`<<: *providers`）在拼接后的
/// 全文范围内解析，覆写块引用模板锚天然可行；覆写删除了仍被引用的锚时
/// compose 报 undefined alias，按合并失败处理。
struct SubscriptionMergeService {
    let workingDirectoryManager: WorkingDirectoryManager

    // MARK: - Paths

    var overridesDirectoryURL: URL {
        self.workingDirectoryManager.rootDirectoryURL.appendingPathComponent("merge-overrides", isDirectory: true)
    }

    var runtimeDirectoryURL: URL {
        self.workingDirectoryManager.stateDirectoryURL.appendingPathComponent("merged", isDirectory: true)
    }

    /// 覆写文件沿用原配置文件名，配置与个性化一一对应。
    func overrideURL(forOriginal configPath: String) -> URL {
        let name = URL(fileURLWithPath: configPath).lastPathComponent
        return self.overridesDirectoryURL.appendingPathComponent(name, isDirectory: false)
    }

    /// 运行时产物加 `runtime-` 前缀，与 rule override / corp 的派生文件命名一致。
    func runtimeConfigURL(forOriginal configPath: String) -> URL {
        let name = URL(fileURLWithPath: configPath).lastPathComponent
        return self.runtimeDirectoryURL.appendingPathComponent("runtime-\(name)", isDirectory: false)
    }

    // MARK: - Override file access

    /// 覆写文件是否存在（存在即视为该配置有个性化，UI 据此显示状态徽标）。
    func hasOverride(forOriginal configPath: String, fileManager: FileManager = .default) -> Bool {
        fileManager.fileExists(atPath: self.overrideURL(forOriginal: configPath).path)
    }

    /// 覆写文件文本；不存在时返回 nil（该配置未启用管道）。
    func loadOverrideYAML(forOriginal configPath: String, fileManager: FileManager = .default) throws -> String? {
        let url = self.overrideURL(forOriginal: configPath)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            throw MergeError.overrideUnreadable(configName: url.lastPathComponent)
        }
        return text
    }

    func writeOverrideYAML(_ text: String, forOriginal configPath: String, fileManager: FileManager = .default) throws {
        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(self.overridesDirectoryURL)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            self.overrideURL(forOriginal: configPath))
        try Data(text.utf8).write(to: target, options: .atomic)
    }

    func deleteOverride(forOriginal configPath: String, fileManager: FileManager = .default) throws {
        let url = self.overrideURL(forOriginal: configPath)
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }

    // MARK: - Runtime generation

    /// 合并并写盘运行时配置，返回产物路径；覆写不存在或管道关闭时返回 nil（调用方沿用原配置）。
    func writeRuntimeConfig(originalConfigPath: String, fileManager: FileManager = .default) throws -> URL? {
        guard let overrideYAML = try self.loadOverrideYAML(forOriginal: originalConfigPath),
              Self.isEnabled(overrideYAML: overrideYAML) else { return nil }
        guard let templateYAML = try? String(contentsOfFile: originalConfigPath, encoding: .utf8) else {
            throw MergeError.templateUnreadable(configName: URL(fileURLWithPath: originalConfigPath).lastPathComponent)
        }

        let merged = try Self.apply(overrideYAML: overrideYAML, to: templateYAML)

        let directory = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(self.runtimeDirectoryURL)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = try self.workingDirectoryManager.normalizeAndValidateWithinRoot(
            self.runtimeConfigURL(forOriginal: originalConfigPath))
        try Data(merged.utf8).write(to: target, options: .atomic)
        return target
    }
}

// MARK: - Errors

enum SubscriptionMergeError: LocalizedError, Equatable {
    case overrideUnreadable(configName: String)
    case templateUnreadable(configName: String)
    case invalidOverrideDocument(reason: String)
    case invalidRuleset(reason: String)
    case unresolvedAlias(reason: String)

    var errorDescription: String? {
        switch self {
        case let .overrideUnreadable(configName):
            "Merge override: cannot read \(configName) as UTF-8 text"
        case let .templateUnreadable(configName):
            "Merge pipeline: cannot read template \(configName) as UTF-8 text"
        case let .invalidOverrideDocument(reason):
            "Merge override: invalid YAML document — \(reason)"
        case let .invalidRuleset(reason):
            "Merge override: invalid inject-rulesets entry — \(reason)"
        case let .unresolvedAlias(reason):
            "Merge override: dangling alias after merge — \(reason)"
        }
    }
}

typealias MergeError = SubscriptionMergeError

// MARK: - Merging

extension SubscriptionMergeService {
    /// 覆写文件的 `enabled` 键；缺省视为启用（文件存在即意图，显式 false 才关闭）。
    static func isEnabled(overrideYAML: String) -> Bool {
        for line in lines(of: overrideYAML) {
            guard let key = topLevelKey(of: line), key == "enabled" else { continue }
            let value = Self.inlineValue(of: line, key: key).lowercased()
            return value != "false"
        }
        return true
    }

    /// 管道核心：覆写文本 + 模板文本 → 合并后的运行时配置文本。
    static func apply(overrideYAML: String, to templateYAML: String) throws -> String {
        let parsed = try Self.splitOverride(overrideYAML)
        var lines = Self.lines(of: templateYAML)
        Self.trimTrailingBlanks(&lines)

        if !parsed.replacementBlocks.isEmpty {
            var replacements: [(index: Int, block: [String])] = []
            var additions: [[String]] = []
            for block in parsed.replacementBlocks {
                guard let key = block.first.flatMap({ Self.topLevelKey(of: $0) }) else { continue }
                if let index = Self.topLevelBlockIndex(of: key, in: lines) {
                    replacements.append((index, block))
                } else {
                    additions.append(block)
                }
            }

            // 原位替换：锚点与其引用保持模板的相对顺序（覆写 `direct-dns` 等锚时，
            // 模板前部对它的引用仍然可用）；从后往前处理，避免前面的替换让后续索引失效。
            for replacement in replacements.sorted(by: { $0.index > $1.index }) {
                let range = Self.blockRange(startingAt: replacement.index, in: lines)
                lines.replaceSubrange(range, with: replacement.block)
            }

            if !additions.isEmpty {
                lines.append("")
                lines.append(contentsOf: additions.flatMap(\.self))
            }
        }

        // 拼接产物始终过一次 compose 校验（悬空 alias 在这里拦截，错误信息比 mihomo -t 可读）；
        // 无规则集注入时输出保留原文形态的拼接文本，有注入时输出 Yams 序列化文本。
        let joined = lines.joined(separator: "\n")
        var document = try Self.composeJoined(joined)
        guard !parsed.rulesets.isEmpty else {
            return joined + "\n"
        }
        try Self.injectRulesets(&document, rulesets: parsed.rulesets)
        return try Yams.serialize(node: document)
    }
}

// MARK: - Override parsing

extension SubscriptionMergeService {
    /// 覆写文件拆三层：enabled 开关、替换段（顶层块数组，块内原样保留）、规则集注入段（结构化提取）。
    /// 顶层独立注释行与空行不进产物。
    static func splitOverride(_ yaml: String) throws -> (
        enabled: Bool, replacementBlocks: [[String]], rulesets: [MergeRulesetInjection])
    {
        let lines = Self.lines(of: yaml)
        var enabled = true
        var rulesetLines: [String] = []
        var replacementBlocks: [[String]] = []

        var index = 0
        while index < lines.count {
            let line = lines[index]
            guard !Self.isBlankOrComment(line) else {
                index += 1
                continue
            }
            guard let key = Self.topLevelKey(of: line) else {
                // 顶层块内的续行不会走到这里（块由 blockRange 整体跳过）；出现孤行说明覆写文件结构异常。
                throw MergeError.invalidOverrideDocument(reason: "unexpected top-level line: \(line)")
            }

            if key == "enabled" {
                enabled = Self.inlineValue(of: line, key: key).lowercased() != "false"
                index += 1
                continue
            }

            let range = Self.blockRange(startingAt: index, in: lines)
            let block = Array(lines[range])
            if key == "inject-rulesets" {
                rulesetLines.append(contentsOf: block)
            } else {
                replacementBlocks.append(block)
            }
            index = range.upperBound
        }

        let rulesets = try Self.parseRulesets(rulesetLines: rulesetLines)
        return (enabled, replacementBlocks, rulesets)
    }

    /// inject-rulesets 段独立 compose：段内只允许结构化字段，不允许引用模板锚。
    /// 块内容自带 `inject-rulesets:` 头行，compose 后取该键的列表（裸列表也兼容）。
    static func parseRulesets(rulesetLines lines: [String]) throws -> [MergeRulesetInjection] {
        guard !lines.isEmpty else { return [] }
        let text = lines.joined(separator: "\n")
        let document: Node
        do {
            guard let parsed = try Yams.compose(yaml: text) else {
                throw MergeError.invalidOverrideDocument(reason: "document is empty")
            }
            document = parsed
        } catch let error as MergeError {
            throw error
        } catch {
            throw MergeError.invalidOverrideDocument(reason: "\(error)")
        }
        let sequence = document["inject-rulesets"]?.sequence ?? document.sequence
        guard let sequence else {
            throw MergeError.invalidOverrideDocument(reason: "inject-rulesets must be a list")
        }

        var rulesets: [MergeRulesetInjection] = []
        for (offset, item) in sequence.enumerated() {
            guard item.mapping != nil else {
                throw MergeError.invalidRuleset(reason: "entry #\(offset + 1) is not a mapping")
            }
            guard let name = item["name"]?.scalar?.string, !name.isEmpty else {
                throw MergeError.invalidRuleset(reason: "entry #\(offset + 1) is missing `name`")
            }
            guard let url = item["url"]?.scalar?.string, !url.isEmpty else {
                throw MergeError.invalidRuleset(reason: "`\(name)` is missing `url`")
            }
            let behavior = item["behavior"]?.scalar?.string ?? "domain"
            guard behavior == "domain" || behavior == "ipcidr" else {
                throw MergeError.invalidRuleset(reason: "`\(name)` behavior must be domain or ipcidr")
            }

            var injection = MergeRulesetInjection(name: name, behavior: behavior, url: url)
            injection.rules = item["rules"]?.sequence?.compactMap { $0.scalar?.string } ?? []
            injection.subRules = Self.stringListMapping(item["sub-rules"])
            if let mode = item["fake-ip"]?.scalar?.string {
                guard mode == "fake-ip" || mode == "real-ip" else {
                    throw MergeError.invalidRuleset(reason: "`\(name)` fake-ip must be fake-ip or real-ip")
                }
                injection.fakeIPMode = mode
            }
            injection.nameserverPolicy = item["nameserver-policy"]?.sequence?.compactMap { $0.scalar?.string }
            injection.skipDomain = item["skip-domain"]?.scalar?.string == "true"
            rulesets.append(injection)
        }
        return rulesets
    }

    private static func stringListMapping(_ node: Node?) -> [String: [String]] {
        guard let pairs = node?.mapping else { return [:] }
        var result: [String: [String]] = [:]
        for (key, value) in pairs {
            guard let name = key.scalar?.string else { continue }
            result[name] = value.sequence?.compactMap { $0.scalar?.string } ?? []
        }
        return result
    }
}

// MARK: - Ruleset injection (six touchpoints)

extension SubscriptionMergeService {
    /// 六处联动注入，全部在 compose 后的文档树上做：
    /// ① rule-providers 加定义；② rules 行插在首个 MATCH 之前；③ sub-rules 加组；
    /// ④ dns.fake-ip-filter 追加行；⑤ dns.nameserver-policy 加键；⑥ sniffer.skip-domain 追加。
    static func injectRulesets(_ document: inout Node, rulesets: [MergeRulesetInjection]) throws {
        for injection in rulesets {
            self.injectRuleProvider(&document, injection: injection)
            self.injectRules(&document, injection: injection)
            self.injectSubRules(&document, injection: injection)
            self.injectFakeIPFilter(&document, injection: injection)
            self.injectNameserverPolicy(&document, injection: injection)
            self.injectSkipDomain(&document, injection: injection)
        }
    }

    private static func injectRuleProvider(_ document: inout Node, injection: MergeRulesetInjection) {
        var providers = document["rule-providers"] ?? Node([(Node, Node)]())
        guard providers.mapping != nil else { return }
        var definition = Node([(Node, Node)]())
        definition["type"] = Self.scalar("http")
        definition["behavior"] = Self.scalar(injection.behavior)
        definition["format"] = Self.scalar("mrs")
        definition["url"] = Self.scalar(injection.url)
        definition["path"] = Self.scalar("./rules/\(injection.name).mrs")
        definition["interval"] = Node("86400", Tag(.int))
        // 同名以覆写为准：直接覆盖模板定义。
        providers[injection.name] = definition
        document["rule-providers"] = providers
    }

    /// v1.1.0 规则行统一插在首个 MATCH 之前（无 MATCH 则追加末尾）；需要精细顺序时走整节替换。
    private static func injectRules(_ document: inout Node, injection: MergeRulesetInjection) {
        guard !injection.rules.isEmpty else { return }
        var rules = document["rules"] ?? Node([Node]())
        guard rules.sequence != nil else { return }
        var sequence: [Node] = Array(rules.sequence ?? [])
        let insertAt = sequence.firstIndex { item in
            guard let rule = item.scalar?.string else { return false }
            let upper = rule.uppercased()
            return upper.hasPrefix("MATCH,") || upper == "MATCH" || upper.hasPrefix("FINAL,") || upper == "FINAL"
        } ?? sequence.count
        sequence.insert(contentsOf: injection.rules.map { Self.scalar($0) }, at: insertAt)
        rules = Node(sequence)
        document["rules"] = rules
    }

    private static func injectSubRules(_ document: inout Node, injection: MergeRulesetInjection) {
        guard !injection.subRules.isEmpty else { return }
        var subRules = document["sub-rules"] ?? Node([(Node, Node)]())
        guard subRules.mapping != nil else { return }
        for (name, entries) in injection.subRules {
            subRules[name] = Node(entries.map { Self.scalar($0) })
        }
        document["sub-rules"] = subRules
    }

    private static func injectFakeIPFilter(_ document: inout Node, injection: MergeRulesetInjection) {
        guard let mode = injection.fakeIPMode else { return }
        var dns = document["dns"] ?? Node([(Node, Node)]())
        guard dns.mapping != nil else { return }
        var filter = dns["fake-ip-filter"] ?? Node([Node]())
        guard filter.sequence != nil else { return }
        var sequence: [Node] = Array(filter.sequence ?? [])
        sequence.append(Self.scalar("RULE-SET,\(injection.name),\(mode)"))
        filter = Node(sequence)
        dns["fake-ip-filter"] = filter
        document["dns"] = dns
    }

    private static func injectNameserverPolicy(_ document: inout Node, injection: MergeRulesetInjection) {
        guard let servers = injection.nameserverPolicy, !servers.isEmpty else { return }
        var dns = document["dns"] ?? Node([(Node, Node)]())
        guard dns.mapping != nil else { return }
        var policy = dns["nameserver-policy"] ?? Node([(Node, Node)]())
        guard policy.mapping != nil else { return }
        policy["rule-set:\(injection.name)"] = Node(servers.map { Self.scalar($0) })
        dns["nameserver-policy"] = policy
        document["dns"] = dns
    }

    /// skip-domain 兼容两种形态：单字符串标量 / 列表内含逗号串——都往既有串尾追加裸名；
    /// 列表元素独立（不含逗号）时追加新元素。
    private static func injectSkipDomain(_ document: inout Node, injection: MergeRulesetInjection) {
        guard injection.skipDomain else { return }
        var sniffer = document["sniffer"] ?? Node([(Node, Node)]())
        guard sniffer.mapping != nil, var skipDomain = sniffer["skip-domain"] else { return }

        if let current = skipDomain.scalar?.string {
            skipDomain = Self.scalar(current.hasSuffix(injection.name)
                ? current
                : current + ",\(injection.name)")
        } else if let sequence = skipDomain.sequence {
            var next: [Node] = []
            var appended = false
            for item in sequence {
                if !appended, let text = item.scalar?.string, text.contains(",") {
                    next.append(Self.scalar(text.hasSuffix(injection.name) ? text : text + ",\(injection.name)"))
                    appended = true
                } else {
                    next.append(item)
                }
            }
            if !appended {
                next.append(Self.scalar(injection.name))
            }
            skipDomain = Node(next)
        } else {
            return
        }
        sniffer["skip-domain"] = skipDomain
        document["sniffer"] = sniffer
    }

    private static func scalar(_ value: String) -> Node {
        Node(value, Tag(.str))
    }
}

// MARK: - Line helpers

extension SubscriptionMergeService {
    static func lines(of text: String) -> [String] {
        var normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        if normalized.hasPrefix("\u{FEFF}") {
            normalized.removeFirst()
        }
        return normalized.components(separatedBy: "\n")
    }

    /// 顶层键名：`key:` / `key: value` / `key: &anchor {...}`；列表项行返回 nil。
    static func topLevelKey(of line: String) -> String? {
        guard self.indentWidth(line) == 0, !line.hasPrefix("-") else { return nil }
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("#"), let colon = trimmed.range(of: ":") else { return nil }
        let after = trimmed[colon.upperBound...]
        guard after.isEmpty || after.hasPrefix(" ") else { return nil }
        let key = trimmed[..<colon.lowerBound].trimmingCharacters(in: .whitespaces)
        return key.isEmpty ? nil : key
    }

    /// 顶层块范围：头行到下一个顶层键 / 文档分隔符之前；第 0 列的 `- ` 列表项仍属本块。
    static func blockRange(startingAt start: Int, in lines: [String]) -> Range<Int> {
        var end = start + 1
        while end < lines.count {
            let line = lines[end]
            if Self.indentWidth(line) == 0, !Self.isBlankOrComment(line) {
                if line.hasPrefix("---") || line.hasPrefix("...") {
                    break
                }
                if !line.hasPrefix("-") {
                    break
                }
            }
            end += 1
        }
        let upper = min(end, lines.count)
        return start..<upper
    }

    /// 模板中顶层 key 的首个块头行号（不存在返回 nil）。
    static func topLevelBlockIndex(of key: String, in lines: [String]) -> Int? {
        lines.firstIndex { Self.topLevelKey(of: $0) == key }
    }

    static func composeJoined(_ text: String) throws -> Node {
        do {
            guard let document = try Yams.compose(yaml: text) else {
                throw MergeError.invalidOverrideDocument(reason: "document is empty")
            }
            try Self.validateAliases(document)
            return document
        } catch let error as MergeError {
            throw error
        } catch {
            let description = "\(error)"
            // libyaml composer 对 undefined alias 抛「found undefined alias」——归入悬空锚错误。
            if description.contains("undefined alias") {
                throw MergeError.unresolvedAlias(reason: description)
            }
            throw MergeError.invalidOverrideDocument(reason: description)
        }
    }

    /// libyaml 对 undefined alias 宽容（compose 不报错），管道主动校验：
    /// 覆写删除了仍被引用的锚时在这里失败，错误信息比 mihomo -t 的 YAML 报错可读。
    static func validateAliases(_ root: Node) throws {
        var defined: Set<String> = []
        var referenced: Set<String> = []

        func walk(_ node: Node) {
            if case let .alias(alias) = node {
                referenced.insert(alias.anchor.rawValue)
                return
            }
            if let anchor = node.anchor {
                defined.insert(anchor.rawValue)
            }
            if let sequence = node.sequence {
                for item in sequence {
                    walk(item)
                }
            }
            if let mapping = node.mapping {
                for (key, value) in mapping {
                    walk(key)
                    walk(value)
                }
            }
        }
        walk(root)

        let dangling = referenced.subtracting(defined)
        guard dangling.isEmpty else {
            throw MergeError.unresolvedAlias(reason: dangling.sorted().joined(separator: ", "))
        }
    }

    private static func inlineValue(of line: String, key: String) -> String {
        var value = String(line.dropFirst(key.count + 1))
        if let commentRange = value.range(of: " #") {
            value = String(value[..<commentRange.lowerBound])
        }
        return value.trimmingCharacters(in: .whitespaces)
    }

    private static func isBlankOrComment(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.hasPrefix("#")
    }

    private static func indentWidth(_ line: String) -> Int {
        line.prefix(while: { $0 == " " || $0 == "\t" }).count
    }

    private static func trimTrailingBlanks(_ lines: inout [String]) {
        while let last = lines.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
            lines.removeLast()
        }
    }

    private static func trimmingBlankEdges(_ lines: [String]) -> [String] {
        var result = lines
        while let first = result.first, first.trimmingCharacters(in: .whitespaces).isEmpty {
            result.removeFirst()
        }
        while let last = result.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
            result.removeLast()
        }
        return result
    }
}

// MARK: - Injection model

/// 一个规则集注入的全部意图（覆写文件 `inject-rulesets` 段的结构化形态）。
struct MergeRulesetInjection: Equatable, Sendable {
    var name: String
    /// `domain` 或 `ipcidr`，决定 mrs 规则集的 behavior。
    var behavior: String
    var url: String
    /// 注入到顶层 rules 的行（插在首个 MATCH 之前，按声明顺序）。
    var rules: [String] = []
    /// 注入到 sub-rules 的组（组名 → 规则行）。
    var subRules: [String: [String]] = [:]
    /// `fake-ip` / `real-ip`：追加 `dns.fake-ip-filter` 行；nil 不注入。
    var fakeIPMode: String?
    /// `dns.nameserver-policy["rule-set:<name>"]` 的值；nil 不注入。
    var nameserverPolicy: [String]?
    /// 往 `sniffer.skip-domain` 追加该规则集名。
    var skipDomain = false
}

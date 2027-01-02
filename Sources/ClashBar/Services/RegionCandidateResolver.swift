import CryptoKit
import Foundation
import Yams

// v1.5 件L L2.1 第一条（CORE_UPGRADE_SPEC 件L）：从原始组图计算候选。
// 输入为未套上一次白名单的有效配置（合成链产出前的原始有效内容）、提供者内容与节点目录；
// 递归展开显式节点、子组、use、include-all* 与原有包含／排除条件，保留原顺序、拨号依赖
// 与企业代理设置；先求原成员集合（准入交集由受限产物合成承接），不覆盖 filter。
// 检测环、重复名称、内置策略、未解析引用与不支持的写法，无法证明安全的分支归「不可判定」。

/// 节点身份：按「配置＋提供者＋本次有效节点内容」生成的不可逆本地标记（SHA-256 截断 128 位），
/// 供准入账本绑定；只有名字、延迟或 updatedAt 不足以证明身份——同名换内容必须得到不同标记。
enum RegionNodeIdentity {
    static func mark(configID: String, provider: String?, node: [String: Any]) -> String {
        let input = "\(configID)|\(provider ?? "-")|\(Self.canonicalDescription(of: node))"
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    /// 内容规范化描述：映射键排序（键序不影响身份）、序列保序、标量分型书写。
    static func canonicalDescription(of value: Any) -> String {
        if let mapping = value as? [String: Any] {
            let pairs = mapping.keys.sorted().map {
                "\($0):\(Self.canonicalDescription(of: mapping[$0] ?? NSNull()))"
            }
            return "{" + pairs.joined(separator: ",") + "}"
        }
        if let sequence = value as? [Any] {
            return "[" + sequence.map { Self.canonicalDescription(of: $0) }.joined(separator: ",") + "]"
        }
        if let string = value as? String { return "s:\(string)" }
        if let bool = value as? Bool { return bool ? "b:true" : "b:false" }
        return "n:\(String(describing: value))"
    }
}

/// 提供者内容快照：已解析的平铺节点列表；不可用（未声明缓存路径、尚无本地缓存或
/// 读取／解析失败等）时无内容并给出原因——不可用与空列表（真空池）语义不同。
/// 链接形态解码成功时附解码说明（全部行识别成功也非 nil；仅在部分识别时转为目录 issue）。
struct RegionProviderSnapshot {
    let name: String
    let nodes: [[String: Any]]?
    let unavailableReason: String?
    var linkDecodeNote: String?
    var linkDecodeSkippedLineCount: Int = 0
}

/// 提供者内容装载：inline 提供者取配置内 payload；其余类型（file／http／https 与未知类型）
/// 在声明了 path 时按同一套路径解析（相对路径以 -d 工作目录为基准）读取本地内容——file 即
/// 声明文件本身，远程类型是内核缓存在该路径的本地副本；读到且可解析出 proxies 列表即视为
/// 有内容，读不到如实记不可用，不回退为空列表冒充「提供者为空」。本地内容解码顺序与内核
/// 同口径（设计稿 §2.1）：YAML 成功且根为映射按既有语义取 proxies（不回退）；否则 JSON
/// 回退（去前导空白与 BOM 后以 { 或 [ 开头）；再否则链接／整段 base64 形态解码。
/// 不可用原因与解码说明经 L10n 按当前界面语言本地化（key 前缀 region_lock.provider.*）。
enum RegionProviderContentLoader {
    static func load(
        yaml: String,
        workingDirectory: URL?,
        language: AppLanguage = .zhHans,
        limits: RegionProviderDecodeLimits = .standard) -> [String: RegionProviderSnapshot]
    {
        guard let root = parse(yaml),
              let providerDefs = root["proxy-providers"] as? [String: [String: Any]]
        else { return [:] }
        var snapshots: [String: RegionProviderSnapshot] = [:]
        for (name, def) in providerDefs {
            let type = def["type"] as? String ?? ""
            if type == "inline" {
                let payload = def["payload"] as? [[String: Any]] ?? []
                snapshots[name] = RegionProviderSnapshot(name: name, nodes: payload, unavailableReason: nil)
                continue
            }
            snapshots[name] = Self.loadLocalContent(
                name: name,
                def: def,
                workingDirectory: workingDirectory,
                language: language,
                limits: limits)
        }
        return snapshots
    }

    static func parse(_ yaml: String) -> [String: Any]? {
        try? Yams.load(yaml: yaml) as? [String: Any]
    }

    /// JSON 回退（§2.1 ②a，正式路径）：去掉 UTF-8 BOM 与前导空白后以 { 或 [ 开头的文本
    /// 按 JSON 解析为映射；解析失败或根不是映射返回 nil（上层继续链接解码）。
    static func parseJSONCacheFallback(_ text: String) -> [String: Any]? {
        var content = Substring(text)
        if content.hasPrefix("\u{FEFF}") {
            content = content.dropFirst()
        }
        while let first = content.unicodeScalars.first,
              first == " " || first == "\t" || first == "\r" || first == "\n"
        {
            content = content.dropFirst()
        }
        guard let first = content.unicodeScalars.first, first == "{" || first == "[",
              let data = String(content).data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: data)),
              let root = object as? [String: Any]
        else { return nil }
        return root
    }

    /// 声明 path 的提供者统一按本地内容装载：文件不存在与读取／解析失败分别如实记因。
    private static func loadLocalContent(
        name: String,
        def: [String: Any],
        workingDirectory: URL?,
        language: AppLanguage,
        limits: RegionProviderDecodeLimits) -> RegionProviderSnapshot
    {
        let type = def["type"] as? String ?? ""
        guard let path = def["path"] as? String, !path.isEmpty else {
            let reason = switch type {
            case "file":
                L10n.t("region_lock.provider.file_missing_path", language: language)
            case "http", "https":
                L10n.t("region_lock.provider.remote_missing_path", language: language)
            default:
                L10n.t("region_lock.provider.type_no_local_content", language: language, type)
            }
            return RegionProviderSnapshot(name: name, nodes: nil, unavailableReason: reason)
        }
        let url = Self.resolveFileProviderURL(path: path, workingDirectory: workingDirectory)
        if !path.hasPrefix("/") {
            guard let base = workingDirectory else {
                return RegionProviderSnapshot(
                    name: name,
                    nodes: nil,
                    unavailableReason: L10n.t(
                        "region_lock.provider.working_directory_unavailable", language: language, path))
            }
            if Self.escapesWorkingDirectory(url: url, base: base) {
                return RegionProviderSnapshot(
                    name: name,
                    nodes: nil,
                    unavailableReason: L10n.t(
                        "region_lock.provider.path_escapes_working_directory", language: language, path))
            }
        }
        switch Self.readLocalContent(at: url, language: language, limits: limits) {
        case let .nodes(nodes, note, skipped):
            var snapshot = RegionProviderSnapshot(name: name, nodes: nodes, unavailableReason: nil)
            snapshot.linkDecodeNote = note
            snapshot.linkDecodeSkippedLineCount = skipped
            return snapshot
        case .overSizeLimit:
            return RegionProviderSnapshot(
                name: name,
                nodes: nil,
                unavailableReason: L10n.t(
                    "region_lock.provider.cache_over_size_limit", language: language, path))
        case .unrecognizedLinks:
            let reason = if type == "file" {
                L10n.t("region_lock.provider.file_unrecognized_links", language: language, path)
            } else if type == "http" || type == "https" {
                L10n.t("region_lock.provider.remote_cache_unrecognized_links", language: language, path)
            } else {
                L10n.t(
                    "region_lock.provider.type_local_content_unrecognized_links",
                    language: language,
                    type,
                    path)
            }
            return RegionProviderSnapshot(name: name, nodes: nil, unavailableReason: reason)
        case .readOrParseFailed:
            let reason = Self.readOrParseFailedReason(
                type: type, path: path, url: url, language: language)
            return RegionProviderSnapshot(name: name, nodes: nil, unavailableReason: reason)
        }
    }

    /// 读取／解析失败的按类型文案（file ／远程类型本地缓存缺失与失败／未知类型）。
    private static func readOrParseFailedReason(
        type: String, path: String, url: URL, language: AppLanguage) -> String
    {
        if type == "file" {
            return L10n.t("region_lock.provider.file_read_or_parse_failed", language: language, path)
        }
        let isRemote = type == "http" || type == "https"
        if !FileManager.default.fileExists(atPath: url.path) {
            return isRemote
                ? L10n.t("region_lock.provider.remote_cache_missing", language: language, path)
                : L10n.t(
                    "region_lock.provider.type_local_content_missing",
                    language: language,
                    type,
                    path)
        }
        return isRemote
            ? L10n.t("region_lock.provider.remote_cache_read_or_parse_failed", language: language, path)
            : L10n.t(
                "region_lock.provider.type_local_content_read_or_parse_failed",
                language: language,
                type,
                path)
    }

    /// 本地内容解码结果：成功（节点、链接解码说明、跳过行数）／超过大小上限／
    /// 非规范形态零节点／读取或解析失败。
    private enum LocalContentOutcome {
        case nodes([[String: Any]], String?, Int)
        case overSizeLimit
        case unrecognizedLinks
        case readOrParseFailed
    }

    private static func readLocalContent(
        at url: URL, language: AppLanguage, limits: RegionProviderDecodeLimits) -> LocalContentOutcome
    {
        guard let data = try? Data(contentsOf: url) else { return .readOrParseFailed }
        if data.count > limits.fileByteLimit {
            return .overSizeLimit
        }
        guard let text = String(data: data, encoding: .utf8) else { return .readOrParseFailed }
        // ① YAML：解析成功且根为映射时按既有语义处理 proxies（proxies 缺失或不是节点
        // 数组＝不可用，不回退链接解码——内核对同样内容也是提供者初始化失败，E16）。
        if let root = try? Yams.load(yaml: text) as? [String: Any] {
            if let nodes = root["proxies"] as? [[String: Any]] {
                return .nodes(nodes, nil, 0)
            }
            return .readOrParseFailed
        }
        // ②a JSON 回退：成功且为映射时同 ① 口径处理 proxies。
        if let root = Self.parseJSONCacheFallback(text) {
            if let nodes = root["proxies"] as? [[String: Any]] {
                return .nodes(nodes, nil, 0)
            }
            return .readOrParseFailed
        }
        // ②b 链接形态解码（整段 base64 先解码后按行识别，与内核 ConvertsV2Ray 同口径）。
        let decoded = RegionProviderLinkDecoder.decode(text, limits: limits)
        if decoded.decodedTextExceedsLimit {
            return .overSizeLimit
        }
        if !decoded.nodes.isEmpty {
            let note: String = decoded.skippedLineCount > 0
                ? L10n.t(
                    "region_lock.provider.link_decode_partial",
                    language: language,
                    decoded.nodes.count,
                    decoded.skippedLineCount,
                    url.path)
                : L10n.t(
                    "region_lock.provider.link_decode_note",
                    language: language,
                    decoded.nodes.count,
                    url.path)
            return .nodes(decoded.nodes, note, decoded.skippedLineCount)
        }
        return decoded.sawLinkLine ? .unrecognizedLinks : .readOrParseFailed
    }

    /// 相对路径越界判定：目标与基准先解析符号链接再标准化，目标须落在工作目录内
    /// （含本目录）——工作目录内的符号链接指向目录外同样算越界；绝对路径不做该判定
    /// （与内核对绝对 path 的处理口径一致，保留直读）。
    private static func escapesWorkingDirectory(url: URL, base: URL) -> Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL.path
        let root = base.resolvingSymlinksInPath().standardizedFileURL.path
        return target != root && !target.hasPrefix(root + "/")
    }

    /// 提供者 path 解析（file 声明文件与远程类型的本地缓存共用）：绝对路径直接用，
    /// 相对路径按运行工作目录（-d）解析。
    static func resolveFileProviderURL(path: String, workingDirectory: URL?) -> URL {
        let url = URL(fileURLWithPath: path)
        if path.hasPrefix("/") {
            return url
        }
        guard let base = workingDirectory else { return url }
        return base.appendingPathComponent(path)
    }
}

/// 候选节点引用：名字、身份标记、来源提供者（nil＝顶层 proxies 段）与完整节点内容。
struct RegionNodeCandidate {
    let name: String
    let identity: String
    let provider: String?
    let payload: [String: Any]
}

/// 组成员引用：显式节点（含身份）、子组、内置策略或未解析引用（含原因）。
enum RegionMemberRef: Equatable {
    case node(name: String, identity: String)
    case group(name: String)
    case builtin(name: String)
    case unresolved(name: String, reason: String)

    /// 成员显示名（锁定选项定位与同名扫描用）。
    var displayName: String {
        switch self {
        case let .node(name, _):
            name
        case let .group(name):
            name
        case let .builtin(name):
            name
        case let .unresolved(name, _):
            name
        }
    }
}

/// 单个策略组的原始成员解析结果。
struct RegionGroupResolution {
    let name: String
    let type: String?
    let members: [RegionMemberRef]
    let isDeterminable: Bool
    let undeterminableReasons: [String]
}

/// 原始候选目录：全部组解析结果、按名字索引的节点候选与检出问题。
struct RegionCandidateCatalog {
    let groups: [String: RegionGroupResolution]
    let nodes: [String: [RegionNodeCandidate]]
    let issues: [String]

    static func empty() -> RegionCandidateCatalog {
        RegionCandidateCatalog(groups: [:], nodes: [:], issues: [])
    }
}

/// 候选计算（纯逻辑）：保留原成员顺序（提供者引入成员在前、静态节点其次、显式 proxies 最后，
/// 与 mihomo 的成员组合一致），原有包含／排除条件（filter／exclude-filter／exclude-type，
/// 含提供者级）在引入侧生效。
enum RegionCandidateResolver {
    static let builtinPolicyNames: Set<String> = [
        "DIRECT", "REJECT", "REJECT-DROP", "PASS", "PASS-RULE", "COMPATIBLE", "GLOBAL", "INNER",
    ]

    /// 组类型归一（兼容 YAML 声明风格与 /proxies 实值）。
    static func normalizedGroupType(_ type: String?) -> String {
        (type ?? "").lowercased().replacingOccurrences(of: "-", with: "")
    }

    /// 参与锁定的已知组类型；relay（链式代理）与未知类型无法证明成员语义安全。
    static let determinableGroupTypes: Set<String> = ["select", "urltest", "fallback", "loadbalance", "smart"]

    static func resolve(
        configID: String,
        yaml: String,
        providers: [String: RegionProviderSnapshot],
        language: AppLanguage = .zhHans) -> RegionCandidateCatalog
    {
        guard let root = RegionProviderContentLoader.parse(yaml) else {
            return RegionCandidateCatalog(groups: [:], nodes: [:], issues: ["配置不可语义解析"])
        }
        let staticNodePayloads = (root["proxies"] as? [[String: Any]]) ?? []
        let groupPayloads = (root["proxy-groups"] as? [[String: Any]]) ?? []
        let providerDefs = (root["proxy-providers"] as? [String: [String: Any]]) ?? [:]
        var issues: [String] = []

        // 节点目录：静态节点（按声明顺序）与提供者节点（按快照顺序）。
        var staticCandidates: [RegionNodeCandidate] = []
        var nodes: [String: [RegionNodeCandidate]] = [:]
        for payload in staticNodePayloads {
            guard let name = payload["name"] as? String else {
                issues.append("静态节点缺少 name")
                continue
            }
            let candidate = RegionNodeCandidate(
                name: name,
                identity: RegionNodeIdentity.mark(configID: configID, provider: nil, node: payload),
                provider: nil,
                payload: payload)
            staticCandidates.append(candidate)
            nodes[name, default: []].append(candidate)
        }
        var providerCandidates: [String: [RegionNodeCandidate]] = [:]
        for name in providerDefs.keys.sorted() {
            let snapshot = providers[name]
            let (list, providerIssues) = Self.providerCandidatesAndIssues(
                snapshot: snapshot, name: name, configID: configID, language: language, nodes: &nodes)
            providerCandidates[name] = list
            issues += providerIssues
        }

        // 组名索引与重名检测。
        var groupNames: Set<String> = []
        var duplicateGroupNames: Set<String> = []
        for group in groupPayloads {
            guard let name = group["name"] as? String else {
                issues.append("策略组缺少 name")
                continue
            }
            if !groupNames.insert(name).inserted {
                duplicateGroupNames.insert(name)
                issues.append("策略组重名：「\(name)」")
            }
        }

        var resolutions: [String: RegionGroupResolution] = [:]
        var orderedNames: [String] = []
        let context = ResolutionContext(
            groupNames: groupNames,
            duplicateGroupNames: duplicateGroupNames,
            providerDefs: providerDefs,
            providers: providers,
            providerCandidates: providerCandidates,
            staticCandidates: staticCandidates,
            nodes: nodes)
        for group in groupPayloads {
            guard let name = group["name"] as? String else { continue }
            orderedNames.append(name)
            resolutions[name] = Self.resolveGroup(group, name: name, context: context)
        }

        // 环检测：组→子组引用成环时，环上全部组不可判定。
        var adjacency: [String: Set<String>] = [:]
        for name in orderedNames {
            var edges: Set<String> = []
            for member in resolutions[name]?.members ?? [] {
                if case let .group(target) = member { edges.insert(target) }
            }
            adjacency[name] = edges
        }
        let cyclicNames = Self.detectCycles(adjacency: adjacency)
        for name in cyclicNames {
            issues.append("组引用成环，涉及「\(name)」")
        }
        if !cyclicNames.isEmpty {
            for name in orderedNames {
                guard let resolution = resolutions[name], resolution.isDeterminable else { continue }
                if cyclicNames.contains(name) {
                    resolutions[name] = RegionGroupResolution(
                        name: name,
                        type: resolution.type,
                        members: resolution.members,
                        isDeterminable: false,
                        undeterminableReasons: resolution.undeterminableReasons + ["组引用成环，成员集合不可判定"])
                }
            }
        }

        return RegionCandidateCatalog(groups: resolutions, nodes: nodes, issues: issues)
    }

    // MARK: - 提供者快照 → 候选与目录 issue

    /// 单个提供者快照展开为候选（同名节点一并收入 nodes）；不可用如实转 issue，
    /// 部分识别的链接形态缓存另转一条目录 issue（全部行识别成功不记——不是问题）。
    private static func providerCandidatesAndIssues(
        snapshot: RegionProviderSnapshot?,
        name: String,
        configID: String,
        language: AppLanguage,
        nodes: inout [String: [RegionNodeCandidate]]) -> ([RegionNodeCandidate], [String])
    {
        guard let snapshot, let payloadList = snapshot.nodes else {
            let reason = snapshot?.unavailableReason ?? "提供者内容未装载"
            return ([], ["提供者内容不可得「\(name)」：\(reason)"])
        }
        var list: [RegionNodeCandidate] = []
        var issues: [String] = []
        for payload in payloadList {
            guard let nodeName = payload["name"] as? String else {
                issues.append("提供者「\(name)」内节点缺少 name")
                continue
            }
            let candidate = RegionNodeCandidate(
                name: nodeName,
                identity: RegionNodeIdentity.mark(configID: configID, provider: name, node: payload),
                provider: name,
                payload: payload)
            list.append(candidate)
            nodes[nodeName, default: []].append(candidate)
        }
        if let note = snapshot.linkDecodeNote, snapshot.linkDecodeSkippedLineCount > 0 {
            issues.append(L10n.t("region_lock.provider.issue_link_decode", language: language, name, note))
        }
        return (list, issues)
    }

    // MARK: - Group resolution

    private struct ResolutionContext {
        let groupNames: Set<String>
        let duplicateGroupNames: Set<String>
        let providerDefs: [String: [String: Any]]
        let providers: [String: RegionProviderSnapshot]
        let providerCandidates: [String: [RegionNodeCandidate]]
        let staticCandidates: [RegionNodeCandidate]
        let nodes: [String: [RegionNodeCandidate]]
    }

    /// 组级包含／排除条件（编译后的正则形态）。
    private struct GroupFilters {
        let filter: NSRegularExpression?
        let excludeFilter: NSRegularExpression?
        let excludeType: [String]?

        static func compile(group: [String: Any]) -> (GroupFilters, reasons: [String]) {
            var reasons: [String] = []
            var filter: NSRegularExpression?
            if let pattern = group["filter"] as? String {
                filter = try? NSRegularExpression(pattern: pattern)
                if filter == nil { reasons.append("filter 正则无法编译") }
            }
            var excludeFilter: NSRegularExpression?
            if let pattern = group["exclude-filter"] as? String {
                excludeFilter = try? NSRegularExpression(pattern: pattern)
                if excludeFilter == nil { reasons.append("exclude-filter 正则无法编译") }
            }
            return (GroupFilters(
                filter: filter,
                excludeFilter: excludeFilter,
                excludeType: (group["exclude-type"] as? [Any])?.compactMap { $0 as? String }), reasons)
        }

        func matches(_ candidate: RegionNodeCandidate) -> Bool {
            RegionCandidateResolver.applies(
                filter: self.filter,
                excludeFilter: self.excludeFilter,
                excludeType: self.excludeType,
                nodeName: candidate.name,
                nodeType: candidate.payload["type"] as? String)
        }
    }

    private static func resolveGroup(
        _ group: [String: Any], name: String, context: ResolutionContext) -> RegionGroupResolution
    {
        var reasons: [String] = []
        let type = group["type"] as? String

        if context.duplicateGroupNames.contains(name) {
            reasons.append("组名重复，成员集合不可判定")
        }
        let typeName = Self.normalizedGroupType(type)
        if type == nil {
            reasons.append("策略组缺少 type")
        } else if !Self.determinableGroupTypes.contains(typeName) {
            reasons.append("组类型「\(type ?? "")」不参与锁定（relay 或未知类型）")
        }

        let (filters, filterReasons) = GroupFilters.compile(group: group)
        reasons += filterReasons
        let use = Self.useMembers(group, context: context, filters: filters)
        let includeAll = Self.includeAllMembers(group, context: context, filters: filters)
        let explicit = Self.explicitMembers(group, context: context)
        let members = use.members + includeAll.members + explicit.members
        reasons += use.reasons + includeAll.reasons + explicit.reasons

        return RegionGroupResolution(
            name: name,
            type: type,
            members: members,
            isDeterminable: reasons.isEmpty,
            undeterminableReasons: reasons)
    }

    /// use 引入（提供者级过滤先行）。
    private static func useMembers(
        _ group: [String: Any], context: ResolutionContext, filters: GroupFilters) -> (
        members: [RegionMemberRef], reasons: [String])
    {
        var members: [RegionMemberRef] = []
        var reasons: [String] = []
        guard let use = group["use"] as? [Any] else { return (members, reasons) }
        for rawName in use {
            guard let providerName = rawName as? String else {
                reasons.append("use 含非字符串元素")
                continue
            }
            guard let def = context.providerDefs[providerName] else {
                reasons.append("use 引用未定义的提供者「\(providerName)」")
                continue
            }
            guard let snapshot = context.providers[providerName], snapshot.nodes != nil else {
                let reason = context.providers[providerName]?.unavailableReason
                    ?? "提供者「\(providerName)」无内容"
                reasons.append("提供者内容不可得「\(providerName)」：\(reason)")
                continue
            }
            guard let candidates = Self.filteredProviderCandidates(
                def,
                providerName: providerName,
                providerCandidates: context.providerCandidates,
                reasons: &reasons)
            else { continue }
            for candidate in candidates where filters.matches(candidate) {
                members.append(.node(name: candidate.name, identity: candidate.identity))
            }
        }
        return (members, reasons)
    }

    /// include-all* 引入。
    private static func includeAllMembers(
        _ group: [String: Any], context: ResolutionContext, filters: GroupFilters) -> (
        members: [RegionMemberRef], reasons: [String])
    {
        var members: [RegionMemberRef] = []
        var reasons: [String] = []
        let includeAll = (group["include-all"] as? Bool) ?? false
        let includeAllProxies = includeAll || (group["include-all-proxies"] as? Bool ?? false)
        let includeAllProviders = includeAll || (group["include-all-providers"] as? Bool ?? false)
        if includeAllProviders {
            for providerName in context.providerDefs.keys.sorted() {
                guard let snapshot = context.providers[providerName], snapshot.nodes != nil else {
                    reasons.append("include-all 引入的提供者内容不可得：「\(providerName)」")
                    continue
                }
                for candidate in context.providerCandidates[providerName] ?? [] where filters.matches(candidate) {
                    members.append(.node(name: candidate.name, identity: candidate.identity))
                }
            }
        }
        if includeAllProxies {
            for candidate in context.staticCandidates where filters.matches(candidate) {
                members.append(.node(name: candidate.name, identity: candidate.identity))
            }
        }
        return (members, reasons)
    }

    /// 显式 proxies（静态节点／子组／内置策略／未解析引用）。
    private static func explicitMembers(
        _ group: [String: Any], context: ResolutionContext) -> (
        members: [RegionMemberRef], reasons: [String])
    {
        var members: [RegionMemberRef] = []
        var reasons: [String] = []
        guard let explicit = group["proxies"] as? [Any] else { return (members, reasons) }
        for rawName in explicit {
            guard let explicitName = rawName as? String else {
                reasons.append("proxies 含非字符串元素")
                continue
            }
            if context.groupNames.contains(explicitName) {
                members.append(.group(name: explicitName))
                continue
            }
            if Self.builtinPolicyNames.contains(explicitName) {
                members.append(.builtin(name: explicitName))
                continue
            }
            let staticMatches = context.nodes[explicitName]?.filter { $0.provider == nil } ?? []
            if staticMatches.count == 1, let candidate = staticMatches.first {
                members.append(.node(name: candidate.name, identity: candidate.identity))
            } else if staticMatches.count > 1 {
                members.append(.unresolved(name: explicitName, reason: "同名静态节点，身份不可判定"))
            } else if context.nodes[explicitName] != nil {
                members.append(.unresolved(
                    name: explicitName, reason: "仅提供者内同名，proxies 显式引用不可解析"))
            } else {
                members.append(.unresolved(name: explicitName, reason: "未解析引用"))
            }
        }
        if !members.contains(where: { if case .unresolved = $0 { return true }; return false }) {
            return (members, reasons)
        }
        for member in members {
            if case let .unresolved(memberName, reason) = member {
                reasons.append("未解析成员：\(memberName)（\(reason)）")
            }
        }
        return (members, reasons)
    }

    /// 提供者级包含／排除条件先行收窄（设计稿：原约束在引入侧生效）。
    private static func filteredProviderCandidates(
        _ def: [String: Any],
        providerName: String,
        providerCandidates: [String: [RegionNodeCandidate]],
        reasons: inout [String]) -> [RegionNodeCandidate]?
    {
        var filterRegex: NSRegularExpression?
        if let filter = def["filter"] as? String {
            do {
                filterRegex = try NSRegularExpression(pattern: filter)
            } catch {
                reasons.append("提供者「\(providerName)」filter 正则无法编译")
                return nil
            }
        }
        var excludeRegex: NSRegularExpression?
        if let exclude = def["exclude-filter"] as? String {
            do {
                excludeRegex = try NSRegularExpression(pattern: exclude)
            } catch {
                reasons.append("提供者「\(providerName)」exclude-filter 正则无法编译")
                return nil
            }
        }
        let excludeType = (def["exclude-type"] as? [Any])?.compactMap { $0 as? String }
        return (providerCandidates[providerName] ?? []).filter { candidate in
            Self.applies(
                filter: filterRegex,
                excludeFilter: excludeRegex,
                excludeType: excludeType,
                nodeName: candidate.name,
                nodeType: candidate.payload["type"] as? String)
        }
    }

    /// 原有包含／排除条件：filter 含入、exclude-filter 剔除、exclude-type 剔除类型。
    static func applies(
        filter: NSRegularExpression?,
        excludeFilter: NSRegularExpression?,
        excludeType: [String]?,
        nodeName: String,
        nodeType: String?) -> Bool
    {
        if let type = nodeType, let excluded = excludeType, excluded.contains(type) {
            return false
        }
        if let excludeFilter, Self.matches(excludeFilter, nodeName) {
            return false
        }
        if let filter, !Self.matches(filter, nodeName) {
            return false
        }
        return true
    }

    private static func matches(_ regex: NSRegularExpression, _ value: String) -> Bool {
        regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil
    }

    /// DFS 检出环上的全部组名。
    private static func detectCycles(adjacency: [String: Set<String>]) -> Set<String> {
        enum Color {
            case white
            case grey
            case black
        }
        var colors: [String: Color] = adjacency.keys.reduce(into: [:]) { $0[$1] = .white }
        var stack: [String] = []
        var cyclic: Set<String> = []

        func visit(_ name: String) {
            if cyclic.contains(name) { return }
            switch colors[name] ?? .white {
            case .black:
                return
            case .grey:
                if let start = stack.firstIndex(of: name) {
                    for member in stack[start...] {
                        cyclic.insert(member)
                    }
                }
                return
            case .white:
                break
            }
            colors[name] = .grey
            stack.append(name)
            for next in adjacency[name] ?? [] where adjacency[next] != nil {
                visit(next)
            }
            stack.removeLast()
            colors[name] = .black
        }

        for name in adjacency.keys.sorted() {
            visit(name)
        }
        return cyclic
    }
}

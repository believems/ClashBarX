import Darwin
import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L L2.3）：探测胶水——目标节点装配、主核环境
// 摘要采集与探测运行器注入边界。目标节点＝锁定选项子树下的全部候选（已合格的复核＋
// 未核验的，来自 RegionCandidateResolver 目录；提供者叶子用目录 payload 作 nodeJSON，
// 静态节点取配置原文）；identity 用目录的 RegionNodeIdentity.mark；portHint 取账本
// portHints（仅作下次尝试顺序）。环境摘要从主核有效运行配置采集，形态以
// RegionProbeDNSSummary／RegionProbeCorpProxySummary 字段为准；采不成（无法摘要的
// 字段形态、应注入的企业代理节点缺失等）＝等价性不可证并携带字段级原因（供日志与
// 状态区提示）——此时 runner 不会发起出站连接、节点结果为不可判定（r16 B18），
// 不为「有结果」而放宽。

// MARK: - 探测请求与运行器注入

/// 一轮探测的输入（全部值形态；经 AppDependencies 注入的运行器消费）。
struct RegionLockProbeRequest: Sendable {
    let nodes: [RegionProbeTargetNode]
    let expectedCountry: String
    let environment: RegionProbeEnvironmentSummary?
    let binary: URL
    let ipv6Enabled: Bool
    /// 主核 -d 目录（C1 复验：探测目录的 geodata 供给源；nil＝无源跳过复制）。
    var geodataDirectory: URL?
}

/// 探测运行器协议：生产包装 RegionExitProbeRunner（.live 默认），测试给替身
/// （可控制结果、延迟、取消）。
protocol RegionExitProbeRunning: Sendable {
    func run(
        _ request: RegionLockProbeRequest,
        onProgress: @escaping @Sendable (_ completed: Int, _ total: Int) -> Void) async -> RegionExitProbeRunResult
}

/// 生产实现：包装 RegionExitProbeRunner（runner 内部经 ServiceDirectSession 的
/// 无特权副本机制复制内核二进制，控制器与取数会话不经系统代理）。
struct RegionExitProbeRunnerAdapter: RegionExitProbeRunning {
    func run(
        _ request: RegionLockProbeRequest,
        onProgress onProgressParam: @escaping @Sendable (_ completed: Int, _ total: Int) -> Void) async
        -> RegionExitProbeRunResult
    {
        let runner = RegionExitProbeRunner(
            binary: request.binary,
            expectedCountry: request.expectedCountry,
            mainEnvironment: request.environment,
            sessionOptions: RegionProbeSessionOptions(geodataDirectory: request.geodataDirectory),
            options: RegionExitProbeRunOptions(ipv6Enabled: request.ipv6Enabled),
            onProgress: onProgressParam)
        return await runner.run(nodes: request.nodes)
    }
}

// MARK: - 目标节点装配

/// 子树候选摘要（候选计数与按 identity 去重的候选名同一遍遍历产出；国家选择器
/// 设计稿 §3.5）。candidateCount 为空池判定口径（按名累加、含目录缺失引用 +1），
/// nodeNames 为节点名推导口径（去重集合，同名不同 identity 各计一次）。
struct RegionSubtreeCandidates: Equatable, Sendable {
    let candidateCount: Int?
    let nodeNames: [String]
}

/// 锁定选项子树 → 探测目标节点（纯逻辑；目录驱动）。
enum RegionLockProbeTargetCollector {
    /// 子树遍历的累积器（纯值；目录与端口提示只读，遍历去重与结果可变）。
    private struct SubtreeWalker {
        let catalog: RegionCandidateCatalog
        let portHints: [String: Int]
        /// 身份过滤（v1.5 件L L2.3c2 单节点重测）：nil＝子树全部候选；非 nil 只收
        /// 集合内身份。不影响候选计数（空池判定不被探测过滤收窄）。
        var identities: Set<String>?
        var visitedGroups: Set<String> = []
        var seenIdentities: Set<String> = []

        /// 探测目标（提供者叶子与静态节点统一用目录 payload；静态节点取配置原文）。
        var nodes: [RegionProbeTargetNode] = []
        /// 候选计数（改锁空池判定：0＝空池地区不可新选）。
        var candidateCount = 0
        /// 按 identity 去重的候选名（节点名推导用；与探测目标同一去重集合，不受
        /// identities 过滤与 nodeJSON 有效性守卫影响）。
        var nodeNames: [String] = []
        /// 子树内出现过不可判定组（组级 isDeterminable 不向父组传播，计数遍历中就地判定）。
        var sawUndeterminableGroup = false

        mutating func walk(_ name: String) {
            if let candidates = self.catalog.nodes[name] {
                self.candidateCount += candidates.count
                for candidate in candidates where self.seenIdentities.insert(candidate.identity).inserted {
                    self.nodeNames.append(candidate.name)
                    if let identities = self.identities, !identities.contains(candidate.identity) { continue }
                    guard let nodeJSON = RegionLockProbeTargetCollector.nodeJSON(candidate.payload) else { continue }
                    self.nodes.append(RegionProbeTargetNode(
                        name: candidate.name,
                        nodeJSON: nodeJSON,
                        identity: candidate.identity,
                        portHint: self.portHints[candidate.identity]))
                }
            }
            guard let info = self.catalog.groups[name], !self.visitedGroups.contains(name) else { return }
            self.visitedGroups.insert(name)
            if !info.isDeterminable { self.sawUndeterminableGroup = true }
            for member in info.members {
                switch member {
                case let .node(nodeName, identity):
                    // 显式静态节点成员：目录 nodes 已覆盖（含身份）；目录缺失的引用计入候选数
                    // 但无法装配目标（身份无法与内容绑定，不猜）。
                    if self.catalog.nodes[nodeName] == nil {
                        self.candidateCount += 1
                        _ = identity
                    }
                    self.walk(nodeName)
                case let .group(subName):
                    self.walk(subName)
                case .builtin, .unresolved:
                    continue
                }
            }
        }
    }

    /// 子树下的全部候选（同名多来源一并收入，重名由会话预检判不可判定——不猜）。
    /// identities 非 nil 时只收集合内身份（v1.5 件L L2.3c2 单节点重测；缺省整组）。
    static func collect(
        option: String,
        catalog: RegionCandidateCatalog,
        portHints: [String: Int],
        identities: Set<String>? = nil) -> [RegionProbeTargetNode]
    {
        var walker = SubtreeWalker(catalog: catalog, portHints: portHints, identities: identities)
        walker.walk(option)
        return walker.nodes
    }

    /// 子树候选摘要（一次遍历同时取候选计数与去重候选名）：candidateCount 0＝空池、
    /// nil＝子树含不可判定组且证明不出任何候选（目录不可判定，不冒充空池）；nodeNames
    /// 按 identity 去重（与探测目标装配同一套去重，不受 identities 过滤与 nodeJSON 守卫影响）。
    static func subtreeCandidates(option: String, catalog: RegionCandidateCatalog) -> RegionSubtreeCandidates {
        var walker = SubtreeWalker(catalog: catalog, portHints: [:])
        walker.walk(option)
        let count: Int? = (walker.candidateCount == 0 && walker.sawUndeterminableGroup) ? nil : walker.candidateCount
        return RegionSubtreeCandidates(candidateCount: count, nodeNames: walker.nodeNames)
    }

    /// 子树候选数（改锁空池判定：0＝空池地区不可新选；nil＝目录不可判定）——委托
    /// subtreeCandidates 只取计数（签名与既有调用方不变）。
    static func candidateCount(option: String, catalog: RegionCandidateCatalog) -> Int? {
        self.subtreeCandidates(option: option, catalog: catalog).candidateCount
    }

    /// 节点内容 → inline 快照 JSON（JSON 是 YAML 子集，嵌入 payload 不被节点字段值
    /// 解释为 YAML 语法；不能还原真实有效参数的节点不予准入——跳过）。
    /// withoutEscapingSlashes：Foundation 默认把 `/` 转义为 `\/`，mihomo 依赖的
    /// go-yaml 双引号转义表不含 `\/`（libyaml 才接受），含斜杠字段（ws／xhttp path、
    /// 含 `/` 的名字或凭据）的 payload 须不转义，否则内核整体加载失败。
    static func nodeJSON(_ payload: [String: Any]) -> String? {
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(
                  withJSONObject: payload, options: [.sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: data, encoding: .utf8)
        else { return nil }
        return text
    }
}

// MARK: - 环境摘要采集

/// 主核 /proxies 快照的最小采集面（r19 D36；D36③ 真机更正）：采集分组名、各组
/// 运行时选中项（`now`）与成员表——直连等价按 `now` 链下钻判定；成员表（`all`
/// 字段已展开：use／include-all*／filter 均为具体节点名；不回追运行配置 YAML 的
/// use 引用做二次展开）只用于「选中项是否为仍然存在的成员」核验。归一化判定
/// 不需要节点名单：凡不是 DIRECT／网卡名的片段一律剥离，仅 proxy-server 通道的
/// 片段名须按 `now` 判直连等价。
struct RegionProbeProxySnapshot: Equatable, Sendable {
    var groupMembers: [String: [String]] = [:]
    /// 分组名 → 运行时选中项（`ProxyGroup.now`；无单一选中项的组不入表——判定按
    /// 「now 缺失＝非直连」fail-closed）。
    var groupNow: [String: String] = [:]

    /// 从轮询的 /proxies 数据装配（空 all＝普通节点，不进两表）。
    static func from(proxyGroups: [ProxyGroup]) -> RegionProbeProxySnapshot {
        var members: [String: [String]] = [:]
        var now: [String: String] = [:]
        for group in proxyGroups where !group.all.isEmpty {
            members[group.name] = group.all
            if let selected = group.now.trimmedNonEmpty {
                now[group.name] = selected
            }
        }
        return RegionProbeProxySnapshot(groupMembers: members, groupNow: now)
    }

    /// 从控制器 /proxies 字典形态装配（轮收尾复采样用）。
    static func from(response: ProxyGroupsResponse) -> RegionProbeProxySnapshot {
        self.from(proxyGroups: Array(response.proxies.values))
    }
}

/// 一次环境采样的结果：summary 为 nil＝等价性不可证，failure 携带字段级原因
/// （字段名＋形态，不含任何地址值，供日志与状态区提示消费）；可证时 failure 为 nil。
/// r19 D36：dnsFragmentStrips＝归一化剥离登记（通道名＋片段名，不含地址值，供
/// info 日志留痕；可证轮的 proxy-server 通道条目同时是轮收尾复采样的受监名单）。
struct RegionLockEnvironmentSample: Equatable, Sendable {
    let summary: RegionProbeEnvironmentSummary?
    let failure: RegionLockEnvironmentSampleFailure?
    var dnsFragmentStrips: [RegionProbeDNSFragmentStrip] = []
}

/// 环境摘要采集不可证的原因（字段名＋形态；不含任何地址值）。
enum RegionLockEnvironmentSampleFailure: Equatable, Sendable {
    /// 主核运行产物内容不可得（读取失败，编排层产生）。
    case productUnreadable
    /// 主核运行配置无法解析为 YAML 映射。
    case yamlUnparsable
    /// DNS 字段值形态无法摘要（字段名＋形态）。
    case dnsField(field: String, shape: Shape)
    /// r19 D36③（真机更正）：proxy-server 通道的 DNS 片段名非直连等价（按分组
    /// 当前选中项递归解析未落到 DIRECT——选中代理节点／REJECT 等内置名、now 缺失、
    /// 环／超深／选中项不在成员表）——探测实例无法复刻该解析路径。
    case dnsRoutingViaNonDirectGroup(group: String)
    /// 预期注入的企业代理节点在运行产物中缺失。
    case corpProxyNodeMissing
    /// 企业代理节点定义缺 server/port。
    case corpProxyNodeIncomplete

    enum Shape: Equatable, Sendable {
        /// 字段值无法摘要为地址列表。
        case notAddressList
        /// 按域策略值无法摘要为地址或地址列表。
        case notAddressOrAddressList
    }

    /// 字段级原因文案（经 t 注入本地化；只含字段名与形态，不含地址值）。
    func reasonText(t: (String, [CVarArg]) -> String) -> String {
        switch self {
        case .productUnreadable:
            t("app.regionlock.environment_product_unreadable", [])
        case .yamlUnparsable:
            t("app.regionlock.environment_yaml_unparsable", [])
        case let .dnsField(field, .notAddressList):
            t("app.regionlock.environment_field_not_address_list", [field])
        case let .dnsField(field, .notAddressOrAddressList):
            t("app.regionlock.environment_field_not_address_or_list", [field])
        case let .dnsRoutingViaNonDirectGroup(group):
            t("app.regionlock.environment_dns_via_non_direct_group", [group])
        case .corpProxyNodeMissing:
            t("app.regionlock.environment_corp_node_missing", [])
        case .corpProxyNodeIncomplete:
            t("app.regionlock.environment_corp_node_incomplete", [])
        }
    }
}

/// 主核有效运行配置 → 环境摘要（纯函数）。采集口径（以摘要字段为准）：
/// - 无 dns 段或 enable 非 true：内核用系统解析，摘要 isEnabled=false（可证）。
/// - enable true：nameserver 必须为非空字符串列表；proxy-server-nameserver 为字符串
///   列表；两个按域策略的值允许「单个地址字符串」或「地址字符串列表」（mihomo 两种
///   写法等价，单地址归一为单元素列表）；既非字符串也非字符串列表的形态无法如实
///   摘要，判不可证并携带字段级原因。
/// - r19 D36：nameserver／proxy-server-nameserver／default-nameserver（新增采集）／
///   两个按域策略值逐条归一化（#片段剥离；proxy-server 通道片段须直连等价，
///   非直连→dnsRoutingViaNonDirectGroup 判不可证；其余通道只剥离）；归一化在采样层
///   完成，摘要与合成器消费的都是归一化后的串。
/// - 企业代理：运行产物内存在注入节点（server／port／凭据齐全）＝active；未注入且
///   不预期＝absent；预期注入却找不到节点＝不可证。
/// - 未入摘要的 DNS 字段（enhanced-mode、fake-ip 等）不参与判定，以 L2.2 摘要模型为准。
enum RegionLockEnvironmentSampler {
    static func sample(
        yaml: String,
        corpProxyNodeName: String,
        corpProxyExpected: Bool,
        proxySnapshot: RegionProbeProxySnapshot? = nil) -> RegionLockEnvironmentSample
    {
        guard let root = RegionProviderContentLoader.parse(yaml) else {
            return RegionLockEnvironmentSample(summary: nil, failure: .yamlUnparsable)
        }
        let dns: RegionProbeDNSSummary
        var strips: [RegionProbeDNSFragmentStrip] = []
        switch self.dnsSummary(root["dns"], proxySnapshot: proxySnapshot) {
        case let .summary(value, channelStrips):
            dns = value
            strips = channelStrips
        case let .unprovable(failure):
            return RegionLockEnvironmentSample(summary: nil, failure: failure)
        }
        let corp: RegionProbeCorpProxyState
        switch self.corpProxyState(root, nodeName: corpProxyNodeName, expected: corpProxyExpected) {
        case let .state(value):
            corp = value
        case let .unprovable(failure):
            return RegionLockEnvironmentSample(summary: nil, failure: failure)
        }
        return RegionLockEnvironmentSample(
            summary: RegionProbeEnvironmentSummary(dns: dns, corpProxy: corp),
            failure: nil,
            dnsFragmentStrips: strips)
    }

    private enum DNSSummaryOutcome {
        case summary(RegionProbeDNSSummary, [RegionProbeDNSFragmentStrip])
        case unprovable(RegionLockEnvironmentSampleFailure)
    }

    private static func dnsSummary(
        _ raw: Any?, proxySnapshot: RegionProbeProxySnapshot?) -> DNSSummaryOutcome
    {
        guard let section = raw as? [String: Any], section["enable"] as? Bool == true else {
            return .summary(RegionProbeDNSSummary(isEnabled: false, nameservers: []), [])
        }
        guard let nameserverRaw = section["nameserver"] as? [Any], !nameserverRaw.isEmpty,
              let nameservers = nameserverRaw as? [String]
        else {
            return .unprovable(.dnsField(field: "dns.nameserver", shape: .notAddressList))
        }
        // 各可选通道原值：空列表／空表按「未设置」处理；存在但非字符串列表形态判不可证。
        var proxyServerNameservers: [String] = []
        if let raw = section["proxy-server-nameserver"] as? [Any], !raw.isEmpty {
            guard let list = raw as? [String] else {
                return .unprovable(.dnsField(field: "dns.proxy-server-nameserver", shape: .notAddressList))
            }
            proxyServerNameservers = list
        }
        var defaultNameservers: [String] = []
        if let raw = section["default-nameserver"] as? [Any], !raw.isEmpty {
            guard let list = raw as? [String] else {
                return .unprovable(.dnsField(field: "dns.default-nameserver", shape: .notAddressList))
            }
            defaultNameservers = list
        }
        var nameserverPolicy: [String: [String]] = [:]
        if let raw = section["nameserver-policy"] as? [String: Any], !raw.isEmpty {
            guard let policy = addressListPolicy(raw) else {
                return .unprovable(.dnsField(field: "dns.nameserver-policy", shape: .notAddressOrAddressList))
            }
            nameserverPolicy = policy
        }
        var proxyServerNameserverPolicy: [String: [String]] = [:]
        if let raw = section["proxy-server-nameserver-policy"] as? [String: Any], !raw.isEmpty {
            guard let policy = addressListPolicy(raw) else {
                return .unprovable(
                    .dnsField(field: "dns.proxy-server-nameserver-policy", shape: .notAddressOrAddressList))
            }
            proxyServerNameserverPolicy = policy
        }

        // r19 D36（D36③ 真机更正）：逐通道归一化（#片段剥离；proxy-server 通道按
        // 各组当前选中项判直连等价）。
        let snapshot = proxySnapshot ?? RegionProbeProxySnapshot()
        var strips: [RegionProbeDNSFragmentStrip] = []
        var nonDirectGroup: String?
        func normalize(
            _ addresses: [String], channel: RegionProbeDNSChannel) -> [String]
        {
            let outcome = RegionProbeDNSAddressNormalizer.normalize(
                addresses: addresses,
                channel: channel,
                snapshot: snapshot,
                isInterfaceName: { if_nametoindex($0) != 0 })
            strips.append(contentsOf: outcome.strippedFragments.map {
                RegionProbeDNSFragmentStrip(channel: channel.rawValue, fragmentName: $0)
            })
            if nonDirectGroup == nil {
                nonDirectGroup = outcome.nonDirectGroup
            }
            return outcome.normalized
        }

        let normalizedNameservers = normalize(nameservers, channel: .nameserver)
        let normalizedProxyServer = normalize(proxyServerNameservers, channel: .proxyServerNameserver)
        let normalizedDefault = normalize(defaultNameservers, channel: .defaultNameserver)
        let normalizedPolicy = nameserverPolicy.mapValues { normalize($0, channel: .nameserverPolicy) }
        let normalizedProxyPolicy = proxyServerNameserverPolicy.mapValues {
            normalize($0, channel: .proxyServerNameserverPolicy)
        }
        if let nonDirectGroup {
            return .unprovable(.dnsRoutingViaNonDirectGroup(group: nonDirectGroup))
        }

        var summary = RegionProbeDNSSummary(isEnabled: true, nameservers: normalizedNameservers)
        if !normalizedProxyServer.isEmpty {
            summary.proxyServerNameservers = normalizedProxyServer
        }
        if !normalizedDefault.isEmpty {
            summary.defaultNameservers = normalizedDefault
        }
        if !normalizedPolicy.isEmpty {
            summary.nameserverPolicy = normalizedPolicy
        }
        if !normalizedProxyPolicy.isEmpty {
            summary.proxyServerNameserverPolicy = normalizedProxyPolicy
        }
        summary.groupMembers = snapshot.groupMembers
        summary.groupNow = snapshot.groupNow
        return .summary(summary, strips)
    }

    /// 按域策略表 → 地址列表表（单个地址字符串归一为单元素列表；值既非字符串也非
    /// 字符串列表返回 nil）。
    static func addressListPolicy(_ raw: [String: Any]) -> [String: [String]]? {
        var policy: [String: [String]] = [:]
        for (domain, value) in raw {
            if let scalar = value as? String {
                policy[domain] = [scalar]
            } else if let list = value as? [Any], let addresses = list as? [String] {
                policy[domain] = addresses
            } else {
                return nil
            }
        }
        return policy
    }

    private enum CorpProxyStateOutcome {
        case state(RegionProbeCorpProxyState)
        case unprovable(RegionLockEnvironmentSampleFailure)
    }

    private static func corpProxyState(
        _ root: [String: Any], nodeName: String, expected: Bool) -> CorpProxyStateOutcome
    {
        let proxies = root["proxies"] as? [[String: Any]] ?? []
        guard let node = proxies.first(where: { $0["name"] as? String == nodeName }) else {
            // 主核确认无企业代理＝absent；预期注入却找不到＝不可证。
            return expected ? .unprovable(.corpProxyNodeMissing) : .state(.absent)
        }
        guard let host = node["server"] as? String, let port = node["port"] as? Int else {
            return .unprovable(.corpProxyNodeIncomplete)
        }
        return .state(.active(RegionProbeCorpProxySummary(
            nodeName: nodeName,
            host: host,
            port: port,
            username: node["username"] as? String,
            password: node["password"] as? String)))
    }
}

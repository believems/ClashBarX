import Foundation

// v1.5 件L L2.3a（CORE_UPGRADE_SPEC 件L L2.3）：探测胶水——目标节点装配、主核环境
// 摘要采集与探测运行器注入边界。目标节点＝锁定选项子树下的全部候选（已合格的复核＋
// 未核验的，来自 RegionCandidateResolver 目录；提供者叶子用目录 payload 作 nodeJSON，
// 静态节点取配置原文）；identity 用目录的 RegionNodeIdentity.mark；portHint 取账本
// portHints（仅作下次尝试顺序）。环境摘要从主核有效运行配置采集，形态以
// RegionProbeDNSSummary／RegionProbeCorpProxySummary 字段为准；采不成（列表值形态的
// DNS 条目无法如实表达、应注入的企业代理节点缺失等）即 nil＝等价性不可证——此时
// runner 不会发起出站连接、节点结果为不可判定（r16 B18），不为「有结果」而放宽。

// MARK: - 探测请求与运行器注入

/// 一轮探测的输入（全部值形态；经 AppDependencies 注入的运行器消费）。
struct RegionLockProbeRequest: Sendable {
    let nodes: [RegionProbeTargetNode]
    let expectedCountry: String
    let environment: RegionProbeEnvironmentSummary?
    let binary: URL
    let ipv6Enabled: Bool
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
    static func nodeJSON(_ payload: [String: Any]) -> String? {
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8)
        else { return nil }
        return text
    }
}

// MARK: - 环境摘要采集

/// 主核有效运行配置 → 环境摘要（纯函数）。采集口径（以摘要字段为准）：
/// - 无 dns 段或 enable 非 true：内核用系统解析，摘要 isEnabled=false（可证）。
/// - enable true：nameserver 必须为非空字符串列表；proxy-server-nameserver 与两个
///   按域策略必须为字符串标量形态——列表值形态（如按域策略值为数组）无法如实摘要，
///   判不可证（nil）。
/// - 企业代理：运行产物内存在注入节点（server／port／凭据齐全）＝active；未注入且
///   不预期＝absent；预期注入却找不到节点＝不可证。
/// - 未入摘要的 DNS 字段（enhanced-mode、fake-ip、default-nameserver 等）不参与判定，
///   以 L2.2 摘要模型为准。
enum RegionLockEnvironmentSampler {
    static func sample(
        yaml: String, corpProxyNodeName: String, corpProxyExpected: Bool) -> RegionProbeEnvironmentSummary?
    {
        guard let root = RegionProviderContentLoader.parse(yaml), let dns = dnsSummary(root["dns"]),
              let corp = corpProxyState(
                  root,
                  nodeName: corpProxyNodeName,
                  expected: corpProxyExpected)
        else { return nil }
        return RegionProbeEnvironmentSummary(dns: dns, corpProxy: corp)
    }

    static func dnsSummary(_ raw: Any?) -> RegionProbeDNSSummary? {
        guard let section = raw as? [String: Any], section["enable"] as? Bool == true else {
            return RegionProbeDNSSummary(isEnabled: false, nameservers: [])
        }
        guard let nameserverRaw = section["nameserver"] as? [Any], !nameserverRaw.isEmpty,
              let nameservers = nameserverRaw as? [String]
        else { return nil }
        var summary = RegionProbeDNSSummary(isEnabled: true, nameservers: nameservers)
        // 各可选通道：空列表／空表按「未设置」处理；存在但非字符串标量形态判不可证。
        if let raw = section["proxy-server-nameserver"] as? [Any], !raw.isEmpty {
            guard let list = raw as? [String] else { return nil }
            summary.proxyServerNameservers = list
        }
        if let raw = section["nameserver-policy"] as? [String: Any], !raw.isEmpty {
            guard let policy = raw as? [String: String] else { return nil }
            summary.nameserverPolicy = policy
        }
        if let raw = section["proxy-server-nameserver-policy"] as? [String: Any], !raw.isEmpty {
            guard let policy = raw as? [String: String] else { return nil }
            summary.proxyServerNameserverPolicy = policy
        }
        return summary
    }

    static func corpProxyState(
        _ root: [String: Any], nodeName: String, expected: Bool) -> RegionProbeCorpProxyState?
    {
        let proxies = root["proxies"] as? [[String: Any]] ?? []
        guard let node = proxies.first(where: { $0["name"] as? String == nodeName }) else {
            // 主核确认无企业代理＝absent；预期注入却找不到＝不可证。
            return expected ? nil : .absent
        }
        guard let host = node["server"] as? String, let port = node["port"] as? Int else { return nil }
        return .active(RegionProbeCorpProxySummary(
            nodeName: nodeName,
            host: host,
            port: port,
            username: node["username"] as? String,
            password: node["password"] as? String))
    }
}

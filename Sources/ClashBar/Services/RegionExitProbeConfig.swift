import Darwin
import Foundation

// v1.5 件L L2.2（CORE_UPGRADE_SPEC r14）：出口地区锁定的逐节点核验——隔离探测实例的
// 纯逻辑层。承载目标与环境模型、拨号等价性评估、逐监听随机凭据、单成员组蓝图
// （YAML 生成：use＋精确转义 filter＋empty-fallback REJECT＋users 逐监听凭据）、
// 端口规划与监听三态判定。进程与会话编排在 RegionExitProbeSession；核验判定与批次
// 在 RegionExitProbeRunner；准入账本在 RegionAdmissionStore。

// MARK: - 目标与环境

/// 探测目标节点（由 L2.1 侧装配传入）：订阅节点名、inline 快照节点定义、
/// 不可逆本地身份标记与端口提示。
struct RegionProbeTargetNode: Equatable, Sendable {
    /// 订阅节点名：写入单成员组 filter，并用于起核后读回核对（必须恰为目标）。
    let name: String

    /// inline 快照的节点定义（JSON 对象串）。JSON 是 YAML 子集，嵌入 payload 不会
    /// 被节点字段值解释为 YAML 语法（与 ServiceDirectSession.configuration 同一手法）。
    /// 拨号参数与主核运行产物一致，构成「上游拨号等价」的输入。
    let nodeJSON: String

    /// L2.1 生成的不可逆本地身份标记：只进准入账本，不进配置。
    let identity: String

    /// 上次持久化的端口映射：仅作本次尝试顺序，不是占用证明。
    let portHint: Int?

    init(name: String, nodeJSON: String, identity: String, portHint: Int? = nil) {
        self.name = name
        self.nodeJSON = nodeJSON
        self.identity = identity
        self.portHint = portHint
    }
}

/// 主核有效 DNS 摘要：调用方拿不到时传 nil（等价性不可证 → 节点全未知）；
/// 「主核已禁用 DNS」用 isEnabled: false 显式表达，不用 nil。按域策略值为地址列表
/// 形态（mihomo 允许「单个地址」或「地址列表」两种写法，采集时单地址归一为单元素
/// 列表）；既非地址字符串也非地址列表的条目无法如实摘要，由调用方判不可证。
/// r19 D36：nameserver／proxy-server-nameserver／default-nameserver／两个按域策略值
/// 均为归一化后的串（采样层剥离 #出口片段）；defaultNameservers、分组成员
/// （groupMembers）与各组运行时选中项（groupNow，D36③ 真机更正）随摘要传递。
struct RegionProbeDNSSummary: Equatable, Sendable {
    var isEnabled: Bool
    var nameservers: [String]
    /// 主核 proxy-server-nameserver 有效值（前置代理与节点服务器域名的解析通道；
    /// nil＝主核未设置该字段；归一化后）。
    var proxyServerNameservers: [String]?
    /// 主核既有 nameserver-policy（nil＝未设置；值为归一后的地址列表）。
    var nameserverPolicy: [String: [String]]?
    /// 主核既有 proxy-server-nameserver-policy（nil＝未设置；值为归一后的地址列表）。
    var proxyServerNameserverPolicy: [String: [String]]?
    /// r19 D36：主核 default-nameserver（归一化后；nil＝未设置），探测配置照写。
    var defaultNameservers: [String]?
    /// r19 D36：分组名 → 运行时 /proxies 快照 all 字段展开成员（成员核验输入，
    /// 随摘要传递）。
    var groupMembers: [String: [String]] = [:]
    /// r19 D36③ 真机更正：分组名 → 运行时选中项（直连等价判定输入，随摘要传递）。
    var groupNow: [String: String] = [:]

    init(
        isEnabled: Bool,
        nameservers: [String],
        proxyServerNameservers: [String]? = nil,
        nameserverPolicy: [String: [String]]? = nil,
        proxyServerNameserverPolicy: [String: [String]]? = nil,
        defaultNameservers: [String]? = nil,
        groupMembers: [String: [String]] = [:],
        groupNow: [String: String] = [:])
    {
        self.isEnabled = isEnabled
        self.nameservers = nameservers
        self.proxyServerNameservers = proxyServerNameservers
        self.nameserverPolicy = nameserverPolicy
        self.proxyServerNameserverPolicy = proxyServerNameserverPolicy
        self.defaultNameservers = defaultNameservers
        self.groupMembers = groupMembers
        self.groupNow = groupNow
    }

    /// mihomo 实测约束：`proxy-server-nameserver-policy` 非空时必须同时存在非空
    /// `proxy-server-nameserver` 列表，否则配置被内核拒载（2027-01-01 无特权副本
    /// `-t` 实测）。违反该形态的摘要不可能来自可运行的主核，判不完备。
    var isProxyServerChannelConsistent: Bool {
        let policy = self.proxyServerNameserverPolicy ?? [:]
        guard !policy.isEmpty else { return true }
        return !(self.proxyServerNameservers ?? []).isEmpty
    }
}

/// 主核侧企业代理摘要（节点拨号经 dialer-proxy 所指的前置代理）。
struct RegionProbeCorpProxySummary: Equatable, Sendable {
    /// dialer-proxy 引用的节点名（与主核运行产物一致）。
    var nodeName: String
    var host: String
    var port: Int
    var username: String?
    var password: String?
}

/// 主核侧企业代理状态：absent＝主核确认无企业代理；active＝生效设置。
/// 整个字段为 nil＝调用方拿不到企业代理状态（等价性不可证，不用 nil 表达「无」）。
enum RegionProbeCorpProxyState: Equatable, Sendable {
    case absent
    case active(RegionProbeCorpProxySummary)
}

/// 主核有效环境摘要：DNS 与企业代理。nil 语义是「调用方拿不到该字段」——
/// 任一字段为 nil 即等价性不可证（整段拿不到、DNS 拿不到、企业代理状态拿不到都一样）。
struct RegionProbeEnvironmentSummary: Equatable, Sendable {
    var dns: RegionProbeDNSSummary?
    var corpProxy: RegionProbeCorpProxyState?

    /// 字段完备：任一字段 nil 都不可证；DNS 摘要违反 mihomo 形态约束（按域策略
    /// 非空而无解析通道列表）同样不可证——无法如实复刻成可加载的探测配置。
    var isComplete: Bool {
        self.dns != nil && self.corpProxy != nil && self.dns?.isProxyServerChannelConsistent ?? false
    }

    /// 无回环：DNS 服务器（含 proxy-server 解析通道）与企业代理主机均不得为回环地址，
    /// 否则探测流量会绕回主核；非地址值（如 system）不参与判定。
    var isLoopbackFree: Bool {
        if case let .active(corp)? = self.corpProxy, Self.isLoopbackAddress(corp.host) {
            return false
        }
        let dnsServers = (self.dns?.nameservers ?? []) + (self.dns?.proxyServerNameservers ?? [])
        return !dnsServers.contains { Self.isLoopbackAddress($0) }
    }

    static func isLoopbackAddress(_ value: String) -> Bool {
        var v4 = in_addr()
        var v6 = in6_addr()
        if inet_pton(AF_INET, value, &v4) == 1 {
            let ip = UInt32(bigEndian: v4.s_addr)
            return ip >> 24 == 127
        }
        if inet_pton(AF_INET6, value, &v6) == 1 {
            return withUnsafeBytes(of: v6) { bytes in
                bytes.prefix(15).allSatisfy { $0 == 0 } && bytes[15] == 1
            }
        }
        return false
    }
}

// MARK: - 等价性

/// 等价性评估结论。
struct RegionProbeEquivalenceAssessment: Equatable, Sendable {
    /// 拨号环境与主核等价是否可证；不可证时节点结果一律未知，不替换生产路径。
    let isProven: Bool
    /// 实际嵌入探测配置的环境；nil＝系统解析＋无前置代理（等价性已不可证）。
    let embedded: RegionProbeEnvironmentSummary?
}

/// 等价性判定（L2.2.1）：输入由调用方传入（主核有效 DNS／企业代理摘要）；比对可注入，
/// 闭包参数为（实际嵌入探测配置的环境，主核摘要）——当前嵌入即主核摘要原样（未做
/// 归一化），两参恒等，保留双参形态供未来改写嵌入逻辑时复用；任一字段缺失（nil）、
/// 摘要带回环（无法无回环复刻）或比对不等 → 不可证。
enum RegionProbeEquivalence {
    static func assess(
        main: RegionProbeEnvironmentSummary?,
        judge: (@Sendable (RegionProbeEnvironmentSummary, RegionProbeEnvironmentSummary) -> Bool)? = nil)
        -> RegionProbeEquivalenceAssessment
    {
        guard let main, main.isComplete, main.isLoopbackFree else {
            return RegionProbeEquivalenceAssessment(isProven: false, embedded: nil)
        }
        let embedded = main
        return RegionProbeEquivalenceAssessment(isProven: judge?(embedded, main) ?? true, embedded: embedded)
    }
}

// MARK: - DNS 地址后缀归一化（r19 D36）

/// DNS 地址通道（归一化与直连等价判定按通道区分；rawValue 即日志通道名）。
enum RegionProbeDNSChannel: String, Equatable, Sendable {
    case nameserver
    case proxyServerNameserver = "proxy-server-nameserver"
    case defaultNameserver = "default-nameserver"
    case nameserverPolicy = "nameserver-policy"
    case proxyServerNameserverPolicy = "proxy-server-nameserver-policy"

    /// proxy-server 通道（含其按域策略值）：片段名须直连等价，否则判不可证。
    var isProxyServerChannel: Bool {
        self == .proxyServerNameserver || self == .proxyServerNameserverPolicy
    }
}

/// 剥离登记（D36②：info 日志用）：通道名＋片段名，不含任何地址值。
struct RegionProbeDNSFragmentStrip: Equatable, Sendable {
    let channel: String
    let fragmentName: String
}

/// DNS 地址 `#` 片段归一化（纯函数）：片段首段（首个 `&` 之前）是 DIRECT 或现存
/// 网卡名→原样保留；否则剥离整个片段（含 `&h3=true` 等参数）按直连写入。
/// proxy-server 通道的片段名须直连等价（D36③ 真机更正：按分组当前选中项 `now`
/// 递归解析，最终落到 DIRECT 才算等价）；落到代理节点、`DIRECT` 以外的任何内置
/// 名、`now` 缺失（含无单一选中项的分组）、选中项不在该组成员表、环引用或超深
/// 均为非直连等价（fail-closed），产出组名供采样层判不可证。
enum RegionProbeDNSAddressNormalizer {
    /// 单通道归一化结果。
    struct Outcome: Equatable, Sendable {
        var normalized: [String] = []
        /// 剥离的片段首段（登记用，不含地址值）。
        var strippedFragments: [String] = []
        /// 首个非直连等价的片段名（仅 proxy-server 通道；nil＝无）。
        var nonDirectGroup: String?
    }

    /// 归一化一列地址（D36②）。
    static func normalize(
        addresses: [String],
        channel: RegionProbeDNSChannel,
        snapshot: RegionProbeProxySnapshot,
        isInterfaceName: (String) -> Bool) -> Outcome
    {
        var outcome = Outcome()
        for address in addresses {
            guard let fragmentStart = address.firstIndex(of: "#") else {
                outcome.normalized.append(address)
                continue
            }
            let base = String(address[..<fragmentStart])
            let fragment = String(address[fragmentStart...].dropFirst())
            let firstSegment = fragment
                .split(separator: "&", maxSplits: 1, omittingEmptySubsequences: false)
                .first.map(String.init) ?? ""
            if firstSegment.isEmpty {
                outcome.normalized.append(base)
                continue
            }
            if firstSegment == "DIRECT" || isInterfaceName(firstSegment) {
                outcome.normalized.append(address)
                continue
            }
            outcome.normalized.append(base)
            outcome.strippedFragments.append(firstSegment)
            if channel.isProxyServerChannel, outcome.nonDirectGroup == nil,
               !self.isDirectEquivalent(firstSegment, snapshot: snapshot)
            {
                outcome.nonDirectGroup = firstSegment
            }
        }
        return outcome
    }

    /// 直连等价（D36③ 真机更正）：按分组当前选中项递归解析——`now` 为 DIRECT →
    /// 直连等价；`now` 指向已知分组 → 继续取其 `now`；其余（代理节点、`DIRECT`
    /// 以外的内置名、now 缺失、选中项不在该组成员表、环引用、超深）均非直连
    /// （fail-closed，不猜）。
    static func isDirectEquivalent(_ name: String, snapshot: RegionProbeProxySnapshot) -> Bool {
        var visited: Set<String> = []
        var current = name
        while true {
            if current == "DIRECT" { return true }
            guard let members = snapshot.groupMembers[current], !members.isEmpty else {
                // 非分组（代理节点／未知名）或空分组＝非直连。
                return false
            }
            guard let selected = snapshot.groupNow[current] else { return false }
            // 成员核验：选中项须仍是该组成员（DIRECT 为内置直连，不受成员表核验约束）。
            if selected != "DIRECT", !members.contains(selected) { return false }
            guard !visited.contains(current), visited.count < Self.maxSelectionDepth else { return false }
            visited.insert(current)
            current = selected
        }
    }

    /// 选中链深度上限（防异常深嵌套；正常分组嵌套远低于此）。
    static let maxSelectionDepth = 16
}

// MARK: - 轮收尾复采样收口（r19 D36③ 真机更正）

/// 轮收尾复采样判定结论。
struct RegionProbeDNSRoundSealVerdict: Equatable, Sendable {
    /// true＝轮首判直连等价的片段复采样后全部仍直连等价，本轮结论可保留。
    let isStable: Bool
    /// 首个不再直连等价的片段名（isStable 为 false 且复采样成功时非 nil；日志用，
    /// 不含地址值）。
    let changedFragment: String?
}

/// 轮收尾复采样收口（纯函数）：DNS 出口分组的选中项可能在轮内被切换——这是直连
/// 等价判定唯一无法完全 fail-closed 的窗口；轮收尾时对轮首判直连等价的片段
/// （proxy-server 通道剥离登记）在复采样快照上重新按 `now` 链下钻，任一不再直连
/// 等价（或复采样失败）→ 本轮按环境不可证处置：全部节点结果改
/// unknown（environmentUnequivalent），不据此放行任何节点。
enum RegionProbeDNSRoundSeal {
    /// 复采样判定：watchedFragments＝轮首判直连等价的片段名（轮可证 ⇒ 该集合内
    /// 片段当时全部直连等价）；endSnapshot 为 nil＝复采样失败（控制器不可达等）。
    /// 无受监片段＝无可收口对象，恒判稳定（编排层同样不发起复采样）。
    static func verify(
        watchedFragments: [String],
        endSnapshot: RegionProbeProxySnapshot?) -> RegionProbeDNSRoundSealVerdict
    {
        guard !watchedFragments.isEmpty else {
            return RegionProbeDNSRoundSealVerdict(isStable: true, changedFragment: nil)
        }
        guard let endSnapshot else {
            return RegionProbeDNSRoundSealVerdict(isStable: false, changedFragment: nil)
        }
        for fragment in watchedFragments
            where !RegionProbeDNSAddressNormalizer.isDirectEquivalent(fragment, snapshot: endSnapshot)
        {
            return RegionProbeDNSRoundSealVerdict(isStable: false, changedFragment: fragment)
        }
        return RegionProbeDNSRoundSealVerdict(isStable: true, changedFragment: nil)
    }

    /// 不可证处置：本轮全部节点结果改 unknown（environmentUnequivalent）；节点名／
    /// 身份／采样时刻／端口提示保留（落账与下次尝试顺序口径不变）。
    static func invalidate(_ result: RegionExitProbeRunResult) -> RegionExitProbeRunResult {
        let outcomes = result.outcomes.map { outcome in
            RegionNodeProbeOutcome(
                nodeName: outcome.nodeName,
                identity: outcome.identity,
                status: .unknown,
                ipv4Only: outcome.ipv4Only,
                ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .unknown(.environmentUnequivalent)),
                ipv6Evidence: nil,
                sampledAt: outcome.sampledAt,
                port: outcome.port)
        }
        return RegionExitProbeRunResult(
            outcomes: outcomes,
            didComplete: result.didComplete,
            interruption: result.interruption,
            startupDiagnostics: result.startupDiagnostics,
            egressInterfaceName: result.egressInterfaceName,
            probeCoreLogLines: result.probeCoreLogLines)
    }
}

// MARK: - 凭据

/// 单监听随机凭据（0.6：无凭据 407、错误凭据 403、正确凭据 200）。
/// 只用于向本机 127.0.0.1 的探测监聘认证，绝不发给目标站点、不写账本与日志。
struct RegionProbeCredential: Equatable, Sendable {
    let username: String
    let password: String

    /// Basic Proxy-Authorization 头值（仅发往本机探测监听）。
    var proxyAuthorizationHeader: String? {
        let raw = "\(self.username):\(self.password)"
        return "Basic \(Data(raw.utf8).base64EncodedString())"
    }
}

/// 凭据与控制器 secret 生成（供测试注入固定值）。
protocol RegionProbeCredentialGenerating: Sendable {
    func makeListenerCredential() -> RegionProbeCredential
    func makeControllerSecret() -> String
}

/// 随机实现：逐监听独立随机凭据、随机控制器 secret（0.6：写在监听里的 authentication
/// 会被忽略，监听级认证字段是 users）。
struct RegionProbeRandomCredentialGenerator: RegionProbeCredentialGenerating {
    func makeListenerCredential() -> RegionProbeCredential {
        RegionProbeCredential(
            username: "cbxrp-" + UUID().uuidString.prefix(8).lowercased(),
            password: UUID().uuidString + UUID().uuidString)
    }

    func makeControllerSecret() -> String {
        UUID().uuidString + UUID().uuidString.replacingOccurrences(of: "-", with: "")
    }
}

// MARK: - 命名

/// 组名／监听名／提供者名分配：默认确定性前缀；与节点名冲突时换随机前缀
/// （配置内名字必须无歧义，重名不猜）。
enum RegionProbeNameAllocator {
    struct Names: Equatable, Sendable {
        let provider: String
        let groups: [String]
        let listeners: [String]
    }

    static func allocate(nodeNames: [String]) -> Names {
        let deterministic = self.make(tag: "CBX-RP", count: nodeNames.count)
        if !self.collides(deterministic, nodeNames: nodeNames) { return deterministic }
        for _ in 0..<8 {
            let tag = "CBXRP" + UUID().uuidString.prefix(8)
            let candidate = self.make(tag: tag, count: nodeNames.count)
            if !self.collides(candidate, nodeNames: nodeNames) { return candidate }
        }
        return self.make(tag: UUID().uuidString, count: nodeNames.count)
    }

    static func make(tag: String, count: Int) -> Names {
        Names(
            provider: "\(tag)-snapshot",
            groups: (0..<count).map { "\(tag)-G\($0)" },
            listeners: (0..<count).map { "\(tag)-L\($0)" })
    }

    private static func collides(_ names: Names, nodeNames: [String]) -> Bool {
        let reserved = Set([names.provider] + names.groups + names.listeners)
        return nodeNames.contains { reserved.contains($0) }
    }
}

// MARK: - 蓝图

/// 单节点蓝图项。
struct RegionProbeBlueprintNode: Equatable, Sendable {
    let nodeName: String
    /// inline 快照节点定义（JSON 对象串，平铺进 payload）。
    let nodeJSON: String
    let identity: String
    let groupName: String
    let listenerName: String
    let port: Int
    let credential: RegionProbeCredential
}

/// 一次启动的蓝图：控制器（回环＋随机 secret）与逐节点组／监听／端口／凭据。
/// r19 D34：interfaceName＝探测核出站绑定的硬件默认口网卡名（nil＝未绑定，
/// 探测不到硬件口时不绑定并留痕）。
struct RegionExitProbeBlueprint: Equatable, Sendable {
    let controllerPort: Int
    let controllerSecret: String
    let providerName: String
    var interfaceName: String?
    let nodes: [RegionProbeBlueprintNode]

    init(
        controllerPort: Int,
        controllerSecret: String,
        providerName: String,
        interfaceName: String? = nil,
        nodes: [RegionProbeBlueprintNode])
    {
        self.controllerPort = controllerPort
        self.controllerSecret = controllerSecret
        self.providerName = providerName
        self.interfaceName = interfaceName
        self.nodes = nodes
    }
}

/// 合成结果（l4-probe-dns）：YAML 文本＋可诊断信息——按域策略剔除的 rule-set: 键数。
/// 探测实例不含 rule-providers，引用规则集的按域策略键会让 mihomo -t 拒载
/// （not found rule-set）→ 预检失败 → 全节点未知；剔除不改变等价口径（探测实例只解析
/// 节点服务器域名与回显服务域名，走 proxy-server-nameserver／nameserver 通道）。
struct RegionProbeConfigComposition: Equatable, Sendable {
    /// 探测实例配置 YAML。
    let yaml: String
    /// DNS 两个按域策略中被剔除的 rule-set: 键数量（geosite: 与普通域名键保留）。
    var droppedRuleSetPolicyKeyCount: Int = 0
    /// 合成后的按域策略是否引用 geosite: 键（C1：探测目录需要 geodata 供给）。
    var referencesGeodata = false
}

/// 蓝图 → 探测实例 YAML（纯函数）。固定形态：无 TUN、无局域网、无选择缓存
/// （profile.store-selected: false）、无默认入站；控制器只绑 127.0.0.1 并带随机 secret；
/// 每节点单成员组（use＋精确转义 filter＋empty-fallback: REJECT）＋ mixed 监听绑该组
/// ＋ users 逐监听随机凭据；其他流量 MATCH,REJECT（绑定 proxy 的监听完全绕过规则，
/// 成员级单成员组才是有效约束，0.6）。DNS 两个按域策略中键以 rule-set: 开头的条目一律
/// 剔除（l4-probe-dns：探测实例不含 rule-providers，这类键会被 -t 拒载），剔除数量记入
/// 合成结果（RegionProbeConfigComposition），不静默。
/// 等价边界（M3 复验）：规则集内容不在探测层读取范围内——若用户规则集恰含节点服务器
/// 域名，该节点的解析通道可能与主核不一致；接受为可诊断口径（剔除数量 info 留痕）。
enum RegionExitProbeConfigComposer {
    static func compose(
        blueprint: RegionExitProbeBlueprint,
        environment: RegionProbeEnvironmentSummary?) -> String
    {
        self.composeWithDiagnostics(blueprint: blueprint, environment: environment).yaml
    }

    /// 合成并携带诊断信息（按域策略剔除的 rule-set: 键数；会话层消费）。
    static func composeWithDiagnostics(
        blueprint: RegionExitProbeBlueprint,
        environment: RegionProbeEnvironmentSummary?) -> RegionProbeConfigComposition
    {
        var lines: [String] = []
        lines.append("mode: rule")
        lines.append("log-level: info")
        lines.append("allow-lan: false")
        lines.append("ipv6: true")
        lines.append("external-controller: '127.0.0.1:\(blueprint.controllerPort)'")
        lines.append("secret: \(self.yamlSingleQuoted(blueprint.controllerSecret))")
        lines.append("profile:")
        lines.append("  store-selected: false")
        lines.append("tun:")
        lines.append("  enable: false")
        // r19 D34：探测核出站绑定硬件默认口（取到网卡名才绑定；nil＝不绑定）。
        if let interfaceName = blueprint.interfaceName, !interfaceName.isEmpty {
            lines.append("interface-name: \(self.yamlSingleQuoted(interfaceName))")
        }
        let dnsDiagnostics = self.appendDNS(into: &lines, environment: environment)
        self.appendCorpProxy(into: &lines, environment: environment)
        lines.append("proxy-providers:")
        lines.append("  \(blueprint.providerName):")
        lines.append("    type: inline")
        lines.append("    payload:")
        for node in blueprint.nodes {
            // JSON 对象即 YAML 流映射，平铺进 payload（0.6：inline payload 是平铺节点列表）。
            lines.append("      - \(node.nodeJSON)")
        }
        lines.append("proxy-groups:")
        for node in blueprint.nodes {
            lines.append("  - name: \(self.yamlSingleQuoted(node.groupName))")
            lines.append("    type: select")
            lines.append("    use: [\(self.yamlSingleQuoted(blueprint.providerName))]")
            lines.append("    filter: \(self.yamlSingleQuoted(self.escapedFilterPattern(forNodeName: node.nodeName)))")
            lines.append("    empty-fallback: REJECT")
            lines.append("    hidden: true")
        }
        lines.append("listeners:")
        for node in blueprint.nodes {
            lines.append("  - name: \(self.yamlSingleQuoted(node.listenerName))")
            lines.append("    type: mixed")
            lines.append("    listen: 127.0.0.1")
            lines.append("    port: \(node.port)")
            lines.append("    proxy: \(self.yamlSingleQuoted(node.groupName))")
            lines.append("    users:")
            lines.append("      - username: \(self.yamlSingleQuoted(node.credential.username))")
            lines.append("        password: \(self.yamlSingleQuoted(node.credential.password))")
        }
        lines.append("rules:")
        lines.append("  - MATCH,REJECT")
        return RegionProbeConfigComposition(
            yaml: lines.joined(separator: "\n") + "\n",
            droppedRuleSetPolicyKeyCount: dnsDiagnostics.droppedRuleSetPolicyKeyCount,
            referencesGeodata: dnsDiagnostics.referencesGeodata)
    }

    /// 精确匹配节点名的 filter 正则：^＋逐字符转义＋$（空串不用来表达空集，空集走
    /// empty-fallback: REJECT）。
    static func escapedFilterPattern(forNodeName name: String) -> String {
        "^" + self.escapeRegexLiteral(name) + "$"
    }

    /// RE2/ERE 元字符转义（本函数是准入安全的承载件，不与 pgrep 用的转义共用实现）。
    static func escapeRegexLiteral(_ literal: String) -> String {
        let metacharacters: Set<Character> = [
            "\\", ".", "^", "$", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|",
        ]
        var escaped = ""
        for character in literal {
            if metacharacters.contains(character) { escaped.append("\\") }
            escaped.append(character)
        }
        return escaped
    }

    /// YAML 单引号标量：内嵌单引号加倍。
    static func yamlSingleQuoted(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    }

    private static func appendDNS(
        into lines: inout [String],
        environment: RegionProbeEnvironmentSummary?)
        -> (droppedRuleSetPolicyKeyCount: Int, referencesGeodata: Bool)
    {
        // 等价环境按主核摘要嵌入（带回环或字段缺失的摘要已在等价性评估中拒绝嵌入）；
        // 拿不到摘要＝系统解析（等价性已判不可证）。
        if let dns = environment?.dns, dns.isEnabled, !dns.nameservers.isEmpty {
            lines.append("dns:")
            lines.append("  enable: true")
            lines.append("  listen: ''")
            lines.append("  enhanced-mode: normal")
            lines.append("  use-hosts: false")
            // r19 D36：主核 default-nameserver（归一化后）照写——DoH 上游主机名的
            // 解析通道；主核未设置（nil）时探测实例同样不设置。
            if let defaultNameservers = dns.defaultNameservers, !defaultNameservers.isEmpty {
                lines.append("  default-nameserver:")
                for server in defaultNameservers {
                    lines.append("    - \(self.yamlSingleQuoted(server))")
                }
            }
            // 前置代理与节点服务器域名的解析通道（proxy-server-nameserver）：与主核
            // 有效值一致；主核未设置（nil）时探测实例同样不设置。
            let carriesProxyServerChannel = !(dns.proxyServerNameservers ?? []).isEmpty
            if let proxyServerNameservers = dns.proxyServerNameservers, carriesProxyServerChannel {
                lines.append("  proxy-server-nameserver:")
                for server in proxyServerNameservers {
                    lines.append("    - \(self.yamlSingleQuoted(server))")
                }
            }
            // 按域策略（nameserver-policy＋proxy-server-nameserver-policy，按域导向）：
            // 合并主核既有条目（统一按地址列表形态复刻，mihomo 对单地址与列表两种
            // 写法等价接受），前置代理域名导向系统 DNS（主核注入④；
            // proxy-server-nameserver 独立通道不经 nameserver-policy，两个策略都要写）。
            // mihomo 实测约束：proxy-server-nameserver-policy 非空时必须同时写非空
            // proxy-server-nameserver 列表（否则 -t 拒载），故该策略仅在列表存在时写。
            // l4-probe-dns：键以 rule-set: 开头的条目剔除（探测实例不含 rule-providers，
            // mihomo -t 报 not found rule-set 拒载 → 预检失败 → 全节点未知；探测实例只
            // 解析节点服务器域名与回显服务域名，走 proxy-server-nameserver／nameserver，
            // 不依赖这些按规则集定向的策略，剔除不改变等价口径）——剔除数量返回合成
            // 结果留诊断，不静默。geosite: 键与普通域名键保持原样。
            var droppedRuleSetPolicyKeyCount = 0
            var nameserverPolicy = dns.nameserverPolicy ?? [:]
            droppedRuleSetPolicyKeyCount += self.dropRuleSetPolicyKeys(&nameserverPolicy)
            var proxyServerNameserverPolicy = dns.proxyServerNameserverPolicy ?? [:]
            droppedRuleSetPolicyKeyCount += self.dropRuleSetPolicyKeys(&proxyServerNameserverPolicy)
            if case let .active(corp)? = environment?.corpProxy, isDNSName(corp.host) {
                nameserverPolicy[corp.host] = ["system"]
                if carriesProxyServerChannel {
                    proxyServerNameserverPolicy[corp.host] = ["system"]
                }
            }
            self.appendDomainPolicy(into: &lines, key: "nameserver-policy", policy: nameserverPolicy)
            if carriesProxyServerChannel {
                self.appendDomainPolicy(
                    into: &lines, key: "proxy-server-nameserver-policy", policy: proxyServerNameserverPolicy)
            }
            lines.append("  nameserver:")
            for server in dns.nameservers {
                lines.append("    - \(self.yamlSingleQuoted(server))")
            }
            // C1（复验）：剔除后仍保留的 geosite: 键意味着探测内核要加载 geodata
            // （探测目录须由主核 -d 目录供给，缺失则内核会直连下载）。
            let referencesGeodata = nameserverPolicy.keys.contains { $0.lowercased().hasPrefix("geosite:") }
                || proxyServerNameserverPolicy.keys.contains { $0.lowercased().hasPrefix("geosite:") }
            return (droppedRuleSetPolicyKeyCount, referencesGeodata)
        }
        lines.append("dns:")
        lines.append("  enable: false")
        return (0, false)
    }

    /// 剔除键以 rule-set: 开头的按域策略条目（前缀大小写不敏感——mihomo 对 `Rule-Set:AI`
    /// 同样按规则集解析），返回剔除数量。
    private static func dropRuleSetPolicyKeys(_ policy: inout [String: [String]]) -> Int {
        let ruleSetKeys = policy.keys.filter { $0.lowercased().hasPrefix("rule-set:") }
        guard !ruleSetKeys.isEmpty else { return 0 }
        for key in ruleSetKeys {
            policy.removeValue(forKey: key)
        }
        return ruleSetKeys.count
    }

    private static func appendDomainPolicy(
        into lines: inout [String],
        key: String,
        policy: [String: [String]])
    {
        guard !policy.isEmpty else { return }
        lines.append("  \(key):")
        for domain in policy.keys.sorted() {
            // 空地址列表显式写流式空序列（裸键名行会被解析为 null 值，不是空列表）。
            let addresses = policy[domain] ?? []
            if addresses.isEmpty {
                lines.append("    \(self.yamlSingleQuoted(domain)): []")
                continue
            }
            lines.append("    \(self.yamlSingleQuoted(domain)):")
            for address in addresses {
                lines.append("      - \(self.yamlSingleQuoted(address))")
            }
        }
    }

    private static func appendCorpProxy(
        into lines: inout [String],
        environment: RegionProbeEnvironmentSummary?)
    {
        guard case let .active(corp)? = environment?.corpProxy else { return }
        lines.append("proxies:")
        lines.append("  - name: \(self.yamlSingleQuoted(corp.nodeName))")
        lines.append("    type: http")
        lines.append("    server: \(self.yamlSingleQuoted(corp.host))")
        lines.append("    port: \(corp.port)")
        if let username = corp.username, let password = corp.password,
           !username.isEmpty || !password.isEmpty
        {
            lines.append("    username: \(self.yamlSingleQuoted(username))")
            lines.append("    password: \(self.yamlSingleQuoted(password))")
        }
    }

    static func isDNSName(_ host: String) -> Bool {
        var v4 = in_addr()
        var v6 = in6_addr()
        if inet_pton(AF_INET, host, &v4) == 1 { return false }
        if inet_pton(AF_INET6, host, &v6) == 1 { return false }
        return !host.isEmpty
    }
}

// MARK: - 端口规划

/// 端口分配窗口：从基址起的连续段。基址 17920（设计稿 L2.2.3「从原设计端口基址
/// 17920 起分配」；任务书正文曾写 17950，以设计稿为准，测试沙箱另行注入）。
struct RegionProbePortWindow: Equatable, Sendable {
    let base: Int
    let size: Int

    var upperBound: Int { self.base + self.size }
    func contains(_ port: Int) -> Bool { port >= self.base && port < self.upperBound }

    static let standard = RegionProbePortWindow(base: 17920, size: 512)
}

/// 一次端口规划的结果。
struct RegionProbePortAssignment: Equatable, Sendable {
    /// 节点名 → 端口（本次分配成功项）。
    let ports: [String: Int]
    /// 窗口内下一个未试位置（续扫游标）。
    let cursor: Int
    /// 窗口内已无可分配端口的节点（判未知：端口耗尽）。
    let exhaustedNodes: [String]
}

/// 端口规划（纯逻辑）：端口提示优先（仅作尝试顺序）、其后按游标顺序扫描窗口；
/// 本地可用性检查只是预筛，不是占用证明（真实归属靠起核后的三态验证）。
enum RegionProbePortPlanner {
    static func plan(
        nodes: [RegionProbeTargetNode],
        window: RegionProbePortWindow,
        cursor: Int,
        taken: Set<Int>,
        isLocallyAvailable: (Int) -> Bool) -> RegionProbePortAssignment
    {
        var ports: [String: Int] = [:]
        var used = taken
        var scan = max(cursor, window.base)
        var exhausted: [String] = []
        for node in nodes {
            if let hint = node.portHint, window.contains(hint), !used.contains(hint), isLocallyAvailable(hint) {
                ports[node.name] = hint
                used.insert(hint)
                continue
            }
            var assigned: Int?
            while scan < window.upperBound {
                let candidate = scan
                scan += 1
                if used.contains(candidate) || !isLocallyAvailable(candidate) { continue }
                assigned = candidate
                used.insert(candidate)
                break
            }
            if let assigned {
                ports[node.name] = assigned
            } else {
                exhausted.append(node.name)
            }
        }
        return RegionProbePortAssignment(ports: ports, cursor: scan, exhaustedNodes: exhausted)
    }
}

// MARK: - 监听三态判定

/// 监听三态验证结论。
enum RegionProbeListenerVerification: Equatable, Sendable {
    /// 407／403／200 三态全部符合：归属成立且正确凭据可建立 CONNECT。
    case verified
    /// 407 或 403 不符合：端口被抢或监听未生效（换端口重试；接口 204 不代表监听可用，0.6）。
    case notOwned
    /// 归属成立（407/403 符合）但正确凭据未能建立 CONNECT：端口是本实例的，上游不可达。
    case upstreamUnreachable
}

/// 三态判定（纯函数）：无凭据 407、错误凭据 403、正确凭据 200；nil＝连接失败／超时。
enum RegionProbeListenerVerificationJudge {
    static func judge(noAuth: Int?, wrongAuth: Int?, correctAuth: Int?) -> RegionProbeListenerVerification {
        guard noAuth == 407, wrongAuth == 403 else { return .notOwned }
        return correctAuth == 200 ? .verified : .upstreamUnreachable
    }
}

// MARK: - 未知原因

/// 未知原因（L2.2.5：超时、无响应、重定向异常、限流、认证失败、错误地址族、服务冲突
/// 均为未知；另有会话层原因）。r19 B39①：connectionFailed＝连接类失败（无法连接／
/// 连接中断／解析失败／TLS 失败等 URLError 或拨号错误），noResponse 只表示空响应体。
/// 合格证据之外的一切不可证状态都用未知，不用不合格。
enum RegionProbeUnknownReason: String, Equatable, Sendable {
    case portExhausted
    case portConflict
    case startupFailed
    case cancelled
    case timedOut
    case noResponse
    case connectionFailed
    case redirectAnomaly
    case rateLimited
    case authFailed
    case wrongAddressFamily
    case serviceConflict
    case invalidResponse
    case environmentUnequivalent
    case indeterminable
}

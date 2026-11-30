import Darwin
import Foundation
import Yams

/// 内网前置代理注入（Issue #2）：在给内核的最终配置上做四处注入——
/// ① `proxies` 每个静态节点加 `dialer-proxy`（节点连接经企业代理拨出，域名解析
///    由代理端完成，绕开内网 DNS 黑洞）；
/// ② 每个 `proxy-providers` 项加 `override.dialer-proxy`（provider 拉取的订阅节点
///    统一走前置代理）与 `proxy`（**provider 自身的订阅下载/更新也走企业代理**——
///    内网订阅自愈的关键通道）；
/// ③ 追加企业代理节点定义（type: http）；
/// ④ 企业代理域名注入 `dns` 的 `nameserver-policy` 与 `proxy-server-nameserver-policy`
///    导向 system（mihomo 解析前置代理域名走 `proxy-server-nameserver` 独立通道不经过
///    nameserver-policy，内网用户该配置常指向公网 DoH——公网不可达即连不上企业代理；
///    企业代理是内网资源，系统 DNS 可解析）。
///
/// 注入只发生在生成给内核的运行时配置上，订阅源文件保持原样。
enum CorpProxyInjector {
    /// 注入节点名带内部前缀，避免与用户节点重名。
    static let proxyName = "clashbarx-corp-forward-proxy"

    enum InjectorError: Error, LocalizedError {
        case invalidDocument
        case invalidProxies
        case invalidProviders

        var errorDescription: String? {
            switch self {
            case .invalidDocument:
                "Configuration is not a valid YAML mapping"
            case .invalidProxies:
                "proxies section is not a valid list"
            case .invalidProviders:
                "proxy-providers section is not a valid list"
            }
        }
    }

    /// 配置是否具备注入对象（存在 proxies 或 proxy-providers 任一节）。
    static func needsInjection(configYAML: String) -> Bool {
        guard let document = try? Yams.compose(yaml: configYAML), document.mapping != nil else {
            return false
        }
        return document["proxies"]?.sequence != nil || document["proxy-providers"]?.mapping != nil
    }

    /// 注入并返回新配置文本；无 proxies 且无 proxy-providers 时返回 nil（调用方沿用原配置）。
    static func inject(configYAML: String, settings: CorpProxySettings) throws -> String? {
        guard var document = try Yams.compose(yaml: configYAML), document.mapping != nil else {
            throw InjectorError.invalidDocument
        }

        let injectedProvider = try injectProviders(&document, settings: settings)
        let injectedProxies = try injectStaticProxies(&document, settings: settings)
        guard injectedProvider || injectedProxies else { return nil }

        try appendCorpProxyNode(&document, settings: settings)
        injectCorpDnsPolicy(&document, settings: settings)
        return try Yams.serialize(node: document)
    }

    // MARK: - Static proxies

    private static func injectStaticProxies(_ document: inout Node, settings: CorpProxySettings) throws -> Bool {
        guard let proxies = document["proxies"] else { return false }
        guard let sequence = proxies.sequence else { throw InjectorError.invalidProxies }

        var nextSequence: [Node] = []
        for var item in sequence {
            if item.mapping != nil {
                // 产品语义：开关开启即全量接管——已有 dialer-proxy 也覆盖。
                item["dialer-proxy"] = scalar(Self.proxyName)
            }
            nextSequence.append(item)
        }
        document["proxies"] = Node(nextSequence)
        return !sequence.isEmpty
    }

    // MARK: - Proxy providers

    /// proxy-providers 的形态是 mapping（provider 名 → 配置），逐项注入。
    private static func injectProviders(_ document: inout Node, settings: CorpProxySettings) throws -> Bool {
        guard let providers = document["proxy-providers"] else { return false }
        guard let pairs = providers.mapping else { throw InjectorError.invalidProviders }

        var nextPairs: [(Node, Node)] = []
        for (name, var item) in pairs {
            if item.mapping != nil {
                // provider 自身的订阅拉取走企业代理（内网订阅自愈通道）。
                item["proxy"] = scalar(Self.proxyName)
                // provider 拉取的节点统一注入 dialer-proxy（mihomo override 官方支持）。
                var override = item["override"] ?? Node([(Node, Node)]())
                if override.mapping != nil {
                    override["dialer-proxy"] = scalar(Self.proxyName)
                    item["override"] = override
                }
            }
            nextPairs.append((name, item))
        }
        document["proxy-providers"] = Node(nextPairs)
        return !pairs.isEmpty
    }

    // MARK: - Corp proxy node

    private static func appendCorpProxyNode(_ document: inout Node, settings: CorpProxySettings) throws {
        // Node.sequence 是 Node.Sequence 包装结构，构造 Node 需要 [Node]。
        var sequence: [Node] = Array(document["proxies"]?.sequence ?? [])
        if document["proxies"]?.mapping != nil { throw InjectorError.invalidProxies }

        var corpNode = Node([(Node, Node)]())
        corpNode["name"] = scalar(Self.proxyName)
        corpNode["type"] = scalar("http")
        corpNode["server"] = scalar(settings.trimmedHost)
        corpNode["port"] = Node("\(settings.port)", Tag(.int))
        if settings.hasCredentials {
            corpNode["username"] = scalar(settings.username)
            corpNode["password"] = scalar(settings.password)
        }
        sequence.append(corpNode)
        document["proxies"] = Node(sequence)
    }

    // MARK: - Corp DNS policy

    /// 企业代理域名的 DNS 解析导向系统 DNS（内网 DNS 黑洞的企业代理域名解法，对齐 Windows
    /// CorpProxyInjector 注入④）：mihomo 解析前置代理域名走 dns 段的 proxy-server-nameserver
    /// 独立通道（不经过 nameserver-policy），内网用户的该配置常指向公网 DoH——公网不可达即
    /// mihomo 连不上企业代理，provider 拉取与节点连接全断。目标域名解析交给代理端
    /// （dialer-proxy 既有语义），前置代理域名交给系统 DNS。无 dns 节时内核本就用系统解析、
    /// 代理地址为 IP 时无解析环节，均跳过。
    private static func injectCorpDnsPolicy(_ document: inout Node, settings: CorpProxySettings) {
        let host = settings.trimmedHost
        guard isDnsName(host), let dnsNode = document["dns"], let dnsPairs = dnsNode.mapping else { return }

        var nextDns: [(Node, Node)] = []
        for (key, value) in dnsPairs {
            if key.string == "nameserver-policy" || key.string == "proxy-server-nameserver-policy" {
                nextDns.append((key, addSystemEntry(to: value, host: host)))
            } else {
                nextDns.append((key, value))
            }
        }
        if dnsPairs.first(where: { $0.0.string == "nameserver-policy" }) == nil {
            nextDns.append((scalar("nameserver-policy"), systemEntry(host: host)))
        }
        if dnsPairs.first(where: { $0.0.string == "proxy-server-nameserver-policy" }) == nil {
            nextDns.append((scalar("proxy-server-nameserver-policy"), systemEntry(host: host)))
        }
        document["dns"] = Node(nextDns)
    }

    private static func addSystemEntry(to policyNode: Node, host: String) -> Node {
        guard let pairs = policyNode.mapping else { return systemEntry(host: host) }
        var nextPairs: [(Node, Node)] = pairs.filter { $0.0.string != host }
        nextPairs.append((scalar(host), scalar("system")))
        return Node(nextPairs)
    }

    private static func systemEntry(host: String) -> Node {
        Node([(scalar(host), scalar("system"))])
    }

    /// 代理地址是否为域名（IP 形态无解析环节，跳过注入）。
    private static func isDnsName(_ host: String) -> Bool {
        var v4 = in_addr()
        var v6 = in6_addr()
        return host.withCString({ inet_pton(AF_INET, $0, &v4) != 1 })
            && host.withCString({ inet_pton(AF_INET6, $0, &v6) != 1 })
    }

    private static func scalar(_ value: String) -> Node {
        Node(value, Tag(.str))
    }
}

import Foundation

enum ProxyDelayHistory {
    static let limit = 5
}

struct ProxyGroupsResponse: Decodable, Equatable {
    let proxies: [String: ProxyGroup]
}

struct ProxyGroup: Decodable, Equatable {
    let name: String
    let type: String?
    let now: String?
    let all: [String]
    let testUrl: String?
    let timeout: Int?
    let icon: String?
    let hidden: Bool?
    /// v1.5 件L L1：自动组（fallback/url-test 等）经 PUT 固定后的值；固定值是手选证据。
    let fixed: String?
    let delayHistory: [Int]

    init(
        name: String,
        type: String? = nil,
        now: String? = nil,
        all: [String],
        testUrl: String? = nil,
        timeout: Int? = nil,
        icon: String? = nil,
        hidden: Bool? = nil,
        fixed: String? = nil,
        delayHistory: [Int] = [])
    {
        self.name = name
        self.type = type
        self.now = now
        self.all = all
        self.testUrl = testUrl.trimmedNonEmpty
        self.timeout = timeout.positiveOrNil
        self.icon = icon.trimmedNonEmpty
        self.hidden = hidden
        self.fixed = fixed.trimmedNonEmpty
        self.delayHistory = delayHistory
    }

    private enum CodingKeys: String, CodingKey {
        case name
        case type
        case now
        case all
        case testUrl
        case timeout
        case icon
        case hidden
        case fixed
        case history
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Unknown"
        self.type = try container.decodeIfPresent(String.self, forKey: .type)
        self.now = try container.decodeIfPresent(String.self, forKey: .now)
        self.all = try container.decodeIfPresent([String].self, forKey: .all) ?? []
        self.testUrl = try container.decodeIfPresent(String.self, forKey: .testUrl).trimmedNonEmpty
        self.timeout = container.decodeFlexibleInt(forKey: .timeout).positiveOrNil
        self.icon = try container.decodeIfPresent(String.self, forKey: .icon).trimmedNonEmpty
        self.hidden = try container.decodeIfPresent(Bool.self, forKey: .hidden)
        self.fixed = try container.decodeIfPresent(String.self, forKey: .fixed).trimmedNonEmpty
        self.delayHistory = container.decodeDelayHistory(forKey: .history)
    }
}

struct ConfigSnapshot: Codable, Equatable {
    struct TunConfig: Codable, Equatable {
        let enable: Bool?
        let stack: String?

        private enum CodingKeys: String, CodingKey {
            case enable
            case stack
        }

        init(enable: Bool?, stack: String?) {
            self.enable = enable
            self.stack = stack
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.enable = container.decodeFlexibleBool(forKey: .enable)
            self.stack = container.decodeFlexibleString(forKey: .stack)
        }
    }

    let allowLan: Bool?
    let mode: String?
    let logLevel: String?
    let ipv6: Bool?
    let tcpConcurrent: Bool?
    let port: Int?
    let socksPort: Int?
    let redirPort: Int?
    let tproxyPort: Int?
    let mixedPort: Int?
    let tun: TunConfig?
    let externalController: String?
    let externalUIURL: String?
    let externalUIName: String?

    var tunEnabled: Bool? {
        self.tun?.enable
    }

    private enum CodingKeys: String, CodingKey {
        case allowLan = "allow-lan"
        case mode
        case logLevel = "log-level"
        case ipv6
        case tcpConcurrent = "tcp-concurrent"
        case port
        case socksPort = "socks-port"
        case redirPort = "redir-port"
        case tproxyPort = "tproxy-port"
        case mixedPort = "mixed-port"
        case tun
        case externalController = "external-controller"
        case externalUIURL = "external-ui-url"
        case externalUIName = "external-ui-name"
    }
}

/// 生效出口节点的分组链：从入口组沿各组 `now` 下钻，返回途经的分组名（入口在前、终点组在后）。
/// `now` 落到叶节点（不再是分组）时其父组为终点；`now` 为空（LoadBalance 等无单选的组）时
/// 当前组即终点。入口由调用方决定（规则模式末条 MATCH/FINAL 目标、全局模式 GLOBAL）。
/// 链上组可能被隐藏，标记落点由视图取最深可见组。
enum ProxyActiveGroupResolver {
    static func activeGroupEntry(mode: CoreMode, ruleItems: [RuleItem]) -> String? {
        if mode == .global { return "GLOBAL" }
        return ruleItems.last { item in
            let normalized = item.type.trimmedOrEmpty.uppercased()
            return normalized == "MATCH" || normalized == "FINAL"
        }?.proxy
    }

    static func activeGroupChain(entry: String?, groups: [ProxyGroup]) -> [String] {
        guard let entry = entry.trimmedNonEmpty else { return [] }
        var chain: [String] = []
        var current = entry
        var seen = Set<String>()
        // 组引用成环（mihomo 加载配置即拒绝，此处纯防御）时宁可整链作废不画错标，
        // 与 proxySelectionChain 遇环 break 返回已收集链的口径不同属有意取舍。
        while seen.insert(current).inserted,
              let group = groups.first(where: { $0.name == current })
        {
            chain.append(current)
            guard let next = group.now.trimmedNonEmpty,
                  groups.contains(where: { $0.name == next }) else { return chain }
            current = next
        }
        return []
    }
}

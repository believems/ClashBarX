import Darwin
import Foundation

// v1.5 件L L2.3d（CORE_UPGRADE_SPEC 件L :341「纠偏取证」）：主核生效组独立核验。
// 每轮准入后、件E 手动检测、守护恢复及重载后，对主核生效组（锁定选项的受限分支）
// 独立核验：经受限产物的认证回环入口（只绑已受限业务组）向件E 使用的回显服务发
// 一次出口请求，飞行中轮询 /connections 把该请求关联到连接记录（入站名＝取证监听
// 名＋回显主机），实际回显与主核连接链相互印证——隔离探测不能证明主核生效，指定
// 组回显也不能证明真实 AI 域名命中该组。三态：一致／偏离／无法核实；不后台访问
// 三家 AI 页面；结果不落盘原始 IP（只保留国家结论）；凭据只发往本机回环监听。

// MARK: - 取证输入与结论

/// 取证输入（端口／分支／凭据／期望国家；来自运行产物 note 与会话凭据）。
struct RegionLockEvidenceRequest: Equatable, Sendable {
    let port: Int
    let branch: String
    let username: String
    let password: String
    let expectedCountry: String
}

/// 取证三态判定（不含原始 IP、探测凭据与跳转地址；国家大写归一）。
enum RegionLockEvidenceVerdict: Equatable, Sendable {
    /// 一致：实测国家＝期望且链经受限分支。
    case consistent(country: String)
    /// 偏离：实测国家≠期望且链经受限分支（leafNodeName＝叶先链首位的叶子节点）。
    case deviated(country: String, leafNodeName: String?, chains: [String])
    /// 无法核实（回显服务异常档）：记「未知」——不把一次回显服务异常说成整组全挂（:328），
    /// 不改准入、不动相位。
    case echoUnknown(reason: String)
    /// 无法核实（保护入口未按预期生效档）：监听不可达／凭据被拒／链不符／关联不到
    /// （:343 与 §0.6 A6「重载 204 但监听未生效」）。
    case protectionUnconfirmed(reason: String)
}

/// 取证结论（回填状态机的事件载荷）：除判定外携带取证对象指纹（分支／端口／期望
/// 国家）与偏离节点身份，供状态机作过期作废比对与撤销处置。
struct RegionLockEvidenceOutcome: Equatable, Sendable {
    let verdict: RegionLockEvidenceVerdict
    /// 取证针对的受限分支（与当前运行产物 note 比对，不符即过期作废）。
    let branch: String
    /// 取证针对的监听端口（同上比对）。
    let port: Int
    /// 取证时的期望国家（与当前策略比对，不符即过期作废）。
    let expectedCountry: String
    /// 偏离节点的不可逆本地身份（偏离且叶子可按目录定位时非 nil；nil＝无法定位节点）。
    let identity: String?
}

// MARK: - 取证执行器

/// 取证执行器（值语义，注入取数器与 /connections 取数闭包）：一轮取证＝回显请求
/// ＋飞行中连接链关联。回显走件E 既有回显服务（主源→回退源），关联不到时补一轮
/// （快照可能错过短命连接）；关联到的链须包含受限分支（叶先链）。
struct RegionLockEvidenceVerifier: Sendable {
    let fetcher: any ExitRegionFetching
    let connections: @Sendable () async throws -> ConnectionRoutesSnapshot
    let requestTimeout: TimeInterval
    let pollInterval: TimeInterval

    init(
        fetcher: any ExitRegionFetching,
        connections: @escaping @Sendable () async throws -> ConnectionRoutesSnapshot,
        requestTimeout: TimeInterval = 8,
        pollInterval: TimeInterval = 0.12)
    {
        self.fetcher = fetcher
        self.connections = connections
        self.requestTimeout = requestTimeout
        self.pollInterval = pollInterval
    }

    /// 取数器（件E 传输层同款）：会话代理指向本机取证监听并预置认证应答；凭据只发往
    /// 127.0.0.1 取证监听（Proxy-Authorization 为逐跳头，不进入隧道到达目标站点）。
    static func makeFetcher(
        port: Int, credential: RegionProbeCredential, requestTimeout: TimeInterval) -> any ExitRegionFetching
    {
        let configuration = URLSessionFactory.makeEphemeralConfiguration(options: .init(
            timeoutIntervalForRequest: requestTimeout,
            timeoutIntervalForResource: requestTimeout * 2,
            httpMaximumConnectionsPerHost: 2))
        configuration.connectionProxyDictionary = [
            kCFNetworkProxiesHTTPEnable: true,
            kCFNetworkProxiesHTTPProxy: "127.0.0.1",
            kCFNetworkProxiesHTTPPort: port,
            kCFNetworkProxiesHTTPSEnable: true,
            kCFNetworkProxiesHTTPSProxy: "127.0.0.1",
            kCFNetworkProxiesHTTPSPort: port,
            kCFProxyUsernameKey: credential.username,
            kCFProxyPasswordKey: credential.password,
        ]
        return URLSessionExitRegionFetcher(
            configuration: configuration,
            proxyAuthentication: ExitRegionProxyAuthentication(
                host: "127.0.0.1",
                port: port,
                username: credential.username,
                password: credential.password))
    }

    func verify(request: RegionLockEvidenceRequest) async -> RegionLockEvidenceVerdict {
        // 主源（件E 主回显）；回显失败（服务异常档）再走回退源（件E 回退回显）。成功的
        // 源记录在案：补抓连接的重试复用同一源（主源服务异常时重试回打主源会把「漏抓」
        // 误判成回显再次失败 → 保护未确认）。
        var round = await self.probeRound(
            request: request, urlString: ExitRegionCheckConfig.primaryIPURLString, isFallback: false)
        var echoURLString = ExitRegionCheckConfig.primaryIPURLString
        var echoIsFallback = false
        if round.outcome.isServiceFailure {
            echoURLString = ExitRegionCheckConfig.fallbackIPURLString
            echoIsFallback = true
            round = await self.probeRound(request: request, urlString: echoURLString, isFallback: echoIsFallback)
        }
        switch round.outcome {
        case let .success(country):
            var chains = round.chains
            if chains.isEmpty {
                // 关联不到时补一轮（回显已成功——监听与凭据已被证实有效，缺失只是快照
                // 时机问题）；仍取不到才判保护未确认。
                let retry = await self.probeRound(
                    request: request, urlString: echoURLString, isFallback: echoIsFallback)
                if case .success = retry.outcome { chains = retry.chains }
            }
            guard !chains.isEmpty else {
                return .protectionUnconfirmed(reason: Self.noCorrelationReason)
            }
            guard let chain = chains.first(where: { $0.contains(request.branch) }) else {
                return .protectionUnconfirmed(reason: Self.chainMismatchReason)
            }
            let normalized = country.uppercased()
            if normalized == request.expectedCountry.uppercased() {
                return .consistent(country: normalized)
            }
            return .deviated(country: normalized, leafNodeName: chain.first, chains: chain)
        case let .listenerUnreachable(reason):
            return .protectionUnconfirmed(reason: reason)
        case let .credentialsRejected(statusCode):
            return .protectionUnconfirmed(reason: "credentials rejected (\(statusCode))")
        case let .serviceFailure(reason):
            return .echoUnknown(reason: reason)
        }
    }

    // MARK: 一轮取证（回显＋关联）

    /// 回显请求结果（取数器释义）。
    private enum EchoOutcome: Sendable {
        case success(country: String)
        case listenerUnreachable(reason: String)
        case credentialsRejected(statusCode: Int)
        case serviceFailure(reason: String)

        var isServiceFailure: Bool {
            if case .serviceFailure = self { return true }
            return false
        }
    }

    /// 一轮：回显请求与 /connections 轮询并发（Q4 实测：短命请求在结束后查不到
    /// chains，飞行中保持期间才可见）；回显收尾即取消轮询。
    private func probeRound(
        request: RegionLockEvidenceRequest, urlString: String, isFallback: Bool) async
        -> (outcome: EchoOutcome, chains: [[String]])
    {
        let box = RegionLockEvidenceChainBox()
        let host = URL(string: urlString)?.host ?? ""
        let outcome: EchoOutcome = await withTaskGroup(of: EchoOutcome?.self) { group in
            group.addTask {
                await self.fetchEcho(request: request, urlString: urlString, isFallback: isFallback)
            }
            group.addTask {
                await self.pollConnections(box: box, host: host)
                return nil
            }
            var result: EchoOutcome?
            while let completed = await group.next() {
                if let completed {
                    result = completed
                    group.cancelAll()
                }
            }
            return result ?? .serviceFailure(reason: "no echo result")
        }
        let chains = await box.collected()
        return (outcome: outcome, chains: chains)
    }

    /// 飞行中轮询 /connections：按入站名（取证监听名）＋回显主机关联本次请求的连接
    /// 记录（件O 关联口径的连接记录形态：源端口不可得——URLSession 不暴露本端端口，
    /// 入站名对该监听单射，主机为辅助键；内核内部流量不参与）。
    private func pollConnections(box: RegionLockEvidenceChainBox, host: String) async {
        while !Task.isCancelled {
            if let snapshot = try? await self.connections() {
                let matched = snapshot.connections
                    .filter { Self.matches(route: $0, host: host) }
                    .map(\.chains)
                if !matched.isEmpty {
                    await box.record(matched)
                }
            }
            try? await Task.sleep(for: .seconds(self.pollInterval))
        }
    }

    /// 关联判定（纯函数）：入站名＝取证监听名（对该监听单射——只有取数会话知道凭据）
    /// 且非内核内部流量；辅助键＝回显主机或其嗅探主机。IP 字面量目标 mihomo 不记
    /// host（实测空串、目标在 destinationIP）——host 为空时按目标 IP 兜底关联。
    /// fake-ip 场景：destinationIP 为虚拟地址、host／sniffHost 为域名——域名在则按域名
    /// 关联（fake-ip 反解依赖嗅探）；域名与嗅探均缺失时关联失败，按「关联不到」走
    /// 保护未确认——宁可误报也不放过未经证实的路径（保守安全侧）。
    static func matches(route: ConnectionRoutesSnapshot.Route, host: String) -> Bool {
        guard route.type != "Inner",
              let metadata = route.metadata,
              metadata.inboundName == RegionRestrictedConfigBuilder.verificationListenerName
        else { return false }
        let recordedHost = metadata.host.trimmedNonEmpty ?? metadata.sniffHost.trimmedNonEmpty
        if let recordedHost {
            return recordedHost.caseInsensitiveCompare(host) == .orderedSame
        }
        let destination = metadata.destinationIP.trimmedNonEmpty
        return destination?.caseInsensitiveCompare(host) == .orderedSame
    }

    // MARK: 回显请求

    private func fetchEcho(
        request: RegionLockEvidenceRequest, urlString: String, isFallback: Bool) async -> EchoOutcome
    {
        guard let url = URL(string: urlString) else {
            return .serviceFailure(reason: "invalid echo URL")
        }
        var urlRequest = URLRequest(url: url)
        urlRequest.timeoutInterval = self.requestTimeout
        urlRequest.cachePolicy = .reloadIgnoringLocalCacheData
        if let header = RegionProbeCredential(
            username: request.username, password: request.password).proxyAuthorizationHeader
        {
            urlRequest.setValue(header, forHTTPHeaderField: "Proxy-Authorization")
        }
        do {
            let response = try await self.fetcher.fetch(
                urlRequest, redirectLimit: ExitRegionCheckConfig.redirectLimit)
            // 407／403：本机取证监听拒绝凭据——主核上的保护入口未按预期生效（A6）。
            if response.statusCode == 407 || response.statusCode == 403 {
                return .credentialsRejected(statusCode: response.statusCode)
            }
            guard response.statusCode == 200 else {
                return .serviceFailure(reason: "echo HTTP \(response.statusCode)")
            }
            guard let country = isFallback
                ? Self.parseFallbackCountry(response.body)
                : Self.parsePrimaryCountry(response.body)
            else { return .serviceFailure(reason: "unparseable echo payload") }
            return .success(country: country)
        } catch let error as ExitRegionFetchError {
            return .serviceFailure(
                reason: error == .redirectLimitExceeded || error == .insecureRedirect
                    ? "echo redirect anomaly" : "echo invalid response")
        } catch let error as URLError {
            // 取数器始终经本机代理：连不上主机＝取证监听不可达（A6 重载未生效／端口被占）。
            if error.code == .cannotConnectToHost || error.code == .cannotFindHost {
                return .listenerUnreachable(reason: "verification listener unreachable")
            }
            return .serviceFailure(reason: "echo \(error.code.rawValue)")
        } catch {
            return .serviceFailure(reason: "echo failed")
        }
    }

    /// 件E 主源（ip-api JSON）国家码释义：status=success 且两位国家码（与件E 同形，不
    /// 落盘原始 IP——IP 只经回显响应往返，不进入结论）。
    static func parsePrimaryCountry(_ body: Data) -> String? {
        struct Payload: Decodable {
            let status: String?
            let countryCode: String?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: body),
              payload.status == "success",
              let code = payload.countryCode?.uppercased(),
              code.count == 2
        else { return nil }
        return code
    }

    /// 件E 回退源（ipinfo JSON）国家码释义。
    static func parseFallbackCountry(_ body: Data) -> String? {
        struct Payload: Decodable {
            let country: String?
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: body),
              let code = payload.country?.uppercased(),
              code.count == 2
        else { return nil }
        return code
    }

    private static let noCorrelationReason = "no correlated connection"
    private static let chainMismatchReason = "chain does not pass the restricted branch"
}

/// 飞行中关联到的连接链收集（actor：轮询子任务并发写入，取整轮结果时读取）。
private actor RegionLockEvidenceChainBox {
    private var stored: [[String]] = []

    func record(_ chains: [[String]]) {
        self.stored.append(contentsOf: chains)
    }

    func collected() -> [[String]] {
        self.stored
    }
}

// MARK: - 端口窗口与分配

/// v1.5 件L L2.3d：取证监听端口规划（纯逻辑）。窗口取独立段 17890-17899：避开探测
/// 实例 17920-18431 与集成测试 18500-18799；主核生产端口（mixed／外部控制器等）由
/// 分配时的避让集合排除（取自待合成产物的原始内容与当前控制器）。
enum RegionLockEvidencePortPlanner {
    static let window = RegionProbePortWindow(base: 17890, size: 10)

    /// 分配（纯函数）：窗口内从基址起首个「未占用且预检可绑定」的端口；全段不可用
    /// 返回 nil（产物不带取证入口，取证不可执行）。
    static func allocate(taken: Set<Int>, isLocallyAvailable: (Int) -> Bool) -> Int? {
        var port = Self.window.base
        while port < Self.window.upperBound {
            if !taken.contains(port), isLocallyAvailable(port) { return port }
            port += 1
        }
        return nil
    }

    /// 运行配置生产端口集合（纯函数）：port／socks-port／mixed-port／redir-port／
    /// tproxy-port、listeners[].port 与 external-controller 尾部端口。
    static func productionPorts(yaml: String) -> Set<Int> {
        guard let root = RegionProviderContentLoader.parse(yaml) else { return [] }
        var ports: Set<Int> = []
        for key in ["port", "socks-port", "mixed-port", "redir-port", "tproxy-port"] {
            if let value = root[key] as? Int { ports.insert(value) }
        }
        for entry in root["listeners"] as? [[String: Any]] ?? [] {
            if let value = entry["port"] as? Int { ports.insert(value) }
        }
        if let controller = root["external-controller"] as? String,
           let value = controller.split(separator: ":").last.flatMap({ Int($0) })
        {
            ports.insert(value)
        }
        return ports
    }
}

/// 端口可绑定预检（bind＋close，仅 127.0.0.1）：占用证明的近似——SO_REUSEADDR 容忍
/// TIME_WAIT 残留、活跃监听仍会占用。预检与内核实际绑定之间存在竞态窗口（预检后、
/// 内核加载前他进程占位）：兜底由取证承载——监听被占或凭据被拒即 listenerUnreachable
/// ／credentialsRejected → 保护未确认（:343／A6：接口 204 不代表监听可用）。
enum RegionLockEvidencePortProbe {
    static func isLocallyBindable(_ port: Int) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = UInt16(port).bigEndian
        address.sin_addr.s_addr = in_addr_t(INADDR_LOOPBACK).bigEndian
        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return bound == 0
    }
}

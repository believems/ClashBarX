import Foundation

// v1.5 提供者缓存补齐（PROVIDER_CACHE_PARSING_SPEC）：把链接形态／整段 base64 形态的
// 提供者缓存解码为内核可加载的完整节点定义。口径对齐 mihomo v1.19.36 的
// common/convert（ConvertsV2Ray／handleVShareLink）与 go1.22.12 net/url、encoding/base64
// 的可观察行为；纯逻辑、无 I/O、无网络。与内核的三处有意差异（设计稿 §2.7）：
// 名字为空的行跳过（内核保留空名节点）；不生成随机 User-Agent；无效 UTF-8 的行／
// URL 分量按解析失败跳过（内核按原始字节解析可能保留节点——后果有界，见 §2.7）。

/// 解码阈值单一来源（设计稿 §2.6）：文件与解码后文本上限对两条路径共有（安全兜底，
/// 与内核提供者字段 size-limit 无派生关系）；行数与单行长度只约束链接解码路径，
/// 规范 YAML 路径不受这两项约束。测试可按字段注入。
struct RegionProviderDecodeLimits {
    var fileByteLimit: Int = 16 * 1024 * 1024
    var decodedTextByteLimit: Int = 16 * 1024 * 1024
    var lineCountLimit: Int = 20000
    var lineLengthLimit: Int = 64 * 1024

    static let standard = RegionProviderDecodeLimits()
}

/// 解码结果：节点列表按识别顺序；recognizedCounts 按归一 type 计数；
/// sawLinkLine＝至少一行（整段 base64 解码后）含 "://"，供上层区分
/// 「非规范形态未识别出节点」与「读取或解析失败」。
struct RegionProviderLinkDecodeResult {
    let nodes: [[String: Any]]
    let recognizedCounts: [String: Int]
    let skippedLineCount: Int
    let isBase64Wrapped: Bool
    let sawLinkLine: Bool
    let decodedTextExceedsLimit: Bool
}

enum RegionProviderLinkDecoder {
    /// 第一阶段识别的 scheme（小写后查表；`+realm` 变体归于 hysteria2）。
    private static let knownSchemes: Set<String> = [
        "ss", "vmess", "vless", "trojan",
        "hysteria2", "hy2", "hysteria2+realm", "hy2+realm",
    ]

    static func decode(
        _ text: String, limits: RegionProviderDecodeLimits = .standard) -> RegionProviderLinkDecodeResult
    {
        var data = Array(text.utf8)
        var isBase64Wrapped = false
        if let decoded = GoBase64.tryDecodeBase64Standard(data), decoded != data {
            data = decoded
            isBase64Wrapped = true
        }
        if data.count > limits.decodedTextByteLimit {
            return RegionProviderLinkDecodeResult(
                nodes: [],
                recognizedCounts: [:],
                skippedLineCount: 0,
                isBase64Wrapped: isBase64Wrapped,
                sawLinkLine: false,
                decodedTextExceedsLimit: true)
        }

        let rawLines = data.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        var nodes: [[String: Any]] = []
        var recognizedCounts: [String: Int] = [:]
        var skippedLineCount = 0
        var sawLinkLine = false
        let names = UniqueNameTracker()

        for rawLine in rawLines.prefix(limits.lineCountLimit) {
            guard let line = String(bytes: rawLine, encoding: .utf8).map(Self.trimRight) else {
                skippedLineCount += 1
                continue
            }
            if line.isEmpty { continue }
            if line.utf8.count > limits.lineLengthLimit {
                skippedLineCount += 1
                continue
            }
            let (scheme, body, found) = Self.cutScheme(line)
            guard found else {
                skippedLineCount += 1
                continue
            }
            sawLinkLine = true
            guard Self.knownSchemes.contains(scheme) else {
                skippedLineCount += 1
                continue
            }
            let node: [String: Any]? = switch scheme {
            case "ss":
                Self.parseSS(line: line, names: names)
            case "vmess":
                Self.parseVMess(line: line, body: body, names: names)
            case "vless":
                Self.parseVLess(line: line, names: names)
            case "trojan":
                Self.parseTrojan(line: line, names: names)
            default:
                Self.parseHysteria2(line: line, realmMode: scheme.hasSuffix("+realm"), names: names)
            }
            guard let node, let nodeName = node["name"] as? String, !nodeName.isEmpty else {
                skippedLineCount += 1
                continue
            }
            nodes.append(node)
            recognizedCounts[node["type"] as? String ?? scheme, default: 0] += 1
        }
        if rawLines.count > limits.lineCountLimit {
            skippedLineCount += rawLines.count - limits.lineCountLimit
        }

        return RegionProviderLinkDecodeResult(
            nodes: nodes,
            recognizedCounts: recognizedCounts,
            skippedLineCount: skippedLineCount,
            isBase64Wrapped: isBase64Wrapped,
            sawLinkLine: sawLinkLine,
            decodedTextExceedsLimit: false)
    }

    // MARK: - scheme 分派辅助

    private static func cutScheme(_ line: String) -> (scheme: String, body: String, found: Bool) {
        guard let range = line.range(of: "://") else { return ("", "", false) }
        return (
            String(line[..<range.lowerBound]).lowercased(),
            String(line[range.upperBound...]),
            true)
    }

    /// 去掉尾部空格与 \r（内核 TrimRight(line, " \r")）。
    private static func trimRight(_ line: String) -> String {
        var result = Substring(line)
        while let last = result.last, last == " " || last == "\r" {
            result = result.dropLast()
        }
        return String(result)
    }

    /// 数值字段归一为整数（设计稿 §2.2）：端口、alterId 等；可归一才归一，否则保留原值。
    static func normalizedNumeric(_ raw: Any?) -> Any {
        guard let raw else { return NSNull() }
        if let int = raw as? Int { return int }
        if let string = raw as? String, let int = Int(string) { return int }
        return raw
    }

    private static func goParseBool(_ value: String) -> Bool? {
        switch value {
        case "1", "t", "T", "true", "TRUE", "True":
            true
        case "0", "f", "F", "false", "FALSE", "False":
            false
        default:
            nil
        }
    }

    /// 重名规则（内核 uniqueName）：首次原样；再次依次加 -01、-02。
    private final class UniqueNameTracker {
        private var counters: [String: Int] = [:]

        func unique(_ name: String) -> String {
            if var index = self.counters[name] {
                index += 1
                self.counters[name] = index
                return String(format: "%@-%02d", name, index)
            }
            self.counters[name] = 0
            return name
        }
    }
}

// MARK: - 各 scheme 链接解析（内核 converter 逐分支口径）

extension RegionProviderLinkDecoder {
    // MARK: - ss（含旧式整体 base64）

    private static func parseSS(line: String, names: UniqueNameTracker) -> [String: Any]? {
        guard var url = GoURL.parse(line) else { return nil }
        let name = names.unique(url.fragment)
        if url.port.isEmpty {
            guard let decoded = GoBase64.tryDecodeBase64StdOrURL(Array(url.host.utf8)),
                  let decodedText = String(bytes: decoded, encoding: .utf8),
                  let reparsed = GoURL.parse("ss://" + decodedText)
            else { return nil }
            url = reparsed
        }

        let cipherRaw = url.user?.username ?? ""
        var cipher = cipherRaw
        var password = ""
        if let existing = url.user?.password {
            password = existing
        } else {
            var decoded = GoBase64.decodeRawURLEncoding(Array(cipherRaw.utf8))
            if decoded == nil {
                decoded = GoBase64.decodeStdEncoding(Array(cipherRaw.utf8))
            }
            let text = decoded.flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
            let cut = Self.cutFirst(text, ":")
            guard cut.found else { return nil }
            cipher = cut.head
            password = cut.tail
            if !Self.verifySSMethod(cipher, password) {
                // 回退 RawStd 解码；回退后仍解不出「cipher:password」的行按跳过计数
                // （内核转换器保留空凭据节点，但该节点在提供者装载层必然初始化失败；
                // 稿口径：不能确定的变体一律跳过、不猜——回退解出非空凭据的仍保留）。
                let fallback = GoBase64.decodeRawStdEncoding(Array(cipherRaw.utf8))
                let fallbackText = fallback.flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
                let fallbackCut = Self.cutFirst(fallbackText, ":")
                guard fallbackCut.found, !fallbackCut.head.isEmpty, !fallbackCut.tail.isEmpty else {
                    return nil
                }
                cipher = fallbackCut.head
                password = fallbackCut.tail
            }
        }

        var node: [String: Any] = [
            "name": name,
            "type": "ss",
            "server": url.hostname,
            "port": Self.normalizedNumeric(url.port),
            "cipher": cipher,
            "password": password,
            "udp": true,
        ]
        let query = url.query()
        if query.get("udp-over-tcp") == "true" || query.get("uot") == "1" {
            node["udp-over-tcp"] = true
        }
        if let (plugin, opts) = Self.ssPluginFields(query: query) {
            node["plugin"] = plugin
            node["plugin-opts"] = opts
        }
        return node
    }

    /// SIP003 插件参数（内核口径：plugin 值按 ; 切开重组为查询串；obfs 与
    /// v2ray-plugin 两族；v2ray-plugin 的 mode／host 有 obfs／obfs-host 回退）。
    private static func ssPluginFields(query: GoQueryValues) -> (plugin: String, opts: [String: Any])? {
        let plugin = query.get("plugin")
        guard plugin.contains(";") else { return nil }
        let pluginInfo = GoURL.parseQueryValues(
            "pluginName=" + plugin.replacingOccurrences(of: ";", with: "&"))
        let pluginName = pluginInfo.get("pluginName")
        if pluginName.contains("obfs") {
            return (
                "obfs",
                [
                    "mode": pluginInfo.get("obfs"),
                    "host": pluginInfo.get("obfs-host"),
                ])
        }
        guard pluginName.contains("v2ray-plugin") else { return nil }
        var mode = pluginInfo.get("mode")
        if mode.isEmpty {
            mode = pluginInfo.get("obfs")
        }
        var host = pluginInfo.get("host")
        if host.isEmpty {
            host = pluginInfo.get("obfs-host")
        }
        return (
            "v2ray-plugin",
            [
                "mode": mode,
                "host": host,
                "path": pluginInfo.get("path"),
                "tls": plugin.contains("tls"),
            ])
    }

    /// 内核 VerifyMethod（sing-shadowsocks FetchMethod）的可加载方法表（大小写敏感，
    /// 带非空口令；2022 系列的口令格式校验此处从简——失败只影响回退分支，节点仍保留）。
    private static let ssMethods: Set<String> = [
        "aes-128-gcm", "aes-192-gcm", "aes-256-gcm",
        "chacha20-ietf-poly1305", "xchacha20-ietf-poly1305", "xchacha20-poly1305",
        "aegis-128l", "aegis-256",
        "2022-blake3-aes-128-gcm", "2022-blake3-aes-256-gcm", "2022-blake3-chacha20-poly1305",
        "2022-blake3-aes-128-ccm", "2022-blake3-aes-256-ccm",
        "none", "plain",
    ]

    private static func verifySSMethod(_ cipher: String, _ password: String) -> Bool {
        guard self.ssMethods.contains(cipher) else { return false }
        if cipher == "none" || cipher == "plain" { return true }
        return !password.isEmpty
    }

    // MARK: - vmess（v2rayN base64 JSON 与 Xray AEAD 两种形态）

    private static func parseVMess(
        line: String, body: String, names: UniqueNameTracker) -> [String: Any]?
    {
        if let decoded = GoBase64.tryDecodeBase64Standard(Array(body.utf8)) {
            return self.parseVMessV2RayN(decoded: decoded, names: names)
        }
        // Xray VMessAEAD 形态：与 vless 共用链接解析，另补 alterId 与 cipher。
        guard let url = GoURL.parse(line) else { return nil }
        let query = url.query()
        guard var node = Self.handleVShareLink(url: url, type: "vmess", names: names) else { return nil }
        node["alterId"] = 0
        node["cipher"] = "auto"
        if let encryption = query.nonEmpty("encryption") {
            node["cipher"] = encryption
        }
        return node
    }

    private static func parseVMessV2RayN(
        decoded: [UInt8], names: UniqueNameTracker) -> [String: Any]?
    {
        guard let object = (try? JSONSerialization.jsonObject(with: Data(decoded))),
              let values = object as? [String: Any],
              let ps = values["ps"] as? String else { return nil }
        let name = names.unique(ps)

        var node: [String: Any] = [
            "name": name,
            "type": "vmess",
            "server": values["add"] ?? NSNull(),
            "port": Self.normalizedNumeric(values["port"]),
            "uuid": values["id"] ?? NSNull(),
        ]
        if let aid = values["aid"] {
            node["alterId"] = Self.normalizedNumeric(aid)
        } else {
            node["alterId"] = 0
        }
        node["udp"] = true
        node["xudp"] = true
        node["tls"] = false
        node["skip-cert-verify"] = false
        node["cipher"] = "auto"
        if let cipher = values["scy"] as? String, !cipher.isEmpty {
            node["cipher"] = cipher
        }
        if let sni = values["sni"] as? String, !sni.isEmpty {
            node["servername"] = sni
        }

        var network = ""
        if let net = values["net"] as? String {
            network = net.lowercased()
            if (values["type"] as? String) == "http" {
                network = "http"
            } else if network == "http" {
                network = "h2"
            }
            node["network"] = network
        }
        if let tls = values["tls"] as? String {
            if tls.lowercased().hasSuffix("tls") {
                node["tls"] = true
            }
            if let alpn = values["alpn"] as? String {
                // 内核口径：alpn 为字符串时无条件 Split（空串得 [""]）。
                node["alpn"] = alpn.components(separatedBy: ",")
            }
        }

        if let (key, opts) = Self.vmessTransportOpts(values: values, network: network) {
            node[key] = opts
            if network == "httpupgrade" {
                node["network"] = "ws"
            }
        }
        return node
    }

    /// v2rayN 传输层参数（内核口径：http 的 path／Host 为数组；h2 的 path 为字符串；
    /// ws／httpupgrade 的 path 查询串内解析 ed／eh；grpc 取 path 作服务名）。
    private static func vmessTransportOpts(
        values: [String: Any], network: String) -> (key: String, opts: [String: Any])?
    {
        let host = { (values["host"] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        let path = { (values["path"] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        switch network {
        case "http":
            var headers: [String: Any] = [:]
            if let host = host() {
                headers["Host"] = [host]
            }
            var httpOpts: [String: Any] = ["path": ["/"]]
            if let path = path() {
                httpOpts["path"] = [path]
            }
            httpOpts["headers"] = headers
            return ("http-opts", httpOpts)
        case "h2":
            var h2Opts: [String: Any] = ["path": "/"]
            if let path = path() {
                h2Opts["path"] = path
            }
            if let host = host() {
                h2Opts["host"] = [host]
            }
            return ("h2-opts", h2Opts)
        case "ws", "httpupgrade":
            var headers: [String: Any] = [:]
            var wsOpts: [String: Any] = ["path": "/"]
            if network == "httpupgrade" {
                wsOpts["v2ray-http-upgrade"] = true
            }
            if let host = host() {
                headers["Host"] = host
            }
            if let path = path() {
                wsOpts["path"] = Self.vmessWSEarlyDataPathRewrite(
                    path: path, network: network, wsOpts: &wsOpts)
            }
            wsOpts["headers"] = headers
            return ("ws-opts", wsOpts)
        case "grpc":
            return ("grpc-opts", ["grpc-service-name": values["path"] ?? NSNull()])
        default:
            return nil
        }
    }

    /// v2rayN ws/httpupgrade 的 path 查询串：解析 ed／eh；ed 删除后回写 path
    /// （内核经 url.String() 重组；此处保留其余原始参数串，不按键重排序）。
    private static func vmessWSEarlyDataPathRewrite(
        path: String, network: String, wsOpts: inout [String: Any]) -> String
    {
        var rewritten = path
        guard let pathURL = GoURL.parse(path) else { return rewritten }
        let query = pathURL.query()
        if let earlyData = query.nonEmpty("ed") {
            // ed 非整数：忽略、不报错（内核口径）。
            if let maxEarlyData = Int(earlyData) {
                switch network {
                case "ws":
                    wsOpts["max-early-data"] = maxEarlyData
                    wsOpts["early-data-header-name"] = "Sec-WebSocket-Protocol"
                case "httpupgrade":
                    wsOpts["v2ray-http-upgrade-fast-open"] = true
                default:
                    break
                }
                let kept = pathURL.rawQuery
                    .split(separator: "&", omittingEmptySubsequences: false)
                    .filter { Self.queryKey(of: String($0)) != "ed" }
                rewritten = kept.isEmpty
                    ? pathURL.escapedPath()
                    : pathURL.escapedPath() + "?" + kept.joined(separator: "&")
            }
        }
        if let earlyDataHeader = query.nonEmpty("eh") {
            wsOpts["early-data-header-name"] = earlyDataHeader
        }
        return rewritten
    }

    private static func queryKey(of chunk: String) -> String {
        let (key, _, _) = Self.cutFirst(chunk, "=")
        return GoURL.queryUnescape(key) ?? key
    }

    // MARK: - vless

    private static func parseVLess(line: String, names: UniqueNameTracker) -> [String: Any]? {
        guard var url = GoURL.parse(line) else { return nil }
        // 主机部分先整体尝试 base64 解码，成功则以解码结果替换后再解析（内核仅 vless 有此步）。
        if let decodedHost = GoBase64.tryDecodeBase64Standard(Array(url.host.utf8)),
           let decodedText = String(bytes: decodedHost, encoding: .utf8)
        {
            url.replaceHost(decodedText)
        }
        let query = url.query()
        guard var node = Self.handleVShareLink(url: url, type: "vless", names: names) else { return nil }
        if let flow = query.nonEmpty("flow") {
            node["flow"] = flow.lowercased()
        }
        if let encryption = query.nonEmpty("encryption") {
            node["encryption"] = encryption
        }
        return node
    }

    // MARK: - trojan

    private static func parseTrojan(line: String, names: UniqueNameTracker) -> [String: Any]? {
        guard let url = GoURL.parse(line) else { return nil }
        let query = url.query()
        let name = names.unique(url.fragment)

        var node: [String: Any] = [
            "name": name,
            "type": "trojan",
            "server": url.hostname,
            "port": Self.normalizedNumeric(url.port),
            "password": url.user?.username ?? "",
            "udp": true,
            "skip-cert-verify": Self.goParseBool(query.get("allowInsecure")) ?? false,
        ]
        if let sni = query.nonEmpty("sni") {
            node["sni"] = sni
        }
        if let alpn = query.nonEmpty("alpn") {
            node["alpn"] = alpn.components(separatedBy: ",")
        }
        let network = query.get("type").lowercased()
        if !network.isEmpty {
            node["network"] = network
        }
        switch network {
        case "ws", "httpupgrade":
            var headers: [String: Any] = [:]
            if let host = query.nonEmpty("host") {
                headers["Host"] = host
            }
            var wsOpts: [String: Any] = ["path": query.get("path")]
            if network == "httpupgrade" {
                node["network"] = "ws"
                wsOpts["v2ray-http-upgrade"] = true
            }
            wsOpts["headers"] = headers
            node["ws-opts"] = wsOpts
        case "grpc":
            node["grpc-opts"] = ["grpc-service-name": query.get("serviceName")]
        default:
            break
        }
        let fingerprint = query.get("fp")
        node["client-fingerprint"] = fingerprint.isEmpty ? "chrome" : fingerprint
        if let pcs = query.nonEmpty("pcs") {
            node["fingerprint"] = pcs
        }
        return node
    }

    // MARK: - hysteria2（含 hy2 与 +realm 变体）

    private static func parseHysteria2(
        line: String, realmMode: Bool, names: UniqueNameTracker) -> [String: Any]?
    {
        let (hopLine, ports) = Self.splitHysteria2Ports(line)
        guard let url = GoURL.parse(hopLine) else { return nil }
        let query = url.query()
        let name = names.unique(url.fragment)

        var node: [String: Any] = [
            "name": name,
            "type": "hysteria2",
            "server": url.hostname,
            "port": Self.normalizedNumeric(url.port.isEmpty ? "443" : url.port),
        ]
        if !ports.isEmpty {
            node["ports"] = ports
        }
        node["obfs"] = query.get("obfs")
        node["obfs-password"] = query.get("obfs-password")
        node["sni"] = query.get("sni")
        node["skip-cert-verify"] = Self.goParseBool(query.get("insecure")) ?? false
        if let alpn = query.nonEmpty("alpn") {
            node["alpn"] = alpn.components(separatedBy: ",")
        }
        node["fingerprint"] = query.get("pinSHA256")
        node["down"] = query.get("down")
        node["up"] = query.get("up")

        if realmMode {
            let token = Self.pathUnescape(url.user?.goString() ?? "") ?? ""
            let realmID = Self.pathUnescape(String(url.escapedPath().dropFirst())) ?? ""
            var realmOpts: [String: Any] = [
                "enable": true,
                "server-url": "https://" + url.host,
            ]
            if !token.isEmpty {
                realmOpts["token"] = token
            }
            if !realmID.isEmpty {
                realmOpts["realm-id"] = realmID
            }
            let stunServers = query.values("stun")
            if !stunServers.isEmpty {
                realmOpts["stun-servers"] = stunServers
            }
            node["realm-opts"] = realmOpts
            if let auth = query.nonEmpty("auth") {
                node["password"] = auth
            }
        } else if let auth = url.user?.goString(), !auth.isEmpty {
            // userinfo 先经 User.String() 再转义回原文（内核口径，含 user:pass 整段）。
            guard let decoded = Self.pathUnescape(auth) else { return nil }
            node["password"] = decoded
        }
        return node
    }

    /// 端口跳跃段拆分（内核 splitHysteria2Ports：仅当端口段含 , 或 - 时拆出首个端口）。
    private static func splitHysteria2Ports(_ line: String) -> (line: String, ports: String) {
        guard let schemeRange = line.range(of: "://") else { return (line, "") }
        let head = String(line[..<schemeRange.upperBound])
        let rest = String(line[schemeRange.upperBound...])
        var authority = rest
        var tail = ""
        if let boundary = rest.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) {
            authority = String(rest[..<boundary])
            tail = String(rest[boundary...])
        }
        var userinfo = ""
        if let at = authority.lastIndex(of: "@") {
            userinfo = String(authority[...at])
            authority = String(authority[authority.index(after: at)...])
        }
        guard let colon = authority.lastIndex(of: ":") else { return (line, "") }
        if let lastBracket = authority.lastIndex(of: "]"), lastBracket > colon {
            return (line, "")
        }
        let host = String(authority[..<colon])
        let ports = String(authority[authority.index(after: colon)...])
        if !ports.contains(","), !ports.contains("-") {
            return (line, "")
        }
        var first = ports
        if let boundary = ports.firstIndex(where: { $0 == "," || $0 == "-" }) {
            first = String(ports[..<boundary])
        }
        if first.isEmpty {
            return (line, "")
        }
        return (head + userinfo + host + ":" + first + tail, ports)
    }

    private static func pathUnescape(_ text: String) -> String? {
        GoURL.pathUnescape(text)
    }

    // MARK: - vless／vmess-AEAD 共用链接解析（内核 handleVShareLink）

    private static func handleVShareLink(
        url: GoURL, type: String, names: UniqueNameTracker) -> [String: Any]?
    {
        let query = url.query()
        var node: [String: Any] = [:]
        // 先按 fragment 记名（内核在主机与端口校验之前调用 uniqueName）。
        node["name"] = names.unique(url.fragment)
        guard !url.hostname.isEmpty, !url.port.isEmpty else { return nil }
        node["type"] = type
        node["server"] = url.hostname
        node["port"] = Self.normalizedNumeric(url.port)
        node["uuid"] = url.user?.username ?? ""
        node["udp"] = true

        for (key, value) in Self.vShareTLSFields(query: query) {
            node[key] = value
        }
        if let sni = query.nonEmpty("sni") {
            node["servername"] = sni
        }
        if let realityOpts = Self.vShareRealityOpts(query: query) {
            node["reality-opts"] = realityOpts
        }
        switch query.get("packetEncoding") {
        case "none":
            break
        case "packet":
            node["packet-addr"] = true
        default:
            node["xudp"] = true
        }

        var network = query.get("type").lowercased()
        if network.isEmpty {
            network = "tcp"
        }
        let headerType = query.get("headerType").lowercased()
        if network == "tcp", headerType == "http" {
            network = "http"
        } else if network == "http" {
            network = "h2"
        }
        node["network"] = network
        guard let transport = Self.vShareTransportOpts(query: query, network: network) else {
            return nil
        }
        for (key, value) in transport {
            node[key] = value
        }
        return node
    }

    /// security=tls／reality 时的字段（fp 缺省 chrome；alpn 逗号拆分；pcs → fingerprint）。
    private static func vShareTLSFields(query: GoQueryValues) -> [String: Any] {
        let security = query.get("security").lowercased()
        guard security.hasSuffix("tls") || security == "reality" else { return [:] }
        var fields: [String: Any] = ["tls": true]
        let fingerprint = query.get("fp")
        fields["client-fingerprint"] = fingerprint.isEmpty ? "chrome" : fingerprint
        if let alpn = query.nonEmpty("alpn") {
            fields["alpn"] = alpn.components(separatedBy: ",")
        }
        if let pcs = query.nonEmpty("pcs") {
            fields["fingerprint"] = pcs
        }
        return fields
    }

    /// reality-opts（pbk 非空时写 public-key／short-id；support-x25519mlkem768 可解析
    /// 为布尔时写入）。
    private static func vShareRealityOpts(query: GoQueryValues) -> [String: Any]? {
        guard let publicKey = query.nonEmpty("pbk") else { return nil }
        var realityOpts: [String: Any] = [
            "public-key": publicKey,
            "short-id": query.get("sid"),
        ]
        if let support = query.nonEmpty("support-x25519mlkem768"),
           let enabled = Self.goParseBool(support)
        {
            realityOpts["support-x25519mlkem768"] = enabled
        }
        return realityOpts
    }

    /// 传输层字段（http／h2／ws／grpc／xhttp 五族，按内核 v.go 口径；ws 分支的 ed
    /// 非整数返回 nil＝整行跳过——内核口径；App 不生成随机 User-Agent，见文件头差异）。
    private static func vShareTransportOpts(
        query: GoQueryValues, network: String) -> [String: Any]?
    {
        switch network {
        case "tcp":
            return [:]
        case "http":
            var headers: [String: Any] = [:]
            if let host = query.nonEmpty("host") {
                headers["Host"] = [host]
            }
            var httpOpts: [String: Any] = ["path": ["/"]]
            if let method = query.nonEmpty("method") {
                httpOpts["method"] = method
            }
            if let path = query.nonEmpty("path") {
                httpOpts["path"] = [path]
            }
            httpOpts["headers"] = headers
            return ["http-opts": httpOpts]
        case "h2":
            var h2Opts: [String: Any] = ["path": "/"]
            if let path = query.nonEmpty("path") {
                h2Opts["path"] = path
            }
            if let host = query.nonEmpty("host") {
                h2Opts["host"] = [host]
            }
            return ["h2-opts": h2Opts]
        case "ws", "httpupgrade":
            return self.vShareWSOpts(query: query, network: network)
        case "grpc":
            return ["grpc-opts": ["grpc-service-name": query.get("serviceName")]]
        case "xhttp":
            return ["network": "xhttp", "xhttp-opts": self.vShareXHTTPOpts(query: query)]
        default:
            return [:]
        }
    }

    /// ws／httpupgrade 的 ws-opts（Host 恒写、可为空串；ed 非整数返回 nil＝整行
    /// 跳过，内核口径；eh 覆盖 ed 的缺省头名）。
    private static func vShareWSOpts(query: GoQueryValues, network: String) -> [String: Any]? {
        var headers: [String: Any] = [:]
        headers["Host"] = query.get("host")
        var wsOpts: [String: Any] = ["path": query.get("path")]
        var fields: [String: Any] = [:]
        if network == "httpupgrade" {
            fields["network"] = "ws"
            wsOpts["v2ray-http-upgrade"] = true
        }
        if let earlyData = query.nonEmpty("ed") {
            guard let maxEarlyData = Int(earlyData) else { return nil }
            if network == "ws" {
                wsOpts["max-early-data"] = maxEarlyData
                wsOpts["early-data-header-name"] = "Sec-WebSocket-Protocol"
            } else {
                wsOpts["v2ray-http-upgrade-fast-open"] = true
            }
        }
        if let earlyDataHeader = query.nonEmpty("eh") {
            wsOpts["early-data-header-name"] = earlyDataHeader
        }
        wsOpts["headers"] = headers
        fields["ws-opts"] = wsOpts
        return fields
    }

    /// xhttp-opts（path／host／mode 与 extra JSON 的展开）。
    private static func vShareXHTTPOpts(query: GoQueryValues) -> [String: Any] {
        var xhttpOpts: [String: Any] = [:]
        if let path = query.nonEmpty("path") {
            xhttpOpts["path"] = path
        }
        if let host = query.nonEmpty("host") {
            xhttpOpts["host"] = host
        }
        if let mode = query.nonEmpty("mode") {
            xhttpOpts["mode"] = mode
        }
        if let extra = query.nonEmpty("extra"),
           let extraData = extra.data(using: .utf8),
           let extraObject = (try? JSONSerialization.jsonObject(with: extraData)),
           let extraMap = extraObject as? [String: Any]
        {
            Self.parseXHTTPExtra(extraMap, into: &xhttpOpts)
        }
        return xhttpOpts
    }

    // MARK: - xhttp extra 展开（内核 parseXHTTPExtra）

    private static func parseXHTTPExtra(_ extra: [String: Any], into opts: inout [String: Any]) {
        if let headers = extra["headers"] as? [String: Any], !headers.isEmpty {
            opts["headers"] = headers
        }
        if let noGRPCHeader = extra["noGRPCHeader"] as? Bool, noGRPCHeader {
            opts["no-grpc-header"] = true
        }
        Self.copyString(extra, "xPaddingBytes", to: &opts, output: "x-padding-bytes")
        if let value = extra["xPaddingObfsMode"] as? Bool {
            opts["x-padding-obfs-mode"] = value
        }
        Self.copyString(extra, "xPaddingKey", to: &opts, output: "x-padding-key")
        Self.copyString(extra, "xPaddingHeader", to: &opts, output: "x-padding-header")
        Self.copyString(extra, "xPaddingPlacement", to: &opts, output: "x-padding-placement")
        Self.copyString(extra, "xPaddingMethod", to: &opts, output: "x-padding-method")
        Self.copyString(extra, "uplinkHTTPMethod", to: &opts, output: "uplink-http-method")
        if let value = extra["sessionIDPlacement"] as? String, !value.isEmpty {
            opts["session-placement"] = value
        } else if let value = extra["sessionPlacement"] as? String, !value.isEmpty {
            opts["session-placement"] = value
        }
        if let value = extra["sessionIDKey"] as? String, !value.isEmpty {
            opts["session-key"] = value
        } else if let value = extra["sessionKey"] as? String, !value.isEmpty {
            opts["session-key"] = value
        }
        Self.copyString(extra, "sessionIDTable", to: &opts, output: "session-table")
        Self.copySessionLength(extra, to: &opts)
        Self.copyString(extra, "seqPlacement", to: &opts, output: "seq-placement")
        Self.copyString(extra, "seqKey", to: &opts, output: "seq-key")
        Self.copyString(extra, "uplinkDataPlacement", to: &opts, output: "uplink-data-placement")
        Self.copyString(extra, "uplinkDataKey", to: &opts, output: "uplink-data-key")
        Self.copyInt(extra, "uplinkChunkSize", to: &opts, output: "uplink-chunk-size")
        Self.copyInt(extra, "scMaxEachPostBytes", to: &opts, output: "sc-max-each-post-bytes")
        Self.copyInt(extra, "scMinPostsIntervalMs", to: &opts, output: "sc-min-posts-interval-ms")

        if let xmux = extra["xmux"] as? [String: Any], !xmux.isEmpty {
            let reuse = Self.xmuxToReuse(xmux)
            if !reuse.isEmpty {
                opts["reuse-settings"] = reuse
            }
        }
        if let download = extra["downloadSettings"] as? [String: Any] {
            let downloadOpts = Self.xhttpDownloadSettings(download)
            if !downloadOpts.isEmpty {
                opts["download-settings"] = downloadOpts
            }
        }
    }

    private static func copySessionLength(_ extra: [String: Any], to opts: inout [String: Any]) {
        if let value = extra["sessionIDLength"] as? String, !value.isEmpty {
            opts["session-length"] = value
        } else if let value = extra["sessionIDLength"] as? Double {
            opts["session-length"] = String(Int64(value))
        }
    }

    /// downloadSettings（内核 v.go：地址／端口；security=tls／reality 时的 tlsSettings
    /// 与 realitySettings；xhttpSettings 及其 extra 内嵌 xmux）。
    private static func xhttpDownloadSettings(_ download: [String: Any]) -> [String: Any] {
        var downloadOpts: [String: Any] = [:]
        if let address = download["address"] as? String, !address.isEmpty {
            downloadOpts["server"] = address
        }
        if let port = download["port"] as? Double {
            downloadOpts["port"] = Int(port)
        }
        let security = (download["security"] as? String ?? "").lowercased()
        if security == "tls" || security == "reality" {
            downloadOpts["tls"] = true
            Self.mergeXHTTPTLSFields(download, security: security, into: &downloadOpts)
        }
        if let xhttpSettings = download["xhttpSettings"] as? [String: Any] {
            Self.mergeXHTTPNestedFields(xhttpSettings, into: &downloadOpts)
        }
        return downloadOpts
    }

    private static func mergeXHTTPTLSFields(
        _ download: [String: Any], security: String, into downloadOpts: inout [String: Any])
    {
        if let tlsSettings = download["tlsSettings"] as? [String: Any] {
            if let serverName = tlsSettings["serverName"] as? String, !serverName.isEmpty {
                downloadOpts["servername"] = serverName
            }
            if let fingerprint = tlsSettings["fingerprint"] as? String, !fingerprint.isEmpty {
                downloadOpts["client-fingerprint"] = fingerprint
            }
            if let alpnList = tlsSettings["alpn"] as? [Any] {
                let names = alpnList.compactMap { $0 as? String }
                if !names.isEmpty {
                    downloadOpts["alpn"] = names
                }
            }
            if let allowInsecure = tlsSettings["allowInsecure"] as? Bool, allowInsecure {
                downloadOpts["skip-cert-verify"] = true
            }
        }
        guard security == "reality", let realitySettings = download["realitySettings"] as? [String: Any]
        else { return }
        var realityOpts: [String: Any] = [:]
        if let publicKey = realitySettings["publicKey"] as? String, !publicKey.isEmpty {
            realityOpts["public-key"] = publicKey
        }
        if let shortID = realitySettings["shortId"] as? String, !shortID.isEmpty {
            realityOpts["short-id"] = shortID
        }
        if !realityOpts.isEmpty {
            downloadOpts["reality-opts"] = realityOpts
        }
    }

    private static func mergeXHTTPNestedFields(
        _ xhttpSettings: [String: Any], into downloadOpts: inout [String: Any])
    {
        if let path = xhttpSettings["path"] as? String, !path.isEmpty {
            downloadOpts["path"] = path
        }
        if let host = xhttpSettings["host"] as? String, !host.isEmpty {
            downloadOpts["host"] = host
        }
        if let headers = xhttpSettings["headers"] as? [String: Any], !headers.isEmpty {
            downloadOpts["headers"] = headers
        }
        if let xhttpExtra = xhttpSettings["extra"] as? [String: Any],
           let xmux = xhttpExtra["xmux"] as? [String: Any], !xmux.isEmpty
        {
            let reuse = Self.xmuxToReuse(xmux)
            if !reuse.isEmpty {
                downloadOpts["reuse-settings"] = reuse
            }
        }
    }

    private static func copyString(
        _ source: [String: Any], _ key: String, to opts: inout [String: Any], output: String)
    {
        if let value = source[key] as? String, !value.isEmpty {
            opts[output] = value
        }
    }

    private static func copyInt(
        _ source: [String: Any], _ key: String, to opts: inout [String: Any], output: String)
    {
        if let value = source[key] as? Double {
            opts[output] = Int(value)
        }
    }

    /// xmux → reuse-settings（内核 xmuxToReuse）。
    private static func xmuxToReuse(_ xmux: [String: Any]) -> [String: Any] {
        var reuse: [String: Any] = [:]
        func set(_ source: String, _ output: String) {
            guard let value = xmux[source] else { return }
            switch value {
            case let string as String:
                if !string.isEmpty {
                    reuse[output] = string
                }
            case let number as Double:
                reuse[output] = String(Int64(number))
            default:
                break
            }
        }
        set("maxConnections", "max-connections")
        set("maxConcurrency", "max-concurrency")
        set("cMaxReuseTimes", "c-max-reuse-times")
        set("hMaxRequestTimes", "h-max-request-times")
        set("hMaxReusableSecs", "h-max-reusable-secs")
        if let period = xmux["hKeepAlivePeriod"] as? Double {
            reuse["h-keep-alive-period"] = Int(period)
        }
        return reuse
    }

    private static func cutFirst(_ text: String, _ separator: Character) -> (
        head: String, tail: String, found: Bool)
    {
        if let index = text.firstIndex(of: separator) {
            return (String(text[..<index]), String(text[text.index(after: index)...]), true)
        }
        return (text, "", false)
    }
}

// MARK: - Go 语义 base64（encoding/base64 的可观察行为移植）

/// Go base64 解码器口径：忽略 \r 与 \n；`=` 只能作量子末尾的合法填充（1 或 2 个，
/// 其后仅允许换行）；行内非法字符即失败；未填充编码（Raw*）容忍 2／3 符号收尾，
/// 带填充编码（Std／URL）要求补齐。与内核转换器使用的解码路径逐一对齐。
private enum GoBase64 {
    private static let standardAlphabet = Array(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)
    private static let urlSafeAlphabet = Array(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".utf8)

    private static func makeDecodeMap(_ alphabet: [UInt8]) -> [Int8] {
        var map = [Int8](repeating: -1, count: 256)
        for (index, character) in alphabet.enumerated() {
            map[Int(character)] = Int8(index)
        }
        return map
    }

    private static let standardMap = makeDecodeMap(standardAlphabet)
    private static let urlSafeMap = makeDecodeMap(urlSafeAlphabet)

    private static func decode(
        _ input: [UInt8], map: [Int8], padRequired: Bool) -> [UInt8]?
    {
        var output: [UInt8] = []
        output.reserveCapacity(input.count * 3 / 4 + 3)
        var index = 0

        while true {
            var quantum = [UInt8](repeating: 0, count: 4)
            var symbols = 0
            var sawPadding = false
            while symbols < 4 {
                if index == input.count {
                    break
                }
                let byte = input[index]
                index += 1
                if byte == 0x0D || byte == 0x0A {
                    continue
                }
                let decoded = map[Int(byte)]
                if decoded >= 0 {
                    quantum[symbols] = UInt8(decoded)
                    symbols += 1
                    continue
                }
                if byte == 0x3D {
                    if symbols < 2 {
                        return nil
                    }
                    if symbols == 2 {
                        while index < input.count, input[index] == 0x0D || input[index] == 0x0A {
                            index += 1
                        }
                        if index == input.count || input[index] != 0x3D {
                            return nil
                        }
                        index += 1
                    }
                    while index < input.count, input[index] == 0x0D || input[index] == 0x0A {
                        index += 1
                    }
                    if index < input.count {
                        return nil
                    }
                    sawPadding = true
                    break
                }
                return nil
            }

            func appendQuantum(_ count: Int) {
                switch count {
                case 4:
                    output.append((quantum[0] << 2) | (quantum[1] >> 4))
                    output.append((quantum[1] << 4) | (quantum[2] >> 2))
                    output.append((quantum[2] << 6) | quantum[3])
                case 3:
                    output.append((quantum[0] << 2) | (quantum[1] >> 4))
                    output.append((quantum[1] << 4) | (quantum[2] >> 2))
                case 2:
                    output.append((quantum[0] << 2) | (quantum[1] >> 4))
                default:
                    break
                }
            }

            if symbols == 4 {
                appendQuantum(4)
                continue
            }
            if sawPadding {
                appendQuantum(symbols)
                return output
            }
            if symbols == 0 {
                return output
            }
            if symbols == 1 || padRequired {
                return nil
            }
            appendQuantum(symbols)
            return output
        }
    }

    /// tryDecodeBase64（Go base64.go 24：RawStd 后 Std——合并语义＝标准表、可选合法
    /// 填充、\r\n 忽略；长度模 4 余 1 即失败）。
    /// 已知差异（复验 M2 记档）：内核为「先 RawStd 再 Std」两步串联，本实现合并为
    /// 单一「可选合法尾填充」解码——接受集为两步之并集，对内核两步均拒绝的输入同样
    /// 拒绝、RawStd 接受的无填充收尾等价，仅在对「两步接受集边界」的理论边角上略宽，
    /// 实测夹具（E2／E15／T11）下行为一致。
    static func tryDecodeBase64Standard(_ input: [UInt8]) -> [UInt8]? {
        self.decode(input, map: self.standardMap, padRequired: false)
    }

    /// TryDecodeBase64（Go base64.go 48：len%4==0 → Std／URL；否则 RawStd／RawURL）。
    static func tryDecodeBase64StdOrURL(_ input: [UInt8]) -> [UInt8]? {
        if input.count % 4 == 0 {
            if let output = decode(input, map: standardMap, padRequired: true) {
                return output
            }
            return Self.decode(input, map: Self.urlSafeMap, padRequired: true)
        }
        if let output = decode(input, map: standardMap, padRequired: false) {
            return output
        }
        return Self.decode(input, map: Self.urlSafeMap, padRequired: false)
    }

    static func decodeRawURLEncoding(_ input: [UInt8]) -> [UInt8]? {
        self.decode(input, map: self.urlSafeMap, padRequired: false)
    }

    static func decodeStdEncoding(_ input: [UInt8]) -> [UInt8]? {
        self.decode(input, map: self.standardMap, padRequired: true)
    }

    static func decodeRawStdEncoding(_ input: [UInt8]) -> [UInt8]? {
        self.decode(input, map: self.standardMap, padRequired: false)
    }
}

// MARK: - Go 语义 URL 解析（net/url go1.22.12 的可观察行为移植）

/// net/url.Parse 的子集：scheme://形态的 userinfo（解码后）、host（未转义、IPv6 保留
/// 方括号）、path／rawPath、rawQuery 与 fragment（解码后）；CTL 字节、非法端口、
/// 非法 userinfo 与非法 %XX 序列按 Go 口径判失败。URL 各分量内的无效 UTF-8 字节按
/// 解析失败处理（内核按原始字节解析可能保留节点——后果有界，见文件头差异说明）。
private struct GoURL {
    let scheme: String
    let user: GoUserinfo?
    private(set) var host: String
    let path: String
    let rawPath: String
    let rawQuery: String
    let fragment: String

    var hostname: String {
        Self.splitHostPort(self.host).host
    }

    var port: String {
        Self.splitHostPort(self.host).port
    }

    mutating func replaceHost(_ newHost: String) {
        self.host = newHost
    }

    func query() -> GoQueryValues {
        Self.parseQueryValues(self.rawQuery)
    }

    /// EscapedPath（内核 realm 变体取 realm-id 用）：原样路径在合法且与解码值一致时
    /// 原样返回，否则按 path 模式重转义。
    func escapedPath() -> String {
        if !self.rawPath.isEmpty, Self.validEncoded(self.rawPath, mode: .path),
           let decoded = GoURL.unescape(self.rawPath, mode: .path), decoded == self.path
        {
            return self.rawPath
        }
        return GoURL.escape(self.path, mode: .path)
    }

    // MARK: - 解析

    static func parse(_ line: String) -> GoURL? {
        for scalar in line.unicodeScalars {
            if scalar.value < 0x20 || scalar.value == 0x7F {
                return nil
            }
        }
        let (beforeFragment, fragment) = Self.cutFirst(line, "#")
        var rawQuery = ""
        var rest = beforeFragment
        guard let (rawScheme, afterScheme) = Self.getScheme(rest) else { return nil }
        let scheme = rawScheme.lowercased()
        rest = afterScheme
        if rest.hasSuffix("?"), rest.filter({ $0 == "?" }).count == 1 {
            rest = String(rest.dropLast())
        } else {
            let (head, query) = Self.cutFirst(rest, "?")
            rest = head
            rawQuery = query
        }
        if !rest.hasPrefix("/") {
            if !scheme.isEmpty {
                // 根相对路径且带 scheme → Go 视作 opaque（无 host／path 语义）；
                // 本解码器的行恒为 // 形态，此形态按解析失败处理（结局与内核跳过一致）。
                return nil
            }
            // 无 scheme 的相对路径（vmess ws path 子解析会用到）：
            // 首段含冒号按 Go 口径拒绝，其余按纯路径处理。
            let segment = Self.cutFirst(rest, "/").head
            if segment.contains(":") {
                return nil
            }
        }

        var user: GoUserinfo?
        var host = ""
        var pathPart = ""
        if rest.hasPrefix("//") {
            var authority = String(rest.dropFirst(2))
            if let slash = authority.firstIndex(of: "/") {
                pathPart = String(authority[slash...])
                authority = String(authority[..<slash])
            }
            guard let (parsedUser, parsedHost) = Self.parseAuthority(authority) else { return nil }
            user = parsedUser
            host = parsedHost
        } else {
            pathPart = rest
        }

        guard let path = Self.unescape(pathPart, mode: .path) else { return nil }
        let rawPath = Self.escape(path, mode: .path) == pathPart ? "" : pathPart
        var decodedFragment = ""
        if !fragment.isEmpty {
            guard let value = Self.unescape(fragment, mode: .fragment) else { return nil }
            decodedFragment = value
        }
        return GoURL(
            scheme: scheme,
            user: user,
            host: host,
            path: path,
            rawPath: rawPath,
            rawQuery: rawQuery,
            fragment: decodedFragment)
    }

    private static func getScheme(_ text: String) -> (scheme: String, rest: String)? {
        var index = text.startIndex
        while index < text.endIndex {
            let scalar = text.unicodeScalars[index]
            let value = scalar.value
            if (0x61...0x7A).contains(value) || (0x41...0x5A).contains(value) {
                index = text.index(after: index)
                continue
            }
            if (0x30...0x39).contains(value) || value == 0x2B || value == 0x2D || value == 0x2E {
                if index == text.startIndex {
                    return ("", text)
                }
                index = text.index(after: index)
                continue
            }
            if value == 0x3A {
                if index == text.startIndex {
                    return nil
                }
                return (String(text[..<index]), String(text[text.index(after: index)...]))
            }
            return ("", text)
        }
        return ("", text)
    }

    private static func parseAuthority(_ authority: String) -> (user: GoUserinfo?, host: String)? {
        let at = authority.lastIndex(of: "@")
        let hostPart = at.map { String(authority[authority.index(after: $0)...]) } ?? authority
        guard let host = Self.parseHost(hostPart) else { return nil }
        guard let at else { return (nil, host) }
        let userinfo = String(authority[..<at])
        guard Self.validUserinfo(userinfo) else { return nil }
        if !userinfo.contains(":") {
            guard let decoded = Self.unescape(userinfo, mode: .userPassword) else { return nil }
            return (GoUserinfo(username: decoded, password: nil), host)
        }
        let (usernamePart, passwordPart) = Self.cutFirst(userinfo, ":")
        guard let username = Self.unescape(usernamePart, mode: .userPassword),
              let password = Self.unescape(passwordPart, mode: .userPassword)
        else { return nil }
        return (GoUserinfo(username: username, password: password), host)
    }

    private static func parseHost(_ host: String) -> String? {
        if host.hasPrefix("[") {
            guard let close = host.lastIndex(of: "]") else { return nil }
            let colonPort = String(host[host.index(after: close)...])
            guard Self.validOptionalPort(colonPort) else { return nil }
            if let zone = host[..<close].range(of: "%25") {
                guard let part1 = Self.unescape(String(host[..<zone.lowerBound]), mode: .host),
                      let part2 = Self.unescape(String(host[zone.lowerBound..<close]), mode: .zone),
                      let part3 = Self.unescape(String(host[close...]), mode: .host)
                else { return nil }
                return part1 + part2 + part3
            }
        } else if let colon = host.lastIndex(of: ":") {
            let colonPort = String(host[colon...])
            guard Self.validOptionalPort(colonPort) else { return nil }
        }
        return Self.unescape(host, mode: .host)
    }

    private static func splitHostPort(_ hostPort: String) -> (host: String, port: String) {
        var host = hostPort
        var port = ""
        if let colon = host.lastIndex(of: ":"), Self.validOptionalPort(String(host[colon...])) {
            port = String(host[host.index(after: colon)...])
            host = String(host[..<colon])
        }
        if host.hasPrefix("["), host.hasSuffix("]") {
            host = String(host.dropFirst().dropLast())
        }
        return (host, port)
    }

    private static func validUserinfo(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            let value = scalar.value
            if (0x41...0x5A).contains(value) || (0x61...0x7A).contains(value)
                || (0x30...0x39).contains(value)
            {
                continue
            }
            switch scalar {
            case "-", ".", "_", ":", "~", "!", "$", "&", "'", "(", ")", "*", "+", ",", ";", "=", "%", "@":
                continue
            default:
                return false
            }
        }
        return true
    }

    private static func validOptionalPort(_ port: String) -> Bool {
        if port.isEmpty { return true }
        guard port.unicodeScalars.first?.value == 0x3A else { return false }
        return port.unicodeScalars.dropFirst().allSatisfy {
            (0x30...0x39).contains($0.value)
        }
    }

    // MARK: - 查询串

    static func parseQueryValues(_ rawQuery: String) -> GoQueryValues {
        var values: [String: [String]] = [:]
        var rest = rawQuery
        while !rest.isEmpty {
            let (chunk, remainder) = self.cutFirst(rest, "&")
            rest = remainder
            if chunk.contains(";") || chunk.isEmpty { continue }
            let (rawKey, rawValue) = self.cutFirst(chunk, "=")
            guard let key = unescape(rawKey, mode: .queryComponent),
                  let value = unescape(rawValue, mode: .queryComponent)
            else { continue }
            values[key, default: []].append(value)
        }
        return GoQueryValues(values: values)
    }

    static func queryUnescape(_ text: String) -> String? {
        self.unescape(text, mode: .queryComponent)
    }

    static func pathUnescape(_ text: String) -> String? {
        self.unescape(text, mode: .path)
    }

    // MARK: - 转义与解码

    fileprivate enum EscapeMode {
        case host
        case zone
        case userPassword
        case path
        case fragment
        case queryComponent
    }

    private static func unescape(_ text: String, mode: EscapeMode) -> String? {
        let bytes = Array(text.utf8)
        var output = [UInt8]()
        output.reserveCapacity(bytes.count)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte == 0x25 {
                guard index + 2 < bytes.count, Self.isHex(bytes[index + 1]), Self.isHex(bytes[index + 2])
                else { return nil }
                let high = Self.unhex(bytes[index + 1])
                let value = high << 4 | Self.unhex(bytes[index + 2])
                if mode == .host, high < 8, !(bytes[index + 1] == 0x32 && bytes[index + 2] == 0x35) {
                    return nil
                }
                if mode == .zone {
                    let isPercent = bytes[index + 1] == 0x32 && bytes[index + 2] == 0x35
                    if !isPercent, value != 0x20, Self.shouldEscape(UInt8(value), mode: .host) {
                        return nil
                    }
                }
                output.append(UInt8(value))
                index += 3
                continue
            }
            if byte == 0x2B, mode == .queryComponent {
                output.append(0x20)
                index += 1
                continue
            }
            if mode == .host || mode == .zone, byte < 0x80, Self.shouldEscape(byte, mode: .host) {
                return nil
            }
            output.append(byte)
            index += 1
        }
        return String(bytes: output, encoding: .utf8)
    }

    fileprivate static func escape(_ text: String, mode: EscapeMode) -> String {
        var output = ""
        for byte in text.utf8 {
            if !Self.shouldEscape(byte, mode: mode) {
                output.unicodeScalars.append(UnicodeScalar(byte))
            } else {
                output += String(format: "%%%02X", byte)
            }
        }
        return output
    }

    private static func validEncoded(_ text: String, mode: EscapeMode) -> Bool {
        for byte in text.utf8 {
            switch byte {
            case 0x21, 0x24, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x3B, 0x3D, 0x3A, 0x40,
                 0x5B, 0x5D, 0x25:
                continue
            default:
                if self.shouldEscape(byte, mode: mode) {
                    return false
                }
            }
        }
        return true
    }

    private static func isHex(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x30...0x39, 0x41...0x46, 0x61...0x66:
            true
        default:
            false
        }
    }

    private static func unhex(_ byte: UInt8) -> UInt8 {
        9 * (byte >> 6) + (byte & 15)
    }

    /// shouldEscape（go1.22.12 net/url）：按模式判定字节是否必须转义。
    private static func shouldEscape(_ byte: UInt8, mode: EscapeMode) -> Bool {
        if (0x61...0x7A).contains(byte) || (0x41...0x5A).contains(byte) || (0x30...0x39).contains(byte) {
            return false
        }
        if mode == .host || mode == .zone {
            switch byte {
            case 0x21, 0x24, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x3B, 0x3D, 0x3A, 0x5B,
                 0x5D, 0x3C, 0x3E, 0x22:
                return false
            default:
                break
            }
        }
        switch byte {
        case 0x2D, 0x5F, 0x2E, 0x7E:
            return false
        case 0x24, 0x26, 0x2B, 0x2C, 0x2F, 0x3A, 0x3B, 0x3D, 0x3F, 0x40:
            switch mode {
            case .path:
                return byte == 0x3F
            case .userPassword:
                return byte == 0x40 || byte == 0x2F || byte == 0x3F || byte == 0x3A
            case .queryComponent:
                return true
            case .fragment:
                return false
            default:
                return true
            }
        default:
            break
        }
        if mode == .fragment {
            switch byte {
            case 0x21, 0x28, 0x29, 0x2A:
                return false
            default:
                break
            }
        }
        return true
    }

    private static func cutFirst(
        _ text: String, _ separator: Character) -> (head: String, tail: String)
    {
        if let index = text.firstIndex(of: separator) {
            return (String(text[..<index]), String(text[text.index(after: index)...]))
        }
        return (text, "")
    }
}

/// Go url.Userinfo：username／password 均为解码后的值；String() 按 userPassword 模式
/// 再转义，供 hysteria2 的 PathUnescape 口径复刻（转义后解码即还原原文）。
private struct GoUserinfo {
    let username: String
    let password: String?

    func goString() -> String {
        let escapedUsername = GoURL.escape(self.username, mode: .userPassword)
        if let password {
            return escapedUsername + ":" + GoURL.escape(password, mode: .userPassword)
        }
        return escapedUsername
    }
}

/// Go url.Values 子集：get 取首个值、values 取全部（重复参数保序）、
/// nonEmpty 取首个非空值（缺失或空串返回 nil）。
private struct GoQueryValues {
    private let values: [String: [String]]

    init(values: [String: [String]]) {
        self.values = values
    }

    func get(_ key: String) -> String {
        self.values[key]?.first ?? ""
    }

    func nonEmpty(_ key: String) -> String? {
        let value = self.values[key]?.first ?? ""
        return value.isEmpty ? nil : value
    }

    func values(_ key: String) -> [String] {
        self.values[key] ?? []
    }
}

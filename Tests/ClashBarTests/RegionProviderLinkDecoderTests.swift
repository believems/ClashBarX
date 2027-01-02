import Foundation
import XCTest
@testable import ClashBar

/// 地区锁定候选目录·提供者链接形态解码器（设计稿 §2.2／§5.1 第一阶段）：
/// 链接形态与整段 base64 形态的提供者缓存解码为内核可加载的完整节点定义，
/// 口径对齐 mihomo v1.19.36 common/convert（ConvertsV2Ray）：
/// 整段 base64 只按标准表解码（忽略 \r\n）、按行识别、重名加 -01 后缀、
/// 未知 scheme／解析失败／空名行跳过并计数；夹具全部合成（example.invalid 与占位凭据）。
final class RegionProviderLinkDecoderTests: XCTestCase {
    private let ssLine = "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.invalid:8388#US-ss-1"
    private let vmessLine =
        "vmess://eyJ2IjogIjIiLCAicHMiOiAiVVMtdm1lc3MtMSIsICJhZGQiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBvcnQiOiAiNDQzIiwgImlkIjogIjAwMDAwMDAwLTAwMDAtMDAwMC0wMDAwLTAwMDAwMDAwMDAwMCIsICJhaWQiOiAiMCIsICJzY3kiOiAiYXV0byIsICJuZXQiOiAid3MiLCAidHlwZSI6ICJub25lIiwgImhvc3QiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBhdGgiOiAiLyIsICJ0bHMiOiAidGxzIiwgInNuaSI6ICJleGFtcGxlLmludmFsaWQiLCAiYWxwbiI6ICIifQ=="
    private let trojanLine = "trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=tcp#US-trojan-1"
    private let vlessLine =
        "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=tcp#US-vless-1"
    private let hy2Line = "hysteria2://password@example.invalid:443?sni=example.invalid&insecure=1#US-hy2-1"

    /// E1 同款五 scheme 夹具（五种各一行）。
    private var fiveSchemeText: String {
        [self.ssLine, self.vmessLine, self.trojanLine, self.vlessLine, self.hy2Line].joined(separator: "\n") + "\n"
    }

    private func decode(
        _ text: String, limits: RegionProviderDecodeLimits = .standard) -> RegionProviderLinkDecodeResult
    {
        RegionProviderLinkDecoder.decode(text, limits: limits)
    }

    private func canonical(_ nodes: [[String: Any]]) -> [String] {
        nodes.map { RegionNodeIdentity.canonicalDescription(of: $0) }
    }

    // MARK: - T1 链接形态五种 scheme

    func testLinkFormFiveSchemesProduceFullNodeDefinitions() {
        let result = self.decode(self.fiveSchemeText)

        XCTAssertEqual(result.nodes.count, 5, "五种 scheme 各解出一个节点")
        XCTAssertEqual(result.skippedLineCount, 0)
        XCTAssertFalse(result.isBase64Wrapped, "纯链接文本不做整段 base64 解码")
        XCTAssertTrue(result.sawLinkLine)
        XCTAssertEqual(result.recognizedCounts["ss"], 1)
        XCTAssertEqual(result.recognizedCounts["vmess"], 1)
        XCTAssertEqual(result.recognizedCounts["trojan"], 1)
        XCTAssertEqual(result.recognizedCounts["vless"], 1)
        XCTAssertEqual(result.recognizedCounts["hysteria2"], 1)

        let ss = result.nodes[0]
        XCTAssertEqual(ss["name"] as? String, "US-ss-1")
        XCTAssertEqual(ss["type"] as? String, "ss")
        XCTAssertEqual(ss["server"] as? String, "example.invalid")
        XCTAssertEqual(ss["port"] as? Int, 8388, "端口归一为整数")
        XCTAssertEqual(ss["cipher"] as? String, "aes-256-gcm")
        XCTAssertEqual(ss["password"] as? String, "password")
        XCTAssertEqual(ss["udp"] as? Bool, true)

        let vmess = result.nodes[1]
        XCTAssertEqual(vmess["name"] as? String, "US-vmess-1")
        XCTAssertEqual(vmess["type"] as? String, "vmess")
        XCTAssertEqual(vmess["server"] as? String, "example.invalid")
        XCTAssertEqual(vmess["port"] as? Int, 443)
        XCTAssertEqual(vmess["uuid"] as? String, "00000000-0000-0000-0000-000000000000")
        XCTAssertEqual(vmess["alterId"] as? Int, 0)
        XCTAssertEqual(vmess["cipher"] as? String, "auto")
        XCTAssertEqual(vmess["tls"] as? Bool, true)
        XCTAssertEqual(vmess["skip-cert-verify"] as? Bool, false)
        XCTAssertEqual(vmess["udp"] as? Bool, true)
        XCTAssertEqual(vmess["xudp"] as? Bool, true)
        XCTAssertEqual(vmess["servername"] as? String, "example.invalid")
        XCTAssertEqual(vmess["network"] as? String, "ws")
        let wsOpts = try? XCTUnwrap(vmess["ws-opts"] as? [String: Any])
        XCTAssertEqual(wsOpts?["path"] as? String, "/")
        let headers = try? XCTUnwrap(wsOpts?["headers"] as? [String: Any])
        XCTAssertEqual(headers?["Host"] as? String, "example.invalid")
        // 内核口径：alpn 为字符串时无条件 Split(",", ...)（空串得 [""]），App 同口径。
        XCTAssertEqual(vmess["alpn"] as? [String], [""])

        let trojan = result.nodes[2]
        XCTAssertEqual(trojan["name"] as? String, "US-trojan-1")
        XCTAssertEqual(trojan["type"] as? String, "trojan")
        XCTAssertEqual(trojan["server"] as? String, "example.invalid")
        XCTAssertEqual(trojan["port"] as? Int, 443)
        XCTAssertEqual(trojan["password"] as? String, "password")
        XCTAssertEqual(trojan["network"] as? String, "tcp")
        XCTAssertEqual(trojan["client-fingerprint"] as? String, "chrome", "fp 缺省补 chrome")
        XCTAssertEqual(trojan["sni"] as? String, "example.invalid")
        XCTAssertEqual(trojan["skip-cert-verify"] as? Bool, false)

        let vless = result.nodes[3]
        XCTAssertEqual(vless["name"] as? String, "US-vless-1")
        XCTAssertEqual(vless["type"] as? String, "vless")
        XCTAssertEqual(vless["server"] as? String, "example.invalid")
        XCTAssertEqual(vless["port"] as? Int, 443)
        XCTAssertEqual(vless["uuid"] as? String, "00000000-0000-0000-0000-000000000000")
        XCTAssertEqual(vless["tls"] as? Bool, true)
        XCTAssertEqual(vless["client-fingerprint"] as? String, "chrome")
        XCTAssertEqual(vless["servername"] as? String, "example.invalid")
        XCTAssertEqual(vless["network"] as? String, "tcp")
        XCTAssertEqual(vless["udp"] as? Bool, true)
        XCTAssertEqual(vless["xudp"] as? Bool, true, "packetEncoding 缺省 → xudp")
        XCTAssertEqual(vless["encryption"] as? String, "none")

        let hy2 = result.nodes[4]
        XCTAssertEqual(hy2["name"] as? String, "US-hy2-1")
        XCTAssertEqual(hy2["type"] as? String, "hysteria2")
        XCTAssertEqual(hy2["server"] as? String, "example.invalid")
        XCTAssertEqual(hy2["port"] as? Int, 443)
        XCTAssertEqual(hy2["password"] as? String, "password")
        XCTAssertEqual(hy2["sni"] as? String, "example.invalid")
        XCTAssertEqual(hy2["skip-cert-verify"] as? Bool, true)
        XCTAssertEqual(hy2["obfs"] as? String, "", "内核恒写 obfs 等键（可为空串）")
    }

    // MARK: - T2/T2b/T2c 整段 base64 与 CRLF

    private func base64WrappedFiveSchemes() -> String {
        let plain = Array(self.fiveSchemeText.utf8)
        return Data(plain).base64EncodedString()
    }

    func testBase64WrappedLinkFormMatchesPlainLinkForm() {
        let plain = self.decode(self.fiveSchemeText)
        let wrapped = self.decode(self.base64WrappedFiveSchemes())

        XCTAssertTrue(wrapped.isBase64Wrapped)
        XCTAssertEqual(wrapped.nodes.count, 5)
        XCTAssertEqual(self.canonical(wrapped.nodes), self.canonical(plain.nodes), "整段 base64 解码结果与明文逐节点一致")
        XCTAssertEqual(wrapped.skippedLineCount, 0)
    }

    func testBase64WrappedEvery76ColumnsMatchesPlainLinkForm() {
        let single = self.base64WrappedFiveSchemes()
        var wrapped = ""
        var index = single.startIndex
        while index < single.endIndex {
            let end = single.index(index, offsetBy: 76, limitedBy: single.endIndex) ?? single.endIndex
            wrapped += single[index..<end] + "\n"
            index = end
        }
        let plain = self.decode(self.fiveSchemeText)

        let result = self.decode(wrapped)
        XCTAssertTrue(result.isBase64Wrapped, "Go 解码器忽略 base64 中的换行（E15 同口径）")
        XCTAssertEqual(self.canonical(result.nodes), self.canonical(plain.nodes))
    }

    func testLinkFormWithCRLFLineEndingsMatchesPlainLinkForm() {
        let crlf = self.fiveSchemeText.replacingOccurrences(of: "\n", with: "\r\n")
        let plain = self.decode(self.fiveSchemeText)

        let result = self.decode(crlf)
        XCTAssertEqual(self.canonical(result.nodes), self.canonical(plain.nodes), "CRLF 行尾按内核同口径剥离（E14）")
        XCTAssertEqual(result.skippedLineCount, 0)
    }

    // MARK: - T11 旧式整体 base64 的 ss

    func testLegacyWholeBase64SSThreeVariants() {
        // 内容均为 aes-256-gcm:pa~ss@example.invalid:8388（合成）。
        let padded = "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-pad"
        let unpadded = "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg#legacy-nopad"
        let urlSafe = "ss://YWVzLTI1Ni1nY206cGF-c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-urlsafe"
        let result = self.decode([padded, unpadded, urlSafe].joined(separator: "\n"))

        XCTAssertEqual(result.nodes.count, 3, "带填充／无填充／URL 安全表三种变体全部解析（E11，v1.19.36）")
        XCTAssertEqual(result.skippedLineCount, 0)
        for node in result.nodes {
            XCTAssertEqual(node["type"] as? String, "ss")
            XCTAssertEqual(node["cipher"] as? String, "aes-256-gcm")
            XCTAssertEqual(node["password"] as? String, "pa~ss")
            XCTAssertEqual(node["server"] as? String, "example.invalid")
            XCTAssertEqual(node["port"] as? Int, 8388)
        }
        XCTAssertEqual(result.nodes.map { $0["name"] as? String }, ["legacy-pad", "legacy-nopad", "legacy-urlsafe"])
    }

    // MARK: - ss 参数面

    func testSSPlainUserinfoAndUDPOverTCPAndPlugins() {
        let plain = self.decode("ss://aes-256-gcm:password@example.invalid:8388#ss-plain")
        XCTAssertEqual(plain.nodes[0]["cipher"] as? String, "aes-256-gcm")
        XCTAssertEqual(plain.nodes[0]["password"] as? String, "password", "userinfo 带 : 时直接取用")

        let uot = self.decode("ss://aes-256-gcm:password@example.invalid:8388?uot=1#ss-uot")
        XCTAssertEqual(uot.nodes[0]["udp-over-tcp"] as? Bool, true, "uot=1 触发 udp-over-tcp")

        let uotExplicit = self.decode("ss://aes-256-gcm:password@example.invalid:8388?udp-over-tcp=true#ss-uot2")
        XCTAssertEqual(uotExplicit.nodes[0]["udp-over-tcp"] as? Bool, true)

        let obfs = self.decode(
            "ss://aes-256-gcm:password@example.invalid:8388?plugin=obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Dcdn.example.invalid#ss-obfs")
        XCTAssertEqual(obfs.nodes[0]["plugin"] as? String, "obfs")
        let obfsOpts = obfs.nodes[0]["plugin-opts"] as? [String: Any]
        XCTAssertEqual(obfsOpts?["mode"] as? String, "http")
        XCTAssertEqual(obfsOpts?["host"] as? String, "cdn.example.invalid")

        let v2rayPlugin = self.decode(
            "ss://aes-256-gcm:password@example.invalid:8388?plugin=v2ray-plugin%3Bmode%3Dwebsocket%3Bhost%3Dws.example.invalid%3Bpath%3D%2Fvp%3Btls#ss-vp")
        XCTAssertEqual(v2rayPlugin.nodes[0]["plugin"] as? String, "v2ray-plugin")
        let vpOpts = v2rayPlugin.nodes[0]["plugin-opts"] as? [String: Any]
        XCTAssertEqual(vpOpts?["mode"] as? String, "websocket")
        XCTAssertEqual(vpOpts?["host"] as? String, "ws.example.invalid")
        XCTAssertEqual(vpOpts?["path"] as? String, "/vp")
        XCTAssertEqual(vpOpts?["tls"] as? Bool, true)
    }

    /// 复验 M1：方法表校验失败且 RawStd 回退也解不出「cipher:password」的行按跳过计数
    /// （稿口径：不能确定的变体一律跳过、不猜；内核转换器保留空凭据节点，但该节点
    /// 在提供者装载层必然初始化失败，等价于内核实载集为空）。
    func testSSUnknownMethodEmptyFallbackSkipsLine() {
        // 凭据段含 `-`（URL 安全表独有字符）：RawURL 能解出「unknown-cipher:pa~ss」，
        // RawStd 回退整体解码失败 → 凭据为空 → 按跳过计数。
        let result = self.decode("ss://dW5rbm93bi1jaXBoZXI6cGF-c3M@example.invalid:8388#ss-unknown")
        XCTAssertEqual(result.nodes.count, 0, "回退解不出凭据＝该行跳过，不保留空凭据节点")
        XCTAssertEqual(result.skippedLineCount, 1)
    }

    /// 复验 M1：回退 RawStd 解出非空凭据的行仍保留（与内核转换器一致——内核侧该
    /// 节点会致提供者初始化失败，App 侧交探测核验拒绝，方向一致不猜）。
    func testSSUppercaseMethodFallbackKeepsNode() {
        let result = self.decode("ss://QUVTLTI1Ni1HQ006cGFzc3dvcmQ@example.invalid:8388#ss-upper")
        XCTAssertEqual(result.nodes.count, 1)
        XCTAssertEqual(result.nodes[0]["cipher"] as? String, "AES-256-GCM")
        XCTAssertEqual(result.nodes[0]["password"] as? String, "password")
    }

    /// 复验 M1：方法表对齐内核二进制字面值（aegis-128l 非 aegis-128-l；含 2022 ccm 变体）。
    func testSSMethodTableAcceptsAegis128LAndCCMVariants() {
        let links = [
            "ss://YWVnaXMtMTI4bDpwYXNzd29yZA@example.invalid:8388#ss-aegis-128l",
            "ss://MjAyMi1ibGFrZTMtYWVzLTEyOC1jY206cGFzc3dvcmQ@example.invalid:8388#ss-ccm-128",
            "ss://MjAyMi1ibGFrZTMtYWVzLTI1Ni1jY206cGFzc3dvcmQ@example.invalid:8388#ss-ccm-256",
        ].joined(separator: "\n")
        let result = self.decode(links)

        XCTAssertEqual(result.nodes.count, 3, "方法表命中不进回退分支")
        XCTAssertEqual(result.skippedLineCount, 0)
        XCTAssertEqual(result.nodes[0]["cipher"] as? String, "aegis-128l")
        XCTAssertEqual(result.nodes[0]["password"] as? String, "password")
        XCTAssertEqual(result.nodes[1]["cipher"] as? String, "2022-blake3-aes-128-ccm")
        XCTAssertEqual(result.nodes[2]["cipher"] as? String, "2022-blake3-aes-256-ccm")
    }

    // MARK: - T8 重名后缀／T9 空名

    func testDuplicateFragmentNamesGetNumericSuffix() {
        let text = [self.ssLine, self.ssLine, self.ssLine].joined(separator: "\n")
        let result = self.decode(text)

        XCTAssertEqual(result.nodes.map { $0["name"] as? String }, ["US-ss-1", "US-ss-1-01", "US-ss-1-02"])
    }

    func testEmptyNameLineSkippedAndCounted() {
        let result = self.decode("vless://00000000-0000-0000-0000-000000000000@example.invalid:443?type=tcp")

        XCTAssertEqual(result.nodes.count, 0, "空名节点不保留（App 有意差异：无法选择与展示）")
        XCTAssertEqual(result.skippedLineCount, 1)
    }

    // MARK: - T6/T7 混合与全未知

    func testMixedLinesSkipUnknownSchemeAndNoSchemeLines() {
        let text = [
            self.ssLine,
            "ssr://cGFzc3dvcmRAZXhhbXBsZS5pbnZhbGlkOjgzODg#unknown-1",
            "tuic://00000000-0000-0000-0000-000000000000@example.invalid:443#unknown-2",
            "plain text without scheme separator",
            "",
            self.trojanLine,
            "",
            self.hy2Line,
        ].joined(separator: "\n")
        let result = self.decode(text)

        XCTAssertEqual(result.nodes.count, 3)
        XCTAssertEqual(result.nodes.map { $0["name"] as? String }, ["US-ss-1", "US-trojan-1", "US-hy2-1"])
        XCTAssertEqual(result.skippedLineCount, 3, "未知 scheme×2＋无 ://×1；空行不计数")
    }

    func testAllUnknownSchemesYieldNoNodesButSawLinkLine() {
        let result = self.decode("ssr://a@example.invalid:1#u1\ntuic://b@example.invalid:2#u2\n")

        XCTAssertTrue(result.nodes.isEmpty)
        XCTAssertEqual(result.skippedLineCount, 2)
        XCTAssertTrue(result.sawLinkLine, "零节点但行含 :// → 上层按「非规范形态未识别出节点」记因")
    }

    func testPlainTextWithoutSchemeYieldsNoLinkLine() {
        let result = self.decode("age-encryption.org/v1\nnot a link\n")

        XCTAssertTrue(result.nodes.isEmpty)
        XCTAssertFalse(result.sawLinkLine, "无 :// 行 → 上层按「读取或解析失败」记因（不冒充链接形态）")
        XCTAssertEqual(result.skippedLineCount, 2)
    }

    // MARK: - T10b/T10c 行长与解码后文本上限

    func testOversizedSingleLineSkippedAndCounted() {
        let huge = "ss://" + String(repeating: "A", count: 70000)
        let text = [self.ssLine, huge, self.trojanLine].joined(separator: "\n")
        let result = self.decode(text)

        XCTAssertEqual(result.nodes.count, 2, "超长行跳过，其余行不受影响")
        XCTAssertEqual(result.skippedLineCount, 1)
    }

    func testDecodedTextOverLimitFlagged() {
        let wrapped = self.base64WrappedFiveSchemes() + self.base64WrappedFiveSchemes()
        let limits = RegionProviderDecodeLimits(decodedTextByteLimit: 128)
        let result = self.decode(wrapped, limits: limits)

        XCTAssertTrue(result.decodedTextExceedsLimit, "解码后文本超限 → 上层按「超过大小上限」记不可用")
        XCTAssertTrue(result.nodes.isEmpty)
    }

    func testLineCountLimitCountsExcessLinesAsSkipped() {
        let text = [self.ssLine, self.trojanLine, self.hy2Line, self.ssLine].joined(separator: "\n")
        let result = self.decode(text, limits: RegionProviderDecodeLimits(lineCountLimit: 2))

        XCTAssertEqual(result.nodes.count, 2)
        XCTAssertEqual(result.skippedLineCount, 2, "超行数上限的部分按跳过计数（不静默丢弃）")
    }

    // MARK: - T12/T13 别名、端口归一与身份稳定

    func testHy2AndHysteria2AliasesMapToHysteria2() {
        let result = self.decode(
            "hy2://password@example.invalid:443?sni=example.invalid#alias-hy2\n"
                + "hysteria2://password@example.invalid:443?sni=example.invalid#alias-full\n"
                + "HY2://password@example.invalid:443?sni=example.invalid#alias-upper\n")

        XCTAssertEqual(result.nodes.count, 3)
        XCTAssertEqual(result.recognizedCounts["hysteria2"], 3, "hy2／hysteria2／大小写均归一到 hysteria2")
        for node in result.nodes {
            XCTAssertEqual(node["type"] as? String, "hysteria2")
        }
    }

    func testHysteria2RealmVariants() {
        let result = self.decode(
            "hysteria2+realm://token-1@example.invalid:443/realm-77?stun=a.example.invalid&stun=b.example.invalid#r1\n"
                + "hy2+realm://token-2@example.invalid:443/realm-88?auth=auth-pass#r2\n")

        XCTAssertEqual(result.nodes.count, 2)
        let first = result.nodes[0]
        XCTAssertEqual(first["type"] as? String, "hysteria2")
        XCTAssertNil(first["password"], "realm 无 auth 参数不写 password")
        let realmOpts = first["realm-opts"] as? [String: Any]
        XCTAssertEqual(realmOpts?["enable"] as? Bool, true)
        XCTAssertEqual(realmOpts?["server-url"] as? String, "https://example.invalid:443")
        XCTAssertEqual(realmOpts?["token"] as? String, "token-1")
        XCTAssertEqual(realmOpts?["realm-id"] as? String, "realm-77")
        XCTAssertEqual(realmOpts?["stun-servers"] as? [String], ["a.example.invalid", "b.example.invalid"])

        let second = result.nodes[1]
        XCTAssertEqual((second["realm-opts"] as? [String: Any])?["realm-id"] as? String, "realm-88")
        XCTAssertEqual(second["password"] as? String, "auth-pass", "realm 的 auth 参数写入 password")
    }

    func testHysteria2HopPortsAndDefaultPort() {
        let hop = self.decode("hysteria2://password@example.invalid:4443,8443/?sni=example.invalid#hy2-hop")
        XCTAssertEqual(hop.nodes[0]["port"] as? Int, 4443, "端口跳跃首个端口为主端口")
        XCTAssertEqual(hop.nodes[0]["ports"] as? String, "4443,8443")

        let range = self.decode("hysteria2://password@example.invalid:4443-8443/?sni=example.invalid#hy2-range")
        XCTAssertEqual(range.nodes[0]["port"] as? Int, 4443)
        XCTAssertEqual(range.nodes[0]["ports"] as? String, "4443-8443")

        let plain = self.decode("hysteria2://password@example.invalid:4444/?sni=example.invalid#hy2-single")
        XCTAssertNil(plain.nodes[0]["ports"], "普通端口不写 ports")

        let defaultPort = self.decode("hysteria2://password@example.invalid?sni=example.invalid#hy2-default")
        XCTAssertEqual(defaultPort.nodes[0]["port"] as? Int, 443, "缺省端口 443 归一为整数")
    }

    func testHysteria2EscapedPasswordDecoded() {
        let result = self.decode("hysteria2://p%40ss%3Aword@example.invalid:443#hy2-esc")

        XCTAssertEqual(result.nodes[0]["password"] as? String, "p@ss:word", "userinfo 百分号解码（PathUnescape 口径）")
    }

    func testPortFieldsNormalizedToIntegerAndIdentityStableAcrossReads() {
        let text = self.fiveSchemeText
        let first = self.decode(text)
        let second = self.decode(text)

        XCTAssertEqual(
            first.nodes.compactMap { $0["port"] as? Int }, [8388, 443, 443, 443, 443], "全部 scheme 端口归一为整数")
        XCTAssertEqual(self.canonical(first.nodes), self.canonical(second.nodes), "同一份缓存内容重复解码得到相同规范化描述")
    }

    // MARK: - T14 vless 传输层

    func testVlessTransportsWSGRPCRealityXHTTP() {
        let pbk = "EF0pOQbqF6Upv0i3cX5mLmCTY3y44mXS-rOp6pqzPhA"
        let uuid = "00000000-0000-0000-0000-000000000000"
        let text = [
            "vless://\(uuid)@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=ws"
                + "&host=ws.example.invalid&path=%2Fws&ed=2048&eh=Sec-WebSocket-Protocol#vl-ws",
            "vless://\(uuid)@example.invalid:443?encryption=none&security=reality&pbk=\(pbk)&sid=abcd&fp=chrome"
                + "&serviceName=grpc-svc&packetEncoding=packet&type=grpc#vl-grpc",
            "vless://\(uuid)@example.invalid:443?encryption=none&security=tls&sni=example.invalid"
                + "&type=xhttp&path=%2Fxh&host=xh.example.invalid&mode=auto#vl-xhttp",
            "vless://\(uuid)@example.invalid:443?encryption=none&security=tls&sni=example.invalid"
                + "&support-x25519mlkem768=1&pbk=\(pbk)&sid=abcd#vl-mlkem",
        ].joined(separator: "\n")
        let result = self.decode(text)

        XCTAssertEqual(result.nodes.count, 4)

        let ws = result.nodes[0]
        let wsOpts = ws["ws-opts"] as? [String: Any]
        XCTAssertEqual(wsOpts?["path"] as? String, "/ws")
        XCTAssertEqual(wsOpts?["max-early-data"] as? Int, 2048)
        XCTAssertEqual(wsOpts?["early-data-header-name"] as? String, "Sec-WebSocket-Protocol", "eh 覆盖 ed 的缺省头名")
        XCTAssertEqual((wsOpts?["headers"] as? [String: Any])?["Host"] as? String, "ws.example.invalid")

        let grpc = result.nodes[1]
        XCTAssertEqual((grpc["grpc-opts"] as? [String: Any])?["grpc-service-name"] as? String, "grpc-svc")
        let realityOpts = grpc["reality-opts"] as? [String: Any]
        XCTAssertEqual(realityOpts?["public-key"] as? String, pbk)
        XCTAssertEqual(realityOpts?["short-id"] as? String, "abcd")
        XCTAssertEqual(grpc["packet-addr"] as? Bool, true, "packetEncoding=packet → packet-addr")
        XCTAssertNil(grpc["xudp"])
        XCTAssertEqual(grpc["tls"] as? Bool, true, "reality 视为 tls")

        let xhttp = result.nodes[2]
        XCTAssertEqual(xhttp["network"] as? String, "xhttp")
        let xhttpOpts = xhttp["xhttp-opts"] as? [String: Any]
        XCTAssertEqual(xhttpOpts?["path"] as? String, "/xh")
        XCTAssertEqual(xhttpOpts?["host"] as? String, "xh.example.invalid")
        XCTAssertEqual(xhttpOpts?["mode"] as? String, "auto")

        let mlkem = result.nodes[3]
        let mlkemReality = mlkem["reality-opts"] as? [String: Any]
        XCTAssertEqual(mlkemReality?["support-x25519mlkem768"] as? Bool, true, "可解析为布尔时写入")
    }

    func testVlessPacketEncodingBranches() {
        let uuid = "00000000-0000-0000-0000-000000000000"
        let base = "vless://\(uuid)@example.invalid:443?encryption=none&type=tcp"
        let result = self.decode([
            base + "#pe-default",
            base + "&packetEncoding=packet#pe-packet",
            base + "&packetEncoding=none#pe-none",
        ].joined(separator: "\n"))

        XCTAssertEqual(result.nodes.count, 3)
        XCTAssertEqual(result.nodes[0]["xudp"] as? Bool, true, "缺省 → xudp")
        XCTAssertNil(result.nodes[0]["packet-addr"])
        XCTAssertEqual(result.nodes[1]["packet-addr"] as? Bool, true, "packet → packet-addr")
        XCTAssertNil(result.nodes[1]["xudp"])
        XCTAssertNil(result.nodes[2]["xudp"], "none → 两者都不写")
        XCTAssertNil(result.nodes[2]["packet-addr"])
    }

    // MARK: - T14c ws 头与早期数据按分支

    func testWSHostHeaderSemanticsPerScheme() {
        let result = self.decode([
            "trojan://password@example.invalid:443?type=ws&path=%2Ftw#tr-host-empty",
            "trojan://password@example.invalid:443?type=ws&host=tr.example.invalid&path=%2Ftw#tr-host-set",
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&type=ws&path=%2Fvw#vl-host-empty",
        ].joined(separator: "\n"))

        XCTAssertEqual(result.nodes.count, 3)
        let trojanEmpty = (result.nodes[0]["ws-opts"] as? [String: Any])?["headers"] as? [String: Any]
        XCTAssertNil(trojanEmpty?["Host"], "trojan host 为空不写 Host")
        let trojanSet = (result.nodes[1]["ws-opts"] as? [String: Any])?["headers"] as? [String: Any]
        XCTAssertEqual(trojanSet?["Host"] as? String, "tr.example.invalid")
        let vlessEmpty = (result.nodes[2]["ws-opts"] as? [String: Any])?["headers"] as? [String: Any]
        XCTAssertEqual(vlessEmpty?["Host"] as? String, "", "vless 恒写 Host（可为空串）")
    }

    func testVMessV2rayNWSHostEmptyKeepsDefaultPath() {
        let json =
            "vmess://eyJ2IjoiMiIsInBzIjoidm0td3MtZW1wdHkiLCJhZGQiOiJleGFtcGxlLmludmFsaWQiLCJwb3J0IjoiNDQzIiwiaWQiOiIwMDAwMDAwMC0wMDAwLTAwMDAtMDAwMC0wMDAwMDAwMDAwMDAiLCJhaWQiOiIwIiwic2N5IjoiYXV0byIsIm5ldCI6IndzIiwidHlwZSI6Im5vbmUiLCJob3N0IjoiIiwicGF0aCI6IiIsInRscyI6InRscyIsInNuaSI6ImV4YW1wbGUuaW52YWxpZCJ9"
        let result = self.decode(json)

        XCTAssertEqual(result.nodes.count, 1)
        let wsOpts = result.nodes[0]["ws-opts"] as? [String: Any]
        XCTAssertEqual(wsOpts?["path"] as? String, "/", "host 为空时 path 缺省 /")
        let headers = wsOpts?["headers"] as? [String: Any]
        XCTAssertNil(headers?["Host"], "vmess v2rayN host 为空不写 Host")
    }

    func testEarlyDataSemanticsPerBranch() {
        let vlessHU = self.decode(
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&type=httpupgrade"
                + "&security=tls&sni=example.invalid&host=hu.example.invalid&path=%2Fup&ed=1024#vl-hu-ed")
        let huOpts = vlessHU.nodes[0]["ws-opts"] as? [String: Any]
        XCTAssertEqual(huOpts?["v2ray-http-upgrade-fast-open"] as? Bool, true)
        XCTAssertNil(huOpts?["max-early-data"], "httpupgrade＋ed 不写 max-early-data")
        XCTAssertEqual(vlessHU.nodes[0]["network"] as? String, "ws")

        let vlessWS = self.decode(
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&type=ws"
                + "&security=tls&sni=example.invalid&host=ws.example.invalid&path=%2Fvw&eh=Early-Header#vl-ws-eh")
        let wsOpts = vlessWS.nodes[0]["ws-opts"] as? [String: Any]
        XCTAssertEqual(wsOpts?["early-data-header-name"] as? String, "Early-Header")

        let trojanED = self.decode(
            "trojan://password@example.invalid:443?type=ws&host=tw.example.invalid&path=%2Ftw&ed=2048#tr-ed")
        let trOpts = trojanED.nodes[0]["ws-opts"] as? [String: Any]
        XCTAssertNil(trOpts?["max-early-data"], "trojan 不处理 ed")
        XCTAssertNil(trOpts?["early-data-header-name"], "trojan 不处理 eh")

        let badED = self.decode(
            "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&type=ws&ed=abc#vl-bad-ed")
        XCTAssertEqual(badED.nodes.count, 0, "vless ws 的 ed 非整数 → 整行跳过")
        XCTAssertEqual(badED.skippedLineCount, 1)
    }

    func testVMessV2rayNEdInPathIsRemoved() {
        let json =
            "vmess://eyJ2IjoiMiIsInBzIjoidm0td3MtZWRwYXRoIiwiYWRkIjoiZXhhbXBsZS5pbnZhbGlkIiwicG9ydCI6IjQ0MyIsImlkIjoiMDAwMDAwMDAtMDAwMC0wMDAwLTAwMDAtMDAwMDAwMDAwMDAwIiwiYWlkIjoiMCIsInNjeSI6ImF1dG8iLCJuZXQiOiJ3cyIsInR5cGUiOiJub25lIiwiaG9zdCI6ImV4YW1wbGUuaW52YWxpZCIsInBhdGgiOiIvP2VkPTIwNDgiLCJ0bHMiOiJ0bHMiLCJzbmkiOiJleGFtcGxlLmludmFsaWQiLCJhbHBuIjoiIn0="
        let result = self.decode(json)

        let wsOpts = result.nodes[0]["ws-opts"] as? [String: Any]
        XCTAssertEqual(wsOpts?["path"] as? String, "/", "path 查询串中的 ed 删除后回写")
        XCTAssertEqual(wsOpts?["max-early-data"] as? Int, 2048)
        XCTAssertEqual(wsOpts?["early-data-header-name"] as? String, "Sec-WebSocket-Protocol")
    }

    // MARK: - vless 主机整体 base64／vmess AEAD

    func testVlessHostBase64ReplacedBeforeParse() {
        let host = Data("example.invalid:443".utf8).base64EncodedString()
        let result = self
            .decode("vless://00000000-0000-0000-0000-000000000000@\(host)?encryption=none&type=tcp#vl-host-b64")

        XCTAssertEqual(result.nodes.count, 1)
        XCTAssertEqual(result.nodes[0]["server"] as? String, "example.invalid")
        XCTAssertEqual(result.nodes[0]["port"] as? Int, 443)
    }

    func testVMessAEADShareLinkFormParses() {
        let result = self.decode(
            "vmess://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls"
                +
                "&sni=example.invalid&type=ws&host=vm.example.invalid&path=%2Fvm&flow=XTLS-RPRX-VISION&packetEncoding=none#vm-aead")

        XCTAssertEqual(result.nodes.count, 1)
        let node = result.nodes[0]
        XCTAssertEqual(node["name"] as? String, "vm-aead")
        XCTAssertEqual(node["type"] as? String, "vmess")
        XCTAssertEqual(node["uuid"] as? String, "00000000-0000-0000-0000-000000000000")
        XCTAssertEqual(node["alterId"] as? Int, 0)
        XCTAssertEqual(node["cipher"] as? String, "none", "encryption 覆盖缺省 auto")
        XCTAssertEqual(node["tls"] as? Bool, true)
        XCTAssertNil(node["xudp"], "packetEncoding=none 不写 xudp")
        XCTAssertNil(node["packet-addr"])
        XCTAssertNil(node["flow"], "vmess AEAD 分支不消费 flow（与内核一致）")
        XCTAssertEqual((node["ws-opts"] as? [String: Any])?["path"] as? String, "/vm")
    }

    func testVMessJSONPSNotStringSkipsLine() {
        let json = #"vmess://eyJwcyI6MTIzfQ=="#
        let result = self.decode(json)

        XCTAssertEqual(result.nodes.count, 0, "ps 非字符串（数字）整行跳过（内核口径）")
        XCTAssertEqual(result.skippedLineCount, 1)
    }

    // MARK: - 计数与空输入

    func testRecognizedCountsPerScheme() {
        let result = self.decode([self.ssLine, self.ssLine, self.trojanLine].joined(separator: "\n"))
        XCTAssertEqual(result.recognizedCounts["ss"], 2)
        XCTAssertEqual(result.recognizedCounts["trojan"], 1)
    }

    func testEmptyTextYieldsNoNodesAndNoLinkLine() {
        let result = self.decode("")
        XCTAssertTrue(result.nodes.isEmpty)
        XCTAssertFalse(result.sawLinkLine)
        XCTAssertEqual(result.skippedLineCount, 0)
        XCTAssertFalse(result.isBase64Wrapped)
    }

    // MARK: - V2 辅助：按环境变量落盘解码产物（默认不落盘）

    func testDumpDecodedNodesForKernelVerification() throws {
        let dumpDirectory = ProcessInfo.processInfo.environment["CBX_DUMP_DECODED_NODES_DIR"]
        guard let dumpDirectory, !dumpDirectory.isEmpty else { return }
        let url = URL(fileURLWithPath: dumpDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)

        let cases: [String: String] = [
            "t1-five-schemes": self.fiveSchemeText,
            "t11-legacy-ss": [
                "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-pad",
                "ss://YWVzLTI1Ni1nY206cGF+c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg#legacy-nopad",
                "ss://YWVzLTI1Ni1nY206cGF-c3NAZXhhbXBsZS5pbnZhbGlkOjgzODg=#legacy-urlsafe",
            ].joined(separator: "\n"),
            "t14-transports": [
                "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=ws&host=ws.example.invalid&path=%2Fws&ed=2048&eh=Sec-WebSocket-Protocol#vl-ws",
                "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=reality&pbk=EF0pOQbqF6Upv0i3cX5mLmCTY3y44mXS-rOp6pqzPhA&sid=abcd&fp=chrome&serviceName=grpc-svc&packetEncoding=packet&type=grpc#vl-grpc",
                "vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=xhttp&path=%2Fxh&host=xh.example.invalid&mode=auto#vl-xhttp",
                "trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=ws&host=tw.example.invalid&path=%2Ftw&ed=2048#tr-ws",
                "hysteria2://password@example.invalid:4443,8443/?sni=example.invalid&insecure=1#hy2-hop",
            ].joined(separator: "\n"),
        ]
        for (name, text) in cases {
            let result = RegionProviderLinkDecoder.decode(text)
            let payload = try JSONSerialization.data(
                withJSONObject: result.nodes, options: [.sortedKeys, .withoutEscapingSlashes])
            try payload.write(to: url.appendingPathComponent("\(name).json"), options: .atomic)
        }
    }
}

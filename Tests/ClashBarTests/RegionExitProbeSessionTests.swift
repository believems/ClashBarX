import Foundation
import ProxyHelperShared
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.2：隔离探测实例——蓝图 YAML 生成、端口规划、三态判定、会话编排
/// （成员读回不等于目标判不可判定、端口被抢换端口重试、耗尽报未知）、无特权进程
/// 生命周期与按身份清理残留。全部用替身（假进程、假控制器、假验证器、假端口检查）。
final class RegionExitProbeSessionTests: XCTestCase {
    private let fixedCredential = RegionProbeCredential(username: "fixeduser", password: "fixedpass")

    // MARK: - 配置生成

    /// 单成员组：use＋精确转义 filter＋empty-fallback: REJECT；节点名中的正则元字符被转义。
    func testComposerEscapesNodeNameInFilter() {
        let blueprint = self.makeBlueprint(nodeNames: ["Node.A (上海)"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("filter: '^Node\\.A \\(上海\\)$'"), yaml)
        XCTAssertTrue(yaml.contains("empty-fallback: REJECT"))
        XCTAssertTrue(yaml.contains("use: ['CBX-RP-snapshot']"))
        XCTAssertTrue(yaml.contains("hidden: true"))
    }

    /// YAML 单引号：节点名内嵌单引号加倍；凭据与 secret 同样单引号包裹。
    func testComposerSingleQuotesNamesAndCredentials() {
        let blueprint = self.makeBlueprint(nodeNames: ["It's"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("filter: '^It''s$'"), yaml)
        XCTAssertTrue(yaml.contains("username: 'fixeduser'"))
        XCTAssertTrue(yaml.contains("secret: 'fixed-secret'"))
    }

    /// 固定形态：无 TUN、无选择缓存、无局域网、无默认入站；控制器回环＋随机 secret；
    /// 监听 type mixed＋listen 127.0.0.1＋proxy 绑单成员组＋users；其他流量 MATCH,REJECT。
    func testComposerFixedShape() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1", "N2"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("tun:\n  enable: false"))
        XCTAssertTrue(yaml.contains("store-selected: false"))
        XCTAssertTrue(yaml.contains("allow-lan: false"))
        XCTAssertFalse(yaml.contains("mixed-port"))
        XCTAssertFalse(yaml.contains("socks-port"))
        XCTAssertTrue(yaml.contains("external-controller: '127.0.0.1:19000'"))
        XCTAssertTrue(yaml.contains("    type: mixed\n    listen: 127.0.0.1\n    port: 17920\n    proxy: 'CBX-RP-G0'"))
        XCTAssertTrue(yaml.contains("    users:\n      - username: 'fixeduser'"))
        XCTAssertTrue(yaml.hasSuffix("rules:\n  - MATCH,REJECT\n"))
        // JSON 对象串平铺进 inline payload。
        XCTAssertTrue(yaml.contains("    payload:\n      - {\"name\":\"N1\"}"))
    }

    /// 等价环境嵌入：DNS（nameserver、proxy-server 通道、既有按域策略）与企业代理节点
    /// （dialer-proxy 引用可解析）；按域策略按地址列表形态复刻主核既有条目并合并
    /// 前置代理域名导向 system（I-3）。
    func testComposerEmbedsEnvironment() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53", "198.51.100.53"],
                proxyServerNameservers: ["198.51.100.53"],
                nameserverPolicy: ["existing.example": ["8.8.4.4"]],
                proxyServerNameserverPolicy: nil),
            corpProxy: .active(RegionProbeCorpProxySummary(
                nodeName: "clashbarx-corp-forward-proxy",
                host: "proxy.corp.example",
                port: 8080,
                username: "u",
                password: "p")))
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: environment)
        XCTAssertTrue(yaml.contains("  enable: true"))
        XCTAssertTrue(yaml.contains("    - '192.0.2.53'"))
        XCTAssertTrue(yaml.contains("    - '198.51.100.53'"))
        // 无 geosite: 键时不引用 geodata（C1：无需 geodata 供给）。
        XCTAssertFalse(
            RegionExitProbeConfigComposer.composeWithDiagnostics(
                blueprint: blueprint, environment: environment).referencesGeodata)
        // proxy-server 解析通道与主核有效值一致。
        XCTAssertTrue(yaml.contains("  proxy-server-nameserver:\n    - '198.51.100.53'"))
        // 按域策略（列表形态复刻）：主核既有条目合并＋前置代理域名导向 system。
        XCTAssertTrue(yaml.contains("  nameserver-policy:"))
        XCTAssertTrue(yaml.contains("    'existing.example':\n      - '8.8.4.4'"))
        XCTAssertTrue(yaml.contains("    'proxy.corp.example':\n      - 'system'"))
        XCTAssertTrue(yaml.contains("  proxy-server-nameserver-policy:"))
        XCTAssertTrue(yaml.contains("    'proxy.corp.example':\n      - 'system'"))
        XCTAssertTrue(yaml.contains("  - name: 'clashbarx-corp-forward-proxy'"))
        XCTAssertTrue(yaml.contains("    server: 'proxy.corp.example'"))
        XCTAssertTrue(yaml.contains("    port: 8080"))
        XCTAssertTrue(yaml.contains("    username: 'u'"))
    }

    /// 列表形态按域策略的完整复刻：单元素列表（单地址归一）与多元素列表逐条写入，
    /// 与主核摘要逐值一致（l4-envsummary）。
    func testComposerEmbedsListPolicyValues() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: ["198.51.100.53"],
                nameserverPolicy: [
                    "scalar.example": ["8.8.4.4"],
                    "pool.example": ["198.51.100.53", "203.0.113.53"],
                    "empty.example": [],
                ],
                proxyServerNameserverPolicy: ["pool.example": ["198.51.100.53", "203.0.113.53"]]),
            corpProxy: .absent)
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: environment)
        XCTAssertTrue(yaml.contains("  nameserver-policy:"))
        XCTAssertTrue(yaml.contains("    'scalar.example':\n      - '8.8.4.4'"))
        XCTAssertTrue(yaml.contains("    'pool.example':\n      - '198.51.100.53'\n      - '203.0.113.53'"))
        // 空地址列表显式写流式空序列（裸键名行会被解析为 null 值，不是空列表）。
        XCTAssertTrue(yaml.contains("    'empty.example': []"))
        XCTAssertTrue(yaml.contains("  proxy-server-nameserver-policy:"))
        XCTAssertTrue(yaml.contains("    'pool.example':\n      - '198.51.100.53'\n      - '203.0.113.53'"))
        // 复刻后经 Yams 回读：按域策略与主核摘要逐值一致（列表形态，含空列表）。
        let dnsSection = (try? Yams.load(yaml: yaml) as? [String: Any])?["dns"] as? [String: Any]
        let reparsed = RegionLockEnvironmentSampler.addressListPolicy(
            dnsSection?["nameserver-policy"] as? [String: Any] ?? [:])
        XCTAssertEqual(reparsed, environment.dns?.nameserverPolicy)
    }

    /// 主核未设 proxy-server 通道时探测实例同样不设置该字段（等价）。
    func testComposerOmitsProxyServerChannelWhenMainCoreOmitsIt() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["192.0.2.53"]),
            corpProxy: .absent)
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: environment)
        XCTAssertFalse(yaml.contains("proxy-server-nameserver:"))
        XCTAssertFalse(yaml.contains("nameserver-policy:"))
        XCTAssertTrue(yaml.contains("  enable: true"))
    }

    /// mihomo 实测约束（I-3）：按域 proxy-server 策略非空时必须伴随非空解析通道
    /// 列表，否则配置拒载——作曲器在无列表时省略该策略（配置保持可加载），
    /// 企业代理域名仍进 nameserver-policy。
    func testComposerOmitsProxyServerPolicyWhenChannelListIsMissing() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: nil,
                nameserverPolicy: nil,
                proxyServerNameserverPolicy: ["stale.example": ["system"]]),
            corpProxy: .active(RegionProbeCorpProxySummary(
                nodeName: "corp",
                host: "proxy.corp.example",
                port: 8080,
                username: nil,
                password: nil)))
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: environment)
        XCTAssertTrue(yaml.contains("  nameserver-policy:"))
        XCTAssertTrue(yaml.contains("    'proxy.corp.example':\n      - 'system'"))
        XCTAssertFalse(yaml.contains("proxy-server-nameserver-policy"))
        XCTAssertFalse(yaml.contains("proxy-server-nameserver:"))
    }

    /// l4-probe-dns：DNS 按域策略的 rule-set: 键剔除——探测实例不含 rule-providers，引用
    /// 规则集的策略键会让 mihomo -t 拒载（not found rule-set）→ 预检失败 → 全节点未知；
    /// geosite: 键与普通域名键原样保留，剔除键数记入合成结果（不静默）。
    func testComposerDropsRuleSetPolicyKeysAndReportsCount() throws {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: ["198.51.100.53"],
                nameserverPolicy: [
                    "geosite:cn": ["192.0.2.53"],
                    "rule-set:ai": ["rcode://success"],
                    "rule-set:download,safe,google,media,proxy-lite": ["192.0.2.53"],
                    "example.com": ["198.51.100.53"],
                ],
                proxyServerNameserverPolicy: [
                    "rule-set:media": ["192.0.2.53"],
                    "geosite:private": ["system"],
                ]),
            corpProxy: .absent)
        let composition = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: blueprint, environment: environment)
        // 三个 rule-set: 键（nameserver-policy 两个＋proxy-server-nameserver-policy 一个）。
        XCTAssertEqual(composition.droppedRuleSetPolicyKeyCount, 3)
        XCTAssertFalse(composition.yaml.contains("rule-set:"))
        XCTAssertTrue(composition.yaml.contains("    'geosite:cn':\n      - '192.0.2.53'"))
        XCTAssertTrue(composition.yaml.contains("    'example.com':\n      - '198.51.100.53'"))
        XCTAssertTrue(composition.yaml.contains("    'geosite:private':\n      - 'system'"))
        // Yams 回读复核：两个按域策略的键集合均无 rule-set: 前缀，其余键逐值保留。
        let root = try XCTUnwrap(Yams.load(yaml: composition.yaml) as? [String: Any])
        let dns = root["dns"] as? [String: Any] ?? [:]
        let nameserverPolicy = try XCTUnwrap(dns["nameserver-policy"] as? [String: Any])
        XCTAssertEqual(Set(nameserverPolicy.keys), ["geosite:cn", "example.com"])
        XCTAssertEqual(nameserverPolicy["geosite:cn"] as? [String], ["192.0.2.53"])
        XCTAssertEqual(nameserverPolicy["example.com"] as? [String], ["198.51.100.53"])
        let proxyPolicy = try XCTUnwrap(dns["proxy-server-nameserver-policy"] as? [String: Any])
        XCTAssertEqual(Set(proxyPolicy.keys), ["geosite:private"])
    }

    /// 无 rule-set: 键时剔除计数如实为零（不误报），geosite: 与普通域名键逐值保留。
    func testComposerReportsZeroDroppedRuleSetKeysWhenAbsent() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                nameserverPolicy: ["geosite:cn": ["192.0.2.53"], "example.com": ["198.51.100.53"]]),
            corpProxy: .absent)
        let composition = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: blueprint, environment: environment)
        XCTAssertEqual(composition.droppedRuleSetPolicyKeyCount, 0)
        XCTAssertTrue(composition.referencesGeodata, "geosite: 键在即引用 geodata")
        XCTAssertTrue(composition.yaml.contains("    'geosite:cn':\n      - '192.0.2.53'"))
        XCTAssertTrue(composition.yaml.contains("    'example.com':\n      - '198.51.100.53'"))
    }

    /// I1（复验）：rule-set: 前缀匹配大小写不敏感——mihomo 对 `Rule-Set:AI`／
    /// `RULE-SET:download` 同样按规则集解析并报 not found rule-set，须一并剔除；
    /// geosite: 键保留并置 referencesGeodata（C1：探测目录需要 geodata 供给）。
    func testComposerDropsRuleSetPolicyKeysCaseInsensitivelyAndFlagsGeodata() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                nameserverPolicy: [
                    "Rule-Set:AI": ["rcode://success"],
                    "RULE-SET:download": ["192.0.2.53"],
                    "geosite:cn": ["192.0.2.53"],
                ],
                proxyServerNameserverPolicy: ["Rule-Set:media": ["192.0.2.53"]]),
            corpProxy: .absent)
        let composition = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: blueprint, environment: environment)
        XCTAssertEqual(composition.droppedRuleSetPolicyKeyCount, 3, "大小写变体一并剔除")
        XCTAssertFalse(composition.yaml.lowercased().contains("rule-set:"))
        XCTAssertTrue(composition.referencesGeodata, "保留 geosite: 键即引用 geodata")
        XCTAssertTrue(composition.yaml.contains("    'geosite:cn':\n      - '192.0.2.53'"))
    }

    /// C1：会话把「配置引用 geosite 而未获供给」记入诊断（替身供给为空）。
    func testSessionRecordsMissingGeodataWhenReferencedButNotSupplied() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        let environment = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                nameserverPolicy: ["geosite:cn": ["192.0.2.53"]]),
            corpProxy: .absent)
        var options = RegionProbeSessionOptions()
        options.geodataDirectory = URL(fileURLWithPath: "/nonexistent-geodata")
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: environment,
            dependencies: harness.dependencies,
            options: options)
        XCTAssertEqual(session.entries.count, 1)
        XCTAssertEqual(
            session.startupDiagnostics.missingGeodataFileNames, ["GeoSite.dat"],
            "引用 geosite 而未供给须留痕")
        await session.close()
    }

    /// 预检失败诊断贯通（替身）：会话把 launch 抛出的预检内核错误行带进 startupDiagnostics，
    /// 节点结果仍按 unknown(startupFailed) 归账（不改账本口径）。
    func testSessionCarriesPreflightFailureCoreErrorLines() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        let coreErrorLines = [#"time="2027-01-02T15:36:12+08:00" level=error msg="not found rule-set: ai""#]
        harness.processLog.launchError = RegionProbeCoreProcessError.preflightFailed(coreErrorLines: coreErrorLines)
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.startupFailed))
        XCTAssertEqual(session.startupDiagnostics.preflightCoreErrorLines, coreErrorLines)
        await session.close()
    }

    /// M1（复验）：诊断去重签名对内核错误行剥离 time="..." 前缀——同一错误两次失败的
    /// 时间戳不同仍视为同一内容；内容变化（增行／键数／缺失清单）签名不同。
    func testStartupDiagnosticsSignatureIgnoresKernelTimestamps() {
        var first = RegionProbeStartupDiagnostics()
        first.preflightCoreErrorLines = [
            #"time="2027-01-02T15:36:12+08:00" level=error msg="not found rule-set: ai""#,
        ]
        var second = RegionProbeStartupDiagnostics()
        second.preflightCoreErrorLines = [
            #"time="2027-01-02T16:00:00+08:00" level=error msg="not found rule-set: ai""#,
        ]
        XCTAssertEqual(
            first.logDeduplicationSignature, second.logDeduplicationSignature,
            "仅 time= 时间戳不同视为同一内容")
        second.preflightCoreErrorLines.append(#"level=error msg="another failure""#)
        XCTAssertNotEqual(first.logDeduplicationSignature, second.logDeduplicationSignature)
        var missingOnly = RegionProbeStartupDiagnostics()
        missingOnly.missingGeodataFileNames = ["GeoSite.dat"]
        XCTAssertNotEqual(first.logDeduplicationSignature, missingOnly.logDeduplicationSignature)
        // 无 time 前缀的行原样参与签名。
        var plain = RegionProbeStartupDiagnostics()
        plain.preflightCoreErrorLines = [#"level=error msg="not found rule-set: ai""#]
        XCTAssertEqual(plain.logDeduplicationSignature, first.logDeduplicationSignature)
    }

    /// 拿不到环境摘要：DNS 关闭（系统解析），无企业代理段。
    func testComposerWithoutEnvironmentDisablesDNS() {
        let blueprint = self.makeBlueprint(nodeNames: ["N1"])
        let yaml = RegionExitProbeConfigComposer.compose(blueprint: blueprint, environment: nil)
        XCTAssertTrue(yaml.contains("dns:\n  enable: false"))
        XCTAssertFalse(yaml.contains("nameserver:"))
        XCTAssertFalse(yaml.contains("proxies:"))
        // inline 快照提供者仍在（成员来源与 DNS 环境无关）。
        XCTAssertTrue(yaml.contains("proxy-providers:"))
    }

    /// 逐监听随机凭据：两次生成不相等（生产生成器）。
    func testRandomCredentialGeneratorProducesDistinctCredentials() {
        let generator = RegionProbeRandomCredentialGenerator()
        let first = generator.makeListenerCredential()
        let second = generator.makeListenerCredential()
        XCTAssertNotEqual(first, second)
        XCTAssertNotEqual(first.password, second.password)
        XCTAssertFalse(first.password.isEmpty)
        XCTAssertNotEqual(generator.makeControllerSecret(), generator.makeControllerSecret())
        XCTAssertNotNil(first.proxyAuthorizationHeader)
    }

    /// 组名冲突：节点名撞默认前缀时换随机前缀。
    func testNameAllocatorEscapesCollision() {
        let names = RegionProbeNameAllocator.allocate(nodeNames: ["CBX-RP-G0", "普通节点"])
        XCTAssertNotEqual(names.provider, "CBX-RP-snapshot")
        XCTAssertEqual(names.groups.count, 2)
        XCTAssertFalse(names.groups.contains("CBX-RP-G0"))
        XCTAssertEqual(names.groups[1], names.listeners[1].replacingOccurrences(of: "L", with: "G"))
    }

    // MARK: - 纯逻辑判定

    func testListenerVerificationJudgeStates() {
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: 200),
            .verified)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 200, wrongAuth: 403, correctAuth: 200),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 200, correctAuth: 200),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: nil, wrongAuth: nil, correctAuth: nil),
            .notOwned)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: nil),
            .upstreamUnreachable)
        XCTAssertEqual(
            RegionProbeListenerVerificationJudge.judge(noAuth: 407, wrongAuth: 403, correctAuth: 502),
            .upstreamUnreachable)
    }

    func testPortPlannerHintOrderCursorAndExhaustion() {
        let window = RegionProbePortWindow(base: 17920, size: 8)
        // 提示优先：A 用提示 17925，B 从游标顺序扫描。
        let nodes = [
            RegionProbeTargetNode(name: "A", nodeJSON: "{}", identity: "id-a", portHint: 17925),
            RegionProbeTargetNode(name: "B", nodeJSON: "{}", identity: "id-b", portHint: 99),
        ]
        let assignment = RegionProbePortPlanner.plan(
            nodes: nodes,
            window: window,
            cursor: 17920,
            taken: [17920],
            isLocallyAvailable: { _ in true })
        XCTAssertEqual(assignment.ports["A"], 17925)
        XCTAssertEqual(assignment.ports["B"], 17921)
        XCTAssertTrue(assignment.exhaustedNodes.isEmpty)
        XCTAssertEqual(assignment.cursor, 17922)

        // 窗口耗尽：全部不可用 → 节点判耗尽。
        let exhausted = RegionProbePortPlanner.plan(
            nodes: nodes,
            window: window,
            cursor: 17920,
            taken: [],
            isLocallyAvailable: { _ in false })
        XCTAssertTrue(exhausted.ports.isEmpty)
        XCTAssertEqual(exhausted.exhaustedNodes, ["A", "B"])
    }

    // MARK: - 等价性评估

    func testEquivalenceAssessment() {
        // 整段拿不到 → 不可证。
        XCTAssertFalse(RegionProbeEquivalence.assess(main: nil).isProven)
        // 任一字段 nil（字段级拿不到）→ 不可证（I-5）：DNS 缺、企业代理状态缺都不行。
        XCTAssertFalse(RegionProbeEquivalence.assess(
            main: RegionProbeEnvironmentSummary(dns: nil, corpProxy: .absent)).isProven)
        XCTAssertFalse(RegionProbeEquivalence.assess(
            main: RegionProbeEnvironmentSummary(
                dns: RegionProbeDNSSummary(isEnabled: false, nameservers: []),
                corpProxy: nil)).isProven)
        // 「主核已禁用 DNS」＋「确认无企业代理」的显式形态 → 完备，可证。
        let disabled = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: false, nameservers: []),
            corpProxy: .absent)
        XCTAssertTrue(RegionProbeEquivalence.assess(main: disabled).isProven)
        // 摘要带回环 DNS → 不可证且不嵌入。
        let loopback = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["127.0.0.1"]),
            corpProxy: .absent)
        let loopbackAssessment = RegionProbeEquivalence.assess(main: loopback)
        XCTAssertFalse(loopbackAssessment.isProven)
        XCTAssertNil(loopbackAssessment.embedded)
        // proxy-server 解析通道带回环 → 不可证。
        let channelLoopback = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: ["127.0.0.1"]),
            corpProxy: .absent)
        XCTAssertFalse(RegionProbeEquivalence.assess(main: channelLoopback).isProven)
        // 企业代理主机为回环 → 不可证。
        let corpLoopback = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: false, nameservers: []),
            corpProxy: .active(RegionProbeCorpProxySummary(
                nodeName: "corp",
                host: "127.0.0.1",
                port: 1,
                username: nil,
                password: nil)))
        XCTAssertFalse(RegionProbeEquivalence.assess(main: corpLoopback).isProven)
        // 按域 proxy-server 策略非空而无通道列表（mihomo 拒载形态，不可能来自
        // 运行中的主核）→ 不可证。
        let inconsistent = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(
                isEnabled: true,
                nameservers: ["192.0.2.53"],
                proxyServerNameservers: nil,
                proxyServerNameserverPolicy: ["a.example": ["system"]]),
            corpProxy: .absent)
        XCTAssertFalse(RegionProbeEquivalence.assess(main: inconsistent).isProven)
        // 摘要可用且比对通过 → 可证并嵌入。
        let main = RegionProbeEnvironmentSummary(
            dns: RegionProbeDNSSummary(isEnabled: true, nameservers: ["192.0.2.53"]),
            corpProxy: .absent)
        let ok = RegionProbeEquivalence.assess(main: main)
        XCTAssertTrue(ok.isProven)
        XCTAssertEqual(ok.embedded, main)
        // 注入比对判不等 → 不可证（嵌入仍为摘要本身）。
        let rejected = RegionProbeEquivalence.assess(
            main: main,
            judge: { _, _ in false })
        XCTAssertFalse(rejected.isProven)
    }

    // MARK: - 会话编排（替身）

    /// 就绪路径：读回恰为目标＋三态全符合 → ready；端口从基址顺序分配。
    func testSessionStartHappyPath() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 2)
        XCTAssertEqual(session.entries[0].port, 17920)
        XCTAssertEqual(session.entries[1].port, 17921)
        XCTAssertEqual(session.entries[0].credential, self.fixedCredential)
        XCTAssertEqual(session.portHints["id-NodeA"], 17920)
        XCTAssertTrue(session.isDialEnvironmentEquivalent)
        XCTAssertEqual(harness.processLog.totalLaunchCount, 1)
        XCTAssertTrue(harness.processLog.processes.allSatisfy { $0.terminatedCount == 0 })
        await session.close()
        XCTAssertEqual(harness.processLog.processes.first?.terminatedCount, 1)
    }

    /// 成员读回不等于目标 → 不可判定（重名不猜，重试无益）。
    func testSessionReadbackMismatchIsIndeterminable() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // NodeB 的组读回多出一个成员。
        harness.controller.membersByGroup["CBX-RP-G1"] = ["NodeB", "Intruder"]
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 1)
        XCTAssertEqual(session.entries.first?.nodeName, "NodeA")
        let bReport = session.nodeReports.first { $0.node.name == "NodeB" }
        XCTAssertEqual(bReport?.state, .indeterminable)
        await session.close()
    }

    /// 批内重名与内置策略名 → 不可判定。
    func testSessionDuplicateAndBuiltinNamesAreIndeterminable() async throws {
        let nodes = [
            RegionProbeTargetNode(name: "Same", nodeJSON: "{}", identity: "id-1"),
            RegionProbeTargetNode(name: "Same", nodeJSON: "{}", identity: "id-2"),
            RegionProbeTargetNode(name: "DIRECT", nodeJSON: "{}", identity: "id-3"),
        ]
        let harness = self.makeHarness(nodeNames: [])
        let session = try await RegionExitProbeSession.start(
            nodes: nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.filter { $0.state == .indeterminable }.count, 3)
        XCTAssertEqual(harness.processLog.totalLaunchCount, 0)
        await session.close()
    }

    /// 端口被抢：换端口重试（重建进程），已验证节点保留端口并复验。
    func testSessionPortStolenRetriesWithNewPort() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // 17920 是 NodeA 的首 allocation：表现为外部占用者（无凭据也 200）。
        harness.verifier.foreignPorts = [17920]
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertEqual(session.entries.count, 2)
        let entryA = session.entries.first { $0.nodeName == "NodeA" }
        XCTAssertEqual(entryA?.port, 17922)
        XCTAssertEqual(session.entries.first { $0.nodeName == "NodeB" }?.port, 17921)
        // 换端口重试＝销毁重建：两次 launch，第一次进程被 terminate。
        XCTAssertEqual(harness.processLog.totalLaunchCount, 2)
        XCTAssertEqual(harness.processLog.processes.first?.terminatedCount, 1)
        await session.close()
    }

    /// 轮数耗尽仍无法验证归属 → 端口冲突未知。
    func testSessionPortConflictAfterRoundsExhausted() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.verifier.allForeign = true
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.portConflict))
        XCTAssertEqual(harness.processLog.totalLaunchCount, 3)
        await session.close()
    }

    /// 窗口内无可用端口 → 端口耗尽未知，不起核。
    func testSessionPortExhaustedReportsUnknownWithoutLaunch() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.portChecker.allUnavailable = true
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.portExhausted))
        XCTAssertEqual(harness.processLog.totalLaunchCount, 0)
        await session.close()
    }

    /// 进程启动失败 → 全部未知（startupFailed），不影响主核。
    func testSessionLaunchFailureReportsUnknown() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.processLog.launchError = RegionProbeCoreProcessError.launchFailed
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.startupFailed))
        await session.close()
    }

    /// 控制器不就绪 → 全部未知（startupFailed）。
    func testSessionControllerNotReadyReportsUnknown() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        harness.controller.versionResult = nil
        var options = RegionProbeSessionOptions()
        options.controllerReadyTimeout = 0.2
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies,
            options: options)
        XCTAssertEqual(session.nodeReports.first?.state, .unknown(.startupFailed))
        await session.close()
    }

    /// 主核摘要拿不到 → 等价性不可证（会话照常起，核验层判未知）。
    /// 主核摘要拿不到 → 等价性不可证：节点记 environmentUnequivalent、不产生探测入口，
    /// 且不发起 correctAuth（I-2：那一步会向 connectTarget 建隧道）。
    func testSessionEnvironmentUnavailableIsNotEquivalent() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: nil,
            dependencies: harness.dependencies)
        XCTAssertFalse(session.isDialEnvironmentEquivalent)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(session.nodeReports.filter { $0.state == .unknown(.environmentUnequivalent) }.count, 2)
        XCTAssertEqual(harness.verifier.correctAuthRequestCount, 0)
        await session.close()
    }

    /// 字段级拿不到（DNS 摘要缺失）同样不可证（I-5）。
    func testSessionIncompleteEnvironmentIsNotEquivalent() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA"])
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: RegionProbeEnvironmentSummary(dns: nil, corpProxy: .absent),
            dependencies: harness.dependencies)
        XCTAssertFalse(session.isDialEnvironmentEquivalent)
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertEqual(harness.verifier.correctAuthRequestCount, 0)
        await session.close()
    }

    /// I-1：重试轮起核失败时，上一轮已验证（.ready）的节点不得残留——全部清为
    /// startupFailed，entries 为空（陈旧条目的端口已随进程释放，不得外发凭据）。
    func testSessionRetryRoundLaunchFailureClearsStaleReadyEntries() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // 首轮 NodeA 的端口被外部占用 → 需要第二轮（NodeB 首轮即 .ready）。
        harness.verifier.foreignPorts = [17920]
        // 第二个进程起核即抛错。
        harness.processLog.failFromProcessIndex = 1
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        XCTAssertTrue(session.entries.isEmpty, "陈旧 ready 条目必须被清空")
        XCTAssertTrue(session.nodeReports.allSatisfy { $0.state == .unknown(.startupFailed) })
        XCTAssertEqual(harness.processLog.totalLaunchCount, 1)
        XCTAssertEqual(harness.processLog.processes.count, 2)
        await session.close()
    }

    /// Min-1：控制器不就绪且轮数未耗尽 → 逐轮换控制器端口重试（每轮重新分配并
    /// 按新端口重建控制器、销毁重建进程）；轮数耗尽才按启动失败定局。
    func testSessionControllerNotReadyRetriesWithFreshControllerPort() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        harness.controller.versionResult = nil
        let allocator = PortRecorder(base: 19000)
        let controllerPorts = PortRecorder(base: 0)
        let processLog = harness.processLog
        let controller = harness.controller
        let verifier = harness.verifier
        let portChecker = harness.portChecker
        let dependencies = RegionProbeSessionDependencies(
            makeProcess: { processLog.make() },
            makeController: { port, _ in
                controllerPorts.record(port)
                return controller
            },
            listenerVerifier: verifier,
            portChecker: portChecker,
            credentialGenerator: FixedCredentialGenerator(credential: self.fixedCredential),
            equivalenceJudge: nil,
            allocateControllerPort: { allocator.nextPort() })
        var options = RegionProbeSessionOptions()
        options.maxVerificationRounds = 2
        options.controllerReadyTimeout = 0.3
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: dependencies,
            options: options)
        XCTAssertEqual(allocator.ports, [19000, 19001], "每轮应重新分配控制器端口")
        // 首个 0 是空 plannable 之外的占位控制器；随后逐轮按新端口重建。
        XCTAssertEqual(controllerPorts.ports, [0, 19000, 19001], "每轮应按新端口重建控制器")
        XCTAssertEqual(harness.processLog.processes.count, 2, "重试轮应销毁重建进程")
        XCTAssertEqual(harness.processLog.processes.first?.terminatedCount, 1, "重试轮应销毁首轮进程")
        XCTAssertTrue(session.entries.isEmpty)
        XCTAssertTrue(session.nodeReports.allSatisfy { $0.state == .unknown(.startupFailed) })
        await session.close()
        XCTAssertEqual(harness.processLog.processes.last?.terminatedCount, 1, "close 回收末轮进程")
    }

    /// Min-2：重试轮启动失败清状态时保留已判定的 .indeterminable（更精确的原因
    /// 不被 startupFailed 覆盖）。
    func testSessionStartupFailurePreservesIndeterminableVerdicts() async throws {
        let harness = self.makeHarness(nodeNames: ["NodeA", "NodeB"])
        // NodeA 组读回不等于目标 → 不可判定；NodeB 端口被抢 → 进入重试轮后起核失败。
        harness.controller.membersByGroup = ["CBX-RP-G0": ["OtherNode"], "CBX-RP-G1": ["NodeB"]]
        harness.verifier.foreignPorts = [17921]
        harness.processLog.failFromProcessIndex = 1
        let session = try await RegionExitProbeSession.start(
            nodes: harness.nodes,
            binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
            mainEnvironment: harness.environment,
            dependencies: harness.dependencies)
        let reports = session.nodeReports
        if case .indeterminable = reports.first(where: { $0.node.name == "NodeA" })?.state {} else {
            XCTFail("NodeA 应保留不可判定，got \(reports)")
        }
        if case .unknown(.startupFailed) = reports.first(where: { $0.node.name == "NodeB" })?.state {} else {
            XCTFail("NodeB 应为启动失败，got \(reports)")
        }
        await session.close()
    }

    /// I-7：读回／三态验证逐节点检查取消——慢监听下取消不必等整轮。
    func testSessionStartCancellationIsPromptWithSlowVerifier() async throws {
        let harness = self.makeHarness(nodeNames: (0..<20).map { "Node\($0)" })
        harness.verifier.delay = 0.4
        let nodes = harness.nodes
        let environment = harness.environment
        let dependencies = harness.dependencies
        let task = Task {
            try await RegionExitProbeSession.start(
                nodes: nodes,
                binary: URL(fileURLWithPath: "/nonexistent/mihomo"),
                mainEnvironment: environment,
                dependencies: dependencies)
        }
        // 等第一轮进入三态验证（首个慢探测返回后取消）。
        try await Task.sleep(for: .milliseconds(500))
        task.cancel()
        let started = Date()
        do {
            _ = try await task.value
            XCTFail("expected cancellation")
        } catch is CancellationError {
            // 预期：单个节点的验证时长量级内收束，不等 20 个节点 × 3 次慢探测。
        }
        XCTAssertLessThan(Date().timeIntervalSince(started), 2.0, "取消应在单个慢探测内收束")
        XCTAssertTrue(harness.processLog.processes.allSatisfy { !$0.isRunning })
    }

    // MARK: - 无特权进程生命周期（真实文件系统＋脚本二进制）

    /// 复制副本、目录登记与 terminate 回收：进程登记表进出成对，临时目录删除。
    /// 用独立测试子目录作父目录（M-4），不扫真实临时根。
    func testCoreProcessLifecycleWithScriptBinary() async throws {
        let script = try self.makeSleepScript()
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-parent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }
        let process = RegionProbeCoreProcess(parentDirectory: parent)
        let supply = try await process.launch(
            binary: script,
            configYAML: "mode: rule\nrules:\n  - MATCH,REJECT\n",
            preflight: false,
            geodataDirectory: nil)
        XCTAssertTrue(supply.isEmpty, "无 geodata 源时供给为空")
        let pid = try XCTUnwrap(process.processIdentifier)
        XCTAssertTrue(process.isRunning)
        XCTAssertTrue(ServiceDirectSession.liveSessionProcessIdentifiers().contains(pid))
        // 身份文件在目录内（按身份清理的依据）。
        XCTAssertEqual(self.probeDirectories(in: parent).count, 1)

        await process.terminate()
        XCTAssertFalse(process.isRunning)
        XCTAssertNil(process.processIdentifier)
        XCTAssertFalse(ServiceDirectSession.liveSessionProcessIdentifiers().contains(pid))
        XCTAssertTrue(self.probeDirectories(in: parent).isEmpty, "terminate 后临时目录应删除")
    }

    /// C1（复验）：主核 -d 目录内的 geodata 文件复制进探测目录（无关文件不复制）；
    /// 供给清单返回复制成功的文件名。
    func testCoreProcessCopiesGeodataFromMainCoreDirectory() async throws {
        let script = try self.makeSleepScript()
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-parent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }
        let source = parent.appendingPathComponent("main-core")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try Data([0x00]).write(to: source.appendingPathComponent("GeoSite.dat"))
        try Data([0x00]).write(to: source.appendingPathComponent("GeoLite2-Country.mmdb"))
        try Data([0x00]).write(to: source.appendingPathComponent("sub.yaml"))

        let process = RegionProbeCoreProcess(parentDirectory: parent)
        let supply = try await process.launch(
            binary: script,
            configYAML: "mode: rule\n",
            preflight: false,
            geodataDirectory: source)
        XCTAssertEqual(
            Set(supply.copiedFileNames), ["GeoSite.dat", "GeoLite2-Country.mmdb"], "geodata 文件复制成功")
        let probeDirectory = try XCTUnwrap(self.probeDirectories(in: parent).first)
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: probeDirectory.appendingPathComponent("GeoSite.dat").path))
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: probeDirectory.appendingPathComponent("GeoLite2-Country.mmdb").path))
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: probeDirectory.appendingPathComponent("sub.yaml").path),
            "非 geodata 文件不复制")
        await process.terminate()
    }

    /// 按身份清理残留（独立扫描目录，M-4）：存活且可执行文件位于目录内 → 终止＋删
    /// 目录（kill 前再核一次身份，M-1）；已死亡 → 删目录；pid 复用（可执行文件不在
    /// 目录内）→ 不动；kill 前身份变化（pid 被回收复用）→ 不动。
    func testOrphanCleanerScenarios() async throws {
        let script = try self.makeSleepScript()
        let parent = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-parent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }

        // 1) 存活且 ours（快照返回目录内可执行文件）→ 终止＋删除。
        let owned = RegionProbeCoreProcess(parentDirectory: parent)
        _ = try await owned.launch(binary: script, configYAML: "mode: rule\n", preflight: false, geodataDirectory: nil)
        let ownedPID = try XCTUnwrap(owned.processIdentifier)
        // 模拟登记表丢失（应用崩溃后进程仍在跑）。
        ServiceDirectSession.untrackLiveSession(pid: ownedPID)
        let ownedDirectory = try XCTUnwrap(self.probeDirectories(in: parent).first)

        // 2) 已死亡 pid 的目录。
        let deadDirectory = parent
            .appendingPathComponent(RegionProbeCoreProcess.directoryPrefix + "dead-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: deadDirectory, withIntermediateDirectories: true)
        let deadPID: Int32 = 99999
        let deadIdentity = #"{"pid":\#(deadPID)}"#
        try deadIdentity.data(using: .utf8)?
            .write(to: deadDirectory.appendingPathComponent(RegionProbeCoreProcess.identityFileName))

        // 3) pid 复用：目录指向当前测试进程（可执行文件不在该目录内）。
        let recycledDirectory = parent
            .appendingPathComponent(RegionProbeCoreProcess.directoryPrefix + "recycled-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: recycledDirectory, withIntermediateDirectories: true)
        let recycledIdentity = #"{"pid":\#(ProcessInfo.processInfo.processIdentifier)}"#
        try recycledIdentity.data(using: .utf8)?
            .write(to: recycledDirectory.appendingPathComponent(RegionProbeCoreProcess.identityFileName))

        // 4) kill 前身份变化（M-1）：首次快照 ours、复核快照启动时间不同 → 不动。
        let hijackedDirectory = parent
            .appendingPathComponent(RegionProbeCoreProcess.directoryPrefix + "hijacked-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: hijackedDirectory, withIntermediateDirectories: true)
        let hijackedPID: Int32 = 4321
        let hijackedIdentity = #"{"pid":\#(hijackedPID)}"#
        try hijackedIdentity.data(using: .utf8)?
            .write(to: hijackedDirectory.appendingPathComponent(RegionProbeCoreProcess.identityFileName))

        let snapshotCalls = SnapshotCallRecorder()
        let outcome = await RegionProbeOrphanCleaner.clean(RegionProbeOrphanCleaner.Scan(
            directory: parent,
            protectedPids: [],
            processSnapshot: { pid in
                if pid == ownedPID {
                    return CoreProcessInfo(
                        pid: pid,
                        startTime: 100,
                        executablePath: ownedDirectory.appendingPathComponent("mihomo").path,
                        uid: 501)
                }
                if pid == hijackedPID {
                    // 首次（归属核验）＝ours；复核（kill 前）＝已被复用（启动时间变化）。
                    let startTime: UInt64 = snapshotCalls.next(for: pid) == 1 ? 200 : 300
                    return CoreProcessInfo(
                        pid: pid,
                        startTime: startTime,
                        executablePath: hijackedDirectory.appendingPathComponent("mihomo").path,
                        uid: 501)
                }
                return CoreProcessInfo(
                    pid: pid,
                    startTime: 0,
                    executablePath: "/usr/bin/xctest",
                    uid: 501)
            },
            isProcessRunning: { pid in
                pid == ownedPID ? owned.isRunning : pid == deadPID ? false : true
            }))
        XCTAssertTrue(outcome.terminatedProcessIdentifiers.contains(ownedPID), "\(outcome)")
        XCTAssertFalse(owned.isRunning)
        XCTAssertFalse(FileManager.default.fileExists(atPath: ownedDirectory.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: deadDirectory.path))
        XCTAssertTrue(outcome.removedDirectories.contains(deadDirectory.lastPathComponent))
        // pid 复用目录不动。
        XCTAssertTrue(FileManager.default.fileExists(atPath: recycledDirectory.path))
        // kill 前身份变化的目录不动（不误杀被复用的 pid）。
        XCTAssertTrue(FileManager.default.fileExists(atPath: hijackedDirectory.path))
        XCTAssertFalse(outcome.terminatedProcessIdentifiers.contains(hijackedPID))
    }

    // MARK: - 辅助

    private func makeBlueprint(nodeNames: [String]) -> RegionExitProbeBlueprint {
        RegionExitProbeBlueprint(
            controllerPort: 19000,
            controllerSecret: "fixed-secret",
            providerName: "CBX-RP-snapshot",
            nodes: nodeNames.enumerated().map { index, name in
                RegionProbeBlueprintNode(
                    nodeName: name,
                    nodeJSON: #"{"name":"\#(name)"}"#,
                    identity: "id-\(name)",
                    groupName: "CBX-RP-G\(index)",
                    listenerName: "CBX-RP-L\(index)",
                    port: 17920 + index,
                    credential: self.fixedCredential)
            })
    }

    private func makeHarness(nodeNames: [String]) -> RegionProbeHarness {
        RegionProbeHarness(
            nodeNames: nodeNames,
            fixedCredential: self.fixedCredential)
    }

    private func makeSleepScript() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-probe-script-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let script = directory.appendingPathComponent("slow.sh")
        try "#!/bin/sh\nsleep 30\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        return script
    }

    private func probeDirectories(in parent: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil))?
            .filter { $0.lastPathComponent.hasPrefix(RegionProbeCoreProcess.directoryPrefix) } ?? []
    }
}

/// 快照调用计数（按 pid）：区分首次核验与 kill 前复核。
final class SnapshotCallRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var counts: [Int32: Int] = [:]

    func next(for pid: Int32) -> Int {
        self.lock.withLock {
            let value = (self.counts[pid] ?? 0) + 1
            self.counts[pid] = value
            return value
        }
    }
}

/// 端口记录盒（Min-1：断言逐轮控制器端口）。NSLock 盒子。
final class PortRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [Int] = []
    private var next: Int

    init(base: Int) {
        self.next = base
    }

    var ports: [Int] {
        self.lock.withLock { self.items }
    }

    func record(_ port: Int) {
        self.lock.withLock { self.items.append(port) }
    }

    func nextPort() -> Int {
        self.lock.withLock {
            let port = self.next
            self.next += 1
            self.items.append(port)
            return port
        }
    }
}

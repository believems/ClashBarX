import Foundation
import XCTest
import Yams
@testable import ClashBar

/// 订阅合并管道（Issue #3）：覆写优先合并、原位替换、规则集六处联动与失败语义。
final class SubscriptionMergeServiceTests: XCTestCase {
    /// echs-top 模板的脱敏精简结构：锚点 + merge key + 占位 provider + 六处联动的宿主节。
    private let templateYAML = """
    providers: &providers { type: http, interval: 86400, proxy: 直接连接 }
    proxy-providers:
      link1: { <<: *providers, url: '订阅链接1', path: ./providers/link1.yaml }
      link2: { <<: *providers, url: '订阅链接2', path: ./providers/link2.yaml }
    area1: &area1 { use: [link1,link2] }
    download: &download { use: [link2] }
    use: &use { use: [link1] }
    mixed-port: 0
    external-controller: 127.0.0.1:9090
    dns:
      enable: true
      fake-ip-filter:
        - RULE-SET,ads,fake-ip
        - MATCH,fake-ip
      nameserver-policy:
        'rule-set:ai,download': ['rcode://success']
    sniffer:
      skip-domain: ['rule-set:ads,ai,download']
    rule-providers:
      ads: { type: http, behavior: domain, format: mrs, url: 'https://example.com/ads.mrs', path: ./rules/ads.mrs }
    rules:
      - RULE-SET,ads,REJECT
      - MATCH,代理连接
    sub-rules:
      sub-ai: ['MATCH,国外AI']
    """

    private func merge(_ overrideYAML: String) throws -> Node {
        let merged = try SubscriptionMergeService.apply(overrideYAML: overrideYAML, to: self.templateYAML)
        return try XCTUnwrap(Yams.compose(yaml: merged))
    }

    // MARK: - 覆写优先合并

    func testProvidersRedirectTakesOverSection() throws {
        let overrideYAML = """
        proxy-providers:
          jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
        """
        let document = try self.merge(overrideYAML)
        let providers = try XCTUnwrap(document["proxy-providers"]?.mapping)
        // 整节接管：模板占位 provider 全部消失，只剩用户自己的。
        XCTAssertEqual(providers.count, 1)
        XCTAssertEqual(document["proxy-providers"]?["jf_link"]?["url"]?.scalar?.string, "https://user.example.com/sub")
        XCTAssertEqual(document["proxy-providers"]?["jf_link"]?["path"]?.scalar?.string, "./providers/jf.yaml")
    }

    func testAnchorRedefinitionAndUncoveredSectionsFollowTemplate() throws {
        let overrideYAML = """
        area: { use: [jf_link] }
        use: { use: [jf_link] }
        authentication:
          - 'mihomo:secret'
        """
        let document = try self.merge(overrideYAML)
        // 锚点重定义：覆写的顶层键替换模板同名键（area 新增、use 替换），模板未列键原样保留。
        XCTAssertEqual(document["area"]?["use"]?.sequence?.first?.scalar?.string, "jf_link")
        XCTAssertEqual(document["use"]?["use"]?.sequence?.first?.scalar?.string, "jf_link")
        XCTAssertEqual(document["area1"]?["use"]?.sequence?.count, 2)
        XCTAssertEqual(document["mixed-port"]?.scalar?.string, "0")
        XCTAssertEqual(document["authentication"]?.sequence?.first?.scalar?.string, "mihomo:secret")
    }

    /// 原位替换保证锚序：覆写模板前部被引用的锚（download），其后引用不悬空。
    func testInPlaceReplacementKeepsAnchorOrder() throws {
        let overrideYAML = """
        download: &download { use: [jf_link] }
        proxy-providers:
          jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
        use: { use: [jf_link] }
        """
        // 拼接产物本身还要带一个对 *download 的引用来证明顺序可用。
        let merged = try SubscriptionMergeService.apply(
            overrideYAML: overrideYAML,
            to: self.templateYAML + "\nreference: *download\n")
        _ = try Yams.compose(yaml: merged)
        XCTAssertEqual(try self.composeField(merged, key: "download", field: "use"), ["jf_link"])
    }

    private func composeField(_ yaml: String, key: String, field: String) throws -> [String] {
        let document = try XCTUnwrap(Yams.compose(yaml: yaml))
        return document[key]?[field]?.sequence?.compactMap { $0.scalar?.string } ?? []
    }

    // MARK: - 规则集六处联动

    func testRulesetInjectionSixTouchpoints() throws {
        let overrideYAML = """
        inject-rulesets:
          - name: proxy@custom
            behavior: domain
            url: 'https://example.com/custom.mrs'
            rules:
              - 'SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy'
            sub-rules:
              sub-custom-proxy:
                - 'MATCH,代理连接'
            fake-ip: fake-ip
            nameserver-policy:
              - 'rcode://success'
            skip-domain: true
        """
        let document = try self.merge(overrideYAML)

        // ① rule-providers 加定义
        let provider = document["rule-providers"]?["proxy@custom"]
        XCTAssertEqual(provider?["type"]?.scalar?.string, "http")
        XCTAssertEqual(provider?["behavior"]?.scalar?.string, "domain")
        XCTAssertEqual(provider?["format"]?.scalar?.string, "mrs")
        XCTAssertEqual(provider?["url"]?.scalar?.string, "https://example.com/custom.mrs")
        XCTAssertEqual(provider?["path"]?.scalar?.string, "./rules/proxy@custom.mrs")
        XCTAssertEqual(provider?["interval"]?.scalar?.string, "86400")

        // ② rules 行插在首个 MATCH 之前
        let rules = document["rules"]?.sequence?.compactMap { $0.scalar?.string }
        XCTAssertEqual(
            rules,
            ["RULE-SET,ads,REJECT", "SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy", "MATCH,代理连接"])

        // ③ sub-rules 加组
        XCTAssertEqual(
            document["sub-rules"]?["sub-custom-proxy"]?.sequence?.compactMap { $0.scalar?.string },
            ["MATCH,代理连接"])
        XCTAssertEqual(document["sub-rules"]?["sub-ai"]?.sequence?.count, 1)

        // ④ fake-ip-filter 追加
        let fakeIPFilter = document["dns"]?["fake-ip-filter"]?.sequence?.compactMap { $0.scalar?.string }
        XCTAssertEqual(fakeIPFilter?.last, "RULE-SET,proxy@custom,fake-ip")
        XCTAssertEqual(fakeIPFilter?.count, 3)

        // ⑤ nameserver-policy 加键（模板的合并 key 形式保留）
        XCTAssertEqual(
            document["dns"]?["nameserver-policy"]?["rule-set:proxy@custom"]?.sequence?.first?.scalar?.string,
            "rcode://success")

        // ⑥ skip-domain 逗号串内追加
        XCTAssertEqual(
            document["sniffer"]?["skip-domain"]?.sequence?.first?.scalar?.string,
            "rule-set:ads,ai,download,proxy@custom")
    }

    /// 同名规则集以覆写为准：模板定义被覆盖。
    func testRulesetProviderOverridesTemplateDefinition() throws {
        let overrideYAML = """
        inject-rulesets:
          - name: ads
            behavior: domain
            url: 'https://example.com/my-ads.mrs'
        """
        let document = try self.merge(overrideYAML)
        XCTAssertEqual(document["rule-providers"]?["ads"]?["url"]?.scalar?.string, "https://example.com/my-ads.mrs")
    }

    /// skip-domain 是纯字符串（非列表）时也追加。
    func testSkipDomainPlainScalarAppend() throws {
        let template = """
        sniffer:
          skip-domain: 'rule-set:ads'
        """
        let overrideYAML = """
        inject-rulesets:
          - name: proxy@custom
            behavior: domain
            url: 'https://example.com/custom.mrs'
            skip-domain: true
        """
        let merged = try SubscriptionMergeService.apply(overrideYAML: overrideYAML, to: template)
        let document = try XCTUnwrap(Yams.compose(yaml: merged))
        XCTAssertEqual(document["sniffer"]?["skip-domain"]?.scalar?.string, "rule-set:ads,proxy@custom")
    }

    // MARK: - 开关与失败语义

    func testEnabledSwitch() {
        XCTAssertTrue(SubscriptionMergeService.isEnabled(overrideYAML: "proxy-groups: []\n"))
        XCTAssertTrue(SubscriptionMergeService.isEnabled(overrideYAML: "enabled: true\nproxy-groups: []\n"))
        XCTAssertFalse(SubscriptionMergeService.isEnabled(overrideYAML: "enabled: false\nproxy-groups: []\n"))
    }

    /// 覆写删掉了仍被引用的锚（providers 无锚定义 + 模板 link1 仍引用 *providers）→ 合并失败。
    func testDanglingAliasThrows() {
        let overrideYAML = """
        providers: { type: http }
        """
        XCTAssertThrowsError(try SubscriptionMergeService.apply(
            overrideYAML: overrideYAML,
            to: self.templateYAML))
        { error in
            guard case let .unresolvedAlias(reason)? = error as? SubscriptionMergeError else {
                return XCTFail("expected unresolvedAlias, got \(error)")
            }
            XCTAssertTrue(reason.contains("providers"), "reason should name the dangling anchor: \(reason)")
        }
    }

    /// inject-rulesets 段缺 name / url 时报结构错误。
    func testInvalidRulesetEntryThrows() {
        XCTAssertThrowsError(try SubscriptionMergeService.apply(
            overrideYAML: "inject-rulesets:\n  - behavior: domain\n",
            to: self.templateYAML))
        XCTAssertThrowsError(try SubscriptionMergeService.apply(
            overrideYAML: "inject-rulesets:\n  - name: x\n",
            to: self.templateYAML))
    }

    // MARK: - Yams 锚点行为锁定

    /// 锚点 + merge key 经管道输出后仍可被 mihomo 语义解析（对齐 Windows 锚点专项测试口径）。
    func testYamsAnchorAndMergeKeySurvivePipeline() throws {
        let overrideYAML = """
        proxy-providers:
          jf_link: { <<: *providers, url: 'https://user.example.com/sub', path: ./providers/jf.yaml }
        """
        let merged = try SubscriptionMergeService.apply(overrideYAML: overrideYAML, to: self.templateYAML)
        let document = try XCTUnwrap(Yams.compose(yaml: merged))
        // 无论 Yams 展开 merge key 还是保留 `<<` 引用，provider 的自有字段都在，
        // 且再次 compose 成功——产物可交给 mihomo -t 校验。
        XCTAssertEqual(document["proxy-providers"]?["jf_link"]?["url"]?.scalar?.string, "https://user.example.com/sub")
    }

    // MARK: - 黄金样例（真实 echs-top 模板）

    /// 真实模板（Fixtures/echs-template.yaml，2026-07-02 版全结构）+ 复刻用户手工合并实例
    /// 语义的脱敏覆写：providers 整节接管、锚点重定义（带锚标签，模板内引用继续可用）、
    /// 运行字段、@custom 自建规则集六处注入。管道必须完整吃下真实世界模板。
    func testGoldenSampleWithRealTemplate() throws {
        let templateURL = try XCTUnwrap(
            Bundle.module.url(forResource: "echs-template", withExtension: "yaml", subdirectory: "Fixtures"))
        let templateYAML = try String(contentsOf: templateURL, encoding: .utf8)

        let overrideYAML = """
        proxy-providers:
          user_link: { <<: *providers, url: 'https://user.example.com/link/token?clash=1', path: ./providers/user.yaml }
        area1: &area1 { use: [user_link] }
        area2: &area2 { use: [user_link] }
        area: &area { use: [user_link] }
        download: &download { use: [user_link] }
        use: &use { use: [user_link] }
        external-controller: 127.0.0.1:9090
        secret: 'REDACTED'
        authentication:
          - 'mihomo:REDACTED'
        skip-auth-prefixes:
          - 192.168.0.0/16
          - 127.0.0.1/8
        inject-rulesets:
          - name: proxy@custom
            behavior: domain
            url: 'https://example.com/proxy.mrs'
            rules:
              - 'SUB-RULE,(RULE-SET,proxy@custom),sub-custom-proxy'
            sub-rules:
              sub-custom-proxy:
                - 'MATCH,代理连接'
            fake-ip: fake-ip
            nameserver-policy:
              - 'rcode://success'
            skip-domain: true
          - name: block@custom
            behavior: domain
            url: 'https://example.com/block.mrs'
            rules:
              - 'RULE-SET,block@custom,REJECT'
            skip-domain: true
        """

        let merged = try SubscriptionMergeService.apply(overrideYAML: overrideYAML, to: templateYAML)
        let document = try XCTUnwrap(Yams.compose(yaml: merged))

        // providers 整节接管：模板 4 个占位 provider 消失，只剩用户自己的。
        XCTAssertEqual(document["proxy-providers"]?.mapping?.count, 1)
        XCTAssertEqual(
            document["proxy-providers"]?["user_link"]?["url"]?.scalar?.string,
            "https://user.example.com/link/token?clash=1")

        // 锚点重定义：use 列表全部指向用户 provider，模板锚引用（download 被轮询下载组引用）不悬空。
        XCTAssertEqual(document["area"]?["use"]?.sequence?.first?.scalar?.string, "user_link")
        XCTAssertEqual(document["download"]?["use"]?.sequence?.first?.scalar?.string, "user_link")
        XCTAssertEqual(document["use"]?["use"]?.sequence?.first?.scalar?.string, "user_link")

        // 运行字段覆写生效。
        XCTAssertEqual(document["external-controller"]?.scalar?.string, "127.0.0.1:9090")
        XCTAssertEqual(document["secret"]?.scalar?.string, "REDACTED")
        XCTAssertEqual(document["skip-auth-prefixes"]?.sequence?.count, 2)

        // 未覆写节跟随模板：分组结构、quic 锚、GLOBAL 组原样保留。
        XCTAssertEqual(document["proxy-groups"]?.sequence?.count, 35)
        XCTAssertEqual((document["quic"]?.scalar?.string ?? "").hasPrefix("AND,((NETWORK,udp),(DST-PORT,443))"), true)
        XCTAssertEqual(document["proxies"]?.sequence?.count, 4)

        // @custom 规则集六处注入。
        XCTAssertEqual(
            document["rule-providers"]?["proxy@custom"]?["url"]?.scalar?.string,
            "https://example.com/proxy.mrs")
        XCTAssertEqual(document["rule-providers"]?["block@custom"]?["path"]?.scalar?.string, "./rules/block@custom.mrs")
        XCTAssertEqual(document["rule-providers"]?.mapping?.count, 17)
        let rules = document["rules"]?.sequence?.compactMap { $0.scalar?.string }
        XCTAssertEqual(rules?.first { $0.hasPrefix("SUB-RULE,(RULE-SET,proxy@custom)") } != nil, true)
        XCTAssertEqual(rules?.first { $0.hasPrefix("RULE-SET,block@custom,REJECT") } != nil, true)
        XCTAssertEqual(rules?.last, "MATCH,代理连接")
        XCTAssertEqual(
            document["sub-rules"]?["sub-custom-proxy"]?.sequence?.compactMap { $0.scalar?.string },
            ["MATCH,代理连接"])
        XCTAssertEqual(
            document["dns"]?["fake-ip-filter"]?.sequence?.compactMap { $0.scalar?.string }.last,
            "RULE-SET,proxy@custom,fake-ip")
        XCTAssertEqual(
            document["dns"]?["nameserver-policy"]?["rule-set:proxy@custom"]?.sequence?.first?.scalar?.string,
            "rcode://success")
        let skipDomain = document["sniffer"]?["skip-domain"]?.sequence?.first?.scalar?.string
        XCTAssertEqual(skipDomain?.hasSuffix(",proxy@custom,block@custom"), true)
    }
}

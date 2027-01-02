import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L r19 B39（D36）：DNS 地址「#出口」后缀归一化——片段首段为 DIRECT 或
/// 现存网卡名→保留；否则剥离整个片段按直连写入；proxy-server 通道（含其按域策略值）
/// 的片段名须直连等价（经 groupMembers 递归展开后只含 DIRECT），非直连→采样层判
/// 不可证并携带组名；普通 nameserver 通道（含其按域策略值与 default-nameserver）
/// 只剥离不判不可证。
final class RegionProbeDNSNormalizationTests: XCTestCase {
    private let directGroupSnapshot = RegionProbeProxySnapshot(
        proxyNames: ["直接连接", "代理DNS", "GLOBAL", "DIRECT", "REJECT", "PROXY-A"],
        groupMembers: [
            "直接连接": ["DIRECT"],
            "代理DNS": ["PROXY-A"],
            "GLOBAL": ["直接连接", "代理DNS"],
        ])

    // MARK: - 纯函数：片段解析

    func testStripsUnknownFragmentOnPlainChannel() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .nameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertEqual(outcome.strippedFragments, ["代理DNS"])
        XCTAssertNil(outcome.nonDirectGroup, "普通 nameserver 通道不判不可证")
    }

    func testStripsFragmentIncludingParams() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["udp://192.0.2.10:5300#直接连接&h3=true"],
            channel: .proxyServerNameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["udp://192.0.2.10:5300"], "整个片段（含 &h3=true 参数）剥离")
        XCTAssertEqual(outcome.strippedFragments, ["直接连接"])
        XCTAssertNil(outcome.nonDirectGroup, "成员全 DIRECT 的分组＝直连等价，剥离即可证")
    }

    func testKeepsDirectFragmentVerbatim() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#DIRECT", "udp://192.0.2.11:5300#DIRECT&h3=true"],
            channel: .nameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10#DIRECT", "udp://192.0.2.11:5300#DIRECT&h3=true"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testKeepsInterfaceNameFragmentWhenInterfaceExists() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#en0"],
            channel: .nameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { $0 == "en0" })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10#en0"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testStripsFragmentWhenInterfaceNameUnknown() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#utun9"],
            channel: .nameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertEqual(outcome.strippedFragments, ["utun9"])
    }

    func testKeepsAddressWithoutFragment() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10", "udp://192.0.2.11:5300"],
            channel: .nameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10", "udp://192.0.2.11:5300"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testProxyServerChannelNonDirectFragmentProducesNonDirectGroup() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .proxyServerNameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"], "非直连仍剥离按直连写入（但采样层会判不可证）")
        XCTAssertEqual(outcome.nonDirectGroup, "代理DNS")
    }

    func testProxyServerPolicyValueNonDirectFragmentProducesNonDirectGroup() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .proxyServerNameserverPolicy,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.nonDirectGroup, "代理DNS", "proxy-server 按域策略值同样判直连等价")
    }

    func testEmptyFragmentStripsToBase() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#"],
            channel: .proxyServerNameserver,
            groupMembers: self.directGroupSnapshot.groupMembers,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty, "空片段不登记、不判不可证")
        XCTAssertNil(outcome.nonDirectGroup)
    }

    // MARK: - 纯函数：直连等价展开

    func testDirectEquivalenceAllDirectSelector() {
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "直接连接", groupMembers: self.directGroupSnapshot.groupMembers))
    }

    func testDirectEquivalenceNestedGroups() {
        let members = [
            "外层": ["中层"],
            "中层": ["DIRECT", "内层"],
            "内层": ["DIRECT"],
        ]
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent("外层", groupMembers: members))
    }

    func testDirectEquivalenceRejectMemberIsNonDirect() {
        let members = ["直接连接": ["DIRECT", "REJECT"]]
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("直接连接", groupMembers: members))
    }

    func testDirectEquivalenceProxyNodeMemberIsNonDirect() {
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "代理DNS", groupMembers: self.directGroupSnapshot.groupMembers))
    }

    func testDirectEquivalenceRingIsNonDirect() {
        let members = [
            "A组": ["B组"],
            "B组": ["A组"],
        ]
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("A组", groupMembers: members))
    }

    func testDirectEquivalenceMissingMemberIsNonDirect() {
        let members = ["A组": ["不存在的成员"]]
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("A组", groupMembers: members))
    }

    func testDirectEquivalenceDeepNestingBeyondCapIsNonDirect() {
        var members: [String: [String]] = [:]
        for index in 0..<40 {
            members["层\(index)"] = ["层\(index + 1)"]
        }
        members["层40"] = ["DIRECT"]
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("层0", groupMembers: members))
    }

    func testDirectEquivalenceEmptyGroupIsNonDirect() {
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("空组", groupMembers: ["空组": []]))
    }

    func testDirectEquivalenceDiamondIsDirect() {
        // 菱形引用（非环）：两个上层都指向同一直连组。
        let members = [
            "顶层": ["左", "右"],
            "左": ["底层"],
            "右": ["底层"],
            "底层": ["DIRECT"],
        ]
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent("顶层", groupMembers: members))
    }

    // MARK: - 采样层

    private let bossShapedYAML = """
    proxies:
      - name: PROXY-A
        type: http
        server: proxy-a.example.invalid
        port: 443
    proxy-groups:
      - name: 直接连接
        type: select
        proxies: [DIRECT]
      - name: 代理DNS
        type: select
        proxies: [PROXY-A]
    dns:
      enable: true
      nameserver:
        - '192.0.2.10#代理DNS'
      proxy-server-nameserver:
        - 'udp://192.0.2.11:5300#直接连接&h3=true'
      default-nameserver:
        - '192.0.2.20#代理DNS'
      nameserver-policy:
        'a.example.invalid':
          - '192.0.2.30#代理DNS'
      proxy-server-nameserver-policy:
        'b.example.invalid':
          - '192.0.2.40#直接连接'
    """

    func testSamplerNormalizesAllChannelsAndCarriesDefaultNameservers() throws {
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: self.bossShapedYAML,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        XCTAssertNil(sample.failure)
        let dns = try XCTUnwrap(sample.summary?.dns)
        XCTAssertTrue(dns.isEnabled)
        XCTAssertEqual(dns.nameservers, ["192.0.2.10"])
        XCTAssertEqual(dns.proxyServerNameservers, ["udp://192.0.2.11:5300"])
        XCTAssertEqual(dns.defaultNameservers, ["192.0.2.20"])
        XCTAssertEqual(dns.nameserverPolicy?["a.example.invalid"], ["192.0.2.30"])
        XCTAssertEqual(dns.proxyServerNameserverPolicy?["b.example.invalid"], ["192.0.2.40"])
        XCTAssertEqual(dns.proxyNames, self.directGroupSnapshot.proxyNames, "出站名单随摘要传递")
        XCTAssertEqual(dns.groupMembers["直接连接"], ["DIRECT"], "分组成员随摘要传递")
        // 剥离登记：通道名＋片段名（不含地址值）。
        XCTAssertEqual(
            Set(sample.dnsFragmentStrips.map(\.fragmentName)),
            ["代理DNS", "直接连接"])
        XCTAssertTrue(sample.dnsFragmentStrips.contains {
            $0.channel == "nameserver" && $0.fragmentName == "代理DNS"
        })
        XCTAssertTrue(sample.dnsFragmentStrips.contains {
            $0.channel == "default-nameserver" && $0.fragmentName == "代理DNS"
        })
        XCTAssertTrue(sample.dnsFragmentStrips.contains {
            $0.channel == "proxy-server-nameserver" && $0.fragmentName == "直接连接"
        })
        XCTAssertTrue(sample.dnsFragmentStrips.contains {
            $0.channel == "nameserver-policy" && $0.fragmentName == "代理DNS"
        })
        XCTAssertTrue(sample.dnsFragmentStrips.contains {
            $0.channel == "proxy-server-nameserver-policy" && $0.fragmentName == "直接连接"
        })
    }

    func testSamplerProxyServerNonDirectFragmentIsUnprovableWithReadableReason() {
        var yaml = self.bossShapedYAML.replacingOccurrences(
            of: "udp://192.0.2.11:5300#直接连接&h3=true",
            with: "udp://192.0.2.11:5300#代理DNS")
        yaml = yaml.replacingOccurrences(
            of: "'192.0.2.40#直接连接'",
            with: "'192.0.2.40#代理DNS'")
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: yaml,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        XCTAssertNil(sample.summary, "非直连等价→等价性不可证")
        XCTAssertEqual(sample.failure, .dnsRoutingViaNonDirectGroup(group: "代理DNS"))
        // 可读原因走既有通道（key＋组名参数）。
        var capturedKeys: [String] = []
        var capturedArgs: [[CVarArg]] = []
        let text = sample.failure?.reasonText(t: { key, args in
            capturedKeys.append(key)
            capturedArgs.append(args)
            return key
        })
        XCTAssertEqual(text, "app.regionlock.environment_dns_via_non_direct_group")
        XCTAssertEqual(capturedKeys, ["app.regionlock.environment_dns_via_non_direct_group"])
        XCTAssertEqual(capturedArgs.first?.first as? String, "代理DNS")
    }

    func testSamplerPlainChannelNonDirectFragmentIsProvable() {
        // 普通 nameserver 通道的非直连片段只剥离：摘要有值、无不可证。
        let yaml = """
        dns:
          enable: true
          nameserver:
            - '192.0.2.10#代理DNS'
        """
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: yaml,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        XCTAssertNil(sample.failure)
        XCTAssertEqual(sample.summary?.dns?.nameservers, ["192.0.2.10"])
    }

    func testSamplerProxyServerFragmentWithoutSnapshotIsUnprovable() {
        // 快照缺失（成员缺失形态）→ fail-closed 判不可证。
        let yaml = """
        dns:
          enable: true
          nameserver:
            - '192.0.2.10'
          proxy-server-nameserver:
            - '192.0.2.11:5300#直接连接'
        """
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: yaml,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: nil)
        XCTAssertNil(sample.summary)
        XCTAssertEqual(sample.failure, .dnsRoutingViaNonDirectGroup(group: "直接连接"))
    }

    func testSamplerDefaultNameserverMalformedIsUnprovable() {
        let yaml = """
        dns:
          enable: true
          nameserver:
            - '192.0.2.10'
          default-nameserver:
            - 53
        """
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: yaml,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        XCTAssertNil(sample.summary)
        XCTAssertEqual(sample.failure, .dnsField(field: "dns.default-nameserver", shape: .notAddressList))
    }

    // MARK: - 等价性评估

    func testAssessJudgeNilWithNonDirectProxyServerFragmentIsUnprovable() {
        let yaml = """
        dns:
          enable: true
          nameserver:
            - '192.0.2.10'
          proxy-server-nameserver:
            - '192.0.2.11#代理DNS'
        """
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: yaml,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        let assessment = RegionProbeEquivalence.assess(main: sample.summary, judge: nil)
        XCTAssertFalse(assessment.isProven, "judge 为 nil 时 proxy-server 通道非直连剥离仍判不可证")
        XCTAssertNil(assessment.embedded)
    }

    func testAssessJudgeNilWithDirectEquivalentStrippedIsProven() {
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: self.bossShapedYAML,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        let assessment = RegionProbeEquivalence.assess(main: sample.summary, judge: nil)
        XCTAssertTrue(assessment.isProven)
        XCTAssertNotNil(assessment.embedded)
    }

    // MARK: - 合成器照写归一化串

    func testComposerWritesNormalizedStringsAndDefaultNameservers() {
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: self.bossShapedYAML,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.directGroupSnapshot)
        let blueprint = Self.blueprint(controllerPort: 18800)
        let composition = RegionExitProbeConfigComposer.composeWithDiagnostics(
            blueprint: blueprint,
            environment: sample.summary)
        let yaml = composition.yaml
        XCTAssertTrue(yaml.contains("  default-nameserver:\n    - '192.0.2.20'\n"), "default-nameserver 照写：\n\(yaml)")
        XCTAssertTrue(yaml.contains("  nameserver:\n    - '192.0.2.10'\n"))
        XCTAssertTrue(yaml.contains("    - 'udp://192.0.2.11:5300'\n"), "proxy-server 通道写归一化后的串")
        XCTAssertFalse(
            yaml.contains("#"),
            "产出配置不得残留任何 # 片段：\n\(yaml)")
        XCTAssertTrue(yaml.contains("    'a.example.invalid':\n      - '192.0.2.30'"))
        XCTAssertTrue(yaml.contains("    'b.example.invalid':\n      - '192.0.2.40'"))
    }

    private static func blueprint(controllerPort: Int) -> RegionExitProbeBlueprint {
        RegionExitProbeBlueprint(
            controllerPort: controllerPort,
            controllerSecret: "normalization-secret",
            providerName: "CBX-RP-snapshot",
            nodes: [
                RegionProbeBlueprintNode(
                    nodeName: "SandboxNodeDNS",
                    nodeJSON: #"{"name":"SandboxNodeDNS","type":"http","server":"probe-node.example.invalid","port":8080}"#,
                    identity: "sandbox-id-dns",
                    groupName: "CBX-RP-G0",
                    listenerName: "CBX-RP-L0",
                    port: 18510,
                    credential: RegionProbeCredential(username: "norm-user", password: "norm-pass")),
            ])
    }
}

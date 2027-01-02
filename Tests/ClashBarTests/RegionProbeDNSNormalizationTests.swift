import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L r19 B39（D36）：DNS 地址「#出口」后缀归一化——片段首段为 DIRECT 或
/// 现存网卡名→保留；否则剥离整个片段按直连写入；proxy-server 通道（含其按域策略值）
/// 的片段名须直连等价（D36③ 真机更正：按分组当前选中项 now 递归解析，最终落到
/// DIRECT 才算等价），非直连→采样层判不可证并携带组名；普通 nameserver 通道（含其
/// 按域策略值与 default-nameserver）只剥离不判不可证。轮收尾复采样收口：轮首判直连
/// 等价的片段复采样重判，任一不再直连等价（或复采样失败）→ 本轮全部节点结果改
/// unknown（environmentUnequivalent）。
final class RegionProbeDNSNormalizationTests: XCTestCase {
    /// BOSS 真机形态：「直接连接」＝多成员 selector（成员含 REJECT 与代理节点）、
    /// 当前选中 DIRECT；「代理DNS」＝选中代理节点的对照组。
    private let bossSnapshot = RegionProbeProxySnapshot(
        groupMembers: [
            "直接连接": ["DIRECT", "REJECT", "PROXY-A"],
            "代理DNS": ["PROXY-A"],
        ],
        groupNow: [
            "直接连接": "DIRECT",
            "代理DNS": "PROXY-A",
        ])

    // MARK: - 纯函数：片段解析

    func testStripsUnknownFragmentOnPlainChannel() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .nameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertEqual(outcome.strippedFragments, ["代理DNS"])
        XCTAssertNil(outcome.nonDirectGroup, "普通 nameserver 通道不判不可证")
    }

    func testStripsFragmentIncludingParams() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["udp://192.0.2.10:5300#直接连接&h3=true"],
            channel: .proxyServerNameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["udp://192.0.2.10:5300"], "整个片段（含 &h3=true 参数）剥离")
        XCTAssertEqual(outcome.strippedFragments, ["直接连接"])
        XCTAssertNil(outcome.nonDirectGroup, "当前选中 DIRECT 的分组＝直连等价，剥离即可证")
    }

    func testKeepsDirectFragmentVerbatim() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#DIRECT", "udp://192.0.2.11:5300#DIRECT&h3=true"],
            channel: .nameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10#DIRECT", "udp://192.0.2.11:5300#DIRECT&h3=true"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testKeepsInterfaceNameFragmentWhenInterfaceExists() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#en0"],
            channel: .nameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { $0 == "en0" })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10#en0"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testStripsFragmentWhenInterfaceNameUnknown() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#utun9"],
            channel: .nameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertEqual(outcome.strippedFragments, ["utun9"])
    }

    func testKeepsAddressWithoutFragment() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10", "udp://192.0.2.11:5300"],
            channel: .nameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10", "udp://192.0.2.11:5300"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty)
    }

    func testProxyServerChannelNonDirectFragmentProducesNonDirectGroup() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .proxyServerNameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"], "非直连仍剥离按直连写入（但采样层会判不可证）")
        XCTAssertEqual(outcome.nonDirectGroup, "代理DNS")
    }

    func testProxyServerPolicyValueNonDirectFragmentProducesNonDirectGroup() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#代理DNS"],
            channel: .proxyServerNameserverPolicy,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.nonDirectGroup, "代理DNS", "proxy-server 按域策略值同样判直连等价")
    }

    func testEmptyFragmentStripsToBase() {
        let outcome = RegionProbeDNSAddressNormalizer.normalize(
            addresses: ["192.0.2.10#"],
            channel: .proxyServerNameserver,
            snapshot: self.bossSnapshot,
            isInterfaceName: { _ in false })
        XCTAssertEqual(outcome.normalized, ["192.0.2.10"])
        XCTAssertTrue(outcome.strippedFragments.isEmpty, "空片段不登记、不判不可证")
        XCTAssertNil(outcome.nonDirectGroup)
    }

    // MARK: - 纯函数：直连等价（D36③ 真机更正：按分组当前选中项判定）

    func testDirectEquivalenceMultiMemberSelectorSelectingDirectIsDirect() {
        // D36 真机更正：BOSS 的「直接连接」＝多成员 selector、当前选中 DIRECT——
        // 按分组当前选中项判定，而非成员全集展开。
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "直接连接", snapshot: self.bossSnapshot))
    }

    func testDirectEquivalenceMembersContainRejectButNowDirectIsDirect() {
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: ["直接连接": ["DIRECT", "REJECT"]],
            groupNow: ["直接连接": "DIRECT"])
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent("直接连接", snapshot: snapshot))
    }

    func testDirectEquivalenceNestedChainResolvesToDirect() {
        // 嵌套组按各级 now 下钻：外层→中层→内层→DIRECT。
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: [
                "外层": ["中层", "PROXY-A"],
                "中层": ["内层", "DIRECT"],
                "内层": ["DIRECT", "PROXY-B"],
            ],
            groupNow: [
                "外层": "中层",
                "中层": "内层",
                "内层": "DIRECT",
            ])
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent("外层", snapshot: snapshot))
    }

    func testDirectEquivalenceSelectingProxyNodeIsNonDirect() {
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "代理DNS", snapshot: self.bossSnapshot))
    }

    func testDirectEquivalenceSelectingRejectIsNonDirect() {
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: ["直接连接": ["DIRECT", "REJECT"]],
            groupNow: ["直接连接": "REJECT"])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("直接连接", snapshot: snapshot))
    }

    func testDirectEquivalenceSelectionMissingFromMembersIsNonDirect() {
        // 选中项指向已不存在的成员（组成员表核验）。
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: ["外层": ["中层", "DIRECT"]],
            groupNow: ["外层": "已删除的成员"])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("外层", snapshot: snapshot))
    }

    func testDirectEquivalenceNowMissingIsNonDirect() {
        // now 缺失（含 load-balance 等无单一选中项的组）＝非直连（fail-closed）。
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: ["负载均衡": ["PROXY-A", "PROXY-B"]])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("负载均衡", snapshot: snapshot))
    }

    func testDirectEquivalenceRingIsNonDirect() {
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: [
                "A组": ["B组"],
                "B组": ["A组"],
            ],
            groupNow: [
                "A组": "B组",
                "B组": "A组",
            ])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("A组", snapshot: snapshot))
    }

    func testDirectEquivalenceDeepChainBeyondCapIsNonDirect() {
        var members: [String: [String]] = [:]
        var now: [String: String] = [:]
        for index in 0..<40 {
            members["层\(index)"] = ["层\(index + 1)"]
            now["层\(index)"] = "层\(index + 1)"
        }
        members["层40"] = ["DIRECT"]
        now["层40"] = "DIRECT"
        let snapshot = RegionProbeProxySnapshot(groupMembers: members, groupNow: now)
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("层0", snapshot: snapshot))
    }

    func testDirectEquivalenceUnknownOrEmptyGroupIsNonDirect() {
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "不存在的组", snapshot: self.bossSnapshot))
        let snapshot = RegionProbeProxySnapshot(groupMembers: ["空组": []])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("空组", snapshot: snapshot))
    }

    func testDirectEquivalenceNestedSelectionChangedToProxyIsNonDirect() {
        // 链上任一级 now 落到代理节点＝非直连（成员表核验通过、终点非 DIRECT）。
        let snapshot = RegionProbeProxySnapshot(
            groupMembers: [
                "外层": ["中层"],
                "中层": ["PROXY-A"],
            ],
            groupNow: [
                "外层": "中层",
                "中层": "PROXY-A",
            ])
        XCTAssertFalse(RegionProbeDNSAddressNormalizer.isDirectEquivalent("外层", snapshot: snapshot))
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
        proxies: [DIRECT, REJECT, PROXY-A]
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
            proxySnapshot: self.bossSnapshot)
        XCTAssertNil(sample.failure)
        let dns = try XCTUnwrap(sample.summary?.dns)
        XCTAssertTrue(dns.isEnabled)
        XCTAssertEqual(dns.nameservers, ["192.0.2.10"])
        XCTAssertEqual(dns.proxyServerNameservers, ["udp://192.0.2.11:5300"])
        XCTAssertEqual(dns.defaultNameservers, ["192.0.2.20"])
        XCTAssertEqual(dns.nameserverPolicy?["a.example.invalid"], ["192.0.2.30"])
        XCTAssertEqual(dns.proxyServerNameserverPolicy?["b.example.invalid"], ["192.0.2.40"])
        XCTAssertEqual(dns.groupMembers["直接连接"], ["DIRECT", "REJECT", "PROXY-A"], "分组成员随摘要传递")
        XCTAssertEqual(dns.groupNow["直接连接"], "DIRECT", "分组当前选中项随摘要传递")
        XCTAssertEqual(dns.groupNow["代理DNS"], "PROXY-A")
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
            proxySnapshot: self.bossSnapshot)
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
            proxySnapshot: self.bossSnapshot)
        XCTAssertNil(sample.failure)
        XCTAssertEqual(sample.summary?.dns?.nameservers, ["192.0.2.10"])
    }

    func testSamplerProxyServerFragmentWithoutSnapshotIsUnprovable() {
        // 快照缺失（now 缺失形态）→ fail-closed 判不可证。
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
            proxySnapshot: self.bossSnapshot)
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
            proxySnapshot: self.bossSnapshot)
        let assessment = RegionProbeEquivalence.assess(main: sample.summary, judge: nil)
        XCTAssertFalse(assessment.isProven, "judge 为 nil 时 proxy-server 通道非直连剥离仍判不可证")
        XCTAssertNil(assessment.embedded)
    }

    func testAssessJudgeNilWithDirectEquivalentStrippedIsProven() {
        let sample = RegionLockEnvironmentSampler.sample(
            yaml: self.bossShapedYAML,
            corpProxyNodeName: "clashbarx-corp-forward-proxy",
            corpProxyExpected: false,
            proxySnapshot: self.bossSnapshot)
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
            proxySnapshot: self.bossSnapshot)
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

    // MARK: - 轮收尾复采样收口（D36③ 真机更正）

    func testRoundSealKeepsResultsWhenSelectionStillDirect() {
        // 轮首 now=DIRECT、轮尾仍 DIRECT → 保留结论（编排层据 isStable 原样返回）。
        let verdict = RegionProbeDNSRoundSeal.verify(
            watchedFragments: ["直接连接"], endSnapshot: self.bossSnapshot)
        XCTAssertTrue(verdict.isStable)
        XCTAssertNil(verdict.changedFragment)
    }

    func testRoundSealInvalidatesAllResultsWhenSelectionChangedToProxy() {
        // 轮尾变为代理节点 → 该轮全部结果改为 environmentUnequivalent。
        let endSnapshot = RegionProbeProxySnapshot(
            groupMembers: self.bossSnapshot.groupMembers,
            groupNow: ["直接连接": "PROXY-A", "代理DNS": "PROXY-A"])
        let verdict = RegionProbeDNSRoundSeal.verify(
            watchedFragments: ["直接连接"], endSnapshot: endSnapshot)
        XCTAssertFalse(verdict.isStable)
        XCTAssertEqual(verdict.changedFragment, "直接连接", "留痕只含片段名，不含地址值")
        let sealed = RegionProbeDNSRoundSeal.invalidate(Self.qualifiedResult())
        XCTAssertEqual(sealed.outcomes.count, 2)
        for outcome in sealed.outcomes {
            XCTAssertEqual(outcome.status, .unknown)
            XCTAssertEqual(outcome.unknownReasonRawValue, RegionProbeUnknownReason.environmentUnequivalent.rawValue)
        }
        XCTAssertEqual(sealed.outcomes.map(\.nodeName), ["SandboxNodeA", "SandboxNodeB"], "节点名保留（落账口径不变）")
        XCTAssertEqual(sealed.outcomes.map(\.identity), ["sandbox-id-a", "sandbox-id-b"], "身份保留")
        XCTAssertTrue(sealed.didComplete, "封口不改中断语义")
        XCTAssertNil(sealed.interruption)
    }

    func testRoundSealInvalidatesAllResultsWhenResampleFailed() {
        // 复采样失败（控制器不可达等）→ 同样按不可证处置。
        let verdict = RegionProbeDNSRoundSeal.verify(
            watchedFragments: ["直接连接"], endSnapshot: nil)
        XCTAssertFalse(verdict.isStable)
        XCTAssertNil(verdict.changedFragment, "失败形态无组名可报")
        let sealed = RegionProbeDNSRoundSeal.invalidate(Self.qualifiedResult())
        for outcome in sealed.outcomes {
            XCTAssertEqual(outcome.status, .unknown)
            XCTAssertEqual(outcome.unknownReasonRawValue, RegionProbeUnknownReason.environmentUnequivalent.rawValue)
        }
    }

    func testRoundSealNoWatchedFragmentsIsStableWithoutSnapshot() {
        // 无受监片段（无 proxy-server 通道剥离登记）＝无需复采样，恒判稳定。
        let verdict = RegionProbeDNSRoundSeal.verify(watchedFragments: [], endSnapshot: nil)
        XCTAssertTrue(verdict.isStable)
    }

    func testRoundSealNestedChainChangeIsDetected() {
        // 链上任何一级 now 变化（不再落到 DIRECT）都被复采样捕获。
        let startSnapshot = RegionProbeProxySnapshot(
            groupMembers: ["外层": ["中层"], "中层": ["DIRECT"]],
            groupNow: ["外层": "中层", "中层": "DIRECT"])
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent("外层", snapshot: startSnapshot))
        let endSnapshot = RegionProbeProxySnapshot(
            groupMembers: ["外层": ["中层"], "中层": ["DIRECT", "PROXY-A"]],
            groupNow: ["外层": "中层", "中层": "PROXY-A"])
        let verdict = RegionProbeDNSRoundSeal.verify(watchedFragments: ["外层"], endSnapshot: endSnapshot)
        XCTAssertFalse(verdict.isStable)
        XCTAssertEqual(verdict.changedFragment, "外层")
    }

    func testDirectEquivalenceBuiltinDirectNameIsDirect() {
        // 归一化路径对 firstSegment == "DIRECT" 早退，此处直测判定函数边界：
        // 名字本身即内置 DIRECT → 直连等价（无需快照内有同名分组）。
        XCTAssertTrue(RegionProbeDNSAddressNormalizer.isDirectEquivalent(
            "DIRECT", snapshot: RegionProbeProxySnapshot()))
    }

    func testRoundSealInvalidateClearsDetailAndIpv6ButKeepsIdentityFields() throws {
        // Minor-2：封口改写清空 unknownReasonDetail 与 ipv6Evidence（被作废轮的
        // 拨号细分／v6 证据无意义），其余字段原样保留（落账与中断语义不变）。
        let sampledAt = Date()
        var startupDiagnostics = RegionProbeStartupDiagnostics()
        startupDiagnostics.preflightCoreErrorLines = ["level=error msg=fixture"]
        var outcome = RegionNodeProbeOutcome(
            nodeName: "SandboxNodeA",
            identity: "sandbox-id-a",
            status: .qualified,
            ipv4Only: true,
            ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
            ipv6Evidence: RegionNodeFamilyEvidence(family: .ipv6, state: .sameCountry(country: "US")),
            sampledAt: sampledAt,
            port: 18510)
        outcome.unknownReasonDetail = "dial:refused"
        let result = RegionExitProbeRunResult(
            outcomes: [outcome],
            didComplete: false,
            interruption: .rateBudgetExhausted,
            startupDiagnostics: startupDiagnostics,
            egressInterfaceName: "en0",
            probeCoreLogLines: ["[TCP] dial fixture line"])
        let sealed = RegionProbeDNSRoundSeal.invalidate(result)
        let sealedOutcome = try XCTUnwrap(sealed.outcomes.first)
        XCTAssertEqual(sealedOutcome.nodeName, "SandboxNodeA")
        XCTAssertEqual(sealedOutcome.identity, "sandbox-id-a")
        XCTAssertEqual(sealedOutcome.status, .unknown)
        XCTAssertEqual(sealedOutcome.unknownReasonRawValue, RegionProbeUnknownReason.environmentUnequivalent.rawValue)
        XCTAssertNil(sealedOutcome.unknownReasonDetail, "被作废轮的拨号细分清空")
        XCTAssertNil(sealedOutcome.ipv6Evidence, "v6 证据置空（封口轮只带 v4 不可证证据）")
        XCTAssertEqual(sealedOutcome.ipv4Evidence?.family, .ipv4)
        XCTAssertEqual(sealedOutcome.sampledAt, sampledAt, "采样时刻保留")
        XCTAssertEqual(sealedOutcome.port, 18510, "端口提示保留")
        XCTAssertEqual(sealedOutcome.ipv4Only, true)
        XCTAssertFalse(sealed.didComplete, "中断语义保留")
        XCTAssertEqual(sealed.interruption, .rateBudgetExhausted)
        XCTAssertEqual(sealed.startupDiagnostics, startupDiagnostics, "启动诊断保留")
        XCTAssertEqual(sealed.egressInterfaceName, "en0")
        XCTAssertEqual(sealed.probeCoreLogLines, ["[TCP] dial fixture line"])
    }

    private static func qualifiedResult() -> RegionExitProbeRunResult {
        RegionExitProbeRunResult(
            outcomes: [
                RegionNodeProbeOutcome(
                    nodeName: "SandboxNodeA",
                    identity: "sandbox-id-a",
                    status: .qualified,
                    ipv4Only: true,
                    ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
                    ipv6Evidence: nil,
                    sampledAt: Date(),
                    port: 18510),
                RegionNodeProbeOutcome(
                    nodeName: "SandboxNodeB",
                    identity: "sandbox-id-b",
                    status: .qualified,
                    ipv4Only: true,
                    ipv4Evidence: RegionNodeFamilyEvidence(family: .ipv4, state: .sameCountry(country: "US")),
                    ipv6Evidence: nil,
                    sampledAt: Date(),
                    port: 18511),
            ],
            didComplete: true,
            interruption: nil)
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

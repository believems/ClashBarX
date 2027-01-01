import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.1 第二、三条与 D21、粘性：受限运行产物合成。
/// 有效锁定组只暴露一个选项；共享子组生成独立受限分支且按准入集合代换名；inline 快照；
/// 空集合显式 REJECT；D21 精确移除嗅探 AI 引用；粘性参数保留且不设 fixed；
/// 通用组默认保留与空池阻断两态；手选冲突只报告不改。
final class RegionRestrictedConfigBuilderTests: XCTestCase {
    private var home: URL!
    private var workingDirectory: URL!
    private let configID = "/tmp/wt-l2a.yaml"

    override func setUp() {
        super.setUp()
        self.home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.workingDirectory = self.home.appendingPathComponent("wd")
        try? FileManager.default.createDirectory(at: self.workingDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        super.tearDown()
    }

    // MARK: - 夹具（合成配置，占位名）

    private let providerSub = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: US-B, type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    private let baseYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      sub:
        type: file
        path: sub.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, 日本AI, 新加坡AI]
      - name: 美国AI
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
        hidden: true
        empty-fallback: REJECT
      - name: 日本AI
        type: fallback
        use: [sub]
        filter: "JP"
        hidden: true
      - name: 新加坡AI
        type: fallback
        use: [sub]
        filter: "SG"
        hidden: true
      - name: 代理连接
        type: select
        proxies: [美国AI, 日本AI, DIRECT]
    rule-providers:
      ai:
        type: file
        behavior: classical
        path: ai.yaml
    rules:
      - RULE-SET,ai,国外AI
      - MATCH,代理连接
    sniffer:
      enable: true
      sniff:
        TLS:
          ports: [443]
      skip-domain:
        - 'rule-set:ai'
        - '+.push.apple.com'
        - 'Mijia Cloud'
    """

    /// 通用组两态夹具：追加「日本代理」组（仅日本池）与对应规则。
    private func generalGroupYAML() -> String {
        self.baseYAML
            .replacingOccurrences(
                of: "  - MATCH,代理连接\n",
                with: "  - MATCH,代理连接\n  - MATCH,日本代理\n")
            .replacingOccurrences(
                of: "  - name: 代理连接\n    type: select\n    proxies: [美国AI, 日本AI, DIRECT]\n",
                with: "  - name: 代理连接\n    type: select\n    proxies: [美国AI, 日本AI, DIRECT]\n"
                    + "  - name: 日本代理\n    type: select\n    proxies: [日本AI]\n")
    }

    private func writeProvider(_ name: String = "sub.yaml", _ content: String? = nil) throws {
        try XCTUnwrap((content ?? self.providerSub).data(using: .utf8))?.write(
            to: self.workingDirectory.appendingPathComponent(name), options: .atomic)
    }

    private func makePolicy(
        group: String = "国外AI",
        option: String = "美国AI",
        country: String = "US",
        sticky: Bool = true,
        alignGeneralExit: Bool = true,
        blockWhenEmpty: Bool = false,
        excluded: [String] = []) -> RegionLockPolicyRecord
    {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = group
        policy.option = option
        policy.country = country
        policy.sticky = sticky
        policy.alignGeneralExit = alignGeneralExit
        policy.generalBlockWhenEmpty = blockWhenEmpty
        policy.generalExcludedGroups = excluded
        return policy
    }

    private func makeCatalog(_ yaml: String) -> RegionCandidateCatalog {
        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        return RegionCandidateResolver.resolve(configID: self.configID, yaml: yaml, providers: providers)
    }

    /// 以节点名取身份标记构造准入集合。
    private func admission(
        _ names: [String],
        from catalog: RegionCandidateCatalog,
        hasEvidence: Bool = true) -> RegionAdmissionInput
    {
        var marks: Set<String> = []
        for name in names {
            if let identity = catalog.nodes[name]?.first?.identity {
                marks.insert(identity)
            }
        }
        return RegionAdmissionInput(qualifiedIdentities: marks, hasEvidence: hasEvidence)
    }

    private func build(
        _ yaml: String,
        policy: RegionLockPolicyRecord? = nil,
        admission: RegionAdmissionInput,
        manualSelections: [String: String] = [:]) throws -> RegionRestrictedConfigResult
    {
        let catalog = self.makeCatalog(yaml)
        return try RegionRestrictedConfigBuilder.build(
            yaml: yaml,
            policy: policy ?? self.makePolicy(),
            admission: admission,
            catalog: catalog,
            manualSelections: manualSelections)
    }

    private func groups(_ yaml: String) -> [String: [String: Any]] {
        let root = (try? Yams.load(yaml: yaml) as? [String: Any]) ?? [:]
        var map: [String: [String: Any]] = [:]
        for entry in root["proxy-groups"] as? [[String: Any]] ?? [] {
            if let name = entry["name"] as? String { map[name] = entry }
        }
        return map
    }

    private func providers(_ yaml: String) -> [String: [String: Any]] {
        let root = (try? Yams.load(yaml: yaml) as? [String: Any]) ?? [:]
        return root["proxy-providers"] as? [String: [String: Any]] ?? [:]
    }

    private func noteJSON(_ note: RegionRestrictionNote) throws -> String {
        try JSONEncoder().encode(note).utf8String
    }

    // MARK: - 有效锁定组只暴露一个选项

    func testLockedGroupExposesSingleRestrictedBranchWithInlineSnapshot() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)))

        let product = self.groups(result.yaml)
        let note = result.note

        // L 只暴露受限分支，default-selected 作启动偏好。
        let locked = product["国外AI"] ?? [:]
        let branchName = (locked["proxies"] as? [String])?.first
        XCTAssertEqual(locked["proxies"] as? [String] ?? [], [branchName ?? ""].compactMap(\.self), "锁定组只暴露一个选项")
        XCTAssertEqual(locked["default-selected"] as? String, branchName)
        XCTAssertNil(locked["use"], "锁定组不再保留 use 引入路径")
        XCTAssertNil(locked["filter"])

        // 受限分支：粘性 url-test＋大容差，健康检查参数保留，无 fixed，inline 快照＋精确 filter。
        let branch = product[branchName ?? ""] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "url-test", "自动地区池按 D15 转为 url-test")
        XCTAssertEqual(branch["tolerance"] as? Int, 65535, "内核接受的大容差（0.6 实测值）")
        XCTAssertEqual(branch["url"] as? String, "https://www.gstatic.com/generate_204", "保留原健康检查 URL")
        XCTAssertEqual(branch["interval"] as? Int, 300, "保留原间隔")
        XCTAssertEqual(branch["hidden"] as? Bool, true, "保留原 hidden")
        XCTAssertEqual(branch["empty-fallback"] as? String, "REJECT")
        XCTAssertNil(branch["fixed"], "不设手动固定（D22）")
        XCTAssertNil(branch["default-selected"])
        XCTAssertEqual(branch["use"] as? [String] ?? [], [note.inlineProviderName], "消费 inline 快照提供者")

        // inline 提供者 payload 为平铺节点列表（与实测一致的不可变快照）。
        let inline = self.providers(result.yaml)[note.inlineProviderName] ?? [:]
        XCTAssertEqual(inline["type"] as? String, "inline")
        let payload = inline["payload"] as? [[String: Any]] ?? []
        XCTAssertEqual(payload.map { $0["name"] as? String }, ["US-A", "US-B"], "快照恰为准入节点")
        XCTAssertEqual(payload.first?["server"] as? String, "10.0.0.1", "节点完整有效参数随快照保留")

        // 原 file 提供者继续存在供发现更新。
        XCTAssertNotNil(self.providers(result.yaml)["sub"], "原提供者继续存在")
        XCTAssertNil(self.providers(result.yaml)["sub"]?["payload"] as? [[String: Any]], "原提供者不被改写为快照")

        // 拒绝占位不存在于非空场景。
        XCTAssertFalse(note.rejected)
        XCTAssertTrue(
            note.readback.contains { $0.group == branchName && $0.expectedAll == ["US-A", "US-B"] },
            "受限分支给出 all 读回期望")
    }

    func testBranchFilterIsExactMatchWithRegexEscaping() throws {
        let provider = """
        proxies:
          - {name: "US(1)", type: socks5, server: 10.0.0.1, port: 1080}
          - {name: "US11", type: socks5, server: 10.0.0.2, port: 1080}
        """
        try self.writeProvider("sub.yaml", provider)
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US(1)"], from: self.makeCatalog(self.baseYAML)))

        let product = self.groups(result.yaml)
        let branch = product[(product["国外AI"]?["proxies"] as? [String])?.first ?? ""] ?? [:]
        let filter = branch["filter"] as? String ?? ""
        XCTAssertTrue(filter.hasPrefix("^"), "精确匹配锚定")
        XCTAssertTrue(filter.hasSuffix("$"))
        // 正则元字符被转义：匹配 US(1) 而不匹配 US11。
        let regex = try NSRegularExpression(pattern: filter)
        XCTAssertTrue(regex.firstMatch(in: "US(1)", range: NSRange("US(1)".startIndex..., in: "US(1)")) != nil)
        XCTAssertNil(regex.firstMatch(in: "US11", range: NSRange("US11".startIndex..., in: "US11")))
        // inline 快照只含准入节点。
        let payload = (self.providers(result.yaml)[result.note.inlineProviderName]?["payload"] as? [[String: Any]]) ??
            []
        XCTAssertEqual(payload.map { $0["name"] as? String }, ["US(1)"])
    }

    func testBranchNameChangesWhenAdmissionSetChanges() throws {
        try self.writeProvider()
        let catalog = self.makeCatalog(self.baseYAML)
        let one = try self.build(self.baseYAML, admission: self.admission(["US-A"], from: catalog))
        let two = try self.build(self.baseYAML, admission: self.admission(["US-A", "US-B"], from: catalog))
        let twoAgain = try self.build(self.baseYAML, admission: self.admission(["US-A", "US-B"], from: catalog))

        let nameOf: (String) -> String = { yaml in
            (self.groups(yaml)["国外AI"]?["proxies"] as? [String])?.first ?? ""
        }
        XCTAssertNotEqual(nameOf(one.yaml), nameOf(two.yaml), "准入集合变化即换名（§0.6 重启缓存免疫）")
        XCTAssertEqual(nameOf(two.yaml), nameOf(twoAgain.yaml), "同一准入集合名称确定（代内稳定）")
    }

    // MARK: - 空集合与不可判定：显式拒绝

    func testEmptyAdmissionGeneratesExplicitRejectPath() throws {
        try self.writeProvider()
        let result = try self.build(self.baseYAML, admission: self.admission([], from: self.makeCatalog(self.baseYAML)))

        let locked = self.groups(result.yaml)["国外AI"] ?? [:]
        XCTAssertEqual(locked["proxies"] as? [String] ?? [], ["REJECT"], "空集合显式生成 REJECT 路径")
        XCTAssertEqual(locked["type"] as? String, "select")
        XCTAssertTrue(result.note.rejected)
        XCTAssertTrue(
            result.note.readback
                .contains { $0.group == "国外AI" && $0.expectedAll == ["REJECT"] && $0.expectedNow == "REJECT" },
            "拒绝路径给出 all/now 读回期望")
        XCTAssertFalse(result.note.replacements.contains { $0.kind == "restricted" }, "无受限分支")
    }

    func testColdStartWithoutEvidenceStillRejectsProtectedPath() throws {
        try self.writeProvider()
        let catalog = self.makeCatalog(self.baseYAML)
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(blockWhenEmpty: true),
            admission: self.admission([], from: catalog, hasEvidence: false))

        XCTAssertTrue(result.note.rejected, "首次启用／冷启动：受保护路径先进入显式拒绝")
        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertTrue(
            result.note.generalGroups
                .contains { $0.group == "代理连接" && $0.blocked == false && $0.sameCountryPathAvailable == nil },
            "无证据时通用组保持原路径（空池阻断只在有证据的空池时生效）")
    }

    func testUndeterminableOptionProducesRejectPathWithReason() throws {
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI, 日本AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
            proxies: [不存在的成员]
          - name: 日本AI
            type: fallback
            use: [sub]
            filter: "JP"
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let result = try self.build(yaml, admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(yaml)))

        XCTAssertTrue(result.note.rejected, "不可判定分支不能参与锁定")
        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertFalse(result.note.rejectReason?.isEmpty ?? true, "拒绝原因可诊断")
    }

    func testCyclicOptionSubtreeProducesRejectPath() throws {
        let yaml = """
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI]
          - name: 美国AI
            type: select
            proxies: [环组]
          - name: 环组
            type: select
            proxies: [美国AI]
        rules:
          - MATCH,国外AI
        """
        let result = try self.build(yaml, admission: RegionAdmissionInput(qualifiedIdentities: [], hasEvidence: true))

        XCTAssertTrue(result.note.rejected)
        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
    }

    func testMissingLockedGroupThrows() throws {
        try self.writeProvider()
        XCTAssertThrowsError(try self.build(
            self.baseYAML,
            policy: self.makePolicy(group: "不存在的组"),
            admission: self.admission(["US-A"], from: self.makeCatalog(self.baseYAML))))
    }

    func testLockedOptionNotInGroupProducesRejectProduct() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(option: "德国AI"),
            admission: self.admission(["US-A"], from: self.makeCatalog(self.baseYAML)))

        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertTrue(result.note.rejected, "选项失效不再阻断整个启动，受保护路径走拒绝产物")
        XCTAssertTrue(result.note.rejectReason?.contains("已不在") ?? false, "拒绝原因区分选项失效")
    }

    // MARK: - 明确直连与内置策略剔除

    func testDirectBuiltinMemberRemovedFromBranch() throws {
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
            proxies: [DIRECT, REJECT]
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let result = try self.build(yaml, admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(yaml)))

        let product = self.groups(result.yaml)
        let branch = product[(product["国外AI"]?["proxies"] as? [String])?.first ?? ""] ?? [:]
        XCTAssertNil(branch["proxies"], "内置策略成员（DIRECT／REJECT）从受限分支剔除，不留显式 proxies")
        XCTAssertTrue(
            result.note.replacements.contains {
                $0.kind == "restricted" && $0.reasons.contains { $0.contains("DIRECT") }
            },
            "剔除原因入映射说明")
    }

    // MARK: - 跨组共享：受限分支独立、共享池与手选不受影响

    func testSharedRegionPoolGetsIndependentBranchAndRenamedCopy() throws {
        try self.writeProvider()
        // 关闭同国收窄，隔离验证共享池换名机制本身。
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(alignGeneralExit: false),
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)))

        let product = self.groups(result.yaml)
        let branchName = (product["国外AI"]?["proxies"] as? [String])?.first ?? ""

        // 代理连接（通用组）引用的 美国AI／日本AI 改指向按代换名的共享副本（内容不变）。
        let general = product["代理连接"] ?? [:]
        let generalMembers = general["proxies"] as? [String] ?? []
        XCTAssertEqual(generalMembers.count, 3)
        let usCopy = generalMembers.first ?? ""
        let jpCopy = generalMembers.count > 1 ? generalMembers[1] : ""
        XCTAssertTrue(usCopy.contains("美国AI"), "共享副本名含原组名（可读）")
        XCTAssertTrue(jpCopy.contains("日本AI"))
        XCTAssertEqual(generalMembers.last, "DIRECT")

        // 共享副本内容不变：未被收窄（仍用原提供者与原 filter）。
        let usCopyEntry = product[usCopy] ?? [:]
        XCTAssertEqual(usCopyEntry["type"] as? String, "fallback")
        XCTAssertEqual(usCopyEntry["use"] as? [String] ?? [], ["sub"], "不原地收窄共享消费者")
        XCTAssertEqual(usCopyEntry["filter"] as? String, "US")

        // 原名在产物中不再出现（§0.6 缓存注入免疫）。
        XCTAssertNil(product["美国AI"])
        XCTAssertNil(product["日本AI"])
        XCTAssertNil(product["新加坡AI"], "无其他消费者的地区分支直接移除")
        XCTAssertTrue(self.providers(result.yaml)["sub"] != nil)

        // 映射说明记录受限分支与共享副本两类替换。
        XCTAssertTrue(result.note.replacements.contains { $0.kind == "restricted" && $0.originalGroup == "美国AI" })
        XCTAssertTrue(result.note.replacements.contains { $0.kind == "sharedCopy" && $0.originalGroup == "美国AI" })
        XCTAssertTrue(result.note.replacements.contains { $0.kind == "removed" && $0.originalGroup == "新加坡AI" })
        XCTAssertTrue(result.note.replacements.contains { $0.kind == "sharedCopy" && $0.originalGroup == "日本AI" })
        XCTAssertNotEqual(branchName, usCopy, "受限分支与共享副本不重名")

        // v1.5 件L L2.3b：完整名称映射（受限组名 → 原组名）全量导出——同名原组
        // （美国AI）被受限分支与共享副本同时使用时两个受限名都在列。
        XCTAssertEqual(result.note.nameMapping[branchName], "美国AI", "受限分支反查原组名")
        XCTAssertEqual(result.note.nameMapping[usCopy], "美国AI", "共享副本反查原组名（双映射完整）")
        XCTAssertEqual(result.note.nameMapping[jpCopy], "日本AI")
        XCTAssertFalse(
            result.note.nameMapping.values.contains("新加坡AI"),
            "直接移除的组没有受限组名，不进映射")
    }

    /// v1.5 件L L2.3b：完整名称映射覆盖受限树内部换名子组（applyRenames 后从
    /// renameMap 与受限分支换名记录全量导出）。锁定选项为多级 select 树：
    /// 国外AI → 美国AI（select）→ 美国池（fallback 同国池）＋静态叶子。
    func testNameMappingExportsRenamedSubBranchesInsideRestrictedTree() throws {
        try self.writeProvider()
        let yaml = """
        proxies:
          - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI, 日本AI]
          - name: 美国AI
            type: select
            proxies: [美国池, 直连静态]
          - name: 美国池
            type: fallback
            use: [sub]
            filter: "US"
          - name: 日本AI
            type: fallback
            use: [sub]
            filter: "JP"
        rules:
          - MATCH,日本AI
        """
        let catalog = self.makeCatalog(yaml)
        let admission = self.admission(["US-A", "US-B", "直连静态"], from: catalog)
        let policy = self.makePolicy(alignGeneralExit: false)
        let result = try RegionRestrictedConfigBuilder.build(
            yaml: yaml, policy: policy, admission: admission, catalog: catalog, manualSelections: [:])

        let fingerprint = RegionRestrictedConfigBuilder.fingerprint(policy: policy, admission: admission)
        let expectedOptionBranch = RegionRestrictedConfigBuilder.restrictedBranchName(
            original: "美国AI", fingerprint: fingerprint)
        let expectedSubBranch = RegionRestrictedConfigBuilder.restrictedBranchName(
            original: "美国池", fingerprint: fingerprint)

        XCTAssertEqual(result.note.nameMapping[expectedOptionBranch], "美国AI", "锁定选项的受限分支")
        XCTAssertEqual(result.note.nameMapping[expectedSubBranch], "美国池", "受限树内部换名子组")
        // 产物内子分支引用已用换名（锁定组成员经受限分支、分支成员经换名子分支）。
        let product = self.groups(result.yaml)
        let optionBranchEntry = product[expectedOptionBranch] ?? [:]
        XCTAssertEqual(
            optionBranchEntry["proxies"] as? [String] ?? [],
            [expectedSubBranch, "直连静态"],
            "受限分支成员引用换名子分支")
    }

    func testSharedPoolManualSelectionNotOverridden() throws {
        try self.writeProvider()
        // 手选 日本AI（非同国目标）：默认保留原选择与路径，仅映射说明标记。
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)),
            manualSelections: ["代理连接": "日本AI"])

        let general = self.groups(result.yaml)["代理连接"] ?? [:]
        XCTAssertEqual(general["type"] as? String, "select", "通用组不改写类型")
        XCTAssertEqual((general["proxies"] as? [String])?.count, 3, "通用组成员保持（指向换名副本）")
        XCTAssertTrue(
            result.note.generalGroups.contains {
                $0.group == "代理连接" && $0.manualTarget == "日本AI" && $0.blocked == false
            },
            "手选不被覆盖，状态入映射说明")

        // v1.5 件L L2.3b：D20 对齐开启时同名原组（美国AI）会被锁定选项与 D20 递归
        // 重复合成（分支名去重），换名记录以分支名为键不互相覆盖——锁定组成员的
        // 受限分支仍在完整映射内。
        let restrictedBranch = result.note.replacements.first { $0.kind == "restricted" }?.branchName ?? ""
        XCTAssertEqual(
            result.note.nameMapping[restrictedBranch],
            "美国AI",
            "锁定选项分支不因 D20 递归重复合成而丢失映射")
    }

    // MARK: - 锚点与特殊字符

    func testAnchorAndMergeKeyConfigResolvedSemantically() throws {
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
            hidden: true
          - name: 日本AI
            <<: {type: fallback, use: [sub]}
            filter: "JP"
          - name: 国外AI
            type: select
            proxies: [美国AI, 日本AI]
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let catalog = self.makeCatalog(yaml)
        let result = try self.build(yaml, admission: self.admission(["US-A", "US-B"], from: catalog))

        // 合并键在加载时展开：美国AI 的 use/filter 语义可见，锁定照常生效。
        let product = self.groups(result.yaml)
        let branchName = (product["国外AI"]?["proxies"] as? [String])?.first ?? ""
        let branch = product[branchName] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "url-test")
        let payload = (self.providers(result.yaml)[result.note.inlineProviderName]?["payload"] as? [[String: Any]]) ??
            []
        XCTAssertEqual(payload.map { $0["name"] as? String }, ["US-A", "US-B"])
        // 非目标段语义等价：rules 不变。
        let root = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        XCTAssertEqual(root["rules"] as? [String] ?? [], ["MATCH,国外AI"])
    }

    // MARK: - 同名不同来源

    func testSameNameBothQualifiedExcludedForSafety() throws {
        let provider1 = "proxies:\n  - {name: US-X, type: socks5, server: 10.0.0.1, port: 1080}\n"
        let provider2 = "proxies:\n  - {name: US-X, type: socks5, server: 10.0.0.2, port: 1080}\n"
        try self.writeProvider("sub.yaml", provider1)
        try self.writeProvider("sub2.yaml", provider2)
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
          sub2:
            type: file
            path: sub2.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [sub, sub2]
          - name: 国外AI
            type: select
            proxies: [美国AI]
        rules:
          - MATCH,国外AI
        """
        let catalog = self.makeCatalog(yaml)
        // 两个同名节点均合格：身份不同、payload 不同，inline 快照同名会歧义——不得准入。
        let bothQualified = RegionAdmissionInput(
            qualifiedIdentities: Set((catalog.nodes["US-X"] ?? []).map(\.identity)),
            hasEvidence: true)
        let result = try self.build(yaml, admission: bothQualified)

        XCTAssertTrue(result.note.rejected, "同名双合格无法安全承载快照，按空集合拒绝")
        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertTrue(
            result.note.rejectReason?.contains("US-X") ?? false,
            "拒绝原因指明同名冲突")

        // 只有一个合格时：可准入该名字（快照仅含合格者）。
        let singleQualified = RegionAdmissionInput(
            qualifiedIdentities: [(catalog.nodes["US-X"] ?? []).first?.identity ?? ""],
            hasEvidence: true)
        let singleResult = try self.build(yaml, admission: singleQualified)
        let singlePayload = (self
            .providers(singleResult.yaml)[singleResult.note.inlineProviderName]?["payload"] as? [[String: Any]]) ?? []
        XCTAssertEqual(singlePayload.map { $0["name"] as? String }, ["US-X"], "单一合格来源可准入")
    }

    // MARK: - D21 嗅探改写

    func testSnifferRemovesExactAIReferenceOnly() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "    - 'Mijia Cloud'", with: "    - 'Mijia Cloud'\n    - ai\n    - 'rule-set:other'")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let root = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        let sniffer = try XCTUnwrap(root["sniffer"] as? [String: Any])
        let skipDomain = sniffer["skip-domain"] as? [String] ?? []
        XCTAssertEqual(Set(skipDomain), ["+.push.apple.com", "Mijia Cloud", "rule-set:other"], "精确命中 AI 引用被移除，其余项不动")
        let sniffKeys = (sniffer["sniff"] as? [String: Any])?.keys.map(\.self) ?? []
        XCTAssertEqual(Set(sniffKeys), ["TLS"], "嗅探其他字段不变")
        XCTAssertEqual(Set(result.note.sniffer.removedReferences), ["rule-set:ai", "ai"])
        XCTAssertTrue(result.note.sniffer.performed)
    }

    func testSnifferUnresolvableRemainingReferenceReported() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "    - 'Mijia Cloud'", with: "    - 'Mijia Cloud'\n    - 'rule-set:other'")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        XCTAssertEqual(result.note.sniffer.unresolvableRemaining, ["rule-set:other"], "改写后自行校验剩余 rule-set 引用")
    }

    func testSnifferSkippedWhenSniffingDisabled() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "sniffer:\n", with: "nobody-sniffer-marker:\n")
        let stripped = yaml.replacingOccurrences(of: "  enable: true\n", with: "")
            .replacingOccurrences(of: "  sniff:\n", with: "  disabled-sniff:\n")
            .replacingOccurrences(of: "  skip-domain:\n", with: "  disabled-skip-domain:\n")
        let result = try self.build(stripped, admission: self.admission(["US-A"], from: self.makeCatalog(stripped)))

        XCTAssertFalse(result.note.sniffer.performed, "嗅探未开启则跳过")
        XCTAssertNotNil(result.note.sniffer.skippedReason, "跳过原因入说明")
    }

    // MARK: - 粘性参数

    func testStickyDisabledKeepsOriginalGroupType() throws {
        try self.writeProvider()
        let catalog = self.makeCatalog(self.baseYAML)
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(sticky: false),
            admission: self.admission(["US-A", "US-B"], from: catalog))

        let product = self.groups(result.yaml)
        let branch = product[(product["国外AI"]?["proxies"] as? [String])?.first ?? ""] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "fallback", "关闭粘性＝维持原组类型")
        XCTAssertNil(branch["tolerance"])
        XCTAssertNil(branch["fixed"])
    }

    func testManualSelectOptionKeepsSelectType() throws {
        try self.writeProvider()
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 美国AI
            type: select
            use: [sub]
            filter: "US"
          - name: 国外AI
            type: select
            proxies: [美国AI]
        rules:
          - MATCH,国外AI
        """
        let result = try self.build(yaml, admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(yaml)))

        let product = self.groups(result.yaml)
        let branch = product[(product["国外AI"]?["proxies"] as? [String])?.first ?? ""] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "select", "不把手选组改成自动组")
        XCTAssertNil(branch["tolerance"])
    }

    // MARK: - 多层引用逐层限制

    func testMultiLayerRestrictionBuildsNestedBranches() throws {
        let providerUS = "proxies:\n  - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}\n"
        let providerUS2 = "proxies:\n  - {name: US-D, type: socks5, server: 10.0.0.4, port: 1080}\n"
        try self.writeProvider("us1.yaml", providerUS)
        try self.writeProvider("us2.yaml", providerUS2)
        let yaml = """
        proxy-providers:
          us1:
            type: file
            path: us1.yaml
          us2:
            type: file
            path: us2.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国池]
          - name: 美国池
            type: select
            proxies: [美国住宅, 美国其他]
          - name: 美国住宅
            type: fallback
            use: [us1]
          - name: 美国其他
            type: fallback
            use: [us2]
        rules:
          - MATCH,国外AI
        """
        let catalog = self.makeCatalog(yaml)
        let result = try self.build(
            yaml,
            policy: self.makePolicy(option: "美国池"),
            admission: self.admission(["US-A", "US-D"], from: catalog))

        let product = self.groups(result.yaml)
        let rootBranchName = (product["国外AI"]?["proxies"] as? [String])?.first ?? ""
        let rootBranch = product[rootBranchName] ?? [:]
        let subBranches = rootBranch["proxies"] as? [String] ?? []
        XCTAssertEqual(subBranches.count, 2, "中间层分支引用子分支")
        for subBranchName in subBranches {
            let entry = product[subBranchName] ?? [:]
            XCTAssertEqual(entry["type"] as? String, "url-test", "各层自动池独立限制")
            XCTAssertNotNil(entry["use"] as? [String])
        }
        // 快照含两个叶子提供者的准入节点。
        let payload = (self.providers(result.yaml)[result.note.inlineProviderName]?["payload"] as? [[String: Any]]) ??
            []
        XCTAssertEqual(Set(payload.map { $0["name"] as? String }), ["US-A", "US-D"])
        XCTAssertTrue(result.note.readback.count >= 2)
    }

    // MARK: - 通用组（D20）两态

    func testGeneralGroupNarrowedWhenSameCountryNodesExist() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)))

        let product = self.groups(result.yaml)
        XCTAssertNil(product["代理连接"], "D20 前半句：有同国合格节点时原组名整组换名收窄")
        let status = result.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(status?.sameCountryPathAvailable, true)
        XCTAssertEqual(status?.narrowed, true)
        let branchName = status?.narrowedBranchName ?? ""
        XCTAssertFalse(branchName.isEmpty)
        XCTAssertNotNil(product[branchName], "收窄分支存在于产物")
        XCTAssertTrue(
            result.note.readback.contains { $0.group == branchName },
            "收窄分支给出 all／now 读回期望")
        // 规则目标改写到收窄分支名。
        let rules = try (XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any]))["rules"] as? [String] ?? []
        XCTAssertTrue(rules.contains { $0 == "MATCH,\(branchName)" }, "引用整组改写到收窄分支")
    }

    func testGeneralGroupBlockedWhenEmptyAndBlockingEnabled() throws {
        try self.writeProvider()
        let yaml = self.generalGroupYAML()
        let catalog = self.makeCatalog(yaml)
        // 日本AI 子树无合格（US）节点且已有证据：开启空池阻断时生成拒绝路径。
        let blocked = try self.build(
            yaml,
            policy: self.makePolicy(blockWhenEmpty: true),
            admission: self.admission(["US-A"], from: catalog))
        XCTAssertEqual(
            self.groups(blocked.yaml)["日本代理"]?["proxies"] as? [String] ?? [],
            ["REJECT"],
            "空池阻断开启：无同国可用路径的通用组生成拒绝路径")
        XCTAssertEqual(self.groups(blocked.yaml)["日本代理"]?["type"] as? String, "select")
        XCTAssertTrue(blocked.note.generalGroups.contains { $0.group == "日本代理" && $0.blocked == true })

        // 默认（阻断关）：保留原配置并持续提醒。
        let kept = try self.build(yaml, admission: self.admission(["US-A"], from: catalog))
        let keptEntry = self.groups(kept.yaml)["日本代理"] ?? [:]
        XCTAssertEqual(keptEntry["type"] as? String, "select")
        XCTAssertEqual((keptEntry["proxies"] as? [String])?.count, 1, "成员保持（指向换名副本）")
        XCTAssertTrue(((keptEntry["proxies"] as? [String])?.first ?? "").contains("日本AI"))
        XCTAssertTrue(
            kept.note.generalGroups
                .contains { $0.group == "日本代理" && $0.blocked == false && $0.sameCountryPathAvailable == false },
            "未同国／持续提醒入说明")
    }

    func testGeneralGroupManualTargetDomainAndExclusion() throws {
        try self.writeProvider()
        let yaml = self.generalGroupYAML()
        let catalog = self.makeCatalog(yaml)

        // 手选目标约束计算域：目标（日本AI）内无同国节点，阻断开启时同样阻断。
        let manualBlocked = try self.build(
            yaml,
            policy: self.makePolicy(blockWhenEmpty: true),
            admission: self.admission(["US-A"], from: catalog),
            manualSelections: ["日本代理": "日本AI"])
        XCTAssertEqual(self.groups(manualBlocked.yaml)["日本代理"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertTrue(
            manualBlocked.note.generalGroups
                .contains { $0.group == "日本代理" && $0.manualTarget == "日本AI" && $0.blocked == true })

        // 逐组例外：被排除的组不被改写。
        let excluded = try self.build(
            yaml,
            policy: self.makePolicy(blockWhenEmpty: true, excluded: ["日本代理"]),
            admission: self.admission(["US-A"], from: catalog))
        let excludedEntry = self.groups(excluded.yaml)["日本代理"] ?? [:]
        XCTAssertEqual((excludedEntry["proxies"] as? [String])?.count, 1, "排除的组不改写")
        XCTAssertTrue(
            excluded.note.generalGroups.contains { $0.group == "日本代理" && $0.excluded == true && $0.blocked == false })
    }

    func testGeneralGroupsUntouchedWhenAlignDisabled() throws {
        try self.writeProvider()
        let catalog = self.makeCatalog(self.baseYAML)
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(alignGeneralExit: false),
            admission: self.admission(["US-A"], from: catalog))

        XCTAssertTrue(
            result.note.generalGroups.allSatisfy { $0.group != "代理连接" },
            "同国策略关闭时不评估通用组")
    }

    // MARK: - 手选冲突只报告不改

    func testManualConflictReportedWithoutChangingLock() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)),
            manualSelections: ["国外AI": "日本AI", "其他组": "任意"])

        // 冲突条目供界面呈报，不改锁、不清账本、不改其他手选。
        XCTAssertTrue(
            result.note.conflicts.contains {
                $0.group == "国外AI" && $0.manualTarget == "日本AI" && $0.lockedTarget == "美国AI"
            })
        let product = self.groups(result.yaml)
        XCTAssertEqual((product["国外AI"]?["proxies"] as? [String])?.count, 1, "锁定照常生效（不悄悄改锁）")
        XCTAssertEqual(result.note.conflicts.filter { $0.group != "国外AI" }.count, 0, "其他手选不产生冲突条目")
    }

    // MARK: - 非目标段与隐私

    func testNonTargetSectionsPreservedIncludingRuleOrder() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "rules:\n", with: "rules:\n  - DOMAIN-SUFFIX,internal.example,DIRECT\n")
        let result = try self.build(
            yaml,
            policy: self.makePolicy(alignGeneralExit: false),
            admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let originalRoot = try XCTUnwrap(Yams.load(yaml: yaml) as? [String: Any])
        let productRoot = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        XCTAssertEqual(
            productRoot["rules"] as? [String] ?? [],
            originalRoot["rules"] as? [String] ?? [],
            "原规则优先级与内容不变（目标仍是原组名）")
        XCTAssertTrue(
            self.semanticEqual(productRoot["rule-providers"], originalRoot["rule-providers"]),
            "规则提供者段不改写")
        XCTAssertTrue(
            self.semanticEqual(productRoot["proxies"], originalRoot["proxies"]),
            "静态节点不被改写")
    }

    /// 语义相等（映射键序无关、序列保序）。
    private func semanticEqual(_ left: Any?, _ right: Any?) -> Bool {
        switch (left, right) {
        case (nil, nil):
            true
        case let (left as [String: Any], right as [String: Any]):
            left.count == right.count && left.keys.allSatisfy {
                self.semanticEqual(left[$0], right[$0])
            }
        case let (left as [Any], right as [Any]):
            left.count == right.count && zip(left, right).allSatisfy {
                self.semanticEqual($0, $1)
            }
        case let (left as String, right as String):
            left == right
        case let (left as Bool, right as Bool):
            left == right
        case let (left as Int, right as Int):
            left == right
        default:
            false
        }
    }

    func testNoteContainsNoNodeAddressesOrSecrets() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)))

        let json = try self.noteJSON(result.note)
        XCTAssertFalse(json.contains("10.0.0."), "映射说明不含节点地址")
        XCTAssertFalse(json.contains("127.0.0.1"))
        XCTAssertFalse(json.contains("generate_204"), "健康检查 URL 属节点参数范畴不入账本")
    }

    // MARK: - 引用一致性

    func testRulesReferencingRenamedSiblingAreRewritten() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "  - MATCH,代理连接\n", with: "  - MATCH,代理连接\n  - DOMAIN,neo.ai,日本AI\n")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let productRules = try (Yams.load(yaml: result.yaml) as? [String: Any])?["rules"] as? [String] ?? []
        let rewritten = productRules.contains { rule in
            rule.hasPrefix("DOMAIN,neo.ai,") && rule.contains("日本AI") && rule != "DOMAIN,neo.ai,日本AI"
        }
        XCTAssertTrue(rewritten, "指向被换名地区分支的规则目标同步改写")
        XCTAssertEqual(productRules.first, "RULE-SET,ai,国外AI")
    }

    // MARK: - 缓存注入免疫（C1/I2/I3）

    func testStoreSelectedDisabledAndOtherProfileFieldsPreserved() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "rules:\n",
            with: "profile:\n  store-fake-ip: true\nrules:\n")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let root = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        let profile = try XCTUnwrap(root["profile"] as? [String: Any])
        XCTAssertEqual(profile["store-selected"] as? Bool, false, "受限产物一律关闭选择缓存（§0.6 免疫手段）")
        XCTAssertEqual(profile["store-fake-ip"] as? Bool, true, "其他 profile 字段原样保留")
        XCTAssertEqual(result.note.storeSelectedDisabled, true, "映射说明记录缓存已关闭")
    }

    func testLockedGroupUndeterminableProducesRejectProduct() throws {
        // 混合形态：锁定组自身 use 了远程提供者（成员集合不可证明），即使选项组可判定。
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
          remote:
            type: http
            url: https://example.invalid/p
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI]
            use: [remote]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        XCTAssertEqual(self.groups(result.yaml)["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"])
        XCTAssertTrue(result.note.rejected, "锁定组不可判定 → 拒绝产物，不阻断其余业务")
        XCTAssertTrue(result.note.rejectReason?.contains("不可判定") ?? false)
        XCTAssertEqual(self.groups(result.yaml)["美国AI"]?["type"] as? String, "fallback", "非受保护路径照常")
    }

    func testLockedOptionIsStaticNodeBuildsBranch() throws {
        // I2：锁定到具体静态节点——产物内该节点内容冻结且缓存已关闭，不再被可解析性检查误拒。
        let yaml = """
        proxies:
          - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [直连静态, 美国AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let catalog = self.makeCatalog(yaml)
        let result = try self.build(
            yaml,
            policy: self.makePolicy(option: "直连静态"),
            admission: self.admission(["直连静态"], from: catalog))

        let product = self.groups(result.yaml)
        let branchName = (product["国外AI"]?["proxies"] as? [String])?.first ?? ""
        XCTAssertFalse(branchName.isEmpty, "锁定到具体静态节点可构建受限分支")
        XCTAssertEqual(product[branchName]?["proxies"] as? [String] ?? [], ["直连静态"], "静态节点经显式名引用")
        let nodes = try (XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any]))["proxies"] as? [[String: Any]] ?? []
        XCTAssertEqual(
            (nodes.first { $0["name"] as? String == "直连静态" } ?? [:])["server"] as? String ?? "",
            "127.0.0.1",
            "静态节点原样保留")
        XCTAssertNil(product["美国AI"], "其余地区分支仍按共享规则处置")
    }

    func testProviderLeafMemberClassifiedResolvableViaProvider() throws {
        // I3：锁定组直接 use 提供者——叶子名经保留提供者仍可解析，不得谎报 removed。
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            use: [sub]
            filter: "US|JP"
            proxies: [美国AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let result = try self.build(yaml, admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(yaml)))

        let leafReplacements = result.note.replacements.filter { $0.kind == "resolvableViaProvider" }
        XCTAssertFalse(leafReplacements.isEmpty, "提供者叶子名归类为「经保留提供者仍可解析」")
        XCTAssertTrue(leafReplacements.contains { $0.originalGroup == "US-A" })
        XCTAssertTrue(
            leafReplacements.allSatisfy { replacement in
                replacement.reasons.contains { $0.contains("选择缓存") }
            },
            "原因说明注入由关闭选择缓存封住")
        XCTAssertFalse(
            result.note.replacements.contains { $0.kind == "removed" && $0.originalGroup == "US-A" },
            "不再谎报 removed")
        // 提供者照常保留（供发现更新），产物校验通过（build 未抛错）。
        XCTAssertNotNil(self.providers(result.yaml)["sub"])
    }

    // MARK: - 规则选项段剥离（I1）

    func testRuleRewritePreservesNoResolveSuffix() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "  - MATCH,代理连接\n",
            with: "  - DOMAIN,neo.ai,日本AI,no-resolve\n")
            .replacingOccurrences(
                of: "      - name: 代理连接\n        type: select\n        proxies: [美国AI, 日本AI, DIRECT]\n",
                with: "      - name: 代理连接\n        type: select\n        proxies: [日本AI]\n")
        let result = try self.build(
            yaml,
            policy: self.makePolicy(alignGeneralExit: false),
            admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let rules = try (XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any]))["rules"] as? [String] ?? []
        let rewritten = rules.first { $0.hasPrefix("DOMAIN,neo.ai,") } ?? ""
        XCTAssertTrue(
            rewritten.hasSuffix(",no-resolve") && rewritten != "DOMAIN,neo.ai,日本AI,no-resolve",
            "目标段按真实目标换名，no-resolve 选项段保留")
    }

    func testGeneralGroupEnumerationIncludesNoResolveTargets() throws {
        try self.writeProvider()
        let yaml = self.generalGroupYAML().replacingOccurrences(
            of: "  - MATCH,日本代理\n", with: "  - MATCH,日本代理,no-resolve\n")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        XCTAssertTrue(
            result.note.generalGroups.contains { $0.group == "日本代理" && $0.sameCountryPathAvailable == false },
            "带 no-resolve 的规则目标仍进入通用组枚举（目标＝日本代理，不是 no-resolve）")
    }

    func testSnifferAIRulesetWithNoResolveRule() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "  - RULE-SET,ai,国外AI\n", with: "  - RULE-SET,ai,国外AI,no-resolve\n")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        XCTAssertEqual(
            Set(result.note.sniffer.removedReferences), ["rule-set:ai"],
            "带 no-resolve 的 AI 规则集引用仍被识别并移除")
    }

    // MARK: - 保留字段与核对（M6/M7）

    func testStickyDisabledPreservesStrategyAndIdleTimeout() throws {
        let yaml = """
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 美国池
            type: load-balance
            use: [sub]
            filter: "US"
            strategy: round-robin
            idle-timeout: 30
            expected-status: "204"
          - name: 国外AI
            type: select
            proxies: [美国池]
        rules:
          - MATCH,国外AI
        """
        try self.writeProvider()
        let result = try self.build(
            yaml,
            policy: self.makePolicy(option: "美国池", sticky: false),
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(yaml)))

        let product = self.groups(result.yaml)
        let branch = product[(product["国外AI"]?["proxies"] as? [String])?.first ?? ""] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "load-balance", "粘性关闭维持原类型")
        XCTAssertEqual(branch["strategy"] as? String, "round-robin", "load-balance 语义字段不丢")
        XCTAssertEqual(branch["idle-timeout"] as? Int, 30)
        XCTAssertEqual(branch["expected-status"] as? String, "204")
    }

    func testRenamedStaticNodeDialerProxySurvivesVerify() throws {
        // M7：静态节点的 dialer-proxy 指向被换名的组，核对按映射比较，不误报失败。
        let yaml = """
        proxies:
          - {name: 拨号节点, type: socks5, server: 127.0.0.1, port: 1080, dialer-proxy: 日本AI}
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI, 日本AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
          - name: 日本AI
            type: fallback
            use: [sub]
            filter: "JP"
          - name: 代理连接
            type: select
            proxies: [日本AI]
        rules:
          - MATCH,国外AI
          - MATCH,代理连接
        """
        try self.writeProvider()
        let result = try self.build(
            yaml,
            policy: self.makePolicy(alignGeneralExit: false),
            admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let nodes = try (XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any]))["proxies"] as? [[String: Any]] ?? []
        let dialerNode = nodes.first { $0["name"] as? String == "拨号节点" } ?? [:]
        XCTAssertTrue(
            (dialerNode["dialer-proxy"] as? String ?? "")
                .contains("日本AI") && dialerNode["dialer-proxy"] as? String != "日本AI",
            "静态节点 dialer-proxy 同步换名")
    }

    // MARK: - 手选保留（I4）

    func testManualSelectionWithinLockSubtreePreservedAsDefaultSelected() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)),
            manualSelections: ["美国AI": "US-A"])

        let product = self.groups(result.yaml)
        let branchName = (product["国外AI"]?["proxies"] as? [String])?.first ?? ""
        let branch = product[branchName] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "select", "锁定子树内有合格手选目标时分支保持 select")
        XCTAssertEqual(branch["default-selected"] as? String, "US-A", "手选作为启动偏好保留")
        XCTAssertNil(branch["fixed"], "不设手动固定（D22）")
        let inlinePayload = (self
            .providers(result.yaml)[result.note.inlineProviderName]?["payload"] as? [[String: Any]]) ?? []
        XCTAssertEqual(
            inlinePayload.map { $0["name"] as? String ?? "" }, ["US-A", "US-B"],
            "成员仍为全部合格节点，锁定国家内可切换")
    }

    // MARK: - D20 通用组同国收窄

    func testGeneralGroupNarrowedWithinManualSubgroupTarget() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)),
            manualSelections: ["代理连接": "美国AI"])

        let product = self.groups(result.yaml)
        XCTAssertNil(product["代理连接"], "手选域收窄同样整组换名")
        let status = result.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(status?.narrowed, true)
        XCTAssertEqual(status?.manualTarget, "美国AI")
        let branchName = status?.narrowedBranchName ?? ""
        let branch = product[branchName] ?? [:]
        XCTAssertEqual(branch["type"] as? String, "select", "收窄分支沿用被换名组（代理连接）的类型")
        XCTAssertEqual((branch["proxies"] as? [String] ?? []).count, 0, "手选域=子组：分支成员来自该子树的合格节点")
        XCTAssertNotNil(branch["use"] as? [String], "叶子经 inline 快照承载")
        let payload = (self.providers(result.yaml)[result.note.inlineProviderName]?["payload"] as? [[String: Any]]) ??
            []
        XCTAssertEqual(Set(payload.map { $0["name"] as? String ?? "" }), ["US-A", "US-B"], "只在手选目标内取合格节点")
        // P3：手选为子组时规则目标同样改写到收窄分支名（不再指向已换名的原组）。
        let rules = try (XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any]))["rules"] as? [String] ?? []
        XCTAssertTrue(rules.contains { $0 == "MATCH,\(branchName)" }, "手选子组域收窄：规则目标改写到收窄分支")
        // v1.5 件L 协同修正（次要6）：映射导出附带「被压平子组 → 宿主分支」条目，
        // 供回放识别「已由宿主分支承载」、不记误导性跳过日志。
        XCTAssertEqual(result.note.flattenedSubGroups["美国AI"], branchName, "被压平子组记录宿主分支")
    }

    /// 协同复验（次要建议3）：note 缺 nameMapping／flattenedSubGroups 键的 JSON 可解码
    /// 为默认空值（自定义 init(from:) 用 decodeIfPresent，与策略状态文件同口径），
    /// 其余字段照常解码。
    func testNoteDecodesWithoutMappingKeys() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)),
            manualSelections: ["代理连接": "美国AI"])
        let data = try JSONEncoder().encode(result.note)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "nameMapping")
        object.removeValue(forKey: "flattenedSubGroups")
        let stripped = try JSONSerialization.data(withJSONObject: object)

        let decoded = try JSONDecoder().decode(RegionRestrictionNote.self, from: stripped)
        XCTAssertEqual(decoded.nameMapping, [:], "缺键解码为空映射")
        XCTAssertEqual(decoded.flattenedSubGroups, [:], "缺键解码为空压平表")
        XCTAssertEqual(decoded.lockedGroup, result.note.lockedGroup)
        XCTAssertEqual(decoded.lockedOption, result.note.lockedOption)
        XCTAssertEqual(decoded.originalOptions, result.note.originalOptions)
        XCTAssertEqual(decoded.replacements, result.note.replacements)
        XCTAssertEqual(decoded.generalGroups, result.note.generalGroups)
        XCTAssertEqual(decoded.readback, result.note.readback)
        XCTAssertEqual(decoded.storeSelectedDisabled, result.note.storeSelectedDisabled)
    }

    func testGeneralGroupManualLeafTargetTwoStates() throws {
        let yaml = """
        proxies:
          - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-providers:
          sub:
            type: file
            path: sub.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI]
          - name: 美国AI
            type: fallback
            use: [sub]
            filter: "US"
          - name: 代理连接
            type: select
            proxies: [美国AI, 直连静态]
        rules:
          - MATCH,国外AI
          - MATCH,代理连接
        """
        try self.writeProvider()

        // 手选目标＝叶子节点且合格：收窄分支只含该叶子。
        let qualified = try self.build(
            yaml,
            admission: self.admission(["US-A", "直连静态"], from: self.makeCatalog(yaml)),
            manualSelections: ["代理连接": "直连静态"])
        let narrowedStatus = qualified.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(narrowedStatus?.narrowed, true)
        let narrowedBranch = self.groups(qualified.yaml)[narrowedStatus?.narrowedBranchName ?? ""] ?? [:]
        XCTAssertEqual(narrowedBranch["proxies"] as? [String] ?? [], ["直连静态"], "叶子合格则保留为唯一成员")

        // 手选目标＝叶子节点但不合格：保留原路径＋提醒。
        let unqualified = try self.build(
            yaml,
            admission: self.admission(["US-A"], from: self.makeCatalog(yaml)),
            manualSelections: ["代理连接": "直连静态"])
        let keptStatus = unqualified.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(keptStatus?.narrowed, false, "目标不合格不收窄")
        XCTAssertEqual(keptStatus?.sameCountryPathAvailable, false)
        let keptMembers = self.groups(unqualified.yaml)["代理连接"]?["proxies"] as? [String] ?? []
        XCTAssertEqual(keptMembers.count, 2, "手选目标未准入：维持原路径")
        XCTAssertTrue(keptMembers.contains("直连静态"))
        XCTAssertTrue(keptMembers.contains { $0.contains("美国AI") && $0 != "美国AI" }, "指向换名副本")
    }

    func testGeneralGroupNotNarrowdWithoutEvidence() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(),
            admission: self.admission([], from: self.makeCatalog(self.baseYAML), hasEvidence: false))

        let status = result.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(status?.narrowed, false, "无证据不改写")
        XCTAssertNotNil(self.groups(result.yaml)["代理连接"], "通用组原条目保留")
    }

    func testExcludedGeneralGroupNotNarrowed() throws {
        try self.writeProvider()
        let result = try self.build(
            self.baseYAML,
            policy: self.makePolicy(excluded: ["代理连接"]),
            admission: self.admission(["US-A", "US-B"], from: self.makeCatalog(self.baseYAML)))

        let status = result.note.generalGroups.first { $0.group == "代理连接" }
        XCTAssertEqual(status?.excluded, true)
        XCTAssertEqual(status?.narrowed, false, "排除名单里的组不收窄")
        XCTAssertNotNil(self.groups(result.yaml)["代理连接"], "排除组原条目保留")
    }

    func testGeneralGroupNarrowingKeepsNonTargetSections() throws {
        try self.writeProvider()
        let yaml = self.baseYAML.replacingOccurrences(
            of: "rules:\n", with: "dns:\n  enable: true\nrules:\n")
        let result = try self.build(yaml, admission: self.admission(["US-A"], from: self.makeCatalog(yaml)))

        let originalRoot = try XCTUnwrap(Yams.load(yaml: yaml) as? [String: Any])
        let productRoot = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        XCTAssertTrue(
            self.semanticEqual(productRoot["dns"], originalRoot["dns"]),
            "收窄不改写非目标段（核对全程执行）")
        XCTAssertTrue(
            self.semanticEqual(productRoot["rule-providers"], originalRoot["rule-providers"]))
    }
}

extension Data {
    var utf8String: String {
        String(data: self, encoding: .utf8) ?? ""
    }
}

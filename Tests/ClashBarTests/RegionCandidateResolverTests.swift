import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.1 第一条：从原始组图计算候选——递归展开显式节点、子组、use、include-all*
/// 与原有包含／排除条件，保留原顺序、拨号依赖与企业代理设置；检测环、重复名称、
/// 内置策略、未解析引用与不支持的写法；节点身份按「配置＋提供者＋有效节点内容」。
final class RegionCandidateResolverTests: XCTestCase {
    private var home: URL!
    private var workingDirectory: URL!

    override func setUp() {
        super.setUp()
        self.home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.workingDirectory = self.home.appendingPathComponent("wd")
        try? FileManager.default.createDirectory(
            at: self.workingDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        super.tearDown()
    }

    private func write(_ text: String, to name: String, in directory: URL? = nil) throws {
        let target = (directory ?? self.workingDirectory).appendingPathComponent(name)
        try XCTUnwrap(text.data(using: .utf8)).write(to: target, options: .atomic)
    }

    /// 统一构造：按测试工作目录装载提供者内容后解析（装载路径用例显式传 .zhHans）。
    private func resolve(_ yaml: String) -> RegionCandidateCatalog {
        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)
        return RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: providers, language: .zhHans)
    }

    private let providerP1 = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: "US-B Premium", type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    private let providerP2 = """
    proxies:
      - {name: 静态A, type: socks5, server: 10.0.0.9, port: 1080}
      - {name: US-D, type: vmess, server: 10.0.0.4, port: 443}
    """

    // MARK: - 成员展开与顺序

    func testResolvesExplicitNodesBuiltinsAndSubgroupsInOrder() throws {
        let yaml = """
        proxies:
          - {name: 静态A, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-groups:
          - name: 顶层组
            type: select
            proxies: [静态A, DIRECT, 池组]
          - name: 池组
            type: fallback
            use: [p1]
        rules:
          - MATCH,顶层组
        """
        try self.write(self.providerP1, to: "p1.yaml")

        let catalog = self.resolve(yaml)

        let members = try XCTUnwrap(catalog.groups["顶层组"]?.members)
        let expected: [RegionMemberRef] = [
            .node(name: "静态A", identity: catalog.nodes["静态A"]?.first?.identity ?? ""),
            .builtin(name: "DIRECT"),
            .group(name: "池组"),
        ]
        XCTAssertEqual(members, expected, "显式成员按声明顺序解析：节点、内置策略、子组")
        XCTAssertTrue(catalog.groups["顶层组"]?.isDeterminable ?? false)
    }

    func testUseWithGroupLevelFilterAndExclude() throws {
        let yaml = """
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
        proxy-groups:
          - name: 池组
            type: fallback
            use: [p1]
            filter: "US"
            exclude-filter: "Premium"
        """
        try self.write(self.providerP1, to: "p1.yaml")

        let catalog = self.resolve(yaml)

        let members = catalog.groups["池组"]?.members ?? []
        XCTAssertEqual(members.map(\.displayName), ["US-A"], "filter 含入、exclude-filter 剔除；保留提供者声明顺序")
        XCTAssertEqual(members.count, 1)
        if case let .node(name, identity) = members.first {
            XCTAssertEqual(name, "US-A")
            XCTAssertEqual(catalog.nodes["US-A"]?.first?.identity, identity)
        } else {
            XCTFail("应为节点成员")
        }
    }

    func testExcludeTypeFiltersProviderNodes() throws {
        let yaml = """
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
        proxy-groups:
          - name: 池组
            type: url-test
            use: [p1]
            exclude-type: [vmess]
        """
        let mixed = """
        proxies:
          - {name: N1, type: socks5, server: 10.0.0.1, port: 1080}
          - {name: N2, type: vmess, server: 10.0.0.2, port: 443}
        """
        try self.write(mixed, to: "p1.yaml")

        let catalog = self.resolve(yaml)

        XCTAssertEqual(
            catalog.groups["池组"]?.members.map(\.displayName), ["N1"], "exclude-type 剔除指定类型节点")
    }

    func testProviderLevelFilterApplied() throws {
        let yaml = """
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
            filter: "US"
        proxy-groups:
          - name: 池组
            type: fallback
            use: [p1]
        """
        try self.write(self.providerP1, to: "p1.yaml")

        let catalog = self.resolve(yaml)

        XCTAssertEqual(
            catalog.groups["池组"]?.members.map(\.displayName),
            ["US-A", "US-B Premium"],
            "提供者级 filter 先收窄，组级过滤在其上叠加")
    }

    func testIncludeAllProxiesAndProviders() throws {
        let yaml = """
        proxies:
          - {name: 静态A, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
          p2:
            type: file
            path: p2.yaml
        proxy-groups:
          - name: 全量组
            type: url-test
            include-all: true
        """
        try self.write(self.providerP1, to: "p1.yaml")
        try self.write(self.providerP2, to: "p2.yaml")

        let catalog = self.resolve(yaml)

        let names = Set(catalog.groups["全量组"]?.members.map(\.displayName) ?? [])
        XCTAssertEqual(names, ["US-A", "US-B Premium", "JP-C", "静态A", "US-D"], "include-all 引入静态节点与全部提供者节点")
    }

    // MARK: - 不可判定类别

    func testCycleMembersAreUndeterminable() {
        let yaml = """
        proxy-groups:
          - {name: A组, type: select, proxies: [B组]}
          - {name: B组, type: select, proxies: [A组]}
        """
        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: [:])

        XCTAssertFalse(catalog.groups["A组"]?.isDeterminable ?? true, "环成员不可判定")
        XCTAssertFalse(catalog.groups["B组"]?.isDeterminable ?? true)
        XCTAssertTrue(catalog.issues.contains { $0.contains("环") }, "环作为 issue 记录")
    }

    func testUnresolvedReferenceIsUndeterminable() {
        let yaml = """
        proxy-groups:
          - name: 池组
            type: select
            proxies: [不存在的节点]
        """
        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: [:])

        XCTAssertFalse(catalog.groups["池组"]?.isDeterminable ?? true)
        guard case let .unresolved(name, reason)? = catalog.groups["池组"]?.members.first else {
            return XCTFail("未解析引用应保留成员标记")
        }
        XCTAssertEqual(name, "不存在的节点")
        XCTAssertFalse(reason.isEmpty, "未解析引用带原因")
    }

    func testUnavailableProviderMakesGroupUndeterminable() throws {
        let yaml = """
        proxy-providers:
          remote:
            type: http
            url: https://example.invalid/p
        proxy-groups:
          - name: 池组
            type: fallback
            use: [remote]
        """
        try self.write(self.providerP1, to: "p1.yaml")
        let catalog = self.resolve(yaml)

        XCTAssertFalse(catalog.groups["池组"]?.isDeterminable ?? true, "提供者内容不可得＝成员集合不可证明")
        XCTAssertTrue(
            catalog.groups["池组"]?.undeterminableReasons.contains { $0.contains("remote") } ?? false,
            "原因指明提供者")
    }

    func testUnsupportedRelayGroupIsUndeterminable() {
        let yaml = """
        proxies:
          - {name: N1, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-groups:
          - {name: 链组, type: relay, proxies: [N1]}
        """
        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: [:])

        XCTAssertFalse(catalog.groups["链组"]?.isDeterminable ?? true, "relay 组语义为链式代理，锁定不可证明安全")
    }

    func testDuplicateGroupNamesAreUndeterminable() {
        let yaml = """
        proxy-groups:
          - {name: 重名组, type: select, proxies: [DIRECT]}
          - {name: 重名组, type: url-test, use: [p1]}
        """
        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: [:])

        XCTAssertFalse(catalog.groups["重名组"]?.isDeterminable ?? true, "重复组名不可判定")
        XCTAssertTrue(catalog.issues.contains { $0.contains("重名组") })
    }

    // MARK: - 节点身份（配置＋提供者＋有效节点内容）

    func testIdentitySameNameDifferentSource() throws {
        let yaml = """
        proxies:
          - {name: 静态A, type: socks5, server: 127.0.0.1, port: 1080}
        proxy-providers:
          p2:
            type: file
            path: p2.yaml
        """
        try self.write(self.providerP2, to: "p2.yaml")
        let catalog = self.resolve(yaml)

        let candidates = try XCTUnwrap(catalog.nodes["静态A"])
        XCTAssertEqual(candidates.count, 2, "同名不同来源＝两个候选")
        let marks = Set(candidates.map(\.identity))
        XCTAssertEqual(marks.count, 2, "同名不同来源身份不同")
        let providers = Set(candidates.map(\.provider))
        XCTAssertEqual(providers, [nil, "p2"])
    }

    func testIdentityChangesWhenContentChanges() {
        let configID = "/tmp/a.yaml"
        let before: [String: Any] = ["name": "US-A", "type": "socks5", "server": "10.0.0.1", "port": 1080]
        var after = before
        after["server"] = "10.0.0.101"

        XCTAssertNotEqual(
            RegionNodeIdentity.mark(configID: configID, provider: "p1", node: before),
            RegionNodeIdentity.mark(configID: configID, provider: "p1", node: after),
            "同名换内容必须得到不同标记")
    }

    func testIdentityStableAcrossReorder() {
        let configID = "/tmp/a.yaml"
        let node: [String: Any] = ["name": "US-A", "type": "socks5", "server": "10.0.0.1", "port": 1080]
        let reordered: [String: Any] = ["port": 1080, "server": "10.0.0.1", "type": "socks5", "name": "US-A"]

        XCTAssertEqual(
            RegionNodeIdentity.mark(configID: configID, provider: "p1", node: node),
            RegionNodeIdentity.mark(configID: configID, provider: "p1", node: reordered),
            "映射键序不影响身份（内容哈希按键序规范化）")
    }

    func testIdentityBindsConfigAndProvider() {
        let node: [String: Any] = ["name": "US-A", "type": "socks5", "server": "10.0.0.1", "port": 1080]

        XCTAssertNotEqual(
            RegionNodeIdentity.mark(configID: "/tmp/a.yaml", provider: "p1", node: node),
            RegionNodeIdentity.mark(configID: "/tmp/b.yaml", provider: "p1", node: node),
            "身份绑定配置")
        XCTAssertNotEqual(
            RegionNodeIdentity.mark(configID: "/tmp/a.yaml", provider: "p1", node: node),
            RegionNodeIdentity.mark(configID: "/tmp/a.yaml", provider: "p2", node: node),
            "身份绑定提供者")
    }

    // MARK: - 有效参数保留

    func testNodePayloadRetainsDialerProxyAndFields() throws {
        let yaml = """
        proxies:
          - {name: 静态A, type: socks5, server: 127.0.0.1, port: 1080, dialer-proxy: 中转组}
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
        proxy-groups:
          - name: 中转组
            type: select
            proxies: [静态A]
        """
        try self.write(self.providerP1, to: "p1.yaml")
        let catalog = self.resolve(yaml)

        let payload = try XCTUnwrap(catalog.nodes["静态A"]?.first?.payload)
        XCTAssertEqual(payload["dialer-proxy"] as? String, "中转组", "拨号依赖随节点内容保留")
        XCTAssertEqual(payload["server"] as? String, "127.0.0.1")
        XCTAssertEqual(payload["port"] as? Int, 1080)
    }

    // MARK: - 提供者内容装载

    func testLoaderReadsFileProviderRelativeToWorkingDirectory() throws {
        let yaml = """
        proxy-providers:
          p1:
            type: file
            path: p1.yaml
          abs:
            type: file
            path: \(self.workingDirectory.appendingPathComponent("abs.yaml").path)
        """
        try self.write(self.providerP1, to: "p1.yaml")
        try self.write(self.providerP2, to: "abs.yaml")

        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertEqual(snapshots["p1"]?.nodes?.count, 3, "相对路径按 -d 工作目录解析")
        XCTAssertEqual(snapshots["abs"]?.nodes?.count, 2, "绝对路径直接读取")
    }

    func testLoaderParsesInlineProviderPayload() {
        let yaml = """
        proxy-providers:
          inline-p:
            type: inline
            payload:
              - {name: IN-1, type: socks5, server: 10.9.0.1, port: 1080}
        """
        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertEqual(snapshots["inline-p"]?.nodes?.first?["name"] as? String, "IN-1", "inline 提供者按平铺节点列表读取")
    }

    func testLoaderHttpProviderUnavailableWithReason() {
        let yaml = """
        proxy-providers:
          remote:
            type: http
            url: https://example.invalid/p
        """
        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertNil(snapshots["remote"]?.nodes, "未声明本地缓存路径的远程提供者不可用")
        XCTAssertNotNil(snapshots["remote"]?.unavailableReason)
    }

    // MARK: - 远程类型提供者的本地缓存（内核把远程内容缓存在 path 指向的文件）

    private func makeProvidersDirectory() throws -> URL {
        let dir = self.workingDirectory.appendingPathComponent("providers")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testRemoteProviderCacheFeedsRegionGroupCandidates() throws {
        let providersDir = try self.makeProvidersDirectory()
        try self.write(self.providerP1, to: "link1.yaml", in: providersDir)
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: providers/link1.yaml
        proxy-groups:
          - name: 国外AI
            type: select
            proxies: [美国AI]
          - name: 美国AI
            type: fallback
            use: [link1]
            filter: "US"
            hidden: true
            empty-fallback: REJECT
        """

        let catalog = self.resolve(yaml)

        XCTAssertEqual(
            catalog.groups["美国AI"]?.members.map(\.displayName) ?? [], ["US-A", "US-B Premium"],
            "远程提供者按 path 本地缓存解析组成员")
        XCTAssertTrue(catalog.groups["美国AI"]?.isDeterminable ?? false, "缓存可读＝成员集合可证明")
        XCTAssertEqual(
            RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog), 2,
            "候选数大于 0，不再被误判为空池")
        XCTAssertEqual(
            RegionLockProbeTargetCollector.candidateCount(option: "国外AI", catalog: catalog), 2,
            "外层 select 组的子树候选同样到位")
    }

    func testRemoteProviderCacheMissingRecordsUnavailable() throws {
        _ = try self.makeProvidersDirectory()
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: providers/link1.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [link1]
        """

        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        XCTAssertNil(providers["link1"]?.nodes, "缓存缺失＝不可用，不是空提供者")
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("remote_cache_missing") ?? false, "如实记缓存缺失（本地化 key）")

        let catalog = self.resolve(yaml)
        XCTAssertEqual(catalog.groups["美国AI"]?.members ?? [], [], "组无成员")
        XCTAssertFalse(catalog.groups["美国AI"]?.isDeterminable ?? true, "不可判定而非空池")
        XCTAssertTrue(
            catalog.issues.contains { $0.contains("提供者内容不可得「link1」") },
            "目录 issues 如实记一条不可用说明")
    }

    func testRemoteProviderCacheCorruptRecordsUnavailable() throws {
        let providersDir = try self.makeProvidersDirectory()
        try self.write("proxies: 5", to: "link1.yaml", in: providersDir)
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: providers/link1.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [link1]
        """

        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        XCTAssertNil(providers["link1"]?.nodes, "缓存损坏＝不可用，不是空提供者")
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("remote_cache_read_or_parse_failed") ?? false,
            "如实记读取或解析失败（本地化 key）")

        let catalog = self.resolve(yaml)
        XCTAssertEqual(catalog.groups["美国AI"]?.members ?? [], [], "组无成员")
        XCTAssertFalse(catalog.groups["美国AI"]?.isDeterminable ?? true, "不可判定而非空池")
        XCTAssertTrue(
            catalog.issues.contains { $0.contains("提供者内容不可得「link1」") },
            "目录 issues 如实记一条不可用说明")
    }

    func testRemoteProviderEmptyCacheIsTrueEmptyPool() throws {
        let providersDir = try self.makeProvidersDirectory()
        try self.write("proxies: []", to: "link1.yaml", in: providersDir)
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: providers/link1.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [link1]
        """

        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        XCTAssertEqual(providers["link1"]?.nodes?.count, 0, "空 proxies 列表＝可用的空提供者（真空池）")

        let catalog = self.resolve(yaml)
        XCTAssertEqual(catalog.groups["美国AI"]?.members ?? [], [], "组无成员")
        XCTAssertTrue(catalog.groups["美国AI"]?.isDeterminable ?? true, "真空池可判定，与不可用区分")
        XCTAssertEqual(RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog), 0)
    }

    func testLoaderReadsHttpsAndUnknownTypeLocalCache() throws {
        let yaml = """
        proxy-providers:
          https-p:
            type: https
            url: https://provider.example.invalid/h.yaml
            path: h.yaml
          odd-p:
            type: custom
            path: odd.yaml
        """
        try self.write(self.providerP1, to: "h.yaml")
        try self.write(self.providerP2, to: "odd.yaml")

        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertEqual(snapshots["https-p"]?.nodes?.count, 3, "https 类型同样读本地缓存")
        XCTAssertEqual(snapshots["odd-p"]?.nodes?.count, 2, "未知类型有 path 就尝试读本地内容")
    }

    /// 装配层计数口径：缓存缺失的地区＝候选数 nil（不可判定），与空提供者（0＝真空池）分列。
    func testRemoteProviderCacheMissingCandidateCountIsUndeterminable() throws {
        _ = try self.makeProvidersDirectory()
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: providers/link1.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [link1]
        """

        let catalog = self.resolve(yaml)

        XCTAssertNil(
            RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog),
            "缓存缺失＝候选数不可判定（nil），不冒充空池（0）")
    }

    /// 相对路径越出工作目录不读（绝对路径保留，与内核同口径）。
    func testProviderPathEscapingWorkingDirectoryUnavailable() throws {
        let yaml = """
        proxy-providers:
          esc:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: ../esc.yaml
          abs-out:
            type: file
            path: \(self.home.appendingPathComponent("abs-out.yaml").path)
        """
        try self.write(self.providerP1, to: "esc.yaml", in: self.home)
        try self.write(self.providerP1, to: "abs-out.yaml", in: self.home)

        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertNil(snapshots["esc"]?.nodes, "相对路径越出工作目录不读")
        XCTAssertTrue(
            snapshots["esc"]?.unavailableReason?.contains("path_escapes_working_directory") ?? false,
            "如实记越界原因（本地化 key）")
        XCTAssertEqual(snapshots["abs-out"]?.nodes?.count, 3, "绝对路径保留（与内核同口径）")
    }

    /// 符号链接绕道：工作目录内的链接指向目录外＝越界；指向目录内照常读。
    func testProviderSymlinkEscapeWorkingDirectoryUnavailable() throws {
        try self.write(self.providerP1, to: "esc.yaml", in: self.home)
        try self.write(self.providerP2, to: "esc-in.yaml")
        try FileManager.default.createSymbolicLink(
            atPath: self.workingDirectory.appendingPathComponent("esc-link.yaml").path,
            withDestinationPath: "../esc.yaml")
        try FileManager.default.createSymbolicLink(
            atPath: self.workingDirectory.appendingPathComponent("in-link.yaml").path,
            withDestinationPath: "esc-in.yaml")
        let yaml = """
        proxy-providers:
          esc:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: esc-link.yaml
          inside:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: in-link.yaml
        """

        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)

        XCTAssertNil(snapshots["esc"]?.nodes, "链接目标越出工作目录＝越界不读")
        XCTAssertTrue(
            snapshots["esc"]?.unavailableReason?.contains("path_escapes_working_directory") ?? false,
            "如实记越界原因（本地化 key）")
        XCTAssertEqual(snapshots["inside"]?.nodes?.count, 2, "链接目标仍在工作目录内照常读")
    }

    /// 工作目录不可用时相对路径一律不可用（不相对进程当前目录猜读）。
    func testLoaderRelativePathWithoutWorkingDirectoryUnavailable() {
        let yaml = """
        proxy-providers:
          rel:
            type: file
            path: no-such-dir/missing.yaml
        """

        let snapshots = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: nil)

        XCTAssertNil(snapshots["rel"]?.nodes, "无工作目录不读相对路径")
        XCTAssertTrue(
            snapshots["rel"]?.unavailableReason?.contains("working_directory_unavailable") ?? false,
            "如实记工作目录不可用（本地化 key）")
    }

    // MARK: - 链接／base64 形态提供者缓存（统一本地内容解码入口）

    // 与 CoreCapabilityAdaptationTests 同约定：swift test 进程的 Bundle.main 指向 runner
    // 可执行文件，本地化回落为 key；涉及本地化文案的断言用 key 片段，文案本身由
    // testProviderMessageLocalizationPairs 直接解析 strings 表核验。

    private let linkCacheText = """
    ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.invalid:8388#US-ss-1
    trojan://password@example.invalid:443?security=tls&sni=example.invalid&type=tcp#US-trojan-1
    hysteria2://password@example.invalid:443?sni=example.invalid&insecure=1#US-hy2-1
    vmess://eyJ2IjogIjIiLCAicHMiOiAiVVMtdm1lc3MtMSIsICJhZGQiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBvcnQiOiAiNDQzIiwgImlkIjogIjAwMDAwMDAwLTAwMDAtMDAwMC0wMDAwLTAwMDAwMDAwMDAwMCIsICJhaWQiOiAiMCIsICJzY3kiOiAiYXV0byIsICJuZXQiOiAid3MiLCAidHlwZSI6ICJub25lIiwgImhvc3QiOiAiZXhhbXBsZS5pbnZhbGlkIiwgInBhdGgiOiAiLyIsICJ0bHMiOiAidGxzIiwgInNuaSI6ICJleGFtcGxlLmludmFsaWQiLCAiYWxwbiI6ICIifQ==
    vless://00000000-0000-0000-0000-000000000000@example.invalid:443?encryption=none&security=tls&sni=example.invalid&type=tcp#US-vless-1
    """

    private func writeLinkCache(_ text: String, to name: String) throws {
        try self.write(text, to: name, in: self.workingDirectory)
    }

    private func linkCacheYAML(path: String, type: String) -> String {
        """
        proxy-providers:
          link1:
            type: \(type)
            url: https://provider.example.invalid/sub.yaml
            path: \(path)
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [link1]
        """
    }

    /// T15：链接形态缓存在 http 与 file 两类提供者下都可用，全部识别时不记目录 issue。
    func testLoaderLinkFormCacheForHTTPAndFileProvidersFeedsCandidates() throws {
        try self.writeLinkCache(self.linkCacheText, to: "link-http.yaml")
        try self.writeLinkCache(self.linkCacheText, to: "link-file.yaml")
        let yaml = """
        proxy-providers:
          http-p:
            type: http
            url: https://provider.example.invalid/h.yaml
            path: link-http.yaml
          file-p:
            type: file
            path: link-file.yaml
        proxy-groups:
          - name: 美国AI
            type: fallback
            use: [http-p, file-p]
        """

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(providers["http-p"]?.nodes?.count, 5, "http 提供者读链接形态缓存")
        XCTAssertEqual(providers["file-p"]?.nodes?.count, 5, "file 提供者读链接形态缓存")
        for name in ["http-p", "file-p"] {
            let note = providers[name]?.linkDecodeNote
            XCTAssertNotNil(note, "链接形态解码说明非 nil（成功分支）")
            XCTAssertFalse(note?.contains("未识别") ?? true, "全部行识别成功的说明不含「未识别」")
            XCTAssertEqual(providers[name]?.linkDecodeSkippedLineCount, 0)
        }

        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: providers, language: .zhHans)
        XCTAssertFalse(
            catalog.issues.contains { $0.contains("issue_link_decode") },
            "全部行识别成功不记目录 issue（不是问题）")
        XCTAssertEqual(
            RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog), 20,
            "两类提供者共 20 个候选（同名多来源按既有 walker 口径计引用数×候选数）")
    }

    /// T2（装载面）：整段 base64 形态缓存同样可用。
    func testLoaderBase64WrappedCacheFeedsCandidates() throws {
        let wrapped = Data(self.linkCacheText.utf8).base64EncodedString()
        try self.writeLinkCache(wrapped, to: "link-b64.yaml")
        let yaml = self.linkCacheYAML(path: "link-b64.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(providers["link1"]?.nodes?.count, 5, "整段 base64 形态缓存解出 5 节点")
        XCTAssertEqual(
            providers["link1"]?.nodes?.compactMap { $0["name"] as? String },
            ["US-ss-1", "US-trojan-1", "US-hy2-1", "US-vmess-1", "US-vless-1"])
    }

    /// T6（装载面）：部分识别时可用（按已识别节点计候选），说明与目录 issue 均留痕。
    func testLoaderLinkCachePartialRecognitionRecordsIssue() throws {
        let partial = self.linkCacheText + "\nssr://cGFzc3dvcmRAZXhhbXBsZS5pbnZhbGlkOjgzODg#unknown-1\n"
        try self.writeLinkCache(partial, to: "link-partial.yaml")
        let yaml = self.linkCacheYAML(path: "link-partial.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)
        XCTAssertEqual(providers["link1"]?.nodes?.count, 5, "按已识别子集计候选（D3＝可用）")
        XCTAssertEqual(providers["link1"]?.linkDecodeSkippedLineCount, 1)
        XCTAssertTrue(
            providers["link1"]?.linkDecodeNote?.contains("link_decode_partial") ?? false,
            "解码说明按部分识别模板生成（本地化 key）")

        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: providers, language: .zhHans)
        XCTAssertTrue(
            catalog.issues.contains { $0.contains("issue_link_decode") },
            "部分识别转为一条目录 issue")
        XCTAssertEqual(
            RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog), 5,
            "子集不放宽准入，只缩小候选池")
    }

    /// T7（装载面）：全部行含 :// 但零识别 → 不可用「非规范形态未识别出节点」，地区不可判定。
    func testLoaderAllUnrecognizedLinksProviderUnavailable() throws {
        try self.writeLinkCache(
            "ssr://cGFzc3dvcmRAZXhhbXBsZS5pbnZhbGlkOjgzODg#u1\ntuic://u@example.invalid:443#u2\n",
            to: "link-unknown.yaml")
        let yaml = self.linkCacheYAML(path: "link-unknown.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)
        XCTAssertNil(providers["link1"]?.nodes, "零识别＝不可用，不冒充空池")
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("unrecognized_links") ?? false,
            "原因指明非规范形态（链接或 base64，本地化 key）")

        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: providers, language: .zhHans)
        XCTAssertFalse(catalog.groups["美国AI"]?.isDeterminable ?? true)
        XCTAssertNil(
            RegionLockProbeTargetCollector.candidateCount(option: "美国AI", catalog: catalog),
            "候选数不可判定（nil），不是 0")
    }

    /// file／未知类型的零识别文案与远程类型分列。
    func testLoaderUnrecognizedLinksReasonPerProviderType() throws {
        try self.writeLinkCache("ssr://a@example.invalid:1#u1\n", to: "link-unknown.yaml")
        let yaml = """
        proxy-providers:
          file-p:
            type: file
            path: link-unknown.yaml
          odd-p:
            type: custom
            path: link-unknown.yaml
        """

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)
        XCTAssertTrue(
            providers["file-p"]?.unavailableReason?.contains("file_unrecognized_links") ?? false)
        XCTAssertTrue(
            providers["odd-p"]?.unavailableReason?.contains("type_local_content_unrecognized_links")
                ?? false)
    }

    /// T3：规范 YAML 路径语义不变，linkDecodeNote 缺省 nil。
    func testLoaderYAMLCacheUnchangedWithNilNote() throws {
        try self.write(self.providerP1, to: "p1.yaml")

        let providers = RegionProviderContentLoader.load(
            yaml: "proxy-providers:\n  p1:\n    type: file\n    path: p1.yaml\n",
            workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(providers["p1"]?.nodes?.count, 3)
        XCTAssertNil(providers["p1"]?.linkDecodeNote)
        XCTAssertEqual(providers["p1"]?.linkDecodeSkippedLineCount, 0)
    }

    // MARK: - JSON 缓存与回退（T5a/T5b/T5c/T5d）

    private let jsonCacheText = """
    {
      "proxies": [
        {"name": "US-json-1", "type": "socks5", "server": "example.invalid", "port": 1080},
        {"name": "US-json-2", "type": "socks5", "server": "example.invalid", "port": 1081}
      ]
    }
    """

    private let jsonCacheTabText = """
    {
    \t"proxies": [
    \t\t{
    \t\t\t"name": "US-json-1",
    \t\t\t"type": "socks5",
    \t\t\t"server": "example.invalid",
    \t\t\t"port": 1080
    \t\t},
    \t\t{
    \t\t\t"name": "US-json-2",
    \t\t\t"type": "socks5",
    \t\t\t"server": "example.invalid",
    \t\t\t"port": 1081
    \t\t}
    \t]
    }
    """

    private let jsonCacheYAML = """
    proxy-providers:
      link1:
        type: http
        url: https://provider.example.invalid/sub.yaml
        path: providers/link1.yaml
    proxy-groups:
      - name: 美国AI
        type: fallback
        use: [link1]
    """

    /// T5a：空格缩进 JSON 走 YAML 路径（JSON 是 YAML 子集）。
    func testLoaderJSONCacheSpaceIndentedParses() throws {
        let providersDir = try self.makeProvidersDirectory()
        try self.write(self.jsonCacheText, to: "link1.yaml", in: providersDir)

        let providers = RegionProviderContentLoader.load(
            yaml: self.jsonCacheYAML, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(providers["link1"]?.nodes?.count, 2)
        XCTAssertNil(providers["link1"]?.linkDecodeNote, "YAML 路径不产生链接解码说明")
    }

    /// T5b：Tab 缩进 JSON 同样解出 2 节点（与内核实测一致）；记录实际命中路径。
    func testLoaderJSONCacheTabIndentedParses() throws {
        let providersDir = try self.makeProvidersDirectory()
        try self.write(self.jsonCacheTabText, to: "link1.yaml", in: providersDir)

        let yamlParsed = (try? Yams.load(yaml: self.jsonCacheTabText)) as? [String: Any]
        let providers = RegionProviderContentLoader.load(
            yaml: self.jsonCacheYAML, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(providers["link1"]?.nodes?.count, 2, "Tab 缩进 JSON 解出 2 节点")
        if yamlParsed != nil {
            XCTAssertTrue(
                (yamlParsed?["proxies"] as? [[String: Any]])?.count == 2,
                "命中路径：YAML（libyaml 流式上下文容忍 Tab）")
        } else {
            XCTAssertNotNil(providers["link1"]?.nodes, "命中路径：JSON 回退 ②a")
        }
    }

    /// T5c：JSON 回退函数直测（空格／Tab／前导空白／BOM）。
    func testJSONFallbackFunctionHandlesWhitespaceAndBOM() {
        let tabIndented = """
        \t{
        \t\t"proxies": [
        \t\t\t{"name": "US-json-1", "type": "socks5", "server": "example.invalid", "port": 1080},
        \t\t\t{"name": "US-json-2", "type": "socks5", "server": "example.invalid", "port": 1081}
        \t\t]
        \t}
        """
        let leadingWhitespace = "\n  \t" + self.jsonCacheText
        let bom = "\u{FEFF}" + self.jsonCacheText
        let bomAndTab = "\u{FEFF}\n\t" + tabIndented

        for text in [self.jsonCacheText, tabIndented, leadingWhitespace, bom, bomAndTab] {
            let root = RegionProviderContentLoader.parseJSONCacheFallback(text)
            XCTAssertEqual((root?["proxies"] as? [[String: Any]])?.count, 2, "去前导空白与 BOM 后以 { 开头即按 JSON 解析")
        }
    }

    /// T5d：JSON 回退的边界——proxies: 5、链接形态文本、JSON 数组根均不进入回退。
    func testJSONFallbackBoundaries() {
        XCTAssertNil(RegionProviderContentLoader.parseJSONCacheFallback("proxies: 5"), "YAML 文本不触发回退")
        XCTAssertNil(
            RegionProviderContentLoader.parseJSONCacheFallback(self.linkCacheText),
            "链接形态文本不触发回退")
        XCTAssertNil(
            RegionProviderContentLoader.parseJSONCacheFallback("[{\"name\": \"a\"}]"),
            "JSON 数组根不是映射")
        XCTAssertNil(RegionProviderContentLoader.parseJSONCacheFallback("{broken json"), "坏 JSON 解析失败")
    }

    /// T5d（装载面）：二进制字节读取失败，走既有「读取或解析失败」。
    func testLoaderBinaryCacheRecordsReadOrParseFailure() throws {
        let providersDir = try self.makeProvidersDirectory()
        let target = providersDir.appendingPathComponent("link1.yaml")
        try Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0xFF, 0xFE, 0x00, 0x01]).write(
            to: target)

        let providers = RegionProviderContentLoader.load(
            yaml: self.jsonCacheYAML, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertNil(providers["link1"]?.nodes)
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("remote_cache_read_or_parse_failed") ?? false,
            "非 UTF-8＝读取失败（本地化 key）")
        XCTAssertFalse(
            providers["link1"]?.unavailableReason?.contains("unrecognized") ?? true, "二进制不冒充链接形态")
    }

    /// T17：age 加密缓存头与二进制正文不可用，原因不含「非规范形态」。
    func testLoaderAgeEncryptedCacheUnavailable() throws {
        let providersDir = try self.makeProvidersDirectory()
        let target = providersDir.appendingPathComponent("link1.yaml")
        try Data("age-encryption.org/v1\n-> X25519 abc\n\u{FF}\u{FE}\u{00}\u{01}".utf8).write(to: target)

        let providers = RegionProviderContentLoader.load(
            yaml: self.jsonCacheYAML, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertNil(providers["link1"]?.nodes, "age 密文不在本件范围（§6 残余面）")
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("remote_cache_read_or_parse_failed") ?? false)
        XCTAssertFalse(providers["link1"]?.unavailableReason?.contains("unrecognized") ?? true)
    }

    // MARK: - 上限（T10a/T10c/T18）

    /// T10a：文件字节数超限 → 不可用「超过大小上限」。
    func testLoaderFileByteOverLimitUnavailable() throws {
        try self.writeLinkCache(self.linkCacheText, to: "link-big.yaml")
        let yaml = self.linkCacheYAML(path: "link-big.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans,
            limits: RegionProviderDecodeLimits(fileByteLimit: 128))

        XCTAssertNil(providers["link1"]?.nodes)
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("cache_over_size_limit") ?? false,
            "注入 128 字节文件上限（夹具大于该值，本地化 key）")
    }

    /// T10c：整段 base64 解码后文本超限 → 不可用「超过大小上限」。
    func testLoaderDecodedTextOverLimitUnavailable() throws {
        let padded = self.linkCacheText + "\n#padding\n" + String(repeating: "x", count: 2048) + "\n"
        let wrapped = Data(padded.utf8).base64EncodedString()
        try self.writeLinkCache(wrapped, to: "link-b64-big.yaml")
        let yaml = self.linkCacheYAML(path: "link-b64-big.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans,
            limits: RegionProviderDecodeLimits(decodedTextByteLimit: 1024))

        XCTAssertNil(providers["link1"]?.nodes)
        XCTAssertTrue(
            providers["link1"]?.unavailableReason?.contains("cache_over_size_limit") ?? false,
            "解码后文本超限同样按大小上限记因（本地化 key）")
    }

    /// T18：规范 YAML 缓存超过 20 000 行（2 500 节点）不受行数上限影响。
    func testLoaderLargeYAMLCacheUnaffectedByLineLimits() throws {
        var lines = ["proxies:"]
        for index in 0..<2500 {
            lines.append("  - name: US-N\(index)")
            lines.append("    type: socks5")
            lines.append("    server: 10.0.0.1")
            lines.append("    port: 1080")
            lines.append("    udp: true")
            lines.append("    skip-cert-verify: false")
            lines.append("    username: user")
            lines.append("    password: pass")
            lines.append("    tls: false")
        }
        try self.writeLinkCache(lines.joined(separator: "\n"), to: "link-huge.yaml")
        let yaml = self.linkCacheYAML(path: "link-huge.yaml", type: "http")

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)

        XCTAssertEqual(
            providers["link1"]?.nodes?.count, 2500, "\(lines.count) 行规范 YAML 不因行数上限翻转为不可用")
    }

    // MARK: - T16 链接形态与等价 YAML 的对照

    /// T16：同一批节点两种形态解出的 name／type／server／port 相同；身份标记不同。
    func testLoaderLinkVersusYAMLIdentity() throws {
        try self.writeLinkCache(self.linkCacheText, to: "link.yaml")
        let yamlCache = """
        proxies:
          - {name: US-ss-1, type: ss, server: example.invalid, port: 8388, cipher: aes-256-gcm, password: password, udp: true}
          - {name: US-trojan-1, type: trojan, server: example.invalid, port: 443, password: password, network: tcp, client-fingerprint: chrome, sni: example.invalid, udp: true, skip-cert-verify: false}
        """
        try self.writeLinkCache(yamlCache, to: "plain.yaml")
        let yaml = """
        proxy-providers:
          link1:
            type: http
            url: https://provider.example.invalid/sub.yaml
            path: link.yaml
          plain1:
            type: file
            path: plain.yaml
        """

        let providers = RegionProviderContentLoader.load(
            yaml: yaml, workingDirectory: self.workingDirectory, language: .zhHans)
        let sharedNames: Set = ["US-ss-1", "US-trojan-1"]
        let linkNodes = (providers["link1"]?.nodes ?? []).filter { sharedNames.contains($0["name"] as? String ?? "") }
        let plainNodes = providers["plain1"]?.nodes ?? []
        let fields = { (node: [String: Any]) in
            [
                node["name"] as? String ?? "",
                node["type"] as? String ?? "",
                node["server"] as? String ?? "",
                node["port"].flatMap { Int("\($0)") }.map { "\($0)" } ?? "",
            ]
        }
        XCTAssertEqual(linkNodes.map(fields), plainNodes.map(fields), "两种形态解出的节点四元组相同")

        let catalog = RegionCandidateResolver.resolve(
            configID: "/tmp/a.yaml", yaml: yaml, providers: providers, language: .zhHans)
        let linkIdentity = catalog.nodes["US-ss-1"]?.first { $0.provider == "link1" }?.identity
        let plainIdentity = catalog.nodes["US-ss-1"]?.first { $0.provider == "plain1" }?.identity
        XCTAssertNotEqual(linkIdentity, plainIdentity, "形态不同即内容不同，身份标记不同（既有语义）")
    }

    // MARK: - T19 本地化成对

    /// T19：全部提供者不可用原因与解码说明 zh-Hans 文案一字不改；en 成对非空且不等于 key。
    /// 直接解析模块 bundle 的 strings 表（测试进程 L10n 回退 key，见上方约定注释）。
    func testProviderMessageLocalizationPairs() throws {
        let zhExpectations: [String: String] = [
            "region_lock.provider.file_missing_path": "file 提供者缺少 path",
            "region_lock.provider.remote_missing_path": "远程提供者未声明本地缓存路径（path）",
            "region_lock.provider.type_no_local_content": "提供者类型「%@」无本地内容",
            "region_lock.provider.working_directory_unavailable": "工作目录不可用，无法解析提供者相对路径：%@",
            "region_lock.provider.path_escapes_working_directory": "提供者路径越出工作目录：%@",
            "region_lock.provider.file_read_or_parse_failed": "file 提供者读取或解析失败：%@",
            "region_lock.provider.remote_cache_missing": "远程提供者尚无本地缓存：%@",
            "region_lock.provider.type_local_content_missing": "提供者类型「%@」本地内容不存在：%@",
            "region_lock.provider.remote_cache_read_or_parse_failed": "远程提供者缓存读取或解析失败：%@",
            "region_lock.provider.type_local_content_read_or_parse_failed": "提供者类型「%@」本地内容读取或解析失败：%@",
            "region_lock.provider.remote_cache_unrecognized_links": "远程提供者缓存为非规范形态（链接或 base64），未识别出节点：%@",
            "region_lock.provider.file_unrecognized_links": "file 提供者为非规范形态（链接或 base64），未识别出节点：%@",
            "region_lock.provider.type_local_content_unrecognized_links": "提供者类型「%@」本地内容为非规范形态（链接或 base64），未识别出节点：%@",
            "region_lock.provider.cache_over_size_limit": "缓存超过大小上限：%@",
            "region_lock.provider.link_decode_partial": "链接形态缓存：识别 %d 个节点，%d 行未识别已跳过（%@）",
            "region_lock.provider.link_decode_note": "链接形态缓存：识别 %d 个节点（%@）",
            "region_lock.provider.issue_link_decode": "提供者「%@」%@",
        ]
        let zhTable = try self.providerStringsTable(language: "zh-Hans")
        let enTable = try self.providerStringsTable(language: "en")
        for (key, expected) in zhExpectations {
            XCTAssertEqual(zhTable[key], expected, "zh-Hans 文案与既定文案一字不改：\(key)")
            let en = enTable[key]
            XCTAssertNotNil(en, "en 文案成对存在：\(key)")
            if let en {
                XCTAssertFalse(en.isEmpty, "en 文案非空：\(key)")
                XCTAssertNotEqual(en, key, "en 文案不是 key 本身：\(key)")
            }
        }
    }

    /// 模块 bundle 内指定语言的 Localizable.strings 表。
    private func providerStringsTable(language: String) throws -> [String: String] {
        let moduleBundleURL = Bundle(for: RegionCandidateResolverTests.self).resourceURL?
            .appendingPathComponent("ClashBar_ClashBar.bundle")
        let moduleBundle = try XCTUnwrap(moduleBundleURL.flatMap { Bundle(url: $0) }, "模块资源 bundle 可达")
        let lprojPath = try XCTUnwrap(moduleBundle.path(forResource: language, ofType: "lproj"))
        let data = try Data(contentsOf: URL(fileURLWithPath: lprojPath).appendingPathComponent("Localizable.strings"))
        let table = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(table as? [String: String])
    }
}

/// 成员显示名（断言用）。
extension RegionMemberRef {
    var displayName: String {
        switch self {
        case let .node(name, _):
            name
        case let .group(name):
            name
        case let .builtin(name):
            name
        case let .unresolved(name, _):
            name
        }
    }
}

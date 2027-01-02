import Foundation
import XCTest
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

    /// 统一构造：按测试工作目录装载提供者内容后解析。
    private func resolve(_ yaml: String) -> RegionCandidateCatalog {
        let providers = RegionProviderContentLoader.load(yaml: yaml, workingDirectory: self.workingDirectory)
        return RegionCandidateResolver.resolve(configID: "/tmp/a.yaml", yaml: yaml, providers: providers)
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
            providers["link1"]?.unavailableReason?.contains("尚无本地缓存") ?? false, "如实记缓存缺失")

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
            providers["link1"]?.unavailableReason?.contains("读取或解析失败") ?? false, "如实记读取或解析失败")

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
            snapshots["esc"]?.unavailableReason?.contains("越出工作目录") ?? false, "如实记越界原因")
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
            snapshots["esc"]?.unavailableReason?.contains("越出工作目录") ?? false, "如实记越界原因")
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
            snapshots["rel"]?.unavailableReason?.contains("工作目录不可用") ?? false,
            "如实记工作目录不可用")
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

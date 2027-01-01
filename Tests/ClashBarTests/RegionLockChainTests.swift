import AppKit
import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件L L2.1 链尾接入（D）：地区锁定策略启用时在内核能力适配之后生成受限产物；
/// 派生一律值复制，上游标志（isProcessOverridden／isCorpInjected／isCapabilityAdapted）、
/// -d 工作目录与原规则优先级原样跟随；无准入（首次启用／冷启动）走显式拒绝产物；
/// 合成失败即阻断（不加载无限制配置）；策略未启用原样返回。
@MainActor
final class RegionLockChainTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    private let configYAML = """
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
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
      - name: 日本AI
        type: fallback
        use: [sub]
        filter: "JP"
      - name: 代理连接
        type: select
        proxies: [美国AI, 日本AI, DIRECT]
    rules:
      - RULE-SET,ai,国外AI
      - MATCH,代理连接
    sniffer:
      enable: true
      skip-domain:
        - 'rule-set:ai'
    """

    private let providerYAML = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: US-B, type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    @discardableResult
    private func makeEnvironment() throws -> URL {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        // 配置放受管 config 目录：工作目录推导为其父目录（resolveWorkingDirectoryURL），
        // 相对路径的 file 提供者按该目录解析。
        try FileManager.default.createDirectory(
            at: self.directories.configDirectoryURL, withIntermediateDirectories: true)
        try self.configYAML.data(using: .utf8)?.write(
            to: self.directories.configDirectoryURL.appendingPathComponent("wt-l2.yaml"),
            options: .atomic)
        try self.providerYAML.data(using: .utf8)?.write(
            to: self.directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
        return home
    }

    private func makeModel() -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.corpproxy.enabled"] = true
        arguments["clashbar.corpproxy.host"] = "proxy.example.com"
        arguments["clashbar.corpproxy.port"] = 8080
        arguments["clashbar.corpproxy.username"] = ""
        arguments["clashbar.corpproxy.password"] = ""
        defaults.setVolatileDomain(arguments, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: IdleRegionLockTestCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: self.directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: self.directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: self.directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        return model
    }

    private var configURL: URL {
        self.directories.configDirectoryURL.appendingPathComponent("wt-l2.yaml")
    }

    /// 选中测试配置（setConfigDirectory → reloadConfigs → selectConfig，与提交闸测试同口径）。
    private func installAndSelect(_ model: AppViewModel) {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(self.configURL)
    }

    private var configID: String {
        self.configURL.resolvingSymlinksInPath().standardizedFileURL.path
    }

    private func makePolicy(
        group: String = "国外AI", option: String = "美国AI", country: String = "US") -> RegionLockPolicyRecord
    {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = group
        policy.option = option
        policy.country = country
        return policy
    }

    private func writePolicy(
        group: String = "国外AI", option: String = "美国AI", country: String = "US") throws
    {
        let store = RegionLockPolicyStore(stateDirectory: self.directories.stateDirectoryURL)
        XCTAssertTrue(store.replacePolicy(configID: self.configID, self.makePolicy(
            group: group, option: option, country: country)))
    }

    /// 以节点名取身份标记写准入账本（L2.2 写入侧的替身）。
    private func writeAdmission(_ names: [String]) throws {
        let providers = RegionProviderContentLoader.load(
            yaml: self.configYAML, workingDirectory: self.home)
        let catalog = RegionCandidateResolver.resolve(
            configID: self.configID, yaml: self.configYAML, providers: providers)
        var marks: Set<String> = []
        for name in names {
            if let identity = catalog.nodes[name]?.first?.identity {
                marks.insert(identity)
            }
        }
        let fingerprint = self.makePolicy().judgmentFingerprint
        let entries = marks.map {
            RegionAdmissionEntry(
                scope: self.configID,
                identity: $0,
                country: "US",
                evidence: "verified",
                policyFingerprint: fingerprint,
                validUntil: Date().addingTimeInterval(3600))
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let state = RegionAdmissionLedger.StateFile(
            schemaVersion: RegionLockPolicyRecord.currentSchemaVersion, records: entries)
        try encoder.encode(state).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("region-admission.json"),
            options: .atomic)
    }

    // MARK: - 策略未启用：原样返回

    func testPolicyAbsentReturnsLaunchUnchanged() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)

        let launch = try model.prepareCoreLaunchConfig(configPath: self.configURL.path)

        XCTAssertFalse(launch.isRegionLocked)
        XCTAssertNil(launch.regionLockMapping)
        XCTAssertTrue(launch.isCorpInjected, "上游企业代理注入照常（本测试环境默认开启）")
        XCTAssertEqual(
            URL(fileURLWithPath: launch.path).deletingLastPathComponent().lastPathComponent,
            "corp",
            "策略未启用时链尾产物即上游产物（不受 L 改写）")
    }

    // MARK: - 有准入：受限产物

    func testChainTailAppliesRegionLockWithAdmission() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)
        try self.writeAdmission(["US-A", "US-B"])
        try self.writePolicy()

        let launch = try model.prepareCoreLaunchConfig(configPath: self.configURL.path)

        XCTAssertTrue(launch.isRegionLocked, "链尾生成受限产物")
        XCTAssertTrue(launch.isProcessOverridden, "进程覆写标志不丢")
        XCTAssertTrue(launch.isCorpInjected, "企业代理注入标志不丢")
        XCTAssertEqual(
            URL(fileURLWithPath: launch.path).deletingLastPathComponent().lastPathComponent,
            "runtime",
            "受限产物落在 state/runtime/ 下")
        XCTAssertTrue(launch.isGenerated, "生成物按内容提交（0.7.2：L 改写计入 isGenerated）")

        let product = try String(contentsOfFile: launch.path, encoding: .utf8)
        let root = try XCTUnwrap(Yams.load(yaml: product) as? [String: Any])
        let profile = try XCTUnwrap(root["profile"] as? [String: Any])
        XCTAssertEqual(profile["store-selected"] as? Bool, false, "受限产物关闭内核选择缓存")
        let groups: [String: [String: Any]] = (root["proxy-groups"] as? [[String: Any]] ?? [])
            .reduce(into: [:]) { map, entry in
                if let name = entry["name"] as? String { map[name] = entry }
            }
        let lockedMembers = groups["国外AI"]?["proxies"] as? [String] ?? []
        XCTAssertEqual(lockedMembers.count, 1, "锁定组只暴露受限分支")
        XCTAssertTrue(launch.regionLockMapping?.readback.contains { $0.group == "国外AI" } ?? false)
        XCTAssertEqual(
            root["rules"] as? [String] ?? [],
            ["PROCESS-NAME,Safari,DIRECT", "RULE-SET,ai,国外AI", "MATCH,代理连接"],
            "上游进程规则保持最高序位，原规则优先级不变")
        XCTAssertTrue(product.contains(CorpProxyInjector.proxyName), "上游注入内容保留在受限产物中")
        XCTAssertTrue(product.contains("PROCESS-NAME,Safari"), "上游进程覆写规则保留")
    }

    // MARK: - 值复制派生约定

    func testDerivationKeepsUpstreamFlagsAndWorkingDirectory() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writeAdmission(["US-A", "US-B"])
        try self.writePolicy()

        let workingDirectory = home.appendingPathComponent("wd")
        let overrideContent = RuleOverrideContent(prependRules: ["MATCH,REJECT"])
        let launch = CoreLaunchConfig(
            path: self.configURL.path,
            workingDirectory: workingDirectory,
            overrideContent: overrideContent,
            isMergePipelined: true,
            isProcessOverridden: true,
            isCapabilityAdapted: true)

        let derived = try model.applyRegionLockPolicyIfNeeded(launch, sourceConfigPath: self.configURL.path)

        XCTAssertTrue(derived.isRegionLocked)
        XCTAssertTrue(derived.isMergePipelined)
        XCTAssertTrue(derived.isProcessOverridden)
        XCTAssertFalse(derived.isCorpInjected, "本环节不新增企业代理标志")
        XCTAssertTrue(derived.isCapabilityAdapted, "能力适配标志不丢")
        XCTAssertEqual(derived.workingDirectory, workingDirectory, "-d 工作目录原样跟随")
        XCTAssertEqual(derived.overrideContent, overrideContent)
        XCTAssertNotNil(derived.regionLockMapping)
        let product = try String(contentsOfFile: derived.path, encoding: .utf8)
        let root = try XCTUnwrap(Yams.load(yaml: product) as? [String: Any])
        XCTAssertEqual(root["rules"] as? [String] ?? [], ["RULE-SET,ai,国外AI", "MATCH,代理连接"])
    }

    // MARK: - 无准入（冷启动）：显式拒绝产物

    func testColdStartProducesExplicitRejectProduct() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writePolicy()

        let launch = try model.prepareCoreLaunchConfig(configPath: self.configURL.path)

        XCTAssertTrue(launch.isRegionLocked, "策略启用即受保护（无准入也生成受限产物）")
        let product = try String(contentsOfFile: launch.path, encoding: .utf8)
        let root = try XCTUnwrap(Yams.load(yaml: product) as? [String: Any])
        let groups: [String: [String: Any]] = (root["proxy-groups"] as? [[String: Any]] ?? [])
            .reduce(into: [:]) { map, entry in
                if let name = entry["name"] as? String { map[name] = entry }
            }
        XCTAssertEqual(groups["国外AI"]?["proxies"] as? [String] ?? [], ["REJECT"], "冷启动先显式拒绝")
        XCTAssertTrue(launch.regionLockMapping?.rejected ?? false)
    }

    // MARK: - 合成失败即阻断

    func testBuilderFailureBlocksLaunch() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writeAdmission(["US-A", "US-B"])
        try self.writePolicy(group: "不存在的组")

        XCTAssertThrowsError(try model.prepareCoreLaunchConfig(configPath: self.configURL.path)) { error in
            guard let buildError = error as? RegionRestrictedConfigBuilder.BuildError else {
                return XCTFail("应抛出受限产物合成错误，实际 \(error)")
            }
            XCTAssertEqual(buildError, .lockedGroupMissing("不存在的组"))
        }
    }
}

private final class IdleRegionLockTestCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .stopped }
    var isRunning: Bool { false }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}

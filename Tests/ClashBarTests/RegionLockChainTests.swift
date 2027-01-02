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
        // 本夹具验证 D20 开启行为（通用组收窄）；默认值已改关（BOSS 2027-01-02），显式置开。
        policy.alignGeneralExit = true
        return policy
    }

    /// 写策略经 model 持有的长生命周期实例（L2.3a 起链尾读同一实例——另行新建
    /// store 直写不再被链尾看见，夹具与生产接线同形）。
    private func writePolicy(
        _ model: AppViewModel,
        group: String = "国外AI", option: String = "美国AI", country: String = "US") throws
    {
        XCTAssertTrue(model.regionLockPolicyStore.replacePolicy(configID: self.configID, self.makePolicy(
            group: group, option: option, country: country)))
    }

    /// 以节点名取身份标记经真实账本落准入（L2.2 写入侧，作用域＝配置稳定 ID＋锁定组；
    /// 写经 model 持有的长生命周期实例，与 L2.3 生产接线同形）。
    private func writeAdmission(_ model: AppViewModel, names: [String]) throws {
        // 工作目录与链尾同一解析口径（配置位于 config/ 子目录 → 解析回 root，sub.yaml 在 root）。
        let workingDirectory = MihomoProcessManager.resolveWorkingDirectoryURL(configPath: self.configURL.path)
        let providers = RegionProviderContentLoader.load(
            yaml: self.configYAML, workingDirectory: workingDirectory)
        let catalog = RegionCandidateResolver.resolve(
            configID: self.configID, yaml: self.configYAML, providers: providers)
        let fingerprint = self.makePolicy().judgmentFingerprint
        let validUntil = RegionAdmissionStore.effectiveValidUntil(
            sampledAt: Date(), recheckIntervalHours: RegionLockPolicyRecord.defaults().probeIntervalHours)
        for name in names {
            guard let identity = catalog.nodes[name]?.first?.identity else { continue }
            model.regionAdmissionStore.record(
                configID: self.configID,
                group: self.makePolicy().group,
                entry: RegionAdmissionEntry(
                    identity: identity,
                    country: "US",
                    status: .qualified,
                    ipv4Only: false,
                    sampledAt: Date(),
                    validUntil: validUntil,
                    portHint: nil,
                    policyFingerprint: fingerprint))
        }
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
        try self.writeAdmission(model, names: ["US-A", "US-B"])
        try self.writePolicy(model)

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
        XCTAssertNotEqual(lockedMembers.first, "REJECT", "有准入走受限分支，不是冷启动拒绝路径")
        XCTAssertFalse(launch.regionLockMapping?.rejected ?? true, "链内账本读取接通（写入→视图→受限产物）")
        XCTAssertTrue(launch.regionLockMapping?.readback.contains { $0.group == "国外AI" } ?? false)
        let rules = root["rules"] as? [String] ?? []
        XCTAssertEqual(rules.count, 3, "规则条数不变（优先级不变，仅目标换名）")
        XCTAssertEqual(rules.first, "PROCESS-NAME,Safari,DIRECT", "上游进程规则保持最高序位")
        XCTAssertEqual(rules[1], "RULE-SET,ai,国外AI", "锁定组规则目标不变")
        XCTAssertTrue(
            rules[2].hasPrefix("MATCH,代理连接") && rules[2] != "MATCH,代理连接",
            "有准入时通用组经 D20 收窄整组换名，规则引用跟随改写")
        XCTAssertTrue(product.contains(CorpProxyInjector.proxyName), "上游注入内容保留在受限产物中")
        XCTAssertTrue(product.contains("PROCESS-NAME,Safari"), "上游进程覆写规则保留")
    }

    // MARK: - 值复制派生约定

    func testDerivationKeepsUpstreamFlagsAndWorkingDirectory() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writeAdmission(model, names: ["US-A", "US-B"])
        try self.writePolicy(model)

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
        try self.writePolicy(model)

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

    // MARK: - 账本读写接通（L2.2 写入 → L2.1 读侧视图 → 受限产物合成）

    func testAdmissionLedgerRoundTripBuildsRestrictedProduct() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writePolicy(model)
        try self.writeAdmission(model, names: ["US-A", "US-B"])

        // 读侧视图（统一账本读取契约）：作用域＝配置＋锁定组，策略指纹过滤生效。
        let view = model.regionAdmissionStore.admissionView(
            configID: self.configID,
            group: self.makePolicy().group,
            expectedCountry: "US",
            policyFingerprint: self.makePolicy().judgmentFingerprint)
        let admission: RegionAdmissionInput
        switch view {
        case let .loaded(admissionView):
            XCTAssertEqual(admissionView.qualifiedIdentities.count, 2, "L2.2 落账的合格标记可读出")
            XCTAssertTrue(admissionView.hasEvidence)
            admission = RegionAdmissionInput(
                qualifiedIdentities: admissionView.qualifiedIdentities,
                hasEvidence: admissionView.hasEvidence)
        case .noRecords, .damaged:
            return XCTFail("应读出准入视图，实际 \(view)")
        }

        // 视图直接喂给 builder：同一份账本驱动受限产物合成，读写两侧真正接通。
        let providers = RegionProviderContentLoader.load(
            yaml: self.configYAML,
            workingDirectory: MihomoProcessManager.resolveWorkingDirectoryURL(configPath: self.configURL.path))
        let catalog = RegionCandidateResolver.resolve(
            configID: self.configID, yaml: self.configYAML, providers: providers)
        let result = try RegionRestrictedConfigBuilder.build(
            yaml: self.configYAML,
            policy: self.makePolicy(),
            admission: admission,
            catalog: catalog,
            manualSelections: [:])
        XCTAssertFalse(result.note.rejected, "有合格准入不进拒绝路径")

        let root = try XCTUnwrap(Yams.load(yaml: result.yaml) as? [String: Any])
        let profile = try XCTUnwrap(root["profile"] as? [String: Any])
        XCTAssertEqual(profile["store-selected"] as? Bool, false, "受限产物关闭选择缓存")
        let groups: [String: [String: Any]] = (root["proxy-groups"] as? [[String: Any]] ?? [])
            .reduce(into: [:]) { map, entry in
                if let name = entry["name"] as? String { map[name] = entry }
            }
        let lockedMembers = groups["国外AI"]?["proxies"] as? [String] ?? []
        XCTAssertEqual(lockedMembers.count, 1, "锁定组只暴露受限分支")
        let inlineProvider = try XCTUnwrap(root["proxy-providers"] as? [String: [String: Any]])[
            result.note.inlineProviderName,
        ]
        let payload = inlineProvider?["payload"] as? [[String: Any]] ?? []
        XCTAssertEqual(
            Set(payload.map { $0["name"] as? String ?? "" }), ["US-A", "US-B"], "快照恰为账本合格节点")
    }

    // MARK: - 账本诊断路由（M-1）

    func testAdmissionDiagnosticRoutingAndGuardResetOnRecovery() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()

        func logCount(_ key: String) -> Int {
            model.errorLogs.filter { $0.message.contains(key) }.count
        }

        model.regionAdmissionStore.onDiagnostic?(.loadDamaged, "bad-json")
        model.regionAdmissionStore.onDiagnostic?(.loadDamaged, "bad-json-again")
        XCTAssertEqual(logCount("log.region_lock.admission_state_unreadable"), 1, "加载损伤每进程一次")
        XCTAssertEqual(logCount("log.region_lock.admission_state_unwritable"), 0, "守卫未影响写入失败一路")

        model.regionAdmissionStore.onDiagnostic?(.persistFailed, "io-error")
        XCTAssertEqual(logCount("log.region_lock.admission_state_unwritable"), 1, "写入失败走新键")

        model.regionAdmissionStore.onPersistenceHealthChanged?(false)
        model.regionAdmissionStore.onDiagnostic?(.loadDamaged, "bad-json-3")
        XCTAssertEqual(logCount("log.region_lock.admission_state_unreadable"), 2, "恢复后守卫复位，新损伤可再报")
    }

    // MARK: - 合成失败即阻断

    func testBuilderFailureBlocksLaunch() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let model = self.makeModel()
        self.installAndSelect(model)
        try self.writeAdmission(model, names: ["US-A", "US-B"])
        try self.writePolicy(model, group: "不存在的组")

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

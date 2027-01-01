import AppKit
import Foundation
import XCTest
import Yams
@testable import ClashBar

/// v1.5 件B2「内核能力适配」：能力状态存储（SHA256 键＋inode/size/mtime 缓存）、
/// smart 归因判据、两条写路径的 smart→url-test 降级，与启动链三个校验点的自愈。
@MainActor
final class CoreCapabilityAdaptationTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    /// 每个用例独立临时家目录（XCTest 生命周期方法与 @MainActor 隔离不匹配，改为显式调用）。
    @discardableResult
    private func makeEnvironment() throws -> URL {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        return home
    }

    // MARK: - CoreCapabilityStore

    func testRecordRoundTripWithMissingBinary() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = CoreCapabilityStore(workingDirectoryManager: self.directories)
        let binary = self.directories.managedMihomoBinaryURL

        XCTAssertNil(store.record(forBinaryAt: binary), "托管路径暂无二进制时按无记录处理")

        try Data("alpha-core".utf8).write(to: binary)
        XCTAssertNil(store.record(forBinaryAt: binary), "尚无记录时读取为空")

        XCTAssertTrue(store.recordSmartGroupsUnsupported(binaryURL: binary, version: "v1.19.36"))
        let record = try XCTUnwrap(store.record(forBinaryAt: binary))
        XCTAssertFalse(record.supportsSmartGroups)
        XCTAssertEqual(record.version, "v1.19.36")
        // C2：已存在且结论一致视为沿用成功（同一内核二次试跑不误判为写入失败）。
        XCTAssertTrue(
            store.recordSmartGroupsUnsupported(binaryURL: binary, version: "v1.19.36"),
            "已有记录且结论一致时沿用视为生效")
        // C2：已存在但结论相反＝未能保证重启一致，返回 false（不覆盖旧记录）。
        XCTAssertFalse(
            store.recordSmartGroupsSupported(binaryURL: binary, version: "alpha-1"),
            "已有记录且结论相反时按未生效处理")
        XCTAssertEqual(
            store.recordSmartGroupsSupportState(supportsSmartGroups: false, binaryURL: binary, version: nil),
            .reused)
        XCTAssertEqual(
            store.recordSmartGroupsSupportState(supportsSmartGroups: true, binaryURL: binary, version: nil),
            .inconsistent)

        let thirdParty = self.home.appendingPathComponent("third-party-core")
        try Data("third-party-build".utf8).write(to: thirdParty)
        XCTAssertTrue(
            store.recordSmartGroupsSupported(binaryURL: thirdParty, version: "v1.19.36"),
            "支持记录走独立入口")
    }

    func testCorruptStateFileTreatedAsNoRecord() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = CoreCapabilityStore(workingDirectoryManager: self.directories)
        var diagnostics: [String] = []
        store.onDiagnostic = { diagnostics.append($0) }
        try Data("not a json".utf8).write(to: store.stateFileURL)

        let binary = self.directories.managedMihomoBinaryURL
        try Data("alpha-core".utf8).write(to: binary)

        XCTAssertNil(store.record(forBinaryAt: binary), "状态文件损坏按无记录处理")
        XCTAssertEqual(diagnostics.count, 1, "损坏只记一次日志")
        XCTAssertTrue(store.recordSmartGroupsUnsupported(binaryURL: binary, version: nil), "损坏后仍可补写新记录")
        XCTAssertNotNil(store.record(forBinaryAt: binary))
    }

    func testSameVersionDifferentContentDoesNotShareRecords() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = CoreCapabilityStore(workingDirectoryManager: self.directories)
        let binaryA = self.home.appendingPathComponent("core-a")
        let binaryB = self.home.appendingPathComponent("core-b")
        try Data("content-of-build-a".utf8).write(to: binaryA)
        try Data("content-of-build-b".utf8).write(to: binaryB)

        XCTAssertTrue(store.recordSmartGroupsUnsupported(binaryURL: binaryA, version: "v1.19.36"))
        XCTAssertNotNil(store.record(forBinaryAt: binaryA))
        XCTAssertNil(
            store.record(forBinaryAt: binaryB),
            "同一版本串但内容不同的二进制不得串用记录（N1：第三方内核沿用上游版本号自报）")

        XCTAssertTrue(store.recordSmartGroupsSupported(binaryURL: binaryB, version: "v1.19.36"))
        XCTAssertFalse(store.record(forBinaryAt: binaryA)?.supportsSmartGroups ?? true)
        XCTAssertTrue(store.record(forBinaryAt: binaryB)?.supportsSmartGroups ?? false)
    }

    func testHashCacheReusedUntilInodeChanges() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = CoreCapabilityStore(workingDirectoryManager: self.directories)
        let binary = self.directories.managedMihomoBinaryURL
        try Data("first-bytes".utf8).write(to: binary)

        _ = store.record(forBinaryAt: binary)
        _ = store.record(forBinaryAt: binary)
        XCTAssertEqual(store.sha256ComputationCount, 1, "二进制未变时哈希缓存命中复用")

        XCTAssertTrue(store.recordSmartGroupsUnsupported(binaryURL: binary, version: nil))
        XCTAssertEqual(store.sha256ComputationCount, 1)

        // 原子替换换的是 inode：缓存必然失效重算（件B 原子交换、回滚同理）。
        let replacement = self.home.appendingPathComponent("replacement-\(UUID().uuidString)")
        try Data("second-bytes".utf8).write(to: replacement)
        _ = try FileManager.default.replaceItemAt(binary, withItemAt: replacement)

        XCTAssertNil(store.record(forBinaryAt: binary), "新内容对应新哈希，旧记录不再命中")
        XCTAssertEqual(store.sha256ComputationCount, 2, "inode 变化后失效重算")
        XCTAssertTrue(store.recordSmartGroupsUnsupported(binaryURL: binary, version: nil))
        XCTAssertNotNil(store.record(forBinaryAt: binary))
    }

    // MARK: - CoreCapabilityAttribution

    func testSmartAttributionMatchesOutputSubstring() {
        XCTAssertTrue(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[0]: unsupported type: smart"))
        XCTAssertTrue(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "start initial error: proxy group[3]: unsupported type: smart\nother lines"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "proxy group[0]: unsupported type: urltest"))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(""))
        XCTAssertFalse(CoreCapabilityAttribution.isSmartUnsupportedFailure(
            "mihomo -t timed out after 10 seconds."))
    }

    // MARK: - SmartGroupAdapter（两条写路径）

    /// Yams 树改写产物形态（无锚点，进程覆写 / 前置代理注入的常见产物）。
    private let treeFormYAML = """
    mixed-port: 7890
    proxies:
    - name: A
      type: socks5
      server: 1.1.1.1
      port: 1080
    proxy-groups:
    - name: Picker
      type: select
      proxies:
      - Auto
      - DIRECT
    - name: Auto
      type: smart
      use:
      - link1
      url: http://www.gstatic.com/generate_204
      interval: 300
      lazy: true
      hidden: true
      icon: http://icon/auto.png
      tolerance: 50
      benchmark-timeout: 5
    rules:
    - MATCH,Picker
    """

    func testTreeFormDegradesSmartGroupToURLTest() throws {
        let outcome = SmartGroupAdapter.adapt(self.treeFormYAML)
        guard case let .adapted(result) = outcome else {
            return XCTFail("树改写产物应可降级，实际：\(outcome)")
        }

        let groups = try Self.loadGroups(result.yaml)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups.first?["name"] as? String, "Picker")
        let auto = try XCTUnwrap(groups.last)
        XCTAssertEqual(auto["type"] as? String, "url-test")
        XCTAssertEqual(auto["name"] as? String, "Auto")
        XCTAssertEqual(auto["url"] as? String, "http://www.gstatic.com/generate_204")
        XCTAssertEqual(auto["interval"] as? Int, 300)
        XCTAssertEqual(auto["lazy"] as? Bool, true)
        XCTAssertEqual(auto["hidden"] as? Bool, true)
        XCTAssertEqual(auto["icon"] as? String, "http://icon/auto.png")
        XCTAssertNil(auto["tolerance"], "未识别字段应丢弃")
        XCTAssertNil(auto["benchmark-timeout"], "未识别字段应丢弃")
        XCTAssertTrue(result.degradedGroupNames.contains("Auto"))
        XCTAssertTrue(result.droppedFieldNames.contains("tolerance"))
        XCTAssertTrue(result.droppedFieldNames.contains("benchmark-timeout"))
    }

    func testNoSmartGroupsLeavesConfigUntouched() {
        let yaml = """
        proxies: []
        proxy-groups:
        - name: Picker
          type: select
          proxies:
          - DIRECT
        rules:
        - MATCH,Picker
        """
        XCTAssertEqual(SmartGroupAdapter.adapt(yaml), .notNeeded)
    }

    /// lsr 产物形态：anchor／merge key／flow 条目混合，重锚点配置必须保真。
    private let anchorFormYAML = """
    x-nodes: &nodes
      - A
      - B
    providers: &p { type: http, interval: 86400 }
    proxy-providers:
      link1: { <<: *p, url: 'https://example.com/sub', path: ./link1.yaml }
    proxy-groups:
      - { name: G1, type: select, use: [link1] }
      - { name: SmartFlow, type: smart, use: [link1], interval: 300, tolerance: 50 }
      - name: SmartBlock
        type: smart
        proxies: *nodes
        url: http://www.gstatic.com/generate_204
        lazy: true
        tolerance: 100
    rules:
      - 'MATCH,G1'
    """

    func testAnchorFormDegradesAndKeepsAnchorsFaithful() throws {
        let outcome = SmartGroupAdapter.adapt(self.anchorFormYAML)
        guard case let .adapted(result) = outcome else {
            return XCTFail("重锚点配置应可字符串级降级，实际：\(outcome)")
        }

        let lines = result.yaml.components(separatedBy: "\n")
        XCTAssertTrue(lines.contains("x-nodes: &nodes"), "锚点定义原样保留")
        XCTAssertTrue(result.yaml.contains("providers: &p { type: http, interval: 86400 }"))
        XCTAssertTrue(
            result.yaml.contains("link1: { <<: *p, url: 'https://example.com/sub', path: ./link1.yaml }"),
            "merge key 原样保留")
        XCTAssertTrue(result.yaml.contains("  - 'MATCH,G1'"), "rules 段原样保留")

        let groups = try Self.loadGroups(result.yaml)
        XCTAssertEqual(groups.count, 3, "策略组数量不变")
        XCTAssertEqual(groups.first?["type"] as? String, "select", "非 smart 组不动")
        XCTAssertEqual(groups[1]["name"] as? String, "SmartFlow")
        XCTAssertEqual(groups[1]["type"] as? String, "url-test")
        XCTAssertNil(groups[1]["tolerance"], "flow 条目的未识别字段丢弃")
        XCTAssertEqual(groups[1]["interval"] as? Int, 300)
        let smartBlock = try XCTUnwrap(groups.last)
        XCTAssertEqual(smartBlock["type"] as? String, "url-test")
        XCTAssertEqual(smartBlock["proxies"] as? [String], ["A", "B"], "alias 引用展开后语义不变")
        XCTAssertEqual(smartBlock["lazy"] as? Bool, true)
        XCTAssertNil(smartBlock["tolerance"])
        XCTAssertEqual(result.degradedGroupNames, ["SmartFlow", "SmartBlock"])
        XCTAssertTrue(result.droppedFieldNames.contains("tolerance"))

        // 锚点结构完整：产物里 &nodes 只定义一次、*nodes 引用仍在，重解析不报未定义别名。
        XCTAssertTrue(try Yams.compose(yaml: result.yaml) != nil)
    }

    /// smart 类型来自 merge key 模板时，显式 type: url-test 覆盖合并值。
    func testAnchorFormMergedSmartTypeOverriddenExplicitly() throws {
        let yaml = """
        x-smart-tpl: &smart-tpl { type: smart, url: 'http://tpl.example/generate_204' }
        proxy-groups:
          - { <<: *smart-tpl, name: Merged, interval: 300 }
        rules:
          - 'MATCH,Merged'
        """
        let outcome = SmartGroupAdapter.adapt(yaml)
        guard case let .adapted(result) = outcome else {
            return XCTFail("合并键带入的 smart 组应可降级，实际：\(outcome)")
        }
        XCTAssertTrue(result.yaml.contains("<<: *smart-tpl"), "merge key 保留")
        let groups = try Self.loadGroups(result.yaml)
        XCTAssertEqual(groups.first?["type"] as? String, "url-test", "显式键覆盖合并键")
        XCTAssertEqual(groups.first?["url"] as? String, "http://tpl.example/generate_204", "合并键带入的保留字段语义不变")
    }

    /// 无法安全改写的形态（锚点配置的整段 flow 序列）保持原样，交由合成产物校验把关。
    func testWholeSectionFlowIsUnableAndKeepsOriginal() {
        let yaml = """
        x: &a 1
        proxy-groups: [{name: S, type: smart, proxies: [DIRECT]}]
        rules:
        - MATCH,S
        """
        guard case .unable = SmartGroupAdapter.adapt(yaml) else {
            return XCTFail("整段 flow 序列应判为无法安全改写")
        }
    }

    // MARK: - 合成链末环（prepareCoreLaunchConfig）

    private func makeModel() throws -> (AppViewModel, StubCapabilityCore) {
        let core = StubCapabilityCore()
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: core,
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
        return (model, core)
    }

    private func installSelectedSmartConfig(model: AppViewModel) throws -> URL {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        let config = self.directories.configDirectoryURL.appendingPathComponent("smart.yaml")
        try self.anchorFormYAML.data(using: .utf8)!.write(to: config, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(config)
        return config
    }

    private func installManagedBinary() throws {
        try Data("stub-mihomo-binary".utf8)
            .write(to: self.directories.managedMihomoBinaryURL, options: .atomic)
    }

    func testNoRecordLeavesLaunchConfigUntouched() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, _) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()

        let launch = try model.prepareCoreLaunchConfig(configPath: config.path)

        XCTAssertEqual(launch.path, config.path, "无记录时不降级、不生成产物")
        XCTAssertFalse(launch.isCapabilityAdapted)
        XCTAssertEqual(try Data(contentsOf: config), self.anchorFormYAML.data(using: .utf8), "用户源配置一字不改")
    }

    func testUnsupportedRecordDegradesProductAndNotifiesOnce() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, _) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()
        let originalBytes = try Data(contentsOf: config)

        XCTAssertTrue(model.noteSmartGroupsUnsupportedByCurrentCore())
        let launch = try model.prepareCoreLaunchConfig(configPath: config.path)

        XCTAssertTrue(launch.isCapabilityAdapted)
        XCTAssertTrue(launch.path.contains("runtime-adapted-"), "降级产物落在 state/runtime/ 下")
        let product = try String(contentsOfFile: launch.path, encoding: .utf8)
        let groups = try Self.loadGroups(product)
        XCTAssertTrue(groups.allSatisfy { ($0["type"] as? String) != "smart" }, "产物不再含 smart 组")

        XCTAssertEqual(try Data(contentsOf: config), originalBytes, "用户源配置一字不改")
        // swift test 进程的 Bundle.main 指向 xctest 可执行文件，本地化必然回落为 key
        // （既有测试同样不断言文案）；断言改用 key 与日志级别。
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.message.contains("log.core_capability.smart_degraded") && $0.level == "warning"
            },
            "日志提示一次")
        XCTAssertEqual(model.statusItemBanner?.title, "app.core_capability.banner.title", "面板提示一次")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.core_capability.smart_fields_dropped") },
            "未识别字段丢弃有告警日志")
    }

    // MARK: - 合成产物校验点（validateCoreLaunchConfig 经启动 / 重启两路径共用）

    func testSynthesizedCheckpointAttributionRecordsAndRetriesSilently() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, core) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()

        // 无记录：首次合成不降级 → 校验失败（smart 归因）→ 补写记录 → 重合成（降级）→ 再校验通过。
        let launch = try await model.prepareValidatedCoreLaunchConfig(configPath: config.path)

        let adapted = try XCTUnwrap(launch)
        XCTAssertTrue(adapted.isCapabilityAdapted)
        XCTAssertEqual(core.validatedPaths.count, 2, "只重试一次")
        XCTAssertEqual(core.validatedPaths.first, config.path, "第一次校验对象是原始合成产物")
        XCTAssertTrue(core.validatedPaths.last?.contains("runtime-adapted") ?? false, "第二次校验对象是降级产物")

        XCTAssertNotNil(model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL))
        XCTAssertFalse(
            model.errorLogs.contains { $0.level == "error" },
            "重试成功不得产生任何失败告警或错误日志")
        XCTAssertTrue(
            model.errorLogs.contains { $0.message.contains("log.core_capability.smart_degraded") },
            "降级提示照常")
        XCTAssertEqual(model.ruleOverrideStore.status, nil, "不标记规则覆写失败")
    }

    func testSynthesizedCheckpointAttributionWithExistingRecordStillRetriesOnce() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, core) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()
        core.alwaysFailValidation = true

        XCTAssertTrue(model.noteSmartGroupsUnsupportedByCurrentCore())
        let recordBefore = model.coreCapabilityStore.record(
            forBinaryAt: self.directories.managedMihomoBinaryURL)

        let launch = try await model.prepareValidatedCoreLaunchConfig(configPath: config.path)

        XCTAssertNil(launch, "重试仍失败时校验失败")
        XCTAssertEqual(core.validatedPaths.count, 2, "已有记录也重试一次（N12：可归因即重试，无论是否已有记录）")
        XCTAssertEqual(
            model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL),
            recordBefore, "已有记录沿用、不重复写")
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "error" && $0.message.contains("log.config.validate_failed")
            },
            "重试仍失败才走原有失败副作用")
    }

    func testUnattributableFailureSkipsRetryAndRunsSideEffects() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, core) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()
        core.validationError = MihomoConfigValidationError.failed(
            exitCode: 1,
            details: "yaml: line 8: mapping values are not allowed in this context")

        let launch = try await model.prepareValidatedCoreLaunchConfig(configPath: config.path)

        XCTAssertNil(launch)
        XCTAssertEqual(core.validatedPaths.count, 1, "不可归因不重试")
        XCTAssertNil(
            model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL),
            "不可归因不建记录")
        XCTAssertTrue(
            model.errorLogs.contains {
                $0.level == "error" && $0.message.contains("log.config.validate_failed")
            },
            "不可归因失败副作用照常")
    }

    // MARK: - 原始配置校验点（launchCore 内 validateCandidate）

    func testCandidateCheckpointContinuesOnAttributionAndRecords() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, _) = try self.makeModel()
        try self.installManagedBinary()
        let attributed = MihomoConfigValidationError.failed(
            exitCode: 1, details: "proxy group[0]: unsupported type: smart")

        XCTAssertTrue(model.shouldContinueLaunchAfterCandidateValidationFailure(attributed))
        XCTAssertFalse(
            model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL)?
                .supportsSmartGroups ?? true)

        let unattributed = MihomoConfigValidationError.failed(
            exitCode: 1, details: "yaml: line 3: did not find expected key")
        XCTAssertFalse(model.shouldContinueLaunchAfterCandidateValidationFailure(unattributed))
    }

    func testCandidateCheckpointContinuesWhenRecordAlreadyExists() throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, _) = try self.makeModel()
        try self.installManagedBinary()
        XCTAssertTrue(model.noteSmartGroupsUnsupportedByCurrentCore())
        let recordBefore = model.coreCapabilityStore.record(
            forBinaryAt: self.directories.managedMihomoBinaryURL)

        let attributed = MihomoConfigValidationError.failed(
            exitCode: 1, details: "proxy group[3]: unsupported type: smart")
        XCTAssertTrue(
            model.shouldContinueLaunchAfterCandidateValidationFailure(attributed),
            "已有记录（件B 事务换新核后的常态）也继续，不按原路径抛出")
        XCTAssertEqual(
            model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL),
            recordBefore, "已有记录沿用")
    }

    /// 启动链集成：launchSelectedCore → launchCore 的原始配置校验点归因后继续走合成链。
    /// startAsync 注入失败用于收束流程，断言重点是「内核以降级产物被拉起」。
    func testLaunchSelectedCoreSelfHealsThroughCandidateCheckpoint() async throws {
        let home = try self.makeEnvironment()
        defer { try? FileManager.default.removeItem(at: home) }
        let (model, core) = try self.makeModel()
        let config = try self.installSelectedSmartConfig(model: model)
        try self.installManagedBinary()
        core.failStart = CocoaError(.fileReadNoSuchFile)
        let originalBytes = try Data(contentsOf: config)

        await model.launchSelectedCore(trigger: .restart)

        let started = core.startedPaths
        XCTAssertEqual(started.count, 1)
        XCTAssertTrue(
            started.first?.contains("runtime-adapted-") ?? false,
            "原始配置校验点归因后继续，内核以降级产物启动")
        XCTAssertEqual(try Data(contentsOf: config), originalBytes, "用户源配置一字不改")
        XCTAssertNotNil(model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL))

        // 记录已存在（第二次启动的常态）：校验点沿用记录继续，不重复写。
        let recordBefore = model.coreCapabilityStore.record(
            forBinaryAt: self.directories.managedMihomoBinaryURL)
        core.resetObservations()
        await model.launchSelectedCore(trigger: .restart)
        XCTAssertEqual(core.startedPaths.count, 1)
        XCTAssertTrue(core.startedPaths.first?.contains("runtime-adapted-") ?? false)
        XCTAssertEqual(
            model.coreCapabilityStore.record(forBinaryAt: self.directories.managedMihomoBinaryURL),
            recordBefore)
    }

    // MARK: - Helpers

    private static func loadGroups(_ yaml: String) throws -> [[String: Any]] {
        let loaded = try XCTUnwrap(try Yams.load(yaml: yaml) as? [String: Any])
        return try XCTUnwrap(loaded["proxy-groups"] as? [[String: Any]])
    }
}

/// 校验替身：默认对未降级配置抛 smart 归因错误、对降级产物放行；
/// startAsync 默认成功（pid 99），可注入失败收束启动链。
private final class StubCapabilityCore: MihomoControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var currentStatus: CoreLifecycleStatus = .stopped
    private var validated: [String] = []
    private var started: [String] = []

    /// 注入的非归因校验错误；nil 时按 smart 归因口径失败。
    var validationError: Error?
    /// 恒以 smart 归因错误失败（覆盖「记录已存在仍重试」的口径）。
    var alwaysFailValidation = false
    /// startAsync 抛出的错误；nil 时按 .running(pid: 99) 成功。
    var failStart: Error?

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.lock.withLock { self.currentStatus } }
    var isRunning: Bool {
        if case .running = self.status { return true }
        return false
    }

    var validatedPaths: [String] { self.lock.withLock { self.validated } }
    var startedPaths: [String] { self.lock.withLock { self.started } }

    func resetObservations() {
        self.lock.withLock {
            self.validated.removeAll()
            self.started.removeAll()
        }
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {
        self.lock.withLock { self.validated.append(configPath) }
        // 降级产物放行；其余按注入形态失败（默认 smart 归因，供校验点自愈链消费）。
        if configPath.contains("runtime-adapted"), !self.alwaysFailValidation { return }
        if let validationError {
            throw validationError
        }
        throw MihomoConfigValidationError.failed(
            exitCode: 1, details: "proxy group[0]: unsupported type: smart")
    }

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        let failure: Error? = self.lock.withLock {
            self.started.append(configPath)
            return self.failStart
        }
        if let failure {
            throw failure
        }
        self.lock.withLock { self.currentStatus = .running(pid: 99) }
        return .running(pid: 99)
    }

    func stop() { self.lock.withLock { self.currentStatus = .stopped } }
    func stopAsync() async { self.lock.withLock { self.currentStatus = .stopped } }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        try await self.startAsync(configPath: configPath, workingDirectory: workingDirectory, controller: controller)
    }
}

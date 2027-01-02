import AppKit
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// v1.5 T01（CORE_UPGRADE_SPEC §6.8/0.2/0.7）：配置提交旁路收口回归。
/// 统一提交点身份代次核对（换配置／重启／切机／新提交后旧请求不提交不改状态）、
/// 超时按结果不明处理、生效核对失败时指纹被作废、installConfigData 候选与恢复
/// 两路径经完整合成（按内容提交）、进程规则保存的 draft 合成提交与回退恢复、
/// 升级互斥下的待办合并。请求经 URLProtocol 桩驱动。
@MainActor
final class ConfigCommitGateTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!

    private let sourceYAML = """
    proxies:
      - name: node
        type: ss
        server: node.example.com
        port: 8383
    rules:
      - MATCH,DIRECT
    """

    /// 源配置叠加进程覆写后的运行产物形态。
    private let processProductYAML = """
    find-process-mode: always
    proxies:
      - name: node
        type: ss
        server: node.example.com
        port: 8383
    rules:
      - PROCESS-NAME,Safari,DIRECT
      - MATCH,DIRECT
    """

    private let updatedYAML = """
    proxies:
      - name: node2
        type: ss
        server: node2.example.com
        port: 8384
    rules:
      - MATCH,DIRECT
    """

    private let confirmedYAML = """
    proxies:
      - name: node
        type: ss
        server: node.example.com
        port: 8383
    find-process-mode: always
    rules:
      - MATCH,DIRECT
    """

    /// 产物规则「PROCESS-NAME,Safari,DIRECT + MATCH,DIRECT」的 /rules 读回形态。
    private let processRulesJSON = """
    {"rules":[{"type":"PROCESS-NAME","payload":"Safari","proxy":"DIRECT"},
    {"type":"Match","payload":"","proxy":"DIRECT"}]}
    """

    // MARK: - 环境

    /// 可变状态测试核：身份核对用例要中途改 status。
    private final class MutableTestCore: MihomoControlling, @unchecked Sendable {
        private final class StatusBox: @unchecked Sendable {
            private var value: CoreLifecycleStatus = .stopped
            private let lock = NSLock()
            var current: CoreLifecycleStatus { self.lock.withLock { self.value } }
            func set(_ status: CoreLifecycleStatus) { self.lock.withLock { self.value = status } }
        }

        private let box = StatusBox()

        init(status: CoreLifecycleStatus) {
            self.box.set(status)
        }

        var detectedBinaryPath: String? { nil }
        var status: CoreLifecycleStatus { self.box.current }
        var isRunning: Bool {
            if case .running = self.box.current { return true }
            return false
        }

        func updateStatus(_ status: CoreLifecycleStatus) {
            self.box.set(status)
        }

        func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

        func startAsync(
            configPath: String,
            workingDirectory: URL?,
            controller: String) async throws -> CoreLifecycleStatus
        {
            self.box.current
        }

        func stop() {}

        func stopAsync() {}

        func restartAsync(
            configPath: String,
            workingDirectory: URL?,
            controller: String) async throws -> CoreLifecycleStatus
        {
            self.box.current
        }

        func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
            true
        }
    }

    @discardableResult
    private func makeModel(
        coreStatus: CoreLifecycleStatus = .running(pid: 99),
        corpEnabled: Bool = false) throws -> (model: AppViewModel, core: MutableTestCore, home: URL)
    {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.home = home
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()

        CommitStubURLProtocol.reset()

        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previousVolatile = defaults.volatileDomain(forName: domain)
        let previousPersistent = defaults.dictionaryRepresentation()
        if corpEnabled {
            var arguments = previousVolatile
            arguments["clashbar.corpproxy.enabled"] = true
            arguments["clashbar.corpproxy.host"] = "proxy.example.com"
            arguments["clashbar.corpproxy.port"] = 8080
            arguments["clashbar.corpproxy.username"] = ""
            arguments["clashbar.corpproxy.password"] = ""
            defaults.setVolatileDomain(arguments, forName: domain)
        }
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previousVolatile, forName: UserDefaults.argumentDomain)
            Self.restorePersistentDefaults(previousPersistent)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CommitStubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let core = MutableTestCore(status: coreStatus)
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
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return (model, core, home)
    }

    /// 生产代码路径会写若干 UserDefaults 键（选中配置名／设置快照／last-good 路径），
    /// teardown 只清点状恢复本次新增或改动，不留下偏好污染。
    private static func restorePersistentDefaults(_ snapshot: [String: Any]) {
        let current = UserDefaults.standard.dictionaryRepresentation()
        for key in current.keys where snapshot[key] == nil {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for (key, value) in snapshot {
            if let existing = current[key], String(describing: existing) != String(describing: value) {
                UserDefaults.standard.set(value, forKey: key)
            }
        }
    }

    /// 写入源配置并选中（不经 resolveSelectedConfigPath，避免选中同步写 UserDefaults）。
    @discardableResult
    private func installSourceConfig(
        _ model: AppViewModel,
        name: String = "base.yaml",
        content: String? = nil) throws -> URL
    {
        model.configService.setConfigDirectory(self.directories.configDirectoryURL)
        let file = self.directories.configDirectoryURL.appendingPathComponent(name, isDirectory: false)
        try Data((content ?? self.sourceYAML).utf8).write(to: file, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(file)
        model.selectedConfigName = name
        return file
    }

    /// 与生产同口径 seed 运行态记录：bootIdentifier／进程启动时间取当前测试核的
    /// 实际形态（M-2 核对口径一致）。
    private func seedRuntimeState(_ model: AppViewModel, fingerprint: String) throws {
        let pid: Int32 = 99
        let startTime = CoreProcessIdentity.snapshot(pid: pid)?.startTime ?? 0
        try CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager).save(
            CoreRuntimeState(
                schemaVersion: CoreRuntimeState.currentSchemaVersion,
                bootIdentifier: model.coreBootIdentifier,
                pid: pid,
                processStartTime: startTime,
                binaryPath: "/tmp/mihomo",
                configPath: "/tmp/config.yaml",
                configFingerprint: fingerprint,
                controller: model.controller))
    }

    @MainActor
    private func waitUntil(timeout: TimeInterval = 30, _ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return condition()
    }

    private var putRequests: [StubbedRequest] {
        CommitStubURLProtocol.recordedRequests.filter { $0.method == "PUT" && $0.path == "/configs" }
    }

    // MARK: - 统一提交点：身份代次核对

    func testStaleSubmitAfterNewerOperationDoesNotRecordRunningLaunch() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow()) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started, "旧请求的 PUT 应已发出（被桩挂起）")

        model.configSubmitSequence += 1
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("过期请求应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        XCTAssertNil(model.runningLaunch, "过期请求不得改状态（不记录运行产物）")
        XCTAssertEqual(self.putRequests.count, 1)
    }

    func testStaleSubmitAfterConfigSwitchIsCancelled() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        try Data(self.sourceYAML.utf8).write(
            to: self.directories.configDirectoryURL.appendingPathComponent("other.yaml"),
            options: .atomic)
        let other = self.directories.configDirectoryURL.appendingPathComponent("other.yaml")
        _ = model.configService.reloadConfigs()
        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow()) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)

        model.configService.selectConfig(other)
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("换配置后旧请求应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        XCTAssertNil(model.runningLaunch)
    }

    func testStaleSubmitAfterCoreRestartIsCancelled() async throws {
        let (model, core, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow()) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)

        core.updateStatus(.running(pid: 100))
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("重启后旧请求应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        XCTAssertNil(model.runningLaunch)
    }

    func testStaleSubmitAfterMachineSwitchIsCancelled() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow()) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)

        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        XCTAssertTrue(model.isRemoteTarget)
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("切机后旧请求应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        XCTAssertNil(model.runningLaunch)
    }

    /// I-4：请求超时挂起期间身份才过期——按过期取消，指纹不作废（保持原值）。
    func testStaleDuringInFlightTimeoutThrowsCancellationAndKeepsFingerprint() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        try self.seedRuntimeState(model, fingerprint: "old-fingerprint")
        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        CommitStubURLProtocol.putGateError = URLError(.timedOut)
        let task = Task { try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow()) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)

        model.configSubmitSequence += 1
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("在途超时期间身份过期应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        let store = CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager)
        XCTAssertEqual(store.load()?.configFingerprint, "old-fingerprint", "过期分支不得作废指纹")
    }

    /// I-4：过期请求被取消后，规则覆写状态不得被写成失败。
    func testStaleCancelledSubmitDoesNotMarkRuleOverrideFailed() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        // 启用规则覆写：prepareCoreLaunchConfig 产出 isOverridden 的 launch。
        model.ruleOverrideStore.isEnabled = true
        try model.ruleOverrideService.write("MATCH,REJECT", to: .prepend)

        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { try await model.putSelectedConfig(configPath: file.path) }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)

        model.configSubmitSequence += 1
        gate.signal()

        do {
            _ = try await task.value
            XCTFail("过期请求应抛 CancellationError")
        } catch is CancellationError {
        } catch {
            XCTFail("应为 CancellationError，实际 \(error)")
        }
        XCTAssertNil(model.ruleOverrideStore.status, "过期请求不得把规则覆写写成失败")
    }

    // MARK: - 超时按结果不明处理

    func testTimeoutWithoutProcessEvidenceReturnsUnverifiedAndInvalidatesFingerprint() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        try self.seedRuntimeState(model, fingerprint: "old-fingerprint")
        CommitStubURLProtocol.queue(method: "PUT", path: "/configs", error: URLError(.timedOut))

        let launch = CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil)
        let outcome = try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow())

        guard case let .unverified(reason) = outcome else {
            return XCTFail("超时应返回结果不明，实际 \(outcome)")
        }
        XCTAssertFalse(reason.isEmpty)
        let store = CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager)
        XCTAssertEqual(store.load()?.configFingerprint, "", "结果不明必须作废运行指纹")
        XCTAssertNil(model.runningLaunch, "未确认不得记录运行产物")
    }

    func testTimeoutWithProcessRulesEvidenceConfirmsApplied() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = try self.installSourceConfig(model)
        try self.seedRuntimeState(model, fingerprint: "old-fingerprint")
        let productPath = self.directories.stateDirectoryURL
            .appendingPathComponent("runtime-product.yaml", isDirectory: false)
        let productYAML = self.processProductYAML
        try Data(productYAML.utf8).write(to: productPath, options: .atomic)
        CommitStubURLProtocol.queue(method: "PUT", path: "/configs", error: URLError(.timedOut))
        CommitStubURLProtocol.setDefault(method: "GET", path: "/rules", body: self.processRulesJSON)

        let launch = CoreLaunchConfig(
            path: productPath.path, workingDirectory: nil, overrideContent: nil, isProcessOverridden: true)
        let outcome = try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow())

        XCTAssertEqual(outcome, .applied, "进程规则读回证实超时提交已生效")
        let store = CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager)
        XCTAssertEqual(
            store.load()?.configFingerprint,
            CoreRuntimeState.fingerprint(of: productYAML),
            "确认的指纹必须与提交产物一致")
        XCTAssertEqual(model.runningLaunch?.content, productYAML)
    }

    // MARK: - 生效核对失败时指纹被作废

    func testProcessRulesReadbackMismatchInvalidatesFingerprintAndThrows() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = try self.installSourceConfig(model)
        try self.seedRuntimeState(model, fingerprint: "old-fingerprint")
        let productPath = self.directories.stateDirectoryURL
            .appendingPathComponent("runtime-product.yaml", isDirectory: false)
        try Data(self.processProductYAML.utf8).write(to: productPath, options: .atomic)

        let launch = CoreLaunchConfig(
            path: productPath.path, workingDirectory: nil, overrideContent: nil, isProcessOverridden: true)
        do {
            _ = try await model.submitCoreLaunchConfig(launch, client: model.clientOrThrow())
            XCTFail("进程规则读回不符应抛错")
        } catch {}
        let store = CoreRuntimeStateStore(workingDirectoryManager: model.workingDirectoryManager)
        XCTAssertEqual(store.load()?.configFingerprint, "", "读回不符必须作废运行指纹")
        XCTAssertNil(model.runningLaunch, "核对失败不得记录运行产物")
    }

    // MARK: - installConfigData：候选与恢复都经完整合成

    func testInstallCandidateSubmitsFullySynthesizedProductByContent() async throws {
        let (model, _, home) = try self.makeModel(corpEnabled: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)
        CommitStubURLProtocol.setDefault(method: "GET", path: "/rules", body: self.processRulesJSON)

        let expected = ConfigFileSignature(url: file)
        try await model.installConfigData(
            XCTUnwrap(self.updatedYAML.data(using: .utf8)),
            at: file,
            expected: expected)

        XCTAssertEqual(self.putRequests.count, 1, "候选提交一次")
        let body = self.putRequests.first?.body ?? ""
        XCTAssertTrue(body.contains("\"payload\""), "生成物按内容提交")
        XCTAssertTrue(body.contains("PROCESS-NAME,Safari,DIRECT"), "产物含进程覆写规则")
        XCTAssertTrue(body.contains(CorpProxyInjector.proxyName), "产物含企业代理注入")
        let lastGood = try model.workingDirectoryManager.readLastGoodConfig()
        XCTAssertEqual(lastGood?.data, try XCTUnwrap(self.updatedYAML.data(using: .utf8)), "确认后记录 last-good")
    }

    func testInstallRecoveryRestoresConfirmedRunningProduct() async throws {
        let (model, _, home) = try self.makeModel(corpEnabled: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil),
            sourcePath: file.path,
            content: self.confirmedYAML)
        // 候选提交后读回失败（3 次递增退避共 4 次尝试）⇒ 结果不明 ⇒ 恢复链重推已确认运行产物。
        for _ in 0..<4 {
            CommitStubURLProtocol.queue(method: "GET", path: "/configs", status: 500, body: "{}")
        }

        let expected = ConfigFileSignature(url: file)
        do {
            try await model.installConfigData(
                XCTUnwrap(self.updatedYAML.data(using: .utf8)),
                at: file,
                expected: expected)
            XCTFail("结果不明应按失败上报")
        } catch is ConfigReloadFailure {
        } catch {
            XCTFail("应为 ConfigReloadFailure，实际 \(error)")
        }

        XCTAssertEqual(try Data(contentsOf: file), try XCTUnwrap(self.sourceYAML.data(using: .utf8)), "源文件回滚")
        XCTAssertEqual(self.putRequests.count, 2, "候选 + 恢复各一次")
        let recoveryBody = self.putRequests.last?.body ?? ""
        XCTAssertTrue(recoveryBody.contains("find-process-mode: always"), "恢复推送已确认运行产物")
        XCTAssertTrue(recoveryBody.contains("node.example.com"), "不是更新后的订阅字节")
        XCTAssertFalse(recoveryBody.contains("node2.example.com"), "不得把新候选当旧产物")
    }

    /// I-4：导入失败恢复且无确认记录时——按路径保守回退且源文件已回滚。
    func testInstallRecoveryWithoutConfirmedRecordFallsBackToSourcePath() async throws {
        let (model, _, home) = try self.makeModel(corpEnabled: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let file = try self.installSourceConfig(model)
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)
        // 不记录运行产物：候选超时（进程规则读回不匹配，无法证实）⇒ 恢复走保守回退。
        CommitStubURLProtocol.queue(method: "PUT", path: "/configs", error: URLError(.timedOut))

        let expected = ConfigFileSignature(url: file)
        do {
            try await model.installConfigData(
                XCTUnwrap(self.updatedYAML.data(using: .utf8)),
                at: file,
                expected: expected)
            XCTFail("结果不明应按失败上报")
        } catch is ConfigReloadFailure {
        } catch {
            XCTFail("应为 ConfigReloadFailure，实际 \(error)")
        }

        XCTAssertEqual(try Data(contentsOf: file), try XCTUnwrap(self.sourceYAML.data(using: .utf8)), "源文件回滚")
        XCTAssertEqual(self.putRequests.count, 2, "候选 + 恢复各一次")
        XCTAssertTrue(self.putRequests.first?.body?.contains("\"payload\"") == true, "候选为合成产物按内容提交")
        let recoveryBody = self.putRequests.last?.body ?? ""
        XCTAssertTrue(recoveryBody.contains("\"path\""), "无确认记录时按路径保守回退")
        XCTAssertFalse(recoveryBody.contains("\"payload\""), "保守回退不按内容提交")
        XCTAssertEqual(
            model.errorLogs.contains { $0.message == model.tr("log.config.restore_source_fallback") },
            true,
            "保守回退须在日志里说明")
    }

    // MARK: - 进程规则保存：draft 合成提交与回退

    private func makeProcessSaveModel() throws -> (model: AppViewModel, file: URL, home: URL) {
        let (model, _, home) = try self.makeModel()
        let file = try self.installSourceConfig(model)
        return (model, file, home)
    }

    private func seedProcessBook() throws -> ProcessBook {
        var book = ProcessBook()
        book.enabled = true
        book.records = [ProcessEntry(key: ProcessKey(.name, "Safari"), target: .direct)]
        try JSONEncoder().encode(book).write(
            to: self.directories.stateDirectoryURL.appendingPathComponent("process-overrides.json"),
            options: .atomic)
        return book
    }

    private func attachSession(_ model: AppViewModel, file: URL, book: ProcessBook) throws {
        model.processBook = book
        model.processSession = try ProcessSession(
            identity: file.lastPathComponent,
            path: file.path,
            source: ProcessSource(self.sourceYAML),
            draft: book)
    }

    func testProcessSaveSubmitsDraftSynthesizedProductAndCommitsBook() async throws {
        let (model, file, home) = try self.makeProcessSaveModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let book = try self.seedProcessBook()
        try self.attachSession(model, file: file, book: book)
        CommitStubURLProtocol.setDefault(method: "GET", path: "/rules", body: self.processRulesJSON)

        let saved = await model.saveProcesses()

        XCTAssertTrue(saved, "保存应成功")
        XCTAssertEqual(self.putRequests.count, 1)
        let body = self.putRequests.first?.body ?? ""
        XCTAssertTrue(body.contains("\"payload\""), "合成产物按内容提交")
        XCTAssertTrue(body.contains("PROCESS-NAME,Safari,DIRECT"), "提交的是 draft 合成产物")
        XCTAssertEqual(try model.processStorage.read().revision, book.revision + 1, "账本已提交")
        XCTAssertNotNil(model.runningLaunch, "确认后记录运行产物")
        XCTAssertEqual(model.runningLaunch?.content?.contains("PROCESS-NAME,Safari,DIRECT"), true)
    }

    func testProcessSaveRecoverRestoresConfirmedRunningProduct() async throws {
        let (model, file, home) = try self.makeProcessSaveModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let book = try self.seedProcessBook()
        try self.attachSession(model, file: file, book: book)
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil),
            sourcePath: file.path,
            content: self.confirmedYAML)
        // 第一次 /rules 读回不符 ⇒ 提交核验失败 ⇒ 回退恢复已确认运行产物。
        CommitStubURLProtocol.queue(
            method: "GET",
            path: "/rules",
            body: #"{"rules":[{"type":"Match","payload":"","proxy":"DIRECT"}]}"#)

        let saved = await model.saveProcesses()

        XCTAssertFalse(saved, "核验失败的保存应上报失败")
        XCTAssertEqual(self.putRequests.count, 2, "候选 + 回退各一次")
        XCTAssertTrue(self.putRequests.first?.body?.contains("PROCESS-NAME,Safari,DIRECT") == true)
        let recoveryBody = self.putRequests.last?.body ?? ""
        XCTAssertTrue(recoveryBody.contains("find-process-mode: always"), "回退恢复已确认运行产物")
        XCTAssertFalse(recoveryBody.contains("node2.example.com"), "不得把原订阅新字节当旧产物")
        XCTAssertEqual(try model.processStorage.read().revision, book.revision, "回退不得提交账本")
    }

    func testProcessSaveRecoverFallsBackToSourceYAMLWithoutConfirmedRecord() async throws {
        let (model, file, home) = try self.makeProcessSaveModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let book = try self.seedProcessBook()
        try self.attachSession(model, file: file, book: book)
        CommitStubURLProtocol.queue(
            method: "GET",
            path: "/rules",
            body: #"{"rules":[{"type":"Match","payload":"","proxy":"DIRECT"}]}"#)

        let saved = await model.saveProcesses()

        XCTAssertFalse(saved)
        XCTAssertEqual(self.putRequests.count, 2)
        let recoveryBody = self.putRequests.last?.body ?? ""
        XCTAssertTrue(recoveryBody.contains("\"payload\""))
        XCTAssertFalse(
            recoveryBody.contains("PROCESS-NAME"),
            "无确认记录时按现有保守行为推原订阅 YAML")
        XCTAssertEqual(
            model.errorLogs.contains { $0.message == model.tr("log.config.restore_source_fallback") },
            true,
            "保守回退须在日志里说明")
    }

    /// I-2：提交已成功但事务 commit 失败——回退重推进入事务前冻结的旧运行产物，
    /// 不是刚提交的草稿产物；账本不提交，运行记录仍是旧产物。
    func testProcessSaveCommitFailureRecoversPreviousConfirmedProduct() async throws {
        let (model, file, home) = try self.makeProcessSaveModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let book = try self.seedProcessBook()
        try self.attachSession(model, file: file, book: book)
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil),
            sourcePath: file.path,
            content: self.confirmedYAML)
        CommitStubURLProtocol.setDefault(method: "GET", path: "/rules", body: self.processRulesJSON)

        // 提交挂起期间改写源文件：commit 闭包的 check() 将判过期（stale）。
        let gate = DispatchSemaphore(value: 0)
        CommitStubURLProtocol.putGate = gate
        let task = Task { await model.saveProcesses() }
        let started = await self.waitUntil { !self.putRequests.isEmpty }
        XCTAssertTrue(started)
        try XCTUnwrap("tampered".data(using: .utf8)).write(to: file, options: .atomic)
        gate.signal()
        _ = await task.value

        XCTAssertEqual(self.putRequests.count, 2, "候选 + 回退各一次")
        XCTAssertTrue(self.putRequests.first?.body?.contains("PROCESS-NAME,Safari,DIRECT") == true, "候选为草稿合成产物")
        let recoveryBody = self.putRequests.last?.body ?? ""
        XCTAssertTrue(recoveryBody.contains("find-process-mode: always"), "回退重推旧运行产物")
        XCTAssertFalse(
            recoveryBody.contains("PROCESS-NAME"),
            "回退不得把刚提交的草稿再推一遍（账本未提交，内核不应按草稿规则运行）")
        XCTAssertEqual(try model.processStorage.read().revision, book.revision, "账本未提交")
        XCTAssertEqual(model.runningLaunch?.content, self.confirmedYAML, "运行记录仍是旧产物")
        // M-1：事务收尾清理一次性 draft 产物（本用例为纯模型，runtime 下无其他产物来源）。
        let runtimeDir = self.directories.stateDirectoryURL.appendingPathComponent("runtime")
        let draftFiles = (try? FileManager.default.contentsOfDirectory(atPath: runtimeDir.path)) ?? []
        XCTAssertTrue(
            draftFiles.filter { $0.hasPrefix("runtime-process-") }.isEmpty,
            "draft 合成产物在事务收尾后删除")
    }

    /// I-2：提交结果不明但随后的核验与账本提交都成功——保存算成功，
    /// 运行记录更新为新（草稿）产物。
    func testProcessSaveUnverifiedButVerifiedAndCommittedRecordsNewProduct() async throws {
        let (model, file, home) = try self.makeProcessSaveModel()
        defer { try? FileManager.default.removeItem(at: home) }
        let book = try self.seedProcessBook()
        try self.attachSession(model, file: file, book: book)
        model.recordRunningLaunch(
            launch: CoreLaunchConfig(path: file.path, workingDirectory: nil, overrideContent: nil),
            sourcePath: file.path,
            content: self.confirmedYAML)
        // 提交超时：第一次 /rules 读回不匹配（无法证实，返回 unverified）；
        // 随后事务核验读回匹配 ⇒ 提交与账本落盘成功。
        CommitStubURLProtocol.queue(method: "PUT", path: "/configs", error: URLError(.timedOut))
        CommitStubURLProtocol.queue(
            method: "GET",
            path: "/rules",
            body: #"{"rules":[{"type":"Match","payload":"","proxy":"DIRECT"}]}"#)
        CommitStubURLProtocol.queue(method: "GET", path: "/rules", body: self.processRulesJSON)

        let saved = await model.saveProcesses()

        XCTAssertTrue(saved, "核验与提交都成功时保存应成功")
        XCTAssertEqual(
            model.runningLaunch?.content?.contains("PROCESS-NAME,Safari,DIRECT"),
            true,
            "运行记录更新为新（草稿）产物")
        XCTAssertEqual(model.runningLaunch?.content == self.confirmedYAML, false, "不得仍是旧产物")
        XCTAssertEqual(try model.processStorage.read().revision, book.revision + 1, "账本已提交")
    }

    // MARK: - 升级互斥下的待办合并

    func testReloadConfigDefersWhileUpgradeInFlightAndFlushesOnce() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = try self.installSourceConfig(model)

        model.coreUpgradeState = .running
        for _ in 0..<3 {
            let outcome = await model.reloadConfig()
            XCTAssertEqual(outcome, .busy, "升级在途时重载返回忙")
        }
        XCTAssertTrue(model.pendingConfigReloadAfterUpgrade, "待办只记一次")
        XCTAssertTrue(self.putRequests.isEmpty, "被拦期间不执行重载")

        model.coreUpgradeState = .idle
        let flushed = await model.flushPendingConfigReloadIfNeeded()
        XCTAssertEqual(flushed, .applied, "升级收尾后重算仍有效的最新请求")
        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade)
        XCTAssertEqual(self.putRequests.count, 1, "多次被拦只重算一次")
    }

    /// I-4：flush 在远程目标、内核未运行或升级仍在途时返回 nil 并清除待办
    /// （不重算）。
    func testFlushPendingConfigReloadSkipsInvalidTargets() async throws {
        let (model, core, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = try self.installSourceConfig(model)

        func deferOnce() async {
            model.coreUpgradeState = .running
            _ = await model.reloadConfig()
            XCTAssertTrue(model.pendingConfigReloadAfterUpgrade)
        }

        // 升级仍在途。
        await deferOnce()
        var flushed = await model.flushPendingConfigReloadIfNeeded()
        XCTAssertNil(flushed, "升级在途时不重算")
        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade, "待办已清除")

        // 内核未运行。
        await deferOnce()
        model.coreUpgradeState = .idle
        core.updateStatus(.stopped)
        flushed = await model.flushPendingConfigReloadIfNeeded()
        XCTAssertNil(flushed, "内核未运行时不重算")
        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade)

        // 远程目标。
        await deferOnce()
        core.updateStatus(.running(pid: 99))
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        flushed = await model.flushPendingConfigReloadIfNeeded()
        XCTAssertNil(flushed, "远程目标不重算")
        XCTAssertFalse(model.pendingConfigReloadAfterUpgrade)
        XCTAssertEqual(self.putRequests.count, 0, "全程不得发生本地提交")
    }

    /// I-3：提交已接受但读回不明——设置恢复与进程匹配补丁照常执行，
    /// 结果按 unknown 上报且不刷「已应用」状态。
    func testReloadUnknownStillRestoresSettings() async throws {
        let (model, _, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        _ = try self.installSourceConfig(model)
        // PUT 被接受、读回 4 次尝试全失败（3 次递增退避）。
        for _ in 0..<4 {
            CommitStubURLProtocol.queue(method: "GET", path: "/configs", status: 500, body: "{}")
        }

        let outcome = await model.reloadConfig()

        guard case let .unknown(reason) = outcome else {
            return XCTFail("结果应按 unknown 上报，实际 \(outcome)")
        }
        XCTAssertFalse(reason.isEmpty)
        let patches = CommitStubURLProtocol.recordedRequests.filter { $0.method == "PATCH" && $0.path == "/configs" }
        XCTAssertTrue(
            patches.contains { $0.body?.contains("\"mode\"") == true },
            "设置恢复（含 mode 等运行时补丁）仍执行")
        XCTAssertTrue(
            patches.contains { $0.body?.contains("find-process-mode") == true },
            "进程匹配补丁仍执行")
        XCTAssertFalse(model.preserveLocalSettingsOnNextSync, "preserve 标志复位")
    }
}

// MARK: - 桩

private struct StubbedRequest: Equatable {
    let method: String
    let path: String
    let body: String?
}

private final class CommitStubURLProtocol: URLProtocol {
    private struct StubbedResponse {
        let status: Int
        let data: Data?
        let error: Error?
    }

    private nonisolated(unsafe) static var requests: [StubbedRequest] = []
    private nonisolated(unsafe) static var queuedResponses: [String: [StubbedResponse]] = [:]
    private nonisolated(unsafe) static var defaultResponses: [String: StubbedResponse] = [:]
    private nonisolated(unsafe) static var putGateStorage: DispatchSemaphore?
    private nonisolated(unsafe) static var putGateErrorStorage: Error?
    private static let lock = NSLock()

    /// PUT /configs 的放行闸（挂起请求等测试释放）；跨线程读写一律加锁。
    static var putGate: DispatchSemaphore? {
        get { lock.withLock { Self.putGateStorage } }
        set { lock.withLock { Self.putGateStorage = newValue } }
    }

    /// 闸放行后 PUT 返回的错误（nil 则按正常响应处理）。
    static var putGateError: Error? {
        get { lock.withLock { Self.putGateErrorStorage } }
        set { lock.withLock { Self.putGateErrorStorage = newValue } }
    }

    static func reset() {
        self.lock.withLock {
            Self.requests = []
            Self.queuedResponses = [:]
            Self.defaultResponses = [:]
            Self.putGateStorage = nil
            Self.putGateErrorStorage = nil
        }
    }

    static var recordedRequests: [StubbedRequest] {
        lock.withLock { Self.requests }
    }

    static func queue(
        method: String,
        path: String,
        status: Int = 204,
        body: String? = nil,
        error: Error? = nil)
    {
        self.lock.withLock {
            Self.queuedResponses["\(method) \(path)", default: []]
                .append(StubbedResponse(status: status, data: body.map { Data($0.utf8) }, error: error))
        }
    }

    static func setDefault(method: String, path: String, status: Int = 204, body: String? = nil) {
        self.lock.withLock {
            Self.defaultResponses["\(method) \(path)"] = StubbedResponse(
                status: status, data: body.map { Data($0.utf8) }, error: nil)
        }
    }

    private static func response(for key: String, path: String) -> StubbedResponse {
        self.lock.withLock {
            if var queue = Self.queuedResponses[key], !queue.isEmpty {
                let response = queue.removeFirst()
                Self.queuedResponses[key] = queue
                return response
            }
            if let pinned = Self.defaultResponses[key] {
                return pinned
            }
            return StubbedResponse(status: 204, data: Self.defaultBody(for: path), error: nil)
        }
    }

    private static func defaultBody(for path: String) -> Data? {
        switch path {
        case "/configs":
            Data(
                "{\"mode\":\"rule\",\"allow-lan\":false,\"ipv6\":false,\"tcp-concurrent\":false,\"tun\":{\"enable\":false},\"mixed-port\":7890}"
                    .utf8)
        case "/proxies":
            Data(
                "{\"proxies\":{\"GLOBAL\":{\"name\":\"GLOBAL\",\"type\":\"Selector\",\"now\":\"DIRECT\",\"all\":[\"DIRECT\"]}}}"
                    .utf8)
        default:
            Data("{}".utf8)
        }
    }

    private static func body(of request: URLRequest) -> String? {
        if let httpBody = request.httpBody {
            return String(data: httpBody, encoding: .utf8)
        }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 16 * 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return String(data: data, encoding: .utf8)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"
        let path = url.path
        let body = Self.body(of: self.request)
        Self.lock.withLock {
            Self.requests.append(StubbedRequest(method: method, path: path, body: body))
        }
        if method == "PUT", path == "/configs", let gate = Self.putGate {
            // 一次性闸：只挂起首个 PUT——恢复路径的后续 PUT 不得再被同一信号量
            // 挂住（否则请求超时且协议线程永久阻塞，毒化后续用例）。
            Self.putGate = nil
            gate.wait()
            if let gateError = Self.putGateError {
                client.urlProtocol(self, didFailWithError: gateError)
                return
            }
        }
        let response = Self.response(for: "\(method) \(path)", path: path)
        if let error = response.error {
            client.urlProtocol(self, didFailWithError: error)
            return
        }
        let httpResponse = HTTPURLResponse(
            url: url,
            statusCode: response.status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"])!
        client.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
        if let data = response.data {
            client.urlProtocol(self, didLoad: data)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

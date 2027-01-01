import AppKit
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// 上游对照缺陷修复：端口同步不得覆盖用户手动设置的第三方系统代理。
/// 同步只在「本应用持有内存所有权」时进行：先释放自己的旧条目，
/// 再仅当系统当前没有代理时按新端口重新写入；停核与退出清理只清
/// 与本库登记目标一致的条目；启动恢复写入前复核系统已有他方代理则跳过。
@MainActor
final class SystemProxyPortSyncOwnershipTests: XCTestCase {
    private struct ApplyCall: Equatable {
        let enabled: Bool
        let host: String
        let ports: SystemProxyPorts
    }

    /// 记录写入的系统代理服务替身：configured＝系统当前是否为本应用登记的目标，
    /// enabled＝系统当前是否有任何代理生效，snapshot＝系统实际代理快照
    /// （停核/退出的条件清理按它与目标比对）。
    private final class RecordingSystemProxyService: SystemProxyServicing, @unchecked Sendable {
        private let lock = NSLock()
        private var configured: Bool
        private var enabled: Bool
        private var snapshot: SystemProxySnapshot
        private var clearBlockingResult: Bool
        private var applyCalls: [ApplyCall] = []
        private var clearBlockingCalls = 0

        init(
            configured: Bool,
            enabled: Bool,
            snapshot: SystemProxySnapshot = SystemProxySnapshot(configurations: []),
            clearBlockingResult: Bool = true)
        {
            self.configured = configured
            self.enabled = enabled
            self.snapshot = snapshot
            self.clearBlockingResult = clearBlockingResult
        }

        var calls: [ApplyCall] { self.lock.withLock { self.applyCalls } }
        var clearBlockingCallCount: Int { self.lock.withLock { self.clearBlockingCalls } }

        func readSnapshot() throws -> SystemProxySnapshot { self.lock.withLock { self.snapshot } }

        func apply(enabled: Bool, host: String, ports: SystemProxyPorts) async throws {
            self.lock.withLock {
                self.applyCalls.append(ApplyCall(enabled: enabled, host: host, ports: ports))
                self.enabled = enabled
            }
        }

        func isEnabled() async throws -> Bool { self.lock.withLock { self.enabled } }

        func readActiveDisplay() async throws -> String? { nil }

        func readExceptionsList() async throws -> [String] { [] }

        func setExceptionsList(_ exceptions: [String]) async throws {}

        func installOrUpdateHelper() async throws -> HelperInstallOutcome { .confirmed }

        func readHelperHealthSnapshot() async -> SystemProxyHelperHealthSnapshot {
            SystemProxyHelperHealthSnapshot(
                helperInstalled: true,
                processRunning: true,
                installedVersion: ProxyHelperConstants.helperVersion,
                expectedVersion: ProxyHelperConstants.helperVersion,
                failureReason: nil,
                rawMessage: nil)
        }

        func isConfigured(host: String, ports: SystemProxyPorts) async throws -> Bool {
            self.lock.withLock { self.configured }
        }

        func clearBlocking(timeout: TimeInterval) -> Bool {
            self.lock.withLock {
                self.clearBlockingCalls += 1
                return self.clearBlockingResult
            }
        }
    }

    /// 与目标（host＋三端口一致）完全匹配的系统代理快照；additionalForeignConfig
    /// 追加一个他方代理服务（构造「部分服务仍是本库条目」的部分匹配场景）。
    private static func matchingSnapshot(
        host: String,
        port: Int,
        additionalForeignConfig: Bool = false) -> SystemProxySnapshot
    {
        let dictionary: [String: Any] = [
            "HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
            "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port,
            "SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port,
        ]
        var configurations = [SystemProxySnapshot.Configuration(dictionary: dictionary)]
        if additionalForeignConfig {
            configurations.append(.init(dictionary: [
                "HTTPEnable": 1, "HTTPProxy": "10.0.0.9", "HTTPPort": 9999,
            ]))
        }
        return SystemProxySnapshot(configurations: configurations)
    }

    private static func allPorts(_ port: Int) -> SystemProxyPorts {
        SystemProxyPorts(httpPort: port, httpsPort: port, socksPort: port)
    }

    func testOwnedSystemProxySyncsToNewPorts() async throws {
        // 系统快照与旧目标（7890）一致：释放前置判定（C1 后按快照口径）匹配，
        // 先释放旧条目再按新端口写入。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        let oldPorts = Self.allPorts(7890)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: oldPorts)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)

        XCTAssertEqual(
            service.calls,
            [
                ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled),
                ApplyCall(enabled: true, host: "127.0.0.1", ports: Self.allPorts(7891)),
            ])
        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7891))
    }

    func testUnownedSystemProxyWithObservedStateSkipsSyncWithoutWriting() async throws {
        let service = RecordingSystemProxyService(configured: false, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        // 观察态为真但本应用没有所有权（用户手动设置的第三方代理）。
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = nil
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)

        XCTAssertTrue(service.calls.isEmpty, "无所有权时不得改写系统代理")
        XCTAssertNil(model.managedSystemProxy)
    }

    func testForeignSystemProxyIsNotOverwrittenBySync() async throws {
        // 系统里已是别的代理（用户手动设置）：本应用旧所有权释放时不清除它，
        // 新端口也不写入，所有权放下。
        let service = RecordingSystemProxyService(configured: false, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)

        XCTAssertTrue(service.calls.isEmpty, "系统已有他方代理时既不清除也不覆盖")
        XCTAssertNil(model.managedSystemProxy, "所有权应释放（不再参与后续同步）")
    }

    func testStaleTargetMidSyncAbortsWrite() async throws {
        // 同步进行期间目标切换：写入前复核不通过，不得按旧目标写入。
        let service = RecordingSystemProxyService(configured: false, enabled: false)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        SelectionRouterURLProtocol.reset { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        let syncTask = Task {
            await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        model.controller = "127.0.0.2:2"
        await syncTask.value

        XCTAssertTrue(service.calls.isEmpty, "目标已切换后不得再写入系统代理")
        XCTAssertFalse(
            model.errorLogs.contains { $0.level == "error" },
            "复核放弃按信息级日志记录，不应记为同步失败")
        XCTAssertTrue(
            model.errorLogs.contains { $0.level == "info" },
            "放弃同步应留有日志")
    }

    func testLaunchConsistencyCheckReadoptsOwnershipForExistingEntry() async throws {
        // 重启后所有权为空但系统代理仍是本应用条目的正常路径：
        // 启动一致性检查应重新认领内存所有权（否则后续端口同步会被无所有权跳过）。
        let service = RecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.didCheckSystemProxyConsistencyOnLaunch = false
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7890}".utf8)))
        }

        await model.ensureSystemProxyConsistencyOnFirstLaunchIfNeeded()

        XCTAssertTrue(service.calls.isEmpty, "条目已一致时启动检查不应改写系统代理")
        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7890))
        XCTAssertTrue(model.didCheckSystemProxyConsistencyOnLaunch)
    }

    func testStartupRestoreSkipsWriteWhenForeignProxyActive() async throws {
        // 系统已有他方代理（用户手动设置）时，启动恢复跳过写入、不覆盖，
        // 恢复意图照常消费完毕，观察态按系统实际（有代理）置为开启。
        let service = RecordingSystemProxyService(configured: false, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.pendingCoreFeatureRecoveryState = CoreFeatureRecoveryState(
            systemProxyEnabled: true, tunEnabled: false)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7890}".utf8)))
        }

        await model.restoreCoreFeaturesAfterStartupIfNeeded()

        XCTAssertTrue(service.calls.isEmpty, "系统已有他方代理时恢复不得写入")
        XCTAssertEqual(model.isSystemProxyEnabled, true, "观察态应反映系统当前确实有代理")
        XCTAssertNil(model.pendingCoreFeatureRecoveryState, "恢复意图应消费完毕")
    }

    func testRemoteTargetStartupRestoreWritesSystemProxy() async throws {
        // 远程核运行时恢复系统代理是受支持的形态：写入前复核不得因远程目标
        // 判过期而拒绝写入（远程不写的意图由调用侧 guard 承担）。
        let service = RecordingSystemProxyService(configured: false, enabled: false)
        let model = try self.makeModel(systemProxyService: service)
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        XCTAssertTrue(model.isRemoteTarget)
        model.controller = "10.0.0.2:9090"
        model.pendingCoreFeatureRecoveryState = CoreFeatureRecoveryState(
            systemProxyEnabled: true, tunEnabled: false)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7890}".utf8)))
        }

        await model.restoreCoreFeaturesAfterStartupIfNeeded()

        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: true, host: "10.0.0.2", ports: Self.allPorts(7890))])
        XCTAssertEqual(model.isSystemProxyEnabled, true)
    }

    func testStopCoreKeepsForeignSystemProxyUntouched() async throws {
        // 停核清理只清与本库目标一致的条目：系统当前是他方代理（用户手动
        // 设置）时不清除、观察态不变。
        let service = RecordingSystemProxyService(
            configured: false,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "10.0.0.9", port: 9999))
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.stopCore()

        XCTAssertTrue(service.calls.isEmpty, "他方代理在停核后必须保持不变")
        XCTAssertEqual(model.isSystemProxyEnabled, true, "用户自己的代理仍在生效，观察态不变")
        XCTAssertTrue(service.clearBlockingCallCount == 0)
    }

    func testStopCoreClearsResidueMatchingPersistedTargetWithoutOwnership() async throws {
        // 内存所有权已丢失（重启后）但系统残留仍是本库目标的条目：
        // 停核按持久化目标识别并清除，不留指向死端口的残留。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.stopCore()

        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)],
            "指向本库目标的残留应被清除")
        XCTAssertEqual(model.isSystemProxyEnabled, false)
    }

    func testShutdownKeepsForeignSystemProxyAndDoesNotArmQuitRestore() throws {
        // 退出清理只清与本库目标一致的条目：他方代理不动，且不写「下次启动
        // 恢复」为真（否则下次启动恢复会再次尝试覆盖用户代理）。
        let service = RecordingSystemProxyService(
            configured: false,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "10.0.0.9", port: 9999))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 0, "他方代理在退出后必须保持不变")
        XCTAssertFalse(
            model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey),
            "未清理时不得写「下次启动恢复」为真")
    }

    func testShutdownClearsResidueMatchingPersistedTargetAndArmsQuitRestore() throws {
        // 退出清理清除与本库目标一致的残留（含所有权已丢失的）：清理成功才
        // 写「下次启动恢复」为真，并放下已登记的目标。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 1, "指向本库目标的残留应被清理")
        XCTAssertTrue(model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey))
        XCTAssertNil(model.systemProxyExpectedTarget, "清理成功后应放下已登记目标")
    }

    func testSyncSkipsEntryWhenRemoteTarget() async throws {
        // 远程预览激活后再触发端口同步：入口直接跳过，不发取数请求、
        // 不释放本地条目、不写入本机系统代理。
        let service = RecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        model.controller = machine.controllerAddress
        XCTAssertTrue(model.isRemoteTarget)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)

        XCTAssertTrue(SelectionRouterURLProtocol.recordedRequests().isEmpty, "远程目标下不应发起取数")
        XCTAssertTrue(service.calls.isEmpty, "远程目标下不得改写本机系统代理")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7890), "本地条目不得被释放")
    }

    func testRemotePreviewDuringSyncSkipsWriteAndKeepsLocalEntry() async throws {
        // 取数期间切到远程预览：同步在释放本地条目之前放弃——既不写入，
        // 也不把本地条目释放掉。
        let service = RecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        SelectionRouterURLProtocol.reset { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)

        let syncTask = Task {
            await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        model.controller = machine.controllerAddress
        await syncTask.value

        XCTAssertTrue(service.calls.isEmpty, "取数期间切到远程预览后不得写入本机系统代理")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7890), "本地条目不得被释放")
        XCTAssertTrue(
            model.errorLogs.contains { $0.level == "info" },
            "放弃同步应留有信息级日志")
    }

    func testProxyPortRetryStopsWhenRemotePreviewActivatedMidFetch() async throws {
        // 端口重试取数期间切到远程预览：本地重试不得继续改远程配置（含系统代理同步）。
        let service = RecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))
        SelectionRouterURLProtocol.reset { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)

        try model.startProxyPortRetry(
            model.resolvedProxyPorts().patch,
            attempts: 2,
            interval: 20_000_000)
        try await Task.sleep(nanoseconds: 80_000_000)
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        if let retryTask = model.proxyPortRetryTask {
            await retryTask.value
        }

        XCTAssertTrue(
            SelectionRouterURLProtocol.recorded(method: "PATCH", path: "/configs").isEmpty,
            "切到远程预览后本地重试不得改写配置")
        XCTAssertTrue(service.calls.isEmpty, "切到远程预览后不得写入本机系统代理")
        XCTAssertEqual(model.managedSystemProxy?.ports, Self.allPorts(7890), "本地条目不得被释放")
    }

    func testStopCorePartialMatchClearsWithDedicatedLog() async throws {
        // 部分服务仍是本库条目（其余被 PAC／VPN／他方代理改动）：停核仍执行
        // 选择性清理（Helper 有备份时只动与登记目标一致的服务），并单列一条
        // 部分匹配日志。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890, additionalForeignConfig: true))
        let model = try self.makeModel(systemProxyService: service)
        model.isSystemProxyEnabled = true
        model.rememberSystemProxyTarget(host: "127.0.0.1", ports: Self.allPorts(7890))

        await model.stopCore()

        XCTAssertEqual(
            service.calls,
            [ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled)],
            "部分匹配仍应执行选择性清理")
        XCTAssertEqual(model.isSystemProxyEnabled, false)
        XCTAssertTrue(
            model.errorLogs.contains { $0.level == "info" },
            "部分匹配应留有信息级日志")
    }

    func testShutdownFallsBackToOwnershipWhenTargetUnregistered() throws {
        // 登记目标缺失（旧版本升级上来尚未登记）但内存所有权仍在：按所有权
        // 条目与系统实际比对兜底判定，匹配则清理。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 1, "按所有权兜底匹配时应执行清理")
        XCTAssertTrue(model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey))
    }

    func testShutdownOwnershipFallbackSkippedWhenSystemForeign() throws {
        // 登记目标缺失、内存所有权在但系统已是别的代理：不清理、不误挂恢复。
        let service = RecordingSystemProxyService(
            configured: false,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "10.0.0.9", port: 9999))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: Self.allPorts(7890))

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 0, "系统已是别的代理时不得清理")
        XCTAssertFalse(model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey))
    }

    func testShutdownHelperFallbackForUnregisteredResidue() throws {
        // 纯无登记的历史残留（无登记目标也无内存所有权）但有开启意愿：
        // 沿用 Helper 清理兜底（有备份按服务还原备份登记的配置，无备份清除
        // 全部已启用服务的代理）。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = nil

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 1, "无登记残留按 Helper 选择性清理兜底")
        XCTAssertTrue(model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey))
    }

    func testShutdownWithoutOpenIntentSkipsClear() throws {
        // 无开启意愿（从未开启系统代理）：不清理、不误挂恢复。
        let service = RecordingSystemProxyService(
            configured: true,
            enabled: true,
            snapshot: Self.matchingSnapshot(host: "127.0.0.1", port: 7890))
        let model = try self.makeModel(systemProxyService: service)
        model.hasStartedLocalSession = true
        model.isSystemProxyEnabled = false
        model.managedSystemProxy = nil

        model.shutdownForTermination()

        XCTAssertEqual(service.clearBlockingCallCount, 0, "无开启意愿时不得清理")
        XCTAssertFalse(model.defaults.bool(forKey: model.systemProxyEnabledOnQuitKey))
    }

    private func makeModel(systemProxyService: SystemProxyServicing) throws -> AppViewModel {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let configPath = directories.configDirectoryURL.appendingPathComponent("sample.yaml")
        try Data("mode: rule\n".utf8).write(to: configPath)

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)

        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
            configImportService: ConfigImportService())
        configService.setConfigDirectory(directories.configDirectoryURL)

        let dependencies = AppDependencies(
            processManager: RunningStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
            systemProxyService: systemProxyService,
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(
                logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(
                logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        // 用例可能写系统代理相关的 defaults 键（登记目标／退出恢复标记）：
        // 构造时快照、拆除时恢复（局部捕获，不做类级保存结构）。
        let targetKey = model.systemProxyTargetKey
        let quitKey = model.systemProxyEnabledOnQuitKey
        let ownershipKey = model.systemProxyOwnershipKey
        let savedTarget = UserDefaults.standard.data(forKey: targetKey)
        let savedQuitState = UserDefaults.standard.object(forKey: quitKey) as? Bool
        let savedOwnership = UserDefaults.standard.data(forKey: ownershipKey)
        self.addTeardownBlock {
            SelectionRouterURLProtocol.reset()
            if let savedTarget {
                UserDefaults.standard.set(savedTarget, forKey: targetKey)
            } else {
                UserDefaults.standard.removeObject(forKey: targetKey)
            }
            if let savedQuitState {
                UserDefaults.standard.set(savedQuitState, forKey: quitKey)
            } else {
                UserDefaults.standard.removeObject(forKey: quitKey)
            }
            if let savedOwnership {
                UserDefaults.standard.set(savedOwnership, forKey: ownershipKey)
            } else {
                UserDefaults.standard.removeObject(forKey: ownershipKey)
            }
        }
        return model
    }
}

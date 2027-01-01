import AppKit
import Foundation
import ProxyHelperShared
import XCTest
@testable import ClashBar

/// 上游对照缺陷修复：端口同步不得覆盖用户手动设置的第三方系统代理。
/// 同步只在「本应用持有内存所有权」时进行：先释放自己的旧条目，
/// 再仅当系统当前没有代理时按新端口重新写入。
@MainActor
final class SystemProxyPortSyncOwnershipTests: XCTestCase {
    private struct ApplyCall: Equatable {
        let enabled: Bool
        let host: String
        let ports: SystemProxyPorts
    }

    /// 记录写入的系统代理服务替身：configured＝系统当前是否为本应用登记的目标，
    /// enabled＝系统当前是否有任何代理生效。
    private final class RecordingSystemProxyService: SystemProxyServicing, @unchecked Sendable {
        private let lock = NSLock()
        private var configured: Bool
        private var enabled: Bool
        private var applyCalls: [ApplyCall] = []

        init(configured: Bool, enabled: Bool) {
            self.configured = configured
            self.enabled = enabled
        }

        var calls: [ApplyCall] { self.lock.withLock { self.applyCalls } }

        func readSnapshot() throws -> SystemProxySnapshot { SystemProxySnapshot(configurations: []) }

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

        func installOrUpdateHelper() async throws {}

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

        func clearBlocking(timeout: TimeInterval) -> Bool { true }
    }

    override func tearDown() {
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    func testOwnedSystemProxySyncsToNewPorts() async throws {
        let service = RecordingSystemProxyService(configured: true, enabled: true)
        let model = try self.makeModel(systemProxyService: service)
        let oldPorts = SystemProxyPorts(httpPort: 7890, httpsPort: 7890, socksPort: 7890)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: oldPorts)
        SelectionRouterURLProtocol.reset { _ in
            .success((200, Data("{\"mode\":\"rule\",\"mixed-port\":7891}".utf8)))
        }

        await model.syncSystemProxyPortIfNeeded(shouldSync: true, previousPorts: nil)

        let newPorts = SystemProxyPorts(httpPort: 7891, httpsPort: 7891, socksPort: 7891)
        XCTAssertEqual(
            service.calls,
            [
                ApplyCall(enabled: false, host: "127.0.0.1", ports: .disabled),
                ApplyCall(enabled: true, host: "127.0.0.1", ports: newPorts),
            ])
        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1")
        XCTAssertEqual(model.managedSystemProxy?.ports, newPorts)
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
        let oldPorts = SystemProxyPorts(httpPort: 7890, httpsPort: 7890, socksPort: 7890)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: oldPorts)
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
        let oldPorts = SystemProxyPorts(httpPort: 7890, httpsPort: 7890, socksPort: 7890)
        model.isSystemProxyEnabled = true
        model.managedSystemProxy = (host: "127.0.0.1", ports: oldPorts)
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
        let ports = SystemProxyPorts(httpPort: 7890, httpsPort: 7890, socksPort: 7890)
        XCTAssertEqual(model.managedSystemProxy?.host, "127.0.0.1")
        XCTAssertEqual(model.managedSystemProxy?.ports, ports)
        XCTAssertTrue(model.didCheckSystemProxyConsistencyOnLaunch)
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
        return model
    }
}

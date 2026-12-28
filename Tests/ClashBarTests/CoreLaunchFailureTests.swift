import AppKit
import Foundation
import XCTest
@testable import ClashBar

@MainActor
final class CoreLaunchFailureTests: XCTestCase {
    func testFailedReplacementClearsStaleRunningState() async throws {
        let core = FailureTestCore(status: .stopped)
        let (model, home) = try self.makeModel(core: core)
        defer { try? FileManager.default.removeItem(at: home) }
        model.statusText = "Running"
        model.apiStatus = .healthy
        model.isTunEnabled = true

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .running(pid: 42), previousAPIStatus: .healthy)

        XCTAssertEqual(model.statusText, "Failed")
        XCTAssertEqual(model.apiStatus, .failed)
        XCTAssertEqual(model.runtimeVisualStatus, .failed)
        XCTAssertFalse(model.isRuntimeRunning)
        XCTAssertFalse(model.isTunEnabled)
        XCTAssertNil(model.apiClient)
    }

    func testValidationFailurePreservesOriginalHealthyCore() async throws {
        let core = FailureTestCore(status: .running(pid: 42))
        let (model, home) = try self.makeModel(core: core)
        defer { try? FileManager.default.removeItem(at: home) }
        model.statusText = "Running"
        model.apiStatus = .healthy

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .running(pid: 42), previousAPIStatus: .healthy)

        XCTAssertTrue(core.isRunning)
        XCTAssertEqual(model.runtimeVisualStatus, .runningHealthy)
        XCTAssertEqual(core.stopCount, 0)
    }

    func testOriginalCoreResumesClientAfterInterruptedRestart() async throws {
        let core = FailureTestCore(status: .running(pid: 42))
        let (model, home) = try self.makeModel(core: core)
        defer { try? FileManager.default.removeItem(at: home) }
        model.statusText = "Running"
        model.apiStatus = .healthy
        model.apiClient = nil

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .running(pid: 42), previousAPIStatus: .healthy)

        XCTAssertTrue(core.isRunning)
        XCTAssertNotNil(model.apiClient)
        XCTAssertEqual(model.runtimeVisualStatus, .runningHealthy)
    }

    func testUnreadyReplacementIsStoppedInsteadOfRemainingYellow() async throws {
        let core = FailureTestCore(status: .running(pid: 43))
        let (model, home) = try self.makeModel(core: core)
        defer { try? FileManager.default.removeItem(at: home) }
        model.statusText = "Running"
        model.apiStatus = .degraded

        await model.reconcileCoreAfterFailedLaunch(previousStatus: .running(pid: 42), previousAPIStatus: .healthy)

        XCTAssertFalse(core.isRunning)
        XCTAssertEqual(core.stopCount, 1)
        XCTAssertEqual(model.runtimeVisualStatus, .failed)
        XCTAssertFalse(model.isRuntimeRunning)
        XCTAssertTrue(model.isPrimaryCoreActionEnabled)
    }

    private func makeModel(core: any MihomoControlling) throws -> (AppViewModel, URL) {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: core,
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session, storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil)
        return (model, home)
    }
}

private final class FailureTestCore: MihomoControlling, @unchecked Sendable {
    private let lock = NSLock()
    private var currentStatus: CoreLifecycleStatus
    private var stops = 0
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.lock.withLock { self.currentStatus } }
    var isRunning: Bool {
        if case .running = self.status { return true }
        return false
    }

    var stopCount: Int { self.lock.withLock { self.stops } }

    init(status: CoreLifecycleStatus) {
        self.currentStatus = status
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        throw LocalControllerError.unavailablePort
    }

    func stop() { self.stopSynchronously() }

    private func stopSynchronously() {
        self.lock.withLock {
            self.stops += 1
            self.currentStatus = .stopped
        }
    }

    func stopAsync() async { self.stopSynchronously() }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        false
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.stopSynchronously()
        return try await self.startAsync(
            configPath: configPath,
            workingDirectory: workingDirectory,
            controller: controller)
    }
}

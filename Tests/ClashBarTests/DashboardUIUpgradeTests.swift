import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件K：升级面板界面（POST /upgrade/ui）。按钮触发对应端点；接口失败有状态与日志提示。
@MainActor
final class DashboardUIUpgradeTests: XCTestCase {
    func testUpgradeDashboardUITriggersUpgradeUIEndpoint() async throws {
        let (model, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        UIUpgradeStubURLProtocol.setStatus(204, for: "/upgrade/ui")

        await model.upgradeDashboardUI()

        XCTAssertTrue(
            UIUpgradeStubURLProtocol.recordedRequests.contains { $0.method == "POST" && $0.path == "/upgrade/ui" },
            "升级面板应调用 POST /upgrade/ui")
        guard case .succeeded = model.dashboardUIUpgradeState else {
            return XCTFail("成功响应后状态应为 succeeded，实际 \(model.dashboardUIUpgradeState)")
        }
        let updated = model.tr("log.dashboard_ui_upgrade.updated")
        XCTAssertTrue(model.errorLogs.contains { $0.message == updated }, "成功应以日志反馈")
    }

    func testUpgradeDashboardUIFailureReportsError() async throws {
        let (model, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        UIUpgradeStubURLProtocol.setStatus(500, for: "/upgrade/ui")

        await model.upgradeDashboardUI()

        guard case let .failed(message) = model.dashboardUIUpgradeState else {
            return XCTFail("失败响应后状态应为 failed，实际 \(model.dashboardUIUpgradeState)")
        }
        XCTAssertFalse(message.isEmpty, "失败提示应包含错误详情")
        let failed = model.tr("log.dashboard_ui_upgrade.failed", message)
        XCTAssertTrue(model.errorLogs.contains { $0.message == failed }, "失败应以日志反馈")
    }

    /// 无可用 API 客户端时同样进入失败态（有提示），不悬挂。
    func testUpgradeDashboardUIWithoutClientReportsFailure() async throws {
        let (model, home) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        model.apiClient = nil

        await model.upgradeDashboardUI()

        guard case .failed = model.dashboardUIUpgradeState else {
            return XCTFail("无客户端应报失败，实际 \(model.dashboardUIUpgradeState)")
        }
    }

    // MARK: - Helpers

    private func makeModel() throws -> (AppViewModel, URL) {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()

        UIUpgradeStubURLProtocol.reset()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [UIUpgradeStubURLProtocol.self]
        let session = URLSession(configuration: configuration)

        let dependencies = AppDependencies(
            processManager: DashboardUITestCore(status: .stopped),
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
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return (model, home)
    }
}

private struct StubbedUIRequest: Equatable {
    let method: String
    let path: String
}

private final class UIUpgradeStubURLProtocol: URLProtocol {
    nonisolated(unsafe) private static var requests: [StubbedUIRequest] = []
    nonisolated(unsafe) private static var statusByPath: [String: Int] = [:]
    private static let lock = NSLock()

    static func reset() {
        Self.lock.withLock {
            Self.requests = []
            Self.statusByPath = [:]
        }
    }

    static var recordedRequests: [StubbedUIRequest] {
        Self.lock.withLock { Self.requests }
    }

    static func setStatus(_ status: Int, for path: String) {
        Self.lock.withLock {
            Self.statusByPath[path] = status
        }
    }

    private static func status(for path: String) -> Int {
        Self.lock.withLock { Self.statusByPath[path] ?? 204 }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"
        let path = url.path
        Self.lock.withLock {
            Self.requests.append(StubbedUIRequest(method: method, path: path))
        }
        let status = Self.status(for: path)
        let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Data("{}".data(using: .utf8) ?? Data()))
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class DashboardUITestCore: MihomoControlling, @unchecked Sendable {
    private let currentStatus: CoreLifecycleStatus
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.currentStatus }
    var isRunning: Bool {
        if case .running = self.currentStatus { return true }
        return false
    }

    init(status: CoreLifecycleStatus) {
        self.currentStatus = status
    }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.currentStatus
    }

    func stop() {}

    func stopAsync() async {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.currentStatus
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}

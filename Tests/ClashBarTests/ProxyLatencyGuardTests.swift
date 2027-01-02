import AppKit
import Foundation
import XCTest
@testable import ClashBar

@MainActor
final class ProxyLatencyGuardTests: XCTestCase {
    /// 单节点测速进行期间 apiClient 被重建（远程机器切换或内核重启）——旧客户端的
    /// 测速结果不得写入新目标的延迟显示。
    func testNodeLatencyFromReplacedClientIsDropped() async throws {
        let (model, home, gate) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        gate.responseData = #"{"delay": 123}"#.data(using: .utf8)

        let task = Task { await model.refreshProxyLatency(group: "G", node: "N") }
        try await gate.waitForRequestStart()
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil)
        gate.release()

        _ = await task.value

        XCTAssertNil(model.proxyDelaySamples["N"], "旧客户端的测速结果不应写入重建后的目标")
    }

    /// 组测速进行期间 apiClient 被重建——同样不得回写。
    func testGroupLatencyFromReplacedClientIsDropped() async throws {
        let (model, home, gate) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        gate.responseData = #"{"N": 100}"#.data(using: .utf8)
        let group = ProxyGroup(name: "G", type: "Selector", all: ["N"])

        let task = Task { await model.refreshGroupLatency(group) }
        try await gate.waitForRequestStart()
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil)
        gate.release()

        _ = await task.value

        XCTAssertNil(model.proxyDelaySamples["N"], "旧客户端的组测速结果不应写入重建后的目标")
    }

    /// 正向对照：客户端未被替换时结果照常写入（防守卫拦过头）。
    func testNodeLatencyFromCurrentClientIsApplied() async throws {
        let (model, home, gate) = try self.makeModel()
        defer { try? FileManager.default.removeItem(at: home) }
        gate.responseData = #"{"delay": 123}"#.data(using: .utf8)

        let task = Task { await model.refreshProxyLatency(group: "G", node: "N") }
        try await gate.waitForRequestStart()
        gate.release()

        _ = await task.value

        XCTAssertEqual(model.proxyDelaySamples["N"], [123])
    }

    private func makeModel() throws -> (AppViewModel, URL, LatencyGate) {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()

        let gate = LatencyGate()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [GateURLProtocol.self]
        let session = URLSession(configuration: configuration)
        GateURLProtocol.gate = gate

        let dependencies = AppDependencies(
            processManager: LatencyStubCore(status: .stopped),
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
        return (model, home, gate)
    }
}

/// URLSession 拦截门：首个请求挂起直到测试方放行（期间可在主线程替换 apiClient），
/// 放行后返回 `responseData`；后续请求直接放行（避免正向用例的连带请求挂死）。
private final class GateURLProtocol: URLProtocol {
    nonisolated(unsafe) static var gate: LatencyGate?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let gate = Self.gate, let client = self.client, let url = self.request.url else { return }
        gate.markStarted()
        gate.awaitRelease()
        guard let data = gate.responseData else {
            client.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: data)
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class LatencyGate: @unchecked Sendable {
    private let lock = NSLock()
    private var started = false
    private var released = false
    private let releaseSemaphore = DispatchSemaphore(value: 0)
    private var data: Data?

    var responseData: Data? {
        get { self.lock.withLock { self.data } }
        set { self.lock.withLock { self.data = newValue } }
    }

    var requestStarted: Bool { self.lock.withLock { self.started } }

    func markStarted() {
        self.lock.withLock { self.started = true }
    }

    func release() {
        self.lock.withLock { self.released = true }
        self.releaseSemaphore.signal()
    }

    func awaitRelease() {
        while !self.lock.withLock({ self.released }) {
            if case .timedOut = self.releaseSemaphore.wait(timeout: .now() + 30) { return }
        }
    }

    func waitForRequestStart(timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !self.requestStarted {
            guard Date() < deadline else {
                XCTFail("测速请求未在超时内发起（stub 未收到请求）")
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

private final class LatencyStubCore: MihomoControlling, @unchecked Sendable {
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

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        false
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        self.currentStatus
    }
}

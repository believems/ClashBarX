import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// 件J J3：节点名等动态路径段只能编码一次。修复前把已编码的串赋给 `components.path`，
/// URLComponents 会把其中的 `%` 再编码成 `%25`（内核兼容、不影响功能，但写法错误）。
@MainActor
final class EndpointPathEncodingTests: XCTestCase {
    /// 接口层：含中文与空格的节点名只编码一次。
    func testNodeNameIsEncodedOnceInEndpointURL() async throws {
        let client = MihomoAPIService(
            controller: "127.0.0.1:1",
            secret: nil,
            session: RecordingURLProtocol.makeSession())

        _ = try? await client.request(.groupDelay(
            name: "代理 DNS",
            url: "https://www.gstatic.com/generate_204",
            timeout: 5000))
            as GroupDelayMeasurement

        let url = try XCTUnwrap(RecordingURLProtocol.lastRequestURL)
        XCTAssertEqual(url.path, "/group/代理 DNS/delay")
        XCTAssertFalse(url.absoluteString.contains("%25"), "路径被编码了两次：\(url.absoluteString)")
    }

    /// 节点名里本来就有 `%` 与 `#`：`%` 只编码一次、`#` 不会被当成片段分隔符。
    func testLiteralPercentAndHashInNodeNameAreEncodedOnce() async throws {
        let client = MihomoAPIService(
            controller: "127.0.0.1:1",
            secret: nil,
            session: RecordingURLProtocol.makeSession())

        try await client.requestNoResponse(.switchProxy(name: "50%#节点", target: "DIRECT"))

        let url = try XCTUnwrap(RecordingURLProtocol.lastRequestURL)
        XCTAssertEqual(url.path, "/proxies/50%#节点")
        XCTAssertEqual(url.fragment, nil)
        XCTAssertEqual(
            url.absoluteString.components(separatedBy: "%25").count,
            2,
            "字面 `%` 应恰好编码一次：\(url.absoluteString)")
    }

    /// 界面层：自带 WebUI 目录名只编码一次（「打开 WebUI」落点）。
    func testExternalUINameIsEncodedOnceInControllerUIURL() throws {
        _ = NSApplication.shared
        let model = try Self.makeModel()

        let url = model.makeControllerUIURL(
            "127.0.0.1:1", secret: nil, hasConfiguredExternalUI: true, externalUIName: "面板 界面")

        XCTAssertFalse(url.contains("%25"), "路径被编码了两次：\(url)")
        XCTAssertEqual(URL(string: url)?.path, "/ui/面板 界面")
    }

    private static func makeModel() throws -> AppViewModel {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: EncodingStubCore(status: .stopped),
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
        return AppViewModel(dependencies: dependencies)
    }
}

/// 记录最近一次请求地址并统一返回空 JSON 的拦截桩。
private final class RecordingURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var storedURL: URL?

    static var lastRequestURL: URL? {
        lock.withLock { Self.storedURL }
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RecordingURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        Self.lock.withLock { Self.storedURL = url }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Data("{}".utf8))
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class EncodingStubCore: MihomoControlling, @unchecked Sendable {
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

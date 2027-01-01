import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O I-4：规则／代理订阅更新成功后出口检测路径标注过期（失败不触发）。
/// 单条与批量（规则全量、代理全量）路径经 URLProtocol 桩驱动，不访问真实网络。
@MainActor
final class ExitRegionRouteInvalidationTests: XCTestCase {
    private var directories: WorkingDirectoryManager!
    private let observedDefaultKeys = [
        "clashbar.exitcheck.sites",
        "clashbar.exitcheck.privacy_acknowledged",
    ]
    private nonisolated(unsafe) var savedDefaults: [String: Any?] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        for key in self.observedDefaultKeys {
            self.savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// 每用例独立环境（XCTest 的 setUp 覆写为非隔离，装配在 MainActor 辅助方法内完成）。
    @MainActor
    private func makeEnvironment() throws {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
    }

    override func tearDownWithError() throws {
        for (key, value) in self.savedDefaults {
            if let value {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        try super.tearDownWithError()
    }

    private func makeModel() throws -> AppViewModel {
        try self.makeEnvironment()
        let session = ProviderUpdateStubProtocol.makeSession()
        let dependencies = AppDependencies(
            processManager: MihomoProcessManager(workingDirectoryManager: self.directories),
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
                .appendingPathComponent("core.log")),
            exitCheckSiteStore: ExitCheckSiteStore(
                defaults: UserDefaults(suiteName: "exit-invalidation-\(UUID().uuidString)")!))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        // 失效的可见效果需要已有检测结果与拒绝清单。
        model.exitRegionReport = ExitRegionCheckReport(
            exitInfo: .empty, chatgpt: .unknown, claude: .unknown, gemini: .unknown, checkedAt: Date())
        model.rejectedExitCheckHosts = ["claude.ai"]
        return model
    }

    // MARK: - 单条规则订阅

    func testRuleProviderUpdateSuccessInvalidatesRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(false)
        let model = try self.makeModel()
        await model.updateRuleProvider(name: "R1")
        XCTAssertTrue(model.exitRegionRouteStale, "规则订阅更新成功应置「建议重新检测」")
        XCTAssertTrue(model.rejectedExitCheckHosts.isEmpty, "拒绝清单应随之清空")
    }

    func testRuleProviderUpdateFailureDoesNotInvalidateRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(true)
        let model = try self.makeModel()
        await model.updateRuleProvider(name: "R1")
        XCTAssertFalse(model.exitRegionRouteStale, "更新失败不得置过期提示")
        XCTAssertEqual(model.rejectedExitCheckHosts, ["claude.ai"], "拒绝清单应保持")
    }

    // MARK: - 单条代理订阅

    func testProxyProviderUpdateSuccessInvalidatesRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(false)
        let model = try self.makeModel()
        await model.updateProxyProvider(name: "P1")
        XCTAssertTrue(model.exitRegionRouteStale, "代理订阅更新成功应置「建议重新检测」")
    }

    func testProxyProviderUpdateFailureDoesNotInvalidateRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(true)
        let model = try self.makeModel()
        await model.updateProxyProvider(name: "P1")
        XCTAssertFalse(model.exitRegionRouteStale, "更新失败不得置过期提示")
    }

    // MARK: - 批量规则订阅

    func testBatchRuleRefreshSuccessInvalidatesRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(false)
        let model = try self.makeModel()
        await model.refreshRuleProviders()
        XCTAssertTrue(model.exitRegionRouteStale, "批量规则更新有成功项应置过期提示")
    }

    func testBatchRuleRefreshAllFailedDoesNotInvalidateRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(true)
        let model = try self.makeModel()
        await model.refreshRuleProviders()
        XCTAssertFalse(model.exitRegionRouteStale, "全部失败不得置过期提示")
    }

    // MARK: - 批量中途取消（P3）

    /// 批量刷新中途取消：已完成部分有成功项同样触发失效。
    func testBatchRefreshCancelledMidwayWithPartialSuccessInvalidates() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(false)
        ProviderUpdateStubProtocol.putDelayNanoseconds.set(80_000_000)
        ProviderUpdateStubProtocol.putCount.set(0)
        ProviderUpdateStubProtocol.putSuccessCount.set(0)
        let model = try self.makeModel()

        model.enqueueProviderRefresh(trigger: .start)
        // 等首个 provider 更新真正成功（done≥1、failed=0），再取消批量——
        // 取消后剩余名称走 checkpoint 提前退出，已完成成功项仍触发失效。
        try await self.waitForPutSuccess(atLeast: 1)
        model.cancelProviderRefresh(reason: "superseded")
        await self.waitFor { model.exitRegionRouteStale }

        XCTAssertTrue(model.exitRegionRouteStale, "批量中途取消时已完成成功项应触发失效")
        XCTAssertLessThan(ProviderUpdateStubProtocol.putSuccessCount.get, 6, "批量应在完成全部前取消（走 checkpoint 提前退出）")
    }

    private func waitFor(_ condition: @MainActor () -> Bool, timeout: TimeInterval = 5) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    private func waitForPutSuccess(atLeast: Int) async throws {
        let deadline = Date().addingTimeInterval(5)
        while ProviderUpdateStubProtocol.putSuccessCount.get < atLeast, Date() < deadline {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    // MARK: - 批量代理订阅

    func testBatchProxyRefreshSuccessInvalidatesRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(false)
        let model = try self.makeModel()
        model.proxyProvidersDetail = [
            "P1": ProviderDetail(
                name: "P1", vehicleType: "HTTP", testUrl: nil, timeout: nil,
                updatedAt: nil, ruleCount: nil, subscriptionInfo: nil, proxies: nil),
        ]
        await model.refreshAllProxyProviders()
        XCTAssertTrue(model.exitRegionRouteStale, "批量代理更新有成功项应置过期提示")
    }

    func testBatchProxyRefreshAllFailedDoesNotInvalidateRoute() async throws {
        ProviderUpdateStubProtocol.shouldFailUpdates.set(true)
        let model = try self.makeModel()
        model.proxyProvidersDetail = [
            "P1": ProviderDetail(
                name: "P1", vehicleType: "HTTP", testUrl: nil, timeout: nil,
                updatedAt: nil, ruleCount: nil, subscriptionInfo: nil, proxies: nil),
        ]
        await model.refreshAllProxyProviders()
        XCTAssertFalse(model.exitRegionRouteStale, "全部失败不得置过期提示")
    }
}

// MARK: - 替身

/// 桩配置盒（URLProtocol 回调在会话队列执行，用锁保护）。
private final class StubBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ value: T) {
        self.value = value
    }

    var get: T {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.value
    }

    func set(_ value: T) {
        self.lock.lock()
        self.value = value
        self.lock.unlock()
    }
}

/// provider 端点桩：PUT 订阅更新按配置成败；GET 摘要／列表返回最小可解码载荷。
private final class ProviderUpdateStubProtocol: URLProtocol {
    static let shouldFailUpdates = StubBox<Bool>(false)
    static let putDelayNanoseconds = StubBox<UInt64>(0)
    static let putCount = StubBox<Int>(0)
    static let putSuccessCount = StubBox<Int>(0)

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ProviderUpdateStubProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"

        if method == "PUT", url.path.contains("/providers/") {
            Self.putCount.set(Self.putCount.get + 1)
            let delay = Self.putDelayNanoseconds.get
            if delay > 0 {
                Thread.sleep(forTimeInterval: Double(delay) / 1_000_000_000)
            }
            let shouldFail = Self.shouldFailUpdates.get
            if !shouldFail {
                Self.putSuccessCount.set(Self.putSuccessCount.get + 1)
            }
            self.respond(status: shouldFail ? 500 : 204, body: Data())
            return
        }
        switch url.path {
        case "/providers/rules":
            self.respond(
                status: 200,
                body: Data(
                    #"{"providers":{"R1":{"name":"R1","vehicleType":"HTTP"},"R2":{"name":"R2","vehicleType":"HTTP"},"R3":{"name":"R3","vehicleType":"HTTP"},"R4":{"name":"R4","vehicleType":"HTTP"},"R5":{"name":"R5","vehicleType":"HTTP"},"R6":{"name":"R6","vehicleType":"HTTP"}}}"#
                        .utf8))
        case "/providers/proxies":
            self.respond(status: 200, body: Data(#"{"providers":{}}"#.utf8))
        case "/proxies":
            self.respond(status: 200, body: Data(#"{"proxies":{}}"#.utf8))
        case "/rules":
            self.respond(status: 200, body: Data(#"{"rules":[]}"#.utf8))
        default:
            self.respond(status: 200, body: Data(#"{}"#.utf8))
        }
    }

    private func respond(status: Int, body: Data) {
        let response = HTTPURLResponse(
            url: self.request.url ?? URL(string: "http://127.0.0.1:1")!,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"])!
        self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !body.isEmpty {
            self.client?.urlProtocol(self, didLoad: body)
        }
        self.client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

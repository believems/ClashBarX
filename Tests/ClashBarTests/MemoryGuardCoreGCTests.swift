import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件H：内存守护先触发内核垃圾回收（PUT /debug/gc）。
/// debug 日志级别超限时先发 GC；GC 不可用或本轮已试过仍超限 → 原阶梯重启；非 debug 不发 GC。
/// 请求经 URLProtocol 桩记录，重启路径以守护重启日志（app.memoryguard.restarted）为观察点。
@MainActor
final class MemoryGuardCoreGCTests: XCTestCase {
    private let thresholdBytes: Int64 = 500 * 1_048_576
    private let overBytes: Int64 = 600 * 1_048_576
    private let belowBytes: Int64 = 100 * 1_048_576

    /// @AppStorage 落在 UserDefaults.standard：测试不得写入用户默认偏好——
    /// 用例前记原值、tearDown 恢复（不存在的 key 移除）。
    private let observedDefaultKeys = ["clashbar.memoryguard.thresholdmb"]
    private nonisolated(unsafe) var savedDefaults: [String: Any?] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        for key in self.observedDefaultKeys {
            self.savedDefaults[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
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

    private var gcRequests: [StubbedRequest] {
        GCStubURLProtocol.recordedRequests.filter { $0.path == "/debug/gc" }
    }

    // MARK: - debug 级别先 GC

    func testDebugLevelOverThresholdAttemptsCoreGCBeforeRestart() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)

        let requested = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(requested, "debug 级别超限应先调用 /debug/gc")
        XCTAssertTrue(self.gcRequests.allSatisfy { $0.method == "PUT" })
        XCTAssertFalse(self.hasRestartLog(model), "GC 成功后不应走阶梯重启")
    }

    func testCoreGCFailureFallsBackToLadderRestart() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)

        let restarted = await self.waitUntil { self.hasRestartLog(model) }
        XCTAssertTrue(restarted, "GC 接口不可用应回落到原阶梯重启")
        XCTAssertFalse(self.gcRequests.isEmpty, "回落前应已尝试过 /debug/gc")
    }

    // MARK: - 非 debug 直接走原流程

    func testNonDebugLevelSkipsCoreGC() async throws {
        let (model, home) = try self.makeModel(logLevel: "info", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)

        let restarted = await self.waitUntil { self.hasRestartLog(model) }
        XCTAssertTrue(restarted, "非 debug 级别应直接走原阶梯重启")
        XCTAssertTrue(self.gcRequests.isEmpty, "非 debug 级别不应调用 /debug/gc")
    }

    // MARK: - 同一轮超限事件只 GC 一次

    func testCoreGCIsNotRetriedWithinSameOverloadEpisode() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let firstGC = await self.waitUntil { self.gcRequests.count == 1 }
        XCTAssertTrue(firstGC)

        // 跳过 600s 冷却（真时钟无法跨越），模拟 GC 后内存仍超限的第二轮判定。
        model.memoryGuardEngine?.state.cooldownUntil = 0
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)

        let restarted = await self.waitUntil { self.hasRestartLog(model) }
        XCTAssertTrue(restarted, "GC 后仍超限应走阶梯重启")
        XCTAssertEqual(self.gcRequests.count, 1, "同一轮超限事件内不应重复调用 /debug/gc")
    }

    // MARK: - 内存回稳后 GC 尝试位复位

    func testCoreGCCooldownResetsAfterMemoryRecovers() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let firstGC = await self.waitUntil { self.gcRequests.count == 1 }
        XCTAssertTrue(firstGC)

        // GC 生效、内存回稳 → 复位；下一轮超限事件可再次先 GC。
        model.ingestMemorySample(self.belowBytes)
        model.memoryGuardEngine?.state.cooldownUntil = 0
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)

        let secondGC = await self.waitUntil { self.gcRequests.count == 2 }
        XCTAssertTrue(secondGC, "回稳后的新一轮超限应再次先触发 GC")
        XCTAssertFalse(self.hasRestartLog(model), "两轮 GC 均成功，不应重启")
    }

    // MARK: - 件H 接入验收：远程数据、异步复核与拦截不计数

    /// 远程目标（预览／纯远程）的数据不得触发本地重启，也不得进入本地引擎。
    func testRemoteTargetSamplesDoNotTriggerLocalRestartOrGC() throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }
        model.isRemoteOnly = true

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples * 3)

        XCTAssertEqual(self.gcRequests.count, 0, "远程数据不得触发本地 GC")
        XCTAssertFalse(self.hasRestartLog(model), "远程数据不得触发本地重启")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0)
        XCTAssertEqual(model.memoryGuardEngine?.state.garbageCollectionAttempted, false)
    }

    /// GC 请求返回前后守护被关闭：不重启、不计数、不误报已重启。
    func testGuardDisabledDuringGCRequestSkipsRestart() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        model.memoryGuardThresholdMB = 0

        let gcAttempted = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(gcAttempted)
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertFalse(self.hasRestartLog(model), "守护已关（开关复核不过）不得重启")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0, "拦截路径不计数")
    }

    /// GC 请求返回前后引擎被重建（阈值变更）：不重启、不计数。
    func testEngineRebuiltDuringGCRequestSkipsRestart() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        model.memoryGuardEngine = MemoryGuardEngine(thresholdBytes: 1024 * 1_048_576)

        let gcAttempted = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(gcAttempted)
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertFalse(self.hasRestartLog(model), "阈值已变（引擎重建）不得重启旧判定")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0)
    }

    /// GC 请求期间内存已回落：不重启（最新内存样本复核不过）。
    func testMemoryRecoveredDuringGCRequestSkipsRestart() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }

        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        model.memory = MemorySnapshot(inuse: self.belowBytes)

        let gcAttempted = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(gcAttempted)
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertFalse(self.hasRestartLog(model), "内存已回落不得重启")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0)
    }

    /// 被升级事务拦截的重启不消耗重启次数、不提前熔断、不误报已重启。
    func testTransactionInterceptionDoesNotConsumeRestartCountOrTrip() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }
        model.coreTransactionWriteLockHeld = true

        // 反复超限：GC 尝试与重启需求都被拦截——不计数、不熔断、不误报。
        for _ in 0..<4 {
            self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        }

        let sawDemands = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(sawDemands)
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertFalse(self.hasRestartLog(model), "被事务拦截不得误报已重启")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0, "被拦截不消耗重启次数")
        XCTAssertEqual(model.memoryGuardEngine?.state.tripped, false, "被拦截不提前熔断")
    }

    // MARK: - Helpers

    private func makeModel(logLevel: String, gcStatus: Int) throws -> (AppViewModel, URL) {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()

        GCStubURLProtocol.reset()
        GCStubURLProtocol.setStatus(gcStatus, for: "/debug/gc")

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [GCStubURLProtocol.self]
        let session = URLSession(configuration: configuration)

        let dependencies = AppDependencies(
            processManager: MemoryGCTestCore(status: .stopped),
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
        model.settingsLogLevel = logLevel
        model.memoryGuardThresholdMB = Int(self.thresholdBytes / 1_048_576)
        model.memoryGuardEngine = MemoryGuardEngine(thresholdBytes: self.thresholdBytes)
        return (model, home)
    }

    /// 直接喂超阈样本构造决策（不走 startMemoryGuardIfNeeded，避免拉起 memory 流）。
    /// 与生产 memory WS 流一致：先更新最新内存样本，再喂守护（件H 复核用）。
    private func feedOverThresholdSamples(_ model: AppViewModel, count: Int) {
        model.memory = MemorySnapshot(inuse: self.overBytes)
        for _ in 0..<count {
            model.ingestMemorySample(self.overBytes)
        }
    }

    private func hasRestartLog(_ model: AppViewModel) -> Bool {
        let expected = model.tr("app.memoryguard.restarted", model.memoryGuardThresholdMB)
        return model.errorLogs.contains { $0.message == expected }
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 5,
        _ condition: () -> Bool) async -> Bool
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return condition()
    }
}

private struct StubbedRequest: Equatable {
    let method: String
    let path: String
}

private final class GCStubURLProtocol: URLProtocol {
    private nonisolated(unsafe) static var requests: [StubbedRequest] = []
    private nonisolated(unsafe) static var statusByPath: [String: Int] = [:]
    private static let lock = NSLock()

    static func reset() {
        self.lock.withLock {
            Self.requests = []
            Self.statusByPath = [:]
        }
    }

    static var recordedRequests: [StubbedRequest] {
        lock.withLock { Self.requests }
    }

    static func setStatus(_ status: Int, for path: String) {
        self.lock.withLock {
            Self.statusByPath[path] = status
        }
    }

    private static func status(for path: String) -> Int {
        self.lock.withLock { Self.statusByPath[path] ?? 204 }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client = self.client, let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"
        let path = url.path
        Self.lock.withLock {
            Self.requests.append(StubbedRequest(method: method, path: path))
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

private final class MemoryGCTestCore: MihomoControlling, @unchecked Sendable {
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

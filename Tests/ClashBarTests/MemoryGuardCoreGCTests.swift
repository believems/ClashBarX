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
    /// 评审 M3：restartCore 链会经 resolveSelectedConfigPath——legacy 迁移分支会
    /// 永久删除 clashbar.config.selected，写入的 filename 与 last-good 键一并观察。
    private let observedDefaultKeys = [
        "clashbar.memoryguard.thresholdmb",
        "clashbar.config.selected",
        "clashbar.config.selected.filename",
        "clashbar.last.success.config.path",
    ]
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

    // MARK: - 评审 I1：单一在途控制与拦截去抖复位

    /// GC 在途期间去抖再次通过：并发的重启决策与 GC 失败回退只消耗一次计数、
    /// 只重启一次（在途标志＋冷却复核）。
    func testConcurrentRestartDecisionsDuringSlowGCCollapseIntoOne() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }
        GCStubURLProtocol.beginHoldingRequests()

        // 第一组去抖通过 → GC 请求挂起（任务 A 在途）。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let gcSent = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(gcSent, "GC 请求已发出（挂起中）")

        // GC 仍在途时第二组去抖通过 → 新的重启决策任务 B 先行执行。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let restarted = await self.waitUntil { self.restartLogCount(model) == 1 }
        XCTAssertTrue(restarted, "决策任务 B 应完成一次实际重启（含计数）")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 1)

        // 释放挂起的 GC → 任务 A 的 GC 失败回退：在途／冷却复核将其挡下。
        GCStubURLProtocol.releaseHeldRequests()
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertEqual(
            model.memoryGuardEngine?.state.consecutiveRestarts, 1, "GC 失败回退不重复消耗计数")
        XCTAssertEqual(self.restartLogCount(model), 1, "只重启一次（不重复误报已重启）")
    }

    /// 评审 M1：并发决策的去重直接驱动在途分支——任务 B 的重启链在就绪握手期间
    /// 在途标志保持（测试环境重建的客户端不经注入桩，握手真实超时约 10 秒，恰好
    /// 拉长 B 的在途窗口）；先放任务 A 的失败 GC 回退（被在途标志挡下，不是冷却），
    /// 等 B 的握手超时收尾后清在途；全程只重启一次。
    func testConcurrentRestartDecisionBlockedByInFlightFlagDuringRestartHandshake() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 500)
        defer { try? FileManager.default.removeItem(at: home) }
        // 选中配置：内存守护的重启链（restartCore → launchCore）走到就绪握手。
        let directories = WorkingDirectoryManager(homeDirectory: home)
        model.configService.setConfigDirectory(directories.configDirectoryURL)
        let config = directories.configDirectoryURL.appendingPathComponent("plain.yaml")
        try Data("""
        mixed-port: 7890
        rules:
        - MATCH,DIRECT
        """.utf8).write(to: config, options: .atomic)
        _ = model.configService.reloadConfigs()
        model.configService.selectConfig(config)

        // 挂起桩内请求：A 的 GC 停在协议桩内。
        GCStubURLProtocol.beginHoldingRequests()

        // 第一组去抖通过 → 任务 A：GC 请求发出（挂起中）。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let gcSent = await self.waitUntil { !self.gcRequests.isEmpty }
        XCTAssertTrue(gcSent, "任务 A 的 GC 请求已发出（挂起中）")

        // 第二组去抖通过 → 任务 B：实际重启（计次、日志）后进入重启链的握手等待，
        // 在途标志保持 true（重启日志与置位同段完成，日志可见即在途）。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let restartLogged = await self.waitUntil {
            self.restartLogCount(model) == 1 && model.memoryGuardRestartInFlight
        }
        XCTAssertTrue(restartLogged, "决策任务 B 已置在途并进入重启链")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 1)

        // 先放 A 的 GC（500 失败）→ A 的回退决策被在途标志挡下（非冷却）。
        GCStubURLProtocol.releaseHeldRequests(matching: "/debug/gc")
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(self.restartLogCount(model), 1, "GC 失败回退被在途标志挡下（不重复重启）")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 1, "在途挡下不消耗计数")

        // B 的握手超时收尾（约 10 秒）后清在途；全程只重启一次。
        let inFlightCleared = await self.waitUntil(timeout: 30) { !model.memoryGuardRestartInFlight }
        XCTAssertTrue(inFlightCleared, "B 的重启链收尾后清在途")
        XCTAssertEqual(self.restartLogCount(model), 1, "全程只重启一次（不重复误报已重启）")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 1)
    }

    /// 拦截期间连续样本只产生一个决策任务：被拦截的决策复位去抖，后续样本需
    /// 重新积累去抖才会再决策（不再每个样本都空转一个任务）。
    func testInterceptionResetsDebounceToThrottleDecisionTasks() async throws {
        let (model, home) = try self.makeModel(logLevel: "debug", gcStatus: 204)
        defer { try? FileManager.default.removeItem(at: home) }

        // 先消耗掉本轮 GC 尝试位（GC 成功），后续超限判定走 .restart 需求。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let gcDone = await self.waitUntil { self.gcRequests.count == 1 }
        XCTAssertTrue(gcDone)
        model.coreTransactionWriteLockHeld = true

        // 拦截期间：第一组去抖通过产生一个决策任务（被拦截后复位去抖）。
        self.feedOverThresholdSamples(model, count: MemoryGuardEngine.debounceSamples)
        let debounced = await self.waitUntil {
            model.memoryGuardEngine?.state.overThresholdStreak == 0
        }
        XCTAssertTrue(debounced, "被拦截的决策任务应复位去抖")
        // 再喂两个超限样本：去抖不足（未积累到 5），不产生新的决策任务。
        self.feedOverThresholdSamples(model, count: 2)
        XCTAssertEqual(
            model.memoryGuardEngine?.state.overThresholdStreak,
            2,
            "拦截期间连续样本不再逐个产生决策任务（无复位时会持续 ≥ 去抖门限）")
        XCTAssertEqual(model.memoryGuardEngine?.state.consecutiveRestarts, 0, "拦截不计数")
        XCTAssertFalse(self.hasRestartLog(model), "拦截期间不重启、不误报")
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

    private func restartLogCount(_ model: AppViewModel) -> Int {
        let expected = model.tr("app.memoryguard.restarted", model.memoryGuardThresholdMB)
        return model.errorLogs.filter { $0.message == expected }.count
    }

    @MainActor
    private func waitUntil(
        timeout: TimeInterval = 30,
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
    private nonisolated(unsafe) static var isHoldingRequests = false
    private nonisolated(unsafe) static var heldProtocols: [GCStubURLProtocol] = []
    private static let lock = NSLock()

    static func reset() {
        self.lock.withLock {
            Self.requests = []
            Self.statusByPath = [:]
            Self.isHoldingRequests = false
            Self.heldProtocols = []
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

    // swiftlint:disable:next static_over_final_class
    override class func canInit(with request: URLRequest) -> Bool { true }
    // swiftlint:disable:next static_over_final_class
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = self.request.url else { return }
        let method = self.request.httpMethod ?? "GET"
        let path = url.path
        Self.lock.withLock {
            Self.requests.append(StubbedRequest(method: method, path: path))
        }
        if Self.isHoldingRequests {
            // 评审 I1 用例：挂起请求（记录已入账），待测试释放后再响应。
            Self.lock.withLock { Self.heldProtocols.append(self) }
            return
        }
        self.respond(to: url)
    }

    /// 挂起到达的请求（释放后统一响应）。
    static func beginHoldingRequests() {
        self.lock.withLock {
            Self.isHoldingRequests = true
            Self.heldProtocols = []
        }
    }

    /// 释放挂起的请求并逐一响应。
    static func releaseHeldRequests() {
        var held: [GCStubURLProtocol] = []
        self.lock.withLock {
            Self.isHoldingRequests = false
            held = Self.heldProtocols
            Self.heldProtocols = []
        }
        for instance in held {
            if let url = instance.request.url {
                instance.respond(to: url)
            }
        }
    }

    /// 评审 M1：只释放指定路径的挂起请求（其余继续挂起，isHoldingRequests 保持）——
    /// 用例按「先放 A 的 GC、再放 B 的握手」的顺序驱动在途分支。
    static func releaseHeldRequests(matching path: String) {
        var held: [GCStubURLProtocol] = []
        self.lock.withLock {
            held = Self.heldProtocols
            Self.heldProtocols = []
        }
        var kept: [GCStubURLProtocol] = []
        for instance in held {
            if instance.request.url?.path == path {
                if let url = instance.request.url {
                    instance.respond(to: url)
                }
            } else {
                kept.append(instance)
            }
        }
        if !kept.isEmpty {
            self.lock.withLock {
                Self.heldProtocols = kept
            }
        }
    }

    private func respond(to url: URL) {
        guard let client = self.client else { return }
        let status = Self.status(for: url.path)
        let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocol(self, didLoad: Self.body(for: url.path))
        client.urlProtocolDidFinishLoading(self)
    }

    /// 路径应答体：/version 需可解码的版本信息（就绪握手用），其余空 JSON。
    private static func body(for path: String) -> Data {
        path == "/version"
            ? Data(#"{"version":"v1.19.34"}"#.utf8)
            : Data("{}".utf8)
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

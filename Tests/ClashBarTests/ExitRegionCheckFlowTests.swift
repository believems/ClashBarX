import AppKit
import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件O O3/O4/O1 的编排闭环：隐私未确认不发请求、配置变化后对外请求数为零、
/// 判「已拒绝」的站点不再重复请求（经短时日志订阅的真实关联回填驱动）。
/// 网络与日志流全部经替身驱动；defaults 涉及键在 setUp 记录、tearDown 恢复。
@MainActor
final class ExitRegionCheckFlowTests: XCTestCase {
    private var directories: WorkingDirectoryManager!
    private var fetcher: FlowScriptedFetcher!
    private var logStream: OnDemandExitLogStream!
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
        self.fetcher = FlowScriptedFetcher()
        self.logStream = OnDemandExitLogStream()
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

    private func waitFor(
        _ condition: @MainActor () -> Bool,
        timeout: TimeInterval = 30) async
    {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    private func makeModel(store: ExitCheckSiteStore) -> AppViewModel {
        let session = URLSession(configuration: .ephemeral)
        let fetcher: FlowScriptedFetcher = self.fetcher
        let logStream: OnDemandExitLogStream = self.logStream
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
            exitRegionFetcherFactory: { _ in fetcher },
            exitCheckSiteProber: FlowStubSiteProber(),
            exitCheckSiteStore: store)
        let model = AppViewModel(dependencies: dependencies)
        model.settingsMixedPort = "7890"
        model.exitRegionLogTailerOverride = {
            ExitRegionLogTailer(makeStream: { logStream }, timeout: 60)
        }
        return model
    }

    private func suiteDefaults() -> UserDefaults {
        UserDefaults(suiteName: "exit-check-flow-\(UUID().uuidString)")!
    }

    private func routeSuccessIP() {
        self.fetcher.route(
            host: "ip-api.com",
            body: Data(#"{"status":"success","query":"203.0.113.7","countryCode":"US"}"#.utf8))
    }

    /// 把「指定主机请求时投递一条匹配行」接到取数替身上（行恰落在该请求时间窗内）。
    private func bindLogLine(host: String, line: String) {
        let logStream: OnDemandExitLogStream = self.logStream
        self.fetcher.onHostFetch = { fetchedHost in
            guard fetchedHost == host else { return }
            await logStream.enqueueLine(line)
        }
    }

    // MARK: - O3 隐私确认

    /// 隐私未确认：点击只弹说明，一个请求都不发；确认后才发请求并记录确认标记。
    func testPrivacyPromptBlocksRequestsUntilConfirmed() async throws {
        try self.makeEnvironment()
        self.routeSuccessIP()
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.addSite(urlString: "https://echo.test/ip")
        let model = self.makeModel(store: store)

        model.requestExitRegionCheck()

        XCTAssertTrue(model.isExitRegionPrivacySheetVisible)
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(self.fetcher.requestedHosts.count, 0, "隐私未确认不得发起任何检测请求")
        XCTAssertNil(model.exitRegionReport)
        XCTAssertFalse(model.isExitRegionChecking)

        // 说明弹层列出将要查询的域名（内置＋自定义）。
        let domains = model.exitRegionPrivacyPromptDomains
        XCTAssertTrue(domains.contains("ip-api.com"))
        XCTAssertTrue(domains.contains("echo.test"))
        XCTAssertTrue(domains.contains("claude.ai"))

        model.confirmExitRegionPrivacyAndRunCheck()
        await self.waitFor { model.exitRegionReport != nil && !model.isExitRegionChecking }

        XCTAssertNotNil(model.exitRegionReport)
        XCTAssertTrue(store.isPrivacyAcknowledged)
        XCTAssertGreaterThan(self.fetcher.requestedHosts.count, 0)
        XCTAssertFalse(model.isExitRegionPrivacySheetVisible)
    }

    /// 确认后再次点击不再弹说明（确认只发生一次）。
    func testPrivacyPromptNotShownAfterAcknowledgement() async throws {
        try self.makeEnvironment()
        self.routeSuccessIP()
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)

        model.requestExitRegionCheck()
        XCTAssertFalse(model.isExitRegionPrivacySheetVisible)
        await self.waitFor { model.exitRegionReport != nil && !model.isExitRegionChecking }
        XCTAssertNotNil(model.exitRegionReport)
    }

    // MARK: - O4 不自动重查

    /// 配置变化后：不发起任何后台请求（对外请求数为零），只显示「建议重新检测」提示。
    func testConfigChangeAfterCheckSendsNoRequests() async throws {
        try self.makeEnvironment()
        self.routeSuccessIP()
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)

        model.requestExitRegionCheck()
        await self.waitFor { model.exitRegionReport != nil && !model.isExitRegionChecking }
        let requestCount = self.fetcher.requestedHosts.count
        XCTAssertGreaterThan(requestCount, 0)

        // 生产路径的配置提交／选择会话变化都汇入该失效钩子（件O O4）。
        model.noteExitRegionRouteInvalidation()
        try? await Task.sleep(nanoseconds: 400_000_000)

        XCTAssertEqual(self.fetcher.requestedHosts.count, requestCount, "配置变化后对外请求数必须为零")
        XCTAssertTrue(model.exitRegionRouteStale, "应显示「配置已变化，建议重新检测」提示")
        XCTAssertEqual(model.exitRegionReport?.exitInfo.ip, "203.0.113.7")

        // 再次点击（用户主动）：stale 提示清除，重新检测。
        model.requestExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking && self.fetcher.requestedHosts.count > requestCount }
        XCTAssertFalse(model.exitRegionRouteStale)
    }

    // MARK: - O1 被拒绝不再请求

    /// 检测期间经短时日志订阅命中「claude.ai 走 REJECT」：归「已拒绝」并入跳过清单；
    /// 再次检测该主机零请求、标注仍为「已拒绝」。
    func testRejectedSiteIsNotRequestedAgain() async throws {
        try self.makeEnvironment()
        self.routeSuccessIP()
        self.fetcher.fail(host: "claude.ai")
        self.bindLogLine(
            host: "claude.ai",
            line: "[TCP] 127.0.0.1:51000 --> claude.ai:443 match Domain(claude.ai) using REJECT")
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)

        model.requestExitRegionCheck()
        await self.waitFor { model.exitRegionReport != nil && !model.isExitRegionChecking }

        XCTAssertEqual(model.exitRegionReport?.routePaths["claude.ai"], .rejected)
        XCTAssertTrue(model.rejectedExitCheckHosts.contains("claude.ai"))
        XCTAssertEqual(self.fetcher.requestedHosts.filter { $0 == "claude.ai" }.count, 1)

        model.requestExitRegionCheck()
        await self.waitFor {
            self.fetcher.requestedHosts.filter { $0 == "ip-api.com" }.count == 2 && !model.isExitRegionChecking
        }

        XCTAssertEqual(
            self.fetcher.requestedHosts.filter { $0 == "claude.ai" }.count, 1,
            "已拒绝站点再次检测时不得重复请求")
        XCTAssertEqual(model.exitRegionReport?.routePaths["claude.ai"], .rejected)
        let claudeRecord = model.exitRegionReport?.requestRecords.first { $0.host == "claude.ai" }
        XCTAssertNil(claudeRecord?.startedAt, "跳过站点应登记为未发起请求")
    }

    // MARK: - I-2 无订阅通道

    /// 日志订阅不可用：已请求站点归「未知」、跳过站点归「已拒绝」，与正常路径统一。
    func testTailerUnavailableResolvesUnknownWithoutGuessing() async throws {
        try self.makeEnvironment()
        self.routeSuccessIP()
        self.fetcher.fail(host: "claude.ai")
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)
        model.exitRegionLogTailerOverride = nil
        model.rejectedExitCheckHosts = ["claude.ai"]

        model.requestExitRegionCheck()
        await self.waitFor { model.exitRegionReport != nil && !model.isExitRegionChecking }

        XCTAssertEqual(model.exitRegionReport?.routePaths["chatgpt.com"], .unknown, "已请求但无匹配行必须归「未知」")
        XCTAssertEqual(model.exitRegionReport?.routePaths["claude.ai"], .rejected, "跳过站点归「已拒绝」")
    }

    // MARK: - M5 检测可中断

    /// 检测中取消：状态复位、短时订阅被停、上一次报告保留并提示「检测已停止」。
    func testCancelDuringCheckResetsStateAndKeepsLastReport() async throws {
        try self.makeEnvironment()
        self.fetcher.holdNanoseconds = 3_000_000_000
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)
        let tailerBox = TailerBox()
        let logStream: OnDemandExitLogStream = self.logStream
        model.exitRegionLogTailerOverride = {
            let tailer = ExitRegionLogTailer(makeStream: { logStream }, timeout: 60)
            tailerBox.set(tailer)
            return tailer
        }
        let previousReport = ExitRegionCheckReport(
            exitInfo: ExitRegionCheckReport.ExitInfo(ip: "198.51.100.9"),
            chatgpt: .available(region: "US"),
            claude: .unknown,
            gemini: .unknown,
            checkedAt: Date(timeIntervalSince1970: 123))
        model.exitRegionReport = previousReport

        model.requestExitRegionCheck()
        // 同步置位后 isExitRegionChecking 不再蕴含任务体已开跑，等任务体进度信号。
        await self.waitFor { tailerBox.value?.isRunning ?? false }
        XCTAssertTrue(tailerBox.value?.isRunning ?? false, "检测中短时订阅应在运行")

        model.cancelExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking }

        XCTAssertNil(model.exitRegionCheckTask, "取消后任务句柄应复位")
        XCTAssertFalse(tailerBox.value?.isRunning ?? true, "取消后短时订阅必须被停")
        XCTAssertEqual(model.exitRegionReport?.checkedAt, previousReport.checkedAt, "取消后保留上一次报告")
        XCTAssertEqual(model.exitRegionReport?.exitInfo.ip, "198.51.100.9")
        XCTAssertEqual(model.exitRegionNotice, model.tr("ui.exit_region.stopped"))
        XCTAssertEqual(model.exitRegionReport?.customSiteResults, previousReport.customSiteResults)
    }

    /// P4：早退分支（无本地端口）同样复位任务句柄与「检测中」标记。
    /// 走真实入口（requestExitRegionCheck）：入口同步置位后，早退分支必须收尾
    /// 复位，否则按钮永久卡「停止」、入口再入被置位永久拦截（回归即检测功能卡死）。
    func testEarlyExitClearsCheckTaskHandle() async throws {
        try self.makeEnvironment()
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)
        model.mixedPort = 0
        model.settingsMixedPort = ""

        model.requestExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking }

        XCTAssertNil(model.exitRegionCheckTask, "早退分支应清理任务句柄")
        XCTAssertFalse(model.isExitRegionChecking, "早退分支必须复位「检测中」标记")
        XCTAssertEqual(model.exitRegionReport?.chatgpt, .unknown, "无端口分支整项归未知")
        XCTAssertTrue(model.exitRegionReport?.requestRecords.isEmpty ?? false, "无端口分支不发请求")
        XCTAssertEqual(model.exitRegionNotice, model.tr("ui.exit_region.no_port"))
    }

    /// 早退分支（远程目标）：同样复位任务句柄与「检测中」标记。
    func testEarlyExitOnRemoteTargetResetsCheckingState() async throws {
        try self.makeEnvironment()
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)
        let machine = RemoteMachine(name: "remote-test", host: "203.0.113.9")
        model.remoteMachineStore.addMachine(machine)
        model.remoteMachineStore.activeTargetID = machine.id
        XCTAssertTrue(model.isRemoteTarget)

        model.requestExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking }

        XCTAssertNil(model.exitRegionCheckTask, "远程目标早退分支应清理任务句柄")
        XCTAssertFalse(model.isExitRegionChecking, "远程目标早退分支必须复位「检测中」标记")
    }

    /// P7：检测开始清「建议重新检测」提示、中途停止时恢复。
    func testCancelRestoresStaleHint() async throws {
        try self.makeEnvironment()
        self.fetcher.holdNanoseconds = 3_000_000_000
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)
        let logStream: OnDemandExitLogStream = self.logStream
        model.exitRegionLogTailerOverride = {
            ExitRegionLogTailer(makeStream: { logStream }, timeout: 60)
        }
        model.exitRegionReport = ExitRegionCheckReport(
            exitInfo: .empty, chatgpt: .unknown, claude: .unknown, gemini: .unknown, checkedAt: Date())

        model.noteExitRegionRouteInvalidation()
        XCTAssertTrue(model.exitRegionRouteStale)

        model.requestExitRegionCheck()
        // 同步置位后 isExitRegionChecking 不再蕴含任务体已开跑，等任务体进度信号。
        await self.waitFor { !model.exitRegionRouteStale }
        XCTAssertFalse(model.exitRegionRouteStale, "检测开始清提示")

        model.cancelExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking }
        XCTAssertTrue(model.exitRegionRouteStale, "中途停止应恢复「建议重新检测」提示")
    }

    /// 重要1：检测进行中再次点击不得清掉运行中的活句柄，停止仍然有效。
    /// 回归形态：`.run` 分支的合并 guard 在再入时清掉活句柄，停止按钮失效。
    func testSecondClickDuringCheckKeepsLiveHandleAndStopWorks() async throws {
        try self.makeEnvironment()
        self.fetcher.holdNanoseconds = 8_000_000_000
        let store = ExitCheckSiteStore(defaults: self.suiteDefaults())
        store.acknowledgePrivacy()
        let model = self.makeModel(store: store)

        model.requestExitRegionCheck()
        // 入口同步置位：点击返回时（无 await 间隙）检测态已生效。
        XCTAssertTrue(model.isExitRegionChecking, "点击→置位之间不得有 await 间隙")
        XCTAssertNotNil(model.exitRegionCheckTask)

        // 再入点击（按钮此时已是「停止」；程序化再入模拟双击竞态）。
        model.requestExitRegionCheck()
        XCTAssertTrue(model.isExitRegionChecking, "再入点击不得打断运行中的检测")
        XCTAssertNotNil(model.exitRegionCheckTask, "再入点击不得清掉运行中的活句柄")

        model.cancelExitRegionCheck()
        await self.waitFor { !model.isExitRegionChecking }
        XCTAssertEqual(model.exitRegionNotice, model.tr("ui.exit_region.stopped"), "停止按钮仍然有效")
    }
}

// MARK: - 替身

/// 站点探测器桩：恒「失败」（本套用例不驱动自定义站点探测路径）。
private struct FlowStubSiteProber: ExitCheckSiteProbing {
    func probe(
        _ request: ExitCheckSiteRequest,
        duringTunnel: @escaping @Sendable (TunnelProbeEvidence) async -> Void) async -> ExitCheckSiteProbeOutcome
    {
        ExitCheckSiteProbeOutcome(kind: .failed, body: nil, sourcePort: nil)
    }
}

private final class FlowScriptedFetcher: ExitRegionFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [String: Data] = [:]
    private var failures: Set<String> = []
    private var requested: [String] = []
    /// 指定主机请求时的回调（驱动日志行按需投递），锁外调用。
    var onHostFetch: (@Sendable (String) async -> Void)?
    /// 每次请求的驻留时长（M5 取消验证用；取消经 Task.sleep 传播为 CancellationError）。
    var holdNanoseconds: UInt64 = 0

    func route(host: String, body: Data) {
        self.lock.lock()
        self.responses[host] = body
        self.lock.unlock()
    }

    func fail(host: String) {
        self.lock.lock()
        _ = self.failures.insert(host)
        self.lock.unlock()
    }

    var requestedHosts: [String] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.requested
    }

    func fetch(_ request: URLRequest, redirectLimit: Int) async throws -> ExitRegionFetchResponse {
        guard let host = request.url?.host else { throw URLError(.badURL) }
        let (shouldFail, body): (Bool, Data?) = self.lock.withLock {
            self.requested.append(host)
            return (self.failures.contains(host), self.responses[host])
        }
        if self.holdNanoseconds > 0 {
            try await Task.sleep(nanoseconds: self.holdNanoseconds)
        }
        if let onHostFetch {
            await onHostFetch(host)
        }
        if shouldFail { throw URLError(.notConnectedToInternet) }
        guard let body else { throw URLError(.notConnectedToInternet) }
        return ExitRegionFetchResponse(
            statusCode: 200,
            body: body,
            finalURL: URL(string: "https://\(host)/")!)
    }
}

/// 按需日志流：平时轮询等行；测试在指定主机请求发起时投递一条匹配行（盖接收时刻戳，
/// 恰落在该请求的时间窗内）。取消以 CancellationError 收尾，无悬挂等待。
@MainActor
private final class OnDemandExitLogStream: ExitRegionLogStreaming {
    private var queued: [URLSessionWebSocketTask.Message] = []
    private(set) var didResume = false
    private(set) var didCancel = false

    func resume() {
        self.didResume = true
    }

    func cancel() {
        self.didCancel = true
    }

    func enqueueLine(_ payload: String) {
        let encoded = (try? JSONEncoder().encode(payload)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        self.queued.append(.string("{\"type\":\"info\",\"payload\":\(encoded)}"))
    }

    func receive() async throws -> URLSessionWebSocketTask.Message {
        while !Task.isCancelled {
            if !self.queued.isEmpty {
                return self.queued.removeFirst()
            }
            try await Task.sleep(nanoseconds: 2_000_000)
        }
        throw CancellationError()
    }
}

/// 流程测试中持有短时订阅实例的盒子。
private final class TailerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: ExitRegionLogTailer?

    var value: ExitRegionLogTailer? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.stored
    }

    func set(_ tailer: ExitRegionLogTailer) {
        self.lock.lock()
        self.stored = tailer
        self.lock.unlock()
    }
}

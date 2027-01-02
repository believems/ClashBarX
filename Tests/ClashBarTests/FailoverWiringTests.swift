import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件F：快照监视与清理执行的模型级接线——令牌去重、首采样建基线、会话重建、
/// 开关控制、A→B→A 防误杀、load-balance 现算现清、强制入口不受开关控制。
@MainActor
final class FailoverWiringTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    /// 关闭普通组清理开关（argument domain 显式置 false，确定性且不写用户偏好）。
    private func makeModelWithSwitchDisabled() throws -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.proxy.switch.close_connections"] = false
        defaults.setVolatileDomain(arguments, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        return try self.makeModel()
    }

    /// 开启普通组清理开关（volatile argument domain 注入，teardown 恢复）。
    private func makeModelWithSwitchEnabled() throws -> AppViewModel {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.proxy.switch.close_connections"] = true
        defaults.setVolatileDomain(arguments, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
        return try self.makeModel()
    }

    private func makeModel() throws -> AppViewModel {
        let (model, home, _) = try SelectionTestSupport.makeModel()
        self.home = home
        model.stopFailoverMonitor()
        return model
    }

    private func group(
        _ name: String, type: String, now: String?, all: [String], history: [Int]? = nil) -> ProxyGroup
    {
        ProxyGroup(name: name, type: type, now: now, all: all, fixed: nil, delayHistory: history ?? [])
    }

    private func node(_ name: String, history: [Int]) -> ProxyGroup {
        ProxyGroup(name: name, type: "Shadowsocks", now: nil, all: [], delayHistory: history)
    }

    private func consume(_ model: AppViewModel, _ groups: [ProxyGroup]) {
        let token = model.nextProxyGroupsFetchToken()
        model.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: groups.map { ($0.name, $0) })),
            fetchToken: token)
    }

    private func consume(_ model: AppViewModel, _ groups: [ProxyGroup], token: Int) {
        model.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: groups.map { ($0.name, $0) })),
            fetchToken: token)
    }

    private func awaitFailoverCleanupIdle(_ model: AppViewModel, timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if model.failoverCleanupTask == nil { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("清理任务未在超时内结束")
    }

    private func deletedConnectionIDs() -> [String] {
        SelectionRouterURLProtocol.recordedRequests()
            .filter { $0.method == "DELETE" && $0.path.hasPrefix("/connections/") }
            .map { String($0.path.dropFirst("/connections/".count)) }
    }

    private func connectionsFetchedCount() -> Int {
        SelectionRouterURLProtocol.recorded(method: "GET", path: "/connections").count
    }

    /// 有状态连接表：DELETE 后移除，模拟真实内核（补扫不再看到已关闭连接）。
    final class LiveConnectionsBox: @unchecked Sendable {
        private let lock = NSLock()
        private var routes: [(id: String, chains: [String])]

        init(routes: [(id: String, chains: [String])]) {
            self.routes = routes
        }

        func json() -> Data {
            self.lock.lock()
            defer { self.lock.unlock() }
            return SelectionTestSupport.connectionsJSON(
                self.routes.map { route in
                    (
                        id: route.id,
                        chains: route.chains,
                        sourcePort: nil,
                        host: nil,
                        destinationPort: nil,
                        inboundName: nil,
                        type: nil)
                })
        }

        func remove(id: String) {
            self.lock.lock()
            self.routes.removeAll { $0.id == id }
            self.lock.unlock()
        }
    }

    /// 应答表：GET /connections（有状态）、DELETE /connections/{id}、GET /proxies/{G}。
    private func routeRouter(
        live: LiveConnectionsBox,
        groupDetailNow: @escaping @Sendable () -> String?)
        -> @Sendable (URLRequest) -> Result<(Int, Data), SelectionRouterURLProtocol.RouterError>
    {
        { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            let decodedPath = path.removingPercentEncoding ?? path
            if method == "GET", path == "/connections" {
                return .success((200, live.json()))
            }
            if method == "DELETE", decodedPath.hasPrefix("/connections/") {
                let id = String(decodedPath.dropFirst("/connections/".count))
                live.remove(id: id)
                return .success((204, Data()))
            }
            if method == "GET", decodedPath.hasPrefix("/proxies/") {
                let name = String(decodedPath.dropFirst("/proxies/".count))
                let now = groupDetailNow()
                return .success((200, SelectionTestSupport.bareGroupJSON(
                    name: name, type: "Fallback", now: now, all: [])))
            }
            return .failure(.badServer)
        }
    }

    // MARK: - 换选清理触发

    /// fallback 换选：清理仍挂旧选择上的连接，不动新路径连接。
    func testFallbackSwitchClosesOldPathConnections() async throws {
        let live = LiveConnectionsBox(routes: [
            ("conn-old", ["nodeA", "FB"]),
            ("conn-new", ["nodeB", "FB"]),
        ])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])

        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-old"])
    }

    /// A→B→A：清理前重查当前选项，组已切回旧值则放过（不误杀）。
    func testSwitchBackToOldSelectionSkipsCleanup() async throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "FB"])])
        // /proxies/{G} 详情恒答 nodeA（已切回）：候选在关前复核失败。
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeA" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])

        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertTrue(self.deletedConnectionIDs().isEmpty, "组已切回旧选择时不应关闭任何连接")
    }

    /// url-test 纯延迟变化（旧节点活着）不触发清理。
    func testURLTestPureLatencyChangeSkipsCleanup() async throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "UT"])])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [
            self.group("UT", type: "URLTest", now: "nodeA", all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [120]),
        ])
        self.consume(model, [
            self.group("UT", type: "URLTest", now: "nodeB", all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [120, 240]),
        ])

        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.connectionsFetchedCount(), 0, "纯延迟变化不应取连接表")
        XCTAssertTrue(self.deletedConnectionIDs().isEmpty)
    }

    /// url-test 旧节点本代失效（最新样本 0）触发清理。
    func testURLTestDeadOldNodeClosesOldPathConnections() async throws {
        let live = LiveConnectionsBox(routes: [
            ("conn-old", ["nodeA", "UT"]),
            ("conn-new", ["nodeB", "UT"]),
        ])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [
            self.group("UT", type: "URLTest", now: "nodeA", all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [120]),
        ])
        self.consume(model, [
            self.group("UT", type: "URLTest", now: "nodeB", all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [120, 0]),
        ])

        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-old"])
    }

    /// load-balance 无单一 now：取路由后按最新健康基线现算，关闭失效成员上的连接。
    func testLoadBalanceClosesDeadMemberConnections() async throws {
        let live = LiveConnectionsBox(routes: [
            ("conn-a", ["nodeA", "LB"]),
            ("conn-b", ["nodeB", "LB"]),
        ])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { nil }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [
            self.group("LB", type: "LoadBalance", now: nil, all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [100]),
        ])
        self.consume(model, [
            self.group("LB", type: "LoadBalance", now: nil, all: ["nodeA", "nodeB"]),
            self.node("nodeA", history: [100, 0]),
        ])

        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-a"])
    }

    // MARK: - 前提与复位

    /// 第一次采样只建基线，不算切换。
    func testFirstSampleBuildsBaselineOnly() throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "FB"])])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        XCTAssertNil(model.failoverCleanupTask)
        XCTAssertEqual(self.connectionsFetchedCount(), 0)
    }

    /// 会话切换（切机/重启/重载）重建基线：切换后的第一次采样不算换选。
    func testSessionChangeRebuildsBaseline() async throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "FB"])])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        model.noteProxySelectionSessionChanged()
        XCTAssertNil(model.failoverBaseline, "会话切换应重建 F 基线")

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.connectionsFetchedCount(), 0, "重建基线后的第一次采样不算切换")
        XCTAssertTrue(self.deletedConnectionIDs().isEmpty)
    }

    /// 同令牌重投（延迟 provider 补全）与令牌回退都不重复消费。
    func testSameTokenReplayConsumedOnce() async throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "FB"])])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchEnabled()

        let token = model.nextProxyGroupsFetchToken()
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])], token: token)
        // 同令牌重投（now 已变化）：不消费。
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])], token: token)
        // 令牌回退：不消费。
        self.consume(
            model,
            [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])],
            token: token - 1)
        XCTAssertNil(model.failoverCleanupTask)
        XCTAssertEqual(self.connectionsFetchedCount(), 0)

        // 新令牌：正常消费并清理。
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-old"])
    }

    /// 评审 S2：开关关闭期间发生的换选不作数——打开开关后的第一次采样只重建基线，
    /// 不产生清理候选；之后的真实换选才清理。
    func testSwitchTurnedOnRebuildsBaselineWithoutCleanup() async throws {
        let live = LiveConnectionsBox(routes: [("conn-oldB", ["nodeB", "FB"])])
        let nowBox = SelectionTestSupport.GroupSelectionState(groups: [("FB", "Fallback", "nodeA", [])])
        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            if method == "GET", path == "/connections" {
                return .success((200, live.json()))
            }
            if method == "DELETE", path.hasPrefix("/connections/") {
                let id = String(path.dropFirst("/connections/".count))
                live.remove(id: id)
                return .success((204, Data()))
            }
            if method == "GET", path.hasPrefix("/proxies/") {
                return .success((200, SelectionTestSupport.bareGroupJSON(
                    name: "FB", type: "Fallback", now: nowBox.now(for: "FB"), all: [])))
            }
            return .failure(.badServer)
        }
        let model = try self.makeModelWithSwitchDisabled()

        // 关闭期间：基线停在 nodeA，随后内核换选到 nodeB（不判定）。
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        XCTAssertNil(model.failoverCleanupTask, "开关关闭期间不判定")

        // 打开开关（argument domain 动态切换，volatile 恢复）。
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.proxy.switch.close_connections"] = true
        defaults.setVolatileDomain(arguments, forName: domain)
        defer { defaults.setVolatileDomain(previous, forName: domain) }

        // 开关后的第一次采样（now 仍是 nodeB）：只重建基线，不算切换。
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        XCTAssertNil(model.failoverCleanupTask)
        XCTAssertEqual(self.connectionsFetchedCount(), 0)
        XCTAssertTrue(self.deletedConnectionIDs().isEmpty)

        // 之后的真实换选（nodeB → nodeA）才清理旧路径连接。
        nowBox.setNow("nodeA", for: "FB")
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        try await self.awaitFailoverCleanupIdle(model)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-oldB"])
    }

    /// 评审 S2：监视启停跟随开关与运行状态（开关关闭或内核未运行则停止）。
    func testMonitorStateFollowsSwitchAndRuntime() throws {
        // 开关开启且本地运行：启动。
        let enabled = try self.makeModelWithSwitchEnabled()
        enabled.updateFailoverMonitorState()
        XCTAssertNotNil(enabled.failoverMonitorTask)

        // 开关关闭：停止。
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.proxy.switch.close_connections"] = false
        defaults.setVolatileDomain(arguments, forName: domain)
        defer { defaults.setVolatileDomain(previous, forName: domain) }
        enabled.updateFailoverMonitorState()
        XCTAssertNil(enabled.failoverMonitorTask)

        // 开关开启但内核未运行：不启动（第三段此前未注入开关，断言命中的
        // 是「开关关闭」前提而非「内核未运行」——修正为显式开启开关）。
        var argumentsEnabled = arguments
        argumentsEnabled["clashbar.proxy.switch.close_connections"] = true
        defaults.setVolatileDomain(argumentsEnabled, forName: domain)
        let (idle, idleHome, _) = try SelectionTestSupport.makeModel(core: FailoverIdleTestCore())
        self.home = idleHome
        idle.updateFailoverMonitorState()
        XCTAssertNil(idle.failoverMonitorTask, "内核未运行不应启动监视")
    }

    /// 普通组清理开关关闭：监视不取数、不判定、不清理。
    func testSwitchDisabledSkipsEverything() throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["nodeA", "FB"])])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeB" }))
        let model = try self.makeModelWithSwitchDisabled()

        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeA", all: ["nodeA", "nodeB"])])
        self.consume(model, [self.group("FB", type: "Fallback", now: "nodeB", all: ["nodeA", "nodeB"])])
        XCTAssertNil(model.failoverCleanupTask)
        XCTAssertEqual(self.connectionsFetchedCount(), 0)
        XCTAssertTrue(self.deletedConnectionIDs().isEmpty)
    }

    // MARK: - 监视节拍

    /// 快照停更时由监视任务补取；快照新鲜时不补取。
    func testMonitorTickRefreshesStaleSnapshot() async throws {
        SelectionRouterURLProtocol.reset { request in
            if request.httpMethod == "GET", request.url?.path == "/proxies" {
                return .success((200, SelectionTestSupport.proxiesJSON([])))
            }
            return .failure(.badServer)
        }
        let model = try self.makeModelWithSwitchEnabled()
        model.stopFailoverMonitor()

        // 新鲜快照：不补取。
        model.failoverLastSnapshotAt = Date()
        await model.failoverMonitorTick()
        XCTAssertTrue(SelectionRouterURLProtocol.recorded(method: "GET", path: "/proxies").isEmpty)

        // 停更（面板关闭、轮询暂停）：补取。
        model.failoverLastSnapshotAt = Date().addingTimeInterval(-30)
        await model.failoverMonitorTick()
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "GET", path: "/proxies").count, 1)
    }

    /// 开关关闭：监视节拍不取数（判定恒为空，面板打开时 L1 链路照常）。
    func testMonitorTickSkipsWhenSwitchDisabled() async throws {
        SelectionRouterURLProtocol.reset { request in
            if request.httpMethod == "GET", request.url?.path == "/proxies" {
                return .success((200, SelectionTestSupport.proxiesJSON([])))
            }
            return .failure(.badServer)
        }
        let model = try self.makeModelWithSwitchDisabled()
        model.stopFailoverMonitor()

        model.failoverLastSnapshotAt = Date().addingTimeInterval(-30)
        await model.failoverMonitorTick()
        XCTAssertTrue(
            SelectionRouterURLProtocol.recorded(method: "GET", path: "/proxies").isEmpty,
            "开关关闭时监视节拍不应取数")
    }

    // MARK: - 强制清理入口（不受开关控制）

    /// 锁定范围强制清理：开关关闭仍执行；重载前保存旧路径与连接 ID。
    func testForcedCleanupBypassesSwitchAndPreparesScopes() async throws {
        let live = LiveConnectionsBox(routes: [
            ("conn-old", ["nodeA", "FB"]),
            ("conn-new", ["nodeB", "FB"]),
        ])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { "nodeA" }))
        // 开关保持关闭。
        let model = try self.makeModelWithSwitchDisabled()

        // 重载前保存：FB 当前选择 nodeA，挂在该路径上的连接 ID。
        let scopes = await model.prepareForcedCleanupScopes(groups: ["FB"])
        XCTAssertEqual(scopes.count, 1)
        XCTAssertEqual(scopes.first?.group, "FB")
        XCTAssertEqual(scopes.first?.revokedSelection, "nodeA")
        XCTAssertEqual(scopes.first?.savedConnectionIDs, ["conn-old"])

        // 强制清理不受普通开关控制。
        await model.performForcedFailoverCleanup(scopes)
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-old"], "强制清理不应触碰新路径连接")
    }

    /// 强制清理：组在重载后消失时，保存过 ID 的连接按「被撤销节点仍在链上」兜底核对。
    func testForcedCleanupAfterGroupRemovalUsesSavedIDs() async throws {
        // FB 的连接仍挂 nodeA（组已从链上消失：chains 不含 FB）。
        let live = LiveConnectionsBox(routes: [
            ("conn-orphan", ["nodeA", "GOOGLE"]),
            ("conn-rerouted", ["nodeB", "GOOGLE"]),
        ])
        SelectionRouterURLProtocol.reset(self.routeRouter(live: live, groupDetailNow: { nil }))
        let model = try self.makeModelWithSwitchDisabled()

        let scope = FailoverForcedCleanupScope(
            group: "FB", revokedSelection: "nodeA", savedConnectionIDs: ["conn-orphan"])
        // 无组快照（重载后基线已重建、proxyGroups 为空）：组视作消失。
        await model.performForcedFailoverCleanup([scope])
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-orphan"])
    }

    // MARK: - 用户切换的既有行为（清理并发关闭与补扫复用）

    /// switchProxy 确认后按开关补关旧路径连接（守护改选复用同一方法）。
    func testSwitchProxyClosesOldPathConnectionsWhenEnabled() async throws {
        let live = LiveConnectionsBox(routes: [("conn-old", ["日本", "GOOGLE"])])
        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            if method == "PUT", path.hasPrefix("/proxies/") {
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                let group: (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) =
                    ("GOOGLE", "Selector", "美国", ["美国", "日本"], nil, nil)
                return .success((200, SelectionTestSupport.proxiesJSON([group])))
            }
            if method == "GET", path == "/connections" {
                return .success((200, live.json()))
            }
            if method == "DELETE", path.hasPrefix("/connections/") {
                let id = String(path.dropFirst("/connections/".count))
                live.remove(id: id)
                return .success((204, Data()))
            }
            if method == "GET", path == "/configs" {
                return .success((200, Data(#"{"mode": "rule"}"#.data(using: .utf8)!)))
            }
            return .failure(.badServer)
        }
        let model = try self.makeModelWithSwitchEnabled()

        await model.switchProxy(group: "GOOGLE", target: "美国")
        XCTAssertEqual(self.deletedConnectionIDs(), ["conn-old"])
    }
}

/// 内核未运行的替身（isRuntimeRunning＝false）。
private final class FailoverIdleTestCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .stopped }
    var isRunning: Bool { false }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}
    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }

    func stop() {}
    func stopAsync() async {}
    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool { false }
    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }
}

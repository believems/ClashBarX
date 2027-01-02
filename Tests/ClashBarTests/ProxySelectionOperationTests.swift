import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L1：统一选择写入口（可抛错、可读回）与账本记账规则（模型级）。
@MainActor
final class ProxySelectionOperationTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        SelectionRouterURLProtocol.reset()
        super.tearDown()
    }

    /// 应答表：GET /proxies 返回 groups；PUT /proxies/{G} 返回 204。
    private func route(
        groups: [(name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?)],
        putError: SelectionRouterURLProtocol
            .RouterError? = nil)
        -> @Sendable (URLRequest) -> Result<(Int, Data), SelectionRouterURLProtocol.RouterError>
    {
        { request in
            let path = request.url?.path ?? ""
            let method = request.httpMethod ?? "GET"
            if method == "PUT", path.hasPrefix("/proxies/") {
                if let putError {
                    return .failure(putError)
                }
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                return .success((200, SelectionTestSupport.proxiesJSON(groups)))
            }
            if method == "GET", path.hasPrefix("/proxies/") {
                return .success((200, Data("{}".utf8)))
            }
            if method == "GET", path == "/configs" {
                return .success((200, Data(#"{"mode": "rule"}"#.data(using: .utf8)!)))
            }
            return .failure(.badServer)
        }
    }

    private func google(now: String)
    -> (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) {
        ("GOOGLE", "Selector", now, ["美国", "日本"], nil, nil)
    }

    private func makeModel() throws -> (AppViewModel, URL, String) {
        try SelectionTestSupport.makeModel()
    }

    // MARK: - 确认与记账

    /// 应用内选择（user）：读回证实后记 user。
    func testUserSelectionConfirmedRecordsUser() async throws {
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "美国")]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)

        let result = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
        XCTAssertEqual(result, .confirmed)

        let records = model.manualSelectionStore.records(configID: configID)
        XCTAssertEqual(records["GOOGLE"]?.target, "美国")
        XCTAssertEqual(records["GOOGLE"]?.origin, .user)
        // 基线尚未建立时核心操作不建基线（首次快照规则接管，下一次快照不会误判本地写入）。
        // 基线已存在时推进该组的 now，防误判——见 testBaselineUpdatedAfterSelection。
        // 在途收束。
        XCTAssertFalse(model.manualSelectionStore.isInFlight(
            configID: configID, group: "GOOGLE", sessionGeneration: model.proxySelectionSessionGeneration))
    }

    /// 超时只在同代新鲜读回证实后才记成功。
    func testTimeoutVerifiedByFreshReadBackCountsAsSuccess() async throws {
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "美国")], putError: .timeout))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)

        let result = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
        XCTAssertEqual(result, .confirmed)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "美国")
    }

    /// 超时且读回未证实：抛错、保留原意图（不记账）、在途收束。
    func testTimeoutWithoutReadBackThrowsAndKeepsIntent() async throws {
        // PUT 超时，读回 now 仍是旧值 → 不算成功。
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "日本")], putError: .timeout))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)

        do {
            _ = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
            XCTFail("超时且读回未证实应抛错")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .timedOut)
        }
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"])
        XCTAssertFalse(model.manualSelectionStore.isInFlight(
            configID: configID, group: "GOOGLE", sessionGeneration: model.proxySelectionSessionGeneration))
    }

    /// PUT 被接受但内核保留其他选择（diverged）：不记切换、保留原意图。
    func testDivergedKeepsOriginalIntent() async throws {
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "日本")]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)

        let result = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
        XCTAssertEqual(result, .diverged(actual: "日本"))
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["GOOGLE"])
    }

    /// isCoreUpgradeInFlight 为真时返回忙，不静默丢弃。
    func testBusyWhenCoreUpgradeInFlight() async throws {
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "日本")]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        model.coreUpgradeState = .running

        do {
            _ = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
            XCTFail("升级进行中应返回忙")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .busy)
        }
        // 忙路径没有下发任何请求。
        XCTAssertTrue(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/GOOGLE").isEmpty)
    }

    /// 升级写事务在途时：事务凭证匹配的恢复改选放行（写入成功、不记账），
    /// 普通入口、令牌不匹配的凭证与非恢复 origin（即便凭证匹配）均被忙拒绝
    /// （评审 I2：事务旁路只服务恢复语义，不可自我授权普通写入）。
    func testTransactionAuthorityPermitsRecoverySelectionDuringUpgrade() async throws {
        // PUT 被接受后读回 now＝美国（与下发目标一致）。
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "美国")]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        model.coreUpgradeState = .running

        // 普通入口（无凭证）仍被拦。
        do {
            _ = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user)
            XCTFail("升级进行中普通入口应返回忙")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .busy)
        }
        // 凭证与当前在途事务不一致：同样拒绝。
        let staleAuthority = CoreTransactionAuthorityStore().begin()
        do {
            _ = try await model.performProxySelection(
                group: "GOOGLE", target: "美国", origin: .recovery, transactionAuthority: staleAuthority)
            XCTFail("凭证与在途事务不符应返回忙")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .busy)
        }

        // 凭证匹配但 origin 不是恢复（评审 I2）：即便凭证有效也拒绝。
        let authority = CoreTransactionAuthorityStore().begin()
        model.coreTransactionAuthorityStore.replaceForTesting(authority)
        do {
            _ = try await model.performProxySelection(
                group: "GOOGLE", target: "美国", origin: .user, transactionAuthority: authority)
            XCTFail("凭证匹配但非恢复 origin 应返回忙")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .busy)
        }

        // 凭证匹配且 origin 为恢复：事务内恢复能写入（同代读回确认、不写账本）。
        let result = try await model.performProxySelection(
            group: "GOOGLE", target: "美国", origin: .recovery, transactionAuthority: authority)
        XCTAssertEqual(result, .confirmed)
        XCTAssertEqual(
            SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/GOOGLE").count,
            1,
            "事务内恢复经统一入口下发了一次改选")
        XCTAssertNil(
            model.manualSelectionStore.records(configID: configID)["GOOGLE"],
            "恢复操作不新建手选记录")
    }

    /// 恢复操作：不新建 user、也不把既有 user 改成 auto。
    func testRecoveryOriginDoesNotCreateOrDowngradeRecords() async throws {
        let aiGroup: (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) =
            ("国外AI", "Selector", "日本AI", ["美国AI", "日本AI"], nil, nil)
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "美国"), aiGroup]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        // 既有 user 记录（目标不同于恢复写入值）。
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "日本",
            origin: .user,
            inferred: false)

        let result = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .recovery)
        XCTAssertEqual(result, .confirmed)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "日本")
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.origin, .user)

        // 无既有记录时恢复操作也不新建 user。
        let result2 = try await model.performProxySelection(group: "国外AI", target: "日本AI", origin: .recovery)
        XCTAssertEqual(result2, .confirmed)
        XCTAssertNil(model.manualSelectionStore.records(configID: configID)["国外AI"])
    }

    /// 守护改选（auto）不覆盖既有 user。
    func testAutoOriginDoesNotOverwriteUserRecord() async throws {
        SelectionRouterURLProtocol.reset(self.route(groups: [self.google(now: "美国")]))
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "日本",
            origin: .user,
            inferred: false)

        _ = try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .auto)
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.target, "日本")
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.origin, .user)
    }

    /// 同组在途：第二次请求被拒绝。
    func testSecondInFlightRequestRejected() async throws {
        let gate = SelectionGate()
        let googleGroup: (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) =
            ("GOOGLE", "Selector", "美国", ["美国", "日本"], nil, nil)
        SelectionRouterURLProtocol.reset { request in
            if request.httpMethod == "PUT" {
                gate.markStarted()
                gate.awaitRelease()
                return .success((204, Data()))
            }
            return .success((200, SelectionTestSupport.proxiesJSON([googleGroup])))
        }
        let (model, home, _) = try self.makeModel()
        self.home = home

        let first = Task { try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user) }
        try await gate.waitForRequestStart()
        do {
            _ = try await model.performProxySelection(group: "GOOGLE", target: "日本", origin: .auto)
            XCTFail("同组在途应拒绝第二个请求")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .inFlight)
        }
        gate.release()
        _ = try await first.value
    }

    /// 读回期间控制器/客户端已换：结果不明，抛错并保留原意图。
    func testStaleControllerOnReadBackThrows() async throws {
        let gate = SelectionGate()
        SelectionRouterURLProtocol.reset { request in
            if request.httpMethod == "PUT" {
                return .success((204, Data()))
            }
            if request.url?.path == "/proxies" {
                // GET /proxies（读回）挂起，期间测试方替换 apiClient。
                gate.markStarted()
                gate.awaitRelease()
            }
            return .success((200, SelectionTestSupport.proxiesJSON([])))
        }
        let (model, home, _) = try self.makeModel()
        self.home = home

        let task = Task { try await model.performProxySelection(group: "GOOGLE", target: "美国", origin: .user) }
        try await gate.waitForRequestStart()
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil)
        gate.release()
        do {
            _ = try await task.value
            XCTFail("读回期间目标已换应抛错")
        } catch let error as ProxySelectionError {
            XCTAssertEqual(error, .staleController)
        }
    }

    /// verifyProcessRoute（进程事务恢复 GLOBAL）经统一写入口：恢复不新建 user、不改既有记录。
    func testVerifyProcessRouteUsesRecoveryOrigin() async throws {
        // 有状态应答：PUT 恢复后 GLOBAL 的 now 变为恢复值。
        let state = GlobalStateBox(globalNow: "node-b")
        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            if method == "PUT", path.hasPrefix("/proxies/GLOBAL") {
                state.setGlobalNow("node-a")
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                let group: (name: String, type: String, now: String?, all: [String], fixed: String?, history: [Int]?) =
                    ("GLOBAL", "Selector", state.globalNow(), ["node-a", "node-b", "GOOGLE"], nil, nil)
                return .success((200, SelectionTestSupport.proxiesJSON([group])))
            }
            if method == "GET", path == "/configs" {
                return .success((200, Data(#"{"mode": "rule"}"#.data(using: .utf8)!)))
            }
            return .failure(.badServer)
        }
        let (model, home, _) = try self.makeModel()
        self.home = home
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GLOBAL",
            target: "node-a",
            origin: .user,
            inferred: false)

        let route = ProcessRoute(mode: .string("rule"), global: "node-a", members: ["node-a", "node-b", "GOOGLE"])
        try await model.verifyProcessRoute(route)

        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/GLOBAL").count, 1)
        // 恢复操作没有新建或改写 GLOBAL 的 user 记录。
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GLOBAL"]?.target, "node-a")
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GLOBAL"]?.origin, .user)
    }
}

/// 单请求闸：首个挂起请求等待放行（用于并发与代次交错的时序控制）。
final class SelectionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var started = false
    private var released = false
    private let semaphore = DispatchSemaphore(value: 0)

    var requestStarted: Bool {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.started
    }

    func markStarted() {
        self.lock.lock()
        self.started = true
        self.lock.unlock()
    }

    func release() {
        self.lock.lock()
        self.released = true
        self.lock.unlock()
        self.semaphore.signal()
    }

    func awaitRelease() {
        while !self.lock.withLock({ self.released }) {
            if case .timedOut = self.semaphore.wait(timeout: .now() + 30) { return }
        }
    }

    func waitForRequestStart(timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !self.requestStarted {
            guard Date() < deadline else {
                XCTFail("请求未在超时内发起")
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}

/// 有状态应答盒（PUT 后改变 /proxies 应答内容）。
final class GlobalStateBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: String

    init(globalNow: String) {
        self.value = globalNow
    }

    func setGlobalNow(_ now: String) {
        self.lock.lock()
        self.value = now
        self.lock.unlock()
    }

    func globalNow() -> String {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.value
    }
}

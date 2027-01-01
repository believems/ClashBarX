import Foundation
import XCTest
@testable import ClashBar

/// v1.5 件L L1：守护两道闸（手选组不动＋只认本次失败探测的实际路径）、阈值校验与重置。
@MainActor
final class ProxyGuardManualProtectionTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        // registration 域是进程内存态：恢复默认值，避免影响同进程其他用例。
        UserDefaults.standard.register(defaults: [
            "clashbar.proxyguard.respect_manual": true,
            "clashbar.proxyguard.failure.threshold": 3,
            "clashbar.proxyguard.dialerror.threshold": 8,
        ])
        super.tearDown()
    }

    /// 组延迟表：组名 → 成员延迟（0＝超时）。PUT 改选后有状态应答（读回看到新选择）。
    private func makeModel(
        groups: [(name: String, type: String, now: String?, all: [String])],
        delays: [String: [String: Int]],
        prober: ScriptedTunnelProber,
        connections: [(id: String, chains: [String])] = []) throws -> (model: AppViewModel, configID: String)
    {
        let (model, home, _) = try SelectionTestSupport.makeModel(tunnelProber: prober)
        self.home = home
        let configID = model.manualSelectionConfigID!
        let state = SelectionTestSupport.GroupSelectionState(groups: groups)

        SelectionRouterURLProtocol.reset { request in
            let method = request.httpMethod ?? "GET"
            let path = request.url?.path ?? ""
            let decodedName = path.removingPercentEncoding ?? path
            if method == "PUT", decodedName.hasPrefix("/proxies/") {
                let name = String(decodedName.dropFirst("/proxies/".count))
                if let target = SelectionTestSupport.switchTargetFromBody(request) {
                    state.setNow(target, for: name)
                }
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                let entries = groups.map { group in
                    (group.name, group.type, state.now(for: group.name), group.all, nil as String?, nil as [Int]?)
                }
                return .success((200, SelectionTestSupport.proxiesJSON(entries)))
            }
            if method == "GET", decodedName.hasPrefix("/group/"), decodedName.hasSuffix("/delay") {
                let name = String(decodedName.dropFirst("/group/".count).dropLast("/delay".count))
                let values = delays[name] ?? [:]
                var delayObject: [String] = []
                for (member, delay) in values {
                    delayObject.append("\"\(member)\": \(delay)")
                }
                let body = "{" + delayObject.joined(separator: ", ") + "}"
                return .success((200, Data(body.utf8)))
            }
            if method == "GET", decodedName.hasPrefix("/proxies/") {
                // 单组详情（守护下发前重查当前值）：裸组对象（非 /proxies 包装形态）。
                let name = String(decodedName.dropFirst("/proxies/".count))
                if let group = groups.first(where: { $0.name == name }) {
                    return .success((200, SelectionTestSupport.bareGroupJSON(
                        name: group.name, type: group.type, now: state.now(for: name), all: group.all)))
                }
                return .success((200, Data("{}".utf8)))
            }
            if method == "GET", path == "/connections" {
                return .success((200, SelectionTestSupport.connectionsJSON(
                    connections.map { route in
                        (
                            id: route.id,
                            chains: route.chains,
                            sourcePort: nil,
                            host: nil,
                            destinationPort: nil,
                            inboundName: nil,
                            type: nil)
                    })))
            }
            if method == "DELETE", path.hasPrefix("/connections/") {
                return .success((204, Data()))
            }
            if method == "GET", path.hasPrefix("/providers/") {
                return .success((200, Data(#"{"providers": {}}"#.data(using: .utf8)!)))
            }
            return .failure(.badServer)
        }
        return (model, configID)
    }

    private func modelGroups(_ tuples: [(name: String, type: String, now: String?, all: [String])]) -> [ProxyGroup] {
        tuples.map { ProxyGroup(name: $0.name, type: $0.type, now: $0.now, all: $0.all) }
    }

    /// 日志断言不依赖本地化回退：以 model.tr 的同源输出做精确比较。
    private func logsContain(_ model: AppViewModel, expected: String) -> Bool {
        model.errorLogs.contains { $0.message == expected }
    }

    /// 断言某组从未被下发改选。
    private func assertNoSwitchTo(_ group: String) {
        XCTAssertTrue(
            SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/\(group)").isEmpty,
            "组「\(group)」不应被改选")
    }

    // MARK: - 第一道闸：手选组

    /// 手选组即使当前选项不可用也不动，进入「已保持」清单（同一故障只记一次）。
    func testManualGroupNotSwitchedAndLoggedAsKept() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("GOOGLE", "Selector", "美国", ["美国", "日本"]),
            ("Ordinary", "Selector", "甲", ["甲", "乙"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, configID) = try self.makeModel(
            groups: groups,
            delays: [
                "GOOGLE": ["美国": 0, "日本": 80],
                "Ordinary": ["甲": 0, "乙": 90],
            ],
            prober: prober)
        // GOOGLE 手选（目标＝当前选项，当前不可用）。
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: false)

        await model.proxyGuardRecover(initialEvidence: ["Ordinary"])

        // 手选组未被改选；链上非手选组被改选。
        self.assertNoSwitchTo("GOOGLE")
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/Ordinary").count, 1)
        // 已保持清单进日志（同一故障一次）。
        let manualKeptMessage = model.tr("app.proxyguard.manual_kept", "GOOGLE", "美国")
        XCTAssertTrue(self.logsContain(model, expected: manualKeptMessage))
        XCTAssertEqual(model.errorLogs.filter { $0.message == manualKeptMessage }.count, 1)
    }

    /// 关闭「手动选择恒定」后手选组可被改选（链路约束仍在：须在探测链上）。
    func testManualGroupSwitchableWhenRespectManualDisabled() async throws {
        // registration 域在模型首次访问前注入（内存态，不写入用户偏好）。
        UserDefaults.standard.register(defaults: ["clashbar.proxyguard.respect_manual": false])
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("GOOGLE", "Selector", "美国", ["美国", "日本"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, configID) = try self.makeModel(
            groups: groups,
            delays: ["GOOGLE": ["美国": 0, "日本": 80]],
            prober: prober)
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "GOOGLE",
            target: "美国",
            origin: .user,
            inferred: false)

        await model.proxyGuardRecover(initialEvidence: ["GOOGLE"])
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/GOOGLE").count, 1)
        // auto 改选不覆盖 user 记录。
        XCTAssertEqual(model.manualSelectionStore.records(configID: configID)["GOOGLE"]?.origin, .user)
    }

    /// 正在切换的组（在途登记）不动。
    func testInFlightGroupNotSwitched() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G", "Selector", "A", ["A", "B"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, configID) = try self.makeModel(groups: groups, delays: ["G": ["A": 0, "B": 80]], prober: prober)
        let inFlight = ManualSelectionInFlight(
            group: "G", target: "B", origin: .user, requestID: UUID(), previousTarget: "A",
            sessionGeneration: model.proxySelectionSessionGeneration, startedAt: Date())
        XCTAssertTrue(model.manualSelectionStore.registerInFlight(configID: configID, entry: inFlight))

        await model.proxyGuardRecover(initialEvidence: ["G"])
        self.assertNoSwitchTo("G")
        // 在途收束后不残留。
        model.manualSelectionStore.clearInFlight(configID: configID, group: "G", requestID: inFlight.requestID)
    }

    /// 待核对（首检提示「改选」后仍未产生组记录）的组暂停自动改选。
    func testPendingFirstCheckGroupNotSwitched() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("国外AI", "Selector", "美国AI", ["美国AI", "日本AI"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(groups: groups, delays: ["国外AI": ["美国AI": 0, "日本AI": 80]], prober: prober)
        model.manualSelectionDismissedFirstChecks.insert("国外AI")

        await model.proxyGuardRecover(initialEvidence: ["国外AI"])
        self.assertNoSwitchTo("国外AI")
    }

    /// 能绕开手选明确目标的上级改选不动：候选组沿 now 下钻的链上含手选组。
    func testParentOfManualGroupNotSwitched() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("国外AI", "Selector", "美国AI", ["美国AI", "日本AI"]),
            ("美国AI", "Selector", "美国-1", ["美国-1", "美国-2"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, configID) = try self.makeModel(
            groups: groups,
            delays: [
                "国外AI": ["美国AI": 0, "日本AI": 80],
                "美国AI": ["美国-1": 0, "美国-2": 90],
            ],
            prober: prober)
        // 手选在链下级：美国AI→美国-1。国外AI 当前经美国AI，改选国外AI会绕开该手选目标。
        _ = model.manualSelectionStore.record(
            configID: configID,
            group: "美国AI",
            target: "美国-1",
            origin: .user,
            inferred: false)

        await model.proxyGuardRecover(initialEvidence: ["国外AI", "美国AI"])
        self.assertNoSwitchTo("国外AI")
        // 链下级（手选组本身）也不动。
        self.assertNoSwitchTo("美国AI")
    }

    // MARK: - 第二道闸：只认本次失败探测的实际路径

    /// 不在本次探测 chains 上的组不动。
    func testGroupNotOnProbeChainsNotSwitched() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("OnChain", "Selector", "A", ["A", "B"]),
            ("OffChain", "Selector", "C", ["C", "D"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: [
                "OnChain": ["A": 0, "B": 80],
                "OffChain": ["C": 0, "D": 70],
            ],
            prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["OnChain"])
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/OnChain").count, 1)
        self.assertNoSwitchTo("OffChain")
    }

    /// 取不到 chains（链路未知）：任何非手选组都不被改选，并记「链路未知」。
    func testNoChainEvidenceMeansNoSwitching() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G1", "Selector", "A", ["A", "B"]),
            ("G2", "Selector", "C", ["C", "D"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: [
                "G1": ["A": 0, "B": 80],
                "G2": ["C": 0, "D": 70],
            ],
            prober: prober)

        await model.proxyGuardRecover(initialEvidence: nil)
        self.assertNoSwitchTo("G1")
        self.assertNoSwitchTo("G2")
        XCTAssertTrue(self.logsContain(model, expected: model.tr("app.proxyguard.chain_unknown")))
    }

    /// 一次改选后重新探测，不拿旧链连续改多个组。
    func testOnlyOneSwitchPerRecoveryRound() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G1", "Selector", "A", ["A", "B"]),
            ("G2", "Selector", "C", ["C", "D"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: [
                "G1": ["A": 0, "B": 80],
                "G2": ["C": 0, "D": 70],
            ],
            prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["G1", "G2"])
        let puts = SelectionRouterURLProtocol.recordedRequests().filter { $0.method == "PUT" }
        XCTAssertEqual(puts.count, 1, "一轮恢复只改选一个组")
    }

    /// 当前选项仍可用的组不改选。
    func testGroupWithUsableCurrentNotSwitched() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G", "Selector", "A", ["A", "B"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(groups: groups, delays: ["G": ["A": 90, "B": 80]], prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["G"])
        self.assertNoSwitchTo("G")
    }

    /// 守护改选成功记 auto。
    func testGuardSwitchRecordsAuto() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G", "Selector", "A", ["A", "B"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, configID) = try self.makeModel(groups: groups, delays: ["G": ["A": 0, "B": 80]], prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["G"])
        let record = model.manualSelectionStore.records(configID: configID)["G"]
        XCTAssertEqual(record?.target, "B")
        XCTAssertEqual(record?.origin, .auto)
    }

    /// 订阅自愈前后两次改选各自需要新的故障路径证据：取不到新证据时只跳过改选。
    func testSecondSwitchNeedsFreshEvidence() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("G1", "Selector", "A", ["A", "B"]),
            ("G2", "Selector", "C", ["C", "D"]),
        ]
        // 探测序列：改选后仍失败（无证据）→ 自愈后仍失败（无证据）→ 最终成功。
        // 第一次改选用触发恢复的证据；第二次改选因无新证据被跳过（链路未知）。
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: [
                "G1": ["A": 0, "B": 80],
                "G2": ["C": 0, "D": 80],
            ],
            prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["G1"])
        // 第一次改选发生；第二次因取不到新的故障路径证据被跳过。
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/G1").count, 1)
        self.assertNoSwitchTo("G2")
        XCTAssertTrue(self.logsContain(model, expected: model.tr("app.proxyguard.chain_unknown")))
    }

    /// 候选 AI 分组无组记录时（首检未确认）暂停自动改选——不把曾被守护误切的结果静默固化。
    func testCandidateAIGroupPausedDuringRecovery() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("国外AI", "Selector", "美国AI", ["美国AI", "日本AI"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: ["国外AI": ["美国AI": 0, "日本AI": 90]],
            prober: prober)

        await model.proxyGuardRecover(initialEvidence: ["国外AI"])
        self.assertNoSwitchTo("国外AI")
        XCTAssertEqual(model.manualSelectionPendingFirstCheckGroups, ["国外AI"], "首检未确认，保持暂停")
    }

    // MARK: - 阈值（D19）

    func testThresholdValidatorParse() {
        XCTAssertEqual(ProxyGuardThresholdValidator.parse("3"), 3)
        XCTAssertEqual(ProxyGuardThresholdValidator.parse(" 8 "), 8)
        XCTAssertNil(ProxyGuardThresholdValidator.parse("0"))
        XCTAssertNil(ProxyGuardThresholdValidator.parse("-1"))
        XCTAssertNil(ProxyGuardThresholdValidator.parse("abc"))
        XCTAssertNil(ProxyGuardThresholdValidator.parse(""))
        XCTAssertNil(ProxyGuardThresholdValidator.parse("1000"), "越界不生效")
    }

    /// 阈值设置项经 registration 域注入（内存态、不落盘）；越界回落默认。
    /// registration 域在首次读取前注入即可生效。
    func testEffectiveThresholdsFromRegistrationDomain() throws {
        UserDefaults.standard.register(defaults: [
            "clashbar.proxyguard.failure.threshold": 5,
            "clashbar.proxyguard.dialerror.threshold": 12,
        ])
        let (model, home, _) = try SelectionTestSupport.makeModel()
        self.home = home
        XCTAssertEqual(model.effectiveProxyGuardFailureThreshold, 5)
        XCTAssertEqual(model.effectiveProxyGuardDialErrorThreshold, 12)

        // 越界值回落默认。
        UserDefaults.standard.register(defaults: [
            "clashbar.proxyguard.failure.threshold": 0,
            "clashbar.proxyguard.dialerror.threshold": -3,
        ])
        XCTAssertEqual(model.effectiveProxyGuardFailureThreshold, 3, "越界回落默认")
        XCTAssertEqual(model.effectiveProxyGuardDialErrorThreshold, 8, "越界回落默认")
    }

    /// v1.5 件F：守护改选确认后按 clashbar.proxy.switch.close_connections 补关旧路径连接
    /// （改选前用户切换的既有行为，复用同一清理实现）。
    func testGuardSwitchClosesOldPathConnectionsWhenEnabled() async throws {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        var arguments = previous
        arguments["clashbar.proxy.switch.close_connections"] = true
        defaults.setVolatileDomain(arguments, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }

        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("Ordinary", "Selector", "甲", ["甲", "乙"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessSucceeded])
        let (model, _) = try self.makeModel(
            groups: groups,
            delays: ["Ordinary": ["甲": 0, "乙": 90]],
            prober: prober,
            connections: [("conn-old", ["甲", "Ordinary"])])

        await model.proxyGuardRecover(initialEvidence: ["Ordinary"])
        XCTAssertEqual(SelectionRouterURLProtocol.recorded(method: "PUT", path: "/proxies/Ordinary").count, 1)
        XCTAssertFalse(
            SelectionRouterURLProtocol.recorded(method: "DELETE", path: "/connections/conn-old").isEmpty,
            "改选确认后应补关旧路径连接")
    }

    /// 评审 I2：命令行触发先取一次新鲜组快照——取到则无声推进，取不到按链路未知口径提示。
    func testCLIKickoffFetchesFreshSnapshot() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("GOOGLE", "Selector", "美国", ["美国", "日本"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessSucceeded])
        let (model, _) = try self.makeModel(groups: groups, delays: [:], prober: prober)

        await model.prepareProxyGuardForCLIKickoff()
        XCTAssertFalse(SelectionRouterURLProtocol.recorded(method: "GET", path: "/proxies").isEmpty, "命令行触发应先取组快照")
        XCTAssertFalse(self.logsContain(model, expected: model.tr("app.proxyguard.cli_snapshot_unavailable")))
    }

    /// 评审 I2：快照取不到（应用刚启动、API 未就绪）——提示链路未知口径，不崩溃。
    func testCLIKickoffWarnsWhenSnapshotUnavailable() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("GOOGLE", "Selector", "美国", ["美国", "日本"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessSucceeded])
        let (model, _) = try self.makeModel(groups: groups, delays: [:], prober: prober)
        // 覆盖路由：/proxies 与 /providers 全部失败（快照取不到）。
        SelectionRouterURLProtocol.reset { _ in .failure(.badServer) }

        await model.prepareProxyGuardForCLIKickoff()
        XCTAssertTrue(self.logsContain(model, expected: model.tr("app.proxyguard.cli_snapshot_unavailable")))
    }

    /// 评审 M2：API 客户端不可用——本轮探测跳过、不递增失败计数、记日志。
    func testProbeSkipsWhenClientUnavailable() async throws {
        let groups: [(name: String, type: String, now: String?, all: [String])] = [
            ("GOOGLE", "Selector", "美国", ["美国", "日本"]),
        ]
        let prober = ScriptedTunnelProber(outcomes: [.businessFailed, .businessFailed])
        let (model, _) = try self.makeModel(groups: groups, delays: [:], prober: prober)
        model.mixedPort = 7890

        model.apiClient = nil
        await model.proxyGuardProbe()
        XCTAssertEqual(model.proxyGuardConsecutiveFailures, 0, "客户端不可用不递增失败计数")
        XCTAssertEqual(prober.requests.count, 0, "客户端不可用不发探测")
        XCTAssertTrue(self.logsContain(model, expected: model.tr("app.proxyguard.client_unavailable")))

        // 客户端恢复后正常推进（失败计数从零开始）。
        let session = URLSession(configuration: .ephemeral)
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        await model.proxyGuardProbe()
        XCTAssertEqual(model.proxyGuardConsecutiveFailures, 1, "客户端恢复后正常计数")
        XCTAssertEqual(prober.requests.count, 1)
    }

    /// 变更阈值时重置旧计数与已排定复测。
    func testThresholdChangeResetsFailureState() throws {
        let (model, home, _) = try SelectionTestSupport.makeModel()
        self.home = home
        model.proxyGuardConsecutiveFailures = 2
        model.proxyGuardFirstFailureAt = Date().addingTimeInterval(-60)
        model.proxyGuardRecoveryRetryPending = true

        model.applyProxyGuardThresholdsChanged()
        XCTAssertEqual(model.proxyGuardConsecutiveFailures, 0)
        XCTAssertNil(model.proxyGuardFirstFailureAt)
        XCTAssertFalse(model.proxyGuardRecoveryRetryPending)
    }
}

import AppKit
import Foundation
import XCTest
@testable import ClashBar

// v1.5 件L L2.3a＋L2.3b 协同修正批（集成评审 2 重要＋4 次要）：
// - 重要1：保护未确认期间代理守护整体不改选（phase 相位闸）。
// - 重要2：解除锁定后按原名回放一轮（锁期 store-selected=false 关闭内核选择缓存）。
// - 次要3：回放计划内的组，产物读回只核成员（now 交给回放确认轮）。
// - 次要4：强制清连等本代回放确认后再判撤销。
// - 次要5：写盘失败中断时撤下通知不得丢弃（改锁与恢复旧锁两路）。
// - 次要6：压平子组的回放跳过日志抑制（映射导出附带「被压平子组 → 宿主分支」）。
// 夹具全合成（临时目录配置与 provider，URLSession 走 URLProtocol 桩；不启动内核、
// 不联网、不触发管理员授权；UserDefaults 经 argumentDomain 快照恢复式隔离）。

/// 回放环境（测试类内装配）：模型＋配置 ID＋目录（重启用）＋有状态组选择盒＋内核分组夹具。
private struct ReplayEnvironment {
    let model: AppViewModel
    let configID: String
    let home: URL
    let directories: WorkingDirectoryManager
    let configPath: String
    let state: SelectionTestSupport.GroupSelectionState
    let groups: [KernelGroupFixture]
}

/// 停核替身（isRunning＝false）。@unchecked Sendable 说明：测试替身类，全部成员为
/// 不可变常量与无副作用方法，与 RegionLockOrchestrationTests 的 StaticLifecycleTestCore
/// 同款形态（该类为其文件私有，此处独立成同构替身）。
private final class InterplayStoppedCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .stopped }
    var isRunning: Bool { false }
    var currentLaunchGeneration: UInt64 { 0 }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}

@MainActor
final class RegionLockInterplayTests: XCTestCase {
    private var home: URL!
    private var directories: WorkingDirectoryManager!
    private var notices: [(identifier: String, title: String, body: String)] = []
    /// 静态记录器：路由处理函数为 nonisolated，须脱离 MainActor 实例取用；
    /// 本类用例串行执行（--no-parallel），无并发写竞争。
    private nonisolated static let putRecorder = PutSwitchRecorder()

    override func tearDown() {
        SelectionRouterURLProtocol.reset()
        Self.putRecorder.reset()
        super.tearDown()
    }

    /// 临时目录登记＋收尾清理（addTeardownBlock 的块在非隔离上下文执行，home 经局部
    /// 常量捕获，避免隔离属性被非隔离引用的告警）。
    private func registerHome() -> URL {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.home = home
        self.addTeardownBlock { try? FileManager.default.removeItem(at: home) }
        return home
    }

    // MARK: - 共用夹具

    /// 合成→提交窗口环境（次要3／次要4）：模型＋效果替身＋分支名＋路由状态盒。
    private struct WindowEnvironment {
        let model: AppViewModel
        let recorder: InterplayRecorder
        let configID: String
        let branchName: String
        let state: SelectionTestSupport.GroupSelectionState
        let groups: [KernelGroupFixture]
    }

    private let providerSub = """
    proxies:
      - {name: US-A, type: socks5, server: 10.0.0.1, port: 1080}
      - {name: US-B, type: socks5, server: 10.0.0.2, port: 1080}
      - {name: JP-C, type: socks5, server: 10.0.0.3, port: 1080}
    """

    /// 次要3／次要4 窗口链路配置：锁定组国外AI／选项美国池；日本池无外部消费者（被移除），
    /// 产物内仅锁定组＋受限分支两个读回期望，路由桩只需服务这两组。
    private let windowYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      sub:
        type: file
        path: sub.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国池, 日本池]
      - name: 美国池
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
      - name: 日本池
        type: fallback
        use: [sub]
        filter: "JP"
    rules:
      - MATCH,国外AI
    """

    /// 次要5 改锁／恢复旧锁链路配置（沿用 L2.3a 编排测试形态）。
    private let orchestrationYAML = """
    proxies:
      - {name: 直连静态, type: socks5, server: 127.0.0.1, port: 1080}
    proxy-providers:
      sub:
        type: file
        path: sub.yaml
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国AI, 日本AI, 空池地区]
      - name: 美国AI
        type: fallback
        use: [sub]
        filter: "US"
        url: https://www.gstatic.com/generate_204
        interval: 300
      - name: 日本AI
        type: fallback
        use: [sub]
        filter: "JP"
      - name: 空池地区
        type: select
        proxies: []
      - name: 代理连接
        type: select
        proxies: [美国AI, 日本AI, DIRECT]
    rules:
      - RULE-SET,ai,国外AI
      - MATCH,代理连接
    """

    /// 受限映射说明夹具（映射方向「受限组名 → 原组名」；flattenedSubGroups 见次要6）。
    private func makeNote(
        fingerprint: String = "abc123",
        lockedGroup: String = "国外AI",
        nameMapping: [String: String] = [:],
        flattenedSubGroups: [String: String] = [:]) -> RegionRestrictionNote
    {
        RegionRestrictionNote(
            lockedGroup: lockedGroup,
            lockedOption: "美国AI",
            lockedCountry: "US",
            rejected: false,
            rejectReason: nil,
            originalOptions: ["美国AI", "日本AI"],
            replacements: [
                .init(
                    kind: "restricted",
                    originalGroup: "美国AI",
                    branchName: "美国AI [L2:\(fingerprint)]",
                    admittedCount: 2,
                    reasons: []),
                .init(
                    kind: "sharedCopy",
                    originalGroup: "日本AI",
                    branchName: "日本AI [L2c:\(fingerprint)]",
                    admittedCount: 0,
                    reasons: []),
            ],
            generalGroups: [],
            conflicts: [],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [],
            inlineProviderName: "clashbar-region-lock-\(fingerprint)",
            storeSelectedDisabled: true,
            nameMapping: nameMapping,
            flattenedSubGroups: flattenedSubGroups)
    }

    /// UserDefaults 隔离（argumentDomain 快照恢复式；沿用 RegionLockOrchestrationTests 先例）。
    private func isolateDefaults() {
        let defaults = UserDefaults.standard
        let domain = UserDefaults.argumentDomain
        let previous = defaults.volatileDomain(forName: domain)
        defaults.setVolatileDomain(previous, forName: domain)
        self.addTeardownBlock {
            UserDefaults.standard.setVolatileDomain(previous, forName: UserDefaults.argumentDomain)
        }
    }

    private func waitUntil(
        _ message: String = "condition not met",
        timeout: TimeInterval = 30,
        condition: @MainActor () -> Bool) async
    {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail(message)
    }

    private func putSwitches() -> [(group: String, target: String?)] {
        Self.putRecorder.all
    }

    private func logsContain(_ model: AppViewModel, expected: String) -> Bool {
        model.errorLogs.contains { $0.message == expected }
    }

    // MARK: - 回放环境装配（重要1／重要2／次要6）

    private func makeReplayEnvironment(
        groups: [KernelGroupFixture],
        note: RegionRestrictionNote? = nil,
        delays: [String: [String: Int]] = [:],
        ledgerUserSelections: [String: String] = [:],
        coreRunning: Bool = true) throws -> ReplayEnvironment
    {
        _ = NSApplication.shared
        let home = self.registerHome()
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        let configPath = directories.configDirectoryURL.appendingPathComponent("sample.yaml").path
        let sampleYAML = """
        proxies:
          - name: 甲
            type: socks5
            server: 127.0.0.1
            port: 1080
        proxy-groups:
          - name: 代理连接
            type: select
            proxies: [甲, 乙, 丙]
          - name: GOOGLE
            type: select
            proxies: [甲, 乙]
        """
        try sampleYAML.data(using: .utf8)!.write(to: URL(fileURLWithPath: configPath))
        self.isolateDefaults()

        let state = SelectionTestSupport.GroupSelectionState(groups: groups)
        SelectionRouterURLProtocol.reset(Self.makeReplayRouterHandler(
            groups: groups, state: state, delays: delays))

        let model = self.makeReplayModel(
            directories: directories, configPath: configPath, coreRunning: coreRunning)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        for (group, target) in ledgerUserSelections {
            model.manualSelectionStore.record(
                configID: configID, group: group, target: target, origin: .user, inferred: false)
        }
        if let note {
            var launch = CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil)
            launch.isRegionLocked = true
            launch.regionLockMapping = note
            model.recordRunningLaunch(launch: launch, sourcePath: configPath, content: nil)
        }
        return ReplayEnvironment(
            model: model,
            configID: configID,
            home: home,
            directories: directories,
            configPath: configPath,
            state: state,
            groups: groups)
    }

    /// 单个模型装配（同一目录可装配多个实例：重启模拟复用同一 home／状态目录／路由桩）。
    private func makeReplayModel(
        directories: WorkingDirectoryManager,
        configPath: String,
        coreRunning: Bool) -> AppViewModel
    {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
            configImportService: ConfigImportService())
        configService.setConfigDirectory(directories.configDirectoryURL)
        let dependencies = AppDependencies(
            processManager: coreRunning ? RunningStubCore() : InterplayStoppedCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")),
            tunnelProber: ScriptedTunnelProber(outcomes: [.businessSucceeded, .businessSucceeded]))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        model.regionLockReplayNoticeSink = { [weak self] identifier, title, body in
            self?.notices.append((identifier, title, body))
        }
        model.configService.selectConfig(URL(fileURLWithPath: configPath))
        model.selectedConfigName = URL(fileURLWithPath: configPath).lastPathComponent
        return model
    }

    /// 路由桩处理函数：有状态改选＋组测速＋分组列表／单组读回。
    private nonisolated static func makeReplayRouterHandler(
        groups: [KernelGroupFixture],
        state: SelectionTestSupport.GroupSelectionState,
        delays: [String: [String: Int]])
        -> @Sendable (URLRequest) -> Result<(Int, Data), SelectionRouterURLProtocol.RouterError>
    {
        let putRecorder = Self.putRecorder
        return { request in
            let method = request.httpMethod ?? "GET"
            let rawPath = request.url?.path ?? ""
            let path = rawPath.removingPercentEncoding ?? rawPath
            if method == "PUT", path.hasPrefix("/proxies/") {
                putRecorder.record(request)
                let name = String(path.dropFirst("/proxies/".count))
                if let target = SelectionTestSupport.switchTargetFromBody(request) {
                    state.setNow(target, for: name)
                }
                return .success((204, Data()))
            }
            if method == "GET", path == "/proxies" {
                let entries = groups.map { group in
                    (
                        group.name,
                        group.type,
                        state.now(for: group.name) ?? group.now,
                        group.all,
                        nil as String?,
                        nil as [Int]?)
                }
                return .success((200, SelectionTestSupport.proxiesJSON(entries)))
            }
            if method == "GET", path.hasPrefix("/group/"), path.hasSuffix("/delay") {
                let name = String(path.dropFirst("/group/".count).dropLast("/delay".count))
                let values = delays[name] ?? [:]
                let delayObject = values.map { "\"\($0.key)\": \($0.value)" }.joined(separator: ", ")
                return .success((200, Data("{\(delayObject)}".utf8)))
            }
            if method == "GET", path.hasPrefix("/proxies/") {
                let name = String(path.dropFirst("/proxies/".count))
                if let group = groups.first(where: { $0.name == name }) {
                    return .success((200, SelectionTestSupport.bareGroupJSON(
                        name: group.name, type: group.type, now: state.now(for: name), all: group.all)))
                }
                return .success((200, Data("{}".utf8)))
            }
            if method == "GET", path == "/connections" {
                return .success((200, SelectionTestSupport.connectionsJSON([])))
            }
            if method == "DELETE", path.hasPrefix("/connections/") {
                return .success((204, Data()))
            }
            if method == "GET", path.hasPrefix("/providers/") {
                return .success((200, Data(#"{"providers": {}}"#.data(using: .utf8)!)))
            }
            return .failure(.badServer)
        }
    }

    /// 按取数令牌消费一份快照（now 取有状态选择盒的当前值）。
    private func consume(_ environment: ReplayEnvironment) {
        let token = environment.model.nextProxyGroupsFetchToken()
        let proxies = environment.groups.map { group -> (String, ProxyGroup) in
            (
                group.name,
                ProxyGroup(
                    name: group.name,
                    type: group.type,
                    now: environment.state.now(for: group.name) ?? group.now,
                    all: group.all,
                    fixed: nil))
        }
        environment.model.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)),
            fetchToken: token)
    }

    private func replayRound(_ environment: ReplayEnvironment) async {
        await environment.model.regionLockReplayTask?.value
    }

    // MARK: - 重要1：保护未确认期间守护整体不改选

    /// 进入保护未确认后守护对任意组都不下发 PUT；离开（回到 locked）后恢复正常改选。
    func testGuardDefersAllSwitchingWhileProtectionUnconfirmed() async throws {
        let groups: [KernelGroupFixture] = [
            ("下载 [L2:abc123]", "Selector", "甲", ["甲", "丙"]),
        ]
        let note = self.makeNote(nameMapping: ["下载 [L2:abc123]": "下载"])
        let environment = try self.makeReplayEnvironment(
            groups: groups, note: note, delays: ["下载 [L2:abc123]": ["甲": 0, "丙": 100]])

        // 相位闸读运行态：直接置「保护未确认」（该相位由编排写入，此处只验守护消费）。
        environment.model.regionLockState.phase = .protectionUnconfirmed
        await environment.model.proxyGuardRecover(initialEvidence: ["下载 [L2:abc123]"])

        XCTAssertTrue(
            self.putSwitches().filter { $0.group == "下载 [L2:abc123]" }.isEmpty,
            "保护未确认期间守护不下发任何改选 PUT")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.guard_deferred_unconfirmed")),
            "保护未确认的守护延迟有日志（新增 key）")

        // 离开保护未确认（applyFailed 无活跃保护不封禁；此处按回到 locked 验证恢复）。
        environment.model.regionLockState.phase = .locked
        await environment.model.proxyGuardRecover(initialEvidence: ["下载 [L2:abc123]"])
        XCTAssertEqual(
            self.putSwitches().filter { $0.group == "下载 [L2:abc123]" }.count,
            1,
            "离开保护未确认后守护恢复正常改选（当前项不可用 → 丙）")
        XCTAssertEqual(self.putSwitches().last?.target, "丙")
    }

    // MARK: - 重要2：解除锁定后按原名回放一轮

    /// 锁期内账本有手选 → 解除读回通过 → 首份快照按原名回放、读回确认、守护在确认前
    /// 不改选；解除后再无残留标记。
    func testUnlockReplaysManualSelectionsByOriginalName() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "乙", ["甲", "乙", "丙"]),
        ]
        // 延迟配置使「守护若在确认前放行」必然改选到丙（乙不可用、丙可用）——确认前
        // 只见回放 PUT（甲）即证明守护闸保持。
        let environment = try self.makeReplayEnvironment(
            groups: groups,
            note: self.makeNote(),
            delays: ["代理连接": ["甲": 0, "乙": 0, "丙": 100]],
            ledgerUserSelections: ["代理连接": "甲"])
        let model = environment.model
        let configPath = model.configService.selectedConfig?.path

        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: environment.configID, policy)

        // 解除（读回通过）：合成未受限产物、提交、读回一致（脚本效果替身）。
        let unlockEffects = RegionLockEffects(
            synthesize: {
                CoreLaunchConfig(path: configPath ?? "", workingDirectory: nil, overrideContent: nil)
            },
            runningProductContent: { "restricted-stale-content" },
            submit: { _ in .submitted },
            readback: { _ in .consistent },
            probe: { _, _ in
                RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
            },
            prepareCleanupScopes: { _ in [] },
            performCleanup: { _ in },
            closeDriftConnections: { _ in },
            postRegionLockNotice: { _, _ in },
            retractRegionLockNotice: {},
            groupSelection: { _ in .missing },
            now: { Date() })
        await model.regionLockHandle(.disable, effects: unlockEffects)
        XCTAssertEqual(model.regionLockState.phase, .idle, "解除读回通过后回 idle")
        XCTAssertTrue(
            model.regionLockPolicyStore.isPostUnlockReplayPending(configID: environment.configID),
            "解除后置持久化待回放标记")

        // 解除后的运行产物：未受限（无映射）——快照消费走「按原名回放」路径。
        let unrestricted = CoreLaunchConfig(path: configPath ?? "", workingDirectory: nil, overrideContent: nil)
        model.recordRunningLaunch(launch: unrestricted, sourcePath: configPath, content: nil)

        // 守护自取首份快照（refreshProxyGroups → consumeProxyGroupsSnapshot）触发回放轮
        // ——与既有「回放期守护不改选」用例同构：回放任务同步在途时守护闸整体不改选
        // （确认前只见回放轮自己的 PUT；若闸失效则守护会改选到丙）。
        await model.proxyGuardRecover(initialEvidence: ["代理连接"])
        XCTAssertTrue(model.isRegionLockReplayConfirmationPending, "确认前回放闸生效（无映射同样封禁守护）")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_guard_deferred")),
            "解除后回放确认前，代理守护不改选（记延迟日志）")

        await self.replayRound(environment)
        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1, "确认前只见回放轮的 PUT；守护未叠加改选（未见丙）")
        XCTAssertEqual(switches.first?.group, "代理连接", "按原名下发（组名无受限后缀）")
        XCTAssertEqual(switches.first?.target, "甲")
        XCTAssertEqual(environment.state.now(for: "代理连接"), "甲", "改选已生效（读回一致的前提）")

        // 下一份快照：确认轮读回一致 → 建基线、清一次性标记。
        self.consume(environment)
        XCTAssertFalse(model.isRegionLockReplayConfirmationPending)
        XCTAssertFalse(
            model.regionLockPolicyStore.isPostUnlockReplayPending(configID: environment.configID),
            "解除后无残留标记（清除已落盘）")
        // 再下一份快照：不再回放、不再下发。
        self.consume(environment)
        XCTAssertEqual(self.putSwitches().count, 1, "一次性标记清除后不再回放")
    }

    /// 协同修正（重要2 持久化）：停核解除路径同样写「解除后待回放」标记（与策略记录
    /// 同文件原子提交）；应用重启后（新 store 实例自盘加载、内存态清零）首份快照按
    /// 原名回放锁期手选并清除标记（落盘）。
    func testPostUnlockReplayMarkerSurvivesRestartAfterStopCoreDisable() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "乙", ["甲", "乙", "丙"]),
        ]
        let environment = try self.makeReplayEnvironment(
            groups: groups, ledgerUserSelections: ["代理连接": "甲"], coreRunning: false)

        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        environment.model.regionLockPolicyStore.replacePolicy(configID: environment.configID, policy)

        // 停核解除：持久化意愿（策略删除）＋同步写「解除后待回放」标记。
        let stopCoreEffects = RegionLockEffects(
            synthesize: { CoreLaunchConfig(path: "", workingDirectory: nil, overrideContent: nil) },
            runningProductContent: { nil },
            submit: { _ in .submitted },
            readback: { _ in .consistent },
            probe: { _, _ in
                RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
            },
            prepareCleanupScopes: { _ in [] },
            performCleanup: { _ in },
            closeDriftConnections: { _ in },
            postRegionLockNotice: { _, _ in },
            retractRegionLockNotice: {},
            groupSelection: { _ in .missing },
            now: { Date() })
        await environment.model.regionLockHandle(.disable, effects: stopCoreEffects)
        XCTAssertEqual(environment.model.regionLockState.phase, .idle)
        XCTAssertNil(
            environment.model.regionLockPolicyStore.policy(configID: environment.configID),
            "停核解除：策略意愿持久化（已删）")
        XCTAssertTrue(
            environment.model.regionLockPolicyStore.isPostUnlockReplayPending(configID: environment.configID),
            "停核解除：置持久化待回放标记")
        XCTAssertTrue(
            RegionLockPolicyStore(stateDirectory: environment.directories.stateDirectoryURL)
                .isPostUnlockReplayPending(configID: environment.configID),
            "标记已落盘（新 store 实例可见）")

        // 模拟重启：同一状态目录新建模型（账本自盘加载、运行记录为空、store 自盘加载标记）。
        let restarted = self.makeReplayModel(
            directories: environment.directories, configPath: environment.configPath, coreRunning: true)
        let restartedID = try XCTUnwrap(restarted.manualSelectionConfigID)
        XCTAssertEqual(restartedID, environment.configID, "重启后配置稳定 ID 不变")
        XCTAssertNotNil(
            restarted.manualSelectionStore.records(configID: restartedID)["代理连接"],
            "账本自盘加载（锁期手选）")

        // 首份快照：按原名回放（无映射、无运行记录，仅凭持久化标记触发）。
        let token = restarted.nextProxyGroupsFetchToken()
        let proxies = environment.groups.map { group -> (String, ProxyGroup) in
            (
                group.name,
                ProxyGroup(
                    name: group.name,
                    type: group.type,
                    now: environment.state.now(for: group.name) ?? group.now,
                    all: group.all,
                    fixed: nil))
        }
        restarted.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)), fetchToken: token)
        await restarted.regionLockReplayTask?.value
        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1, "重启后首份快照按原名回放")
        XCTAssertEqual(switches.first?.group, "代理连接")
        XCTAssertEqual(switches.first?.target, "甲")

        // 下一份快照：确认轮读回一致 → 清除标记并落盘。
        restarted.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)),
            fetchToken: restarted.nextProxyGroupsFetchToken())
        XCTAssertFalse(
            restarted.regionLockPolicyStore.isPostUnlockReplayPending(configID: restartedID),
            "回放收束后清除标记")
        XCTAssertFalse(
            RegionLockPolicyStore(stateDirectory: environment.directories.stateDirectoryURL)
                .isPostUnlockReplayPending(configID: restartedID),
            "清除已落盘（新 store 实例核验）")
        // 再下一份快照：不再回放。
        restarted.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)),
            fetchToken: restarted.nextProxyGroupsFetchToken())
        XCTAssertEqual(self.putSwitches().count, 1, "标记清除后不再回放")
    }

    /// 从未锁定过的配置启动：标记为空 → 不回放（无回放任务、无 PUT），正常消费建基线
    /// （「无映射零影响」回归：标记为空时行为与既有完全一致）。
    func testEmptyMarkerKeepsNoReplayForNeverLockedConfig() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "乙", ["甲", "乙", "丙"]),
        ]
        let environment = try self.makeReplayEnvironment(
            groups: groups, ledgerUserSelections: ["代理连接": "甲"])

        XCTAssertFalse(
            environment.model.regionLockPolicyStore.isPostUnlockReplayPending(configID: environment.configID),
            "从未锁定过：标记为空")
        self.consume(environment)
        XCTAssertNil(environment.model.regionLockReplayTask, "标记为空不发起回放任务")
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "正常消费照旧建基线")
        await self.replayRound(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "不产生回放下发")

        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "后续快照同样不回放")
    }

    /// 协同复验（次要建议1）：清除标记写盘失败——内存与磁盘保持一致（不乐观清除），
    /// 本进程抑制重复回放（第二份快照不再重放、不再下发），磁盘标记仍在（新 store
    /// 实例可见，下次启动自然重试）。
    func testClearWriteFailureSuppressesReplayUntilRestart() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "乙", ["甲", "乙", "丙"]),
        ]
        let environment = try self.makeReplayEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])
        let model = environment.model
        let configPath = model.configService.selectedConfig?.path

        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国AI"
        policy.country = "US"
        model.regionLockPolicyStore.replacePolicy(configID: environment.configID, policy)
        let unlockEffects = RegionLockEffects(
            synthesize: {
                CoreLaunchConfig(path: configPath ?? "", workingDirectory: nil, overrideContent: nil)
            },
            runningProductContent: { "restricted-stale-content" },
            submit: { _ in .submitted },
            readback: { _ in .consistent },
            probe: { _, _ in
                RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
            },
            prepareCleanupScopes: { _ in [] },
            performCleanup: { _ in },
            closeDriftConnections: { _ in },
            postRegionLockNotice: { _, _ in },
            retractRegionLockNotice: {},
            groupSelection: { _ in .missing },
            now: { Date() })
        await model.regionLockHandle(.disable, effects: unlockEffects)
        let unrestricted = CoreLaunchConfig(path: configPath ?? "", workingDirectory: nil, overrideContent: nil)
        model.recordRunningLaunch(launch: unrestricted, sourcePath: configPath, content: nil)

        // 首份快照：回放轮下发并生效。
        self.consume(environment)
        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 1, "前置：回放轮已下发一次")

        // 确认轮之后清除标记写盘失败（状态目录只读）。
        let stateDirectory = environment.directories.stateDirectoryURL
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: stateDirectory.path)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: stateDirectory.path)
        }
        self.consume(environment)
        XCTAssertFalse(
            model.regionLockPolicyStore.isPostUnlockReplayPending(configID: environment.configID),
            "写盘失败后本进程抑制：查询不再报告待回放")

        // 后续快照：不再重新触发回放轮（无新 PUT）。
        self.consume(environment)
        XCTAssertEqual(self.putSwitches().count, 1, "清除写盘失败后不重复回放")
        XCTAssertFalse(model.isRegionLockReplayConfirmationPending, "守护闸随之放行")

        // 磁盘标记仍在：新 store 实例（模拟下次启动）可见，自然重试。
        XCTAssertTrue(
            RegionLockPolicyStore(stateDirectory: stateDirectory)
                .isPostUnlockReplayPending(configID: environment.configID),
            "磁盘标记未乐观清除（下次启动自然重试）")
    }

    /// 协同复验（次要建议2）：延后清连范围封顶——超限丢弃最旧条目并记一条 warning。
    func testDeferredCleanupScopesCappedWithWarning() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "乙", ["甲", "乙", "丙"]),
        ]
        let environment = try self.makeReplayEnvironment(groups: groups)
        let limit = AppViewModel.regionLockDeferredCleanupScopeLimit
        for index in 0..<(limit + 1) {
            environment.model.regionLockDeferCleanupScope(FailoverForcedCleanupScope(
                group: "组\(index)", revokedSelection: "旧\(index)", savedConnectionIDs: []))
        }
        XCTAssertEqual(environment.model.regionLockDeferredCleanupScopes.count, limit, "封顶不超限")
        XCTAssertEqual(
            environment.model.regionLockDeferredCleanupScopes.first?.group, "组1", "最旧条目被丢弃")
        XCTAssertEqual(environment.model.regionLockDeferredCleanupScopes.last?.group, "组\(limit)")
        XCTAssertEqual(
            environment.model.errorLogs
                .filter { $0.message == environment.model.tr("log.region_lock.deferred_cleanup_overflow", limit) }
                .count,
            1,
            "超限记一条 warning")
    }

    // MARK: - 次要6：压平子组的回放跳过日志抑制

    /// D20「手选目标为子组」：子组被压平进收窄分支（映射导出附带「被压平子组 → 宿主
    /// 分支」）；账本里「宿主组→子组」与「子组→节点」记录都不再打误导性跳过日志。
    func testFlattenedSubGroupRecordsDoNotLogReplaySkip() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "US-A", ["US-A", "US-B"]),
        ]
        let note = self.makeNote(
            nameMapping: ["代理连接 [L2:abc123]": "代理连接"],
            flattenedSubGroups: ["美国池": "代理连接 [L2:abc123]"])
        let environment = try self.makeReplayEnvironment(
            groups: groups,
            note: note,
            ledgerUserSelections: ["代理连接": "美国池", "美国池": "US-A"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)

        XCTAssertTrue(self.putSwitches().isEmpty, "压平子组的记录不产生回放下发")
        XCTAssertFalse(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_target_missing", "代理连接")),
            "目标为被压平子组：不记「目标不在成员内」跳过日志")
        XCTAssertFalse(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_group_missing", "美国池")),
            "组为被压平子组：不记「组不在内核」跳过日志")
    }

    // MARK: - 次要3／次要4：合成→提交窗口环境装配

    /// 效果记录替身（沿用 RegionLockOrchestrationTests 的 Recorder 形态，裁剪到本批用例）。
    @MainActor
    private final class InterplayRecorder {
        var submitOutcomes: [RegionLockSubmitEffectOutcome] = []
        var readbackOutcomes: [RegionLockReadbackEffectOutcome] = []
        var submittedLaunches: [CoreLaunchConfig] = []
        var submittedContents: [String] = []
        var probeRequests: [RegionLockProbeRequest] = []
        var cleanupScopeGroups: [[String]] = []
        var performedCleanups: [[FailoverForcedCleanupScope]] = []
        /// 组名 → 当前选择（缺省＝已换选择，清连按已撤销处理）。
        var groupSelections: [String: String] = [:]
        var noticeTrace: [String] = []
        var runningContentOverride: (@MainActor () -> String?)?
        private var now = Date()

        func effects(for model: AppViewModel) -> RegionLockEffects {
            RegionLockEffects(
                synthesize: { [weak model] in
                    guard let model, let path = model.configService.selectedConfig?.path else {
                        throw RegionLockApplicationError.productUnreadable("")
                    }
                    return try model.prepareCoreLaunchConfig(configPath: path)
                },
                runningProductContent: { [weak self] in
                    if let override = self?.runningContentOverride { return override() }
                    return self?.submittedContents.last
                },
                submit: { [weak self] launch in
                    guard let self else { return .failed(reason: "recorder gone") }
                    self.submittedLaunches.append(launch)
                    if let content = try? String(contentsOfFile: launch.path, encoding: .utf8) {
                        self.submittedContents.append(content)
                    }
                    if !self.submitOutcomes.isEmpty {
                        return self.submitOutcomes.removeFirst()
                    }
                    return .submitted
                },
                readback: { [weak self] expectations in
                    guard let self else { return .inconsistent(detail: "recorder gone") }
                    if !self.readbackOutcomes.isEmpty {
                        return self.readbackOutcomes.removeFirst()
                    }
                    _ = expectations
                    return .consistent
                },
                probe: { [weak self] request, _ in
                    guard let self else {
                        return RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
                    }
                    self.probeRequests.append(request)
                    return RegionLockOrchestrationRecorderSupport.qualifiedResult(
                        for: request, at: self.currentNow())
                },
                prepareCleanupScopes: { [weak self] groups in
                    self?.cleanupScopeGroups.append(groups)
                    return groups.map { group in
                        FailoverForcedCleanupScope(
                            group: group,
                            revokedSelection: "revoked-\(group)",
                            savedConnectionIDs: [])
                    }
                },
                performCleanup: { [weak self] scopes in
                    self?.performedCleanups.append(scopes)
                },
                closeDriftConnections: { _ in },
                postRegionLockNotice: { [weak self] title, _ in
                    self?.noticeTrace.append("post:\(title)")
                },
                retractRegionLockNotice: { [weak self] in
                    self?.noticeTrace.append("retract")
                },
                groupSelection: { [weak self] group in
                    .selection(self?.groupSelections[group] ?? "changed-\(group)")
                },
                now: { [weak self] in self?.currentNow() ?? Date() })
        }

        func currentNow() -> Date {
            self.now
        }
    }

    /// 全员同国合格的探测结果（与编排测试替身同构；独立小类避免跨文件取私类）。
    private enum RegionLockOrchestrationRecorderSupport {
        nonisolated static func qualifiedResult(
            for request: RegionLockProbeRequest, at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }
    }

    /// 窗口链路装配：启用到 locked，再登记路由状态（锁定组＋受限分支）。
    private func makeWindowEnvironment() async throws -> WindowEnvironment {
        _ = NSApplication.shared
        let home = self.registerHome()
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        try FileManager.default.createDirectory(
            at: self.directories.configDirectoryURL, withIntermediateDirectories: true)
        let configURL = self.directories.configDirectoryURL.appendingPathComponent("wt-l3ab.yaml")
        try self.windowYAML.data(using: .utf8)?.write(to: configURL, options: .atomic)
        try self.providerSub.data(using: .utf8)?.write(
            to: self.directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
        self.isolateDefaults()

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
            configImportService: ConfigImportService())
        let dependencies = AppDependencies(
            processManager: RunningStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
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
                iconDirectory: self.directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = configService.reloadConfigs()
        configService.selectConfig(configURL)

        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        // 启用前的账本：锁定选项组的手选（合成把它保留为分支启动偏好 → 读回期望 now＝US-A）。
        model.manualSelectionStore.record(
            configID: configID, group: "美国池", target: "US-A", origin: .user, inferred: false)

        let recorder = InterplayRecorder()
        let baseEffects = recorder.effects(for: model)
        await model.regionLockHandle(
            .enable(group: "国外AI", option: "美国池", country: "US"),
            effects: baseEffects)
        await self.waitUntil("启用应完成到 locked") { model.regionLockState.phase == .locked }

        // 受限分支名（读回期望与路由状态都按它组织）。
        let note = try XCTUnwrap(recorder.submittedLaunches.last?.regionLockMapping)
        let branchName = try XCTUnwrap(
            note.replacements.first { $0.kind == "restricted" }?.branchName)

        // 路由状态：锁定组（单成员＝受限分支）＋受限分支（合格叶子 US-A／US-B）。
        let groups: [KernelGroupFixture] = [
            ("国外AI", "Selector", branchName, [branchName]),
            (branchName, "Selector", "US-A", ["US-A", "US-B"]),
        ]
        let state = SelectionTestSupport.GroupSelectionState(groups: groups)
        SelectionRouterURLProtocol.reset(Self.makeReplayRouterHandler(
            groups: groups, state: state, delays: [:]))
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        return WindowEnvironment(
            model: model, recorder: recorder, configID: configID, branchName: branchName, state: state, groups: groups)
    }

    /// 窗口效果：合成后账本改选（修订 ≤ 登记快照且与 default-selected 不同）、提交点登记
    /// 运行产物并推进会话代次、读回前首份快照到达触发回放轮（读回走 live 实现）。
    private func makeWindowEffects(
        _ environment: WindowEnvironment) -> RegionLockEffects
    {
        let model = environment.model
        let recorder = environment.recorder
        var effects = recorder.effects(for: model)

        let baseSynthesize = effects.synthesize
        effects.synthesize = { [weak model] in
            let launch = try baseSynthesize()
            // T0 合成（消费旧账本 US-A）之后、提交之前：账本改选为 US-B。
            if let model {
                _ = model.manualSelectionStore.record(
                    configID: environment.configID,
                    group: "美国池",
                    target: "US-B",
                    origin: .user,
                    inferred: false)
            }
            return launch
        }
        let baseSubmit = effects.submit
        effects.submit = { [weak model] launch in
            let outcome = await baseSubmit(launch)
            // 统一提交点行为：登记新运行产物（账本修订快照含窗口内的改选）并推进会话代次。
            if let model {
                model.recordRunningLaunch(
                    launch: launch,
                    sourcePath: model.configService.selectedConfig?.path,
                    content: nil)
                model.noteProxySelectionSessionChanged()
            }
            return outcome
        }
        let liveReadback = model.regionLockLiveEffects().readback
        let consumeSnapshot = { [weak self] in
            self?.consumeWindowSnapshot(environment)
        }
        effects.readback = { [weak model] expectations in
            // 首份快照在提交后、读回前到达（生产序：轮询周期内）→ 触发回放轮。
            if let model {
                consumeSnapshot()
                await model.regionLockReplayTask?.value
            }
            return await liveReadback(expectations)
        }
        return effects
    }

    private func consumeWindowSnapshot(_ environment: WindowEnvironment) {
        let token = environment.model.nextProxyGroupsFetchToken()
        let proxies = environment.groups.map { group -> (String, ProxyGroup) in
            (
                group.name,
                ProxyGroup(
                    name: group.name,
                    type: group.type,
                    now: environment.state.now(for: group.name) ?? group.now,
                    all: group.all,
                    fixed: nil))
        }
        environment.model.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)),
            fetchToken: token)
    }

    // MARK: - 次要3：回放计划内的组读回只核成员

    /// 合成→提交窗口内账本改选（修订 ≤ 登记快照且与 default-selected 不同）＋首份快照
    /// 抢先：读回对回放计划内的组只核对成员，now 交给回放确认轮——不误入保护未确认。
    func testReadbackRelaxesNowCheckForGroupsInReplayPlan() async throws {
        let environment = try await self.makeWindowEnvironment()
        environment.recorder.runningContentOverride = { "stale-running-content" }
        environment.model.regionLockEffectsOverride = self.makeWindowEffects(environment)

        await environment.model.regionLockRequestManualProbe()
        await self.waitUntil("准入更新重载应完成并保持 locked") {
            environment.model.regionLockState.phase == .locked
        }

        XCTAssertEqual(
            environment.model.regionLockState.phase, .locked,
            "回放计划内的组读回不核 now：不因回放改选误入保护未确认")
        XCTAssertEqual(
            environment.model.regionLockReplayPendingConfirmations.isEmpty, false,
            "窗口内回放轮已登记待确认（前置：放松条件命中）")
        let branchPUTs = self.putSwitches().filter { $0.group == environment.branchName }
        XCTAssertEqual(branchPUTs.count, 1, "回放轮已按账本改选下发（目标＝US-B）")
        XCTAssertEqual(branchPUTs.first?.target, "US-B")
    }

    // MARK: - 次要4：强制清连等本代回放确认后再判撤销

    /// 回放计划内的组在确认前不清理（延后），确认后按最终 now 判定执行；不在计划内的
    /// 组照旧在应用收尾判定。
    func testForcedCleanupDefersForReplayPlanGroupsUntilConfirmed() async throws {
        let environment = try await self.makeWindowEnvironment()
        environment.recorder.runningContentOverride = { "stale-running-content" }
        environment.model.regionLockEffectsOverride = self.makeWindowEffects(environment)
        // 基线：启用阶段（无回放状态）的清连记录不参与本用例断言。
        let cleanupBaseline = environment.recorder.performedCleanups.count

        await environment.model.regionLockRequestManualProbe()
        await self.waitUntil("准入更新重载应完成并保持 locked") {
            environment.model.regionLockState.phase == .locked
        }

        // 应用收尾：不在计划内的组（锁定组）照旧判定执行（选择已换 → 已撤销口径）。
        let performedDuringApply = environment.recorder.performedCleanups[cleanupBaseline...]
        XCTAssertTrue(
            performedDuringApply.contains { scopes in scopes.contains { $0.group == "国外AI" } },
            "不在回放计划内的组照旧判定清连")
        XCTAssertFalse(
            performedDuringApply.contains { scopes in scopes.contains { $0.group == environment.branchName } },
            "回放计划内的组在确认前不判撤销、不清理")

        // 确认轮：下一份快照读回（now 已被回放 PUT 改为 US-B，读回一致）→ 收尾执行延后的清理。
        self.consumeWindowSnapshot(environment)
        await environment.model.regionLockDeferredCleanupTask?.value
        let performedAfterConfirm = environment.recorder.performedCleanups
        XCTAssertTrue(
            performedAfterConfirm.contains { scopes in scopes.contains { $0.group == environment.branchName } },
            "确认轮收尾后按最终 now 判定执行延后的清理（选择已换 → 已撤销口径）")
    }

    // MARK: - 次要5：写盘失败中断时撤下通知不得丢弃

    private func makeOrchestrationEnvironment() async throws
    -> (model: AppViewModel, recorder: InterplayRecorder, configID: String) {
        _ = NSApplication.shared
        let home = self.registerHome()
        self.directories = WorkingDirectoryManager(homeDirectory: home)
        try self.directories.bootstrapDirectories()
        try FileManager.default.createDirectory(
            at: self.directories.configDirectoryURL, withIntermediateDirectories: true)
        let configURL = self.directories.configDirectoryURL.appendingPathComponent("wt-l3ab.yaml")
        try self.orchestrationYAML.data(using: .utf8)?.write(to: configURL, options: .atomic)
        try self.providerSub.data(using: .utf8)?.write(
            to: self.directories.rootDirectoryURL.appendingPathComponent("sub.yaml"), options: .atomic)
        self.isolateDefaults()

        let session = URLSession(configuration: .ephemeral)
        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: self.directories),
            configImportService: ConfigImportService())
        let dependencies = AppDependencies(
            processManager: RunningStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: configService,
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
                iconDirectory: self.directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: self.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        self.addTeardownBlock {
            model.cancelRegionLockBackgroundTasksForTesting()
        }
        configService.setConfigDirectory(self.directories.configDirectoryURL)
        _ = configService.reloadConfigs()
        configService.selectConfig(configURL)
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        let recorder = InterplayRecorder()
        model.regionLockEffectsOverride = recorder.effects(for: model)
        await model.regionLockHandle(
            .enable(group: "国外AI", option: "美国AI", country: "US"),
            effects: recorder.effects(for: model))
        await self.waitUntil("启用应完成到 locked") { model.regionLockState.phase == .locked }
        return (model, recorder, configID)
    }

    /// 保护未确认＋改锁＋写盘失败 → 通知撤下（统一出口追加的 retract 不随中断丢弃）。
    func testChangeLockWriteFailureStillRetractsProtectionNotice() async throws {
        let (model, recorder, _) = try await self.makeOrchestrationEnvironment()

        // 入「保护未确认」：扩充轮提交失联（admissionUpdate→controllerUnreachable）。
        recorder.runningContentOverride = { "stale-running-content" }
        recorder.submitOutcomes = [.unreachable(reason: "controller gone")]
        await model.regionLockRequestManualProbe()
        await self.waitUntil("应进入保护未确认") {
            model.regionLockState.phase == .protectionUnconfirmed
        }
        XCTAssertEqual(recorder.noticeTrace.filter { $0.hasPrefix("post:") }.count, 1, "进入即发通知")

        // 只让策略写盘失败：策略文件路径预置同名目录。
        let policyPath = self.directories.stateDirectoryURL
            .appendingPathComponent("region-lock-policy.json")
        try? FileManager.default.removeItem(at: policyPath)
        try FileManager.default.createDirectory(at: policyPath, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: policyPath) }

        await model.changeRegionLock(option: "日本AI", country: "jp")
        XCTAssertTrue(
            recorder.noticeTrace.contains { $0 == "retract" },
            "写盘失败中断时，末位的撤下通知意图仍执行（通知撤下不丢弃）")
    }

    /// 恢复旧锁路径写盘失败 → 通知撤下（同族路径：applySettled 收尾的 retract 不丢弃）。
    func testRestoreOldLockWriteFailureStillRetractsProtectionNotice() async throws {
        let (model, recorder, configID) = try await self.makeOrchestrationEnvironment()
        let policy = try XCTUnwrap(model.regionLockPolicyStore.policy(configID: configID))

        // 直接构造恢复旧锁路径的回填：保护未确认＋暂存旧策略＋写盘失败。
        model.regionLockState.phase = .protectionUnconfirmed
        model.regionLockControl.pendingRestorePolicy = policy
        let stateDirectory = self.directories.stateDirectoryURL
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: stateDirectory.path)
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755], ofItemAtPath: stateDirectory.path)
        }

        await model.regionLockHandle(
            .applySettled(
                reason: .lockChange,
                outcome: RegionLockApplyOutcome(result: .submitFailed(reason: "kernel rejected"))),
            effects: recorder.effects(for: model))
        XCTAssertTrue(
            recorder.noticeTrace.contains { $0 == "retract" },
            "恢复旧锁写盘失败中断时，末位的撤下通知意图仍执行（通知撤下不丢弃）")
    }
}

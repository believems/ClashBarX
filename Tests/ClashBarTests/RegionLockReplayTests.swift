import AppKit
import Foundation
import XCTest
@testable import ClashBar

// v1.5 件L L2.3b（CORE_UPGRADE_SPEC :333/:335）：启动后回放手选＋受限分支名称映射表消费。
// 覆盖：回放触发（会话代次判据）、.recovery 不记账、回放轮不建基线／不识别外部改选、
// 确认轮读回、守护闸时序、唤醒（代次未变）不回放、回滚（事务）路径结论、跳过路径
// （目标剔除／组缺失／账本损坏／纯远程）、失败徽标与连续两次汇总通知、无映射零影响
// 回归、映射正反向解析、switchProxy 经映射解析与账本原组名键。
// 独立评审修正（4 Important＋5 Minor）：I1 搜索过滤与节点标题同口径、I2 首检待核对
// 按原组名键查账本、I3 启动链（startCore）推进会话代次、I4 账本修订比较（时钟无关，
// 延后组下一份快照重试）、M1 同轮同名原组只计一次、M2 映射失效清零失败痕迹、
// M3 守护跳过锁定组及其映射名、M4 staleController 中止后下一份快照重触发、
// M5 default-selected 键按存在性消歧。

/// 内核分组夹具元组（名称／类型／当前选择／成员）。
typealias KernelGroupFixture = (name: String, type: String, now: String?, all: [String])

/// 改选 PUT 记录盒：URLSession 线程写入、主线程断言读取（NSLock 保护的测试替身，
/// 请求体经 body stream 读取——该路径 httpBody 为 nil）。
final class PutSwitchRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(group: String, target: String?)] = []

    func record(_ request: URLRequest) {
        guard request.httpMethod == "PUT", let url = request.url, url.path.hasPrefix("/proxies/") else { return }
        let decoded = url.path.removingPercentEncoding ?? url.path
        let group = String(decoded.dropFirst("/proxies/".count))
        var target: String?
        if let data = SelectionTestSupport.requestBody(request) {
            target = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["name"] as? String
        }
        self.lock.lock()
        self.entries.append((group, target))
        self.lock.unlock()
    }

    var all: [(group: String, target: String?)] {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.entries
    }

    func reset() {
        self.lock.lock()
        self.entries = []
        self.lock.unlock()
    }
}

@MainActor
final class RegionLockReplayTests: XCTestCase {
    private nonisolated(unsafe) var home: URL!
    private var notices: [(identifier: String, title: String, body: String)] = []
    /// 静态记录器：路由处理函数为 nonisolated，须脱离 MainActor 实例取用；
    /// 本类用例串行执行，无并发写竞争。
    private nonisolated static let putRecorder = PutSwitchRecorder()

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        Self.putRecorder.reset()
        super.tearDown()
    }

    // MARK: - 环境装配

    private struct ReplayEnvironment {
        let model: AppViewModel
        let configID: String
        let configPath: String
        let state: SelectionTestSupport.GroupSelectionState
        let groups: [KernelGroupFixture]
    }

    private func makeEnvironment(
        groups: [KernelGroupFixture],
        note: RegionRestrictionNote? = nil,
        delays: [String: [String: Int]] = [:],
        putFails: Bool = false,
        ledgerUserSelections: [String: String] = [:],
        launchChain: Bool = false,
        prober: ScriptedTunnelProber = ScriptedTunnelProber(outcomes: [.businessSucceeded, .businessSucceeded]),
        prepare: ((WorkingDirectoryManager) throws -> Void)? = nil) throws -> ReplayEnvironment
    {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.home = home
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        try prepare?(directories)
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
            proxies: [甲, 乙]
          - name: GOOGLE
            type: select
            proxies: [甲, 乙]
        """
        try sampleYAML.data(using: .utf8)!.write(to: URL(fileURLWithPath: configPath))

        // 评审 I3：启动链（startCore）会写偏好键——只点状恢复本次新增或改动，不留污染。
        if launchChain {
            let defaultsSnapshot = UserDefaults.standard.dictionaryRepresentation()
            self.addTeardownBlock { Self.restorePersistentDefaults(defaultsSnapshot) }
        }
        let state = SelectionTestSupport.GroupSelectionState(groups: groups)
        SelectionRouterURLProtocol.reset(
            Self.makeRouterHandler(
                groups: groups, state: state, delays: delays, putFails: putFails, launchChain: launchChain))

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SelectionRouterURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let configService = ConfigService(
            configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
            configImportService: ConfigImportService())
        configService.setConfigDirectory(directories.configDirectoryURL)
        let dependencies = AppDependencies(
            processManager: RunningStubCore(),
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
            tunnelProber: prober)
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        model.regionLockReplayNoticeSink = { [weak self] identifier, title, body in
            self?.notices.append((identifier, title, body))
        }
        if launchChain {
            model.configService.selectConfig(URL(fileURLWithPath: configPath))
            model.selectedConfigName = URL(fileURLWithPath: configPath).lastPathComponent
        }

        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        // 评审 I4：账本 user 记录须在登记运行产物（快照账本修订）之前落账——生产序
        // 是「输入所消费的账本代次」先于回放判定；ledgerUserSelections 表达该序。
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
            model: model, configID: configID, configPath: configPath, state: state, groups: groups)
    }

    /// 路由桩处理函数（评审 M4 中途换桩复用）：有状态改选＋测速＋分组读回；
    /// launchChain 增补启动链端点（就绪核验 /version、设置同步 /configs、
    /// /rules 核验与未知路径兜底）。
    private nonisolated static func makeRouterHandler(
        groups: [KernelGroupFixture],
        state: SelectionTestSupport.GroupSelectionState,
        delays: [String: [String: Int]],
        putFails: Bool,
        launchChain: Bool)
        -> @Sendable (URLRequest) -> Result<(Int, Data), SelectionRouterURLProtocol.RouterError>
    {
        let putRecorder = Self.putRecorder
        return { request in
            let method = request.httpMethod ?? "GET"
            let rawPath = request.url?.path ?? ""
            let path = rawPath.removingPercentEncoding ?? rawPath
            if method == "PUT", path.hasPrefix("/proxies/") {
                putRecorder.record(request)
                if putFails { return .failure(.badServer) }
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
            if launchChain {
                if method == "GET", path == "/version" {
                    return .success((200, Data(#"{"version":"v1.19.34"}"#.utf8)))
                }
                if method == "GET", path == "/configs" {
                    return .success((200, Data(#"{"mode":"rule","mixed-port":7890}"#.utf8)))
                }
                if method == "PATCH", path == "/configs" {
                    return .success((204, Data()))
                }
                if method == "GET", path == "/rules" {
                    return .success((200, Data(#"{"rules":[]}"#.utf8)))
                }
                return .success((200, Data("{}".utf8)))
            }
            return .failure(.badServer)
        }
    }

    /// 点状恢复：删掉本次新增键、改回被改动的键（不整体覆盖；启动链写偏好用）。
    private static func restorePersistentDefaults(_ snapshot: [String: Any]) {
        let current = UserDefaults.standard.dictionaryRepresentation()
        for key in current.keys where snapshot[key] == nil {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for (key, value) in snapshot {
            if let existing = current[key], String(describing: existing) != String(describing: value) {
                UserDefaults.standard.set(value, forKey: key)
            }
        }
    }

    /// 受限产物映射说明夹具：锁定组「国外AI」不换名；锁定选项「美国AI」→ AI 受限分支；
    /// 兄弟「日本AI」→ 共享副本；「香港」经提供者可解析（不换名）；D20 通用组「代理连接」
    /// 与「下载」收窄换名；「GOOGLE」未收窄；「排除组」被排除不收窄。
    /// nameMapping 缺省为空（走兜底推导；合成器全量导出的覆盖见
    /// testSubBranchNameMapping…与 builder 侧断言）。
    private func makeNote(
        fingerprint: String = "abc123",
        lockedGroup: String = "国外AI",
        nameMapping: [String: String] = [:]) -> RegionRestrictionNote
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
                .init(
                    kind: "resolvableViaProvider",
                    originalGroup: "香港",
                    branchName: nil,
                    admittedCount: 0,
                    reasons: []),
            ],
            generalGroups: [
                .init(
                    group: "代理连接",
                    manualTarget: nil,
                    sameCountryPathAvailable: true,
                    blocked: false,
                    excluded: false,
                    narrowed: true,
                    narrowedBranchName: "代理连接 [L2:\(fingerprint)]"),
                .init(
                    group: "下载",
                    manualTarget: nil,
                    sameCountryPathAvailable: true,
                    blocked: false,
                    excluded: false,
                    narrowed: true,
                    narrowedBranchName: "下载 [L2:\(fingerprint)]"),
                .init(
                    group: "GOOGLE",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: false,
                    narrowed: false,
                    narrowedBranchName: nil),
                .init(
                    group: "排除组",
                    manualTarget: nil,
                    sameCountryPathAvailable: nil,
                    blocked: false,
                    excluded: true,
                    narrowed: false,
                    narrowedBranchName: nil),
            ],
            conflicts: [],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [],
            inlineProviderName: "clashbar-region-lock-\(fingerprint)",
            storeSelectedDisabled: true,
            nameMapping: nameMapping)
    }

    /// 按取数令牌消费一份快照（now 取有状态选择盒的当前值，与读回一致；
    /// fixedByGroup 用于自动组固定识别夹具）。
    private func consume(_ environment: ReplayEnvironment, fixedByGroup: [String: String] = [:]) {
        let token = environment.model.nextProxyGroupsFetchToken()
        let proxies = environment.groups.map { group -> (String, ProxyGroup) in
            (
                group.name,
                ProxyGroup(
                    name: group.name,
                    type: group.type,
                    now: environment.state.now(for: group.name) ?? group.now,
                    all: group.all,
                    fixed: fixedByGroup[group.name]))
        }
        environment.model.consumeProxyGroupsSnapshot(
            ProxyGroupsResponse(proxies: Dictionary(uniqueKeysWithValues: proxies)),
            fetchToken: token)
    }

    private func replayRound(_ environment: ReplayEnvironment) async {
        await environment.model.regionLockReplayTask?.value
    }

    /// 全部改选 PUT（组名已解码，含请求体目标；经 NSLock 记录盒读取）。
    private func putSwitches() -> [(group: String, target: String?)] {
        Self.putRecorder.all
    }

    /// 日志断言不依赖本地化回退：以 model.tr 的同源输出做精确比较。
    private func logsContain(_ model: AppViewModel, expected: String) -> Bool {
        model.errorLogs.contains { $0.message == expected }
    }

    @discardableResult
    private func recordUserSelection(
        _ environment: ReplayEnvironment, group: String, target: String) -> ManualSelectionRecord
    {
        environment.model.manualSelectionStore.record(
            configID: environment.configID, group: group, target: target, origin: .user, inferred: false)!
    }

    // MARK: - 映射表正反向解析

    /// 正向（原组名→内核受限组名）：AI 受限分支＋D20 通用收窄分支＋共享副本；未映射与
    /// 经提供者可解析的条目按原名；锁定组自身不换名。
    func testMappingForwardResolution() throws {
        let mapping = try XCTUnwrap(RegionLockNameMapping.from(self.makeNote()))
        XCTAssertEqual(mapping.kernelName("美国AI"), "美国AI [L2:abc123]", "AI 受限分支")
        XCTAssertEqual(mapping.kernelName("日本AI"), "日本AI [L2c:abc123]", "共享副本")
        XCTAssertEqual(mapping.kernelName("代理连接"), "代理连接 [L2:abc123]", "D20 通用收窄分支")
        XCTAssertEqual(mapping.kernelName("下载"), "下载 [L2:abc123]", "D20 通用收窄分支")
        XCTAssertEqual(mapping.kernelName("国外AI"), "国外AI", "锁定组自身不换名")
        XCTAssertEqual(mapping.kernelName("GOOGLE"), "GOOGLE", "未收窄按原名")
        XCTAssertEqual(mapping.kernelName("排除组"), "排除组", "排除的组不改写")
        XCTAssertEqual(mapping.kernelName("香港"), "香港", "经提供者可解析不换名")
        XCTAssertEqual(mapping.kernelName("甲"), "甲", "节点名不参与组名映射")
    }

    /// 反向（内核受限组名→原组名，供界面与通知显示）：未映射按内核名。
    func testMappingReverseResolution() throws {
        let mapping = try XCTUnwrap(RegionLockNameMapping.from(self.makeNote()))
        XCTAssertEqual(mapping.originalName("美国AI [L2:abc123]"), "美国AI")
        XCTAssertEqual(mapping.originalName("代理连接 [L2:abc123]"), "代理连接")
        XCTAssertEqual(mapping.originalName("下载 [L2:abc123]"), "下载")
        XCTAssertEqual(mapping.originalName("GOOGLE"), "GOOGLE", "未映射按内核名显示")
        XCTAssertEqual(mapping.originalName("国外AI"), "国外AI")
        XCTAssertEqual(mapping.originalName("甲"), "甲")
    }

    /// note 为 nil（未启用／已解除锁定）时无映射。
    func testMappingNilWithoutNote() {
        XCTAssertNil(RegionLockNameMapping.from(nil))
        let emptyNote = RegionRestrictionNote(
            lockedGroup: "国外AI",
            lockedOption: "美国AI",
            lockedCountry: "US",
            rejected: false,
            rejectReason: nil,
            originalOptions: [],
            replacements: [],
            generalGroups: [],
            conflicts: [],
            sniffer: .init(performed: false, skippedReason: nil, removedReferences: [], unresolvableRemaining: []),
            readback: [],
            inlineProviderName: "clashbar-region-lock-abc123",
            storeSelectedDisabled: true,
            nameMapping: [:])
        XCTAssertNil(RegionLockNameMapping.from(emptyNote), "无可映射条目时视为未启用")
    }

    /// 完整 nameMapping 字段优先：受限树内部换名子组只有该字段覆盖；
    /// 字段为空时兜底推导（replacements／generalGroups）不含内部子组。
    func testNameMappingPreferredOverDerivedFallback() throws {
        let subBranchMapping: [String: String] = [
            "美国AI [L2:abc123]": "美国AI",
            "美国池 [L2:abc123]": "美国池",
        ]
        let withField = try XCTUnwrap(
            RegionLockNameMapping.from(self.makeNote(nameMapping: subBranchMapping)))
        XCTAssertEqual(withField.originalName("美国池 [L2:abc123]"), "美国池", "完整字段覆盖受限树内部子组")
        XCTAssertEqual(withField.kernelName("美国池"), "美国池 [L2:abc123]")

        let fallback = try XCTUnwrap(RegionLockNameMapping.from(self.makeNote()))
        XCTAssertEqual(
            fallback.originalName("美国池 [L2:abc123]"),
            "美国池 [L2:abc123]",
            "兜底推导不含受限树内部子组（按内核名）")
    }

    /// 同名原组映射到受限分支与共享副本两个受限名（双映射）：反查完整（两者都显示
    /// 原组名）；正向按目标组当前成员消歧，多值候选齐全。
    func testDualMappedOriginalDisambiguatesByMembers() throws {
        let dualMapping: [String: String] = [
            "美国AI [L2:abc123]": "美国AI",
            "美国AI [L2c:abc123]": "美国AI",
        ]
        let mapping = try XCTUnwrap(RegionLockNameMapping.from(self.makeNote(nameMapping: dualMapping)))
        XCTAssertEqual(mapping.originalName("美国AI [L2:abc123]"), "美国AI", "受限分支反查")
        XCTAssertEqual(mapping.originalName("美国AI [L2c:abc123]"), "美国AI", "共享副本反查（双映射完整）")
        XCTAssertEqual(
            mapping.kernelName("美国AI", members: ["美国AI [L2c:abc123]", "DIRECT"]),
            "美国AI [L2c:abc123]",
            "按组成员消歧取共享副本")
        XCTAssertEqual(
            mapping.kernelName("美国AI", members: ["美国AI [L2:abc123]"]),
            "美国AI [L2:abc123]",
            "按组成员消歧取受限分支")
        XCTAssertEqual(
            Set(mapping.kernelNames("美国AI")),
            ["美国AI [L2:abc123]", "美国AI [L2c:abc123]"],
            "多值候选齐全（记录重键等消费）")
    }

    // MARK: - 完整映射消费：受限树内部子组（裁决点 2）

    /// 多级受限树的子分支：界面显示原组名（组行与当前节点共用反查）；改选入口组名
    /// 直传内核名（精确到行所在实例）、目标传原目标名——PUT 落内核受限名、账本键
    /// 与目标键均为原组名。
    func testSubBranchDisplaysOriginalNameAndLedgerKey() async throws {
        let groups: [KernelGroupFixture] = [
            ("国外AI", "Selector", "美国AI [L2:abc123]", ["美国AI [L2:abc123]"]),
            ("美国AI [L2:abc123]", "Selector", "美国池 [L2:abc123]", ["美国池 [L2:abc123]", "US-A"]),
            ("美国池 [L2:abc123]", "Selector", "US-A", ["US-A", "US-B"]),
        ]
        let note = self.makeNote(nameMapping: [
            "美国AI [L2:abc123]": "美国AI",
            "美国池 [L2:abc123]": "美国池",
        ])
        let environment = try self.makeEnvironment(groups: groups, note: note)
        // 先消费一轮快照（无 user 记录 → 回放轮为空 → 正常建基线），避免改选后的
        // 刷新触发回放轮干扰 PUT 计数。
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        environment.model.proxyGroups = groups.map {
            ProxyGroup(name: $0.name, type: $0.type, now: $0.now, all: $0.all)
        }

        // 界面显示原组名（组行名称与当前节点共用 regionLockDisplayName）。
        XCTAssertEqual(environment.model.regionLockDisplayName("美国池 [L2:abc123]"), "美国池")
        XCTAssertEqual(environment.model.regionLockDisplayName("美国AI [L2:abc123]"), "美国AI")

        // 目标为映射名（子分支）：按组成员消歧后 PUT 内核受限名，账本目标键为原组名。
        await environment.model.switchProxy(group: "美国AI [L2:abc123]", target: "美国池")
        // 目标为未映射节点名：按原名 PUT。
        await environment.model.switchProxy(group: "美国池 [L2:abc123]", target: "US-B")

        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 2)
        XCTAssertEqual(switches[0].group, "美国AI [L2:abc123]", "组名直传内核名")
        XCTAssertEqual(switches[0].target, "美国池 [L2:abc123]", "目标经映射解析为受限子分支名")
        XCTAssertEqual(switches[1].group, "美国池 [L2:abc123]")
        XCTAssertEqual(switches[1].target, "US-B", "未映射目标按原名")

        let records = environment.model.manualSelectionStore.records(configID: environment.configID)
        XCTAssertEqual(records["美国AI"]?.target, "美国池", "账本键与目标键均为原组名")
        XCTAssertEqual(records["美国池"]?.target, "US-B")
        XCTAssertNil(records["美国池 [L2:abc123]"], "不落内核组名键")
    }

    // MARK: - 快照消费键统一：外部改选识别／固定 pin／首检提示（裁决点 1）

    /// 锁定期外部面板改选受限组：推断 user 落账键为原组名；回默认项清除原组名键的
    /// 推断记录；无内核组名键条目。
    func testExternalChangeDuringLockRecordsUnderOriginalGroupKey() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        // 外部改选（甲 → 乙，乙非默认项＝原成员首项 甲）：推断 user 落原组名键。
        environment.state.setNow("乙", for: "代理连接 [L2:abc123]")
        self.consume(environment)
        let records = environment.model.manualSelectionStore.records(configID: environment.configID)
        XCTAssertEqual(records["代理连接"]?.target, "乙", "外部改选识别落账键为原组名")
        XCTAssertEqual(records["代理连接"]?.inferred, true)
        XCTAssertNil(records["代理连接 [L2:abc123]"], "不落内核组名键")

        // 回默认项：清除原组名键的推断记录。
        environment.state.setNow("甲", for: "代理连接 [L2:abc123]")
        self.consume(environment)
        XCTAssertNil(
            environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接"],
            "回默认项清除原组名键的推断记录")
    }

    /// 锁定期自动组固定（pin）：推断 user 落账键为原组名、固定值经映射反查为目标键。
    func testAutoGroupPinDuringLockRecordsUnderOriginalGroupKey() throws {
        let groups: [KernelGroupFixture] = [
            ("美国池 [L2:abc123]", "url-test", "US-A", ["US-A", "US-B"]),
        ]
        let note = self.makeNote(nameMapping: ["美国池 [L2:abc123]": "美国池"])
        let environment = try self.makeEnvironment(groups: groups, note: note)

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment, fixedByGroup: ["美国池 [L2:abc123]": "US-B"])

        let records = environment.model.manualSelectionStore.records(configID: environment.configID)
        XCTAssertEqual(records["美国池"]?.target, "US-B", "pin 落账键为原组名")
        XCTAssertEqual(records["美国池"]?.origin, .user)
        XCTAssertEqual(records["美国池"]?.inferred, true)
        XCTAssertNil(records["美国池 [L2:abc123]"], "不落内核组名键")
    }

    /// 锁定期首检提示：候选判定按原组名键查账本（既有记录不再误触发）；「保留」
    /// 落账键为原组名。
    func testFirstCheckPromptDuringLockUsesOriginalLedgerKey() throws {
        let groups: [KernelGroupFixture] = [
            ("美国AI [L2:abc123]", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertEqual(
            environment.model.manualSelectionFirstCheckPrompt?.group,
            "美国AI [L2:abc123]",
            "提示条键与快照组名一致（内核名）")

        environment.model.confirmManualSelectionFirstCheck(keep: true)
        let records = environment.model.manualSelectionStore.records(configID: environment.configID)
        XCTAssertEqual(records["美国AI"]?.target, "甲", "「保留」落账键为原组名")
        XCTAssertNil(records["美国AI [L2:abc123]"])

        // 原组名键的既有记录存在 → 不再触发首检提示。
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertNil(
            environment.model.manualSelectionFirstCheckPrompt,
            "原组名键的既有记录不再误触发首检提示")
    }

    /// 评审 I2：按「改选」忽略首检后，待核对集合按原组名键查账本——锁定期外部改选
    /// 识别落原组名键（「美国AI」）后 pending 即清（旧口径查内核名键会永远挂起，
    /// 守护对该组长期停手）；守护恢复可改选（回归口径）。
    func testDismissedFirstCheckPendingClearsOnOriginalKeyRecord() async throws {
        let groups: [KernelGroupFixture] = [
            ("美国AI [L2:abc123]", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertEqual(
            environment.model.manualSelectionFirstCheckPrompt?.group,
            "美国AI [L2:abc123]",
            "前置：首检提示挂起")

        // 「改选」：本会话隐藏提示条，该组在产生组记录前暂停自动改选。
        environment.model.confirmManualSelectionFirstCheck(keep: false)
        XCTAssertEqual(
            environment.model.manualSelectionPendingFirstCheckGroups,
            ["美国AI [L2:abc123]"],
            "前置：忽略后无记录时仍在待核对集合（内核名键）")

        // 锁定期外部改选（甲 → 乙）：识别推断 user 落原组名键。
        environment.state.setNow("乙", for: "美国AI [L2:abc123]")
        self.consume(environment)
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["美国AI"]?.target,
            "乙",
            "外部改选落原组名键")
        XCTAssertTrue(
            environment.model.manualSelectionPendingFirstCheckGroups.isEmpty,
            "评审 I2：按原组名键查到记录，待核对集合清空")

        // 守护恢复：该组不再因待核对而停手（当前项乙可用 → 不改选；关键是闸放行）。
        environment.model.proxyGroups = groups.map {
            ProxyGroup(name: $0.name, type: $0.type, now: environment.state.now(for: $0.name) ?? $0.now, all: $0.all)
        }
        await environment.model.proxyGuardRecover(initialEvidence: ["美国AI [L2:abc123]"])
        XCTAssertTrue(
            self.logsContain(environment.model, expected: environment.model.tr("app.proxyguard.recovered")),
            "守护走完改选决策（首检闸已放行，非提前返回）")
        XCTAssertEqual(
            self.putSwitches().filter { $0.group == "美国AI [L2:abc123]" }.count,
            0,
            "当前项可用：守护不改选该组（只验证闸不再拦）")
    }

    // MARK: - 回放触发与 .recovery 不记账

    /// 会话代次推进后的首份快照触发回放：组名与目标经映射解析后 PUT 到内核受限组名；
    /// origin＝.recovery 不记账（账本记录原样：来源 user、目标与修订不变，且不产生
    /// 以内核组名为键的新记录）；回放轮不建基线。
    func testFirstSnapshotAfterSessionChangeReplaysWithRecoveryOrigin() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("GOOGLE", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])
        let recordBefore = environment.model.manualSelectionStore
            .records(configID: environment.configID)["代理连接"]

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertNil(environment.model.manualSelectionBaseline, "回放轮不建基线")
        await self.replayRound(environment)

        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1, "只回放一次")
        XCTAssertEqual(switches.first?.group, "代理连接 [L2:abc123]", "组名经映射解析为受限组名")
        XCTAssertEqual(switches.first?.target, "甲")

        let records = environment.model.manualSelectionStore.records(configID: environment.configID)
        XCTAssertEqual(records["代理连接"], recordBefore, "回放不记账：user 记录原样保留")
        XCTAssertNil(records["代理连接 [L2:abc123]"], "不新建以内核组名为键的记录")
    }

    /// 重载（会话代次再次推进）后同样回放。
    func testReloadSessionChangeTriggersReplayAgain() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(self.putSwitches().count, 1)

        // 重载：代次推进 + 内核复位（now 回到乙）。
        environment.state.setNow("乙", for: "代理连接 [L2:abc123]")
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 2, "重载后再次回放")
        XCTAssertEqual(self.putSwitches().last?.target, "甲")
    }

    /// 回放轮跳过固定自动组识别（不落 pin 记录）；确认后恢复固定识别。
    func testReplayRoundSkipsAutoGroupPinRecording() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("Auto", "Fallback", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        // 触发轮：Fallback 组读回 fixed＝乙（固定证据），但本快照被回放占用，不记 pin。
        environment.state.setNow("乙", for: "Auto")
        self.consume(environment, fixedByGroup: ["Auto": "乙"])
        await self.replayRound(environment)
        XCTAssertNil(environment.model.manualSelectionStore.records(configID: environment.configID)["Auto"], "回放轮不识别固定")

        // 确认轮同样占用（基线重建）；下一份快照起恢复固定识别。
        self.consume(environment, fixedByGroup: ["Auto": "乙"])
        self.consume(environment, fixedByGroup: ["Auto": "乙"])
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["Auto"]?.target,
            "乙",
            "确认后恢复正常消费（固定识别）")
    }

    // MARK: - 确认轮：读回、基线、徽标、守护闸

    /// 下一份快照读回确认：目标一致清除标记并建立基线；再下一份快照恢复正常消费
    /// （外部改选识别生效）。
    func testConfirmationSnapshotBuildsBaselineAndResumesNormalConsumption() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("GOOGLE", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        XCTAssertTrue(environment.model.isRegionLockReplayConfirmationPending, "确认前守护闸在位")

        self.consume(environment)
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "确认轮从本快照重建基线")
        XCTAssertTrue(environment.model.regionLockReplayPendingConfirmations.isEmpty)
        XCTAssertFalse(environment.model.isRegionLockReplayConfirmationPending, "确认后守护闸放行")
        XCTAssertNil(
            environment.model.manualSelectionStore.records(configID: environment.configID)["GOOGLE"],
            "确认轮不识别外部改选（previous 为 nil）")

        // 正常消费恢复：GOOGLE 的 now 变化被识别为外部改选（推断 user）。
        environment.state.setNow("乙", for: "GOOGLE")
        self.consume(environment)
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["GOOGLE"]?.target,
            "乙",
            "基线建立后外部改选识别恢复")
    }

    /// 唤醒但内核进程未曾退出（会话代次未推进）时不回放：同一代次的后续快照不再触发。
    func testSameGenerationSnapshotsDoNotReplayAgain() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        let generation = environment.model.proxySelectionSessionGeneration
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(self.putSwitches().count, 1)

        // 唤醒路径不触碰会话代次（无 clearProxyPresentation、无配置提交）：后续快照不回放。
        for _ in 0..<3 {
            self.consume(environment)
        }
        XCTAssertEqual(environment.model.proxySelectionSessionGeneration, generation, "唤醒不推进会话代次")
        XCTAssertEqual(self.putSwitches().count, 1, "代次未变不再回放")
    }

    /// 回滚（件B 事务恢复）路径结论：teardownManagedCoreOnce 不推进会话代次、事务靠
    /// restoreProxySelectionSnapshotIfDrifted（停核前快照、内核组名、origin＝.recovery）自恢复；
    /// 事务重推产物后代次未变且已回放 → 不再触发回放（.recovery 不记账由前述用例证明）。
    func testTransactionPathDoesNotAdvanceSessionAndDoesNotReplay() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        let putCountAfterFirstRound = self.putSwitches().count
        let generation = environment.model.proxySelectionSessionGeneration

        // 事务停核单次段（teardown 不调 clearProxyPresentation）。
        await environment.model.teardownManagedCoreOnce(reason: "core upgrade")
        XCTAssertEqual(environment.model.proxySelectionSessionGeneration, generation, "事务停核不推进会话代次")

        // 事务用冻结产物重启并重新登记运行记录（映射随之恢复）。
        var launch = CoreLaunchConfig(path: environment.configPath, workingDirectory: nil, overrideContent: nil)
        launch.isRegionLocked = true
        launch.regionLockMapping = self.makeNote()
        environment.model.recordRunningLaunch(launch: launch, sourcePath: environment.configPath, content: nil)
        environment.state.setNow("乙", for: "代理连接 [L2:abc123]")
        self.consume(environment)
        await self.replayRound(environment)
        XCTAssertEqual(
            self.putSwitches().count,
            putCountAfterFirstRound,
            "事务路径不重放（恢复由 restoreProxySelectionSnapshotIfDrifted 承担）")
    }

    /// 评审 I3：startCore 整链（启动／崩溃自启）在登记运行产物前推进会话代次——
    /// 内核进程已换代，选择会话随之换代；带映射的下一份快照触发回放（启动链自身
    /// 无策略合成，映射由锁定期登记恢复表达）。launchCore 的同口径插入行与其代码
    /// 位置（/rules 核验后、紧邻 recordRunningLaunch）由源码行级核验：本用例钉死
    /// startCore 侧语义，launchCore 侧共用同一插入行（AppViewModel+Lifecycle）。
    func testStartCoreAdvancesSessionAndFirstSnapshotReplays() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, ledgerUserSelections: ["代理连接": "甲"], launchChain: true)

        // 启动链（路由桩含 /version、/configs、/rules）：I3 插入行推进选择会话代次。
        let generationBefore = environment.model.proxySelectionSessionGeneration
        await environment.model.startCore(trigger: .manual)
        XCTAssertGreaterThan(
            environment.model.proxySelectionSessionGeneration,
            generationBefore,
            "评审 I3：startCore 推进选择会话代次（内核进程已换代）")
        XCTAssertNil(environment.model.runningLaunch?.launch.regionLockMapping, "启动链无策略合成：登记不含映射")
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "就绪刷新（映射为空）正常消费建基线")
        XCTAssertEqual(self.putSwitches().count, 0, "启动链本身不下发回放（映射未挂上）")

        // 锁定期登记恢复（映射挂上；快照含账本记录 → 修订不晚于输入）：代次尚未回放
        // → 下一份快照触发回放。
        var launch = CoreLaunchConfig(path: environment.configPath, workingDirectory: nil, overrideContent: nil)
        launch.isRegionLocked = true
        launch.regionLockMapping = self.makeNote()
        environment.model.recordRunningLaunch(launch: launch, sourcePath: environment.configPath, content: nil)
        self.consume(environment)
        XCTAssertNotNil(environment.model.regionLockReplayTask, "代次推进后的首份带映射快照触发回放")
        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 1)
        XCTAssertEqual(self.putSwitches().first?.group, "代理连接 [L2:abc123]")
        XCTAssertEqual(self.putSwitches().first?.target, "甲")
    }

    // MARK: - 失败与通知

    /// 回放请求失败／读回不一致：确认轮标「选择未恢复」（徽标）；同一组连续两次回放
    /// 失败纳入通知中心汇总提示，且后续失败仍用同一标识符（相互替换不堆叠）。
    func testConsecutiveFailuresMarkBadgeAndNotifyWithSameIdentifier() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), putFails: true,
            ledgerUserSelections: ["代理连接": "甲"])
        let kernelGroup = ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["甲", "乙"])

        func runFailingRound() async {
            environment.model.noteProxySelectionSessionChanged()
            self.consume(environment)
            await self.replayRound(environment)
            self.consume(environment)
        }

        await runFailingRound()
        XCTAssertEqual(
            environment.model.manualSelectionBadge(for: kernelGroup),
            .selectionNotRestored,
            "单组回放失败：代理页组行显示「选择未恢复」")
        XCTAssertTrue(self.notices.isEmpty, "首次失败不通知")
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures["代理连接"], 1, "连续失败计数累计")

        await runFailingRound()
        XCTAssertEqual(self.notices.count, 1, "连续两次失败发一次汇总通知")
        XCTAssertEqual(self.notices[0].identifier, regionLockReplayUnrestoredNotificationIdentifier)
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures["代理连接"], 2, "连续计数到阈值")

        await runFailingRound()
        XCTAssertEqual(self.notices.count, 2, "后续失败仍纳入汇总提示")
        XCTAssertEqual(self.notices[1].identifier, self.notices[0].identifier, "同标识符相互替换不堆叠")
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures["代理连接"], 3, "失败计数继续累计")

        // 通知内容（tr 格式化的组名清单）在测试进程内 tr 回退为 key，无法断言文案；
        // 内容正确性由计数与标识符承载（本地化键值本身由 LocalizationFilesTests 保证）。
        // 回放失败不改账本记录、不弹窗（记录目标保持 甲）。
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接"]?.target,
            "甲")
    }

    /// 评审 M1：连续失败按轮次累计——同轮内同名原组的多个受限实例（双映射：原组名键
    /// 记录＋内核名键的遗留记录，两条 entry 反查同落「美国AI」）各失败一次只计一次；
    /// 通知阈值按轮次到达（旧口径单轮计 2 会提前触发通知）。
    func testDualMappedOriginalsCountOneFailurePerRound() async throws {
        let groups: [KernelGroupFixture] = [
            ("美国AI [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("美国AI [L2c:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let note = self.makeNote(nameMapping: [
            "美国AI [L2:abc123]": "美国AI",
            "美国AI [L2c:abc123]": "美国AI",
        ])
        let environment = try self.makeEnvironment(
            groups: groups, note: note, putFails: true,
            ledgerUserSelections: ["美国AI": "甲", "美国AI [L2c:abc123]": "甲"])

        // 第一轮：两分支各失败 → 同名原组只计一次。
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertEqual(environment.model.regionLockReplayTaskInFlight, true, "前置：回放轮在途")
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(
            environment.model.regionLockReplayConsecutiveFailures["美国AI"],
            1,
            "同轮同名原组双分支失败只计一次")
        XCTAssertNil(
            environment.model.regionLockReplayConsecutiveFailures["美国AI [L2c:abc123]"],
            "计数按反查原组名键，不落内核名键")
        XCTAssertTrue(self.notices.isEmpty, "单轮计一次未达「连续两次」口径")

        // 第二轮（会话再推进）：跨轮累计到阈值才发通知。
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures["美国AI"], 2)
        XCTAssertEqual(self.notices.count, 1, "跨轮累计到阈值才发通知")
    }

    /// 「选择未恢复」徽标仅在映射有效期间展示（解除锁定后按原名，不再显示回放标记）。
    func testNotRestoredBadgeRequiresActiveMapping() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), putFails: true,
            ledgerUserSelections: ["代理连接": "甲"])
        let kernelGroup = ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["甲", "乙"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(environment.model.manualSelectionBadge(for: kernelGroup), .selectionNotRestored)

        environment.model.clearRunningLaunch()
        XCTAssertNil(environment.model.manualSelectionBadge(for: kernelGroup), "映射失效后不显示回放徽标")
    }

    /// 评审 M2：映射失效（清运行产物）不仅隐藏徽标，还清零连续失败计数与「未恢复」
    /// 标记——新一轮锁定期的失败从 1 重新累计，不叠加旧值。
    func testMappingInactiveClearsFailureCountersAndMarks() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), putFails: true,
            ledgerUserSelections: ["代理连接": "甲"])

        func runFailingRound() async {
            environment.model.noteProxySelectionSessionChanged()
            self.consume(environment)
            await self.replayRound(environment)
            self.consume(environment)
        }

        await runFailingRound()
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures["代理连接"], 1, "前置：首轮失败计数 1")
        XCTAssertEqual(environment.model.regionLockSelectionNotRestored, ["代理连接"], "前置：标记在位")

        // 清运行产物（停核收尾）：M2 清零回放痕迹。
        environment.model.clearRunningLaunch()
        XCTAssertTrue(environment.model.regionLockReplayConsecutiveFailures.isEmpty, "计数清零")
        XCTAssertTrue(environment.model.regionLockSelectionNotRestored.isEmpty, "标记清零")
        XCTAssertEqual(environment.model.regionLockReplayDeferredGroups, [], "延后集合清空")

        // 重新挂上映射（新锁定期登记）：失败从 1 重新累计（不叠加旧值）。
        var launch = CoreLaunchConfig(path: environment.configPath, workingDirectory: nil, overrideContent: nil)
        launch.isRegionLocked = true
        launch.regionLockMapping = self.makeNote()
        environment.model.recordRunningLaunch(launch: launch, sourcePath: environment.configPath, content: nil)
        await runFailingRound()
        XCTAssertEqual(
            environment.model.regionLockReplayConsecutiveFailures["代理连接"],
            1,
            "新锁定期从 1 重新累计（不叠加旧值）")
    }

    /// 评审 M4：staleController 自愈——回放在途时控制器换代（读回组消失）→ 中止本轮
    /// （在途标记与待确认复位）；复位代次标记后下一份快照重新触发回放（手选不丢）。
    func testStaleControllerAbortsRoundAndRetriggersNextSnapshot() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertNotNil(environment.model.regionLockReplayTask, "前置：回放任务在途")

        // 在途回放的读回组消失（内核换代：配置已变）→ staleController 中止＋复位。
        SelectionRouterURLProtocol.reset(
            Self.makeRouterHandler(
                groups: [],
                state: environment.state,
                delays: [:],
                putFails: false,
                launchChain: false))
        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 1, "中止前该组 PUT 已发出")
        XCTAssertFalse(environment.model.regionLockReplayTaskInFlight, "在途标记复位")
        XCTAssertTrue(environment.model.regionLockReplayPendingConfirmations.isEmpty, "待确认清空")
        XCTAssertEqual(
            environment.model.regionLockReplayedSessionGeneration,
            environment.model.proxySelectionSessionGeneration - 1,
            "代次标记复位（本代次可重新触发）")
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures, [:], "中止不计失败")

        // 恢复正常应答：下一份快照重新触发回放轮（同代次重放）。
        SelectionRouterURLProtocol.reset(
            Self.makeRouterHandler(
                groups: groups, state: environment.state, delays: [:], putFails: false, launchChain: false))
        self.consume(environment)
        XCTAssertNotNil(environment.model.regionLockReplayTask, "代次复位 → 下一份快照重新触发")
        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 2, "重试轮再次下发")
        XCTAssertEqual(self.putSwitches().last?.target, "甲", "手选不丢")

        // 确认轮收口（读回一致）。
        self.consume(environment)
        XCTAssertTrue(environment.model.regionLockReplayPendingConfirmations.isEmpty)
        XCTAssertFalse(environment.model.isRegionLockReplayConfirmationPending)
        XCTAssertEqual(environment.model.regionLockReplayConsecutiveFailures, [:], "未计入失败")
    }

    // MARK: - 跳过路径

    /// 手选目标不在该组当前成员内（已被准入剔除或组外目标）：跳过不下发并记日志（不含节点地址）。
    func testExcludedTargetSkippedWithLog() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "丙"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "组外目标不下发")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_target_missing", "代理连接")))
    }

    /// 组不在当前内核分组内（原组名不可解析或已移除）：跳过并记日志。
    func testMissingGroupSkippedWithLog() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["不存在组": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty)
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_group_missing", "不存在组")))
    }

    /// 评审 I4（替换墙钟口径）：账本修订晚于本次运行输入快照（或快照无该组而账本有）→
    /// 该组延后、当轮不下发并记日志（时钟无关：记录与登记同秒发生，行为仅由修订比较
    /// 决定）；延后组不丢——下一份快照重试（:333「待下一轮快照重试」），确认轮后收口。
    func testRecordNewerThanInputDeferredAndRetriedNextSnapshot() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        // 记录晚于输入：先登记映射（快照为空账本），再写账本（修订晚于快照）。
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

        environment.model.noteProxySelectionSessionChanged()
        // 触发轮：延后一组，无 PUT，正常消费建基线。
        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "延后组当轮不下发（保留内核默认选择）")
        XCTAssertEqual(environment.model.regionLockReplayDeferredGroups, ["代理连接"], "延后集合记该组")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_deferred_record", "代理连接")),
            "延后记日志（不含节点地址）")
        XCTAssertNil(environment.model.regionLockReplayTask, "无回放任务")
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "正常消费照旧建基线")

        // 下一份快照重试：按当前账本回放。
        self.consume(environment)
        XCTAssertNotNil(environment.model.regionLockReplayTask, "延后重试轮发起任务")
        await self.replayRound(environment)
        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1, "重试轮下发")
        XCTAssertEqual(switches.first?.group, "代理连接 [L2:abc123]")
        XCTAssertEqual(switches.first?.target, "甲")
        XCTAssertEqual(environment.model.regionLockReplayDeferredGroups, [], "延后集合已清")

        // 再下一份快照确认收口。
        self.consume(environment)
        XCTAssertTrue(environment.model.regionLockReplayPendingConfirmations.isEmpty)
        XCTAssertFalse(environment.model.isRegionLockReplayConfirmationPending)
    }

    /// 评审 I4：记录修订不晚于输入快照（登记时已在账本）→ 触发轮直接回放，不延后；
    /// 与上一用例合看＝行为仅由修订比较决定，与写入时刻的墙钟无关。
    func testRecordNotNewerThanInputReplaysDirectly() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertNotNil(environment.model.regionLockReplayTask, "不延后：触发轮直接发起任务")
        XCTAssertEqual(environment.model.regionLockReplayDeferredGroups, [], "不进延后集合")

        await self.replayRound(environment)
        XCTAssertEqual(self.putSwitches().count, 1)
        XCTAssertEqual(self.putSwitches().first?.target, "甲")
    }

    /// 手选账本损坏：整轮跳过并记告警一次（不修复、不重建），后续轮不再重复告警。
    func testLedgerCorruptedSkipsRoundAndAlertsOnce() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote()) { directories in
            // 装配前写入损坏账本：store 构造期加载失败、isLedgerCorrupted＝true。
            try Data("not-json".utf8).write(
                to: directories.stateDirectoryURL.appendingPathComponent("manual-selections.json"))
        }
        XCTAssertTrue(environment.model.manualSelectionLedgerCorrupted, "前置：账本损坏态已加载")

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "损坏时整轮跳过")
        XCTAssertNil(environment.model.regionLockReplayTask, "不发起回放任务")
        let alertCount = environment.model.errorLogs
            .filter { $0.message == environment.model.tr("log.region_lock.replay_ledger_corrupted") }
            .count
        XCTAssertEqual(alertCount, 1, "只告警一次")

        // 下一轮（会话再次推进）同样跳过，不再重复告警。
        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        self.consume(environment)
        XCTAssertEqual(
            environment.model.errorLogs
                .filter { $0.message == environment.model.tr("log.region_lock.replay_ledger_corrupted") }
                .count,
            1)
    }

    /// 纯远程目标不回放（远程会话无本地账本与本地映射）。
    func testPureRemoteTargetDoesNotReplay() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(), ledgerUserSelections: ["代理连接": "甲"])
        let machine = RemoteMachine(name: "remote", host: "10.0.0.2", port: 9090)
        environment.model.remoteMachineStore.addMachine(machine)
        environment.model.remoteMachineStore.activeTargetID = machine.id
        XCTAssertTrue(environment.model.isRemoteTarget)

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertTrue(self.putSwitches().isEmpty, "纯远程不回放")
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "远程快照正常建基线")
    }

    /// 无映射（未启用／已解除锁定／产物不带映射）时与既有行为完全一致：首份快照直接
    /// 建基线，第二份快照起外部改选识别照常（改选到非默认项才记 user）。
    func testNoMappingKeepsExistingBehavior() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups)

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        XCTAssertNotNil(environment.model.manualSelectionBaseline, "无映射：首份快照直接建基线（零影响）")
        environment.state.setNow("乙", for: "代理连接")
        self.consume(environment)
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接"]?.target,
            "乙",
            "无映射：外部改选识别照常")
        XCTAssertTrue(self.putSwitches().isEmpty, "无映射不回放")
    }

    // MARK: - 守护闸（时序钉死）

    /// 守护在回放期不改选任何组：守护自取的新鲜快照即触发回放轮（读实况后发现仍在
    /// 回放期即返回并记日志）；确认轮之后守护恢复改选（auto 记账落原组名键）。
    func testGuardDeferredDuringReplayAndProceedsAfterConfirmation() async throws {
        let groups: [KernelGroupFixture] = [
            ("下载 [L2:abc123]", "Selector", "甲", ["甲", "丙"]),
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        // 「代理连接」有手选 → 回放轮非空；「下载」无手选 → 守护可改选的组。
        let environment = try self.makeEnvironment(
            groups: groups,
            note: self.makeNote(),
            delays: [
                "下载 [L2:abc123]": ["甲": 0, "丙": 100],
                "代理连接 [L2:abc123]": ["甲": 100, "乙": 100],
            ],
            ledgerUserSelections: ["代理连接": "甲"])

        environment.model.noteProxySelectionSessionChanged()
        // 守护自取新鲜快照（refreshProxyGroups → consumeProxyGroupsSnapshot）触发回放轮。
        await environment.model.proxyGuardRecover(initialEvidence: ["下载 [L2:abc123]"])
        // 回放任务在守护的挂起点间调度，守护返回时可能仍在途（PUT 未落）——显式
        // await 收束后再断言（生产环境轮询间隔提供了该等待；测试以显式 await 等价表达）。
        await self.replayRound(environment)

        let switches = self.putSwitches()
        XCTAssertEqual(
            switches.filter { $0.group == "下载 [L2:abc123]" }.count,
            0,
            "回放期守护不改选任何组")
        XCTAssertEqual(
            switches.filter { $0.group == "代理连接 [L2:abc123]" }.count,
            1,
            "回放任务本身仍下发（组名受限名、目标＝手选）")
        XCTAssertEqual(switches.last?.target, "甲")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_guard_deferred")),
            "回放期守护返回并记日志")

        // 确认轮：读回一致（PUT 已生效）→ 守护闸放行。await 收束回放任务
        // （生产环境轮询间隔提供了该等待；测试以显式 await 等价表达）。
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertFalse(environment.model.isRegionLockReplayConfirmationPending)

        await environment.model.proxyGuardRecover(initialEvidence: ["下载 [L2:abc123]"])
        let afterSwitches = self.putSwitches()
        XCTAssertEqual(
            afterSwitches.filter { $0.group == "下载 [L2:abc123]" }.count,
            1,
            "确认后守护恢复改选（当前项不可用 → 丙）")
        XCTAssertEqual(afterSwitches.last?.target, "丙")
        // 守护改选记 auto，账本落原组名键。
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["下载"]?.origin,
            .auto)
        XCTAssertNil(
            environment.model.manualSelectionStore.records(configID: environment.configID)["下载 [L2:abc123]"],
            "守护 auto 记账不经内核组名键")
    }

    /// 评审 M3：守护显式跳过锁定组及其映射到的受限名——锁定组的有效选项由地区锁
    /// 管理，守护不得触碰（当前项不可用时保留，不改选可用项）。锁定组名取非 AI
    /// 名（「专线」）以排除首检提示与手选闸的干扰：无 M3 闸时守护会把不可用当前
    /// 项改选到可用项丙，有闸则不触碰。
    func testGuardSkipsLockedGroupAndMappedNames() async throws {
        let groups: [KernelGroupFixture] = [
            ("专线 [L2:abc123]", "Selector", "甲", ["甲", "丙"]),
        ]
        let note = self.makeNote(
            lockedGroup: "专线", nameMapping: ["专线 [L2:abc123]": "专线"])
        let environment = try self.makeEnvironment(
            groups: groups,
            note: note,
            delays: ["专线 [L2:abc123]": ["甲": 0, "丙": 100]])

        await environment.model.proxyGuardRecover(initialEvidence: ["专线 [L2:abc123]"])
        XCTAssertEqual(
            self.putSwitches().filter { $0.group == "专线 [L2:abc123]" }.count,
            0,
            "评审 M3：锁定组映射到的受限名不被守护改选（当前项甲不可用也保留）")
        XCTAssertTrue(
            self.logsContain(environment.model, expected: environment.model.tr("app.proxyguard.recovered")),
            "守护轮正常收口")
    }

    // MARK: - 改选入口与展示（映射表消费）

    /// switchProxy 收到原组名／原目标名：经映射表解析后与内核通信（PUT 落受限组名），
    /// 账本按原组名记账。
    func testSwitchProxyResolvesOriginalNamesToKernel() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        await environment.model.switchProxy(group: "代理连接", target: "甲")

        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1)
        XCTAssertEqual(switches.first?.group, "代理连接 [L2:abc123]", "组名经映射解析")
        XCTAssertEqual(switches.first?.target, "甲")
        let record = environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接"]
        XCTAssertEqual(record?.target, "甲", "账本按原组名记账")
        XCTAssertEqual(record?.origin, .user)
    }

    /// switchProxy 收到未映射名称：按原名处理（不吞错）。
    func testSwitchProxyUnmappedNamesPassThrough() async throws {
        let groups: [KernelGroupFixture] = [
            ("GOOGLE", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        await environment.model.switchProxy(group: "GOOGLE", target: "甲")

        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1)
        XCTAssertEqual(switches.first?.group, "GOOGLE", "未映射按原名下发")
        XCTAssertEqual(
            environment.model.manualSelectionStore.records(configID: environment.configID)["GOOGLE"]?.target,
            "甲")
    }

    /// 界面显示原组名（组行与当前节点经反查；未映射按内核名显示）。
    func testDisplayNameResolvesKernelToOriginal() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "甲", ["甲", "乙"]),
            ("GOOGLE", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        XCTAssertEqual(environment.model.regionLockDisplayName("代理连接 [L2:abc123]"), "代理连接")
        XCTAssertEqual(environment.model.regionLockDisplayName("GOOGLE"), "GOOGLE", "未映射按内核名显示")
        // 无映射时一律按传入名（解除锁定后）。
        environment.model.clearRunningLaunch()
        XCTAssertEqual(environment.model.regionLockDisplayName("代理连接 [L2:abc123]"), "代理连接 [L2:abc123]")
    }

    /// 账本以原组名为键：右键「保持此选择」按内核组名入参也落原组名键（目标反查原名）；
    /// isManualGroupKept 按内核组名查询经映射解析。
    func testKeepAndQueryManualSelectionUseOriginalGroupKeys() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        environment.model.proxyGroups = [
            ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["甲", "乙"]),
        ]

        environment.model.keepManualSelection(group: "代理连接 [L2:abc123]")
        let record = environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接"]
        XCTAssertEqual(record?.target, "乙", "保持记录落原组名键")
        XCTAssertNil(environment.model.manualSelectionStore.records(configID: environment.configID)["代理连接 [L2:abc123]"])
        XCTAssertTrue(environment.model.isManualGroupKept("代理连接 [L2:abc123]"), "内核组名查询经映射解析")
        XCTAssertTrue(environment.model.isManualGroupKept("代理连接"), "原组名查询同样命中")

        environment.model.releaseManualSelection(group: "代理连接 [L2:abc123]")
        XCTAssertFalse(environment.model.isManualGroupKept("代理连接"))
    }

    /// 手选徽标查询经映射解析（原组名键的记录在受限组行上可见：目标仍在组内 → 无徽标；
    /// 目标不在组内 → 手选目标已移除）。
    func testManualBadgeLookupResolvesThroughMapping() throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        let kernelGroup = ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["甲", "乙"])
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

        XCTAssertNil(environment.model.manualSelectionBadge(for: kernelGroup), "目标在组内且可用：无徽标")

        let changed = ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["乙"])
        XCTAssertEqual(environment.model.manualSelectionBadge(for: changed), .targetMissing, "目标被剔除：手选目标已移除")
    }

    // MARK: - 评审 M5／I1：默认选中消歧与节点搜索过滤

    /// 评审 M5：外存 YAML default-selected 的键按当前快照存在性消歧（同名原组的
    /// 受限分支与共享副本取存在于组图的那一个实例）、值按该实例成员消歧——旧口径
    /// 直接按原组名键落，会把 D10 外部改选识别指向不存在的组。
    func testDefaultSelectedAdaptationDisambiguatesKeyByPresence() throws {
        let dualMapping: [String: String] = [
            "美国AI [L2:abc123]": "美国AI",
            "美国AI [L2c:abc123]": "美国AI",
        ]
        let groups: [KernelGroupFixture] = [
            ("美国AI [L2c:abc123]", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(
            groups: groups, note: self.makeNote(nameMapping: dualMapping))
        let current: [String: ManualSelectionGroupBaseline] = [
            "美国AI [L2c:abc123]": ManualSelectionGroupBaseline(
                now: "甲", members: ["甲", "乙"], type: "Selector", fixed: nil, delayHistory: []),
        ]

        // 当前组图只有共享副本实例：键消歧取存在的实例，不落受限分支名或原组名。
        let adapted = environment.model.regionLockAdaptedDefaultSelectedForDetector(
            ["美国AI": "甲"], current: current)
        XCTAssertEqual(
            adapted,
            ["美国AI [L2c:abc123]": "甲"],
            "键按存在性取共享副本实例、值按成员消歧")

        // 组图含两个实例时取首个（正序候选），未映射键原样保留。
        let bothCurrent = current.merging([
            "美国AI [L2:abc123]": ManualSelectionGroupBaseline(
                now: "甲", members: ["甲", "乙"], type: "Selector", fixed: nil, delayHistory: []),
        ]) { _, new in new }
        let bothAdapted = environment.model.regionLockAdaptedDefaultSelectedForDetector(
            ["美国AI": "甲", "GOOGLE": "甲"], current: bothCurrent)
        XCTAssertEqual(bothAdapted["美国AI [L2:abc123]"], "甲", "两实例并存取首个候选")
        XCTAssertEqual(bothAdapted["GOOGLE"], "甲", "未映射键原样保留")
    }

    /// 评审 I1：节点搜索过滤与节点行标题同口径——显示名（经映射反查的原组名）或
    /// 内核受限名任一命中（含类型文本）；纯函数供弹层与单测共用。
    func testNodeSearchMatchesDisplayOrKernelName() {
        func tokens(_ text: String) -> [Substring] {
            text.split(whereSeparator: \.isWhitespace)
        }
        // 命中内核受限名（指纹段）。
        XCTAssertTrue(ProxyNodeSearchFilter.matches(
            node: "美国池 [L2:abc123]", displayName: "美国池", typeText: nil, tokens: tokens("L2:abc")))
        // 命中显示名（原组名）。
        XCTAssertTrue(ProxyNodeSearchFilter.matches(
            node: "美国池 [L2:abc123]", displayName: "美国池", typeText: nil, tokens: tokens("美国池")))
        // 命中类型文本。
        XCTAssertTrue(ProxyNodeSearchFilter.matches(
            node: "US-A", displayName: "US-A", typeText: "Shadowsocks", tokens: tokens("shadow")))
        // 多 token 需全部命中（同一字段或跨字段均可）。
        XCTAssertTrue(ProxyNodeSearchFilter.matches(
            node: "美国池 [L2:abc123]", displayName: "美国池", typeText: nil, tokens: tokens("美国池 L2")))
        // 不命中：token 不在任何口径。
        XCTAssertFalse(ProxyNodeSearchFilter.matches(
            node: "美国池 [L2:abc123]", displayName: "美国池", typeText: nil, tokens: tokens("日本")))
        XCTAssertFalse(ProxyNodeSearchFilter.matches(
            node: "美国池 [L2:abc123]", displayName: "美国池", typeText: "ss", tokens: tokens("vmess")))
    }
}

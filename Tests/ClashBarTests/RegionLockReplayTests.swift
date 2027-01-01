import AppKit
import Foundation
import XCTest
@testable import ClashBar

// v1.5 件L L2.3b（CORE_UPGRADE_SPEC :333/:335）：启动后回放手选＋受限分支名称映射表消费。
// 覆盖：回放触发（会话代次判据）、.recovery 不记账、回放轮不建基线／不识别外部改选、
// 确认轮读回、守护闸时序、唤醒（代次未变）不回放、回滚（事务）路径结论、跳过路径
// （目标剔除／组缺失／账本损坏／纯远程／保守代次口径）、失败徽标与连续两次汇总通知、
// 无映射零影响回归、映射正反向解析、switchProxy 经映射解析与账本原组名键。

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
    private let putRecorder = PutSwitchRecorder()

    override func tearDown() {
        if let home {
            try? FileManager.default.removeItem(at: home)
        }
        SelectionRouterURLProtocol.reset()
        self.putRecorder.reset()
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

        let state = SelectionTestSupport.GroupSelectionState(groups: groups)
        let putRecorder = self.putRecorder
        SelectionRouterURLProtocol.reset { request in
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
            return .failure(.badServer)
        }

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

        if let note {
            var launch = CoreLaunchConfig(path: configPath, workingDirectory: nil, overrideContent: nil)
            launch.isRegionLocked = true
            launch.regionLockMapping = note
            model.recordRunningLaunch(launch: launch, sourcePath: configPath, content: nil)
        }
        let configID = try XCTUnwrap(model.manualSelectionConfigID)
        return ReplayEnvironment(
            model: model, configID: configID, configPath: configPath, state: state, groups: groups)
    }

    /// 受限产物映射说明夹具：锁定组「国外AI」不换名；锁定选项「美国AI」→ AI 受限分支；
    /// 兄弟「日本AI」→ 共享副本；「香港」经提供者可解析（不换名）；D20 通用组「代理连接」
    /// 与「下载」收窄换名；「GOOGLE」未收窄；「排除组」被排除不收窄。
    /// nameMapping 缺省为空（走兜底推导；合成器全量导出的覆盖见
    /// testSubBranchNameMapping…与 builder 侧断言）。
    private func makeNote(
        fingerprint: String = "abc123", nameMapping: [String: String] = [:]) -> RegionRestrictionNote
    {
        RegionRestrictionNote(
            lockedGroup: "国外AI",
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
        self.putRecorder.all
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

    // MARK: - 回放触发与 .recovery 不记账

    /// 会话代次推进后的首份快照触发回放：组名与目标经映射解析后 PUT 到内核受限组名；
    /// origin＝.recovery 不记账（账本记录原样：来源 user、目标与修订不变，且不产生
    /// 以内核组名为键的新记录）；回放轮不建基线。
    func testFirstSnapshotAfterSessionChangeReplaysWithRecoveryOrigin() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("GOOGLE", "Selector", "甲", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        let recordBefore = self.recordUserSelection(environment, group: "代理连接", target: "甲")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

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

    // MARK: - 失败与通知

    /// 回放请求失败／读回不一致：确认轮标「选择未恢复」（徽标）；同一组连续两次回放
    /// 失败纳入通知中心汇总提示，且后续失败仍用同一标识符（相互替换不堆叠）。
    func testConsecutiveFailuresMarkBadgeAndNotifyWithSameIdentifier() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote(), putFails: true)
        self.recordUserSelection(environment, group: "代理连接", target: "甲")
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

    /// 「选择未恢复」徽标仅在映射有效期间展示（解除锁定后按原名，不再显示回放标记）。
    func testNotRestoredBadgeRequiresActiveMapping() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote(), putFails: true)
        self.recordUserSelection(environment, group: "代理连接", target: "甲")
        let kernelGroup = ProxyGroup(name: "代理连接 [L2:abc123]", type: "Selector", now: "乙", all: ["甲", "乙"])

        environment.model.noteProxySelectionSessionChanged()
        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        XCTAssertEqual(environment.model.manualSelectionBadge(for: kernelGroup), .selectionNotRestored)

        environment.model.clearRunningLaunch()
        XCTAssertNil(environment.model.manualSelectionBadge(for: kernelGroup), "映射失效后不显示回放徽标")
    }

    // MARK: - 跳过路径

    /// 手选目标不在该组当前成员内（已被准入剔除或组外目标）：跳过不下发并记日志（不含节点地址）。
    func testExcludedTargetSkippedWithLog() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "丙")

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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "不存在组", target: "甲")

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

    /// 账本记录晚于本代会话推进时刻（保守口径：重载输入早于账本最新记录）：该组跳过、
    /// 保留内核默认选择，待下一轮重试；记录早于会话推进则正常回放。
    func testRecordNewerThanSessionSkippedWithLog() async throws {
        let groups: [KernelGroupFixture] = [
            ("代理连接 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
            ("下载 [L2:abc123]", "Selector", "乙", ["甲", "乙"]),
        ]
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())

        // 「下载」的记录早于会话推进（正常回放）；「代理连接」的记录晚于会话推进（跳过）。
        self.recordUserSelection(environment, group: "下载", target: "甲")
        environment.model.noteProxySelectionSessionChanged()
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

        self.consume(environment)
        await self.replayRound(environment)
        self.consume(environment)
        let switches = self.putSwitches()
        XCTAssertEqual(switches.count, 1)
        XCTAssertEqual(switches.first?.group, "下载 [L2:abc123]", "早于会话推进的记录正常回放")
        XCTAssertTrue(
            self.logsContain(
                environment.model,
                expected: environment.model.tr("log.region_lock.replay_stale_record", "代理连接")))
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
        let environment = try self.makeEnvironment(groups: groups, note: self.makeNote())
        self.recordUserSelection(environment, group: "代理连接", target: "甲")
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
        let environment = try self.makeEnvironment(
            groups: groups,
            note: self.makeNote(),
            delays: [
                "下载 [L2:abc123]": ["甲": 0, "丙": 100],
                "代理连接 [L2:abc123]": ["甲": 100, "乙": 100],
            ])
        // 「代理连接」有手选 → 回放轮非空；「下载」无手选 → 守护可改选的组。
        self.recordUserSelection(environment, group: "代理连接", target: "甲")

        environment.model.noteProxySelectionSessionChanged()
        // 守护自取新鲜快照（refreshProxyGroups → consumeProxyGroupsSnapshot）触发回放轮。
        await environment.model.proxyGuardRecover(initialEvidence: ["下载 [L2:abc123]"])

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
}

import AppKit
import Foundation
@testable import ClashBar

// v1.5 件L L2.3c2：链路图测试共用夹具（环境装配、AppViewModel 构造、效果替身、探测门
// 与合成目录／文案表助手）——纯逻辑与编排级两类测试共享（复验 Minor-3 拆分自
// RegionLockLinkGraphTests，夹具原样平移）。夹具全合成（节点甲／乙／丙），payload 携带
// 合成服务器地址与凭据供脱敏断言；不启动内核、不联网。

/// 链路图测试夹具集。
@MainActor
enum RegionLockLinkGraphFixture {
    /// 合成夹具：锁定组「国外AI」，地区选项「美国」（节点甲／乙）、「日本」（提供者
    /// 节点丙）、「空池地区」（空池）。
    static let configYAML = """
    proxies:
      - {name: 节点甲, type: socks5, server: 10.9.0.1, port: 1080, username: secret-user, password: secret-pass}
      - {name: 节点乙, type: socks5, server: 10.9.0.2, port: 1080}
    proxy-providers:
      sub:
        type: inline
        payload:
          - {name: 节点丙, type: socks5, server: 10.9.0.3, port: 1080, password: secret-uuid}
      remote:
        type: http
        url: https://sub.example.com/secret-token
        path: remote.yaml
        interval: 3600
    proxy-groups:
      - name: 国外AI
        type: select
        proxies: [美国, 日本, 空池地区]
      - name: 美国
        type: select
        proxies: [节点甲, 节点乙]
      - name: 日本
        type: select
        use: [sub]
      - name: 空池地区
        type: select
        proxies: []
      - name: 代理连接
        type: select
        proxies: [美国, 日本, DIRECT]
    rules:
      - MATCH,代理连接
    """

    /// 临时环境（home＋配置目录＋合成配置写入）。
    struct Environment {
        let directories: WorkingDirectoryManager

        var configURL: URL {
            self.directories.configDirectoryURL.appendingPathComponent("wt-l3c2.yaml")
        }
    }

    @discardableResult
    static func makeEnvironment() throws -> Environment {
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        try FileManager.default.createDirectory(at: directories.configDirectoryURL, withIntermediateDirectories: true)
        let environment = Environment(directories: directories)
        try self.configYAML.data(using: .utf8)?
            .write(to: environment.configURL, options: .atomic)
        return environment
    }

    /// AppViewModel 装配（UserDefaults 隔离与后台任务收尾由调用方的 preparedModel 处理）。
    static func makeModel(environment: Environment, coreRunning: Bool = true) -> AppViewModel {
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: LinkGraphStaticCore(isRunning: coreRunning),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: environment.directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: environment.directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session,
                storageURL: environment.directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(
                iconDirectory: environment.directories.iconDirectoryURL,
                session: session),
            clashbarLogStore: AppLogStore(logFileURL: environment.directories.logsDirectoryURL
                .appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: environment.directories.logsDirectoryURL
                .appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.externalControllerDisplay = model.controller
        return model
    }

    /// 合成目录（inline 提供者，无文件 IO）。
    static func makeCatalog() -> RegionCandidateCatalog {
        RegionCandidateResolver.resolve(
            configID: "cfg-linkgraph",
            yaml: self.configYAML,
            providers: RegionProviderContentLoader.load(yaml: self.configYAML, workingDirectory: nil))
    }

    /// 锁定选项子树目标（目录 nodes 按节点名索引；子树成员须按选项遍历取得）。
    static func subtreeTargets(
        _ catalog: RegionCandidateCatalog, option: String = "美国") -> [RegionProbeTargetNode]
    {
        RegionLockProbeTargetCollector.collect(option: option, catalog: catalog, portHints: [:])
    }

    /// 直接从源文件装载 zh-Hans 文案表（xctest 宿主不解析资源 bundle，L10n 查表
    /// 退化为键名——与 LocalizationFilesTests 同款口径；报告断言用确定性文案）。
    static func zhLocalizationTable() throws -> [String: String] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/ClashBar/Resources/Localization/zh-Hans.lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let table = plist as? [String: String] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return table
    }

    static func fileBackedT(_ table: [String: String]) -> (String, [CVarArg]) -> String {
        { key, args in
            let format = table[key] ?? key
            guard !args.isEmpty else { return format }
            return String(format: format, locale: Locale(identifier: "zh_Hans_CN"), arguments: args)
        }
    }

    static func makeRecord(
        identity: String,
        country: String? = "US",
        status: RegionAdmissionStatus = .qualified,
        ipv4Only: Bool = false,
        sampledAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
        validUntil: Date? = Date(timeIntervalSince1970: 1_800_021_600),
        unknownReason: String? = nil) -> RegionAdmissionRecord
    {
        RegionAdmissionRecord(
            schemaVersion: RegionAdmissionRecord.currentSchemaVersion,
            identity: identity,
            country: country,
            status: status,
            ipv4Only: ipv4Only,
            sampledAt: sampledAt,
            validUntil: validUntil,
            portHint: nil,
            policyFingerprint: "fp",
            unknownReason: unknownReason)
    }

    /// 纯状态机世界快照（协调器级测试用）。
    static func makeWorld(now: Date = Date()) -> RegionLockWorld {
        var policy = RegionLockPolicyRecord.defaults()
        policy.enabled = true
        policy.group = "国外AI"
        policy.option = "美国"
        policy.country = "US"
        return RegionLockWorld(
            configID: "cfg",
            policy: policy,
            evidence: RegionLockWorld.Evidence(),
            isRemoteTarget: false,
            isRemoteOnly: false,
            isCoreRunning: true,
            runningNote: nil,
            originalOptions: ["美国"],
            optionCandidateCounts: ["美国": 2],
            now: now,
            submitSequence: 0)
    }

    // MARK: - 效果替身

    @MainActor
    final class Recorder {
        var probeHandler: (@MainActor (RegionLockProbeRequest) async -> RegionExitProbeRunResult)?
        /// 读回替身（缺省一致）；挂起读回可制造 applyRestricted 的 await 间隙（评审 I1 测试）。
        var readbackHandler: (@MainActor ([RegionRestrictionNote.ReadbackExpectation]) async
            -> RegionLockReadbackEffectOutcome)?
        var probeRequests: [RegionLockProbeRequest] = []
        var submittedLaunches: [CoreLaunchConfig] = []
        var submittedContents: [String] = []
        /// 与真实时钟同域（链尾 admissionView 用真实 Date() 判时钟倒退；
        /// 固定未来时间会被判「采样晚于当前」而作废——沿用编排测试口径）。
        var now = Date()

        func effects(for model: AppViewModel) -> RegionLockEffects {
            RegionLockEffects(
                synthesize: { [weak model] in
                    guard let model, let path = model.configService.selectedConfig?.path else {
                        throw RegionLockApplicationError.productUnreadable("")
                    }
                    return try model.prepareCoreLaunchConfig(configPath: path)
                },
                runningProductContent: { [weak self] in self?.submittedContents.last },
                submit: { [weak self, weak model] launch in
                    guard let self else { return .failed(reason: "recorder gone") }
                    self.submittedLaunches.append(launch)
                    let content = try? String(contentsOfFile: launch.path, encoding: .utf8)
                    if let content {
                        self.submittedContents.append(content)
                    }
                    // 与生产统一提交点同口径：提交成功即登记确认运行记录
                    // （链路图经 confirmedRunningLaunchForCurrentSource 消费映射说明）。
                    if let model {
                        model.recordRunningLaunch(
                            launch: launch,
                            sourcePath: model.configService.selectedConfig?.path,
                            content: content)
                    }
                    return .submitted
                },
                readback: { [weak self] expectations in
                    if let handler = self?.readbackHandler {
                        return await handler(expectations)
                    }
                    return .consistent
                },
                probe: { [weak self] request, _ in
                    guard let self else {
                        return RegionExitProbeRunResult(outcomes: [], didComplete: false, interruption: .cancelled)
                    }
                    self.probeRequests.append(request)
                    if let handler = self.probeHandler {
                        return await handler(request)
                    }
                    return Self.qualifiedResult(for: request, at: self.now)
                },
                prepareCleanupScopes: { groups in
                    groups.map { group in
                        FailoverForcedCleanupScope(
                            group: group, revokedSelection: "revoked-\(group)", savedConnectionIDs: [])
                    }
                },
                performCleanup: { _ in },
                closeDriftConnections: { _ in },
                postRegionLockNotice: { _, _ in },
                retractRegionLockNotice: {},
                groupSelection: { group in .selection("changed-\(group)") },
                now: { [weak self] in self?.now ?? Date() })
        }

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
                        family: .ipv4, state: .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 指定身份未知（携带未知原因），其余合格。
        nonisolated static func mixedResult(
            for request: RegionLockProbeRequest,
            unknownIdentities: Set<String>,
            reason: RegionProbeUnknownReason,
            at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                let unknown = unknownIdentities.contains(node.identity)
                return RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: unknown ? .unknown : .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: unknown
                            ? .unknown(reason)
                            : .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }

        /// 指定身份异国（偏离），其余合格。
        nonisolated static func deviatedResult(
            for request: RegionLockProbeRequest,
            deviatedIdentities: Set<String>,
            measured: String,
            at sampledAt: Date) -> RegionExitProbeRunResult
        {
            let outcomes = request.nodes.map { node in
                let deviated = deviatedIdentities.contains(node.identity)
                return RegionNodeProbeOutcome(
                    nodeName: node.name,
                    identity: node.identity,
                    status: deviated ? .unqualified : .qualified,
                    ipv4Only: !request.ipv6Enabled,
                    ipv4Evidence: RegionNodeFamilyEvidence(
                        family: .ipv4,
                        state: deviated
                            ? .differentCountry(country: measured)
                            : .sameCountry(country: request.expectedCountry)),
                    ipv6Evidence: nil,
                    sampledAt: sampledAt,
                    port: nil)
            }
            return RegionExitProbeRunResult(outcomes: outcomes, didComplete: true, interruption: nil)
        }
    }

    /// 探测门（@MainActor 替身内部用；挂起探测模拟在途。open 记忆化：先开闸后
    /// wait 不丢开闸，避免高负载下 wait 任务调度晚于 open 的永久挂起。
    /// 一次性闸门：open 之后不可复位，如需再次拦截请另建实例）。
    @MainActor
    final class ProbeGate {
        private var waiters: [CheckedContinuation<Void, Never>] = []
        private var isOpen = false
        private(set) var isWaiting = false

        func wait() async {
            if self.isOpen { return }
            await withCheckedContinuation { continuation in
                self.waiters.append(continuation)
                self.isWaiting = true
            }
        }

        func open() {
            self.isOpen = true
            self.isWaiting = false
            let pending = self.waiters
            self.waiters = []
            for waiter in pending {
                waiter.resume()
            }
        }
    }
}

/// 固定生命周期的测试核（不可变常量替身；final＋不可变存储属性隐式 Sendable）。
private final class LinkGraphStaticCore: MihomoControlling {
    private let running: Bool

    init(isRunning: Bool) {
        self.running = isRunning
    }

    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { self.running ? .running(pid: 99) : .stopped }
    var isRunning: Bool { self.running }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func stop() {}

    func stopAsync() {}

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .running(pid: 99)
    }

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        true
    }
}

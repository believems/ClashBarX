import AppKit
import Foundation
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var statusText: String = "Stopped" {
        didSet { self.refreshMenuBarDisplaySnapshotIfNeeded() }
    }

    @Published var version: String = "-"
    @Published var controller: String = "127.0.0.1:9090"
    @Published var externalControllerDisplay: String = "127.0.0.1:9090"
    var localExternalControllerDisplay: String = "127.0.0.1:9090"
    @Published var controllerUIURL: String =
        "https://metacubex.github.io/metacubexd/#/setup?http=true&hostname=127.0.0.1&port=9090&secret="
    @Published var controllerSecret: String?
    var hasConfiguredExternalUI = false
    var configuredExternalUIName: String?

    let trafficStore = TrafficStore()
    var traffic: TrafficSnapshot {
        get { self.trafficStore.traffic }
        set { self.trafficStore.traffic = newValue }
    }

    var memory: MemorySnapshot {
        get { self.trafficStore.memory }
        set { self.trafficStore.memory = newValue }
    }

    var displayUpTotal: Int64 {
        get { self.trafficStore.displayUpTotal }
        set { self.trafficStore.displayUpTotal = newValue }
    }

    var displayDownTotal: Int64 {
        get { self.trafficStore.displayDownTotal }
        set { self.trafficStore.displayDownTotal = newValue }
    }

    let connectionsStore = ConnectionsStore()

    @Published var currentMode: CoreMode = .rule
    @Published var logLevel: String = "info"
    @Published var port: Int?
    @Published var socksPort: Int?
    @Published var redirPort: Int?
    @Published var tproxyPort: Int?
    @Published var mixedPort: Int = 7890

    @Published var mihomoBinaryPath: String = "-"
    @Published var selectedConfigName: String = "-"
    @Published var configDirectoryPath: String = "-"
    @Published var availableConfigFileNames: [String] = []
    @Published var remoteConfigMenuStates: [String: RemoteConfigMenuState] = [:]
    @Published var isPinned: Bool = false

    func togglePinned() {
        self.isPinned.toggle()
    }

    let proxyStore = ProxyStore()
    var proxyGroups: [ProxyGroup] {
        get { self.proxyStore.proxyGroups }
        set { self.proxyStore.proxyGroups = newValue }
    }

    var groupLatencyLoading: Set<String> {
        get { self.proxyStore.groupLatencyLoading }
        set { self.proxyStore.groupLatencyLoading = newValue }
    }

    var isTestingAllGroupLatencies: Bool {
        get { self.proxyStore.isTestingAllGroupLatencies }
        set { self.proxyStore.isTestingAllGroupLatencies = newValue }
    }

    var proxyLatencyTesting: Set<ProxyLatencyTestKey> {
        get { self.proxyStore.proxyLatencyTesting }
        set { self.proxyStore.proxyLatencyTesting = newValue }
    }

    var proxyDelaySamples: [String: [Int]] {
        get { self.proxyStore.proxyDelaySamples }
        set { self.proxyStore.proxyDelaySamples = newValue }
    }

    var proxyNodeTypes: [String: String] {
        get { self.proxyStore.proxyNodeTypes }
        set { self.proxyStore.proxyNodeTypes = newValue }
    }

    var providerProxyCount: Int {
        get { self.proxyStore.providerProxyCount }
        set { self.proxyStore.providerProxyCount = newValue }
    }

    var providerRuleCount: Int {
        get { self.proxyStore.providerRuleCount }
        set { self.proxyStore.providerRuleCount = newValue }
    }

    var rulesCount: Int {
        get { self.proxyStore.rulesCount }
        set { self.proxyStore.rulesCount = newValue }
    }

    var proxyProvidersDetail: [String: ProviderDetail] {
        get { self.proxyStore.proxyProvidersDetail }
        set { self.proxyStore.proxyProvidersDetail = newValue }
    }

    var sortedProxyProviderNames: [String] {
        self.proxyStore.sortedProxyProviderNames
    }

    var providerUpdating: Set<String> {
        get { self.proxyStore.providerUpdating }
        set { self.proxyStore.providerUpdating = newValue }
    }

    var ruleProviders: [String: ProviderDetail] {
        get { self.proxyStore.ruleProviders }
        set { self.proxyStore.ruleProviders = newValue }
    }

    var ruleItems: [RuleItem] {
        get { self.proxyStore.ruleItems }
        set { self.proxyStore.ruleItems = newValue }
    }

    var isRuleProvidersRefreshing: Bool {
        get { self.proxyStore.isRuleProvidersRefreshing }
        set { self.proxyStore.isRuleProvidersRefreshing = newValue }
    }

    var isProxyProvidersRefreshing: Bool {
        get { self.proxyStore.isProxyProvidersRefreshing }
        set { self.proxyStore.isProxyProvidersRefreshing = newValue }
    }

    @Published var isSystemProxyEnabled: Bool = false
    @Published var systemProxyEnableIntentInFlight: Bool = false
    @Published var systemProxyHelperFailureReason: SystemProxyHelperFailureReason?
    @Published var systemProxyHelperFailureMessage: String?
    @Published var systemProxyHelperInstalled: Bool?
    @Published var systemProxyHelperReachable: Bool?
    @Published var systemProxyActiveDisplay: String?
    @Published var systemProxyOpenFailureHint: String?
    @Published var systemProxyExceptions: [EditableSystemProxyException] = []
    @Published var systemProxyNewException: String = ""
    @Published var ssidStrategyRules: [SSIDStrategyRule] = []
    @Published var ssidStrategyCurrentSSID: String?
    @Published var ssidStrategyAuthorizationStatus: SSIDMonitorAuthorizationStatus = .notDetermined
    @Published var statusItemBanner: StatusItemBanner?

    var isProxySyncing: Bool {
        get { self.proxyStore.isProxySyncing }
        set { self.proxyStore.isProxySyncing = newValue }
    }

    @Published var isTunEnabled: Bool = false {
        didSet { self.refreshMenuBarDisplaySnapshotIfNeeded() }
    }

    @Published var isTunSyncing: Bool = false

    @Published var tunStack: String?

    @Published var apiStatus: APIHealth = .unknown {
        didSet { self.refreshMenuBarDisplaySnapshotIfNeeded() }
    }

    let logsStore = LogsStore()
    let ruleOverrideStore = RuleOverrideStore()
    let subscriptionMergeStore = SubscriptionMergeStore()
    var errorLogs: [AppErrorLogEntry] {
        get { self.logsStore.errorLogs }
        set { self.logsStore.errorLogs = newValue }
    }

    var startupErrorMessage: String? {
        get { self.logsStore.startupErrorMessage }
        set { self.logsStore.startupErrorMessage = newValue }
    }

    @Published var coreActionState: CoreActionState = .idle
    @Published var coreUpgradeState: CoreUpgradeState = .idle
    @Published var geoUpdateState: GeoUpdateState = .idle
    @Published var dashboardUIUpgradeState: DashboardUIUpgradeState = .idle
    var providerRefreshStatus: ProviderRefreshStatus {
        get { self.proxyStore.providerRefreshStatus }
        set { self.proxyStore.providerRefreshStatus = newValue }
    }

    @Published var uiLanguage: AppLanguage = .zhHans
    @Published var appearanceMode: AppAppearanceMode = .system
    @Published var isPanelPresented: Bool = false
    @Published var activeMenuTab: RootTab = .proxy
    @Published var launchAtLoginEnabled: Bool = false
    @Published var launchAtLoginErrorMessage: String?
    @Published var latestAppReleaseInfo: AppReleaseInfo?
    @Published private(set) var menuBarDisplaySnapshot = MenuBarDisplay(
        mode: .iconOnly,
        symbolName: "bolt.slash.circle",
        speedLines: nil,
        isRunning: false,
        isTunEnabled: false)

    @Published var settingsAllowLan: Bool = false
    @Published var settingsIPv6: Bool = false
    @Published var settingsTCPConcurrent: Bool = false
    @Published var settingsLogLevel: String = ConfigLogLevel.info.rawValue
    @Published var settingsPort: String = "0"
    @Published var settingsSocksPort: String = "0"
    @Published var settingsMixedPort: String = "7890"
    @Published var settingsRedirPort: String = "0"
    @Published var settingsTProxyPort: String = "0"

    @Published var settingsSyncingKey: String?
    var isCoreSettingSyncing: Bool {
        self.settingsSyncingKey != nil
    }

    @Published var settingsErrorMessage: String?
    @Published var settingsSavedMessage: String?
    var lastSyncedEditableSettings: EditableSettingsSnapshot?
    var preserveLocalSettingsOnNextSync = false
    var pendingConfigSwitchOverlaySettings: EditableSettingsSnapshot?
    var pendingAppLaunchOverlaySettings: EditableSettingsSnapshot?
    var suppressSettingsPersistence = false

    /// —— 生效配置事务（flowke T9，底层引擎保留）——
    var effectiveConfigTransaction: EffectiveConfigTransaction {
        EffectiveConfigTransaction(
            configDirectory: self.workingDirectoryManager.configDirectoryURL,
            stateDirectory: self.workingDirectoryManager.stateDirectoryURL)
    }

    @Published var isCoreBootstrapInFlight = false

    /// 代理端点的紧凑显示：本机只显示混合端口，远程目标显示 host:port。
    var proxyEndpointDisplay: String {
        guard let port = self.mixedProxyPort else {
            return "-"
        }

        // Keep the compact local status-item header readable. The full host
        // and management endpoint remain available in the help text and in
        // the machine switcher popover.
        if self.remoteMachineStore.activeTarget.isLocal {
            return String(port)
        }

        let configuredHost = self.controllerHost(from: self.externalControllerDisplay) ?? "127.0.0.1"
        let host = Self.isWildcardHost(configuredHost) ? "127.0.0.1" : configuredHost
        let displayHost = host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
        return "\(displayHost):\(port)"
    }

    var mixedProxyPort: Int? {
        if self.mixedPort > 0 {
            return self.mixedPort
        }

        guard let configuredPort = Int(self.settingsMixedPort.trimmingCharacters(in: .whitespacesAndNewlines)),
              configuredPort > 0,
              configuredPort <= 65535
        else {
            return nil
        }
        return configuredPort
    }

    private static func isWildcardHost(_ value: String) -> Bool {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "", "0.0.0.0", "::", "0:0:0:0:0:0:0:0":
            true
        default:
            false
        }
    }

    /// —— 系统代理目标记忆与状态监控（flowke T4 同步链）——
    @Published var systemProxyStatus: SystemProxyStatus = .disabled {
        didSet { self.refreshMenuBarDisplaySnapshotIfNeeded() }
    }

    @Published var systemProxyActualDisplay: String?
    var systemProxyMayResumeAfterOwnedClear = false
    let systemProxyMonitor = SystemProxyMonitor()
    var systemProxyMonitorTask: Task<Void, Never>?
    var systemProxyDebounceTask: Task<Void, Never>?
    let systemProxyTargetKey = "clashbar.system_proxy.expected_target.v1"
    let systemProxyResumeOnLaunchKey = "clashbar.system_proxy.resume_after_owned_clear"

    /// —— v1.5 件M（CORE_UPGRADE_SPEC r13）：系统代理所有权凭据与内核停摆处置 ——
    /// 凭据（登记目标的扩展记录：目标＋取得时间＋配置稳定 ID＋未确认标志）。
    var systemProxyOwnershipRecord: SystemProxyOwnershipRecord?
    /// 凭据持久化损坏（记录存在但无法解码）：按「归属无法确认」处理（M6），
    /// 不自动清理系统代理。
    var systemProxyOwnershipCorrupted = false
    /// 内核停摆／启动对账后的持续横幅（M2/M3/M5/M6；nil＝无横幅）。I1：置位与
    /// 清除同步刷新菜单栏警示；同一停摆事件只发一次系统通知，事件结束（nil）
    /// 复位已发标记。
    @Published var systemProxyStallNotice: SystemProxyStallNotice? {
        didSet {
            self.refreshMenuBarDisplaySnapshotIfNeeded()
            guard self.systemProxyStallNotice != nil else {
                self.systemProxyStallNoticePosted = false
                return
            }
            guard !self.systemProxyStallNoticePosted else { return }
            self.systemProxyStallNoticePosted = true
            Task { await self.postSystemProxyStallNotice() }
        }
    }

    /// 停摆事件的系统通知「已发」标记（事件粒度去重；横幅清除时复位）。
    var systemProxyStallNoticePosted = false
    /// M1 测试注入点：凭据持久化写入替身（nil＝生产路径写 defaults；返回
    /// false 模拟写入失败，保留内存保护并告警）。
    var systemProxyOwnershipPersistHook: (@MainActor (SystemProxyOwnershipRecord?) -> Bool)?
    let systemProxyOwnershipKey = "clashbar.system_proxy.ownership.v1"
    /// M7（D23）：内核停止后保持系统代理（默认开——直连外泄不可撤回而悬挂一键可解）。
    @AppStorage("clashbar.systemproxy.keep_when_core_stops") var keepSystemProxyWhenCoreStops: Bool = true
    /// M7（D24）：启动时保留上次遗留的系统代理（默认开）。
    @AppStorage("clashbar.systemproxy.keep_dangling_on_launch") var keepDanglingSystemProxyOnLaunch: Bool = true

    // —— 端口保持（flowke T4）——
    @Published var manualProxyPorts: ProxyPortValues?
    @Published var proxyPortWarning: String?
    @Published var isRetryingProxyPorts = false
    var proxyPortRetryTask: Task<Void, Never>?
    var proxyPortRetryID: UUID?

    /// —— 自动代理守护（组内切换 + 订阅自愈 + CLI --proxy-guard 触发）——
    @AppStorage("clashbar.proxyguard.enabled") var proxyGuardEnabled: Bool = false
    /// v1.5 件L L1（D11）：手动选择恒定——守护对手选组只提示不切换，默认开。
    @AppStorage("clashbar.proxyguard.respect_manual") var proxyGuardRespectManual: Bool = true
    /// v1.5 件L L1（D19）：守护阈值设置项，只接受正整数，越界不生效（默认同现值）。
    @AppStorage("clashbar.proxyguard.failure.threshold") var proxyGuardFailureThresholdSetting: Int = 3
    @AppStorage("clashbar.proxyguard.dialerror.threshold") var proxyGuardDialErrorThresholdSetting: Int = 8

    /// v1.5 件L L1：手选账本与统一选择写入口（AppViewModel+ProxySelection）。
    let manualSelectionStore: ManualSelectionStore
    /// v1.5 件L L2.2：准入账本（长生命周期单实例；链尾读取、L2.3 探测写入共用）。
    let regionAdmissionStore: RegionAdmissionStore
    /// v1.5 件L L2.3a：地区锁定策略存储（长生命周期单实例；链尾读取、编排意愿写入共用）。
    let regionLockPolicyStore: RegionLockPolicyStore
    /// v1.5 件L L2.3a：探测运行器（经 AppDependencies 注入；测试替身可控结果、延迟、取消）。
    let regionExitProbing: any RegionExitProbeRunning
    /// v1.5 件L L2.3a：地区锁定运行态（低频、@Published；RegionLockCoordinator 状态机
    /// 独占写，L2.3c 只读）。不持久化——「待核验、已锁定、已阻断、保护未确认」来自
    /// 本代运行证据，意愿持久化在 RegionLockPolicyStore。
    @Published var regionLockState = RegionLockRuntimeState()
    /// v1.5 件L L2.3a：编排控制态（非 UI；每代单任务合并、代次作废、改锁恢复暂存）。
    var regionLockControl = RegionLockControlState()
    /// 候选目录 issues 留痕去重（上次已记的「配置＋issues」签名；相同不重复刷屏）。
    var regionLockLastLoggedCatalogIssues: String?
    /// 环境摘要不可证留痕去重（上次已记的采集失败原因；相同不重复刷屏）。
    var regionLockLastLoggedEnvironmentFailure: RegionLockEnvironmentSampleFailure?
    /// 节点核验启动类诊断留痕去重（l4-probe-dns：上次已记的诊断签名；相同不重复刷屏）。
    var regionLockLastLoggedProbeStartupDiagnostic: String?
    /// r19 D36：DNS 出口片段剥离留痕去重（上次已记的「通道#片段」集合签名；相同不重复刷屏）。
    var regionLockLastLoggedDNSFragmentStrips: String?
    /// v1.5 件L L2.3a：效果注入位（生产为 nil 走 live 实现；测试注入替身驱动全流程）。
    var regionLockEffectsOverride: RegionLockEffects?
    /// 在途探测任务（作废旧探测＝取消任务并递增代次）。
    var regionLockProbeTask: Task<Void, Never>?
    /// 周期复核排程任务。
    var regionLockScheduledCheckTask: Task<Void, Never>?
    /// 事件循环单飞行标志（重入事件并入待处理队列）。
    var regionLockProcessing = false
    var regionLockPendingEvents: [RegionLockEvent] = []
    /// M3：账本损伤告警每进程只落一次（init 装配的诊断出口消费，跨重启收敛不刷屏）。
    private static var didLogAdmissionDamage = false
    /// v1.5 件L L1：守护隧道探测（CONNECT + 同连接 TLS + HEAD，可注入测试替身）。
    let tunnelProber: any TunnelProbing
    /// 选择会话代次：切机、重启后递增，旧代在途登记不作数。
    var proxySelectionSessionGeneration = 0
    /// 外部改选识别基线（组名 → now/成员），按代只消费一次。
    var manualSelectionBaseline: [String: ManualSelectionGroupBaseline]?
    /// 选中配置的 default-selected 缓存（组名 → 声明值）。
    var manualSelectionDefaultSelectedMap: [String: String] = [:]
    var manualSelectionDefaultsSourcePath: String?
    var manualSelectionDefaultsSourceSignature: ConfigFileSignature?
    var manualSelectionLastConsumedFetchToken = 0
    /// /proxies 取数令牌（取数时递增）：乱序响应与延迟 provider 补全的去重依据。
    var proxyGroupsFetchTokenSequence = 0
    /// 「改选」被按下的候选核对组（本会话内不再弹提示条，确认前仍暂停自动改选）。
    var manualSelectionDismissedFirstChecks: Set<String> = []
    /// 代理页首次迁移核对提示条（候选 AI 分组首次出现且无组记录时显示）。
    @Published var manualSelectionFirstCheckPrompt: ManualSelectionFirstCheckPrompt?
    /// v1.5 评审 S1：手选账本写入降级（磁盘未落盘、内存保护仍生效）的持续提示。
    @Published var manualSelectionPersistenceDegraded = false
    /// 评审 I4：手选账本损坏（旧手选未加载）的持续提示——与写入降级分列。
    @Published var manualSelectionLedgerCorrupted = false
    /// 评审 M11：非模态弹窗呈现探针（按类别标识回调；生产为 nil，无行为变化，
    /// 测试直接注入记录呈现次数）。
    var nonModalAlertPresentedHandler: (@MainActor (String) -> Void)?
    /// 守护上一次失败探测关联到的链上分组（nil＝链路未知）。
    var proxyGuardLastChainEvidence: [String]?

    /// —— v1.5 件F：故障切换自动断连（AppViewModel+FailoverCleanup）——
    /// 快照监视任务（与 L1 共用组快照；面板关闭快照停更时由本任务补取）。
    var failoverMonitorTask: Task<Void, Never>?
    /// 换选判定基线（与 L1 基线同源但独立推进；第一次采样只建基线不算切换）。
    var failoverBaseline: [String: ManualSelectionGroupBaseline]?
    var failoverLastConsumedFetchToken = 0
    /// 上一次消费快照时普通清理开关是否开启（关→变开时清空 F 基线，评审 S2）。
    var failoverLastConsumedSwitchEnabled: Bool?
    var failoverLastSnapshotAt: Date?
    /// 最近一次守护隧道探测的关联键（清理时排除自家探测连接）。
    var failoverLastProbeEvidenceKeys: TunnelConnectionCorrelationKeys?
    /// 待清理候选与待评估的 load-balance 组（判定与执行解耦，串行消费）。
    var failoverPendingCandidates: [FailoverCleanupCandidate] = []
    var failoverPendingLoadBalanceGroups: [String] = []
    var failoverCleanupTask: Task<Void, Never>?

    /// —— 内核内存守护（MEMORY_GUARD_SPEC r3，IL3QHI）：阈值五档 0=关/500/1024/2048/5120 MB ——
    @AppStorage("clashbar.memoryguard.thresholdmb") var memoryGuardThresholdMB: Int = 0
    var memoryGuardEngine: MemoryGuardEngine?
    /// 件H（评审 I1）：内存守护实际重启在途——检查与计次同段内置位、重启调用返回后
    /// 清除；在途期间到达的其他决策任务直接结束，不消耗计数、不重复重启。
    var memoryGuardRestartInFlight = false

    // —— 内网前置代理（Issue #2）：组装逻辑见 AppViewModel+CorpProxy.swift ——
    @AppStorage("clashbar.corpproxy.enabled") var corpProxyEnabled: Bool = false
    @AppStorage("clashbar.corpproxy.host") var corpProxyHost: String = ""
    @AppStorage("clashbar.corpproxy.port") var corpProxyPort: Int = 8080
    @AppStorage("clashbar.corpproxy.username") var corpProxyUsername: String = ""
    @AppStorage("clashbar.corpproxy.password") var corpProxyPassword: String = ""
    /// 探测周期（秒），下限 30。
    @AppStorage("clashbar.proxyguard.interval.seconds") var proxyGuardIntervalSeconds: Int = 300
    var proxyGuardTask: Task<Void, Never>?
    var proxyGuardConsecutiveFailures = 0
    var proxyGuardRecoveryInFlight = false
    var proxyGuardTriggerObserver: (any NSObjectProtocol)?
    // —— 守护 v2 内部状态（快速确认 / 快速重试 / 拨号错误即时触发）——
    var proxyGuardFirstFailureAt: Date?
    var proxyGuardRecoveryRetryPending = false
    var proxyGuardRecoveryRetryCount = 0
    var proxyGuardDialErrorTimestamps: [Date] = []
    var proxyGuardLastDialErrorTriggerAt: Date?
    // —— v1.5 件L L1：同一故障的「已保持」/「链路未知」去重（恢复成功时复位）——
    var proxyGuardManualKeptNotifiedGroups: Set<String> = []
    var proxyGuardManualKeptNoticeFingerprint: String?
    var proxyGuardChainUnknownNoticeFingerprint: String?

    // —— 守护探测的 UI 反馈（手动「立即检查」与周期探测共用）——
    @Published var isProxyGuardProbing = false
    @Published var proxyGuardLastProbeOutcome: ProxyGuardProbeOutcome?

    // —— 内核可用性（flowke T10 的检测/目录监控未整合，字段以「未检测」语义存在）——
    @Published var isMihomoCoreAvailable = false
    var needsMihomoCoreInstallation: Bool {
        !self.isRemoteTarget && !self.isRuntimeRunning && !self.isMihomoCoreAvailable
    }

    /// —— v1.5 件B/C：本地内核写事务、发布通道与可用性识别 ——
    /// 件C：托管内核可用性（区分检查中／确实缺失／文件异常／已安装未运行／运行中）。
    @Published var managedCoreAvailability: ManagedCoreAvailability = .checking
    /// 本地写事务互斥标志（B3 步 1：首个 await 前占用；查询提示本身不占写锁）。
    var coreTransactionWriteLockHeld = false
    /// 件B 事务内部选择恢复的凭证令牌容器（写面收在 AppViewModel+CoreTransaction
    /// 的 CoreTransactionAuthorityStore——begin／expire，本文件不直接写令牌）。
    let coreTransactionAuthorityStore = CoreTransactionAuthorityStore()
    /// 当前事务任务（退出协调取消可取消段并等待收尾／等待安全点）。
    var coreTransactionTask: Task<Void, Never>?
    /// 退出协调只回复一次的标记（applicationShouldTerminate 重入保护）。
    var hasScheduledTerminationReply = false
    /// 通道节流状态（按通道＋架构；合并在途查询；代次丢弃旧响应）。
    var coreReleaseCheckThrottleState = CoreReleaseCheckThrottle()
    /// 内核目录 vnode 监视源（目录变化后刷新识别结果，件C）。
    var coreDirectoryWatchSource: DispatchSourceFileSystemObject?
    /// 目录变化后的识别刷新去抖任务。
    var managedCoreAvailabilityRefreshTask: Task<Void, Never>?
    /// 启动对账单飞标志（两个调用点并发进入时后到者直接返回）。
    var coreTransactionReconcileInFlight = false
    /// 件A 下载服务（复用，不另写下载器）。
    var coreInstallationService = CoreInstallationService()
    /// 用户请求通道与生效通道分开：失败、取消、回滚不写新通道（只改请求值）。
    @AppStorage("clashbar.core.release.channel.requested") var requestedCoreChannelRaw: String =
        CoreReleaseChannel.stable.rawValue
    @AppStorage("clashbar.core.release.channel.effective") var effectiveCoreChannelRaw: String =
        CoreReleaseChannel.stable.rawValue
    /// 停核状态下核对版本用（事务提交后写入；B1 行 2 不依赖 /version）。
    @AppStorage("clashbar.core.last.verified.version") var lastVerifiedCoreVersion: String = ""

    var canEnableSystemProxy: Bool {
        let coreRunning = self.isRemoteTarget || self.processManager.isRunning
        return coreRunning && self.apiStatus == .healthy
            && !self.isCoreActionProcessing && !self.isCoreBootstrapInFlight
            && !self.isCoreUpgradeInFlight
    }

    var isSystemProxyToggleEnabled: Bool {
        if self.systemProxyStatus.needsAttention {
            return !self.isProxySyncing && self.canEnableSystemProxy
        }
        return !self.isProxySyncing && (self.isSystemProxyEnabled || self.canEnableSystemProxy)
    }

    func cancelCoreBootstrap() {
        self.cancelProxyPortRetry()
        self.isCoreBootstrapInFlight = false
        self.cancelDeferredEditableSettingsOverlaySync()
    }

    // 内核目录监控本体（flowke T10）未整合；保留 API 钩子供测试与后续整合。

    var runtimeVisualStatus: RuntimeVisualStatus {
        let normalized = self.statusText.lowercased()
        if normalized == "starting" {
            return .starting
        }
        if normalized == "failed" {
            return .failed
        }
        guard self.processManager.isRunning || normalized == "running" else { return .stopped }
        switch self.apiStatus {
        case .healthy: return .runningHealthy
        case .failed: return .failed
        case .degraded, .unknown: return .runningDegraded
        }
    }

    var isExternalControllerWildcardIPv4: Bool {
        guard let host = self.controllerHost(from: self.externalControllerDisplay) else {
            return false
        }
        return host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "0.0.0.0"
    }

    var isRuntimeRunning: Bool {
        self.processManager.isRunning || self.statusText.caseInsensitiveCompare("running") == .orderedSame
    }

    var menuBarSymbolName: String {
        switch self.runtimeVisualStatus {
        case .runningHealthy: "bolt.horizontal.circle.fill"
        case .runningDegraded: "bolt.horizontal.circle"
        case .starting: "clock.arrow.circlepath"
        case .failed: "exclamationmark.triangle.fill"
        case .stopped: "bolt.slash.circle"
        }
    }

    var statusBarDisplayMode: StatusBarDisplayMode {
        get { StatusBarDisplayMode(rawValue: self.statusBarDisplayModeRaw) ?? .iconOnly }
        set {
            guard self.statusBarDisplayModeRaw != newValue.rawValue else { return }
            self.statusBarDisplayModeRaw = newValue.rawValue
            self.refreshMenuBarDisplaySnapshotIfNeeded()
            self.updateDataAcquisitionPolicy()
            if newValue != .iconOnly {
                self.flushPendingTrafficSnapshotIfNeeded(immediately: true)
            }
        }
    }

    var menuBarSpeedLines: MenuBarSpeedLines {
        // 件M I1 复审 5：停摆期速度恒为零、无信息量——速度文字位（speedOnly 与
        // iconAndSpeed 共用）换为简短警示文案，恢复后速度文字自动回来；远程
        // 目标不换（本机警示不出）。
        if self.systemProxyStallNotice != nil, !self.isRemoteTarget {
            return MenuBarSpeedLines(up: self.tr("ui.menubar.proxy_stall_warning"), down: "")
        }
        guard self.isRuntimeRunning else { return .zero }

        let up = self.compactMenuBarRate(max(0, self.traffic.up))
        let down = self.compactMenuBarRate(max(0, self.traffic.down))
        return MenuBarSpeedLines(up: "\(up)↑", down: "\(down)↓")
    }

    private var computedMenuBarDisplay: MenuBarDisplay {
        let mode = self.statusBarDisplayMode
        return MenuBarDisplay(
            mode: mode,
            symbolName: mode == .speedOnly ? nil : self.menuBarSymbolName,
            speedLines: mode == .iconOnly ? nil : self.menuBarSpeedLines,
            isRunning: self.isRuntimeRunning,
            isTunEnabled: self.isTunEnabled,
            showsProxyStallWarning: self.systemProxyStallNotice != nil && !self.isRemoteTarget)
    }

    func compactMenuBarRate(_ bytesPerSecond: Int64) -> String {
        let normalizedBytes = max(0, bytesPerSecond)
        guard normalizedBytes > 0 else { return "0K" }
        var value = Double(normalizedBytes) / 1024
        let units = ["K", "M", "G", "T"]
        var unitIndex = 0
        while value >= 1000, unitIndex < units.count - 1 {
            value /= 1024
            unitIndex += 1
        }
        let format = value < 10 ? "%.2f%@" : (value < 100 ? "%.1f%@" : "%.0f%@")
        return String(format: format, min(value, 999), units[unitIndex])
    }

    func refreshMenuBarDisplaySnapshotIfNeeded() {
        let next = self.computedMenuBarDisplay
        guard next != self.menuBarDisplaySnapshot else { return }
        self.menuBarDisplaySnapshot = next
    }

    var isRemoteTarget: Bool {
        !self.remoteMachineStore.activeTarget.isLocal
    }

    var isModeSwitchEnabled: Bool {
        (self.isRemoteTarget || self.processManager.isRunning) && self.apiStatus == .healthy
            && !self.isCoreUpgradeInFlight
    }

    var isTunToggleEnabled: Bool {
        (self.isRemoteTarget || self.isRuntimeRunning) && !self.isCoreActionProcessing && !self.isTunSyncing
            && (!self.showsDashboard || self.remoteConfig != nil)
            && !self.isCoreUpgradeInFlight
    }

    var autoStartCoreEnabled: Bool {
        get { self.autoStartCore }
        set { self.autoStartCore = newValue }
    }

    var isCoreActionProcessing: Bool {
        self.coreActionState != .idle
    }

    var primaryCoreActionLabel: String {
        if self.isCoreActionProcessing {
            return tr("app.primary.processing")
        }
        return self.isRuntimeRunning ? tr("app.primary.restart") : tr("app.primary.start")
    }

    var primaryCoreActionIconName: String {
        if self.isCoreActionProcessing {
            return "hourglass"
        }
        return self.isRuntimeRunning ? "arrow.clockwise" : "play.fill"
    }

    var isPrimaryCoreActionEnabled: Bool {
        !self.isCoreActionProcessing && !self.isCoreUpgradeInFlight
    }

    let processManager: any MihomoControlling
    let coreOrphanCleaner: CoreOrphanCleaner
    let configService: ConfigService
    let systemProxyService: any SystemProxyServicing
    let tunPermissionService: TunPermissionService
    let launchAtLoginService: AppLaunchService
    let workingDirectoryManager: WorkingDirectoryManager
    /// 件B2：内核能力状态（SHA256 键＋进程内指纹缓存），持有单例供合成链与校验点反复读取。
    let coreCapabilityStore: CoreCapabilityStore
    let networkReachabilityMonitor: NetworkReachabilityMonitor
    let ssidMonitorService: SSIDMonitorService
    let remoteMachineStore: RemoteMachineStore
    let serviceCheckStore: ServiceCheckStore
    let proxyGroupIconCache: ProxyGroupIconCache
    var apiClient: MihomoAPIService?

    // 件H（mh567 3ec72ab9 移植）：进程覆写账本、编辑会话与运行态核验。
    let processStorage: ProcessStorage
    @Published var processBook = ProcessBook()
    @Published var processSession: ProcessSession?
    var processConnectionPickerVisible = false
    var processProviderRequest = UUID()
    var processCatalog: ProcessCatalog?
    let processReload = ProcessReloadCoordinator()
    var processProviderMonitor: Task<Void, Never>?
    var suspendedProcessDrafts: [String: ProcessSession] = [:]
    var processMutationGeneration = 0
    /// 件H：本次 App 进程的引导标识——运行态记录只认同一次引导内启动的核。
    let coreBootIdentifier = UUID().uuidString
    @Published var processSourceVersion = UUID()
    @Published var processMessage: String?
    @Published var processSaving = false

    // 件E（CORE_UPGRADE_SPEC r6）：出口 IP 与 AI 地区检测，仅用户点击触发，无后台探测。
    @Published var exitRegionReport: ExitRegionCheckReport?
    @Published var isExitRegionChecking = false
    @Published var exitRegionNotice: String?

    /// v1.5 件O（CORE_UPGRADE_SPEC r12）：实际路径识别、站点可配与隐私提示。
    /// 首次检测前的隐私确认弹层（确认后记 `clashbar.exitcheck.privacy_acknowledged`）。
    @Published var isExitRegionPrivacySheetVisible = false
    /// 配置／选择已变化：仅静态提示「建议重新检测」，不发起任何后台请求（O4）。
    @Published var exitRegionRouteStale = false
    /// 判「已拒绝」的站点主机：后续检测跳过请求（新配置变化时清空）。
    var rejectedExitCheckHosts: Set<String> = []
    /// 检测任务句柄（M5：停止按钮取消用；收尾时由 runExitRegionCheck 清空）。
    var exitRegionCheckTask: Task<Void, Never>?
    /// 检测站点与隐私确认标记（O2/O3）。
    let exitCheckSiteStore: ExitCheckSiteStore
    /// 自定义站点探测器与取数器工厂（测试注入替身）。
    let exitCheckSiteProber: any ExitCheckSiteProbing
    var exitRegionFetcherFactory: (Int) -> any ExitRegionFetching
    /// 短时日志订阅的测试注入点（nil＝按 apiClient 构造真实订阅）。
    var exitRegionLogTailerOverride: (() -> ExitRegionLogTailer)?

    /// —— v1.5 T01（CORE_UPGRADE_SPEC §6.8/0.2/0.7）：配置提交收口 ——
    /// 统一提交点操作序号（0.7.1）：每次本地提交递增，旧序号的在途请求视为过期。
    var configSubmitSequence = 0
    /// 当前运行所用的启动配置记录（类型与读写辅助见 AppViewModel+RunningLaunch.swift）。
    let runningLaunchRecord = RunningLaunchStore()
    /// 升级事务在途时被拦下的重载待办：只记一次，事务收尾由 flushPendingConfigReloadIfNeeded 重算。
    var pendingConfigReloadAfterUpgrade = false

    var mediumFrequencyTask: Task<Void, Never>?
    var lowFrequencyTask: Task<Void, Never>?
    let streamCoordinator = StreamCoordinator()
    var connectionStatisticsService = ConnectionStatisticsService()
    var proxyPortsAutoSaveTask: Task<Void, Never>?
    var proxyPortsAutoSavePending = false
    var settingsFeedbackClearTask: Task<Void, Never>?
    var providerRefreshTask: Task<Void, Never>?
    var networkAutoStopTask: Task<Void, Never>?
    var networkAutoStartTask: Task<Void, Never>?
    var deferredEditableSettingsOverlayTask: Task<Void, Never>?
    var coreUpgradeFeedbackClearTask: Task<Void, Never>?
    var geoUpdateFeedbackClearTask: Task<Void, Never>?
    var dashboardUIUpgradeFeedbackClearTask: Task<Void, Never>?
    var configDirectoryMonitor: ConfigDirectoryMonitor?
    var trafficDecodeTask: Task<Void, Never>?
    /// —— 件L3（上游 Sitoi/ClashBar PR #134 适配）：流量流看门狗 ——
    var trafficWatchdogTask: Task<Void, Never>?
    var lastTrafficStreamWatchdogLogAt: Date?
    /// 评审 M-2（重修，按发起来源）：本次流量流重建尝试是否由看门狗发起（首包到达、
    /// 错误日志判定或不带参重建时消费清零）。
    var trafficStreamErrorLogWatchdogAttempt = false
    /// 评审 M-2：上次记录看门狗来源流量流错误日志的时间（注入时钟，10 分钟窗口）。
    var lastTrafficStreamWatchdogErrorLogAt: Date?
    /// 评审 M-1：看门狗路径最近一次拉起网络监视器的时间（注入时钟；唤醒路径不受节流，
    /// 每次都取新鲜状态，该时间戳仅用于看门狗路径的节流判定）。
    var lastNetworkMonitorReactivationAt: Date?
    var mihomoLogFlushTask: Task<Void, Never>?
    var startupRefreshTask: Task<Void, Never>?
    var autoStartTask: Task<Void, Never>?
    var configDirectoryDebounceTask: Task<Void, Never>?
    var providerRefreshGeneration: Int = 0
    var lastTrafficSampleAt: Date?
    var lastTrafficDecodeAt: Date = .distantPast
    var lastSavedSystemProxyExceptions: [String] = []
    var pendingTrafficPayload: Data?
    var pendingMihomoLogs: [AppErrorLogEntry] = []
    var modeSwitchInFlight = false

    var proxyProvidersAPIUnavailableLogged = false
    var lastAPIRefreshErrorFingerprint: String?
    var didStart = false
    var activatedTabRefreshGeneration: Int = 0
    var settingsUpdateGeneration: Int = 0
    var configFileSignatureSnapshot: [String: ConfigFileSignature] = [:]

    var canUseController: Bool {
        self.isRemoteTarget || self.isRuntimeRunning
    }

    // v1.4.0 件D（上游 4e8d41bb 移植）：纯远程模式与会话暂存态。
    @Published var isRemoteOnly = false
    @Published var remoteConfig: ConfigSnapshot?
    @Published var remotePortEdits: [ProxyPortKey: String] = [:]
    @Published var dashboardError: String?
    var localSessionBeforePreview: LocalSessionState?
    var localControllerBeforePreview: (address: String, secret: String?, ui: (enabled: Bool, name: String?))?
    var restoringLocalSession: LocalSessionState?
    var webUITask: Task<Void, Never>?
    var startupLatencyTask: Task<Void, Never>?
    var managedSystemProxy: (host: String, ports: SystemProxyPorts)?
    var hasStartedLocalSession = false

    /// 仪表盘态＝纯远程模式，或当前目标本身就是远程机器。
    var showsDashboard: Bool { self.isRemoteOnly || self.isRemoteTarget }

    /// 纯远程模式但当前还在本地目标：需要先选一台远程机器。
    var needsRemoteMachine: Bool { self.isRemoteOnly && !self.isRemoteTarget }

    /// 尚未选定远程机器时，流量之外的面板都依赖本地内核，只保留代理与系统两页。
    var availableTabs: [RootTab] {
        if self.needsRemoteMachine { return [.proxy, .system] }
        return RootTab.allCases
    }

    var pendingConfigChangeRestart = false
    var isLatestAppReleaseCheckInFlight = false
    var lastAppReleaseCheckAt: Date?

    let defaults = UserDefaults.standard
    @AppStorage("clashbar.auto.start.core") var autoStartCore: Bool = false
    @AppStorage("clashbar.systemproxy.auto_enable_on_launch") var autoEnableSystemProxyOnLaunch: Bool = false
    @AppStorage("clashbar.ssid.strategy.enabled") var ssidStrategyEnabledStorage: Bool = false
    @AppStorage("clashbar.statusbar.display.mode") private var statusBarDisplayModeRaw: String = StatusBarDisplayMode
        .iconOnly.rawValue
    @AppStorage("clashbar.proxy.node.hide_unavailable") var hideUnavailableProxyNodes: Bool = false
    @AppStorage("clashbar.proxy.switch.close_connections") var closeConnectionsOnProxySwitch: Bool = false
    let selectedConfigKey = "clashbar.config.selected.filename"
    let suspendedLocalSessionKey = "clashbar.local_session.suspended"
    let legacySelectedConfigKey = "clashbar.config.selected"
    let remoteConfigSourcesKey = "clashbar.config.remote.sources.v1"
    let remoteConfigSubscriptionsKey = "clashbar.config.remote.subscriptions.v2"
    let lastSuccessfulConfigPathKey = "clashbar.last.success.config.path"
    let editableSettingsSnapshotKey = "clashbar.settings.editable.snapshot.v1"
    let systemProxyEnabledOnQuitKey = "clashbar.system_proxy.enabled_on_quit"
    let systemProxyExceptionsKey = "clashbar.system_proxy.exceptions.v1"
    let tunStackKey = "clashbar.tun.stack"
    let ssidStrategyRulesKey = "clashbar.ssid.strategy.rules.v1"
    let uiLanguageKey = "clashbar.ui.language"
    let appearanceModeKey = "clashbar.ui.appearance.mode"

    let maxInMemoryLogEntries = 5000
    let hiddenPanelMaxInMemoryLogEntries = 20

    let maxBufferedMihomoLogEntries = 40
    let mihomoLogFlushIntervalNanoseconds: UInt64 = 150_000_000
    let foregroundMediumFrequencyIntervalNanoseconds: UInt64 = 4_000_000_000
    let backgroundMediumFrequencyIntervalNanoseconds: UInt64 = 12_000_000_000
    let foregroundLowFrequencyPrimaryTabsIntervalNanoseconds: UInt64 = 20_000_000_000
    let foregroundLowFrequencyOtherTabsIntervalNanoseconds: UInt64 = 45_000_000_000
    let backgroundLowFrequencyIntervalNanoseconds: UInt64 = 120_000_000_000
    let trafficPublishIntervalNanoseconds: UInt64 = 500_000_000
    /// 件L3：流量流看门狗周期、静默判定最小无数据间隔与恢复日志节流窗口。
    var trafficWatchdogIntervalNanoseconds: UInt64 = 5_000_000_000
    var trafficStreamStalenessInterval: TimeInterval = 15
    var trafficWatchdogLogThrottleInterval: TimeInterval = 600
    /// 评审 M-1：看门狗路径重建网络监视器的节流间隔（重建对流量恢复无直接帮助）。
    var networkMonitorReactivationThrottleInterval: TimeInterval = 60

    let defaultHealthcheckURL = "https://www.gstatic.com/generate_204"
    let defaultHealthcheckTimeoutMilliseconds = 5000
    var mediumFrequencyIntervalNanoseconds: UInt64 = 4_000_000_000
    var lowFrequencyIntervalNanoseconds: UInt64 = 20_000_000_000
    var currentConnectionsStreamIntervalMilliseconds: Int?
    var currentLogsStreamLevel: String?
    var clashbarLogFileURL: URL?
    var mihomoLogFileURL: URL?
    var clashbarLogStore: AppLogStore?
    var mihomoLogStore: AppLogStore?
    var didAttemptAutoStart = false
    var didCheckSystemProxyConsistencyOnLaunch = false
    var lastCoreFailureAlertKey: String?
    var lastCoreFailureAlertAt: Date?
    let coreFailureAlertThrottleInterval: TimeInterval = 20
    var networkReachabilityStatus: NetworkReachabilityStatus = .unknown
    var shouldResumeCoreAfterNetworkRecovery = false
    var isNetworkReachabilityMonitoring = false
    var isSSIDStrategyMonitoring = false
    var pendingCoreFeatureRecoveryState: CoreFeatureRecoveryState?
    var systemProxyLaunchRestoreMachine = SystemProxyLaunchRestoreMachine()
    var deferredEditableSettingsOverlay: (snapshot: EditableSettingsSnapshot, syncingKey: String)?
    var remoteConfigSubscriptions: [String: RemoteConfigSubscription] = [:]
    var ssidStrategyLastLogFingerprint: String?
    var pendingSSIDBindingConfigFileName: String?
    var ssidStrategyApplyTask: Task<Void, Never>?
    var remoteConfigAutoUpdateTask: Task<Void, Never>?
    var remoteConfigMenuRefreshTask: Task<Void, Never>?
    var externalControllerWarningKeys: Set<String> = []
    let streamJSONDecoder = JSONDecoder()
    let initialNoCoreSetupGuideShownKey = "clashbar.core.install.guide.shown.v1"
    let bundlesMihomoCore: Bool
    var didPresentInitialNoCoreSetupGuide = false

    /// —— v1.5 件G（CORE_UPGRADE_SPEC r11）：内核异常退出退避自启 ——
    /// 属性集中于本区块（见 AppViewModel+CoreCrashRecovery）。
    /// 当前登记的受管内核会话（启动成功后登记 pid＋代次；退出回调核对身份与代次）。
    var managedCoreSession: ManagedCoreSessionRecord?
    /// 退避与熔断判定（纯逻辑，时钟注入；手动启动／重启／主动切换配置才重置）。
    var coreCrashRestartPolicy = CoreCrashRestartPolicy()
    /// 单一恢复任务（抑制只推迟；手动停止／退出后绝不自动恢复）。
    var coreCrashRecoveryTask: Task<Void, Never>?
    /// 恢复任务节奏（测试可注入极小间隔）。
    var coreCrashRecoveryTiming = CoreCrashRecoveryTiming()
    /// 件G（评审 I3）：待对账事务记录的缓存判定——抑制轮询不每轮同步读盘；读盘一次
    /// 后缓存，对账收尾与新记录写入处置为无效（见 AppViewModel+CoreTransaction）。
    var pendingCoreTransactionRecordCached: Bool?

    /// —— v1.5 件L L2.3b：启动后回放手选与受限分支名称映射（并行施工约定：本批新增
    ///    存储属性集中于此；状态机与逻辑见 AppViewModel+RegionLockReplay.swift）——
    /// 已回放（或已整轮跳过）的选择会话代次（-1＝尚无回放轮）。 // v1.5 件L L2.3b
    var regionLockReplayedSessionGeneration = -1
    /// 回放任务在途（触发轮已发出 PUT、尚未全部收束）。 // v1.5 件L L2.3b
    var regionLockReplayTaskInFlight = false
    /// 回放任务句柄（会话代次切换时取消旧轮；测试可 await 其收束）。 // v1.5 件L L2.3b
    var regionLockReplayTask: Task<Void, Never>?
    /// 回放轮标识（防旧轮收尾误清新轮的在途标记）。 // v1.5 件L L2.3b
    var regionLockReplayRoundID = UUID()
    /// 待确认的回放组（内核组名 → 期望目标），下一份快照逐组读回比对。 // v1.5 件L L2.3b
    var regionLockReplayPendingConfirmations: [String: String] = [:]
    /// 延后组（原组名键）：账本修订晚于运行输入快照（评审 I4），下一份快照重试回放。 // v1.5 件L L2.3b
    var regionLockReplayDeferredGroups: Set<String> = []
    /// 连续回放失败计数（原组名键；确认成功清零，达到 2 纳入汇总通知）。 // v1.5 件L L2.3b
    var regionLockReplayConsecutiveFailures: [String: Int] = [:]
    /// 「选择未恢复」标记（原组名键；仅映射有效期间展示）。 // v1.5 件L L2.3b
    var regionLockSelectionNotRestored: Set<String> = []
    /// 账本损坏的回放告警已发标记（每进程一次）。 // v1.5 件L L2.3b
    var regionLockReplayLedgerCorruptionAlerted = false
    /// 回放汇总通知出口（测试注入记录 identifier／title／body；生产 nil＝走 ProxyGuardNotifier）。 // v1.5 件L L2.3b
    var regionLockReplayNoticeSink: (@MainActor (String, String, String) -> Void)?
    /// 协同修正（次要4）：延后到回放确认轮之后判撤销的清连范围（本代回放计划内的组——
    /// 回放恢复前重查 now 会把用户刚建立的新选择连接误关）。 // v1.5 件L 协同修正
    var regionLockDeferredCleanupScopes: [FailoverForcedCleanupScope] = []
    /// 延后清连任务句柄（测试可 await 收束）。 // v1.5 件L 协同修正
    var regionLockDeferredCleanupTask: Task<Void, Never>?

    /// —— v1.5 件L L2.3d：主核纠偏取证（AppViewModel+RegionLockEvidence；并行施工
    ///    约定：本批新增存储属性集中于此）——
    /// 取证会话监听端口（内存态；会话内稳定复用——受限产物逐字稳定优先，凭据与端口
    /// 轮换会令「只有有效产物变化才重载」失真）。 // v1.5 件L L2.3d
    var regionLockEvidenceListenerPort: Int?
    /// 取证会话凭据（内存持有；密码不进 note 持久化编码／日志与账本——受限产物
    /// YAML 因内核 users 认证需要必然包含密码，产物文件按 0600 收紧、监听只绑
    /// 127.0.0.1，凭据会话级随机）。 // v1.5 件L L2.3d
    var regionLockEvidenceCredential: RegionProbeCredential?
    /// 在途取证任务句柄（触发合并重跑用；测试可收束）。 // v1.5 件L L2.3d
    var regionLockEvidenceTask: Task<Void, Never>?
    /// 飞行中又有新触发（任务收尾时取最新状态补跑一轮）。 // v1.5 件L L2.3d
    var regionLockEvidenceRerunPending = false
    /// 取证结论注入位（生产 nil 走 live 取证执行器；测试注入替身）。 // v1.5 件L L2.3d
    var regionLockEvidenceVerdictOverride: (@MainActor (RegionLockEvidenceRequest) async -> RegionLockEvidenceVerdict)?
    /// 叶子身份解析注入位（生产走候选目录；测试注入替身）。 // v1.5 件L L2.3d
    var regionLockEvidenceIdentityResolverOverride: (@MainActor (String) -> String?)?
    /// —— v1.5 件L L2.3c2：链路图视图（逻辑见 AppViewModel+RegionLockLinkGraph.swift）——
    /// 链路图 sheet 呈现标记（入口按钮由 L2.3c1 接线；present/dismiss 见链路图扩展）。 // v1.5 件L L2.3c2
    @Published var isRegionLockLinkGraphSheetVisible = false
    /// 复验 Minor-1：探测活动发布代次——driftRecheck 轮被接受时 phase 不变、progress 已
    /// 为 nil，regionLockState 无 @Published 变化，重测按钮的在途禁用不会刷新；编排层在
    /// activeProbe 登记／清退（代次变化）时推进本字段立即发布一次刷新。 // v1.5 件L L2.3c2
    @Published var regionLockProbeActivityTick = 0
    /// 评审 I3＋复验 Important-1/Minor-2 及追加批：整页模型缓存（键控条目见
    /// RegionLockLinkGraphModelCacheEntry——配置稳定 ID＋远程态＋远程目标机器 ID＋
    /// 分钟桶，键不符视为未命中重建；仍由编排关键点每事件／进度发布整体失效）。
    /// nil＝需重建。 // v1.5 件L L2.3c2
    var regionLockLinkGraphModelCache: RegionLockLinkGraphModelCacheEntry?
    /// 评审 I3：目录缓存（按配置稳定 ID＋远程态键控；配置／证据关键点失效）。外层 nil＝
    /// 尚未计算；内层 catalog 为 nil＝已计算但无目录（远程／无配置）。 // v1.5 件L L2.3c2
    var regionLockLinkGraphCatalogCache: (configID: String?, isRemote: Bool, catalog: RegionCandidateCatalog?)?
    /// 评审 I3：目录实际合成次数（观测／测试断言缓存命中；无关键点变化时不增长）。 // v1.5 件L L2.3c2
    var regionLockLinkGraphCatalogBuildCount = 0
    /// —— v1.5 件L L2.3c1：AI 出口地区锁定界面状态（逻辑见 AppViewModel+RegionLockSettings.swift，
    ///    视图见 SystemTabView+RegionLock.swift 与 ProxyTabView+RegionLock.swift）——
    /// 开启确认弹层可见性（系统页开关与代理页一键开启共用；取消＝不开）。 // v1.5 件L L2.3c1
    @Published var isRegionLockEnableSheetVisible = false
    /// 开启确认弹层打开时的候选建议快照（nil＝无匹配，由用户手选）。 // v1.5 件L L2.3c1
    var regionLockEnableDraftSuggestion: RegionLockCandidateSuggestion?
    /// 改锁确认请求（D16：先显示旧目标和新目标，取消零写入；nil＝无请求）。 // v1.5 件L L2.3c1
    @Published var regionLockChangeRequest: RegionLockChangeRequest?
    /// 策略写入修订号（仅写策略的设置变化也驱动界面刷新；低频）。 // v1.5 件L L2.3c1
    @Published var regionLockPolicyRevision = 0
    /// 代理页候选一键开启提示（D12；组名签名变化才重算，不逐快照解析配置）。 // v1.5 件L L2.3c1
    @Published var regionLockCandidateSuggestion: RegionLockCandidateSuggestion?
    /// 候选提示对应的组名签名（configID＋排序组名）。 // v1.5 件L L2.3c1
    var regionLockCandidateSignature: String?
    /// 严格模式关闭确认探针（生产 nil＝runModalAlert；测试注入应答，取消＝false）。 // v1.5 件L L2.3c1
    var regionLockStrictOffConfirmationProbe: (@MainActor () -> Bool)?
    /// 仅提醒评估发现的不一致（期望／实测；代理页行内提示持续展示，主动检测一致即清除）。 // v1.5 件L L2.3c1
    @Published var regionLockNotifyOnlyMismatch: RegionLockNotifyOnlyMismatch?
    /// 仅提醒通知出口（测试注入记录 title／body；生产 nil＝走 ProxyGuardNotifier）。 // v1.5 件L L2.3c1
    var regionLockNotifyOnlyNoticeSink: (@MainActor (String, String) -> Void)?
    /// 重开严格模式确认探针（生产 nil＝runModalAlert；测试注入应答，取消＝false）。 // v1.5 件L L2.3c1
    var regionLockNotifyOnlyReenableConfirmationProbe: (@MainActor () -> Bool)?
    /// 地区锁定设置操作被拦截时的持续提示（如目录不可判定无法改锁；成功发起新操作即清除）。 // v1.5 件L L2.3c1
    @Published var regionLockSettingsNotice: String?
    /// 启用前检查判定（requestRegionLockEnable 打开弹层前计算一次；弹层 onAppear 读取，
    /// 打开期间不重复计算）。非发布属性。 // v1.5 件L L4
    var regionLockEnablePreflight: RegionLockEnablePreflight = .ok
    /// 兜底 a 冻结上报总开关（一行开关）：目检项 7 出现往返抖动时改 true 启用冻结；
    /// false＝主路径（折叠动画期间正常上报）。 // v1.5 件L L4
    static let regionLockFoldHeightFreezeEnabled = false
    /// 折叠动画冻结标记（兜底 a；总开关关闭时恒 false）。@Published 使复位（true→false）
    /// 触发根视图 onChange 补报，不依赖视图因其它原因碰巧重估。 // v1.5 件L L4
    @Published var regionLockFoldAnimating = false
    /// 冻结期间被忽略的最后一次内容高度测量（复位处显式补报）。 // v1.5 件L L4
    var regionLockFoldLastMeasuredHeight: CGFloat = 0
    /// 折叠冻结复位任务句柄（连点时取消上一轮，保证冻结覆盖最后一次动画）。 // v1.5 件L L4
    var regionLockFoldResetTask: Task<Void, Never>?

    init(dependencies: AppDependencies) {
        self.processManager = dependencies.processManager
        self.coreOrphanCleaner = dependencies.coreOrphanCleaner
        self.configService = dependencies.configService
        self.systemProxyService = dependencies.systemProxyService
        self.tunPermissionService = dependencies.tunPermissionService
        self.launchAtLoginService = dependencies.launchAtLoginService
        self.workingDirectoryManager = dependencies.workingDirectoryManager
        self.tunnelProber = dependencies.tunnelProber
        self.manualSelectionStore = ManualSelectionStore(
            stateDirectory: dependencies.workingDirectoryManager.stateDirectoryURL)
        self.regionAdmissionStore = RegionAdmissionStore(
            stateDirectory: dependencies.workingDirectoryManager.stateDirectoryURL)
        self.regionLockPolicyStore = RegionLockPolicyStore(
            stateDirectory: dependencies.workingDirectoryManager.stateDirectoryURL)
        self.regionExitProbing = dependencies.regionExitProbing
        self.coreCapabilityStore = CoreCapabilityStore(
            workingDirectoryManager: dependencies.workingDirectoryManager)
        self.processStorage = ProcessStorage(
            directory: dependencies.workingDirectoryManager.stateDirectoryURL)
        self.networkReachabilityMonitor = dependencies.networkReachabilityMonitor
        self.ssidMonitorService = dependencies.ssidMonitorService
        self.remoteMachineStore = dependencies.remoteMachineStore
        self.serviceCheckStore = dependencies.serviceCheckStore
        self.exitCheckSiteStore = dependencies.exitCheckSiteStore
        self.exitCheckSiteProber = dependencies.exitCheckSiteProber
        self.exitRegionFetcherFactory = dependencies.exitRegionFetcherFactory
        self.proxyGroupIconCache = dependencies.proxyGroupIconCache
        self.clashbarLogStore = dependencies.clashbarLogStore
        self.mihomoLogStore = dependencies.mihomoLogStore
        self.clashbarLogFileURL = dependencies.clashbarLogStore.logFileURL
        self.mihomoLogFileURL = dependencies.mihomoLogStore.logFileURL
        self.bundlesMihomoCore = Self.resolveBundledMihomoCoreFlag()
        self.coreCapabilityStore.onDiagnostic = { [weak self] reason in
            guard let self else { return }
            self.appendLog(level: "warning", message: self.tr("log.core_capability.state_unreadable", reason))
        }
        self.manualSelectionStore.onDiagnostic = { [weak self] reason in
            guard let self else { return }
            self.appendLog(level: "warning", message: self.tr("log.manual_selection.state_unreadable", reason))
        }
        self.regionAdmissionStore.onDiagnostic = { [weak self] kind, reason in
            guard let self else { return }
            switch kind {
            case .loadDamaged:
                // 加载损伤：每进程只告警一次（守卫只作用于这一路）。
                guard !Self.didLogAdmissionDamage else { return }
                Self.didLogAdmissionDamage = true
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.admission_state_unreadable", reason))
            case .persistFailed:
                self.appendLog(
                    level: "warning",
                    message: self.tr("log.region_lock.admission_state_unwritable", reason))
            }
        }
        self.regionAdmissionStore.onPersistenceHealthChanged = { degraded in
            guard !degraded else { return }
            // 持久化恢复：复位加载损伤告警守卫，新故障可再报（对齐账本「恢复后可再报」语义）。
            Self.didLogAdmissionDamage = false
        }
        self.regionLockPolicyStore.onDiagnostic = { [weak self] reason in
            guard let self else { return }
            self.appendLog(
                level: "warning",
                message: self.tr("log.region_lock.policy_state_unreadable", reason))
        }
        self.manualSelectionPersistenceDegraded = self.manualSelectionStore.isPersistenceDegraded
        self.manualSelectionStore.onPersistenceHealthChanged = { [weak self] degraded in
            self?.manualSelectionPersistenceDegraded = degraded
        }
        self.manualSelectionLedgerCorrupted = self.manualSelectionStore.isLedgerCorrupted
        self.manualSelectionStore.onLedgerCorruptedChanged = { [weak self] corrupted in
            self?.manualSelectionLedgerCorrupted = corrupted
        }
        self.uiLanguage = loadPersistedUILanguage()
        self.appearanceMode = loadPersistedAppearanceMode()
        applyAppAppearance()
        configureStreamCoordinator()
        refreshLaunchAtLoginStatus()
        self.configureManagedProcessCallbacks()
    }

    isolated deinit {
        self.cancelOwnedTasks()
    }
}

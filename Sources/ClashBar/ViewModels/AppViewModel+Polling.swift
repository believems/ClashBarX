import Foundation

@MainActor
extension AppViewModel {
    func startPolling() {
        self.teardownStreams()
        self.ensurePeriodicTasksForCurrentVisibility()
        // v1.5 件F：故障切换监视随轮询启停，不依赖面板可见性（面板关闭时由它补取组快照）。
        self.updateFailoverMonitorState()
        // 停核收尾取消了代理守护任务：轮询启动（内核引导完成）即幂等恢复。
        self.startProxyGuardIfNeeded()
        self.updateDataAcquisitionPolicy()
    }

    func cancelPolling() {
        self.teardownStreams()
    }

    private func teardownStreams() {
        mediumFrequencyTask?.cancel()
        lowFrequencyTask?.cancel()
        for kind in StreamKind.allCases {
            cancelStream(kind)
        }
        mediumFrequencyTask = nil
        lowFrequencyTask = nil
        currentConnectionsStreamIntervalMilliseconds = nil
        self.stopTrafficStreamWatchdog()
        self.stopFailoverMonitor()
    }

    private func startPeriodicTask(
        intervalProvider: @escaping (AppViewModel) -> UInt64,
        operation: @escaping (AppViewModel) async -> Void) -> Task<Void, Never>
    {
        Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                do {
                    let interval = max(1_000_000_000, intervalProvider(self))
                    try await Task.sleep(nanoseconds: interval)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                await operation(self)
            }
        }
    }

    private func ensurePeriodicTasksForCurrentVisibility() {
        guard isPanelPresented else {
            mediumFrequencyTask?.cancel()
            mediumFrequencyTask = nil
            lowFrequencyTask?.cancel()
            lowFrequencyTask = nil
            return
        }
        if mediumFrequencyTask == nil {
            mediumFrequencyTask = self.startPeriodicTask(
                intervalProvider: {
                    $0.apiStatus == .degraded
                        ? 1_000_000_000
                        : $0.mediumFrequencyIntervalNanoseconds
                },
                operation: { await $0.refreshMediumFrequency() })
        }
        if lowFrequencyTask == nil {
            lowFrequencyTask = self.startPeriodicTask(
                intervalProvider: { $0.lowFrequencyIntervalNanoseconds },
                operation: { await $0.refreshLowFrequency() })
        }
    }

    func refreshFromAPI(includeSlowCalls: Bool) async {
        await self.refreshHighFrequency()
        await self.refreshMediumFrequency()
        if includeSlowCalls {
            await self.refreshLowFrequency()
        }
    }

    // MARK: - 件L3（上游 Sitoi/ClashBar PR #134 适配）：流量流看门狗

    /// 连接静默死亡（收不到 RST、receive 无超时）时错误路径不触发，状态栏网速
    /// 冻结在最后一个快照——看门狗兜底：流量 WS 缺失或 15 秒无新数据即强制重建
    /// 并刷新网络监视器。生命周期与流量流一致（updateDataAcquisitionPolicy），
    /// 面板收起且纯图标时不留守。
    func startTrafficStreamWatchdogIfNeeded() {
        guard self.trafficWatchdogTask == nil else { return }
        let watchdogInterval = self.trafficWatchdogIntervalNanoseconds
        self.trafficWatchdogTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: watchdogInterval)
                } catch {
                    return
                }
                self?.enforceTrafficStreamFreshnessIfNeeded()
            }
        }
    }

    func stopTrafficStreamWatchdog() {
        self.trafficWatchdogTask?.cancel()
        self.trafficWatchdogTask = nil
    }

    func enforceTrafficStreamFreshnessIfNeeded() {
        guard self.isRemoteTarget || self.processManager.isRunning,
              self.statusBarDisplayMode != .iconOnly || self.isPanelPresented,
              self.webSocketTask(for: .traffic) == nil
              || self.streamCoordinator.isStreamStale(
                  key: StreamKind.traffic.key,
                  minimumIdleInterval: self.trafficStreamStalenessInterval)
        else { return }

        self.reactivateNetworkReachabilityMonitoringIfStale(respectMonitorThrottle: true)
        self.logTrafficStreamRecoveryThrottled()
        self.startTrafficStream(initiatedByWatchdog: true)
    }

    func logTrafficStreamRecoveryThrottled() {
        let now = Date()
        if let lastLoggedAt = self.lastTrafficStreamWatchdogLogAt,
           now.timeIntervalSince(lastLoggedAt) < self.trafficWatchdogLogThrottleInterval
        {
            return
        }
        self.lastTrafficStreamWatchdogLogAt = now
        self.appendLog(level: "info", message: tr("log.stream.traffic_recovered"))
    }

    /// 评审 M-2（重修，按发起来源）：仅当错误来自看门狗发起的那次重建尝试、且距上次
    /// 看门狗来源错误日志不足 10 分钟时抑制（持续故障期最多每 10 分钟一条，不完全静默）。
    /// 判定即消费标记（该次尝试至多一条错误）；非看门狗路径一律照常记录且不更新窗口。
    /// 非抑制时更新窗口时间戳（注入时钟），供后续看门狗尝试判定。
    func consumeTrafficStreamWatchdogErrorLogSuppression() -> Bool {
        guard self.trafficStreamErrorLogWatchdogAttempt else { return false }
        self.trafficStreamErrorLogWatchdogAttempt = false
        let now = self.streamCoordinator.now()
        if let lastLoggedAt = self.lastTrafficStreamWatchdogErrorLogAt,
           now.timeIntervalSince(lastLoggedAt) < self.trafficWatchdogLogThrottleInterval
        {
            return true
        }
        self.lastTrafficStreamWatchdogErrorLogAt = now
        return false
    }

    private func refreshHighFrequency() async {
        self.updateDataAcquisitionPolicy()
    }

    func setPanelVisibility(_ presented: Bool) {
        guard isPanelPresented != presented else { return }
        isPanelPresented = presented
        // 服务连通性检查只在面板打开期间探测（开面板立即刷 + 周期刷，关面板即停）。
        self.serviceCheckStore.setPanelPresented(presented)
        if !presented {
            // 落盘未保存的端口草稿（内部会取消自动保存任务）。
            self.flushProxyPortsAutoSaveIfNeeded()
            // 曲线历史刻意不在这里清空：它只活在内存里，面板重新打开时应当接着展示。
            // 真正该重置的时机是内核停止或切换目标机器，由 resetTrafficPresentation() 负责。
            self.resetTrafficTotalsForHiddenPanel()
            self.releasePanelCachedData()
            self.stopRemoteConfigMenuRefreshTimer()
        }
        trimInMemoryLogsForCurrentVisibility()
        self.updateDataAcquisitionPolicy()

        guard presented else { return }
        self.refreshRemoteConfigMenuStates()
        self.startRemoteConfigMenuRefreshTimerIfNeeded()
        self.flushPendingTrafficSnapshotIfNeeded(immediately: true)
        self.scheduleRefreshForActivatedTab(activeMenuTab)
        Task { [weak self] in
            await self?.refreshLatestAppRelease()
            // v1.5 件C：面板打开刷新内核可用性识别，并做通道节流检查（失败静默）。
            await self?.refreshManagedCoreAvailability()
            await self?.checkCoreReleaseUpdateInBackground()
        }
    }

    func setActiveMenuTab(_ tab: RootTab) {
        let changed = activeMenuTab != tab
        activeMenuTab = tab
        self.updateDataAcquisitionPolicy()

        guard changed else { return }
        self.scheduleRefreshForActivatedTab(tab)
    }

    private func scheduleRefreshForActivatedTab(_ tab: RootTab) {
        activatedTabRefreshGeneration += 1
        let generation = activatedTabRefreshGeneration
        Task { [weak self] in
            guard let self else { return }
            await self.refreshForActivatedTab(tab, generation: generation)
        }
    }

    private func desiredDataAcquisitionPolicy(
        panelPresented: Bool,
        activeTab: RootTab) -> DataAcquisitionPolicy
    {
        // 面板关闭且状态栏为「仅图标」时流量流停掉，重开时速率从头计。
        let trafficEnabled = panelPresented
            || self.statusBarDisplayMode != .iconOnly

        if !panelPresented {
            return DataAcquisitionPolicy(
                enableTrafficStream: trafficEnabled,
                enableMemoryStream: self.memoryGuardEnabled,
                enableConnectionsStream: true,
                connectionsIntervalMilliseconds: 1000,
                // 守护开启时挂机也保持日志流：拨号错误激增的即时触发源依赖它。
                enableLogsStream: self.proxyGuardEnabled,
                mediumFrequencyIntervalNanoseconds: self.backgroundMediumFrequencyIntervalNanoseconds,
                lowFrequencyIntervalNanoseconds: self.backgroundLowFrequencyIntervalNanoseconds)
        }

        let lowFrequencyInterval: UInt64 = switch activeTab {
        case .proxy, .rules:
            self.foregroundLowFrequencyPrimaryTabsIntervalNanoseconds
        default:
            self.foregroundLowFrequencyOtherTabsIntervalNanoseconds
        }

        let memoryEnabled = activeTab == .proxy || self.memoryGuardEnabled
        // 守护开启时不在日志 tab 也保持日志流（拨号错误即时触发源）。
        let logsEnabled = activeTab == .logs || self.proxyGuardEnabled

        return DataAcquisitionPolicy(
            enableTrafficStream: trafficEnabled,
            enableMemoryStream: memoryEnabled,
            enableConnectionsStream: true,
            connectionsIntervalMilliseconds: 1000,
            enableLogsStream: logsEnabled,
            mediumFrequencyIntervalNanoseconds: self.foregroundMediumFrequencyIntervalNanoseconds,
            lowFrequencyIntervalNanoseconds: lowFrequencyInterval)
    }

    func updateDataAcquisitionPolicy() {
        guard !self.needsRemoteMachine else {
            self.stopTrafficStreamWatchdog()
            return
        }
        guard self.isRemoteTarget || self.processManager.isRunning else {
            self.ensurePeriodicTasksForCurrentVisibility()
            mediumFrequencyIntervalNanoseconds = foregroundMediumFrequencyIntervalNanoseconds
            lowFrequencyIntervalNanoseconds = foregroundLowFrequencyPrimaryTabsIntervalNanoseconds
            self.stopTrafficStreamWatchdog()
            return
        }

        let policy = self.desiredDataAcquisitionPolicy(
            panelPresented: isPanelPresented,
            activeTab: activeMenuTab)

        mediumFrequencyIntervalNanoseconds = policy.mediumFrequencyIntervalNanoseconds
        lowFrequencyIntervalNanoseconds = policy.lowFrequencyIntervalNanoseconds
        self.ensurePeriodicTasksForCurrentVisibility()
        self.applyStreamPolicy(policy)
        // 看门狗随流量流生命周期启停：流在（或应在）时守护静默死亡，流确定停时不留守。
        if policy.enableTrafficStream {
            self.startTrafficStreamWatchdogIfNeeded()
        } else {
            self.stopTrafficStreamWatchdog()
        }
    }

    func refreshForActivatedTab(_ tab: RootTab, generation: Int? = nil) async {
        guard self.isRemoteTarget || self.processManager.isRunning else { return }

        func shouldContinueRefresh() -> Bool {
            guard let generation else { return true }
            return generation == activatedTabRefreshGeneration
        }

        guard shouldContinueRefresh() else { return }

        switch tab {
        case .proxy:
            await self.refreshMediumFrequency()
            guard shouldContinueRefresh() else { return }
            await refreshProvidersAndRules()
        case .rules:
            await refreshProvidersAndRules()
        case .connections:
            await self.refreshConnections()
        case .logs:
            break
        case .system, .network:
            await self.refreshMediumFrequency()
            guard shouldContinueRefresh() else { return }
            if !self.isRemoteTarget, self.hasSystemProxyOpenIntent {
                await self.refreshSystemProxyStatus()
            }
        }
    }

    private func fetchProxyProvidersSummarySafely(client: any MihomoAPITransporting) async
    -> (providers: [String: ProviderDetail], error: Error?) {
        do {
            let providers: ProviderSummary = try await client.request(.proxyProviders)
            return (providers.providers, nil)
        } catch {
            return ([:], error)
        }
    }

    private func captureAPIResult<Value>(
        _ operation: () async throws -> Value) async -> Result<Value, Error>
    {
        do {
            return try await .success(operation())
        } catch {
            return .failure(error)
        }
    }

    private func applyProxyGroupsWithDeferredProviders(
        _ response: ProxyGroupsResponse,
        providersTask: Task<(providers: [String: ProviderDetail], error: Error?), Never>,
        fetchToken: Int)
    {
        self.proxyStore.proxyGroupsRefreshGeneration += 1
        let generation = self.proxyStore.proxyGroupsRefreshGeneration
        self.applyProxyGroupsResponse(response, fetchToken: fetchToken)

        Task { [weak self] in
            let providersResult = await providersTask.value
            guard let self, !Task.isCancelled,
                  generation == self.proxyStore.proxyGroupsRefreshGeneration else { return }
            self.noteProxyProvidersAPIAvailability(error: providersResult.error)
            if !providersResult.providers.isEmpty {
                // 延迟补全按同一取数令牌重投同一响应：快照消费侧只消费一次。
                self.applyProxyGroupsResponse(
                    response,
                    proxyProviders: providersResult.providers,
                    fetchToken: fetchToken)
            }
        }
    }

    private func refreshMediumFrequency() async {
        guard !self.needsRemoteMachine else { return }
        // v1.5 评审 S2：开关只能经面板切换，面板打开期间每个轮询节拍同步监视启停。
        self.updateFailoverMonitorState()
        await runRefresh {
            let client = try self.clientOrThrow()

            if self.activeMenuTab == .proxy {
                async let versionTask: Result<VersionInfo, Error> = self.captureAPIResult {
                    try await client.request(.version)
                }
                async let configTask: Result<ConfigSnapshot, Error> = self.captureAPIResult {
                    try await client.request(.getConfigs)
                }
                let proxyGroupsFetchToken = self.nextProxyGroupsFetchToken()
                async let proxyGroupsTask: Result<ProxyGroupsResponse, Error> = self.captureAPIResult {
                    try await client.request(.proxies)
                }
                let providersTask = Task {
                    await self.fetchProxyProvidersSummarySafely(client: client)
                }

                var firstError: Error?
                guard client === self.apiClient, !Task.isCancelled else {
                    providersTask.cancel()
                    return
                }
                switch await proxyGroupsTask {
                case let .success(resolvedGroups):
                    self.applyProxyGroupsWithDeferredProviders(
                        resolvedGroups,
                        providersTask: providersTask,
                        fetchToken: proxyGroupsFetchToken)
                case let .failure(error):
                    providersTask.cancel()
                    firstError = error
                }

                let (versionResult, configResult) = await (versionTask, configTask)
                switch versionResult {
                case let .success(versionInfo):
                    self.version = versionInfo.version
                case let .failure(error):
                    firstError = firstError ?? error
                }

                switch configResult {
                case let .success(configSnapshot):
                    self.applyRuntimeConfigSnapshot(configSnapshot)
                case let .failure(error):
                    firstError = firstError ?? error
                }

                if let firstError {
                    throw firstError
                }
            } else {
                async let versionTask: VersionInfo = client.request(.version)
                async let configTask: ConfigSnapshot = client.request(.getConfigs)
                let (versionInfo, configSnapshot) = try await (versionTask, configTask)
                guard client === self.apiClient, !Task.isCancelled else { return }
                self.version = versionInfo.version
                self.applyRuntimeConfigSnapshot(configSnapshot)
            }
        }
    }

    func fetchRuntimeConfigSnapshot() async throws -> ConfigSnapshot {
        let client = try clientOrThrow()
        let config: ConfigSnapshot = try await client.request(.getConfigs)
        guard client === self.apiClient else { throw CancellationError() }
        self.applyRuntimeConfigSnapshot(config)
        return config
    }

    func applyRuntimeConfigSnapshot(_ config: ConfigSnapshot) {
        // 值有变化才赋值：@Published 对相同值也会广播 objectWillChange，而中频轮询每轮都经过这里，
        // 无条件赋值会让观察 AppViewModel 的视图每轮重算一遍。
        let remoteMode = normalizeMode(config.mode)
        if self.isRemoteTarget {
            // v1.4.0 件D A11：远程快照是编辑草稿与设置面的基线。
            self.remoteConfig = config
        }
        if let remoteMode, !preserveLocalSettingsOnNextSync, currentMode != remoteMode {
            currentMode = remoteMode
        }
        if let level = config.logLevel, logLevel != level {
            logLevel = level
        }

        self.assignIfChanged(\.port, config.port)
        self.assignIfChanged(\.socksPort, config.socksPort)
        self.assignIfChanged(\.redirPort, config.redirPort)
        self.assignIfChanged(\.tproxyPort, config.tproxyPort)
        self.assignIfChanged(\.mixedPort, config.mixedPort ?? 0)

        if let stack = config.tun?.stack?.trimmedNonEmpty, tunStack != stack {
            tunStack = stack
        }

        if !self.isRemoteTarget, let externalController = config.externalController {
            applyExternalControllerFromConfig(externalController)
        }
        if self.isRemoteTarget || config.externalUIURL != nil || config.externalUIName != nil {
            self.applyExternalUIConfiguration(
                hasURL: config.externalUIURL.trimmedNonEmpty != nil,
                name: config.externalUIName)
        }
        syncEditableSettings(from: config)
        refreshLogsStreamLevelIfNeeded()
    }

    private func assignIfChanged<Value: Equatable>(
        _ keyPath: ReferenceWritableKeyPath<AppViewModel, Value>, _ newValue: Value)
    {
        guard self[keyPath: keyPath] != newValue else { return }
        self[keyPath: keyPath] = newValue
    }

    func resetTrafficPresentation() {
        traffic = TrafficSnapshot(up: 0, down: 0)
        self.clearTrafficPresentationHistory()
    }

    func clearProxyPresentation() {
        self.proxyStore.proxyGroupsRefreshGeneration += 1
        // 切机、重启等清空组快照的时点：选择会话代次切换，基线重建（第一次采样不算变化）。
        self.noteProxySelectionSessionChanged()
        proxyGroups = []
        proxyDelaySamples = [:]
        proxyNodeTypes = [:]
        groupLatencyLoading = []
        isTestingAllGroupLatencies = false
        proxyLatencyTesting = []
        providerProxyCount = 0
        proxyProvidersDetail = [:]
        providerUpdating = []
    }

    func clearTrafficPresentationHistory() {
        displayUpTotal = 0
        displayDownTotal = 0
        lastTrafficSampleAt = nil
    }

    func resetTrafficTotalsForHiddenPanel() {
        displayUpTotal = 0
        displayDownTotal = 0
        lastTrafficSampleAt = nil
    }

    private func releasePanelCachedData() {
        connectionsStore.connectionsCount = 0
        connectionsStore.connections.removeAll(keepingCapacity: false)
        connectionsStore.statistics = .empty

        memory = MemorySnapshot(inuse: 0)

        groupLatencyLoading.removeAll(keepingCapacity: false)
        isTestingAllGroupLatencies = false
        proxyLatencyTesting.removeAll(keepingCapacity: false)

        // 规则数据与 proxyGroups 一样跨面板开关保留：代理页激活标记依赖末条 MATCH/FINAL 规则，
        // 若关面板即清空，重开时会在补拉完成前丢失标记。新鲜度由代理页激活时的无条件补拉保证。
        // 常驻内存上限为 /rules 全集（约 20000 条、2-4MB），是有意的取舍而非泄漏。
    }

    func updateTrafficTotals(from snapshot: TrafficSnapshot) {
        if let upTotal = snapshot.upTotal, let downTotal = snapshot.downTotal {
            displayUpTotal = max(0, upTotal)
            displayDownTotal = max(0, downTotal)
            lastTrafficSampleAt = Date()
            return
        }

        let now = Date()
        if let last = lastTrafficSampleAt {
            let delta = max(0, now.timeIntervalSince(last))
            displayUpTotal += Int64(Double(max(0, snapshot.up)) * delta)
            displayDownTotal += Int64(Double(max(0, snapshot.down)) * delta)
        }
        lastTrafficSampleAt = now
    }

    private func refreshLowFrequency() async {
        guard !self.needsRemoteMachine else { return }
        switch activeMenuTab {
        case .proxy:
            await refreshProvidersAndRules()
            if !self.isRemoteTarget {
                await self.refreshSystemProxyStatus()
            }
        case .rules:
            await refreshProvidersAndRules()
        case .system, .network:
            if !self.isRemoteTarget {
                await self.refreshSystemProxyStatus()
            }
        case .connections, .logs:
            break
        }
    }

    func refreshProxyGroups() async {
        await runRefresh {
            let client = try self.clientOrThrow()
            let fetchToken = self.nextProxyGroupsFetchToken()
            let providersTask = Task {
                await self.fetchProxyProvidersSummarySafely(client: client)
            }
            do {
                let resolvedGroups: ProxyGroupsResponse = try await client.request(.proxies)
                self.applyProxyGroupsWithDeferredProviders(
                    resolvedGroups,
                    providersTask: providersTask,
                    fetchToken: fetchToken)
            } catch {
                providersTask.cancel()
                throw error
            }
        }
    }

    private func noteProxyProvidersAPIAvailability(error: Error?) {
        if let error {
            guard !self.proxyProvidersAPIUnavailableLogged else { return }
            self.proxyProvidersAPIUnavailableLogged = true
            self.appendLog(
                level: "info",
                message: tr("log.providers.api_unavailable", error.localizedDescription))
        } else if self.proxyProvidersAPIUnavailableLogged {
            self.proxyProvidersAPIUnavailableLogged = false
        }
    }

    private func applyProxyGroupsResponse(
        _ response: ProxyGroupsResponse,
        proxyProviders: [String: ProviderDetail] = [:],
        fetchToken: Int? = nil)
    {
        let providerLookup = proxyProviders.isEmpty ? self.proxyProvidersDetail : proxyProviders
        let proxiesWithHealthcheckConfig = response.proxies.values.map { proxy in
            let provider = providerLookup[proxy.name]
            let resolvedTestURL = proxy.testUrl?.trimmedNonEmpty ?? provider?.testUrl?.trimmedNonEmpty
            let resolvedTimeout = proxy.timeout.flatMap { $0 > 0 ? $0 : nil }
                ?? provider?.timeout.flatMap { $0 > 0 ? $0 : nil }

            return ProxyGroup(
                name: proxy.name,
                type: proxy.type,
                now: proxy.now,
                all: proxy.all,
                testUrl: resolvedTestURL,
                timeout: resolvedTimeout,
                icon: proxy.icon,
                hidden: proxy.hidden,
                fixed: proxy.fixed,
                delayHistory: proxy.delayHistory)
        }

        let sortIndex = (response.proxies["GLOBAL"]?.all ?? []) + ["GLOBAL"]
        var sortIndexMap: [String: Int] = [:]
        for (index, name) in sortIndex.enumerated() where sortIndexMap[name] == nil {
            sortIndexMap[name] = index
        }

        let groups = proxiesWithHealthcheckConfig
            .enumerated()
            .filter { !$0.element.all.isEmpty }
            .sorted { lhs, rhs in
                let lhsOrder = sortIndexMap[lhs.element.name] ?? .max
                let rhsOrder = sortIndexMap[rhs.element.name] ?? .max

                if lhsOrder != rhsOrder {
                    return lhsOrder < rhsOrder
                }

                return lhs.element.name.localizedCaseInsensitiveCompare(rhs.element.name) == .orderedAscending
            }
            .map(\.element)

        var delaySamples: [String: [Int]] = [:]
        var nodeTypes: [String: String] = [:]
        for proxy in response.proxies.values {
            // 类型表全量收录（含组）：弹层子组行同样要显示类型徽标，与 Windows 侧 TL-88 口径一致。
            if let type = proxy.type.trimmedNonEmpty {
                nodeTypes[proxy.name] = type
            }
            if !proxy.delayHistory.isEmpty {
                delaySamples[proxy.name] = proxy.delayHistory
            }
        }

        for provider in providerLookup.values {
            for node in provider.proxies ?? [] {
                if !node.delayHistory.isEmpty, delaySamples[node.name] == nil {
                    delaySamples[node.name] = node.delayHistory
                }
                if let type = node.type.trimmedNonEmpty, nodeTypes[node.name] == nil {
                    nodeTypes[node.name] = type
                }
            }
        }

        self.proxyGroups = groups
        self.proxyDelaySamples = Self.mergeProxyDelaySamples(
            api: delaySamples,
            previous: self.proxyDelaySamples)
        self.proxyNodeTypes = nodeTypes

        if let fetchToken {
            // v1.5 件L/F：本地组快照的唯一消费入口（外部改选识别、固定自动组、
            // 首检提示与故障切换监视共用，按取数令牌去重）。
            self.consumeProxyGroupsSnapshot(response, fetchToken: fetchToken)
        }
    }

    private static func mergeProxyDelaySamples(
        api: [String: [Int]],
        previous: [String: [Int]]) -> [String: [Int]]
    {
        var merged = api
        for (name, existing) in previous {
            guard !existing.isEmpty else { continue }
            guard let apiSamples = api[name], !apiSamples.isEmpty else {
                merged[name] = Array(existing.suffix(ProxyDelayHistory.limit))
                continue
            }
            // 内核已判定该节点失败（最新样本为 0）时，必须如实采用 API 序列。
            // 否则 mergeDelaySeries 在两序列无重叠时会偏向保留本地旧序列，
            // 把断档前最后一次成功的延迟值永远钉在界面上（节点实际早已超时，
            // 且全 0 的 API 序列此后永远无法通过重叠校验翻案）。
            // 断档的典型来源：面板关闭期间暂停轮询 + 内核重启清空 history。
            if apiSamples.last == 0 {
                merged[name] = apiSamples
                continue
            }
            merged[name] = Self.mergeDelaySeries(api: apiSamples, previous: existing)
        }
        return merged
    }

    private static func mergeDelaySeries(api: [Int], previous: [Int]) -> [Int] {
        let limit = ProxyDelayHistory.limit

        func overlap(from earlier: [Int], to later: [Int]) -> Int {
            let maximum = min(earlier.count, later.count)
            guard maximum > 0 else { return 0 }
            for count in stride(from: maximum, through: 1, by: -1)
                where earlier.suffix(count).elementsEqual(later.prefix(count))
            {
                return count
            }
            return 0
        }

        let previousFollowsAPI = overlap(from: api, to: previous)
        let apiFollowsPrevious = overlap(from: previous, to: api)

        if previousFollowsAPI > apiFollowsPrevious {
            let chosen = previous.count > previousFollowsAPI ? previous : api
            return Array(chosen.suffix(limit))
        }
        if apiFollowsPrevious > previousFollowsAPI {
            let chosen = api.count > apiFollowsPrevious ? api : previous
            return Array(chosen.suffix(limit))
        }
        if previousFollowsAPI > 0 {
            let chosen = previous.count >= api.count ? previous : api
            return Array(chosen.suffix(limit))
        }

        if previous.last == api.last {
            let chosen = previous.count >= api.count ? previous : api
            return Array(chosen.suffix(limit))
        }

        if previous.count >= api.count {
            return Array(previous.suffix(limit))
        }
        var stitched = api
        if let localLast = previous.last {
            stitched.append(localLast)
        }
        return Array(stitched.suffix(limit))
    }

    func refreshConnections() async {
        let policy = self.desiredDataAcquisitionPolicy(panelPresented: isPanelPresented, activeTab: activeMenuTab)
        guard policy.enableConnectionsStream else {
            cancelStream(.connections)
            return
        }
        self.syncConnectionsStream(
            enabled: true,
            intervalMilliseconds: policy.connectionsIntervalMilliseconds)
    }

    func refreshSystemProxyStatus() async {
        guard !self.showsDashboard, self.coreActionState != .stopping else { return }
        guard self.hasSystemProxyOpenIntent else {
            self.resetSystemProxyObservedState()
            return
        }

        do {
            let enabled = try await readSystemProxyEnabledState()
            isSystemProxyEnabled = enabled
            if enabled {
                systemProxyActiveDisplay = try await readSystemProxyActiveDisplay()
            } else {
                systemProxyActiveDisplay = nil
            }
            await self.refreshSystemProxyExceptionsFromSystemIfPossible()
            await self.refreshSystemProxyHelperRuntimeSnapshot()
            self.systemProxyHelperFailureReason = nil
            self.systemProxyHelperFailureMessage = nil
        } catch {
            appendLog(level: "error", message: tr("log.system_proxy.read_failed", systemProxyErrorMessage(error)))
            await self.refreshSystemProxyHelperStatus()
        }
    }

    private func applyStreamPolicy(_ policy: DataAcquisitionPolicy) {
        self.syncStream(.traffic, enabled: policy.enableTrafficStream) { startTrafficStream() }
        self.syncStream(.memory, enabled: policy.enableMemoryStream) { startMemoryStream() }
        self.syncConnectionsStream(
            enabled: policy.enableConnectionsStream,
            intervalMilliseconds: policy.connectionsIntervalMilliseconds)
        self.syncStream(
            .logs,
            enabled: policy.enableLogsStream,
            forceRestart: currentLogsStreamLevel != logsStreamLevelFilter())
        {
            startLogsStream()
        }
    }

    private func syncConnectionsStream(enabled: Bool, intervalMilliseconds: Int?) {
        self.syncStream(
            .connections,
            enabled: enabled,
            forceRestart: currentConnectionsStreamIntervalMilliseconds != intervalMilliseconds)
        {
            startConnectionsStream(intervalMilliseconds: intervalMilliseconds)
        }
    }

    private func syncStream(
        _ kind: StreamKind,
        enabled: Bool,
        forceRestart: Bool = false,
        start: () -> Void)
    {
        guard enabled else {
            cancelStream(kind)
            return
        }
        guard forceRestart || webSocketTask(for: kind) == nil else { return }
        start()
    }
}

extension AppViewModel {
    func runRefresh(_ block: () async throws -> Void) async {
        do {
            self.ensureAPIClient()
            try await block()
            if self.apiStatus != .healthy {
                self.apiStatus = .healthy
            }
            self.lastAPIRefreshErrorFingerprint = nil
        } catch {
            // 取消（含守卫丢弃跨代结果）不是 API 健康问题：不降级、不记错误日志。
            if error is CancellationError { return }
            if self.apiStatus != .degraded {
                self.apiStatus = .degraded
            }
            let fingerprint = "\(String(reflecting: type(of: error))):\(error.localizedDescription)"
            guard self.lastAPIRefreshErrorFingerprint != fingerprint else { return }
            self.lastAPIRefreshErrorFingerprint = fingerprint
            self.appendLog(level: "error", message: error.localizedDescription)
        }
    }

    /// Runs `operation`, logs the outcome and returns whether it succeeded.
    @discardableResult
    func runNoResponseAction(_ name: String, operation: () async throws -> Void) async -> Bool {
        do {
            ensureAPIClient()
            try await operation()
            appendLog(level: "info", message: tr("log.action.success", name))
            return true
        } catch {
            appendLog(level: "error", message: tr("log.action.failed", name, error.localizedDescription))
            return false
        }
    }
}

extension Error {
    var isRequestCancellation: Bool {
        self is CancellationError || (self as? URLError)?.code == .cancelled
    }
}

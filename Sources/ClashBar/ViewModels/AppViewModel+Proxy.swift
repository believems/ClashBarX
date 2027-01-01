import AppKit
import ProxyHelperShared

@MainActor
extension AppViewModel {
    func switchMode(to target: CoreMode) async {
        // v1.5 件C 统一互斥（I1）：升级事务在途时提示后拒绝切模式。
        if self.isCoreUpgradeInFlight {
            self.noteCoreUpgradeInFlightRejection(tr("log.action_name.switch_mode", target.rawValue))
            return
        }
        if !isModeSwitchEnabled || modeSwitchInFlight || target == currentMode {
            return
        }
        modeSwitchInFlight = true
        defer { modeSwitchInFlight = false }

        let previous = currentMode
        currentMode = target
        persistEditableSettingsSnapshot()

        do {
            try await self.clientOrThrow()
                .requestNoResponse(.patchConfigs(body: ["mode": .string(target.rawValue)]))
        } catch {
            currentMode = previous
            persistEditableSettingsSnapshot()
            appendLog(
                level: "error",
                message: tr(
                    "log.action.failed",
                    tr("log.action_name.switch_mode", target.rawValue),
                    error.localizedDescription))
        }
    }

    /// 安装/迁移/升级 Helper 前的应用层告知（系统授权弹窗不渲染自定义文案）。
    /// 取消＝放弃本次开关切换，不算失败。交互样式走通用「授权前说明」弹窗
    /// （presentPrivilegeAuthorizationNotice，件B 内核事务授权共用；件M M5
    /// 「重新安装助手」复用同一入口）。
    func confirmHelperPreInstall() -> Bool {
        let informative: String = if let installed = ProxyHelperInstaller.installedHelperVersion(),
                                     installed != ProxyHelperConstants.helperVersion
        {
            tr("app.system_proxy.alert.helper_needs_update")
        } else if FileManager.default.isExecutableFile(atPath: ProxyHelperConstants.installedHelperPath),
                  FileManager.default.fileExists(atPath: ProxyHelperConstants.installedPlistPath)
        {
            tr("app.system_proxy.alert.helper_needs_reinstall")
        } else {
            tr("app.system_proxy.alert.helper_not_registered")
        }
        return self.presentPrivilegeAuthorizationNotice(
            message: tr("app.system_proxy.preinstall.title"),
            informative: informative,
            confirmTitle: tr("app.system_proxy.preinstall.confirm"))
    }

    /// 件M M5：重新安装助手——授权前说明与安装走既有入口（confirmHelperPreInstall
    /// ＋ systemProxyService.installOrUpdateHelper，不另拼安装调用）；安装完成后
    /// 重试一次释放，让「无法确认」横幅落地为可判定状态。安装事务未确认（回滚）
    /// 时与开关流程共用件N 的中止处置，旧 Helper 保持可用。
    func reinstallSystemProxyHelperAndRetryRelease() async {
        guard self.confirmHelperPreInstall() else { return }
        appendLog(level: "info", message: tr("log.system_proxy.helper_installing"))
        do {
            let outcome = try await self.systemProxyService.installOrUpdateHelper()
            guard case .confirmed = outcome else {
                await self.abortSystemProxyToggleAfterInstallOutcome(outcome)
                return
            }
        } catch {
            appendLog(
                level: "error",
                message: tr("log.system_proxy.toggle_failed", self.systemProxyErrorMessage(error)))
            return
        }
        await self.refreshSystemProxyHelperStatus()
        await self.retryStalledSystemProxyRelease()
    }

    /// 件N：安装事务未确认（已回滚／回滚失败）时中止开关流程，旧 Helper 保持可用，
    /// 提示信息分别指明回滚结果与保留的备份目录。
    func abortSystemProxyToggleAfterInstallOutcome(_ outcome: HelperInstallOutcome) async {
        let message: String
        let failureReason: String
        switch outcome {
        case let .rolledBack(reason):
            message = tr("log.system_proxy.helper_install_rolled_back", reason)
            failureReason = reason
        case let .rollbackFailed(reason, backupDirectory) where backupDirectory.isEmpty:
            // 无备份（首装）时不存在备份目录，不报路径。
            message = tr("log.system_proxy.helper_install_rollback_failed_no_backup", reason)
            failureReason = reason
        case let .rollbackFailed(reason, backupDirectory):
            message = tr("log.system_proxy.helper_install_rollback_failed", backupDirectory, reason)
            failureReason = "\(reason) (backup: \(backupDirectory))"
        case .confirmed:
            return
        }
        appendLog(level: "error", message: message)
        self.updateSystemProxyOpenFailureHint(
            for: SystemProxyServiceError.helperInstallFailed(failureReason))
        await self.refreshSystemProxyHelperStatus()
    }

    func toggleSystemProxy(_ enabled: Bool) async {
        // v1.5 件C 统一互斥：本地内核写事务在途时本地系统代理写入提示后被拒（用户重试）。
        guard !self.showsDashboard, !self.isCoreActionProcessing else { return }
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("ui.quick.system_proxy"))
            return
        }
        isProxySyncing = true
        self.systemProxyEnableIntentInFlight = enabled
        self.clearSystemProxyOpenFailureHint()
        defer { isProxySyncing = false }
        defer { self.systemProxyEnableIntentInFlight = false }

        do {
            // 凭据在授权交互前捕获：管理员授权弹窗期间目标可能切到远程预览，
            // 事后捕获会把远程 controller 当成发起目标放行写入。
            let stamp = try SystemProxyWriteStamp(client: self.clientOrThrow(), controller: self.controller)
            if enabled {
                if !ProxyHelperInstaller.installedHelperIsCurrent() {
                    // macOS 27.2+ 系统授权弹窗不渲染 osascript prompt（截图实证），
                    // 授权前必须应用层先说明原因，否则用户莫名被要求授权。
                    guard self.confirmHelperPreInstall() else { return }
                    appendLog(level: "info", message: tr("log.system_proxy.helper_installing"))
                    let outcome = try await self.systemProxyService.installOrUpdateHelper()
                    guard case .confirmed = outcome else {
                        await self.abortSystemProxyToggleAfterInstallOutcome(outcome)
                        return
                    }
                }
                let target = try await resolveSystemProxyTargetFromRuntimeConfig()
                // 授权／取数期间切到远程预览：不写本机系统代理。
                guard !self.showsDashboard else { throw SystemProxyWriteStaleError() }
                try await applySystemProxy(
                    enabled: true, host: target.host, ports: target.ports, stamp: stamp)
                try await self.applyCurrentSystemProxyExceptionsIfNeeded()
                systemProxyActiveDisplay = self.buildSystemProxyDisplayString(host: target.host, ports: target.ports)
            } else {
                try await applySystemProxy(enabled: false, host: self.controllerHost(), ports: .disabled)
                systemProxyActiveDisplay = nil
            }

            // 件M M6：内核停止时（停摆处置后手动关闭）apiClient 已拆，PATCH
            // /configs 不可达——系统代理写入本身已成功，模式同步失败不回滚
            // 开关状态与凭据处置。
            do {
                try await self.clientOrThrow()
                    .requestNoResponse(.patchConfigs(body: ["mode": .string(currentMode.rawValue)]))
            } catch {
                appendLog(level: "warning", message: tr("log.system_proxy.mode_sync_failed"))
            }

            isSystemProxyEnabled = enabled
            self.clearSystemProxyOpenFailureHint()
            self.systemProxyHelperFailureReason = nil
            self.systemProxyHelperFailureMessage = nil
            if enabled {
                await self.refreshSystemProxyHelperRuntimeSnapshot()
            } else {
                self.resetSystemProxyObservedState()
                // 件M M6：归属无法确认时的手动关闭入口走这里——全局清理完成即
                // 终结损坏态横幅。
                self.clearSystemProxyStallNoticeOnManualToggleOff()
            }
            let state = enabled ? tr("log.system_proxy.enabled") : tr("log.system_proxy.disabled")
            appendLog(level: "info", message: tr("log.system_proxy.toggled", state))
        } catch {
            appendLog(level: "error", message: tr("log.system_proxy.toggle_failed", systemProxyErrorMessage(error)))
            await self.refreshSystemProxyHelperStatus()
            if enabled || self.isSystemProxyEnabled {
                await refreshSystemProxyStatus()
            } else {
                self.resetSystemProxyObservedState()
            }
            if enabled {
                self.updateSystemProxyOpenFailureHint(for: error)
            }
        }
    }

    func copyProxyCommand() {
        self.copyLocalProxyCommand()
    }

    func copyLocalProxyCommand() {
        self.copyProxyCommand(host: "127.0.0.1")
    }

    func copyManagedEndpointProxyCommand() {
        self.copyProxyCommand(host: self.managedEndpointProxyCommandHost())
    }

    func localProxyCommandTargetDisplay() -> String {
        let ports = currentSystemProxyPortsFromState()
        return self.buildSystemProxyDisplayString(host: "127.0.0.1", ports: ports) ?? "127.0.0.1"
    }

    func localProxyCommandHostDisplay() -> String {
        "127.0.0.1"
    }

    func managedEndpointProxyCommandTargetDisplay() -> String {
        let ports = currentSystemProxyPortsFromState()
        let host = self.managedEndpointProxyCommandHost()
        return self.buildSystemProxyDisplayString(host: host, ports: ports) ?? host
    }

    func managedEndpointProxyCommandHostDisplay() -> String {
        self.managedEndpointProxyCommandHost()
    }

    private func copyProxyCommand(host: String) {
        let ports = currentSystemProxyPortsFromState()
        let httpPort = ports.httpPort ?? ports.socksPort ?? effectiveMixedPort()
        let socksPort = ports.socksPort ?? ports.httpPort ?? httpPort
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let formattedHost = (trimmedHost.contains(":") && !trimmedHost.hasPrefix("[")) ? "[\(trimmedHost)]" :
            trimmedHost
        let script = "export https_proxy=http://\(formattedHost):\(httpPort) "
            + "http_proxy=http://\(formattedHost):\(httpPort) "
            + "all_proxy=socks5://\(formattedHost):\(socksPort)"
        copyTextToPasteboard(script)
        appendLog(level: "info", message: tr("log.proxy_export.copied"))
        self.statusItemBanner = StatusItemBanner(
            symbolName: "doc.on.clipboard.fill",
            title: tr("ui.banner.copied.title"),
            primaryDetail: "\(host):\(httpPort)",
            secondaryDetail: nil)
    }

    func switchProxy(group: String, target: String) async {
        let controllerAtStart = self.controller
        // v1.5 件L L2.3b：与内核通信用受限名——视图直传内核组名时精确命中；原组名入参
        // 经映射正向解析（同名双映射按存在于当前组图的候选优先）。目标按组当前成员
        // 消歧（受限分支与共享副本同名时取属于该组的那一个）；未映射按原名。
        let kernelGroup: String = if self.proxyGroups.contains(where: { $0.name == group }) {
            group
        } else {
            self.regionLockKernelNames(group)
                .first { candidate in self.proxyGroups.contains(where: { $0.name == candidate }) }
                ?? self.regionLockKernelName(group)
        }
        let kernelTarget = self.regionLockKernelName(
            target, members: self.proxyGroups.first { $0.name == kernelGroup }?.all)
        let previous = self.proxyGroups.first { $0.name == kernelGroup }?.now
        let actionName = tr("log.action_name.switch_proxy", group, target)
        var divergedActual: String?

        // v1.5 件L L1：交互反馈保留在包装层，写入走统一核心操作（在途登记、读回确认、
        // 手选记账；升级事务进行中返回忙而不静默丢弃）。v1.5 件L L2.3b：写入用内核名，
        // 账本键由写入口经映射反查派生（与传入的原组名一致）。
        do {
            let result = try await self.performProxySelection(
                group: kernelGroup,
                target: kernelTarget,
                origin: .user)
            switch result {
            case .confirmed:
                appendLog(level: "info", message: tr("log.action.success", actionName))
            case let .diverged(actual):
                divergedActual = actual
                appendLog(
                    level: "warning",
                    message: tr("app.manual_selection.diverged", group, self.regionLockDisplayName(actual)))
            }
        } catch let error as ProxySelectionError {
            appendLog(level: "error", message: tr("log.action.failed", actionName, self.proxySelectionErrorText(error)))
            return
        } catch {
            appendLog(level: "error", message: tr("log.action.failed", actionName, error.localizedDescription))
            return
        }

        // 核心操作的读回是核验用直连请求；界面组状态仍经正常刷新链更新。
        await self.refreshProxyGroups()
        await self.closeConnectionsAfterConfirmedSwitch(
            group: kernelGroup,
            target: kernelTarget,
            previous: previous,
            divergedActual: divergedActual,
            controller: controllerAtStart)
    }

    /// v1.5 件L L1：改选确认后按开关补关旧路径连接（含 2 秒补扫）；守护改选复用同一行为。
    func closeConnectionsAfterConfirmedSwitch(
        group: String,
        target: String,
        previous: String?,
        divergedActual: String?,
        controller: String) async
    {
        guard self.closeConnectionsOnProxySwitch else { return }

        // Close against what the core actually selected: url-test and fallback groups can keep their
        // current node when the requested one is dead. If the refreshed selection still equals the
        // pre-switch one, either nothing changed or the refresh failed; skipping is safe both ways.
        let selection = self.effectiveCoreSelectionAfterSwitch(
            group: group,
            target: target,
            divergedActual: divergedActual)
        guard selection == target || selection != previous else { return }

        await self.closeConnections(through: group, notOn: selection, controller: controller)

        // mihomo lists a connection only once its dial succeeds, so connections that were still
        // dialing the old node at switch time show up later. Sweep once more after they settle.
        try? await Task.sleep(nanoseconds: Self.proxySwitchFollowUpSweepDelayNanoseconds)
        guard self.closeConnectionsOnProxySwitch,
              self.proxyGroups.first(where: { $0.name == group })?.now == selection
        else { return }
        await self.closeConnections(through: group, notOn: selection, controller: controller)
    }

    private func proxySelectionErrorText(_ error: ProxySelectionError) -> String {
        switch error {
        case .busy:
            tr("app.manual_selection.busy")
        case .inFlight:
            tr("app.manual_selection.in_flight")
        case .remoteTarget:
            tr("app.manual_selection.remote_target")
        case .staleController:
            tr("app.manual_selection.stale_controller")
        }
    }

    private static let proxySwitchFollowUpSweepDelayNanoseconds: UInt64 = 2_000_000_000
    private static let maxConcurrentConnectionCloses = 4

    /// Closes the connections that pass through `group` on a hop other than `selection`, i.e. the
    /// ones still pinned to the previously selected node. Does nothing if the active controller
    /// changed since the switch started, so a machine switch mid-flight never hits the wrong core.
    private func closeConnections(through group: String, notOn selection: String, controller: String) async {
        guard self.controller == controller else { return }
        let actionName = tr("log.action_name.close_group_connections", group)

        let client: MihomoAPIService
        let ids: [String]
        do {
            client = try self.clientOrThrow()
            let snapshot: ConnectionRoutesSnapshot = try await client.request(.connections(interval: nil))
            ids = snapshot.connections
                .filter { $0.isPinned(through: group, toOtherThan: selection) }
                .map(\.id)
        } catch {
            appendLog(level: "error", message: tr("log.action.failed", actionName, error.localizedDescription))
            return
        }
        guard !ids.isEmpty, self.controller == controller else { return }

        await self.runConnectionMutation(actionName: actionName) {
            let failures = await Self.closeConnections(ids, using: client)
            if failures > 0 {
                throw ConnectionCloseError(
                    errorDescription: self.tr("log.connection.close_partial_failure", failures, ids.count))
            }
        }
    }

    /// 内核实际选择的回退链（评审 M4，行为不变）：
    /// 1. 刷新后的组状态（url-test/fallback 组在目标死节点上保留现节点的内核决定，读回可见）；
    /// 2. 组状态缺失（刷新失败、组已不在）→ 核心操作读回的结果，diverged 时为内核保留值；
    /// 3. 两者皆缺 → 请求目标本身（状态未知时仅按目标核对，错过则不关，宁可漏关不误关）。
    private func effectiveCoreSelectionAfterSwitch(
        group: String,
        target: String,
        divergedActual: String?) -> String
    {
        self.proxyGroups.first { $0.name == group }?.now ?? divergedActual ?? target
    }

    /// Closes `ids` with at most `maxConcurrentConnectionCloses` requests in flight, so a large batch
    /// does not queue behind URLSession's per-host limit and time out. Returns the failure count.
    /// v1.5 件F：故障切换自动断连复用同一逐 ID 关闭实现（AppViewModel+FailoverCleanup）。
    static func closeConnections(_ ids: [String], using client: MihomoAPIService) async -> Int {
        await withTaskGroup(of: Bool.self) { taskGroup in
            var pending = ids.makeIterator()
            func enqueueNext() {
                guard let id = pending.next() else { return }
                taskGroup.addTask {
                    await (try? client.requestNoResponse(.closeConnection(id: id))) != nil
                }
            }

            for _ in 0..<Self.maxConcurrentConnectionCloses {
                enqueueNext()
            }
            var failures = 0
            while let succeeded = await taskGroup.next() {
                if !succeeded {
                    failures += 1
                }
                enqueueNext()
            }
            return failures
        }
    }

    /// v1.4.0 件C：全组测速聚合结果，供网络恢复判定「坏订阅不无限重启」。
    enum LatencyResult {
        case unavailable, allTimedOut, reachable
    }

    @discardableResult
    func refreshGroupLatency(_ group: ProxyGroup) async -> Bool {
        guard !groupLatencyLoading.contains(group.name) else { return false }
        groupLatencyLoading.insert(group.name)
        defer { groupLatencyLoading.remove(group.name) }

        let testURL = group.testUrl?.trimmedNonEmpty ?? defaultHealthcheckURL
        let timeout = group.timeout.flatMap { $0 > 0 ? $0 : nil } ?? defaultHealthcheckTimeoutMilliseconds
        var anyReachable = false
        await runRefresh {
            let client = try self.clientOrThrow()
            do {
                let response: GroupDelayMeasurement = try await client.request(
                    .groupDelay(name: group.name, url: testURL, timeout: timeout))
                // 请求期间 apiClient 可能已被重建（切换远程机器/内核重启）：旧客户端的结果不回写新目标。
                guard client === self.apiClient, !Task.isCancelled else { throw CancellationError() }
                self.applyMeasuredNodeDelays(Self.groupDelayResult(members: group.all, measured: response.values))
                anyReachable = !response.values.isEmpty
                // 测速后立即刷新代理组，同步各策略组实际选中的节点。
                await self.refreshProxyGroups()
            } catch where DelayMeasurement.isTestFailure(error) {
                guard client === self.apiClient, !Task.isCancelled else { throw CancellationError() }
                // Every member failed the test: record them all as timeouts.
                self.applyMeasuredNodeDelays(Self.groupDelayResult(members: group.all, measured: [:]))
            }
        }
        return anyReachable
    }

    /// mihomo's group delay endpoint only reports members that passed the test. Record the
    /// missing ones as timeouts so a failed node never keeps showing its previous latency.
    private static func groupDelayResult(members: [String], measured: [String: Int]) -> [String: Int] {
        var result = measured
        for member in members where result[member] == nil {
            result[member] = 0
        }
        return result
    }

    @discardableResult
    func refreshAllGroupLatencies(includeHiddenGroups: Bool = false) async -> LatencyResult {
        guard !self.isTestingAllGroupLatencies else { return .unavailable }
        self.isTestingAllGroupLatencies = true
        defer { self.isTestingAllGroupLatencies = false }

        let modeScopedGroups = self.currentMode == .global
            ? self.proxyGroups
            : self.proxyGroups.filter { $0.name.caseInsensitiveCompare("GLOBAL") != .orderedSame }
        let groups = includeHiddenGroups
            ? modeScopedGroups
            : modeScopedGroups.filter { $0.hidden != true }
        var reachableCount = 0
        var testedCount = 0
        await withTaskGroup(of: Bool?.self) { taskGroup in
            for group in groups {
                taskGroup.addTask { [weak self] in
                    await self?.refreshGroupLatency(group)
                }
            }
            for await reachable in taskGroup {
                guard let reachable else { continue }
                testedCount += 1
                if reachable { reachableCount += 1 }
            }
        }
        if testedCount == 0 { return .unavailable }
        let result: LatencyResult = reachableCount > 0 ? .reachable : .allTimedOut
        if result == .allTimedOut, !self.showsDashboard, self.networkReachabilityStatus == .online,
           !self.shouldResumeCoreAfterNetworkRecovery
        {
            self.shouldResumeCoreAfterNetworkRecovery = true
            self.scheduleAutoStartForNetworkRecoveryIfNeeded()
        }
        return result
    }

    /// True while `node` is being measured, either on its own or as a member of any group test
    /// in flight, so its row can mark the shown latency as the previous result.
    func isProxyLatencyTesting(group: String, node: String) -> Bool {
        if self.proxyLatencyTesting.contains(ProxyLatencyTestKey(group: group, node: node)) {
            return true
        }
        guard !self.groupLatencyLoading.isEmpty else { return false }
        return self.proxyGroups.contains { candidate in
            self.groupLatencyLoading.contains(candidate.name) && candidate.all.contains(node)
        }
    }

    func refreshProxyLatency(group: String, node: String) async {
        let key = ProxyLatencyTestKey(group: group, node: node)
        guard !self.proxyLatencyTesting.contains(key) else { return }

        self.proxyLatencyTesting.insert(key)
        defer { self.proxyLatencyTesting.remove(key) }

        let proxyGroup = self.proxyGroups.first { $0.name == group }
        let provider = self.subscriptionProvider(containing: node)
        let testURL = proxyGroup?.testUrl?.trimmedNonEmpty
            ?? provider?.detail.testUrl?.trimmedNonEmpty
            ?? defaultHealthcheckURL
        let timeout = proxyGroup?.timeout.flatMap { $0 > 0 ? $0 : nil }
            ?? provider?.detail.timeout.flatMap { $0 > 0 ? $0 : nil }
            ?? defaultHealthcheckTimeoutMilliseconds

        // mihomo's /proxies only lists config-level proxies and groups; nodes that come from a
        // subscription provider return 404 there and must be tested through the provider.
        let endpoint: Endpoint = if let provider {
            .proxyProviderProxyHealthcheck(provider: provider.name, proxy: node, url: testURL, timeout: timeout)
        } else {
            .proxyDelay(name: node, url: testURL, timeout: timeout)
        }

        await runRefresh {
            let client = try self.clientOrThrow()
            do {
                let response: DelayMeasurement = try await client.request(endpoint)
                // 请求期间 apiClient 可能已被重建（切换远程机器/内核重启）：旧客户端的结果不回写新目标。
                guard client === self.apiClient, !Task.isCancelled else { throw CancellationError() }
                // 空值同样记为 0：不让界面继续展示上一次成功的旧延迟（上游 #128）。
                let value = response.value ?? 0
                self.applyMeasuredNodeDelays([node: value])
            } catch where DelayMeasurement.isTestFailure(error) {
                guard client === self.apiClient, !Task.isCancelled else { throw CancellationError() }
                // The node itself failed the test (unreachable or timed out): show it as a
                // timeout instead of treating the controller as unhealthy.
                self.applyMeasuredNodeDelays([node: 0])
            }
        }
    }

    /// The remote subscription provider that supplies `node`, if any. The built-in "default"
    /// provider (vehicle type Compatible) wraps config-level proxies, which /proxies already serves.
    private func subscriptionProvider(containing node: String) -> (name: String, detail: ProviderDetail)? {
        for (name, detail) in self.proxyProvidersDetail.sorted(by: { $0.key < $1.key }) {
            guard detail.vehicleType?.caseInsensitiveCompare("Compatible") != .orderedSame else { continue }
            if detail.proxies?.contains(where: { $0.name == node }) == true {
                return (name, detail)
            }
        }
        return nil
    }

    private func applyMeasuredNodeDelays(_ delays: [String: Int]) {
        guard !delays.isEmpty else { return }

        var samples = self.proxyDelaySamples
        for (name, delay) in delays {
            var series = samples[name] ?? []
            series.append(delay)
            if series.count > ProxyDelayHistory.limit {
                series = Array(series.suffix(ProxyDelayHistory.limit))
            }
            samples[name] = series
        }
        self.proxyDelaySamples = samples
    }

    func delayText(group: String, node: String, fallbackToGroupHistory: Bool = false) -> String {
        guard let value = delayValue(
            group: group,
            node: node,
            fallbackToGroupHistory: fallbackToGroupHistory)
        else { return tr("ui.common.unknown") }
        if value == 0 {
            return tr("ui.common.timeout")
        }
        return tr("ui.common.latency_ms", value)
    }

    func delayValue(group: String, node: String, fallbackToGroupHistory: Bool = false) -> Int? {
        self.delaySamples(group: group, node: node, fallbackToGroupHistory: fallbackToGroupHistory).last
    }

    func delaySamples(group: String, node: String, fallbackToGroupHistory: Bool = false) -> [Int] {
        for name in self.proxySelectionChain(startingAt: node).reversed() {
            if let samples = self.proxyDelaySamples[name], !samples.isEmpty {
                return samples
            }
        }
        if fallbackToGroupHistory {
            for name in self.proxySelectionChain(startingAt: group).reversed() {
                if let samples = self.proxyDelaySamples[name], !samples.isEmpty {
                    return samples
                }
            }
        }
        return []
    }

    /// 生效出口节点的分组链（代理页激活点依据）：规则模式取末条 MATCH/FINAL 规则的目标组、
    /// 全局模式取 GLOBAL 作为入口，沿各组 `now` 下钻到叶节点；视图取链上最深的可见组画标记。
    var activeProxyGroupChain: [String] {
        let entry = ProxyActiveGroupResolver.activeGroupEntry(mode: self.currentMode, ruleItems: self.ruleItems)
        return ProxyActiveGroupResolver.activeGroupChain(entry: entry, groups: self.proxyGroups)
    }

    private func proxySelectionChain(startingAt start: String) -> [String] {
        var chain: [String] = []
        var current = start
        var seen = Set<String>()
        while seen.insert(current).inserted {
            chain.append(current)
            guard let nested = self.proxyGroups.first(where: { $0.name == current }),
                  !nested.all.isEmpty,
                  let next = nested.now?.trimmedNonEmpty
            else {
                break
            }
            current = next
        }
        return chain
    }

    func controllerHost() -> String {
        guard let host = controllerHost(from: controller), !host.isEmpty else {
            return "127.0.0.1"
        }
        return host
    }

    private func managedEndpointProxyCommandHost() -> String {
        guard !self.isRemoteTarget else {
            return self.controllerHost()
        }

        let configuredHost = self.controllerHost(from: self.localExternalControllerDisplay) ?? self.controllerHost()
        guard self.settingsAllowLan, self.shouldUseCurrentDeviceIPv4ForProxyCommand(host: configuredHost) else {
            return configuredHost
        }

        return DeviceIPv4AddressResolver.currentAddress() ?? self.controllerHost()
    }

    private func shouldUseCurrentDeviceIPv4ForProxyCommand(host: String) -> Bool {
        switch host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "", "localhost", "127.0.0.1", "::1", "0.0.0.0", "::", "0:0:0:0:0:0:0:0":
            true
        default:
            false
        }
    }

    func buildSystemProxyDisplayString(host: String, ports: SystemProxyPorts) -> String? {
        guard let port = ports.primaryPort, port > 0 else { return nil }
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedHost.contains(":"), !trimmedHost.hasPrefix("[") {
            return "[\(trimmedHost)]:\(port)"
        }
        return "\(trimmedHost):\(port)"
    }

    func makeControllerUIURL(
        _ controller: String,
        secret: String? = nil,
        hasConfiguredExternalUI: Bool? = nil,
        externalUIName: String? = nil) -> String
    {
        let resolvedSecret = secret ?? self.controllerSecret
        let resolvedHasConfiguredExternalUI = hasConfiguredExternalUI ?? self.hasConfiguredExternalUI
        let resolvedExternalUIName = externalUIName ?? self.configuredExternalUIName

        if resolvedHasConfiguredExternalUI {
            return self.configuredControllerUIURL(controller, externalUIName: resolvedExternalUIName)
        }
        return self.metaCubeXDSetupURL(controller, secret: resolvedSecret)
    }

    func openControllerWebUI() {
        guard let url = URL(string: self.controllerUIURL) else { return }
        _ = NSWorkspace.shared.open(url)
    }

    private func configuredControllerUIURL(_ controller: String, externalUIName: String?) -> String {
        guard var components = URLComponents(string: self.normalizedControllerAddress(controller)) else {
            return "\(self.normalizedControllerAddress(controller))/ui"
        }

        var path = "/ui"
        if let externalUIName = externalUIName?.trimmedNonEmpty {
            path += "/\(self.encodedURLPathComponent(externalUIName))"
        }
        components.percentEncodedPath = path
        components.query = nil
        components.fragment = nil
        return components.string ?? "\(self.normalizedControllerAddress(controller))\(path)"
    }

    private func metaCubeXDSetupURL(_ controller: String, secret: String?) -> String {
        let controllerComponents = URLComponents(string: self.normalizedControllerAddress(controller))
        let usesHTTPS = controllerComponents?.scheme?.lowercased() == "https"
        let host = controllerComponents?.host?.trimmedNonEmpty ?? "127.0.0.1"
        let port = controllerComponents?.port ?? (usesHTTPS ? 443 : 80)

        var fragmentComponents = URLComponents()
        fragmentComponents.path = "/setup"
        fragmentComponents.queryItems = [
            URLQueryItem(name: "http", value: usesHTTPS ? "false" : "true"),
            URLQueryItem(name: "hostname", value: host),
            URLQueryItem(name: "port", value: String(port)),
            URLQueryItem(name: "secret", value: secret?.trimmed ?? ""),
        ]

        var components = URLComponents(string: "https://metacubex.github.io/metacubexd/")!
        components.fragment = fragmentComponents.string
        return components.string ?? "https://metacubex.github.io/metacubexd/#/setup"
    }

    private func encodedURLPathComponent(_ value: String) -> String {
        let allowedCharacters = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        return value.addingPercentEncoding(withAllowedCharacters: allowedCharacters) ?? value
    }
}

extension AppViewModel {
    func resolvedConnectionHost(for connection: ConnectionSummary) -> String? {
        let host = connection.metadata?.host?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !host.isEmpty {
            return host
        }

        let destinationIP = connection.metadata?.destinationIP?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !destinationIP.isEmpty {
            return destinationIP
        }
        return nil
    }

    func copyConnectionHost(_ host: String) {
        self.copyAndLog(host, message: tr("log.connection.copy_host", host))
    }

    func copyConnectionID(_ id: String) {
        self.copyAndLog(id, message: tr("log.connection.copy_id", id))
    }

    func copyLogMessage(_ log: AppErrorLogEntry) {
        self.copyAndLog(log.message, message: tr("log.logs.copied_message"))
    }

    func copyLogEntry(_ log: AppErrorLogEntry) {
        self.copyAndLog(self.formattedLogEntry(log), message: tr("log.logs.copied_entry"))
    }

    func copyTextToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func formattedLogEntry(_ log: AppErrorLogEntry) -> String {
        let source = log.source.rawValue.uppercased()
        return "[\(ValueFormatter.dateTime(log.timestamp))] [\(source)] [\(log.level.uppercased())] \(log.message)"
    }

    private func copyAndLog(_ text: String, message: String) {
        self.copyTextToPasteboard(text)
        appendLog(level: "info", message: message)
    }
}

extension AppViewModel {
    func closeAllConnections() async {
        await self.runConnectionMutation(
            actionName: tr("log.action_name.close_all_connections"),
            operation: {
                try await self.clientOrThrow().requestNoResponse(.closeAllConnections)
            })
    }

    func closeConnection(id: String) async {
        await self.runConnectionMutation(
            actionName: tr("log.action_name.close_connection", id),
            operation: {
                try await self.clientOrThrow().requestNoResponse(.closeConnection(id: id))
            })
    }

    func copyAllLogs() {
        self.flushPendingMihomoLogsIfNeeded()
        let content = errorLogs
            .map(self.formattedLogEntry)
            .joined(separator: "\n")

        self.copyTextToPasteboard(content)
        appendLog(level: "info", message: tr("log.logs.copied_all", errorLogs.count))
    }

    private func runConnectionMutation(actionName: String, operation: @escaping () async throws -> Void) async {
        await runNoResponseAction(actionName) {
            try await operation()
            // A live connections stream reports the change on its next tick; only start one if
            // none is running, instead of tearing down and reopening the WebSocket.
            if self.webSocketTask(for: .connections) == nil {
                await self.refreshConnections()
            }
        }
    }
}

private struct ConnectionCloseError: LocalizedError {
    let errorDescription: String?
}

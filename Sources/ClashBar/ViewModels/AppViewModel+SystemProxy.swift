import Foundation

/// 系统代理写入前的并发复核凭据（stillCurrent 口径）：发起写入的操作在解析
/// 目标之前捕获客户端与控制器，写入前核对二者未变、目标仍是本地控制器、任务
/// 未取消——期间切机或任务取消后按旧目标写入，会把系统代理指向已不存在的端点。
struct SystemProxyWriteStamp {
    let client: MihomoAPIService
    let controller: String
}

/// 写入前复核未通过：操作期间客户端或目标已切换（或任务已取消），不得继续写入。
struct SystemProxyWriteStaleError: Error {}

/// 系统代理清理判定（按服务粒度）：全量匹配／部分匹配（其余服务被 PAC／VPN／
/// 他方代理改动）／无匹配。Helper 有备份时按服务选择性还原，部分匹配仍可安全清理。
enum SystemProxyCleanupMatch {
    case full
    case partial
    case none
}

@MainActor
extension AppViewModel {
    var systemProxyStatusHelp: String {
        guard self.systemProxyStatus.needsAttention else { return self.tr("ui.quick.system_proxy") }
        let expected = self.systemProxyExpectedTarget.flatMap {
            self.buildSystemProxyDisplayString(host: $0.host, ports: $0.ports)
        } ?? "—"
        return self.tr(
            "ui.system_proxy.conflict_help",
            expected,
            self.systemProxyActualDisplay ?? self.tr("ui.system_proxy.unavailable"))
    }

    func rememberSystemProxyTarget(host: String, ports: SystemProxyPorts) {
        let target = SystemProxyTarget(host: host, ports: ports)
        self.systemProxyExpectedTarget = target
        self.encodeToDefaults(target, key: self.systemProxyTargetKey)
    }

    func forgetSystemProxyTarget() {
        self.systemProxyExpectedTarget = nil
        self.defaults.removeObject(forKey: self.systemProxyTargetKey)
    }

    func startSystemProxyMonitoring() {
        guard self.systemProxyMonitorTask == nil else { return }
        self.systemProxyMonitor.start { [weak self] in self?.scheduleSystemProxyStatusRefresh() }
        self.systemProxyMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.checkSystemProxyConfigurationIfNeeded()
                do { try await Task.sleep(nanoseconds: 3_000_000_000) } catch { return }
            }
        }
    }

    func stopSystemProxyMonitoring() {
        self.systemProxyMonitor.stop()
        self.systemProxyMonitorTask?.cancel()
        self.systemProxyMonitorTask = nil
        self.systemProxyDebounceTask?.cancel()
        self.systemProxyDebounceTask = nil
    }

    func scheduleSystemProxyStatusRefresh() {
        self.systemProxyDebounceTask?.cancel()
        self.systemProxyDebounceTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 300_000_000) } catch { return }
            self?.checkSystemProxyConfigurationIfNeeded()
        }
    }

    private func checkSystemProxyConfigurationIfNeeded() {
        guard self.isSystemProxyEnabled, !self.isProxySyncing else { return }
        self.checkSystemProxyConfiguration()
    }

    func checkSystemProxyConfiguration() {
        guard self.isSystemProxyEnabled else { return }
        let previous = self.systemProxyStatus
        do {
            let snapshot = try self.systemProxyService.readSnapshot()
            var displays = snapshot.activeDisplays
            if snapshot.hasAutomaticProxy { displays.append(self.tr("ui.system_proxy.automatic")) }
            let actual = displays.isEmpty ? self.tr("ui.system_proxy.system_disabled") : displays
                .joined(separator: ", ")
            if self.systemProxyActualDisplay != actual { self.systemProxyActualDisplay = actual }
            if self.systemProxyActiveDisplay != snapshot.activeDisplays.first {
                self.systemProxyActiveDisplay = snapshot.activeDisplays.first
            }
            let status: SystemProxyStatus = if let target = self.systemProxyExpectedTarget {
                // 手工项口径：本库条目完好、只是叠加了 PAC 时不算被覆盖。
                snapshot.matchesManualEntries(target) ? .active : .overridden
            } else {
                .unknown
            }
            if self.systemProxyStatus != status { self.systemProxyStatus = status }
        } catch {
            if self.systemProxyActualDisplay != nil { self.systemProxyActualDisplay = nil }
            if self.systemProxyStatus != .unknown { self.systemProxyStatus = .unknown }
        }
        if previous != self.systemProxyStatus, self.systemProxyStatus.needsAttention {
            self.appendLog(level: "warning", message: self.systemProxyStatusHelp)
        }
    }

    /// 清理判定（按服务粒度）：.full＝全部配置都是本库目标；.partial＝部分服务
    /// 仍是本库条目（其余被 PAC／VPN／他方代理改动）；.none＝无任何匹配。
    /// Helper 有备份时按服务比对、只还原与登记目标一致的服务（其余不动），无
    /// 备份时清除全部已启用服务的代理；无登记的清理由应用侧开启意愿
    /// （hasSystemProxyOpenIntent）把关发起。判定用「任一匹配」而非全量——个别
    /// 服务被外部改动不至于误判整体不匹配而漏清自家残留。
    func systemProxyCleanupMatch(target: SystemProxyTarget) -> SystemProxyCleanupMatch {
        guard let snapshot = try? self.systemProxyService.readSnapshot(),
              snapshot.matchesAny(target)
        else { return .none }
        let matched = snapshot.configurations.filter { $0.matches(target) }.count
        return matched == snapshot.configurations.count ? .full : .partial
    }

    static let defaultSystemProxyExceptions: [String] = [
        "::1",
        "*.local",
        "<local>",
        "localhost",
        "127.0.0.1",
        "192.168.0.0/16",
        "10.0.0.0/8",
        "172.16.0.0/12",
    ]

    var hasPendingSystemProxyExceptionsChanges: Bool {
        self.currentSystemProxyExceptionValues() != self.lastSavedSystemProxyExceptions
    }

    var canAddSystemProxyException: Bool {
        self.systemProxyNewException.trimmedNonEmpty != nil
    }

    func addSystemProxyExceptionDraft() {
        guard let value = self.systemProxyNewException.trimmedNonEmpty else { return }
        let existing = Set(self.currentSystemProxyExceptionValues().map { $0.lowercased() })
        guard !existing.contains(value.lowercased()) else {
            self.systemProxyNewException = ""
            return
        }

        self.systemProxyExceptions.append(EditableSystemProxyException(value: value))
        self.systemProxyNewException = ""
    }

    func removeSystemProxyExceptionDraft(id: EditableSystemProxyException.ID) {
        self.systemProxyExceptions.removeAll { $0.id == id }
    }

    func replaceSystemProxyExceptionsDraft(with values: [String]) {
        self.systemProxyExceptions = self.systemProxyExceptionRows(from: values)
        self.systemProxyNewException = ""
    }

    func restoreDefaultSystemProxyExceptionsDraft() {
        self.replaceSystemProxyExceptionsDraft(with: Self.defaultSystemProxyExceptions)
    }

    func saveSystemProxyExceptions() async {
        let normalized = self.currentSystemProxyExceptionValues()
        self.replaceSystemProxyExceptionsDraft(with: normalized)

        let success = await self.runSystemProxySettingsOperation(
            syncingKey: "system-proxy-exceptions",
            successMessage: tr("app.settings.saved.system_proxy_exceptions"))
        {
            try await self.systemProxyService.setExceptionsList(normalized)
        }

        guard success else { return }
        self.lastSavedSystemProxyExceptions = normalized
        self.persistSystemProxyExceptions()
    }

    func refreshSystemProxyExceptionsFromSystemIfPossible(overwriteEmpty: Bool = false) async {
        guard !self.hasPendingSystemProxyExceptionsChanges else { return }

        do {
            let values = try await self.systemProxyService.readExceptionsList()
            let normalized = self.normalizedSystemProxyExceptionValues(values)
            guard overwriteEmpty || !normalized.isEmpty else { return }
            self.replaceSystemProxyExceptionsDraft(with: normalized)
            self.lastSavedSystemProxyExceptions = normalized
            self.persistSystemProxyExceptions()
        } catch {
            return
        }
    }

    func applyCurrentSystemProxyExceptionsIfNeeded() async throws {
        try await self.systemProxyService.setExceptionsList(self.currentSystemProxyExceptionValues())
    }

    var isSystemProxyUsingRemoteCore: Bool {
        guard self.isSystemProxyEnabled,
              let activeDisplay = self.systemProxyActiveDisplay?.trimmedNonEmpty,
              let activeHost = self.controllerHost(from: activeDisplay)?.trimmedNonEmpty
        else {
            return false
        }

        let localHost = self.controllerHost(from: self.localExternalControllerDisplay)?.trimmedNonEmpty ?? "127.0.0.1"
        return self.normalizedSystemProxyComparisonHost(activeHost) != self
            .normalizedSystemProxyComparisonHost(localHost)
    }

    func clearSystemProxyOpenFailureHint() {
        self.systemProxyOpenFailureHint = nil
    }

    func updateSystemProxyOpenFailureHint(for error: Error) {
        self.systemProxyOpenFailureHint = self.systemProxyFailureHintMessage(for: error)
    }

    func updateSystemProxyOpenFailureHint(for reason: SystemProxyHelperFailureReason) {
        self.systemProxyOpenFailureHint = self.systemProxyFailureReasonMessage(for: reason)
    }

    var hasSystemProxyOpenIntent: Bool {
        self.isSystemProxyEnabled
            || self.systemProxyEnableIntentInFlight
            || (self.pendingCoreFeatureRecoveryState?.systemProxyEnabled ?? false)
            || self.defaults.bool(forKey: self.systemProxyEnabledOnQuitKey)
    }

    func resetSystemProxyObservedState() {
        self.systemProxyHelperInstalled = nil
        self.systemProxyHelperReachable = nil
        self.systemProxyHelperFailureReason = nil
        self.systemProxyHelperFailureMessage = nil
        if !self.isSystemProxyEnabled {
            self.systemProxyActiveDisplay = nil
        }
    }

    private func applyHelperHealthSnapshot(_ snapshot: SystemProxyHelperHealthSnapshot) {
        let previousReason = self.systemProxyHelperFailureReason
        let previousMessage = self.systemProxyHelperFailureMessage

        self.systemProxyHelperInstalled = snapshot.helperInstalled
        // flowke 版快照以 processRunning 表示 Helper 进程存活（含版本管理字段，暂不接入 UI）。
        self.systemProxyHelperReachable = snapshot.processRunning
        self.systemProxyHelperFailureReason = snapshot.failureReason
        self.systemProxyHelperFailureMessage = snapshot.rawMessage

        guard let failureReason = snapshot.failureReason else { return }

        if snapshot.rawMessage != previousMessage || failureReason != previousReason {
            let message = snapshot.rawMessage ?? self.systemProxyFailureReasonMessage(for: failureReason)
            appendLog(level: "error", message: tr("log.system_proxy.helper_failed", message))
        }

        if self.hasSystemProxyOpenIntent || self.systemProxyEnableIntentInFlight {
            self.updateSystemProxyOpenFailureHint(for: failureReason)
        }
    }

    func systemProxyWriteStillCurrent(_ stamp: SystemProxyWriteStamp) -> Bool {
        // 远程目标不下此拒绝：远程核运行时恢复系统代理是受支持的形态
        // （isSystemProxyUsingRemoteCore）；「远程期间不写」由各调用侧 guard 承担。
        !Task.isCancelled
            && stamp.client === self.apiClient
            && stamp.controller == self.controller
            && self.canUseController
    }

    func applySystemProxy(
        enabled: Bool,
        host: String,
        ports: SystemProxyPorts,
        stamp: SystemProxyWriteStamp? = nil) async throws
    {
        if enabled {
            // 写入前复核（stillCurrent 口径）：目标端口来自发起时捕获的客户端，
            // 期间切机或控制器失效后不得继续写入；关闭方向是清理，不受此限
            // （内核已死时仍要能摘掉系统代理）。
            guard let stamp, self.systemProxyWriteStillCurrent(stamp) else {
                throw SystemProxyWriteStaleError()
            }
        }
        self.managedSystemProxy = enabled ? (host, ports) : nil
        try await self.systemProxyService.apply(enabled: enabled, host: host, ports: ports)
        if enabled {
            self.rememberSystemProxyTarget(host: host, ports: ports)
        } else {
            self.forgetSystemProxyTarget()
        }
    }

    /// v1.4.0 件D A8：仅释放本应用设置的系统代理，返回释放前是否处于开启态。
    /// 比对口径是 host＋ports 完全一致——系统代理设置没有所有权元数据，他方
    /// 「恰好同主机同端口」的代理无法与本库条目区分，会被当作本库的释放；这是
    /// 该口径的固有近似（同主机同端口意味着两条代理实际等价，误清不改变行为）。
    func releaseManagedSystemProxy() async throws -> Bool {
        guard let target = self.managedSystemProxy,
              try await self.isSystemProxyConfigured(host: target.host, ports: target.ports)
        else {
            self.managedSystemProxy = nil
            return false
        }
        try await self.applySystemProxy(enabled: false, host: target.host, ports: .disabled)
        return true
    }

    func readSystemProxyEnabledState() async throws -> Bool {
        try await self.systemProxyService.isEnabled()
    }

    func readSystemProxyActiveDisplay() async throws -> String? {
        try await self.systemProxyService.readActiveDisplay()
    }

    func isSystemProxyConfigured(host: String, ports: SystemProxyPorts) async throws -> Bool {
        try await self.systemProxyService.isConfigured(host: host, ports: ports)
    }

    func refreshSystemProxyHelperStatus() async {
        guard self.hasSystemProxyOpenIntent else {
            self.resetSystemProxyObservedState()
            return
        }
        let snapshot = await self.systemProxyService.readHelperHealthSnapshot()
        self.applyHelperHealthSnapshot(snapshot)
    }

    func refreshSystemProxyHelperRuntimeSnapshot() async {
        await self.refreshSystemProxyHelperStatus()
    }

    func handleApplicationDidBecomeActive() {
        self.refreshLaunchAtLoginStatus()
        self.handleSSIDStrategyAppDidBecomeActive()
        guard !self.showsDashboard, self.hasSystemProxyOpenIntent else { return }

        Task { [weak self] in
            guard let self else { return }
            await self.refreshSystemProxyHelperStatus()
            if self.isSystemProxyEnabled {
                await self.refreshSystemProxyStatus()
            }
        }
    }

    func systemProxyPorts(from config: ConfigSnapshot) -> SystemProxyPorts {
        Self.resolveSystemProxyPorts(
            mixedPort: config.mixedPort,
            httpPort: config.port,
            socksPort: config.socksPort)
    }

    func currentSystemProxyPortsFromState() -> SystemProxyPorts {
        Self.resolveSystemProxyPorts(
            mixedPort: mixedPort,
            httpPort: port,
            socksPort: socksPort)
    }

    static func resolveSystemProxyPorts(mixedPort: Int?, httpPort: Int?, socksPort: Int?) -> SystemProxyPorts {
        func normalizedPort(_ value: Int?) -> Int? {
            guard let value, (1...65535).contains(value) else { return nil }
            return value
        }
        if let mixed = normalizedPort(mixedPort) {
            return SystemProxyPorts(httpPort: mixed, httpsPort: mixed, socksPort: mixed)
        }
        let resolvedHTTPPort = normalizedPort(httpPort)
        return SystemProxyPorts(
            httpPort: resolvedHTTPPort,
            httpsPort: resolvedHTTPPort,
            socksPort: normalizedPort(socksPort))
    }

    func resolveSystemProxyTargetFromRuntimeConfig() async throws -> (host: String, ports: SystemProxyPorts) {
        let config = try await fetchRuntimeConfigSnapshot()
        let ports = self.systemProxyPorts(from: config)
        guard ports.hasEnabledPort else {
            throw SystemProxyServiceError.invalidPort
        }
        return (host: controllerHost(), ports: ports)
    }

    func ensureSystemProxyConsistencyOnFirstLaunchIfNeeded() async {
        guard !self.showsDashboard, !didCheckSystemProxyConsistencyOnLaunch, isRuntimeRunning else { return }
        guard self.hasSystemProxyOpenIntent else {
            self.resetSystemProxyObservedState()
            didCheckSystemProxyConsistencyOnLaunch = true
            return
        }
        guard isSystemProxyEnabled else {
            didCheckSystemProxyConsistencyOnLaunch = true
            return
        }

        do {
            let stamp = try SystemProxyWriteStamp(client: self.clientOrThrow(), controller: self.controller)
            let target = try await resolveSystemProxyTargetFromRuntimeConfig()
            let isConfigured = try await isSystemProxyConfigured(host: target.host, ports: target.ports)
            if isConfigured {
                // 重启后所有权为空但系统代理仍是本应用条目的正常路径：重新认领
                // 内存所有权（不写系统），否则后续端口同步会因无所有权被跳过。
                self.managedSystemProxy = (host: target.host, ports: target.ports)
                self.rememberSystemProxyTarget(host: target.host, ports: target.ports)
                systemProxyActiveDisplay = buildSystemProxyDisplayString(host: target.host, ports: target.ports)
            } else if try await self.readSystemProxyEnabledState() {
                // 系统已有他方代理（用户手动设置的第三方代理）：跳过修复写入，
                // 不覆盖用户自己的设置；显示不写本库目标，交由状态刷新按系统
                // 实际更正。
                appendLog(level: "info", message: tr("log.system_proxy.restore_skipped_conflict"))
            } else {
                try await self.applySystemProxy(
                    enabled: true, host: target.host, ports: target.ports, stamp: stamp)
                appendLog(
                    level: "info",
                    message: tr("log.system_proxy.startup_repaired", target.host, target.ports.primaryPort ?? 0))
                systemProxyActiveDisplay = buildSystemProxyDisplayString(host: target.host, ports: target.ports)
            }
            try await self.applyCurrentSystemProxyExceptionsIfNeeded()
            self.clearSystemProxyOpenFailureHint()
            self.systemProxyHelperFailureReason = nil
            self.systemProxyHelperFailureMessage = nil

            didCheckSystemProxyConsistencyOnLaunch = true
            await refreshSystemProxyStatus()
        } catch {
            appendLog(
                level: "error",
                message: tr("log.system_proxy.startup_repair_failed", self.systemProxyErrorMessage(error)))
            self.updateSystemProxyOpenFailureHint(for: error)
            await self.refreshSystemProxyHelperStatus()
        }
    }

    func scheduleSystemProxyStartupPostflight(
        refreshStatusBeforeOverlay: Bool,
        refreshStatusAfterBootstrap: Bool)
    {
        guard self.hasSystemProxyOpenIntent else {
            self.resetSystemProxyObservedState()
            return
        }
        let shouldRefreshStatus = refreshStatusBeforeOverlay || refreshStatusAfterBootstrap
        let shouldRepairConsistency = !didCheckSystemProxyConsistencyOnLaunch
        guard shouldRefreshStatus || shouldRepairConsistency else { return }

        Task { [weak self] in
            guard let self else { return }

            if shouldRefreshStatus {
                await self.refreshSystemProxyStatus()
            }

            if shouldRepairConsistency {
                await self.ensureSystemProxyConsistencyOnFirstLaunchIfNeeded()
                if shouldRefreshStatus {
                    await self.refreshSystemProxyStatus()
                }
            }
        }
    }

    func systemProxyErrorMessage(_ error: Error) -> String {
        guard let serviceError = error as? SystemProxyServiceError else { return error.localizedDescription }
        switch serviceError {
        case .configurationUnavailable: return tr("ui.system_proxy.unavailable")
        case .invalidHost: return tr("app.system_proxy.error.invalid_host")
        case .invalidPort: return tr("app.system_proxy.error.invalid_port")
        case .helperNotBundled: return tr("app.system_proxy.error.helper_not_bundled")
        case .helperRequiresInstallToApplications: return tr("app.system_proxy.error.helper_install_location")
        case .helperStartTimedOut: return tr("app.system_proxy.error.helper_start_timed_out")
        case .helperAuthorizationCancelled: return tr("app.system_proxy.error.helper_authorization_cancelled")
        case .helperNotRegistered: return tr("app.system_proxy.error.helper_not_registered")
        case .helperNeedsReinstall: return tr("app.system_proxy.error.helper_needs_reinstall")
        case let .helperNeedsUpdate(installed, expected):
            return tr("app.system_proxy.error.helper_needs_update", installed, expected)
        case let .helperInstallFailed(message): return tr("app.system_proxy.error.helper_install_failed", message)
        case let .helperConnectionFailed(message): return tr("app.system_proxy.error.helper_connection_failed", message)
        case let .helperOperationFailed(message): return tr("app.system_proxy.error.helper_operation_failed", message)
        }
    }

    func systemProxyFailureHintMessage(for error: Error) -> String {
        guard let serviceError = error as? SystemProxyServiceError else { return tr("app.system_proxy.alert.unknown") }
        switch serviceError {
        case .configurationUnavailable: return tr("ui.system_proxy.unavailable")
        case .invalidHost: return tr("app.system_proxy.alert.invalid_host")
        case .invalidPort: return tr("app.system_proxy.alert.invalid_port")
        case .helperNotBundled: return tr("app.system_proxy.alert.helper_not_bundled")
        case .helperRequiresInstallToApplications: return tr("app.system_proxy.alert.helper_install_location")
        case .helperNotRegistered: return tr("app.system_proxy.alert.helper_not_registered")
        case .helperNeedsReinstall: return tr("app.system_proxy.alert.helper_needs_reinstall")
        case .helperNeedsUpdate: return tr("app.system_proxy.alert.helper_needs_update")
        case .helperStartTimedOut: return tr("app.system_proxy.alert.helper_start_timed_out")
        case .helperAuthorizationCancelled: return tr("app.system_proxy.alert.helper_authorization_cancelled")
        case .helperInstallFailed: return tr("app.system_proxy.alert.helper_install_failed")
        case .helperConnectionFailed: return tr("app.system_proxy.alert.helper_connection_failed")
        case .helperOperationFailed: return tr("app.system_proxy.alert.helper_operation_failed")
        }
    }

    private func systemProxyFailureReasonMessage(for reason: SystemProxyHelperFailureReason) -> String {
        switch reason {
        case .helperNotRegistered: tr("app.system_proxy.alert.helper_not_registered")
        case .helperNeedsUpdate: tr("app.system_proxy.alert.helper_needs_update")
        case .helperStartTimedOut: tr("app.system_proxy.alert.helper_start_timed_out")
        case .helperConnectionFailed: tr("app.system_proxy.alert.helper_connection_failed")
        case .helperOperationFailed: tr("app.system_proxy.alert.helper_operation_failed")
        case .appNotInApplications: tr("app.system_proxy.alert.helper_install_location")
        case .helperNotBundled: tr("app.system_proxy.alert.helper_not_bundled")
        case .helperAuthorizationCancelled: tr("app.system_proxy.alert.helper_authorization_cancelled")
        case .helperInstallFailed: tr("app.system_proxy.alert.helper_install_failed")
        case .unknown: tr("app.system_proxy.alert.unknown")
        }
    }

    private func normalizedSystemProxyComparisonHost(_ host: String) -> String {
        switch host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "localhost", "127.0.0.1", "0.0.0.0", "::1", "::", "0:0:0:0:0:0:0:0":
            "loopback"
        default:
            host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
    }

    func normalizedSystemProxyExceptionValues(_ values: [String]) -> [String] {
        var result: [String] = []
        var seen: Set<String> = []

        for value in values {
            let trimmed = value.trimmed
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard seen.insert(key).inserted else { continue }
            result.append(trimmed)
        }

        return result
    }

    func currentSystemProxyExceptionValues() -> [String] {
        self.normalizedSystemProxyExceptionValues(self.systemProxyExceptions.map(\.value))
    }

    private func systemProxyExceptionRows(from values: [String]) -> [EditableSystemProxyException] {
        self.normalizedSystemProxyExceptionValues(values).map { EditableSystemProxyException(value: $0) }
    }

    func evaluateSystemProxyLaunchRestore(autoEnableOnLaunch: Bool, quitStateWasEnabled: Bool) {
        let actions = systemProxyLaunchRestoreMachine.handle(
            .evaluateAtLaunch(autoEnableOnLaunch: autoEnableOnLaunch, quitStateWasEnabled: quitStateWasEnabled))
        for action in actions {
            switch action {
            case .pendRestore:
                self.pendSystemProxyLaunchRestoreIfNeeded()
            case .logArmed:
                self.appendLog(level: "info", message: self.tr("log.system_proxy.auto_enable_armed"))
            case .applyRestore, .logSkipped:
                break
            }
        }
    }

    func noteSystemProxyLaunchRestoreCoreFailure() {
        let actions = systemProxyLaunchRestoreMachine.handle(.coreStartFailed)
        if actions.contains(.logSkipped) {
            self.appendLog(level: "warning", message: self.tr("log.system_proxy.auto_enable_skipped"))
        }
    }

    func noteSystemProxyLaunchRestoreCoreTermination() {
        let actions = systemProxyLaunchRestoreMachine.handle(.coreTerminatedUnexpectedly)
        if actions.contains(.logSkipped) {
            self.appendLog(level: "warning", message: self.tr("log.system_proxy.auto_enable_skipped"))
        }
    }

    func markSystemProxyLaunchRestoreConsumed() {
        _ = systemProxyLaunchRestoreMachine.handle(.restoreConsumed)
    }

    private func pendSystemProxyLaunchRestoreIfNeeded() {
        guard self.pendingCoreFeatureRecoveryState?.systemProxyEnabled != true else { return }
        let tunEnabled = self.pendingCoreFeatureRecoveryState?.tunEnabled ?? false
        self.pendingCoreFeatureRecoveryState = CoreFeatureRecoveryState(
            systemProxyEnabled: true,
            tunEnabled: tunEnabled)
    }

    @discardableResult
    private func runSystemProxySettingsOperation(
        syncingKey: String,
        successMessage: String,
        operation: () async throws -> Void) async -> Bool
    {
        self.settingsFeedbackClearTask?.cancel()
        self.settingsFeedbackClearTask = nil
        self.settingsSyncingKey = syncingKey
        self.settingsErrorMessage = nil
        self.settingsSavedMessage = nil
        defer { self.settingsSyncingKey = nil }

        do {
            try await operation()
            self.settingsSavedMessage = successMessage
            self.scheduleSettingsFeedbackAutoClearIfNeeded(message: successMessage)
            await self.refreshSystemProxyHelperStatus()
            if self.hasSystemProxyOpenIntent {
                await self.refreshSystemProxyStatus()
            }
            return true
        } catch {
            self.settingsErrorMessage = tr(
                "app.settings.error.save_failed",
                tr("ui.section.system_proxy_exceptions"),
                self.systemProxyErrorMessage(error))
            self.settingsSavedMessage = nil
            await self.refreshSystemProxyHelperStatus()
            return false
        }
    }
}

/// 启动时自动开启系统代理的求值判定（纯逻辑，供测试）。
enum SystemProxyLaunchRestorePolicy {
    static func shouldPendRestore(autoEnableOnLaunch: Bool, quitStateWasEnabled: Bool?) -> Bool {
        autoEnableOnLaunch || (quitStateWasEnabled ?? false)
    }
}

/// 启动恢复意图的事件状态机（纯逻辑，供测试）：只记账挂起来源与跳过提示幂等位，
/// 动作由调用方执行，系统代理的实际设置走既有恢复链。
struct SystemProxyLaunchRestoreMachine: Equatable {
    enum PendingSource: Equatable {
        case quitMemory
        case launchAutoEnable
        case both

        var includesLaunchAutoEnable: Bool {
            self != .quitMemory
        }

        static func resolve(autoEnableOnLaunch: Bool, quitStateWasEnabled: Bool) -> PendingSource? {
            switch (autoEnableOnLaunch, quitStateWasEnabled) {
            case (true, true): .both
            case (true, false): .launchAutoEnable
            case (false, true): .quitMemory
            case (false, false): nil
            }
        }
    }

    enum Event: Equatable {
        case evaluateAtLaunch(autoEnableOnLaunch: Bool, quitStateWasEnabled: Bool)
        case coreBootstrapCompleted
        case coreStartFailed
        case coreTerminatedUnexpectedly
        case restoreConsumed
    }

    enum Action: Equatable {
        case pendRestore(source: PendingSource)
        case logArmed
        case applyRestore
        case logSkipped
    }

    private(set) var pendingSource: PendingSource?
    private(set) var skipNoticeLogged = false

    mutating func handle(_ event: Event) -> [Action] {
        switch event {
        case let .evaluateAtLaunch(autoEnableOnLaunch, quitStateWasEnabled):
            guard let source = PendingSource.resolve(
                autoEnableOnLaunch: autoEnableOnLaunch,
                quitStateWasEnabled: quitStateWasEnabled) else { return [] }
            self.pendingSource = source
            var actions: [Action] = [.pendRestore(source: source)]
            if source.includesLaunchAutoEnable {
                actions.append(.logArmed)
            }
            return actions
        case .coreBootstrapCompleted:
            guard self.pendingSource != nil else { return [] }
            return [.applyRestore]
        case .coreStartFailed, .coreTerminatedUnexpectedly:
            guard let source = pendingSource, source.includesLaunchAutoEnable, !skipNoticeLogged else { return [] }
            self.skipNoticeLogged = true
            return [.logSkipped]
        case .restoreConsumed:
            self.pendingSource = nil
            return []
        }
    }
}

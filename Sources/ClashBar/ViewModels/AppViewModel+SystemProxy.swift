import AppKit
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

    /// 登记目标（凭据的目标投影）：M1 后凭据与登记目标是同一持久化记录，
    /// 不存在无凭据的登记目标。
    var systemProxyExpectedTarget: SystemProxyTarget? {
        self.systemProxyOwnershipRecord?.target
    }

    /// M1：取得所有权凭据（applySystemProxy(enabled: true) 成功与所有权认领路径
    /// 共用）。取得时间与配置稳定 ID 随记录落盘；内存与 defaults 在同处更新。
    func rememberSystemProxyTarget(host: String, ports: SystemProxyPorts) {
        let target = SystemProxyTarget(host: host, ports: ports)
        let record = SystemProxyOwnershipRecord(
            target: target,
            acquiredAt: self.systemProxyOwnershipRecord?.acquiredAt ?? Date(),
            configStableID: self.manualSelectionConfigID ?? "",
            unconfirmed: false)
        self.systemProxyOwnershipRecord = record
        self.systemProxyOwnershipCorrupted = false
        self.persistSystemProxyOwnership(record)
    }

    /// M1：启动时装入持久化凭据——凭据键优先；旧登记目标键（v1 迁移源）次之，
    /// 迁移取得的记录取得时间不可考（distantPast）。数据存在但两键都解不出合法
    /// 记录＝损坏（M6 归属无法确认）。
    func loadSystemProxyOwnershipFromPersistence() {
        if let data = self.defaults.data(forKey: self.systemProxyOwnershipKey) {
            if let record = try? JSONDecoder().decode(SystemProxyOwnershipRecord.self, from: data) {
                self.systemProxyOwnershipRecord = record
                self.systemProxyOwnershipCorrupted = false
                return
            }
            if let legacy = self.decodeFromDefaults(SystemProxyTarget.self, key: self.systemProxyTargetKey) {
                let record = Self.legacyOwnershipRecord(target: legacy)
                self.systemProxyOwnershipRecord = record
                self.systemProxyOwnershipCorrupted = false
                return
            }
            self.systemProxyOwnershipRecord = nil
            self.systemProxyOwnershipCorrupted = true
            return
        }
        if let legacy = self.decodeFromDefaults(SystemProxyTarget.self, key: self.systemProxyTargetKey) {
            let record = Self.legacyOwnershipRecord(target: legacy)
            self.systemProxyOwnershipRecord = record
            self.systemProxyOwnershipCorrupted = false
            self.persistSystemProxyOwnership(record)
            return
        }
        self.systemProxyOwnershipRecord = nil
        self.systemProxyOwnershipCorrupted = false
    }

    private static func legacyOwnershipRecord(target: SystemProxyTarget) -> SystemProxyOwnershipRecord {
        SystemProxyOwnershipRecord(
            target: target,
            acquiredAt: .distantPast,
            configStableID: "",
            unconfirmed: false)
    }

    /// M1：删除所有权凭据（凡使内存所有权置空的路径同步调用；内存与 defaults
    /// 在同处更新）。
    func forgetSystemProxyTarget() {
        self.systemProxyOwnershipRecord = nil
        self.systemProxyOwnershipCorrupted = false
        self.persistSystemProxyOwnership(nil)
    }

    /// M1：凭据持久化（defaults 单键原子写入；测试可经 persistHook 注入失败）。
    /// 写入失败保留内存保护并记告警日志。
    private func persistSystemProxyOwnership(_ record: SystemProxyOwnershipRecord?) {
        let persisted: Bool
        if let hook = self.systemProxyOwnershipPersistHook {
            persisted = hook(record)
        } else if let record {
            guard let data = try? JSONEncoder().encode(record) else {
                self.appendLog(level: "warning", message: self.tr("log.system_proxy.ownership_persist_failed"))
                return
            }
            self.defaults.set(data, forKey: self.systemProxyOwnershipKey)
            persisted = true
        } else {
            self.defaults.removeObject(forKey: self.systemProxyOwnershipKey)
            persisted = true
        }
        if persisted {
            // 旧登记目标键已由凭据键取代（启动时迁移读取）。
            self.defaults.removeObject(forKey: self.systemProxyTargetKey)
        } else {
            self.appendLog(level: "warning", message: self.tr("log.system_proxy.ownership_persist_failed"))
        }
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
        return Self.systemProxyMatchLevel(snapshot: snapshot, target: target)
    }

    /// 「是不是本库的」唯一判定口径（M6：停核/退出清理、启动对账与端口同步
    /// 守卫共用），按服务粒度给出匹配级别（matched==0 → .none，空快照也归 .none）。
    static func systemProxyMatchLevel(
        snapshot: SystemProxySnapshot,
        target: SystemProxyTarget) -> SystemProxyCleanupMatch
    {
        let matched = snapshot.configurations.filter { $0.matches(target) }.count
        if matched == 0 { return .none }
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
        do {
            try await self.systemProxyService.apply(enabled: enabled, host: host, ports: ports)
        } catch {
            // M1：写入结果未确认（XPC 连接失败等）——读回系统实际判定归属；
            // 错误仍向上传播，由调用方按失败处置。
            if enabled {
                await self.reconcileOwnershipAfterUnconfirmedWrite(host: host, ports: ports)
            } else {
                await self.reconcileOwnershipAfterUnconfirmedRelease()
            }
            throw error
        }
        if enabled {
            self.rememberSystemProxyTarget(host: host, ports: ports)
        } else {
            self.forgetSystemProxyTarget()
        }
    }

    /// M1：开启方向写入未确认——读回 isSystemProxyConfigured：系统仍是本库目标
    /// 则保留凭据并标「未确认」（内存保护保留）；读不回也按保留处理（无法证伪）；
    /// 确认系统并非本库目标则删凭据并放下内存所有权。
    private func reconcileOwnershipAfterUnconfirmedWrite(host: String, ports: SystemProxyPorts) async {
        let systemStillOurs = await (try? self.isSystemProxyConfigured(host: host, ports: ports)) ?? true
        guard systemStillOurs else {
            self.managedSystemProxy = nil
            self.forgetSystemProxyTarget()
            return
        }
        var record = self.systemProxyOwnershipRecord ?? SystemProxyOwnershipRecord(
            target: SystemProxyTarget(host: host, ports: ports),
            acquiredAt: Date(),
            configStableID: self.manualSelectionConfigID ?? "",
            unconfirmed: false)
        record.unconfirmed = true
        self.systemProxyOwnershipRecord = record
        self.persistSystemProxyOwnership(record)
    }

    /// M1/M5：关闭方向写入未确认——读回系统实际（C1/m6：与对账同一口径的
    /// readSnapshot 纯读，不经 Helper——释放未确认的补偿判定不触发助手安装）。
    /// 判定基准是凭据目标（apply 传入的 ports 为 .disabled，不代表比对基准）：
    /// 仍是本库条目（含部分匹配）则恢复内存所有权并保留凭据（释放失败由调用
    /// 侧提示）；已非本库目标则删凭据；读不回或无凭据可依则凭据保留、内存
    /// 所有权放下（归属未确认）。
    private func reconcileOwnershipAfterUnconfirmedRelease() async {
        guard let target = self.systemProxyExpectedTarget,
              let snapshot = try? self.systemProxyService.readSnapshot()
        else {
            self.managedSystemProxy = nil
            return
        }
        if Self.systemProxyMatchLevel(snapshot: snapshot, target: target) == .none {
            self.managedSystemProxy = nil
            self.forgetSystemProxyTarget()
        } else {
            self.managedSystemProxy = (host: target.host, ports: target.ports)
        }
    }

    /// v1.4.0 件D A8：仅释放本应用设置的系统代理，返回释放前是否处于开启态。
    /// 前置「是否仍属本库」与对账／横幅同一口径（systemProxyMatchLevel——部分
    /// 服务仍是本库条目即需释放，Helper 清理按服务选择性还原；评审 C1：Helper 的
    /// isConfigured 全匹配口径会把部分匹配误判为非本库而早退，留下指向死端口的
    /// HTTP/HTTPS 残留）。判定经 readSnapshot 纯读（SCPreferences），不经 Helper——
    /// 释放路径不触发助手就绪自愈与安装授权（m6）；读不回系统实际按释放未确认
    /// 向上抛（M5 处置）。系统已非本库目标（用户已改用别的代理或已关闭）时放下
    /// 所有权并删除凭据（M1/B1：凡置空内存所有权的路径同步删凭据），不触碰系统设置。
    func releaseManagedSystemProxy() async throws -> Bool {
        guard let target = self.managedSystemProxy else { return false }
        guard let snapshot = try? self.systemProxyService.readSnapshot() else {
            throw SystemProxyServiceError.configurationUnavailable
        }
        if Self.systemProxyMatchLevel(
            snapshot: snapshot,
            target: SystemProxyTarget(host: target.host, ports: target.ports)) == .none
        {
            self.managedSystemProxy = nil
            self.forgetSystemProxyTarget()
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

    // MARK: - 件M：内核停摆处置（M2/M3/M5）

    /// M2（D23）：内核停摆且不再自启时的系统代理处置。三个收尾点收束：
    /// 启动失败收尾（reconcileCoreAfterFailedLaunch）、配置校验失败收尾
    /// （handleConfigValidationFailure）、放弃自启（finishCoreCrashRecoveryRefused）。
    /// 件G 重试期间与待重新判定期间不触发（finishingRecoveryTask＝当前恢复任务
    /// 即将结束，从放弃自启收尾调用时豁免在途任务判定）。
    func reconcileSystemProxyAfterCoreStall(finishingRecoveryTask: Bool = false) async {
        guard self.shouldHandleSystemProxyStall(finishingRecoveryTask: finishingRecoveryTask) else { return }
        if self.keepSystemProxyWhenCoreStops {
            // D23 开启（默认）：保留系统代理与凭据，持续横幅提示悬挂状态。
            self.systemProxyStallNotice = .dangling
            return
        }
        // D23 关闭：经释放流程关闭并删凭据，记恢复意愿，内核下次启动成功后
        // 沿既有恢复链重新开启。
        self.pendSystemProxyLaunchRestoreIfNeeded()
        await self.releaseDanglingSystemProxyForStall(successNotice: .released)
    }

    /// M2 触发谓词三条件：内核处于停止态、没有在途或待重新判定的恢复任务、
    /// 本库持有系统代理凭据。远程目标（含纯远程）不读本机凭据、不出本机横幅
    /// （M6）。抑制口径与件G 自启抑制对齐（网络恢复接管、升级事务与待对账、
    /// 内存守护熔断）；当前内核操作的收尾本身（coreActionState）不是自动恢复
    /// 信号，三个收尾点都在其中被调用，不纳入挡位。
    private func shouldHandleSystemProxyStall(finishingRecoveryTask: Bool) -> Bool {
        guard !self.isRemoteOnly, !self.isRemoteTarget, !self.processManager.isRunning else { return false }
        if !finishingRecoveryTask, self.coreCrashRecoveryTask != nil { return false }
        if self.shouldResumeCoreAfterNetworkRecovery { return false }
        if self.isCoreUpgradeInFlight { return false }
        if self.coreTransactionReconcileInFlight { return false }
        if self.hasPendingCoreTransactionRecord() { return false }
        if self.memoryGuardEngine?.state.tripped == true { return false }
        return self.systemProxyOwnershipRecord != nil
    }

    /// M2/M3/M5：停摆处置的统一释放——凭据即所有权主张，内存所有权缺失（启动
    /// 对账读失败等）时先按凭据对齐，释放统一走 releaseManagedSystemProxy（单一
    /// 释放口径）。失败按 M5 换「无法确认系统代理状态，可能仍指向 host:port」
    /// 横幅（凭据保留）。内核在此期间被拉起（重启成功）时中止释放，代理交恢复链。
    func releaseDanglingSystemProxyForStall(successNotice: SystemProxyStallNotice) async {
        guard let target = self.systemProxyExpectedTarget else { return }
        guard !self.isRuntimeRunning else {
            // 内核已就绪（处置任务与用户重启竞态）：代理自然恢复或由恢复链
            // 重新开启，横幅交就绪收尾清除。
            return
        }
        if self.managedSystemProxy == nil {
            self.managedSystemProxy = (host: target.host, ports: target.ports)
        }
        do {
            let released = try await self.releaseManagedSystemProxy()
            if released {
                self.systemProxyStallNotice = successNotice
            } else {
                // 复审 4：早退＝释放时发现系统代理已非本应用设置——凭据已删、
                // 无物可释，清停摆横幅并记日志，不走释放失败档。
                self.systemProxyStallNotice = nil
                self.appendLog(level: "info", message: self.tr("log.system_proxy.stall_release_not_owned"))
            }
        } catch {
            self.systemProxyStallNotice = .releaseFailed(host: target.host, port: target.ports.primaryPort ?? 0)
        }
    }

    /// M3（D24）：启动对账——上个会话未完成清理（凭据仍在）时按系统实际与开关
    /// 处置遗留代理；凭据损坏按归属无法确认提示（M6）。上次正常退出的恢复路径
    /// （退出标记播种）不变。
    func reconcileSystemProxyOwnershipOnLaunch() async {
        // 纯远程不读本机凭据（M6）。
        guard !self.isRemoteOnly, !self.isRemoteTarget else { return }
        if self.systemProxyOwnershipCorrupted {
            // M6：凭据损坏不自动清理系统代理，横幅提示归属无法确认并提供手动
            // 关闭入口（走应用内关闭开关的全局清理）。
            self.systemProxyStallNotice = .ownershipUnknown
            return
        }
        guard let target = self.systemProxyExpectedTarget else { return }
        // 内核已在运行（快速自启路径）：交启动一致性检查认领，不对账。
        guard !self.isRuntimeRunning else { return }
        // 读不回系统实际：凭据保留（无法证伪），本次对账放弃，状态刷新链随后
        // 按可得性更正。
        guard let snapshot = try? self.systemProxyService.readSnapshot() else { return }
        if Self.systemProxyMatchLevel(snapshot: snapshot, target: target) == .none {
            // 用户已改用别的代理或已关闭：删凭据、不触碰系统设置。
            self.managedSystemProxy = nil
            self.forgetSystemProxyTarget()
            return
        }
        // 凭据与系统实际一致：内存所有权以凭据为准（M1）。
        self.managedSystemProxy = (host: target.host, ports: target.ports)
        if self.keepDanglingSystemProxyOnLaunch {
            // D24 开启（默认）：横幅同 M2，内核启动成功后代理自然恢复、横幅消失。
            self.systemProxyStallNotice = .dangling
            return
        }
        // D24 关闭：启动即经释放流程关闭并记恢复意愿，内核就绪后重新开启。
        self.pendSystemProxyLaunchRestoreIfNeeded()
        await self.releaseDanglingSystemProxyForStall(successNotice: .releasedOnLaunch)
    }

    /// M5：重试释放（横幅「重试」入口与重装助手后共用）。
    func retryStalledSystemProxyRelease() async {
        await self.releaseDanglingSystemProxyForStall(successNotice: .released)
    }

    /// I1：停摆事件的系统通知（provisional 授权静默进通知中心；同一事件只发
    /// 一次——去重标记在 systemProxyStallNotice 的 didSet 维护，点击经
    /// AppDelegate 打开面板）。测试与命令行环境没有通知中心，静默跳过。
    func postSystemProxyStallNotice() async {
        await ProxyGuardNotifier.requestAuthorizationIfNeeded()
        await ProxyGuardNotifier.postSystemProxyStall(
            title: self.tr("ui.proxy.system_proxy_stall_notifier.title"),
            body: self.tr("ui.proxy.system_proxy_stall_notifier.body"))
    }

    /// M2：保留档横幅的「关闭系统代理（将直连）」入口——用户确认后经释放流程
    /// 关闭并删凭据；此后不再自动恢复该代理（不记恢复意愿），除非用户再次打开
    /// 开关。
    func confirmTurnOffDanglingSystemProxy() async {
        await self.releaseDanglingSystemProxyForStall(successNotice: .released)
    }

    /// M5：打开系统设置的网络面板（无法确认系统代理状态时的手动核查入口）。
    func openNetworkSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension") else { return }
        _ = NSWorkspace.shared.open(url)
    }

    /// 内核就绪收尾（completeCoreBootstrap 末尾调用）：停摆横幅消失——代理已
    /// 自然恢复或由恢复链重新开启。
    func clearSystemProxyStallNoticeOnCoreReady() {
        self.systemProxyStallNotice = nil
    }

    /// 件M：用户经应用内开关手动关闭系统代理后的横幅收尾（M6 归属无法确认的
    /// 手动关闭入口终结损坏态横幅；保留／无法确认档下的显式关闭转为已直连档）。
    func clearSystemProxyStallNoticeOnManualToggleOff() {
        switch self.systemProxyStallNotice {
        case .ownershipUnknown:
            self.systemProxyStallNotice = nil
        case .dangling, .releaseFailed:
            self.systemProxyStallNotice = .released
        case .released, .releasedOnLaunch, nil:
            break
        }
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

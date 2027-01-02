import Foundation
import ProxyHelperShared

// v1.5 件G（CORE_UPGRADE_SPEC r11）：内核异常退出退避自启。
// 退出回调带身份（pid＋启动时间）与启动代次——旧进程的延迟回调不得清洗或改写
// 新会话（R7）；同一故障退避 2/6/15 秒、滚动 600 秒窗口内实际发起的自启最多
// 三次、启动前计次（D8）；调度与每次唤醒复核运行意愿与抑制条件，抑制只是推迟，
// 由唯一的恢复任务重新判定；自启走件B 拆出的内部启动步骤（.auto 语义），
// 不申请新的管理员授权、不改写用户的 TUN 意图、每次经配置合成与校验。

/// 件G：当前登记的受管内核会话——启动成功后登记 pid 与启动代次；退出回调须先
/// 核对「退出的就是当前登记的那个进程、且属于当前代次」。
struct ManagedCoreSessionRecord: Equatable {
    let pid: Int32
    let launchGeneration: UInt64

    func matches(_ report: ManagedCoreTerminationReport) -> Bool {
        self.pid == report.pid && self.launchGeneration == report.launchGeneration
    }
}

/// 件G D8：退避与熔断的纯判定逻辑（时钟由调用方注入，按单调时钟语义使用）。
/// 连续重试间隔 2、6、15 秒；滚动 600 秒窗口内「实际发起的自启」最多三次，
/// 按启动前计次（启动抛错、握手超时、启动过程中再次退出都由恢复任务消费结果，
/// 不依赖再收到一次退出回调）。成功结束本次重试但不清空滚动记录；只有用户
/// 手动启动、手动重启或主动切换配置才重置。
struct CoreCrashRestartPolicy: Equatable {
    /// 同一故障连续重试间隔（秒），数组长度即同一故障的最大重试次数。
    static let defaultRetryDelays: [TimeInterval] = [2, 6, 15]
    /// 滚动窗口（秒）：窗口内实际发起的自启不超过 maxLaunches。
    static let rollingWindow: TimeInterval = 600
    static let rollingWindowMaxLaunches = 3

    struct State: Equatable {
        /// 当前故障的连续失败次数（成功或重置清零；达到重试次数上限后拒绝）。
        var consecutiveFailures = 0
        /// 实际发起自启的单调时刻（滚动窗口内保留；成功不清空，手动操作才重置）。
        var launchTimes: [TimeInterval] = []
    }

    enum RefusalReason: Equatable {
        /// 同一故障连续重试用尽（退避三次后停止）。
        case consecutiveFailuresExhausted
        /// 滚动窗口内实际发起的自启已达上限。
        case rollingWindowBudgetExhausted
    }

    enum Admission: Equatable {
        /// 允许自启：delay 秒后发起本次自启（attempt 为本故障第几次重试，用于进度展示）。
        case launch(delay: TimeInterval, attempt: Int)
        case refused(reason: RefusalReason)
    }

    let retryDelays: [TimeInterval]
    var state = State()

    init(retryDelays: [TimeInterval] = CoreCrashRestartPolicy.defaultRetryDelays) {
        self.retryDelays = retryDelays.isEmpty ? Self.defaultRetryDelays : retryDelays
    }

    /// 启动前计次与判定：通过即记录本次自启时刻（滚动窗口依据）并返回退避间隔；
    /// 计次发生在实际启动之前——退避等待期间运行意愿被撤销时不回退本次计次
    /// （宁可少自启，不放宽窗口上限）。
    mutating func admitLaunch(now: TimeInterval) -> Admission {
        self.state.launchTimes.removeAll { now - $0 >= Self.rollingWindow }
        guard self.state.consecutiveFailures < self.retryDelays.count else {
            return .refused(reason: .consecutiveFailuresExhausted)
        }
        guard self.state.launchTimes.count < Self.rollingWindowMaxLaunches else {
            return .refused(reason: .rollingWindowBudgetExhausted)
        }
        self.state.launchTimes.append(now)
        let index = min(self.state.consecutiveFailures, self.retryDelays.count - 1)
        return .launch(delay: self.retryDelays[index], attempt: self.state.consecutiveFailures + 1)
    }

    /// 一次自启失败（启动抛错／握手超时／启动过程中再次退出）：计入连续失败。
    mutating func recordLaunchFailure() {
        self.state.consecutiveFailures += 1
    }

    /// 一次自启成功：结束本次重试（连续失败清零），滚动记录不清空。
    mutating func recordLaunchSuccess() {
        self.state.consecutiveFailures = 0
    }

    /// 用户手动启动、手动重启或主动切换配置：全部重置。
    mutating func reset() {
        self.state = State()
    }
}

/// 件G：单调时钟（ContinuousClock，系统睡眠期间继续推进）——退避间隔与滚动
/// 窗口都以它计秒，不受系统时间回拨影响。
enum CoreCrashClock {
    private static let epoch = ContinuousClock.now

    static func now() -> TimeInterval {
        let components = Self.epoch.duration(to: .now).components
        return TimeInterval(components.seconds) + TimeInterval(components.attoseconds) * 1e-18
    }
}

/// 件G：恢复任务的可注入节奏（测试用极小间隔；默认值与既有常量一致——
/// 重试间隔取自 coreCrashRestartPolicy.retryDelays）。
struct CoreCrashRecoveryTiming {
    /// 抑制复核与退避等待的轮询间隔（秒）。
    var suppressionPollInterval: TimeInterval = 0.5
    /// 自启尝试的就绪握手超时（秒）。
    var readinessTimeout: TimeInterval = CoreReadinessHandshake.defaultTimeout

    static let test = CoreCrashRecoveryTiming(
        suppressionPollInterval: 0.02,
        readinessTimeout: 0.4)
}

/// 件G：单次自启尝试结果——由恢复任务消费，不依赖再收到一次退出回调。
enum CoreCrashRecoveryLaunchOutcome {
    case success
    /// 启动抛错／握手超时／启动过程中再次退出：按退避序列重试。
    case retryableFailure
    /// 旧状态无法安全恢复（无配置／配置校验失败）：保持停止并明确提示；
    /// alertAlreadyReported＝该失败已弹过带详情的窗（配置校验失败）——
    /// 不安全收尾只降为状态栏横幅与日志，不再弹第二次窗（评审 I2）。
    case unsafeState(message: String, alertAlreadyReported: Bool)
}

// MARK: - Type + CoreCrashRecovery

@MainActor
extension AppViewModel {
    // MARK: 退出回调处理（身份与代次核对）

    /// 件G：受管内核退出回调（MainActor）——先核对退出进程就是当前登记的那个进程
    /// 且属于当前代次，旧进程的延迟回调直接忽略（不得清空或改写新会话的状态）；
    /// 随后保留既有清理（日志、系统代理状态处置、流量与轮询），再安排单一恢复任务。
    /// 无登记会话（防御路径）时保留既有清理与告警，但不安排自启。
    func handleManagedCoreTermination(_ report: ManagedCoreTerminationReport) {
        let registeredSession = self.managedCoreSession
        if let registeredSession {
            guard registeredSession.matches(report) else { return }
        }
        // 崩溃发生时已在远程目标：沿用既有仪表盘行为（不清理本地状态、不安排本地
        // 自启——本分支不调度恢复任务）。会话登记刻意保留的真实依赖场景是：本地
        // 崩溃时已调度恢复任务 → 切到远程（任务被抑制，只推迟不取消）→ 切回本地
        // 后由该任务凭登记重新判定并恢复；无任务时它只是指向已退出进程的登记值，
        // 后续本地启动会覆盖、停核路径会清除，旧进程的延迟回调因身份核对不会改写
        // 新会话状态（评审裁量 3）。
        guard !self.showsDashboard else { return }

        let message = self.tr("log.process.terminated", report.exitCode)
        self.statusText = "Failed"
        self.apiStatus = .failed
        self.resetTrafficPresentation()
        self.appendLog(level: "error", message: message)
        self.noteSystemProxyLaunchRestoreCoreTermination()
        self.cancelPolling()

        // 只对本地应当运行的受管进程安排恢复（登记会话仍在＝运行意愿未被撤销）；
        // 可恢复阶段显示重试进度，不重复弹每轮失败弹窗（保留最终失败的一次提示）。
        if registeredSession != nil {
            self.ensureCoreCrashRecoveryTask()
        }
        if self.coreActionState == .idle, !message.isEmpty, registeredSession == nil {
            self.presentCoreFailureAlert(
                title: self.tr("app.core.alert.process_terminated.title"),
                message: message,
                dedupeKey: "core-process-terminated",
                style: .critical)
        }
    }

    // MARK: 会话登记

    /// 件G：启动成功后登记当前受管内核会话（pid＋启动代次，代次读进程管理器）。
    func registerManagedCoreSession(startStatus: CoreLifecycleStatus) {
        guard case let .running(pid) = startStatus else { return }
        self.managedCoreSession = ManagedCoreSessionRecord(
            pid: pid,
            launchGeneration: self.processManager.currentLaunchGeneration)
    }

    /// 件G：撤销登记（停核、停核单次段、启动失败收尾、退出）——恢复任务据此
    /// 判定运行意愿已撤销，不再自动恢复。
    func clearManagedCoreSession() {
        self.managedCoreSession = nil
    }

    /// 用户手动启动／手动重启／主动切换配置：重置退避与滚动窗口记录（件G D8）。
    func resetCoreCrashRestartPolicy() {
        self.coreCrashRestartPolicy.reset()
    }

    // MARK: 恢复任务（单一负责人）

    /// 单一恢复任务（R7）：已有任务在跑（含自启尝试进行中）时不重复安排。
    @discardableResult
    func ensureCoreCrashRecoveryTask() -> Bool {
        if let task = self.coreCrashRecoveryTask, !task.isCancelled {
            return true
        }
        self.coreCrashRecoveryTask = Task { [weak self] in
            await self?.runCoreCrashRecovery()
            self?.coreCrashRecoveryTask = nil
        }
        return true
    }

    private func runCoreCrashRecovery() async {
        var pendingDeadline: TimeInterval?
        while !Task.isCancelled {
            // 运行意愿复核：登记会话被撤销（手动停止／退出／停核收尾）即取消旧任务；
            // 已有新会话在跑（外部启动成功——含网络恢复、事务恢复、手动操作）同样不再恢复。
            guard self.managedCoreSession != nil, !self.processManager.isRunning else {
                // I2：任务退出前补评估停摆处置——在途期间被收尾点挡下（手动启动
                // 失败等）的横幅在此补出；先放下在途任务标志再评估（豁免判定）。
                // 无凭据或存在会自动拉起内核的活跃流程时无动作。
                self.coreCrashRecoveryTask = nil
                await self.reconcileSystemProxyAfterCoreStall(finishingRecoveryTask: true)
                return
            }

            // 抑制复核：只是推迟，不把一次忙、一次切机或一次网络切换当成永久停止。
            if self.coreCrashRecoverySuppressionReason() != nil {
                try? await Task.sleep(for: .seconds(self.coreCrashRecoveryTiming.suppressionPollInterval))
                continue
            }

            let now = CoreCrashClock.now()
            if let deadline = pendingDeadline, now < deadline {
                try? await Task.sleep(for: .seconds(
                    min(deadline - now, self.coreCrashRecoveryTiming.suppressionPollInterval)))
                continue
            }

            if pendingDeadline == nil {
                // 启动前计次与判定（D8）。
                switch self.coreCrashRestartPolicy.admitLaunch(now: now) {
                case let .launch(delay, attempt):
                    pendingDeadline = now + delay
                    self.statusText = self.tr("ui.core.status.crash_retrying", Int(delay), attempt)
                    self.appendLog(
                        level: "warning",
                        message: self.tr("log.core.crash_recovery_scheduled", Int(delay), attempt))
                case let .refused(reason):
                    // 连续失败或窗口内预算耗尽后停止并提示（最终失败的一次提示）。
                    await self.finishCoreCrashRecoveryRefused(reason: reason)
                    return
                }
                continue
            }

            // 退避到点：发起本次自启（结果由本任务消费，不依赖再收到一次退出回调）。
            pendingDeadline = nil
            switch await self.performCoreCrashRecoveryLaunch() {
            case .success:
                // 第三次成功不弹熔断；成功结束本次重试但不清空滚动记录。
                self.coreCrashRestartPolicy.recordLaunchSuccess()
                return
            case .retryableFailure:
                self.coreCrashRestartPolicy.recordLaunchFailure()
                continue
            case let .unsafeState(message, alertAlreadyReported):
                // 旧状态无法安全恢复：保持停止并明确提示，不回退到未经保护的配置。
                await self.finishCoreCrashRecoveryUnsafeState(
                    message: message, alertAlreadyReported: alertAlreadyReported)
                return
            }
        }
    }

    /// 件G：自启抑制条件（调度与每次唤醒复核）。返回非 nil 即推迟（不取消）：
    /// 远程目标、内核操作进行中（启动／重启／停止／回滚）、升级写事务（含回滚）、
    /// 未完成的升级恢复待对账或对账进行中、内存守护已熔断、网络恢复流程已接管。
    func coreCrashRecoverySuppressionReason() -> String? {
        if self.showsDashboard { return "remote-target" }
        if self.coreActionState != .idle { return "core-action-in-flight" }
        if self.isCoreUpgradeInFlight { return "core-upgrade-transaction" }
        if self.coreTransactionReconcileInFlight { return "transaction-reconciliation" }
        if self.hasPendingCoreTransactionRecord() { return "pending-transaction-reconciliation" }
        if self.memoryGuardEngine?.state.tripped == true { return "memory-guard-tripped" }
        if self.shouldResumeCoreAfterNetworkRecovery { return "network-recovery" }
        return nil
    }

    /// 件G（评审 I3）：待对账记录判定不每轮同步读盘——缓存读盘一次的结果
    /// （含无记录的负结果），对账收尾与新记录写入处置为无效。件M M2 停摆谓词
    /// 的「待重新判定」抑制与自启轮询共用本口径。
    func hasPendingCoreTransactionRecord() -> Bool {
        if let cached = self.pendingCoreTransactionRecordCached {
            return cached
        }
        let hasPending = self.coreTransactionRecordStore.load().map { $0.outcome == nil } ?? false
        self.pendingCoreTransactionRecordCached = hasPending
        return hasPending
    }

    /// 件M M2：放弃自启收尾（当前恢复任务即将结束——停摆处置豁免在途任务
    /// 判定后评估三条件谓词）。
    func finishCoreCrashRecoveryRefused(reason: CoreCrashRestartPolicy.RefusalReason) async {
        self.clearManagedCoreSession()
        self.statusText = "Failed"
        self.apiStatus = .failed
        await self.reconcileSystemProxyAfterCoreStall(finishingRecoveryTask: true)
        switch reason {
        case .consecutiveFailuresExhausted:
            let logMessage = self.tr(
                "log.core.crash_recovery_stopped_consecutive", self.coreCrashRestartPolicy.retryDelays.count)
            let alertMessage = self.tr(
                "app.core.alert.crash_recovery_stopped.consecutive", self.coreCrashRestartPolicy.retryDelays.count)
            self.appendLog(level: "error", message: logMessage)
            self.presentCoreFailureAlert(
                title: self.tr("app.core.alert.crash_recovery_stopped.title"),
                message: alertMessage,
                dedupeKey: "core-crash-recovery-stopped",
                style: .critical)
        case .rollingWindowBudgetExhausted:
            let logMessage = self.tr(
                "log.core.crash_recovery_stopped_budget",
                Int(CoreCrashRestartPolicy.rollingWindow),
                CoreCrashRestartPolicy.rollingWindowMaxLaunches)
            let alertMessage = self.tr(
                "app.core.alert.crash_recovery_stopped.budget",
                Int(CoreCrashRestartPolicy.rollingWindow),
                CoreCrashRestartPolicy.rollingWindowMaxLaunches)
            self.appendLog(level: "error", message: logMessage)
            self.presentCoreFailureAlert(
                title: self.tr("app.core.alert.crash_recovery_stopped.title"),
                message: alertMessage,
                dedupeKey: "core-crash-recovery-stopped",
                style: .critical)
        }
    }

    /// 件M I3：不安全状态收尾与「配置校验失败收尾」同族——任务收尾时补评估
    /// 停摆处置（当前恢复任务即将结束，豁免在途任务判定）。
    func finishCoreCrashRecoveryUnsafeState(message: String, alertAlreadyReported: Bool) async {
        self.clearManagedCoreSession()
        self.statusText = "Failed"
        self.apiStatus = .failed
        self.appendLog(level: "error", message: message)
        if alertAlreadyReported {
            // 配置校验失败已弹过带详情的窗（只提示一次）：这里降为状态栏横幅＋日志。
            self.statusItemBanner = StatusItemBanner(
                symbolName: "exclamationmark.triangle.fill",
                title: self.tr("app.core.alert.crash_recovery_unsafe.title"),
                primaryDetail: message,
                secondaryDetail: nil)
        } else {
            self.presentCoreFailureAlert(
                title: self.tr("app.core.alert.crash_recovery_unsafe.title"),
                message: self.tr("app.core.alert.crash_recovery_unsafe.message", message),
                dedupeKey: "core-crash-recovery-unsafe",
                style: .critical)
        }
        await self.reconcileSystemProxyAfterCoreStall(finishingRecoveryTask: true)
    }

    // MARK: 自启尝试（.auto 语义，走件B 拆出的内部步骤）

    /// 件G：单次自启尝试。不经 `startCore(trigger: .auto)`（该方法有静默返回、
    /// 内部弹窗、TUN 失败后关闭并持久化设置等分支）；自启不申请新的管理员授权
    /// （不经孤儿清理——孤儿持有端口时本次按端口占用失败计次退避，由用户手动
    /// 操作触发带授权的清理）；不改写用户的 TUN 意图（不经
    /// `prepareTunOverlayForCoreStartup`，overlay 沿用当前设置＋待恢复快照）。
    private func performCoreCrashRecoveryLaunch() async -> CoreCrashRecoveryLaunchOutcome {
        self.coreActionState = .starting
        defer { self.coreActionState = .idle }

        guard let configPath = await self.resolveSelectedConfigPath() else {
            return .unsafeState(message: self.tr("log.start.no_config"), alertAlreadyReported: false)
        }
        var overlay = self.currentEditableSettingsSnapshot()
        overlay = self.overlayApplyingPendingCoreFeatureRecovery(overlay)
        self.preserveLocalSettingsOnNextSync = true

        do {
            guard let launch = try await self.prepareValidatedCoreLaunchConfig(configPath: configPath) else {
                self.preserveLocalSettingsOnNextSync = false
                let fileName = URL(fileURLWithPath: configPath).lastPathComponent
                // 校验失败已弹过带详情的窗（prepareValidatedCoreLaunchConfig 内的
                // handleConfigValidationFailure）——不安全收尾不再弹第二次窗（评审 I2）。
                return .unsafeState(
                    message: self.tr("app.config.validation_failed.startup", fileName),
                    alertAlreadyReported: true)
            }
            let launchController = self.applyExternalControllerFromSelectedConfigFile(configPath: configPath)
            let startStatus = try await self.startCoreProcessWithPortRetry(
                launch: launch, controller: launchController, allowsOrphanCleanup: false)
            self.markRuleOverrideApplied(launch)

            // 件H D1 两段式：启动即登记运行态，指纹留空待就绪确认。
            let runtimeStore = CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
            var pendingState: CoreRuntimeState?
            if case let .running(pid) = startStatus {
                let snapshot = CoreProcessIdentity.snapshot(pid: pid)
                pendingState = CoreRuntimeState(
                    schemaVersion: CoreRuntimeState.currentSchemaVersion,
                    bootIdentifier: self.coreBootIdentifier,
                    pid: pid,
                    processStartTime: snapshot?.startTime ?? 0,
                    binaryPath: snapshot?.executablePath ?? "",
                    configPath: launch.path,
                    configFingerprint: "",
                    controller: launchController)
                try? runtimeStore.save(pendingState!)
            }

            self.statusText = self.tr("ui.core.status.starting_handshake")
            let readiness = await self.waitForCoreReadiness(timeout: self.coreCrashRecoveryTiming.readinessTimeout)
            guard readiness == .ready else {
                // 握手超时／启动过程中再次退出：清掉本次半启动的进程与运行态，
                // 保留恢复意愿进入下一轮退避（由本任务消费结果）。
                self.preserveLocalSettingsOnNextSync = false
                await self.reconcileCoreAfterFailedLaunch(
                    previousStatus: .stopped,
                    previousAPIStatus: .unknown,
                    keepsCrashRecoveryIntent: true)
                return .retryableFailure
            }
            if var pending = pendingState {
                pending.configFingerprint = (try? CoreRuntimeState.fingerprint(ofContentsAt: launch.path)) ?? ""
                try? runtimeStore.confirm(pending)
            }
            // 评审 I3/I5：核验成功才登记（口径同统一提交点与 launchCore——核验失败
            // 指纹作废时，未生效产物不得被当作「已确认产物」在后续回退中优先重推）。
            var processRulesConfirmed = true
            if launch.isProcessOverridden, let yaml = try? String(contentsOfFile: launch.path, encoding: .utf8) {
                do {
                    try await self.confirmProcessRules(yaml)
                } catch {
                    self.appendLog(level: "error", message: self.tr("process.unverified"))
                    try? runtimeStore.invalidateConfigFingerprint(for: startStatus)
                    processRulesConfirmed = false
                }
            }
            if processRulesConfirmed {
                self.recordRunningLaunch(
                    launch: launch,
                    sourcePath: configPath,
                    content: launch.isGenerated ? (try? String(contentsOfFile: launch.path, encoding: .utf8)) : nil)
            }

            await self.completeCoreBootstrap(
                sourceConfigPath: configPath,
                settingsOverlay: overlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "crash-recovery-overlay",
                    providerTrigger: .restart,
                    refreshProxyGroupsAfterBootstrap: false,
                    refreshSystemProxyBeforeOverlay: false,
                    refreshSystemProxyAfterBootstrap: true,
                    autoTestGroupLatencies: false))
            return .success
        } catch {
            self.preserveLocalSettingsOnNextSync = false
            await self.reconcileCoreAfterFailedLaunch(
                previousStatus: .stopped,
                previousAPIStatus: .unknown,
                keepsCrashRecoveryIntent: true)
            if error.isRequestCancellation || Task.isCancelled {
                return .retryableFailure
            }
            // 启动抛错（端口占用、二进制缺失等）：由本任务按退避序列消费。
            return .retryableFailure
        }
    }
}

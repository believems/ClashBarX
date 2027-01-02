import AppKit
import Foundation
import ProxyHelperShared

@MainActor
extension AppViewModel {
    struct CoreBootstrapOptions {
        let overlaySyncingKey: String
        let providerTrigger: ProviderRefreshTrigger
        let refreshProxyGroupsAfterBootstrap: Bool
        let refreshSystemProxyBeforeOverlay: Bool
        let refreshSystemProxyAfterBootstrap: Bool
        let autoTestGroupLatencies: Bool
    }

    private enum CoreTransitionKind {
        case stop
        case restart
    }

    func startCore(trigger: StartTrigger = .manual, skipProcessOverrides: Bool = false) async {
        // v1.5 件C 统一互斥（I1）：本地写事务在途时用户主动启核提示后拒绝，不静默丢弃。
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("app.primary.start"))
            return
        }
        guard !self.showsDashboard, !isCoreActionProcessing else { return }
        let previousStatus = self.processManager.status
        let previousAPIStatus = self.apiStatus
        if trigger == .manual {
            shouldResumeCoreAfterNetworkRecovery = false
            // 件G D8：用户手动启动重置退避与滚动窗口记录。
            self.resetCoreCrashRestartPolicy()
        }
        coreActionState = .starting
        defer { coreActionState = .idle }
        var settingsOverlay = currentEditableSettingsSnapshot()
        settingsOverlay = self.overlayApplyingPendingCoreFeatureRecovery(settingsOverlay)
        preserveLocalSettingsOnNextSync = true
        do {
            guard let configPath = await resolveSelectedConfigPath() else {
                let message = tr("log.start.no_config")
                self.reportCoreStartFailure(message: message, trigger: trigger, markFailedOnManual: false)
                return
            }

            settingsOverlay = try await prepareTunOverlayForCoreStartup(settingsOverlay)
            guard let launch = try await self.prepareValidatedCoreLaunchConfig(
                configPath: configPath, skipProcessOverrides: skipProcessOverrides)
            else {
                preserveLocalSettingsOnNextSync = false
                if trigger == .auto {
                    let fileName = URL(fileURLWithPath: configPath).lastPathComponent
                    startupErrorMessage = tr("app.config.validation_failed.startup", fileName)
                    statusText = "Stopped"
                    apiStatus = .unknown
                } else {
                    statusText = "Failed"
                    apiStatus = .failed
                }
                return
            }

            let launchController = applyExternalControllerFromSelectedConfigFile(configPath: configPath)
            try await self.cleanOrphanedCoreBeforeLaunch()
            statusText = "Starting"
            let startStatus = try await self.processManager.start(
                configPath: launch.path,
                workingDirectory: launch.workingDirectory,
                controller: launchController)
            self.registerManagedCoreSession(startStatus: startStatus)
            self.markRuleOverrideApplied(launch)

            statusText = tr("ui.core.status.starting_handshake")
            let readiness = await self.waitForCoreReadiness()
            guard readiness == .ready else {
                preserveLocalSettingsOnNextSync = false
                await self.reconcileCoreAfterFailedLaunch(
                    previousStatus: previousStatus, previousAPIStatus: previousAPIStatus)
                if readiness == .timedOut {
                    self.reportCoreStartFailure(
                        message: tr("log.core.handshake.timeout", Int(CoreReadinessHandshake.defaultTimeout)),
                        trigger: trigger,
                        markFailedOnManual: true)
                }
                return
            }

            // T01：就绪即登记运行产物——内容与真正提交给内核的启动配置一致
            // （生成物按内容、原配置按路径，口径同统一提交点）。本路径无 /rules
            // 核验（既有形态，评审 I3 差异说明）；launchCore 路径核验成功才登记。
            self.noteProxySelectionSessionChanged() // v1.5 件L L2.3b 评审 I3：内核进程已换代，选择会话随之换代
            self.recordRunningLaunch(
                launch: launch,
                sourcePath: configPath,
                content: launch.isGenerated
                    ? (try? String(contentsOfFile: launch.path, encoding: .utf8))
                    : nil)

            await self.completeCoreBootstrap(
                sourceConfigPath: configPath,
                settingsOverlay: settingsOverlay,
                options: CoreBootstrapOptions(
                    overlaySyncingKey: "start-overlay",
                    providerTrigger: .start,
                    refreshProxyGroupsAfterBootstrap: false,
                    refreshSystemProxyBeforeOverlay: true,
                    refreshSystemProxyAfterBootstrap: false,
                    autoTestGroupLatencies: true))
        } catch {
            preserveLocalSettingsOnNextSync = false
            await self.reconcileCoreAfterFailedLaunch(
                previousStatus: previousStatus,
                previousAPIStatus: previousAPIStatus)
            guard !error.isRequestCancellation, !Task.isCancelled else { return }
            let message = if let cleanupError = error as? CoreOrphanCleanupError,
                             cleanupError == CoreOrphanCleanupError.authorizationDeclined
            {
                tr("log.core.orphan.auth_declined")
            } else {
                tr("log.start.failed", self.coreErrorMessage(error))
            }
            self.reportCoreStartFailure(message: message, trigger: trigger, markFailedOnManual: true)
        }
    }

    private func reportCoreStartFailure(message: String, trigger: StartTrigger, markFailedOnManual: Bool) {
        self.appendLog(level: "error", message: message)
        self.noteSystemProxyLaunchRestoreCoreFailure()
        self.presentCoreFailureAlert(
            title: self.tr("app.core.alert.start_failed.title"),
            message: message,
            dedupeKey: "core-start-failed")
        if trigger == .auto {
            self.startupErrorMessage = message
            self.statusText = "Stopped"
            self.apiStatus = .unknown
        } else if markFailedOnManual {
            self.statusText = "Failed"
            self.apiStatus = .failed
        }
    }

    func stopCore(trigger: StopTrigger = .manual) async {
        // v1.5 件C 统一互斥（I1）：升级写事务在途时停核提示后被拒——事务自行收尾，
        // 基线复核（verifyBaselineBeforeSwitch）会在旧核意外退出时中止本次升级，
        // 不吞退出事件；非升级互斥（面板打开／内核操作中）保持静默返回。
        guard !self.showsDashboard, !isCoreActionProcessing, !self.isCoreUpgradeInFlight else {
            if self.isCoreUpgradeInFlight {
                self.noteCoreUpgradeInFlightRejection(tr("app.primary.stop"))
            }
            return
        }
        if trigger == .manual {
            shouldResumeCoreAfterNetworkRecovery = false
        }
        let recoverySnapshotBeforeStop = self.currentCoreFeatureRecoverySnapshot()
        coreActionState = .stopping
        defer { coreActionState = .idle }
        await self.prepareCoreFeatureRecoveryBeforeCoreTransition(
            fallbackRecovery: recoverySnapshotBeforeStop,
            transitionKind: .stop,
            disableRuntimeTunBeforeStop: trigger == .networkLoss)
        self.cancelDeferredEditableSettingsOverlaySync()
        cancelProviderRefresh(reason: "stop requested")
        // 与 launchCore 同序：先拆自家连接再杀内核，避免服务端半关残留（见 launchCore 注释）。
        cancelPolling()
        apiClient = nil
        try? await Task.sleep(for: .milliseconds(300))
        await self.processManager.stop()
        statusText = "Stopped"
        apiStatus = .unknown
        // 件G：停核即撤销运行意愿（用户主动停止绝不能被自动恢复；网络断流停核
        // 由网络恢复流程自行接管）。
        self.clearManagedCoreSession()
        // 停核后停止代理守护周期任务（内核已停，继续探测只会空转失败计数）；
        // startPolling 侧幂等恢复（重启完成即重新拉起，开关状态不变）。
        self.proxyGuardTask?.cancel()
        self.proxyGuardTask = nil
        clearProxyPresentation()
        resetTrafficPresentation()
    }

    func restartCore(trigger: ProviderRefreshTrigger = .restart) async {
        // v1.5 件C 统一互斥（I1）：升级事务在途时提示后拒绝。
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("app.primary.restart"))
            return
        }
        guard !self.showsDashboard, !isCoreActionProcessing else { return }
        preserveLocalSettingsOnNextSync = true
        await self.launchSelectedCore(trigger: trigger)
    }

    /// v1.4.0 件B B3（上游 b0bc7fee launchSelectedCore 融合）：统一启动/重载入口，
    /// 空文件重验＋字节一致性断言＋失败接 last-good 回滚；就绪判定保留我库握手体系。
    func launchSelectedCore(trigger: ProviderRefreshTrigger, skipProcessOverrides: Bool = false) async {
        let previousStatus = self.processManager.status
        let previousAPIStatus = self.apiStatus
        self.coreActionState = trigger == .start ? .starting : .restarting
        defer { self.coreActionState = .idle }
        if trigger == .configSwitch {
            // 件G D8：主动切换配置重置退避与滚动窗口记录。
            self.resetCoreCrashRestartPolicy()
        }
        guard let path = await self.resolveSelectedConfigPath() else {
            await self.reconcileCoreAfterFailedLaunch(
                previousStatus: previousStatus,
                previousAPIStatus: previousAPIStatus)
            self.reportCoreRestartFailure(message: tr("log.start.no_config"))
            return
        }

        let file = URL(fileURLWithPath: path)
        let overlay = self.currentEditableSettingsSnapshot()
        var attempted: LocalConfigRevision?
        do {
            var revision = try LocalConfigRevision(file: file)
            if revision.isBlank {
                // Editors can briefly truncate the file before writing its contents.
                try await Task.sleep(for: .milliseconds(500))
                revision = try LocalConfigRevision(file: file)
            }
            attempted = revision
            try await self.launchCore(
                file,
                revision: revision,
                overlay: overlay,
                trigger: trigger,
                skipProcessOverrides: skipProcessOverrides)
        } catch {
            preserveLocalSettingsOnNextSync = false
            await self.reconcileCoreAfterFailedLaunch(
                previousStatus: previousStatus,
                previousAPIStatus: previousAPIStatus)
            guard !error.isRequestCancellation, !Task.isCancelled else { return }
            let reason = self.coreErrorMessage(error)
            self.appendLog(
                level: "error",
                message: self.tr("log.config.apply_failed", file.lastPathComponent, reason))
            if let attempted, !(error is MihomoBinaryResolutionError) {
                do {
                    if let previous = try await self.recoverableConfig(after: attempted) {
                        if !self.processManager.isRunning {
                            let saved = try LocalConfigRevision(file: previous)
                            try await self.launchCore(previous, revision: saved, overlay: overlay, trigger: trigger)
                        }
                        self.announceConfigRecovery(previous)
                        return
                    }
                } catch {
                    preserveLocalSettingsOnNextSync = false
                    await self.reconcileCoreAfterFailedLaunch(
                        previousStatus: previousStatus, previousAPIStatus: previousAPIStatus)
                    guard !error.isRequestCancellation, !Task.isCancelled else { return }
                    let failure = self.tr("log.config.recovery_failed", self.coreErrorMessage(error))
                    self.reportCoreRestartFailure(message: "\(reason)\n\(failure)")
                    return
                }
            }
            if case MihomoConfigValidationError.failed = error {
                self.presentConfigValidationFailedAlert(fileName: file.lastPathComponent, details: reason)
            } else {
                self.reportCoreRestartFailure(message: reason)
            }
        }
    }

    private func launchCore(
        _ file: URL,
        revision: LocalConfigRevision,
        overlay: EditableSettingsSnapshot,
        trigger: ProviderRefreshTrigger,
        skipProcessOverrides: Bool = false) async throws
    {
        if revision.isBlank {
            throw MihomoConfigValidationError.failed(exitCode: 1, details: self.tr("log.config.empty"))
        }
        let signature = ConfigFileSignature(url: file)
        do {
            // Validate immutable bytes so a truncate during mihomo -t cannot invalidate this read.
            try await self.validateCandidate(revision.data, beside: file)
        } catch {
            // 件B2 原始配置校验点：可归因 smart（无论是否已有记录）时记录「不支持」并继续
            // 走合成链——由链尾按记录降级、合成产物校验把关；不可归因才按原路径抛出。
            guard self.shouldContinueLaunchAfterCandidateValidationFailure(error) else {
                if trigger == .configSwitch {
                    try await Task.sleep(for: .milliseconds(750))
                    guard self.configService.isSelected(file), signature == ConfigFileSignature(url: file),
                          (try? LocalConfigRevision(file: file)) == revision else { throw CancellationError() }
                }
                throw error
            }
        }
        try Task.checkCancellation()
        guard self.configService.isSelected(file), signature.isStable(at: file),
              try Data(contentsOf: file) == revision.data else { throw CancellationError() }

        self.preserveLocalSettingsOnNextSync = true
        guard let launch = try await self.prepareValidatedCoreLaunchConfig(
            configPath: file.path, skipProcessOverrides: skipProcessOverrides)
        else {
            throw MihomoConfigValidationError.failed(
                exitCode: 1,
                details: self.tr("app.config.validation_failed.startup", file.lastPathComponent))
        }

        let launchController = applyExternalControllerFromSelectedConfigFile(configPath: file.path)
        let recoverySnapshotBeforeRestart = self.currentCoreFeatureRecoverySnapshot()
        await self.prepareCoreFeatureRecoveryBeforeCoreTransition(
            fallbackRecovery: recoverySnapshotBeforeRestart,
            transitionKind: .restart,
            disableRuntimeTunBeforeStop: false)
        let settingsOverlay = self.overlayApplyingPendingCoreFeatureRecovery(overlay)
        // 停核单次段（拆自家连接 → FIN 宽限 → 停核 → 清运行态），见 teardownManagedCoreOnce。
        await self.teardownManagedCoreOnce(reason: "restart requested")
        try await self.cleanOrphanedCoreBeforeLaunch()
        let startStatus = try await self.startCoreProcessWithPortRetry(
            launch: launch, controller: launchController)
        self.markRuleOverrideApplied(launch)
        // 件H D1：两段式事务第一段——启动即登记运行态，指纹留空待就绪确认。
        let runtimeStore = CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager)
        let pendingState: CoreRuntimeState?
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
        } else {
            pendingState = nil
        }

        statusText = tr("ui.core.status.starting_handshake")
        let readiness = await self.waitForCoreReadiness()
        if readiness != .ready {
            switch readiness {
            case .timedOut:
                throw MihomoConfigValidationError.timedOut(
                    seconds: Int(CoreReadinessHandshake.defaultTimeout),
                    details: tr("log.core.handshake.timeout", Int(CoreReadinessHandshake.defaultTimeout)))
            case let .versionMismatch(actual):
                throw MihomoConfigValidationError.launchFailed(
                    tr("app.core.error.version_mismatch", actual))
            case .interrupted:
                throw CancellationError()
            case .ready:
                break
            }
        }
        // 件H D1：第二段——就绪即确认指纹；账本参与时 /rules 读回 fail-closed。
        if var pending = pendingState {
            pending.configFingerprint = (try? CoreRuntimeState.fingerprint(ofContentsAt: launch.path)) ?? ""
            try? runtimeStore.confirm(pending)
        }
        // 评审 I3：核验成功才登记（口径同统一提交点——核验失败指纹作废时，
        // 未生效的产物不得被当作「已确认产物」在后续回退中优先重推）。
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

        // T01：核验通过即登记运行产物（内容口径同统一提交点；源路径取源配置）。
        // startCore 冷启动路径无 /rules 核验（既有形态——进程账本未参与时两者等价，
        // 就绪即登记）。
        if processRulesConfirmed {
            self.noteProxySelectionSessionChanged() // v1.5 件L L2.3b 评审 I3：内核进程已换代，选择会话随之换代
            self.recordRunningLaunch(
                launch: launch,
                sourcePath: file.path,
                content: launch.isGenerated ? (try? String(contentsOfFile: launch.path, encoding: .utf8)) : nil)
        }

        await self.completeCoreBootstrap(
            sourceConfigPath: file.path,
            settingsOverlay: settingsOverlay,
            options: CoreBootstrapOptions(
                overlaySyncingKey: "restart-overlay",
                providerTrigger: trigger,
                refreshProxyGroupsAfterBootstrap: true,
                refreshSystemProxyBeforeOverlay: false,
                refreshSystemProxyAfterBootstrap: true,
                autoTestGroupLatencies: false))
    }

    /// keepsCrashRecoveryIntent（件G）：true 时保留会话登记，供崩溃恢复任务的
    /// 自启尝试失败后按退避序列重试（默认 false——普通启动失败即无运行意愿）。
    func reconcileCoreAfterFailedLaunch(
        previousStatus: CoreLifecycleStatus,
        previousAPIStatus: APIHealth,
        keepsCrashRecoveryIntent: Bool = false) async
    {
        if case let .running(previousPID) = previousStatus,
           case let .running(currentPID) = self.processManager.status,
           currentPID == previousPID, self.processManager.isRunning
        {
            self.statusText = "Running"
            self.apiStatus = previousAPIStatus
            if self.apiClient == nil {
                self.ensureAPIClient()
                self.startPolling()
            }
            return
        }

        self.cancelCoreBootstrap()
        self.cancelProviderRefresh(reason: "stop requested")
        self.cancelPolling()
        self.apiClient = nil
        if self.processManager.isRunning {
            await self.processManager.stop()
        }
        CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager).clear()
        // T01：清运行态缓存必清登记（成对；件G 恢复失败收尾同样清——恢复成功后由
        // 自启链在就绪与核验通过后重新登记，不把崩溃前的旧产物继续当作
        // 「已确认运行产物」）。
        self.clearRunningLaunch()
        self.statusText = "Failed"
        self.apiStatus = .failed
        self.isTunEnabled = false
        if !keepsCrashRecoveryIntent {
            self.clearManagedCoreSession()
        }
        self.clearProxyPresentation()
        self.resetTrafficPresentation()
        // 件M M2：启动失败且无在途恢复（内核停止态）时按开关处置本库持有的
        // 系统代理凭据（重试期间由恢复任务在途判定挡住，不出横幅）。
        await self.reconcileSystemProxyAfterCoreStall()
    }

    private func reportCoreRestartFailure(message: String) {
        self.appendLog(level: "error", message: message)
        self.presentCoreFailureAlert(
            title: self.tr("app.core.alert.restart_failed.title"),
            message: message,
            dedupeKey: "core-restart-failed")
    }

    func performPrimaryCoreAction() async {
        guard !isCoreActionProcessing else { return }
        // 件G D8：用户手动重启重置退避与滚动窗口记录（手动启动在 startCore 内重置）。
        if isRuntimeRunning {
            self.resetCoreCrashRestartPolicy()
            await self.restartCore()
        } else {
            await self.startCore(trigger: .manual)
        }
    }

    func setUILanguage(_ language: AppLanguage) {
        guard uiLanguage != language else { return }
        uiLanguage = language
        defaults.set(language.rawValue, forKey: uiLanguageKey)
    }

    func setAppearanceMode(_ mode: AppAppearanceMode) {
        guard appearanceMode != mode else { return }
        appearanceMode = mode
        defaults.set(mode.rawValue, forKey: appearanceModeKey)
        self.applyAppAppearance()
    }

    func quitApp() async {
        // 件B B4：退出协调——在途本地写事务先取消（可取消段）或等到安全点（切换后），
        // 不得先调用会取消事务依赖的 prepareForTermination()。
        await self.coordinatedShutdownForApplicationTermination()
        self.prepareForTermination()
        self.isPanelPresented = false
        for window in NSApplication.shared.windows {
            window.orderOut(nil)
        }
        NSApplication.shared.terminate(nil)
    }

    /// v1.4.0 件D A7：纯远程模式挂起全部本地监视链。
    func suspendLocalMonitoring() {
        self.stopNetworkReachabilityMonitoring()
        self.stopConfigDirectoryMonitoring()
        self.stopRemoteConfigAutoUpdateTask()
        self.stopRemoteConfigMenuRefreshTimer()
        self.ssidStrategyApplyTask?.cancel()
        self.ssidStrategyApplyTask = nil
    }

    func shutdownForTermination() {
        guard self.hasStartedLocalSession, !self.isRemoteOnly else { return }
        self.prepareForTermination()
        self.shutdownProxyGuard()
        // v1.4.0 件I C6/D4（BOSS 2026-12-26 拍对齐上游）：退出清理结果落 key——
        // 清理成功才在下次启动恢复代理；失败不恢复，残留由启动检测接管。
        // 分级判定清理目标：登记目标优先（按服务粒度，任一服务仍是本库条目即可
        // 清——Helper 有备份时只还原与登记目标一致的服务，他方代理不动，无备份
        // 时清除全部已启用服务的代理）；登记缺失（旧版本升级上来尚未登记）但内
        // 存所有权仍在时按所有权条目兜底比对；纯无登记的历史残留靠开启意愿
        // （hasSystemProxyOpenIntent）把关，沿用 Helper 清理兜底（有备份按服务还
        // 原备份登记的配置，无备份清空全部已启用服务的代理）。不匹配（他方代理）
        // 不动，也不写「下次启动恢复」为真。
        let cleanupTarget: SystemProxyTarget? = if let expected = self.systemProxyExpectedTarget {
            expected
        } else if let owned = self.managedSystemProxy {
            SystemProxyTarget(host: owned.host, ports: owned.ports)
        } else {
            nil
        }
        let shouldClearSystemProxy: Bool = if self.systemProxyOwnershipCorrupted {
            // 件M M6：凭据损坏＝归属无法确认——不自动清理系统代理（含 Helper
            // 兜底清理），由面板横幅提示并提供手动关闭入口。
            false
        } else if let cleanupTarget {
            self.hasSystemProxyOpenIntent
                && self.systemProxyCleanupMatch(target: cleanupTarget) != .none
        } else {
            self.hasSystemProxyOpenIntent
        }
        let cleared = shouldClearSystemProxy
            ? self.systemProxyService.clearBlocking(timeout: 2.0)
            : false
        if cleared {
            self.forgetSystemProxyTarget()
        }
        self.defaults.set(cleared, forKey: self.systemProxyEnabledOnQuitKey)
        if processManager.isRunning {
            self.processManager.stopImmediately()
        }
        // 件G：退出撤销运行意愿（恢复任务已由 prepareForTermination 取消）。
        self.clearManagedCoreSession()
    }

    func cancelOwnedTasks() {
        self.shouldResumeCoreAfterNetworkRecovery = false
        self.stopNetworkReachabilityMonitoring()
        self.stopConfigDirectoryMonitoring()
        self.ruleOverrideStore.wakeRecoveryTask?.cancel()
        self.cancelDeferredEditableSettingsOverlaySync()
        self.managedCoreAvailabilityRefreshTask?.cancel()
        self.managedCoreAvailabilityRefreshTask = nil
        // 件G：退出应用取消恢复任务（用户主动停止绝不能被自动恢复）。
        self.coreCrashRecoveryTask?.cancel()
        self.coreCrashRecoveryTask = nil
        self.cancelProviderRefresh(reason: "quit requested")
        self.cancelPolling()
        self.stopRemoteConfigAutoUpdateTask()
        self.stopRemoteConfigMenuRefreshTimer()
        self.streamCoordinator.cancelAll()
        self.remoteMachineStore.stopPeriodicConnectivityChecks()
        self.ssidStrategyApplyTask?.cancel()
        self.ssidStrategyApplyTask = nil
        self.ssidMonitorService.stop()
        self.trafficDecodeTask?.cancel()
        self.trafficDecodeTask = nil
        self.mihomoLogFlushTask?.cancel()
        self.mihomoLogFlushTask = nil
        self.startupRefreshTask?.cancel()
        self.startupRefreshTask = nil
        self.autoStartTask?.cancel()
        self.autoStartTask = nil
        self.proxyPortsAutoSaveTask?.cancel()
        self.proxyPortsAutoSaveTask = nil
        self.proxyPortsAutoSavePending = false
        self.settingsFeedbackClearTask?.cancel()
        self.settingsFeedbackClearTask = nil
        self.coreUpgradeFeedbackClearTask?.cancel()
        self.coreUpgradeFeedbackClearTask = nil
        self.geoUpdateFeedbackClearTask?.cancel()
        self.geoUpdateFeedbackClearTask = nil
    }

    private func prepareForTermination() {
        self.defaults.set(self.isSystemProxyEnabled, forKey: self.systemProxyEnabledOnQuitKey)
        self.cancelOwnedTasks()
        // 件L L2.3a：退出取消在途探测并作废代次（探测子进程残留由既有的按身份
        // 孤儿清理兜底）。
        self.regionLockCancelForTermination()
        self.flushPendingMihomoLogsIfNeeded()
        // Bounded so a stalled disk write cannot hang the quit.
        let timeout: TimeInterval = 0.4
        self.clashbarLogStore?.flush(timeout: timeout)
        self.mihomoLogStore?.flush(timeout: timeout)
    }

    func applyAppAppearance() {
        let app = NSApplication.shared
        switch appearanceMode {
        case .system:
            app.appearance = nil
        case .light:
            app.appearance = NSAppearance(named: .aqua)
        case .dark:
            app.appearance = NSAppearance(named: .darkAqua)
        }
    }

    func normalizeMode(_ raw: String?) -> CoreMode? {
        guard let raw else { return nil }
        return CoreMode(rawValue: raw.lowercased())
    }

    func configValidationFailureDetails(configPath: String, workingDirectory: URL? = nil) async -> String? {
        do {
            try await self.processManager.validateConfig(configPath: configPath, workingDirectory: workingDirectory)
            return nil
        } catch {
            let detailsRaw = self.coreErrorMessage(error).trimmingCharacters(in: .whitespacesAndNewlines)
            return detailsRaw.isEmpty ? tr("ui.common.unknown") : detailsRaw
        }
    }

    func handleConfigValidationFailure(configPath: String, details: String) async {
        let fileName = URL(fileURLWithPath: configPath).lastPathComponent
        appendLog(level: "error", message: tr("log.config.validate_failed", fileName, details))
        self.presentConfigValidationFailedAlert(fileName: fileName, details: details)
        // 件M M2：配置校验失败拒绝启动的收尾（运行中的切换校验失败由内核
        // 运行态判定挡住，不出停摆横幅）。
        await self.reconcileSystemProxyAfterCoreStall()
    }

    func restartCoreIfNeededForConfigSwitch(previousPath: String?, nextPath: String?) async {
        guard let nextPath, previousPath != nextPath, processManager.isRunning else { return }

        pendingConfigSwitchOverlaySettings = currentEditableSettingsSnapshot()
        preserveLocalSettingsOnNextSync = true
        clearProxyPresentation()
        appendLog(level: "info", message: tr("log.config.changed_restart"))
        cancelProviderRefresh(reason: "config switch requested")
        await self.restartCore(trigger: .configSwitch)
        await applyPendingConfigSwitchSettingsOverlayIfNeeded()
    }

    func refreshProxyGroupsAfterRestart() async {
        for _ in 0..<8 {
            await refreshProxyGroups()
            if apiStatus == .healthy {
                return
            }
            try? await Task.sleep(nanoseconds: 400_000_000)
        }
    }

    func attemptAutoStartIfNeeded() async {
        if didAttemptAutoStart {
            return
        }
        didAttemptAutoStart = true
        await self.startCore(trigger: .auto)
    }

    /// 引导完成单次段（件B B3「恢复并核对」的原入口段）：状态置运行、恢复客户端与
    /// 轮询、overlay 同步、TUN 校验与恢复、提供者刷新与系统代理 postflight。
    /// 事务（新核验收与旧核恢复）直接复用本段，不走会吞错的公共入口。
    /// sourceConfigPath 一律传源配置路径（用户配置目录内的文件）——「上次成功
    /// 配置」只按源路径记账，运行态合成产物路径经落盘护栏回退到当前选中源配置。
    func completeCoreBootstrap(
        sourceConfigPath: String,
        settingsOverlay: EditableSettingsSnapshot,
        options: CoreBootstrapOptions) async
    {
        statusText = "Running"
        apiStatus = .healthy
        resetTrafficPresentation()
        ensureAPIClient()
        startPolling()
        await refreshFromAPI(includeSlowCalls: true)

        await self.syncEditableSettingsOverlayForCoreBootstrap(
            settingsOverlay,
            syncingKey: options.overlaySyncingKey)
        await validateTunPermissionsOnStartup()
        await ensureTunStackOnStartupIfNeeded()
        await self.verifyTunAfterOverlayIfNeeded(overlay: settingsOverlay)
        enqueueProviderRefresh(trigger: options.providerTrigger)

        if options.refreshProxyGroupsAfterBootstrap {
            await self.refreshProxyGroupsAfterRestart()
        }

        scheduleSystemProxyStartupPostflight(
            refreshStatusBeforeOverlay: options.refreshSystemProxyBeforeOverlay,
            refreshStatusAfterBootstrap: options.refreshSystemProxyAfterBootstrap)

        if let persistablePath = self.persistableLastSuccessfulConfigPath(for: sourceConfigPath) {
            defaults.set(persistablePath, forKey: lastSuccessfulConfigPathKey)
        }
        startupErrorMessage = nil
        await self.restoreCoreFeaturesAfterStartupIfNeeded()
        enforceNetworkManagedCorePolicyIfNeeded()
        // 件M M2/M3：内核就绪——停摆横幅消失（保留档的代理已自然恢复、释放档
        // 的恢复意愿已在上一行恢复链消费）。
        self.clearSystemProxyStallNoticeOnCoreReady()
        // 件L L2.3a：内核就绪——地区锁定冷启动状态推导与「启动后立即」核验
        // （fire-and-forget，不阻塞引导）。
        self.regionLockNoteCoreBootstrapComplete()

        if options.autoTestGroupLatencies {
            Task { [weak self] in
                await self?.refreshAllGroupLatencies()
            }
        }
    }

    /// 「上次成功配置」落盘护栏：传入路径与当前选中源配置（归一比较）一致才记
    /// 传入值；不一致（调用方误传运行态合成产物路径）回退记当前选中路径；无选中
    /// 则不写——运行态临时文件路径不得被记成「上次成功配置」（启动恢复匹配不上
    /// 会让用户选择被排序兜底覆盖）。
    private func persistableLastSuccessfulConfigPath(for sourceConfigPath: String) -> String? {
        guard let selectedPath = self.configService.selectedConfig?.path else { return nil }
        if ConfigCommitIdentity.canonicalPath(sourceConfigPath)
            == ConfigCommitIdentity.canonicalPath(selectedPath)
        {
            return sourceConfigPath
        }
        return selectedPath
    }

    enum CoreReadinessOutcome: Equatable {
        case ready
        case timedOut
        case interrupted
        /// 握手可解码 /version 但版本与预期不符（件B 事务：不能拿「不低于候选」代替相等）。
        case versionMismatch(actual: String)
    }

    /// 停核单次段（件B B3，launchCore 公共停核段与事务共用）：先拆自家控制器连接
    /// （Providers 刷新／轮询／WS 流／API 客户端）并等 300ms FIN 宽限，再停核、清运行态。
    /// 客户端主动关可减少重启窗口的断流错误日志与半关残留 socket；残留本身无害——
    /// root 内核可绑回自家残留（bind 探测误报是 v1.4.0 预检缺陷，已改 connect 探测）。
    /// 事务不再走会重复停核的公共入口，直接调用本段一次。
    func teardownManagedCoreOnce(reason: String) async {
        self.cancelProviderRefresh(reason: reason)
        self.cancelPolling()
        self.apiClient = nil
        try? await Task.sleep(for: .milliseconds(300))
        await self.processManager.stop()
        CoreRuntimeStateStore(workingDirectoryManager: self.workingDirectoryManager).clear()
        // T01：清运行态缓存必清登记（成对；重启／事务成功后由启动链重新登记）。
        self.clearRunningLaunch()
        // 件G：停核单次段撤销登记（重启／事务随后重新登记新会话，旧恢复任务不再恢复）。
        self.clearManagedCoreSession()
    }

    /// 启动已验证产物单次段（件B B3）：processManager.start ＋ 端口占用等待与二次
    /// 启动。仅清理身份已核验的自家孤儿；外来监听者保留并等待释放。
    /// 件G：allowsOrphanCleanup 为 false 时自启路径跳过孤儿清理（自启不得自行申请新的
    /// 管理员授权——孤儿持有端口时本次按端口占用失败计次退避）；启动成功即登记会话。
    func startCoreProcessWithPortRetry(
        launch: CoreLaunchConfig,
        controller: String,
        allowsOrphanCleanup: Bool = true) async throws -> CoreLifecycleStatus
    {
        do {
            let status = try await self.processManager.start(
                configPath: launch.path,
                workingDirectory: launch.workingDirectory,
                controller: controller)
            self.registerManagedCoreSession(startStatus: status)
            return status
        } catch LocalControllerError.unavailablePort {
            if allowsOrphanCleanup {
                self.processManager.stopImmediately()
                try await self.cleanOrphanedCoreBeforeLaunch()
            }
            appendLog(level: "info", message: tr("log.core.port_release_waiting"))
            guard try await self.processManager.waitForControllerPortAvailability(controller, timeout: 2) else {
                throw LocalControllerError.unavailablePort
            }
            try Task.checkCancellation()
            let status = try await self.processManager.start(
                configPath: launch.path,
                workingDirectory: launch.workingDirectory,
                controller: controller)
            self.registerManagedCoreSession(startStatus: status)
            return status
        }
    }

    private func cleanOrphanedCoreBeforeLaunch() async throws {
        guard !self.processManager.isRunning else { return }
        var protectedPids = ServiceDirectSession.liveSessionProcessIdentifiers()
        if case let .running(pid) = self.processManager.status {
            protectedPids.insert(pid)
        }
        _ = try await self.coreOrphanCleaner.cleanBeforeLaunch(
            managedBinaryPath: self.workingDirectoryManager.managedMihomoBinaryURL.path,
            authorizationPrompt: tr("ui.core.orphan.auth_prompt"),
            protectedPids: protectedPids)
        { [weak self] event in
            Task { @MainActor in
                self?.logCoreOrphanCleanupEvent(event)
            }
        }
    }

    private func logCoreOrphanCleanupEvent(_ event: CoreOrphanCleaner.Event) {
        switch event {
        case let .detected(pids):
            appendLog(level: "info", message: tr("log.core.orphan.detected", Self.orphanPidLabel(pids)))
        case .requestingAuthorization:
            appendLog(level: "info", message: tr("log.core.orphan.auth_requested"))
        case let .helperEscalatedToAuthorization(reason):
            appendLog(level: "warning", message: tr("log.core.orphan.helper_escalated", reason))
        case let .terminated(pids):
            appendLog(level: "info", message: tr("log.core.orphan.terminated", Self.orphanPidLabel(pids)))
        case let .helperInstallFailed(reason):
            appendLog(level: "error", message: tr("log.core.orphan.install_failed", reason))
        }
    }

    private static func orphanPidLabel(_ pids: [Int32]) -> String {
        pids.map(String.init).joined(separator: ", ")
    }

    /// 就绪握手单次段（件B B3 原入口与事务共用）：能解码 /version 即就绪；
    /// expectedVersion 非空时（事务）精确比对——稳定版三段仅允许前导 `v` 差异，
    /// Alpha 比完整标识，不符返回 .versionMismatch，不能拿「不低于候选」代替相等。
    func waitForCoreReadiness(
        expectedVersion: String? = nil,
        timeout: TimeInterval = CoreReadinessHandshake.defaultTimeout) async -> CoreReadinessOutcome
    {
        self.ensureAPIClient()
        guard let client = self.apiClient else { return .timedOut }
        appendLog(level: "info", message: tr("log.core.handshake.waiting"))
        let startedAt = Date()
        while true {
            let versionInfo: VersionInfo? = try? await client.request(.version)
            if let versionInfo, let expectedVersion, !Self.matchesExpectedCoreVersion(
                running: versionInfo.version, expected: expectedVersion)
            {
                return .versionMismatch(actual: versionInfo.version)
            }
            switch CoreReadinessHandshake.nextStep(
                probeSucceeded: versionInfo != nil,
                elapsed: Date().timeIntervalSince(startedAt),
                cancelled: Task.isCancelled,
                timeout: timeout)
            {
            case .ready:
                return .ready
            case .interrupted:
                return .interrupted
            case .timedOut:
                return .timedOut
            case let .retry(after):
                try? await Task.sleep(for: .seconds(after))
            }
        }
    }

    /// 稳定版三段仅允许前导 `v` 差异（显式剥离单个 `v` 后按三段整数比较，其余形态不可比，
    /// M1：实测 /version 稳定版返回 `v1.19.34`、Alpha 返回 `alpha-<hash>`）；
    /// Alpha 比完整标识。
    static func matchesExpectedCoreVersion(running: String, expected: String) -> Bool {
        let trimmed = running.trimmingCharacters(in: .whitespacesAndNewlines)
        if expected.hasPrefix("alpha-") {
            return trimmed == expected
        }
        guard let expectedTriple = Self.coreVersionTriple(expected),
              let runningTriple = Self.coreVersionTriple(trimmed)
        else { return false }
        return expectedTriple == runningTriple
    }

    /// 剥离单个前导 `v` 后解析三段整数；多余前缀、后缀或段数不符均不可比。
    private static func coreVersionTriple(_ raw: String) -> (Int, Int, Int)? {
        var text = raw
        if text.hasPrefix("v") {
            text = String(text.dropFirst())
        }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let major = Int(parts[0]), let minor = Int(parts[1]), let patch = Int(parts[2])
        else { return nil }
        return (major, minor, patch)
    }

    /// 件G 复用：当前设置叠加待恢复功能快照（TUN 恢复意愿），供崩溃自启路径合成 overlay。
    func overlayApplyingPendingCoreFeatureRecovery(_ overlay: EditableSettingsSnapshot)
        -> EditableSettingsSnapshot
    {
        guard let recovery = self.pendingCoreFeatureRecoveryState, recovery.tunEnabled else { return overlay }
        return overlay.withTunEnabled(true)
    }

    private func currentCoreFeatureRecoverySnapshot() -> CoreFeatureRecoveryState {
        self.mergeCoreFeatureRecoveryStates(
            CoreFeatureRecoveryState(
                systemProxyEnabled: self.isSystemProxyEnabled,
                tunEnabled: self.isTunEnabled),
            self.pendingCoreFeatureRecoveryState)
    }

    private func mergeCoreFeatureRecoveryStates(
        _ first: CoreFeatureRecoveryState?,
        _ second: CoreFeatureRecoveryState?) -> CoreFeatureRecoveryState
    {
        CoreFeatureRecoveryState(
            systemProxyEnabled: (first?.systemProxyEnabled ?? false) || (second?.systemProxyEnabled ?? false),
            tunEnabled: (first?.tunEnabled ?? false) || (second?.tunEnabled ?? false))
    }

    private func prepareCoreFeatureRecoveryBeforeCoreTransition(
        fallbackRecovery: CoreFeatureRecoveryState,
        transitionKind: CoreTransitionKind,
        disableRuntimeTunBeforeStop: Bool) async
    {
        let runtimeRunningBeforeTransition = self.isRuntimeRunning
        let capturedRecovery = CoreFeatureRecoveryState(
            systemProxyEnabled: runtimeRunningBeforeTransition && self.isSystemProxyEnabled,
            tunEnabled: runtimeRunningBeforeTransition && self.isTunEnabled)

        let baseRecovery: CoreFeatureRecoveryState = if capturedRecovery.shouldRecoverAnyFeature {
            capturedRecovery
        } else {
            fallbackRecovery
        }

        let recovery = self.mergeCoreFeatureRecoveryStates(baseRecovery, self.pendingCoreFeatureRecoveryState)
        self.pendingCoreFeatureRecoveryState = recovery.shouldRecoverAnyFeature ? recovery : nil

        if runtimeRunningBeforeTransition, recovery.tunEnabled {
            if transitionKind == .stop, disableRuntimeTunBeforeStop {
                do {
                    try await self.applyTunRuntimeChange(enabled: false)
                } catch {
                    self.appendLog(
                        level: "error",
                        message: self.tr("log.tun.toggle_failed", self.tunErrorMessage(error)))
                }
            }
            self.isTunEnabled = false
            self.appendLog(level: "info", message: self.tr("log.tun.toggled", self.tr("log.tun.disabled")))
        }

        guard self.isSystemProxyEnabled else { return }
        self.isProxySyncing = true
        defer { self.isProxySyncing = false }

        // 仅清除仍是本库目标的系统代理（按服务粒度）：任一服务与登记目标一致即
        // 清，无任何匹配（他方代理）或无登记目标时跳过——Helper 有备份时按服务
        // 比对、只还原与登记目标一致的服务（PAC／VPN／他方代理不动），无备份时
        // 清除全部已启用服务的代理；无登记的清理由退出路径靠开启意愿
        // （hasSystemProxyOpenIntent）把关发起。
        guard let expectedTarget = self.systemProxyExpectedTarget else {
            self.appendLog(
                level: "info",
                message: self.tr("log.system_proxy.stop_clear_skipped_unregistered"))
            return
        }
        let cleanupMatch = self.systemProxyCleanupMatch(target: expectedTarget)
        guard cleanupMatch != .none else {
            self.appendLog(level: "info", message: self.tr("log.system_proxy.stop_clear_skipped"))
            return
        }
        if case .partial = cleanupMatch {
            // 部分服务仍是本库条目、其余被外部改动：Helper 有备份时只还原本库
            // 条目的服务、其余不动。
            self.appendLog(level: "info", message: self.tr("log.system_proxy.stop_clear_partial"))
        }

        do {
            try await self.applySystemProxy(enabled: false, host: self.controllerHost(), ports: .disabled)
            self.isSystemProxyEnabled = false
            self.systemProxyActiveDisplay = nil
            self.clearSystemProxyOpenFailureHint()
            self.appendLog(
                level: "info",
                message: self.tr("log.system_proxy.toggled", self.tr("log.system_proxy.disabled")))
        } catch {
            self.appendLog(
                level: "error",
                message: self.tr("log.system_proxy.toggle_failed", self.systemProxyErrorMessage(error)))
            await self.refreshSystemProxyHelperStatus()
            await self.refreshSystemProxyStatus()
        }
    }

    @discardableResult
    func seedCoreFeatureRecoveryFromPersistedQuitState() -> Bool {
        let wasSystemProxyEnabled = defaults.bool(forKey: systemProxyEnabledOnQuitKey)
        defaults.removeObject(forKey: systemProxyEnabledOnQuitKey)
        if wasSystemProxyEnabled, pendingCoreFeatureRecoveryState == nil {
            pendingCoreFeatureRecoveryState = CoreFeatureRecoveryState(
                systemProxyEnabled: true,
                tunEnabled: false)
        }
        return wasSystemProxyEnabled
    }

    func restoreCoreFeaturesAfterStartupIfNeeded() async {
        guard let recovery = self.pendingCoreFeatureRecoveryState else { return }
        guard recovery.shouldRecoverAnyFeature else {
            self.pendingCoreFeatureRecoveryState = nil
            return
        }
        guard self.isRuntimeRunning else { return }

        if self.networkReachabilityStatus == .offline {
            return
        }

        var remainingSystemProxyRecovery = recovery.systemProxyEnabled
        var remainingTunRecovery = recovery.tunEnabled

        if recovery.tunEnabled {
            var tunRestored = false
            do {
                let runtimeConfig = try await self.fetchRuntimeConfigSnapshot()
                if runtimeConfig.tunEnabled != true {
                    try await self.patchTunConfig(enable: true)
                    try await self.verifyTunRuntimeState(expectedEnabled: true)
                    tunRestored = true
                } else if self.isTunEnabled {
                    tunRestored = true
                }
            } catch {
                self.appendLog(
                    level: "error",
                    message: self.tr("log.tun.toggle_failed", self.tunErrorMessage(error)))
            }

            if tunRestored {
                self.isTunEnabled = true
                self.persistEditableSettingsSnapshot()
                remainingTunRecovery = false
                self.appendLog(level: "info", message: self.tr("log.tun.toggled", self.tr("log.tun.enabled")))
            }
        }

        if recovery.systemProxyEnabled {
            self.isProxySyncing = true
            defer { self.isProxySyncing = false }

            do {
                let stamp = try SystemProxyWriteStamp(
                    client: self.clientOrThrow(), controller: self.controller)
                let target = try await self.resolveSystemProxyTargetFromRuntimeConfig()
                let isAlreadyConfigured = try await self.isSystemProxyConfigured(
                    host: target.host,
                    ports: target.ports)
                if isAlreadyConfigured {
                    // 所有权认领（同启动一致性检查）：条目仍是本应用的，重启后
                    // 重新登记内存所有权，不写系统。
                    self.managedSystemProxy = (host: target.host, ports: target.ports)
                    self.rememberSystemProxyTarget(host: target.host, ports: target.ports)
                    self.systemProxyActiveDisplay = self.buildSystemProxyDisplayString(
                        host: target.host,
                        ports: target.ports)
                } else if try await self.readSystemProxyEnabledState() {
                    // 系统已有他方代理（用户手动设置的第三方代理）：跳过恢复写入，
                    // 不覆盖用户自己的设置；观察态按系统实际（有代理生效）置为开启，
                    // 显示不写本库目标（交由状态刷新按系统实际更正）。
                    self.appendLog(
                        level: "info",
                        message: self.tr("log.system_proxy.restore_skipped_conflict"))
                } else {
                    try await self.applySystemProxy(
                        enabled: true, host: target.host, ports: target.ports, stamp: stamp)
                    self.systemProxyActiveDisplay = self.buildSystemProxyDisplayString(
                        host: target.host,
                        ports: target.ports)
                }
                self.isSystemProxyEnabled = true
                self.clearSystemProxyOpenFailureHint()
                remainingSystemProxyRecovery = false
                self.markSystemProxyLaunchRestoreConsumed()
                self.appendLog(
                    level: "info",
                    message: self.tr("log.system_proxy.toggled", self.tr("log.system_proxy.enabled")))
            } catch {
                self.appendLog(
                    level: "error",
                    message: self.tr("log.system_proxy.toggle_failed", self.systemProxyErrorMessage(error)))
                self.updateSystemProxyOpenFailureHint(for: error)
                await self.refreshSystemProxyHelperStatus()
                await self.refreshSystemProxyStatus()
            }
        }

        let remaining = CoreFeatureRecoveryState(
            systemProxyEnabled: remainingSystemProxyRecovery,
            tunEnabled: remainingTunRecovery)
        self.pendingCoreFeatureRecoveryState = remaining.shouldRecoverAnyFeature ? remaining : nil
    }
}

import Foundation

@MainActor
extension AppViewModel {
    func configureManagedProcessCallbacks() {
        if let managedProcess = self.processManager as? MihomoProcessManager {
            managedProcess.onLog = { [weak self] line in
                Task { @MainActor in
                    guard self?.showsDashboard != true else { return }
                    self?.appendMihomoLog(level: "info", message: line)
                }
            }
            managedProcess.onTermination = { [weak self] report in
                Task { @MainActor in
                    // 件G：回调带退出进程身份与启动代次，MainActor 侧先核对再处理——
                    // 旧进程的延迟回调不得清空或改写新会话的状态。
                    self?.handleManagedCoreTermination(report)
                }
            }
        }
    }

    func resolveMihomoBinaryPathInBackground() async {
        guard let managedProcess = self.processManager as? MihomoProcessManager else {
            self.mihomoBinaryPath = self.processManager.detectedBinaryPath ?? "-"
            return
        }

        let resolved = await managedProcess.detectedBinaryPathAsync()
        self.mihomoBinaryPath = resolved ?? "-"
    }

    func bootstrapDirectoriesAndLogs() {
        do {
            try self.workingDirectoryManager.bootstrapDirectories()
            // 收紧已降级为不抛：失败与跳过的可见性由读回结果补记，不阻断启动。
            let restriction = self.workingDirectoryManager.restrictionOutcome()
            if !restriction.unrestrictedPaths.isEmpty {
                appendLog(
                    level: "error",
                    message: tr(
                        "log.working_directory.permissions_not_restricted",
                        restriction.unrestrictedPaths.joined(separator: ", ")))
            }
            if !restriction.skippedSymlinkPaths.isEmpty {
                appendLog(
                    level: "warning",
                    message: tr(
                        "log.working_directory.restriction_skipped_symlink",
                        restriction.skippedSymlinkPaths.joined(separator: ", ")))
            }
            ensureLogFileExists()
            seedBundledConfigIfNeeded()
        } catch {
            appendLog(level: "error", message: tr("log.working_dir_init_failed", error.localizedDescription))
        }
    }

    func start() {
        guard !self.didStart else { return }
        if self.remoteMachineStore.startupMode == nil {
            // Existing installations retain local startup, including unattended login launches.
            let hasLocalSetup = self.defaults.string(forKey: self.selectedConfigKey) != nil
                || self.defaults.string(forKey: self.lastSuccessfulConfigPathKey) != nil || self.autoStartCore
            self.remoteMachineStore.startupMode = hasLocalSetup ? .local : self.chooseStartupMode()
        }
        self.isRemoteOnly = self.remoteMachineStore.startupMode == .dashboard
        self.didStart = true
        if self.isRemoteOnly {
            self.activateRemoteDashboard(self.remoteMachineStore.dashboardMachine)
            return
        }
        self.startLocalSession()
    }

    func startLocalSession() {
        self.hasStartedLocalSession = true
        self.remoteMachineStore.resetActiveTarget()
        self.bootstrapDirectoriesAndLogs()
        self.performDeferredInitialization()
        self.startProxyGuardIfNeeded()
        self.startMemoryGuardIfNeeded()
    }

    private func performDeferredInitialization() {
        restoreSavedConfigDirectory()
        restoreLastSuccessfulConfigIfAvailable()
        self.remoteConfigSubscriptions = loadPersistedRemoteConfigSubscriptions()
        pruneRemoteConfigSubscriptionsIfNeeded()
        self.refreshRemoteConfigMenuStates()
        restartRemoteConfigBackgroundTasksIfNeeded()
        self.ssidStrategyRules = loadPersistedSSIDStrategyRules()
        self.pruneSSIDStrategyRulesIfNeeded()
        self.remoteMachineStore.resetActiveTarget()
        if let configPath = self.configService.selectedConfig?.path {
            _ = self.applyExternalControllerFromSelectedConfigFile(configPath: configPath)
        } else {
            self.refreshControllerUIURL()
        }
        if let persisted = loadPersistedEditableSettingsSnapshot() {
            applyEditableSettingsSnapshotToUI(persisted)
            self.preserveLocalSettingsOnNextSync = true
            self.pendingAppLaunchOverlaySettings = persisted
        }
        let persistedSystemProxyExceptions = loadPersistedSystemProxyExceptions() ?? Self.defaultSystemProxyExceptions
        self.replaceSystemProxyExceptionsDraft(with: persistedSystemProxyExceptions)
        self.lastSavedSystemProxyExceptions = self.normalizedSystemProxyExceptionValues(persistedSystemProxyExceptions)
        // 件M M1：装入所有权凭据（既有登记目标的迁移形态）。凭据损坏（数据存在
        // 但无法解码）按「归属无法确认」处理（M6），M3 对账时横幅提示且不自动
        // 清理系统代理。
        self.loadSystemProxyOwnershipFromPersistence()

        self.startupRefreshTask = Task { [weak self] in
            guard let self else { return }
            let quitStateWasEnabled = self.seedCoreFeatureRecoveryFromPersistedQuitState()
            // 件M M3：启动对账（凭据仍在＝上个会话未完成清理——崩溃、强退或退出
            // 清理未确认）。
            await self.reconcileSystemProxyOwnershipOnLaunch()
            self.evaluateSystemProxyLaunchRestore(
                autoEnableOnLaunch: self.autoEnableSystemProxyOnLaunch,
                quitStateWasEnabled: quitStateWasEnabled)
            // v1.5 件B B4：目录补位（resolveMihomoBinaryPathInBackground 会复制/解压包内
            // 内核）之前先按两侧文件与活进程对账未提交的事务。
            await self.reconcilePendingCoreUpgradeTransactionIfNeeded()
            await self.refreshManagedCoreAvailability()
            await self.resolveMihomoBinaryPathInBackground()
            await self.refreshFromAPI(includeSlowCalls: true)
            await self.applyPendingAppLaunchSettingsOverlayIfNeeded()
            if self.hasSystemProxyOpenIntent {
                await self.refreshSystemProxyHelperStatus()
                await self.refreshSystemProxyStatus()
                await self.ensureSystemProxyConsistencyOnFirstLaunchIfNeeded()
            } else {
                self.resetSystemProxyObservedState()
                self.didCheckSystemProxyConsistencyOnLaunch = true
            }
        }

        self.startConfigDirectoryMonitoringIfNeeded()
        self.startRuleOverrideMonitoringIfNeeded()
        // v1.5 件C：内核目录变化（手工放入／替换）后刷新识别结果。
        self.startCoreDirectoryMonitoring()
        if self.autoStartCore, !self.shouldDeferAutoStartForMissingManagedCore() {
            self.autoStartTask = Task { [weak self] in
                // v1.5 件B B4：自动启动之前先对账（未提交优先恢复旧状态；无法判定时
                // 对账会置 didAttemptAutoStart 阻断自动动作）。
                await self?.reconcilePendingCoreUpgradeTransactionIfNeeded()
                await self?.attemptAutoStartIfNeeded()
            }
        }

        self.refreshSSIDStrategyState(requestAuthorizationIfNeeded: self.ssidStrategyEnabled)
        self.updateNetworkReachabilityMonitoringState()
        self.refreshMenuBarDisplaySnapshotIfNeeded()
    }
}

extension AppViewModel {
    static func resolveBundledMihomoCoreFlag() -> Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ClashBarBundlesMihomoCore") else {
            return true
        }

        if let number = value as? NSNumber {
            return number.boolValue
        }
        if let string = value as? String {
            return NSString(string: string).boolValue
        }
        return true
    }

    func hasInstalledManagedMihomoCore() -> Bool {
        FileManager.default.fileExists(atPath: workingDirectoryManager.managedMihomoBinaryURL.path)
    }

    func shouldDeferAutoStartForMissingManagedCore() -> Bool {
        !bundlesMihomoCore && !self.hasInstalledManagedMihomoCore()
    }

    func coreErrorMessage(_ error: Error) -> String {
        if let binaryResolutionError = error as? MihomoBinaryResolutionError {
            switch binaryResolutionError {
            case let .binaryNotFound(expectedDirectory):
                return tr("app.core.error.binary_not_found", expectedDirectory)
            }
        }

        if let controllerError = error as? LocalControllerError {
            switch controllerError {
            case .invalidAddress:
                return tr("app.core.error.controller_invalid")
            case .unavailablePort:
                return tr("app.core.error.controller_occupied")
            case .stopFailed:
                return tr("app.remote.local_stop_failed")
            case let .probeFailed(code):
                return tr("app.core.error.controller_probe_failed", String(cString: strerror(code)))
            }
        }
        return error.localizedDescription
    }
}

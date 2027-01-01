import Foundation

@MainActor
extension AppViewModel {
    /// v1.5 件B：本地目标走本地事务（下载校验 → 原子交换 → 验收 → 失败回滚）；
    /// 远程目标（含纯远程）保留原 POST /upgrade 调用、响应解析、设置恢复与错误提示。
    func upgradeCore() async {
        guard !self.isCoreUpgradeInFlight else { return }

        if !self.isRemoteTarget, !self.showsDashboard {
            await self.upgradeLocalCore(trigger: .userInitiated)
            return
        }

        self.coreUpgradeFeedbackClearTask?.cancel()
        self.coreUpgradeFeedbackClearTask = nil
        self.coreUpgradeState = .running
        // v1.4.0 件B B6：升级期间作废旧代际轮询结果，防旧状态覆盖升级过程。
        self.settingsUpdateGeneration += 1
        let settingsOverlay = self.currentEditableSettingsSnapshot()
        let previousVersion = self.version.trimmed
        let preservedTunStack = self.isRemoteTarget ? self.tunStack : nil

        do {
            self.preserveLocalSettingsOnNextSync = true
            let response: CoreUpgradeResponse = try await self.clientOrThrow().request(.upgradeCore)
            let nextState = self.coreUpgradeState(from: response)
            if case .succeeded = nextState {
                self.applyCoreUpgradeState(
                    nextState,
                    settingsOverlay: settingsOverlay,
                    previousVersion: previousVersion,
                    tunStack: preservedTunStack)
            } else {
                self.preserveLocalSettingsOnNextSync = false
                self.applyCoreUpgradeState(nextState)
            }
        } catch {
            self.preserveLocalSettingsOnNextSync = false
            self.statusItemBanner = StatusItemBanner(
                symbolName: "exclamationmark.triangle.fill",
                title: self.tr("log.core_upgrade.failed"),
                primaryDetail: self.coreErrorMessage(error),
                secondaryDetail: nil)
            self.applyCoreUpgradeState(self.coreUpgradeState(from: error))
        }
        // T01/件C：升级收尾（.running 中间态已结束＝写锁释放）后重算被拦下的重载待办。
        await self.flushPendingConfigReloadIfNeeded()
    }

    func upgradeGeo() async {
        guard !self.isGeoUpdateInFlight else { return }

        self.geoUpdateFeedbackClearTask?.cancel()
        self.geoUpdateFeedbackClearTask = nil
        self.geoUpdateState = .updating
        let settingsOverlay = self.currentEditableSettingsSnapshot()
        let preservedTunStack = self.isRemoteTarget ? self.tunStack : nil

        do {
            self.preserveLocalSettingsOnNextSync = true
            try await self.clientOrThrow().requestNoResponse(.upgradeGeo)
            await self.restoreSettingsOverlayAfterMaintenance(
                settingsOverlay,
                syncingKey: "geo-upgrade-overlay",
                tunStack: preservedTunStack)
            self.applyGeoUpdateState(.succeeded)
        } catch {
            self.preserveLocalSettingsOnNextSync = false
            self.applyGeoUpdateState(.failed(message: self.geoUpdateFailureMessage(from: error)))
        }
    }

    func flushFakeIPCache() async {
        await runNoResponseAction(tr("log.action_name.flush_fakeip_cache")) {
            try await self.clientOrThrow().requestNoResponse(.flushFakeIPCache)
        }
    }

    /// v1.5 件K：升级内核内置面板界面（POST /upgrade/ui），结果以日志与按钮状态反馈。
    func upgradeDashboardUI() async {
        guard !self.isDashboardUIUpgradeInFlight else { return }

        self.dashboardUIUpgradeFeedbackClearTask?.cancel()
        self.dashboardUIUpgradeFeedbackClearTask = nil
        self.dashboardUIUpgradeState = .running
        do {
            try await self.clientOrThrow().requestNoResponse(.upgradeUI)
            self.applyDashboardUIUpgradeState(.succeeded)
        } catch {
            self.applyDashboardUIUpgradeState(.failed(message: self.coreErrorMessage(error)))
        }
    }

    var isDashboardUIUpgradeInFlight: Bool {
        if case .running = self.dashboardUIUpgradeState {
            return true
        }
        return false
    }

    private func applyDashboardUIUpgradeState(_ state: DashboardUIUpgradeState) {
        self.dashboardUIUpgradeState = state

        switch state {
        case .idle, .running:
            return
        case .succeeded:
            self.appendLog(level: "info", message: tr("log.dashboard_ui_upgrade.updated"))
        case let .failed(message):
            self.appendLog(level: "error", message: tr("log.dashboard_ui_upgrade.failed", message))
        }

        self.scheduleDashboardUIUpgradeFeedbackAutoClear()
    }

    private func scheduleDashboardUIUpgradeFeedbackAutoClear() {
        self.dashboardUIUpgradeFeedbackClearTask?.cancel()
        self.dashboardUIUpgradeFeedbackClearTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 4_000_000_000)
            } catch {
                return
            }

            guard let self, !self.isDashboardUIUpgradeInFlight else { return }
            self.dashboardUIUpgradeState = .idle
        }
    }

    func flushDNSCache() async {
        await runNoResponseAction(tr("log.action_name.flush_dns_cache")) {
            try await self.clientOrThrow().requestNoResponse(.flushDNSCache)
        }
    }

    /// v1.5 件C：覆盖本地写事务全部中间态（含远程 running）；查询提示（checking）与
    /// 终态不占写锁；恢复失败态也不算在途（提示保留，不被定时器抹去）。
    var isCoreUpgradeInFlight: Bool {
        if self.coreTransactionWriteLockHeld {
            return true
        }
        switch self.coreUpgradeState {
        case .running, .downloading, .verifying, .installing, .restoring, .rollingBack:
            return true
        case .idle, .checking, .succeeded, .alreadyLatest, .cancelled, .failed, .rolledBack, .recoveryFailed:
            return false
        }
    }

    var isGeoUpdateInFlight: Bool {
        if case .updating = self.geoUpdateState {
            return true
        }
        return false
    }

    private func applyCoreUpgradeState(
        _ state: CoreUpgradeState,
        settingsOverlay: EditableSettingsSnapshot? = nil,
        previousVersion: String? = nil,
        tunStack: String? = nil)
    {
        self.coreUpgradeState = state

        switch state {
        case .idle, .running, .checking, .downloading, .verifying, .installing, .restoring, .rollingBack:
            return
        case .succeeded:
            self.appendLog(level: "info", message: tr("log.core_upgrade.updated"))
            Task { [weak self] in
                await self?.restoreCoreStateAfterUpgradeIfPossible(
                    settingsOverlay: settingsOverlay,
                    previousVersion: previousVersion,
                    tunStack: tunStack)
            }
        case let .alreadyLatest(version):
            if let version, !version.isEmpty {
                self.version = AppSemanticVersion.normalizedDisplayVersion(from: version)
                self.appendLog(level: "info", message: tr("log.core_upgrade.latest_version", self.version))
            } else {
                self.appendLog(level: "info", message: tr("log.core_upgrade.latest"))
            }
        case let .cancelled(message):
            if let message, !message.isEmpty {
                self.appendLog(level: "info", message: tr("log.core_upgrade.cancelled_with_reason", message))
            }
        case .rolledBack, .recoveryFailed:
            // 本地事务路径已各自记日志与横幅；此处不再重复。
            return
        case let .failed(message):
            self.appendLog(level: "error", message: tr("log.core_upgrade.failed", message))
        }

        self.scheduleCoreUpgradeFeedbackAutoClear()
    }

    private func applyGeoUpdateState(_ state: GeoUpdateState) {
        self.geoUpdateState = state

        switch state {
        case .idle, .updating:
            return
        case .succeeded:
            self.appendLog(level: "info", message: tr("log.geo_update.updated"))
        case let .failed(message):
            self.appendLog(level: "error", message: tr("log.geo_update.failed", message))
        }

        self.scheduleGeoUpdateFeedbackAutoClear()
    }

    /// 终态反馈定时清除（4 秒）。恢复失败态保留提示与恢复位置，不自动抹去（件C）。
    func scheduleCoreUpgradeFeedbackAutoClear() {
        self.coreUpgradeFeedbackClearTask?.cancel()
        self.coreUpgradeFeedbackClearTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 4_000_000_000)
            } catch {
                return
            }

            guard let self, !self.isCoreUpgradeInFlight else { return }
            if case .recoveryFailed = self.coreUpgradeState { return }
            self.coreUpgradeState = .idle
        }
    }

    private func scheduleGeoUpdateFeedbackAutoClear() {
        self.geoUpdateFeedbackClearTask?.cancel()
        self.geoUpdateFeedbackClearTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 4_000_000_000)
            } catch {
                return
            }

            guard let self, !self.isGeoUpdateInFlight else { return }
            self.geoUpdateState = .idle
        }
    }

    private func restoreCoreStateAfterUpgradeIfPossible(
        settingsOverlay: EditableSettingsSnapshot?,
        previousVersion: String?,
        tunStack: String?) async
    {
        let normalizedPreviousVersion = previousVersion?.trimmedNonEmpty
        var sawRestart = false

        do {
            try await Task.sleep(nanoseconds: 750_000_000)
        } catch {
            self.preserveLocalSettingsOnNextSync = false
            return
        }

        for attempt in 0..<20 {
            guard !Task.isCancelled else {
                self.preserveLocalSettingsOnNextSync = false
                return
            }

            do {
                let versionInfo: VersionInfo = try await self.clientOrThrow().request(.version)
                guard !Task.isCancelled else {
                    self.preserveLocalSettingsOnNextSync = false
                    return
                }
                let fetchedVersion = versionInfo.version.trimmed
                self.version = versionInfo.version

                let versionChanged = normalizedPreviousVersion != nil && fetchedVersion != normalizedPreviousVersion
                if versionChanged || sawRestart || attempt >= 3 {
                    break
                }
            } catch {
                sawRestart = true
            }

            do {
                try await Task.sleep(nanoseconds: 400_000_000)
            } catch {
                self.preserveLocalSettingsOnNextSync = false
                return
            }
        }

        guard !Task.isCancelled else {
            self.preserveLocalSettingsOnNextSync = false
            return
        }

        if let settingsOverlay {
            self.preserveLocalSettingsOnNextSync = true
            await self.restoreSettingsOverlayAfterMaintenance(
                settingsOverlay,
                syncingKey: "core-upgrade-overlay",
                tunStack: tunStack,
                deferIfUnreachable: true)
        } else {
            self.preserveLocalSettingsOnNextSync = false
        }

        await self.refreshProxyGroups()
    }

    private func restoreSettingsOverlayAfterMaintenance(
        _ overlay: EditableSettingsSnapshot,
        syncingKey: String,
        tunStack: String?,
        deferIfUnreachable: Bool = false) async
    {
        guard self.isRemoteTarget || self.isRuntimeRunning else {
            self.preserveLocalSettingsOnNextSync = false
            return
        }

        if let tunStack {
            guard let body = await self.editableSettingsOverlayBody(overlay, tunStack: tunStack) else {
                self.preserveLocalSettingsOnNextSync = false
                return
            }
            _ = await self.patchConfigBody(
                body,
                syncingKey: syncingKey,
                successMessage: "",
                syncSystemProxyPort: !self.isRemoteTarget)
            return
        }

        if deferIfUnreachable {
            await self.syncEditableSettingsOverlayForCoreBootstrap(overlay, syncingKey: syncingKey)
        } else {
            _ = await self.applyEditableSettingsOverlay(
                overlay,
                syncingKey: syncingKey,
                successMessage: "")
        }
    }

    private func coreUpgradeState(from response: CoreUpgradeResponse) -> CoreUpgradeState {
        if let status = response.status?.trimmedNonEmpty,
           status.caseInsensitiveCompare("ok") == .orderedSame
        {
            return .succeeded
        }

        if let message = response.message?.trimmedNonEmpty {
            return self.coreUpgradeState(fromMessage: message)
        }

        return .failed(message: tr("ui.common.unknown"))
    }

    private func coreUpgradeState(from error: Error) -> CoreUpgradeState {
        if let apiError = error as? APIError,
           case let .statusCode(_, responseBody) = apiError
        {
            if let data = responseBody.data(using: .utf8),
               let response = try? JSONDecoder().decode(CoreUpgradeResponse.self, from: data)
            {
                let state = self.coreUpgradeState(from: response)
                if case let .failed(message) = state, message == tr("ui.common.unknown") {
                    return self.coreUpgradeState(fromMessage: responseBody)
                }
                return state
            }

            return self.coreUpgradeState(fromMessage: responseBody)
        }

        return self.coreUpgradeState(fromMessage: error.localizedDescription)
    }

    private func geoUpdateFailureMessage(from error: Error) -> String {
        let raw: String = if let apiError = error as? APIError,
                             case let .statusCode(_, responseBody) = apiError
        {
            responseBody
        } else {
            error.localizedDescription
        }

        let trimmed = raw.trimmed
        return trimmed.isEmpty ? tr("ui.common.unknown") : trimmed
    }

    private func coreUpgradeState(fromMessage message: String) -> CoreUpgradeState {
        let trimmedMessage = message.trimmed
        guard !trimmedMessage.isEmpty else {
            return .failed(message: tr("ui.common.unknown"))
        }

        if self.isAlreadyLatestCoreUpgradeMessage(trimmedMessage) {
            return .alreadyLatest(version: self.latestVersion(in: trimmedMessage))
        }

        return .failed(message: trimmedMessage)
    }

    private func isAlreadyLatestCoreUpgradeMessage(_ message: String) -> Bool {
        message.range(
            of: "already using latest version",
            options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    private func latestVersion(in message: String) -> String? {
        let pattern = #"v?\d+(?:\.\d+)+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(message.startIndex..<message.endIndex, in: message)
        guard let match = regex.matches(in: message, range: range).last,
              let swiftRange = Range(match.range, in: message)
        else {
            return nil
        }

        let raw = String(message[swiftRange])
        return AppSemanticVersion.normalizedDisplayVersion(from: raw)
    }
}

extension AppViewModel {
    var currentAppVersionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        if let short, !short.isEmpty {
            return short
        }
        if let build, !build.isEmpty {
            return build
        }
        return "0.0.1"
    }

    var availableAppUpdate: AppReleaseInfo? {
        guard let latestAppReleaseInfo, !latestAppReleaseInfo.isDraft, !latestAppReleaseInfo.isPrerelease,
              AppSemanticVersion.isNewerRelease(
                  tagName: latestAppReleaseInfo.tagName,
                  than: self.currentAppVersionText)
        else {
            return nil
        }
        return latestAppReleaseInfo
    }

    var appReleaseIndexURL: URL? {
        URL(string: "https://github.com/believems/ClashBarX/releases")
    }

    /// 面板每次打开都会调到这里；GitHub 匿名 API 按出口 IP 限 60 次/小时（TUN 下与同节点
    /// 用户共享配额），不节流会被自己刷满吃到 403。成败均计入冷却，重启后首查不受限。
    private static let appReleaseCheckThrottle: TimeInterval = 6 * 60 * 60

    func refreshLatestAppRelease() async {
        guard !self.isLatestAppReleaseCheckInFlight else { return }

        if let lastCheck = self.lastAppReleaseCheckAt,
           Date().timeIntervalSince(lastCheck) < Self.appReleaseCheckThrottle
        {
            return
        }
        self.lastAppReleaseCheckAt = Date()

        self.isLatestAppReleaseCheckInFlight = true
        defer {
            self.isLatestAppReleaseCheckInFlight = false
        }

        do {
            let release = try await AppReleaseService.fetchLatestRelease(currentVersion: self.currentAppVersionText)
            guard !Task.isCancelled, self.latestAppReleaseInfo != release else { return }
            self.latestAppReleaseInfo = release
        } catch {
            guard !Task.isCancelled else { return }
            self.appendLog(level: "warning", message: self.tr("app.update_check.fetch_failed", "\(error)"))
        }
    }
}

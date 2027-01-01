import Foundation

@MainActor
extension AppViewModel {
    enum EditableCoreSetting: String, CaseIterable, Identifiable {
        case allowLan = "allow-lan"
        case ipv6
        case tcpConcurrent = "tcp-concurrent"
        case logLevel = "log-level"

        var id: String {
            self.rawValue
        }

        var configKey: String {
            self.rawValue
        }
    }

    private func boolStateKeyPath(for setting: EditableCoreSetting) -> ReferenceWritableKeyPath<AppViewModel, Bool>? {
        switch setting {
        case .allowLan:
            \.settingsAllowLan
        case .ipv6:
            \.settingsIPv6
        case .tcpConcurrent:
            \.settingsTCPConcurrent
        case .logLevel:
            nil
        }
    }

    private func stringStateKeyPath(for setting: EditableCoreSetting)
    -> ReferenceWritableKeyPath<AppViewModel, String>? {
        switch setting {
        case .logLevel:
            \.settingsLogLevel
        case .allowLan, .ipv6, .tcpConcurrent:
            nil
        }
    }

    func boolValue(for setting: EditableCoreSetting) -> Bool {
        if let config = self.remoteConfig {
            switch setting {
            case .allowLan: return config.allowLan ?? false
            case .ipv6: return config.ipv6 ?? false
            case .tcpConcurrent: return config.tcpConcurrent ?? false
            case .logLevel: break
            }
        }
        guard let keyPath = self.boolStateKeyPath(for: setting) else {
            assertionFailure("Setting \(setting.configKey) does not store a Bool")
            return false
        }
        return self[keyPath: keyPath]
    }

    func stringValue(for setting: EditableCoreSetting) -> String {
        if self.isRemoteTarget { return self.remoteConfig?.logLevel ?? ConfigLogLevel.info.rawValue }
        guard let keyPath = self.stringStateKeyPath(for: setting) else {
            assertionFailure("Setting \(setting.configKey) does not store a String")
            return ""
        }
        return self[keyPath: keyPath]
    }

    /// v1.5 件C 统一互斥（I1）：升级事务在途时设置 PATCH（含端口写入）提示后拒绝——
    /// 防止事务在切换后按开始时的设置快照重新应用、静默推翻用户编辑。
    func applyEditableCoreSetting(_ setting: EditableCoreSetting, to value: Bool) async {
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("app.settings.busy.action"))
            return
        }
        guard let keyPath = self.boolStateKeyPath(for: setting) else {
            assertionFailure("Setting \(setting.configKey) does not accept Bool updates")
            return
        }
        await self.applyBooleanSetting(keyPath, configKey: setting.configKey, value: value)
    }

    func applyEditableCoreSetting(_ setting: EditableCoreSetting, to value: String) async {
        guard !self.isCoreUpgradeInFlight else {
            self.noteCoreUpgradeInFlightRejection(tr("app.settings.busy.action"))
            return
        }
        guard self.stringStateKeyPath(for: setting) != nil else {
            assertionFailure("Setting \(setting.configKey) does not accept String updates")
            return
        }

        let normalized = value.trimmed
        if setting == .logLevel, ConfigLogLevel(rawValue: normalized) == nil {
            settingsErrorMessage = tr("app.settings.error.invalid_log_level", value)
            settingsSavedMessage = nil
            return
        }

        await self.patchSingleConfig(setting.configKey, value: .string(normalized))
    }

    /// v1.4.0 件D A9：远程端口编辑草稿（显示草稿值，未编辑时显示远程快照值）。
    func remotePortText(_ key: ProxyPortKey) -> String {
        if let draft = self.remotePortEdits[key] { return draft }
        guard let config = self.remoteConfig else { return "" }
        return key.value(in: config).map(String.init) ?? ""
    }

    func editRemotePort(_ key: ProxyPortKey, text: String) {
        guard self.isRemoteTarget, let config = self.remoteConfig else { return }
        self.settingsErrorMessage = nil
        self.remotePortEdits[key] = text == key.value(in: config).map(String.init) ? nil : text
        self.scheduleProxyPortsAutoSaveIfNeeded()
    }

    func applyProxyPorts(autoSaved: Bool = false) async {
        // v1.5 件C 统一互斥（I1）：升级事务在途时端口写入提示后拒绝（自动保存静默跳过）。
        guard !self.needsRemoteMachine, self.coreActionState != .stopping, !self.isCoreUpgradeInFlight else {
            if self.isCoreUpgradeInFlight, !autoSaved {
                self.noteCoreUpgradeInFlightRejection(tr("app.settings.busy.action"))
            }
            return
        }
        if autoSaved, !ProxyPortsDraft.isAutoSavable(self.proxyPortFields) {
            return
        }

        let fields: [SettingsPortField]
        if self.isRemoteTarget {
            guard !self.remotePortEdits.isEmpty else { return }
            fields = self.remotePortEdits.map { SettingsPortField(key: $0.key.rawValue, value: $0.value) }
        } else {
            fields = self.proxyPortFields
        }
        guard let body = self.validatedPortPatchBody(
            fields: fields,
            errorMessageKey: "app.settings.error.port_range",
            skipEmptyValues: false)
        else { return }

        let syncingKey = autoSaved ? "ports-auto" : "ports"
        let successMessage = autoSaved ? tr("app.settings.saved.ports_auto") : tr("app.settings.saved.ports")
        await self.patchConfigBody(body, syncingKey: syncingKey, successMessage: successMessage)
    }

    func scheduleProxyPortsAutoSaveIfNeeded() {
        guard !self.needsRemoteMachine, !suppressSettingsPersistence else { return }
        guard settingsSyncingKey == nil else {
            self.proxyPortsAutoSavePending = true
            return
        }

        self.proxyPortsAutoSavePending = false
        proxyPortsAutoSaveTask?.cancel()
        proxyPortsAutoSaveTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 750_000_000)
            } catch {
                return
            }

            guard let self else { return }
            if Task.isCancelled {
                return
            }
            self.proxyPortsAutoSaveTask = nil
            await self.applyProxyPorts(autoSaved: true)
        }
    }

    func cancelProxyPortsAutoSave() {
        self.cancelProxyPortsAutoSaveTask()
        self.proxyPortsAutoSavePending = false
    }

    func cancelProxyPortsAutoSaveTask() {
        proxyPortsAutoSaveTask?.cancel()
        proxyPortsAutoSaveTask = nil
    }

    func flushProxyPortsAutoSaveIfNeeded() {
        guard self.proxyPortsAutoSaveTask != nil || self.proxyPortsAutoSavePending else { return }
        self.cancelProxyPortsAutoSave()

        Task { [weak self] in
            guard let self else { return }
            await self.applyProxyPorts(autoSaved: true)
        }
    }

    func retryPendingProxyPortsAutoSaveIfNeeded() {
        guard self.proxyPortsAutoSavePending else { return }
        // Reconciliation writes the applied ports back into the UI, which can
        // re-trigger onChange. Only retry while the edited ports still differ
        // from the last applied snapshot, otherwise this would never settle.
        guard ProxyPortsDraft.differs(self.proxyPortFields, from: self.lastSyncedEditableSettings) else {
            self.proxyPortsAutoSavePending = false
            return
        }
        self.scheduleProxyPortsAutoSaveIfNeeded()
    }

    func syncEditableSettings(from config: ConfigSnapshot) {
        let incoming = EditableSettingsSnapshot(config: config)

        if preserveLocalSettingsOnNextSync {
            preserveLocalSettingsOnNextSync = false
            lastSyncedEditableSettings = incoming
            persistEditableSettingsSnapshot()
            return
        }

        guard let previous = lastSyncedEditableSettings else {
            self.applyEditableSettingsSnapshotToUI(incoming)
            lastSyncedEditableSettings = incoming
            persistEditableSettingsSnapshot()
            return
        }

        suppressSettingsPersistence = true
        self.syncEditableFields(
            from: previous,
            to: incoming,
            fields: [
                (\.settingsAllowLan, \.allowLan),
                (\.settingsIPv6, \.ipv6),
                (\.settingsTCPConcurrent, \.tcpConcurrent),
                (\.isTunEnabled, \.tunEnabled),
            ])

        self.syncEditableFields(
            from: previous,
            to: incoming,
            fields: [
                (\.settingsLogLevel, \.logLevel),
                (\.settingsPort, \.port),
                (\.settingsSocksPort, \.socksPort),
                (\.settingsMixedPort, \.mixedPort),
                (\.settingsRedirPort, \.redirPort),
                (\.settingsTProxyPort, \.tproxyPort),
            ])
        suppressSettingsPersistence = false

        lastSyncedEditableSettings = incoming
        persistEditableSettingsSnapshot()
    }

    func currentEditableSettingsSnapshot() -> EditableSettingsSnapshot {
        EditableSettingsSnapshot(
            mode: currentMode,
            allowLan: settingsAllowLan,
            ipv6: settingsIPv6,
            tcpConcurrent: settingsTCPConcurrent,
            tunEnabled: isTunEnabled,
            logLevel: settingsLogLevel,
            port: settingsPort,
            socksPort: settingsSocksPort,
            mixedPort: settingsMixedPort,
            redirPort: settingsRedirPort,
            tproxyPort: settingsTProxyPort)
    }

    func applyPendingConfigSwitchSettingsOverlayIfNeeded() async {
        guard let overlay = pendingConfigSwitchOverlaySettings else { return }
        pendingConfigSwitchOverlaySettings = nil
        _ = await self.applyEditableSettingsOverlay(
            overlay,
            syncingKey: "config-switch-overlay",
            successMessage: tr("app.settings.overlay_success"))
    }

    func applyPendingAppLaunchSettingsOverlayIfNeeded(syncSystemProxyPort: Bool = true) async {
        guard let overlay = pendingAppLaunchOverlaySettings, apiStatus == .healthy else { return }
        pendingAppLaunchOverlaySettings = nil
        _ = await self.applyEditableSettingsOverlay(
            overlay,
            syncingKey: "app-launch-overlay",
            successMessage: "",
            syncSystemProxyPort: syncSystemProxyPort)
    }

    func syncEditableSettingsOverlayForCoreBootstrap(
        _ overlay: EditableSettingsSnapshot,
        syncingKey: String) async
    {
        self.deferredEditableSettingsOverlay = (snapshot: overlay, syncingKey: syncingKey)

        if await self.applyDeferredEditableSettingsOverlayIfPossible() {
            self.deferredEditableSettingsOverlayTask?.cancel()
            self.deferredEditableSettingsOverlayTask = nil
            return
        }

        self.scheduleDeferredEditableSettingsOverlaySync()
    }

    func cancelDeferredEditableSettingsOverlaySync() {
        self.deferredEditableSettingsOverlayTask?.cancel()
        self.deferredEditableSettingsOverlayTask = nil
        self.deferredEditableSettingsOverlay = nil
    }

    @discardableResult
    func applyEditableSettingsOverlay(
        _ overlay: EditableSettingsSnapshot,
        syncingKey: String,
        successMessage: String,
        syncSystemProxyPort: Bool = true) async -> Bool
    {
        guard let body = await self.editableSettingsOverlayBody(overlay) else { return false }
        return await self.patchConfigBody(
            body,
            syncingKey: syncingKey,
            successMessage: successMessage,
            syncSystemProxyPort: syncSystemProxyPort)
    }

    func editableSettingsOverlayBody(
        _ overlay: EditableSettingsSnapshot,
        tunStack: String? = nil) async -> [String: ConfigPatchValue]?
    {
        let fallback = lastSyncedEditableSettings
        let resolvedLogLevel = overlay.logLevel.trimmed.isEmpty
            ? (fallback?.logLevel ?? ConfigLogLevel.info.rawValue)
            : overlay.logLevel

        guard ConfigLogLevel(rawValue: resolvedLogLevel) != nil else {
            settingsErrorMessage = tr("app.settings.error.overlay_invalid_log_level", resolvedLogLevel)
            settingsSavedMessage = nil
            return nil
        }

        let resolvedPortFields = [
            SettingsPortField(key: "port", value: overlay.port.trimmedNonEmpty ?? fallback?.port.trimmed ?? ""),
            SettingsPortField(
                key: "socks-port",
                value: overlay.socksPort.trimmedNonEmpty ?? fallback?.socksPort.trimmed ?? ""),
            SettingsPortField(
                key: "mixed-port",
                value: overlay.mixedPort.trimmedNonEmpty ?? fallback?.mixedPort.trimmed ?? ""),
            SettingsPortField(
                key: "redir-port",
                value: overlay.redirPort.trimmedNonEmpty ?? fallback?.redirPort.trimmed ?? ""),
            SettingsPortField(
                key: "tproxy-port",
                value: overlay.tproxyPort.trimmedNonEmpty ?? fallback?.tproxyPort.trimmed ?? ""),
        ]
        guard let portBody = validatedPortPatchBody(
            fields: resolvedPortFields,
            errorMessageKey: "app.settings.error.overlay_port_range",
            skipEmptyValues: true)
        else { return nil }

        var body: [String: ConfigPatchValue] = [
            "mode": .string(overlay.mode.rawValue),
            "allow-lan": .bool(overlay.allowLan),
            "ipv6": .bool(overlay.ipv6),
            "tcp-concurrent": .bool(overlay.tcpConcurrent),
            "log-level": .string(resolvedLogLevel),
        ]
        var tunBody = await self.tunOverlayPatchBody(enabled: overlay.tunEnabled)
        if let tunStack {
            tunBody["stack"] = .string(tunStack)
        }
        body["tun"] = .object(tunBody)
        for (key, value) in portBody {
            body[key] = value
        }

        return body
    }
}

extension EditableSettingsSnapshot {
    /// Subscription files still control ports and log level on hot reload.
    var coreSettingsPatch: [String: ConfigPatchValue] {
        [
            "mode": .string(self.mode.rawValue),
            "allow-lan": .bool(self.allowLan),
            "ipv6": .bool(self.ipv6),
            "tcp-concurrent": .bool(self.tcpConcurrent),
        ]
    }
}

@MainActor
extension AppViewModel {
    func restoreCoreSettingsAfterUpdate(_ snapshot: EditableSettingsSnapshot, target: MachineTarget) async throws {
        var body = snapshot.coreSettingsPatch
        let tun = await self.tunOverlayPatchBody(enabled: snapshot.tunEnabled)
        body["tun"] = .object(tun)
        try Task.checkCancellation()
        guard target == self.remoteMachineStore.activeTarget,
              self.canUseController else { throw APIError.invalidResponse }
        let client = try self.clientOrThrow()
        for attempt in 0..<2 {
            try await client.requestNoResponse(.patchConfigs(body: body.mapValues(\.jsonValue)))
            let config: ConfigSnapshot = try await client.request(.getConfigs)
            try Task.checkCancellation()
            guard client === self.apiClient, target == self.remoteMachineStore.activeTarget, self.canUseController
            else { throw APIError.invalidResponse }
            if self.normalizeMode(config.mode) == snapshot.mode,
               config.allowLan == snapshot.allowLan,
               config.ipv6 == snapshot.ipv6,
               config.tcpConcurrent == snapshot.tcpConcurrent,
               (config.tunEnabled ?? false) == snapshot.tunEnabled
            {
                self.applyRuntimeConfigSnapshot(config)
                break
            }
            guard attempt == 0 else {
                throw NSError(domain: "ClashBar.Settings", code: 409, userInfo: [
                    NSLocalizedDescriptionKey: self.tr("app.settings.error.restore_mismatch"),
                ])
            }
            try await Task.sleep(for: .milliseconds(300))
            guard client === self.apiClient, self.canUseController else { throw APIError.invalidResponse }
        }
        self.currentMode = snapshot.mode
        self.settingsAllowLan = snapshot.allowLan
        self.settingsIPv6 = snapshot.ipv6
        self.settingsTCPConcurrent = snapshot.tcpConcurrent
        self.isTunEnabled = snapshot.tunEnabled
        self.persistEditableSettingsSnapshot()
    }
}

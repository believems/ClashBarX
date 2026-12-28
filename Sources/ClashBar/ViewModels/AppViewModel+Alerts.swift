import AppKit

@MainActor
extension AppViewModel {
    func prepareModalWindowPresentation() {
        NSApp.activate(ignoringOtherApps: true)
    }

    func configureModalWindow(_ window: NSWindow) {
        window.level = .statusBar
        window.collectionBehavior.insert(.moveToActiveSpace)
    }

    @discardableResult
    func runModalAlert(
        style: NSAlert.Style,
        message: String,
        informative: String,
        buttons: [String],
        configure: ((NSAlert) -> Void)? = nil) -> NSApplication.ModalResponse
    {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = message
        alert.informativeText = informative
        for title in buttons {
            alert.addButton(withTitle: title)
        }
        configure?(alert)
        self.prepareModalWindowPresentation()
        self.configureModalWindow(alert.window)
        return alert.runModal()
    }
}

@MainActor
extension AppViewModel {
    /// 失败/引导类弹窗 fire-and-forget：弹窗跑独立 Task（modal loop 仍会调度 main queue），
    /// async 调用链立即返回并释放状态锁。v1.4.0 重启失败弹窗曾同步 runModal 持
    /// coreActionState 锁等用户点击，alert 被面板遮挡时 MainActor 永久卡死
    /// （sample 实锤卡 NSAlert runModal；按钮全灰、无法停止/重启/退出，客户「崩溃」即此）。
    private func presentAlertOffCriticalPath(
        style: NSAlert.Style,
        message: String,
        informative: String,
        buttons: [String],
        configure: ((NSAlert) -> Void)? = nil,
        onDismiss: ((NSApplication.ModalResponse) -> Void)? = nil)
    {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = message
        alert.informativeText = informative
        for title in buttons {
            alert.addButton(withTitle: title)
        }
        configure?(alert)
        self.prepareModalWindowPresentation()
        self.configureModalWindow(alert.window)
        Task { @MainActor in
            let response = alert.runModal()
            onDismiss?(response)
        }
    }

    func presentCoreFailureAlert(
        title: String,
        message: String,
        dedupeKey: String,
        style: NSAlert.Style = .warning)
    {
        let now = Date()
        if self.lastCoreFailureAlertKey == dedupeKey,
           let lastAt = self.lastCoreFailureAlertAt,
           now.timeIntervalSince(lastAt) < self.coreFailureAlertThrottleInterval
        {
            return
        }

        self.lastCoreFailureAlertKey = dedupeKey
        self.lastCoreFailureAlertAt = now

        self.presentAlertOffCriticalPath(
            style: style,
            message: title,
            informative: message,
            buttons: [tr("ui.action.ok")])
    }

    func presentConfigValidationFailedAlert(fileName: String, details: String) {
        let trimmedDetails = details.trimmingCharacters(in: .whitespacesAndNewlines)

        var informativeParts = [tr("app.config.validation_failed.message", fileName)]
        if Self.validationFailureLooksGeoRelated(trimmedDetails) {
            informativeParts.append(tr("app.config.validation_failed.hint.geo"))
        }
        informativeParts.append(tr("app.config.validation_failed.hint.common"))

        self.presentAlertOffCriticalPath(
            style: .critical,
            message: tr("app.config.validation_failed.title"),
            informative: informativeParts.joined(separator: "\n\n"),
            buttons: [tr("ui.action.ok"), tr("ui.action.copy_details")])
        { alert in
            alert.setScrollableDetails(trimmedDetails.isEmpty ? self.tr("ui.common.unknown") : trimmedDetails)
        } onDismiss: { response in
            if response == .alertSecondButtonReturn {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(trimmedDetails, forType: .string)
            }
        }
    }

    private static func validationFailureLooksGeoRelated(_ details: String) -> Bool {
        let lower = details.lowercased()
        let needles = [
            "geoip", "geosite", "mmdb", "geox-url", "geodata",
            "country.mmdb", "geosite.dat", "geoip.dat", ".metadb", "geolite", "asn",
        ]
        return needles.contains { lower.contains($0) }
    }

    func presentInitialNoCoreSetupGuideIfNeeded() {
        guard self.shouldPresentInitialNoCoreSetupGuide(), !didPresentInitialNoCoreSetupGuide else { return }

        didPresentInitialNoCoreSetupGuide = true
        defaults.set(true, forKey: initialNoCoreSetupGuideShownKey)

        self.presentAlertOffCriticalPath(
            style: .informational,
            message: tr("app.core.setup_required.title"),
            informative: tr("app.core.setup_required.message", workingDirectoryManager.coreDirectoryURL.path),
            buttons: [tr("ui.action.open_core_directory"), tr("ui.action.ok")],
            onDismiss: { response in
                if response == .alertFirstButtonReturn {
                    self.showCoreDirectoryInFinder()
                }
            })
    }

    func shouldPresentInitialNoCoreSetupGuide() -> Bool {
        guard !self.isRemoteOnly, self.shouldDeferAutoStartForMissingManagedCore(),
              !defaults.bool(forKey: initialNoCoreSetupGuideShownKey) else { return false }
        return true
    }

    /// v1.4.0 件D A1/A7（上游 4e8d41bb 移植）。
    func confirmSwitchToRemoteMode() -> Bool {
        self.runModalAlert(
            style: .warning,
            message: self.tr("ui.remote.confirm_switch"),
            informative: self.tr("ui.remote.switch_warning"),
            buttons: [self.tr("ui.action.cancel"), self.tr("ui.remote.switch")]) == .alertSecondButtonReturn
    }

    func chooseStartupMode() -> StartupMode {
        let choice = self.runModalAlert(
            style: .informational,
            message: self.tr("ui.startup.title"),
            informative: self.tr("ui.startup.description"),
            buttons: [self.tr(StartupMode.local.titleKey), self.tr(StartupMode.dashboard.titleKey)])
        return choice == .alertSecondButtonReturn ? .dashboard : .local
    }
}

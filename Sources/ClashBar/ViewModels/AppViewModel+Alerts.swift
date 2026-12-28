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

/// 非模态弹窗呈现器：彻底不跑 runModal。runModal（即便包在 Task 里）会起 app-modal
/// 嵌套循环占住主线程事件分发，吞掉面板/其他窗口的点击与关闭（sample 三轮实锤主线程
/// 卡 `-[NSAlert runModal]`，BOSS「界面又卡住」即此）。这里直接 orderFront 独立窗口，
/// 按钮接 target/action 自行关闭并回传 ModalResponse，主线程事件循环全程自由。
@MainActor
private final class NonModalAlertPresenter: NSObject {
    private let alert: NSAlert
    private let onDismiss: ((NSApplication.ModalResponse) -> Void)?
    var onFinished: (() -> Void)?

    init(alert: NSAlert, onDismiss: ((NSApplication.ModalResponse) -> Void)?) {
        self.alert = alert
        self.onDismiss = onDismiss
        super.init()
    }

    func present() {
        for (index, button) in self.alert.buttons.enumerated() {
            button.tag = NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + index
            button.target = self
            button.action = #selector(self.handleButton(_:))
        }
        self.alert.window.makeKeyAndOrderFront(nil)
    }

    @objc private func handleButton(_ sender: NSButton) {
        let response = NSApplication.ModalResponse(rawValue: sender.tag)
        self.alert.window.orderOut(nil)
        self.onDismiss?(response)
        self.onFinished?()
    }
}

/// 活跃非模态弹窗登记：按钮 target 是弱引用，须强持有呈现器到关闭，关闭后移除释放。
@MainActor private var nonModalAlertRegistry: [NonModalAlertPresenter] = []

@MainActor
extension AppViewModel {
    /// 失败/引导类弹窗：非模态独立窗口呈现，async 调用链立即返回，主线程不被 modal loop 阻塞。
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
        let presenter = NonModalAlertPresenter(alert: alert, onDismiss: onDismiss)
        presenter.onFinished = { [weak presenter] in
            guard let presenter else { return }
            nonModalAlertRegistry.removeAll { $0 === presenter }
        }
        nonModalAlertRegistry.append(presenter)
        presenter.present()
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

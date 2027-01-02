import AppKit
import UserNotifications

@MainActor
final class ClashBarAppDelegate: NSObject, NSApplicationDelegate {
    /// 只标记订阅合并编辑器窗口（非模态）；命名避免与 NSApp.modalWindow 混淆。
    static let managedEditorWindowIdentifier = NSUserInterfaceItemIdentifier("ClashBar.ManagedEditorWindow")
    let appViewModel = AppViewModel(dependencies: .live)
    private var statusItemController: StatusItemController?
    private var windowObservers: [any NSObjectProtocol] = []
    private var accessibilityDisplayObserver: (any NSObjectProtocol)?
    private var wakeObserver: (any NSObjectProtocol)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [
            "NSQuitAlwaysKeepsWindows": false,
            "NSWindowRestorationSupported": false,
        ])

        if let image = BrandIcon.image {
            NSApp.applicationIconImage = image
        }
        NSApp.setActivationPolicy(.accessory)

        self.setupWindowSuppression()
        self.suppressNonPanelWindows()
        self.observeAccessibilityDisplayOptions()

        self.appViewModel.start()
        self.wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main)
        { [weak self] _ in
            MainActor.assumeIsolated {
                self?.appViewModel.scheduleRuleOverrideRecoveryAfterWake()
                // 件L L2.3a：唤醒补地区锁定到期检查。
                self?.appViewModel.regionLockNoteSystemWake()
                // 件L3（上游 Sitoi/ClashBar PR #134 适配）：重建网络可达监视器取
                // 新鲜状态（睡眠后 NWPathMonitor 不再派发、重连循环被陈旧 offline 卡死），
                // 重算数据采集策略并立即刷出挂起的流量快照。
                self?.appViewModel.handleSystemDidWake()
            }
        }
        self.statusItemController = StatusItemController(appViewModel: self.appViewModel)
        // 件M I1：停摆系统通知的点击回调（打开面板）。
        UNUserNotificationCenter.current().delegate = self
        self.appViewModel.presentInitialNoCoreSetupGuideIfNeeded()

        DispatchQueue.main.async { [weak self] in
            self?.suppressNonPanelWindows()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.suppressNonPanelWindows()
        }
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        self.statusItemController?.presentPopover()
        return false
    }

    /// v1.5 件B B4：用户／系统退出共用退出协调。无在途本地写事务立即退出；有则
    /// `.terminateLater` 等待安全点（可取消段取消并收尾，切换后等提交或回滚），
    /// 不阻塞主线程，恰好回复一次。M5：Task 持 delegate 强引用，避免提前释放后
    /// 永不回复导致退出卡住。applicationWillTerminate 已太迟，不做协调。
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard self.appViewModel.hasActiveCoreTransaction else { return .terminateNow }
        guard !self.appViewModel.hasScheduledTerminationReply else { return .terminateLater }
        self.appViewModel.hasScheduledTerminationReply = true
        let viewModel = self.appViewModel
        Task { @MainActor in
            await viewModel.coordinatedShutdownForApplicationTermination()
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        self.suppressNonPanelWindows()
        self.appViewModel.handleApplicationDidBecomeActive()
    }

    func applicationWillTerminate(_ notification: Notification) {
        for observer in self.windowObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        self.windowObservers.removeAll()
        if let observer = self.accessibilityDisplayObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            self.accessibilityDisplayObserver = nil
        }
        if let wakeObserver = self.wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }

        self.appViewModel.shutdownForTermination()
        self.statusItemController?.shutdown()
        self.statusItemController = nil
    }

    func showSettingsPanel() {
        self.statusItemController?.presentPopover(tab: .system)
    }

    /// `NeutralFill` reads Increase Contrast when views render; redraw the panel when it changes.
    private func observeAccessibilityDisplayOptions() {
        self.accessibilityDisplayObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main)
        { [weak self] _ in
            MainActor.assumeIsolated {
                self?.appViewModel.objectWillChange.send()
            }
        }
    }

    private func setupWindowSuppression() {
        let center = NotificationCenter.default
        let notifications: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification,
            NSWindow.didBecomeMainNotification,
        ]

        for name in notifications {
            let observer = center.addObserver(
                forName: name,
                object: nil,
                queue: .main)
            { [weak self] notification in
                guard let window = notification.object as? NSWindow else { return }
                MainActor.assumeIsolated {
                    self?.suppressWindowIfNeeded(window)
                }
            }
            self.windowObservers.append(observer)
        }
    }

    private func suppressWindowIfNeeded(_ window: NSWindow) {
        if window.identifier == Self.managedEditorWindowIdentifier || window === NSApp.modalWindow {
            return
        }
        if window is NSPanel {
            return
        }
        let className = String(describing: type(of: window))
        if className.contains("StatusBar") ||
            className.contains("MenuBar") ||
            className.contains("Popover") ||
            className.contains("Alert") ||
            className.contains("_NSFullScreenTransition")
        {
            return
        }
        if window.sheetParent != nil {
            return
        }
        // 只 orderOut，绝不 close() 不属于自己的窗口：Settings 场景窗被 SwiftUI 强持有，
        // close() 的 release 语义把 NSThemeFrame 提前送进 autorelease 双重释放
        // （EXC_BAD_ACCESS，客户 issue #4 两份 .ips 逐帧一致）。
        window.orderOut(nil)
    }

    private func suppressNonPanelWindows() {
        for window in NSApp.windows {
            self.suppressWindowIfNeeded(window)
        }
    }
}

/// 件M I1：停摆系统通知点击打开面板（其余通知走系统默认行为）。协议方法在
/// 通知中心的串行队列回调（非主线程），切主 actor 后处置。
extension ClashBarAppDelegate: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void)
    {
        if response.notification.request.identifier == systemProxyStallNotificationIdentifier {
            Task { @MainActor [weak self] in
                self?.statusItemController?.presentPopover()
            }
        }
        completionHandler()
    }
}

import AppKit
import Combine
import os
import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

private final class FloatingPanel: NSPanel, VisualInsetReporting {
    var visualInset: CGFloat = 0

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }
}

private final class PassiveFloatingPanel: NSPanel {
    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }
}

private struct StatusItemPopoverRootView: View {
    @ObservedObject var appViewModel: AppViewModel
    @ObservedObject var popoverLayoutModel: PopoverLayoutModel

    var body: some View {
        MenuBarRootView()
            .environmentObject(self.appViewModel)
            .environmentObject(self.appViewModel.proxyStore)
            .environmentObject(self.appViewModel.trafficStore)
            .environmentObject(self.appViewModel.logsStore)
            .environmentObject(self.appViewModel.connectionsStore)
            .environmentObject(self.appViewModel.remoteMachineStore)
            .environmentObject(self.appViewModel.serviceCheckStore)
            .environmentObject(self.popoverLayoutModel)
            .environment(\.proxyGroupIconCache, self.appViewModel.proxyGroupIconCache)
    }
}

private struct StatusItemBannerRootView: View {
    let banner: StatusItemBanner

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                self.leadingBadge
                    .frame(width: 48, alignment: .leading)

                Spacer(minLength: 0)

                self.successBadge
                    .frame(width: 48, alignment: .trailing)
            }

            VStack(spacing: T.space4) {
                Text(self.banner.title)
                    .font(.app(size: T.FontSize.subheadline, weight: .semibold))
                    .foregroundStyle(self.nativeSecondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)

                self.detailLine
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 56)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(
            width: StatusItemController.bannerContentSize.width,
            height: StatusItemController.bannerContentSize.height)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            Capsule(style: .continuous)
                .stroke(self.nativeControlBorder.opacity(0.78), lineWidth: 0.8)
        }
        .shadow(
            color: self.nativeShadow.opacity(T.Shadow.standard.opacity * 1.12),
            radius: 14,
            x: 0,
            y: 7)
        .frame(
            width: StatusItemController.bannerPanelSize.width,
            height: StatusItemController.bannerPanelSize.height,
            alignment: .center)
    }

    private var detailLine: some View {
        HStack(spacing: 7) {
            Text(self.banner.primaryDetail)
                .font(.app(size: T.FontSize.body, weight: .semibold))
                .foregroundStyle(self.nativePrimaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)

            if let secondaryDetail = self.banner.secondaryDetail?.trimmedNonEmpty {
                Circle()
                    .fill(self.nativeTertiaryLabel)
                    .frame(width: 3, height: 3)

                Text(secondaryDetail)
                    .font(.app(size: T.FontSize.callout, weight: .medium))
                    .foregroundStyle(self.nativeSecondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.82)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    @ViewBuilder
    private var leadingBadge: some View {
        if let brandImage = BrandIcon.image ?? BrandIcon.runImage {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(self.logoBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(self.iconBorder, lineWidth: 0.8)
                }
                .overlay {
                    Image(nsImage: brandImage)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                }
                .frame(width: 34, height: 34)
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(self.logoBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(self.iconBorder, lineWidth: 0.8)
                }
                .overlay {
                    Image(systemName: self.banner.symbolName)
                        .font(.app(size: T.FontSize.body, weight: .semibold))
                        .foregroundStyle(self.iconForeground)
                }
                .frame(width: 34, height: 34)
        }
    }

    private var successBadge: some View {
        ZStack {
            Circle()
                .stroke(self.nativePositive.opacity(0.9), lineWidth: 2.2)
                .background(
                    Circle()
                        .fill(self.nativePositive.opacity(0.12)))

            Image(systemName: "checkmark")
                .font(.app(size: T.FontSize.subheadline, weight: .bold))
                .foregroundStyle(self.nativePositive.opacity(T.Opacity.solid))
        }
        .frame(width: 26, height: 26)
    }

    private var logoBackground: Color {
        NeutralFill.selected
    }

    private var iconBorder: Color {
        self.nativeControlBorder.opacity(0.6)
    }

    private var iconForeground: Color {
        self.nativePrimaryLabel
    }
}

@MainActor
final class StatusItemController: NSObject {
    private let appViewModel: AppViewModel
    private let viewModel: StatusBarViewModel
    private let statusItem: NSStatusItem
    private let panel: FloatingPanel
    private let bannerPanel: PassiveFloatingPanel
    private let statusContentView: StatusItemContentView
    private let popoverLayoutModel = PopoverLayoutModel()
    /// Keep the panel menu-sized on tall screens; content scrolls beyond this.
    private let popoverPreferredMaxHeight: CGFloat = 640
    private let popoverScreenPadding: CGFloat = 10
    private let panelTopSpacing: CGFloat = 0
    private let panelHorizontalPadding: CGFloat = T.space8
    private let bannerContentTopSpacing: CGFloat = 6
    private var bannerTopSpacing: CGFloat {
        self.bannerContentTopSpacing - Self.bannerShadowBleed
    }

    private var changeCancellable: AnyCancellable?
    private var layoutCancellable: AnyCancellable?
    private var pinStateCancellable: AnyCancellable?
    private var bannerCancellable: AnyCancellable?
    private var refreshWorkItem: DispatchWorkItem?
    private var pendingDisplay: MenuBarDisplay?
    private var pendingRenderKey: MenuBarDisplay?
    private var lastDisplayRefreshAt: Date = .distantPast
    private var lastRenderedKey: MenuBarDisplay?
    private var globalEventMonitor: Any?
    private var screenParametersObserver: Any?
    private var statusItemAppearanceObservation: NSKeyValueObservation?
    private var popoverAnchorContext: PanelAnchorContext?
    private var popoverHostingController: NSHostingController<StatusItemPopoverRootView>?
    private var popoverContainerController: NSViewController?
    private var bannerHostingController: NSHostingController<StatusItemBannerRootView>?
    private var panelStabilizationTask: Task<Void, Never>?
    private var bannerDismissTask: Task<Void, Never>?

    private let iconOnlyRefreshInterval: TimeInterval = 0.12
    private let speedDisplayRefreshInterval: TimeInterval = 1.0
    private static let popoverContentWidth: CGFloat = T.panelWidth
    /// IL4IZY：窗宽恒＝内容＋2×玻璃出血（PanelGlassContainer 注释要求调用方如此尺寸）。
    /// 不再让 hosting sizing 随内容理想宽撑窗——设置页超宽内容曾把窗撑宽而原点不动，
    /// 玻璃右缘外扩被感知为「切设置页右移」；恒定窗宽后切页零漂移、出血阴影保留。
    private static var popoverWindowWidth: CGFloat {
        popoverContentWidth + panelShadowMargin * 2
    }

    private static let panelLog = Logger(subsystem: "com.clashbar", category: "panel")
    /// Transparent margin around the glass so its shadow is not clipped by the window rectangle.
    private static var panelShadowMargin: CGFloat {
        PanelGlassContainerController.effectiveShadowMargin
    }

    fileprivate static let bannerShadowBleed: CGFloat = 24
    fileprivate static let bannerContentSize = NSSize(width: 328, height: 68)
    fileprivate static let bannerPanelSize = NSSize(
        width: bannerContentSize.width + bannerShadowBleed * 2,
        height: bannerContentSize.height + bannerShadowBleed * 2)
    private let bannerDisplayDurationNanoseconds: UInt64 = 2_600_000_000

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
        self.viewModel = StatusBarViewModel(session: appViewModel)
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.panel = FloatingPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: Self.popoverWindowWidth,
                height: self.popoverLayoutModel.resolvedPanelHeight + Self.panelShadowMargin * 2),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true)
        self.bannerPanel = PassiveFloatingPanel(
            contentRect: NSRect(origin: .zero, size: Self.bannerPanelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true)
        self.statusContentView = StatusItemContentView()

        super.init()

        self.configurePanel()
        self.configureBannerPanel()
        self.configureStatusItem()
        self.popoverLayoutModel.seedPanelHeight(for: appViewModel.activeMenuTab)
        self.bindSession()
        self.bindPopoverLayout()
        self.bindBanner()
        self.observeScreenParameterChanges()
        self.refreshDisplayNow()
    }

    func shutdown() {
        self.refreshWorkItem?.cancel()
        self.pendingDisplay = nil
        self.pendingRenderKey = nil
        self.panelStabilizationTask?.cancel()
        self.panelStabilizationTask = nil
        self.bannerDismissTask?.cancel()
        self.bannerDismissTask = nil
        self.changeCancellable?.cancel()
        self.layoutCancellable?.cancel()
        self.pinStateCancellable?.cancel()
        self.bannerCancellable?.cancel()
        self.stopGlobalMonitor()
        self.stopObservingScreenParameters()
        self.bannerPanel.orderOut(nil)
        self.popoverLayoutModel.flushMemory()
        self.unloadPopoverContent()
        self.popoverAnchorContext = nil
        self.viewModel.setPanelPresented(false)
        NSStatusBar.system.removeStatusItem(self.statusItem)
    }

    func presentPopover(tab: RootTab? = nil) {
        if let tab {
            self.appViewModel.setActiveMenuTab(tab)
        }
        guard let button = statusItem.button, !self.panel.isVisible else { return }
        self.openPopover(relativeTo: button)
    }

    @objc
    private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }

        Self.panelLog.info("toggle action: panel.isVisible=\(self.panel.isVisible, privacy: .public)")
        if self.panel.isVisible {
            self.closePopover(nil)
            return
        }

        let clickLocation = NSApp.currentEvent?.type == .leftMouseUp ? NSEvent.mouseLocation : nil
        self.openPopover(relativeTo: button, clickLocation: clickLocation)
    }

    private func focusModalWindowIfNeeded() -> Bool {
        // flowke 原版还会聚焦订阅导入面板（T10 依赖，未整合，此处仅处理模态窗口）。
        if let modalWindow = NSApp.modalWindow, modalWindow.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            modalWindow.makeKeyAndOrderFront(nil)
            return true
        }
        return false
    }

    private func openPopover(relativeTo button: NSStatusBarButton, clickLocation: CGPoint? = nil) {
        let buttonContext = PanelAnchorContext.resolve(for: button)
        let context: PanelAnchorContext? = if let clickLocation,
                                              let clickScreen = NSScreen.screens
                                                .first(where: { $0.frame.contains(clickLocation) })
        {
            PanelAnchorContext.menuBarAnchor(
                buttonContext: buttonContext,
                clickLocation: clickLocation,
                screenFrame: clickScreen.frame,
                visibleFrame: clickScreen.visibleFrame)
        } else {
            buttonContext
        }
        guard let context else { return }
        Self.panelLog.info("openPopover")
        self.popoverAnchorContext = context
        self.ensurePopoverContent()
        self.refreshPopoverMaximumHeight(using: context)
        self.popoverLayoutModel.seedPanelHeight(for: self.appViewModel.activeMenuTab)
        self.applyPopoverSize(preferredHeight: self.popoverLayoutModel.resolvedPanelHeight)
        NSApp.activate(ignoringOtherApps: true)
        self.panel.makeKeyAndOrderFront(nil)
        self.placePopoverPanel()
        self.suppressPanelScrollIndicators()
        self.schedulePanelStabilizationPasses()
        self.startGlobalMonitor()
        // 面板刷新链（setPanelPresented 会触发激活页签的网络拉取与多轮 @Published 广播，
        // 图标对账也读 display）推迟到首帧提交后的下一个 runloop，避免与首次 SwiftUI
        // 渲染竞争主线程（打开提速优化②）。
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.viewModel.setPanelPresented(true)
            // 打开面板是用户察觉图标不对时的必经动作，顺手和模型对一次账，
            // 避免任何一次漏掉的增量更新永久留在菜单栏上。
            self.refreshDisplayNow()
        }
    }

    @objc
    private func closePopover(_ sender: Any?) {
        Self.panelLog.info("closePopover")
        self.panel.orderOut(sender)
        self.popoverAnchorContext = nil
        self.panelStabilizationTask?.cancel()
        self.panelStabilizationTask = nil
        self.stopGlobalMonitor()
        self.popoverLayoutModel.flushMemory()
        self.unloadPopoverContent()
        self.viewModel.setPanelPresented(false)
    }

    private func configurePanel() {
        self.panel.isReleasedWhenClosed = false
        self.panel.isOpaque = false
        self.panel.backgroundColor = .clear
        // macOS 26+: the glass draws its own shadow inside the transparent margin.
        self.panel.hasShadow = Self.panelShadowMargin == 0
        self.panel.visualInset = Self.panelShadowMargin
        self.panel.acceptsMouseMovedEvents = true
        self.panel.becomesKeyOnlyIfNeeded = false
        self.panel.hidesOnDeactivate = false
        self.panel.level = .statusBar
        self.panel.collectionBehavior = [.transient, .moveToActiveSpace, .ignoresCycle]
        self.panel.contentViewController = nil
    }

    private func configureBannerPanel() {
        self.bannerPanel.isReleasedWhenClosed = false
        self.bannerPanel.isOpaque = false
        self.bannerPanel.backgroundColor = .clear
        self.bannerPanel.hasShadow = false
        self.bannerPanel.ignoresMouseEvents = true
        self.bannerPanel.level = .statusBar
        self.bannerPanel.collectionBehavior = [.transient, .moveToActiveSpace, .ignoresCycle]
        self.bannerPanel.alphaValue = 0
        self.bannerPanel.contentViewController = nil
    }

    private func ensurePopoverContent() {
        if self.popoverHostingController == nil {
            // IL4IZY：不设 sizingOptions——窗宽已由 popoverWindowWidth 恒定（含出血），
            // 不让 hosting 随内容理想宽反向撑窗（设置页超宽内容致切页漂移的病根）。
            let hc = NSHostingController(rootView: self.popoverRootView)
            self.popoverHostingController = hc
            self.popoverContainerController = PanelGlassContainerController.wrapping(
                hc,
                cornerRadius: T.panelCornerRadius)
        } else {
            self.popoverHostingController?.rootView = self.popoverRootView
        }
        // Keep the current panel size: a freshly loaded container view has a placeholder size and
        // the window would otherwise adopt it before the next layout pass.
        self.popoverContainerController?.view.frame = NSRect(origin: .zero, size: self.panel.frame.size)
        self.panel.contentViewController = self.popoverContainerController
        self.suppressPanelScrollIndicators()
    }

    private func unloadPopoverContent() {
        self.panel.contentViewController = nil
        self.popoverHostingController = nil
        self.popoverContainerController = nil
    }

    private var popoverRootView: StatusItemPopoverRootView {
        StatusItemPopoverRootView(
            appViewModel: self.appViewModel,
            popoverLayoutModel: self.popoverLayoutModel)
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }

        button.title = ""
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(self.togglePopover(_:))
        button.sendAction(on: [.leftMouseUp])
    }

    private func bindSession() {
        self.changeCancellable = self.viewModel.$display
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] display in
                self?.scheduleRefresh(display: display)
            }

        self.pinStateCancellable = self.appViewModel.$isPinned
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] isPinned in
                self?.handlePinStateChanged(isPinned: isPinned)
            }
    }

    private func handlePinStateChanged(isPinned: Bool) {
        if isPinned {
            self.panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
            self.panel.hidesOnDeactivate = false
        } else {
            self.panel.collectionBehavior = [.transient, .moveToActiveSpace, .ignoresCycle]
            self.panel.hidesOnDeactivate = false
        }
    }

    private func bindPopoverLayout() {
        self.layoutCancellable = self.popoverLayoutModel.$resolvedPanelHeight
            .receive(on: RunLoop.main)
            .sink { [weak self] preferredHeight in
                self?.applyPopoverSize(preferredHeight: preferredHeight)
            }
    }

    private func bindBanner() {
        self.bannerCancellable = self.appViewModel.$statusItemBanner
            .receive(on: RunLoop.main)
            .sink { [weak self] banner in
                guard let self else { return }
                guard let banner else {
                    self.dismissBanner(animated: true)
                    return
                }
                self.presentBanner(banner)
            }
    }

    private func scheduleRefresh(display: MenuBarDisplay) {
        let renderKey = self.renderKey(for: display)
        guard renderKey != self.lastRenderedKey else {
            // 模型回到了屏幕上已经显示的状态，撤销还没执行的那次重绘。留着它的话，
            // 它会把过期快照画上去并把 lastRenderedKey 记成过期值；仅图标模式下渲染键
            // 不会自行翻动，之后再没有事件能纠正这次错位。
            self.cancelScheduledRefresh()
            return
        }
        self.pendingDisplay = display
        self.pendingRenderKey = renderKey
        self.flushScheduledRefreshIfNeeded()
    }

    private func cancelScheduledRefresh() {
        self.refreshWorkItem?.cancel()
        self.refreshWorkItem = nil
        self.pendingDisplay = nil
        self.pendingRenderKey = nil
    }

    private func refreshDisplayNow() {
        self.cancelScheduledRefresh()
        let display = self.viewModel.display
        self.refreshDisplay(display, renderKey: self.renderKey(for: display))
        self.lastDisplayRefreshAt = Date()
    }

    private func refreshDisplay(_ display: MenuBarDisplay, renderKey: MenuBarDisplay) {
        guard renderKey != self.lastRenderedKey else { return }

        self.statusContentView.apply(display: display)
        self.statusItem.button?.image = self.statusContentView.image
        let requiredWidth = self.statusContentView.requiredWidth
        if abs(self.statusItem.length - requiredWidth) > 0.5 {
            self.statusItem.length = requiredWidth
        }
        self.lastRenderedKey = renderKey
    }

    private func flushScheduledRefreshIfNeeded() {
        guard let pendingDisplay, let pendingRenderKey else { return }

        let refreshInterval = self.refreshInterval(for: pendingDisplay)
        let elapsed = Date().timeIntervalSince(self.lastDisplayRefreshAt)

        if elapsed >= refreshInterval {
            self.refreshWorkItem?.cancel()
            self.refreshWorkItem = nil
            self.pendingDisplay = nil
            self.pendingRenderKey = nil
            self.refreshDisplay(pendingDisplay, renderKey: pendingRenderKey)
            self.lastDisplayRefreshAt = Date()
            return
        }

        guard self.refreshWorkItem == nil else { return }
        let remainingDelay = max(0.01, refreshInterval - elapsed)
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.refreshWorkItem = nil
            self.pendingDisplay = nil
            self.pendingRenderKey = nil
            // 画此刻的真值，而不是排队那一刻捕获的快照：防抖只承担限流职责，
            // 窗口内的状态抖动不再可能把过期值刷到菜单栏上。
            let display = self.viewModel.display
            self.refreshDisplay(display, renderKey: self.renderKey(for: display))
            self.lastDisplayRefreshAt = Date()
        }
        self.refreshWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + remainingDelay, execute: work)
    }

    private func refreshInterval(for display: MenuBarDisplay) -> TimeInterval {
        switch display.mode {
        case .iconOnly:
            self.iconOnlyRefreshInterval
        case .iconAndSpeed, .speedOnly:
            self.speedDisplayRefreshInterval
        }
    }

    private func renderKey(for display: MenuBarDisplay) -> MenuBarDisplay {
        guard self.statusContentView.usesBrandIcon else { return display }
        return MenuBarDisplay(
            mode: display.mode,
            symbolName: nil,
            speedLines: display.speedLines,
            isRunning: display.isRunning,
            isTunEnabled: display.isTunEnabled,
            showsProxyStallWarning: display.showsProxyStallWarning)
    }

    private func startGlobalMonitor() {
        self.stopGlobalMonitor()
        self.globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
            .leftMouseDown,
            .rightMouseDown,
        ]) { [weak self] event in
            // 状态栏图标本左键点击的 mouseDown 会先到全局监视器（事件在派发给按钮前属
            // 「外部」），若在这里关面板，随后的 mouseUp toggle 又会重开——一关一开在
            // 瞬间完成，面板永远点不掉。图标区域的左键留给 button 自己的 toggle 处理。
            let isLeftStatusItemClick = event.type == .leftMouseDown
                && self?.statusItem.button?.window?.frame.contains(event.locationInWindow) == true
            DispatchQueue.main.async {
                guard let self, !isLeftStatusItemClick else { return }
                Self.panelLog.info(
                    "global monitor: external mouseDown, pinned=\(self.appViewModel.isPinned, privacy: .public)")
                if !self.appViewModel.isPinned {
                    self.closePopover(nil)
                }
            }
        }
    }

    private func stopGlobalMonitor() {
        guard let globalEventMonitor else { return }
        NSEvent.removeMonitor(globalEventMonitor)
        self.globalEventMonitor = nil
    }

    private func observeScreenParameterChanges() {
        self.screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main)
        { [weak self] _ in
            Task { @MainActor in
                self?.refreshPopoverScreenGeometry()
            }
        }
    }

    private func stopObservingScreenParameters() {
        guard let screenParametersObserver else { return }
        NotificationCenter.default.removeObserver(screenParametersObserver)
        self.screenParametersObserver = nil
    }

    private func refreshPopoverScreenGeometry() {
        guard let anchorContext = self.popoverAnchorContext else { return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(anchorContext.anchorCenterOnScreen) })
        else {
            self.closePopover(nil)
            return
        }

        let updatedContext = PanelAnchorContext(
            visibleFrame: screen.visibleFrame,
            anchorFrameOnScreen: anchorContext.anchorFrameOnScreen,
            hostWindowFrame: anchorContext.hostWindowFrame)
        self.popoverAnchorContext = updatedContext
        self.refreshPopoverMaximumHeight(using: updatedContext)
        self.applyPopoverSize(preferredHeight: self.popoverLayoutModel.resolvedPanelHeight)
    }

    private func refreshPopoverMaximumHeight(using anchorContext: PanelAnchorContext) {
        let available = anchorContext.maximumHeightBelowMenuBar(
            screenPadding: self.popoverScreenPadding,
            verticalSpacing: self.panelTopSpacing)
        // 超高屏上面板保持菜单尺寸（kingcanfish 语义），超过上限后内容内部滚动。
        self.popoverLayoutModel.updateMaximumPanelHeight(min(available, self.popoverPreferredMaxHeight))
    }

    private func applyPopoverSize(preferredHeight: CGFloat) {
        // 窗口高＝面板内容（玻璃）＋上下两份出血：布局模型的面板高度是玻璃高度，
        // 出血是玻璃阴影的透明边距，不计入面板高度。
        let targetSize = NSSize(
            width: Self.popoverWindowWidth,
            height: preferredHeight + Self.panelShadowMargin * 2)
        guard let origin = self.resolvedPanelOrigin(panelSize: targetSize) else { return }
        let frame = NSRect(origin: origin, size: targetSize)
        guard frame != self.panel.frame else { return }
        self.panel.setFrame(frame, display: true, animate: false)
        Self.panelLog.info("panel size applied: h=\(Double(preferredHeight), privacy: .public)")
        self.suppressPanelScrollIndicators()
    }

    private func schedulePanelStabilizationPasses() {
        // 打开提速优化③：原 11 轮（约 416ms 尾部滚动指示抑制）压缩到 4 轮（约 136ms），
        // placePopoverPanel 收敛到前 2 轮——高度上报在首帧后一两轮内已 settle，
        // 尾部轮次历史上只是兜底。
        self.panelStabilizationTask?.cancel()
        self.panelStabilizationTask = Task { @MainActor [weak self] in
            for pass in 0..<4 {
                try? await Task.sleep(nanoseconds: pass == 0 ? 16_000_000 : 40_000_000)

                guard !Task.isCancelled, let self, self.panel.isVisible else {
                    return
                }

                if pass < 2 {
                    self.placePopoverPanel()
                }

                self.suppressPanelScrollIndicators()

                // 尾轮落盘：首次会话即被强杀/崩溃也留有记忆，close/shutdown 的 flush 仍是权威兜底。
                if pass == 3 {
                    self.popoverLayoutModel.flushMemory()
                }
            }
        }
    }

    private func suppressPanelScrollIndicators() {
        ScrollIndicatorPolicy.suppressRecursively(in: self.panel.contentView)
    }

    private func placePopoverPanel() {
        guard let origin = self.resolvedPanelOrigin(panelSize: self.panel.frame.size) else { return }
        self.panel.setFrameOrigin(origin)
    }

    private func resolvedPanelOrigin(panelSize: NSSize) -> NSPoint? {
        guard let anchorContext = self.popoverAnchorContext else { return nil }

        return anchorContext.insetAnchoredDropdownPlacement(
            panelSize: panelSize,
            visualInset: Self.panelShadowMargin,
            options: MenuBarDropdownPlacementOptions(
                horizontalPadding: self.panelHorizontalPadding,
                verticalSpacing: self.panelTopSpacing,
                screenPadding: self.popoverScreenPadding,
                lockedOriginX: nil,
                preserveHorizontalPosition: false)).frame.origin
    }

    private func presentBanner(_ banner: StatusItemBanner) {
        self.ensureBannerContent(banner)
        self.placeBannerRelativeToStatusButton(self.statusItem.button)

        let shouldAnimate = !self.bannerPanel.isVisible
        if shouldAnimate {
            self.bannerPanel.alphaValue = 0
            self.bannerPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.bannerPanel.animator().alphaValue = 1
            }
        } else {
            self.bannerPanel.alphaValue = 1
            self.bannerPanel.orderFrontRegardless()
        }

        self.bannerDismissTask?.cancel()
        let bannerID = banner.id
        self.bannerDismissTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: self?.bannerDisplayDurationNanoseconds ?? 2_600_000_000)
            } catch {
                return
            }

            guard let self, self.appViewModel.statusItemBanner?.id == bannerID else { return }
            self.appViewModel.statusItemBanner = nil
        }
    }

    private func dismissBanner(animated: Bool) {
        self.bannerDismissTask?.cancel()
        self.bannerDismissTask = nil

        guard self.bannerPanel.isVisible else { return }
        let hideBannerIfStillInactive = { [weak self] in
            guard let self, self.appViewModel.statusItemBanner == nil else { return }
            self.bannerPanel.orderOut(nil)
            self.bannerPanel.alphaValue = 0
        }

        guard animated else {
            hideBannerIfStillInactive()
            return
        }

        let animationDuration = 0.16
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.bannerPanel.animator().alphaValue = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + animationDuration) {
            hideBannerIfStillInactive()
        }
    }

    private func ensureBannerContent(_ banner: StatusItemBanner) {
        if self.bannerHostingController == nil {
            self.bannerHostingController = NSHostingController(rootView: StatusItemBannerRootView(banner: banner))
        } else {
            self.bannerHostingController?.rootView = StatusItemBannerRootView(banner: banner)
        }
        self.bannerPanel.contentViewController = self.bannerHostingController
        self.bannerPanel.setContentSize(Self.bannerPanelSize)
    }

    private func placeBannerRelativeToStatusButton(_ button: NSStatusBarButton?) {
        guard
            let anchorContext = PanelAnchorContext.resolve(for: button)
        else {
            return
        }

        let placement = anchorContext.menuBarDropdownPlacement(
            panelSize: Self.bannerPanelSize,
            options: MenuBarDropdownPlacementOptions(
                horizontalPadding: self.panelHorizontalPadding,
                verticalSpacing: self.bannerTopSpacing,
                screenPadding: self.popoverScreenPadding,
                lockedOriginX: nil,
                preserveHorizontalPosition: false))
        self.bannerPanel.setFrame(placement.frame, display: true, animate: false)
    }
}

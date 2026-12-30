import AppKit
import XCTest
@testable import ClashBar

@MainActor
final class PanelAnchorPlacementTests: XCTestCase {
    private let visibleFrame = CGRect(x: 0, y: 0, width: 1470, height: 923)
    private let inset: CGFloat = 20

    /// 窗口四边带透明出血时，贴菜单栏的必须是玻璃而不是窗口矩形：
    /// 窗口顶边退到菜单栏后面一份出血，玻璃顶边正好落在菜单栏底边。
    func testInsetWindowKeepsGlassFlushWithMenuBar() {
        let anchor = self.makeAnchor()
        let placement = anchor.insetAnchoredDropdownPlacement(
            panelSize: CGSize(width: 400, height: 680),
            visualInset: self.inset,
            options: self.makeOptions())

        XCTAssertEqual(placement.frame.size, CGSize(width: 400, height: 680))
        XCTAssertEqual(placement.frame.maxY, self.visibleFrame.maxY + self.inset, accuracy: 0.001)
        XCTAssertEqual(placement.frame.maxY - self.inset, self.visibleFrame.maxY, accuracy: 0.001)
    }

    /// 玻璃（而非窗口矩形）水平居中于状态项。
    func testInsetWindowCentersGlassOnAnchor() {
        let anchor = self.makeAnchor()
        let placement = anchor.insetAnchoredDropdownPlacement(
            panelSize: CGSize(width: 400, height: 680),
            visualInset: self.inset,
            options: self.makeOptions())

        XCTAssertEqual(placement.frame.midX, anchor.anchorCenterOnScreen.x, accuracy: 0.001)
    }

    /// 屏幕高度吃紧时玻璃底边仍守住屏幕内边距；窗口的透明出血带允许探出屏幕底边。
    func testInsetWindowKeepsGlassAboveScreenPadding() {
        let anchor = self.makeAnchor()
        let options = self.makeOptions()
        let placement = anchor.insetAnchoredDropdownPlacement(
            panelSize: CGSize(width: 400, height: 2000),
            visualInset: self.inset,
            options: options)

        XCTAssertEqual(
            placement.frame.minY + self.inset,
            self.visibleFrame.minY + options.screenPadding,
            accuracy: 0.001)
    }

    /// 无出血的系统（macOS 26 以下走 SwiftUI 材质回退）行为与原摆放逐字一致。
    func testZeroInsetMatchesPlainPlacement() {
        let anchor = self.makeAnchor()
        let options = self.makeOptions()
        let panelSize = CGSize(width: 360, height: 640)

        let plain = anchor.menuBarDropdownPlacement(panelSize: panelSize, options: options)
        let inset = anchor.insetAnchoredDropdownPlacement(
            panelSize: panelSize, visualInset: 0, options: options)

        XCTAssertEqual(inset.frame, plain.frame)
        XCTAssertEqual(inset.lockedOriginX, plain.lockedOriginX)
    }

    /// 端到端取证（会真实弹出面板并抢焦点，仅 CLASHBAR_PANEL_E2E=1 时运行）：
    /// 玻璃顶边贴菜单栏底边，且 SwiftUI 宿主与玻璃同高（内容不再比玻璃高出两份出血）。
    func testPresentedPanelGlassIsFlushWithMenuBarAndHostsFullContent() async throws {
        guard ProcessInfo.processInfo.environment["CLASHBAR_PANEL_E2E"] == "1" else {
            throw XCTSkip("设 CLASHBAR_PANEL_E2E=1 运行（会真实弹出面板）")
        }
        _ = NSApplication.shared
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directories = WorkingDirectoryManager(homeDirectory: home)
        try directories.bootstrapDirectories()
        defer { try? FileManager.default.removeItem(at: home) }
        let session = URLSession(configuration: .ephemeral)
        let dependencies = AppDependencies(
            processManager: PlacementStubCore(),
            coreOrphanCleaner: CoreOrphanCleaner(),
            configService: ConfigService(
                configManager: ConfigDirectoryManager(workingDirectoryManager: directories),
                configImportService: ConfigImportService()),
            systemProxyService: SystemProxyService(),
            tunPermissionService: TunPermissionService(),
            launchAtLoginService: AppLaunchService(),
            workingDirectoryManager: directories,
            networkReachabilityMonitor: NetworkReachabilityMonitor(),
            ssidMonitorService: SSIDMonitorService(),
            remoteMachineStore: RemoteMachineStore(
                session: session, storageURL: directories.stateDirectoryURL.appendingPathComponent("machines.json")),
            serviceCheckStore: ServiceCheckStore(prober: ServiceCheckEngine()),
            proxyGroupIconCache: ProxyGroupIconCache(iconDirectory: directories.iconDirectoryURL, session: session),
            clashbarLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("app.log")),
            mihomoLogStore: AppLogStore(logFileURL: directories.logsDirectoryURL.appendingPathComponent("core.log")))
        let model = AppViewModel(dependencies: dependencies)
        model.controller = "127.0.0.1:1"
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)

        let controller = StatusItemController(appViewModel: model)
        defer { controller.shutdown() }
        controller.presentPopover()
        try await Task.sleep(nanoseconds: 1_200_000_000)

        let panel = NSApp.windows.first { $0.level == .statusBar && $0.frame.width > 300 }
        let glass = panel?.contentView?.subviews.first
        let hosting = glass?.subviews.first
        let screen = panel?.screen ?? NSScreen.main
        guard let panel, let glass, let hosting, let screen else {
            return XCTFail("面板窗口未呈现（当前环境无可用屏幕）")
        }
        let inset = PanelGlassContainerController.effectiveShadowMargin

        XCTAssertEqual(panel.frame.width, 400, accuracy: 0.001)
        XCTAssertEqual(glass.frame, NSRect(x: inset, y: inset, width: 360, height: panel.frame.height - inset * 2))
        XCTAssertEqual(hosting.frame.size, glass.bounds.size, "SwiftUI 宿主应占满玻璃，内容不得比玻璃高出出血")
        XCTAssertEqual(
            panel.frame.minY + glass.frame.maxY,
            screen.visibleFrame.maxY,
            accuracy: 0.001,
            "玻璃顶边应贴菜单栏底边")
    }

    private func makeAnchor() -> PanelAnchorContext {
        PanelAnchorContext(
            visibleFrame: self.visibleFrame,
            anchorFrameOnScreen: CGRect(x: 208, y: 923, width: 40, height: 33),
            hostWindowFrame: nil)
    }

    private func makeOptions() -> MenuBarDropdownPlacementOptions {
        MenuBarDropdownPlacementOptions(
            horizontalPadding: 8,
            verticalSpacing: 0,
            screenPadding: 10,
            lockedOriginX: nil,
            preserveHorizontalPosition: false)
    }
}

private final class PlacementStubCore: MihomoControlling, @unchecked Sendable {
    var detectedBinaryPath: String? { nil }
    var status: CoreLifecycleStatus { .stopped }
    var isRunning: Bool { false }

    func validateConfigAsync(configPath: String, workingDirectory: URL?) async throws {}

    func startAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }

    func stop() {}

    func stopAsync() async {}

    func waitForControllerPortAvailability(_ controller: String, timeout: TimeInterval) async throws -> Bool {
        false
    }

    func restartAsync(
        configPath: String,
        workingDirectory: URL?,
        controller: String) async throws -> CoreLifecycleStatus
    {
        .stopped
    }
}

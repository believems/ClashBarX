import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

enum RootTab: String, CaseIterable, Hashable {
    case proxy
    case rules
    case connections
    case logs
    case network
    case system

    var titleKey: String {
        switch self {
        case .proxy: "ui.tab.proxy"
        case .rules: "ui.tab.rules"
        case .connections: "ui.tab.connections"
        case .logs: "ui.tab.logs"
        case .network: "ui.tab.network"
        case .system: "ui.tab.system"
        }
    }

    var symbolName: String {
        switch self {
        case .proxy: "square.grid.2x2.fill"
        case .rules: "arrow.left.arrow.right"
        case .connections: "link"
        case .logs: "doc.fill"
        case .network: "network"
        case .system: "gearshape.fill"
        }
    }

    var usesDynamicHeight: Bool {
        switch self {
        case .proxy, .system, .network: true
        case .rules, .connections, .logs: false
        }
    }
}

enum LogLevelFilter: Hashable, CaseIterable {
    case info
    case warning
    case error

    var titleKey: String {
        switch self {
        case .info: "ui.log_filter.info"
        case .warning: "ui.log_filter.warning"
        case .error: "ui.log_filter.error"
        }
    }
}

struct MenuBarRootView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @EnvironmentObject var proxyStore: ProxyStore
    @EnvironmentObject var remoteMachineStore: RemoteMachineStore
    @EnvironmentObject var popoverLayoutModel: PopoverLayoutModel
    @Environment(\.colorScheme) var colorScheme

    @StateObject var rootViewModel = ProxyGroupsViewModel()
    @Namespace var segmentedSelectionNamespace

    @State var switchingMode: CoreMode?
    @State var isSwitchingMachine = false
    @State var showRemoteMachineManager = false
    @State var topHeaderHeight: CGFloat = 0
    @State var modeAndTabSectionHeight: CGFloat = 0
    @State var footerBarHeight: CGFloat = 0
    @State var currentTabContentHeight: CGFloat = 0
    @AppStorage("clashbar.proxy.group.hide_hidden") var hideHiddenProxyGroups: Bool = true
    @AppStorage("clashbar.proxy.group.sort_nodes_by_latency") var sortGroupNodesByLatency: Bool =
        false

    var contentWidth: CGFloat {
        T.panelWidth - (T.space8 * 2)
    }

    func setCurrentTabWithoutAnimation(_ tab: RootTab) {
        guard self.rootViewModel.currentTab != tab else { return }

        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            self.rootViewModel.syncCurrentTab(tab)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            self.panelContent
            Spacer(minLength: 0)
        }
        .frame(width: T.panelWidth, alignment: .topLeading)
    }

    private var panelSections: some View {
        VStack(spacing: 0) {
            MenuBarHeaderView(
                showRemoteMachineManager: self.$showRemoteMachineManager,
                isSwitchingMachine: self.$isSwitchingMachine)
                .frame(maxWidth: .infinity, alignment: .leading)
                .reportHeight { updateSectionHeight($0, target: .header) }

            modeAndTabSection
                .frame(maxWidth: .infinity, alignment: .leading)
                .reportHeight { updateSectionHeight($0, target: .modeAndTab) }

            ScrollView(.vertical) {
                self.measuredTabContent(for: self.rootViewModel.currentTab)
            }
            .scrollIndicators(.never)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: tabScrollAreaHeight, alignment: .top)

            footerBar
                .frame(maxWidth: .infinity, alignment: .leading)
                .reportHeight { updateSectionHeight($0, target: .footer) }
        }
    }

    private var styledPanelContent: some View {
        self.panelSections
            .frame(width: self.contentWidth, alignment: .topLeading)
            .padding(.horizontal, T.space8)
            .frame(
                width: T.panelWidth,
                height: resolvedPanelHeight,
                alignment: .topLeading)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: T.panelCornerRadius, style: .continuous))
            .rootPanelSurface(cornerRadius: T.panelCornerRadius, stroke: nativeSeparator)
    }

    var panelContent: some View {
        self.styledPanelContent
            .onAppear {
                self.setCurrentTabWithoutAnimation(self.appViewModel.activeMenuTab)
                self.appViewModel.setActiveMenuTab(self.rootViewModel.currentTab)
                self.refreshDerivedData(for: self.rootViewModel.currentTab)
                self.rootViewModel.updateFilteredProxyGroups(
                    from: self.proxyStore.proxyGroups,
                    hideHiddenGroups: self.hideHiddenProxyGroups,
                    currentMode: self.appViewModel.currentMode)
                publishPreferredPanelHeight()
            }
            .onChange(of: self.rootViewModel.currentTab) { tab in
                self.currentTabContentHeight = 0
                self.popoverLayoutModel.seedPanelHeight(for: tab)
                self.appViewModel.setActiveMenuTab(tab)
                self.refreshDerivedData(for: tab)
            }
            .onChange(of: self.appViewModel.activeMenuTab) { tab in
                guard self.rootViewModel.currentTab != tab else { return }
                self.setCurrentTabWithoutAnimation(tab)
                self.currentTabContentHeight = 0
                self.popoverLayoutModel.seedPanelHeight(for: tab)
                self.refreshDerivedData(for: tab)
            }
            .onChange(of: resolvedPanelHeight) { _ in
                publishPreferredPanelHeight()
            }
            .onChange(of: self.popoverLayoutModel.maxPanelHeight) { _ in
                publishPreferredPanelHeight()
            }
            .onChange(of: self.proxyStore.proxyGroups) { newGroups in
                self.rootViewModel.updateFilteredProxyGroups(
                    from: newGroups,
                    hideHiddenGroups: self.hideHiddenProxyGroups,
                    currentMode: self.appViewModel.currentMode)
            }
            .onChange(of: self.hideHiddenProxyGroups) { newValue in
                self.rootViewModel.updateFilteredProxyGroups(
                    from: self.proxyStore.proxyGroups,
                    hideHiddenGroups: newValue,
                    currentMode: self.appViewModel.currentMode)
            }
            .onChange(of: self.appViewModel.currentMode) { newMode in
                self.rootViewModel.updateFilteredProxyGroups(
                    from: self.proxyStore.proxyGroups,
                    hideHiddenGroups: self.hideHiddenProxyGroups,
                    currentMode: newMode)
            }
            // 兜底 a：折叠冻结标记复位（true→false）时显式补报缓存的最后内容高度。
            .onChange(of: self.appViewModel.regionLockFoldAnimating) { animating in
                if !animating {
                    self.reportRegionLockFoldFinalHeight()
                }
            }
            // v1.5 件L L2.3c1：开启确认与改锁确认弹层挂根视图——系统页与代理页共用
            // 同一确认流程（弹层随当前 tab 存活，不依赖特定页在位）。
            .appSheet(isPresented: self.$appViewModel.isRegionLockEnableSheetVisible) {
                RegionLockEnableConsentView()
            }
            .appSheet(item: self.$appViewModel.regionLockChangeRequest) { request in
                RegionLockChangeConfirmView(request: request)
            }
    }

    @ViewBuilder
    func tabBody(for tab: RootTab) -> some View {
        switch tab {
        case .proxy:
            ProxyTabView(rootViewModel: self.rootViewModel)
        case .rules:
            RulesTabView()
        case .connections:
            ConnectionsTabView()
        case .logs:
            LogsTabView()
        case .network:
            SystemTabView(scope: .network)
        case .system:
            SystemTabView(scope: .appSettings)
        }
    }

    func tabUsesDynamicHeight(_ tab: RootTab) -> Bool {
        tab.usesDynamicHeight
    }

    @ViewBuilder
    func measuredTabContent(for tab: RootTab) -> some View {
        let content = self.tabContent(for: tab)
            .frame(maxWidth: .infinity, alignment: .leading)

        if self.tabUsesDynamicHeight(tab) {
            content.reportHeight { updateCurrentTabContentHeight($0, for: tab) }
        } else {
            content
        }
    }

    @ViewBuilder
    func tabContent(for tab: RootTab) -> some View {
        let content = self.tabBody(for: tab)
            .padding(.top, T.space2)

        if self.tabUsesDynamicHeight(tab) {
            content.fixedSize(horizontal: false, vertical: true)
        } else {
            content
        }
    }

    func refreshDerivedData(for tab: RootTab) {
        switch tab {
        case .proxy:
            Task { await self.appViewModel.refreshSystemProxyHelperRuntimeSnapshot() }
        case .system, .network, .rules, .connections, .logs:
            break
        }
    }
}

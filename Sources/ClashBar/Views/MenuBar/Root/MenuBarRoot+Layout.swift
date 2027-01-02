import SwiftUI

extension MenuBarRootView {
    private var effectiveHeaderHeight: CGFloat {
        PanelLayoutSizing.effectiveHeight(
            measured: self.topHeaderHeight,
            remembered: self.popoverLayoutModel.memory.header)
    }

    private var effectiveModeAndTabHeight: CGFloat {
        PanelLayoutSizing.effectiveHeight(
            measured: self.modeAndTabSectionHeight,
            remembered: self.popoverLayoutModel.memory.modeAndTab)
    }

    private var effectiveFooterHeight: CGFloat {
        PanelLayoutSizing.effectiveHeight(
            measured: self.footerBarHeight,
            remembered: self.popoverLayoutModel.memory.footer)
    }

    private var effectiveTabContentHeight: CGFloat {
        PanelLayoutSizing.effectiveHeight(
            measured: self.currentTabContentHeight,
            remembered: self.popoverLayoutModel.rememberedContentHeight(for: self.rootViewModel.currentTab))
    }

    private var hasEffectiveFixedSections: Bool {
        self.effectiveHeaderHeight > 0 && self.effectiveModeAndTabHeight > 0 && self.effectiveFooterHeight > 0
    }

    private var hasResolvedCurrentTabLayout: Bool {
        self.hasEffectiveFixedSections && self.effectiveTabContentHeight > 0
    }

    private var fixedSectionHeight: CGFloat {
        self.effectiveHeaderHeight + self.effectiveModeAndTabHeight + self.effectiveFooterHeight
    }

    var tabScrollAreaHeight: CGFloat {
        PanelLayoutSizing.scrollAreaHeight(
            resolvedPanelHeight: self.resolvedPanelHeight,
            fixedSectionHeight: self.fixedSectionHeight)
    }

    var resolvedPanelHeight: CGFloat {
        PanelLayoutSizing.panelHeight(
            fixedSectionHeight: self.fixedSectionHeight,
            contentHeight: self.effectiveTabContentHeight,
            bounds: self.popoverLayoutModel.bounds,
            modelResolvedHeight: self.popoverLayoutModel.resolvedPanelHeight,
            hasResolved: self.hasResolvedCurrentTabLayout)
    }

    enum SectionHeightTarget {
        case header
        case modeAndTab
        case footer
    }

    func updateSectionHeight(_ measured: CGFloat, target: SectionHeightTarget) {
        let normalized = max(0, measured)

        switch target {
        case .header:
            if abs(self.topHeaderHeight - normalized) > 0.5 {
                self.topHeaderHeight = normalized
            }
            self.popoverLayoutModel.recordFixedSection(.header, height: normalized)
        case .modeAndTab:
            if abs(self.modeAndTabSectionHeight - normalized) > 0.5 {
                self.modeAndTabSectionHeight = normalized
            }
            self.popoverLayoutModel.recordFixedSection(.modeAndTab, height: normalized)
        case .footer:
            if abs(self.footerBarHeight - normalized) > 0.5 {
                self.footerBarHeight = normalized
            }
            self.popoverLayoutModel.recordFixedSection(.footer, height: normalized)
        }
    }

    func updateCurrentTabContentHeight(_ measured: CGFloat, for tab: RootTab) {
        guard tab == self.rootViewModel.currentTab else { return }

        let normalized = max(1, measured)
        // 兜底 a：折叠动画冻结期间不采纳测量值，缓存为最后值（复位处显式补报）。
        if tab == .network, self.appViewModel.regionLockFoldAnimating {
            self.appViewModel.regionLockFoldLastMeasuredHeight = normalized
            return
        }
        guard abs(self.currentTabContentHeight - normalized) > 0.5 else { return }

        self.currentTabContentHeight = normalized
        self.popoverLayoutModel.recordTabContentHeight(normalized, for: tab)
    }

    /// 兜底 a 复位补报：冻结结束后按缓存的最后测量值显式上报一次（非 network 页跳过，
    /// 不改其它页的高度）。HeightReportingModifier 只在高度变化时回调，动画结束复位不会
    /// 再触发回调，故复位处必须直接补报。
    func reportRegionLockFoldFinalHeight() {
        guard self.rootViewModel.currentTab == .network else { return }
        self.updateCurrentTabContentHeight(self.appViewModel.regionLockFoldLastMeasuredHeight, for: .network)
    }

    func publishPreferredPanelHeight() {
        guard self.hasResolvedCurrentTabLayout else { return }

        self.popoverLayoutModel.requestPanelHeight(max(1, self.resolvedPanelHeight.rounded(.up)))
        self.popoverLayoutModel.recordResolvedPanelHeight(for: self.rootViewModel.currentTab)
    }
}

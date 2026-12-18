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
        guard abs(self.currentTabContentHeight - normalized) > 0.5 else { return }

        self.currentTabContentHeight = normalized
        self.popoverLayoutModel.recordTabContentHeight(normalized, for: tab)
    }

    func publishPreferredPanelHeight() {
        guard self.hasResolvedCurrentTabLayout else { return }

        self.popoverLayoutModel.requestPanelHeight(max(1, self.resolvedPanelHeight.rounded(.up)))
        self.popoverLayoutModel.recordResolvedPanelHeight(for: self.rootViewModel.currentTab)
    }
}

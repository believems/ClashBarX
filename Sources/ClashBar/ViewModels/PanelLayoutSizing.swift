import CoreGraphics

struct PanelLayoutBounds: Equatable, Sendable {
    let minPanelHeight: CGFloat
    let maxPanelHeight: CGFloat
}

enum PanelLayoutSizing {
    static func clampRequested(_ requested: CGFloat, bounds: PanelLayoutBounds) -> CGFloat {
        let minimum = min(bounds.minPanelHeight, bounds.maxPanelHeight)
        return min(bounds.maxPanelHeight, max(minimum, requested.rounded(.up)))
    }

    static func panelHeight(
        fixedSectionHeight: CGFloat,
        contentHeight: CGFloat,
        bounds: PanelLayoutBounds,
        modelResolvedHeight: CGFloat,
        hasResolved: Bool) -> CGFloat
    {
        guard hasResolved else {
            return self.clampRequested(modelResolvedHeight, bounds: bounds)
        }

        let available = max(0, bounds.maxPanelHeight - fixedSectionHeight)
        let rawTotal = fixedSectionHeight + min(max(1, contentHeight), available)
        return self.clampRequested(rawTotal, bounds: bounds)
    }

    static func scrollAreaHeight(resolvedPanelHeight: CGFloat, fixedSectionHeight: CGFloat) -> CGFloat {
        max(0, resolvedPanelHeight - fixedSectionHeight)
    }

    static func effectiveHeight(measured: CGFloat, remembered: CGFloat) -> CGFloat {
        measured > 0 ? measured : remembered
    }
}

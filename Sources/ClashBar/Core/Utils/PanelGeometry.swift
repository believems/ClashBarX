import AppKit

enum PanelAttachmentSide: Equatable {
    case left
    case right
}

struct PanelPlacement: Equatable {
    let frame: CGRect
    let lockedOriginX: CGFloat?
    let attachmentSide: PanelAttachmentSide?
}

struct MenuBarDropdownPlacementOptions {
    let horizontalPadding: CGFloat
    let verticalSpacing: CGFloat
    let screenPadding: CGFloat
    let lockedOriginX: CGFloat?
    let preserveHorizontalPosition: Bool
}

/// Windows whose visible surface is inset from the window frame (e.g. a transparent shadow margin).
/// Panels attached to their side should line up with the visible surface, not the window frame.
@MainActor
protocol VisualInsetReporting: AnyObject {
    var visualInset: CGFloat { get }
}

struct PanelAnchorContext {
    let visibleFrame: CGRect
    let anchorFrameOnScreen: CGRect
    let hostWindowFrame: CGRect?

    @MainActor
    static func resolve(for anchorView: NSView?) -> PanelAnchorContext? {
        guard
            let anchorView,
            let hostWindow = anchorView.window
        else {
            return nil
        }

        let screen = hostWindow.screen ?? NSScreen.main
        guard let screen else { return nil }

        let inset = (hostWindow as? VisualInsetReporting)?.visualInset ?? 0
        let anchorFrameInWindow = anchorView.convert(anchorView.bounds, to: nil)
        let anchorFrameOnScreen = hostWindow.convertToScreen(anchorFrameInWindow)

        return PanelAnchorContext(
            visibleFrame: screen.visibleFrame,
            anchorFrameOnScreen: anchorFrameOnScreen,
            hostWindowFrame: hostWindow.frame.insetBy(dx: inset, dy: inset))
    }

    static func menuBarAnchor(
        buttonContext: PanelAnchorContext?,
        clickLocation: CGPoint,
        screenFrame: CGRect,
        visibleFrame: CGRect) -> PanelAnchorContext
    {
        if let buttonContext, screenFrame.contains(buttonContext.anchorCenterOnScreen) {
            return PanelAnchorContext(
                visibleFrame: visibleFrame,
                anchorFrameOnScreen: buttonContext.anchorFrameOnScreen,
                hostWindowFrame: buttonContext.hostWindowFrame)
        }

        return PanelAnchorContext(
            visibleFrame: visibleFrame,
            anchorFrameOnScreen: CGRect(origin: clickLocation, size: .zero),
            hostWindowFrame: nil)
    }

    var anchorCenterOnScreen: CGPoint {
        CGPoint(x: self.anchorFrameOnScreen.midX, y: self.anchorFrameOnScreen.midY)
    }

    var statusBarBottomY: CGFloat {
        self.visibleFrame.maxY
    }

    func maximumHeightBelowMenuBar(screenPadding: CGFloat, verticalSpacing: CGFloat) -> CGFloat {
        let availableHeightBelowStatusBar = self.statusBarBottomY - self.visibleFrame.minY - screenPadding -
            verticalSpacing
        let visibleHeight = self.visibleFrame.height - screenPadding

        return max(1, min(availableHeightBelowStatusBar, visibleHeight).rounded(.down))
    }

    func menuBarDropdownPlacement(
        panelSize: CGSize,
        options: MenuBarDropdownPlacementOptions)
        -> PanelPlacement
    {
        let minX = self.visibleFrame.minX + options.horizontalPadding
        let maxX = self.visibleFrame.maxX - options.horizontalPadding - panelSize.width

        let centeredX = self.anchorFrameOnScreen.midX - panelSize.width / 2
        let stableX = options.preserveHorizontalPosition ? (options.lockedOriginX ?? centeredX) : centeredX
        let clampedX = min(max(stableX, minX), maxX)

        let anchorTopY = self.statusBarBottomY - options.verticalSpacing
        let minY = self.visibleFrame.minY + options.screenPadding
        let clampedY = max(minY, anchorTopY - panelSize.height)

        return PanelPlacement(
            frame: CGRect(origin: CGPoint(x: clampedX, y: clampedY), size: panelSize),
            lockedOriginX: clampedX,
            attachmentSide: nil)
    }

    /// 窗口四边带透明出血（阴影边距）时，贴菜单栏、居中于状态项的必须是玻璃而不是窗口矩形：
    /// 先按玻璃尺寸求摆放，再把窗口原点向左下退一份出血——窗口的透明出血带因此落在
    /// 菜单栏后面与屏幕内边距里，玻璃顶边正好贴菜单栏底边。
    func insetAnchoredDropdownPlacement(
        panelSize: CGSize,
        visualInset: CGFloat,
        options: MenuBarDropdownPlacementOptions)
        -> PanelPlacement
    {
        let inset = max(0, min(visualInset, min(panelSize.width, panelSize.height) / 2))
        let glassSize = CGSize(width: panelSize.width - inset * 2, height: panelSize.height - inset * 2)
        let glass = self.menuBarDropdownPlacement(panelSize: glassSize, options: options)
        let origin = CGPoint(x: glass.frame.minX - inset, y: glass.frame.minY - inset)

        return PanelPlacement(
            frame: CGRect(origin: origin, size: panelSize),
            lockedOriginX: glass.lockedOriginX.map { $0 - inset },
            attachmentSide: nil)
    }

    func sideAttachedPlacement(
        contentSize: CGSize,
        preferredWidth: CGFloat?,
        maximumHeight: CGFloat?,
        screenPadding: CGFloat,
        edgeOverlap: CGFloat)
        -> PanelPlacement?
    {
        guard let hostWindowFrame else { return nil }

        let contentWidth = preferredWidth ?? contentSize.width
        let panelWidth = min(max(1, contentWidth), self.visibleFrame.width - (screenPadding * 2))

        let preferredHeight: CGFloat = if let maximumHeight {
            min(contentSize.height, maximumHeight + (screenPadding * 2))
        } else {
            contentSize.height
        }
        let panelHeight = min(max(40, preferredHeight), self.visibleFrame.height - (screenPadding * 2))

        let rightAvailable = max(0, self.visibleFrame.maxX - hostWindowFrame.maxX)
        let leftAvailable = max(0, hostWindowFrame.minX - self.visibleFrame.minX)

        let attachmentSide: PanelAttachmentSide = if rightAvailable >= panelWidth {
            .right
        } else if leftAvailable >= panelWidth {
            .left
        } else {
            rightAvailable >= leftAvailable ? .right : .left
        }

        let sideAvailable = attachmentSide == .right ? rightAvailable : leftAvailable
        let resolvedPanelWidth = max(1, min(panelWidth, sideAvailable))
        let panelSize = CGSize(width: resolvedPanelWidth, height: panelHeight)

        let rawOriginX: CGFloat = switch attachmentSide {
        case .right:
            hostWindowFrame.maxX - edgeOverlap
        case .left:
            hostWindowFrame.minX - panelSize.width + edgeOverlap
        }
        let minX = self.visibleFrame.minX + screenPadding
        let maxX = self.visibleFrame.maxX - screenPadding - panelSize.width
        let clampedX = max(minX, min(rawOriginX, maxX))

        let desiredY = self.anchorFrameOnScreen.midY - panelSize.height / 2
        let minY = self.visibleFrame.minY + screenPadding
        let maxY = self.visibleFrame.maxY - screenPadding - panelSize.height
        let clampedY = max(minY, min(desiredY, maxY))

        return PanelPlacement(
            frame: CGRect(origin: CGPoint(x: clampedX, y: clampedY), size: panelSize),
            lockedOriginX: nil,
            attachmentSide: attachmentSide)
    }
}

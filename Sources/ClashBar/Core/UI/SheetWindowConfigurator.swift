import AppKit
import SwiftUI

/// Turns the sheet's own window transparent so the glass or material surface shows through.
///
/// SwiftUI gives `.sheet` an opaque window with a solid window-background fill; glass and material
/// both need a transparent window to reveal the content behind them. On macOS 26+ the system may
/// additionally draw an opaque backdrop (`NSVisualEffectView`) inside the sheet window, which
/// clearing the window background alone does not remove; the probe disables those backdrops too.
/// The probe is zero-sized and layout-neutral, and only touches the window it lives in (the sheet),
/// never the main panel.
struct SheetWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> SheetWindowProbeView {
        SheetWindowProbeView()
    }

    func updateNSView(_ nsView: SheetWindowProbeView, context: Context) {
        nsView.applyTransparentWindow()
    }
}

final class SheetWindowProbeView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        self.applyTransparentWindow()
        // The system backdrop may be installed after the probe moves to the window; re-apply
        // once at the end of the same runloop turn (idempotent).
        DispatchQueue.main.async { [weak self] in
            self?.applyTransparentWindow()
        }
    }

    func applyTransparentWindow() {
        guard let window = self.window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        self.disableSystemBackdrop()
    }

    /// Only the 26+ glass path clears backdrops: on the material path (older systems or the
    /// forceMaterial fallback) SwiftUI's own material may be backed by `NSVisualEffectView`,
    /// which must keep drawing. The five sheets' content contains no effect views of its own.
    private func disableSystemBackdrop() {
        guard #available(macOS 26.0, *),
              SheetSurfacePolicy.resolve(for: ProcessInfo.processInfo.operatingSystemVersion) == .glass,
              let root = self.window?.contentView
        else { return }
        Self.visit(root) { view in
            guard let effect = view as? NSVisualEffectView else { return }
            if self.isDescendant(of: effect) {
                // A backdrop that carries the sheet content must stay visible; sample behind
                // the window instead of drawing an opaque fill.
                effect.state = .inactive
                effect.blendingMode = .behindWindow
                effect.material = .underWindowBackground
            } else {
                effect.alphaValue = 0
            }
        }
    }

    @available(macOS 26.0, *)
    private static func visit(_ view: NSView, _ body: (NSView) -> Void) {
        body(view)
        // Glass containers (our B1 container and any system glass) manage their own internals;
        // do not descend into their subtrees.
        if view is NSGlassEffectView { return }
        for subview in view.subviews {
            self.visit(subview, body)
        }
    }
}

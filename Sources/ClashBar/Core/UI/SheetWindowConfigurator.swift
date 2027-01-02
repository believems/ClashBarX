import AppKit
import SwiftUI

/// Turns the sheet's own window transparent so the glass or material surface shows through.
///
/// SwiftUI gives `.sheet` an opaque window with a solid window-background fill; glass and material
/// both need a transparent window to reveal the content behind them. The probe is zero-sized and
/// layout-neutral, and only touches the window it lives in (the sheet), never the main panel.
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
    }

    func applyTransparentWindow() {
        guard let window = self.window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
    }
}

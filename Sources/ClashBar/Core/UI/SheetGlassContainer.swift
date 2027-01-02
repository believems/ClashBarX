import AppKit
import SwiftUI

/// Dismiss proxy for content hosted across the B1 hosting boundary. The system `\.dismiss`
/// environment key is read-only (verified against SDK 27.3), so the sheet's real dismiss action
/// cannot be re-injected directly; the B1 forwarding layer captures it in this proxy instead.
/// Nil outside the B1 path, where content keeps using the system dismiss unchanged. The closure
/// is wrapped in a struct because `@Entry` warns on bare closure value types.
struct SheetDismissProxy {
    let dismiss: () -> Void

    func callAsFunction() {
        self.dismiss()
    }
}

extension EnvironmentValues {
    @Entry var sheetDismissProxy: SheetDismissProxy?
}

/// Fallback B1 (SHEET_SURFACE_SPEC §2): hosts sheet content inside AppKit's own Liquid Glass,
/// the same container structure as the main panel (`PanelGlassContainerController`). Crossing
/// into the inner hosting view drops the SwiftUI environment, so this layer re-injects the
/// sheets' actual dependencies (`appViewModel`, and `dismiss` for the remote machine manager)
/// before embedding. The window probe and presentation modifiers stay on the outer content.
@available(macOS 26.0, *)
struct SheetGlassSurface<Content: View>: View {
    @EnvironmentObject private var appViewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss

    let cornerRadius: CGFloat
    let content: Content

    var body: some View {
        SheetGlassContainer(
            cornerRadius: self.cornerRadius,
            content: self.content
                .environmentObject(self.appViewModel)
                .environment(\.sheetDismissProxy, SheetDismissProxy(dismiss: { self.dismiss() })))
            .background(SheetWindowConfigurator().frame(width: 0, height: 0))
            .presentationBackground(.clear)
            .presentationCornerRadius(self.cornerRadius)
    }
}

/// Glass container representable: the inner hosting view is the glass's `contentView`, and the
/// sheet size is the hosting view's `fittingSize` so the five sheets keep their content sizes.
@available(macOS 26.0, *)
struct SheetGlassContainer<Content: View>: NSViewRepresentable {
    let cornerRadius: CGFloat
    let content: Content
    /// Inner ideal-size changes (hint rows appearing, preflight cards) never reach the outer
    /// SwiftUI on their own; recording them here re-triggers `sizeThatFits` so the sheet resizes.
    @State private var reportedSize: CGSize = .zero

    func makeNSView(context: Context) -> SheetGlassContainerView<Content> {
        let view = SheetGlassContainerView(cornerRadius: self.cornerRadius, rootView: self.content)
        view.hostingView.onIdealSizeChange = { size in
            if self.reportedSize != size {
                self.reportedSize = size
            }
        }
        return view
    }

    func updateNSView(_ nsView: SheetGlassContainerView<Content>, context: Context) {
        nsView.hostingView.rootView = self.content
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsView: SheetGlassContainerView<Content>,
        context: Context) -> CGSize?
    {
        let fitting = nsView.hostingView.fittingSize
        return fitting == .zero ? self.reportedSize : fitting
    }
}

@available(macOS 26.0, *)
final class SheetGlassContainerView<Content: View>: NSView {
    let hostingView: SheetContentHostingView<Content>
    private let glass: NSGlassEffectView

    init(cornerRadius: CGFloat, rootView: Content) {
        self.hostingView = SheetContentHostingView(rootView: rootView)
        self.glass = NSGlassEffectView()
        super.init(frame: .zero)
        self.glass.cornerRadius = cornerRadius
        self.glass.style = .regular
        self.hostingView.sizingOptions = [.intrinsicContentSize]
        self.hostingView.autoresizingMask = [.width, .height]
        self.glass.contentView = self.hostingView
        self.glass.autoresizingMask = [.width, .height]
        self.addSubview(self.glass)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        self.glass.frame = self.bounds
    }
}

/// Hosting view that reports ideal-size changes: with `.intrinsicContentSize` sizing SwiftUI
/// invalidates the intrinsic size whenever the content's ideal size changes, which is the hook
/// the container uses to keep the sheet window sized to its content.
@available(macOS 26.0, *)
final class SheetContentHostingView<Content: View>: NSHostingView<Content> {
    var onIdealSizeChange: ((CGSize) -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        self.reportIdealSize()
    }

    override func layout() {
        super.layout()
        self.reportIdealSize()
    }

    private func reportIdealSize() {
        let size = self.fittingSize
        guard size.width > 0, size.height > 0 else { return }
        self.onIdealSizeChange?(size)
    }
}

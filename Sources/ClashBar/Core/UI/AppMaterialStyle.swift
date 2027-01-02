import Foundation
import SwiftUI

enum AppSurfaceFallbackStyle {
    case material(Material)
    case color(Color)
}

enum SheetSurfaceStyle {
    case glass
    case material
}

enum SheetSurfacePolicy {
    static let defaultCornerRadius: CGFloat = MenuBarLayoutTokens.panelCornerRadius
    static let strokeWidth: CGFloat = MenuBarLayoutTokens.stroke
    /// Fallback A (SHEET_SURFACE_SPEC §2): flip to true to force material on every system.
    static let forceMaterial = false
    /// Fallback B1 (SHEET_SURFACE_SPEC §2): true hosts 26+ sheets in an `NSGlassEffectView`
    /// container (the main panel's structure); flip to false to return to SwiftUI `glassEffect`.
    static let useGlassContainer = true

    static func resolve(
        for version: OperatingSystemVersion,
        forceMaterial: Bool = Self.forceMaterial) -> SheetSurfaceStyle
    {
        if forceMaterial { return .material }
        return version.majorVersion >= 26 ? .glass : .material
    }
}

struct AppMaterialSurface: View {
    let cornerRadius: CGFloat
    let fallbackStyle: AppSurfaceFallbackStyle
    let stroke: Color
    var lineWidth: CGFloat = MenuBarLayoutTokens.stroke

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: self.cornerRadius, style: .continuous)

        Group {
            switch self.fallbackStyle {
            case let .material(material):
                shape.fill(material)
            case let .color(color):
                shape.fill(color)
            }
        }
        .overlay {
            shape.stroke(self.stroke, lineWidth: self.lineWidth)
        }
    }
}

extension View {
    /// Root panel surface. On macOS 26+ the window itself is an `NSGlassEffectView`
    /// (see `PanelGlassContainerController`), so only older systems need a SwiftUI background.
    @ViewBuilder
    func rootPanelSurface(cornerRadius: CGFloat, stroke: Color) -> some View {
        if #available(macOS 26.0, *) {
            self
        } else {
            self.panelSurface(cornerRadius: cornerRadius, stroke: stroke)
        }
    }

    /// Floating panel surface: Liquid Glass on macOS 26+, translucent material before that.
    @ViewBuilder
    func panelSurface(cornerRadius: CGFloat, stroke: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            self
                .glassEffect(.regular, in: shape)
                .overlay(shape.strokeBorder(stroke.opacity(0.5), lineWidth: MenuBarLayoutTokens.stroke))
        } else {
            self.background(
                AppMaterialSurface(
                    cornerRadius: cornerRadius,
                    fallbackStyle: .material(.regularMaterial),
                    stroke: stroke))
        }
    }

    /// Unified sheet surface, matching the main panel. On macOS 26+ the content is hosted in an
    /// AppKit glass container (B1, the main panel's container structure) with the sheets'
    /// environment re-injected; `SheetSurfacePolicy.useGlassContainer = false` returns to the
    /// SwiftUI `glassEffect` chain. Older systems use translucent material. The window probe makes
    /// the sheet window transparent; the presentation modifiers clear SwiftUI's own presentation
    /// background and request the panel corner radius.
    @ViewBuilder
    func sheetSurface(
        cornerRadius: CGFloat = SheetSurfacePolicy.defaultCornerRadius,
        stroke: Color) -> some View
    {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let style = SheetSurfacePolicy.resolve(for: ProcessInfo.processInfo.operatingSystemVersion)

        if #available(macOS 26.0, *), style == .glass {
            if SheetSurfacePolicy.useGlassContainer {
                SheetGlassSurface(cornerRadius: cornerRadius, content: self)
            } else {
                self
                    .background(SheetWindowConfigurator().frame(width: 0, height: 0))
                    .presentationBackground(.clear)
                    .presentationCornerRadius(cornerRadius)
                    .glassEffect(.regular, in: shape)
            }
        } else if #available(macOS 13.3, *) {
            self
                .background(SheetWindowConfigurator().frame(width: 0, height: 0))
                .presentationBackground(.clear)
                .presentationCornerRadius(cornerRadius)
                .background(shape.fill(.regularMaterial))
                .overlay(shape.strokeBorder(stroke, lineWidth: SheetSurfacePolicy.strokeWidth))
        } else {
            self
                .background(SheetWindowConfigurator().frame(width: 0, height: 0))
                .background(shape.fill(.regularMaterial))
                .overlay(shape.strokeBorder(stroke, lineWidth: SheetSurfacePolicy.strokeWidth))
        }
    }

    @ViewBuilder
    func appBorderedButtonStyle(prominent: Bool = false) -> some View {
        if prominent {
            self.buttonStyle(.borderedProminent)
        } else {
            // Native .bordered renders as a bright gray block on the dark glass panel; a faint
            // neutral surface matches the panel's other controls.
            self.buttonStyle(PanelButtonStyle())
        }
    }

    /// `.sheet` with the unified sheet surface applied outside the content. New sheets must use
    /// this wrapper instead of bare `.sheet` so they inherit the panel-matching background.
    func appSheet(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> some View) -> some View
    {
        self.sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content().sheetSurface(stroke: self.nativeSeparator)
        }
    }

    func appSheet<Item: Identifiable>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> some View) -> some View
    {
        self.sheet(item: item, onDismiss: onDismiss) { item in
            content(item).sheetSurface(stroke: self.nativeSeparator)
        }
    }
}

protocol TranslatingView: View {
    var appViewModel: AppViewModel { get }
}

extension TranslatingView {
    var language: AppLanguage {
        appViewModel.uiLanguage
    }

    func tr(_ key: String) -> String {
        L10n.t(key, language: self.language)
    }

    func tr(_ key: String, _ args: CVarArg...) -> String {
        L10n.t(key, language: self.language, args: args)
    }
}

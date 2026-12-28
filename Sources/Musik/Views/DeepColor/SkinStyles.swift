import AppKit
import SwiftUI

struct SkinStyle: ShapeStyle {
    let color: KeyPath<DeepColorTheme, OKLabColor> & Sendable
    let opacity: Double
    let fallback: AnyShapeStyle

    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        guard let theme = environment.deepColorTheme, theme.source == .skin else { return self.fallback }
        return AnyShapeStyle(theme[keyPath: self.color].color.opacity(self.opacity))
    }
}

extension ShapeStyle where Self == SkinStyle {
    static func skin(
        _ color: KeyPath<DeepColorTheme, OKLabColor> & Sendable,
        opacity: Double = 1,
        else fallback: some ShapeStyle
    ) -> SkinStyle {
        SkinStyle(color: color, opacity: opacity, fallback: AnyShapeStyle(fallback))
    }

    static func skinSurface(else fallback: some ShapeStyle) -> SkinStyle {
        .skin(\.surface, opacity: DeepColorTheme.surfaceOpacity, else: fallback)
    }

    static var skinPrimary: SkinStyle {
        .skin(\.primary, else: .primary)
    }

    static var skinSecondary: SkinStyle {
        .skin(\.secondary, else: .secondary)
    }

    static var skinTertiary: SkinStyle {
        .skin(\.tertiary, else: .tertiary)
    }
}

extension View {
    func skinPopover() -> some View {
        self
            .foregroundStyle(.skinPrimary)
            .background { SkinBackdrop().ignoresSafeArea() }
    }

    func stockSheet() -> some View {
        self
            .environment(\.deepColorTheme, nil)
            .environment(\.winampSkin, nil)
            .tint(nil)
            .transformEnvironment(\.colorScheme) { scheme in
                if ThemeStore.shared.activeSkin != nil {
                    scheme = NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
                }
            }
            .background { WindowAccessor { $0.appearanceSource = NSApplication.shared } }
    }
}

extension DeepColorTheme? {
    var skinAccent: Color {
        guard let self, self.source == .skin else { return PackageResourceLookup.brandAccent }
        return self.accent.color
    }
}

private struct SkinBackdrop: View {
    @Environment(\.deepColorTheme) private var theme

    var body: some View {
        if let theme, theme.source == .skin {
            theme.base.color
        }
    }
}

struct WindowScheme: NSViewRepresentable {
    let scheme: ColorScheme?

    func makeNSView(context _: Context) -> WindowAccessorView {
        WindowAccessorView()
    }

    func updateNSView(_ view: WindowAccessorView, context _: Context) {
        let name: NSAppearance.Name? = self.scheme.map { $0 == .dark ? .darkAqua : .aqua }
        let apply: @MainActor (NSWindow) -> Void = { window in
            guard window.appearance?.name != name else { return }
            window.appearance = name.flatMap(NSAppearance.init(named:))
        }
        view.onWindow = apply
        view.window.map(apply)
    }
}

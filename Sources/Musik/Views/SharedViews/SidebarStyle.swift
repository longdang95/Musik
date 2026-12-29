import SwiftUI

struct SidebarMetrics {
    static let gap: CGFloat = 6
    static let listMargin: CGFloat = 10
    static let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)

    let rowHeight: CGFloat
    let iconWidth: CGFloat
    let iconSize: CGFloat
    let textSize: CGFloat
}

extension SidebarMetrics {
    init(_ size: SidebarRowSize, _ text: TextMetrics = .standard) {
        let standard = switch size {
        case .small: SidebarMetrics(rowHeight: 24, iconWidth: 18, iconSize: 12, textSize: 11)
        case .large: SidebarMetrics(rowHeight: 34, iconWidth: 24, iconSize: 17, textSize: 15)
        default: SidebarMetrics(rowHeight: 28, iconWidth: 20, iconSize: 14, textSize: 13)
        }
        self.init(
            rowHeight: text.scaled(standard.rowHeight), iconWidth: text.scaled(standard.iconWidth),
            iconSize: text.points(standard.iconSize), textSize: text.points(standard.textSize)
        )
    }
}

struct SidebarPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !self.reduceMotion ? 0.985 : 1)
            .opacity(configuration.isPressed ? (self.reduceMotion ? 0.8 : 0.94) : 1)
            .animation(self.reduceMotion ? nil : .smooth(duration: configuration.isPressed ? 0.25 : 0.45), value: configuration.isPressed)
    }
}

extension ShapeStyle where Self == ArtworkTextStyle {
    static var sidebarCaption: ArtworkTextStyle {
        ArtworkTextStyle(color: \.tertiary, fallback: .secondary)
    }
}

extension View {
    func sidebarChrome(isSelected: Bool = false) -> some View {
        self.modifier(SidebarChrome(isSelected: isSelected))
    }

    func sidebarListRow() -> some View {
        self.modifier(SidebarListRow())
    }
}

private struct SidebarListRow: ViewModifier {
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        content
            .padding(.vertical, self.skin == nil ? SidebarMetrics.gap / 2 : 0)
            .listRowInsets(EdgeInsets(top: 0, leading: -SidebarMetrics.listMargin, bottom: 0, trailing: -SidebarMetrics.listMargin))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

private struct SidebarChrome: ViewModifier {
    let isSelected: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.winampSkin) private var skin
    @State private var isHovering = false

    func body(content: Content) -> some View {
        if self.skin == nil {
            self.highlighted(content)
        } else {
            content
        }
    }

    private func highlighted(_ content: Content) -> some View {
        content
            .background { self.surface }
            .contentShape(SidebarMetrics.shape)
            .onHover { self.isHovering = $0 }
            .animation(self.reduceMotion ? nil : AppAnimation.quick, value: self.isHovering)
            .animation(self.reduceMotion ? nil : .smooth(duration: 0.3), value: self.isSelected)
    }

    @ViewBuilder
    private var surface: some View {
        if self.isSelected {
            SidebarSelection()
        } else if self.isHovering {
            SidebarMetrics.shape
                .fill(.artworkPrimary)
                .opacity(self.colorScheme == .light ? 0.05 : 0.07)
        }
    }
}

struct SidebarSelection: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.deepColorTheme) private var theme
    @Environment(\.usesLegacyMacOS15UI) private var usesLegacyMacOS15UI

    var body: some View {
        self.surface
            .overlay {
                if self.contrast == .increased {
                    SidebarMetrics.shape.strokeBorder(.artworkPrimary)
                }
            }
    }

    @ViewBuilder
    private var surface: some View {
        let themed = self.theme?.surface.color.opacity(DeepColorTheme.surfaceOpacity)
        let isLight = self.colorScheme == .light
        if !self.usesLegacyMacOS15UI, #available(macOS 26.0, *) {
            SidebarMetrics.shape
                .inset(by: 1)
                .fill(themed ?? (isLight ? .white : .clear))
                .glassEffect(.regular, in: SidebarMetrics.shape)
        } else {
            SidebarMetrics.shape
                .fill(themed ?? .white.opacity(isLight ? 0.9 : 0.14))
                .strokeBorder(Color.primary.opacity(isLight ? 0.1 : 0.14), lineWidth: 0.5)
        }
    }
}

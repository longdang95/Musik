import SwiftUI

struct SourceToggleView: View {
    private static let inset: CGFloat = 2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.winampSkin) private var skin
    @Environment(YouTubePlayerService.self) private var youtubePlayer
    @State private var settings = SettingsManager.shared

    var body: some View {
        Group {
            if let skin {
                HStack(spacing: 4) {
                    ForEach(AppSource.allCases) { source in
                        self.segment(for: source) {
                            Text(source.displayName).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(WinampButtonStyle(skin: skin, isOn: self.settings.appSource == source))
                    }
                }
            } else {
                self.stockToggle
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.SourceToggle.container)
    }

    private var stockToggle: some View {
        HStack(spacing: Self.inset) {
            ForEach(AppSource.allCases) { source in
                self.segment(for: source) { self.stockLabel(for: source) }
                    .buttonStyle(SidebarPressStyle())
            }
        }
        .background {
            GeometryReader { proxy in
                SidebarSelection()
                    .frame(width: (proxy.size.width - Self.inset) / 2)
                    .frame(maxWidth: .infinity, alignment: self.settings.appSource == .music ? .leading : .trailing)
            }
        }
        .padding(Self.inset)
        .modifier(SourceToggleTrack(shape: RoundedRectangle(cornerRadius: 8 + Self.inset, style: .continuous)))
    }

    private func stockLabel(for source: AppSource) -> some View {
        let isSelected = self.settings.appSource == source
        let metrics = SidebarMetrics(self.rowSize)
        return HStack(spacing: SidebarMetrics.gap) {
            Image(systemName: source.icon)
                .font(.system(size: metrics.iconSize - 2))
                .foregroundStyle(isSelected && self.appearsActive ? AnyShapeStyle(.artworkAccent) : AnyShapeStyle(.sidebarCaption))
                .accessibilityHidden(true)
            Text(source.displayName)
                .font(.system(size: metrics.textSize))
                .foregroundStyle(isSelected ? .artworkPrimary : .sidebarCaption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, SidebarMetrics.gap)
        .frame(maxWidth: .infinity, minHeight: metrics.rowHeight)
        .contentShape(SidebarMetrics.shape)
    }

    private func segment(for source: AppSource, @ViewBuilder label: () -> some View) -> some View {
        Button(action: { self.select(source) }, label: label)
            .accessibilityIdentifier(AccessibilityID.SourceToggle.segment(for: source))
            .accessibilityLabel(source.displayName)
            .accessibilityAddTraits(self.settings.appSource == source ? [.isSelected] : [])
            .help(
                source == .music
                    ? String(localized: "Switch to YouTube Music")
                    : String(localized: "Switch to YouTube")
            )
    }

    private func select(_ source: AppSource) {
        guard self.settings.appExperience.showsSourceToggle,
              self.settings.appSource != source
        else { return }

        if source == .music {
            self.youtubePlayer.prepareForSourceSwitch()
        }
        withAnimation(self.reduceMotion ? nil : .smooth(duration: 0.3)) {
            self.settings.appSource = source
        }
        HapticService.navigation()
        DiagnosticsLogger.ui.info("Source toggled to \(source.rawValue)")
    }
}

private struct SourceToggleTrack: ViewModifier {
    let shape: RoundedRectangle

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.deepColorTheme) private var theme

    func body(content: Content) -> some View {
        let isLight = self.colorScheme == .light
        let hasDarkSelection = self.theme.map { $0.surface.luminance < $0.base.luminance } ?? false
        let fill: Color = isLight ? (hasDarkSelection ? .white.opacity(0.5) : .black.opacity(0.06)) : .black.opacity(0.26)
        content
            .background {
                self.shape.fill(fill)
            }
            .overlay {
                self.shape
                    .strokeBorder(.artworkPrimary, lineWidth: self.contrast == .increased ? 1 : 0.5)
                    .opacity(self.contrast == .increased ? 1 : isLight ? 0.16 : 0.2)
                    .allowsHitTesting(false)
            }
    }
}

extension AccessibilityID {
    enum SourceToggle {
        static let container = "sidebar.sourceToggle"

        static func segment(for source: AppSource) -> String {
            "sidebar.sourceToggle.\(source.rawValue)"
        }
    }
}

#Preview {
    SourceToggleView()
        .frame(width: 220)
        .padding()
}

import AppKit
import SwiftUI

struct TextMetrics: Hashable {
    static let standard = TextMetrics(size: .standard)
    private static let widestPanel: CGFloat = 400

    let size: TextSize

    var isStandard: Bool {
        self.size == .standard
    }

    var minimumScaleFactor: CGFloat {
        min(1, 1 / self.size.factor)
    }

    func scaled(_ length: CGFloat) -> CGFloat {
        self.isStandard ? length : (length * self.size.factor).rounded()
    }

    func points(_ standard: CGFloat) -> CGFloat {
        self.isStandard ? standard : (standard * self.size.factor * 2).rounded() / 2
    }

    func font(_ standard: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: self.points(standard), weight: weight)
    }

    func font(_ style: Font.TextStyle) -> Font {
        guard !self.isStandard else { return .system(style) }
        return .system(size: self.points(NSFont.preferredFont(forTextStyle: style.appKitStyle).pointSize), weight: style == .headline ? .bold : .regular)
    }

    func panelWidth(_ standard: CGFloat) -> CGFloat {
        max(standard, min(self.scaled(standard), Self.widestPanel))
    }
}

private extension Font.TextStyle {
    var appKitStyle: NSFont.TextStyle {
        switch self {
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .caption: .caption1
        default: .body
        }
    }
}

extension EnvironmentValues {
    @Entry var textMetrics: TextMetrics = .standard
}

extension View {
    func textSize(_ area: KeyPath<TextSizes, TextSize>) -> some View {
        self.modifier(TextSizeArea(area: area))
    }

    func fitsSidebar(_ title: String, _ metrics: TextMetrics) -> some View {
        self.lineLimit(metrics.size.factor > 1 && title.contains(" ") ? 2 : 1).minimumScaleFactor(metrics.minimumScaleFactor)
    }

    func column(_ width: CGFloat, _ metrics: TextMetrics) -> some View {
        self.frame(minWidth: metrics.isStandard ? width : 0, maxWidth: metrics.scaled(width), alignment: .leading)
    }
}

private struct TextSizeArea: ViewModifier {
    let area: KeyPath<TextSizes, TextSize>
    @State private var settings = SettingsManager.shared

    func body(content: Content) -> some View {
        content.environment(\.textMetrics, TextMetrics(size: self.settings.textSizes[keyPath: self.area]))
    }
}

import SwiftUI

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

    func numberColumn(_ width: CGFloat, _ metrics: TextMetrics, alignment: Alignment = .trailing) -> some View {
        self
            .fixedSize(horizontal: !metrics.isStandard, vertical: false)
            .frame(minWidth: metrics.scaled(width), maxWidth: metrics.isStandard ? width : nil, alignment: alignment)
    }

    func fitsHeader(_ metrics: TextMetrics) -> some View {
        self.lineLimit(metrics.isStandard ? nil : 1).minimumScaleFactor(metrics.minimumScaleFactor)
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

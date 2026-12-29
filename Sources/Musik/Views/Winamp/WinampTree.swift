import SwiftUI

struct WinampTreeRow: View {
    private static let indent: CGFloat = 14

    let title: String
    let isSelected: Bool
    let isNested: Bool
    let skin: WinampSkin

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.textMetrics) private var textMetrics

    var body: some View {
        let metrics = WinampTreeMetrics(self.rowSize, self.textMetrics)
        let colors = self.skin.windowColors.list
        Text(self.title)
            .font(.system(size: metrics.textSize))
            .foregroundStyle(Color(cgColor: (self.isSelected ? colors.currentText : colors.text).cgColor))
            .lineLimit(1)
            .minimumScaleFactor(self.textMetrics.minimumScaleFactor)
            .truncationMode(.tail)
            .padding(.leading, WinampTreeMetrics.margin + (self.isNested ? Self.indent : 0))
            .padding(.trailing, WinampTreeMetrics.margin)
            .frame(maxWidth: .infinity, minHeight: metrics.rowHeight, alignment: .leading)
            .background {
                if self.isSelected {
                    Rectangle()
                        .fill(Color(cgColor: colors.selection.cgColor))
                        .strokeBorder(Color(cgColor: colors.text.cgColor), lineWidth: self.contrast == .increased ? 1 : 0)
                }
            }
            .contentShape(.rect)
    }
}

struct WinampTreeHeader: View {
    let title: String
    let isCollapsed: Bool
    let skin: WinampSkin

    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.textMetrics) private var textMetrics

    var body: some View {
        let metrics = WinampTreeMetrics(self.rowSize, self.textMetrics)
        HStack(spacing: 4) {
            Image(systemName: "arrowtriangle.down.fill")
                .font(self.textMetrics.font(6))
                .rotationEffect(.degrees(self.isCollapsed ? -90 : 0))
                .flipsForRightToLeftLayoutDirection(true)
                .frame(width: self.textMetrics.scaled(8))
                .accessibilityHidden(true)
            Text(self.title)
                .font(.system(size: metrics.textSize, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(self.textMetrics.minimumScaleFactor)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color(cgColor: self.skin.windowColors.list.secondaryText.cgColor))
        .padding(.leading, WinampTreeMetrics.margin)
        .frame(minHeight: metrics.rowHeight)
        .contentShape(.rect)
    }
}

struct WinampTreeMetrics {
    static let margin: CGFloat = 8

    let rowHeight: CGFloat
    let textSize: CGFloat

    init(_ size: SidebarRowSize, _ text: TextMetrics) {
        let stock = SidebarMetrics(size)
        self.rowHeight = text.scaled(stock.rowHeight - 8)
        self.textSize = text.points(stock.textSize - 1)
    }
}

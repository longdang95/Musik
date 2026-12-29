import SwiftUI

struct MusikSidebarRow: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    var isNested = true
    let action: () -> Void

    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.textMetrics) private var textMetrics
    @Environment(\.winampSkin) private var skin

    var body: some View {
        Button(action: self.action) {
            if let skin {
                WinampTreeRow(title: self.title, isSelected: self.isSelected, isNested: self.isNested, skin: skin)
            } else {
                self.label
            }
        }
        .buttonStyle(SidebarPressStyle())
        .sidebarListRow()
        .accessibilityAddTraits(self.isSelected ? .isSelected : [])
    }

    private var label: some View {
        let metrics = SidebarMetrics(self.rowSize, self.textMetrics)
        return HStack(spacing: SidebarMetrics.gap) {
            Image(systemName: self.systemImage)
                .font(.system(size: metrics.iconSize))
                .foregroundStyle(self.appearsActive ? AnyShapeStyle(.artworkAccent) : AnyShapeStyle(.artworkSecondary))
                .frame(width: metrics.iconWidth)
                .accessibilityHidden(true)
            Text(self.title)
                .font(.system(size: metrics.textSize))
                .foregroundStyle(.artworkPrimary)
                .lineLimit(1)
                .minimumScaleFactor(self.textMetrics.minimumScaleFactor)
                .truncationMode(.tail)
        }
        .padding(.horizontal, SidebarMetrics.gap)
        .frame(maxWidth: .infinity, minHeight: metrics.rowHeight, alignment: .leading)
        .sidebarChrome(isSelected: self.isSelected)
    }
}

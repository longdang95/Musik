import SwiftUI

struct CollapsibleSidebarSection<Rows: View, Accessory: View>: View {
    let section: SidebarSection
    @ViewBuilder let rows: () -> Rows
    @ViewBuilder let accessory: () -> Accessory

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.winampSkin) private var skin
    @Environment(\.textMetrics) private var metrics
    @State private var settings = SettingsManager.shared

    var body: some View {
        HStack(spacing: 0) {
            self.disclosure
            self.accessory()
        }
        .sidebarChrome()
        .padding(.top, self.skin == nil ? SidebarMetrics.gap : 3)
        .sidebarListRow()
        if !self.isCollapsed {
            self.rows()
        }
    }

    private var isCollapsed: Bool {
        self.settings.collapsedSidebarSections.contains(self.section)
    }

    private var disclosure: some View {
        Button(action: self.toggle) {
            if let skin {
                WinampTreeHeader(title: self.section.title, isCollapsed: self.isCollapsed, skin: skin)
            } else {
                self.label
            }
        }
        .buttonStyle(SidebarPressStyle())
        .foregroundStyle(.artworkSecondary)
        .accessibilityLabel(self.section.title)
        .accessibilityValue(self.isCollapsed ? String(localized: "Collapsed") : String(localized: "Expanded"))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(AccessibilityID.Sidebar.section(self.section))
    }

    private var label: some View {
        HStack(spacing: SidebarMetrics.gap) {
            Image(systemName: "chevron.down")
                .font(self.metrics.font(8, weight: .semibold))
                .rotationEffect(.degrees(self.isCollapsed ? -90 : 0))
                .flipsForRightToLeftLayoutDirection(true)
                .frame(width: self.metrics.scaled(12))
                .accessibilityHidden(true)
            Text(self.section.title)
                .font(self.metrics.font(11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(self.metrics.minimumScaleFactor)
            Spacer(minLength: SidebarMetrics.gap)
        }
        .padding(.leading, SidebarMetrics.gap)
        .frame(minHeight: self.metrics.scaled(24))
        .contentShape(Rectangle())
    }

    private func toggle() {
        withAnimation(self.reduceMotion ? nil : AppAnimation.smooth) {
            self.settings.collapsedSidebarSections.formSymmetricDifference([self.section])
        }
    }
}

extension CollapsibleSidebarSection where Accessory == EmptyView {
    init(section: SidebarSection, @ViewBuilder rows: @escaping () -> Rows) {
        self.init(section: section, rows: rows, accessory: { EmptyView() })
    }
}

struct SidebarHeaderIcon: View {
    let systemImage: String

    @Environment(\.winampSkin) private var skin
    @Environment(\.textMetrics) private var metrics
    @State private var isHovering = false

    var body: some View {
        Image(systemName: self.systemImage)
            .font(self.metrics.font(11, weight: .medium))
            .foregroundStyle(self.isHovering ? .artworkPrimary : .artworkSecondary)
            .frame(width: self.metrics.scaled(26), height: self.metrics.scaled(self.skin == nil ? 24 : 20))
            .contentShape(Rectangle())
            .onHover { self.isHovering = $0 }
    }
}

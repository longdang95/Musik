import SwiftUI

struct SidebarFooterView: View {
    @State private var settings = SettingsManager.shared

    var body: some View {
        if self.settings.appExperience.showsSourceToggle {
            SourceToggleView()
                .padding(.horizontal, SidebarMetrics.gap)
                .padding(.bottom, 8)
        }
    }
}

extension View {
    func sidebarSurface() -> some View {
        self.modifier(SidebarSurface())
    }
}

private struct SidebarSurface: ViewModifier {
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        if self.skin == nil {
            content
                .listStyle(.sidebar)
                .safeAreaPadding(.bottom, 12)
                .mask {
                    VStack(spacing: 0) {
                        Rectangle()
                            .ignoresSafeArea(edges: [.top, .horizontal])
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 20)
                    }
                }
                .compatTranslucentSidebar()
        } else {
            content
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
        }
    }
}

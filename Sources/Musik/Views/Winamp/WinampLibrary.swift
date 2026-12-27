import SwiftUI

struct WinampLibrary: View {
    static let sidebarWidth: CGFloat = 200

    let model: MainWindowModel
    let skin: WinampSkin

    var body: some View {
        VStack(spacing: 4) {
            WinampLibraryToolbar(model: self.model, skin: self.skin)
            HStack(spacing: 6) {
                Sidebar(model: self.model)
                    .safeAreaInset(edge: .bottom, spacing: 0) { SidebarFooterView() }
                    .frame(width: Self.sidebarWidth)
                    .winampPane(self.skin)
                MusicDetail(model: self.model)
                    .winampPane(self.skin)
            }
        }
        .padding(4)
        .background(Color(cgColor: self.skin.windowColors.background.cgColor))
        .environment(\.winampSkin, self.skin)
        .id(ObjectIdentifier(self.model.pages))
    }
}

struct WinampLibraryToolbar: View {
    let model: MainWindowModel
    let skin: WinampSkin

    var body: some View {
        HStack(spacing: 16) {
            self.button(String(localized: "Back"), systemImage: "chevron.backward", action: self.model.goBack)
                .disabled(self.model.openPath.isEmpty)
                .accessibilityIdentifier(AccessibilityID.MainWindow.backButton)
            Spacer()
            self.button(String(localized: "Search"), systemImage: "magnifyingglass", action: self.model.activateSearch)
            if self.model.supportsCommandBar {
                self.button(String(localized: "Command Bar"), systemImage: "sparkles", action: self.model.presentCommandBar)
                    .accessibilityIdentifier(AccessibilityID.MainWindow.aiButton)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
        .foregroundStyle(Color(cgColor: self.skin.windowColors.text.cgColor))
    }

    private func button(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: systemImage, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 12))
    }
}

private extension View {
    func winampPane(_ skin: WinampSkin) -> some View {
        self.modifier(WinampPane(divider: Color(cgColor: skin.windowColors.divider.cgColor)))
    }
}

private struct WinampPane: ViewModifier {
    let divider: Color
    @Environment(\.deepColorTheme) private var theme

    func body(content: Content) -> some View {
        content
            .frame(maxHeight: .infinity)
            .background(self.theme?.base.color)
            .clipped()
            .overlay { Rectangle().strokeBorder(self.divider).allowsHitTesting(false) }
    }
}

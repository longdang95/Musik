import SwiftUI

struct ThemesSettingsView: View {
    @State private var store = ThemeStore.shared

    var body: some View {
        Form {
            Section {
                ForEach(self.store.themes, content: self.row)
            }
        }
        .formStyle(.grouped)
        .localizedNavigationTitle("Themes")
    }

    private func row(_ theme: Theme) -> some View {
        let isSelected = self.store.selected == theme
        let detail = theme.credit.map { String(localized: "By \($0)") } ?? self.detail(of: theme)
        return Button { self.store.selected = theme } label: {
            HStack(spacing: 16) {
                self.preview(of: theme)
                    .frame(width: WinampSkin.playerSize.width, height: WinampSkin.playerSize.height)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.name)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "checkmark")
                    .foregroundStyle(PackageResourceLookup.brandAccent)
                    .opacity(isSelected ? 1 : 0)
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.name)
        .accessibilityValue(detail)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { self.store.selected = theme }
        .accessibilityIdentifier("theme.\(theme.id)")
    }

    private func detail(of theme: Theme) -> String {
        theme == .standard ? String(localized: "The original Musicc look") : ""
    }

    @ViewBuilder private func preview(of theme: Theme) -> some View {
        if theme == .standard {
            DefaultThemePreview()
        } else if let image = self.store.skin(for: theme)?.preview {
            Image(decorative: image, scale: 1).interpolation(.none)
        } else {
            Image(systemName: "photo").foregroundStyle(.tertiary)
        }
    }
}

private struct DefaultThemePreview: View {
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0 ..< 5) { index in
                    Capsule().fill(.quaternary).frame(width: index == 0 ? 44 : 34, height: 5)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(12)
            .background(.quinary)
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0 ..< 3) { _ in
                        RoundedRectangle(cornerRadius: 6).fill(.quaternary)
                    }
                }
                HStack(spacing: 6) {
                    Circle().fill(PackageResourceLookup.brandAccent).frame(width: 12, height: 12)
                    Capsule().fill(.quaternary).frame(height: 4)
                }
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(.quinary, in: .capsule)
            }
            .padding(12)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(.rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.separator) }
        .accessibilityHidden(true)
    }
}

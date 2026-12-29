import SwiftUI

struct ThemesSettingsView: View {
    @State private var store = ThemeStore.shared

    var body: some View {
        Form {
            Section {
                ForEach(self.store.themes, content: self.row)
            }
            TextSizeSection(settings: self.store.settings)
        }
        .formStyle(.grouped)
        .localizedNavigationTitle("Themes")
        .task { await self.store.loadPreviews() }
    }

    private func row(_ theme: Theme) -> some View {
        let isSelected = self.store.selected == theme
        let detail = self.detail(of: theme)
        let select = { _ = Task { await self.store.select(theme) } }
        return Button(action: select) {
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
        .accessibilityAction(.default, select)
        .disabled(!self.store.isUsable(theme))
        .accessibilityIdentifier("theme.\(theme.id)")
    }

    private func detail(of theme: Theme) -> String {
        guard self.store.isUsable(theme) else {
            return String(localized: "This file is damaged or isn't a Winamp skin.")
        }
        return theme.credit.map { String(localized: "By \($0)") } ?? String(localized: "The original Musicc look")
    }

    @ViewBuilder private func preview(of theme: Theme) -> some View {
        if theme == .standard {
            DefaultThemePreview()
        } else {
            switch self.store.previews[theme.id] {
            case nil: ProgressView().controlSize(.small)
            case let .ready(image?): Image(decorative: image, scale: 1).interpolation(.none)
            case .ready, .unusable: Image(systemName: "photo").foregroundStyle(.tertiary)
            }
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

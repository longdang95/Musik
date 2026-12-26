import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ThemesSettingsView: View {
    private struct Failure {
        let title: String
        let message: String
    }

    @State private var store = ThemeStore.shared
    @State private var isAdding = false
    @State private var removal: Theme?
    @State private var failure: Failure?

    var body: some View {
        Form {
            Section {
                ForEach(self.store.themes, content: self.row)
                Button(String(localized: "Add Skin…"), systemImage: "plus.circle") { Task { await self.addSkin() } }
                    .buttonStyle(.link)
                    .disabled(self.isAdding)
                    .accessibilityIdentifier("theme.add")
            } footer: {
                Text(String(localized: "Musicc supports classic Winamp skins (.wsz). Modern skins (.wal) don't work."))
            }
        }
        .formStyle(.grouped)
        .localizedNavigationTitle("Themes")
        .task { await self.store.loadPreviews() }
        .confirmationDialog(self.removalTitle, isPresented: self.isPresent(self.$removal), presenting: self.removal) { theme in
            Button(String(localized: "Remove Skin"), role: .destructive) { self.remove(theme) }
            Button(String(localized: "Cancel"), role: .cancel) { self.removal = nil }
        }
        .alert(self.failure?.title ?? "", isPresented: self.isPresent(self.$failure), presenting: self.failure) { _ in
            Button(String(localized: "OK")) { self.failure = nil }
        } message: { failure in
            Text(verbatim: failure.message)
        }
    }

    private var removalTitle: String {
        self.removal.map { String(localized: "Remove “\($0.name)”?") } ?? ""
    }

    private func isPresent(_ value: Binding<(some Any)?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { isPresented in
            if !isPresented {
                value.wrappedValue = nil
            }
        })
    }

    private func addSkin() async {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["wsz", "wal"].compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        self.isAdding = true
        defer { self.isAdding = false }
        do {
            try await self.store.add(url)
        } catch {
            self.failure = Failure(title: String(localized: "Couldn't Add Skin"), message: error.localizedDescription)
        }
    }

    private func remove(_ theme: Theme) {
        do {
            try self.store.remove(theme)
        } catch {
            self.failure = Failure(title: String(localized: "Couldn't Remove Skin"), message: error.localizedDescription)
        }
    }

    private func row(_ theme: Theme) -> some View {
        HStack(spacing: 12) {
            self.choice(theme)
            if theme.isAdded {
                let label = String(localized: "Remove “\(theme.name)”")
                Button(role: .destructive) { self.removal = theme } label: { Image(systemName: "trash").foregroundStyle(.red) }
                    .buttonStyle(.plain)
                    .help(label)
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("theme.remove.\(theme.id)")
            }
        }
    }

    private func choice(_ theme: Theme) -> some View {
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
        if case let .unusable(reason) = self.store.previews[theme.id] {
            return reason
        }
        if let credit = theme.credit {
            return String(localized: "By \(credit)")
        }
        return theme == .standard ? String(localized: "The original Musicc look") : String(localized: "Added by you")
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

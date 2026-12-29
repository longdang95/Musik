import SwiftUI

struct TextSizeSection: View {
    @Bindable var settings: SettingsManager

    var body: some View {
        Section {
            self.picker(String(localized: "Song Lists"), \.songLists)
            self.picker(String(localized: "Search Results"), \.searchResults)
            self.picker(String(localized: "Sidebar"), \.sidebar)
            self.picker(String(localized: "Queue and Lyrics"), \.queueAndLyrics)
            Button(String(localized: "Reset")) { self.settings.textSizes = TextSizes() }
                .disabled(self.settings.textSizes == TextSizes())
                .frame(maxWidth: .infinity, alignment: .trailing)
        } header: {
            Text(String(localized: "Text Size"))
        } footer: {
            Text(String(localized: "In the Winamp themes, the playlist and lyrics next to the library use the theme’s own font at Standard and the system font at other sizes."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func picker(_ title: String, _ area: WritableKeyPath<TextSizes, TextSize>) -> some View {
        Picker(title, selection: self.$settings.textSizes[dynamicMember: area]) {
            ForEach(TextSize.allCases) { Text($0.displayName).tag($0) }
        }
        .accessibilityLabel(title)
        .accessibilityValue(self.settings.textSizes[keyPath: area].displayName)
    }
}

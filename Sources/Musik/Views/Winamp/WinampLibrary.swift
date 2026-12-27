import SwiftUI

struct WinampLibrary: View {
    private static let sidebarWidth: CGFloat = 180
    private static let spacing: CGFloat = 6

    @Bindable var model: MainWindowModel
    let skin: WinampSkin
    @State private var summary = PageSummary()

    var body: some View {
        VStack(spacing: 4) {
            WinampLibraryToolbar(model: self.model, sidebarWidth: Self.sidebarWidth + Self.spacing)
                .zIndex(1)
            HStack(spacing: Self.spacing) {
                Sidebar(route: self.$model.musicRoute, client: self.model.services.client, select: self.model.select)
                    .winampPane(self.skin.windowColors.list.background, divider: self.skin.windowColors.divider)
                    .frame(width: Self.sidebarWidth)
                WinampPage(model: self.model, divider: self.skin.windowColors.divider)
            }
            self.statusRow
        }
        .padding(4)
        .background(Color(cgColor: self.skin.windowColors.background.cgColor))
        .environment(\.winampSkin, self.skin)
        .environment(\.pageSummary, self.summary)
        .id(ObjectIdentifier(self.model.pages))
    }

    private var statusRow: some View {
        HStack(spacing: Self.spacing) {
            if SettingsManager.shared.appExperience.showsSourceToggle {
                SourceToggleView()
                    .frame(width: Self.sidebarWidth)
            }
            Group {
                if let playbackError {
                    PlaybackErrorNotice(message: playbackError)
                } else {
                    Text(self.summary.text ?? self.model.selectedItem?.displayName ?? "")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color(cgColor: self.skin.windowColors.text.cgColor))
                        .lineLimit(1)
                        .accessibilityIdentifier(AccessibilityID.MainWindow.pageSummary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 18)
        .onChange(of: self.playbackError, initial: true) { _, message in
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private var playbackError: String? {
        guard case let .error(message) = self.model.services.player.state else { return nil }
        return message
    }
}

private struct WinampPage: View {
    let model: MainWindowModel
    let divider: SkinColor
    @Environment(\.deepColorTheme) private var theme

    var body: some View {
        MusicDetail(model: self.model)
            .winampPane(self.theme?.base.color, divider: self.divider)
    }
}

extension View {
    func winampPane(_ background: SkinColor, divider: SkinColor) -> some View {
        self.winampPane(Color(cgColor: background.cgColor), divider: divider)
    }

    func winampPane(_ background: Color?, divider: SkinColor) -> some View {
        self
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(background)
            .clipped()
            .padding(1)
            .overlay { Rectangle().strokeBorder(Color(cgColor: divider.cgColor)).allowsHitTesting(false) }
    }
}

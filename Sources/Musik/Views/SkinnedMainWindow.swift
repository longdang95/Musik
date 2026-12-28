import AppKit
import SwiftUI

struct SkinnedMainWindow<Library: View>: View {
    let model: MainWindowModel
    let skin: WinampSkin
    @ViewBuilder let library: () -> Library
    @Environment(\.openSettings) private var openSettings
    @Environment(\.deepColorTheme) private var theme

    private var player: PlayerService {
        self.model.services.player
    }

    var body: some View {
        ZStack {
            WinampMainWindow(skin: self.skin, winamp: self.makeWinamp()) {
                self.library().background(self.theme?.base.color)
            }
            FullScreenPlayerLayer(isPresented: self.player.showFullScreenPlayer, isWindowTitled: false)
                .zIndex(1)
        }
        .background { self.videoShortcut }
        .toolbar(.hidden, for: .windowToolbar)
        .ignoresSafeArea()
        .onChange(of: self.player.artistNavigationRequest) { _, request in
            guard let request, self.player.presentation.consumeArtistNavigationRequest(request) else { return }
            Task { await self.model.openCurrentArtist() }
        }
    }

    private var videoShortcut: some View {
        let video = PlayerControl.video(self.player)
        return Button(video.label, action: video.action)
            .keyboardShortcut("v", modifiers: [.command, .shift])
            .disabled(!video.isEnabled)
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func makeWinamp() -> WinampPlayer {
        let (model, player, style) = (self.model, self.player, self.model.windowStyle)
        let links = WinampPlayer.AppLinks(showSearch: model.activateSearch) { [openSettings = self.openSettings] in
            model.settingsTab = .equalizer
            openSettings()
        }
        let actions = WinampPlayer.Actions(
            minimize: style.minimize,
            close: style.close,
            switchWindow: { PlayerControl.miniPlayer(player).action() },
            app: links,
            menuItems: { WinampMenuItem.mainWindow(player: player, style: style) },
            isWindowVisible: { style.isVisible },
            openPage: { model.openPath.append($0) }
        )
        return WinampPlayer(
            player: player, actions: actions, themes: .shared,
            lyrics: WinampLyricsSource(service: model.services.syncedLyrics, client: model.services.client),
            place: .mainWindow
        )
    }
}

struct FullScreenPlayerLayer: View {
    let isPresented: Bool
    var isWindowTitled = true

    var body: some View {
        if self.isPresented {
            FullScreenPlayerView(isWindowTitled: self.isWindowTitled)
                .deepColorScope(.nowPlaying)
                .ignoresSafeArea()
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(1)
        }
    }
}

@MainActor
extension WinampMenuItem {
    static func mainWindow(player: PlayerService, style: SkinWindowStyle) -> [WinampMenuItem] {
        let video = PlayerControl.video(player)
        let island = PlayerControl.dynamicIsland(player)
        return [
            WinampMenuItem(title: String(localized: "Now Playing"), isEnabled: player.currentTrack != nil) {
                HapticService.toggle()
                withAnimation(AppAnimation.standard) { player.showFullScreenPlayer = true }
            },
            WinampMenuItem(video, isOn: video.isActive),
            WinampMenuItem(title: island.label, action: island.action),
            WinampMenuItem(title: String(localized: "Full Screen"), isOn: style.isFullScreen, action: style.toggleFullScreen),
        ]
    }
}

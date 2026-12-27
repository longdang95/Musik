import Foundation
@testable import Musik

@MainActor
extension PlayerHarness {
    func makeThemes() -> ThemeStore {
        ThemeStore(settings: SettingsManager(defaults: self.defaults, applyLocalization: { _ = $0 }))
    }

    func makeWinamp(themes: ThemeStore? = nil, lyrics: SyncedLyricsService? = nil, perform: @escaping (String) -> Void = { _ = $0 }) -> WinampPlayer {
        let links = WinampPlayer.AppLinks(
            showSearch: { perform("search") }, showEqualizer: { perform("equalizer") }
        )
        let actions = WinampPlayer.Actions(
            minimize: { perform("minimize") }, close: { perform("close") }, showMainWindow: { perform("main window") }, app: links
        )
        let source = WinampLyricsSource(service: lyrics ?? SyncedLyricsService(providers: []), client: self.client)
        let winamp = WinampPlayer(player: self.player, actions: actions, themes: themes ?? self.makeThemes(), lyrics: source)
        winamp.hasCapturePermission = { true }
        return winamp
    }
}

@MainActor
extension WinampPlayer {
    var sprites: [WinampSprite] {
        self.frameSprites + self.timeSprites + self.positionSprites
    }
}

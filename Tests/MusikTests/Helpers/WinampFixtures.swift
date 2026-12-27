import Foundation
import Testing
@testable import Musik

@MainActor
extension PlayerHarness {
    func makeThemes() -> ThemeStore {
        ThemeStore(settings: SettingsManager(defaults: self.defaults, applyLocalization: { _ = $0 }))
    }

    @discardableResult
    func signIn() -> AuthService {
        let auth = AuthService(webKitManager: MockWebKitManager())
        auth.completeLogin(sapisid: "REDACTED")
        self.player.setAuthService(auth)
        self.player.setSongLikeStatusManager(SongLikeStatusManager())
        return auth
    }

    func makeWinamp(
        themes: ThemeStore? = nil, lyrics: SyncedLyricsService? = nil, place: WinampPlayer.Place = .miniPlayer,
        perform: @escaping (String) -> Void = { _ = $0 }
    ) -> WinampPlayer {
        let links = WinampPlayer.AppLinks(
            showSearch: { perform("search") }, showEqualizer: { perform("equalizer") }
        )
        let actions = WinampPlayer.Actions(
            minimize: { perform("minimize") }, close: { perform("close") }, switchWindow: { perform("switch window") }, app: links
        )
        let source = WinampLyricsSource(service: lyrics ?? SyncedLyricsService(providers: []), client: self.client)
        let winamp = WinampPlayer(player: self.player, actions: actions, themes: themes ?? self.makeThemes(), lyrics: source, place: place)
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

@MainActor
extension SkinFixture {
    static func bundled(_ name: String = "Winamp Classic") async throws -> WinampSkin {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        try await themes.select(#require(themes.themes.first { $0.name == name }))
        return try #require(themes.activeSkin)
    }
}

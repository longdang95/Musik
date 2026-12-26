import CoreGraphics
import Foundation
import Testing
@testable import Musik

@Suite("Winamp player menu", .serialized, .tags(.service))
@MainActor
struct WinampMenuTests {
    @Test("The top-left button opens the menu and the rest of the title bar still drags the window")
    func menuButton() throws {
        try self.withPlayer { winamp, _ in
            var opened = 0
            winamp.openMenu = { opened += 1 }

            #expect(winamp.press(at: CGPoint(x: 10, y: 7)) == .control)
            #expect(opened == 0)
            winamp.release(at: CGPoint(x: 10, y: 7))
            #expect(opened == 1)

            for point in [CGPoint(x: 3, y: 7), CGPoint(x: 10, y: 1), CGPoint(x: 10, y: 13), CGPoint(x: 17, y: 7), CGPoint(x: 230, y: 7)] {
                #expect(winamp.press(at: point) == .windowDrag)
                winamp.release(at: point)
            }
            #expect(opened == 1)
        }
    }

    @Test("The menu lists its commands, and with nothing playing only Lyrics and Theme are available")
    func idle() throws {
        try self.withPlayer { winamp, _ in
            #expect(winamp.menu.map(\.title) == ["Like", "Dislike", "Lyrics", "AirPlay", "Theme"])
            #expect(winamp.menu.filter(\.isEnabled).map(\.title) == ["Lyrics", "Theme"])
            #expect(winamp.menu.map(\.isOn) == [false, false, false, false, false])
        }
    }

    @Test("Like and Dislike show and change the status of the current song")
    func rating() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = self.winamp(harness, themes: .shared)
        self.signIn(harness)
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)

        try self.choose("Like", in: winamp)
        #expect(harness.player.currentTrackLikeStatus == .like)
        #expect(try self.item("Like", in: winamp).isOn)

        try self.choose("Dislike", in: winamp)
        #expect(harness.player.currentTrackLikeStatus == .dislike)
        #expect(try !self.item("Like", in: winamp).isOn)
        #expect(try self.item("Dislike", in: winamp).isOn)

        try self.choose("Dislike", in: winamp)
        #expect(harness.player.currentTrackLikeStatus == .indifferent)
        #expect(try !self.item("Dislike", in: winamp).isOn)
    }

    @Test("Like and Dislike are unavailable when signed out")
    func signedOut() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = self.winamp(harness, themes: .shared)
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)

        #expect(try !self.item("Like", in: winamp).isEnabled)
        #expect(try !self.item("Dislike", in: winamp).isEnabled)
    }

    @Test("Lyrics asks the app to show the lyrics")
    func lyrics() throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        var requests: [String] = []
        let winamp = self.winamp(harness, themes: .shared) { requests.append($0) }

        try self.choose("Lyrics", in: winamp)
        #expect(requests == ["lyrics"])
    }

    @Test("AirPlay opens the player's own output picker")
    func airPlay() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = self.winamp(harness, themes: .shared)
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()

        try self.choose("AirPlay", in: winamp)
        #expect(harness.web.calls.contains(.airPlayPicker))
    }

    @Test("Theme lists built-in and added skins, marks the current one and switches to the chosen one")
    func themes() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let themes = ThemeStore(settings: isolated.make())
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let main = SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(red: 255, green: 0, blue: 0))
        let file = try SkinFixture.write([("main.bmp", main)])
        defer { try? FileManager.default.removeItem(at: file) }
        let added = try await themes.add(file)
        defer { try? themes.remove(added) }
        themes.selected = try #require(themes.themes.first { $0.id == Theme.winampClassicID })
        let winamp = self.winamp(harness, themes: themes)

        let listed = try self.item("Theme", in: winamp).submenu
        #expect(Set(listed.map(\.title)) == ["Default", "Winamp5 Classified", "Winamp3 Classified", "Winamp Classic", added.name])
        #expect(listed.filter(\.isOn).map(\.title) == ["Winamp Classic"])

        try self.chooseTheme(added.name, in: winamp)
        #expect(themes.selected.id == added.id)
        #expect(try self.item("Theme", in: winamp).submenu.filter(\.isOn).map(\.title) == [added.name])

        try self.chooseTheme("Default", in: winamp)
        #expect(themes.activeSkin == nil)
    }

    private func withPlayer(_ body: (WinampPlayer, PlayerHarness) throws -> Void) throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        self.signIn(harness)
        try body(self.winamp(harness, themes: .shared), harness)
    }

    private func signIn(_ harness: PlayerHarness) {
        let auth = AuthService(webKitManager: MockWebKitManager())
        auth.completeLogin(sapisid: "REDACTED")
        harness.player.setAuthService(auth)
        harness.player.setSongLikeStatusManager(SongLikeStatusManager())
    }

    private func winamp(_ harness: PlayerHarness, themes: ThemeStore, perform: @escaping (String) -> Void = { _ = $0 }) -> WinampPlayer {
        let links = WinampPlayer.AppLinks(
            showSearch: { perform("search") }, showEqualizer: { perform("equalizer") }, showLyrics: { perform("lyrics") }
        )
        let actions = WinampPlayer.Actions(minimize: { perform("minimize") }, close: { perform("close") }, app: links)
        return WinampPlayer(player: harness.player, actions: actions, themes: themes)
    }

    private func item(_ title: String, in winamp: WinampPlayer) throws -> WinampMenuItem {
        try #require(winamp.menu.first { $0.title == title })
    }

    private func choose(_ title: String, in winamp: WinampPlayer) throws {
        let action = try #require(self.item(title, in: winamp).action)
        action()
    }

    private func chooseTheme(_ name: String, in winamp: WinampPlayer) throws {
        let theme = try self.item("Theme", in: winamp).submenu.first { $0.title == name }
        let action = try #require(theme?.action)
        action()
    }
}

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

    @Test("The menu says when the visualizer can't hear the music, unless it is off")
    func capturePermission() throws {
        try self.withPlayer { winamp, _ in
            let notice = "Visualizer: Permission needed"
            #expect(!winamp.menu.map(\.title).contains(notice))

            winamp.hasCapturePermission = { false }
            #expect(winamp.menu.first?.title == notice)
            #expect(winamp.menu.first?.isEnabled == true)

            winamp.themes.winampVisualizerMode = .off
            #expect(!winamp.menu.map(\.title).contains(notice))
        }
    }

    @Test("Like and Dislike show and change the status of the current song")
    func rating() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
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
        let winamp = harness.makeWinamp()
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)

        #expect(try !self.item("Like", in: winamp).isEnabled)
        #expect(try !self.item("Dislike", in: winamp).isEnabled)
    }

    @Test("Lyrics opens and closes the lyrics, and is checked while they are open")
    func lyrics() throws {
        try self.withPlayer { winamp, _ in
            try self.choose("Lyrics", in: winamp)
            #expect(winamp.themes.winampLayout.isLyricsOpen)
            #expect(try self.item("Lyrics", in: winamp).isOn)

            try self.choose("Lyrics", in: winamp)
            #expect(!winamp.themes.winampLayout.isLyricsOpen)
            #expect(try !self.item("Lyrics", in: winamp).isOn)
        }
    }

    @Test("AirPlay opens the player's own output picker")
    func airPlay() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()

        try self.choose("AirPlay", in: winamp)
        #expect(harness.web.calls.contains(.airPlayPicker))
    }

    @Test("Theme lists built-in and added skins, marks the current one and switches to the chosen one")
    func themes() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let main = SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(red: 255, green: 0, blue: 0))
        let file = try SkinFixture.write([("main.bmp", main)])
        defer { try? FileManager.default.removeItem(at: file) }
        let added = try await themes.add(file)
        defer { try? themes.remove(added) }
        try await themes.select(#require(themes.themes.first { $0.id == Theme.winampClassicID }))
        let winamp = harness.makeWinamp(themes: themes)

        let listed = try self.item("Theme", in: winamp).submenu
        #expect(Set(listed.map(\.title)) == ["Default", "Winamp5 Classified", "Winamp3 Classified", "Winamp Classic", added.name])
        #expect(listed.filter(\.isOn).map(\.title) == ["Winamp Classic"])

        try self.chooseTheme(added.name, in: winamp)
        #expect(await eventually { themes.selected.id == added.id })
        #expect(try self.item("Theme", in: winamp).submenu.filter(\.isOn).map(\.title) == [added.name])

        try self.chooseTheme("Default", in: winamp)
        #expect(await eventually { themes.activeSkin == nil })
    }

    @Test("A theme whose skin can't be read is listed but can't be chosen")
    func unusableTheme() async throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let missing = Theme(id: "missing", title: "Missing", credit: nil, skinURL: URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz"))
        let settings = SettingsManager(defaults: harness.defaults, applyLocalization: { _ = $0 })
        let themes = ThemeStore(settings: settings, skins: Theme.builtInSkins + [missing])
        await themes.loadPreviews()

        let listed = try self.item("Theme", in: harness.makeWinamp(themes: themes)).submenu
        #expect(listed.count == 5)
        #expect(listed.filter { !$0.isEnabled }.map(\.title) == ["Missing"])
    }

    @Test("The playlist has the same menu as the player")
    func playlistMenu() throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        let playlist = WinampPlaylist(winamp)
        #expect(playlist.menu.map(\.title) == ["Like", "Dislike", "Lyrics", "AirPlay", "Theme"])

        let lyrics = try #require(playlist.menu.first { $0.title == "Lyrics" }?.action)
        lyrics()
        #expect(winamp.themes.winampLayout.isLyricsOpen)
    }

    private func withPlayer(_ body: (WinampPlayer, PlayerHarness) throws -> Void) throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        self.signIn(harness)
        try body(harness.makeWinamp(), harness)
    }

    private func signIn(_ harness: PlayerHarness) {
        let auth = AuthService(webKitManager: MockWebKitManager())
        auth.completeLogin(sapisid: "REDACTED")
        harness.player.setAuthService(auth)
        harness.player.setSongLikeStatusManager(SongLikeStatusManager())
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

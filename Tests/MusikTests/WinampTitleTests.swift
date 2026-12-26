import CoreGraphics
import Foundation
import Testing
@testable import Musik

@Suite("Winamp title", .serialized, .tags(.service))
@MainActor
struct WinampTitleTests {
    @Test("The title names the artist and song, and follows changes to them")
    func title() async {
        let noAction: () -> Void = { _ = () }
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let links = WinampPlayer.AppLinks(showSearch: noAction, showEqualizer: noAction, showLyrics: noAction)
        let winamp = WinampPlayer(player: harness.player, actions: .init(minimize: noAction, close: noAction, app: links))
        #expect(winamp.title.text == "Not Playing")
        #expect(winamp.title.label == "Not Playing")

        let song = TestFixtures.makeSong(id: "a", title: "One More Time", artistName: "Daft Punk")
        await harness.player.playQueue([song], startingAt: 0)
        #expect(winamp.title.text == "Daft Punk - One More Time")
        #expect(winamp.title.label == "One More Time, Daft Punk")

        harness.player.currentTrack = song.replacingDisplayMetadata(title: "Aerodynamic", artists: [], thumbnailURL: nil)
        #expect(winamp.title.text == "Aerodynamic")
        #expect(winamp.title.label == "Aerodynamic")
    }

    @Test("The skin's font is used when it can draw every character", arguments: [
        "Daft Punk - One More Time", "Röyksopp - Ångström", "AC/DC [Live] (1991) #1 & more…", "Don’t Stop – “Now”", "What?! *$5.00*",
    ])
    func supportedTitles(text: String) throws {
        for skin in try self.builtInSkins() {
            #expect(self.usesSkinFont(skin.lettering(text)))
        }
    }

    @Test("One character the skin's font lacks puts the whole title in the system font", arguments: [
        "YOASOBI - アイドル", "아이유 - Blueming", "فيروز - نسم علينا الهوى", "Кино - Группа крови", "Beyoncé - Halo", "Dvořák", "Love ♥", "🎵 Music",
    ])
    func unsupportedTitles(text: String) throws {
        for skin in try self.builtInSkins() {
            #expect(!self.usesSkinFont(skin.lettering(text)))
        }
    }

    @Test("A skin whose font image is cut short or has empty letters uses the system font for them")
    func incompleteFontImages() throws {
        let skins = try self.builtInSkins()
        let classic = try #require(skins.last)
        let empty = try self.skin(textImage: SkinFixture.bitmap(width: 155, height: 74, color: SkinColor(0x204281)), fallback: classic)
        #expect(!self.usesSkinFont(empty.lettering("Halo")))

        let short = try self.skin(textImage: SkinFixture.bitmap(width: 20, height: 6, color: SkinColor(0x204281)), fallback: classic)
        #expect(!self.usesSkinFont(short.lettering("Halo")))
    }

    private func builtInSkins() throws -> [WinampSkin] {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let skins = store.themes.compactMap(store.skin)
        try #require(skins.count == 3)
        return skins
    }

    private func skin(textImage: Data, fallback: WinampSkin) throws -> WinampSkin {
        let main = SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(0x000000))
        let archive = try SkinArchive(data: SkinFixture.archive([("main.bmp", main), ("text.bmp", textImage)]))
        return try WinampSkin(archive: archive, fallback: fallback)
    }

    private func usesSkinFont(_ lettering: WinampLettering) -> Bool {
        if case .skin = lettering.font { true } else { false }
    }
}

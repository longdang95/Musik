import CoreGraphics
import Foundation
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service))
@MainActor
struct ThemeStoreTests {
    private static let red = SkinColor(red: 255, green: 0, blue: 0)
    private static let mainWindow = SkinFixture.bitmap(width: 275, height: 116, color: Self.red)

    @Test("Default is selected until another theme is chosen")
    func startsWithDefault() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())

        #expect(store.themes.map(\.name) == ["Default", "Winamp5 Classified", "Winamp3 Classified", "Winamp Classic"])
        #expect(store.selected.name == "Default")
        #expect(store.activeSkin == nil)
    }

    @Test("The chosen theme is remembered, and Default can be chosen again")
    func remembersSelection() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        store.selected = try #require(store.themes.last)
        #expect(store.activeSkin != nil)

        let relaunched = ThemeStore(settings: isolated.make())
        #expect(relaunched.selected.name == "Winamp Classic")
        relaunched.selected = .standard
        #expect(ThemeStore(settings: isolated.make()).selected.name == "Default")
    }

    @Test("An unknown or malformed saved theme falls back to Default", arguments: ["removed-skin", ""])
    func unknownSelection(saved: String) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(saved, .theme)
        #expect(ThemeStore(settings: isolated.make()).selected.name == "Default")
        isolated.set(["not", "a", "theme"], .theme)
        #expect(ThemeStore(settings: isolated.make()).selected.name == "Default")
    }

    @Test("A theme whose skin file can't be read falls back to Default")
    func unreadableSkin() throws {
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz")
        try self.expectRejected(missing)

        let broken = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz")
        try Data("not an archive".utf8).write(to: broken)
        defer { try? FileManager.default.removeItem(at: broken) }
        try self.expectRejected(broken)
    }

    @Test("Winamp Classic is read from its bundled file")
    func winampClassic() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.last)
        let skin = try #require(store.skin(for: theme))

        #expect(theme.credit == "Nullsoft")
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 256, y: 97) == SkinColor(hex: "A68531"))
        #expect(try SkinFixture.color(in: skin.sheet(.transport), x: 33, y: 9) == SkinColor(hex: "97A8B9"))
        #expect(try SkinFixture.color(in: skin.sheet(.digits), x: 4, y: 0) == SkinColor(hex: "00F800"))
        for sheet in WinampSkin.Sheet.allCases {
            #expect(skin.sheet(sheet) != nil, "\(sheet)")
        }

        #expect(skin.playlistColors.text == SkinColor(hex: "00FF00"))
        #expect(skin.playlistColors.currentText == SkinColor(hex: "FFFFFF"))
        #expect(skin.playlistColors.background == SkinColor(hex: "000000"))
        #expect(skin.playlistColors.selectedBackground == SkinColor(hex: "0000C6"))
        #expect(skin.visualizerColors.count == 24)
        #expect(skin.visualizerColors[2] == SkinColor(hex: "EF3110"))
        #expect(skin.visualizerColors[15] == SkinColor(hex: "319C08"))
        #expect(skin.visualizerColors[23] == SkinColor(hex: "969696"))
    }

    @Test("The Classified skins are read from their bundled files", arguments: [
        ["Winamp5 Classified", "Sven Kistner, Zarko Jovic, GuidoD, Wildrose-Wally", "F88400", "E9E9EC", "FFFFFF", "1C3D7D"],
        ["Winamp3 Classified", "Steve Gedikian, John Slegers, PeterPan, Wildrose-Wally", "9B560D", "1B1A18", "C4FFC4", "000000"],
    ])
    func classifiedSkins(expected: [String]) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.first { $0.name == expected[0] })
        let skin = try #require(store.skin(for: theme))

        #expect(theme.credit == expected[1])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 256, y: 97) == SkinColor(hex: expected[2]))
        #expect(try SkinFixture.color(in: skin.sheet(.transport), x: 30, y: 4) == SkinColor(hex: expected[3]))
        #expect(skin.playlistColors.text == SkinColor(hex: expected[4]))
        #expect(skin.playlistColors.background == SkinColor(hex: expected[5]))
        #expect(skin.preview != nil)
    }

    @Test("The preview shows the whole player with the skin's title bar and buttons in place")
    func preview() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.last)
        let preview = try #require(store.skin(for: theme)?.preview)

        #expect(preview.width == 275)
        #expect(preview.height == 116)
        #expect(try SkinFixture.color(in: preview, x: 113, y: 7) == SkinColor(hex: "1E1F25"))
        #expect(try SkinFixture.color(in: preview, x: 49, y: 97) == SkinColor(hex: "97A8B9"))
        #expect(try SkinFixture.color(in: preview, x: 256, y: 97) == SkinColor(hex: "A68531"))
    }

    @Test("File names match in any case, at the top level or in one folder", arguments: ["MAIN.BMP", "Main.bmp", "My Skin/main.BMP"])
    func fileNames(name: String) throws {
        let skin = try self.read([(name, Self.mainWindow)])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 10, y: 10) == Self.red)
    }

    @Test("Missing and damaged images come from Winamp Classic")
    func missingImages() throws {
        let skin = try self.read([("main.bmp", Self.mainWindow), ("cbuttons.bmp", Data("damaged".utf8))])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 256, y: 97) == Self.red)
        #expect(try SkinFixture.color(in: skin.sheet(.transport), x: 33, y: 9) == SkinColor(hex: "97A8B9"))
        #expect(try SkinFixture.color(in: skin.sheet(.digits), x: 4, y: 0) == SkinColor(hex: "00F800"))
        #expect(skin.playlistColors.text == SkinColor(hex: "00FF00"))
    }

    @Test("A skin without a usable main window image is rejected", arguments: [nil, Data(), Data("damaged".utf8)])
    func noMainWindow(main: Data?) throws {
        let url = try SkinFixture.write([("titlebar.bmp", Self.mainWindow)] + (main.map { [("main.bmp", $0)] } ?? []))
        defer { try? FileManager.default.removeItem(at: url) }
        try self.expectRejected(url)
    }

    @Test("Untidy color files are read, and bad lines keep the default color")
    func untidyColors() throws {
        let playlist = "; my colors\r\n[TEXT]\r\n  normal = #0a141e ; text\r\nCURRENT=28323C,\r\nNormalBG=#nothex\r\nFont=Arial"
        let visualizer = "1,2,3, // 0\r\n\r\n// note 9,9,9\n  4 , 5,\t6   // 1\nnonsense\n7,8,999\n10 11 12"
        let skin = try self.read([
            ("main.bmp", Self.mainWindow), ("PlEdit.TXT", Data(playlist.utf8)), ("VisColor.txt", Data(visualizer.utf8)),
        ])

        #expect(skin.playlistColors.text == SkinColor(red: 10, green: 20, blue: 30))
        #expect(skin.playlistColors.currentText == SkinColor(red: 40, green: 50, blue: 60))
        #expect(skin.playlistColors.background == SkinColor(hex: "000000"))
        #expect(skin.playlistColors.selectedBackground == SkinColor(hex: "0000C6"))
        #expect(skin.visualizerColors[0] == SkinColor(red: 1, green: 2, blue: 3))
        #expect(skin.visualizerColors[1] == SkinColor(red: 4, green: 5, blue: 6))
        #expect(skin.visualizerColors[2] == SkinColor(hex: "EF3110"))
        #expect(skin.visualizerColors[3] == SkinColor(hex: "CE2910"))
        #expect(skin.visualizerColors[4] == SkinColor(red: 10, green: 11, blue: 12))
        #expect(skin.visualizerColors[23] == SkinColor(hex: "969696"))
    }

    private func read(_ files: [(name: String, contents: Data)]) throws -> WinampSkin {
        let url = try SkinFixture.write(files)
        defer { try? FileManager.default.removeItem(at: url) }
        return try self.withStore(url) { store, theme in
            store.selected = theme
            #expect(store.selected == theme)
            return try #require(store.activeSkin)
        }
    }

    private func expectRejected(_ url: URL) throws {
        try self.withStore(url) { store, theme in
            store.selected = theme
            #expect(store.skin(for: theme) == nil)
            #expect(store.selected.name == "Default")
            #expect(store.activeSkin == nil)
        }
    }

    private func withStore<Result>(_ url: URL, _ body: (ThemeStore, Theme) throws -> Result) throws -> Result {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let theme = Theme(id: "test", title: "Test", credit: nil, skinURL: url)
        return try body(ThemeStore(settings: isolated.make(), skins: Theme.builtInSkins + [theme]), theme)
    }
}

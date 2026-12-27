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
    func remembersSelection() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        try await store.select(#require(store.themes.last))
        #expect(store.activeSkin != nil)

        let relaunched = ThemeStore(settings: isolated.make())
        #expect(relaunched.selected.name == "Winamp Classic")
        await relaunched.select(.standard)
        #expect(ThemeStore(settings: isolated.make()).selected.name == "Default")
    }

    @Test("An unknown or malformed saved theme falls back to Default", arguments: ["removed-skin", "added-5F0C7A52-3C1E-4C0B-9B61-0A4E5D1C2B3A", ""])
    func unknownSelection(saved: String) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(saved, .theme)
        let store = ThemeStore(settings: isolated.make())
        #expect(store.selected.name == "Default")
        #expect(store.activeSkin == nil)
        #expect(store.themes.allSatisfy(store.isUsable))
        isolated.set(["not", "a", "theme"], .theme)
        #expect(ThemeStore(settings: isolated.make()).selected.name == "Default")
    }

    @Test("A theme whose skin file can't be read falls back to Default")
    func unreadableSkin() async throws {
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz")
        try await self.expectRejected(missing)

        let main = SkinFixture.Member(name: "main.bmp", contents: Self.mainWindow)
        let whole = SkinFixture.archive([main])
        var (damaged, encrypted, misdeclared) = (main, main, main)
        damaged.checksum = 1
        encrypted.flags = 1
        misdeclared.packed = try Self.deflate(Self.mainWindow)
        misdeclared.size = 100
        let members = [damaged, encrypted, misdeclared].map { SkinFixture.archive([$0]) }
        for contents in [Data(), Data("not an archive".utf8), whole.prefix(whole.count / 2)] + members {
            let broken = try SkinFixture.write(contents)
            defer { try? FileManager.default.removeItem(at: broken) }
            try await self.expectRejected(broken)
        }
    }

    @Test("A compressed skin in a folder with other files is read")
    func compressedSkin() async throws {
        let skin = try await self.read(SkinFixture.archive([
            .init(name: "Skin/", contents: Data()),
            .init(name: "Skin/main.bmp", contents: Self.mainWindow, packed: Self.deflate(Self.mainWindow)),
            .init(name: "Skin/readme.txt", contents: Data("Thanks".utf8)),
        ]))
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 10, y: 10) == Self.red)
    }

    @Test("A skin without a balance image uses its own volume image")
    func missingBalance() async throws {
        let volume = SkinFixture.bitmap(width: 68, height: 433, color: Self.red)
        let skin = try await self.read([("main.bmp", Self.mainWindow), ("volume.bmp", volume)])
        #expect(try SkinFixture.color(in: skin.sheet(.balance), x: 20, y: 5) == Self.red)
    }

    @Test("A saved theme is active as soon as the store exists")
    func activeAtLaunch() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set("winamp5-classified", .theme)
        let store = ThemeStore(settings: isolated.make())
        #expect(store.selected.name == "Winamp5 Classified")
        #expect(store.windowTheme != nil)
    }

    @Test("A saved theme that can't be read shows Default and keeps the saved choice")
    func unreadableAtLaunch() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set("test", .theme)
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz")
        let theme = Theme(id: "test", title: "Test", credit: nil, skinURL: missing)
        let store = ThemeStore(settings: isolated.make(), skins: Theme.builtInSkins + [theme])
        #expect(store.selected.name == "Default")
        #expect(!store.isUsable(theme))
        #expect(isolated.stored(.theme) as? String == "test")
    }

    @Test("Choosing an unreadable theme keeps the current one")
    func unreadableChoice() async throws {
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).wsz")
        try await self.withStore(missing) { store, theme in
            try await store.select(#require(store.themes.first { $0.id == Theme.winampClassicID }))
            await store.select(theme)
            #expect(store.selected.name == "Winamp Classic")
            #expect(store.settings.themeID == Theme.winampClassicID)
        }
    }

    @Test("The last of several quick choices wins")
    func quickChoices() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let slow = try #require(store.themes.first { $0.id == "winamp5-classified" })
        let first = Task { await store.select(slow) }
        await Task.yield()
        await store.select(.standard)
        await first.value
        #expect(store.selected == .standard)
        #expect(isolated.make().themeID == Theme.standard.id)
    }

    @Test("Previews load for every skin without choosing one")
    func previews() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        #expect(store.previews.isEmpty)
        await store.loadPreviews()
        #expect(Set(store.previews.keys) == ["winamp5-classified", "winamp3-classified", Theme.winampClassicID])
        #expect(store.themes.allSatisfy(store.isUsable))
        #expect(store.selected == .standard)
    }

    @Test("Winamp Classic is read from its bundled file")
    func winampClassic() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.last)
        let skin = try #require(await store.skin(for: theme))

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
    func classifiedSkins(expected: [String]) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.first { $0.name == expected[0] })
        let skin = try #require(await store.skin(for: theme))

        #expect(theme.credit == expected[1])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 256, y: 97) == SkinColor(hex: expected[2]))
        #expect(try SkinFixture.color(in: skin.sheet(.transport), x: 30, y: 4) == SkinColor(hex: expected[3]))
        #expect(skin.playlistColors.text == SkinColor(hex: expected[4]))
        #expect(skin.playlistColors.background == SkinColor(hex: expected[5]))
        #expect(skin.preview != nil)
    }

    @Test("The preview shows the whole player with the skin's title bar and buttons in place")
    func preview() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.last)
        let preview = try #require(await store.skin(for: theme)?.preview)

        #expect(preview.width == 275)
        #expect(preview.height == 116)
        #expect(try SkinFixture.color(in: preview, x: 113, y: 7) == SkinColor(hex: "1E1F25"))
        #expect(try SkinFixture.color(in: preview, x: 49, y: 97) == SkinColor(hex: "97A8B9"))
        #expect(try SkinFixture.color(in: preview, x: 256, y: 97) == SkinColor(hex: "A68531"))
    }

    @Test("The player's own buttons are drawn in every built-in skin, and look different when pressed and when on")
    func buttonFaces() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        for theme in store.themes.dropFirst() {
            let skin = try #require(await store.skin(for: theme))
            for button in WinampButton.allCases {
                func face(isOn: Bool = false, isPressed: Bool = false) throws -> SkinBitmap? {
                    try SkinBitmap(#require(skin.image(.face(button, isOn: isOn, isPressed: isPressed))))
                }
                #expect(try face() != face(isPressed: true), "\(theme.name) \(button)")
                #expect(try button == .more || face() != face(isOn: true), "\(theme.name) \(button)")
            }
        }
    }

    @Test("Icons use the color of the skin's own lettering, and on uses its light or its color for on", arguments: [
        ("Winamp Classic", CGPoint(x: 254, y: 46), "2F374D", CGPoint(x: 248, y: 47), ["105A00", "00D600"]),
        ("Winamp3 Classified", CGPoint(x: 254, y: 46), "000000", CGPoint(x: 248, y: 47), ["008600", "00FF00"]),
        ("Winamp5 Classified", CGPoint(x: 250, y: 48), "000000", CGPoint(x: 250, y: 48), ["000000", "406ABA"]),
    ])
    func buttonColors(name: String, icon: CGPoint, ink: String, light: CGPoint, offAndOn: [String]) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.first { $0.name == name })
        let skin = try #require(await store.skin(for: theme))
        func color(at point: CGPoint, isOn: Bool = false) throws -> SkinColor {
            let player = skin.draw([.window, .face(.mainWindow, isOn: isOn)], in: CGRect(origin: .zero, size: WinampSkin.playerSize))
            return try SkinFixture.color(in: player, x: Int(point.x), y: Int(point.y))
        }

        #expect(try color(at: icon) == SkinColor(hex: ink))
        #expect(try [false, true].map { try color(at: light, isOn: $0) } == offAndOn.map(SkinColor.init(hex:)))
    }

    @Test("File names match in any case, at the top level or in one folder", arguments: ["MAIN.BMP", "Main.bmp", "My Skin/main.BMP"])
    func fileNames(name: String) async throws {
        let skin = try await self.read([(name, Self.mainWindow)])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 10, y: 10) == Self.red)
    }

    @Test("Missing and damaged images come from Winamp Classic")
    func missingImages() async throws {
        let skin = try await self.read([("main.bmp", Self.mainWindow), ("cbuttons.bmp", Data("damaged".utf8))])
        #expect(try SkinFixture.color(in: skin.sheet(.main), x: 256, y: 97) == Self.red)
        #expect(try SkinFixture.color(in: skin.sheet(.transport), x: 33, y: 9) == SkinColor(hex: "97A8B9"))
        #expect(try SkinFixture.color(in: skin.sheet(.digits), x: 4, y: 0) == SkinColor(hex: "00F800"))
        #expect(skin.playlistColors.text == SkinColor(hex: "00FF00"))
    }

    @Test("A skin without a usable main window image is rejected", arguments: [nil, Data(), Data("damaged".utf8)])
    func noMainWindow(main: Data?) async throws {
        let url = try SkinFixture.write([("titlebar.bmp", Self.mainWindow)] + (main.map { [("main.bmp", $0)] } ?? []))
        defer { try? FileManager.default.removeItem(at: url) }
        try await self.expectRejected(url)
    }

    @Test("Untidy color files are read, and bad lines keep the default color")
    func untidyColors() async throws {
        let playlist = "; my colors\r\n[TEXT]\r\n  normal = #0a141e ; text\r\nCURRENT=28323C,\r\nNormalBG=#nothex\r\nFont=Arial"
        let visualizer = "1,2,3, // 0\r\n\r\n// note 9,9,9\n  4 , 5,\t6   // 1\nnonsense\n7,8,999\n10 11 12"
        let skin = try await self.read([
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

    private func read(_ files: [(name: String, contents: Data)]) async throws -> WinampSkin {
        try await self.read(SkinFixture.archive(files))
    }

    private func read(_ archive: Data) async throws -> WinampSkin {
        let url = try SkinFixture.write(archive)
        defer { try? FileManager.default.removeItem(at: url) }
        return try await self.withStore(url) { store, theme in
            await store.select(theme)
            #expect(store.selected == theme)
            return try #require(store.activeSkin)
        }
    }

    private static func deflate(_ data: Data) throws -> Data {
        try (data as NSData).compressed(using: .zlib) as Data
    }

    private func expectRejected(_ url: URL) async throws {
        try await self.withStore(url) { store, theme in
            await store.select(theme)
            #expect(await store.skin(for: theme) == nil)
            #expect(store.selected.name == "Default")
            #expect(store.activeSkin == nil)
            #expect(!store.isUsable(theme))
        }
    }

    private func withStore<Result>(_ url: URL, _ body: @MainActor (ThemeStore, Theme) async throws -> Result) async throws -> Result {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let theme = Theme(id: "test", title: "Test", credit: nil, skinURL: url)
        return try await body(ThemeStore(settings: isolated.make(), skins: Theme.builtInSkins + [theme]), theme)
    }
}

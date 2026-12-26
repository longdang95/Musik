import Foundation
import SwiftUI
import Testing
@testable import Musik

struct SkinColorsCase: CustomTestStringConvertible {
    static let classicSpectrum = [
        "0,0,0", "24,33,41", "239,49,16", "206,41,16", "214,90,0", "214,102,0", "214,115,0", "198,123,8",
        "222,165,24", "214,181,33", "189,222,41", "148,222,33", "41,206,16", "50,190,16", "57,181,16", "49,156,8",
        "41,148,0", "24,132,8", "255,255,255", "214,214,222", "181,189,189", "160,170,175", "148,156,165", "150,150,150",
    ]
    static let hardToRead = [
        SkinColorsCase(name: "Black on white", text: "000000", current: "0000FF", background: "FFFFFF", selected: "000080"),
        SkinColorsCase(name: "Middle gray", text: "808080", current: "808080", background: "808080", selected: "808080"),
        SkinColorsCase(name: "One dark color", text: "202020", current: "202020", background: "202020", selected: "202020"),
        SkinColorsCase(name: "Red on blue", text: "FF0000", current: "800000", background: "0000FF", selected: "FFFF00"),
    ]

    let name: String
    let text: String
    let current: String
    let background: String
    let selected: String

    var testDescription: String {
        self.name
    }

    var files: [(name: String, contents: Data)] {
        let playlist = "[Text]\r\nNormal=#\(self.text)\r\nCurrent=#\(self.current)\r\nNormalBG=#\(self.background)\r\nSelectedBG=#\(self.selected)"
        return [
            ("main.bmp", SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(red: 1, green: 2, blue: 3))),
            ("pledit.txt", Data(playlist.utf8)),
            ("viscolor.txt", Data(Self.classicSpectrum.joined(separator: "\n").utf8)),
        ]
    }
}

@Suite("Theme window colors", .serialized, .tags(.service))
@MainActor
struct ThemeWindowColorTests {
    nonisolated static let bundledIDs = ["winamp5-classified", "winamp3-classified", Theme.winampClassicID]

    @Test("Default leaves the window to the user's own settings", arguments: [true, false])
    func defaultTheme(colorMatch: Bool) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(colorMatch, .deepColorMatchEnabled)
        let store = ThemeStore(settings: isolated.make())

        #expect(store.windowTheme == nil)
        #expect(store.playerTheme == nil)
        #expect(store.windowScheme == nil)
        #expect(store.controllingTheme == nil)
        #expect(store.matchesArtwork == colorMatch)
        #expect(store.colorsWindow == colorMatch)
    }

    @Test("A skin pauses the appearance settings without changing them, and Default restores them", arguments: AppAppearance.allCases)
    func restoresSettings(appearance: AppAppearance) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(appearance.rawValue, .appearance)
        isolated.set(true, .deepColorMatchEnabled)
        isolated.set(true, .matchesHomeBackground)
        isolated.set(ColorMatchStyle.live.rawValue, .backgroundStyle)
        let settings = isolated.make()
        let store = ThemeStore(settings: settings)

        try await store.select(#require(store.themes.first { $0.id == Theme.winampClassicID }))
        #expect(store.controllingTheme?.name == "Winamp Classic")
        #expect(store.colorsWindow)
        #expect(!store.matchesArtwork)
        for current in [settings, isolated.make()] {
            #expect(current.appearance == appearance)
            #expect(current.deepColorMatchEnabled)
            #expect(current.matchesHomeBackground)
            #expect(current.backgroundStyle == .live)
        }

        await store.select(.standard)
        #expect(store.matchesArtwork)
        #expect(store.windowTheme == nil)
        #expect(store.windowScheme == nil)
    }

    @Test("Winamp Classic colors the window from its playlist and takes a spectrum color as accent")
    func winampClassic() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        try await store.select(#require(store.themes.first { $0.id == Theme.winampClassicID }))
        let theme = try #require(store.windowTheme)

        #expect(store.windowScheme == .dark)
        #expect(Self.hex(theme.base) == "000000")
        #expect(Self.hex(theme.primary) == "00FF00")
        #expect(Self.hex(theme.surface) == "0000C6")
        #expect(Self.hex(theme.accent) == "DEA518")
        #expect(theme.mesh.allSatisfy { $0 == theme.base })
    }

    @Test("A colorful current track is the accent, lightened only as far as contrast needs")
    func currentTrackAccent() async throws {
        try await self.withBundledSkin("winamp5-classified") { store in
            let theme = try #require(store.windowTheme)
            let current = OKLabColor(red: 0xBB / 255, green: 0xD2 / 255, blue: 1)
            #expect(Self.hex(theme.base) == "1C3D7D")
            #expect(Self.hex(theme.primary) == "FFFFFF")
            #expect(theme.accent.hueDistance(to: current) < 0.05)
            #expect(theme.accent.lightness - current.lightness < 0.08)
        }
    }

    @Test("Text and accent stay readable in every bundled skin", arguments: Self.bundledIDs)
    func bundledContrast(id: String) async throws {
        try await self.withBundledSkin(id, Self.expectReadable)
    }

    @Test("Text and accent stay readable when a skin's own colors are not", arguments: SkinColorsCase.hardToRead)
    func contrast(skin: SkinColorsCase) async throws {
        try await self.withStore(skin, Self.expectReadable)
    }

    @Test("The brightness of the skin's background picks light or dark, whatever the user's setting", arguments: AppAppearance.allCases)
    func scheme(appearance: AppAppearance) async throws {
        for id in Self.bundledIDs {
            try await self.withBundledSkin(id, appearance: appearance) { store in
                #expect(store.windowScheme == .dark)
            }
        }
        try await self.withStore(SkinColorsCase.hardToRead[0], appearance: appearance) { store in
            let window = try #require(store.windowTheme)
            let player = try #require(store.playerTheme)
            #expect(store.windowScheme == .light)
            #expect(Self.hex(window.base) == "FFFFFF")
            #expect(player.base.luminance < 0.18)
        }
    }

    private static func expectReadable(_ store: ThemeStore) throws {
        let window = try #require(store.windowTheme)
        let player = try #require(store.playerTheme)
        for theme in [window, player] {
            let selection = Self.selection(theme)
            #expect(selection.lightness != theme.base.lightness)
            for background in [theme.base, selection] {
                #expect(theme.primary.contrast(with: background) >= 6)
                #expect(theme.secondary.contrast(with: background) >= 4.5)
                #expect(theme.tertiary.contrast(with: background) >= 4.5)
                #expect(theme.accent.contrast(with: background) >= 4.5)
            }
            #expect(theme.onAccent.contrast(with: theme.accent) >= 4.5)
        }
    }

    private func withBundledSkin(_ id: String, appearance: AppAppearance = .system, _ body: (ThemeStore) throws -> Void) async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(appearance.rawValue, .appearance)
        let store = ThemeStore(settings: isolated.make())
        try await store.select(#require(store.themes.first { $0.id == id }))
        try body(store)
    }

    private func withStore(_ skin: SkinColorsCase, appearance: AppAppearance = .system, _ body: (ThemeStore) throws -> Void) async throws {
        let url = try SkinFixture.write(skin.files)
        defer { try? FileManager.default.removeItem(at: url) }
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(appearance.rawValue, .appearance)
        let theme = Theme(id: "test", title: skin.name, credit: nil, skinURL: url)
        let store = ThemeStore(settings: isolated.make(), skins: Theme.builtInSkins + [theme])
        await store.select(theme)
        try body(store)
    }

    private static func selection(_ theme: DeepColorTheme) -> OKLabColor {
        let opacity = DeepColorTheme.surfaceOpacity
        let rgb = theme.surface.displayRGB * opacity + theme.base.displayRGB * (1 - opacity)
        return OKLabColor(red: rgb.x, green: rgb.y, blue: rgb.z)
    }

    private static func hex(_ color: OKLabColor) -> String {
        let rgb = (color.displayRGB * 255).rounded(.toNearestOrEven)
        return String(format: "%02X%02X%02X", Int(rgb.x), Int(rgb.y), Int(rgb.z))
    }
}

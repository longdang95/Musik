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
    static let blueSpectrum = ["39,73,135", "0,34,99"] + Array(repeating: ["255,255,255", "39,73,135"], count: 7).joined() + Array(repeating: "255,255,255", count: 8)

    static let builtIn = [
        SkinColorsCase(name: "Winamp Classic", text: "00FF00", current: "FFFFFF", background: "000000", selected: "0000C6"),
        SkinColorsCase(name: "Winamp3 Classified", text: "C4FFC4", current: "FFFFFF", background: "000000", selected: "6B6B6F"),
        SkinColorsCase(name: "Winamp5 Classified", text: "FFFFFF", current: "BBD2FF", background: "1C3D7D", selected: "6788C9", spectrum: blueSpectrum),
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
    var spectrum = Self.classicSpectrum

    var testDescription: String {
        self.name
    }

    var files: [(name: String, contents: Data)] {
        let playlist = "[Text]\r\nNormal=#\(self.text)\r\nCurrent=#\(self.current)\r\nNormalBG=#\(self.background)\r\nSelectedBG=#\(self.selected)"
        return [
            ("main.bmp", SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(red: 1, green: 2, blue: 3))),
            ("pledit.txt", Data(playlist.utf8)),
            ("viscolor.txt", Data(self.spectrum.joined(separator: "\n").utf8)),
        ]
    }
}

@Suite("Theme window colors", .serialized, .tags(.service))
@MainActor
struct ThemeWindowColorTests {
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
    func restoresSettings(appearance: AppAppearance) throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(appearance.rawValue, .appearance)
        isolated.set(true, .deepColorMatchEnabled)
        isolated.set(true, .matchesHomeBackground)
        isolated.set(ColorMatchStyle.live.rawValue, .backgroundStyle)
        let settings = isolated.make()
        let store = ThemeStore(settings: settings)

        store.selected = try #require(store.themes.first { $0.id == Theme.winampClassicID })
        #expect(store.controllingTheme?.name == "Winamp Classic")
        #expect(store.colorsWindow)
        #expect(!store.matchesArtwork)
        for current in [settings, isolated.make()] {
            #expect(current.appearance == appearance)
            #expect(current.deepColorMatchEnabled)
            #expect(current.matchesHomeBackground)
            #expect(current.backgroundStyle == .live)
        }

        store.selected = .standard
        #expect(store.matchesArtwork)
        #expect(store.windowTheme == nil)
        #expect(store.windowScheme == nil)
    }

    @Test("Winamp Classic colors the window from its playlist and takes a spectrum color as accent")
    func winampClassic() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        store.selected = try #require(store.themes.first { $0.id == Theme.winampClassicID })
        let theme = try #require(store.windowTheme)

        #expect(store.windowScheme == .dark)
        #expect(Self.hex(theme.base) == "000000")
        #expect(Self.hex(theme.primary) == "00FF00")
        #expect(Self.hex(theme.surface) == "0000C6")
        #expect(Self.hex(theme.accent) == "DEA518")
        #expect(theme.mesh.allSatisfy { $0 == theme.base })
    }

    @Test("A colorful current track is the accent, lightened only as far as contrast needs")
    func currentTrackAccent() throws {
        try self.withStore(SkinColorsCase.builtIn[2]) { store in
            let theme = try #require(store.windowTheme)
            let current = OKLabColor(red: 0xBB / 255, green: 0xD2 / 255, blue: 1)
            #expect(Self.hex(theme.base) == "1C3D7D")
            #expect(Self.hex(theme.primary) == "FFFFFF")
            #expect(theme.accent.hueDistance(to: current) < 0.05)
            #expect(theme.accent.lightness - current.lightness < 0.08)
        }
    }

    @Test("Text and accent stay readable on the background and on selected rows", arguments: SkinColorsCase.builtIn + SkinColorsCase.hardToRead)
    func contrast(skin: SkinColorsCase) throws {
        try self.withStore(skin) { store in
            for theme in try [#require(store.windowTheme), #require(store.playerTheme)] {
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
    }

    @Test("The brightness of the skin's background picks light or dark, whatever the user's setting", arguments: AppAppearance.allCases)
    func scheme(appearance: AppAppearance) throws {
        for skin in SkinColorsCase.builtIn {
            try self.withStore(skin, appearance: appearance) { #expect($0.windowScheme == .dark) }
        }
        try self.withStore(SkinColorsCase.hardToRead[0], appearance: appearance) { store in
            #expect(store.windowScheme == .light)
            #expect(try Self.hex(#require(store.windowTheme).base) == "FFFFFF")
            #expect(try #require(store.playerTheme).base.luminance < 0.18)
        }
    }

    private func withStore(_ skin: SkinColorsCase, appearance: AppAppearance = .system, _ body: (ThemeStore) throws -> Void) throws {
        let url = try SkinFixture.write(skin.files)
        defer { try? FileManager.default.removeItem(at: url) }
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set(appearance.rawValue, .appearance)
        let theme = Theme(id: "test", title: skin.name, credit: nil, skinURL: url)
        let store = ThemeStore(settings: isolated.make(), skins: Theme.builtInSkins + [theme])
        store.selected = theme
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

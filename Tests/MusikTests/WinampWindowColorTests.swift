import CoreGraphics
import Foundation
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service))
@MainActor
struct WinampWindowColorTests {
    private static let grid = SkinColor(0x00C6FF)
    private static let mainWindow = SkinFixture.bitmap(width: 275, height: 116, color: SkinColor(0x010203))

    @Test("Lists, headers and buttons take the skin's own colors where they are readable", arguments: [
        ("Winamp Classic", ["000000", "00FF00", "0000C6", "484878", "FFFFFF", "6C6CB4", "383757", "FFFFFF", "393942"]),
        ("Winamp3 Classified", ["000000", "C4FFC4", nil, "60606D", "FFFFFF", "8C8CA0", "60606D", "FFFFFF", "000000"]),
        ("Winamp5 Classified", ["1C3D7D", "FFFFFF", nil, "CCD0D9", "000000", "F6F6F8", "7F8795", nil, "000000"]),
    ])
    func skinColors(name: String, expected: [String?]) async throws {
        let colors = try await self.bundled(name).windowColors
        let found = [
            colors.list.background, colors.list.text, colors.list.selection, colors.header.background, colors.header.text,
            colors.header.topEdge, colors.background, colors.text, colors.buttonText(),
        ]
        for (index, hex) in expected.enumerated() {
            guard let hex else { continue }
            #expect(found[index] == SkinColor(hex: hex), "\(index)")
        }
    }

    @Test("Text stays readable in every built-in skin, also on selected rows", arguments: WinampWindowArtTests.skins)
    func contrast(name: String) async throws {
        try await self.expectReadable(self.bundled(name).windowColors)
    }

    @Test("Text stays readable when a skin's own colors are not", arguments: [
        [0x808080], [0x202020], [0xFFFFFF, 0x000000, 0x0000FF], [0x0000FF, 0xFF0000, 0xFFFF00], [0x000000, 0x000000, 0xFFFFFF],
    ])
    func hardToRead(colors: [UInt32]) async throws {
        let controls = SkinFixture.bitmap(width: 130, height: 75) { x, y in
            y == 0 && x >= 48 && x < 96 && x % 2 == 0 ? SkinColor(colors[(x / 2) % colors.count]) : Self.grid
        }
        try await self.expectReadable(self.read([("genex.bmp", controls)]).windowColors)
    }

    @Test("Button and title lettering is readable on the images behind it, and faint on a disabled button", arguments: WinampWindowArtTests.skins)
    func lettering(name: String) async throws {
        let skin = try await self.bundled(name)
        func average(_ sprites: [WinampSprite], _ area: CGRect) throws -> SkinColor {
            let colors = try SkinFixture.colors(in: skin.draw(sprites, in: area))
            return try #require(SkinColor(averageOf: colors))
        }
        for (isPressed, isEnabled) in [(false, true), (true, true), (false, false)] {
            let sprites = WinampSprite.button(width: 60, isPressed: isPressed, isEnabled: isEnabled)
            let text = skin.windowColors.buttonText(isPressed: isPressed, isEnabled: isEnabled)
            let contrast = try Self.contrast(text, average(sprites, CGRect(x: 6, y: 4, width: 48, height: 8)))
            #expect(isEnabled ? contrast >= 4.5 : (1.3 ... 4.5).contains(contrast), "\(isPressed) \(isEnabled)")
        }
        for isActive in [true, false] {
            let frame = WinampFrame(size: CGSize(width: 400, height: 100), titleWidth: 80, isActive: isActive)
            #expect(try Self.contrast(skin.windowColors.titleText(isActive: isActive), average(frame.sprites, frame.titleFrame)) >= 4.5)
        }
    }

    @Test("Colors missing from a skin's image are Winamp's own")
    func missingColors() async throws {
        let blank = SkinFixture.bitmap(width: 130, height: 75, color: Self.grid)
        let colors = try await self.read([("genex.bmp", blank)]).windowColors
        #expect(colors.list.background == SkinColor(0x000000))
        #expect(colors.list.text == SkinColor(0x00FF00))
        #expect(colors.list.selection == SkinColor(0x0000C6))
        #expect(colors.header.background == SkinColor(0x484878))
    }

    @Test("A skin without window images uses those of Winamp Classic, title letters and colors included")
    func missingImages() async throws {
        let classic = try await self.bundled("Winamp Classic")
        let damaged = Data("damaged".utf8)
        for skin in try await [self.read([]), self.read([("gen.bmp", damaged), ("genex.bmp", damaged)])] {
            for sheet in [WinampSkin.Sheet.frame, .controls, .disabledControls] {
                #expect(skin.sheet(sheet) != nil)
                #expect(skin.sheet(sheet).flatMap(SkinBitmap.init) == classic.sheet(sheet).flatMap(SkinBitmap.init), "\(sheet)")
            }
            #expect(skin.title("LIBRARY", isActive: true).flatMap(SkinBitmap.init) == classic.title("LIBRARY", isActive: true).flatMap(SkinBitmap.init))
            #expect(skin.title("LIBRARY", isActive: true) != nil)
            #expect(skin.windowColors == classic.windowColors)
        }
    }

    private func expectReadable(_ colors: WinampWindowColors) {
        #expect(colors.list.selection != colors.list.background)
        for background in [colors.list.background, colors.list.selection] {
            #expect(Self.contrast(colors.list.text, background) >= 6)
            #expect(Self.contrast(colors.list.secondaryText, background) >= 4.5)
            #expect(Self.contrast(colors.list.currentText, background) >= 4.5)
        }
        #expect(Self.contrast(colors.header.text, colors.header.background) >= 4.5)
        #expect(Self.contrast(colors.text, colors.background) >= 4.5)
    }

    private static func contrast(_ first: SkinColor, _ second: SkinColor) -> Double {
        OKLabColor(first).contrast(with: OKLabColor(second))
    }

    private func bundled(_ name: String) async throws -> WinampSkin {
        try await self.skin(named: name, in: Theme.builtInSkins)
    }

    private func read(_ files: [(name: String, contents: Data)]) async throws -> WinampSkin {
        let url = try SkinFixture.write([("main.bmp", Self.mainWindow)] + files)
        defer { try? FileManager.default.removeItem(at: url) }
        return try await self.skin(named: "Test", in: Theme.builtInSkins + [Theme(id: "test", title: "Test", credit: nil, skinURL: url)])
    }

    private func skin(named name: String, in skins: [Theme]) async throws -> WinampSkin {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make(), skins: skins)
        let theme = try #require(store.themes.first { $0.name == name })
        return try #require(await store.skin(for: theme))
    }
}

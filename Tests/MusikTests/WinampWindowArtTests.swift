import CoreGraphics
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service))
@MainActor
struct WinampWindowArtTests {
    nonisolated static let skins = ["Winamp Classic", "Winamp3 Classified", "Winamp5 Classified"]
    private static let grid = SkinColor(0x00C6FF)

    @Test("The window frame reaches every edge at any size, and none of the lines between the images show", arguments: Self.skins)
    func frame(name: String) async throws {
        let skin = try await self.skin(name)
        for size in [WinampFrame.minimumSize, CGSize(width: 301, height: 97), CGSize(width: 640, height: 233)] {
            for isActive in [true, false] {
                let frame = WinampFrame(size: size, titleWidth: 60, isActive: isActive, isClosePressed: !isActive)
                let bounds = CGRect(origin: .zero, size: size)
                let image = try #require(skin.draw(frame.sprites, in: bounds).flatMap(SkinBitmap.init))
                #expect(!image.points.contains { image[$0] == Self.grid }, "\(size)")
                let border = image.points.filter { !frame.contentFrame.contains(CGPoint(x: $0.x, y: $0.y)) }
                #expect(border.allSatisfy { point in frame.sprites.contains { $0.frame.contains(CGPoint(x: point.x, y: point.y)) } }, "\(size)")
                #expect(frame.sprites.allSatisfy { bounds.contains($0.frame) }, "\(size)")
            }
        }
    }

    @Test("The frame's images sit in their places, and the title bar dims in the background", arguments: [
        ("Winamp Classic", ["ECCE7A", "86774D", "6A6A7A", "2A2940", "2B2A43"]),
        ("Winamp3 Classified", ["D3B069", "74613A", "8C8CA0", "9F9FB5", "1C1C20"]),
        ("Winamp5 Classified", ["C2C7D2", "757F96", "989FAC", "7F8795", "000000"]),
    ])
    func framePlaces(name: String, colors: [String]) async throws {
        let skin = try await self.skin(name)
        func color(_ x: Int, _ y: Int, isActive: Bool = true) throws -> SkinColor {
            let size = CGSize(width: 400, height: 150)
            let frame = WinampFrame(size: size, titleWidth: 60, isActive: isActive)
            return try SkinFixture.color(in: skin.draw(frame.sprites, in: CGRect(origin: .zero, size: size)), x: x, y: y)
        }
        let found = try [color(100, 9), color(100, 9, isActive: false), color(1, 80), color(393, 80), color(200, 149)]
        #expect(found == colors.map(SkinColor.init(hex:)))
    }

    @Test("Titles are set in the skin's own letters, with a second set for the background", arguments: [
        ("Winamp Classic", 77, ["FFFFFF", "D4D4D9", "9494A0", "7F7F8C"]),
        ("Winamp3 Classified", 77, ["FFFFFF", "FCFCFC", "90909C", "8F8F9B"]),
        ("Winamp5 Classified", 81, ["F8F8FA", "061C47", "9BA3B4", "11254F"]),
    ])
    func title(name: String, width: Int, colors: [String]) async throws {
        let skin = try await self.skin(name)
        let images = try [true, false].map { try #require(skin.title("a Library mix", isActive: $0)) }
        let found = try images.flatMap { image in
            #expect(image.width == width)
            #expect(image.height == 7)
            return try [SkinFixture.color(in: image, x: name == "Winamp5 Classified" ? 4 : 2, y: 1), SkinFixture.color(in: image, x: 0, y: 6)]
        }
        #expect(found == colors.map(SkinColor.init(hex:)))
    }

    @Test("A title with anything but A to Z and spaces has no skin lettering", arguments: ["", "Bibliothèque", "ライブラリ", "Mix 2", "R&B"])
    func otherTitles(text: String) async throws {
        #expect(try await self.skin("Winamp Classic").title(text, isActive: true) == nil)
    }

    @Test("A button of any width keeps its ends, and has its own look when pressed and when disabled", arguments: [
        ("Winamp Classic", ["ADB5C6", "BDCED6", "BDCED6", "4A5A6B"]),
        ("Winamp3 Classified", ["12121E", "B4AAA2", "8E8781", "12121E"]),
        ("Winamp5 Classified", ["000000", "C7CBD5", "C7CBD5", "000000"]),
    ])
    func button(name: String, colors: [String]) async throws {
        let skin = try await self.skin(name)
        for width in [16, 47, 200] {
            func button(isPressed: Bool = false, isEnabled: Bool = true) throws -> SkinBitmap {
                let sprites = WinampSprite.button(width: width, isPressed: isPressed, isEnabled: isEnabled)
                let image = skin.draw(sprites, in: CGRect(x: 0, y: 0, width: width, height: 15))
                return try #require(image.flatMap(SkinBitmap.init))
            }
            let normal = try button()
            let found = [0, 3, width - 4, width - 1].map { normal[SkinPoint(x: $0, y: 7)] }
            #expect(found == colors.map(SkinColor.init(hex:)), "\(width)")
            for state in try [normal, button(isPressed: true), button(isEnabled: false)] {
                #expect(!state.points.contains { state[$0] == Self.grid })
            }
            #expect(try button(isPressed: true) != normal)
            #expect(try button(isEnabled: false) != normal)
            #expect(try button(isEnabled: false) != button(isPressed: true))
        }
    }

    @Test("Scroll arrows and thumbs are cut out whole, pressed ones differ, and disabled arrows are fainter", arguments: Self.skins)
    func scrollBars(name: String) async throws {
        let skin = try await self.skin(name)
        func bitmap(_ sprite: WinampSprite, width: Int, height: Int) throws -> SkinBitmap {
            let bitmap = try #require(skin.image(sprite).flatMap(SkinBitmap.init))
            #expect(bitmap.width == width && bitmap.height == height)
            #expect(!bitmap.points.contains { bitmap[$0] == Self.grid })
            return bitmap
        }
        var arrows: [SkinBitmap] = []
        for arrow in WinampScrollArrow.allCases {
            let normal = try bitmap(.scrollArrow(arrow), width: 14, height: 14)
            let disabled = try bitmap(.scrollArrow(arrow, isEnabled: false), width: 14, height: 14)
            #expect(try bitmap(.scrollArrow(arrow, isPressed: true), width: 14, height: 14) != normal)
            #expect(try bitmap(.scrollArrow(arrow, isPressed: true, isEnabled: false), width: 14, height: 14) == disabled)
            #expect(Self.contrast(disabled) <= Self.contrast(normal) * 3 / 4)
            #expect(!arrows.contains(normal))
            arrows.append(normal)
        }
        #expect(try bitmap(.verticalThumb(), width: 14, height: 28) != bitmap(.verticalThumb(isPressed: true), width: 14, height: 28))
        #expect(try bitmap(.horizontalThumb(), width: 28, height: 14) != bitmap(.horizontalThumb(isPressed: true), width: 28, height: 14))
    }

    private static func contrast(_ arrow: SkinBitmap) -> Int {
        let light = arrow.points.filter { (3 ... 10).contains($0.x) && (3 ... 10).contains($0.y) }.compactMap { arrow[$0]?.luminance }
        return (light.max() ?? 0) - (light.min() ?? 0)
    }

    private func skin(_ name: String) async throws -> WinampSkin {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        let theme = try #require(store.themes.first { $0.name == name })
        return try #require(await store.skin(for: theme))
    }
}

import CoreGraphics
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service))
@MainActor
struct WinampButtonFaceTests {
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

    @Test("Disabled buttons are fainter than enabled ones in every built-in skin, on or off, and don't look pressed")
    func disabledFaces() async throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let store = ThemeStore(settings: isolated.make())
        for theme in store.themes.dropFirst() {
            let skin = try #require(await store.skin(for: theme))
            func contrast(_ sprite: WinampSprite, in area: CGRect = CGRect(x: 6, y: 4, width: 7, height: 5)) throws -> Int {
                let light = try SkinFixture.colors(in: skin.image(sprite)?.cropping(to: area)).map(\.luminance)
                return try #require(light.max()) - #require(light.min())
            }
            for button in WinampButton.allCases {
                for isOn in [false, true] {
                    let disabled = WinampSprite.face(button, isOn: isOn, isEnabled: false)
                    let pressed = WinampSprite.face(button, isOn: isOn, isPressed: true)
                    #expect(try (1 ... contrast(.face(button, isOn: isOn)) * 3 / 4).contains(contrast(disabled)), "\(theme.name) \(button)")
                    #expect(try SkinFixture.colors(in: skin.image(disabled)) != SkinFixture.colors(in: skin.image(pressed)), "\(theme.name) \(button)")
                }
            }
            for button in WinampSprite.smallTransport {
                let middle = CGRect(origin: .zero, size: button.source.size).insetBy(dx: 2, dy: 2)
                let painted = button.from(.playlist).movingSource(x: 126, y: 72)
                let disabled = button.from(.disabledCorner)
                #expect(try (1 ... contrast(painted, in: middle) * 3 / 4).contains(contrast(disabled, in: middle)), "\(theme.name) \(button.position)")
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
}

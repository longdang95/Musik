import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Text size section", .serialized, .tags(.service))
@MainActor
struct TextSizeSectionTests {
    @Test("Themes settings have a labelled picker for each area, and Reset is available once a size differs from Standard")
    func section() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let scene = PageScene(skin: nil, width: 600, height: 1100) { _, _ in ThemesSettingsView() }
        defer { scene.close() }

        #expect(await scene.settles { Self.values(in: scene).count == 4 })
        #expect(Self.values(in: scene) == [
            "Song Lists": "Standard", "Search Results": "Standard", "Sidebar": "Standard", "Queue and Lyrics": "Standard",
        ])
        #expect(scene.button(containing: "Reset")?.isEnabled == false)

        SettingsManager.shared.textSizes = TextSizes(songLists: .small, searchResults: .large, sidebar: .extraLarge, queueAndLyrics: .largest)
        #expect(await scene.settles { Self.values(in: scene)["Queue and Lyrics"] == "Largest" })
        #expect(Self.values(in: scene) == [
            "Song Lists": "Small", "Search Results": "Large", "Sidebar": "Extra Large", "Queue and Lyrics": "Largest",
        ])
        #expect(await scene.settles { scene.button(containing: "Reset")?.isEnabled == true })
        let reset = scene.button(containing: "Reset")
        _ = try #require(reset).object.perform(NSSelectorFromString("accessibilityPerformPress"))
        #expect(await scene.settles { SettingsManager.shared.textSizes == TextSizes() })
        #expect(await scene.settles { scene.button(containing: "Reset")?.isEnabled == false })
    }

    private static func values(in scene: PageScene) -> [String: String] {
        let pickers = scene.elements.filter { $0.role == NSAccessibility.Role.popUpButton.rawValue }
        return Dictionary(pickers.map { ($0.label, $0.value) }) { first, _ in first }
    }
}

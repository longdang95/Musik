import Testing
@testable import Musik

@Suite("Text size settings", .serialized, .tags(.service))
@MainActor
struct TextSizeSettingsTests {
    @Test("Every area starts at Standard, keeps its own size, and is saved under its own key")
    func persistence() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let settings = isolated.make()
        #expect(settings.textSizes == TextSizes(songLists: .standard, searchResults: .standard, sidebar: .standard, queueAndLyrics: .standard))

        settings.textSizes = TextSizes(songLists: .small, searchResults: .large, sidebar: .extraLarge, queueAndLyrics: .largest)
        #expect(isolated.stored(.textSizeSongLists) as? String == "small")
        #expect(isolated.stored(.textSizeSearchResults) as? String == "large")
        #expect(isolated.stored(.textSizeSidebar) as? String == "extraLarge")
        #expect(isolated.stored(.textSizeQueueAndLyrics) as? String == "largest")
        #expect(isolated.make().textSizes == settings.textSizes)
    }

    @Test("An unknown saved size counts as Standard and leaves the other areas alone")
    func unknownValue() throws {
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        isolated.set("enormous", .textSizeSongLists)
        isolated.set(3, .textSizeSearchResults)
        isolated.set("large", .textSizeSidebar)
        #expect(isolated.make().textSizes == TextSizes(sidebar: .large))
        #expect(isolated.stored(.textSizeSongLists) as? String == "enormous")
        #expect(isolated.stored(.textSizeQueueAndLyrics) == nil)
        isolated.make().textSizes.sidebar = .small
        #expect(isolated.stored(.textSizeSongLists) as? String == "enormous")
    }
}

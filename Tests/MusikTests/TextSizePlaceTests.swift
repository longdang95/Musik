import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Text size place", .serialized, .tags(.service))
@MainActor
struct TextSizePlaceTests {
    @Test("Lyrics that open in the middle of a song leave the reader's own scrolling alone")
    func openingLyrics() async throws {
        let scene = Self.lyricsScene(line: 25)
        defer { scene.close() }
        #expect(await scene.settles { (scene.scrollView?.contentView.bounds.minY ?? 0) > 0 })
        let scrollView = try #require(scene.scrollView)
        await Self.wheel(scrollView, by: 3000)
        let offset = scrollView.contentView.bounds.minY
        try await Task.sleep(for: .milliseconds(400))
        #expect(abs(scrollView.contentView.bounds.minY - offset) < 2)
    }

    @Test("A line that starts right after a size change becomes the centered one")
    func nextLine() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let scene = Self.lyricsScene(line: 25)
        defer { scene.close() }
        #expect(await scene.settles { Self.isCentered("Line 25", in: scene) })
        try await Task.sleep(for: .seconds(1))
        SettingsManager.shared.textSizes.queueAndLyrics = .largest
        try await Task.sleep(for: .milliseconds(80))
        scene.harness.player.currentLyricsLineIndex = 29
        try await Task.sleep(for: .milliseconds(1500))
        #expect(await scene.settles { Self.isCentered("Line 29", in: scene) }, "\(String(describing: scene.element("Line 29")?.frame))")
    }

    @Test("Scrolling right after a size change stops the lyrics from moving back")
    func scrollingLyrics() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        let scene = Self.lyricsScene(line: 25)
        defer { scene.close() }
        #expect(await scene.settles { Self.isCentered("Line 25", in: scene) })
        try await Task.sleep(for: .seconds(1))
        let scrollView = try #require(scene.scrollView)
        SettingsManager.shared.textSizes.queueAndLyrics = .largest
        try await Task.sleep(for: .milliseconds(60))
        await Self.wheel(scrollView, by: 3000)
        let offset = scrollView.contentView.bounds.minY
        try await Task.sleep(for: .milliseconds(500))
        #expect(abs(scrollView.contentView.bounds.minY - offset) < 2)
    }

    @Test("Unsynced lyrics keep the same relative position")
    func plainLyrics() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        try await AppWindowScene.run(theme: nil) { scene in
            await scene.play("a")
            scene.player.showLyrics = true
            await scene.showAfterLookup(.plain(Lyrics(text: (0 ..< 300).map { "Line \($0)" }.joined(separator: "\n"), source: nil)))
            let tall = { scene.views(NSScrollView.self).max { Self.height(of: $0) < Self.height(of: $1) } }
            #expect(await scene.settles { tall().map(Self.height) ?? 0 > 4000 })
            let scrollView = try #require(tall())
            await scene.draws()
            await Self.scroll(scrollView, to: Self.height(of: scrollView) * 0.4)
            for size in [TextSize.largest, .small, .standard] {
                let height = Self.height(of: scrollView)
                SettingsManager.shared.textSizes.queueAndLyrics = size
                #expect(await scene.settles { Self.height(of: scrollView) != height })
                try await Task.sleep(for: .milliseconds(400))
                let place = scrollView.contentView.bounds.minY / Self.height(of: scrollView)
                #expect(abs(place - 0.4) < 0.01, "\(size) \(place)")
            }
            scene.player.showLyrics = false
        }
    }

    @Test("The queue keeps its middle row when the playing song is elsewhere", arguments: [QueueDisplayMode.popup, .sidepanel])
    func queue(mode: QueueDisplayMode) async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        SettingsManager.shared.textSizes = TextSizes()
        try await AppWindowScene.run(theme: nil) { scene in
            await scene.player.playQueue(TestFixtures.makeSongs(count: 100), startingAt: 5)
            scene.confirm()
            scene.player.queueDisplayMode = mode
            scene.player.showQueue = true
            let table = { scene.views(NSTableView.self).first { $0.numberOfRows == 100 } }
            #expect(await scene.settles { table() != nil })
            await scene.draws()
            let list = try #require(table())
            let scrollView = try #require(list.enclosingScrollView)
            await Self.scroll(scrollView, to: list.rect(ofRow: 60).minY)
            let rows = list.rows(in: list.visibleRect)
            let middle = rows.location + rows.length / 2
            for size in [TextSize.largest, .small, .standard] {
                let height = Self.rowHeight(in: list)
                SettingsManager.shared.textSizes.queueAndLyrics = size
                #expect(await scene.settles { Self.rowHeight(in: list) != height })
                try await Task.sleep(for: .milliseconds(400))
                #expect(list.visibleRect.contains(list.rect(ofRow: middle)), "\(size) \(middle) \(list.rows(in: list.visibleRect))")
            }
            scene.player.showQueue = false
        }
    }

    @Test("The artist page keeps the shelf that is in view, and the playing song")
    func artist() async throws {
        let sizes = SettingsManager.shared.textSizes
        defer { SettingsManager.shared.textSizes = sizes }
        for isSkinned in [true, false] {
            SettingsManager.shared.textSizes = TextSizes()
            let scene = try await Self.artistScene(isSkinned: isSkinned)
            defer { scene.close() }
            #expect(await scene.settles { scene.element("Shelf 7") != nil })
            let scrollView = try #require(scene.scrollView)
            await Self.scroll(scrollView, to: 1100)
            let shown = (0 ..< 8).map { "Shelf \($0)" }.filter { Self.isShown($0, in: scene) }
            let kept = try #require(shown.last)
            for size in [TextSize.largest, .small, .largest] {
                SettingsManager.shared.textSizes.songLists = size
                try await Task.sleep(for: .milliseconds(500))
                #expect(await scene.settles { Self.isShown(kept, in: scene) }, "\(isSkinned) \(kept) \(size)")
            }

            SettingsManager.shared.textSizes.songLists = .standard
            await Self.scroll(scrollView, to: 0)
            let last = try #require(scene.button(containing: "Example song 5,"))
            await scene.harness.player.playQueue([SongTableTests.songs(5)[4]], startingAt: 0)
            await Self.scroll(scrollView, to: max(0, scene.window.frame.minY - last.frame.minY + 12))
            #expect(await scene.settles { scene.button(containing: "Example song 5,").map { scene.window.frame.contains($0.frame) } == true })
            SettingsManager.shared.textSizes.songLists = .largest
            try await Task.sleep(for: .milliseconds(500))
            #expect(await scene.settles { scene.button(containing: "Example song 5,").map { scene.window.frame.contains($0.frame) } == true })
        }
    }

    static func scroll(_ scrollView: NSScrollView, to offset: CGFloat) async {
        for _ in 0 ..< 5 {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: offset))
            scrollView.reflectScrolledClipView(scrollView.contentView)
            scrollView.window?.contentView?.layoutSubtreeIfNeeded()
            try? await Task.sleep(for: .milliseconds(60))
        }
    }

    private static func wheel(_ scrollView: NSScrollView, by distance: Int32) async {
        for (phase, delta) in [(CGScrollPhase.began, distance / 2), (.changed, distance / 2), (.ended, 0)] {
            guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: delta, wheel2: 0, wheel3: 0) else { return }
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase.rawValue))
            NSEvent(cgEvent: event).map(scrollView.scrollWheel)
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    private static func rowHeight(in table: NSTableView) -> CGFloat {
        table.rect(ofRow: table.rows(in: table.visibleRect).location + 1).height
    }

    private static func height(of scrollView: NSScrollView) -> CGFloat {
        scrollView.documentView?.frame.height ?? 0
    }

    private static func isShown(_ label: String, in scene: PageScene) -> Bool {
        scene.element(label).map { scene.window.frame.contains($0.frame) } ?? false
    }

    private static func isCentered(_ label: String, in scene: PageScene) -> Bool {
        scene.element(label).map { abs($0.frame.midY - scene.window.frame.midY) < 40 } ?? false
    }

    private static func lyricsScene(line: Int) -> PageScene {
        let lyrics = SyncedLyrics(lines: (0 ..< 60).map { SyncedLyricLine(timeInMs: $0 * 1000, duration: 1000, text: "Line \($0)") }, source: "Test")
        return PageScene(skin: nil) { harness, _ in
            harness.player.currentLyricsLineIndex = line
            return LyricsHost(lyrics: lyrics).textSize(\.queueAndLyrics)
        }
    }

    private static func artistScene(isSkinned: Bool) async throws -> PageScene {
        let skin = isSkinned ? try await SkinFixture.bundled() : nil
        let artist = TestFixtures.makeArtist(id: "UC-test")
        let sections = (0 ..< 8).map { index in
            ArtistDetailSection(title: "Shelf \(index)", content: .albums([TestFixtures.makeAlbum(id: "MPRE\(index)")]))
        }
        return PageScene(skin: skin) { harness, _ in
            harness.client.artistDetails[artist.id] = ArtistDetail(
                artist: artist, description: nil, songs: SongTableTests.songs(5), orderedSections: sections, thumbnailURL: nil, channelId: nil
            )
            return NavigationStack { ArtistDetailView(artist: artist, viewModel: ArtistDetailViewModel(artist: artist, client: harness.client)) }
        }
    }
}

private struct LyricsHost: View {
    let lyrics: SyncedLyrics
    @Environment(PlayerService.self) private var player

    var body: some View {
        SyncedLyricsDisplayView(lyrics: self.lyrics, currentLineIndex: self.player.currentLyricsLineIndex, displayTimeMs: nil) { _ = $0 }
    }
}

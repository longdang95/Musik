import Foundation
import Testing
@testable import Musik

@Suite("Dynamic Island lyrics", .serialized, .tags(.service), .timeLimit(.minutes(1)))
@MainActor
struct DynamicIslandLyricsTests {
    private static let verse = """
    [00:10.00]First line
    [00:14.00]Second line
    [00:18.00]
    [00:19.00]Third line
    [00:23.00]
    [00:40.00]Last line
    """

    private static func service() -> SyncedLyricsService {
        SyncedLyricsService(providers: [StubLyricsProvider(["a": self.verse, "b": "[00:01.00]Opening\n[00:60.00]Much later"])])
    }

    private static func info(_ videoId: String) -> LyricsSearchInfo {
        LyricsSearchInfo(title: videoId, artist: "Artist", album: nil, duration: 200, videoId: videoId)
    }

    @Test("A line stays through a short blank; the intro, long breaks, and the end have no line")
    func blankLines() throws {
        let lyrics = try #require(LRCParser.parse(Self.verse))
        let shown = [9999, 10000, 14500, 18500, 19000, 23000, 39999, 40000, 45000].map { lyrics.sungLine(at: $0)?.text }
        #expect(shown == [nil, "First line", "Second line", "Second line", "Third line", nil, nil, "Last line", nil])
    }

    @Test("A line stays through a short gap before the next one, but not through a long one")
    func gapsBetweenLines() {
        let lyrics = SyncedLyrics(
            lines: [
                SyncedLyricLine(timeInMs: 1000, duration: 2000, text: "One"),
                SyncedLyricLine(timeInMs: 3500, duration: 1000, text: "Two"),
                SyncedLyricLine(timeInMs: 9000, duration: 1000, text: "Three"),
            ],
            source: "Test"
        )
        let shown = [999, 1000, 3200, 3500, 4500, 9000, 10000].map { lyrics.sungLine(at: $0)?.text }
        #expect(shown == [nil, "One", "One", "Two", nil, "Three", nil])
    }

    @Test("The line follows the music, and gives way to the title while paused, during ads, and once the next song starts")
    func followsPlayback() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        let service = Self.service()
        await player.playQueue(PlayerHarness.songs("a", "b"), startingAt: 0)
        await service.fetchLyrics(for: Self.info("a"))
        service.follow(player)
        defer { player.lyricsTimeline.stop() }

        harness.confirm(progress: 11)
        #expect(service.sungLine(for: player)?.text == "First line")
        harness.confirm(progress: 14.5)
        #expect(service.sungLine(for: player)?.text == "Second line")
        player.state = .buffering
        #expect(service.sungLine(for: player)?.text == "Second line")
        player.state = .playing

        harness.confirm(playing: false, progress: 14.6)
        #expect(service.sungLine(for: player) == nil)
        harness.confirm(progress: 14.7)
        #expect(service.sungLine(for: player)?.text == "Second line")

        harness.confirm(progress: 1, isAd: true)
        #expect(service.sungLine(for: player) == nil)
        harness.confirm(progress: 14.8)
        #expect(service.sungLine(for: player)?.text == "Second line")

        await player.next()
        #expect(service.sungLine(for: player) == nil)
    }

    @Test("Lyrics are sung only over the song they were looked up for")
    func belongsToItsSong() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        let service = Self.service()
        await player.playQueue(PlayerHarness.songs("b"), startingAt: 0)
        await service.fetchLyrics(for: Self.info("a"))
        service.follow(player)
        defer { player.lyricsTimeline.stop() }
        harness.confirm(progress: 11)
        #expect(service.sungLine(for: player) == nil)

        await service.fetchLyrics(for: Self.info("b"))
        service.follow(player)
        #expect(service.sungLine(for: player)?.text == "Opening")
    }

    @Test("New lyrics wait for their own position instead of borrowing the previous song's")
    func waitsForPosition() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        let service = Self.service()
        await player.playQueue(PlayerHarness.songs("a", "b"), startingAt: 0)
        await service.fetchLyrics(for: Self.info("a"))
        service.follow(player)
        defer { player.lyricsTimeline.stop() }
        harness.confirm(progress: 14.5)
        #expect(service.sungLine(for: player)?.text == "Second line")

        await player.next()
        harness.confirm(progress: 14.5)
        await service.fetchLyrics(for: Self.info("b"))
        await confirmation("Whoever shows the line hears that it arrived") { arrived in
            withObservationTracking {
                #expect(service.sungLine(for: player) == nil)
            } onChange: {
                arrived()
            }
            service.follow(player)
        }
        #expect(service.sungLine(for: player)?.text == "Opening")
    }
}

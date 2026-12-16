import Foundation
import Testing
@testable import Musik

@Suite(.serialized, .tags(.service), .timeLimit(.minutes(1)))
@MainActor
struct SyncedLyricsServiceTests {
    private struct Provider: LyricsProvider {
        let name: String
        let calls = LockedCounter()
        let handler: @Sendable (LyricsSearchInfo) async -> LyricResult

        init(_ name: String, _ result: LyricResult) {
            self.name = name
            self.handler = { _ in result }
        }

        init(_ name: String, search: @escaping @Sendable (LyricsSearchInfo) async -> LyricResult) {
            self.name = name
            self.handler = search
        }

        func search(info: LyricsSearchInfo) async -> LyricResult {
            self.calls.increment()
            return await self.handler(info)
        }
    }

    private static let plain = Lyrics(text: "Plain lyrics", source: "Plain Source")
    private static let ytPlain = Lyrics(text: "YTMusic lyrics", source: "YTMusic Source")
    private static let synced = SyncedLyrics(lines: [SyncedLyricLine(timeInMs: 0, duration: 5000, text: "Synced line")], source: "LRCLib")

    private static func info(_ videoId: String = "video", title: String = "Song") -> LyricsSearchInfo {
        LyricsSearchInfo(title: title, artist: "Artist", album: nil, duration: 180, videoId: videoId)
    }

    @Test("Prefers synced lyrics, then YTMusic plain lyrics, then provider order")
    func ranking() async {
        let plainArrived = AsyncGate()
        let (ytPlain, synced) = (Self.ytPlain, Self.synced)
        let ytMusic = Provider("YTMusic") { _ in
            await plainArrived.open()
            return .plain(ytPlain)
        }
        let delayedSynced = Provider("LRCLib") { _ in
            await plainArrived.wait()
            try? await Task.sleep(for: .milliseconds(50))
            return .synced(synced)
        }
        let cases: [([Provider], LyricResult)] = [
            ([Provider("Plain", .plain(Self.plain)), Provider("LRCLib", .synced(Self.synced))], .synced(Self.synced)),
            ([Provider("Genius", .plain(Self.plain)), Provider("YTMusic", .plain(Self.ytPlain))], .plain(Self.ytPlain)),
            ([ytMusic, delayedSynced], .synced(Self.synced)),
            ([Provider("A", .plain(Self.plain)), Provider("B", .plain(Self.ytPlain))], .plain(Self.plain)),
        ]
        for (providers, expected) in cases {
            let service = SyncedLyricsService(providers: providers)
            await service.fetchLyrics(for: Self.info())
            #expect(service.currentLyrics == expected)
            #expect(!service.isLoading)
        }
    }

    @Test("Serves cached synced lyrics and retries unavailable results")
    func caching() async {
        let synced = Provider("LRCLib", .synced(Self.synced))
        let unavailable = Provider("None", .unavailable)
        let service = SyncedLyricsService(providers: [synced])
        let missing = SyncedLyricsService(providers: [unavailable])
        for _ in 0 ..< 2 {
            await service.fetchLyrics(for: Self.info())
            await missing.fetchLyrics(for: Self.info())
        }
        #expect(service.currentLyrics == .synced(Self.synced))
        #expect(synced.calls.count == 1)
        #expect(missing.currentLyrics == .unavailable)
        #expect(unavailable.calls.count == 2)
    }

    @Test("Cached plain lyrics upgrade to synced results but survive failed searches")
    func cachedPlainLyrics() async {
        for (result, expected) in [(LyricResult.synced(Self.synced), LyricResult.synced(Self.synced)), (.unavailable, .plain(Self.plain))] {
            let service = SyncedLyricsService(providers: [Provider("P", result)])
            service.fallbackToPlainLyrics(Self.plain, videoId: "video")
            #expect(service.currentLyrics == .plain(Self.plain))
            await service.fetchLyrics(for: Self.info())
            #expect(service.currentLyrics == expected)
        }
    }

    @Test("Plain fallback never replaces synced lyrics")
    func fallbackKeepsSynced() async {
        let service = SyncedLyricsService(providers: [Provider("LRCLib", .synced(Self.synced))])
        await service.fetchLyrics(for: Self.info())
        service.fallbackToPlainLyrics(Self.plain, videoId: "video")
        #expect(service.currentLyrics == .synced(Self.synced))
    }

    @Test("A stale search does not overwrite a newer one and loading clears")
    func staleSearch() async {
        let gate = AsyncGate()
        let stale = SyncedLyrics(lines: [SyncedLyricLine(timeInMs: 0, duration: 1, text: "Stale")], source: "LRCLib")
        let fresh = Self.synced
        let provider = Provider("LRCLib") { info in
            if info.videoId == "stale" {
                await gate.wait()
                return .synced(stale)
            }
            return .synced(fresh)
        }
        let service = SyncedLyricsService(providers: [provider])
        let staleTask = Task { await service.fetchLyrics(for: Self.info("stale")) }
        while provider.calls.isEmpty {
            await Task.yield()
        }
        #expect(service.isLoading)
        await service.fetchLyrics(for: Self.info("fresh"))
        await gate.open()
        await staleTask.value
        #expect(service.currentLyrics == .synced(Self.synced))
        #expect(!service.isLoading)
    }

    @Test("A lyrics view that closes mid-search doesn't cost the others the song's lyrics", arguments: [0, 1])
    func closingOneOfTwoViews(closed: Int) async {
        let gate = AsyncGate()
        let previous = SyncedLyrics(lines: [SyncedLyricLine(timeInMs: 0, duration: 1, text: "Previous song")], source: "LRCLib")
        let next = Self.synced
        let provider = Provider("LRCLib") { info in
            guard info.videoId == "next" else { return .synced(previous) }
            await gate.wait()
            return Task.isCancelled ? .unavailable : .synced(next)
        }
        let service = SyncedLyricsService(providers: [provider])
        await service.fetchLyrics(for: Self.info("previous"))

        var views: [Task<Void, Never>] = []
        for _ in 0 ..< 2 {
            views.append(Task { await service.fetchLyrics(for: Self.info("next")) })
            for _ in 0 ..< 20 {
                await Task.yield()
            }
        }
        views[closed].cancel()
        await gate.open()
        for view in views {
            await view.value
        }
        #expect(service.currentLyrics == .synced(next))
        #expect(!service.isLoading)
        #expect(provider.calls.count == 2)
    }

    @Test("Moving to another song stops the previous search, and only that one")
    func skippedSong() async throws {
        let gate = AsyncGate()
        let stopped = LockedCounter()
        let provider = Provider("LRCLib") { info in
            guard info.videoId == "skipped" else {
                await gate.wait()
                return .unavailable
            }
            try? await Task.sleep(for: .seconds(30))
            stopped.increment()
            return .unavailable
        }
        let service = SyncedLyricsService(providers: [provider])
        let skipped = Task { await service.fetchLyrics(for: Self.info("skipped")) }
        while provider.calls.isEmpty {
            await Task.yield()
        }
        let next = Task { await service.fetchLyrics(for: Self.info("next")) }
        try #require(await eventually { stopped.count == 1 })
        await skipped.value
        #expect(service.isLoading)
        await gate.open()
        await next.value
        #expect(!service.isLoading)
    }

    @Test("A song whose title arrives mid-search is searched again under that title")
    func titleArrivesMidSearch() async {
        let gate = AsyncGate()
        let found = Self.synced
        let provider = Provider("LRCLib") { info in
            guard info.title == "Song" else {
                await gate.wait()
                return .unavailable
            }
            return .synced(found)
        }
        let service = SyncedLyricsService(providers: [provider])
        let untitled = Task { await service.fetchLyrics(for: Self.info(title: "Loading...")) }
        while provider.calls.isEmpty {
            await Task.yield()
        }
        let titled = Task { await service.fetchLyrics(for: Self.info()) }
        #expect(await eventually { service.currentLyrics == .synced(found) })
        await gate.open()
        await untitled.value
        await titled.value
        #expect(service.currentLyrics == .synced(found))
        #expect(!service.isLoading)
    }

    @Test("A load outlives the view that asked for it, plain lyrics included")
    func loadOutlivesItsView() async {
        let gate = AsyncGate()
        let client = MockYTMusicClient()
        client.lyricsResponses["video"] = Self.ytPlain
        let service = SyncedLyricsService(providers: [Provider("LRCLib") { _ in
            await gate.wait()
            return .unavailable
        }])
        let view = Task { await service.load(TestFixtures.makeSong(id: "video"), client: client) }
        while !service.isLoading {
            await Task.yield()
        }
        view.cancel()
        await gate.open()
        await view.value
        #expect(service.currentLyrics == .plain(Self.ytPlain))
        #expect(!service.isLoading)
    }

    @Test("Loading a track falls back to plain YouTube Music lyrics")
    func loadFallsBackToPlainLyrics() async {
        let client = MockYTMusicClient()
        client.lyricsResponses["video"] = Self.ytPlain
        let service = SyncedLyricsService(providers: [Provider("LRCLib", .unavailable)])
        await service.load(TestFixtures.makeSong(id: "video"), client: client)
        #expect(service.currentLyrics == .plain(Self.ytPlain))
        #expect(!service.isLoading)
    }
}

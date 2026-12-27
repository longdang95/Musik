import Foundation
import Observation

@MainActor
@Observable
final class SyncedLyricsService {
    var currentLyrics: LyricResult = .unavailable
    private let providers: [any LyricsProvider]
    private var cache: [String: LyricResult] = [:]
    private var info: LyricsSearchInfo?
    private var lookup: Task<Void, Never>?

    init(providers: [any LyricsProvider] = [LRCLibProvider()]) {
        self.providers = providers
    }

    var isLoading: Bool {
        self.lookup != nil
    }

    func isLoading(for track: Song?) -> Bool {
        self.isLoading || track?.isPlaceholder == true
    }

    var timedLyrics: SyncedLyrics? {
        guard SettingsManager.shared.syncedLyricsEnabled, case let .synced(lyrics) = self.currentLyrics else { return nil }
        return lyrics
    }

    func load(_ track: Song, client: any YTMusicClientProtocol) async {
        let searches = SettingsManager.shared.syncedLyricsEnabled
        let info = LyricsSearchInfo(
            title: track.title,
            artist: track.artistsDisplay,
            album: track.album?.title,
            duration: track.duration,
            videoId: track.videoId
        )
        await self.lookUp(info, cached: searches ? self.cache[info.videoId] : .unavailable) {
            if searches {
                await self.search(info)
            }
            await self.loadPlainLyrics(for: info.videoId, client: client)
        }
    }

    func fetchLyrics(for info: LyricsSearchInfo) async {
        await self.lookUp(info, cached: self.cache[info.videoId]) { await self.search(info) }
    }

    private func lookUp(_ info: LyricsSearchInfo, cached: LyricResult?, _ work: @escaping @MainActor () async -> Void) async {
        if self.info != info {
            self.info = info
            self.lookup?.cancel()
            self.lookup = nil
        }
        if let cached {
            self.currentLyrics = cached
        }
        if case .synced = cached {
            return
        }
        let lookup = self.lookup ?? Task {
            await work()
            if !Task.isCancelled {
                self.lookup = nil
            }
        }
        self.lookup = lookup
        await lookup.value
    }

    private func loadPlainLyrics(for videoId: String, client: any YTMusicClientProtocol) async {
        guard !Task.isCancelled, case .unavailable = self.currentLyrics else { return }
        do {
            let lyrics = try await client.getLyrics(videoId: videoId)
            guard !Task.isCancelled else { return }
            self.fallbackToPlainLyrics(lyrics, videoId: videoId)
        } catch {
            DiagnosticsLogger.api.error("Failed to load plain lyrics fallback: \(error.localizedDescription)")
        }
    }

    private func search(_ info: LyricsSearchInfo) async {
        let best = await self.bestResult(for: info)
        guard !Task.isCancelled else { return }
        let cached = self.cache[info.videoId]
        let result: LyricResult = if case .synced = best {
            best
        } else if case .plain = cached {
            cached ?? best
        } else {
            best
        }
        self.cache[info.videoId] = result
        self.currentLyrics = result
    }

    func follow(_ player: PlayerService) {
        player.currentLyricsLineIndex = nil
        player.currentLyricsDisplayTimeMs = nil
        if case let .synced(lyrics) = self.currentLyrics {
            player.lyricsTimeline.start(lineRanges: lyrics.lineRanges)
        } else {
            player.lyricsTimeline.stop()
        }
    }

    func sungLine(for player: PlayerService) -> SyncedLyricLine? {
        let displayTimeMs = player.currentLyricsDisplayTimeMs
        guard !self.isLoading,
              player.isPlayingOrBuffering,
              !player.isShowingAd,
              player.currentTrack?.videoId == self.info?.videoId,
              let displayTimeMs,
              let lyrics = self.timedLyrics,
              player.lyricsTimeline.lineRanges == lyrics.lineRanges
        else { return nil }
        return lyrics.sungLine(at: displayTimeMs)
    }

    func fallbackToPlainLyrics(_ lyrics: Lyrics, videoId: String) {
        if case .synced = self.currentLyrics {
            return
        }
        let result: LyricResult = lyrics.isAvailable ? .plain(lyrics) : .unavailable
        self.currentLyrics = result
        self.cache[videoId] = result
    }

    private func bestResult(for info: LyricsSearchInfo) async -> LyricResult {
        let providers = self.providers
        let results = await withTaskGroup(of: (Int, LyricResult).self) { group in
            for (index, provider) in providers.enumerated() {
                group.addTask { await (index, provider.search(info: info)) }
            }
            var results: [(Int, LyricResult)] = []
            for await result in group {
                results.append(result)
            }
            return results
        }
        let best = results.max { lhs, rhs in
            self.score(lhs.1, index: lhs.0).lexicographicallyPrecedes(self.score(rhs.1, index: rhs.0))
        }
        return best?.1 ?? .unavailable
    }

    private func score(_ result: LyricResult, index: Int) -> [Int] {
        switch result {
        case .synced:
            [2, 0, -index]
        case .plain:
            [1, self.providers[index].name == "YTMusic" ? 1 : 0, -index]
        case .unavailable:
            [0, 0, -index]
        }
    }
}

import SwiftUI

private struct LyricsFollowingModifier: ViewModifier {
    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService

    func body(content: Content) -> some View {
        content
            .onChange(of: self.syncedLyricsService.currentLyrics) { self.syncedLyricsService.follow(self.playerService) }
            .onAppear {
                self.playerService.lyricsTimeline.acquireLease()
                self.syncedLyricsService.follow(self.playerService)
            }
            .onDisappear { self.playerService.lyricsTimeline.releaseLease() }
    }
}

private struct LyricsLookupModifier: ViewModifier {
    let client: any YTMusicClientProtocol
    let isEnabled: Bool

    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService

    private var track: Song? {
        guard self.isEnabled, let track = self.playerService.currentTrack, !track.isPlaceholder else { return nil }
        return track
    }

    func body(content: Content) -> some View {
        content.task(id: self.track?.videoId) {
            if let track = self.track {
                await self.syncedLyricsService.load(track, client: self.client)
            }
        }
    }
}

extension View {
    func looksUpLyrics(client: any YTMusicClientProtocol, isEnabled: Bool = true) -> some View {
        self.modifier(LyricsLookupModifier(client: client, isEnabled: isEnabled))
    }

    func followsLyrics() -> some View {
        self.modifier(LyricsFollowingModifier())
    }
}

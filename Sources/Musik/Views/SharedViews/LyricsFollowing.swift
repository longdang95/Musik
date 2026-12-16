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

extension View {
    func followsLyrics() -> some View {
        self.modifier(LyricsFollowingModifier())
    }
}

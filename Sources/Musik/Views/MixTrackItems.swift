import SwiftUI

struct MixTrackItems: View {
    @Binding var scrub: SeekScrub
    let segments: [PlayerBarProgressSegment]

    @Environment(PlayerService.self) private var playerService

    var body: some View {
        let player = self.playerService
        let current = self.segments.segment(at: self.scrub.fraction(progress: player.progress, duration: player.duration))
        ForEach(self.segments) { segment in
            Toggle(segment.accessibilityDescription, isOn: Binding(
                get: { segment.id == current?.id },
                set: { _ in self.seek(to: segment) }
            ))
            .disabled(!SeekScrub.canSeek(player))
        }
    }

    private func seek(to segment: PlayerBarProgressSegment) {
        let player = self.playerService
        guard SeekScrub.canSeek(player) else { return }
        let target = segment.start * player.duration
        self.scrub = .settling(target, since: .now)
        Task { await player.seek(to: target) }
    }
}

struct PlayerBarMixTracksMenu: View {
    @Binding var scrub: SeekScrub
    let segments: [PlayerBarProgressSegment]

    var body: some View {
        PlayerBarIconMenu(
            accessibilityID: AccessibilityID.PlayerBar.mixTracksButton,
            accessibilityLabel: String(localized: "Mix tracks")
        ) {
            MixTrackItems(scrub: self.$scrub, segments: self.segments)
        } icon: {
            Image(systemName: "list.number")
                .font(.system(size: 16))
        }
    }
}

@MainActor
extension PlayerBarProgressSegment {
    static func mixTracks(_ provider: NowPlayingTracklistProvider?, player: PlayerService) -> [PlayerBarProgressSegment] {
        player.isCurrentItemLive ? [] : self.mixTracks(provider?.tracklist, duration: player.duration)
    }
}

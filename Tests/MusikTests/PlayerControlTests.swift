import Foundation
import Testing
@testable import Musik

@Suite(.tags(.model))
@MainActor
struct PlayerControlTests {
    @Test("Shuffle and repeat report each mode, and smart shuffle gets a badge")
    func modeValues() {
        let player = PlayerService()
        let shuffle = [PlayerService.ShuffleMode.off, .on, .smart].map { mode -> String? in
            player.shuffleMode = mode
            return PlayerControl.shuffle(player).value
        }
        #expect(shuffle == [String(localized: "Off"), String(localized: "On"), String(localized: "Smart")])
        #expect(PlayerControl.shuffle(player).badge == "sparkles")
        let repeats = [PlayerService.RepeatMode.off, .all, .one].map { mode -> PlayerControl in
            player.repeatMode = mode
            return PlayerControl.repeatMode(player)
        }
        #expect(repeats.map(\.value) == [String(localized: "Off"), String(localized: "All"), String(localized: "One")])
        #expect(repeats.map(\.isActive) == [false, true, true])
        #expect(repeats[2].symbol == "repeat.1")
    }

    @Test("Like reflects the current rating and track-bound controls need a track")
    func likeAndAvailability() {
        let player = PlayerService()
        #expect(PlayerControl.like(player).value == String(localized: "Not liked"))
        #expect(!PlayerControl.shuffle(player).isEnabled)
        #expect(!PlayerControl.repeatMode(player).isEnabled)
        #expect(!PlayerControl.video(player).isEnabled)
        player.currentTrackLikeStatus = .like
        #expect(PlayerControl.like(player).value == String(localized: "Liked"))
        #expect(PlayerControl.like(player).symbol == "hand.thumbsup.fill")
        player.currentTrackLikeStatus = .dislike
        #expect(PlayerControl.dislike(player).value == String(localized: "Disliked"))
    }

    @Test("The Dynamic Island button comes last in the player bar and shows or hides the island")
    func dynamicIsland() {
        let original = SettingsManager.shared.showDynamicIsland
        defer { SettingsManager.shared.showDynamicIsland = original }
        let player = PlayerService()
        #expect(PlayerBarControl.playbackOptions.suffix(2) == [.miniPlayer, .dynamicIsland])
        #expect(PlayerControl.dynamicIsland(player).label == String(localized: "Show in Dynamic Island"))
        #expect(!PlayerControl.dynamicIsland(player).isActive)

        PlayerControl.dynamicIsland(player).action()
        #expect(player.isDynamicIslandVisible)
        #expect(PlayerControl.dynamicIsland(player).isActive)
        #expect(PlayerControl.dynamicIsland(player).label == String(localized: "Hide Dynamic Island"))

        PlayerControl.dynamicIsland(player).action()
        #expect(!player.isDynamicIslandVisible)
        #expect(!SettingsManager.shared.showDynamicIsland)
    }
}

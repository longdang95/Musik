import SwiftUI

struct WinampSongMenu: View {
    @Bindable var winamp: WinampPlayer
    @Environment(NowPlayingTracklistProvider.self) private var tracklistProvider: NowPlayingTracklistProvider?

    var body: some View {
        let navigate = self.winamp.actions.openPage
        CurrentSongMenu(
            client: self.winamp.player.ytMusicClient, showsGoToArtist: navigate != nil, showsGoToAlbum: navigate != nil, navigate: navigate
        )
        let segments = PlayerBarProgressSegment.mixTracks(self.tracklistProvider, player: self.winamp.player)
        if self.winamp.place == .mainWindow, !segments.isEmpty {
            Divider()
            Menu(String(localized: "Mix tracks")) {
                MixTrackItems(scrub: self.$winamp.scrub, segments: segments)
            }
        }
    }
}

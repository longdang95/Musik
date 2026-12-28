import SwiftUI

extension MainWindowModel {
    var skin: WinampSkin? {
        SettingsManager.shared.appSource == .music ? ThemeStore.shared.activeSkin : nil
    }

    var isShowingLyrics: Bool {
        get { self.skin == nil ? self.services.player.showLyrics : ThemeStore.shared.mainWindowShowsLyrics }
        set {
            if self.skin == nil {
                self.services.player.showLyrics = newValue
            } else {
                ThemeStore.shared.mainWindowShowsLyrics = newValue
            }
        }
    }

    func openCurrentArtist() async {
        guard let track = self.services.player.currentTrack else { return }
        let route = self.musicRoute
        var artist = NowPlayingLinks(track: track).artist
        if artist == nil {
            artist = await NowPlayingLinks.resolveArtist(for: track, client: self.services.client)
        }
        guard let artist, !Task.isCancelled, self.musicRoute == route else { return }
        self.openPath.append(artist)
    }
}

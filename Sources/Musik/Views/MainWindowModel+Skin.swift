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

    var likedMusicPath: NavigationPath {
        get { self.likedMusicHistory.path }
        set { self.likedMusicHistory.show(newValue) }
    }

    var pinnedPath: NavigationPath {
        get { self.pinnedHistory.path }
        set { self.pinnedHistory.show(newValue) }
    }

    var pagePath: NavigationPath {
        get { self.pageHistory.path }
        set { self.pageHistory.show(newValue) }
    }

    var openPath: NavigationPath {
        get { self[keyPath: self.openHistory].path }
        set { self[keyPath: self.openHistory].show(newValue) }
    }

    var canGoBack: Bool {
        !self.openPath.isEmpty
    }

    var canGoForward: Bool {
        self[keyPath: self.openHistory].canGoForward
    }

    func goBack() {
        self[keyPath: self.openHistory].goBack()
    }

    func goForward() {
        self[keyPath: self.openHistory].goForward()
    }

    func showSearchResults() {
        self.musicRoute = .item(.search)
        self.pagePath = NavigationPath()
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

    private var openHistory: ReferenceWritableKeyPath<MainWindowModel, PageHistory> {
        switch self.musicRoute {
        case .item(.likedMusic): \.likedMusicHistory
        case .pinned: \.pinnedHistory
        default: \.pageHistory
        }
    }
}

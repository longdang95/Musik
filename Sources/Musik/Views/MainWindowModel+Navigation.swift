import SwiftUI

extension MainWindowModel {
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

    func resetHistories() {
        self.likedMusicHistory = PageHistory()
        self.pinnedHistory = PageHistory()
        self.pageHistory = PageHistory()
    }

    private var openHistory: ReferenceWritableKeyPath<MainWindowModel, PageHistory> {
        switch self.musicRoute {
        case .item(.likedMusic): \.likedMusicHistory
        case .pinned: \.pinnedHistory
        default: \.pageHistory
        }
    }
}

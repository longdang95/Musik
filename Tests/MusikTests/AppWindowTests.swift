import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Main window", .serialized, .tags(.service))
@MainActor
struct AppWindowTests {
    @Test("Changing the theme or the source keeps the song, the web player and the open playlist")
    func switchesKeepState() async throws {
        let playlist = TestFixtures.makePlaylist(title: "Example playlist")
        try await AppWindowScene.run {
            $0.playlistDetails[playlist.id] = PlaylistDetail(playlist: playlist, tracks: TestFixtures.makeSongs(count: 3))
        } _: { scene in
            await scene.play("a", "b")
            scene.model.pagePath.append(playlist)
            #expect(await scene.settles { scene.element("Title, Artist, Time") != nil })
            let web = try #require(SingletonPlayerWebView.shared.webView)
            let container = web.superview
            let (calls, load) = (scene.web.calls, scene.player.binding.load)

            for name in ["Winamp5 Classified", nil, "Winamp Classic"] {
                await AppWindowScene.select(name)
                #expect(await scene.settles { (scene.shows(WinampPlaylistPointerView.self)) == (name != nil) })
                #expect(await scene.settles { scene.elements.contains { $0.label.contains("Song 2") } })
            }
            SettingsManager.shared.appSource = .video
            #expect(await scene.settles { !scene.shows(WinampPlaylistPointerView.self) })
            SettingsManager.shared.appSource = .music
            #expect(await scene.settles { scene.element("Title, Artist, Time") != nil })

            #expect(scene.model.pagePath.count == 1)
            #expect(scene.player.currentTrack?.videoId == "a")
            #expect(scene.player.binding.load == load)
            #expect(scene.web.calls == calls)
            #expect(SingletonPlayerWebView.shared.webView === web)
            #expect(web.superview === container)
        }
    }

    @Test("Default keeps the standard player bar, and a skin hides it on every page")
    func playerBar() async {
        await AppWindowScene.run(theme: nil) { scene in
            await scene.play("a")
            #expect(await scene.settles { scene.hasPlayerBar })
            await AppWindowScene.select("Winamp Classic")
            #expect(await scene.settles { scene.shows(WinampPlaylistPointerView.self) })
            for item in [NavigationItem.home, .search, .library, .history, .likedMusic] {
                scene.model.musicRoute = .item(item)
                #expect(await scene.settles { scene.shows(WinampScrollBarView.self) })
                #expect(!scene.hasPlayerBar)
            }
            #expect(scene.views(WinampPointerView.self).count == 2)
        }
    }

    @Test("A failed song shows its message and Retry in the status row of every page")
    func playbackError() async throws {
        try await AppWindowScene.run { scene in
            await scene.play("a")
            scene.web.reset()
            #expect(await scene.settles { scene.element("Home") != nil })
            scene.player.state = .error("Example failure")
            for item in [NavigationItem.home, .search, .library] {
                scene.model.musicRoute = .item(item)
                #expect(await scene.settles { scene.element("Example failure") != nil && scene.button("Retry") != nil })
            }
            await scene.draws()
            try scene.click(#require(scene.button("Retry")))
            #expect(await scene.settles { scene.web.calls.contains(.play) || scene.web.loads.map(\.videoId) == ["a"] })
            scene.confirm()
            #expect(await scene.settles { scene.element("Example failure") == nil && scene.button("Retry") == nil })
        }
    }

    @Test("Each sidebar row has its own Back and Forward, and choosing another row clears Forward", arguments: [
        MusicRoute.item(.home), .item(.library), .item(.likedMusic), .pinned(.from(TestFixtures.makePlaylist(id: "VLpinned", title: "Pinned"))),
    ])
    func pageHistory(route: MusicRoute) async throws {
        try await AppWindowScene.run { scene in
            let model = scene.model
            model.musicRoute = route
            #expect(!model.canGoBack && !model.canGoForward)
            model.openPath.append(TestFixtures.makeArtist())
            model.openPath.append(TestFixtures.makePlaylist())
            #expect(await scene.settles { scene.isEnabled("Back") && scene.isDisabled("Forward") })
            try scene.click(#require(scene.button("Back")))
            #expect(model.openPath.count == 1)
            #expect(await scene.settles { scene.isEnabled("Forward") })
            try scene.click(#require(scene.button("Forward")))
            #expect(model.openPath.count == 2)

            model.goBack()
            model.musicRoute = .item(.explore)
            #expect(!model.canGoBack && !model.canGoForward)
            model.musicRoute = route
            #expect(!model.canGoForward)
        }
    }

    @Test("Switching accounts leaves no page of the previous account behind")
    func accountSwitch() async throws {
        let second = MockUserAccountData.brandAccount
        try await AppWindowScene.run {
            $0.accountsListResponse = AccountsListResponse(googleEmail: nil, accounts: [MockUserAccountData.primaryAccount, second])
        } _: { scene in
            let model = scene.model
            #expect(await scene.settles { model.hasRenderedAuthenticatedContent })
            for route in [MusicRoute.item(.likedMusic), .item(.home)] {
                model.musicRoute = route
                model.openPath.append(TestFixtures.makePlaylist(id: "VLfirst"))
                model.openPath.append(TestFixtures.makePlaylist(id: "VLsecond"))
                model.goBack()
            }
            #expect(await scene.settles { scene.isEnabled("Forward") })
            #expect(scene.services.accounts.currentAccount?.isPrimary == true)
            try await scene.services.accounts.switchAccount(to: second)
            #expect(await scene.settles { !model.canGoForward && !model.canGoBack })
            model.musicRoute = .item(.likedMusic)
            #expect(!model.canGoForward && !model.canGoBack)
        }
    }

    @Test("A theme change doesn't bring the loading screen back while the account is still unknown")
    func slowAccount() async {
        let gate = AsyncGate()
        await AppWindowScene.run(resolvesAccount: false) { $0.accountsListReleaseGate = gate } _: { scene in
            #expect(!scene.shows(WinampScrollBarView.self))
            #expect(await scene.settles(timeout: .seconds(5)) { scene.shows(WinampScrollBarView.self) })
            #expect(!scene.services.accounts.didCompleteAccountResolution)
            scene.reattachContent()
            try? await Task.sleep(for: .milliseconds(200))
            #expect(await scene.settles(timeout: .milliseconds(200)) { scene.shows(WinampScrollBarView.self) })
            await gate.open()
        }
    }

    @Test("Search gets the focus on its page, and loses it when any page opens")
    func searchFocus() async {
        await AppWindowScene.run { scene in
            #expect(await scene.settles { scene.shows(WinampScrollBarView.self) })
            scene.selectInitialFocus()
            await scene.draws()
            #expect(!scene.isSearching)
            for depth in 1 ... 2 {
                scene.model.searchFocusTrigger = true
                #expect(await scene.settles { scene.isSearching })
                scene.model.openPath.append(TestFixtures.makePlaylist(id: "VL\(depth)"))
                #expect(await scene.settles { !scene.isSearching })
            }
            scene.model.activateSearch()
            #expect(await scene.settles { scene.isSearching })
            scene.selectInitialFocus()
            await scene.draws()
            #expect(scene.isSearching)
        }
    }

    @Test("The toolbar row searches, and refreshes Listening History")
    func toolbar() async throws {
        try await AppWindowScene.run {
            $0.searchResponse = TestFixtures.makeSearchResponse()
            $0.sectionResponses[.history] = Page(items: [TestFixtures.makeHomeSection()])
        } _: { scene in
            #expect(await scene.settles { scene.shows(WinampScrollBarView.self) })
            #expect(scene.button("Refresh") == nil)
            scene.model.pages.search.query = "example"
            try scene.click(#require(scene.elements.last { $0.label == "Search" && $0.role == NSAccessibility.Role.button.rawValue }))
            #expect(await scene.settles { scene.client.searchQueries.last == "example" && scene.model.musicRoute == .item(.search) })
            #expect(await scene.settles { scene.elements.contains { $0.label.contains("Song 2") } })
            #expect((scene.button("Ask AI (⌘K)") != nil) == scene.model.supportsCommandBar)

            scene.model.musicRoute = .item(.history)
            #expect(await scene.settles { scene.button("Refresh") != nil && scene.model.pages.history.loadingState == .loaded })
            let requests = scene.client.sectionsCalls.count
            try scene.click(#require(scene.button("Refresh")))
            #expect(await scene.settles { scene.client.sectionsCalls.count > requests })
        }
    }

    @Test("The Library filter survives a theme change")
    func libraryFilter() async throws {
        try await AppWindowScene.run {
            $0.libraryPlaylists = [TestFixtures.makePlaylist(title: "Example mix")]
            $0.libraryArtists = [TestFixtures.makeArtist(name: "Example band")]
        } _: { scene in
            scene.model.musicRoute = .item(.library)
            #expect(await scene.settles { scene.button("Artists") != nil && scene.hasText("Example mix") })
            try scene.click(#require(scene.button("Artists")))
            #expect(await scene.settles { !scene.hasText("Example mix") && scene.hasText("Example band") })
            for theme in [nil, "Winamp5 Classified"] {
                await AppWindowScene.select(theme)
                #expect(await scene.settles { (scene.shows(WinampPlaylistPointerView.self)) == (theme != nil) })
                #expect(await scene.settles { scene.hasText("Example band") })
                #expect(!scene.hasText("Example mix"))
            }
        }
    }

    @Test("The Mini Player button does what Default's does, also when the mini player is already open")
    func miniPlayerButton() async throws {
        try await AppWindowScene.run { scene in
            #expect(await scene.settles { scene.shows(WinampPlaylistPointerView.self) })
            let player = scene.player
            let area = try #require(scene.views(WinampPointerView.self).first { !($0 is WinampPlaylistPointerView) })
            #expect(await scene.settles { scene.button("Switch to Mini Player") != nil })
            scene.click(skinPoint: CGPoint(x: 253, y: 49), in: area)
            #expect(player.isMiniPlayerVisible && player.miniPlayerMode == .switchFromMainWindow)

            scene.window.orderFrontRegardless()
            #expect(await scene.settles { scene.button("Return to Musicc") != nil })
            scene.click(skinPoint: CGPoint(x: 253, y: 49), in: area)
            #expect(!player.isMiniPlayerVisible)
            #expect(player.presentation.consumeMiniPlayerMainWindowRestoreRequest())

            #expect(await scene.settles { scene.button("Switch to Mini Player") != nil })
            scene.click(skinPoint: CGPoint(x: 253, y: 49), in: area)
            #expect(player.isMiniPlayerVisible)
            player.presentation.closeMiniPlayer(restoringMainWindow: false)
        }
    }

    @Test("Double-clicking the title bar of the player or playlist zooms the window")
    func titleBarZoom() async {
        await AppWindowScene.run { scene in
            #expect(await scene.settles { scene.views(WinampPointerView.self).count == 2 })
            for (index, area) in scene.views(WinampPointerView.self).enumerated() {
                scene.click(skinPoint: CGPoint(x: 100, y: 7), in: area, count: 2)
                let zooms = scene.window.zooms
                #expect(zooms == index + 1)
            }
        }
    }

    @Test("The lyrics stop following the song while the window is closed")
    func lyricsLease() async {
        await AppWindowScene.run { scene in
            ThemeStore.shared.mainWindowShowsLyrics = true
            await scene.play("a")
            #expect(await scene.settles { scene.first(WinampPlaylistPointerView.self)?.playlist?.isShowingLyrics == true })
            try? await Task.sleep(for: .milliseconds(200))
            scene.services.syncedLyrics.currentLyrics = .synced(SyncedLyrics(lines: [
                SyncedLyricLine(timeInMs: 0, duration: 60000, text: "Placeholder line"),
            ], source: "Test"))
            let timeline = scene.player.lyricsTimeline
            #expect(await scene.settles { timeline.isActive })
            scene.model.windowStyle.close()
            #expect(await scene.settles { !timeline.isActive })
            scene.window.orderFrontRegardless()
            #expect(await scene.settles { timeline.isActive })
        }
    }

    @Test("More offers a guest what works without an account, and the song's artist and album")
    func guestMore() async throws {
        try await AppWindowScene.run(isSignedIn: false) { scene in
            let area = try #require(await scene.playlistArea())
            #expect(scene.openedMenu(fromButton: AccessibilityID.MiniPlayer.moreButton, in: area) == nil)
            let song = Song(
                id: "a", title: "Example song", artists: [TestFixtures.makeArtist(id: "UCexample", name: "Example band")],
                album: TestFixtures.makeAlbum(id: "MPREexample", title: "Example record"), duration: 200, videoId: "a"
            )
            await scene.player.playQueue([song], startingAt: 0)
            #expect(await scene.settles { scene.isEnabled("More") })
            let menu = try #require(scene.openedMenu(fromButton: AccessibilityID.MiniPlayer.moreButton, in: area))
            let titles = menu.titles
            for title in ["Start Radio", "Share", "Play Next", "Add to Queue", "Go to Artist", "Go to Album"] {
                #expect(titles.contains(title), "\(titles)")
            }
            #expect(!titles.contains("Like"))
            menu.choose("Go to Artist")
            #expect(await scene.settles { scene.model.openPath.count == 1 })
            menu.choose("Go to Album")
            #expect(await scene.settles { scene.model.openPath.count == 2 })
        }
    }
}

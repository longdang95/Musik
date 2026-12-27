import AppKit
import Testing
@testable import Musik

@Suite("Pages of the skinned main window", .serialized, .tags(.service))
@MainActor
struct AppWindowPageTests {
    @Test("Load More, Show All and See all are the skin's buttons, and plain text in Default", arguments: [true, false])
    func buttons(isSkinned: Bool) async {
        let show = TestFixtures.makePodcastShow()
        let songs = TestFixtures.makeSongs(count: 5)
        let artist = TestFixtures.makeArtist(id: "UCexample", name: "Example band")
        let endpoint = ShelfMoreEndpoint(browseId: "MPADexample", params: nil, pageType: .discography)
        await AppWindowScene.run(theme: isSkinned ? "Winamp Classic" : nil) {
            $0.searchResponses[.songs] = SearchResponse(items: songs.map(SearchResultItem.song), continuationToken: "more")
            $0.searchContinuationResponses["more"] = SearchResponse(items: [], continuationToken: "more")
            $0.podcastShowContinuation = "more"
            $0.artistDetails[artist.id] = TestFixtures.makeArtistDetail(artist: artist, moreEndpoints: [.albums: endpoint], hasMoreSongs: true)
        } _: { scene in
            let model = scene.model
            model.pages.search.query = "example"
            model.pages.search.selectedFilter = .songs
            model.pages.search.searchImmediately()
            model.showSearchResults()
            #expect(await scene.settles { model.pages.search.loadingState == .loaded })
            #expect(await scene.skinnedButtons("Load More") == [isSkinned])

            model.pagePath.append(show)
            #expect(await scene.skinnedButtons("Show All") == [isSkinned])
            model.pagePath.append(artist)
            #expect(await scene.skinnedButtons("See all") == [isSkinned, isSkinned])
        }
    }

    @Test("The status row describes the open page, also after a theme change and after going back")
    func pageSummary() async {
        let playlist = TestFixtures.makePlaylist(title: "Example playlist")
        let detail = PlaylistDetail(playlist: playlist, tracks: TestFixtures.makeSongs(count: 3))
        await AppWindowScene.run {
            $0.playlistDetails[playlist.id] = detail
        } _: { scene in
            scene.model.pagePath.append(playlist)
            #expect(await scene.settles { scene.hasText("Song 2") })
            await scene.draws()
            #expect(await scene.settles { scene.pageSummary == detail.lengthSummary })

            await AppWindowScene.select(nil)
            await AppWindowScene.select("Winamp Classic")
            #expect(await scene.settles { scene.hasText("Song 2") })
            await scene.draws()
            #expect(await scene.settles { scene.pageSummary == detail.lengthSummary })

            scene.model.pagePath.removeLast()
            #expect(await scene.settles { scene.pageSummary == "Home" })
        }
    }

    @Test("A song in a table can be liked, has its menu, and the table loads more songs")
    func tableRow() async throws {
        let playlist = TestFixtures.makePlaylist(id: "VLexample", title: "Example mix")
        let songs = TestFixtures.makeSongs(count: 4)
        try await AppWindowScene.run {
            $0.playlistDetails[playlist.id] = PlaylistDetail(playlist: playlist, tracks: Array(songs.prefix(2)))
            $0.playlistContinuationTracks[playlist.id] = [Array(songs.suffix(2))]
        } _: { scene in
            scene.model.pagePath.append(playlist)
            #expect(await scene.settles { scene.hasText("Song 3") })
            #expect(scene.element("Title, Artist, Time") != nil)

            let row = try #require(scene.elements.first { $0.label.contains("Song 1") })
            let menu = try #require(scene.contextMenu(at: row))
            for title in ["Like", "Dislike", "Start Radio", "Add to Queue"] {
                #expect(menu.titles.contains(title), "\(menu.titles)")
            }
            let columns = SongTableColumns(songs).widths(in: row.frame.width)
            let like = NSPoint(x: row.frame.minX + columns[0] + columns[1] - 17, y: row.frame.midY)
            menu.choose("Like")
            #expect(await scene.settles { SongLikeStatusManager.shared.isLiked(songs[1]) })

            await scene.draws()
            try #require(scene.hitView(at: scene.window.convertPoint(fromScreen: like)) as? NSButton).performClick(nil)
            #expect(await scene.settles { !SongLikeStatusManager.shared.isLiked(songs[1]) })
            #expect(scene.player.currentTrack == nil)
        }
    }

    @Test("More lists the songs of a mix, and choosing one jumps to it")
    func mixTracks() async throws {
        let mix = TestFixtures.makeSong(id: "mix", title: "Example mix", duration: 1800)
        try await AppWindowScene.run { scene in
            scene.youtube.watchNextData = WatchNextData(
                videoTitle: "Example mix", viewCountText: nil, publishedText: nil, channel: nil, related: [],
                chapters: (0 ..< 3).map { index in
                    YouTubeChapter(
                        videoId: "mix", title: "Artist \(index) - Track \(index)", startTime: Double(index) * 600, endTime: Double(index + 1) * 600,
                        timeText: nil, thumbnailURL: nil
                    )
                }
            )
            await scene.player.playQueue([mix], startingAt: 0)
            scene.confirm(duration: 1800)
            #expect(await scene.settles { scene.services.tracklist.tracklist != nil })
            let area = try #require(await scene.playlistArea())
            let menu = try #require(scene.openedMenu(fromButton: AccessibilityID.MiniPlayer.moreButton, in: area))
            let tracks = try #require(menu.item(withTitle: "Mix tracks")?.submenu)
            tracks.update()
            #expect(tracks.items.count == 3)
            scene.web.reset()
            tracks.performActionForItem(at: 1)
            #expect(await scene.settles { scene.web.calls.contains(.seek(600)) })
        }
    }
}

private extension AppWindowScene {
    func skinnedButtons(_ title: String) async -> [Bool] {
        _ = await self.settles { !self.buttonHeights(title).isEmpty }
        return self.buttonHeights(title).map { $0 == CGFloat(WinampSprite.buttonHeight) }
    }

    private func buttonHeights(_ title: String) -> [CGFloat] {
        self.elements.filter { $0.label == title && $0.role == NSAccessibility.Role.button.rawValue }.map(\.frame.height)
    }
}

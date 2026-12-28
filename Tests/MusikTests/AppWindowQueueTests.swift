import AppKit
import Testing
@testable import Musik

@Suite("Queue editing in the main window", .serialized, .tags(.service))
@MainActor
struct AppWindowQueueTests {
    @Test("Right-clicking a song selects it, and offers the same edits as the side panel")
    func rowMenu() async throws {
        try await AppWindowScene.run { scene in
            await scene.play("a", "b", "c", "d")
            let area = try #require(await scene.playlistArea())
            let first = try #require(scene.rowMenu(0, in: area))
            #expect(first.titles == ["Play", "Remove from Queue", "Move Up", "Move Down"])
            #expect(first.enabledTitles == ["Play"])

            let second = try #require(scene.rowMenu(1, in: area))
            #expect(second.enabledTitles == ["Play", "Remove from Queue", "Move Up", "Move Down"])
            #expect(area.playlist?.rows.map(\.isSelected) == [false, true, false, false])
            second.choose("Move Down")
            #expect(scene.queue == ["a", "c", "b", "d"])
            #expect(area.playlist?.rows.map(\.isSelected) == [false, false, true, false])

            let last = try #require(scene.rowMenu(3, in: area))
            #expect(last.enabledTitles == ["Play", "Remove from Queue", "Move Up"])
            last.choose("Move Up")
            #expect(scene.queue == ["a", "c", "d", "b"])
            try #require(scene.rowMenu(1, in: area)).choose("Remove from Queue")
            #expect(scene.queue == ["a", "d", "b"])
            try #require(scene.rowMenu(2, in: area)).choose("Play")
            #expect(await scene.settles { scene.player.currentTrack?.videoId == "b" })

            #expect(scene.rowMenu(9, in: area)?.titles.contains("Theme") == true)
        }
    }

    @Test("The List button shows the list, then opens a menu that edits the whole queue")
    func listMenu() async throws {
        try await AppWindowScene.run { scene in
            ThemeStore.shared.mainWindowShowsLyrics = true
            await scene.play("a", "b", "a", "c")
            let area = try #require(await scene.playlistArea())
            #expect(scene.listMenu(in: area) == nil)
            #expect(area.playlist?.isShowingLyrics == false)

            let menu = try #require(scene.listMenu(in: area))
            #expect(menu.titles == ["Undo", "Redo", "Remove Duplicates", "Save to Playlist", "Clear Queue"])
            #expect(menu.enabledTitles == ["Undo", "Remove Duplicates", "Save to Playlist", "Clear Queue"])
            menu.choose("Remove Duplicates")
            #expect(scene.queue == ["a", "b", "c"])

            try #require(scene.listMenu(in: area)).choose("Undo")
            #expect(await scene.settles { scene.queue == ["a", "b", "a", "c"] })
            try #require(scene.listMenu(in: area)).choose("Redo")
            #expect(await scene.settles { scene.queue == ["a", "b", "c"] })
            try #require(scene.listMenu(in: area)).choose("Clear Queue")
            #expect(await scene.settles { scene.queue.isEmpty && scene.player.currentTrack == nil })
            #expect(scene.listMenu(in: area)?.enabledTitles == ["Undo"])
        }
    }

    @Test("A guest can't save the queue as a playlist")
    func guest() async throws {
        try await AppWindowScene.run(isSignedIn: false) { scene in
            await scene.play("a", "b")
            let area = try #require(await scene.playlistArea())
            #expect(scene.listMenu(in: area)?.enabledTitles == ["Undo", "Clear Queue"])
        }
    }
}

private extension AppWindowScene {
    var queue: [String] {
        self.player.queue.map(\.videoId)
    }

    func listMenu(in area: WinampPlaylistPointerView) -> NSMenu? {
        self.openedMenu(fromButton: AccessibilityID.MiniPlayer.queueListButton, in: area)
    }
}

import CoreGraphics
import Testing
@testable import Musik

@Suite("Winamp playlist bottom bar", .serialized, .tags(.service))
@MainActor
struct WinampPlaylistButtonTests {
    private static let like = CGPoint(x: 25, y: 182)
    private static let airPlay = CGPoint(x: 54, y: 182)
    private static let mute = CGPoint(x: 83, y: 182)
    private static let more = CGPoint(x: 112, y: 182)
    private static let list = CGPoint(x: 242, y: 182)
    private static let previous = CGPoint(x: 133, y: 190)
    private static let play = CGPoint(x: 142, y: 190)
    private static let pause = CGPoint(x: 152, y: 190)
    private static let stop = CGPoint(x: 162, y: 190)
    private static let next = CGPoint(x: 171, y: 190)
    private static let eject = CGPoint(x: 181, y: 190)
    private static let timeBox = CGPoint(x: 205, y: 190)

    @Test("Like rates the playing song and lights up, also when it is rated elsewhere")
    func like() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.signIn()
        let playlist = WinampPlaylist(harness.makeWinamp())
        #expect(playlist.sprites.contains(.face(.like)))

        #expect(playlist.press(at: Self.like) == .control)
        #expect(playlist.sprites.contains(.face(.like, isPressed: true)))
        playlist.release(at: Self.like)
        #expect(harness.player.currentTrackLikeStatus == .like)
        #expect(playlist.sprites.contains(.face(.like, isOn: true)))
        #expect(self.control("Like", in: playlist)?.value == "Liked")

        harness.player.likeCurrentTrack()
        #expect(playlist.sprites.contains(.face(.like)))
        #expect(self.control("Like", in: playlist)?.value == "Not liked")
    }

    @Test("Like and More need an account and a song, and AirPlay needs a song")
    func availability() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let playlist = WinampPlaylist(harness.makeWinamp())
        let buttons = [Self.like, Self.airPlay, Self.mute, Self.more]
        #expect(self.presses(buttons, in: playlist) == [.nothing, .nothing, .control, .nothing])

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        #expect(self.presses(buttons, in: playlist) == [.nothing, .control, .control, .nothing])

        harness.signIn()
        #expect(self.presses(buttons, in: playlist) == [.control, .control, .control, .control])
    }

    @Test("Buttons that can't be used look disabled, and stop looking pressed if that happens while they are held")
    func disabledLook() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let playlist = WinampPlaylist(harness.makeWinamp())
        #expect(playlist.sprites.contains(.face(.like, isEnabled: false)))
        #expect(playlist.sprites.contains(.face(.more, isEnabled: false)))
        #expect(playlist.sprites.contains(.face(.airPlay)))
        #expect(!playlist.sprites.contains { $0.sheet == .disabledCorner })

        playlist.press(at: Self.stop)
        #expect(playlist.sprites.contains { $0.sheet == .pressedCorner })
        harness.player.currentTrack = nil
        #expect(playlist.sprites.contains(.face(.airPlay, isEnabled: false)))
        #expect(!playlist.sprites.contains { $0.sheet == .pressedCorner })
        #expect(playlist.sprites.filter { $0.sheet == .disabledCorner }.map { $0.frame.contains(Self.stop) } == [true])
        playlist.release(at: Self.stop)
    }

    @Test("Mute silences the music, lights up and brings the old volume back")
    func mute() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        defer { harness.player.setVolumeImmediately(1) }
        harness.player.setVolumeImmediately(0.5)
        let playlist = WinampPlaylist(harness.makeWinamp())
        #expect(playlist.sprites.contains(.face(.mute)))

        self.click(playlist, Self.mute)
        #expect(await eventually { harness.player.volume == 0 })
        #expect(playlist.sprites.contains(.face(.mute, isOn: true)))
        #expect(self.control("Unmute", in: playlist) != nil)

        self.click(playlist, Self.mute)
        #expect(await eventually { harness.player.volume == 0.5 })
        #expect(playlist.sprites.contains(.face(.mute)))
    }

    @Test("More opens the song menu when it is let go")
    func more() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.signIn()
        let playlist = WinampPlaylist(harness.makeWinamp())
        var opened = 0
        playlist.openSongMenu = { opened += 1 }

        playlist.press(at: Self.more)
        #expect(playlist.sprites.contains(.face(.more, isPressed: true)))
        #expect(opened == 0)
        playlist.release(at: Self.more)
        #expect(opened == 1)
        #expect(playlist.sprites.contains(.face(.more)))
    }

    @Test("The small transport row controls playback like the large one")
    func smallTransport() async {
        let harness = await self.playing("a", "b")
        defer { harness.tearDown() }
        var opened: [String] = []
        let playlist = WinampPlaylist(harness.makeWinamp { opened.append($0) })

        self.click(playlist, Self.pause)
        #expect(await eventually { harness.player.state == .paused })
        self.click(playlist, Self.play)
        #expect(await eventually { harness.player.binding.wantsPlayback })
        self.click(playlist, Self.next)
        #expect(await eventually { harness.player.currentTrack?.videoId == "b" })
        harness.confirm()
        self.click(playlist, Self.previous)
        #expect(await eventually { harness.player.currentTrack?.videoId == "a" })
        harness.confirm(progress: 40)
        self.click(playlist, Self.stop)
        #expect(await eventually { harness.web.calls.contains(.seek(0)) })
        #expect(harness.player.state == .paused)
        self.click(playlist, Self.eject)
        #expect(opened == ["search"])
    }

    @Test("Small transport buttons and List look pressed only while the pointer is over them", arguments: [
        CGPoint(x: 133, y: 190), CGPoint(x: 142, y: 190), CGPoint(x: 152, y: 190), CGPoint(x: 162, y: 190),
        CGPoint(x: 171, y: 190), CGPoint(x: 181, y: 190), CGPoint(x: 242, y: 182),
    ])
    func pressedFaces(point: CGPoint) async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let playlist = WinampPlaylist(harness.makeWinamp())
        func pressed() -> [WinampSprite] {
            playlist.sprites.filter { $0.sheet == .pressedCorner }
        }
        #expect(pressed().isEmpty)

        #expect(playlist.press(at: point) == .control)
        #expect(pressed().map { $0.frame.contains(point) } == [true])
        playlist.drag(to: Self.timeBox)
        #expect(pressed().isEmpty)
        playlist.release(at: Self.timeBox)
        #expect(harness.web.calls.isEmpty)
    }

    @Test("List keeps the song list open")
    func list() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        themes.winampLayout.isPlaylistOpen = true
        let winamp = harness.makeWinamp(themes: themes)
        self.click(WinampPlaylist(winamp), Self.list)
        #expect(themes.winampLayout.isPlaylistOpen)

        themes.winampLayout.isPlaylistOpen = false
        winamp.showList()
        #expect(themes.winampLayout.isPlaylistOpen)
    }

    @Test("The bottom bar stays while the lyrics are open, and List returns to the song list")
    func listFromLyrics() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        let playlist = WinampPlaylist(winamp)
        winamp.showList()
        let bottomBar = playlist.controls.suffix(11).map(\.id)
        #expect(self.control("Queue", in: playlist)?.value == "Showing")

        winamp.themes.winampLayout.isLyricsOpen = true
        #expect(playlist.isShowingLyrics)
        #expect(playlist.controls.suffix(11).map(\.id) == bottomBar)
        #expect(self.control("Queue", in: playlist)?.value == "Hidden")
        #expect(self.control("Queue", in: playlist)?.isActive == false)

        self.click(playlist, Self.list)
        #expect(!playlist.isShowingLyrics)
        #expect(winamp.themes.winampLayout.isShowingList)
        #expect(self.control("Queue", in: playlist)?.value == "Showing")
        #expect(self.control("Queue", in: playlist)?.isActive == true)
    }

    @Test("The small time box shows elapsed time, follows the position slider and is empty without a song")
    func time() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        let playlist = WinampPlaylist(winamp)
        #expect(playlist.clock == nil)
        #expect(playlist.press(at: Self.timeBox) == .nothing)

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm(progress: 6605, duration: 7200)
        #expect(playlist.clock == WinampClock(minutes: 110, seconds: 5))
        harness.confirm(progress: 83.9)
        #expect(playlist.clock == WinampClock(minutes: 1, seconds: 23))

        winamp.press(at: CGPoint(x: 140, y: 77))
        winamp.drag(to: CGPoint(x: 85.25, y: 77))
        #expect(playlist.clock == WinampClock(minutes: 0, seconds: 50))
        winamp.release(at: CGPoint(x: 85.25, y: 77))
    }

    @Test("Every control in the window has its own identifier and a label")
    func accessibility() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        let playlist = WinampPlaylist(winamp)
        let labels = playlist.controls.dropFirst(2).map(\.control.label)
        #expect(labels == ["Like", "AirPlay", "Mute", "More", "Previous track", "Play", "Pause", "Stop", "Next track", "Search", "Queue"])
        let ids = (winamp.controls + playlist.controls).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    private func playing(_ ids: String...) async -> PlayerHarness {
        let harness = PlayerHarness()
        await harness.player.playQueue(ids.map { TestFixtures.makeSong(id: $0, duration: 200) }, startingAt: 0)
        harness.confirm()
        harness.web.reset()
        return harness
    }

    private func control(_ label: String, in playlist: WinampPlaylist) -> PlayerControl? {
        playlist.controls.first { $0.control.label == label }?.control
    }

    private func presses(_ points: [CGPoint], in playlist: WinampPlaylist) -> [WinampPress] {
        points.map { point in
            defer { playlist.release(at: Self.timeBox) }
            return playlist.press(at: point)
        }
    }

    private func click(_ playlist: WinampPlaylist, _ point: CGPoint) {
        playlist.press(at: point)
        playlist.release(at: point)
    }
}

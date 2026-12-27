import CoreGraphics
import Testing
@testable import Musik

@Suite("Winamp player", .serialized, .tags(.service))
@MainActor
struct WinampPlayerTests {
    private static let previous = CGPoint(x: 27, y: 97)
    private static let play = CGPoint(x: 50, y: 97)
    private static let pause = CGPoint(x: 73, y: 97)
    private static let next = CGPoint(x: 119, y: 97)
    private static let minimize = CGPoint(x: 248, y: 7)
    private static let close = CGPoint(x: 268, y: 7)
    private static let titleBar = CGPoint(x: 130, y: 7)
    private static let display = CGPoint(x: 185, y: 48)

    @Test("Pause and Play control the song that is playing")
    func pauseAndPlay() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        self.click(winamp, Self.pause)
        #expect(await eventually { harness.web.calls.contains(.pause) })
        #expect(harness.player.state == .paused)

        self.click(winamp, Self.play)
        #expect(await eventually { harness.web.calls.contains(.play) })
        #expect(harness.player.binding.wantsPlayback)
    }

    @Test("Play leaves a playing song playing, and Pause resumes a paused one")
    func playKeepsPlaying() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        self.click(winamp, Self.play)
        #expect(await eventually { harness.web.calls.contains(.play) })
        #expect(harness.player.isPlaying)
        #expect(!harness.web.calls.contains(.pause))

        await harness.player.pause()
        self.click(winamp, Self.pause)
        #expect(await eventually { harness.player.binding.wantsPlayback })
    }

    @Test("Next and Previous move through the queue")
    func nextAndPrevious() async {
        let harness = await self.playing("a", "b")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        self.click(winamp, Self.next)
        #expect(await eventually { harness.player.currentTrack?.videoId == "b" })
        harness.confirm()

        self.click(winamp, Self.previous)
        #expect(await eventually { harness.player.currentTrack?.videoId == "a" })
        #expect(harness.player.queue.map(\.videoId) == ["a", "b"])
    }

    @Test("A held button shows its pressed image only while the pointer is over it")
    func pressedImage() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        let released = CGRect(x: 46, y: 0, width: 23, height: 18)
        let pressed = CGRect(x: 46, y: 18, width: 23, height: 18)

        #expect(self.transportImages(winamp).contains(released))
        #expect(winamp.press(at: Self.pause) == .control)
        #expect(self.transportImages(winamp).contains(pressed))
        #expect(!self.transportImages(winamp).contains(released))

        winamp.drag(to: Self.display)
        #expect(self.transportImages(winamp).contains(released))
        winamp.drag(to: Self.play)
        #expect(!self.transportImages(winamp).contains { $0.minY == 18 })
        winamp.drag(to: Self.pause)
        #expect(self.transportImages(winamp).contains(pressed))

        winamp.release(at: Self.pause)
        #expect(!self.transportImages(winamp).contains(pressed))
        #expect(await eventually { harness.player.state == .paused })
    }

    @Test("Letting go outside the button, or over another one, does nothing", arguments: [CGPoint(x: 185, y: 48), CGPoint(x: 119, y: 97)])
    func releaseOutside(point: CGPoint) async {
        let harness = await self.playing("a", "b")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        winamp.press(at: Self.pause)
        winamp.drag(to: point)
        winamp.release(at: point)
        winamp.release(at: Self.pause)

        #expect(await !eventually(timeout: .milliseconds(50)) { harness.web.calls.contains(.pause) })
        #expect(harness.player.isPlaying)
        #expect(harness.player.currentTrack?.videoId == "a")
    }

    @Test("The title bar drags the window, except on its buttons")
    func titleBar() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        var actions: [String] = []
        let winamp = harness.makeWinamp { actions.append($0) }

        #expect(winamp.press(at: Self.titleBar) == .windowDrag)
        winamp.release(at: Self.titleBar)
        #expect(winamp.press(at: Self.display) == .nothing)
        winamp.release(at: Self.display)
        #expect(actions.isEmpty)

        self.click(winamp, Self.minimize)
        #expect(actions == ["minimize"])
        self.click(winamp, Self.close)
        #expect(actions == ["minimize", "close"])
    }

    @Test("The play state image follows the player, including changes made elsewhere")
    func playState() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(self.playStateColumn(winamp) == 18)

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm(progress: 40)
        #expect(self.playStateColumn(winamp) == 0)

        await harness.player.pause()
        #expect(self.playStateColumn(winamp) == 9)

        harness.player.transport.markEnded()
        #expect(self.playStateColumn(winamp) == 18)

        await harness.player.stop()
        #expect(self.playStateColumn(winamp) == 18)
    }

    @Test("With nothing playing, the buttons do nothing and the player stays idle")
    func idle() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        for point in [Self.previous, Self.play, Self.pause, Self.next] {
            self.click(winamp, point)
        }

        #expect(await !eventually(timeout: .milliseconds(50)) { !harness.web.calls.isEmpty })
        #expect(harness.player.currentTrack == nil)
        #expect(self.playStateColumn(winamp) == 18)
    }

    @Test("Every control has a label for VoiceOver")
    func labels() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let labels = harness.makeWinamp().controls.map(\.control.label)
        #expect(labels == [
            "Player Menu", "Minimize", "Close", "Double Size", "Volume", "Lyrics", "Return to Musicc", "Equalizer", "Queue",
            "Playback position", "Previous track", "Play", "Pause", "Stop", "Next track", "Search", "Shuffle", "Repeat", "Visualizer",
        ])
    }

    @Test("VoiceOver says what the Pause button will do")
    func pauseLabel() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(self.pauseLabel(winamp) == "Pause")

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        #expect(self.pauseLabel(winamp) == "Pause")
        await harness.player.pause()
        #expect(self.pauseLabel(winamp) == "Resume")
    }

    private func pauseLabel(_ winamp: WinampPlayer) -> String? {
        winamp.controls.first { $0.id == AccessibilityID.MiniPlayer.pauseButton }?.control.label
    }

    private func playing(_ ids: String...) async -> PlayerHarness {
        let harness = PlayerHarness()
        await harness.player.playQueue(ids.map { TestFixtures.makeSong(id: $0, duration: 200) }, startingAt: 0)
        harness.confirm()
        harness.web.reset()
        return harness
    }

    private func click(_ winamp: WinampPlayer, _ point: CGPoint) {
        winamp.press(at: point)
        winamp.release(at: point)
    }

    private func transportImages(_ winamp: WinampPlayer) -> [CGRect] {
        winamp.sprites.filter { $0.sheet == .transport }.map(\.source)
    }

    private func playStateColumn(_ winamp: WinampPlayer) -> CGFloat? {
        winamp.sprites.first { $0.sheet == .playState }?.source.minX
    }
}

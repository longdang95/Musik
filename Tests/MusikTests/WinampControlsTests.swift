import CoreGraphics
import Observation
import Testing
@testable import Musik

@Suite("Winamp player sliders, modes and time", .serialized, .tags(.service))
@MainActor
struct WinampControlsTests {
    private static let stop = CGPoint(x: 96, y: 97)
    private static let play = CGPoint(x: 50, y: 97)
    private static let eject = CGPoint(x: 147, y: 97)
    private static let shuffle = CGPoint(x: 187, y: 96)
    private static let repeatMode = CGPoint(x: 224, y: 96)
    private static let equalizer = CGPoint(x: 230, y: 64)
    private static let doubleSize = CGPoint(x: 14, y: 51)
    private static let balance = CGPoint(x: 196, y: 63)

    @Test("Dragging the position slider moves the thumb and seeks once, on release")
    func seek() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()

        #expect(winamp.press(at: Self.position(140)) == .control)
        winamp.drag(to: CGPoint(x: 85.25, y: 10))
        #expect(self.sprite(winamp, .position, width: 29)?.position.x == 71)
        #expect(self.sprite(winamp, .position, width: 29)?.source.minX == 278)
        #expect(self.digits(winamp) == [0, 0, 5, 0])
        #expect(harness.web.calls.isEmpty)

        winamp.release(at: CGPoint(x: 85.25, y: 10))
        #expect(await eventually { harness.web.calls == [.seek(50)] })
        #expect(harness.player.progress == 50)
        #expect(harness.player.isPlaying)
    }

    @Test("The thumb keeps its place under the pointer, and a click on it doesn't seek")
    func seekFromThumb() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.confirm(progress: 100)
        let winamp = harness.makeWinamp()

        winamp.press(at: Self.position(130.5))
        winamp.release(at: Self.position(130.5))
        #expect(await !eventually(timeout: .milliseconds(50)) { !harness.web.calls.isEmpty })

        winamp.press(at: Self.position(130.5))
        winamp.release(at: Self.position(185.25))
        #expect(await eventually { harness.web.calls == [.seek(150)] })
    }

    @Test("The position slider can't be moved without a song or during an ad")
    func seekUnavailable() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(winamp.press(at: Self.position(140)) == .nothing)
        #expect(self.sprite(winamp, .position, width: 29) == nil)

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        #expect(self.sprite(winamp, .position, width: 29) != nil)
        harness.confirm(isAd: true)
        #expect(winamp.press(at: Self.position(140)) == .nothing)
    }

    @Test("Dragging the volume slider changes the volume at once, and the slider follows changes made elsewhere")
    func volume() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        defer { harness.player.setVolumeImmediately(1) }
        harness.player.setVolumeImmediately(1)
        let winamp = harness.makeWinamp()

        winamp.press(at: CGPoint(x: 139.5, y: 63))
        #expect(harness.player.volume == 0.5)
        #expect(harness.web.calls.contains(.volume(0.5)))
        #expect(self.sprite(winamp, .volume, width: 68)?.source.minY == 210)
        #expect(self.sprite(winamp, .volume, width: 14)?.source.minX == 0)
        winamp.drag(to: CGPoint(x: 0, y: 63))
        #expect(harness.player.volume == 0)
        winamp.release(at: CGPoint(x: 270, y: 200))
        #expect(harness.player.volume == 1)
        #expect(self.sprite(winamp, .volume, width: 14)?.source.minX == 15)

        harness.player.setVolumeImmediately(0)
        #expect(self.sprite(winamp, .volume, width: 14)?.position.x == 107)
        #expect(self.sprite(winamp, .volume, width: 68)?.source.minY == 0)
    }

    @Test("Balance stays centered")
    func balance() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(winamp.press(at: Self.balance) == .nothing)
        winamp.drag(to: CGPoint(x: 178, y: 63))
        #expect(self.sprite(winamp, .balance, width: 14)?.position.x == 189)
    }

    @Test("Stop pauses at the start and keeps the song and the queue")
    func stop() async {
        let harness = await self.playing("a", "b")
        defer { harness.tearDown() }
        harness.confirm(progress: 40)
        let winamp = harness.makeWinamp()

        self.click(winamp, Self.stop)
        #expect(await eventually { harness.web.calls == [.pause, .seek(0)] })
        #expect(harness.player.state == .paused)
        #expect(harness.player.progress == 0)
        #expect(harness.player.currentTrack?.videoId == "a")
        #expect(harness.player.queue.map(\.videoId) == ["a", "b"])
        #expect(self.digits(winamp) == [0, 0, 0, 0])

        self.click(winamp, Self.play)
        #expect(await eventually { harness.player.binding.wantsPlayback })
        #expect(harness.player.currentTrack?.videoId == "a")
    }

    @Test("Stop during an ad only pauses")
    func stopDuringAd() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.confirm(isAd: true)

        self.click(harness.makeWinamp(), Self.stop)
        #expect(await eventually { harness.web.calls.contains(.pause) })
        #expect(await !eventually(timeout: .milliseconds(50)) { harness.web.calls.contains(.seek(0)) })
    }

    @Test("Stop on a live stream only pauses")
    func stopLiveStream() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        await harness.player.playEpisode(ArtistEpisode(videoId: "a", title: "Live", isLive: true))
        harness.confirm(progress: 40)
        harness.web.reset()

        self.click(harness.makeWinamp(), Self.stop)
        #expect(await eventually { harness.web.calls.contains(.pause) })
        #expect(await !eventually(timeout: .milliseconds(50)) { harness.web.calls.contains(.seek(0)) })
    }

    @Test("Playback ticks change only the time and position, not the rest of the player")
    func playbackTicks() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.confirm(progress: 10)
        let winamp = harness.makeWinamp()
        await confirmation(expectedCount: 0) { redrawn in
            withObservationTracking {
                _ = (winamp.frameSprites, winamp.controlsBeforePosition, winamp.controlsAfterPosition)
            } onChange: {
                redrawn()
            }
            harness.confirm(progress: 11)
        }
        #expect(self.digits(winamp) == [0, 0, 1, 1])
    }

    @Test("Lyrics and Main Window show a pressed face and act when let go", arguments: [
        (CGPoint(x: 230, y: 49), WinampButton.lyrics, "lyrics"), (CGPoint(x: 253, y: 49), .mainWindow, "main window"),
    ])
    func upperButtons(point: CGPoint, button: WinampButton, action: String) {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        var opened: [String] = []
        let winamp = harness.makeWinamp { opened.append($0) }
        #expect(winamp.sprites.contains(.face(button)))

        #expect(winamp.press(at: point) == .control)
        #expect(winamp.sprites.contains(.face(button, isPressed: true)))
        #expect(!winamp.sprites.contains(.face(button)))
        #expect(opened.isEmpty)
        winamp.release(at: point)
        #expect(winamp.sprites.contains(.face(button)))
        #expect(opened == [action])
    }

    @Test("Shuffle and repeat match the player, including changes made elsewhere")
    func modes() async {
        let harness = await self.playing("a", "b")
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(self.modeRows(winamp) == [0, 0])

        self.click(winamp, Self.shuffle)
        #expect(harness.player.shuffleMode == .on)
        self.click(winamp, Self.repeatMode)
        #expect(harness.player.repeatMode == .all)
        #expect(self.modeRows(winamp) == [30, 30])

        harness.player.cycleRepeatMode()
        #expect(self.modeRows(winamp) == [30, 30])
        harness.player.cycleRepeatMode()
        harness.player.toggleShuffle()
        #expect(self.modeRows(winamp) == [0, 0])

        winamp.press(at: Self.shuffle)
        #expect(self.modeRows(winamp) == [15, 0])
    }

    @Test("Eject opens search and EQ opens the equalizer settings")
    func links() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        var opened: [String] = []
        let winamp = harness.makeWinamp { opened.append($0) }
        self.click(winamp, Self.eject)
        self.click(winamp, Self.equalizer)
        #expect(opened == ["search", "equalizer"])
    }

    @Test("D switches between double and original size and stays lit at double size")
    func doubleSize() {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let themes = harness.makeThemes()
        let winamp = harness.makeWinamp(themes: themes)
        let lit = CGRect(x: 328, y: 69, width: 8, height: 8)
        #expect(winamp.sprites.contains { $0.source == lit })

        self.click(winamp, Self.doubleSize)
        #expect(themes.winampLayout.size == CGSize(width: 275, height: 116))
        #expect(!winamp.sprites.contains { $0.source == lit })

        self.click(winamp, Self.doubleSize)
        #expect(themes.winampLayout.size == CGSize(width: 550, height: 232))
    }

    @Test("Elapsed time uses the skin's digits, with a third minutes digit from 100 minutes")
    func time() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = harness.makeWinamp()
        #expect(self.digits(winamp) == [10, 10, 10, 10])

        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm(progress: 83.9)
        #expect(self.digits(winamp) == [0, 1, 2, 3])
        #expect(winamp.sprites.filter { $0.sheet == .digits }.map(\.position.x) == [48, 60, 78, 90])

        harness.confirm(progress: 6605, duration: 7200)
        #expect(self.digits(winamp) == [1, 1, 0, 0, 5])
        #expect(winamp.sprites.first { $0.sheet == .digits }?.position.x == 36)
    }

    @Test("VoiceOver reads slider values and can adjust them")
    func sliderAccessibility() async {
        let harness = await self.playing("a")
        defer { harness.tearDown() }
        harness.confirm(progress: 83)
        defer { harness.player.setVolumeImmediately(1) }
        harness.player.setVolumeImmediately(0.5)
        harness.web.reset()
        let winamp = harness.makeWinamp()
        #expect(winamp.volumeControl.control.value == "50%")
        #expect(winamp.positionControl.control.value == "1:23")

        winamp.volumeControl.adjust(by: 0.25)
        #expect(harness.player.volume == 0.75)
        winamp.positionControl.adjust(by: -1)
        #expect(await eventually { harness.web.calls.contains(.seek(0)) })
    }

    private static func position(_ x: CGFloat) -> CGPoint {
        CGPoint(x: x, y: 77)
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

    private func sprite(_ winamp: WinampPlayer, _ sheet: WinampSkin.Sheet, width: CGFloat) -> WinampSprite? {
        winamp.sprites.last { $0.sheet == sheet && $0.source.width == width }
    }

    private func digits(_ winamp: WinampPlayer) -> [Int] {
        winamp.sprites.filter { $0.sheet == .digits }.map { Int($0.source.minX) / 9 }
    }

    private func modeRows(_ winamp: WinampPlayer) -> [CGFloat?] {
        [47, 28].map { self.sprite(winamp, .shuffleRepeat, width: $0)?.source.minY }
    }
}

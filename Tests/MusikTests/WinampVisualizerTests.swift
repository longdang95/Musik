import AppKit
import Testing
@testable import Musik

@Suite("Winamp visualizer images")
struct WinampVisualizerRendererTests {
    private static let colors = (0 ..< 24).map { SkinColor(red: UInt8($0 * 10), green: 0, blue: 255) }
    private static let background = Self.colors[0]
    private static let dots = Self.colors[1]
    private static let peak = Self.colors[23]

    @Test("Bars take their color from the skin by row, over the skin's dotted background")
    func barColors() throws {
        var levels = AudioSpectrumLevels.silent(count: 19)
        levels[0] = 1
        let image = try Self.image(.spectrum, AudioSpectrumState(levels: levels))
        #expect(image.width == 76)
        #expect(image.height == 16)
        #expect(try SkinFixture.color(in: image, x: 0, y: 0) == Self.peak)
        #expect(try SkinFixture.color(in: image, x: 2, y: 1) == Self.colors[3])
        #expect(try SkinFixture.color(in: image, x: 0, y: 15) == Self.colors[17])
        #expect(try SkinFixture.color(in: image, x: 3, y: 15) == Self.background)
        #expect(try SkinFixture.color(in: image, x: 4, y: 15) == Self.dots)
        #expect(try SkinFixture.color(in: image, x: 5, y: 15) == Self.background)
        #expect(try SkinFixture.color(in: image, x: 4, y: 14) == Self.background)
    }

    @Test("A peak stays above a bar that drops, then falls back to it")
    func peaksFall() throws {
        var renderer = WinampVisualizerRenderer(colors: Self.colors, mode: .spectrum)
        _ = renderer.image(for: AudioSpectrumState(levels: AudioSpectrumLevels(values: [Float](repeating: 1, count: 19))))
        let silence = AudioSpectrumState(levels: .silent(count: 19))
        let dropped = renderer.image(for: silence)
        #expect(try SkinFixture.color(in: dropped, x: 1, y: 0) == Self.peak)
        #expect(try SkinFixture.color(in: dropped, x: 1, y: 8) == Self.background)

        var last: CGImage?
        for _ in 0 ..< 90 {
            last = renderer.image(for: silence)
        }
        for row in 0 ..< 16 {
            #expect(try SkinFixture.color(in: last, x: 1, y: row) == Self.background)
        }
    }

    @Test("The oscilloscope draws louder samples further from the middle, in the skin's oscilloscope colors")
    func oscilloscope() throws {
        var state = AudioSpectrumState(levels: .silent(count: 19))
        let quiet = try Self.image(.oscilloscope, state)
        #expect(try SkinFixture.color(in: quiet, x: 10, y: 7) == Self.colors[18])
        #expect(try SkinFixture.color(in: quiet, x: 75, y: 7) == Self.colors[18])
        #expect(try SkinFixture.color(in: quiet, x: 11, y: 0) == Self.background)

        for index in 0 ..< AudioWaveform.count {
            state.waveform[index] = index < 40 ? 1 : -1
        }
        let loud = try Self.image(.oscilloscope, state)
        #expect(try SkinFixture.color(in: loud, x: 10, y: 0) == Self.colors[21])
        #expect(try SkinFixture.color(in: loud, x: 11, y: 7) == Self.background)
        #expect(try SkinFixture.color(in: loud, x: 40, y: 7) == Self.colors[22])
        #expect(try SkinFixture.color(in: loud, x: 60, y: 15) == Self.colors[22])
    }

    private static func image(_ mode: WinampVisualizerMode, _ state: AudioSpectrumState) throws -> CGImage {
        var renderer = WinampVisualizerRenderer(colors: Self.colors, mode: mode)
        let image = renderer.image(for: state)
        return try #require(image)
    }
}

@MainActor
@Suite("Winamp visualizer", .serialized)
struct WinampVisualizerViewTests {
    private final class FakeCapture: AudioSpectrumCapturing {
        var snapshot = AudioSpectrumState(levels: .still(count: 19), hasObservedAudio: true, publishCount: 1)
        private(set) var isRunning = false
        private(set) var startCount = 0

        func start() throws(EqualizerAudioEngine.StartFailure) {
            self.startCount += 1
            self.isRunning = true
        }

        func stop() {
            self.isRunning = false
        }
    }

    @MainActor
    private final class Fixture {
        let capture = FakeCapture()
        let view = WinampVisualizerView(frame: CGRect(x: 0, y: 0, width: 152, height: 32))
        let window = Fixture.makeWindow()
        var isVisible = true

        init(hasPermission: Bool = true) {
            self.view.spectrum.captureFactory = { [capture] _ in capture }
            self.view.spectrum.hasCapturePermission = { hasPermission }
            self.view.isWindowVisible = { [unowned self] _ in self.isVisible }
            self.play()
            self.window.contentView?.addSubview(self.view)
        }

        var isLooping: Bool {
            self.view.display.animationKeys()?.isEmpty == false
        }

        func play(_ mode: WinampVisualizerMode = .spectrum, isPlaying: Bool = true, reduceMotion: Bool = false) {
            let colors = (0 ..< 24).map { SkinColor(red: UInt8($0 * 10), green: 0, blue: 255) }
            self.view.content = .init(colors: colors, mode: mode, isPlaying: isPlaying, reduceMotion: reduceMotion)
        }

        func setVisible(_ isVisible: Bool) {
            self.isVisible = isVisible
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: self.view.window)
        }

        static func makeWindow() -> NSWindow {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 152, height: 32), styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            return window
        }
    }

    @Test("With permission it follows the music and doesn't loop")
    func live() async throws {
        let fixture = Fixture()
        #expect(fixture.capture.isRunning)
        #expect(!fixture.isLooping)
        let before = try SkinFixture.color(in: Self.image(fixture), x: 0, y: 0)
        fixture.capture.snapshot.levels[0] = 1
        fixture.capture.snapshot.publishCount += 1
        #expect(await eventually { (try? SkinFixture.color(in: Self.image(fixture), x: 0, y: 0)) != before })
    }

    @Test("Without permission it loops in Core Animation and never captures", arguments: [WinampVisualizerMode.spectrum, .oscilloscope])
    func fallback(mode: WinampVisualizerMode) throws {
        let fixture = Fixture(hasPermission: false)
        fixture.play(mode)
        #expect(fixture.capture.startCount == 0)
        let key = try #require(fixture.view.display.animationKeys()?.first)
        let animation = try #require(fixture.view.display.animation(forKey: key) as? CAKeyframeAnimation)
        #expect(animation.keyPath == "contents")
        #expect(animation.repeatCount == .infinity)
        #expect((animation.values?.count ?? 0) > 10)
    }

    @Test("It loops until the capture hears something")
    func fallbackUntilAudio() async {
        let fixture = Fixture()
        fixture.play(isPlaying: false)
        fixture.capture.snapshot.hasObservedAudio = false
        fixture.play()
        #expect(fixture.capture.isRunning)
        #expect(fixture.isLooping)
        fixture.capture.snapshot.hasObservedAudio = true
        #expect(await eventually { !fixture.isLooping })
    }

    @Test("Pausing, hiding the window or turning it off stops all work, and it starts again afterwards", arguments: [true, false])
    func stops(hasPermission: Bool) {
        let fixture = Fixture(hasPermission: hasPermission)
        let isWorking = { fixture.capture.isRunning || fixture.isLooping || fixture.view.spectrum.isRunning }
        #expect(isWorking())
        fixture.play(isPlaying: false)
        #expect(!isWorking())
        fixture.play()
        #expect(isWorking())
        fixture.setVisible(false)
        #expect(!isWorking())
        fixture.setVisible(true)
        #expect(isWorking())
        fixture.play(.off)
        #expect(!isWorking())
        #expect(fixture.view.display.contents == nil)
        fixture.play()
        #expect(isWorking())
        fixture.view.removeFromSuperview()
        #expect(!isWorking())
    }

    @Test("It keeps working after moving to another window, and follows that window's visibility", arguments: [true, false])
    func movesBetweenWindows(hasPermission: Bool) {
        let fixture = Fixture(hasPermission: hasPermission)
        let other = Fixture.makeWindow()
        other.contentView?.addSubview(fixture.view)
        #expect(fixture.view.window === other)
        #expect(fixture.capture.isRunning == hasPermission)
        #expect(fixture.isLooping != hasPermission)
        fixture.isVisible = false
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: fixture.window)
        #expect(fixture.view.spectrum.isRunning)
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: other)
        #expect(!fixture.view.spectrum.isRunning)
        #expect(!fixture.isLooping)
    }

    @Test("Reduce Motion shows a still image without capturing")
    func reduceMotion() {
        let fixture = Fixture()
        fixture.play(reduceMotion: true)
        #expect(!fixture.capture.isRunning)
        #expect(!fixture.isLooping)
        #expect(fixture.view.display.contents != nil)
    }

    @Test("Switching between bars and oscilloscope keeps the same capture")
    func switchingModes() {
        let fixture = Fixture()
        fixture.play(.oscilloscope)
        #expect(fixture.capture.isRunning)
        #expect(fixture.capture.startCount == 1)
    }

    @Test("The Dynamic Island equalizer and the visualizer capture at the same time, and stopping either leaves the other")
    func besideTheIsland() {
        let fixture = Fixture()
        let island = DynamicIslandAudioBarsView(frame: CGRect(x: 0, y: 0, width: 23, height: 12))
        let islandCapture = FakeCapture()
        island.spectrum.captureFactory = { _ in islandCapture }
        island.spectrum.hasCapturePermission = { true }
        let islandWindow = Fixture.makeWindow()
        islandWindow.contentView?.addSubview(island)
        #expect(fixture.capture.isRunning)
        #expect(islandCapture.isRunning)

        island.removeFromSuperview()
        #expect(fixture.capture.isRunning)
        islandWindow.contentView?.addSubview(island)
        fixture.play(isPlaying: false)
        #expect(!fixture.capture.isRunning)
        #expect(islandCapture.isRunning)
        island.removeFromSuperview()
    }

    private static func image(_ fixture: Fixture) throws -> CGImage {
        fixture.view.layoutSubtreeIfNeeded()
        let context = try #require(CGContext.skinCanvas(size: fixture.view.bounds.size))
        fixture.view.display.render(in: context)
        return try #require(context.makeImage())
    }
}

@MainActor
@Suite("Winamp visualizer control", .serialized, .tags(.service))
struct WinampVisualizerControlTests {
    private static let middle = CGPoint(x: 60, y: 50)
    private static let windowActions = WinampPlayer.Actions(
        minimize: { Issue.record("Minimized the window") },
        close: { Issue.record("Closed the window") },
        showMainWindow: { Issue.record("Showed the main window") },
        app: .init(
            showSearch: { Issue.record("Opened search") },
            showEqualizer: { Issue.record("Opened the equalizer") }
        )
    )

    @Test("Clicking it goes from bars to oscilloscope to off, and the choice is remembered")
    func modes() throws {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let isolated = try IsolatedSettings()
        defer { isolated.tearDown() }
        let winamp = Self.makeWinamp(harness, themes: ThemeStore(settings: isolated.make()))
        #expect(winamp.visualizerMode == .spectrum)

        for (mode, name) in [(WinampVisualizerMode.oscilloscope, "Oscilloscope"), (.off, "Off"), (.spectrum, "Spectrum")] {
            winamp.press(at: Self.middle)
            winamp.release(at: Self.middle)
            #expect(winamp.visualizerMode == mode)
            #expect(isolated.make().winamp.visualizerMode == mode)
            #expect(winamp.visualizerControl.control.label == "Visualizer")
            #expect(winamp.visualizerControl.control.value == name)
        }
    }

    @Test("It moves only while a song is playing")
    func followsPlayback() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let winamp = Self.makeWinamp(harness, themes: harness.makeThemes())
        #expect(!winamp.isVisualizerActive)
        await harness.player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        harness.confirm()
        #expect(winamp.isVisualizerActive)
        await harness.player.pause()
        #expect(!winamp.isVisualizerActive)
    }

    private static func makeWinamp(_ harness: PlayerHarness, themes: ThemeStore) -> WinampPlayer {
        let lyrics = WinampLyricsSource(service: SyncedLyricsService(providers: []), client: harness.client)
        return WinampPlayer(player: harness.player, actions: Self.windowActions, themes: themes, lyrics: lyrics)
    }
}

import CoreGraphics
import Observation

@MainActor
@Observable
final class WinampPlayer {
    struct Actions {
        let minimize: () -> Void
        let close: () -> Void
        let showLyrics: () -> Void
    }

    enum Press {
        case control, windowDrag, nothing
    }

    private static let fixedSprites: [WinampSprite] = [
        .window, .titleBar, .clutterBar, .mono, .stereo,
        .volumeTrack, .volumeThumb, .balanceTrack, .balanceThumb, .equalizer, .playlist,
        .positionTrack, .stop, .eject, .shuffle, .repeat,
    ]

    @ObservationIgnored let player: PlayerService
    @ObservationIgnored let actions: Actions
    @ObservationIgnored let themes: ThemeStore
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openMenu: (() -> Void)?
    @ObservationIgnored private var heldControl: WinampControl.ID?
    private var pressedControl: WinampControl.ID?

    init(player: PlayerService, actions: Actions, themes: ThemeStore = .shared) {
        self.player = player
        self.actions = actions
        self.themes = themes
    }

    var controls: [WinampControl] {
        [self.menuButton] + self.titleBarControls + self.transportControls
    }

    var sprites: [WinampSprite] {
        Self.fixedSprites + [self.playState] + self.controls.compactMap { control in
            control.id == self.pressedControl ? control.pressedSprite ?? control.sprite : control.sprite
        }
    }

    @discardableResult
    func press(at point: CGPoint) -> Press {
        if let control = self.control(at: point) {
            guard control.control.isEnabled else { return .nothing }
            self.heldControl = control.id
            self.pressedControl = control.id
            return .control
        }
        return WinampSprite.titleBar.frame.contains(point) ? .windowDrag : .nothing
    }

    func drag(to point: CGPoint) {
        guard let heldControl else { return }
        self.pressedControl = self.control(at: point)?.id == heldControl ? heldControl : nil
    }

    func release(at point: CGPoint) {
        self.drag(to: point)
        let released = self.pressedControl
        self.heldControl = nil
        self.pressedControl = nil
        guard let control = self.controls.first(where: { $0.id == released })?.control, control.isEnabled else { return }
        control.action()
    }

    private var playState: WinampSprite {
        if self.player.binding.wantsPlayback {
            return .playing
        }
        return self.player.state == .paused && self.player.progress > 0 ? .paused : .stopped
    }

    private func control(at point: CGPoint) -> WinampControl? {
        self.controls.last { $0.frame.contains(point) }
    }
}

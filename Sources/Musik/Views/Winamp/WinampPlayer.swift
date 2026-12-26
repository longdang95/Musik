import CoreGraphics
import Observation

@MainActor
@Observable
final class WinampPlayer {
    struct Actions {
        let minimize: () -> Void
        let close: () -> Void
        let app: AppLinks
    }

    struct AppLinks {
        let showSearch: () -> Void
        let showEqualizer: () -> Void
        let showLyrics: () -> Void
    }

    enum Press {
        case control, windowDrag, nothing
    }

    private struct Hold {
        let id: WinampControl.ID
        let grip: CGFloat?
        var x: CGFloat?
    }

    private static let fixedSprites: [WinampSprite] = [
        .window, .titleBar, .clutterBar, .mono, .stereo,
        .balanceTrack, .balanceThumb, .playlist,
    ]

    @ObservationIgnored let player: PlayerService
    @ObservationIgnored let actions: Actions
    @ObservationIgnored let themes: ThemeStore
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openMenu: (() -> Void)?
    @ObservationIgnored private var hold: Hold?
    private var pressedControl: WinampControl.ID?
    var scrub = SeekScrub.idle

    init(player: PlayerService, actions: Actions, themes: ThemeStore = .shared) {
        self.player = player
        self.actions = actions
        self.themes = themes
    }

    var controls: [WinampControl] {
        [self.menuButton] + self.titleBarControls + self.displayControls + self.transportControls + self.modeControls
            + [self.visualizerControl]
    }

    var sprites: [WinampSprite] {
        Self.fixedSprites + [self.playState] + self.timeSprites + self.controls.flatMap { control in
            control.sprites(isPressed: control.id == self.pressedControl)
        }
    }

    @discardableResult
    func press(at point: CGPoint) -> Press {
        if let control = self.control(at: point) {
            guard control.control.isEnabled else { return .nothing }
            let grip = control.slider?.grip(at: point.x)
            self.hold = Hold(id: control.id, grip: grip, x: grip == nil ? nil : point.x)
            self.pressedControl = control.id
            self.drag(to: point)
            return .control
        }
        return WinampSprite.titleBar.frame.contains(point) ? .windowDrag : .nothing
    }

    func drag(to point: CGPoint) {
        guard let hold else { return }
        guard let held = self.controls.first(where: { $0.id == hold.id }), let slider = held.slider else {
            self.pressedControl = self.control(at: point)?.id == hold.id ? hold.id : nil
            return
        }
        guard held.control.isEnabled, point.x != hold.x else { return }
        self.hold?.x = point.x
        slider.move(to: point.x, grip: hold.grip)
    }

    func release(at point: CGPoint) {
        self.drag(to: point)
        let released = self.pressedControl
        self.hold = nil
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

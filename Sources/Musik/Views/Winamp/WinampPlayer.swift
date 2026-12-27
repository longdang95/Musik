import CoreGraphics
import Observation

@MainActor
@Observable
final class WinampPlayer: WinampPointerModel {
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

    private static let fixedSprites: [WinampSprite] = [.window, .titleBar, .clutterBar, .mono, .balanceTrack, .balanceThumb]

    let hold = WinampHold()
    @ObservationIgnored let player: PlayerService
    @ObservationIgnored let actions: Actions
    @ObservationIgnored let themes: ThemeStore
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openMenu: (() -> Void)?
    @ObservationIgnored var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }
    var scrub = SeekScrub.idle

    init(player: PlayerService, actions: Actions, themes: ThemeStore) {
        self.player = player
        self.actions = actions
        self.themes = themes
    }

    var controls: [WinampControl] {
        self.controlsBeforePosition + [self.positionControl] + self.controlsAfterPosition
    }

    var controlsBeforePosition: [WinampControl] {
        [self.menuButton] + self.titleBarControls + self.displayControls
    }

    var controlsAfterPosition: [WinampControl] {
        self.transportControls + self.modeControls + [self.visualizerControl]
    }

    var frameSprites: [WinampSprite] {
        let stereo = WinampSprite.stereo.movingSource(y: self.player.currentTrack == nil ? 0 : -12)
        return Self.fixedSprites + [stereo] + self.hold.sprites(of: self.controlsBeforePosition + self.controlsAfterPosition)
    }

    var timeSprites: [WinampSprite] {
        [self.playState] + self.digitSprites
    }

    var positionSprites: [WinampSprite] {
        self.hold.sprites(of: [self.positionControl])
    }

    @discardableResult
    func press(at point: CGPoint, clickCount _: Int = 1) -> WinampPress {
        self.pressControl(at: point) ?? (WinampSprite.titleBar.frame.contains(point) ? .windowDrag : .nothing)
    }

    private var playState: WinampSprite {
        if self.player.binding.wantsPlayback {
            return .playing
        }
        return self.player.state == .paused && self.player.progress > 0 ? .paused : .stopped
    }
}

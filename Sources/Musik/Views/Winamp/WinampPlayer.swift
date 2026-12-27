import CoreGraphics
import Observation

@MainActor
@Observable
final class WinampPlayer: WinampPointerModel {
    struct Actions {
        let minimize: () -> Void
        let close: () -> Void
        let showMainWindow: () -> Void
        let app: AppLinks
    }

    struct AppLinks {
        let showSearch: () -> Void
        let showEqualizer: () -> Void
    }

    private static let fixedSprites: [WinampSprite] = [.window, .titleBar, .clutterBar, .balanceTrack, .balanceThumb]

    let hold = WinampHold()
    @ObservationIgnored let player: PlayerService
    @ObservationIgnored let actions: Actions
    @ObservationIgnored let themes: ThemeStore
    @ObservationIgnored let lyrics: WinampLyricsSource
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openMenu: (() -> Void)?
    @ObservationIgnored var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }
    var scrub = SeekScrub.idle

    init(player: PlayerService, actions: Actions, themes: ThemeStore, lyrics: WinampLyricsSource) {
        self.player = player
        self.actions = actions
        self.themes = themes
        self.lyrics = lyrics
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
        Self.fixedSprites + self.hold.sprites(of: self.controlsBeforePosition + self.controlsAfterPosition)
    }

    var timeSprites: [WinampSprite] {
        [self.playState] + self.digitSprites
    }

    var positionSprites: [WinampSprite] {
        self.hold.sprites(of: [self.positionControl])
    }

    var layout: WinampLayout {
        get { self.themes.winampLayout }
        set { self.themes.winampLayout = newValue }
    }

    func showList() {
        self.layout.showList()
    }

    func closeLowerWindow() {
        self.layout.closeLowerWindow()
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

import CoreGraphics
import Observation

@MainActor
@Observable
final class WinampPlayer: WinampPointerModel {
    enum Place {
        case miniPlayer
        case mainWindow
    }

    struct Actions {
        let minimize: () -> Void
        let close: () -> Void
        let switchWindow: () -> Void
        let app: AppLinks
        var menuItems: () -> [WinampMenuItem] = { [] }
        var isWindowVisible: () -> Bool = { true }
        var openPage: ContextMenuNavigate?
    }

    struct AppLinks {
        let showSearch: () -> Void
        let showEqualizer: () -> Void
    }

    private static let fixedSprites: [WinampSprite] = [.window, .titleBar, .clutterBar, .balanceTrack, .balanceThumb]

    let hold = WinampHold()
    let place: Place
    @ObservationIgnored let player: PlayerService
    @ObservationIgnored let actions: Actions
    @ObservationIgnored let themes: ThemeStore
    @ObservationIgnored let lyrics: WinampLyricsSource
    @ObservationIgnored let airPlayAnchor = AirPlayPickerAnchor()
    @ObservationIgnored var openMenu: (() -> Void)?
    @ObservationIgnored var hasCapturePermission: () -> Bool = { CGPreflightScreenCaptureAccess() }
    var scrub = SeekScrub.idle
    var mainWindowLowerHeight = WinampLayout.playlistHeight

    init(player: PlayerService, actions: Actions, themes: ThemeStore, lyrics: WinampLyricsSource, place: Place = .miniPlayer) {
        self.place = place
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
        get {
            switch self.place {
            case .miniPlayer: self.themes.winampLayout
            case .mainWindow: .mainWindow(showsLyrics: self.themes.mainWindowShowsLyrics, lowerHeight: self.mainWindowLowerHeight)
            }
        }
        set {
            switch self.place {
            case .miniPlayer: self.themes.winampLayout = newValue
            case .mainWindow: self.themes.mainWindowShowsLyrics = newValue.isLyricsOpen
            }
        }
    }

    var textMetrics: WinampTextMetrics {
        self.place == .mainWindow ? WinampTextMetrics(self.themes.settings.textSizes.queueAndLyrics) : .standard
    }

    func showList() {
        self.layout.showList()
    }

    func closeLowerWindow() {
        self.layout.closeLowerWindow()
    }

    @discardableResult
    func press(at point: CGPoint, clickCount: Int = 1) -> WinampPress {
        self.pressControl(at: point) ?? (WinampSprite.titleBar.frame.contains(point) ? .titleBar(clickCount: clickCount, in: self.place) : .nothing)
    }

    private var playState: WinampSprite {
        if self.player.binding.wantsPlayback {
            return .playing
        }
        return self.player.state == .paused && self.player.progress > 0 ? .paused : .stopped
    }
}

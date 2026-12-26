import CoreGraphics

struct WinampControl: Identifiable {
    let id: String
    let frame: CGRect
    var sprite: WinampSprite?
    var pressedSprite: WinampSprite?
    let control: PlayerControl

    init(id: String, frame: CGRect, sprite: WinampSprite? = nil, pressedSprite: WinampSprite? = nil, control: PlayerControl) {
        self.id = id
        self.frame = frame
        self.sprite = sprite
        self.pressedSprite = pressedSprite
        self.control = control
    }

    init(id: String, sprite: WinampSprite, pressedOffset: Int, control: PlayerControl) {
        self.init(id: id, frame: sprite.frame, sprite: sprite, pressedSprite: sprite.movingSource(y: pressedOffset), control: control)
    }
}

extension WinampPlayer {
    var titleBarControls: [WinampControl] {
        [
            WinampControl(
                id: AccessibilityID.MiniPlayer.minimizeButton, sprite: .minimize, pressedOffset: 9,
                control: PlayerControl(symbol: "minus", label: String(localized: "Minimize"), action: self.actions.minimize)
            ),
            WinampControl(
                id: AccessibilityID.MiniPlayer.closeButton, sprite: .close, pressedOffset: 9,
                control: PlayerControl(symbol: "xmark", label: String(localized: "Close"), action: self.actions.close)
            ),
        ]
    }

    var transportControls: [WinampControl] {
        let player = self.player
        return [
            WinampControl(id: AccessibilityID.MiniPlayer.previousButton, sprite: .previous, pressedOffset: 18, control: .previous(player)),
            WinampControl(
                id: AccessibilityID.MiniPlayer.playButton, sprite: .play, pressedOffset: 18,
                control: PlayerControl(symbol: "play.fill", label: String(localized: "Play")) {
                    HapticService.playback()
                    Task { await player.resume() }
                }
            ),
            WinampControl(
                id: AccessibilityID.MiniPlayer.pauseButton, sprite: .pause, pressedOffset: 18,
                control: PlayerControl(symbol: "pause.fill", label: String(localized: "Pause")) {
                    HapticService.playback()
                    Task { await player.playPause() }
                }
            ),
            WinampControl(id: AccessibilityID.MiniPlayer.nextButton, sprite: .next, pressedOffset: 18, control: .next(player)),
        ]
    }
}

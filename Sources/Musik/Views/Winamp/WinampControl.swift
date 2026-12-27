import CoreGraphics

struct WinampControl: Identifiable {
    let id: String
    var frame: CGRect
    var sprite: WinampSprite?
    var pressedSprite: WinampSprite?
    var disabledSprite: WinampSprite?
    var slider: WinampSlider?
    var isSelected = false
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

    init(id: String, slider: WinampSlider, pressedOffset: Int, control: PlayerControl) {
        let thumb = control.isEnabled ? slider.thumbAtValue : nil
        self.init(id: id, frame: slider.track.frame, sprite: thumb, pressedSprite: thumb?.movingSource(x: pressedOffset), control: control)
        self.slider = slider
    }

    init(id: String, button: WinampButton, control: PlayerControl) {
        self.init(
            id: id, frame: button.frame, sprite: .face(button, isOn: control.isActive),
            pressedSprite: .face(button, isOn: control.isActive, isPressed: true), control: control
        )
        self.disabledSprite = .face(button, isOn: control.isActive, isEnabled: false)
    }

    func sprites(isPressed: Bool) -> [WinampSprite] {
        let state = self.control.isEnabled ? (isPressed ? self.pressedSprite : nil) : self.disabledSprite
        return [self.slider?.track, state ?? self.sprite].compactMap(\.self)
    }

    func moved(y: CGFloat) -> WinampControl {
        var item = self
        item.frame.origin.y += y
        item.sprite = self.sprite?.moved(y: y)
        item.pressedSprite = self.pressedSprite?.moved(y: y)
        item.disabledSprite = self.disabledSprite?.moved(y: y)
        return item
    }

    func adjust(by delta: Double) {
        guard self.control.isEnabled, let slider else { return }
        slider.adjust(by: delta)
        self.control.action()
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
        let resumes = player.currentTrack != nil && !player.binding.wantsPlayback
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
                control: PlayerControl(symbol: "pause.fill", label: resumes ? String(localized: "Resume") : String(localized: "Pause")) {
                    HapticService.playback()
                    Task { await player.playPause() }
                }
            ),
            self.stopControl,
            WinampControl(id: AccessibilityID.MiniPlayer.nextButton, sprite: .next, pressedOffset: 18, control: .next(player)),
            self.ejectControl,
        ]
    }
}

import CoreGraphics

extension WinampPlayer {
    var displayControls: [WinampControl] {
        (self.place == .miniPlayer ? [self.doubleSizeControl] : [])
            + [self.volumeControl, self.lyricsControl, self.windowControl, self.equalizerControl, self.playlistControl]
    }

    var modeControls: [WinampControl] {
        [
            self.modeControl(id: AccessibilityID.MiniPlayer.shuffleButton, sprite: .shuffle, control: .shuffle(self.player, cyclesSmartShuffle: false)),
            self.modeControl(id: AccessibilityID.MiniPlayer.repeatButton, sprite: .repeat, control: .repeatMode(self.player)),
        ]
    }

    var positionControl: WinampControl {
        let player = self.player
        let slider = WinampSlider(
            track: .positionTrack, thumb: .positionThumb, travel: 219,
            value: self.scrub.fraction(progress: player.progress, duration: player.duration)
        ) { self.scrub = .scrubbing(to: $0) }
        let control = PlayerControl(
            symbol: "slider.horizontal.3", label: String(localized: "Playback position"),
            value: self.elapsed.playbackClock, isEnabled: SeekScrub.canSeek(player)
        ) {
            guard let target = self.scrub.commit(duration: player.duration) else { return }
            Task { await player.seek(to: target) }
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.seekSlider, slider: slider, pressedOffset: 30, control: control)
    }

    var volumeControl: WinampControl {
        let player = self.player
        let frame = Int((player.volume * 27).rounded())
        let slider = WinampSlider(
            track: .volumeTrack.movingSource(y: frame * 15), thumb: .volumeThumb, travel: 51,
            value: player.volume, change: player.setVolumeImmediately
        )
        let control = PlayerControl(
            symbol: PlayerControl.volumeSymbol(player.volume), label: String(localized: "Volume"),
            value: "\(Int((player.volume * 100).rounded()))%"
        ) {
            if [0, 1].contains(player.volume) {
                HapticService.sliderBoundary()
            }
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.volumeSlider, slider: slider, pressedOffset: -15, control: control)
    }

    var stopControl: WinampControl {
        let player = self.player
        let control = PlayerControl(symbol: "stop.fill", label: String(localized: "Stop"), isEnabled: player.currentTrack != nil) {
            HapticService.playback()
            self.scrub = .idle
            Task {
                await player.pause()
                guard !player.isCurrentItemLive, !player.isShowingAd else { return }
                await player.seek(to: 0)
            }
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.stopButton, sprite: .stop, pressedOffset: 18, control: control)
    }

    var ejectControl: WinampControl {
        WinampControl(
            id: AccessibilityID.MiniPlayer.searchButton, sprite: .eject, pressedOffset: 16,
            control: PlayerControl(symbol: "eject.fill", label: String(localized: "Search"), action: self.actions.app.showSearch)
        )
    }

    var digitSprites: [WinampSprite] {
        guard let clock = self.clock else {
            return Self.digitColumns.map { .digit(nil, x: $0) }
        }
        let minutes = clock.minutes
        let digits = [minutes / 10 % 10, minutes % 10, clock.seconds / 10, clock.seconds % 10]
        let hundreds: [WinampSprite] = minutes < 100 ? [] : [.digit(minutes / 100, x: 36)]
        return hundreds + zip(digits, Self.digitColumns).map { .digit($0, x: $1) }
    }

    var clock: WinampClock? {
        guard self.player.currentTrack != nil else { return nil }
        let seconds = Int(min(self.elapsed.isFinite ? max(self.elapsed, 0) : 0, 59999))
        return WinampClock(minutes: seconds / 60, seconds: seconds % 60)
    }

    private static let digitColumns = [48, 60, 78, 90]

    private var elapsed: Double {
        self.scrub.time(progress: self.player.progress, duration: self.player.duration)
    }

    private var doubleSizeControl: WinampControl {
        let isOn = self.layout.isDoubleSize
        let control = PlayerControl(
            symbol: "plus.magnifyingglass", label: String(localized: "Double Size"),
            value: isOn ? String(localized: "On") : String(localized: "Off"), isActive: isOn
        ) {
            HapticService.toggle()
            self.layout.isDoubleSize.toggle()
        }
        return WinampControl(
            id: AccessibilityID.MiniPlayer.sizeButton, frame: WinampSprite.doubleSize.frame,
            sprite: isOn ? .doubleSize : nil, pressedSprite: .doubleSize, control: control
        )
    }

    var lyricsControl: WinampControl {
        let isOpen = self.layout.isLyricsOpen
        let control = PlayerControl(
            symbol: "quote.bubble", label: String(localized: "Lyrics"),
            value: isOpen ? String(localized: "On") : String(localized: "Off"), isActive: isOpen
        ) {
            HapticService.toggle()
            self.layout.isLyricsOpen.toggle()
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.lyricsButton, button: .lyrics, control: control)
    }

    private var windowControl: WinampControl {
        let label = self.place == .miniPlayer ? String(localized: "Return to Musicc") : PlayerControl.miniPlayer(self.player).label
        return WinampControl(
            id: AccessibilityID.MiniPlayer.mainWindowButton, button: .mainWindow,
            control: PlayerControl(symbol: "macwindow", label: label, action: self.actions.switchWindow)
        )
    }

    private var equalizerControl: WinampControl {
        let sprite = WinampSprite.equalizer
        return WinampControl(
            id: AccessibilityID.MiniPlayer.equalizerButton, frame: sprite.frame, sprite: sprite, pressedSprite: sprite.movingSource(x: 46),
            control: PlayerControl(symbol: "slider.vertical.3", label: String(localized: "Equalizer"), action: self.actions.app.showEqualizer)
        )
    }

    private var playlistControl: WinampControl {
        let isOpen = self.layout.isShowingList
        let sprite = WinampSprite.playlist.movingSource(y: isOpen ? 12 : 0)
        let control = PlayerControl(
            symbol: "list.bullet", label: String(localized: "Queue"),
            value: isOpen ? String(localized: "On") : String(localized: "Off"), isActive: isOpen
        ) {
            HapticService.toggle()
            if isOpen {
                self.closeLowerWindow()
            } else {
                self.showList()
            }
        }
        return WinampControl(
            id: AccessibilityID.MiniPlayer.queueButton, frame: sprite.frame, sprite: sprite, pressedSprite: sprite.movingSource(x: 46), control: control
        )
    }

    private func modeControl(id: String, sprite: WinampSprite, control: PlayerControl) -> WinampControl {
        WinampControl(id: id, sprite: sprite.movingSource(y: control.isActive ? 30 : 0), pressedOffset: 15, control: control)
    }
}

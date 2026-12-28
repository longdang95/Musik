import CoreGraphics

struct WinampClock: Equatable {
    let minutes: Int
    let seconds: Int
}

extension WinampPlaylist {
    var bottomControls: [WinampControl] {
        ([self.likeControl, self.airPlayControl, self.muteControl, self.moreControl] + self.smallTransportControls + [self.listControl])
            .map { $0.moved(y: self.layout.lowerStretch) }
    }

    private var isSignedIn: Bool {
        self.player.library.canPerformAccountMutation
    }

    private var likeControl: WinampControl {
        var control = PlayerControl.like(self.player)
        control.isEnabled = control.isEnabled && self.isSignedIn
        return WinampControl(id: AccessibilityID.MiniPlayer.likeButton, button: .like, control: control)
    }

    private var airPlayControl: WinampControl {
        WinampControl(
            id: AccessibilityID.MiniPlayer.airplayButton, button: .airPlay, control: .airPlay(self.player, anchor: self.airPlayAnchor)
        )
    }

    private var muteControl: WinampControl {
        WinampControl(id: AccessibilityID.MiniPlayer.volumeButton, button: .mute, control: .mute(self.player))
    }

    private var moreControl: WinampControl {
        let control = PlayerControl(
            symbol: "ellipsis", label: String(localized: "More"), isEnabled: self.player.currentTrack != nil && (self.isSignedIn || self.winamp.place == .mainWindow)
        ) { [weak self] in self?.openSongMenu?() }
        return WinampControl(id: AccessibilityID.MiniPlayer.moreButton, button: .more, control: control)
    }

    private var smallTransportControls: [WinampControl] {
        zip(self.winamp.transportControls, WinampSprite.smallTransport).map { large, pressed in
            var small = WinampControl(
                id: AccessibilityID.MiniPlayer.small(large.id), frame: pressed.frame, pressedSprite: pressed, control: large.control
            )
            small.disabledSprite = pressed.from(.disabledCorner)
            return small
        }
    }

    private var listControl: WinampControl {
        let pressed = WinampSprite.pressedList
        let isShowing = self.layout.isShowingList
        let control = PlayerControl(
            symbol: "list.bullet", label: String(localized: "Queue"),
            value: isShowing ? String(localized: "Showing") : String(localized: "Hidden"), isActive: isShowing
        ) { [weak self] in
            guard let self else { return }
            HapticService.toggle()
            if isShowing, self.winamp.place == .mainWindow {
                self.openQueueMenu?()
            } else {
                self.winamp.showList()
            }
        }
        return WinampControl(id: AccessibilityID.MiniPlayer.queueListButton, frame: pressed.frame, pressedSprite: pressed, control: control)
    }
}

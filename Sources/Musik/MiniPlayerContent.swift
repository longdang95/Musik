import AppKit

enum MiniPlayerContent: Equatable {
    case standard(PlayerPresentation.MiniPlayerPanel)
    case winamp(WinampLayout)

    @MainActor
    init(player: PlayerService, themes: ThemeStore) {
        self = themes.activeSkin == nil ? .standard(player.miniPlayerPanel) : .winamp(themes.winampLayout)
    }

    var isWinamp: Bool {
        if case .winamp = self { true } else { false }
    }

    var size: NSSize {
        switch self {
        case .standard(.compact): NSSize(width: 320, height: 184)
        case .standard(.expanded): NSSize(width: 320, height: 320)
        case .standard(.lyrics): NSSize(width: 320, height: 500)
        case let .winamp(layout): layout.size
        }
    }

    var sizeLimits: (min: NSSize, max: NSSize) {
        switch self {
        case .standard: (Self.standard(.compact).size, Self.standard(.lyrics).size)
        case .winamp: (self.size, self.size)
        }
    }

    var styleMask: NSWindow.StyleMask {
        switch self {
        case .standard: [.titled, .closable, .miniaturizable, .fullSizeContentView]
        case .winamp: [.borderless, .closable, .miniaturizable]
        }
    }
}

final class MiniPlayerHostWindow: NSWindow {
    private var isTitled: Bool {
        self.styleMask.contains(.titled)
    }

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }

    override func performClose(_ sender: Any?) {
        if self.isTitled {
            super.performClose(sender)
        } else {
            self.close()
        }
    }

    override func performMiniaturize(_ sender: Any?) {
        if self.isTitled {
            super.performMiniaturize(sender)
        } else {
            self.miniaturize(sender)
        }
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let handled = [#selector(self.performClose(_:)), #selector(self.performMiniaturize(_:))]
        return !self.isTitled && menuItem.action.map(handled.contains) == true || super.validateMenuItem(menuItem)
    }
}

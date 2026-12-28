import AppKit

struct WinampMenuItem {
    let title: String
    var isOn = false
    var isEnabled = true
    var submenu: [WinampMenuItem] = []
    var action: (() -> Void)?
}

extension WinampMenuItem {
    init(_ control: PlayerControl, isOn: Bool, isEnabled: Bool = true) {
        self.init(title: control.label, isOn: isOn, isEnabled: control.isEnabled && isEnabled, action: control.action)
    }
}

extension WinampPlayer {
    var menuButton: WinampControl {
        WinampControl(
            id: AccessibilityID.MiniPlayer.menuButton, sprite: .menu, pressedOffset: 9,
            control: PlayerControl(symbol: "line.3.horizontal", label: String(localized: "Player Menu")) { [weak self] in self?.openMenu?() }
        )
    }

    var menu: [WinampMenuItem] {
        let canRate = self.player.library.canPerformAccountMutation
        let like = PlayerControl.like(self.player)
        let dislike = PlayerControl.dislike(self.player)
        let lyrics = self.lyricsControl.control
        let airPlay = PlayerControl.airPlay(self.player, anchor: self.airPlayAnchor)
        return self.permissionItems + [
            WinampMenuItem(like, isOn: like.isActive, isEnabled: canRate),
            WinampMenuItem(dislike, isOn: dislike.isActive, isEnabled: canRate),
            WinampMenuItem(lyrics, isOn: lyrics.isActive),
            WinampMenuItem(airPlay, isOn: airPlay.isActive),
        ] + self.actions.menuItems() + [
            WinampMenuItem(title: String(localized: "Theme"), submenu: self.themeItems),
        ]
    }

    private var permissionItems: [WinampMenuItem] {
        guard self.visualizerMode != .off, !self.hasCapturePermission(), let url = SystemSettingsLinks.screenRecording else { return [] }
        let title = "\(String(localized: "Visualizer")): \(String(localized: "Permission needed"))"
        return [WinampMenuItem(title: title) { NSWorkspace.shared.open(url) }]
    }

    private var themeItems: [WinampMenuItem] {
        let themes = self.themes
        let selected = themes.selected.id
        return themes.themes.map { theme in
            WinampMenuItem(title: theme.name, isOn: theme.id == selected, isEnabled: themes.isUsable(theme)) {
                Task { await themes.select(theme) }
            }
        }
    }
}

final class WinampNativeMenu: NSMenu {
    convenience init(_ items: [WinampMenuItem]) {
        self.init(title: "")
        self.autoenablesItems = false
        self.items = items.map(WinampNativeMenuItem.init)
    }
}

private final class WinampNativeMenuItem: NSMenuItem {
    private var perform: (() -> Void)?

    convenience init(_ item: WinampMenuItem) {
        self.init(title: item.title, action: nil, keyEquivalent: "")
        self.state = item.isOn ? .on : .off
        self.isEnabled = item.isEnabled
        guard item.submenu.isEmpty else {
            self.submenu = WinampNativeMenu(item.submenu)
            return
        }
        self.perform = item.action
        self.target = self
        self.action = #selector(self.choose)
    }

    @objc private func choose() {
        self.perform?()
    }
}

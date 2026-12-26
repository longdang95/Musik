import SwiftUI

struct ActiveSkin {
    let theme: Theme
    let skin: WinampSkin
    let windowTheme: DeepColorTheme
    let playerTheme: DeepColorTheme

    init(theme: Theme, skin: WinampSkin) {
        self.theme = theme
        self.skin = skin
        self.windowTheme = DeepColorTheme(skin: skin, colorScheme: skin.colorScheme)
        self.playerTheme = DeepColorTheme(skin: skin, colorScheme: .dark)
    }
}

extension ThemeStore {
    var controllingTheme: Theme? {
        self.active?.theme
    }

    var matchesArtwork: Bool {
        self.active == nil && self.settings.deepColorMatchEnabled
    }

    var colorsWindow: Bool {
        self.active != nil || self.settings.deepColorMatchEnabled
    }

    var windowScheme: ColorScheme? {
        self.active?.skin.colorScheme
    }

    var windowTheme: DeepColorTheme? {
        self.active?.windowTheme
    }

    var playerTheme: DeepColorTheme? {
        self.active?.playerTheme
    }
}

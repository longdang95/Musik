import SwiftUI

extension ThemeStore {
    var controllingTheme: Theme? {
        self.activeSkin == nil ? nil : self.selected
    }

    var matchesArtwork: Bool {
        self.activeSkin == nil && self.settings.deepColorMatchEnabled
    }

    var colorsWindow: Bool {
        self.activeSkin != nil || self.settings.deepColorMatchEnabled
    }

    var windowScheme: ColorScheme? {
        self.activeSkin?.colorScheme
    }

    var windowTheme: DeepColorTheme? {
        self.activeSkin.map { DeepColorTheme(skin: $0, colorScheme: $0.colorScheme) }
    }

    var playerTheme: DeepColorTheme? {
        self.activeSkin.map { DeepColorTheme(skin: $0, colorScheme: .dark) }
    }
}

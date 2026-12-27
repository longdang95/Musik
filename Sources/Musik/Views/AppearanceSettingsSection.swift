import SwiftUI

struct AppearanceSettingsSection: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var settings = SettingsManager.shared
    @State private var themes = ThemeStore.shared

    var body: some View {
        let theme = self.themes.controllingTheme
        Section(String(localized: "Appearance")) {
            if let theme {
                Label(theme.pausedSettingsExplanation, systemImage: "paintpalette")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.pausedByTheme")
            }
            self.pausedControls
                .disabled(theme != nil)
                .accessibilityHint(theme?.pausedSettingsExplanation ?? "")
            self.progressiveBlurToggle
        }
    }

    @ViewBuilder private var pausedControls: some View {
        Picker(String(localized: "App Appearance"), selection: self.$settings.appearance) {
            ForEach(AppAppearance.allCases) { Text($0.displayName).tag($0) }
        }
        .help(String(localized: "Choose light or dark mode for Musicc, or match the macOS setting"))
        Toggle(isOn: self.$settings.deepColorMatchEnabled) {
            Text(String(localized: "Color Match"))
            Text(String(localized: "Colors the window, text, and controls to match the current page or what’s playing"))
        }
        Toggle(isOn: self.$settings.matchesHomeBackground) {
            Text(String(localized: "Home Background"))
            Text(String(localized: "Colors the background of Home and other browsing pages to match what’s playing"))
        }
        Picker(String(localized: "Background Style"), selection: self.$settings.backgroundStyle) {
            ForEach(ColorMatchStyle.allCases) { Text($0.displayName).tag($0) }
        }
        .help(String(localized: "Static keeps the background still. Animated moves it gently. Live follows video colors during playback."))
    }

    private var progressiveBlurToggle: some View {
        let availability = ProgressiveBlur.Availability.current(reduceTransparency: self.reduceTransparency)
        let isAvailable = availability == .available
        return Toggle(isOn: isAvailable ? self.$settings.progressiveBlurEnabled : .constant(false)) {
            Text(String(localized: "Progressive Blur"))
            switch availability {
            case .available: Text(String(localized: "Gradually blurs content under the page title and behind the player"))
            case .reducedTransparency: Text(String(localized: "Unavailable while Reduce Transparency is on in System Settings"))
            case .unsupported: Text(String(localized: "Not supported by this version of macOS"))
            }
        }
        .disabled(!isAvailable)
    }
}

extension Theme {
    var pausedSettingsExplanation: String {
        String(localized: "The \(self.name) theme controls light or dark mode and Color Match. Choose Default in Themes to use your own settings again.")
    }
}

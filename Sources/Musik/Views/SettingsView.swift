import SwiftUI

enum SettingsTab {
    case general, themes, music, youtube, equalizer, scrobbling, intelligence, extensions
}

struct SettingsView: View {
    @Bindable var model: MainWindowModel
    @Environment(UpdaterService.self) private var updaterService
    @State private var settings = SettingsManager.shared

    var body: some View {
        TabView(selection: self.$model.settingsTab) {
            self.tab(.general, "General", "gearshape") { GeneralSettingsView(updaterService: self.updaterService) }
            self.tab(.themes, "Themes", "paintpalette") { ThemesSettingsView() }
            if self.settings.appExperience.includesMusic {
                self.tab(.music, "Music", "music.note") { MusicSettingsView() }
            }
            if self.settings.appExperience.includesVideo {
                self.tab(.youtube, "YouTube", "play.rectangle.fill") { YouTubeSettingsView() }
            }
            if self.settings.appExperience.includesMusic {
                self.tab(.equalizer, "Equalizer", "slider.vertical.3") { EqualizerSettingsView() }
                self.tab(.scrobbling, "Scrobbling", "music.note.list") { ScrobblingSettingsView() }
                if !self.settings.useLegacyMacOS15UI, #available(macOS 26.0, *) {
                    self.tab(.intelligence, "Intelligence", "sparkles") { IntelligenceSettingsView() }
                }
            }
            self.tab(.extensions, "Extensions", "puzzlepiece.extension") { ExtensionsSettingsView() }
        }
        .frame(width: 600, height: 520)
    }

    private func tab(_ tab: SettingsTab, _ title: String.LocalizationValue, _ icon: String, @ViewBuilder content: () -> some View) -> some TabContent<SettingsTab> {
        Tab(String(localized: title), systemImage: icon, value: tab, content: content)
    }
}

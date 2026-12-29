import Foundation

struct SettingsSaver {
    let defaults: UserDefaults

    func save(_ winamp: WinampSettings) {
        self.save(winamp.layout.isDoubleSize, .winampDoubleSize)
        self.save(winamp.layout.isPlaylistOpen, .winampPlaylistOpen)
        self.save(winamp.layout.isLyricsOpen, .winampLyricsOpen)
        self.save(winamp.mainWindowShowsLyrics, .winampMainWindowLyrics)
        self.save(winamp.visualizerMode.rawValue, .winampVisualizerMode)
    }

    func save(_ sizes: TextSizes, replacing old: TextSizes) {
        let areas: [(KeyPath<TextSizes, TextSize>, SettingsManager.Key)] = [
            (\.songLists, .textSizeSongLists), (\.searchResults, .textSizeSearchResults),
            (\.sidebar, .textSizeSidebar), (\.queueAndLyrics, .textSizeQueueAndLyrics),
        ]
        for (area, key) in areas where sizes[keyPath: area] != old[keyPath: area] {
            self.save(sizes[keyPath: area].rawValue, key)
        }
    }

    func save(_ island: DynamicIslandAppearance) {
        self.save(island.background.rawValue, .dynamicIslandBackground)
        self.save(island.textColor.rawValue, .dynamicIslandTextColor)
        self.save(island.captionSize.rawValue, .dynamicIslandCaptionSize)
        self.save(island.fontStyle.rawValue, .dynamicIslandFontStyle)
        self.save(island.equalizerSkin.rawValue, .dynamicIslandEqualizerSkin)
        self.save(island.equalizerBarCount, .dynamicIslandEqualizerBarCount)
    }

    private func save(_ value: some Any, _ key: SettingsManager.Key) {
        self.defaults.set(value, forKey: key.name)
    }
}

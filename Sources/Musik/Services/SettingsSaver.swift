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

    private func save(_ value: some Any, _ key: SettingsManager.Key) {
        self.defaults.set(value, forKey: key.name)
    }
}

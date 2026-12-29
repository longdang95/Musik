import Foundation

struct SettingsLoader {
    let defaults: UserDefaults

    @MainActor func applyLocalization(_ language: String?) {
        if self.defaults === UserDefaults.standard {
            AppLocalization.setLanguage(language)
        }
    }

    func value<Value>(_ key: SettingsManager.Key, _ fallback: Value) -> Value {
        self.defaults.object(forKey: key.name) as? Value ?? fallback
    }

    func raw<Value: RawRepresentable<String>>(_ key: SettingsManager.Key, _ fallback: Value) -> Value {
        self.defaults.string(forKey: key.name).flatMap(Value.init(rawValue:)) ?? fallback
    }

    func dynamicIslandAppearance() -> DynamicIslandAppearance {
        let original = DynamicIslandAppearance()
        return DynamicIslandAppearance(
            background: self.raw(.dynamicIslandBackground, original.background),
            textColor: self.raw(.dynamicIslandTextColor, original.textColor),
            captionSize: self.raw(.dynamicIslandCaptionSize, original.captionSize),
            fontStyle: self.raw(.dynamicIslandFontStyle, original.fontStyle),
            equalizerSkin: self.raw(.dynamicIslandEqualizerSkin, original.equalizerSkin),
            equalizerBarCount: self.clamped(
                .dynamicIslandEqualizerBarCount, original.equalizerBarCount, DynamicIslandEqualizerStyle.barCounts
            )
        )
    }

    func smartShuffle() -> SmartShuffle.Config {
        SmartShuffle.Config(
            isEnabled: self.value(.smartShuffleEnabled, true),
            suggestEveryN: self.value(.smartShuffleSuggestEveryN, 3),
            burst: self.value(.smartShuffleBurst, 1),
            suggestionsAhead: self.value(.smartShuffleSuggestionsAhead, 20)
        ).clamped
    }

    func winampSettings() -> WinampSettings {
        WinampSettings(
            layout: WinampLayout(
                isDoubleSize: self.value(.winampDoubleSize, WinampLayout().isDoubleSize),
                isPlaylistOpen: self.value(.winampPlaylistOpen, WinampLayout().isPlaylistOpen),
                isLyricsOpen: self.value(.winampLyricsOpen, WinampLayout().isLyricsOpen)
            ),
            mainWindowShowsLyrics: self.value(.winampMainWindowLyrics, WinampSettings().mainWindowShowsLyrics),
            visualizerMode: self.raw(.winampVisualizerMode, WinampSettings().visualizerMode)
        )
    }

    func textSizes() -> TextSizes {
        TextSizes(
            songLists: self.raw(.textSizeSongLists, .standard),
            searchResults: self.raw(.textSizeSearchResults, .standard),
            sidebar: self.raw(.textSizeSidebar, .standard),
            queueAndLyrics: self.raw(.textSizeQueueAndLyrics, .standard)
        )
    }

    func source() -> AppSource {
        let experience = self.raw(.appExperience, AppExperience.both)
        let source = experience.resolvedSource(for: self.raw(.appSource, .music))
        self.defaults.set(source.rawValue, forKey: SettingsManager.Key.appSource.name)
        return source
    }

    func debugFlag(_ key: SettingsManager.Key) -> Bool {
        #if DEBUG
            self.value(key, false)
        #else
            false
        #endif
    }

    func clamped(_ key: SettingsManager.Key, _ fallback: Int, _ range: ClosedRange<Int>) -> Int {
        self.value(key, fallback).clamped(to: range)
    }

    func set<Control: RawRepresentable<String>>(_ key: SettingsManager.Key) -> Set<Control> {
        Set((self.defaults.stringArray(forKey: key.name) ?? []).compactMap(Control.init(rawValue:)))
    }

    func backgroundStyle() -> ColorMatchStyle {
        let key = SettingsManager.Key.backgroundStyle.name
        if self.defaults.object(forKey: key) != nil {
            return self.raw(.backgroundStyle, .still)
        }
        let legacyStyle = self.defaults.string(forKey: SettingsManager.Key.ambientBackdropStyle.name)
        let ambient = self.value(.ambientBackdropEnabled, ["soft", "glow", "live"].contains(legacyStyle ?? ""))
        let enabledKey = SettingsManager.Key.deepColorMatchEnabled.name
        if self.defaults.object(forKey: enabledKey) == nil, ambient {
            self.defaults.set(true, forKey: enabledKey)
        }
        let style: ColorMatchStyle = if ambient, legacyStyle == "live" {
            .live
        } else if self.value(.animatesBackground, false) || (ambient && legacyStyle == "glow") {
            .animated
        } else {
            .still
        }
        self.defaults.set(style.rawValue, forKey: key)
        return style
    }

    func enabledServices() -> [String: Bool] {
        if let stored = self.defaults.dictionary(forKey: SettingsManager.Key.enabledServices.name) as? [String: Bool] {
            return stored
        }
        let legacyKey = SettingsManager.Key.lastFMEnabled.name
        guard let legacy = self.defaults.object(forKey: legacyKey) as? Bool else { return [:] }
        self.defaults.set(["Last.fm": legacy], forKey: SettingsManager.Key.enabledServices.name)
        self.defaults.removeObject(forKey: legacyKey)
        return ["Last.fm": legacy]
    }
}

extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

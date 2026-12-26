import Foundation
import Observation

@MainActor
@Observable
final class SettingsManager {
    static let shared = SettingsManager()

    enum Key: String {
        case appearance, appSource, appExperience, showNowPlayingNotifications, defaultLaunchPage
        case hapticFeedbackEnabled, rememberPlaybackSettings, lastFMEnabled, enabledServices
        case scrobblePercentThreshold, scrobbleMinSeconds, mediaControlStyle, playbackAudioQuality
        case syncedLyricsEnabled, romanizationEnabled, contentLanguage, keepMiniPlayerOnTop, keepYouTubeVideoOnTop, showDynamicIsland, winampDoubleSize, winampPlaylistOpen
        case smartShuffleEnabled, smartShuffleSuggestEveryN, smartShuffleBurst, smartShuffleSuggestionsAhead
        case ambientBackdropEnabled, ambientBackdropStyle, popOutVideoOnNavigateAway, autoAdvanceShorts
        case showYouTubeControlsOnVideo, swipeToGoBackEnabled, hiddenPlayerBarControls, hiddenYouTubePlayerBarControls
        case dynamicIslandBackground, dynamicIslandTextColor, dynamicIslandCaptionSize, dynamicIslandFontStyle, dynamicIslandEqualizerSkin
        case dynamicIslandEqualizerBarCount
        case deepColorMatchEnabled, matchesHomeBackground, animatesBackground, backgroundStyle, progressiveBlurEnabled
        case useLegacyMacOS15UI, transitionStyle, crossfadeSeconds
        case collapsedSidebarSections, theme, winampVisualizerMode

        var name: String {
            self == .useLegacyMacOS15UI ? "settings.debug.\(rawValue)" : "settings.\(rawValue)"
        }
    }

    static let smartShuffleSuggestEveryNRange = 1 ... 6
    static let smartShuffleBurstRange = 1 ... 5
    static let smartShuffleSuggestionsAheadRange = 5 ... 100

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let applyLocalization: (String?) -> Void

    var appearance: AppAppearance {
        didSet {
            guard self.appearance != oldValue else { return }
            self.save(self.appearance.rawValue, .appearance)
            self.appearance.apply()
        }
    }

    var themeID: Theme.ID {
        didSet { self.save(self.themeID, .theme) }
    }

    var winamp = WinampSettings() {
        didSet {
            guard self.winamp != oldValue else { return }
            self.save(self.winamp.layout.isDoubleSize, .winampDoubleSize)
            self.save(self.winamp.layout.isPlaylistOpen, .winampPlaylistOpen)
            self.save(self.winamp.visualizerMode.rawValue, .winampVisualizerMode)
        }
    }

    var settingsTab = SettingsTab.general

    var appExperience: AppExperience {
        didSet {
            self.save(self.appExperience.rawValue, .appExperience)
            let resolved = self.appExperience.resolvedSource(for: self.appSource)
            if resolved != self.appSource {
                self.appSource = resolved
            }
        }
    }

    var appSource: AppSource {
        didSet {
            let resolved = self.appExperience.resolvedSource(for: self.appSource)
            guard resolved == self.appSource else {
                self.appSource = resolved
                return
            }
            self.save(self.appSource.rawValue, .appSource)
        }
    }

    var contentLanguage: ContentLanguage {
        didSet {
            self.save(self.contentLanguage.rawValue, .contentLanguage)
            self.applyLocalization(self.contentLanguage.languageCode)
            APICache.shared.invalidateAll()
        }
    }

    var rememberPlaybackSettings: Bool {
        didSet {
            self.save(self.rememberPlaybackSettings, .rememberPlaybackSettings)
            guard !self.rememberPlaybackSettings else { return }
            for key in ["playerShuffleEnabled", "playerShuffleMode", "playerRepeatMode"] {
                self.defaults.removeObject(forKey: key)
            }
        }
    }

    var smartShuffleSuggestEveryN: Int {
        didSet { self.saveClamped(\.smartShuffleSuggestEveryN, Self.smartShuffleSuggestEveryNRange, .smartShuffleSuggestEveryN) }
    }

    var smartShuffleBurst: Int {
        didSet { self.saveClamped(\.smartShuffleBurst, Self.smartShuffleBurstRange, .smartShuffleBurst) }
    }

    var smartShuffleSuggestionsAhead: Int {
        didSet { self.saveClamped(\.smartShuffleSuggestionsAhead, Self.smartShuffleSuggestionsAheadRange, .smartShuffleSuggestionsAhead) }
    }

    var hiddenPlayerBarControls: Set<PlayerBarControl> {
        didSet { self.save(self.hiddenPlayerBarControls.map(\.rawValue).sorted(), .hiddenPlayerBarControls) }
    }

    var hiddenYouTubePlayerBarControls: Set<YouTubePlayerBarControl> {
        didSet { self.save(self.hiddenYouTubePlayerBarControls.map(\.rawValue).sorted(), .hiddenYouTubePlayerBarControls) }
    }

    var collapsedSidebarSections: Set<SidebarSection> {
        didSet { self.save(self.collapsedSidebarSections.map(\.rawValue).sorted(), .collapsedSidebarSections) }
    }

    private var enabledServices: [String: Bool] {
        didSet { self.save(self.enabledServices, .enabledServices) }
    }

    var defaultLaunchPage: LaunchPage {
        didSet { self.save(self.defaultLaunchPage.rawValue, .defaultLaunchPage) }
    }

    var mediaControlStyle: MediaControlStyle {
        didSet { self.save(self.mediaControlStyle.rawValue, .mediaControlStyle) }
    }

    var transitionStyle: NativeTrackTransition.Style {
        didSet { self.save(self.transitionStyle.rawValue, .transitionStyle) }
    }

    var crossfadeSeconds: Int {
        didSet { self.saveClamped(\.crossfadeSeconds, NativeTrackTransition.secondsRange, .crossfadeSeconds) }
    }

    var nativeTransition: NativeTrackTransition {
        self.transitionStyle == .gapless ? .gapless : NativeTrackTransition(style: self.transitionStyle, seconds: self.crossfadeSeconds)
    }

    var playbackAudioQuality: PlaybackAudioQuality {
        didSet { self.save(self.playbackAudioQuality.rawValue, .playbackAudioQuality) }
    }

    func nativeAudioQuality(equalizerEnabled: Bool) -> PlaybackAudioQuality? {
        equalizerEnabled ? nil : self.playbackAudioQuality
    }

    var showNowPlayingNotifications: Bool {
        didSet { self.save(self.showNowPlayingNotifications, .showNowPlayingNotifications) }
    }

    var hapticFeedbackEnabled: Bool {
        didSet { self.save(self.hapticFeedbackEnabled, .hapticFeedbackEnabled) }
    }

    var scrobblePercentThreshold: Double {
        didSet { self.save(self.scrobblePercentThreshold, .scrobblePercentThreshold) }
    }

    var scrobbleMinSeconds: TimeInterval {
        didSet { self.save(self.scrobbleMinSeconds, .scrobbleMinSeconds) }
    }

    var syncedLyricsEnabled: Bool {
        didSet { self.save(self.syncedLyricsEnabled, .syncedLyricsEnabled) }
    }

    var romanizationEnabled: Bool {
        didSet { self.save(self.romanizationEnabled, .romanizationEnabled) }
    }

    var keepMiniPlayerOnTop: Bool {
        didSet { self.save(self.keepMiniPlayerOnTop, .keepMiniPlayerOnTop) }
    }

    var keepYouTubeVideoOnTop: Bool {
        didSet { self.save(self.keepYouTubeVideoOnTop, .keepYouTubeVideoOnTop) }
    }

    var showDynamicIsland: Bool {
        didSet { self.save(self.showDynamicIsland, .showDynamicIsland) }
    }

    var smartShuffleEnabled: Bool {
        didSet { self.save(self.smartShuffleEnabled, .smartShuffleEnabled) }
    }

    var popOutVideoOnNavigateAway: Bool {
        didSet { self.save(self.popOutVideoOnNavigateAway, .popOutVideoOnNavigateAway) }
    }

    var autoAdvanceShorts: Bool {
        didSet { self.save(self.autoAdvanceShorts, .autoAdvanceShorts) }
    }

    var swipeToGoBackEnabled: Bool {
        didSet { self.save(self.swipeToGoBackEnabled, .swipeToGoBackEnabled) }
    }

    var showYouTubeControlsOnVideo: Bool {
        didSet { self.save(self.showYouTubeControlsOnVideo, .showYouTubeControlsOnVideo) }
    }

    var dynamicIslandAppearance: DynamicIslandAppearance {
        didSet {
            self.save(self.dynamicIslandAppearance.background.rawValue, .dynamicIslandBackground)
            self.save(self.dynamicIslandAppearance.textColor.rawValue, .dynamicIslandTextColor)
            self.save(self.dynamicIslandAppearance.captionSize.rawValue, .dynamicIslandCaptionSize)
            self.save(self.dynamicIslandAppearance.fontStyle.rawValue, .dynamicIslandFontStyle)
            self.save(self.dynamicIslandAppearance.equalizerSkin.rawValue, .dynamicIslandEqualizerSkin)
            self.save(self.dynamicIslandAppearance.equalizerBarCount, .dynamicIslandEqualizerBarCount)
        }
    }

    var deepColorMatchEnabled: Bool {
        didSet { self.save(self.deepColorMatchEnabled, .deepColorMatchEnabled) }
    }

    var matchesHomeBackground: Bool {
        didSet { self.save(self.matchesHomeBackground, .matchesHomeBackground) }
    }

    var backgroundStyle: ColorMatchStyle {
        didSet { self.save(self.backgroundStyle.rawValue, .backgroundStyle) }
    }

    var progressiveBlurEnabled: Bool {
        didSet { self.save(self.progressiveBlurEnabled, .progressiveBlurEnabled) }
    }

    var useLegacyMacOS15UI: Bool {
        didSet { self.save(self.useLegacyMacOS15UI, .useLegacyMacOS15UI) }
    }

    convenience init(defaults: UserDefaults = .standard, applyLocalization: ((String?) -> Void)? = nil) {
        let load = SettingsLoader(defaults: defaults)
        self.init(load: load, applyLocalization: applyLocalization ?? load.applyLocalization)
        self.winamp = load.winampSettings()
        self.applyLocalization(self.contentLanguage.languageCode)
    }

    private init(load: SettingsLoader, applyLocalization: @escaping (String?) -> Void) {
        self.defaults = load.defaults
        self.applyLocalization = applyLocalization
        self.appearance = load.raw(.appearance, .system)
        self.themeID = load.value(.theme, Theme.standard.id)
        self.appExperience = load.raw(.appExperience, .both)
        self.appSource = load.source()
        self.contentLanguage = load.raw(.contentLanguage, .system)
        self.defaultLaunchPage = load.raw(.defaultLaunchPage, .home)
        self.mediaControlStyle = load.raw(.mediaControlStyle, .nextPreviousTrack)
        self.dynamicIslandAppearance = load.dynamicIslandAppearance()
        self.transitionStyle = load.raw(.transitionStyle, .gapless)
        self.crossfadeSeconds = load.clamped(.crossfadeSeconds, 5, NativeTrackTransition.secondsRange)
        self.playbackAudioQuality = load.raw(.playbackAudioQuality, .auto)
        self.showNowPlayingNotifications = load.value(.showNowPlayingNotifications, true)
        self.hapticFeedbackEnabled = load.value(.hapticFeedbackEnabled, true)
        self.rememberPlaybackSettings = load.value(.rememberPlaybackSettings, false)
        self.scrobblePercentThreshold = load.value(.scrobblePercentThreshold, 0.5)
        self.scrobbleMinSeconds = load.value(.scrobbleMinSeconds, 240)
        self.syncedLyricsEnabled = load.value(.syncedLyricsEnabled, true)
        self.romanizationEnabled = load.value(.romanizationEnabled, true)
        self.keepMiniPlayerOnTop = load.value(.keepMiniPlayerOnTop, false)
        self.keepYouTubeVideoOnTop = load.value(.keepYouTubeVideoOnTop, false)
        self.showDynamicIsland = load.value(.showDynamicIsland, true)
        self.smartShuffleEnabled = load.value(.smartShuffleEnabled, true)
        self.smartShuffleSuggestEveryN = load.clamped(.smartShuffleSuggestEveryN, 3, Self.smartShuffleSuggestEveryNRange)
        self.smartShuffleBurst = load.clamped(.smartShuffleBurst, 1, Self.smartShuffleBurstRange)
        self.smartShuffleSuggestionsAhead = load.clamped(.smartShuffleSuggestionsAhead, 20, Self.smartShuffleSuggestionsAheadRange)
        self.popOutVideoOnNavigateAway = load.value(.popOutVideoOnNavigateAway, true)
        self.autoAdvanceShorts = load.value(.autoAdvanceShorts, true)
        self.showYouTubeControlsOnVideo = load.value(.showYouTubeControlsOnVideo, false)
        self.swipeToGoBackEnabled = load.value(.swipeToGoBackEnabled, true)
        self.hiddenPlayerBarControls = load.set(.hiddenPlayerBarControls)
        self.hiddenYouTubePlayerBarControls = load.set(.hiddenYouTubePlayerBarControls)
        self.collapsedSidebarSections = load.set(.collapsedSidebarSections)
        self.enabledServices = load.enabledServices()
        self.backgroundStyle = load.backgroundStyle()
        self.deepColorMatchEnabled = load.value(.deepColorMatchEnabled, false)
        self.matchesHomeBackground = load.value(.matchesHomeBackground, false)
        self.progressiveBlurEnabled = load.value(.progressiveBlurEnabled, false)
        self.useLegacyMacOS15UI = load.debugFlag(.useLegacyMacOS15UI)
    }

    func isServiceEnabled(_ serviceName: String) -> Bool {
        self.enabledServices[serviceName] ?? false
    }

    func setServiceEnabled(_ serviceName: String, _ enabled: Bool) {
        self.enabledServices[serviceName] = enabled
    }

    private func save(_ value: some Any, _ key: Key) {
        self.defaults.set(value, forKey: key.name)
    }

    private func saveClamped(_ keyPath: ReferenceWritableKeyPath<SettingsManager, Int>, _ range: ClosedRange<Int>, _ key: Key) {
        let clamped = self[keyPath: keyPath].clamped(to: range)
        if clamped != self[keyPath: keyPath] {
            self[keyPath: keyPath] = clamped
        }
        self.save(clamped, key)
    }
}

extension SettingsManager {
    var lastFMEnabled: Bool {
        get { self.isServiceEnabled("Last.fm") }
        set { self.setServiceEnabled("Last.fm", newValue) }
    }

    var launchNavigationItem: NavigationItem {
        self.defaultLaunchPage.navigationItem
    }
}

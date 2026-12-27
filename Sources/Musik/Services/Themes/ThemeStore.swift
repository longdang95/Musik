import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
final class ThemeStore {
    enum Preview {
        case ready(CGImage?)
        case unusable
    }

    static let shared = ThemeStore(settings: .shared)

    let themes: [Theme]
    private(set) var active: ActiveSkin?
    private(set) var previews: [Theme.ID: Preview] = [:]
    @ObservationIgnored let settings: SettingsManager
    @ObservationIgnored private var classicSkin: WinampSkin?
    @ObservationIgnored private var requestedID: Theme.ID?

    init(settings: SettingsManager, skins: [Theme] = Theme.builtInSkins) {
        self.settings = settings
        self.themes = [.standard] + skins
        self.activateSavedTheme()
    }

    var selected: Theme {
        self.active?.theme ?? .standard
    }

    var activeSkin: WinampSkin? {
        self.active?.skin
    }

    var winampLayout: WinampLayout {
        get { self.settings.winamp.layout }
        set { self.settings.winamp.layout = newValue }
    }

    var mainWindowShowsLyrics: Bool {
        get { self.settings.winamp.mainWindowShowsLyrics }
        set { self.settings.winamp.mainWindowShowsLyrics = newValue }
    }

    var winampVisualizerMode: WinampVisualizerMode {
        get { self.settings.winamp.visualizerMode }
        set { self.settings.winamp.visualizerMode = newValue }
    }

    func isUsable(_ theme: Theme) -> Bool {
        if case .unusable = self.previews[theme.id] { false } else { true }
    }

    func select(_ theme: Theme) async {
        self.requestedID = theme.id
        let skin = await self.skin(for: theme)
        guard self.requestedID == theme.id, skin != nil || theme == .standard else { return }
        self.active = skin.map { ActiveSkin(theme: theme, skin: $0) }
        self.settings.themeID = theme.id
    }

    func skin(for theme: Theme) async -> WinampSkin? {
        guard theme.skinURL != nil else { return nil }
        if let active, active.theme == theme {
            return active.skin
        }
        if theme.id == Theme.winampClassicID, let classicSkin {
            return classicSkin
        }
        let fallback = await self.fallback(for: theme)
        let result = await Task.detached(priority: .userInitiated) { Result { try WinampSkin(theme, fallback: fallback) } }.value
        return self.record(result, of: theme)
    }

    func loadPreviews() async {
        for theme in self.themes where self.previews[theme.id] == nil && !Task.isCancelled {
            _ = await self.skin(for: theme)
        }
    }

    private func activateSavedTheme() {
        guard let theme = self.themes.first(where: { $0.id == self.settings.themeID }), theme.skinURL != nil else { return }
        if theme.id != Theme.winampClassicID, let classic = self.classicTheme {
            _ = self.record(Result { try WinampSkin(classic, fallback: nil) }, of: classic)
        }
        let skin = self.record(Result { try WinampSkin(theme, fallback: self.classicSkin) }, of: theme)
        self.active = skin.map { ActiveSkin(theme: theme, skin: $0) }
    }

    private var classicTheme: Theme? {
        self.themes.first { $0.id == Theme.winampClassicID }
    }

    private func fallback(for theme: Theme) async -> WinampSkin? {
        guard theme.id != Theme.winampClassicID, let classic = self.classicTheme else { return nil }
        return await self.skin(for: classic)
    }

    private func record(_ result: Result<WinampSkin, any Error>, of theme: Theme) -> WinampSkin? {
        switch result {
        case let .success(skin):
            self.previews[theme.id] = .ready(skin.preview)
            if theme.id == Theme.winampClassicID {
                self.classicSkin = skin
            }
            return skin
        case let .failure(error):
            DiagnosticsLogger.app.error("Skin \(theme.id, privacy: .public) can't be used: \(String(describing: error), privacy: .public)")
            self.previews[theme.id] = .unusable
            return nil
        }
    }
}

private extension WinampSkin {
    init(_ theme: Theme, fallback: WinampSkin?) throws {
        guard let url = theme.skinURL else { throw SkinError.unreadableArchive }
        try self.init(archive: SkinArchive(contentsOf: url), fallback: fallback)
    }
}

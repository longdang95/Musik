import Foundation
import Observation

@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore(settings: .shared, library: .standard)

    private(set) var themes: [Theme]
    @ObservationIgnored private let settings: SettingsManager
    @ObservationIgnored private let library: SkinLibrary
    @ObservationIgnored private var skins: [Theme.ID: Result<WinampSkin, any Error>] = [:]

    init(settings: SettingsManager, skins: [Theme] = Theme.builtInSkins, library: SkinLibrary = .temporary) {
        self.settings = settings
        self.library = library
        self.themes = [.standard] + skins + library.themes()
    }

    var selected: Theme {
        get { self.themes.first { $0.id == self.settings.themeID && self.skin(for: $0) != nil } ?? .standard }
        set { self.settings.themeID = newValue.id }
    }

    var winampLayout: WinampLayout {
        get { self.settings.winamp.layout }
        set { self.settings.winamp.layout = newValue }
    }

    var winampVisualizerMode: WinampVisualizerMode {
        get { self.settings.winamp.visualizerMode }
        set { self.settings.winamp.visualizerMode = newValue }
    }

    var activeSkin: WinampSkin? {
        self.skin(for: self.selected)
    }

    func skin(for theme: Theme) -> WinampSkin? {
        guard let url = theme.skinURL else { return nil }
        if let known = self.skins[theme.id] {
            return try? known.get()
        }
        let result = Result { try WinampSkin(archive: SkinArchive(contentsOf: url), fallback: self.fallback(for: theme)) }
        if case let .failure(error) = result {
            DiagnosticsLogger.app.error("Skin \(theme.id, privacy: .public) can't be used: \(String(describing: error), privacy: .public)")
        }
        self.skins[theme.id] = result
        return try? result.get()
    }

    @discardableResult
    func add(_ url: URL) async throws -> Theme {
        let (data, archive) = try await Task.detached {
            let data = try SkinArchive.read(url)
            return try (data, SkinArchive(data: data))
        }.value
        let skin = try WinampSkin(archive: archive, fallback: self.fallback(for: nil))
        let theme = try self.library.add(data, title: url.deletingPathExtension().lastPathComponent)
        self.skins[theme.id] = .success(skin)
        self.reloadAddedThemes()
        return theme
    }

    func remove(_ theme: Theme) throws {
        guard theme.isAdded else { return }
        try self.library.remove(theme)
        if self.settings.themeID == theme.id {
            self.selected = .standard
        }
        self.skins[theme.id] = nil
        self.reloadAddedThemes()
    }

    private func reloadAddedThemes() {
        self.themes = self.themes.filter { !$0.isAdded } + self.library.themes()
    }

    private func fallback(for theme: Theme?) -> WinampSkin? {
        guard theme?.id != Theme.winampClassicID else { return nil }
        return self.themes.first { $0.id == Theme.winampClassicID }.flatMap(self.skin(for:))
    }
}

import Foundation
import Observation

@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore(settings: .shared)

    private(set) var themes: [Theme]
    @ObservationIgnored private let settings: SettingsManager
    @ObservationIgnored private var skins: [Theme.ID: Result<WinampSkin, any Error>] = [:]

    init(settings: SettingsManager, skins: [Theme] = Theme.builtInSkins) {
        self.settings = settings
        self.themes = [.standard] + skins
    }

    var selected: Theme {
        get { self.themes.first { $0.id == self.settings.themeID && self.skin(for: $0) != nil } ?? .standard }
        set { self.settings.themeID = newValue.id }
    }

    var activeSkin: WinampSkin? {
        self.skin(for: self.selected)
    }

    func skin(for theme: Theme) -> WinampSkin? {
        guard let url = theme.skinURL else { return nil }
        if let known = self.skins[theme.id] {
            return try? known.get()
        }
        let classic = theme.id == Theme.winampClassicID ? nil : self.themes.first { $0.id == Theme.winampClassicID }
        let fallback = classic.flatMap(self.skin(for:))
        let result = Result { try WinampSkin(archive: SkinArchive(data: Data(contentsOf: url)), fallback: fallback) }
        if case let .failure(error) = result {
            DiagnosticsLogger.app.error("Skin \(theme.id, privacy: .public) can't be used: \(String(describing: error), privacy: .public)")
        }
        self.skins[theme.id] = result
        return try? result.get()
    }
}

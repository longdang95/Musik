import CoreGraphics

enum TextSize: String, CaseIterable, Identifiable, Sendable {
    case small, standard, large, extraLarge, largest

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .small: String(localized: "Small")
        case .standard: String(localized: "Standard")
        case .large: String(localized: "Large")
        case .extraLarge: String(localized: "Extra Large")
        case .largest: String(localized: "Largest")
        }
    }

    var factor: CGFloat {
        switch self {
        case .small: 0.85
        case .standard: 1
        case .large: 1.15
        case .extraLarge: 1.3
        case .largest: 1.5
        }
    }
}

struct TextSizes: Equatable, Sendable {
    var songLists = TextSize.standard
    var searchResults = TextSize.standard
    var sidebar = TextSize.standard
    var queueAndLyrics = TextSize.standard
}

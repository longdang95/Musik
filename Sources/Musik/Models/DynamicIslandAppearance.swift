import CoreGraphics

struct DynamicIslandAppearance: Equatable, Sendable {
    var background = DynamicIslandBackground.black
    var textColor = DynamicIslandTextColor.white
    var captionSize = DynamicIslandCaptionSize.standard
    var fontStyle = DynamicIslandFontStyle.standard
    var equalizerSkin = DynamicIslandEqualizerSkin.classicBars
    var equalizerBarCount = DynamicIslandEqualizerStyle.barCounts.lowerBound

    var equalizerStyle: DynamicIslandEqualizerStyle {
        DynamicIslandEqualizerStyle(skin: self.equalizerSkin, barCount: self.equalizerBarCount)
    }
}

enum DynamicIslandBackground: String, CaseIterable, Identifiable, Sendable {
    case black, graphite, midnightBlue, deepPurple, forest, wine

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .black: String(localized: "Black")
        case .graphite: String(localized: "Graphite")
        case .midnightBlue: String(localized: "Midnight Blue")
        case .deepPurple: String(localized: "Deep Purple")
        case .forest: String(localized: "Forest")
        case .wine: String(localized: "Wine")
        }
    }
}

enum DynamicIslandTextColor: String, CaseIterable, Identifiable, Sendable {
    case white, warm, mint, pink, sky

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .white: String(localized: "White")
        case .warm: String(localized: "Warm")
        case .mint: String(localized: "Mint")
        case .pink: String(localized: "Pink")
        case .sky: String(localized: "Sky")
        }
    }
}

enum DynamicIslandCaptionSize: String, CaseIterable, Identifiable, Sendable {
    case small, standard, large, extraLarge

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .standard: String(localized: "Default")
        case .small: String(localized: "Small")
        case .large: String(localized: "Large")
        case .extraLarge: String(localized: "Extra Large")
        }
    }

    var pointSize: CGFloat {
        switch self {
        case .standard: 11
        case .small: 10
        case .large: 13
        case .extraLarge: 14
        }
    }
}

enum DynamicIslandFontStyle: String, CaseIterable, Identifiable, Sendable {
    case standard, rounded, serif, monospaced

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .standard: String(localized: "System")
        case .rounded: String(localized: "Rounded")
        case .serif: String(localized: "Serif")
        case .monospaced: String(localized: "Monospaced")
        }
    }
}

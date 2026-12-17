import Foundation

enum EqualizerSkin: String, CaseIterable, Identifiable, Sendable {
    case modern, midnightNeon, silverReceiver, walnutConsole, tubeAmp, ledDeck, vfdBlue, studioRack, paper, synthwave

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .modern: String(localized: "Modern")
        case .midnightNeon: String(localized: "Midnight Neon")
        case .silverReceiver: String(localized: "Silver Receiver ’74")
        case .walnutConsole: String(localized: "Walnut Console")
        case .tubeAmp: String(localized: "Tube Amp")
        case .ledDeck: String(localized: "LED Deck ’86")
        case .vfdBlue: String(localized: "VFD Blue")
        case .studioRack: String(localized: "Studio Rack")
        case .paper: String(localized: "Paper")
        case .synthwave: String(localized: "Synthwave")
        }
    }

    var isVintage: Bool {
        switch self {
        case .silverReceiver, .walnutConsole, .tubeAmp, .ledDeck, .vfdBlue: true
        case .modern, .midnightNeon, .studioRack, .paper, .synthwave: false
        }
    }
}

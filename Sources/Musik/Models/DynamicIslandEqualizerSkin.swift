import Foundation

enum DynamicIslandEqualizerSkin: String, CaseIterable, Identifiable, Sendable {
    case classicBars, spectrum, mirror, wave, dots, pulseRing, ledSegments, vuNeedle, tubeGlow, oscilloscope

    var id: String {
        self.rawValue
    }

    var displayName: String {
        switch self {
        case .classicBars: String(localized: "Classic Bars")
        case .spectrum: String(localized: "Spectrum")
        case .mirror: String(localized: "Mirror")
        case .wave: String(localized: "Wave")
        case .dots: String(localized: "Dots")
        case .pulseRing: String(localized: "Pulse Ring")
        case .ledSegments: String(localized: "LED Segments ’80s")
        case .vuNeedle: String(localized: "VU Needle")
        case .tubeGlow: String(localized: "Tube Glow")
        case .oscilloscope: String(localized: "Oscilloscope")
        }
    }

    var hasBars: Bool {
        switch self {
        case .classicBars, .spectrum, .mirror, .dots, .ledSegments, .tubeGlow: true
        case .wave, .pulseRing, .vuNeedle, .oscilloscope: false
        }
    }

    var isVintage: Bool {
        switch self {
        case .ledSegments, .vuNeedle, .tubeGlow, .oscilloscope: true
        case .classicBars, .spectrum, .mirror, .wave, .dots, .pulseRing: false
        }
    }
}

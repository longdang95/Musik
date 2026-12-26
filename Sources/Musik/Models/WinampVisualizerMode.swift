enum WinampVisualizerMode: String, CaseIterable {
    case spectrum, oscilloscope, off

    var next: WinampVisualizerMode {
        switch self {
        case .spectrum: .oscilloscope
        case .oscilloscope: .off
        case .off: .spectrum
        }
    }

    var displayName: String {
        switch self {
        case .spectrum: String(localized: "Spectrum")
        case .oscilloscope: String(localized: "Oscilloscope")
        case .off: String(localized: "Off")
        }
    }
}

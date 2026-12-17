import SwiftUI

struct EqualizerSkinStyle {
    struct Panel {
        var faceplate: [Color]
        var cheeks: Color?
        var bezel: Color
        var label: Color
        var fontDesign: Font.Design = .default
    }

    struct Fader {
        enum CapShape {
            case pill, block, knob
        }

        var track: Color
        var cap: [Color]
        var capMark: Color
        var capShape: CapShape

        var capSize: CGSize {
            switch self.capShape {
            case .pill: CGSize(width: 24, height: 11)
            case .block: CGSize(width: 26, height: 14)
            case .knob: CGSize(width: 20, height: 20)
            }
        }
    }

    struct Display {
        enum Meter {
            case curve, segments
        }

        var accent: Color
        var unlit: Color = .clear
        var glow: CGFloat = 0
        var meter: Meter = .curve
        var grid: Color?
    }

    var panel: Panel
    var fader: Fader
    var display: Display

    init?(_ skin: EqualizerSkin) {
        switch skin {
        case .modern: return nil
        case .midnightNeon: self = .midnightNeon
        case .silverReceiver: self = .silverReceiver
        case .walnutConsole: self = .walnutConsole
        case .tubeAmp: self = .tubeAmp
        case .ledDeck: self = .ledDeck
        case .vfdBlue: self = .vfdBlue
        case .studioRack: self = .studioRack
        case .paper: self = .paper
        case .synthwave: self = .synthwave
        }
    }

    private init(panel: Panel, fader: Fader, display: Display) {
        self.panel = panel
        self.fader = fader
        self.display = display
    }
}

private extension EqualizerSkinStyle {
    static let midnightNeon = Self(
        panel: Panel(faceplate: [Color(hex: 0x0B0F1A), Color(hex: 0x111827)], bezel: Color(hex: 0x22D3EE, opacity: 0.4), label: Color(hex: 0x67E8F9), fontDesign: .rounded),
        fader: Fader(track: Color(hex: 0x1F2937), cap: [Color(hex: 0x22D3EE), Color(hex: 0x0891B2)], capMark: .white, capShape: .pill),
        display: Display(accent: Color(hex: 0x22D3EE), glow: 8, grid: Color(hex: 0x22D3EE, opacity: 0.08))
    )

    static let silverReceiver = Self(
        panel: Panel(faceplate: [Color(hex: 0xE5E7EB), Color(hex: 0xB8BCC2)], bezel: Color(hex: 0x6B7280), label: Color(hex: 0x1F2937)),
        fader: Fader(track: Color(hex: 0x1F2937), cap: [Color(hex: 0x2B2B2B), Color(hex: 0x0A0A0A)], capMark: Color(hex: 0xF5F5F5), capShape: .block),
        display: Display(accent: Color(hex: 0xF59E0B), glow: 3, grid: Color(hex: 0x000000, opacity: 0.06))
    )

    static let walnutConsole = Self(
        panel: Panel(faceplate: [Color(hex: 0xF3E9D2), Color(hex: 0xE4D5B0)], cheeks: Color(hex: 0x5B3A1E), bezel: Color(hex: 0x8B6B3D), label: Color(hex: 0x3B2A1A), fontDesign: .serif),
        fader: Fader(track: Color(hex: 0x3B2A1A), cap: [Color(hex: 0xD4AF37), Color(hex: 0x9C7A2B)], capMark: Color(hex: 0x3B2A1A), capShape: .knob),
        display: Display(accent: Color(hex: 0xB45309))
    )

    static let tubeAmp = Self(
        panel: Panel(faceplate: [Color(hex: 0x1C1410), Color(hex: 0x0E0A08)], bezel: Color(hex: 0x7C2D12), label: Color(hex: 0xFDBA74), fontDesign: .serif),
        fader: Fader(track: Color(hex: 0x2A1D16), cap: [Color(hex: 0xF5E6C8), Color(hex: 0xC9B48A)], capMark: Color(hex: 0x7C2D12), capShape: .knob),
        display: Display(accent: Color(hex: 0xFB923C), glow: 10)
    )

    static let ledDeck = Self(
        panel: Panel(faceplate: [Color(hex: 0x111111), Color(hex: 0x050505)], bezel: Color(hex: 0x3F3F46), label: Color(hex: 0x86EFAC), fontDesign: .monospaced),
        fader: Fader(track: Color(hex: 0x18181B), cap: [Color(hex: 0xA1A1AA), Color(hex: 0x52525B)], capMark: Color(hex: 0x111111), capShape: .block),
        display: Display(accent: Color(hex: 0x22C55E), unlit: Color(hex: 0x14532D, opacity: 0.35), glow: 4, meter: .segments)
    )

    static let vfdBlue = Self(
        panel: Panel(faceplate: [Color(hex: 0x06121A), Color(hex: 0x020A0F)], bezel: Color(hex: 0x164E63), label: Color(hex: 0x5EEAD4), fontDesign: .monospaced),
        fader: Fader(track: Color(hex: 0x0C2A36), cap: [Color(hex: 0x94A3B8), Color(hex: 0x475569)], capMark: Color(hex: 0x020A0F), capShape: .block),
        display: Display(accent: Color(hex: 0x5EEAD4), unlit: Color(hex: 0x134E4A, opacity: 0.4), glow: 6, meter: .segments)
    )

    static let studioRack = Self(
        panel: Panel(faceplate: [Color(hex: 0x3F3F46), Color(hex: 0x27272A)], bezel: Color(hex: 0x18181B), label: Color(hex: 0xE4E4E7)),
        fader: Fader(track: Color(hex: 0x09090B), cap: [Color(hex: 0xFAFAFA), Color(hex: 0xD4D4D8)], capMark: Color(hex: 0xDC2626), capShape: .block),
        display: Display(accent: Color(hex: 0xEF4444), glow: 2, grid: Color(hex: 0xFFFFFF, opacity: 0.05))
    )

    static let paper = Self(
        panel: Panel(faceplate: [Color(hex: 0xFBFAF7), Color(hex: 0xF3F1EA)], bezel: Color(hex: 0xD6D3CB), label: Color(hex: 0x44403C), fontDesign: .serif),
        fader: Fader(track: Color(hex: 0xA8A29E), cap: [Color(hex: 0xFFFFFF), Color(hex: 0xF5F5F4)], capMark: Color(hex: 0x1C1917), capShape: .pill),
        display: Display(accent: Color(hex: 0x1C1917), grid: Color(hex: 0x1C1917, opacity: 0.06))
    )

    static let synthwave = Self(
        panel: Panel(faceplate: [Color(hex: 0x2E1065), Color(hex: 0x0F0524)], bezel: Color(hex: 0xF472B6, opacity: 0.5), label: Color(hex: 0xF9A8D4), fontDesign: .rounded),
        fader: Fader(track: Color(hex: 0x3B0764), cap: [Color(hex: 0xF472B6), Color(hex: 0xA21CAF)], capMark: .white, capShape: .pill),
        display: Display(accent: Color(hex: 0xF472B6), glow: 10, grid: Color(hex: 0x22D3EE, opacity: 0.18))
    )
}

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

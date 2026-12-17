import AppKit
import SwiftUI

extension DynamicIslandBackground {
    var color: Color {
        switch self {
        case .black: .black
        case .graphite: Color(red: 0.16, green: 0.16, blue: 0.18)
        case .midnightBlue: Color(red: 0.06, green: 0.11, blue: 0.24)
        case .deepPurple: Color(red: 0.16, green: 0.07, blue: 0.27)
        case .forest: Color(red: 0.06, green: 0.16, blue: 0.11)
        case .wine: Color(red: 0.23, green: 0.06, blue: 0.11)
        }
    }
}

extension DynamicIslandTextColor {
    var color: Color {
        switch self {
        case .white: .white
        case .warm: Color(red: 1, green: 0.89, blue: 0.71)
        case .mint: Color(red: 0.65, green: 0.95, blue: 0.82)
        case .pink: Color(red: 0.98, green: 0.81, blue: 0.91)
        case .sky: Color(red: 0.73, green: 0.90, blue: 0.99)
        }
    }
}

extension DynamicIslandFontStyle {
    var design: Font.Design {
        switch self {
        case .standard: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }

    var systemDesign: NSFontDescriptor.SystemDesign {
        switch self {
        case .standard: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }
}

extension DynamicIslandAppearance {
    var captionFont: NSFont {
        DynamicIslandLayout.captionFont(size: self.captionSize.pointSize, design: self.fontStyle.systemDesign)
    }

    func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: self.fontStyle.design)
    }
}

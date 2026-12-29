import AppKit

struct WinampTextMetrics: Equatable {
    private static let standardPoints: CGFloat = 9
    static let standard = WinampTextMetrics(.standard)

    let size: TextSize

    init(_ size: TextSize) {
        self.size = size
    }

    var usesSkinFont: Bool {
        self.size == .standard
    }

    var rowHeight: CGFloat {
        self.scaled(13)
    }

    var lyricsRowHeight: CGFloat {
        self.scaled(11)
    }

    var lineGap: CGFloat {
        self.scaled(4)
    }

    func font(scale: CGFloat) -> NSFont {
        self.usesSkinFont
            ? .systemFont(ofSize: 3 + 6 * scale, weight: .medium)
            : .monospacedDigitSystemFont(ofSize: self.points * scale, weight: .medium)
    }

    func width(of text: String) -> CGFloat {
        guard !self.usesSkinFont else { return CGFloat(text.count) * WinampSkinFont.letterWidth }
        return NSAttributedString(string: text, attributes: [.font: self.font(scale: 1)]).size().width.rounded(.up)
    }

    private var points: CGFloat {
        switch self.size {
        case .small: 8
        case .standard: Self.standardPoints
        case .large: 12
        case .extraLarge: 14
        case .largest: 17
        }
    }

    private func scaled(_ length: CGFloat) -> CGFloat {
        self.usesSkinFont ? length : (length * self.points / Self.standardPoints).rounded(.up)
    }
}

import AppKit

struct WinampTextMetrics: Equatable {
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
            : .monospacedDigitSystemFont(ofSize: self.size.winampPoints * scale, weight: .medium)
    }

    func width(of text: String) -> CGFloat {
        guard !self.usesSkinFont else { return CGFloat(text.count) * WinampSkinFont.letterWidth }
        return NSAttributedString(string: text, attributes: [.font: self.font(scale: 1)]).size().width.rounded(.up)
    }

    func cut(_ text: String, to width: CGFloat) -> String {
        guard !self.usesSkinFont, self.width(of: text) > width else { return text }
        let typesetter = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: self.font(scale: 1)]))
        let length = CTTypesetterSuggestClusterBreak(typesetter, 0, max(0, width - self.width(of: "…")))
        return (text as NSString).substring(to: length).trimmingCharacters(in: .whitespaces) + "…"
    }

    private func scaled(_ length: CGFloat) -> CGFloat {
        self.usesSkinFont ? length : (length * self.size.winampPoints / TextSize.standard.winampPoints).rounded(.up)
    }
}

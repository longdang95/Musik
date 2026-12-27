import AppKit

enum WinampLyricsContent: Equatable {
    case message(String)
    case plain(Lyrics)
    case synced(SyncedLyrics)

    var lines: [String] {
        switch self {
        case let .message(text): [text]
        case let .synced(lyrics): lyrics.lines.map { $0.text.isEmpty ? "♪" : $0.text }
        case let .plain(lyrics):
            [lyrics.text, lyrics.source].compactMap(\.self).joined(separator: "\n\n")
                .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        }
    }
}

struct WinampLyricsLayout {
    struct Source: Equatable {
        let content: WinampLyricsContent
        let font: WinampSkinFont?
        let scale: CGFloat
        let isRomanized: Bool
    }

    struct Line: Identifiable {
        let id: Int
        let text: String
        let top: CGFloat
        let rows: [Row]

        var height: CGFloat {
            CGFloat(max(self.rows.count, 1)) * WinampLyricsLayout.rowHeight + WinampLyricsLayout.lineGap
        }

        var bottom: CGFloat {
            self.top + self.height
        }
    }

    struct Row: Identifiable {
        private static let romanizedFade = 0.35

        let id: Int
        let text: String
        let width: CGFloat
        let font: WinampSkinFont?
        let isRomanized: Bool

        func lettering(color: SkinColor, background: SkinColor) -> WinampLettering {
            let color = self.isRomanized ? color.mixed(with: background, by: Self.romanizedFade) : color
            return WinampLettering(text: self.text, font: self.font.map { .skin($0, tint: color) } ?? .system(color))
        }
    }

    static let rowHeight: CGFloat = 11
    static let lineGap: CGFloat = 4
    static let width: CGFloat = 235

    let source: Source
    let lines: [Line]

    var height: CGFloat {
        self.lines.last?.bottom ?? 0
    }

    private struct Piece {
        let text: String
        let width: CGFloat
    }

    @MainActor
    init(_ source: Source) {
        self.source = source
        let texts = source.content.lines
        let font = source.font.flatMap { font in texts.allSatisfy { $0 == "♪" || font.canDraw($0) } ? font : nil }
        var top: CGFloat = 0
        self.lines = texts.enumerated().map { index, text in
            let font = font.flatMap { $0.canDraw(text) ? $0 : nil }
            let pieces = font == nil ? Self.wrap(text, scale: source.scale) : Self.wrap(text)
            let romanized = source.romanized(text).map { Self.wrap($0, scale: source.scale) } ?? []
            let rows = (pieces + romanized).enumerated().map { row, piece in
                Row(id: row, text: piece.text, width: piece.width, font: font, isRomanized: row >= pieces.count)
            }
            let line = Line(id: index, text: text, top: top, rows: rows)
            top = line.bottom
            return line
        }
    }

    private static func wrap(_ text: String) -> [Piece] {
        let columns = Int(self.width / WinampSkinFont.letterWidth)
        var rows: [String] = []
        for word in text.uppercased().split(whereSeparator: \.isWhitespace) {
            if let row = rows.last, row.count + 1 + word.count <= columns {
                rows[rows.count - 1] = "\(row) \(word)"
            } else {
                rows += stride(from: 0, to: word.count, by: columns).map { String(word.dropFirst($0).prefix(columns)) }
            }
        }
        return rows.map { Piece(text: $0, width: CGFloat($0.count) * WinampSkinFont.letterWidth) }
    }

    private static func wrap(_ text: String, scale: CGFloat) -> [Piece] {
        let string = NSAttributedString(string: text, attributes: [.font: WinampLettering.systemFont(scale: scale)])
        let typesetter = CTTypesetterCreateWithAttributedString(string)
        var rows: [Piece] = []
        var start = 0
        while start < string.length {
            let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, Double(self.width * scale)))
            let row = string.attributedSubstring(from: NSRange(location: start, length: count))
            let trimmed = row.string.trimmingCharacters(in: .whitespacesAndNewlines)
            start += count
            guard !trimmed.isEmpty else { continue }
            let size = NSAttributedString(string: trimmed, attributes: row.attributes(at: 0, effectiveRange: nil)).size()
            rows.append(Piece(text: trimmed, width: size.width.rounded(.up) / scale))
        }
        return rows
    }
}

@MainActor
private extension WinampLyricsLayout.Source {
    func romanized(_ line: String) -> String? {
        guard self.isRomanized, case .synced = self.content else { return nil }
        return Romanizer.romanize(line)
    }
}

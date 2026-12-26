import Foundation

struct SongCounts: Equatable {
    let views: String?
    let likes: String?
    let comments: String?

    init(_ data: WatchNextData, languageCode: String) {
        let format = IntegerFormatStyle<Int>(locale: Locale(identifier: languageCode)).notation(.compactName).rounded(rule: .down)
        self.views = data.viewCountText.flatMap(Self.number)?.formatted(format)
        self.likes = data.likeCountText.flatMap(Self.counted)
        self.comments = data.commentCountText.flatMap(Self.counted)
    }

    private static func counted(_ text: String) -> String? {
        self.number(in: text) == nil ? nil : text
    }

    private static func number(in text: String) -> Int? {
        let digits = text.unicodeScalars.filter(CharacterSet.decimalDigits.contains).compactMap(\.properties.numericValue)
        guard (1 ... 18).contains(digits.count) else { return nil }
        return digits.reduce(0) { $0 * 10 + Int($1) }
    }
}

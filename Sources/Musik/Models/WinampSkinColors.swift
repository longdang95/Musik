import Foundation

extension WinampSkin {
    struct PlaylistColors: Hashable {
        private(set) var text = SkinColor(0x00FF00)
        private(set) var currentText = SkinColor(0xFFFFFF)
        private(set) var background = SkinColor(0x000000)
        private(set) var selectedBackground = SkinColor(0x0000C6)

        init(file: Data?) {
            for line in WinampSkin.lines(of: file) {
                let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard parts.count == 2 else { continue }
                let digits = parts[1].drop { $0 == "#" }.prefix(while: \.isHexDigit)
                guard let color = SkinColor(hex: String(digits)) else { continue }
                switch parts[0].lowercased() {
                case "normal": self.text = color
                case "current": self.currentText = color
                case "normalbg": self.background = color
                case "selectedbg": self.selectedBackground = color
                default: continue
                }
            }
        }
    }

    private static let defaultVisualizerColors = [
        0x000000, 0x182129, 0xEF3110, 0xCE2910, 0xD65A00, 0xD66600, 0xD67300, 0xC67B08,
        0xDEA518, 0xD6B521, 0xBDDE29, 0x94DE21, 0x29CE10, 0x32BE10, 0x39B510, 0x319C08,
        0x299400, 0x188408, 0xFFFFFF, 0xD6D6DE, 0xB5BDBD, 0xA0AAAF, 0x949CA5, 0x969696,
    ].map(SkinColor.init)

    static func visualizerColors(file: Data?) -> [SkinColor] {
        let lines = self.lines(of: file)
            .map { $0.prefix(upTo: $0.range(of: "//")?.lowerBound ?? $0.endIndex) }
            .filter { !$0.allSatisfy(\.isWhitespace) }
        return self.defaultVisualizerColors.enumerated().map { index, standard in
            guard index < lines.count else { return standard }
            let parts = lines[index].split { $0 == "," || $0.isWhitespace }.prefix(3).compactMap { UInt8($0) }
            return parts.count == 3 ? SkinColor(red: parts[0], green: parts[1], blue: parts[2]) : standard
        }
    }

    private static func lines(of file: Data?) -> [Substring] {
        guard let file, let text = String(data: file, encoding: .utf8) ?? String(data: file, encoding: .isoLatin1) else { return [] }
        return text.split(whereSeparator: \.isNewline)
    }
}

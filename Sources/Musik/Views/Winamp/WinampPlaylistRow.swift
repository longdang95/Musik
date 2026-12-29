import Foundation

struct WinampPlaylistRow: Identifiable, Equatable {
    private static let maximumLength = 300

    let id: QueueEntry.ID
    let index: Int
    let title: String
    let duration: String
    let isCurrent: Bool
    let isSelected: Bool

    init(_ entry: QueueEntry, index: Int, isTitleFirst: Bool, isCurrent: Bool, isSelected: Bool) {
        self.id = entry.id
        self.index = index
        self.title = Self.title(of: entry.song, isTitleFirst: isTitleFirst)
        self.duration = entry.song.duration?.playbackClock ?? ""
        self.isCurrent = isCurrent
        self.isSelected = isSelected
    }

    var number: String {
        "\(self.index + 1)."
    }

    private static func title(of song: Song, isTitleFirst: Bool) -> String {
        let names = (isTitleFirst ? [song.title, song.artistsDisplay] : [song.artistsDisplay, song.title])
            .map { String($0.unicodeScalars.prefix(self.maximumLength)).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return String(localized: "Unknown") }
        return String(names.joined(separator: " - ").unicodeScalars.prefix(self.maximumLength))
    }
}

import CoreGraphics
import Foundation

struct SongTableColumns: Hashable {
    enum Column: Hashable {
        case number
        case title
        case artist
        case album
        case time
    }

    static let padding: CGFloat = 6
    private static let timeWidth: CGFloat = 40
    private static let resizedTimeWidth: CGFloat = 44
    private static let digitWidth: CGFloat = 8

    let columns: [Column]
    private let numberWidth: CGFloat

    init(_ songs: some Collection<Song>, rowCount: Int? = nil, omitting omitted: Set<Column> = [], fallbackArtist: String? = nil) {
        let hasArtist = fallbackArtist != nil || songs.contains { !$0.artistsDisplay.isEmpty }
        let hasAlbum = songs.contains { $0.album?.title.isEmpty == false }
        let available: [(column: Column, hasData: Bool)] = [
            (.number, true), (.title, true), (.artist, hasArtist), (.album, hasAlbum), (.time, songs.contains { $0.duration != nil }),
        ]
        self.columns = available.filter { $0.hasData && !omitted.contains($0.column) }.map(\.column)
        self.numberWidth = CGFloat(max(String(rowCount ?? songs.count).count, 2)) * Self.digitWidth
    }

    init(_ detail: PlaylistDetail) {
        let repeatsArtist = detail.isAlbum && detail.tracks.allSatisfy(detail.repeatsAlbumArtists)
        self.init(
            detail.tracks,
            omitting: detail.isAlbum ? (repeatsArtist ? [.artist, .album] : [.album]) : [],
            fallbackArtist: TrackArtistSubtitle.cleanedName(detail.author?.name)
        )
    }

    func widths(in width: CGFloat, metrics: TextMetrics = .standard) -> [CGFloat] {
        let shares = self.columns.map(Self.share)
        let fixed = self.columns.map { self.textWidth($0, metrics).map { metrics.scaled($0) + 2 * Self.padding } ?? 0 }
        let flexible = max(0, width - fixed.reduce(0, +))
        let total = shares.reduce(0, +)
        var used: CGFloat = 0
        var placed: CGFloat = 0
        return zip(shares, fixed).map { share, fixed in
            guard share > 0 else { return fixed }
            used += share
            let end = (flexible * used / total).rounded()
            defer { placed = end }
            return end - placed
        }
    }

    private func textWidth(_ column: Column, _ metrics: TextMetrics) -> CGFloat? {
        switch column {
        case .number: self.numberWidth
        case .time: metrics.isStandard ? Self.timeWidth : Self.resizedTimeWidth
        case .title, .artist, .album: nil
        }
    }

    private static func share(_ column: Column) -> CGFloat {
        switch column {
        case .title: 3
        case .artist, .album: 2
        case .number, .time: 0
        }
    }
}

extension PlaylistDetail {
    func artistNames(of track: Song) -> [String] {
        let names = TrackArtistSubtitle.unique(track.artists).map(\.name)
        return names.isEmpty ? [TrackArtistSubtitle.cleanedName(self.author?.name)].compactMap(\.self) : names
    }

    func repeatsAlbumArtists(_ track: Song) -> Bool {
        guard self.isAlbum, let author = TrackArtistSubtitle.cleaned(self.author), author.hasNavigableId else { return false }
        return TrackArtistSubtitle.isRedundant(trackArtists: self.artistNames(of: track), albumArtists: [author.name])
    }
}

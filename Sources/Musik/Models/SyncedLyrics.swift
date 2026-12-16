import Foundation

struct SyncedLyricLine: Identifiable, Equatable {
    let id = UUID()
    let timeInMs: Int
    var duration: Int
    let text: String
}

struct SyncedLyrics: Equatable {
    private static let shortestBreakMs = 3000

    let lines: [SyncedLyricLine]
    let source: String

    var isEmpty: Bool {
        self.lines.isEmpty
    }

    enum LineStatus {
        case previous, current, upcoming
    }

    func displayBucket(at timeMs: Int) -> Int {
        SyncedLyricsBucket.at(timeMs, in: self.lineRanges).bucket
    }

    func sungLine(at timeMs: Int) -> SyncedLyricLine? {
        let ranges = self.lineRanges
        let sung = self.lines.indices.filter { !self.lines[$0].text.isEmpty }
        guard let current = sung.last(where: { ranges[$0].startMs <= timeMs }) else { return nil }
        let endMs = ranges[current].endMs
        let nextStartMs = sung.first { ranges[$0].startMs > timeMs }.map { ranges[$0].startMs } ?? Int.max
        return timeMs < endMs || nextStartMs - endMs < Self.shortestBreakMs ? self.lines[current] : nil
    }

    var lineRanges: [SyncedLyricLineRange] {
        self.lines.indices.map { index in
            let line = self.lines[index]
            let nextStartMs = self.lines.indices.contains(index + 1) ? self.lines[index + 1].timeInMs : Int.max
            let naturalEndMs = if line.duration > 0 {
                line.timeInMs + line.duration
            } else {
                Int.max
            }
            return SyncedLyricLineRange(startMs: line.timeInMs, endMs: min(naturalEndMs, nextStartMs))
        }
    }
}

enum LyricResult: Equatable {
    case synced(SyncedLyrics)
    case plain(Lyrics)
    case unavailable

    var isAvailable: Bool {
        switch self {
        case let .synced(s): !s.isEmpty
        case let .plain(p): p.isAvailable
        case .unavailable: false
        }
    }
}

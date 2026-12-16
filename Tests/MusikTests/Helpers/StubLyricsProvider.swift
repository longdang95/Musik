import Foundation
@testable import Musik

struct StubLyricsProvider: LyricsProvider {
    let name = "Stub"
    let lyricsByTitle: [String: String]
    let searches = LockedCounter()

    init(_ lyricsByTitle: [String: String]) {
        self.lyricsByTitle = lyricsByTitle
    }

    func search(info: LyricsSearchInfo) async -> LyricResult {
        self.searches.increment()
        return self.lyricsByTitle[info.title].flatMap { LRCParser.parse($0) }.map(LyricResult.synced) ?? .unavailable
    }
}

import Foundation
import Testing
@testable import Musik

@Suite("Song counts", .tags(.service), .timeLimit(.minutes(1)))
@MainActor
struct SongCountsTests {
    private static func response(like: String, comments: String?) -> JSON {
        let button: JSON = ["buttonViewModel": ["title": .string(like)]]
        let header: JSON = comments.map { ["contextualInfo": ["runs": [["text": .string($0)]]]] } ?? [:]
        return [
            "contents": ["twoColumnWatchNextResults": ["results": ["results": ["contents": [["videoPrimaryInfoRenderer": [
                "viewCount": ["videoViewCountRenderer": ["viewCount": ["simpleText": "3,966,201 views"]]],
                "videoActions": ["menuRenderer": ["topLevelButtons": [["segmentedLikeDislikeButtonViewModel": [
                    "likeButtonViewModel": ["likeButtonViewModel": ["toggleButtonViewModel": ["toggleButtonViewModel": ["defaultButtonViewModel": button]]]],
                ]]]]],
            ]]]]]]],
            "engagementPanels": [
                ["engagementPanelSectionListRenderer": ["targetId": "engagement-panel-ads"]],
                ["engagementPanelSectionListRenderer": [
                    "panelIdentifier": "engagement-panel-comments-section", "header": ["engagementPanelTitleHeaderRenderer": header],
                ]],
            ],
        ]
    }

    @Test("Views are shortened and rounded down, and likes and comments keep YouTube's text")
    func counts() {
        let counts = SongCounts(WatchNextParser.parse(Self.response(like: "9.2K", comments: "120")), languageCode: "en")
        #expect(counts.views == "3.9M")
        #expect(counts.likes == "9.2K")
        #expect(counts.comments == "120")
    }

    @Test("A count YouTube does not give is left out")
    func missingCounts() {
        let counts = SongCounts(WatchNextParser.parse(Self.response(like: "Like", comments: nil)), languageCode: "en")
        #expect(counts.likes == nil)
        #expect(counts.comments == nil)
        #expect(SongCounts(WatchNextData(viewCountText: "No views"), languageCode: "en").views == nil)
        #expect(SongCounts(.empty, languageCode: "en").views == nil)
    }

    @Test("Counts are requested once per song and never shown for another one")
    func loadsOncePerSong() async {
        let client = MockYouTubeClient()
        client.watchNextData = WatchNextData(likeCountText: "42")
        let service = SongCountsService(client: client)
        await service.load("a")
        await service.load("a")
        #expect(client.requestedWatchNextVideoIds == ["a"])
        #expect(service.counts(for: "a")?.likes == "42")
        #expect(service.counts(for: "b") == nil)
        #expect(service.counts(for: nil) == nil)
        await service.load("b")
        #expect(client.requestedWatchNextVideoIds == ["a", "b"])
    }

    @Test("A failed request shows nothing and is tried again")
    func retriesAfterFailure() async {
        let client = MockYouTubeClient()
        client.watchNextData = WatchNextData(likeCountText: "42")
        client.error = URLError(.timedOut)
        let service = SongCountsService(client: client)
        await service.load("a")
        #expect(service.counts(for: "a") == nil)
        client.error = nil
        await service.load("a")
        #expect(service.counts(for: "a")?.likes == "42")
    }
}

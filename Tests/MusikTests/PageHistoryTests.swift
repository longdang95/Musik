import SwiftUI
import Testing
@testable import Musik

@Suite("Page history", .tags(.model))
struct PageHistoryTests {
    @Test("Back and Forward walk the opened pages, and stop at both ends")
    func walk() {
        var history = Self.opened(["artist", "album"])
        history.goBack()
        history.goBack()
        #expect(history.path.isEmpty)
        history.goBack()
        #expect(history.path.isEmpty)

        history.goForward()
        #expect(history.path == NavigationPath(["artist"]))
        history.goForward()
        #expect(history.path == NavigationPath(["artist", "album"]))
        #expect(!history.canGoForward)
        history.goForward()
        #expect(history.path.count == 2)
    }

    @Test("Returning to the root in one step, as a swipe or the selected row does, keeps every page for Forward")
    func popToRoot() {
        var history = Self.opened(["artist", "album", "song"])
        history.show(NavigationPath())
        history.goForward()
        #expect(history.path == NavigationPath(["artist"]))
        history.goForward()
        history.goForward()
        #expect(history.path == NavigationPath(["artist", "album", "song"]))
    }

    @Test("Opening another page after going back clears Forward")
    func branch() {
        var history = Self.opened(["artist", "album"])
        history.goBack()
        #expect(history.canGoForward)
        history.show(NavigationPath(["artist", "playlist"]))
        #expect(!history.canGoForward)
    }

    private static func opened(_ pages: [String]) -> PageHistory {
        var history = PageHistory()
        for count in 1 ... pages.count {
            history.show(NavigationPath(pages.prefix(count)))
        }
        return history
    }
}

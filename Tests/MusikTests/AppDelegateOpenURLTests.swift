import AppKit
import Testing
@testable import Musik

@Suite("App delegate URL delivery", .serialized)
@MainActor
struct AppDelegateOpenURLTests {
    @Test("URLs queue until a handler is installed, then deliver once in arrival order")
    func queuedThenImmediateDelivery() throws {
        let delegate = AppDelegate()
        var delivered: [URL] = []
        let first = try #require(URL(string: "musik://play?v=first"))
        let second = try #require(URL(string: "musik://play?v=second"))
        let third = try #require(URL(string: "musik://play?v=third"))

        delegate.application(NSApplication.shared, open: [first])
        delegate.application(NSApplication.shared, open: [second])
        #expect(delivered.isEmpty)

        delegate.urlHandler = { delivered.append($0) }
        #expect(delivered == [first, second])

        delegate.urlHandler = { delivered.append($0) }
        #expect(delivered == [first, second])

        delegate.application(NSApplication.shared, open: [third])
        #expect(delivered == [first, second, third])
    }
}

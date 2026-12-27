import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Winamp scroll bar", .serialized, .tags(.service))
@MainActor
struct WinampScrollBarTests {
    @Test("Dragging the thumb to the end shows the last row, and the top arrow scrolls back")
    func dragAndArrows() async throws {
        let scene = try await ScrollScene()
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())
        let height = bar.bounds.height

        scene.send(.leftMouseDown, to: bar, at: 20)
        scene.send(.leftMouseDragged, to: bar, at: 200)
        #expect(scene.offset > 0)
        scene.send(.leftMouseDragged, to: bar, at: height)
        scene.send(.leftMouseUp, to: bar, at: height)
        #expect(await eventually { scene.rows.shown.contains(99) })

        let end = scene.offset
        scene.click(bar, at: 3)
        #expect(scene.offset < end && scene.offset > 0)
        let stepped = scene.offset
        scene.click(bar, at: height - 3)
        #expect(scene.offset > stepped)
    }

    @Test("Clicking the track moves by about a page, towards the pointer")
    func track() async throws {
        let scene = try await ScrollScene()
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())

        scene.click(bar, at: 300)
        #expect(scene.offset > 200 && scene.offset < 400)
        scene.click(bar, at: 300)
        #expect(scene.offset > 400)
        scene.click(bar, at: 16)
        #expect(scene.offset < 400)
    }

    @Test("Scrolling the page moves the thumb, and new rows move it back without scrolling")
    func liveContent() async throws {
        let scene = try await ScrollScene()
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())
        let scrollView = try #require(bar.scrollView)
        let start = bar.geometry.thumbStart

        scrollView.contentView.scroll(to: NSPoint(x: 0, y: 1200))
        #expect(await eventually { bar.geometry.thumbStart > start })
        let (thumb, offset) = (bar.geometry.thumbStart, scene.offset)
        scene.rows.count = 300
        #expect(await scene.settles { bar.geometry.thumbStart < thumb })
        #expect(scene.offset == offset)
    }

    @Test("Scrolling only moves the thumb and draws nothing again")
    func movesOnlyTheThumb() async throws {
        let scene = try await ScrollScene()
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())
        let scrollView = try #require(bar.scrollView)
        let start = bar.geometry.thumbStart
        let images = bar.images

        scrollView.contentView.scroll(to: NSPoint(x: 0, y: 1200))
        #expect(await eventually { bar.geometry.thumbStart > start })
        #expect(images.count == 3)
        #expect(bar.images == images)
        #expect(bar.layer?.sublayers?.contains { $0.frame.minY == bar.geometry.thumbStart } == true)
    }

    @Test("Without more rows than fit there is no thumb and nothing scrolls")
    func shortPage() async throws {
        let scene = try await ScrollScene(rows: 3)
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())
        #expect(!bar.geometry.showsThumb)
        #expect(!bar.isAccessibilityEnabled())
        scene.click(bar, at: bar.bounds.height - 3)
        #expect(scene.offset == 0)
    }

    @Test("Assistive apps can read and set the position")
    func accessibility() async throws {
        let scene = try await ScrollScene()
        defer { scene.window.close() }
        let bar = try #require(await scene.bar())
        #expect(bar.accessibilityRole() == .scrollBar)
        #expect(bar.accessibilityValue() as? Double == 0)
        bar.setAccessibilityValue(NSNumber(value: 0.5))
        #expect(scene.offset > 1000)
        #expect(bar.accessibilityPerformDecrement())
    }

    @Test("The bar is on the left in right-to-left languages, and absent without a skin")
    func placement() async throws {
        let mirrored = try await ScrollScene(direction: .rightToLeft)
        defer { mirrored.window.close() }
        let bar = try #require(await mirrored.bar())
        #expect(bar.convert(bar.bounds, to: nil).minX == 0)

        let stock = try await ScrollScene(isSkinned: false)
        defer { stock.window.close() }
        #expect(await stock.settles { stock.has(NSScrollView.self) })
        #expect(!stock.has(WinampScrollBarView.self))
    }
}

@MainActor
@Observable
private final class ScrollRows {
    var count: Int
    @ObservationIgnored var shown: Set<Int> = []

    init(count: Int) {
        self.count = count
    }
}

private struct ScrollPage: View {
    let rows: ScrollRows

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0 ..< self.rows.count, id: \.self) { index in
                    Text(verbatim: "Row \(index)").frame(height: 30).onAppear { self.rows.shown.insert(index) }
                }
            }
        }
        .winampScrollBar()
    }
}

@MainActor
private struct ScrollScene {
    let window: NSWindow
    let rows: ScrollRows
    private let host: NSView

    init(rows count: Int = 100, direction: LayoutDirection = .leftToRight, isSkinned: Bool = true) async throws {
        self.rows = ScrollRows(count: count)
        let skin = isSkinned ? try await SkinFixture.bundled() : nil
        let page = ScrollPage(rows: self.rows)
            .environment(\.winampSkin, skin)
            .environment(\.layoutDirection, direction)
        let host = NSHostingView(rootView: page)
        host.sizingOptions = []
        self.host = host
        self.window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        self.window.contentView = host
        self.window.orderFrontRegardless()
    }

    var offset: CGFloat {
        self.first(NSScrollView.self)?.contentView.bounds.minY ?? 0
    }

    func bar() async -> WinampScrollBarView? {
        _ = await self.settles { self.first(WinampScrollBarView.self)?.geometry.contentLength ?? 0 > 0 }
        return self.first(WinampScrollBarView.self)
    }

    func settles(_ condition: @escaping @MainActor () -> Bool) async -> Bool {
        await eventually {
            self.host.layoutSubtreeIfNeeded()
            return condition()
        }
    }

    func first<Kind: NSView>(_ type: Kind.Type) -> Kind? {
        Self.first(type, in: self.host)
    }

    func has(_ type: (some NSView).Type) -> Bool {
        let found = self.first(type)
        return found != nil
    }

    func click(_ bar: WinampScrollBarView, at position: CGFloat) {
        self.send(.leftMouseDown, to: bar, at: position)
        self.send(.leftMouseUp, to: bar, at: position)
    }

    func send(_ type: NSEvent.EventType, to bar: WinampScrollBarView, at position: CGFloat) {
        guard let event = NSEvent.mouseEvent(
            with: type, location: bar.convert(NSPoint(x: 7, y: position), to: nil), modifierFlags: [], timestamp: 0,
            windowNumber: self.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ) else { return }
        switch type {
        case .leftMouseDown: bar.mouseDown(with: event)
        case .leftMouseDragged: bar.mouseDragged(with: event)
        default: bar.mouseUp(with: event)
        }
    }

    private static func first<Kind: NSView>(_ type: Kind.Type, in view: NSView) -> Kind? {
        view as? Kind ?? view.subviews.lazy.compactMap { self.first(type, in: $0) }.first
    }
}

private extension WinampScrollBarView {
    var images: [ObjectIdentifier] {
        (self.layer?.sublayers ?? []).compactMap { $0.contents.map { ObjectIdentifier($0 as AnyObject) } }
    }
}

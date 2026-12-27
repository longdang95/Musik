import AppKit
import SwiftUI
import Testing
@testable import Musik

@Suite("Skinned window style", .serialized)
@MainActor
struct SkinWindowStyleTests {
    @Test("A skin makes the window borderless without moving it, and Default brings the title bar back")
    func switchesStyle() {
        let fixture = Fixture()
        defer { fixture.close() }
        let (window, frame) = (fixture.window, fixture.window.frame)
        #expect(!Fixture.PlainWindow.canBecomeKeyWhenBorderless)

        fixture.style.setSkinned(true)
        #expect(!window.styleMask.contains(.titled) && window.styleMask.contains(.resizable))
        #expect(window.canBecomeKey && window.canBecomeMain)
        #expect(window.contentMinSize == NSSize(width: 980, height: 652))
        #expect(window.frame == frame)

        fixture.style.setSkinned(false)
        #expect(window.styleMask == Fixture.standardMask)
        #expect(window.contentMinSize == NSSize(width: 980, height: 600))
        #expect(window.frame == frame)
    }

    @Test("A window that opens while a skin is on becomes borderless")
    func attachesLater() {
        let fixture = Fixture(isAttached: false)
        defer { fixture.close() }
        fixture.style.setSkinned(true)
        #expect(fixture.window.styleMask.contains(.titled))
        fixture.style.attach(fixture.window)
        #expect(!fixture.window.styleMask.contains(.titled))
    }

    @Test("Close, minimize, zoom and full screen work in a borderless window and are enabled in the menus")
    func windowCommands() {
        let fixture = Fixture()
        defer { fixture.close() }
        fixture.style.setSkinned(true)

        fixture.style.close()
        fixture.style.minimize()
        fixture.window.performZoom(nil)
        #expect(fixture.window.calls == ["order out", "miniaturize", "zoom"])
        for action in [
            #selector(NSWindow.performClose(_:)), #selector(NSWindow.performMiniaturize(_:)),
            #selector(NSWindow.performZoom(_:)), #selector(NSWindow.toggleFullScreen(_:)),
        ] {
            #expect(fixture.window.validateMenuItem(NSMenuItem(title: "", action: action, keyEquivalent: "")))
        }
    }

    @Test("Full screen starts with a title bar, theme changes wait for it to end, and a failed attempt undoes it", arguments: [true, false])
    func fullScreen(succeeds: Bool) {
        let fixture = Fixture()
        defer { fixture.close() }
        let note = Notification(name: NSWindow.willEnterFullScreenNotification, object: fixture.window)
        fixture.style.setSkinned(true)

        NSApplication.shared.sendAction(#selector(NSWindow.toggleFullScreen(_:)), to: fixture.window, from: nil)
        #expect(fixture.window.styleMask.contains(.titled))
        #expect(fixture.window.calls == ["full screen"])
        fixture.app.windowWillEnterFullScreen(note)
        fixture.style.setSkinned(false)
        fixture.style.setSkinned(true)
        #expect(fixture.style.isFullScreen && fixture.window.styleMask.contains(.titled))

        if succeeds {
            fixture.app.windowDidExitFullScreen(note)
        } else {
            fixture.app.windowDidFailToEnterFullScreen(fixture.window)
        }
        #expect(!fixture.style.isFullScreen && !fixture.window.styleMask.contains(.titled))
    }

    @Test("Startup work runs once per sign-in state, even when the window's views re-attach")
    func startupRunsOnce() async {
        let startup = StartupRun<Int>()
        var runs = 0
        let fixture = Fixture()
        defer { fixture.close() }
        var attached = 0
        fixture.window.contentView = NSHostingView(rootView: Color.clear.onAppear { attached += 1 }.task(id: 1) {
            await startup.run(for: 1) {
                runs += 1
                return true
            }
        })
        fixture.window.orderFrontRegardless()
        #expect(await eventually { runs == 1 })

        fixture.style.setSkinned(true)
        fixture.window.contentView?.layoutSubtreeIfNeeded()
        fixture.style.setSkinned(false)
        _ = await eventually(timeout: .milliseconds(300)) { attached > 1 }
        #expect(runs == 1)

        await startup.run(for: 2) { false }
        await startup.run(for: 1) {
            runs += 1
            return true
        }
        #expect(runs == 2)
    }
}

@MainActor
private struct Fixture {
    static let standardMask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]

    final class Window: NSWindow {
        var calls: [String] = []

        override func orderOut(_ sender: Any?) {
            self.calls.append("order out")
            super.orderOut(sender)
        }

        override func miniaturize(_: Any?) {
            self.calls.append("miniaturize")
        }

        override func zoom(_: Any?) {
            self.calls.append("zoom")
        }

        override func toggleFullScreen(_: Any?) {
            self.calls.append("full screen")
        }
    }

    final class PlainWindow: NSWindow {
        static var canBecomeKeyWhenBorderless: Bool {
            let window = PlainWindow(contentRect: .zero, styleMask: SkinWindowStyle.skinnedMask, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            return window.canBecomeKey
        }
    }

    let window = Window(contentRect: NSRect(x: 100, y: 100, width: 1100, height: 700), styleMask: Self.standardMask, backing: .buffered, defer: false)
    let style = SkinWindowStyle()
    let app = AppDelegate()

    init(isAttached: Bool = true) {
        self.window.isReleasedWhenClosed = false
        self.app.mainWindowStyle = self.style
        self.window.delegate = self.app
        if isAttached {
            self.style.attach(self.window)
        }
    }

    func close() {
        self.window.delegate = nil
        self.window.close()
    }
}

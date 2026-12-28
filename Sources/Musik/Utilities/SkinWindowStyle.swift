import AppKit
import Observation

@MainActor
@Observable
final class SkinWindowStyle {
    static let skinnedMask: NSWindow.StyleMask = [.borderless, .resizable, .closable, .miniaturizable]

    private(set) var isFullScreen = false
    private(set) var isVisible = false
    @ObservationIgnored private weak var window: NSWindow?
    @ObservationIgnored private var visibility: NSKeyValueObservation?
    @ObservationIgnored private var standardMask: NSWindow.StyleMask = []
    @ObservationIgnored private var isSkinned = false

    func attach(_ window: NSWindow) {
        guard self.window !== window else { return }
        self.window = window
        self.standardMask = window.styleMask.subtracting(.fullScreen)
        self.isFullScreen = window.styleMask.contains(.fullScreen)
        self.visibility = window.observe(\.isVisible, options: [.initial, .new]) { [weak self] window, _ in
            MainActor.assumeIsolated { self?.isVisible = window.isVisible }
        }
        BorderlessWindowSupport.install(on: type(of: window))
        self.apply()
    }

    func setSkinned(_ isSkinned: Bool) {
        self.isSkinned = isSkinned
        self.apply()
    }

    func minimize() {
        self.window?.performMiniaturize(nil)
    }

    func close() {
        self.window?.performClose(nil)
    }

    func toggleFullScreen() {
        guard let window else { return }
        if !window.styleMask.contains(.titled) {
            self.setMask(self.standardMask, on: window)
        }
        window.toggleFullScreen(nil)
    }

    func fullScreenWillBegin() {
        self.isFullScreen = true
    }

    func fullScreenDidEnd() {
        self.isFullScreen = false
        self.apply()
    }

    private func apply() {
        guard let window, !self.isFullScreen else { return }
        self.setMask(self.isSkinned ? Self.skinnedMask : self.standardMask, on: window)
    }

    private func setMask(_ mask: NSWindow.StyleMask, on window: NSWindow) {
        guard window.styleMask != mask else { return }
        let frame = window.frame
        let isKey = window.isKeyWindow
        window.styleMask = mask
        window.contentMinSize = MainWindowLayout.minimumContentSize(isSkinned: !mask.contains(.titled))
        if window.frame != frame {
            window.setFrame(frame, display: true)
        }
        if isKey, !window.isKeyWindow {
            window.makeKey()
        }
    }
}

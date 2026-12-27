import AppKit

enum MainWindowLayout {
    static let sceneIdentifier = "main"
    static let autosaveName = "MusikMainWindow"
    static let minimumWidth: CGFloat = 980
    static let minimumHeight: CGFloat = 600
    static let defaultWidth: CGFloat = 1100
    static let defaultHeight: CGFloat = 760
    static let aiTaskSurfaceTopPadding: CGFloat = 72
    static let skinnedMinimumHeight: CGFloat = 652

    static func minimumContentSize(isSkinned: Bool) -> NSSize {
        NSSize(width: self.minimumWidth, height: isSkinned ? self.skinnedMinimumHeight : self.minimumHeight)
    }

    @MainActor
    static func isPrimaryWindow(_ window: NSWindow) -> Bool {
        window.identifier?.rawValue == self.sceneIdentifier
            || [self.sceneIdentifier, self.autosaveName].contains(window.frameAutosaveName)
            || window.title == "Musicc"
    }

    @MainActor
    static func configure(_ window: NSWindow) {
        if self.isPrimaryWindow(window) {
            self.configureKnownPrimaryWindow(window)
        }
    }

    @MainActor
    static func configureKnownPrimaryWindow(_ window: NSWindow) {
        if window.frameAutosaveName.isEmpty {
            window.setFrameAutosaveName(self.autosaveName)
        }
        let minimum = self.minimumContentSize(isSkinned: !window.styleMask.contains(.titled))
        window.contentMinSize = minimum
        let frame = window.frame
        let contentSize = window.contentRect(forFrameRect: frame).size
        guard contentSize.width < minimum.width || contentSize.height < minimum.height else { return }
        let clamped = NSSize(width: max(contentSize.width, minimum.width), height: max(contentSize.height, minimum.height))
        var expanded = frame
        expanded.size = window.frameRect(forContentRect: NSRect(origin: .zero, size: clamped)).size
        expanded.origin.y = frame.maxY - expanded.height
        window.setFrame(window.constrainFrameRect(expanded, to: window.screen), display: true)
    }
}

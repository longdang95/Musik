import AppKit

final class WinampScrollBarView: NSView {
    private enum Layer: CaseIterable {
        case backArrow, forwardArrow, thumb
    }

    private static let repeatDelay = Duration.milliseconds(400)
    private static let repeatInterval = Duration.milliseconds(60)
    private static let searchAttempts = 40

    private(set) weak var scrollView: NSScrollView?
    private(set) var geometry = WinampScrollGeometry()
    private(set) var pressed: WinampScrollGeometry.Part?
    private var skin: WinampSkin?
    private var grip: CGFloat = 0
    private var pointer: CGFloat = 0
    private var repeating: Task<Void, Never>?
    private var searching: Task<Void, Never>?
    private let parts = Dictionary(uniqueKeysWithValues: Layer.allCases.map { ($0, CALayer()) })

    override init(frame: NSRect) {
        super.init(frame: frame)
        self.wantsLayer = true
        for part in self.parts.values {
            part.magnificationFilter = .nearest
            part.minificationFilter = .nearest
            self.layer?.addSublayer(part)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func layout() {
        super.layout()
        self.attach()
        self.refresh()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if self.window == nil {
            self.detach()
        } else {
            self.attach()
        }
    }

    func show(_ skin: WinampSkin, highContrast: Bool) {
        self.skin = skin
        self.layer?.backgroundColor = skin.windowColors.scrollTrack.cgColor
        self.layer?.borderColor = skin.windowColors.text.cgColor
        self.layer?.borderWidth = highContrast ? 1 : 0
        self.attach()
        self.redraw()
    }

    func detach() {
        self.release()
        self.searching?.cancel()
        self.searching = nil
        NotificationCenter.default.removeObserver(self, name: nil, object: nil)
        self.scrollView = nil
    }

    override func mouseDown(with event: NSEvent) {
        self.pointer = self.convert(event.locationInWindow, from: nil).y
        guard self.geometry.canScroll, let part = self.geometry.part(at: self.pointer) else { return }
        self.pressed = part
        self.redraw()
        if part == .thumb {
            self.grip = self.pointer - self.geometry.thumbStart
        } else {
            self.scroll(to: self.geometry.offset(after: part))
            self.repeatPress(of: part)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        self.pointer = self.convert(event.locationInWindow, from: nil).y
        if self.pressed == .thumb {
            self.scroll(to: self.geometry.offset(forThumbStart: self.pointer - self.grip))
        }
    }

    override func mouseUp(with event: NSEvent) {
        self.mouseDragged(with: event)
        self.release()
    }

    override func scrollWheel(with event: NSEvent) {
        self.scrollView?.scrollWheel(with: event)
    }

    private func release() {
        self.repeating?.cancel()
        self.repeating = nil
        self.pressed = nil
        self.redraw()
    }

    private func repeatPress(of part: WinampScrollGeometry.Part) {
        self.repeating = Task { [weak self] in
            try? await Task.sleep(for: Self.repeatDelay)
            while !Task.isCancelled, let self {
                if self.geometry.part(at: self.pointer) == part {
                    self.scroll(to: self.geometry.offset(after: part))
                }
                try? await Task.sleep(for: Self.repeatInterval)
            }
        }
    }

    private func scroll(to offset: CGFloat) {
        guard let scrollView else { return }
        let clip = scrollView.contentView
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: self.start(of: scrollView) + offset))
        scrollView.reflectScrolledClipView(clip)
        self.refresh()
    }
}

extension WinampScrollBarView {
    private func attach() {
        guard let window, self.scrollView?.window !== window else { return }
        if let scrollView = self.neighbor() {
            self.observe(scrollView)
        } else if self.searching == nil {
            self.searching = Task { [weak self] in
                for _ in 0 ..< Self.searchAttempts {
                    try? await Task.sleep(for: .milliseconds(50))
                    guard !Task.isCancelled, let self else { return }
                    if let scrollView = self.neighbor() {
                        self.observe(scrollView)
                        break
                    }
                }
                self?.searching = nil
            }
        }
    }

    private func observe(_ scrollView: NSScrollView) {
        NotificationCenter.default.removeObserver(self, name: nil, object: nil)
        self.scrollView = scrollView
        let clip = scrollView.contentView
        clip.postsBoundsChangedNotifications = true
        let sources = [(clip, NSView.boundsDidChangeNotification), (clip, NSView.frameDidChangeNotification), (scrollView.documentView, NSView.frameDidChangeNotification)]
        for (view, name) in sources {
            view?.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(self.scrolled), name: name, object: view)
        }
        self.refresh()
    }

    @objc private func scrolled() {
        self.refresh()
    }

    private func neighbor() -> NSScrollView? {
        let area = self.convert(self.bounds, to: nil)
        guard !area.isEmpty else { return nil }
        var searched: NSView = self
        while let parent = searched.superview {
            for view in parent.subviews where view !== searched {
                if let found = Self.scrollView(in: view, beside: area) {
                    return found
                }
            }
            searched = parent
        }
        return nil
    }

    private static func scrollView(in view: NSView, beside area: CGRect) -> NSScrollView? {
        let frame = view.convert(view.bounds, to: nil)
        if let scrollView = view as? NSScrollView, abs(frame.maxX - area.minX) < 2 || abs(frame.minX - area.maxX) < 2 {
            let shared = min(frame.maxY, area.maxY) - max(frame.minY, area.minY)
            if shared > area.height / 2 {
                return scrollView
            }
        }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0, beside: area) }.first
    }

    private func start(of scrollView: NSScrollView) -> CGFloat {
        (scrollView.documentView?.frame.minY ?? 0) - scrollView.contentView.contentInsets.top
    }

    private func refresh() {
        var geometry = WinampScrollGeometry(length: self.bounds.height)
        if let scrollView, let document = scrollView.documentView {
            let clip = scrollView.contentView
            geometry.visibleLength = clip.bounds.height
            geometry.contentLength = document.frame.height + clip.contentInsets.top + clip.contentInsets.bottom
            geometry.offset = clip.bounds.minY - self.start(of: scrollView)
        }
        guard geometry != self.geometry else { return }
        var scrolled = self.geometry
        scrolled.offset = geometry.offset
        self.geometry = geometry
        if scrolled == geometry {
            self.moveThumb()
        } else {
            self.redraw()
        }
    }

    private func moveThumb() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.parts[.thumb]?.frame.origin.y = self.geometry.thumbStart
        CATransaction.commit()
    }

    private func redraw() {
        guard let skin else { return }
        let geometry = self.geometry
        let size = CGSize(width: WinampScrollGeometry.width, height: WinampScrollGeometry.arrowLength)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.place(.backArrow, skin.image(.scrollArrow(.up, isPressed: self.pressed == .backArrow, isEnabled: geometry.canScroll)), at: 0, size)
        self.place(
            .forwardArrow, skin.image(.scrollArrow(.down, isPressed: self.pressed == .forwardArrow, isEnabled: geometry.canScroll)),
            at: geometry.length - size.height, size
        )
        self.place(
            .thumb, geometry.showsThumb ? skin.image(.verticalThumb(isPressed: self.pressed == .thumb)) : nil,
            at: geometry.thumbStart, CGSize(width: size.width, height: WinampScrollGeometry.thumbLength)
        )
        CATransaction.commit()
    }

    private func place(_ part: Layer, _ image: CGImage?, at start: CGFloat, _ size: CGSize) {
        self.parts[part]?.contents = image
        self.parts[part]?.frame = CGRect(origin: CGPoint(x: 0, y: start), size: size)
    }
}

extension WinampScrollBarView {
    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .scrollBar
    }

    override func accessibilityOrientation() -> NSAccessibilityOrientation {
        .vertical
    }

    override func isAccessibilityEnabled() -> Bool {
        self.geometry.canScroll
    }

    override func accessibilityValue() -> Any? {
        NSNumber(value: Double(self.geometry.fraction))
    }

    override func setAccessibilityValue(_ value: Any?) {
        guard let fraction = (value as? NSNumber)?.doubleValue else { return }
        self.scroll(to: min(max(fraction, 0), 1) * self.geometry.range)
    }

    override func accessibilityPerformIncrement() -> Bool {
        self.scroll(to: self.geometry.offset(after: .pageForward))
        return self.geometry.canScroll
    }

    override func accessibilityPerformDecrement() -> Bool {
        self.scroll(to: self.geometry.offset(after: .pageBack))
        return self.geometry.canScroll
    }
}

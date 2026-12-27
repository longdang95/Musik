import AppKit
import ObjectiveC

@MainActor
enum BorderlessWindowSupport {
    private typealias Answer = @convention(c) (NSWindow, Selector) -> Bool
    private typealias Action = @convention(c) (NSWindow, Selector, Any?) -> Void
    private typealias Validation = @convention(c) (NSWindow, Selector, NSMenuItem) -> Bool

    private static var installed: Set<ObjectIdentifier> = []

    static func install(on type: NSWindow.Type) {
        guard self.installed.insert(ObjectIdentifier(type)).inserted else { return }
        self.allow(#selector(getter: NSWindow.canBecomeKey), on: type)
        self.allow(#selector(getter: NSWindow.canBecomeMain), on: type)
        self.perform(#selector(NSWindow.performClose(_:)), on: type) { window in
            if window.delegate?.windowShouldClose?(window) ?? true {
                window.close()
            }
        }
        self.perform(#selector(NSWindow.performMiniaturize(_:)), on: type) { $0.miniaturize(nil) }
        self.perform(#selector(NSWindow.performZoom(_:)), on: type) { $0.zoom(nil) }
        self.perform(#selector(NSWindow.toggleFullScreen(_:)), on: type) { window in
            (window.delegate as? AppDelegate)?.mainWindowStyle?.toggleFullScreen()
        }
        self.enableMenuItems(on: type)
    }

    private static func allow(_ selector: Selector, on type: NSWindow.Type) {
        self.override(selector, on: type) { (original: Answer) in
            { !$0.styleMask.contains(.titled) || original($0, selector) } as @convention(block) (NSWindow) -> Bool
        }
    }

    private static func perform(_ selector: Selector, on type: NSWindow.Type, _ body: @escaping @MainActor (NSWindow) -> Void) {
        self.override(selector, on: type) { (original: Action) in
            { window, sender in
                if window.styleMask.contains(.titled) {
                    original(window, selector, sender)
                } else {
                    body(window)
                }
            } as @convention(block) @MainActor (NSWindow, Any?) -> Void
        }
    }

    private static func enableMenuItems(on type: NSWindow.Type) {
        let selector = #selector(NSWindow.validateMenuItem(_:))
        let actions = [
            #selector(NSWindow.performClose(_:)), #selector(NSWindow.performMiniaturize(_:)),
            #selector(NSWindow.performZoom(_:)), #selector(NSWindow.toggleFullScreen(_:)),
        ]
        self.override(selector, on: type) { (original: Validation) in
            { window, item in
                let isOurs = !window.styleMask.contains(.titled) && item.action.map(actions.contains) == true
                return isOurs || original(window, selector, item)
            } as @convention(block) @MainActor (NSWindow, NSMenuItem) -> Bool
        }
    }

    private static func override<Original>(_ selector: Selector, on type: NSWindow.Type, _ make: (Original) -> Any) {
        guard let method = class_getInstanceMethod(type, selector) else { return }
        let block = make(unsafeBitCast(method_getImplementation(method), to: Original.self))
        let implementation = imp_implementationWithBlock(block)
        if !class_addMethod(type, selector, implementation, method_getTypeEncoding(method)) {
            method_setImplementation(method, implementation)
        }
    }
}

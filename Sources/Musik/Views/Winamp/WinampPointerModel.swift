import CoreGraphics
import Observation

enum WinampPress {
    case control, windowDrag, titleBarDoubleClick, nothing

    static func titleBar(clickCount: Int, in place: WinampPlayer.Place) -> WinampPress {
        place == .mainWindow && clickCount == 2 ? .titleBarDoubleClick : .windowDrag
    }
}

@MainActor
@Observable
final class WinampHold {
    fileprivate struct Grip {
        let id: WinampControl.ID
        let offset: CGFloat?
        var position: CGFloat?
    }

    @ObservationIgnored fileprivate var grip: Grip?
    fileprivate(set) var pressedControl: WinampControl.ID?

    func sprites(of controls: [WinampControl]) -> [WinampSprite] {
        controls.flatMap { $0.sprites(isPressed: $0.id == self.pressedControl) }
    }
}

@MainActor
protocol WinampPointerModel: AnyObject {
    var controls: [WinampControl] { get }
    var hold: WinampHold { get }
    var menu: [WinampMenuItem] { get }

    func menu(at point: CGPoint) -> [WinampMenuItem]

    @discardableResult
    func press(at point: CGPoint, clickCount: Int) -> WinampPress
}

extension WinampPointerModel {
    func menu(at _: CGPoint) -> [WinampMenuItem] {
        self.menu
    }

    func pressControl(at point: CGPoint) -> WinampPress? {
        guard let item = self.control(at: point) else { return nil }
        guard item.control.isEnabled else { return .nothing }
        let position = item.slider?.position(of: point)
        let offset = position.flatMap { item.slider?.grip(at: $0) }
        self.hold.grip = WinampHold.Grip(id: item.id, offset: offset, position: offset == nil ? nil : position)
        self.hold.pressedControl = item.id
        self.drag(to: point)
        return .control
    }

    func drag(to point: CGPoint) {
        guard let grip = self.hold.grip else { return }
        guard let held = self.controls.first(where: { $0.id == grip.id }), let slider = held.slider else {
            self.hold.pressedControl = self.control(at: point)?.id == grip.id ? grip.id : nil
            return
        }
        let position = slider.position(of: point)
        guard held.control.isEnabled, position != grip.position else { return }
        self.hold.grip?.position = position
        slider.move(to: position, grip: grip.offset)
    }

    func release(at point: CGPoint) {
        self.drag(to: point)
        let released = self.hold.pressedControl
        self.hold.grip = nil
        self.hold.pressedControl = nil
        guard let control = self.controls.first(where: { $0.id == released })?.control, control.isEnabled else { return }
        control.action()
    }

    private func control(at point: CGPoint) -> WinampControl? {
        self.controls.last { $0.frame.contains(point) }
    }
}

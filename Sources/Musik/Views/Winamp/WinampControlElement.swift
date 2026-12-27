import SwiftUI

struct WinampControlElement: View {
    let item: WinampControl
    let scale: CGFloat

    var body: some View {
        self.element
            .accessibilityLabel(self.item.control.label)
            .accessibilityValue(self.item.control.value ?? "")
            .accessibilityIdentifier(self.item.id)
            .disabled(!self.item.control.isEnabled)
            .offset(x: self.item.frame.minX * self.scale, y: self.item.frame.minY * self.scale)
    }

    @ViewBuilder
    private var element: some View {
        let area = Color.clear
            .frame(width: self.item.frame.width * self.scale, height: self.item.frame.height * self.scale)
        if let slider = self.item.slider {
            area.accessibilityRepresentation {
                Slider(value: .constant(slider.value)) { Text(self.item.control.label) }
                    .accessibilityValue(self.item.control.value ?? "")
                    .accessibilityAdjustableAction { self.item.adjust(by: $0 == .increment ? slider.step : -slider.step) }
            }
        } else {
            area
                .accessibilityElement()
                .accessibilityAddTraits(self.item.isSelected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction(.default, self.item.control.action)
        }
    }
}

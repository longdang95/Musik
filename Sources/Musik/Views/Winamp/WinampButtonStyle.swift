import SwiftUI

struct WinampButtonStyle: ButtonStyle {
    let skin: WinampSkin
    var isOn = false

    func makeBody(configuration: Configuration) -> some View {
        WinampButtonFace(skin: self.skin, isPressed: configuration.isPressed || self.isOn) { configuration.label }
    }
}

extension View {
    func winampButton(isOn: Bool = false, else style: some PrimitiveButtonStyle) -> some View {
        self.modifier(WinampButtonModifier(isOn: isOn, style: style))
    }
}

private struct WinampButtonModifier<Style: PrimitiveButtonStyle>: ViewModifier {
    let isOn: Bool
    let style: Style
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        if let skin {
            content.buttonStyle(WinampButtonStyle(skin: skin, isOn: self.isOn))
        } else {
            content.buttonStyle(self.style)
        }
    }
}

private struct WinampButtonFace<Label: View>: View {
    let skin: WinampSkin
    let isPressed: Bool
    @ViewBuilder let label: () -> Label

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let color = Color(cgColor: self.skin.windowColors.buttonText(isPressed: self.isPressed, isEnabled: self.isEnabled).cgColor)
        WholePointWidth {
            self.label()
                .labelStyle(.titleOnly)
                .font(.system(size: 10.5))
                .imageScale(.small)
                .lineLimit(1)
                .foregroundStyle(color)
                .padding(.horizontal, 8)
        }
        .frame(height: CGFloat(WinampSprite.buttonHeight))
        .background { self.face }
        .overlay {
            if self.contrast == .increased {
                Rectangle().strokeBorder(color)
            }
        }
        .contentShape(.rect)
    }

    private var face: some View {
        HStack(spacing: 0) {
            let pieces = WinampSprite.button(width: 47, isPressed: self.isPressed, isEnabled: self.isEnabled)
            ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                WinampImage(image: self.skin.image(piece))
                    .frame(width: index == 1 ? nil : piece.size.width)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

private struct WholePointWidth: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: size.width.rounded(.up), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size))
    }
}

struct WinampChip: View {
    let title: String
    let isSelected: Bool
    let skin: WinampSkin
    let action: () -> Void

    var body: some View {
        Button(self.title, action: self.action)
            .buttonStyle(WinampButtonStyle(skin: self.skin, isOn: self.isSelected))
            .fixedSize()
            .accessibilityAddTraits(self.isSelected ? .isSelected : [])
    }
}

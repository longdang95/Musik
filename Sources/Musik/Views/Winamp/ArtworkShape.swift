import SwiftUI

extension View {
    func artworkShape(cornerRadius: CGFloat) -> some View {
        self.modifier(ArtworkShape(standard: AnyShape(.rect(cornerRadius: cornerRadius))))
    }

    func artworkShape(_ standard: some Shape) -> some View {
        self.modifier(ArtworkShape(standard: AnyShape(standard)))
    }
}

private struct ArtworkShape: ViewModifier {
    let standard: AnyShape
    @Environment(\.winampSkin) private var skin

    func body(content: Content) -> some View {
        content
            .clipShape(self.skin == nil ? self.standard : AnyShape(.rect))
            .overlay {
                if let skin {
                    Rectangle()
                        .strokeBorder(Color(cgColor: skin.windowColors.divider.cgColor))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

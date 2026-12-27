import SwiftUI

struct WinampLibraryFrame<Content: View>: View {
    let skin: WinampSkin
    let title: String
    let size: CGSize
    let close: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.controlActiveState) private var activeState
    @State private var isClosePressed = false

    var body: some View {
        let isActive = self.activeState != .inactive
        let title = WinampFrameTitle(self.title, skin: self.skin, isActive: isActive, maximumWidth: self.size.width - 110)
        let frame = WinampFrame(size: self.size, titleWidth: title.width, isActive: isActive, isClosePressed: self.isClosePressed)
        ZStack(alignment: .topLeading) {
            ForEach(Array(frame.sprites.enumerated()), id: \.offset) { _, sprite in
                WinampImage(image: self.skin.image(sprite))
                    .frame(width: sprite.frame.width, height: sprite.frame.height)
                    .offset(x: sprite.frame.minX, y: sprite.frame.minY)
            }
            .accessibilityHidden(true)
            title
                .frame(width: frame.titleFrame.width, height: 2 * frame.titleFrame.midY)
                .offset(x: frame.titleFrame.minX)
            WindowDragHandle()
                .frame(width: self.size.width, height: frame.contentFrame.minY)
            self.closeButton
                .frame(width: frame.closeFrame.width, height: frame.closeFrame.height)
                .offset(x: frame.closeFrame.minX, y: frame.closeFrame.minY)
            self.content()
                .frame(width: frame.contentFrame.width, height: frame.contentFrame.height)
                .background(Color(cgColor: self.skin.windowColors.background.cgColor))
                .clipped()
                .offset(x: frame.contentFrame.minX, y: frame.contentFrame.minY)
        }
        .frame(width: self.size.width, height: self.size.height, alignment: .topLeading)
    }

    private var closeButton: some View {
        Button(action: self.close) {
            Color.clear.contentShape(.rect)
        }
        .buttonStyle(WinampPressReader(isPressed: self.$isClosePressed))
        .accessibilityLabel(String(localized: "Close"))
        .accessibilityIdentifier(AccessibilityID.MainWindow.libraryCloseButton)
    }
}

private struct WinampPressReader: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { self.isPressed = $1 }
    }
}

private struct WinampFrameTitle: View {
    let text: String
    let image: CGImage?
    let color: SkinColor
    let width: CGFloat

    init(_ text: String, skin: WinampSkin, isActive: Bool, maximumWidth: CGFloat) {
        self.text = text
        self.image = skin.title(text, isActive: isActive).flatMap { CGFloat($0.width) <= maximumWidth ? $0 : nil }
        self.color = skin.windowColors.titleText(isActive: isActive)
        let textWidth = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 9, weight: .bold)]).width
        self.width = self.image.map { CGFloat($0.width) } ?? min(textWidth.rounded(.up) + 2, maximumWidth)
    }

    var body: some View {
        Group {
            if let image {
                WinampImage(image: image).frame(width: self.width, height: CGFloat(image.height))
            } else {
                Text(verbatim: self.text)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Color(cgColor: self.color.cgColor))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: self.text))
        .accessibilityAddTraits(.isHeader)
    }
}

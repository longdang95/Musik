import SwiftUI

struct YouTubeWatchSubscribeButton: View {
    let isSubscribed: Bool
    let toggle: () -> Void

    @Environment(\.deepColorTheme) private var theme

    var body: some View {
        Button(action: self.toggle) {
            Text(
                self.isSubscribed
                    ? String(localized: "Subscribed")
                    : String(localized: "Subscribe")
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(self.isSubscribed ? AnyShapeStyle(.skinPrimary) : AnyShapeStyle(.skin(\.onAccent, else: .white)))
            .padding(.horizontal, 16)
            .frame(height: 36)
            .compatGlass(
                interactive: true,
                tint: self.isSubscribed ? nil : self.theme.skinAccent,
                in: Capsule()
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.YouTubeContent.subscribeButton)
    }
}

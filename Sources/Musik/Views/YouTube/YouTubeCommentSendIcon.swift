import SwiftUI

struct YouTubeCommentSendIcon: View {
    let isPosting: Bool
    let isReady: Bool
    let isTinted: Bool

    @Environment(\.deepColorTheme) private var theme

    var body: some View {
        Group {
            if self.isPosting {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
        .frame(width: 30, height: 30)
        .foregroundStyle(self.isReady ? AnyShapeStyle(.skin(self.isTinted ? \.onAccent : \.primary, else: .white)) : AnyShapeStyle(.artworkSecondary))
        .compatGlass(
            interactive: true,
            tint: self.isTinted ? self.theme.skinAccent : nil,
            in: Circle()
        )
        .contentShape(Circle())
    }
}

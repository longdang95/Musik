import SwiftUI

struct PlaybackErrorNotice: View {
    let message: String
    @Environment(PlayerService.self) private var playerService
    @Environment(\.winampSkin) private var skin

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.system(size: self.skin == nil ? 14 : 11))
            if let skin {
                Text(self.message)
                    .font(.system(size: 11.5))
                    .lineLimit(1)
                    .foregroundStyle(Color(cgColor: skin.windowColors.text.cgColor))
                Button(String(localized: "Retry"), action: self.retry)
                    .buttonStyle(WinampButtonStyle(skin: skin))
                    .fixedSize()
            } else {
                Text(self.message)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .foregroundStyle(.artworkSecondary)
                Button(action: self.retry) {
                    Text("Retry", comment: "Button to retry failed playback")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.quaternary, in: .capsule)
            }
        }
    }

    private func retry() {
        guard let track = self.playerService.currentTrack else { return }
        Task { await self.playerService.play(song: track) }
    }
}

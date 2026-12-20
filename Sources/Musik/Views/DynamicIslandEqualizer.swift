import SwiftUI

struct DynamicIslandEqualizer: View {
    static let width: CGFloat = 16

    let skin: DynamicIslandEqualizerSkin
    let isPlaying: Bool
    let size: CGFloat

    var body: some View {
        if self.isPlaying {
            DynamicIslandAudioBars(skin: self.skin)
                .frame(width: Self.width, height: self.size)
        } else {
            NowPlayingIndicator(isPlaying: false, size: self.size)
        }
    }
}

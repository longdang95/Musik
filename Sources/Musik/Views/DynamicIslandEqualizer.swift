import SwiftUI

struct DynamicIslandEqualizer: View {
    let style: DynamicIslandEqualizerStyle
    let isPlaying: Bool
    let size: CGFloat

    var body: some View {
        if self.isPlaying {
            DynamicIslandAudioBars(style: self.style)
                .frame(width: self.style.width, height: self.size)
        } else {
            NowPlayingIndicator(isPlaying: false, size: self.size)
        }
    }
}

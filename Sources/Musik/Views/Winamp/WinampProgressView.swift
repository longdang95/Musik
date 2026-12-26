import SwiftUI

struct WinampProgressView: View {
    private static let timeFrame = CGRect(x: 26, y: 26, width: 73, height: 13)

    @Bindable var winamp: WinampPlayer
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let player = self.winamp.player
        ZStack(alignment: .topLeading) {
            self.image(self.winamp.timeSprites, in: Self.timeFrame)
            self.image(self.winamp.positionSprites, in: WinampSprite.positionTrack.frame)
            WinampControlElement(item: self.winamp.positionControl, scale: self.scale)
        }
        .seekScrubbing(
            self.$winamp.scrub, progress: player.progress, identity: player.currentTrack?.videoId ?? "", canSeek: SeekScrub.canSeek(player)
        )
    }

    private func image(_ sprites: [WinampSprite], in frame: CGRect) -> some View {
        WinampImage(image: self.skin.draw([.window] + sprites, in: frame))
            .frame(width: frame.width * self.scale, height: frame.height * self.scale)
            .offset(x: frame.minX * self.scale, y: frame.minY * self.scale)
    }
}

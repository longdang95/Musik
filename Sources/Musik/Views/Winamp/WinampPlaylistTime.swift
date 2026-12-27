import Foundation
import SwiftUI

struct WinampPlaylistTime: View {
    private static let letter = CGSize(width: WinampSkinFont.letterWidth, height: 6)
    private static let minutesEnd: CGFloat = 208
    private static let secondsStart: CGFloat = 211
    private static let top: CGFloat = 188

    let playlist: WinampPlaylist
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let clock = self.playlist.clock {
                let minutes = Self.digits(clock.minutes)
                self.text(minutes, x: Self.minutesEnd - CGFloat(minutes.count) * Self.letter.width)
                self.text(Self.digits(clock.seconds), x: Self.secondsStart)
            }
        }
        .accessibilityHidden(true)
    }

    private static func digits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    private func text(_ text: String, x: CGFloat) -> some View {
        WinampText(lettering: self.skin.lettering(text), scale: self.scale)
            .frame(width: CGFloat(text.count) * Self.letter.width * self.scale, height: Self.letter.height * self.scale)
            .offset(x: x * self.scale, y: (Self.top + self.playlist.layout.lowerStretch) * self.scale)
    }
}

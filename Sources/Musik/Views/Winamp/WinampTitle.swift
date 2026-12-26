import SwiftUI

struct WinampTitle: Equatable {
    let text: String
    let label: String
}

extension WinampPlayer {
    var title: WinampTitle {
        guard let track = self.player.currentTrack else {
            let idle = String(localized: "Not Playing")
            return WinampTitle(text: idle, label: idle)
        }
        let artist = track.artistsDisplay
        guard !artist.isEmpty else { return WinampTitle(text: track.title, label: track.title) }
        return WinampTitle(text: "\(artist) - \(track.title)", label: "\(track.title), \(artist)")
    }
}

struct WinampTitleView: View {
    private static let frame = CGRect(x: 111, y: 24, width: 154, height: 12)

    let winamp: WinampPlayer
    let skin: WinampSkin
    let scale: CGFloat

    var body: some View {
        let title = self.winamp.title
        WinampText(lettering: self.skin.lettering(title.text), scale: self.scale, scrolls: true)
            .frame(width: Self.frame.width * self.scale, height: Self.frame.height * self.scale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title.label))
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier(AccessibilityID.MiniPlayer.trackTitle)
            .offset(x: Self.frame.minX * self.scale, y: Self.frame.minY * self.scale)
    }
}

import SwiftUI

struct WinampPlayerView: View {
    let winamp: WinampPlayer
    let skin: WinampSkin
    let layout: WinampLayout

    var body: some View {
        ZStack(alignment: .topLeading) {
            WinampPlayerFrame(winamp: self.winamp, skin: self.skin)
            self.visualizer
            WinampTitleView(winamp: self.winamp, skin: self.skin, scale: self.layout.scale)
            ForEach(self.winamp.controlsBeforePosition) { WinampControlElement(item: $0, scale: self.layout.scale) }
            WinampProgressView(winamp: self.winamp, skin: self.skin, scale: self.layout.scale)
            ForEach(self.winamp.controlsAfterPosition) { WinampControlElement(item: $0, scale: self.layout.scale) }
            WinampAirPlayAnchor(anchor: self.winamp.airPlayAnchor, button: WinampSprite.menu.frame, scale: self.layout.scale)
            WinampPointerArea(winamp: self.winamp, scale: self.layout.scale)
        }
        .frame(width: self.layout.playerSize.width, height: self.layout.playerSize.height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(self.winamp.place == .miniPlayer ? String(localized: "Mini Player") : String(localized: "Player Controls"))
        .accessibilityIdentifier(AccessibilityID.MiniPlayer.container)
    }

    private var visualizer: some View {
        let frame = WinampVisualizer.frame
        let scale = self.layout.scale
        return WinampVisualizer(
            colors: self.skin.visualizerColors, mode: self.winamp.visualizerMode, isPlaying: self.winamp.isVisualizerActive
        )
        .frame(width: frame.width * scale, height: frame.height * scale)
        .offset(x: frame.minX * scale, y: frame.minY * scale)
        .accessibilityHidden(true)
    }
}

struct WinampAirPlayAnchor: View {
    let anchor: AirPlayPickerAnchor
    let button: CGRect
    let scale: CGFloat

    var body: some View {
        AirPlayPickerAnchorView(anchor: self.anchor)
            .frame(width: self.button.width * self.scale, height: self.button.height * self.scale)
            .offset(x: self.button.minX * self.scale, y: self.button.minY * self.scale)
            .accessibilityHidden(true)
    }
}

private struct WinampPlayerFrame: View {
    let winamp: WinampPlayer
    let skin: WinampSkin

    var body: some View {
        WinampImage(image: self.skin.draw(self.winamp.frameSprites, in: CGRect(origin: .zero, size: WinampSkin.playerSize)))
    }
}

struct WinampImage: View {
    let image: CGImage?

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
        }
    }
}

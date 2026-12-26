import SwiftUI

struct WinampPlayerView: View {
    let skin: WinampSkin
    let layout: WinampLayout
    @State private var winamp: WinampPlayer

    init(skin: WinampSkin, layout: WinampLayout, player: PlayerService, actions: WinampPlayer.Actions) {
        self.skin = skin
        self.layout = layout
        self._winamp = State(initialValue: WinampPlayer(player: player, actions: actions))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            WinampImage(image: self.skin.draw(self.winamp.sprites, size: WinampSkin.playerSize))
            self.visualizer
            ForEach(self.winamp.controls, content: self.accessibilityElement)
            WinampPointerArea(winamp: self.winamp, scale: self.layout.scale)
        }
        .frame(width: self.layout.size.width, height: self.layout.size.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Mini Player"))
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

    private func accessibilityElement(_ item: WinampControl) -> some View {
        let scale = self.layout.scale
        return Color.clear
            .frame(width: item.frame.width * scale, height: item.frame.height * scale)
            .accessibilityElement()
            .accessibilityLabel(item.control.label)
            .accessibilityValue(item.control.value ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, item.control.action)
            .accessibilityIdentifier(item.id)
            .disabled(!item.control.isEnabled)
            .offset(x: item.frame.minX * scale, y: item.frame.minY * scale)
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

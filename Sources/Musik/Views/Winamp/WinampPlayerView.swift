import SwiftUI

struct WinampPlayerView: View {
    let skin: WinampSkin
    let layout: WinampLayout
    @State private var winamp: WinampPlayer

    init(skin: WinampSkin, layout: WinampLayout, player: PlayerService, actions: WinampPlayer.Actions, themes: ThemeStore) {
        self.skin = skin
        self.layout = layout
        self._winamp = State(initialValue: WinampPlayer(player: player, actions: actions, themes: themes))
    }

    var body: some View {
        let player = self.winamp.player
        ZStack(alignment: .topLeading) {
            WinampImage(image: self.skin.draw(self.winamp.sprites, size: WinampSkin.playerSize))
            self.visualizer
            WinampTitleView(winamp: self.winamp, skin: self.skin, scale: self.layout.scale)
            ForEach(self.winamp.controls, content: self.accessibilityElement)
            self.airPlayAnchor
            WinampPointerArea(winamp: self.winamp, scale: self.layout.scale)
        }
        .frame(width: self.layout.playerSize.width, height: self.layout.playerSize.height)
        .seekScrubbing(
            self.$winamp.scrub, progress: player.progress, identity: player.currentTrack?.videoId ?? "", canSeek: SeekScrub.canSeek(player)
        )
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Mini Player"))
        .accessibilityIdentifier(AccessibilityID.MiniPlayer.container)
    }

    private var airPlayAnchor: some View {
        let button = WinampSprite.menu.frame
        let scale = self.layout.scale
        return AirPlayPickerAnchorView(anchor: self.winamp.airPlayAnchor)
            .frame(width: button.width * scale, height: button.height * scale)
            .offset(x: button.minX * scale, y: button.minY * scale)
            .accessibilityHidden(true)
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
        return self.accessibilityRole(of: item)
            .accessibilityLabel(item.control.label)
            .accessibilityValue(item.control.value ?? "")
            .accessibilityIdentifier(item.id)
            .disabled(!item.control.isEnabled)
            .offset(x: item.frame.minX * scale, y: item.frame.minY * scale)
    }

    @ViewBuilder
    private func accessibilityRole(of item: WinampControl) -> some View {
        let area = Color.clear
            .frame(width: item.frame.width * self.layout.scale, height: item.frame.height * self.layout.scale)
        if let slider = item.slider {
            area.accessibilityRepresentation {
                Slider(value: .constant(slider.value)) { Text(item.control.label) }
                    .accessibilityValue(item.control.value ?? "")
                    .accessibilityAdjustableAction { item.adjust(by: $0 == .increment ? 0.05 : -0.05) }
            }
        } else {
            area
                .accessibilityElement()
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, item.control.action)
        }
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

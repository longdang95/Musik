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
        ZStack(alignment: .topLeading) {
            WinampImage(image: self.skin.draw(self.winamp.sprites, size: WinampSkin.playerSize))
            ForEach(self.winamp.controls, content: self.accessibilityElement)
            self.airPlayAnchor
            WinampPointerArea(winamp: self.winamp, scale: self.layout.scale)
        }
        .frame(width: self.layout.size.width, height: self.layout.size.height)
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

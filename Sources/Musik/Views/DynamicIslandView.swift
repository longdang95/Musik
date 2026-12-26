import AppKit
import SwiftUI

struct DynamicIslandView: View {
    let layout: DynamicIslandLayout
    let client: any YTMusicClientProtocol
    let showMainWindow: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService
    @State private var settings = SettingsManager.shared
    @State private var isExpanded = false
    @State private var isHovering = false
    @State private var hasOpened = false

    var body: some View {
        let appearance = self.settings.dynamicIslandAppearance
        let compactWidth = self.layout.compactWidth(
            fitting: self.captions, font: appearance.captionFont, indicatorWidth: appearance.equalizerStyle.width
        )
        let openSize = self.layout.openSize(compactWidth: compactWidth)
        let size = self.isExpanded ? openSize : CGSize(width: compactWidth, height: self.layout.compactSize.height)
        ZStack(alignment: .topLeading) {
            if self.isExpanded {
                DynamicIslandPlayer(showMainWindow: self.showMainWindow)
                    .padding(.top, self.layout.notchSize.height)
                    .frame(width: openSize.width, height: openSize.height)
                    .transition(self.contentTransition)
            } else {
                DynamicIslandPill(layout: self.layout, width: compactWidth) { self.setExpanded(true) }
                    .frame(maxWidth: .infinity)
                    .transition(self.contentTransition)
            }
            self.artwork
        }
        .frame(width: size.width, height: size.height)
        .background(appearance.background.color)
        .clipShape(self.shape)
        .overlay { self.shape.strokeBorder(.white.opacity(self.layout.hasNotch ? 0 : 0.14), lineWidth: 0.5) }
        .shadow(color: .black.opacity(self.isExpanded ? 0.4 : 0), radius: 12, y: 5)
        .padding(.top, self.isExpanded ? self.layout.expandedTopInset : self.layout.compactTopInset)
        .animation(self.reduceMotion ? nil : AppAnimation.smooth, value: compactWidth)
        .background(.black.opacity(0.01))
        .contentShape(.rect)
        .onHover { self.isHovering = $0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .task(id: self.isHovering) { await self.followPointer() }
        .background {
            if !self.layout.hasNotch {
                DynamicIslandLyrics(client: self.client)
            }
        }
    }

    private var captions: [String] {
        [self.playerService.trackCaption] + (self.syncedLyricsService.timedLyrics?.lines.map(\.text) ?? [])
    }

    private var shape: UnevenRoundedRectangle {
        let bottom: CGFloat = self.isExpanded ? 30 : self.layout.hasNotch ? 10 : self.layout.compactSize.height / 2
        let top = self.layout.hasNotch ? 0 : bottom
        return UnevenRoundedRectangle(
            topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top, style: .continuous
        )
    }

    private var artwork: some View {
        let compactSide = min(self.layout.compactSize.height - 8, 20)
        let compactInset = (self.layout.compactSize.height - compactSide) / 2
        let side = self.isExpanded ? DynamicIslandArtwork.side : compactSide
        return DynamicIslandArtwork()
            .scaleEffect(side / DynamicIslandArtwork.side)
            .frame(width: side, height: side)
            .padding(.leading, self.isExpanded ? DynamicIslandPlayer.inset : compactInset + 3)
            .padding(.top, self.isExpanded ? self.layout.notchSize.height + DynamicIslandPlayer.inset : compactInset)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var contentTransition: AnyTransition {
        self.reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }

    private func setExpanded(_ isExpanded: Bool) {
        let motion = isExpanded ? AppAnimation.spring : AppAnimation.smooth
        withAnimation(self.reduceMotion ? AppAnimation.quick : motion) { self.isExpanded = isExpanded }
    }

    private func followPointer() async {
        if self.isHovering {
            guard await Self.pause(.milliseconds(120)) else { return }
            self.setExpanded(true)
            return
        }
        let isOpening = !self.hasOpened
        if isOpening {
            self.hasOpened = true
            self.setExpanded(true)
        }
        guard await Self.pause(isOpening ? .seconds(4) : .milliseconds(350)) else { return }
        while NSEvent.pressedMouseButtons != 0 {
            guard await Self.pause(.milliseconds(100)) else { return }
        }
        self.setExpanded(false)
    }

    private static func pause(_ duration: Duration) async -> Bool {
        try? await Task.sleep(for: duration)
        return !Task.isCancelled
    }
}

private extension PlayerService {
    var trackCaption: String {
        guard let track = self.currentTrack else { return String(localized: "Not Playing") }
        return track.artistsDisplay.isEmpty ? track.title : "\(track.title) • \(track.artistsDisplay)"
    }
}

private struct DynamicIslandLyrics: View {
    let client: any YTMusicClientProtocol

    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService
    @State private var settings = SettingsManager.shared

    private var track: Song? {
        guard self.settings.syncedLyricsEnabled,
              let track = self.playerService.currentTrack,
              track.title != "Loading..."
        else { return nil }
        return track
    }

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .task(id: self.track?.videoId) {
                if let track = self.track {
                    await self.syncedLyricsService.load(track, client: self.client)
                }
            }
            .followsLyrics()
    }
}

private struct DynamicIslandArtwork: View {
    static let side: CGFloat = 52
    private static let cornerRadius: CGFloat = 13

    @Environment(PlayerService.self) private var playerService

    var body: some View {
        if let track = self.playerService.currentTrack {
            SongThumbnailView(song: track, size: Self.side, cornerRadius: Self.cornerRadius)
        } else {
            RoundedRectangle(cornerRadius: Self.cornerRadius)
                .fill(.white.opacity(0.14))
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(width: Self.side, height: Self.side)
        }
    }
}

private struct DynamicIslandPill: View {
    let layout: DynamicIslandLayout
    let width: CGFloat
    let expand: () -> Void

    @Environment(PlayerService.self) private var playerService
    @State private var settings = SettingsManager.shared

    var body: some View {
        let style = self.settings.dynamicIslandAppearance.equalizerStyle
        let captionWidth = self.width - DynamicIslandLayout.captionInset - DynamicIslandLayout.trailingInset(indicatorWidth: style.width)
        Button(action: self.expand) {
            ZStack(alignment: .leading) {
                if !self.layout.hasNotch {
                    DynamicIslandCaption()
                        .frame(width: captionWidth)
                        .modifier(AnimatedClip(width: captionWidth))
                        .padding(.leading, DynamicIslandLayout.captionInset)
                }
                DynamicIslandEqualizer(
                    style: style,
                    isPlaying: self.playerService.isPlayingOrBuffering,
                    size: DynamicIslandLayout.indicatorSize
                )
                .padding(.trailing, DynamicIslandLayout.indicatorInset)
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: self.width, height: self.layout.compactSize.height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(self.playerService.trackCaption)
    }
}

private struct AnimatedClip: ViewModifier, Animatable {
    var width: CGFloat

    nonisolated var animatableData: CGFloat {
        get { self.width }
        set { self.width = newValue }
    }

    func body(content: Content) -> some View {
        content.frame(width: self.width).clipped()
    }
}

private struct DynamicIslandCaption: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PlayerService.self) private var playerService
    @Environment(SyncedLyricsService.self) private var syncedLyricsService
    @State private var settings = SettingsManager.shared

    var body: some View {
        let line = self.syncedLyricsService.sungLine(for: self.playerService)
        let caption = line?.text ?? self.playerService.trackCaption
        let id = line?.id.uuidString ?? caption
        let appearance = self.settings.dynamicIslandAppearance
        ZStack {
            Text(caption)
                .font(appearance.font(size: appearance.captionSize.pointSize, weight: .medium))
                .foregroundStyle(appearance.textColor.color.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(id)
                .transition(self.slideDown)
        }
        .animation(AppAnimation.smooth, value: id)
    }

    private var slideDown: AnyTransition {
        guard !self.reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .move(edge: .bottom).combined(with: .opacity)
        )
    }
}

private struct DynamicIslandPlayer: View {
    static let inset: CGFloat = 14

    let showMainWindow: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AuthService.self) private var authService
    @Environment(PlayerService.self) private var playerService
    @Environment(SongCountsService.self) private var songCountsService
    @State private var settings = SettingsManager.shared

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 4) {
                self.track
                if self.authService.hasPersonalAccount {
                    PlayerControlButton(control: .like(self.playerService), size: 13)
                }
                PlayerControlButton(control: self.hide, size: 11)
            }
            if self.playerService.isShowingAd {
                PlayerBarAdIndicator().frame(height: 16, alignment: .bottom)
            } else {
                SeekSlider(style: .inline)
            }
            self.transport
        }
        .padding([.top, .horizontal], Self.inset)
        .frame(maxHeight: .infinity, alignment: .top)
        .environment(\.playerControlStyle, .flat)
        .task(id: self.playerService.currentTrack?.videoId) {
            if let videoId = self.playerService.currentTrack?.videoId {
                await self.songCountsService.load(videoId)
            }
        }
    }

    private var track: some View {
        let track = self.playerService.currentTrack
        let artist = track?.artistsDisplay ?? ""
        let appearance = self.settings.dynamicIslandAppearance
        let counts = self.songCountsService.counts(for: track?.videoId)
        return Button(action: self.showMainWindow) {
            VStack(alignment: .leading, spacing: 2) {
                Text(track?.title ?? String(localized: "Not Playing"))
                    .font(appearance.font(size: 14, weight: .semibold))
                    .foregroundStyle(appearance.textColor.color.opacity(0.96))
                HStack(spacing: 6) {
                    Text(artist.isEmpty ? String(localized: "Musicc") : artist)
                    if let bitrate = self.playerService.bitrateLabel {
                        Text(verbatim: "·")
                        Text(verbatim: bitrate)
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
                .font(appearance.font(size: 12))
                .foregroundStyle(appearance.textColor.color.opacity(0.62))
                if let counts {
                    DynamicIslandCounts(counts: counts)
                        .font(appearance.font(size: 10.5))
                        .foregroundStyle(appearance.textColor.color.opacity(0.62))
                }
            }
            .animation(self.reduceMotion ? nil : AppAnimation.smooth, value: counts)
            .lineLimit(1)
            .padding(.leading, DynamicIslandArtwork.side + 12)
            .frame(maxWidth: .infinity, minHeight: DynamicIslandArtwork.side, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(String(localized: "Return to Musicc"))
    }

    private var hide: PlayerControl {
        PlayerControl(symbol: "xmark", label: String(localized: "Hide Dynamic Island")) {
            DynamicIslandWindowController.shared.closeFromUserAction()
        }
    }

    private var transport: some View {
        HStack(spacing: 18) {
            PlayerControlButton(control: .shuffle(self.playerService, cyclesSmartShuffle: false), size: 13)
            PlayerControlButton(control: .previous(self.playerService), size: 17)
            PlayerControlButton(control: .playPause(self.playerService), size: 22)
            PlayerControlButton(control: .next(self.playerService), size: 17)
            PlayerControlButton(control: .repeatMode(self.playerService), size: 13)
        }
    }
}

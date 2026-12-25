import AppKit
import SwiftUI

struct MusicSettingsView: View {
    @Environment(PlayerService.self) private var player
    @State private var settings = SettingsManager.shared
    @State private var hasCapturePermission = false

    var body: some View {
        Form {
            Section(String(localized: "Now Playing")) {
                Toggle("Show Now Playing Notifications", isOn: self.$settings.showNowPlayingNotifications)
                    .help(String(localized: "Show a notification when a new track starts playing"))
                Picker(String(localized: "Now Playing Controls"), selection: self.$settings.mediaControlStyle) {
                    ForEach(SettingsManager.MediaControlStyle.allCases) { Text($0.displayName).tag($0) }
                }
                .help(String(localized: "Choose which buttons appear in the Now Playing widget in Control Center"))
                Toggle(String(localized: "Keep Mini Player on Top"), isOn: self.$settings.keepMiniPlayerOnTop)
                    .help(String(localized: "Keep the mini player visible above other windows"))
                Toggle("Remember Shuffle & Repeat", isOn: self.$settings.rememberPlaybackSettings)
                    .help(String(localized: "Save shuffle and repeat settings across app restarts"))
            }
            self.dynamicIslandSection
            self.smartShuffleSection
            self.audioSection
            Section(String(localized: "Lyrics")) {
                Toggle("Enable Synced Lyrics", isOn: self.$settings.syncedLyricsEnabled)
                    .help(String(localized: "Fetch and display real-time synced lyrics when available"))
                Toggle("Romanize Lyrics", isOn: self.$settings.romanizationEnabled)
                    .help(String(localized: "Show romanized text (romaji, pinyin, etc.) below non-Latin lyrics"))
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 400, minHeight: 300)
        .localizedNavigationTitle("Music")
        .task { self.hasCapturePermission = CGPreflightScreenCaptureAccess() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            self.hasCapturePermission = CGPreflightScreenCaptureAccess()
        }
    }

    private var dynamicIslandSection: some View {
        Section(String(localized: "Dynamic Island")) {
            Toggle(String(localized: "Show Dynamic Island"), isOn: self.$settings.showDynamicIsland)
                .help(String(localized: "Show the player and lyrics at the top of the screen"))
            Picker(String(localized: "Background"), selection: self.$settings.dynamicIslandAppearance.background) {
                ForEach(DynamicIslandBackground.allCases) { Text($0.displayName).tag($0) }
            }
            .help(String(localized: "On a display with a notch, only Black blends with the notch"))
            Picker(String(localized: "Text Color"), selection: self.$settings.dynamicIslandAppearance.textColor) {
                ForEach(DynamicIslandTextColor.allCases) { Text($0.displayName).tag($0) }
            }
            Picker(String(localized: "Lyrics Size"), selection: self.$settings.dynamicIslandAppearance.captionSize) {
                ForEach(DynamicIslandCaptionSize.allCases) { Text($0.displayName).tag($0) }
            }
            .help(String(localized: "Size of the song and lyrics line in the collapsed island"))
            Picker(String(localized: "Font Style"), selection: self.$settings.dynamicIslandAppearance.fontStyle) {
                ForEach(DynamicIslandFontStyle.allCases) { Text($0.displayName).tag($0) }
            }
            self.equalizerSkinPicker
            if self.settings.dynamicIslandAppearance.equalizerSkin.hasBars {
                self.equalizerBarCountSlider
            }
            if self.settings.showDynamicIsland, !self.hasCapturePermission {
                self.liveEqualizerPermissionRow
            }
        }
    }

    private var liveEqualizerPermissionRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield").foregroundStyle(.orange)
            Text(String(localized: "Permission needed")).font(.subheadline.weight(.medium))
            Spacer()
            if let url = SystemSettingsLinks.screenRecording {
                Link(String(localized: "Open Settings"), destination: url).controlSize(.small)
            }
        }
    }

    private var equalizerSkinPicker: some View {
        Picker(String(localized: "Equalizer Style"), selection: self.$settings.dynamicIslandAppearance.equalizerSkin) {
            Section(String(localized: "Contemporary")) {
                ForEach(DynamicIslandEqualizerSkin.allCases.filter { !$0.isVintage }) { Text($0.displayName).tag($0) }
            }
            Section(String(localized: "Vintage")) {
                ForEach(DynamicIslandEqualizerSkin.allCases.filter(\.isVintage)) { Text($0.displayName).tag($0) }
            }
        }
        .pickerStyle(.menu)
        .help(String(localized: "The animation that plays in the collapsed island while music is playing"))
    }

    private var equalizerBarCountSlider: some View {
        let count = Binding<Double>(
            get: { Double(self.settings.dynamicIslandAppearance.equalizerBarCount) },
            set: { self.settings.dynamicIslandAppearance.equalizerBarCount = Int($0.rounded()) }
        )
        let range = DynamicIslandEqualizerStyle.barCounts
        return HStack {
            Slider(value: count, in: Double(range.lowerBound) ... Double(range.upperBound), step: 1) {
                Text("Number of Bars")
            }
            .accessibilityValue(Text(self.settings.dynamicIslandAppearance.equalizerBarCount, format: .number))
            Text(self.settings.dynamicIslandAppearance.equalizerBarCount, format: .number)
                .monospacedDigit()
                .accessibilityHidden(true)
        }
    }

    private var audioSection: some View {
        Section {
            Picker(String(localized: "Playback Audio Quality"), selection: self.$settings.playbackAudioQuality) {
                ForEach(SettingsManager.PlaybackAudioQuality.allCases) { Text($0.displayName).tag($0) }
            }
            .help(String(localized: "Choose the preferred audio quality for YouTube Music playback"))
            self.trackTransitions
            if self.player.binding.load != nil {
                LabeledContent(String(localized: "Playback Details")) { PlaybackStatisticsButton() }
            }
        } header: {
            Text(String(localized: "Audio"))
        } footer: {
            Text("Plays AAC at up to 256 kbps for Premium accounts and up to 128 kbps otherwise. During native playback, Musik updates your YouTube history only after confirming the selected profile. The equalizer and unsupported tracks use WebKit.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var trackTransitions: some View {
        Picker("Track Transitions", selection: self.$settings.transitionStyle) {
            ForEach(NativeTrackTransition.Style.allCases, id: \.self) { Text(String(localized: $0.label)).tag($0) }
        }
        if self.settings.transitionStyle != .gapless {
            let seconds = Binding<Double>(
                get: { Double(self.settings.crossfadeSeconds) },
                set: { self.settings.crossfadeSeconds = Int($0.rounded()) }
            )
            let range = NativeTrackTransition.secondsRange
            let duration = Duration.seconds(self.settings.crossfadeSeconds).formatted(.units(allowed: [.seconds], width: .abbreviated))
            HStack {
                Slider(value: seconds, in: Double(range.lowerBound) ... Double(range.upperBound), step: 1) {
                    Text("Crossfade Duration")
                }
                .accessibilityValue(duration)
                Text(verbatim: duration)
                    .monospacedDigit()
                    .accessibilityHidden(true)
            }
        }
    }

    private var smartShuffleSection: some View {
        Section(String(localized: "Smart Shuffle")) {
            Toggle("Enable Smart Shuffle", isOn: self.$settings.smartShuffleEnabled)
                .help(String(localized: "Adds a third 'smart' state to the shuffle button that interleaves recommended tracks into your queue"))
            if self.settings.smartShuffleEnabled {
                self.numberField("Insert a suggestion every", unit: "songs", value: self.$settings.smartShuffleSuggestEveryN)
                    .help(String(localized: "How far apart suggestions are placed (every N of your playlist's songs)"))
                self.numberField("Suggestions per insertion", unit: nil, value: self.$settings.smartShuffleBurst)
                    .help(String(localized: "How many recommended tracks to drop in at each insertion point"))
                self.numberField("Keep suggestions queued ahead", unit: "tracks", value: self.$settings.smartShuffleSuggestionsAhead)
                    .help(String(localized: "How many recommendations to keep ready ahead of the current track"))
            }
        }
    }

    private func numberField(_ label: LocalizedStringKey, unit: LocalizedStringKey?, value: Binding<Int>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("", value: value, format: .number)
                .labelsHidden()
                .frame(width: 48)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(Text(label))
            if let unit {
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }
}

import SwiftUI

struct PlaybackWindows: ViewModifier {
    let model: MainWindowModel
    let showMainWindow: () -> Void
    let hideMainWindow: () -> Void
    @State private var settings = SettingsManager.shared
    @Environment(\.openSettings) private var openSettings

    private var services: AppServices {
        self.model.services
    }

    private var player: PlayerService {
        self.services.player
    }

    private var youtube: YouTubePlayerService {
        self.services.youtubePlayer
    }

    func body(content: Content) -> some View {
        self.followMiniPlayer(content)
            .task { self.startUp() }
            .onChange(of: self.player.transport.nativeQuality()) { self.player.audioPreferenceChanged() }
            .onChange(of: self.settings.nativeTransition) { self.player.nativeAudio?.prepareNext() }
            .onChange(of: self.player.isPlaying) { _, isPlaying in
                guard isPlaying else { return }
                EqualizerService.shared.retryStartIfEnabled()
                self.services.arbiter.musicDidStartPlaying()
            }
            .onChange(of: self.youtube.surfaceLocation) { _, location in
                if location == .floating {
                    YouTubeVideoWindowController.shared.show(youtubePlayerService: self.youtube, authService: self.services.auth)
                } else {
                    YouTubeVideoWindowController.shared.close()
                }
            }
            .onChange(of: self.youtube.popInRequest) { _, request in
                guard request != nil else { return }
                guard self.settings.appExperience.includesVideo else { return self.youtube.consumePopInRequest() }
                self.settings.appSource = .video
                self.showMainWindow()
            }
            .onChange(of: self.player.showVideo) { self.showVideoChanged($1) }
            .onChange(of: self.settings.appSource) { _, source in
                guard source == .video else { return }
                self.player.showLyrics = false
                self.player.showQueue = false
            }
            .onChange(of: self.settings.appExperience) { self.experienceChanged($1) }
            .onChange(of: self.player.isDynamicIslandVisible) { self.dynamicIslandVisibilityChanged($1) }
            .onChange(of: self.settings.showDynamicIsland) { self.showDynamicIslandChanged($1) }
            .onChange(of: self.settings.keepYouTubeVideoOnTop) { YouTubeVideoWindowController.shared.syncWindowState() }
    }

    private func followMiniPlayer(_ content: Content) -> some View {
        content
            .onChange(of: self.player.isMiniPlayerVisible) { self.miniPlayerVisibilityChanged($1) }
            .onChange(of: ThemeStore.shared.selected) { MiniPlayerWindowController.shared.themeDidChange() }
            .onChange(of: self.settings.winamp.layout) { MiniPlayerWindowController.shared.syncWindowState(animated: false) }
            .onChange(of: self.player.miniPlayerPanel) { MiniPlayerWindowController.shared.syncWindowState() }
            .onChange(of: self.settings.keepMiniPlayerOnTop) { MiniPlayerWindowController.shared.syncWindowState() }
    }

    private func showVideoChanged(_ showVideo: Bool) {
        self.player.transport.syncVideoRecording()
        if showVideo {
            VideoWindowController.shared.show(playerService: self.player, webKitManager: .shared, authService: self.services.auth)
        } else {
            VideoWindowController.shared.close()
        }
    }

    private func experienceChanged(_ experience: AppExperience) {
        if !experience.includesVideo {
            self.youtube.stop()
            YouTubeVideoWindowController.shared.close()
        }
        if experience.includesMusic {
            self.player.session.resumeAfterExperienceChange()
            self.restoreDynamicIsland()
        } else {
            let restoresMainWindow = self.player.isMiniPlayerVisible && self.player.presentation.closeMiniPlayer()
            self.player.session.tearDownForExperienceChange()
            self.player.showFullScreenPlayer = false
            MiniPlayerWindowController.shared.close()
            DynamicIslandWindowController.shared.close()
            if restoresMainWindow {
                _ = self.player.presentation.consumeMiniPlayerMainWindowRestoreRequest()
                self.showMainWindow()
            }
            VideoWindowController.shared.close()
            self.model.isCommandBarPresented = false
            AppIntentsBridge.shared.updateLibrary(.empty)
        }
        EqualizerService.shared.syncForAppExperience()
    }

    private func miniPlayerVisibilityChanged(_ isVisible: Bool) {
        guard isVisible else {
            MiniPlayerWindowController.shared.close()
            if self.player.presentation.consumeMiniPlayerMainWindowRestoreRequest() {
                self.showMainWindow()
            }
            return
        }
        let services = MiniPlayerServices(
            player: self.player,
            youtubePlayer: self.youtube,
            client: self.services.client,
            syncedLyrics: self.services.syncedLyrics,
            auth: self.services.auth
        )
        MiniPlayerWindowController.shared.show(
            services,
            links: WinampPlayer.AppLinks(showSearch: self.showSearch, showEqualizer: self.showEqualizer, showLyrics: self.showLyrics)
        )
        guard self.player.miniPlayerMode == .switchFromMainWindow else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard self.player.isMiniPlayerVisible, self.player.miniPlayerMode == .switchFromMainWindow else { return }
            self.hideMainWindow()
        }
    }

    private func showSearch() {
        self.settings.appSource = .music
        self.player.showFullScreenPlayer = false
        self.showMainWindow()
        self.model.activateSearch()
    }

    private func showEqualizer() {
        self.model.settingsTab = .equalizer
        NSApplication.shared.activate(ignoringOtherApps: true)
        self.openSettings()
    }

    private func showLyrics() {
        self.settings.appSource = .music
        self.player.showFullScreenPlayer = false
        self.showMainWindow()
        self.player.showLyrics = true
    }

    private func startUp() {
        NowPlayingManager.shared.configureYouTubeRouting(youtubePlayerService: self.youtube, arbiter: self.services.arbiter)
        self.restoreDynamicIsland()
    }

    private func showDynamicIslandChanged(_ show: Bool) {
        self.player.isDynamicIslandVisible = show && self.settings.appExperience.includesMusic
    }

    private func restoreDynamicIsland() {
        guard self.settings.showDynamicIsland, self.settings.appExperience.includesMusic else { return }
        self.player.isDynamicIslandVisible = true
    }

    private func dynamicIslandVisibilityChanged(_ isVisible: Bool) {
        guard isVisible else {
            DynamicIslandWindowController.shared.close()
            return
        }
        let services = DynamicIslandServices(
            player: self.player,
            client: self.services.client,
            syncedLyrics: self.services.syncedLyrics,
            songCounts: self.services.songCounts,
            auth: self.services.auth
        )
        DynamicIslandWindowController.shared.show(services, showMainWindow: self.showMainWindow)
    }
}

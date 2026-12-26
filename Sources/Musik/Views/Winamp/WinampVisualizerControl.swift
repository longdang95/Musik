import Foundation

extension WinampPlayer {
    var visualizerMode: WinampVisualizerMode {
        self.settings.winamp.visualizerMode
    }

    var isVisualizerActive: Bool {
        self.player.binding.wantsPlayback
    }

    var visualizerControl: WinampControl {
        WinampControl(
            id: AccessibilityID.MiniPlayer.visualizerButton,
            frame: WinampVisualizer.frame,
            control: PlayerControl(symbol: "waveform", label: String(localized: "Visualizer"), value: self.visualizerMode.displayName) { [settings] in
                settings.winamp.visualizerMode = settings.winamp.visualizerMode.next
            }
        )
    }
}

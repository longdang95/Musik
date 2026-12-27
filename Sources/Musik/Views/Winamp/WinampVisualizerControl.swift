import Foundation

extension WinampPlayer {
    var visualizerMode: WinampVisualizerMode {
        self.themes.winampVisualizerMode
    }

    var isVisualizerActive: Bool {
        self.player.binding.wantsPlayback
    }

    var visualizerControl: WinampControl {
        WinampControl(
            id: AccessibilityID.MiniPlayer.visualizerButton,
            frame: WinampVisualizer.frame,
            control: PlayerControl(symbol: "waveform", label: String(localized: "Visualizer"), value: self.visualizerMode.displayName) { [themes] in
                themes.winampVisualizerMode = themes.winampVisualizerMode.next
            }
        )
    }
}

import Foundation

@MainActor
enum MusicLoadTrace {
    static let fileName = "musik-load-trace.log"
    private static let maximumBytes = 600_000
    private static var handle: FileHandle?
    private static var written = 0
    private static var lastStateKey = ""

    static var fileURL: URL {
        URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(Self.fileName)
    }

    static let probeScript = """
    (function() {
      const v = document.querySelector('video');
      const mp = document.getElementById('movie_player');
      const player = document.querySelector('ytmusic-player');
      let data = null;
      try { data = (player && player.playerApi && player.playerApi.getVideoData && player.playerApi.getVideoData()) || (mp && mp.getVideoData && mp.getVideoData()) || null; } catch (e) {}
      let state = null;
      try { state = mp && mp.getPlayerState ? mp.getPlayerState() : null; } catch (e) {}
      let playability = null;
      try {
        const response = mp && mp.getPlayerResponse ? mp.getPlayerResponse() : null;
        if (response && response.playabilityStatus) {
          playability = response.playabilityStatus.status + ':' + (response.playabilityStatus.reason || '');
        }
      } catch (e) {}
      const error = document.querySelector('.ytp-error-content-wrap-reason, yt-player-error-message-renderer');
      const load = window.__musikLoad || {};
      const params = new URLSearchParams(location.search);
      return JSON.stringify({
        path: location.pathname,
        v: params.get('v'),
        visibility: document.visibilityState,
        viewport: window.innerWidth + 'x' + window.innerHeight,
        load: { token: String(load.token || '').slice(0, 6), playing: !!load.playing },
        video: v ? { src: !!(v.currentSrc || v.src), ready: v.readyState, paused: v.paused, t: Math.round(v.currentTime * 10) / 10, dur: isFinite(v.duration) ? Math.round(v.duration) : null, err: v.error ? v.error.code : null, net: v.networkState } : null,
        playerId: data ? (data.video_id || data.videoId || null) : null,
        playerError: data ? (data.errorCode || null) : null,
        ytState: state,
        playability: playability,
        errorText: error ? error.innerText.trim().slice(0, 100) : null,
        adShowing: !!document.querySelector('.ad-showing'),
        playerBar: !!document.querySelector('[slot="player-bar"]')
      });
    })()
    """

    static func record(_ message: String) {
        guard let data = "\(Self.timestamp()) \(message)\n".data(using: .utf8) else { return }
        if self.handle == nil {
            self.openFile()
            self.write(Self.header)
        }
        self.write(data)
    }

    static func recordState(_ state: MusicWebState, load: MusicWebLoad?, binding: MusicWebBinding, playerState: String) {
        let matches = load.map { $0.token == state.token } ?? false
        let key = [
            "\(matches)", state.videoId, "\(state.isPlaying)", "\(state.hasReadyMedia)", "\(state.isAd)",
            Self.label(binding), playerState, "\(Self.whole(state.progress / 5))",
        ].joined(separator: "|")
        guard key != self.lastStateKey else { return }
        self.lastStateKey = key
        let wanted = load?.videoId ?? "-"
        let loadToken = load.map { Self.short($0.token) } ?? "-"
        self.record(
            "state tokenMatch=\(matches) bridge=\(Self.short(state.token)) load=\(loadToken) video=\(state.videoId) want=\(wanted) "
                + "playing=\(state.isPlaying) ready=\(state.hasReadyMedia) ad=\(state.isAd) progress=\(Self.whole(state.progress)) "
                + "binding=\(Self.label(binding)) player=\(playerState)"
        )
    }

    static func describe(_ url: URL?) -> String {
        guard let url else { return "nil" }
        let video = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "v" }?.value
        return "\(url.host ?? "-")\(url.path)" + (video.map { "?v=\($0)" } ?? "")
    }

    static func whole(_ value: Double) -> Int {
        value.isFinite && abs(value) < 1_000_000_000 ? Int(value) : 0
    }

    static func short(_ token: String) -> String {
        String(token.prefix(6))
    }

    static func label(_ binding: MusicWebBinding) -> String {
        switch binding {
        case .idle: "idle"
        case .deferred: "deferred"
        case .loading: "loading"
        case .loaded: "loaded"
        }
    }

    private static var header: Data {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let line = "trace start app=\(version) build=\(build) os=\(ProcessInfo.processInfo.operatingSystemVersionString)\n"
        return Data("\(Self.timestamp()) \(line)".utf8)
    }

    private static func timestamp() -> String {
        Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }

    private static func openFile() {
        let manager = FileManager.default
        let previous = Self.fileURL.deletingPathExtension().appendingPathExtension("previous.log")
        try? manager.removeItem(at: previous)
        try? manager.moveItem(at: Self.fileURL, to: previous)
        manager.createFile(atPath: Self.fileURL.path, contents: nil)
        self.handle = try? FileHandle(forWritingTo: Self.fileURL)
    }

    private static func write(_ data: Data) {
        guard self.written + data.count < Self.maximumBytes else { return }
        self.written += data.count
        try? self.handle?.write(contentsOf: data)
    }
}

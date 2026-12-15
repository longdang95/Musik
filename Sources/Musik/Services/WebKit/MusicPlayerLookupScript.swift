enum MusicPlayerLookupScript {
    nonisolated static let source = """
    const __musikSelectors = {
        title: '.ytmusic-player-bar.title, .ytmusicTrackInfoTitle',
        byline: '.ytmusic-player-bar.byline, .ytmusicTrackInfoByline',
        thumbnail: '.ytmusic-player-bar .thumbnail img, ytmusic-player-bar .image, img.ytmusicTrackInfoThumbnail',
        playPause: '.play-pause-button.ytmusic-player-bar, .ytmusicPlayerControlsPlayPauseButton button',
        next: '.next-button.ytmusic-player-bar, .ytmusicPlayerControlsNextButton button',
        previous: '.previous-button.ytmusic-player-bar, .ytmusicPlayerControlsPreviousButton button',
        menu: '.middle-controls-buttons.ytmusic-player-bar ytmusic-menu-renderer button, .ytMusicMiniPlayerMenuButton button'
    };
    function __musikPlayerBar() {
        return document.querySelector('[slot="player-bar"]');
    }
    function __musikBarElement(name, bar = __musikPlayerBar()) {
        return bar ? bar.querySelector(__musikSelectors[name]) : null;
    }
    function __musikPlayerData() {
        const player = document.querySelector('ytmusic-player');
        const apis = [player && player.playerApi, document.getElementById('movie_player')];
        for (const api of apis) {
            try {
                const data = api && typeof api.getVideoData === 'function' ? api.getVideoData() : null;
                if (data && typeof data === 'object') return data;
            } catch (_) {}
        }
        return null;
    }
    function __musikVideoId() {
        const data = __musikPlayerData();
        const id = data && (data.video_id || data.videoId);
        if (id) return id;
        try {
            return new URL(window.location.href).searchParams.get('v') || '';
        } catch (_) {
            return '';
        }
    }
    function __musikText(element) {
        return element ? element.textContent.trim() : '';
    }
    """
}

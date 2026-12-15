enum MusicMediaSessionScript {
    nonisolated static let wrapper = """
    (function() {
        const session = navigator.mediaSession;
        if (!session || session.__musikWrapped) return;
        const original = session.setActionHandler.bind(session);
        window.__musikInstallingMediaHandlers = false;
        session.setActionHandler = function(type, handler) {
            if (type === 'seekforward' || type === 'seekbackward') return original(type, null);
            const isNextPrevious = type === 'nexttrack' || type === 'previoustrack';
            if (isNextPrevious && !window.__musikUseNextPrev) return original(type, null);
            const isOwned = isNextPrevious || type === 'play' || type === 'pause';
            if (isOwned && !window.__musikInstallingMediaHandlers) return undefined;
            return original(type, handler);
        };
        session.__musikWrapped = true;
    })();
    """

    nonisolated static let override = """
    (function() {
        const session = navigator.mediaSession;
        if (!session) return;
        function remote(type) {
            return function() {
                try { window.webkit.messageHandlers.singletonPlayer.postMessage({ type: type }); } catch (_) {}
            };
        }
        function apply() {
            window.__musikInstallingMediaHandlers = true;
            try {
                session.setActionHandler('play', remote('REMOTE_PLAY'));
                session.setActionHandler('pause', remote('REMOTE_PAUSE'));
                const useNextPrev = !!window.__musikUseNextPrev;
                session.setActionHandler('nexttrack', useNextPrev ? remote('REMOTE_NEXT') : null);
                session.setActionHandler('previoustrack', useNextPrev ? remote('REMOTE_PREVIOUS') : null);
                session.setActionHandler('seekforward', null);
                session.setActionHandler('seekbackward', null);
            } catch (_) {
            } finally {
                window.__musikInstallingMediaHandlers = false;
            }
        }
        window.__musikRefreshMediaControlStyle = apply;
        function attach() {
            const video = document.querySelector('video');
            if (!video || video.__musikMediaSessionAttached) return;
            video.__musikMediaSessionAttached = true;
            ['playing', 'loadedmetadata', 'loadeddata', 'canplay', 'seeked']
                .forEach(name => video.addEventListener(name, apply));
            apply();
        }
        apply();
        attach();
        new MutationObserver(attach).observe(document.documentElement, { childList: true, subtree: true });
    })();
    """

    nonisolated static let audioQuality = """
    (function() {
        const levels = { low: 'AUDIO_QUALITY_LOW', normal: 'AUDIO_QUALITY_MEDIUM', high: 'AUDIO_QUALITY_HIGH' };
        const optionPaths = [
            ['audio', 'quality'], ['audio', 'audioQuality'], ['player', 'audioQuality'],
            ['player', 'audio_quality'], ['playback', 'audioQuality'], ['playback', 'audio_quality']
        ];
        function players() {
            const music = document.querySelector('ytmusic-player');
            return [music, music && music.playerApi, document.getElementById('movie_player'), window.yt && window.yt.player]
                .filter(Boolean);
        }
        function apply() {
            const value = levels[window.__musikPlaybackAudioQuality] || 'AUDIO_QUALITY_AUTO';
            players().forEach(player => {
                try { if (typeof player.setAudioQuality === 'function') player.setAudioQuality(value); } catch (_) {}
                if (typeof player.setOption !== 'function') return;
                optionPaths.forEach(path => {
                    try { player.setOption(path[0], path[1], value); } catch (_) {}
                });
            });
        }
        window.__musikApplyPlaybackAudioQuality = apply;
        let scheduled = false;
        function schedule() {
            if (scheduled) return;
            scheduled = true;
            requestAnimationFrame(() => { scheduled = false; apply(); });
        }
        function attach() {
            const video = document.querySelector('video');
            if (!video || video.__musikAudioQualityAttached) return;
            video.__musikAudioQualityAttached = true;
            ['loadedmetadata', 'loadeddata', 'canplay', 'playing', 'emptied']
                .forEach(name => video.addEventListener(name, schedule));
        }
        apply();
        attach();
        new MutationObserver(() => { attach(); schedule(); })
            .observe(document.documentElement, { childList: true, subtree: true });
    })();
    """
}

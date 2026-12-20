enum MusicObserverScript {
    nonisolated static let source = """
    (function() {
        'use strict';
        if (window.__musik) return;
        const bridge = window.webkit.messageHandlers.singletonPlayer;
        function post(type, body) {
            const token = window.__musikLoad ? window.__musikLoad.token : '';
            try { bridge.postMessage(Object.assign({ type: type, token: token }, body || {})); } catch (_) {}
        }
        const wantsPlayback = () => !!(window.__musikLoad && window.__musikLoad.playing);
        const currentVideo = () => document.querySelector('video');
        \(MusicPlayerLookupScript.source)
        \(PlaybackAdDetectionScript.detection)
        \(PlaybackAdDetectionScript.observation)
        const refreshAdObserver = observeAdStateChanges(() => sendState(true));

        let autoplayAttempts = 0;
        let autoplayTimer = null;
        function recoverAutoplay(useButton) {
            const video = currentVideo();
            clearTimeout(autoplayTimer);
            if (!video || !wantsPlayback() || !video.paused || autoplayAttempts >= 5) return;
            autoplayAttempts += 1;
            const button = useButton ? __musikBarElement('playPause') : null;
            try {
                if (button) {
                    button.click();
                } else {
                    const result = video.play();
                    if (result && typeof result.catch === 'function') result.catch(() => {});
                }
            } catch (_) {}
            autoplayTimer = setTimeout(() => recoverAutoplay(false), 250);
        }

        let enforcingVolume = false;
        function enforceVolume() {
            const target = window.__musikTargetVolume;
            const video = currentVideo();
            if (!video || typeof target !== 'number' || Math.abs(video.volume - target) <= 0.01) return;
            enforcingVolume = true;
            video.volume = target;
            const level = Math.round(target * 100);
            const player = document.querySelector('ytmusic-player');
            const moviePlayer = document.getElementById('movie_player');
            try { if (player && player.playerApi) player.playerApi.setVolume(level); } catch (_) {}
            try { if (moviePlayer && moviePlayer.setVolume) moviePlayer.setVolume(level); } catch (_) {}
            setTimeout(() => { enforcingVolume = false; }, 50);
        }

        function rememberIdentity(video) {
            const videoId = __musikVideoId();
            const source = video.currentSrc || video.src || '';
            if (!videoId || video.ended || videoId === video.__musikBoundVideoId) return;
            if (source !== video.__musikBoundSource || !video.__musikBoundVideoId || !isAdShowing()) {
                video.__musikBoundVideoId = videoId;
                video.__musikBoundSource = source;
            }
        }

        function readState() {
            const video = currentVideo();
            if (video) rememberIdentity(video);
            const bar = __musikPlayerBar();
            const data = __musikPlayerData() || {};
            const progressBar = document.querySelector('#progress-bar');
            const barValue = name => progressBar ? Number(progressBar.getAttribute(name)) : Number.NaN;
            const ready = !!(video && video.currentSrc && video.readyState >= 1);
            const barTitle = __musikText(__musikBarElement('title', bar));
            const playerTitle = typeof data.title === 'string' ? data.title.trim() : '';
            const playerArtist = typeof data.author === 'string' ? data.author.trim() : '';
            const thumbnail = __musikBarElement('thumbnail', bar);
            return {
                videoId: __musikVideoId(),
                isPlaying: !!video && !video.paused,
                progress: ready && isFinite(video.currentTime) ? video.currentTime
                    : (isFinite(barValue('value')) ? barValue('value') : 0),
                duration: ready && video.duration > 0 && isFinite(video.duration) ? video.duration
                    : (barValue('aria-valuemax') > 0 ? barValue('aria-valuemax') : 0),
                isAd: isAdShowing(),
                hasReadyMedia: ready,
                title: playerTitle || barTitle,
                artist: playerArtist || __musikText(__musikBarElement('byline', bar)),
                thumbnailUrl: thumbnail && thumbnail.getAttribute('src') ? thumbnail.src : '',
                playbackRate: video && isFinite(video.playbackRate) ? video.playbackRate : 1
            };
        }

        let lastStateAt = 0;
        let trailingState = null;
        function sendState(force) {
            const elapsed = Date.now() - lastStateAt;
            if (!force && elapsed < 500) {
                if (!trailingState) trailingState = setTimeout(() => sendState(true), 500 - elapsed);
                return;
            }
            clearTimeout(trailingState);
            trailingState = null;
            lastStateAt = Date.now();
            try { post('STATE_UPDATE', readState()); } catch (_) {}
        }

        let pollTimer = null;
        function startPolling() {
            if (pollTimer) return;
            sendState(true);
            pollTimer = setInterval(() => sendState(false), 1000);
        }
        function stopPolling() {
            clearInterval(pollTimer);
            pollTimer = null;
            sendState(true);
        }

        let airPlayConnected = null;
        function sendAirPlay() {
            const video = currentVideo();
            const connected = !!(video && video.webkitCurrentPlaybackTargetIsWireless);
            if (connected === airPlayConnected) return;
            airPlayConnected = connected;
            post('AIRPLAY_STATUS', { isConnected: connected });
        }

        function attach() {
            refreshAdObserver();
            sendAirPlay();
            const video = currentVideo();
            if (!video || video.__musikObserved) return;
            video.__musikObserved = true;
            const on = (names, handler) => names.split(' ').forEach(name => video.addEventListener(name, handler));
            on('play playing', startPolling);
            on('playing', () => {
                autoplayAttempts = 0;
                rememberIdentity(video);
                enforceVolume();
            });
            on('pause', stopPolling);
            on('ended', () => {
                if (video !== currentVideo() || !video.ended || isAdShowing()) return;
                post('TRACK_ENDED', { videoId: video.__musikBoundVideoId || __musikVideoId() });
                stopPolling();
            });
            on('waiting loadedmetadata loadeddata canplay canplaythrough', () => sendState(true));
            on('seeked', () => sendState(true));
            on('ratechange', () => sendState(true));
            on('timeupdate', () => { rememberIdentity(video); sendState(false); });
            on('volumechange', () => { if (!enforcingVolume) enforceVolume(); });
            on('loadedmetadata loadeddata', enforceVolume);
            on('canplay', () => { enforceVolume(); recoverAutoplay(true); });
            on('webkitcurrentplaybacktargetiswirelesschanged', sendAirPlay);
            if (video.currentSrc || video.src) sendState(true);
            if (video.readyState >= 3) recoverAutoplay(true);
            let burst = 0;
            const burstTimer = setInterval(() => {
                enforceVolume();
                if (++burst >= 15) clearInterval(burstTimer);
            }, 200);
            if (!video.paused) startPolling();
        }

        function observePlayerBar() {
            const bar = __musikPlayerBar();
            if (!bar) {
                setTimeout(observePlayerBar, 500);
                return;
            }
            let pending = null;
            new MutationObserver(() => {
                if (pending) return;
                pending = setTimeout(() => { pending = null; sendState(false); }, 100);
            }).observe(bar, {
                attributes: true, characterData: true, childList: true, subtree: true,
                attributeFilter: ['title', 'aria-label', 'value', 'aria-valuemax']
            });
            sendState(true);
        }

        window.__musik = {
            play() {
                window.__musikAudioOutput?.prepare();
                autoplayAttempts = 0;
                recoverAutoplay(false);
            },
            enforceVolume: enforceVolume
        };

        function start() {
            attach();
            new MutationObserver(() => attach()).observe(document.body, { childList: true, subtree: true });
            observePlayerBar();
        }
        if (document.readyState === 'loading') {
            document.addEventListener('DOMContentLoaded', start);
        } else {
            start();
        }
    })();
    """
}

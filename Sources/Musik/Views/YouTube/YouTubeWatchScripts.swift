import Foundation

enum YouTubeWatchScripts {
    static func clampedVolume(_ volume: Double) -> Double {
        volume.isFinite ? min(max(volume, 0), 1) : 1
    }

    static func clampedPlaybackRate(_ rate: Double) -> Double {
        rate.isFinite ? min(max(rate, 0.25), 2) : 1
    }

    static func bootstrap(volume: Double, seek: Double?, seekVideoId: String?) -> String {
        var script = """
        (function() {
            try {
                const key = '\(WebPlaybackDocumentGeneration.urlQueryKey)';
                const raw = new URLSearchParams(window.location.search).get(key)
                    || new URLSearchParams(window.location.hash.replace(/^#/, '')).get(key);
                const value = raw ? Number(raw) : Number.NaN;
                window.__musikDocumentGeneration = Number.isSafeInteger(value) && value >= 0 ? value : -1;
            } catch (e) {
                window.__musikDocumentGeneration = -1;
            }
        })();
        window.__musikNativePausePending = false;
        window.__musikTargetVolume = \(Self.clampedVolume(volume));
        \(YouTubeAudioGuardScript.source)
        """
        if let seek, seek.isFinite, seek >= 0 {
            let videoId = WebPlaybackDocumentGeneration.javaScriptStringLiteral(seekVideoId)
            script += "\nwindow.__musikSeek = { target: \(seek), videoId: \(videoId) };"
        }
        return script
    }

    static func playbackRate(_ rate: Double) -> String {
        """
        (function() {
            'use strict';
            window.__musikTargetPlaybackRate = \(self.clampedPlaybackRate(rate));
            function rate() {
                const value = window.__musikTargetPlaybackRate;
                return typeof value === 'number' && Number.isFinite(value) ? value : 1;
            }
            function apply(media) {
                if (!media || typeof media.playbackRate !== 'number') { return; }
                try { if (Math.abs(media.playbackRate - rate()) > 0.001) { media.playbackRate = rate(); } } catch (e) {}
            }
            if (typeof window.__musikApplyPlaybackRateToAllMedia !== 'function') {
                window.__musikApplyPlaybackRateToAllMedia = function() {
                    const player = document.getElementById('movie_player');
                    try {
                        if (player && typeof player.setPlaybackRate === 'function'
                            && (typeof player.getPlaybackRate !== 'function'
                                || Math.abs(Number(player.getPlaybackRate()) - rate()) > 0.001)) {
                            player.setPlaybackRate(rate());
                        }
                    } catch (e) {}
                    if (typeof document.querySelectorAll === 'function') { document.querySelectorAll('video, audio').forEach(apply); }
                };
                if (typeof document.addEventListener === 'function') {
                    ['loadedmetadata', 'play', 'playing', 'ratechange'].forEach(function(name) {
                        document.addEventListener(name, function(event) { apply(event.target); }, true);
                    });
                }
            }
            window.__musikApplyPlaybackRateToAllMedia();
        })();
        """
    }

    static let blackout = """
    (function() {
        const style = document.createElement('style');
        style.id = 'musik-yt-blackout';
        style.textContent = 'html, body { background: #000 !important; } html *, body * { visibility: hidden !important; }';
        document.documentElement.appendChild(style);
    })();
    """

    static let revealInterstitial = """
    (function() {
        try { if (typeof window.__musikStopYTExtraction === 'function') { window.__musikStopYTExtraction(); } } catch (e) {}
        ['musik-yt-blackout', 'musik-yt-video-style'].forEach(function(id) {
            const style = document.getElementById(id);
            if (style && style.parentNode) { style.parentNode.removeChild(style); }
        });
    })();
    """

    static let fullscreenRedirect = """
    (function() {
        'use strict';
        const bridge = window.webkit.messageHandlers.youtubePlayer;
        function redirect() {
            const activation = window.navigator && window.navigator.userActivation;
            if (activation && !activation.isActive) {
                return Promise.reject(new TypeError('Full screen requires a user gesture'));
            }
            bridge.postMessage({ type: 'TOGGLE_FULLSCREEN', documentGeneration: window.__musikDocumentGeneration });
            return Promise.resolve();
        }
        ['requestFullscreen', 'webkitRequestFullscreen', 'webkitRequestFullScreen'].forEach(function(name) {
            if (typeof Element.prototype[name] === 'function') { Element.prototype[name] = redirect; }
        });
    })();
    """

    static let extraction = """
    (function() {
        'use strict';
        const css = `
            html, body, * { visibility: hidden !important; }
            .musik-visible {
                visibility: visible !important; opacity: 1 !important; padding: 0 !important; margin: 0 !important;
                background: #000 !important; width: 100vw !important; height: 100vh !important;
                position: fixed !important; top: 0 !important; left: 0 !important; overflow: visible !important;
            }
            video.musik-visible { z-index: 2147483647 !important; object-fit: contain !important; }
            .ytp-caption-window-container, .ytp-caption-window-container *, .caption-window, .caption-window * {
                visibility: visible !important; z-index: 2147483647 !important;
            }
            .caption-window.ytp-caption-window-bottom { bottom: 4% !important; top: auto !important; margin-bottom: 0 !important; }
            .ytp-chrome-bottom, .ytp-chrome-top, .ytp-gradient-bottom, .ytp-gradient-top, .ytp-ce-element,
            .ytp-cards-teaser, .ytp-pause-overlay, .ytp-endscreen-content { display: none !important; }
            html, body, #movie_player, #movie_player *, video { cursor: auto !important; }
            html, body { background: #000 !important; overflow: hidden !important; visibility: visible !important; }
        `;
        const state = { active: false, observer: null, markedObserver: null, marked: [], frame: null, remaining: 0 };
        function markAncestors() {
            const video = document.querySelector('#movie_player video') || document.querySelector('video');
            if (!video) { return; }
            const chain = [];
            for (let node = video; node && node !== document.documentElement; node = node.parentElement) { chain.push(node); }
            document.querySelectorAll('.musik-visible').forEach(function(el) {
                if (chain.indexOf(el) === -1) { el.classList.remove('musik-visible'); }
            });
            chain.forEach(function(el) { el.classList.add('musik-visible'); });
            state.marked = chain;
            if (!state.markedObserver) { return; }
            state.markedObserver.disconnect();
            chain.forEach(function(el) {
                state.markedObserver.observe(el, { attributes: true, attributeFilter: ['class', 'style', 'hidden'] });
            });
        }
        function enforce(frames) {
            if (!state.active) { return; }
            state.remaining = Math.max(state.remaining, frames);
            if (state.frame !== null) { return; }
            state.frame = requestAnimationFrame(function() {
                state.frame = null;
                if (!state.active) { return; }
                markAncestors();
                state.remaining -= 1;
                if (state.remaining > 0) { enforce(0); }
            });
        }
        function stop() {
            state.active = false;
            state.remaining = 0;
            [state.observer, state.markedObserver].forEach(function(observer) { if (observer) { observer.disconnect(); } });
            state.observer = null;
            state.markedObserver = null;
            state.marked = [];
            if (state.frame !== null && typeof cancelAnimationFrame === 'function') { cancelAnimationFrame(state.frame); }
            state.frame = null;
            document.querySelectorAll('.musik-visible').forEach(function(el) { el.classList.remove('musik-visible'); });
        }
        window.__musikStopYTExtraction = stop;
        window.__musikExtractVideo = function() {
            stop();
            let style = document.getElementById('musik-yt-video-style');
            if (!style) {
                style = document.createElement('style');
                style.id = 'musik-yt-video-style';
                document.head.appendChild(style);
            }
            style.textContent = css;
            state.active = true;
            if (typeof MutationObserver === 'function' && (document.documentElement || document.body)) {
                state.observer = new MutationObserver(function() { enforce(6); });
                state.observer.observe(document.documentElement || document.body, { childList: true, subtree: true });
                state.markedObserver = new MutationObserver(function() { enforce(1); });
            }
            enforce(12);
            return { success: true };
        };
        window.__musikExtractVideo();
    })();
    """
}

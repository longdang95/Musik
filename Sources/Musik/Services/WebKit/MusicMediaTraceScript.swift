enum MusicMediaTraceScript {
    nonisolated static let source = """
    (function() {
      if (window.__musikTrace) return;
      const started = performance.now();
      const events = window.__musikTrace = [];
      function log(name, detail) {
        if (events.length < 120) events.push(Math.round(performance.now() - started) + 'ms ' + name + (detail ? ' ' + detail : ''));
      }
      function describe(address) {
        try {
          const url = new URL(address, location.href);
          if (url.hostname.endsWith('googlevideo.com')) {
            const p = url.searchParams;
            return 'media itag=' + (p.get('itag') || '-') + ' client=' + (p.get('c') || '-') + ' sabr=' + (p.get('sabr') || '-') + ' pot=' + p.has('pot');
          }
          if (url.pathname.endsWith('/youtubei/v1/player')) return 'player-api';
        } catch (_) {}
        return null;
      }
      let h264Only = false;
      try { h264Only = sessionStorage.getItem('__musikH264Only') === '1'; } catch (_) {}
      if (h264Only) {
        log('h264-only');
        const refused = mime => /av01|vp9|vp09/.test(String(mime));
        ['MediaSource', 'ManagedMediaSource'].forEach(name => {
          const type = window[name];
          if (!type || !Object.prototype.hasOwnProperty.call(type, 'isTypeSupported')) return;
          const original = type.isTypeSupported;
          type.isTypeSupported = function(mime) { return !refused(mime) && original.call(this, mime); };
        });
        const canPlay = HTMLMediaElement.prototype.canPlayType;
        HTMLMediaElement.prototype.canPlayType = function(mime) { return refused(mime) ? '' : canPlay.call(this, mime); };
        const capabilities = navigator.mediaCapabilities;
        if (capabilities && capabilities.decodingInfo) {
          const decodingInfo = capabilities.decodingInfo.bind(capabilities);
          capabilities.decodingInfo = config => decodingInfo(config).then(info => config && config.video && refused(config.video.contentType)
            ? { supported: false, smooth: false, powerEfficient: false } : info);
        }
      }
      const originalFetch = window.fetch;
      if (originalFetch) window.fetch = function(input) {
        const label = describe(typeof input === 'string' ? input : (input && (input.url || input.href)) || '');
        const result = originalFetch.apply(this, arguments);
        if (label) result.then(
          r => log('fetch', label + ' status=' + r.status + ' type=' + (r.headers.get('content-type') || '-') + ' length=' + (r.headers.get('content-length') || '-')),
          e => log('fetch-failed', label + ' ' + (e && e.name)));
        return result;
      };
      const originalOpen = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function(method, address) {
        const label = describe(String(address));
        if (label) this.addEventListener('loadend', () => log('xhr', label + ' status=' + this.status));
        return originalOpen.apply(this, arguments);
      };
      ['MediaSource', 'ManagedMediaSource'].forEach(name => {
        const type = window[name];
        if (!type || !Object.prototype.hasOwnProperty.call(type.prototype, 'addSourceBuffer')) return;
        const original = type.prototype.addSourceBuffer;
        type.prototype.addSourceBuffer = function(mime) {
          try {
            const buffer = original.apply(this, arguments);
            log('source-buffer', name + ' ' + mime);
            buffer.addEventListener('error', () => log('source-buffer-error', mime));
            return buffer;
          } catch (e) {
            log('source-buffer-threw', name + ' ' + mime + ' ' + (e && e.name));
            throw e;
          }
        };
      });
      ['loadstart', 'loadedmetadata', 'canplay', 'playing', 'pause', 'emptied', 'abort', 'stalled', 'encrypted', 'error'].forEach(name => {
        document.addEventListener(name, event => {
          const v = event.target;
          if (!v || v.tagName !== 'VIDEO') return;
          log(name, 'ready=' + v.readyState + ' t=' + Math.round(v.currentTime * 10) / 10 + (v.error ? ' code=' + v.error.code + ' ' + String(v.error.message).slice(0, 80) : ''));
        }, true);
      });
      const timer = setInterval(() => {
        const api = document.getElementById('movie_player');
        if (!api || typeof api.addEventListener !== 'function') return;
        clearInterval(timer);
        api.addEventListener('onError', e => log('player-error', String(typeof e === 'object' && e ? e.data : e)));
        api.addEventListener('onStateChange', e => log('player-state', String(typeof e === 'object' && e ? e.data : e)));
      }, 50);
    })();
    """

    nonisolated static let report = """
    (function() {
      const api = document.getElementById('movie_player');
      const events = window.__musikTrace ? window.__musikTrace.splice(0) : [];
      let streams = null;
      try {
        const response = api.getPlayerResponse();
        const data = response.streamingData || {};
        const formats = (data.adaptiveFormats || []).concat(data.formats || []);
        streams = {
          keys: Object.keys(data).join(','),
          formats: formats.map(f => f.itag + '/' + String(f.mimeType).replace(/ codecs=/, '').slice(0, 34) + (f.drmFamilies ? '/drm' : '')).join(' '),
          type: (response.videoDetails || {}).musicVideoType || null
        };
      } catch (_) {}
      let preferences = [];
      try { preferences = Object.keys(localStorage).filter(k => /^yt-player|^ytmusic|quality/.test(k)).map(k => k + '=' + (/quality|bandwidth|av1|volume/.test(k) ? String(localStorage.getItem(k)).slice(0, 90) : '(set)')); } catch (_) {}
      const cfg = window.ytcfg && ytcfg.get ? ytcfg : null;
      return JSON.stringify({
        events: events, streams: streams, preferences: preferences.slice(0, 20),
        signedIn: cfg ? !!cfg.get('LOGGED_IN') : null,
        premium: cfg ? cfg.get('IS_SUBSCRIBER') : null,
        managedMediaSource: 'ManagedMediaSource' in window, mediaSource: 'MediaSource' in window,
        quality: api && api.getPlaybackQuality ? api.getPlaybackQuality() : null
      });
    })()
    """
}

# ADR-0064: Live equalizer in the Dynamic Island

## Status

Accepted

## Context

The collapsed Dynamic Island plays the selected equalizer style while music is playing. Its default,
Classic Bars, used the shared `NowPlayingIndicator`: three bars animated by fixed Core Animation
keyframes that did not follow the music. The island needs bars that track the actual spectral
levels of the song.

Web playback never enters the app process: it plays through WebKit's GPU process
([ADR-0017](0017-equalizer.md)). Native playback ([ADR-0058](0058-experimental-native-audio.md))
plays from the app process itself. Web Audio analysis of the media element is not reliable for
protected media, so the spectrum has to come from Core Audio, as the equalizer does.

## Decision

### Band count

- `DynamicIslandEqualizerStyle` pairs the selected skin with the bar count and decides how many bands
  are analyzed and how wide the indicator is. Classic Bars, Spectrum, Mirror, Dots, LED Segments and
  Tube Glow use the Number of Bars setting, 10 to 30, with 10 as the default. Wave, Pulse Ring, VU
  Needle and Oscilloscope have no bars to count, so they keep seven bands in a 16 pt indicator, and
  Settings hides the slider for them.
- Each bar is its own band of the spectrum; bars are never repeated or interpolated from fewer bands.
  A change of band count therefore needs a new analyzer. The view stops the capture and shows the
  fallback animation with the new count at once, then starts capturing again two seconds after the
  last change, so dragging the slider does not create a process tap at every step.

### Spectrum analysis

- `AudioSpectrumAnalyzer` turns mono-mixed float samples into log-spaced band levels from
  50 Hz to 12 kHz using a 1024-point Hann-windowed FFT (512-sample hop), a -64 to -10 dB scale, and
  a 2.5 dB/octave tilt. With many bars the lowest bands are narrower than one FFT bin, so they blend
  the two nearest bins and still move separately. Attack and release smoothing keeps the bars responsive without jitter.
- Analysis runs on the Core Audio I/O callback without allocating. `AudioSpectrumLevels` is a
  fixed-size value of up to 32 bands published through an `OSAllocatedUnfairLock` with a non-blocking try-lock.

### Audio capture

- `AudioSpectrumTap` creates a `ProcessTap` with the `visualizer` purpose for the player that is
  making the sound: Musik itself for native playback, or its own WebKit processes for the web player.
  The two are never mixed, because the equalizer plays its processed copy of the web audio from
  Musik. Each capture attempt picks the source again.
- A native seek or rebuffer briefly reports buffering. The island keeps its bars and lyric line
  through it, so the tap is not rebuilt for every seek.
- The `visualizer` purpose uses `.unmuted` mute behavior so playback continues to the hardware,
  zeroes the aggregate device's output buffers, and uses its own aggregate UID prefix so start,
  stop, and orphan cleanup cannot interfere with the equalizer tap.
- Capture uses the existing Screen & System Audio Recording permission. The view never opens a
  permission prompt; Settings > Music > Dynamic Island shows a Permission needed row with a link to
  System Settings while the live equalizer is selected without access. Denial, a missing audio
  source, or the moment before the tap observes audio falls back to the looping per-band keyframes
  from `DynamicIslandEqualizerLevels`, which run in Core Animation.
- The tap lives only while the equalizer view is in its window. Paused playback keeps the speaker
  icon, and Reduce Motion keeps a still frame without starting capture. If the tap observes no audio
  within eight seconds, stops publishing for 2.5 seconds after an output-device change, or publishes
  only silence for eight seconds after a WebKit restart, the view stops it, restores the fallback
  animation, and retries.

### Rendering

- `DynamicIslandEqualizer` uses `DynamicIslandAudioBarsView` for every equalizer style while music
  is playing. `DynamicIslandLiveEqualizerRenderer` maps the live bands onto each theme:
  Classic Bars, Spectrum and Mirror use a vertical bar per band, and Spectrum spreads one rainbow
  across them; Dots uses a moving dot per band; LED Segments lights a column of four cells per band;
  Tube Glow uses a filament per band; Wave and Oscilloscope trace their seven bands; VU Needle lights
  seven ticks and moves the needle by their average; Pulse Ring uses seven orbiting dots around a
  level-driven core.
- While capture is live, a main-actor task samples the published levels at 30 Hz and updates the
  theme layers directly, without SwiftUI layout or animation ticks. The synthetic fallback stays on
  the `DynamicIslandEqualizerLayers` Core Animation keyframes and needs no per-frame main-actor work.
- The playlist row keeps the shared three-bar `NowPlayingIndicator`.

## Consequences

### Positive

- Every island equalizer theme follows the bass, mids, and highs of the music being played.
- The equalizer tap and the visualizer tap are independent, so either can start or stop without
  disrupting the other.
- The bars remain lively when capture permission or an audio source is unavailable.

### Negative

- Live tracking needs Screen & System Audio Recording permission; until it is granted the bars use
  the synthetic fallback.
- While the island is playing with permission, a second process tap and a 30 Hz main-actor layer
  update run for as long as the view is visible. This live path is an audio-driven exception to the
  Core Animation-only rule in [ADR-0040](0040-core-animation-for-repeating-animations.md); the
  fallback remains Core Animation.

## Later changes

- The capture's start, retry and timeout logic moved from the view to `AudioSpectrumMonitor`, and
  orphan cleanup now spares devices in use, so the Winamp visualizer can run alongside the island
  ([ADR-0068](0068-winamp-visualizer.md)).

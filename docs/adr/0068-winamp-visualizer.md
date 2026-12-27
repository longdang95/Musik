# ADR-0068: Winamp visualizer

## Status

Accepted

## Context

The Winamp player ([ADR-0067](0067-winamp-player.md)) has a 76×16 display that shows bars or an
oscilloscope. The Dynamic Island equalizer ([ADR-0064](0064-live-dynamic-island-equalizer.md))
already captures the music and can be on screen at the same time.

Starting a capture first removed every aggregate device with the same UID prefix, to clear leftovers.
It could not tell a leftover from a device in use, so a second visualizer would have destroyed the
first one's device. The first would then have retried and destroyed the second's.

## Decision

**Cleanup spares live devices.** `AggregateDeviceRegistry` holds the UID of every aggregate device
the app is using. A UID is claimed before its device is created and released after it is destroyed.
Cleanup removes devices that have the prefix and are not in the registry. This holds for any number
of captures, with no need for a prefix per view.

**Each view has its own capture.** Sharing one would mean one band count for both, and counting users
to know when to stop. The cost is a second tap and FFT while both are visible.

**One state machine.** `AudioSpectrumMonitor` starts, retries and gives up on a capture, with the
timing from ADR-0064. The island and the Winamp visualizer both use it. It never captures without
permission and never asks for it.

**The analyzer also publishes a waveform:** 76 of the latest samples, in a fixed-size value, so the
audio callback still allocates nothing.

**Whole images at skin resolution.** `WinampVisualizerRenderer` turns one spectrum state into a 76×16
image in the skin's visualizer colors, and one layer scales it without smoothing. The live path makes
an image 30 times a second. The fallback feeds the same renderer made-up levels and samples, and
plays the result as one repeating Core Animation keyframe animation on the layer's contents
([ADR-0040](0040-core-animation-for-repeating-animations.md)).

**Work follows the window's occlusion state.** AppKit reports a hidden app, a minimized, closed or
fully covered window and another space through this one state. The view stops the capture and removes
the animation when the window isn't visible, and starts again when it is. It also starts again after
moving between windows, which happens when a theme changes the window's style.

## Consequences

- When playback is paused or stopped, or the mode is off, the display is empty and shows the skin's
  own artwork.
- Reduce Motion shows one still image.
- Without the recording permission the fallback looks like a live display, so the player menu shows
  "Visualizer: Permission needed" with a link to System Settings unless the visualizer is off.
- The mode is saved with the other settings and is the same for every skin.
- A change to the capture timing affects both visualizers.

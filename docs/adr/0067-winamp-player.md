# ADR-0067: Winamp player in the mini player window

## Status

Accepted

## Context

While a skin is active, the mini player becomes a Winamp player drawn from the skin's images
([ADR-0066](0066-themes-and-winamp-skins.md)). The mini player window also hosts the playback web
view, restores the main window and follows the keep-on-top setting. None of that may change with the
theme, and music must keep playing when the theme changes with the window open.

## Decision

**One window, two contents.** `MiniPlayerContent` is either a standard panel or a Winamp layout and
gives the window its size, size limits and style. The controller reads it from the theme store and
the player. `MiniPlayerWindow` swaps only the visible player. The hidden playback host stays outside
that branch, so a theme change doesn't rebuild it.

**The Winamp player is borderless.** AppKit rounds the corners of a titled window, which would cut
into the skin. The style mask changes on the open window instead of creating a new one. AppKit moves
the content out of the window and back while it does this; a web view in a test window kept its audio
clock running throughout. A borderless window can't become key, close or minimize by default, so
`MiniPlayerHostWindow` restores these.

**Theme changes keep the top left corner**, then move the window just far enough to fit the screen
that holds most of it. Other size changes keep their top edge and are not moved.

**A model at skin coordinates.** `WinampPlayer` takes presses, drags and releases in original skin
pixels and calls `PlayerService`. It reads playback state on demand and stores only which button is
held. Controls are values made of a frame, optional images and a `PlayerControl`, so the Winamp
player shares labels and actions with the other players. A button acts on release, and only if the
pointer is still over it.

**One view receives the mouse.** An AppKit view over the image forwards events to the model, accepts
the first click and stops the window from moving by its background, so only the title bar drags it.
VoiceOver gets one element per control from SwiftUI.

**One menu for what the skin has no buttons for.** Like, Dislike, Lyrics, AirPlay and Theme are
values on the model, shown as a native menu by a right-click or the top-left button. AirPlay opens
the same picker as the other players, anchored to that button. Lyrics open in the main window, which
switches to the Music Experience first.

**One image, scaled by a whole number.** The sprites are drawn into a 275×116 image, shown at twice
the size with nearest-neighbor scaling.

## Consequences

- Play always plays, and Pause toggles, as in Winamp.
- The stop image is shown when nothing is loaded, when playback has ended and when a paused song is
  at its start.
- Double-clicking the title bar does nothing, since windowshade mode isn't supported.
- The Winamp player never touches the YouTube Experience.

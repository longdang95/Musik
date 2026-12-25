# ADR-0063: Dynamic Island player on the external display

## Status

Accepted. Adds a surface to the lyrics timeline described in
[ADR-0056](0056-native-playback-signals.md), and replaces the request identity check in
[ADR-0012](0012-synced-lyrics-architecture.md) with one shared lookup per song.

## Context

The mini player floats over other windows, so it covers work. On a large external display the
middle of the menu bar is usually empty, and it is visible while another app is in front.

macOS has no public API for a Dynamic Island. A status item cannot be used instead: the system
places it on the right, shows it on every display, and limits its size. `NSScreen.main` is the
display with keyboard focus, so it cannot identify the external display either.

## Decision

### Window

- `DynamicIslandWindowController` owns one borderless, non-activating `NSPanel` at status bar
  level. It never becomes key, so using it leaves the front app active.
- `DynamicIslandDisplay.preferred(in:)` picks the largest external display, and the built-in
  display only when it is alone. The choice is made again whenever the displays change. On a
  display with a notch the island wraps the notch and opens below it.
- The panel may join every Space and full-screen apps, with the same collection behavior as the mini
  player. It opts out of `canHide`, so hiding Musik with ⌘H does not hide it.
- The panel always has the size of the open island, and SwiftUI animates the shape inside it.
  Clicks on fully transparent pixels go to the window below. The island and the gap above it have a
  1% black fill so that they receive the pointer.
- The panel extends 1 pt past the top of the screen. The topmost point of a window receives no
  events, so without the overlap a pointer pushed against the screen edge would miss the island.
- `PlayerService.isDynamicIslandVisible` drives the panel through `PlaybackWindows`. It is
  independent of the main window and the mini player, is not restored at launch, and is cleared by
  `PlayerPresentation.reset()` and when the app switches away from music.
- The button is `PlayerBarControl.dynamicIsland`, last in the player bar, and can be hidden like
  the other controls.

### Bitrate in the open island

- The open island shows the bitrate of the current native stream after the artist, for example
  "256 kbps". A long artist name is shortened so the number stays readable. YouTube's web player
  does not report a bitrate, so songs playing in WebKit show none.

### Views, likes, and comments in the open island

- The open island shows the song's view, like, and comment counts under the artist. A count that
  YouTube does not give, such as hidden likes or disabled comments, is left out.
- `SongCountsService` reads all three from the regular YouTube `next` response for the playing
  recording. It asks only while the island is open, and keeps the latest song's counts, so opening the
  island again for the same song does not ask again. A failed
  request shows nothing and is tried again the next time the island opens.
- YouTube returns the like button's word instead of a number when a song has no like count, so only
  text with a digit is shown. The view count is only reliable as a full number, which Musik shortens
  and rounds down as YouTube does, in the language the other two counts arrive in.

### Lyrics in the collapsed island

- While music plays, the collapsed island shows the synced line being sung. The song title is shown
  during the intro, breaks of 3 seconds or longer, pauses, ads, and loading, and for songs without
  synced lyrics. A shorter break, whether a blank line or a gap between two lines, keeps the line
  before it, so the title does not flash between lines.
- The lyrics panel does not need to be open. The island calls `SyncedLyricsService.load(_:client:)`
  for each track and holds its own lease on `SyncedLyricsTimeline`. Closing the panel removes its
  content view, which is what releases the lease. A song opened from a link starts with a
  placeholder title, so the island waits for the real one before it looks up lyrics.
- The service runs one lookup at a time, keyed by the song's `LyricsSearchInfo`, and every view that
  asks for that song shares it. The lookup belongs to the service: closing the view that asked
  first does not stop it, and asking for another song cancels it. Otherwise closing the lyrics panel
  during a lookup would leave the previous song's lyrics in the island.
- `SyncedLyricsService.sungLine(for:)` returns a line only if the lyrics were looked up for the
  current song and the timeline follows them. New lyrics are published before views pass them to the
  timeline with `follow(_:)`, and until then the published position is out of date. It reads that
  position before any early return, because a view that skipped the read would not be updated when
  the timeline catches up.
- A new line enters from the top and the old one leaves at the bottom. With Reduce Motion they
  cross-fade.
- The width fits the longest line of the song, between 240 and 380 pt, so it changes once per song
  and not with every line.
- A display with a notch shows no lyrics, because the notch covers the middle of the island. There
  the island does not look them up and holds no lease.

## Consequences

### Positive

- Playback and lyrics stay visible and controllable without covering or deactivating the front app.
- The lyrics panels and the island share one lookup and one way of following lyrics,
  `followsLyrics()`.

### Negative

- While the island is shown, lyrics for every song are requested from YouTube Music and LRCLIB,
  even if the lyrics panel is never opened. Turning off "Enable Synced Lyrics" stops this.
- The island covers up to 380 pt of the menu bar. On a small external display it can hide menu
  titles of an app with many menus.
- It can also cover the top center of a full-screen app until it is hidden.

## Appearance settings

Settings > Music > Dynamic Island holds the island's visibility switch and its appearance:
background color, text color, lyrics size, font style, and the style of the equalizer
animation in the collapsed pill. `SettingsManager.dynamicIslandAppearance` stores them
together. The collapsed width is measured with the chosen font, so larger or monospaced
text widens the pill instead of being clipped.

All ten equalizer styles use the live audio equalizer described in
[ADR-0064](0064-live-dynamic-island-equalizer.md), with each style mapping the bands to its own
layers. The styles made of bars also have a Number of Bars slider, from 10 to 30. More bars widen the
collapsed island instead of thinning the bars or taking room from the lyric line. Around a notch both
sides grow, so the island stays centered on it. The open island is never narrower than the collapsed
one; otherwise a pointer at the edge would leave it as it opened, closing it again. When capture permission or audio is unavailable, they fall back to the synthetic Core
Animation keyframes; the island stays on screen nearly all the time, so the fallback avoids a
SwiftUI timeline redrawing the panel on every frame. Every style shows the speaker icon while
paused and a still frame when Reduce Motion is on.

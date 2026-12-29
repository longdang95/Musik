# ADR-0074: One text size per area

## Status

Accepted

## Context

Song rows, the sidebar, the queue and the lyrics had fixed fonts and heights. People who want bigger text need it in
some places more than others, in Default as well as under a skin. A skin draws its playlist and lyrics with a pixel
font that has one size.

## Decision

**Settings → Themes has one size for each of four areas:** song lists, search results, the sidebar, and the queue
with the lyrics. `SettingsManager.textSizes` holds the four as one value, saved under one key per area. A saved
value the app doesn't know counts as Standard, and stays saved until that area's size is changed, because only the areas
that changed are written.

**A page sets its size once, and its rows read it from the environment.** `textSize(_:)` reads the setting and
publishes `\.textMetrics`. Shared rows such as `SongListRow` and the song table therefore follow the page they are on.
Views without `textSize` stay at Standard, which keeps the YouTube sidebar, the full-screen player and the player bar
as they were.

**`TextMetrics` turns today's numbers into the chosen size.** Fonts, row heights, column widths and symbols all go
through it, and Standard returns them unchanged. A table's number and time columns scale the text and keep their
padding, so the text fits at every size. The sidebar applies it on top of the system's sidebar icon size.

**The Winamp left column has its own metrics**, because its text is placed in skin points and hit-tested by hand.
`WinampTextMetrics` gives the row height, line gap and font, and only the main window uses the setting. Standard draws
the skin's pixel font. The other sizes use the system font in the skin's colors, since scaled pixels would be either
blurred or limited to whole steps. At those sizes a row reads "Song - Artist", on screen and for VoiceOver, because
bigger text would cut the title off. Standard and the mini player keep Winamp's "Artist - Song". The metrics are part
of the cached lyrics layout's key.

**A new size keeps the reader's place.** A playing song or current line that was in view stays there; if a song is
listed twice, that is the copy in view. Otherwise a page and Default's queue keep their middle row, the Winamp
playlist its first row, and unsynced lyrics the same relative position. SwiftUI can report what is visible at the new
size before the change of size itself arrives, so `ValueBeforeResize` remembers the last value from the old size. The
scroll is repeated for a quarter of a second, because a lazy stack first places rows with estimated heights, and stops
when the user scrolls. Default's queue is a `List`, which doesn't report visible rows, so it asks its table view.

## Consequences

- A new page with songs needs `textSize`, and `keepsRowsInView` with `scrollTargetLayout` if it is long. If its rows are
  nested, like the artist page's, each one needs `reportsVisibility` instead.
- A fixed font or height inside one of the areas has to go through `TextMetrics`, or it stays behind.
- Default's queue and lyrics panels widen with the text, up to 400 pt, and cover more of a narrow page.
- Except at Standard, the Winamp playlist ends a long title with an ellipsis. A long sidebar label wraps
  to two lines, or shrinks to its Standard size at most if it is one word.
- Default's rows leave room for four-digit numbers at every size but Standard, whose layout stays as it was.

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
value the app doesn't know counts as Standard.

**A page sets its size once, and its rows read it from the environment.** `textSize(_:)` reads the setting and
publishes `\.textMetrics`. Shared rows such as `SongListRow` and the song table therefore follow the page they are on.
Views without `textSize` stay at Standard, which keeps the YouTube sidebar, the full-screen player and the player bar
as they were.

**`TextMetrics` turns today's numbers into the chosen size.** Fonts, row heights, column widths and symbols all go
through it, and Standard returns them unchanged. The sidebar applies it on top of the system's sidebar icon size.

**The Winamp left column has its own metrics**, because its text is placed in skin points and hit-tested by hand.
`WinampTextMetrics` gives the row height, line gap and font, and only the main window uses the setting. Standard
draws the skin's pixel font. The other sizes use the system font in the skin's colors, since scaled pixels would be
either blurred or limited to whole steps. The metrics are part of the cached lyrics layout's key.

**A new size keeps the reader's place.** The playing song or current line stays in view. If the playing song was
scrolled out of view, a page keeps its middle row and the Winamp playlist its first row. Pages use `keepsRowsInView`,
which remembers the rows shown at the old size, because SwiftUI reports the new ones before the change arrives. It
repeats the scroll for a quarter of a second, because a lazy stack places the first ones with estimated row heights.
Default's queue always goes to the playing song.

## Consequences

- A new page with songs needs `textSize`, and `keepsRowsInView` with `scrollTargetLayout` if its list is long.
- A fixed font or height inside one of the areas has to go through `TextMetrics`, or it stays behind.
- Default's queue and lyrics panels widen with the text, up to 400 pt, and cover more of a narrow page.
- Except at Standard, the Winamp playlist ends a long title with an ellipsis. A long sidebar label wraps
  to two lines, or shrinks to its Standard size at most if it is one word.
- Unsynced lyrics in Default have no current line, so their scroll position isn't adjusted.

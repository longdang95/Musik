# ADR-0073: Song tables and square artwork in the skinned library

## Status

Accepted

## Context

Winamp lists songs in a table with a column header. Musicc's pages each have their own song row, with its own
play action, menu, like button and paging. SwiftUI's `Table` would replace those rows, draws a system header that
a skin can't color, and brings its own scrolling and selection.

## Decision

**The table changes how a row looks, not what it does.** `SongTable` wraps the rows a page already has. Under a skin
it adds a header and sets `\.songTable`, and each row then draws `SongTableCells` inside its existing button and menu.
Without a skin it returns the rows as they were, so Default has no second code path to keep in step.

**Columns come from the songs.** `SongTableColumns` leaves out a column when no song on the page has a value for it.
An album also leaves out the album, and the artist when every row would repeat the album's. The header and the rows
use the same `SongTableRowLayout`, so they always line up. The number and the time have fixed widths, and the title,
artist and album share the rest 3:2:2.

**The header is a pinned section header in a lazy stack.** Rows are still built only when they come into view. A row
reads the current song and whether it is playing, never the progress.

**Search keeps its order.** With songs in the results, artists, albums, playlists and podcasts are rows of the same
table, with a symbol in place of the number and their type in the artist column. Results without songs keep their
artwork list. Listening History has one header, and its dates are rows between the songs.

**Artwork is square with a 1 pt border in the skin's divider color**, also where Default shows a circle.
SwiftUI views use `artworkShape`; the AppKit cards on Home set it on their layers. The playlist cover is 120 pt
under a skin, to leave room for the table.

## Consequences

- A new page with songs needs `SongTable` around its rows and `SongTableLabel` in its button.
- Columns can't be sorted or resized.
- At the narrowest window the page is about 470 pt wide, and titles are cut at roughly 100 pt. The space for the
  like button is always reserved, so titles don't move under the pointer.
- When a page loads more songs, a column can appear that the first songs had no value for.

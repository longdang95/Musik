# ADR-0070: Window art from Winamp skins

## Status

Accepted

## Context

While a skin is active, the main window will be drawn from the skin's own images
([ADR-0066](0066-themes-and-winamp-skins.md)). Winamp 2 skins have two bitmaps for windows of any size:
`gen.bmp` holds a frame and title letters, and `genex.bmp` holds buttons, scroll bars and a row of colors.
The window is resized live, so drawing the frame must stay cheap.

## Decision

**Two more sheets, the same sprites.** `.frame` is `gen.bmp` and `.controls` is `genex.bmp`. A missing or
damaged one comes from Winamp Classic, like every other image. A `WinampSprite` can now have a size of its
own, and `draw(_:in:)` stretches it to that size with nearest-neighbor scaling.

**The frame is twelve pieces, not one image.** `WinampFrame` turns a size and a title width into sprites.
Six are fixed and six are one-pixel slices that stretch. Resizing changes only the frames of the pieces;
their images stay the same. Winamp repeats 25- and 29-pixel tiles instead. The tiles of the bundled skins are
the same along their length except for faint noise, so a slice looks the same, works at every width and has
no seams. A new skin with a pattern in these tiles would lose it.

**Winamp Classic's split rows are joined when the skin is read.** In its `gen.bmp` a grid line cuts through
three images, and their last row lies below it: the active letters (row 94, continued at 95), the inactive
letters (102, at 108) and the bottom edge (85, at 87). A row is replaced only if all of it has the grid's color.

**Titles use the skin's letters only for A to Z and spaces.** The sheet has no others. Letter widths come
from the grid between them. `WinampSkin.title(_:isActive:)` returns nothing for any other text, and the view
then uses the system font in `titleText(isActive:)`, so a title never mixes fonts. This is the rule of
[ADR-0067](0067-winamp-player.md), and it applies to most translated titles.

**Colors come from `genex.bmp`, with the contrast limits of ADR-0066.** The order is documented in Winamp's
`wa_dlg.h`. A color that is missing is Winamp's own. List text reaches 6:1 and the other text 4.5:1, also on
selected rows. The current song uses `Current` from `pledit.txt`, because `genex.bmp` has no color for it.
The selection is opaque here, so it is first mixed towards the background until the skin's own text color is
readable on it. Without this step Winamp3's green text would turn white. The window background is part of the
frame's images and can't move, so its text does: on Winamp5's gray it is dark instead of white.

**Lettering on buttons is measured against the face.** It reaches 4.5:1 on the average color of the normal and
the pressed face. Winamp3's pressed face is so dark that its black lettering turns white. The skin has no
disabled images, so buttons and arrows get faded copies in `.disabledControls`, as in ADR-0067.

**The scroll track is the window background, darkened by a fifth.** The skin has no image for it, and its own
track color equals the list background in Winamp5, which would hide the track.

## Consequences

- Lettering contrast on a face with a gradient is an average. At the far end of the gradient it can be lower.
- Thumbs have one fixed size, as in Winamp.
- Winamp3's title letters sit on dark cells and Winamp5's pressed button has no bottom edge. The skins are
  drawn that way.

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
that holds most of it. Double size and the playlist keep the top edge, and move the window sideways
only if it would leave the screen. Switching keep on top never moves it.

**A model at skin coordinates.** `WinampPlayer` takes presses, drags and releases in original skin
pixels and calls `PlayerService`. It reads playback state on demand and stores only which control is
held (`WinampHold`) and, while the position slider is in use, the same `SeekScrub` value the other players use. Controls are values made of a frame, optional images and a `PlayerControl`, so the Winamp
player shares labels and actions with the other players. A button acts on release, and only if the
pointer is still over it.

**Sliders act while they are held.** Pressing the thumb keeps it under the pointer, and pressing the
track centers it there. Volume changes at once. Position only seeks on release, and clicking the
thumb without moving it doesn't seek. Balance is drawn centered and has no control.

**Stop is pause, then seek to the start.** `PlayerService.stop()` clears the current song, so it
isn't used. During an ad or a live stream, Stop only pauses.

**Eject and EQ leave the player.** Eject opens search in the main window. EQ opens Settings on the
Equalizer tab; `MainWindowModel.settingsTab` holds the selected tab and isn't saved. Both
come from `PlaybackWindows` as `WinampPlayer.AppLinks`, because only a view in the
main scene can open them.

**Lyrics and Main Window replace MONO/STEREO.** They sit directly above EQ and PL and are the same
size. Main Window closes the mini player and asks for the main window whichever way the mini player was
opened, through the same request that switching back already uses, so playback moves over the same way.

**New buttons are made from the skin's own.** `WinampButtonFaces` draws every state of every
`WinampButton` into one more sheet, `.faces`, when the skin is read. The faces are therefore ordinary sprites:
sharp at both sizes, with no image files and no second drawing path. The upper buttons take EQ and PL in
the matching state, and the playlist buttons take the button they replace. The lettering is filled in
from the pixels around it and a pixel icon is drawn in the lettering's color. The on state is the skin's own
light on EQ, or the color its lettering takes when on, as in Winamp5. AirPlay has an on state too, while it is
connected, as in the default player. The area around a button that has an
outline is cut out, because the new place has a different background. The playlist sheet has no pressed
version of its buttons, so those are shaded and their icon moves one pixel. The fill relies on where the
bundled skins put their lettering, so a new skin's faces must be checked by eye.

**One view receives the mouse.** An AppKit view over the image forwards events to the model, accepts
the first click and stops the window from moving by its background, so only the title bar drags it.
VoiceOver gets one element per control from SwiftUI. Sliders are represented by a real `Slider`,
because an adjustable element kept reporting its first value in a test on macOS 15.5.

**One menu for what the skin has no buttons for.** Like, Dislike, Lyrics, AirPlay and Theme are
values on the model, shown as a native menu by a right-click on the player or playlist, or by the
top-left button. AirPlay opens
the same picker as the other players, anchored to that button. Lyrics does the same as the Lyrics button.

**The playlist extends the window.** PL adds a 203-pixel-high playlist below the player in the same
window, so both move and scale together. `WinampLayout` holds whether it is open and is saved. The top
edge stays fixed, so near the bottom of the screen the playlist can open partly off it.

**The playlist has its own model and pointer view.** `WinampPlaylist` stores only the scroll position,
the selected entry and the held control. It shares pressing, dragging and releasing with the player
through `WinampPointerModel`, and its menu comes from the player. The rest is read from the queue, so changes made elsewhere
show at once. Rows, selection and playback use queue entry IDs, because a song can be queued twice. The
second click of a double-click plays only the entry that the first click selected, because the list can
move between the two. The list goes to the playing song when it opens, and when the song changes and is
out of view.

**Lyrics share the playlist's window.** `WinampLayout` saves two switches, for the song list and for the
lyrics. Lyrics cover the list, so turning them off returns to what was there before without storing it.
PL and `WinampPlayer.showList()` switch to the list. The window's close button (X) closes the lower window whatever it
shows, so it turns both off, also when the list was open before the lyrics. Open lyrics are remembered like
an open list: they are there again after a relaunch or a visit to Default.

**Lyrics come from the same source as elsewhere.** `WinampLyrics` reads `SyncedLyricsService` and the current
line from `PlayerService`, and `WinampLyricsView` uses the `followsLyrics()` lease. The lease is held only while the lyrics are open
and the window isn't minimized (in the main window: is on screen, which `SkinWindowStyle.isVisible` observes), so the timer for the next line stops otherwise. Each visible synced line is a
control, which gives it the press, release and VoiceOver behavior of a button. Unsynced lyrics are one
VoiceOver text.

**Lyrics wait for the song's title and position.** A song opened from a link starts with a placeholder title.
Every lyrics view looks lyrics up through `looksUpLyrics(client:)`, which waits for the real title as the Dynamic Island
does, and shows that lyrics are loading until then. `currentLine` is empty until the timeline follows
the lyrics on screen ([ADR-0063](0063-dynamic-island-player.md)). Until then the published position is an old one. When
the lyrics open, the view looks for its line before the timeline starts, so it would scroll to that old line and stay there
through the intro.

**Romanized lines are extra rows.** Synced lines in another script show their romanization below them, under the same
setting and with the same `Romanizer` as `SyncedLineView`. The rows belong to the line, so the highlight, the
click area and scrolling cover both. They are drawn in the text color mixed with the background. All lines of a song are
romanized when its lyrics arrive, because their heights place the lines after them.

**The model wraps the lyrics.** `WinampLyricsLayout` splits lines into rows in skin pixels, so the model knows
every line's place for scrolling and clicks. It is redone only when the lyrics, skin or size change. The
skin's font is used only if it can draw the whole song, otherwise the system font is; an instrumental break's ♪ always uses the system font. The current line has
the skin's selection color behind it, because the current-song text color is hard to tell apart in Winamp3 and
Winamp5. The view jumps from line to line instead of animating, as the song list does.

**The playlist's bottom bar works.** Like, AirPlay, Mute and More take the places of Add, Rem, Sel and Misc.
The small transport row uses the large row's `PlayerControl` values, and List shows the song list. The
default mini player hides Like and More without a personal account. The skin has nothing to show in
their place, so here they stay visible and are disabled.

**Disabled buttons look disabled.** Buttons drawn by the app and the small transport row have a faded face, which halves
the contrast and leaves the background around the button alone. A button that becomes disabled while it is held stops
looking pressed. The skin's own large buttons have no disabled images and keep their normal look, as in Winamp.

**More hosts the default player's menu.** `CurrentSongMenu` holds the items for `PlayerMoreMenu` and, through
`NSHostingMenu`, for this button. The menu gets the whole SwiftUI environment of the playlist view, so an
object that a menu item starts to need arrives without a change here. The AirPlay button has its own
picker anchor; the menu's AirPlay item keeps the one at the top-left button.

**Pressed faces for painted buttons are shaded copies.** The skin has no pressed images for List and the small
transport row. `WinampCornerFaces` copies the playlist's bottom-right corner into a sheet when the skin is
read and darkens the light pixels of those buttons. That is the whole key where a skin draws keys, and only
the symbol where it draws bare symbols.

**Only visible rows exist.** The model lists the rows in view, about eleven at any queue length. Names
come from the network, so a row keeps at most 300 Unicode scalars. The number, name and duration are
separate pieces of text, so a right-to-left name can't move the other two.

**One image, scaled by a whole number.** The sprites are drawn into a 275×116 image, shown at
twice that size or at its original size with nearest-neighbor scaling. The skin's D button switches
between them. `WinampLayout` holds the choice and is saved as part of `SettingsManager.winamp`.

**Playback ticks redraw small regions.** `WinampProgressView` draws the time and the position slider over
the player's image. `WinampPlaylistTime` writes the time in the playlist's small time box in the skin's font,
around the colon painted there. These are the only views here that read progress. The rest of the player redraws
only when a control or the song changes.

**Titles never mix fonts.** `WinampSkin.lettering(_:color:)` picks the skin's font only if it can draw
every character, and otherwise the system font in the font image's most common color. Curly quotes and
long dashes count as their plain forms. Accented letters are not simplified: the font has Å, Ä and Ö,
and any other sends the whole title to the system font. A letter counts as missing if its cell is
outside the image or empty, so a poorly made skin can't leave gaps. Letters are cut out from the
background using the colors of the font's blank cell, so they sit on any background and can be tinted.

**Long titles scroll in Core Animation** ([ADR-0040](0040-core-animation-for-repeating-animations.md)), one
skin pixel at a time to keep the letters sharp. The animation restarts whenever the view joins a
window, because the style change above detaches it. Right-to-left titles start at their right edge and
scroll the other way. With Reduce Motion on, a long title shows its beginning.

**The player is always laid out left to right**, since skin images can't be mirrored. Without this,
SwiftUI would misplace the title and the VoiceOver elements in Arabic.

## Consequences

- Play always plays, and Pause toggles, as in Winamp. While a song is paused, VoiceOver reads the Pause
  button as Resume.
- Elapsed time fills all four digit cells, with blank digits when nothing is loaded, because some
  skins have "00:00" painted in the background. From 100 minutes a fifth digit appears in the place
  of Winamp's minus sign.
- The skin has one image for repeat, so repeat all and repeat one look the same. VoiceOver tells them
  apart.
- The stop image is shown when nothing is loaded, when playback has ended and when a paused song is
  at its start.
- The playlist's scroll arrows, resize corner and shade button do nothing, and its large time field stays
  empty.
- Double-clicking the title bar does nothing in the mini player, since windowshade mode isn't supported. In the
  main window it follows the system's title bar setting, which zooms by default.
- The Winamp player never touches the YouTube Experience.

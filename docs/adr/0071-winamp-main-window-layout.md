# ADR-0071: Winamp layout and window style of the main window

## Status

Accepted

## Context

While a skin is active, the Music side of the main window is laid out like Winamp's stacked windows: the
player, the playlist or lyrics below it, and a library beside them. Default and the YouTube side keep the
standard window. The scene belongs to SwiftUI, so its `NSWindow` can't be a subclass of ours. A titled window
rounds the skin's corners, and an invisible title bar takes the clicks meant for the skin's own.

## Decision

**The window is borderless while the skinned layout shows, and titled otherwise.** `SkinWindowStyle` changes
the style mask of the live window in the same turn as the content, and keeps its frame. AppKit refuses a
borderless window key and main status, and its close, minimize, zoom and full-screen commands.
`BorderlessWindowSupport` overrides these on SwiftUI's window class at run time. The overrides call the
original for a titled window, so Default behaves as before. A test checks that the skinned window can become key.

**Full screen always uses a titled window.** AppKit doesn't let a borderless window enter it. The window turns
titled just before, and gets the style of the current theme after it leaves or fails to enter. Changing the
theme in full screen changes only the content. The system's menu item works, and the Winamp menu has one too.

**One Winamp player model, two places.** `WinampPlayer.place` is the mini player or the main window. In the main
window the size is always original, the lower half can't be closed and has the height of the window, and the
list or lyrics choice is saved under its own key. The bottom controls are the mini player's, moved down by
`WinampLayout.lowerStretch`, so both windows share their positions.

**State that must survive a switch lives in `MainWindowModel`.** The two layouts are different view trees, and a
style change also detaches and re-attaches the content view. SwiftUI then restarts every `.task`. The navigation
path of each page is in the model, and `StartupRun` runs the startup work once per sign-in state.
`PersistentPlayerView` stays outside both layouts, so the web player is never rebuilt.

**The standard player bar hides itself.** Pages still attach `PlayerBar`, which draws nothing when
`isWinampMainWindow` is set. The layout takes over what only the bar offered: the artist link of the
full-screen player, Video with its shortcut, the Dynamic Island and Now Playing.

## Consequences

- Scroll positions, the Library filter and other view state are lost when the layout changes. The open page is not,
  but a playlist or artist page loads again.
- A skinned window is at least 652 points high. That is the 600 points of the standard content plus its title bar,
  so switching never changes the size.
- The overrides depend on SwiftUI's window being an ordinary `NSWindow` subclass. The alternative is hosting the
  main window ourselves, which would mean replacing the scene's toolbar, opening and restoration.
- Page buttons that live in the window toolbar, such as Refresh in Listening History, need a place in the skinned
  toolbar row ([ADR-0072](0072-winamp-library-controls.md)).

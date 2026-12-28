# ADR-0072: Sidebar tree, toolbar and scroll bars of the skinned library

## Status

Accepted

## Context

[ADR-0071](0071-winamp-main-window-layout.md) gave the skinned main window a frame around the library but left
the system's sidebar, buttons and scroll bars in it, and no place for what Default keeps in the window toolbar.

## Decision

**The skin is an environment value, and the views stay the same.** `WinampLibrary` sets `\.winampSkin`. The
sidebar rows, section headers, account, source switch and page buttons draw themselves from it, and are
unchanged where it is `nil`. Pins, their order and menu, closed sections and playlist creation therefore have
one implementation. The YouTube side never has the value.

**The scroll bar is an AppKit view that drives the page's own scroll view.** `winampScrollBar()` reserves a
column beside a page. `WinampScrollBarView` finds the scroll view next to it, hides the system scroller and
follows the clip view's and document's notifications. Trackpad, wheel and keyboard scrolling stay AppKit's, and
no SwiftUI view updates while scrolling. Only the thumb moves then; the images are drawn again when the size,
the press or the skin changes. SwiftUI's own scroll position API would need a view update per frame
and doesn't cover `List`.

**The pages have a history, not only a path.** SwiftUI's stack knows how to go back but not forward. `PageHistory`
keeps the paths that were left. Swipes, Back and selecting the open row all go through it. Opening another page
clears Forward, and so does choosing another sidebar row. Each row starts at its root, except Liked Music, which
keeps its open page as before. "All Episodes" is a
value in the path now, so Back sees it like any other page.

**The toolbar row holds what the window toolbar did.** It has Back, Forward, one search field, Search, Refresh
in Listening History and Ask AI where the command bar exists. The Search page hides its own field, because two
fields for one query would compete for the focus. The field gives the focus up when another page opens;
otherwise Space would type into it instead of playing or pausing. AppKit also focuses the first text field when a
window first becomes key, so the toolbar row sets an invisible `InitialFocus` view as the window's first responder.

**Pages report a line for the status row.** `pageTitle(_:summary:)` sets the navigation title and passes the
title, or a playlist's songs and length, to `PageSummary`. The topmost page wins, and any opened page
wins over its row's root, because a rebuilt navigation stack can show the root last.

## Consequences

- A new page needs `winampScrollBar()` and `pageTitle` to look complete under a skin.
- Horizontal shelves keep the system's behavior and have no skinned scroll bar.
- The thumb has the skin's fixed size, so it doesn't show how long a page is.

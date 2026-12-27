# Open in Musicc Browser Extension

Open in Musicc sends the YouTube or YouTube Music video you are looking at in the browser to Musicc. It needs no helper app and no configuration: it hands the link to Musicc through the [`musik://open`](url-scheme.md#open-a-web-link) URL scheme.

## What It Does

| Action | Where | Result |
|--------|-------|--------|
| Toolbar button | A watch page on `youtube.com`, `m.youtube.com`, `music.youtube.com`, or a `youtu.be` link | Pauses the page's video and opens it in Musicc |
| Right-click → Open in Musicc | Any of those pages | Same as the toolbar button |
| Right-click → Open Link in Musicc | A link to any of those pages, on any site | Opens the linked video in Musicc; the current page keeps playing |

`music.youtube.com` videos play as songs in YouTube Music mode. Other YouTube videos switch Musicc to YouTube mode and play on the video's watch page in the main window. On any other page, the toolbar button shows a `!` badge for a few seconds.

Playlist pages, channels, Shorts, and the home feed aren't sent yet, because Musicc's URL routing starts playback only for single videos and songs.

## Safari

The Safari extension ships inside Musicc.app, so there is nothing else to download.

1. Open Musicc once, so macOS registers the extension.
2. In Safari, choose **Safari → Settings → Extensions** and turn on **Open in Musicc**.
3. Allow it on YouTube when Safari asks, or choose **Always Allow on These Websites** for `youtube.com` and `music.youtube.com`.

Safari loads extensions from apps outside the App Store only when the app is signed with a Developer ID and notarized, which needs Safari 18.4 or later. Musicc builds that are signed with an Apple Development certificate or ad hoc show the extension only after you turn on **Allow unsigned extensions** in **Safari → Settings → Developer**, which Safari resets each time it quits. If there is no Developer tab, turn on **Show features for web developers** in **Safari → Settings → Advanced** first.

In Safari, the extension asks its containing Musicc build to open the link, so debug and release builds each receive their own extension's links.

## Chrome

The Chrome extension lives in [`BrowserExtension/`](../BrowserExtension/) and works in Chrome and other Chromium browsers such as Arc, Brave, and Edge.

It isn't in the Chrome Web Store yet. Each [GitHub release](https://github.com/longdang95/Musik/releases/latest) attaches it as `open-in-musik-chrome-vX.Y.Z.zip`. To install it:

1. Download the zip from the release and unzip it into a folder you'll keep. Chrome loads the extension from that folder, so don't delete it.
2. Open `chrome://extensions` and turn on **Developer mode**.
3. Click **Load unpacked** and choose the unzipped folder, or the repository's `BrowserExtension` folder to run it from source.
4. Pin **Open in Musicc** from the extensions menu to keep its button in the toolbar.

To update, unzip the new release over the same folder and click the reload button on the extension's card in `chrome://extensions`.

The first time you send a video, Chrome asks whether to open Musicc. Check **Always allow youtube.com to open links of this type** to skip the prompt next time.

Chrome passes the link to whichever Musicc copy macOS has registered for `musik://`. When several copies are installed, such as a release build and a debug build, that may not be the one you expect.

### Permissions

| Permission | Why |
|------------|-----|
| `activeTab` | Reads the current tab's address when you click the toolbar button or the page menu item |
| `contextMenus` | Adds the right-click menu items |
| `scripting` | Pauses the browser's video when you send the page you're on |

The extension has no host permissions, reads no page content, and sends nothing over the network.

## Development

- `BrowserExtension/` is a Manifest V3 extension shared by both browsers. Chrome loads it as is.
- `Scripts/build-app.sh` copies it into `Musicc.app/Contents/PlugIns/MusikSafariExtension.appex`, adds the `nativeMessaging` permission and a Safari minimum version to the copy's manifest, and builds the `MusikSafariExtension` target as the extension's native handler.
- `background.js` checks its own manifest for `nativeMessaging`: Safari sends the `musik://open` link to the native handler, which opens it with the containing app, and Chrome opens the link in the current tab.
- `Scripts/package-chrome-extension.sh VERSION OUTPUT.zip` packages the Chrome extension with its manifest version set to the release version. The release workflow runs it and attaches the zip to the GitHub release; the same zip can be uploaded to the Chrome Web Store.

See [ADR-0054](adr/0054-open-in-musik-browser-extension.md) for the design.

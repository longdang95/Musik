# URL Scheme and YouTube Links

Musicc supports deep links for opening content directly from other apps, scripts, or the command line. There are two URL families:

- `musik://...` custom-scheme links for YouTube Music content
- Regular YouTube watch links (`youtube.com/watch` and `youtu.be`) routed into the YouTube source

## YouTube Music Custom Scheme

### Play a Song

Play a song by its YouTube Music video ID:

```bash
open "musik://play?v=VIDEO_ID"
```

### Open Music Content

`URLHandler` can parse these custom-scheme routes:

| URL | Parsed content |
|-----|----------------|
| `musik://play?v=VIDEO_ID` | Song playback through YouTube Music |
| `musik://playlist?list=PLAYLIST_ID` | Music playlist |
| `musik://album?id=ALBUM_ID` | Music album |
| `musik://artist?id=CHANNEL_OR_LIBRARY_ARTIST_ID` | Music artist |

### Open a Web Link

`musik://open?url=URL` takes a percent-encoded `http` or `https` link and routes it exactly as if Musicc had received the link itself, using the YouTube Music and YouTube rules below. The [Open in Musicc](browser-extension.md) browser extension uses this route, because a browser hands a custom-scheme link to Musicc without needing `open -a Musicc`.

```bash
open "musik://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DVIDEO_ID"
```

Links that aren't `http` or `https`, including nested `musik://` links, are ignored.

> Current app routing starts playback for `musik://play`, and for `musik://open` links that resolve to a song or a YouTube video. Song links switch Musicc to the YouTube Music source. Playlist, album, and artist parsing is available for navigation flows but is not exposed as a full external-routing UI yet.

## YouTube Music Web Links

Musicc also recognizes common `music.youtube.com` URLs:

| URL | Parsed content |
|-----|----------------|
| `https://music.youtube.com/watch?v=VIDEO_ID` | Song playback through YouTube Music |
| `https://music.youtube.com/playlist?list=PLAYLIST_ID` | Music playlist |
| `https://music.youtube.com/browse/MPRE...` / `OLAK...` | Music album |
| `https://music.youtube.com/channel/UC...` | Music artist |
| `https://music.youtube.com/browse/MPLAUC...` | Library artist |

## Regular YouTube Links

Regular YouTube watch links switch Musicc to the YouTube source and open the video's watch page in the main window when they are delivered to Musicc. From Terminal, target the app explicitly so macOS does not hand the HTTPS URL to the default browser:

```bash
open -a Musicc "https://www.youtube.com/watch?v=VIDEO_ID"
open -a Musicc "https://youtu.be/VIDEO_ID"
```

YouTube links can specify a start time in seconds (`?t=90` or `?start=90`) or with units (`?t=1m30s`). This also works through Open in Musicc when the link includes a timestamp.

```bash
open -a Musicc "https://youtu.be/VIDEO_ID?t=90"
```

Recognized hosts are `youtube.com`, `www.youtube.com`, `m.youtube.com`, and `youtu.be`. Non-watch YouTube pages are ignored by the URL handler.

## Usage Examples

### From Terminal

```bash
# Play a YouTube Music song
open "musik://play?v=VIDEO_ID"

# Open a regular YouTube video in YouTube mode
open -a Musicc "https://www.youtube.com/watch?v=VIDEO_ID"
```

### From AppleScript

```applescript
do shell script "open 'musik://play?v=VIDEO_ID'"
do shell script "open -a Musicc 'https://youtu.be/VIDEO_ID'"
```

### From Shortcuts

Use the "Open URLs" action with `musik://play?v=VIDEO_ID`. For regular YouTube HTTPS links, use a "Run Shell Script" action with `open -a Musicc "https://youtu.be/VIDEO_ID"` so the link is sent to Musicc instead of the default browser.

## See Also

- [Open in Musicc](browser-extension.md) — Browser extension for Chrome and Safari
- [YouTube Mode](youtube.md) — Regular YouTube source architecture and playback behavior
- [Playback System](playback.md) — YouTube Music WebView playback
- [AppleScript Support](applescript.md) — Automate playback with scripts, Raycast, Alfred, and Shortcuts

# ADR-0066: Themes and classic Winamp skins

## Status

Accepted

## Context

Musicc is getting themes: the stock look, called Default, and classic Winamp 2 skins (`.wsz`, a ZIP
of bitmaps and color files). Several surfaces will use the active skin: the mini player, a playlist
window, a visualizer and the main window's colors. Skins vary in file name case, bitmap format and
completeness, and people will be able to add their own.

## Decision

**One theme store.** `ThemeStore` owns the list of themes, the selection and the active skin. Views ask
it for `selected`, `activeSkin` or `previews` and change the theme with `select(_:)`. A `Theme` is
only a description (ID, name, credit, file). Default is the theme without a file, so its active skin
is `nil`.

**The selection is saved as an ID.** `SettingsManager.themeID` stores it. An ID that is unknown,
malformed or belongs to a skin that can't be read shows Default without overwriting the saved value. A
theme never changes other appearance settings.

**Skins load off the main actor, except at launch.** `select(_:)` reads the skin in the background and
keeps the current look until it is ready. The last of several quick choices wins, and the ID is saved
only once the skin can be used. The saved skin is read synchronously when the store is created.
Otherwise the app would show Default for a moment at launch and resize the mini player twice.

**Only skins in use stay in memory.** The store keeps the active skin with its window colors, and
Winamp Classic once something needs it as a fallback. Every other theme has at most its preview image,
or the reason it can't be used. Such a theme is disabled in Settings and the Winamp menu, and an added
one can still be removed.

**Skins are read in memory.** `SkinArchive` reads the ZIP directory itself and inflates single files
with the system Compression framework. An added skin is stored as the original archive. Nothing is unpacked to disk, so a path in an archive never
becomes a path on the Mac, and no dependency is needed. Every offset is checked against the file.
Files come from the folder that holds `main.bmp`, either the top level or one folder below it, and
names are compared in lower case.

**ImageIO decodes the bitmaps.** It handles the 8-bit run-length encoded, 24-bit and 32-bit files of
the three planned built-in skins. Decoded pixels were compared with an independent decoder and
differed only where a compressed file leaves pixels undefined. Images are redrawn once into opaque
sRGB so all sheets share one format.

**Winamp Classic fills the gaps.** A missing or damaged image comes from the bundled Winamp Classic
skin. A skin without a readable `main.bmp` is rejected. In the color files each bad line keeps
Winamp's own color for that entry. `nums_ex.bmp` is preferred over `numbers.bmp`, as in Winamp.

A skin without `balance.bmp` uses its own `volume.bmp` first, as in Winamp.

**Every skin is untrusted.** Bundled and added skins pass the same checks on every read, in this
order:

1. The file must be a regular file of at most 20 MB. The limit is applied while reading. A `.wal`
   file is refused by name, and an archive with `skin.xml` but no `main.bmp` is refused as a modern
   skin.
2. The directory is checked before anything is inflated. Absolute paths, drive letters, `..`, links,
   devices and files named like an archive reject the skin. So do declared sizes over 64 MB, and
   packed sizes that add up to more than the file, which would mean that entries share data.
3. Every entry is inflated in memory, 64 KB at a time, and stops once the real bytes pass what is
   left of the 64 MB. Size and CRC must match the directory, and no content may start with an
   archive signature.
4. A bitmap's width and height are read from its header before ImageIO sees it. More than 1024
   pixels on a side rejects the skin. The largest classic sheet is 433 pixels tall. Data that isn't
   a BMP counts as a missing image.

**Added skins live in one folder.** `SkinLibrary` keeps them in `Application Support/Musik/Skins`
under generated names. The `.wsz` files are the list, and `titles.json` only holds the names shown,
taken from the original file names, so a lost title file loses no skin. A skin is stored after it
has been read completely, and a failed store removes the file again. Removing the selected skin
selects Default. Built-in themes have no `added-` ID and can't be removed.

**Sprites are data.** `WinampSprite` names a sheet, a rectangle in it and a position in the 275×116
player, all in original pixels with the origin at the top left. The preview in Settings draws the
idle player from the same sprites the Winamp player will use.

**Skins color the main window through the Deep Color theme.** `DeepColorTheme(skin:colorScheme:)` is a
second source for the environment theme of [ADR-0059](0059-deep-color-match.md), so views that already
use the `artwork…` styles follow the skin in both the Music and YouTube Experiences. `ThemeStore` hands
out `windowTheme`, `playerTheme` and `windowScheme`. While a skin is active no artwork is analyzed and
the background is one flat color.

| Role | Source |
|---|---|
| Background | `NormalBG` |
| Primary, secondary and tertiary text | `Normal`, the last two mixed towards the background |
| Selection, chips and hovered rows | `SelectedBG` |
| Accent | `Current`, or the visualizer color furthest in tint from the text if `Current` is nearly gray |

**Contrast wins over the skin's exact colors.** Primary text reaches 6:1, and the other text roles and the
accent 4.5:1, on the background and on a selected row, in all three bundled skins. A background or selection too close to middle gray
for that moves first: the selection is mixed towards the background until white or black text can reach 6:1
on it. Only then is a text color lightened or darkened. Winamp5 Classified needs both steps.

**The skin decides light or dark for the main window only.** The brightness of `NormalBG` picks the scheme,
which is set in the SwiftUI environment and as the `NSWindow`'s own appearance, so toolbars, materials and
popovers follow. The app's appearance and the saved settings are untouched, which keeps Settings, sheets
and the Dynamic Island as they were and lets Default restore the earlier look. Sheets inherit their
appearance from the app instead of the window, but alerts and confirmation dialogs take the window's.
They therefore follow the skin's scheme. AppKit announces a dialog before it is attached and sets it up
afterwards, so changing its appearance from there made it flash in a test. The full-screen player is always dark, so a light skin gets
a darkened version of its colors there.

**`skin…` styles cover what Color Match leaves alone.** Some surfaces keep stock colors under Color Match,
such as Ask Gemini, the command bar and the account switcher. They use `SkinStyle`, which resolves to the
stock style unless the theme comes from a skin, so Default looks the same with Color Match on or off. New
views should prefer the `artwork…` styles.

## Consequences

- Live and progress badges on videos, error icons and destructive actions keep their red and orange.
- The floating video windows keep their stock look.
- Toolbar buttons keep the system's look. They follow the skin's light or dark scheme but not its colors.
- Skins ship in the `Skins` folder of the package resource bundle and are found through
  `PackageResourceLookup`, like the localizations. `Scripts/verify-release-app.sh` fails if the
  packaged app lacks any of the three bundled files.
- Choosing a theme again reads its file again, except for Winamp Classic.
- A skin with one bad entry is refused even if the player would never use that entry.
- Permission and origin of bundled skins are recorded in `THIRD_PARTY_NOTICES.md`.
- `SettingsLoader` reads saved values and applies their defaults and limits. Settings that belong
  together, such as `WinampSettings` and `SmartShuffle.Config`, are one value in `SettingsManager`.

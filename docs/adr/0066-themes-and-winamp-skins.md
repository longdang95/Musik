# ADR-0066: Themes and classic Winamp skins

## Status

Accepted

## Context

Musicc is getting themes: the stock look, called Default, and classic Winamp 2 skins (`.wsz`, a ZIP
of bitmaps and color files). Several surfaces will use the active skin: the mini player, a playlist
window, a visualizer and the main window's colors. Skins vary in file name case, bitmap format and
completeness, and people will be able to add their own.

## Decision

**One theme store.** `ThemeStore` owns the list of themes, the selection and the skins read from
disk. Views ask it for `selected`, `activeSkin` or `skin(for:)` and hold no skin logic. A `Theme` is
only a description (ID, name, credit, file). Default is the theme without a file, so its active skin
is `nil`.

**The setting is the only copy of the selection.** `SettingsManager.themeID` stores the ID, and
`ThemeStore.selected` resolves it on every read. An ID that is unknown, malformed or belongs to a
skin that can't be read resolves to Default without overwriting the saved value. A theme never
changes other appearance settings.

**Skins are read in memory.** `SkinArchive` reads the ZIP directory itself and inflates single files
with the system Compression framework. Nothing is unpacked to disk, so a path in an archive never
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

**Sprites are data.** `WinampSprite` names a sheet, a rectangle in it and a position in the 275×116
player, all in original pixels with the origin at the top left. The preview in Settings draws the
idle player from the same sprites the Winamp player will use.

## Consequences

- Skins ship in the `Skins` folder of the package resource bundle and are found through
  `PackageResourceLookup`, like the localizations. `Scripts/verify-release-app.sh` fails if the
  packaged app lacks the Winamp Classic file, because other skins depend on it.
- Skins are read on first use and kept for the session.
- The reader has no size limits yet. They are needed before people can add their own files.
- Permission and origin of bundled skins are recorded in `THIRD_PARTY_NOTICES.md`.
- `SettingsManager`'s loading code moved to `SettingsLoader` to stay within the file size limit.

# ADR-0065: Musicc display name and icon

## Status

Accepted

## Context

The app is now called Musicc. Its bundle identifier, data folder and update feed were created under
the name Musik, and existing installs depend on them.

## Decision

- Everything a user reads says Musicc: `CFBundleName`, `CFBundleDisplayName`, the `Musicc.app`
  bundle, window titles, localized strings, the AppleScript dictionary, the browser extension, the
  website and the user documentation. `Scripts/build-app.sh` keeps this in `APP_DISPLAY_NAME`.
- Internal identifiers stay Musik: the `com.longdang95.Musik` bundle identifier, the Swift module and
  executable, `~/Library/Application Support/Musik`, the Keychain prefix, the `musik://` scheme, the
  GitHub repositories and the release asset names. Changing them would sign users out, lose their
  data or break updates and links.
- "Musik" in the German, Indonesian and Swedish catalogs is also the word for music. Only strings
  that name the app changed. Earlier ADRs keep the old name.
- `AppIcon.icon` is a flat orange note layer (`Note.svg`) on a solid background, without glass,
  shadow or translucency, so it matches the source artwork.

## Consequences

- Sparkle finds the new app in the update by bundle identifier and keeps the installed file name, so
  an updated copy stays at `/Applications/Musik.app` until the user renames or reinstalls it.
- AppleScripts and shell commands that address the app by the name Musik need the new name.
- The process is still called Musik in `pgrep` and crash reports.

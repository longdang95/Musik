# ADR-0069: Self-signed releases keep macOS permissions

## Status

Accepted

## Context

Releases were signed ad hoc. macOS identifies an ad-hoc app by the hash of its code, so every version
was a new app to the privacy system. After an update, Screen & System Audio Recording still looked
allowed in System Settings but no longer applied, and the log said "Failed to match existing code
requirement". The live equalizers then played their made-up fallback, and the app equalizer could
not start.

There is no paid Apple Developer account, so Developer ID is not available.

## Decision

**Sign releases with one self-signed certificate**, named "Musicc Release Signing". Its designated
requirement is the bundle identifier plus the certificate's hash, which is the same for every version.
The release workflow uses it when the imported keychain has no Developer ID or Apple Development
identity.

**Leave the hardened runtime off in this mode.** Its library validation needs a team identifier,
which a self-signed certificate lacks, so the app would fail to load Sparkle and crash at launch.
Ad-hoc releases did not use it either.

**Check both in CI.** `verify-release-app.sh --require-stable-identity` fails if the identity depends
on the code hash or the hardened runtime is on.

## Consequences

- Users grant the permission once more after the first self-signed version. Later updates keep it.
- Losing or replacing the certificate repeats that for everyone. GitHub cannot return a stored
  secret, so the maintainer keeps a backup outside the repository.
- Builds are still not notarized, and App Intents still need a team identity
  ([ADR-0033](0033-app-intents.md)).
- Dev builds stay ad-hoc signed, so running one still loses the permission for that build.

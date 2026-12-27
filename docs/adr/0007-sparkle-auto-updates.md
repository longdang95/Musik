# ADR-0007: Sparkle Auto-Updates

## Status

Accepted

## Context

Musik is distributed outside the Mac App Store via GitHub Releases and Homebrew Cask. Users need a reliable way to receive updates without manually downloading new versions. The lack of automatic updates creates friction for users and delays security fixes and feature rollouts.

Requirements:
- **Non-App Store distribution**: App Store's built-in update mechanism is not available
- **User trust**: Updates must be cryptographically signed to prevent tampering
- **Seamless UX**: Updates should happen with minimal user intervention
- **macOS native**: The solution should follow Apple's design patterns
- **Sandbox compatible**: Must work with macOS app sandboxing

## Decision

We integrate [Sparkle 2.x](https://sparkle-project.org/) for automatic update checks and installation.

### Key Design Choices

1. **Sparkle 2.x via Swift Package Manager**
   - Modern Swift-compatible API
   - Supports sandboxed apps via XPC services
   - EdDSA (Ed25519) signatures for security
   - Automatic delta updates for bandwidth efficiency

2. **Appcast and DMG published to a public releases repository**
   - The source repository is private, and GitHub answers 404 to anonymous requests for its release assets, so Sparkle cannot read a feed or download an update from it
   - CI writes `appcast.xml` for each tagged release and uploads it, together with the DMG, to a release in the public `longdang95/Musik-releases` repository, authenticated by the `RELEASES_REPO_TOKEN` secret (a fine-grained token with contents write access to that repository only)
   - Without the secret the step warns and publishes nothing, so the app is not offered that version
   - Public release notes carry only the version, so commit subjects from the private repository are not exposed
   - The app reads `https://github.com/longdang95/Musik-releases/releases/latest/download/appcast.xml`, which follows the latest non-prerelease release
   - No branch holds the feed, so renaming or changing the default branch can't break updates, and releases need no appcast pull request
   - Prerelease tags (`-alpha`, `-beta`, `-rc`, `-dev`) are never the latest release, so they are not offered as updates

3. **EdDSA code signing**
   - This fork has its own key pair; the key inherited from upstream Kaset was replaced because its private half is not available here
   - Private key stored in the `SPARKLE_PRIVATE_KEY` GitHub secret and in the maintainer's login Keychain (service `https://sparkle-project.org`, account `ed25519`, where Sparkle's `generate_keys` and `sign_update` look for it)
   - Public key embedded in app bundle
   - Signatures verified before installation

4. **Monotonic build numbers**
   - Release and dev builds both set `CFBundleVersion` to the commit count (`git rev-list --count HEAD`), and the appcast's `sparkle:version` uses the same value
   - Sparkle compares `CFBundleVersion`, so a per-workflow run counter would let a release look older than an installed dev build

5. **User preferences**
   - Toggle for automatic checks (default: enabled)
   - Manual "Check for Updates..." menu item
   - Settings UI showing last check date

6. **Sandboxed installer support**
   - Musik is sandboxed, so Sparkle's installer launcher XPC service must be enabled
   - Musik entitlements must allow Sparkle's installer/status mach lookup services
   - CI verifies packaged apps so future releases cannot regress this configuration

7. **Signing tiers**
   - Preferred release builds use a Developer ID Application certificate and notarized/stapled DMGs
   - Maintainer builds without a paid Apple Developer Program account may use the existing Apple Development certificate, then ad-hoc signing as a last resort
   - Non-Developer-ID releases are still Sparkle EdDSA-signed, but macOS Gatekeeper may warn users because the app/DMG cannot be notarized

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        MusikApp                              │
│  ┌─────────────────┐    ┌────────────────────────────────┐  │
│  │  UpdaterService │───▶│ SPUStandardUpdaterController   │  │
│  │  (@Observable)  │    │        (Sparkle)               │  │
│  └────────┬────────┘    └───────────────┬────────────────┘  │
│           │                             │                    │
│           ▼                             ▼                    │
│  ┌─────────────────┐    ┌────────────────────────────────┐  │
│  │GeneralSettings  │    │    Sparkle Update UI           │  │
│  │  View (Toggle)  │    │  (Download/Install dialogs)    │  │
│  └─────────────────┘    └────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
              ┌───────────────────────────────┐
              │   GitHub latest release       │
              │   asset: appcast.xml          │
              └───────────────────────────────┘
```

### Update Flow

1. **On app launch** (if automatic checks enabled):
   - Sparkle fetches `appcast.xml` from GitHub
   - Compares version against current app version
   - If newer version exists, shows update dialog

2. **User clicks "Install Update"**:
   - Sparkle downloads the DMG from GitHub Releases
   - Verifies EdDSA signature
   - Extracts and replaces app bundle
   - Relaunches the app

3. **Manual check** (Musik → Check for Updates...):
   - Same flow but user-initiated
   - Shows "You're up to date" if no update available

### Release Process

1. Tag new version: `git tag v1.2.3`
2. CI imports the configured signing certificate
3. CI signs the app with Developer ID Application when available, otherwise Apple Development, otherwise the self-signed release certificate ([ADR-0069](0069-self-signed-releases.md)), otherwise ad-hoc
4. CI verifies the packaged app has Sparkle's sandbox installer configuration
5. CI creates the DMG
6. If using Developer ID and notarization credentials are configured, CI signs, notarizes, and staples the DMG
7. CI signs the final DMG with Sparkle's EdDSA key
8. CI uploads the DMG to the private repository's GitHub Release
9. CI uploads the DMG and `appcast.xml`, carrying the final DMG length and signature, to a release in the public releases repository
10. Users receive update on next check

## Consequences

### Positive

- **Seamless updates**: Users receive updates automatically without visiting GitHub
- **Security**: EdDSA signatures prevent malicious update injection
- **Standard UX**: Sparkle is the de facto standard for macOS app updates
- **Delta updates**: Sparkle can generate deltas to reduce download size
- **Rollback support**: Users can skip versions if needed
- **No infrastructure cost**: Hosted entirely on GitHub

### Negative

- **Framework dependency**: Adds ~2MB to app size (Sparkle.framework)
- **Key management**: EdDSA private key must be secured in CI secrets
- **Manual appcast updates**: Initial setup requires manual appcast management
- **Sandbox complexity**: May require XPC entitlements for sandboxed installation

### Neutral

- **Info.plist configuration**: Requires `SUFeedURL`, `SUPublicEDKey`, and `SUEnableInstallerLauncherService` entries
- **Entitlements configuration**: Sandboxed builds require Sparkle installer/status mach lookup exceptions
- **Homebrew Cask**: Users installing via Cask may see duplicate update prompts

## Implementation Notes

### Required Info.plist Keys

```xml
<key>SUFeedURL</key>
<string>https://github.com/longdang95/Musik-releases/releases/latest/download/appcast.xml</string>

<key>SUPublicEDKey</key>
<string>YOUR_BASE64_ENCODED_PUBLIC_KEY</string>

<key>SUEnableAutomaticChecks</key>
<true/>

<key>SUScheduledCheckInterval</key>
<integer>86400</integer>

<key>SUEnableInstallerLauncherService</key>
<true/>
```

### Required Sandboxed-App Entitlements

```xml
<key>com.apple.security.temporary-exception.mach-lookup.global-name</key>
<array>
    <string>com.longdang95.Musik-spks</string>
    <string>com.longdang95.Musik-spki</string>
</array>
```

These exceptions are required because Musik is sandboxed and Sparkle installs updates through its installer launcher/status services outside the app sandbox.

### Key Generation

The key pair already exists. Rotating it strands every installed copy until users install one build with the new public key by hand, so do it only if the private key leaks.

```bash
# Print the public key of the key in the login Keychain
.build/artifacts/sparkle/Sparkle/bin/generate_keys -p
```

The Homebrew cask steps run only when the `HOMEBREW_REPO_TOKEN` secret is set.

### Signing and Notarizing a Release

Release CI supports two signing tiers:

1. **Preferred paid-account tier** — `MACOS_CERTIFICATE` contains a Developer ID Application `.p12`, and notarization secrets are configured. CI signs the app, signs/notarizes/staples the DMG, then calculates checksums and Sparkle-signs the final artifact.
2. **Maintainer no-paid-account tier** — `MACOS_CERTIFICATE` contains an Apple Development `.p12` from the maintainer's non-paid developer account. CI signs the app for entitlements/XPC packaging, skips Developer ID DMG signing and notarization, then still signs the update with Sparkle EdDSA.

The release workflow expects these GitHub Secrets for the no-paid-account path:

- `MACOS_CERTIFICATE` — base64-encoded `.p12` containing an Apple Development certificate
- `MACOS_CERTIFICATE_PWD` — password for the `.p12`
- `MACOS_KEYCHAIN_PWD` — temporary CI keychain password
- `SPARKLE_PRIVATE_KEY` — EdDSA private key for the appcast enclosure signature

For the preferred Developer ID path, `MACOS_CERTIFICATE` should instead contain a Developer ID Application `.p12`, and these additional notarization secrets should be configured:

- `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID`

```bash
# No-paid-account path verifies Sparkle packaging and signing integrity, but not Developer ID.
Scripts/verify-release-app.sh .build/app/Musik.app
Scripts/sign-update.sh ./build/Musik-v1.2.3.dmg

# Preferred paid-account path adds Developer ID and notarization checks.
Scripts/verify-release-app.sh --require-developer-id .build/app/Musik.app
codesign --force --timestamp --sign "Developer ID Application: ..." musik-v1.2.3.dmg
xcrun notarytool submit musik-v1.2.3.dmg --wait ...
xcrun stapler staple musik-v1.2.3.dmg
Scripts/sign-update.sh ./build/Musik-v1.2.3.dmg
```

Non-Developer-ID releases may show Gatekeeper warnings because a paid Apple Developer Program membership is required for Developer ID signing and notarization. Sparkle's EdDSA signature still protects update integrity, and Homebrew/GitHub distribution still provides checksums/transport integrity, but this is not equivalent to a notarized Developer ID distribution artifact.

### Broken-Updater Recovery

If a shipped sandboxed build is missing `SUEnableInstallerLauncherService` or the mach lookup exceptions, that build may download an update but fail before launching Sparkle's installer. A later fixed appcast entry cannot repair that already-installed app by itself; affected users need one manual upgrade path, such as downloading the fixed DMG or running the Homebrew upgrade. After the fixed build is installed, future Sparkle updates can use the corrected installer configuration.

## References

- [Sparkle Documentation](https://sparkle-project.org/documentation/)
- [Sparkle GitHub Repository](https://github.com/sparkle-project/Sparkle)
- [Apple Code Signing Guide](https://developer.apple.com/documentation/security/code_signing_services)

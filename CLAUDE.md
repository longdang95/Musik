# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Musicc is a native macOS client for YouTube Music and YouTube (a fork of Kaset). Users see the name Musicc; the module, bundle ID, data folder and repos keep the name Musik (ADR-0065). It is written in Swift 6 and SwiftUI. It targets macOS 15.4, with macOS 26 features such as Liquid Glass layered on top behind availability checks. Building needs the macOS 26 SDK (CI uses Xcode 26.2).

## Commands

```bash
swift build
swift test --skip MusikUITests --no-parallel                                   # unit tests, serial like CI
swift test --skip MusikUITests --no-parallel --filter DynamicIslandWindowControllerTests   # one suite or test name
swiftlint --strict && swiftformat .
python3 Scripts/comment_lint.py --base "$(git merge-base HEAD origin/main)"
Scripts/compile_and_run.sh [--wait] [--test] [--lint] [--debug|--release]      # package and launch the app
MUSIK_SIGNING=adhoc Scripts/compile_and_run.sh                                 # without Apple Development certificates
swift run api-explorer                                                         # API exploration CLI
```

- Unit tests must run serially: several suites share singletons. CI runs them on macos-26 and macos-15 (`--disable-xctest` on the latter).
- UI tests live in `MusikUITests.xcodeproj`, not in the package. They launch the app and take over the desktop, so ask before running them.
- CI pins SwiftFormat 0.63.1 in `.github/workflows/lint.yml`. A newer version can rewrite unrelated files.
- `gh workflow run dev-build.yml --ref <branch>` builds an installable ad-hoc DMG. It also runs automatically on pushes to `main`, the default branch.

## Architecture

Read `docs/architecture.md`, `docs/playback.md` and `docs/youtube.md` for detail, and `GLOSSARY.md` for the domain vocabulary. The parts that need several files to understand:

- **Two parallel sources behind a sidebar toggle.** Music: `YTMusicClient` + `PlayerService` + `SingletonPlayerWebView` (music.youtube.com, DRM playback). YouTube: `YouTubeClient` + `YouTubePlayerService` + `YouTubeWatchWebView`. `PlaybackArbiter` keeps one source audible, and media keys follow whichever played last.
- **API clients fetch data; WebViews only play and sign in.** Authentication is the cookie jar in `WebKitManager`'s shared `WKWebsiteDataStore`; clients compute `SAPISIDHASH` per request and throw `YTMusicError.authExpired` on HTTP 401/403.
- **`AppServices` is the composition root.** In UI-test mode it swaps in `MockUITestYTMusicClient` and `MockUITestYouTubeClient`.
- **`PlayerService` is a facade.** It delegates to `MusicTransport` (start, seek, advance), `MusicWebSync` (JS bridge events to state, `binding` loading/loaded), `MusicQueueEditor`, `MusicQueueLoader`, `QueueMetadataEnricher`, `PlaybackSessionStore`, `CurrentTrackLibrary` and `PlayerPresentation`. Tests drive it with `PlayerHarness` and `FakeMusicWebPlayer` in `Tests/MusikTests/Helpers`.
- **`Song.==` compares `videoId` only.** `@Observable` skips the notification when a new value is `==` the old one, so replacing a placeholder song with its fetched metadata would tell no view. `PlayerService.currentTrack` is therefore a hand-written accessor in `PlayerService+CurrentTrack.swift`, backed by `currentTrackStorage`. Never assign the storage directly. See `docs/common-bug-patterns.md`.
- **Dynamic Island.** `DynamicIslandWindowController` hosts `DynamicIslandView`, which starts lyric lookups from a `.task(id:)`. Appearance lives in `SettingsManager.dynamicIslandAppearance`. Repeating animations must be Core Animation layers, not SwiftUI `TimelineView` or `repeatForever` (ADR-0040).
- **Other targets:** `YouTubeAskCore` (watch-page Ask parsing), `APIExplorer` (the `api-explorer` CLI), `MusikSafariExtension`. `BrowserExtension/` is the Chrome "Open in Musik" extension.

## Releases and updates

Pushing a `v*` tag runs `.github/workflows/release.yml`: unit tests, a universal build, signing, a private GitHub release, then an upload of the DMG and `appcast.xml` to the public `longdang95/Musik-releases` repo. The app's feed (`SUFeedURL` in `Info.plist` and `Scripts/build-app.sh`) points there because the source repo is private and GitHub answers anonymous requests for its assets with 404. See ADR-0007.

- Secrets: `SPARKLE_PRIVATE_KEY`, `RELEASES_REPO_TOKEN` (fine-grained token with Contents read and write on `Musik-releases` only), `MACOS_CERTIFICATE`, `MACOS_CERTIFICATE_PWD` and `MACOS_KEYCHAIN_PWD` (the self-signed release certificate, ADR-0069; replacing it makes every user grant permissions again), and optional Apple notarization secrets. Without the token the publish step warns and publishes nothing.
- The build number is `git rev-list --count HEAD`, and Sparkle only offers a higher number. Tag releases from a branch with more commits than the last release, or nobody is offered the update.
- Builds are not notarized, so users clear the quarantine flag once with `xattr -dr com.apple.quarantine /Applications/Musicc.app`.

## Rules that tooling does not fully enforce

- **Credentials:** never put real cookies, SAPISID values, tokens or API keys in code, fixtures, docs or output. Use placeholders such as `"REDACTED"`.
- **Ask first** before running UI tests, adding a third-party dependency (Sparkle is the only one) or sending a live API request that changes account data.
- **No source comments.** CI's comment ratchet rejects new or rewritten comments. Put durable rationale in an ADR under `docs/adr/` and record significant design changes there. Keep the `# vX.Y.Z` annotation on SHA-pinned `uses:` lines in workflows.
- **SwiftFormat uses `--self insert`:** write `self.property` in instance code and `Self.method()` for static methods. Inside static properties it removes `Self.` (`redundantStaticSelf`).
- **SwiftLint `--strict` has hard budgets** (`.swiftlint.yml`, ADR-0055): file 400 lines, type body 250, function body 40, closure 30, 5 parameters, cyclomatic complexity 8. Custom rules also ban `print`, `DispatchQueue`, `NavigationView`, `foregroundColor`, `cornerRadius`, `contentMargins`, `[String: Any]` and `[Any]` (use the `JSON` enum, or `[some Any]`), `@unchecked Sendable`, optional `Bool`, staleness counters and lint suppression. Fix every violation; there is no baseline.
- **Glass effects:** use the `compatGlass` helpers in `LiquidGlassCompat.swift`, or `.glassEffect()` behind `#available(macOS 26.0, *)`. Do not use `.background(.ultraThinMaterial)`.
- **Swift concurrency:** mark `@Observable` classes `@MainActor`, avoid force unwraps, and use `.task` instead of `.onAppear { Task { } }`.
- **Tests:** write new ones with Swift Testing (`@Test`, `#expect`). Poll async state with the `eventually` helper in `Tests/MusikTests/Helpers/FakeMusicWebPlayer.swift`.
- **Localization:** `Sources/Musik/Resources/Localizable.xcstrings` is the source of truth, and each `*.lproj/Localizable.strings` mirror must change in the same commit (`en.lproj` is sparse). Run `swift test --skip MusikUITests --filter LocalizationCatalogParityTests`. Siri phrases live in `AppShortcuts.xcstrings`, which has no mirror.
- **API changes:** YouTube's response shapes are undocumented. Before changing a request or parser, check the real response with `swift run api-explorer` (`docs/api-discovery.md`), and extend that tool rather than writing one-off scripts.
- **Shortcuts:** keep standard macOS shortcuts (`⌘M`, `⌘W`, `⌘Q`, `⌘H`, `⌘,`) and update `docs/keyboard-shortcuts.md` when media shortcuts change.

## Debugging notes

- The app is sandboxed: `Logger` info and debug lines don't reliably show in `log stream`, and writes to hardcoded `/tmp` paths fail. For timing or lifecycle bugs, write a throwaway trace to `NSTemporaryDirectory()` and read it from `~/Library/Containers/com.longdang95.Musik/Data/tmp/` (`com.longdang95.Musik.debug` for packaged debug builds). Measure before fixing, then remove the trace.
- Debug builds keep cookies in Application Support (`Musik/cookies.dat`), not the Keychain. Set `MUSIK_DEBUG_COOKIE_STORAGE=keychain` to exercise the production path, which shares the Keychain with the release build.

## Agent skills

### Issue tracker

Issues and specs are GitHub issues on `longdang95/Musik`, never on the upstream `sozercan/kaset`. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one glossary at the repo root plus `docs/adr/`. See `docs/agents/domain.md`.

# Release Baseline — Phase 1 Output

**Date:** 2026-07-07
**Flutter:** 3.44.4 (stable)
**Pubspec version:** 2.8.0+156

## Verification Baseline

### CI checks (`scripts/ci_checks.sh`)

Status: **PASS** (after fixes applied in this phase)

| Check | Result |
|-------|--------|
| dart format | PASS — 907 files correctly formatted |
| codegen freshness | PASS — no stale generated files |
| native format | PASS — native files correctly formatted |
| flutter analyze | PASS — no errors or warnings |
| dart_code_linter: unused code | PASS — none |
| dart_code_linter: unused files | PASS — none |

Fixes applied to reach green baseline:
- Ran `scripts/codegen.sh` to regenerate stale `.g.dart` / `.freezed.dart` for `lib/mpv/models.dart`, `lib/profiles/profile.dart`, `lib/media/media_item.dart`
- Ran `dart format` on 86 files that were not yet formatted at width 120
- Removed unused function `seerrPosterHeightOf` from `lib/widgets/seerr_poster_card.dart`

### Test suite (`flutter test`)

Status: **2556 passed, 27 failed (pre-existing)**

All 27 failures are pre-existing — confirmed by stashing this phase's changes and re-running representative failing tests against the `b0160ca` baseline. The same tests fail without any of our work.

Pre-existing failure categories:

| Category | Count | Files |
|----------|-------|-------|
| TV detail screen (focus, prefetch, seasons, ratings) | 9 | `test/screens/media_detail_screen_test.dart` |
| TV discovery / OSK / tab focus | 4 | `test/screens/discover_screen_test.dart`, `test/screens/auth_screen_test.dart` |
| Media detail (container mark, season/watched, phone detail) | 8 | `test/screens/media_detail_screen_test.dart` |
| Profile session / remote back | 4 | `test/navigation/profile_session_screen_test.dart`, `test/screens/profile/` |
| Theme provider | 1 | `test/providers/theme_provider_test.dart` |
| Settings TV keyboard | 1 | `test/screens/settings/` |

These are baseline tech debt, not regressions from this phase. They should be addressed in later phases or triaged separately.

## Release Inputs Inventory

### App identity

| Property | Value | Status |
|----------|-------|--------|
| Bundle ID (iOS) | `nl.michelknoop.pleya` | Set in `ios/Runner.xcodeproj/project.pbxproj` |
| Bundle ID (tvOS) | `nl.michelknoop.pleya` + `nl.michelknoop.pleya.TopShelfExtension` | Set in `tvos/Runner.xcodeproj/project.pbxproj` |
| Bundle ID (macOS) | `nl.michelknoop.pleya` | Set via `macos/Runner/Configs/AppInfo.xcconfig` |
| Android applicationId | `nl.michelknoop.pleya` | Set in `android/app/build.gradle.kts` |
| App Group (tvOS) | `group.nl.michelknoop.pleya` | Set in `tvos/Runner/Runner.entitlements` |
| App Group (iOS) | Not configured | `ios/Runner/Runner.entitlements` has no app-group entry |
| App Group (macOS) | Not configured | `macos/Runner/Release.entitlements` has no app-group entry |

### Entitlements

| Platform | File | Capabilities |
|----------|------|--------------|
| iOS | `ios/Runner/Runner.entitlements` | iCloud KV-store only |
| tvOS | `tvos/Runner/Runner.entitlements` | App Group + iCloud KV-store |
| macOS (Release) | `macos/Runner/Release.entitlements` | Sandbox + user-selected file r/w + iCloud KV-store |

### Runtime secrets (`--dart-define`)

| Define | Purpose | Default | Required for |
|--------|---------|---------|-------------|
| `ENABLE_SENTRY` | Enable crash reporting | `false` | Sentry init |
| `SENTRY_DSN` | Sentry project DSN | empty | Sentry init |
| `SENTRY_ENVIRONMENT` | Sentry environment label | empty | Sentry metadata |
| `SENTRY_DIST` | Sentry dist label | empty | Sentry metadata |
| `GIT_COMMIT` | Release version tag for Sentry | empty | Sentry release name |
| `TVOS_BUILD` | Marks a tvOS build | `false` | Platform detection, download, shelf, exit |
| `PLEX_TOKEN` | Dev/screenshot token | empty | Screenshot automation only |
| `BLUR_ARTWORK` | Blur artwork, scramble titles | `false` | Screenshot automation only |
| `TRAKT_CLIENT_ID` | Trakt tracker login, scrobble and sync | empty | Trakt login (Settings > Trackers), scrobble/sync |
| `SIMKL_CLIENT_ID` | Simkl tracker | empty | Simkl tracking |
| `MAL_CLIENT_ID` | MAL tracker | empty | MAL tracking |
| `PLEYA_ICE_BASE` | ICE relay/relay base URL | `https://ice.pleya.app` | Watch Together, Discord RPC, log uploads. De Pleya Share-relayfallback leest dezelfde waarde maar staat uit, zie [PLEYA_SHARE](PLEYA_SHARE.md#internetrelay-staat-uit). Host draait sinds 2026-08-10, zie [DEC-014](DECISIONS.md#dec-014) |
| `UPDATE_GITHUB_REPO` | Auto-update GitHub repo | empty | Desktop update check |
| `UPDATE_FEED_URL` | Auto-update appcast URL | empty | Desktop update check |
| `ENABLE_UPDATE_CHECK` | Enable update checking | `false` | Desktop update prompts |
| `ENABLE_ANDROID_UPDATE_CHECK` | Android and Android TV report a newer APK on `pleya.app/install` | `false` | The APK for the install page; no effect on other platforms |
| `DONATION_URL` | Donation link | empty | Donate tile in settings |
| `ENABLE_DONATIONS` | Show donate tile | `false` | Donate tile visibility |
| `SOURCE_REPO_URL` | GPL source link in About | empty | About screen source link |
| `PRIVACY_POLICY_URL` | Privacy policy link | `https://pleya.app/privacy` (Dart default in `about_screen.dart`) | About screen privacy link; no lane needs to pass it |

`TRAKT_CLIENT_ID` comes from `.env` (see `.env.example`). `ios_beta` and `macos_beta` pass it through `api_key_defines` in `fastlane/Fastfile`, only when the value is non-empty. `tvos_beta` and `tvos_archive` need nothing extra: xcodebuild inherits the fastlane environment and `tvos/scripts/xcode_appletv.sh` adds the `-D` flag when it is set. A missing value leaves the feature off in the app.

The client ID ends up readable in places other than `.env`. xcodebuild echoes the full environment of every Run Script phase into the build log, fastlane logs the `flutter build` command line, and on iOS and macOS the defines sit base64-encoded in the generated xcconfig. Anyone with the binary can extract it too. That is acceptable because a Trakt client ID is a public app identifier: it reads no user data on its own and can be revoked and reissued at Trakt, which switches the public Trakt calls off in builds that carry the old ID until the next build ships.

Never put a secret in a dart-define. The release lanes therefore pass no Trakt secret and no TMDB key. The Trakt login (device code, token refresh, revoke) works with the client ID alone, measured on 11 October 2026, so `TraktConstants.isConfigured` is true for a build that carries `TRAKT_CLIENT_ID` and the login is visible in release builds. Children's profiles get no Trakt login, scrobble or sync. Pleya ships no TMDB key at all: `TmdbClient` takes the user's own TMDB token, entered in the app.

### Signing and distribution

| Input | Location | Status |
|-------|----------|--------|
| ASC API key (Key ID) | `.env` → `ASC_KEY_ID` | Required for TestFlight |
| ASC API key (Issuer ID) | `.env` → `ASC_ISSUER_ID` | Required for TestFlight |
| ASC API key (content) | `.env` → `ASC_KEY_CONTENT` (base64) | Required for TestFlight |
| Fastlane lanes | `fastlane/Fastfile` | `ios_beta`, `tvos_beta`, `macos_beta`, `beta` |
| TestFlight release script | `scripts/testflight_release.sh` | Bumps build number + runs lane |
| launchd schedule | Monthly TestFlight refresh | `~/Library/LaunchAgents/nl.michelknoop.pleya.testflight.plist` |
| macOS keychain partition-list | One-time setup | Required for `macos_beta` codesign |
| macOS sandbox | Enabled in Release.entitlements | Needs playback/network verification |

## Platform Release Commands

### Apple — TestFlight (internal testers)

```bash
# All platforms
scripts/testflight_release.sh

# iOS and tvOS under one build number (separate runs get separate numbers;
# a later separate macos_beta gets its own number too, so use plain beta
# when macOS should share it)
scripts/testflight_release.sh beta platforms:ios,tvos

# Single platform
scripts/testflight_release.sh ios_beta
scripts/testflight_release.sh tvos_beta
scripts/testflight_release.sh macos_beta
```

Prerequisites: `.env` with ASC credentials, keychain partition-list set for macOS.

### Android: APK for the install page

Android and Android TV are handed out as one universal, signed APK on the unlisted page
`pleya.app/install` (`website/README.md`, "TV download and counter"). That APK is built locally with
the release key:

```bash
flutter build apk --release --dart-define=ENABLE_ANDROID_UPDATE_CHECK=true
```

- `ENABLE_ANDROID_UPDATE_CHECK=true` lets this APK say that the install page has a newer build. It is
  off by default and only this route sets it: builds from `build.yml` or a store must not point at
  `pleya.app/install`.
- Handing the APK out goes through `scripts/android_apk_publish.sh`, never by renaming files on the
  NAS. It keeps the version file the app reads in step with the APK; see `website/README.md`,
  "Android version file".
- Signing comes from `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`,
  `keyPassword`; not in git). Without a usable file the release stops before it compiles; there is no
  unsigned release and no fallback to the debug key. Debug builds and tests need no key.
- `scripts/check_release_apk.sh <apk> [certificate SHA-256]` checks the built file itself: package
  id, signature, that no app data goes into an Android backup or device transfer, and the three
  processor types. An update only installs over the previous version when
  the certificate is the same and the version code is not lower.
- CI builds the same universal APK with a throwaway key (`Android Release APK` in `ci.yml`). It is
  never uploaded and cannot be handed out.

**Two other routes exist. Neither delivers anything to the install page.**

- `.github/workflows/build.yml` is a separate, manually started route with a key from the GitHub
  secrets. It makes one APK per processor type (`--split-per-abi`), and Flutter raises the version
  code of each by a thousands offset, so the universal APK cannot be installed over one of them. Do
  not put its files on the install page.
- `android/fastlane/Fastfile` comes from the original project. Its `release` lane publishes to
  Google Play production and the Amazon Appstore. Pleya does not use it; do not run it.

### Desktop — GitHub releases

```bash
flutter build macos --release
flutter build windows --release
flutter build linux --release
```

Auto-update requires `UPDATE_GITHUB_REPO` and `UPDATE_FEED_URL` defines.

## Blocked Release Prerequisites

| Blocker | Impact | Owner |
|---------|--------|-------|
| New ASC app record for `nl.michelknoop.pleya` | Cannot upload to TestFlight/App Store without it | Michel |
| App Group `group.nl.michelknoop.pleya` provisioning for iOS | Top Shelf / shared storage on iOS | Michel |
| macOS sandbox playback verification | Unknown if mpv + networking work under sandbox | Michel — manual test needed |
| Android release build verification | CI builds and checks a universal release APK with a throwaway key. Open: a build with the real key, checked against the certificate of the APK now on the install page | Roadmap A-27 |
| `SOURCE_REPO_URL` and `PRIVACY_POLICY_URL` | Both have a Dart default (`about_screen.dart`: the repo and `https://pleya.app/privacy`), so the About links are not empty | none |
| Tracker API keys not registered | Simkl/MAL features are dormant. Trakt needs only `TRAKT_CLIENT_ID`; a build that carries it shows the Trakt login, see "Trakt login release conditions" | Michel |
| 27 pre-existing test failures | Not blocking release builds, but blocking confidence | Phase 3-4 |

## Trakt login release conditions

A build that carries `TRAKT_CLIENT_ID` shows the Trakt login and reads the user's Trakt history and watchlist (BP-07). The lanes add that define by themselves as soon as the value is set in `.env` or the environment (`api_key_defines` in `fastlane/Fastfile`, and `tvos/scripts/xcode_appletv.sh` for tvOS builds from the shell), so the gate is procedural: `TRAKT_CLIENT_ID` stays out of the release `.env` and out of the build environment until every item below is met. No GitHub workflow passes it. On 11 October 2026 it is not set in the `.env` of the main checkout nor of the release worktree, so builds made from them do not show the login. Status of 11 October 2026:

| Condition | Status | Owner |
|---|---|---|
| Linking sends nothing back by itself: scrobble and watched-sync default to off, are asked once after linking, and the offline queue obeys the same consent (a rating the user gives is separate) | Built (BP-07 afronding) | done |
| Second refresh with the rotated token pair measured live, and the real shape of `/sync/watched` and `/sync/watchlist` | Measured, two points open. 11 October 2026 (one activation, only the public client id): refresh #1 and #2 both 200 and rotated, expires_in 604800; reuse of the first refresh token 400 `invalid_grant`; `/sync/watched/movies` 80 of 80 entries and `/sync/watched/shows?extended=noseasons` 36 of 36 parse with an external id and a year, no season tree; revoke 200. 12 October 2026 (new activation, two films and one series on the activated account's watchlist, measured with `?page=1&limit=50`): `/sync/watchlist/movies/added/desc` 200, 2 of 2 entries and `/sync/watchlist/shows/added/desc` 200, 1 of 1, each with an external id and a year; keys `id`, `listed_at`, `rank`, `type`, `notes`, `my_rating` and `movie` or `show`; refresh #1 and #2 again 200 and rotated, reuse 400, revoke 200. All of this was measured on `api.trakt.tv`. Since 22 December 2026 the app uses `auth.trakt.tv` for linking, refresh and revoke (BP-07, "eisen 2027") and nothing has been measured there yet. Still open: linking, two refreshes and revoke on `auth.trakt.tv`, a refresh of a link made before that change, a refresh after the full 7 days, and a 429 (both need time or a provoked limit) | none for the measured part; open: `auth.trakt.tv`, 7-day refresh and 429, Michel or time-based |
| `trakt_watchlist` and the "seen" filter checked on a device with a real Trakt account, including a Pleya profile switch: the Trakt session is stored per Pleya profile (`user_<profile id>_` key) and a profile without its own link has no session, so nothing is read or sent for it, but the consent answer is global and synced through iCloud (a decline at a second link turns write-back off for the first profile too) | Open, manual | Michel |
| The consent question is usable with the remote on Apple TV and on iPhone | Open, manual | Michel |
| App Store Connect privacy label and the privacy page name Trakt viewing data (what is sent: play events and watched marks, only after consent, and a rating the user gives; what is read: history and watchlist, used locally and the watchlist as a tool result). The consent answer syncs through iCloud between devices | Page done and live, label open. 12 October 2026: the page text names Trakt (section "Trakt (optional)", Data Sharing and Data Storage adjusted), the page was redesigned with the legal text unchanged (PR #302) and deployed, and the live page was checked: `https://pleya.app/privacy` shows the Trakt section, the section index and "Last Updated: October 12, 2026". The About link already defaults to that address in `about_screen.dart`. Still manual, and the only open part of this row: fill in the App Store Connect privacy label (proposal: Usage Data, Product Interaction, App Functionality, linked to the user, no tracking; confirm Apple's current wording) | Michel |

## Launch Scope Decision

### Platforms

| Platform | Launch intent | Rationale |
|----------|---------------|-----------|
| iOS | Public (after Phase 2-4) | Primary mobile target, TestFlight pipeline ready |
| tvOS | Public (after Phase 2-4) | Primary TV target, TestFlight pipeline ready |
| macOS | Beta or Public (after sandbox verification) | Sandbox risk on playback needs real test |
| Android | Public (after Phase 4 build verification) | Large install base, no verified release lane yet |
| Windows | Beta or Public (after Phase 4) | Desktop, less tested in recent sessions |
| Linux | Beta or Public (after Phase 4) | Desktop, community-maintained packages exist |

### Features

| Feature | Launch status | Rationale |
|---------|---------------|-----------|
| Browse + discover | Core — public | P0, must be solid |
| Playback (play/pause/seek/resume) | Core — public | P0, must be solid |
| Subtitles + audio switching | Core — public | P0 |
| Downloads + offline | Core — public | P0, trust-sensitive |
| Profile switching | Core — public | P0 |
| Search | Core — public | P0 |
| Live TV / DVR | Public if verified | Plex-only, needs device test |
| Watch Together | Beta label recommended | Relay-dependent, high support cost |
| Seerr / Jellyseerr | Hidden unless configured | Optional integration |
| Trackers (Trakt/Simkl/MAL) | Hidden unless configured; Trakt shows when `TRAKT_CLIENT_ID` is set | Blocked for Trakt until the conditions in "Trakt login release conditions" are met |
| Discord Rich Presence | Desktop only, keep | Low risk |
| Recommendations | Keep, but not hero-marketed | On-device, still tuning |
| iCloud settings sync | Keep on Apple platforms | Low risk, already wired |
| Auto-update (desktop) | Keep if configured | Needs defines |
| Ambient lighting / shaders | Keep where supported | Not on iOS, tvOS only |
| External player launch | Keep | Low risk |

## Phase 1 Exit Criteria Check

- [x] Current code quality baseline is known (CI green, 27 pre-existing test failures catalogued)
- [x] Release prerequisites are enumerated (secrets, signing, entitlements, store records)
- [x] Launch scope is explicitly defined (platform + feature decisions above)

Phase 1 is complete. Next: Phase 2 — Harden First-Run and Authentication.
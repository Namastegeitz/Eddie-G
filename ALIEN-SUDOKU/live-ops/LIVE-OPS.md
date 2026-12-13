# Alien Protocol: live ops runbook

For the live-ops crew (skill `live-ops-crew`, agents `.claude/agents/live-*.md`). Keep it true: the
crew acts on what this file says. Paths below are relative to `ALIEN-SUDOKU/`.

## Where it is live
| Platform | Store / URL | Track | Version (build) | Since |
|---|---|---|---|---|
| Android | Google Play `com.eddieg.aliensudoku` ("Alien Protocol: Sudoku") | internal test | 1.5.0 (versionCode 6) | Dec 13, 2026 |
| Android | (built, not uploaded) | next: closed test | 1.5.0 (versionCode 7): new name, symbols inside | Dec 13, 2026 |
| Web | https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/ | public | 1.5.0 | Dec 13, 2026 |
| iOS | App Store `com.eddieg.aliensudoku` | not yet (Codemagic → TestFlight) | | |
| Desktop | Windows, macOS, Linux builds in `builds/desktop/` | not published | 1.5.0 | |

## Signals: where problems show up
| Source | On? | How the crew reads it |
|---|---|---|
| Sentry (all platforms) | **off**: needs `VITE_SENTRY_DSN` at build time (guide C2) | then: a Sentry connector, or an API token saved for sentry.io (request_credential) |
| Firebase Crashlytics (Android, iOS) | **off**: needs `google-services.json` / `GoogleService-Info.plist` (guide C1) | Firebase console screenshots or exports from Eddie |
| Play Console: Android vitals, pre-launch report | on (internal test) | screenshots or CSV from Eddie (Quality → Android vitals → Crashes and ANRs) |
| Play Console: ratings and reviews | after production | screenshots or the reviews CSV from Eddie |
| Tester bug board: Launch Control → Bugs & feedback | on | the artifact database of https://claude.ai/artifact/LzbsCTPkTUsxyLLCUWCgRM (`feedback/README.md`) |
| In-game "Send feedback or report a bug" email (holds the last 5 errors) | **off**: needs `supportEmail` in `game/src/data/publisher.js` | Eddie forwards or pastes the emails |
| Web smoke test | on | `node .claude/skills/live-ops-crew/scripts/smoke_web.mjs https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/` |

## Switches: turn a broken part off without a release (Eddie's go first)
Firebase Remote Config, iOS and Android only (`game/src/platform/remote.js`). **They work only once
Firebase is set up (guide C1).** Values are fetched at most every 12 hours and apply on the next
launch, never mid-game, so a switch takes up to a day to reach everyone.

| Key | Default | Effect when changed |
|---|---|---|
| `disable_ads` | false | true: no ads at all |
| `disable_interstitials` | false | true: no between-game ads |
| `disable_rewarded` | false | true: no ad-for-hint offers |
| `hints_ads_enabled` | true | false: no ad-for-hint offers |
| `hints_shop_enabled` | true | false: hides the Supply Drop (stops hint pack sales) |
| `hints_free_per_game` / `hints_free_claim_per_game` / `hints_ads_per_game` | 3 / 1 / 10 | hint allowances per game |
| `hints_zen_unlimited` | true | false: Zen hints follow the normal pots |
| `deepfield_enabled` | true | false: living cosmos off for everyone (Canvas2D sky instead) |
| `min_version` / `force_below_version` / `update_message` | '' | ask or force players on old versions to update |

Web and desktop have no remote switches: a fix there is a redeploy (web: gh-pages `alien-sudoku/`, with Eddie's go).

## Reproduce and test (from `game/`)
- Unit: `npx vitest run` (171) · Browser: `PW_CHROMIUM=/opt/pw-browsers/chromium npx playwright test --trace off`
- Screenshots: `npm run test:visual` · Speed: see CLAUDE.md (benchmark the previous release too)
- Repro helpers (web build with `#e2e`): `?store=mock` (`window.__alienMockStore`), `?ads=mock`
  (`window.__alienMockAd`), hooks `window.__alienHints`, `__alienSession`, `__alienEvents`;
  `?webgl=force` / `?webgl=0`, `?fps=1`. Headless browsers draw WebGL on the CPU, so WebGL bugs need `?webgl=force`.
- Saves: localStorage / Capacitor Preferences under `alien-sudoku:*` keys (`core/profile.js`, `core/storage.js`).

## Release
- Steps: `CLAUDE.md` → Release. Android: skill `android-play-release` (`check_aab.py` must say ready).
- Last numbers uploaded: Android versionCode **6**; 7 is built but not uploaded. iOS: none yet.
- The next patch is 1.5.1. Before production, Android needs the real AdMob ids (versionCode 8 or higher).
- Roll back: `CLAUDE.md` → Roll back (Play: Halt rollout; App Store: Pause phased release; Remote Config switches).

## Owner-only (Eddie)
Play Console, App Store Connect, Firebase and AdMob consoles, Remote Config changes, the upload key,
replies to players and reviews, anything that costs money.

## Gaps (to-dos that make the crew blind)
- Crash reporting is off: add the Sentry DSN (C2) and the Firebase files (C1). Until then the crew
  sees crashes only through Play vitals screenshots and tester reports.
- Remote switches do nothing until Firebase is set up.
- No support email, so the in-game bug report button is hidden.

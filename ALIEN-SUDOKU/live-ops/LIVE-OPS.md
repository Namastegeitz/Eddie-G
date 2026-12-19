# Alien Protocol: live ops runbook

For the live-ops crew (skill `live-ops-crew`, agents `.claude/agents/live-*.md`). Keep it true: the
crew acts on what this file says. Paths below are relative to `ALIEN-SUDOKU/`.

## Where it is live
| Platform | Store / URL | Track | Version (build) | Since |
|---|---|---|---|---|
| Android | Google Play `com.eddieg.aliensudoku` ("Alien Protocol: Sudoku") | internal test | 1.5.0 (versionCode 6) | Dec 13, 2026 |
| Android | Google Play `com.eddieg.aliensudoku` | closed test (Alpha), all countries: **published** to testers (with the store listing, which only testers see until production) | 1.5.0 (versionCode 8): new name, symbols inside, Sentry on. 7 was never uploaded | sent Dec 18, 2026 3:24 PM, published the same evening (submission 1) |
| Web | https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/ | public | 1.5.0, Sentry on | Dec 13, 2026 |
| iOS | App Store `com.eddieg.aliensudoku` | not yet (Codemagic → TestFlight) | | |
| Desktop | Windows, macOS, Linux builds in `builds/desktop/` | not published | 1.5.0 | |

## Signals: where problems show up
| Source | On? | How the crew reads it |
|---|---|---|
| Sentry (all platforms) | **on** since Dec 13, 2026: project `aethertek/alien-sudoku` (https://aethertek.sentry.io/projects/alien-sudoku/), in the web build and Android versionCode 8 and later | Sentry connector: `search_issues` (organizationSlug `aethertek`, regionUrl `https://us.sentry.io`, projectSlugOrId `alien-sudoku`, period `24h`), then `get_issue_details` / `get_event_stacktrace`. Releases are `alien-sudoku@<version>`, tag `platform` = web, android, ios or desktop |
| Firebase Crashlytics (Android, iOS) | **off**: needs `google-services.json` / `GoogleService-Info.plist` (guide C2) | Firebase console screenshots or exports from Eddie |
| Play Console: Android vitals, pre-launch report | on (internal test, closed test Alpha) | screenshots or CSV from Eddie (Quality → Android vitals → Crashes and ANRs) |
| Play Console: ratings and reviews | after production | screenshots or the reviews CSV from Eddie |
| Tester bug board: Launch Control → Bugs & feedback | on | the artifact database of https://claude.ai/artifact/LzbsCTPkTUsxyLLCUWCgRM (`feedback/README.md`) |
| In-game "Send feedback or report a bug" email (holds the last 5 errors) | **off**: needs `supportEmail` in `game/src/data/publisher.js` | Eddie forwards or pastes the emails |
| Web smoke test | on | `node .claude/skills/live-ops-crew/scripts/smoke_web.mjs https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/` |
| Sentry wiring check | on | from `game/`: `PW_CHROMIUM=/opt/pw-browsers/chromium node tools/sentry-check.mjs <live URL>` (no launch pings, one report per error, nothing when the player turns reports off; sends nothing to Sentry for real) |

## Switches: turn a broken part off without a release (Eddie's go first)
Firebase Remote Config, iOS and Android only (`game/src/platform/remote.js`). **They work only once
Firebase is set up (guide C2).** Values are fetched at most every 12 hours and apply on the next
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
| `powerups_enabled` | true | false: no power-ups anywhere (button, tray, effects, Salvage Crates); owned ones stay saved |
| `holidays_enabled` | true | false: no alien holiday events (menu banner, holiday Daily look and sky, event win count); crews already kept stay usable |
| `min_version` / `force_below_version` / `update_message` | '' | ask or force players on old versions to update |

Web and desktop have no remote switches: a fix there is a redeploy (web: gh-pages `alien-sudoku/`, with Eddie's go).

## Reproduce and test (from `game/`)
- Unit: `npx vitest run` (202) · Browser: `PW_CHROMIUM=/opt/pw-browsers/chromium npx playwright test --trace off`
- Screenshots: `npm run test:visual` · Speed: see CLAUDE.md (benchmark the previous release too)
- Repro helpers (web build with `#e2e`): `?store=mock` (`window.__alienMockStore`), `?ads=mock`
  (`window.__alienMockAd`), hooks `window.__alienHints`, `__alienSession`, `__alienEvents`;
  `?webgl=force` / `?webgl=0`, `?fps=1`. Headless browsers draw WebGL on the CPU, so WebGL bugs need `?webgl=force`.
- Saves: localStorage / Capacitor Preferences under `alien-sudoku:*` keys (`core/profile.js`, `core/storage.js`).

## Release
- Steps: `CLAUDE.md` → Release. Android: skill `android-play-release` (`check_aab.py` must say ready).
- Last numbers uploaded: Android versionCode **8** (closed test Alpha, Dec 18, 2026; 6 is on internal test; 7 skipped). iOS: none yet.
- The next patch is 1.5.1. Before production, Android needs the real AdMob ids (versionCode 9 or higher).
- Roll back: `CLAUDE.md` → Roll back (Play: Halt rollout; App Store: Pause phased release; Remote Config switches).

## Daily automatic check
A scheduled task ("Alien Protocol daily live check") starts a fresh cloud session every day at 12:43 UTC
(7:43 AM US Eastern in winter). It runs Mode A of the `live-ops-crew` skill: Sentry issues from the last
24 hours, the web smoke test, the Sentry wiring check and the bug board, then triage. It may fix and
verify on the branch, but never uploads, publishes or flips a switch. It logs one line in `checks.md`,
pushes it, and sends Eddie a phone notification with the status light. Change the time or pause it from
the scheduled tasks list in Claude, or ask Claude. Task id `trig_01DWxabmWAT2R7xbus3WMsQa`
(https://claude.ai/code/routines/trig_01DWxabmWAT2R7xbus3WMsQa). The Sentry connector could not be attached
from the chat: Eddie adds it on that page, or the check runs without Sentry and says so.

## Owner-only (Eddie)
Play Console, App Store Connect, Firebase and AdMob consoles, Remote Config changes, the upload key,
replies to players and reviews, anything that costs money.

## Gaps (to-dos that make the crew blind)
- Firebase Crashlytics is off: needs the Firebase files (guide C2). Sentry covers crashes meanwhile.
- Sentry stack traces are minified (no source maps uploaded yet; that needs a Sentry auth token).
  To read one, build the same version from git with `npx vite build --sourcemap` and map the line.
- Eddie: turn on Sentry's "Prevent Storing of IP Addresses" (the SDK already sends `infer_ip: never`).
- Remote switches do nothing until Firebase is set up.
- No support email, so the in-game bug report button is hidden.

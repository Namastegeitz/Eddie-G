# Alien Protocol (formerly Alien Sudoku): notes for Claude

Read first: `UPGRADE_LEDGER.md` (what earlier upgrade runs finished; skip those), then
`UPGRADE_REPORT.md` (latest run), `store-launch/STEP-BY-STEP.md` (where the store launch stands).

## The project
- Game in `game/`: vanilla JS + Vite 8, Capacitor 8 (iOS, Android), Electron 45 (desktop), PWA (web).
- Bundle / package id `com.eddieg.aliensudoku`: never change it.
- Name: **Alien Protocol** (renamed from Alien Sudoku on Dec 13, 2026; Play title "Alien Protocol: Sudoku").
  Only the name players see changed. Keep `alien-sudoku` in storage keys, URLs, folder and file names,
  Saves and links depend on them.
  Desktop pins its save folder to `Alien Sudoku` (`desktop/main.cjs`).
- No backend. Saves live in localStorage / Capacitor Preferences (`core/profile.js`, `core/storage.js`).
  New settings get defaults through `DEFAULT_SETTINGS` merging, so old saves keep loading.
- Owner choices on record: personal/individual store accounts; Sentry + Firebase Crashlytics
  (free) for crash reports; Remote Config, in-app review, Text Zoom: yes; desktop code signing:
  not now; PostHog analytics: no (the policy promises no analytics).

## Build
```bash
cd ALIEN-SUDOKU/game
npm ci                                         # @sentry/browser is pinned exactly (Sentry's version check)
npm run build                                  # web build in dist/ (PWA)
node tools/package-artifact.mjs /tmp/out       # one-file game -> builds/web/AlienSudoku.html
node tools/build-site.mjs                      # website -> builds/site/ (publish to gh-pages /alien-sudoku/)
npx cap sync android && (cd android && ./gradlew bundleRelease assembleRelease)
cd desktop && npm run dist:win && npm run dist:linux   # mac: npx electron-builder --mac zip --x64 / --arm64
```
- Android SDK: the "eddie-g" cloud environment allows dl.google.com; install cmdline-tools,
  `platforms;android-36`, `build-tools;36.0.0` and `ndk;28.2.13676358` into /opt/android-sdk.
  The NDK puts the native debug symbols inside the AAB (`debugSymbolLevel 'SYMBOL_TABLE'`, plus the copy
  step at the end of `app/build.gradle` for the prebuilt Sentry/AndroidX libraries that come stripped).
  Without them the build passes but Play warns "not uploaded debug symbols".
- Before any Play upload: `python3 ../../.claude/skills/android-play-release/scripts/check_aab.py
  android/app/build/outputs/bundle/release/app-release.aab` must say "ready for Play"
  (skill `android-play-release`, for every game in this repo).
- Android signing: `game/android/keystore.properties` (git-ignored) pointing at the owner's
  `alien-protocol-upload.jks` (new on Dec 13, 2026; `builds/android/README.md`). The owner keeps the key and
  password; ask for them. Never commit either. Version codes used on Play: 6 (internal test, Dec 13, 2026),
  8 (closed test Alpha, published to testers Dec 18, 2026: Alien Protocol name, symbols inside, Sentry on).
  7 was built without Sentry and skipped. The build default is 8: raise it for every new build (9 = real AdMob ids).
- iOS: no Mac. `codemagic.yaml` (repo root) builds, signs through an App Store Connect API key
  and uploads to TestFlight. Codemagic also has an Android workflow.
- Firebase files (`android/app/google-services.json`, `ios/App/App/GoogleService-Info.plist`)
  are git-ignored. When present, the build turns Crashlytics and Remote Config on (`__FIREBASE__`).
  Sentry is on (Dec 13, 2026): project `aethertek/alien-sudoku`, `VITE_SENTRY_DSN` in `game/.env.local`
  (git-ignored) and in `codemagic.yaml` (a DSN is public). Crash reports only: no session pings, nothing
  when the player turns reports off. Check a build with `node tools/sentry-check.mjs [url]`.
  The browser tests build without the DSN (`playwright.config.js`), so tests never reach Sentry.
- Living cosmos (1.4.0): `src/scene/deepfield/` (engine), `src/ui/cosmos.js` (which screen shows what,
  Settings > Graphics > Living cosmos, Remote Config `deepfield_enabled`). Preview tools in `tools/preview/`.
- Lineups above Alien: Void Sovereigns (`ultra`, `glyphs/sovereigns.js`, `sov-` ids) and The Entangled
  (`quantum`, `glyphs/entangled.js`, `ent-` ids), difficulty-only like the Star Cadets; per-style CSS near the end
  of `styles/themes.css`. Preview both (glyphs + a phone board): `tools/preview/lineups.mjs` (header has the steps).
- Hints (1.5.0): `game/hints.js` (which cell, why), `game/hint-manager.js` (free → ad → Hint Bank pots,
  per-game counters in the save, Daily counters by date), `core/hint-bank.js` (bought hints + purchase
  ledger; kept on Reset), `ui/supply-drop.js` (the shop), `platform/billing.js` (RevenueCat adapter + a
  mock), rewarded hints in `platform/ads.js`. Owner setup: `store-launch/iap-setup.md`.
- New species (Unreleased, wave 1 = Easy, wave 2 = Medium): extra alien lineups per difficulty, 3 each, released
  one difficulty per update. `data/species.js` (which lineups, unlock rule: #1/#2/#3 after 3/10/25 wins at that
  difficulty in any mode, progress text). Wins = `stats.byDiff[d].won` (Quick, Campaign, Daily) + `zenDuelWins` (Zen and Duel,
  counted from the species release; they stay out of the other stats), so nothing is stored per unlock and old
  saves unlock at once. The pick is `settings.lineups[d]` (missing = Classic, today's `lineupFor`); a locked or
  unknown pick plays Classic. `ui/glyphs.js difficultyLineup` applies it in every mode. Settings > Glyph lineup &
  theme shows a row per difficulty that has species (`DIFFS.filter(hasSpecies)`); a win that unlocks one emits
  `species-unlocked` (toast over the result card, `main.js`). Easy lineups (`EASY_LINEUPS`: softies + species)
  take the Easy colors (`easyTheme(palette, lineup)`) and share `html[data-style='neutral']` CSS. Species stay out
  of `SYMBOL_SET_ORDER` ("Symbol sets x / y", Archivist), Duel looks and the living cosmos.
  Medium (wave 2, "playful troublemakers"): `pixelpests` (Pixel Pests, ids `pxp-`, pixel art drawn from text
  rows with an automatic outline), `jellyreef` (Jelly Reef, `jly-`), `tinkerbots` (Tinker Bots, `tnk-`). Each has
  its own THEMES entry with a `mood` (style `pixel`, `reef`, `clockwork`; fonts the game already ships: Bungee,
  Quicksand, Audiowide) and its own board CSS at the end of `styles/themes.css` (`[data-theme='<key>']`;
  bubbles, gear and light rays stop for Reduce motion and Glow off). Classic Medium = Star Cadets (Campaign,
  Daily, Quick) and Alien Creatures (Zen, Duel); the Classic card names both.
  To add a difficulty's wave: 3 glyph modules in `data/glyphs/` (soft ones can use `soft-kit.js`), register them
  in `glyphs/index.js` `LINEUPS`, a THEMES entry each (or `EASY_LOOKS` for Easy), and the keys in `SPECIES`.
  Check the art with `node tools/glyph-sheet.mjs <lineup>`, and a whole wave (all 9 glyphs with names, a 32 px
  strip and a phone board in each theme, picked as players get it) with a dev server running:
  `node tools/preview/lineups.mjs <out.png> pixelpests jellyreef tinkerbots --url=http://127.0.0.1:<port>/`.
- Power-ups (Unreleased): earned by playing only, never sold, no ads. `game/powerups.js` (the six kinds, drop
  odds table `DROP_ODDS` keyed by difficulty with `BASE_ODDS` fallback, Salvage Crate rolls with an
  injectable random source, welcome gift, `scanCandidates`, `PowerupManager`), effects and per-puzzle state
  `pu` inside `game/session.js` (saved with the game; undo takes back Probe/Sweep notes only),
  inventory + welcome flag in the power-ups block at the end of `core/profile.js` (emptied by Reset; the
  gift is given once), `ui/powerup-tray.js`, `ui/salvage-crate.js` (results screen), `ui/powerup-icons.js`,
  `styles/powerups.css`. Scans use the engine's candidate logic on the current board, never the solution.
  Remote Config `powerups_enabled`.
- Holidays (Unreleased): four alien holidays a year, each with its own crew, board look and sky: Haunted
  Nebula (Oct 24 – Nov 1, Spooklings), Frostlight Festival (Dec 15 – 30, Frostlings, star-snow), Comet New
  Year (Dec 31 – Jan 3, crosses the year, Countdown Crew), Pulsar Hearts (Feb 9 – 15, Sweetheart Pulsars).
  Dates, texts and `activeHoliday(date)` in `data/holidays.js` (local calendar, inclusive). During an event: a
  menu banner (`menu.js holidayBanner`: name, days left, progress, "Play the event" = Quick Play at
  `settings.quickDifficulty` with `params.holiday`, stored in the save as `session.holiday`); the Daily wears the
  holiday (`createSession` sets `holiday`; same puzzle); `ui/glyphs.js setKeyFor` puts `session.holiday` first.
  3 wins in one event (any mode) keep the crew: `profile.holidays` `{ kept, wins: { '<key>-<start year>': n } }`
  (end of `core/profile.js`), `recordResult().holiday`, event `holiday-kept` (toast in `main.js`), result-card
  note, achievement Holiday Spirit. A kept crew is picked as "your lineup" (`settings.symbolSet`, Settings >
  Holiday aliens) rather than a species row: it works in every mode, needs no per-difficulty slot, and leaves
  the species rows alone. Crews: `data/glyphs/{haunted,frostlight,newyear,hearts}.js` (shared helpers in
  `holiday-kit.js`), `HOLIDAY_LINEUPS`/`HOLIDAY_SETS` in `glyphs/index.js` (in `LINEUPS` and `SYMBOL_SETS`,
  out of `SYMBOL_SET_ORDER`, Duel looks, difficulty lineups and the everyday sky), `HOLIDAY_THEMES` in
  `themes.js`, board CSS in `styles/themes.css` (Alien holidays block), banner CSS in `styles/screens.css`.
  Sky: `HOLIDAY_PALETTES` (`scene/deepfield/palettes.js`), `makeRecipe(seed, { holiday })` (palette, crew in the
  beam, Frostlight's `snow`; an everyday recipe is unchanged), plates `holiday-<key>` in
  `tools/plates/render-plates.mjs` (shown with the cosmos Off). Switch: Remote Config `holidays_enabled`
  (false: no banner, holiday Daily, sky or win count; kept crews stay usable). Test hooks (`#e2e` or a dev
  build): `?holiday=<key>` forces an event, `?rc=holidays_enabled:false` sets a switch (`overrideRemote`).
  To add a holiday: an entry in `HOLIDAYS` (no overlapping dates), a glyph module with the same key (own id
  prefix, 9 names, 9 moods, 9 clearly different colors), registered in `HOLIDAY_LINEUPS`, a `HOLIDAY_THEMES`
  entry and CSS, a `HOLIDAY_PALETTES` entry, its plate, and the unit tests in `tests/game/holidays.test.js`.
- Purchases: RevenueCat keys `VITE_REVENUECAT_ANDROID_KEY` / `VITE_REVENUECAT_IOS_KEY` (public `goog_`/`appl_`,
  in `.env` or Codemagic). No key = no packs on that platform. Never ship the secret `sk_` key.
  Web and desktop sell nothing and show no ads. Grant hints only through `grantTransactions` (ledger).
- Campaign: `data/sectors.js` (sectors, `CHAPTERS`) and the campaign functions in `engine/pool.js`.
  Two chapters of 6 sectors × 9 (108 levels, 324 stars). Difficulty per level is the `CAMPAIGN_RAMP`
  table. Puzzles come from `puzzle-pool.json` through `campaignIndex`: chapter 1's picks never change
  (saves, stars and records hang on them; `tests/engine/pool.test.js` pins all 54 ids). A new chapter
  takes only pool indices no earlier chapter uses (from the harder half of what is left), so add
  chapters at the end and never reorder sectors. Sector `s` opens when `s-1` level 9 is cleared.
  Chapter 1 achievements (Galactic Cartographer, Supernova) count chapter 1 only; chapter 2 has its own.
  Sector 10 climbs Alien → ULTRA, sector 11 ULTRA → Quantum (both draw the harder half of those pools).
- Backdrops (`public/space/`, shown when the cosmos is Off and on campaign cards): rendered by the engine,
  `node tools/plates/render-plates.mjs [outDir] [names...]` (each file under 300 KB). No photos.
  Chapter 2's plates are set pieces from `scene/deepfield/features.js` (`cast.feature`, plates only; the
  live sky just gets each sector's palette). Render only the plates you changed.

## Puzzle engine
- `game/src/engine/logic.js`: human-style solver, grading and the difficulty rules (comment at the top of the file).
  Tiers 1-4 are the classic techniques. Tier 5, "entanglements" (Skyscraper 44, Two-String Kite 46, XYZ-Wing 48,
  Jellyfish 54, Simple Coloring 56, X-Chain 62, XY-Chain 66: grade-score weights), runs only when tiers 1-4 find
  nothing, so every puzzle tiers 1-4 solve grades exactly as before. `describeStep` explains every step in plain words.
- Six bands. `pool.js`: `DIFFICULTIES` = the four the menus list (easy, medium, hard, alien; daily and campaign use only
  these); `ALL_DIFFICULTIES` adds **ultra** (shown "ULTRA": tier 4, and tiers 1-3 stall with 50+ empty cells) and
  **quantum** (shown "Quantum Entanglements": needs tier 5); `DIFFICULTY_LABELS`, `parsePuzzleId`.
  Pool scores (Dec 2026): alien avg 133.7, ultra 168.1 (1.26x, window 150-185), quantum 332.3 (2.49x, window 280-410).
- Pools in `src/data/puzzle-pool.json` (`tools/gen-puzzles.mjs`, seed `alien-sudoku-v1`). Saves, campaign levels and
  puzzle ids point at pool indexes: never regenerate a shipped band. `--bands=ultra,quantum --workers=4` regenerates
  only those two and keeps the others byte for byte (~5 min, almost all of it ULTRA: about 1 carve in 5,000 qualifies).
- `tests/engine/pool-grades.json`: hashes and grade scores of the four original pools from before tier 5. The pool test
  checks them on every run; a mismatch means an engine change altered old puzzles. Fix the engine, never the file.
- Hint speed (node, this machine): `findNextStep` along quantum solves averages 0.02 ms, worst 0.7 ms per call.
- ULTRA / Quantum in the screens: labels `DIFFICULTY_LABELS` / `DIFFICULTY_SHORT` (`engine/pool.js`; "Quantum" where
  space is tight), `profile.js DIFFS` (stats for all six) and `isDifficultyOpen` (`DIFFICULTY_GATE`: ULTRA opens with one
  Alien win, Quantum with one ULTRA win, any mode, nothing stored). Locked rows show in the Quick/Zen picker
  (`.diff-option.locked`); Duel lists them once open. Score `DIFF_MULT` ultra 3.75 / quantum 7.5 (1.25× and 2.5× Alien),
  par 1875 / 3750 s, rival pace in `game/rival.js`, songs `TIER_SONG` (abyss, theremin), visitor voices `sovereign` /
  `entangled` (`ui/encounter.js`), achievements Crown of the Void, Spooky Action, Observer Effect. Daily stays on the four.

## Test
```bash
npx vitest run                                             # unit (311)
PW_CHROMIUM=/opt/pw-browsers/chromium npx playwright test --trace off   # browser, phone + desktop (130 run + 12 device-only skips, incl. 3 screenshot tests)
npm run test:visual                                        # screenshots at 3 sizes vs visual.spec.js-snapshots/
PW_CHROMIUM=/opt/pw-browsers/chromium npm run bench       # fails if >5% worse than perf/baseline.json
```
- Playwright stays on 1.64.x: the preinstalled Chromium matches it.
- `perf/baseline.json` is from run 1, before the 1.4.0 living cosmos (drawn on the CPU here), so `bench`
  fails against it on this machine. To judge a change, benchmark the previous release too
  (`git worktree add`, build it, `node tools/perf-bench.mjs --dist=<its dist>`), alternating runs:
  the same build varies up to ~25% between runs here.
- Test mocks (web build with `#e2e` only): `?store=mock` (`window.__alienMockStore`), `?ads=mock`
  (`window.__alienMockAd`), `?holiday=<key>` (forces an alien holiday), `?rc=key:value,...` (Remote Config); hooks `window.__alienHints`, `__alienSession`, `__alienEvents`,
  `__alienPowerups` (the play screen's `PowerupManager`).
- After an intended visual change: `npx playwright test visual --update-snapshots`, look at
  the new pictures, commit them.

## Release
1. Bump `version` in `game/package.json` and `game/desktop/package.json`, Android
   `versionCode`/`versionName` in `android/app/build.gradle`, iOS `MARKETING_VERSION` /
   `CURRENT_PROJECT_VERSION` in `ios/App/App.xcodeproj/project.pbxproj`.
2. Add the player-facing note to `CHANGELOG.md` and `store-launch/listing/listing.json` → `whatsNew`.
3. Run every test above; rebuild web, one-file, site, Android, desktop; store screenshots with
   `node tools/store-assets.mjs ../store-launch/assets`.
4. Never upload, submit or publish to a store without the owner's go. Plan: `store-kit/release-plan.md`.

## Roll back
- Code: each upgrade step is one commit; `git revert <commit>`. Run 1 started at commit 826fc25.
- A live release: Play Console → Halt rollout; App Store → Pause phased release. Ship a higher
  build number with the fix.
- Hints without a release: Remote Config `hints_free_per_game`, `hints_free_claim_per_game`, `hints_ads_per_game`,
  `hints_ads_enabled`, `hints_shop_enabled` (false hides the Supply Drop), `hints_zen_unlimited`.
- Without a release: Remote Config `disable_ads`, `disable_interstitials`, `disable_rewarded`,
  `min_version`, `force_below_version`, `update_message`, `deepfield_enabled` (false turns the living
  cosmos off for everyone; see `src/platform/remote.js`), `powerups_enabled` (false hides power-ups
  everywhere: no button, tray, effects or Salvage Crates; owned power-ups stay saved), `holidays_enabled`
  (false turns the alien holidays off: no banner, holiday Daily look or sky, no event win count; crews
  already kept stay kept and usable).

## Live ops
- Runbook for the live-ops crew (skill `live-ops-crew`): `live-ops/LIVE-OPS.md` (where it is live,
  signals, Remote Config switches, repro tools, last version numbers). Incidents in `live-ops/incidents/`,
  lessons in `live-ops/lessons.md`, triage evals in `live-ops/evals/`.
- Keep LIVE-OPS.md's "Where it is live" and version numbers true after every upload.

## Store launch (Go Live page)
- The owner launches through the **Go Live** page: https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ
  (source `store-launch/go-live/`, see its README). Its database holds where the owner is and what
  they typed (`go/state`), and Claude's notes back to them (`go/agent`).
- A note sent from the Go Live page wakes the chat: read `go/state`, do the step's Claude part, then write
  the result to `go/agent` so it shows on the page. Keep `steps.mjs` in step with STEP-BY-STEP.md.
- Simple 12-step Google Play checklist (phone page https://claude.ai/artifact/MFetL1xxJZZUkWACgAGukB,
  desktop file, email): `store-launch/google-play-simple/` (see its README). Keep its steps in step too.

## Tester sign-up pipeline (side project, Dec 2026)
- `store-launch/testers/` (README first): Facebook post → sign-up page (gh-pages `alien-sudoku/testers/`) → Apps Script
  web app + Google Sheet in the support Gmail's Drive → confirm, install emails, day 7 "Still playing", day 14 NeuroForge
  Premium code. Separate from the game: never touches `game/`, builds or version codes.
- The reward code is only a Script Property (`REWARD_CODE`); this repo is public, so never commit it, tester emails or the
  owner's email. `EMAILS.md` must match `Code.gs` `TEMPLATES` (a test checks). Tests:
  `node --test store-launch/testers/test/*.test.mjs`, `node store-launch/testers/test/page-e2e.mjs [shotsDir]`.
- Ask Eddie before publishing the page to gh-pages and before `DRY_RUN` goes to `false`.

## Rules that bite
- Apple review prompt: at most 3 per year, system card only, no pre-question, no reward.
- Google Play: target API 36 now; updates need 16 KB page support from Feb 1, 2027 (current
  native libraries are 16 KB-aligned; re-check after adding any native SDK).
- Google Mobile Ads legacy Android SDK v25 is deprecated Jun 30, 2027: move to the Next-Gen SDK before then.
- Headless test browsers run WebGL on the CPU (SwiftShader): the game then uses the Canvas2D sky.
  `?webgl=force` forces WebGL2 (tools, `tests/e2e/deepfield.spec.js`), `?webgl=0` turns it off, `?fps=1`
  shows a frame-time overlay.

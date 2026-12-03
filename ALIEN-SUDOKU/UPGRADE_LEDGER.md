# Upgrade ledger (append only)

Each run of the *Universal Upgrade & Release Build* prompt adds one entry. The next run reads
this first and skips what is done.

## Run 1 · Nov 27–28, 2026 · version 1.2.0 → 1.3.0
- Stack: Vite 8.4.0, Capacitor 8.6.3, Electron 45.5.0, electron-builder 26.18.0, Vitest 5.1.2, Playwright 1.64.1 (pinned), AdMob plugin 8.3.0 (pinned).
- Starting commit: 826fc25 (local tag `pre-upgrade-2026-11-27`).
- Done:
  - Baseline benchmark tool (`game/tools/perf-bench.mjs`, `npm run bench` gate at 5%) and `game/perf/baseline.json`.
  - Graphics setting: Auto/Low/Medium/High/Ultra, resolution, frame rate, background motion, glow and blur; Auto steps down on slow frames; compositor-only pulses; half-size backdrops for Low.
  - Patch updates and non-breaking audit fix (game advisories 8 → 4, build tools only).
  - Add-ons (owner said yes): Sentry + Firebase Crashlytics (crash reports, off until set up, switch in Settings), Firebase Remote Config (ads switches, update notices), Capawesome App Review (rating card within store rules), Capacitor Text Zoom (text size follows the phone).
  - Send feedback in Settings; text size 100–150%.
  - Flaky duel test fixed; visual regression tests at 3 sizes; security pass (secrets, permissions).
  - Codemagic iOS + Android workflows with unit tests; CHANGELOG; store-kit (shot list, accessibility answers, credits, release plan); CLAUDE.md.
- Declined / deferred: desktop signing (Azure Artifact Signing, rcodesign), PostHog analytics, translations, gamepad, SKAdNetwork third-party IDs (source blocked), Next-Gen ads SDK (plugin not ready).
- Sources checked (Nov 27, 2026): developer.android.com (target-sdk, page-sizes, vitals, in-app review), developer.apple.com (upcoming requirements, news on age ratings, ratings and reviews, review guidelines, kids, accessibility labels), npm registry (all versions), MDN compat data, Chromium AwSettings; Google AdMob, Firebase, Sentry, PostHog, Microsoft and Steam pages via search only (blocked here).

## 1.4.0 "Deep Field" · Dec 3, 2026 · version 1.3.0 → 1.4.0 (Android versionCode 5, iOS build 5)
- Prompt: `prompts/1.4.0-deep-field.md` (a feature run, not the universal upgrade prompt).
- Done:
  - Living cosmos engine (`game/src/scene/deepfield/`): WebGL2 layers (nebula with bloom, rotating star field, lit planets, ground, beam, UFO, sprites) and a Canvas2D fallback; game-made content (beam cargo from every lineup, a real 3x3 box, characters, peekers, rival and Visitor traffic, glyph constellations), seeded per visit / per day / per sector / per rival.
  - Placement (`ui/cosmos.js`): full scene on Home (UFO in the hero spot), sky on menus and pickers, Calm in play; Settings > Graphics > Living cosmos (Full / Calm / Off); reduced motion freezes it.
  - Performance and safety: 120-frame / 20 ms step-down to a still picture, DPR caps, CPU-WebGL detection, pause in the background, no flashes, Remote Config `deepfield_enabled`, `?fps=1`.
  - Optional: engine-rendered sector backdrops replace the photos of unknown origin (rights question closed); tilt parallax (`@capacitor/motion`, off by default).
  - Tests: 12 new unit tests, 13 new browser tests (phone + desktop); screenshots refreshed. Totals: 143 unit, 77 browser + 3 screenshot tests, all passing.
  - Builds: web, one-file, itch.io zip, site, signed Android AAB + APK (same upload key as 1.3.0), Linux AppImage + deb, macOS zips, Windows portable + zip; store screenshots and graphics redrawn.
- Not done here: Windows installer (Wine crashes in the cloud machine); iOS build (Codemagic, no Mac).
- Not measured: frame rate on a real phone GPU (no GPU in the cloud machine; see UPGRADE_REPORT.md).

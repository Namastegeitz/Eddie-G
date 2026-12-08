# Alien Sudoku: Upgrade Report

## 1.5.0 — Hints

Prompt: `prompts/1.5.0-hints.md` · started Dec 8, 2026 · ships as 1.5.0, Android versionCode 6, iOS build 6.

### Step 0: map (before coding)

**1. The toolbar in every mode.** There is one play screen, `game/src/ui/screens/play.js`, for every mode:
Campaign, Daily Transmission, Quick Play, Zen and Alien Duel (the Duel adds the rival panel above the board,
`ui/rival-panel.js`). The toolbar is `.tools` under the board: Undo, Erase, Notes, Hint (`toolBtn('hint')`,
keyboard `H`), the same four buttons in the same place in every mode, difficulty and lineup. "Visitors" is not a
separate mode: it is the lose flow (`ui/encounter.js`, `playEncounter`), a full-screen overlay on top of the same
play screen; it has no toolbar of its own. The "retro Earth/human board" is the Star Cadets lineup (`cadets`,
style `retro`, "Academy recruits raised on Earth's '80s and '90s broadcasts"), Medium in Campaign, Daily and Quick
Play (`lineupFor` in `data/themes.js`). The game has no digit mode: every lineup, Star Cadets included, draws its
own nine glyphs from `data/glyphs/<lineup>.js` through `glyphSvg(setKeyFor(session), v)`, so a hint shows the
lineup's glyph wherever it lands.

**2. The existing hint.** One feature, kept and rebuilt (no second copy):
- `GameSession.hint(selected)` (`game/session.js`) reveals the selected empty cell, else the first logical single
  (`findSingle`: full house → hidden single → naked single), else the empty cell with the fewest candidates. It
  writes the solution value, locks the cell (`fixed` + `hinted`), counts `hints`, removes that glyph from peer
  notes only when "auto-remove notes" is on, and scores nothing.
- `FREE_HINTS = 3`, `freeHintsLeft` = 3 − hints used. On phones, hint 4+ asks for a rewarded video
  ("Out of free hints"); a video that can't load gives the hint anyway. On web/desktop hints are unlimited. Zen is
  unlimited everywhere (menu text: "No lives, no clock, unlimited hints").
- `play.js` `doHint()`: the reason line (`HINT_TEXT`), a cyan-to-gold flash (`hint-reveal`, `hint-unit`), the corner
  flag on hinted cells (`.cell.hinted::after`), the badge (free hints left or an ad icon).
- No "check" or "reveal puzzle" feature exists. A wrong glyph is rejected on the spot and never stays on the board
  (`place()` returns `rejected`), so "a filled cell that's wrong" cannot happen in normal play; the new hint still
  checks for one first (old saves, future settings).

**3. Solution, start/end, save/resume, timer.** Every puzzle comes with its solution (`engine/pool.js`); the
session keeps `puzzle`, `solution`, `board`, `fixed`, `hinted`, `notes`. `createSession(params)` starts a game;
`GameSession.snapshot()` / `fromSnapshot()` save it as JSON under the `saved-game` key (`core/profile.js`
`storeSavedGame`, 400 ms after each move, at once on pause/hide). Menu → Continue resumes it. A win or loss calls
`recordResult()` and clears the save. Retrying makes a new session (Daily and Campaign rebuild the same puzzle,
Quick/Zen/Duel replay the same snapshot from scratch). The timer is `setInterval(tick, 250)` adding to
`session.elapsedMs`; `pauseTimer()` / `resumeTimer()` hold it (used by the old ad prompt), the pause menu stops it,
and `app-pause` (`platform/native.js` → `main.js`) pauses the game and suspends audio (`setAudioSuspended`).

**4. AdMob.** `@capacitor-community/admob` 8.3.0, `platform/ads.js`, iOS and Android only. UMP consent first
(`requestConsentInfo` → `showConsentForm` when required; no ads if `canRequestAds` is false; privacy-options form
in Settings), then the iOS tracking prompt, then `initialize` (ParentalGuidance, not child-directed). Units:
banner (menus only), interstitial (between games, every 2nd game, 3-minute gap), rewarded (hints and the visitors'
second chance). IDs: Google's public test units unless `VITE_ADMOB_<IOS|ANDROID>_<UNIT>` is set at build time
(`.env`, never committed); app IDs in the native projects (`tools/set-admob-ids.mjs`). Bug found: on Android the
plugin's `showRewardVideoAd()` resolves only when the reward is earned, so an ad closed early left `showRewarded()`
waiting forever (the hint flow and the second-chance flow both hung). Fixed in Part E by listening to the
`Rewarded`, `Dismissed` and `FailedToShow` events instead.

**5. Remote Config, storage, analytics.** `platform/remote.js`: Firebase Remote Config (native, only when the
Firebase files are present), shipped defaults in `REMOTE_DEFAULTS`, boolean and string keys only (numbers are
new in 1.5.0), read 800 ms after boot, fetched for the next launch. Storage: `core/storage.js` (localStorage,
mirrored to Capacitor Preferences on phones); the profile (`profile`) and the saved game (`saved-game`).
Settings → Reset all progress calls `clearAll()`, which wipes every key: bought hints must live in a key it keeps.
Analytics: none. The privacy policy (`src/data/privacy-policy.md`) says "no analytics".

**6. Play Billing Library.** Not in the app yet (no purchases before 1.5.0). The billing plugin chosen by the
prompt, `@revenuecat/purchases-capacitor` 15.1.0 (Dec 3, 2026), has `peerDependencies: @capacitor/core >= 8.0.0`
and ships Swift Package Manager support (this project's iOS side is SPM). Its Android side is
`purchases-hybrid-common` 21.3.0 → RevenueCat `purchases` 11.5.0 → `com.android.billingclient:billing` **9.1.0**
(Maven Central POMs, checked Dec 8, 2026). The merged manifest will carry
`com.google.android.play.billingclient.version` = 9.1.0: newer than the required 8. iOS: PurchasesHybridCommon
21.3.0 (StoreKit 2).

### What changed in 1.5.0

**Part A: one hint manager for every mode** (`game/hint-manager.js`). A puzzle has three pots, spent in
this order: **free** (3 per puzzle), **ad** (hints earned from rewarded videos, at most 10 videos per
puzzle), then the **Hint Bank** (bought hints, shared by every puzzle). The Supply Drop also has one
**free claim** per puzzle (+1 hint, no ad). The counters (`freeUsed`, `claimed`, `adsWatched`, `adHints`,
`bankUsed`, `used`) are saved with the game, so quitting and resuming changes nothing. A Daily keeps its
counters by date (`hint-days`, 70 days), so replaying the same Daily does not refill them. Zen keeps
unlimited hints (the menu promises it; Remote Config `hints_zen_unlimited` can turn that off). Two taps
within 0.45 s spend one hint. Remote Config numbers, with these shipped defaults:
`hints_free_per_game` 3, `hints_free_claim_per_game` 1, `hints_ads_per_game` 10, `hints_ads_enabled` true,
`hints_shop_enabled` true, `hints_zen_unlimited` true (numbers are new: read with `getNumber`, an unset
key keeps its default).

**Part B: the hint** (`game/hints.js`, `GameSession.hint`). Which cell: a wrong glyph first (the
selected cell if it is wrong), then the selected empty cell, then the easiest cell (last empty cell of a
row, column or box, then a cell with one candidate, then a cell that is the only place for a glyph in a
unit, then the cell with the fewest candidates). The glyph comes from the stored solution and is drawn
in the board's own lineup (Star Cadets included; there are no digits). A gold beam drops onto the cell,
its row/column/box glows, and the status line says why, e.g. "Only this cell in the box can hold G2."
The cell locks with a gold corner flag, that glyph leaves the notes of every peer, the hint never costs
a life and scores 0 points. The result cards of Daily, Campaign and Duel show a hint icon with the count
(`hintsUsed`), and the best records keep it.

**Part C: the button and the Supply Drop** (`ui/supply-drop.js`, `styles/play.css`). The Hint button
shows a gold badge with what is left (free + ad + bank, or ∞ in Zen) and a small "+" that opens the
Supply Drop (also the + key). It opens by itself when a tap finds no hint left; the timer stops while it
is open. Rows: **1 hint FREE** (claim), **3 / 5 / 10 hints** with the store's own localized prices
("Best value" on 10), **Watch an ad +1 hint** ("N of 10 ads left this game"), **Hint Bank: N**, Close.
Plum and gold, a bottom sheet on phones, a centred card on tablets and desktop, two columns in short
landscape; reduced motion turns the beam and sheet motion into fades; every button has a spoken label
("Buy 3 hints for $1.99"). A one-time tip after the first correct glyph: "Stuck? Tap Hint: 3 free every
puzzle. + opens the Supply Drop."

**Part D: purchases** (`platform/billing.js`, `core/hint-bank.js`). RevenueCat
(`@revenuecat/purchases-capacitor` 15.1.0) behind a small adapter, plus a mock adapter for tests
(`?store=mock`, web build with `#e2e` only, never in the phone apps). Products `hints_3`, `hints_5`,
`hints_10`, consumable. Hints are added only after the store confirms; each transaction is written to a
ledger (transaction id, purchase token, product + time), so the same purchase can never add hints twice,
not even after a restart. A pending payment (slow card, Ask to Buy) shows "Payment pending. Your hints
arrive as soon as it clears." and is added when it clears, live or at the next launch (start-up
reconcile with `getCustomerInfo`). Cancel: "Purchase cancelled. Nothing was charged." Offline:
"Couldn't reach the store. Check your connection and try again." The Hint Bank lives in its own key and
survives Settings → Reset all progress. Web and desktop builds sell nothing and show no ads; the free
hints and the free claim stay. No RevenueCat key in a build = no packs on that platform. Keys come from
`.env` / Codemagic (`VITE_REVENUECAT_ANDROID_KEY`, `VITE_REVENUECAT_IOS_KEY`). iOS: the In-App
Purchase capability is on in the Xcode project. Setup for the owner: `store-launch/iap-setup.md`.

**Part E: rewarded ad hints** (`platform/ads.js`). AdMob **rewarded** (not rewarded interstitial).
Google's test units in every debug build and whenever `VITE_ADS_TEST` is set; the real units only in a
release build with the IDs from the release config. Before the ad: "Watch a short ad to get 1 hint."
The hint comes only from the `Rewarded` event, once per ad (a second reward event is ignored). Closed
early: "Watch to the end to earn the hint." While the ad loads the button says "Loading…"; when none
can load: "No ads right now, try again soon." Consent (UMP, then the iOS tracking prompt) is respected
as before. The game's music and sounds stop while the ad plays and come back after; the app-pause that
an ad causes no longer opens the pause menu. Bug fixed on the way: on Android the plugin's
`showRewardVideoAd()` never resolves when the ad is closed early, so the old hint and second-chance
flows could hang; the new code listens to the `Rewarded`, `Dismissed` and `FailedToShow` events, with a
watchdog.

**Optional items.**
- Analytics events (`hint_used`, `shop_opened`, `pack_bought`, `ad_hint_earned`, `ad_closed_early`):
  hooks only (`platform/analytics.js`, `track()`), sending nothing, because the privacy policy and your
  earlier choice say "no analytics". How to switch them on: `store-launch/iap-setup.md`, "Not done".
- RevenueCat virtual currency for the Hint Bank: not done. Spending it needs a server with the secret
  key; the game has no server, and the secret key must never ship in an app.
- One-time hint tip: done (above).

**Billing Library version.** Play Billing Library **9.1.0**, through RevenueCat `purchases` 11.5.0
(`purchases-hybrid-common` 21.3.0, Maven Central POMs). Google Play requires version 8 or newer for new
apps and updates since Aug 31, 2026; 9.1.0 meets it.
Checked in the built app: the merged Android manifest carries `com.android.vending.BILLING` and
`com.google.android.play.billingclient.version` = **9.1.0**.

**Files touched.** New: `src/game/hints.js`, `src/game/hint-manager.js`, `src/core/hint-bank.js`,
`src/platform/billing.js`, `src/platform/analytics.js`, `src/ui/supply-drop.js`,
`tests/game/hints.test.js`, `tests/e2e/hints.spec.js`, `store-launch/iap-setup.md`,
`prompts/1.5.0-hints.md`. Changed: `src/game/session.js` (hint target, hint state in the save),
`src/ui/screens/play.js` (button, badge, +, beam, reason line, Supply Drop, result icon, tip),
`src/platform/ads.js` (rewarded rewrite), `src/platform/remote.js` (six hint keys, numbers),
`src/main.js` (billing start-up, "hints arrived" toast), `src/core/profile.js` (hints in records,
`seenHintTip`, Reset keeps the bank), `src/core/storage.js` (`clearAll({ keep })`), `src/ui/dom.js`
(icons), `src/ui/screens/info.js` (How to play), `src/styles/base.css`, `src/styles/play.css`,
`src/data/privacy-policy.md` (Purchases section; Hint Bank), tests (`session.test.js`,
`live-tech.test.js`, `visual.spec.js` + 3 new Supply Drop pictures, 5 updated), versions (1.5.0,
Android 6, iOS 6), Android and iOS plugin lists (`cap sync`), `package.json` (RevenueCat; Sentry browser
pinned to 10.76.2 so `npm ci` passes Sentry's version check), `.env.example`, `codemagic.yaml`,
CHANGELOG, listing (What's new, ads/purchases line), privacy policy copy, Go Live steps (new G6b and
A7b, 1.5.0 in R2/G3, purchase answers in G4/A8/A9), STEP-BY-STEP.

**Tests and builds (Dec 8, 2026).**

| Check | Result |
|---|---|
| Unit tests (`npx vitest run`) | **171 passed** (28 new in `hints.test.js`: pots and their order, caps, Remote Config switches, the free claim, ad cap and duplicate rewards, an ad closed early, a double tap, refunds, resume and old saves, Daily by date, the purchase ledger across a restart, each pack's amount, a pending payment that clears later, Reset keeps the bank, hint order, notes cleanup, never a wrong glyph, the lock, every lineup including Star Cadets, reason lines) |
| Browser tests, phone + desktop (`npx playwright test`) | **92 passed**, 6 skipped by design. 18 new (9 × phone and desktop): the badge in every mode, free → Supply Drop with the timer stopped, the free claim, each pack (3 + 5 + 10 → bank 18, badge 21, carried to the next puzzle), pending / cancelled / offline and a pending payment that clears after a relaunch, ad +1 / closed early / double reward / no fill, quit-and-resume and Daily counters, a Star Cadets hint with the result icon and the Daily record, the web build without a store, a double tap |
| Screenshot tests | 3 sizes; 5 pictures updated (menu: version line; puzzle: the + and badge), 3 new (the Supply Drop); looked at before saving |
| Benchmark (`npm run bench`) | see below |
| Size | main script 625 KB (1.4.0: 603 KB, +22 KB for hints, the shop and ads); RevenueCat loads only on phones, on demand; one-file web build 3.0 MB |

**Benchmark.** `npm run bench` compares with `perf/baseline.json`, which was measured in run 1 (Nov 27),
before the 1.4.0 living cosmos. On this cloud machine the cosmos is drawn on the CPU, so 1.4.0 already
fails that gate (phone menu 17 → 66 ms per frame); that cost is the cosmos, recorded in the 1.4.0
section, and Auto steps it down on slow devices. To see what 1.5.0 itself changes, both builds ran back
to back three times (the 1.4.0 build from commit `04c368c`, `--dist=`):

| Phone profile (CPU 4x slower) | 1.4.0 runs | 1.5.0 runs |
|---|---|---|
| Cold start (ms) | 2254 · 1754 · 2472 | 2204 · 2078 · 2235 |
| Menu frame (ms), not changed in 1.5.0 | 66.2 · 60.3 · 69.0 | 68.4 · 63.3 · 64.3 |
| Play frame (ms) | 49.1 · 44.0 · 49.8 | 55.3 · 47.7 · 51.0 |
| Map frame (ms), not changed | n/a · 46.7 · 43.9 | n/a · 49.8 · 47.7 |
| Heap on the play screen (MB) | 4.9 | 4.9 |

Desktop: 16.8–17.0 ms per frame on every screen for both builds, cold start 528–668 vs 541–555 ms. The
same build varies by up to 28% between runs here (1.4.0 cold start 1754 to 2472 ms), and the screens
1.5.0 does not touch moved as much as the play screen, so the difference is within this machine's
noise. Nothing new runs per frame or per timer tick (no looping animation; the beam runs once for 1.2 s).
The baseline file is unchanged.

| Build | File | Notes |
|---|---|---|
| Web (PWA) | `game/dist/` | 123 precached files, 3.2 MB |
| One-file web | `builds/web/AlienSudoku.html` | 3.0 MB; itch.io zip 2.0 MB (`builds/itch-io/`) |
| Website | `builds/site/` | privacy policy with the Purchases section; play kit with the 1.5.0 "What's new" |
| Android | `builds/android/files/AlienSudoku-1.5.0-play-UNSIGNED.aab` (16.7 MB), `-UNSIGNED.apk` (13.7 MB), mapping | versionCode 6 / 1.5.0; **not signed**: the upload key is with you (see below). Checked: billing permission, Billing Library 9.1.0, every native library 16 KB-aligned (`zipalign -c -P 16`, ELF alignment 0x4000). Maven Central rate-limited this machine (HTTP 429), so the build fetched the same files through Google's Maven Central mirror (a one-off init script, no project change) |
| iOS | not built here | build 6 / 1.5.0 and the In-App Purchase capability are set in the project; Codemagic builds it (no Mac here) |
| Linux | `AlienSudoku-1.5.0-linux-x86_64.AppImage`, `-linux-amd64.deb` | 102 MB each |
| Windows | `AlienSudoku-1.5.0-win-portable.exe` (105 MB), `-win-x64.zip` (144 MB) | the NSIS installer needs Wine, which crashes here (as for 1.3.0 and 1.4.0) |
| macOS | `AlienSudoku-1.5.0-mac-x64.zip` (122 MB), `-mac-arm64.zip` (118 MB) | unsigned |
| Store art | `store-launch/assets/` | `node tools/store-assets.mjs ../store-launch/assets screenshots`: every phone, tablet and PC screenshot redrawn (the Hint button with its + and badge); promo graphics unchanged |

### Manual tests for you (real phones, before any release)

Android (internal-testing build from Play, your Gmail as a license tester, see `store-launch/iap-setup.md`):
1. **Each pack.** Buy 3, 5 and 10 hints with "Test card, always approves". The Hint Bank goes up by
   exactly 3, 5 and 10, the badge follows, and the same pack can be bought again.
2. **Pending.** Buy with "Slow test card, approves after a few minutes". The game says the payment is
   pending, no hints yet. Close the app. Reopen after it clears: "Your N hints have arrived in the Hint Bank."
   Also with "Slow test card, declines after a few minutes": nothing is added.
3. **Cancelled.** Start a purchase and press Back on Google's sheet: "Purchase cancelled. Nothing was charged.", bank unchanged.
4. **Airplane mode.** Open the Supply Drop offline: the packs say "Unavailable" (or show a price the
   store cached; buying then says "Couldn't reach the store. Check your connection and try again.");
   the free claim still works; the ad row says "No ads right now, try again soon." Turn the network
   back on and reopen the Supply Drop: prices come back.
5. **Restart in the middle.** Buy, then swipe the app away while the sheet is up. Reopen: the hints are
   there once (never twice).
6. **Rewarded ad on a Samsung phone with gesture navigation** (Galaxy A or S, Settings → Display →
   Navigation bar → Swipe gestures): watch to the end → +1 hint and the music comes back; close early
   (swipe back) → "Watch to the end to earn the hint", nothing added, the game is not stuck and not
   paused; the counter shows "9 of 10 ads left" after one watched ad.
7. **Reset.** Settings → Reset all progress: the Hint Bank keeps its hints.
8. **Daily.** Use 2 hints on today's Daily, quit, replay it: still 1 free hint left.

iPhone (TestFlight build with the `appl_` key, sandbox account):
9. Each pack with a sandbox account; then Ask to Buy on (pending) and approve it from the account's
   settings; then cancel on Apple's sheet.
10. A rewarded ad watched to the end and one closed early; the tracking prompt and consent still come first.

### Not done here, and why
- **The signed 1.5.0 upload file.** The upload key (`alien-sudoku-upload.jks`) and its password are with
  you, not in this container; the build above is unsigned. Attach the key in the chat and type the
  password, and the same build gets signed (`./gradlew bundleRelease`) and sent to you.
- **Real purchases**: need your Play payments profile, the three products and RevenueCat
  (`store-launch/iap-setup.md`, Go Live G6b and A7b). Until then the phone apps hide the packs.
- **RevenueCat's own disclosure pages** could not be opened from here (their site is blocked in this
  environment); the Data safety and App Privacy answers are written from their documented behaviour:
  compare once before you submit.
- **Windows installer** (.exe setup): Wine crashes here, as before; portable and zip are built.
- No upload to any store (your go needed).

## 1.4.0 — Deep Field

Prompt: `prompts/1.4.0-deep-field.md` · reference art: `game/design/ref/deep-field-reference.png` · started Dec 3, 2026.

### Step 0: map (before coding)

**1. Backdrops and star fields, screen by screen.** `index.html` has one fixed `.starfield` layer behind the UI: two `.cosmic-bg` photo layers that cross-fade (`ui/background.js`, `setBackground`), a theme `.cosmic-overlay`, CSS `.stars-*` and `.nebula` layers, and the canvas star field (`ui/starfield.js`: 2D canvas, twinkling stars, shooting stars every 5–13 s, a rare UFO, 30 fps, pauses when hidden). Themes add `.starfield::after` effects (Cadets and Cosmic Mix synthwave floor, Gnarly red vignette pulse). The router (`ui/router.js`) calls `setBackground(def.bg)` on every screen change:

| Screen | `bg` today |
|---|---|
| Home / menu (`screens/menu.js`) | the lineup theme's `backdrop` (`data/themes.js`) |
| Campaign star chart (`screens/campaign.js`) | `space/star-cluster.webp`; sector cards use each sector's `.card.webp` |
| Sector map (`sectorScreen`) | the sector's `bg`, plus the same photo inside `.level-map-art` |
| Play (`screens/play.js`), all modes | `session.bg`: the sector photo in Campaign, otherwise `randomBackground()` (stored in the save) |
| Daily (`screens/daily.js`) | `space/galaxy-spiral.webp` |
| Quick Play / Zen pickers | modals over the menu (`pickDifficulty` in `menu.js`) |
| Alien Duel setup (`screens/duel.js`) | `space/star-cluster.webp` |
| Stats / Achievements / How to play (`screens/info.js`) | pillars-green / nebula-pink / moon-planet |
| Settings | `null` (keeps the current one) |
| Visitors (`ui/encounter.js`) | a full-screen overlay with its own ship SVG (`SHIP_SVG`, five visitor moods) and horizon SVG |

**2. Glyphs and characters.** `data/glyphs/<lineup>.js` each export `{ key, names[9], colors[9], defs, symbols[9] }` (inner SVG for a 64×64 viewBox, ids prefixed per lineup). `data/glyphs/index.js` builds one hidden sprite (`installGlyphSprite`) and `SYMBOL_SETS` with `<use href="#gl-<key>-<n>">` strings; `ui/glyphs.js` maps sessions to lineups. Lineups: characters are Alien Creatures (`creatures`), Star Cadets (`cadets`, '80s/'90s looks), Hostile (`hostile`), Gnarly (`gnarly`), Softies (`softies`), plus Close Encounters (`encounters`, the "Visitors" set); objects are Space Fleet, Planets, Cosmos, Ancient. Duel rivals (`game/rival.js` `RIVALS`) use glyph "looks": encounters 1, creatures 2, hostile 2, gnarly 1. Difficulty → lineup: `lineupFor` in `data/themes.js`.

**3. Puzzles and seeds.** `engine/pool.js`: pre-generated, pre-graded base puzzles (`data/puzzle-pool.json`) + a seeded symmetry transform. `getPuzzle({ difficulty, seed })`, `randomPuzzle`, `getDailyPuzzle(date)` (seed `daily:<YYYY-MM-DD>`, difficulty by weekday), `getCampaignPuzzle`. RNG: `engine/rng.js` (`hashString` FNV-1a + murmur finalizer, `createRng` mulberry32 with `int/pick/shuffle`). The daily date is the local calendar date (`core/time.js` `todayStr`).

**4. Graphics, motion, remote switches, lifecycle.** `ui/graphics.js`: Auto/Low/Medium/High/Ultra presets (DPR cap, star density, fps 30/60, drift, blur, `sd` photo cuts), Auto starts from a device guess and steps down on long frames (`reportFrame`, fed by the star field). Settings (`core/profile.js` `DEFAULT_SETTINGS`, `screens/settings.js` Graphics group): `graphics`, `renderScale`, `frameCap`, `bgMotion`, `glowEffects`. Reduced motion: in-game `reduceMotion` setting (`html.reduce-motion`) or the OS media query; the star field draws one still frame. Remote Config (`platform/remote.js`): boolean/string keys with shipped defaults, read natively 800 ms after boot; a key missing from the console reads as false. Pause/resume: `platform/native.js` (`visibilitychange`, `pagehide`, Capacitor `appStateChange`) → `main.js` emits `app-pause` and suspends audio.

**5. The space photos.** `public/space/<name>{,.tall,.card,.sd,.tall-sd}.webp` for six scenes (moon-planet, ringed-planet, nebula-pink, pillars-green, galaxy-spiral, star-cluster), 3.9 MB in all, from `assets/original/space/` via `tools/hd/`. Used by: `background.js` (all screens above), `data/sectors.js` (sector `bg`), `data/themes.js` (theme `backdrop`), `campaign.js` (sector cards, level map art), `play.js`/`session.js` (saved `bg`), `vite.config.js` (PWA precache), `tools/package-artifact.mjs` (embedded in the one-file build), store screenshots and promo art (`tools/store-assets.mjs`). Their licenses are unknown (`store-kit/credits.md`).

### What changed in 1.4.0

**Part A: the engine** (`game/src/scene/deepfield/`, about 33 KB gzipped with the shaders, budget 60 KB).
One full-screen canvas under the UI. WebGL2 draws, in order: a domain-warped nebula (hydrogen-alpha
and oxygen-III colors, dust lanes, young stars lighting the gas from inside, a small protoplanetary
swirl) into a low-resolution texture with mipmapped bloom; up to 4,000 far stars as points that turn
around a celestial pole above the frame (one turn every 30 minutes) and twinkle; a ringed giant, a
cratered moon with planetshine and one extra planet, lit from one key light with a violet ambient;
the regolith ground with micro-shadows, a crater and a rock; the golden beam; the UFO (brushed metal,
glass dome, chasing rim lights); and the sprites (glyph tiles, characters, ships, constellations).
A Canvas2D renderer draws the same scene more simply when WebGL2 is missing or runs on the CPU.

**Part B: what the game puts in the sky** (`seed.js`, `atlas.js`, `scene.js`). The beam carries 8 to 14
sprites from every lineup, the rivals and the Visitors (characters twice as likely), never the same set
twice in a row (remembered across launches), and a real 3x3 box from the puzzle generator with a
character's face in the middle. A figure waves from the rock, hostile and gnarly aliens peek out of the
crater, rival ships and Visitors cross far away, and lineup glyphs light up as constellations.

**Part C: where it shows** (`ui/cosmos.js`, `styles/deepfield.css`).

| Screen | Cosmos |
|---|---|
| Home | the full scene, new each visit; its UFO sits in the menu's hero spot above the title (`setAnchor`), clear of notches, on phones, tablets and landscape |
| Quick Play / Zen picker | sky only while it is open |
| Campaign star chart, menus, Settings, Stats | sky only (no ground, UFO or beam), 80% brightness |
| Daily | sky only, seeded `daily:<date>`: everyone shares the day's sky |
| Sector map | sky only in the sector's colors |
| Play | Calm: 35% brightness, motion 4x slower, no shooting stars, close stars or traffic, 30 fps. Daily, sector and duel (rival's colors) skies as above; Quick Play and Zen keep the home sky |

Settings > Graphics > **Living cosmos: Full / Calm / Off** (Full by default; Calm everywhere; Off brings
back the photo backdrops and the 2D star field). Reduced motion (the game's or the OS's) and
"Background motion" off freeze drift and rotation and keep a faint twinkle at 20 fps.
Board contrast in play: the board panel is opaque, and the sky behind it is at 35%: checked at phone
and tablet sizes.

**Part D: performance and safety.**
- Auto steps down one level when the 120-frame average of frame gaps passes 20 ms (capped 30 fps
  presets are judged by the work per frame), and below Low to a still picture. A level the player
  picks brings it back to life. DPR caps 2 / 1.5 / 1 (Ultra and High / Medium / Low), times the
  Resolution setting; the Frame rate setting caps it too.
- WebGL on a CPU renderer (SwiftShader, llvmpipe, "Basic Render Driver") uses the Canvas2D picture.
- Stops when the app is in the background or the tab is hidden (`app-pause` / `app-resume`,
  `visibilitychange`) and resumes where it was. Context loss is handled (rebuilds on restore).
- No flashes: brightness eases between screens; a new scene dips to dark and fades in.
- Remote Config `deepfield_enabled` (default true): false turns the cosmos off everywhere. A Remote
  Config switch that is missing from the console now keeps its shipped default (before, every
  missing boolean read as false).
- `?fps=1` shows a frame-time overlay; `?webgl=0` forces Canvas2D, `?webgl=force` forces WebGL2.
- The photo backdrops are not downloaded while the cosmos shows.

**Optional items (both done).**
- The six sector backdrops (30 files) are rendered by the engine (`tools/plates/render-plates.mjs`),
  each sector with its own hero: 1.6 MB instead of 3.9 MB, largest file 107 KB (limit 300 KB). The
  prototype's photos, their originals and the `tools/hd` upscale pipeline are removed;
  `store-kit/credits.md` has no open rights question left.
- Tilt parallax (`ui/tilt.js`, `@capacitor/motion` 8.0.1, web APIs only, no native code): off by
  default, a Settings switch on phones and tablets. The far sky moves 5 px and the planets 10 px with
  the tilt; the ground and the UFO stay. iOS asks for motion access only when the switch is turned on;
  a refusal turns the switch back off. Off in Calm and under reduced motion.

**Frame times per tier** (`node tools/preview/tiers.mjs`, full scene, 412x915 at DPR 2, this cloud
machine). There is no GPU here: WebGL2 runs on SwiftShader (the CPU), so these numbers only compare
tiers with each other. A phone's GPU is many times faster; the 60 fps target at High could not be
measured here and has to be confirmed on a real device (`?fps=1`).

| Tier | WebGL2 frame (SwiftShader) | Canvas2D frame (CPU) | Main-thread work per frame |
|---|---|---|---|
| Low (DPR 1, 800 stars, 30 fps) | 57 ms | 89 ms | 0.1 ms (WebGL) / 1.4 ms (2D) |
| Medium (DPR 1.5, 2,000 stars) | 308 ms | 190 ms | 0.1 / 1.7 ms |
| High (DPR 2, 4,000 stars) | 1,333 ms | 571 ms | 0.2 / 1.6 ms |
| Ultra (DPR 2, nebula every frame) | 1,333 ms | 571 ms | 0.2 / 1.6 ms |

The work the game's own thread does per frame stays under 2 ms at every tier; the rest is pixel
work, which a GPU does in parallel. On a device like this one the frame-time rule steps down to the
still picture within a few seconds, which is what it is for.

**Files touched.** New: `src/scene/deepfield/` (index, tiers, seed, palettes, layout, atlas, scene,
gl, shaders, renderer-gl, renderer-2d), `src/ui/cosmos.js`, `src/ui/tilt.js`, `src/data/ship-svg.js`,
`src/styles/deepfield.css`, `tests/game/deepfield.test.js`, `tests/e2e/deepfield.spec.js`,
`tools/plates/render-plates.mjs`, `tools/preview/*`. Changed: `main.js`, `ui/router.js`,
`ui/background.js`, `ui/starfield.js`, `ui/graphics.js`, `ui/encounter.js`, `core/profile.js`
(`cosmos`, `tiltParallax`), `platform/remote.js`, screens (menu, play, campaign, daily, duel, settings),
`public/space/*` (30 renders), `tools/store-assets.mjs`, tests (`game.spec.js` photo tests run with the
cosmos Off; `live-tech.test.js`), versions (1.4.0, Android 5, iOS 5), CHANGELOG, listing, credits.
Removed: `assets/original/space/`, `tools/hd/`.

**Part E: tests, builds, store assets (Dec 3, 2026).**

| Check | Result |
|---|---|
| Unit tests (`npx vitest run`) | 143 passed. New: same daily seed gives the same sky; tier step-down (120-frame average over 20 ms, High → Medium → Low → still picture, Auto only); never the same beam set twice in a row, also across launches; DPR caps; layout below the notch; tilt angles |
| Browser tests, phone + desktop (`npx playwright test`) | 77 passed + 3 screenshot tests passed, 6 skipped by design (screenshots run once on desktop; tilt and touch on the phone only; keyboard on desktop only). Living cosmos: home canvas with no console errors, WebGL off → Canvas2D, forced WebGL2 compiles and draws, reduced motion freezes the drift, Calm in play, Daily sky, Settings Off / Calm survive a reload, no photo downloads, Quality sets the tier, tilt, Auto step-down to a still picture, pause / resume |
| Screenshot tests | 5 pictures updated (menu and campaign map now show the cosmos); looked at before saving |
| `npm audit` | the shipped app: 0 vulnerabilities (`--omit=dev`). 7 in build tools only (cross-spawn, tar, terser, glob, minimatch via vite-plugin-pwa / electron-builder); not changed at release time; `npm audit fix` (no breaking changes) is the next maintenance step |
| Size | engine 89 KB minified / 33 KB gzipped (budget 60 KB); one-file web build 2.9 MB (was 6.2 MB) |

| Build | File | Notes |
|---|---|---|
| Web (PWA) | `game/dist/` | 121 precached files, 3.2 MB |
| One-file web | `builds/web/AlienSudoku.html` | 2.9 MB; itch.io zip 2.0 MB |
| Website | `builds/site/` | play kit and COPY-PASTE.md carry the 1.4.0 "What's new" |
| Android | `builds/android/files/AlienSudoku-1.4.0-play.aab` (14.5 MB), `.apk` (13.0 MB), mapping | versionCode 5 / 1.4.0; signed with the same upload key as 1.3.0 (SHA-256 `C3:9A:…:E7:77`, checked with keytool and apksigner); 16 KB-aligned (zipalign -P 16) |
| iOS | not built here | build 5 / 1.4.0 is set in the project; Codemagic builds it (no Mac here) |
| Linux | `AlienSudoku-1.4.0-linux-x86_64.AppImage`, `-linux-amd64.deb` | about 100 MB each |
| Windows | `AlienSudoku-1.4.0-win-portable.exe`, `-win-x64.zip` | the NSIS installer step runs Wine, which crashes here (as for 1.3.0); portable and zip built without it, with name and version set |
| macOS | `AlienSudoku-1.4.0-mac-x64.zip`, `-mac-arm64.zip` | unsigned |
| Store art | `store-launch/assets/` | `node tools/store-assets.mjs`: every phone, tablet and PC screenshot and the graphics redrawn with the cosmos (forced WebGL2) |

**Skipped or not measurable here.**
- 60 fps at High on a real phone: no GPU in this cloud machine (see the frame-time table). Check on a
  device with `?fps=1` (web) before the store release; Auto steps down if it can't keep up.
- iOS motion permission prompt and tilt on real hardware: tested with simulated device-orientation
  events only.
- Windows installer (.exe setup): Wine. Build it on a Windows PC with `npm run dist:win`.
- No upload to any store (owner's go needed).

Run 1 · started Nov 27, 2026 · prompt: *Universal Upgrade & Release Build (Apps + Games)*

- Starting point: commit `826fc25` (tag `pre-upgrade-2026-11-27`, local). Every step after it is its own commit, so any step can be rolled back with `git revert`.
- Branch: the session's working branch `claude/peaceful-carson-qmcyku`. This environment only pushes there, so the commits stand in for the prompt's `upgrade/2026-11-27` branch.

## Recon

| | |
|---|---|
| What it is | A game: Sudoku with alien glyphs. Campaign (54 levels), Daily, Quick Play, Zen, Alien Duel (computer rival), achievements, 12 synthesized songs |
| Engine / framework | Vanilla JavaScript (ES modules) + Vite 8.3.5; Capacitor 8.6.0 for iOS and Android; Electron 45.2.1 + electron-builder 26.18 for Windows, macOS and Linux; PWA via vite-plugin-pwa 2.0 |
| Platforms and stores | App Store (iPhone, iPad), Google Play, Steam, GOG, itch.io, Epic, Microsoft Store, the web (GitHub Pages) |
| Backend | None. Everything is stored on the device |
| AI agents inside the app | None. The Alien Duel rival is a deterministic, seeded simulation, not an AI model |
| Monetization | Google AdMob on phones (banner, interstitial, rewarded) with Google's UMP consent; no purchases |
| Native code | None of its own; the APK has no `.so` libraries |

## Baseline (before any change)

Measured with `game/tools/perf-bench.mjs` (new): first pass median of 3 runs (the table below); the benchmark was then improved to pool frames over 4 runs of 8 s per scene, and `game/perf/baseline.json` holds that re-measurement of the untouched build. Headless Chromium, headless Chromium drawing on the CPU (pessimistic; real phones draw on the GPU). "Phone" = Pixel 7 screen with the CPU slowed 4x, like a mid-range phone. Raw numbers: `game/perf/baseline.json`.

| | Phone (CPU ÷4) | Desktop |
|---|---|---|
| Cold start to main menu | 1,170 ms | 734 ms |
| JS memory (menu / puzzle / map) | 3.1 / 3.6 / 3.4 MB | same |
| DOM size on the puzzle screen | 3,326 nodes | same |
| Menu: avg frame · fps · 1% low · worst | 16.7 ms · 59.8 · 59.5 fps · 33 ms | 16.7 ms · 60 · 59.5 fps · 17 ms |
| **Puzzle: avg · fps · 1% low · worst** | **17.4 ms · 57.4 · 29.9 fps · 50 ms** | 16.9 ms · 59.2 · **30 fps** · 33 ms |
| **Campaign map: avg · fps · 1% low · worst** | **18.3 ms · 54.8 · 29.9 fps · 33 ms** | 16.7 ms · 59.8 · 59.5 fps · 33 ms |
| Errors during the run | none | none |

What a 4-second trace of the puzzle screen shows (phone profile): **no slow JavaScript at all** (no call over 4 ms). The time goes to drawing: 70 main-thread tasks over 16 ms, led by layer updates and commits, and the starfield canvas being re-uploaded 31 times a second at full screen resolution (up to 9.5 ms each). Glow animations (`box-shadow` pulses) and `backdrop-filter` blurs add paint work.

| Build | Size |
|---|---|
| Android APK (release, R8) | 10.1 MB |
| Android App Bundle | 12.7 MB |
| Web build (`dist/`, offline cache) | 4.5 MB (2.8 MB of it backdrops), 92 cached files |
| One-file web game | 4.4 MB |
| Windows installer / portable | 116.8 / 106.2 MB |
| macOS zip (Intel / Apple Silicon) | 123.2 / 119.1 MB |
| Linux AppImage / deb | 102.9 / 103.3 MB |

| Check | Result |
|---|---|
| Web build | passes, no warnings |
| Android build | passes; Java "unchecked/deprecated" notes come from the plugins, not the game |
| 16 KB memory pages (Play, from Feb 1, 2027) | passes: no native libraries; `zipalign -c -P 16` OK |
| Unit tests | 116 / 116 pass |
| End-to-end tests (phone + desktop) | 42 pass, 2 skipped (keyboard test on phone); 1 duel test failed once under heavy load, then passed 6/6 |
| `npm audit` (game) | 8 moderate, all in build tools (`@capacitor/assets` → trapeze/xcode/uuid, `vite-plugin-pwa` → workbox-build/glob/minimatch/rimraf); nothing that ships to players |
| `npm audit` (desktop) | 6 moderate, all in `electron-builder` (packaging only) |
| Outdated | Capacitor 8.6.0 → 8.6.3, AdMob plugin 8.3.0 → 8.5.0, Vite 8.3.5 → 8.4.0, Vitest 5.1.0 → 5.1.2, Playwright 1.64.1 → 1.65.1, **Electron 45.2.1 → 45.5.0** (ships Chromium security fixes to desktop players) |

## Top 10 weaknesses (ranked by how much players feel them)

1. **Dropped frames on the puzzle screen and campaign map** at phone speed (1% low 30 fps, worst frame 50 ms = 3x the budget), with no way to lower detail on a weak phone (no graphics setting).
2. **No crash or error reporting.** Once the app is in stores, crashes on real phones are invisible until a player complains or Play's vitals drop.
3. **Desktop app runs an Electron with known-fixed security issues** (45.2.1; 45.5.0 is out).
4. **No in-game way to rate or report a problem.** Store ratings drive ranking; bug reports currently need the Launch Control page, which players never see.
5. **The six space backdrops have no proven license.** Their source is unknown; both stores ask you to confirm you hold the rights.
6. **Text size can't be changed in the game**, and all text is hard-coded English (not ready to translate).
7. **No automatic build and test on each push**: GitHub Actions jobs don't start on this account, so a release can't be rebuilt automatically from its tag.
8. **One flaky end-to-end test** (Alien Duel timing under load) can hide a real failure.
9. **Desktop builds are unsigned**: Windows SmartScreen and macOS Gatekeeper warn players on first launch.
10. **Build-tool advisories** (14 moderate) and small patch updates pending: no player risk today, but they should be cleared before a release build.

## Research (checked Nov 27, 2026)

"Opened" = the official page was read; "search" = the page was blocked here and the finding comes from search results, so re-check it before relying on it.

### a. Store rules

| Rule | Finding | Source |
|---|---|---|
| Play target API | New apps and updates must target API 36 since Aug 31, 2026. **Ours: 36 ✅** | developer.android.com/google/play/requirements/target-sdk (opened) |
| Play 16 KB pages | Updates without 16 KB support can't be released from Feb 1, 2027; apps with only Java/Kotlin code already pass. **Ours: no native libraries, `zipalign -P 16` OK ✅** | developer.android.com/guide/practices/page-sizes (opened) |
| Android vitals | Crash rate < 1.09% and ANR < 0.47% overall (8% per phone model), or Play shows the app less | developer.android.com/topic/performance/vitals (opened) |
| Play in-app review | Ask after real use; no questions before the card ("rate 5 stars?"); quota means calls may show nothing; don't put it behind a button | developer.android.com/guide/playcore/in-app-review (opened) |
| Apple review prompt | Up to 3 times in 365 days; custom review prompts are not allowed (5.6.1); no incentives | developer.apple.com/app-store/ratings-and-reviews, /app-store/review/guidelines (opened) |
| Apple build SDK | Xcode 26 / iOS 26 SDK since Apr 28, 2026; iOS 27 SDK from April 2027. **Ours: Codemagic uses the latest Xcode ✅** | developer.apple.com/news/upcoming-requirements (opened) |
| Apple age rating | New questions "Shared Location" and "Dating and Relationships" from Nov 16, 2026, required for every app by Jan 12, 2027; the social-media question since Sep 2026 | developer.apple.com/news/?id=yxkh08us, ?id=0d2gpmml (opened) |
| Apple Accessibility Nutrition Labels | Still voluntary; claim only what is tested | developer.apple.com/help/app-store-connect/manage-app-accessibility (opened) |
| Apple Kids rules | Only apply to Kids Category apps; not choosing Kids is fine | developer.apple.com/kids (opened) |
| Google Mobile Ads SDK | Android legacy v25 is deprecated Jun 30, 2027 (Next-Gen SDK preferred since Jul 2026); iOS v12 deprecated Q1 2027. Ours: Android 25.4.x, iOS 13.11.0 | developers.google.com/admob/…/deprecation (search) |
| SKAdNetwork | Google asks for cstr6suwn9 **plus** its list of third-party buyer IDs. **Ours: only cstr6suwn9 ⚠️** | developers.google.com/admob/ios/3p-skadnetworks (search; page blocked here) |
| UMP / consent | IAB TCF v2.3 for consent strings from Mar 1, 2026 (current UMP covers it); more US states in 2026–2028: pick "All current and future supported US states" in the AdMob US message | support.google.com/admob (search) |
| Play trader status | Declaration due Feb 1, 2027; news reports say trader address and phone show worldwide from Mar 1, 2027 (not only EU/UK) | Google Oct 29, 2026 announcement + news (search) |
| Microsoft Store | MSIX re-signed free by Microsoft; individual **and company** accounts free (since May 2026) | blogs.windows.com 2026-05-07 (search) |
| Steam | $100 Steam Direct fee unchanged; wait after paying reported as 30 days (our guide says 21); review up to ~12 business days in Nov 2026 | partner.steamgames.com (search) |

### b. Engine / framework

| Piece | Ours | Latest | Decision |
|---|---|---|---|
| Capacitor | 8.6.0 | 8.6.3 (Nov 25) | Update (patch) |
| AdMob plugin | 8.3.0 | 8.5.0 (Nov 27) | **Stay on 8.3.0**: same Google SDK versions (13.11.0 / 25.4.x), adds native-ad features we don't use and a new iOS dependency from an unfamiliar source (`webview-native-ui/engine`) published today |
| Vite / Vitest | 8.3.5 / 5.1.0 | 8.4.0 / 5.1.2 | Update (minor/patch) |
| Electron | 45.2.1 | 45.5.0 (Nov 24) | Update: ships Chromium security fixes to desktop players |
| electron-builder | 26.18.0 | 26.18.0 | Current |
| vite-plugin-pwa | 2.0.0 | 2.0.0 | Current; its build-time advisories only clear by downgrading to 1.1.0, so stay (inputs are our own files) |
| Playwright | 1.64.1 | 1.65.1 | **Stay**: the preinstalled test browser matches 1.64 |

### c. Dependencies
All on their current major; maintained (releases in the last 2 months). `npm audit`: 14 moderate, build tools only (see Baseline). `npm audit fix` (no breaking changes) clears the `@capacitor/assets` chain.

### d. Techniques for this stack and genre
- **Canvas:** cap the pixel ratio per quality level (1 / 1.5 / 2), draw ambient animation at 30 fps, pause when hidden; iOS caps animation at 30 fps in Low Power Mode anyway. (MDN "Optimizing canvas", opened)
- **CSS:** only `transform` and `opacity` animate on the compositor; animate a pre-drawn glow's opacity instead of `box-shadow`; keep blurs static; drop `backdrop-filter` on weak devices. (web.dev / developer.chrome.com, search)
- **Auto quality:** `deviceMemory` exists only on Android/Chrome; `hardwareConcurrency` is clamped on iOS, so measure frame times and step down at runtime. (MDN compat data, opened)
- **Text size:** the Android WebView follows the system font size by default, but iOS WKWebView ignores Dynamic Type; the official `@capacitor/text-zoom` plugin reads both. (Chromium AwSettings source, opened)
- **What top Sudoku apps have that we don't:** an optional "check mistakes" toggle (Sudoku.com, Brainium) and a left-handed layout (Brainium). (Auto-fill notes and hints that explain the technique, also on that list, are already in the game: pause menu → Fill in all notes; hints name the technique.) (store listings via search)

### e. Live feedback
Not live yet: no store reviews to mine.

## Plan

### UPGRADES (code and build)

| # | What | Why (evidence) | Effort | Risk | Test |
|---|---|---|---|---|---|
| U1 | Graphics setting: Auto/Low/Medium/High/Ultra, resolution, frame rate, background motion, glow and blur | Weakness 1; trace shows drawing, not JS, is the cost | M | Low (High = old look) | unit + e2e + benchmark |
| U2 | Glow pulses on the map and the Alien board animate opacity, not `box-shadow` | Compositor-only animation (d) | S | Low | benchmark, screenshots |
| U3 | Half-size backdrops for Low | Memory on small phones | S | Low | e2e |
| U4 | Patch updates: Capacitor 8.6.3, Vite 8.4.0, Vitest 5.1.2, Electron 45.5.0, `npm audit fix` | Weakness 3, 10 | S | Low | full tests, Android build |
| U5 | Crash reporting with **Sentry + Firebase Crashlytics** (Eddie said yes), a "Send crash reports" switch, privacy policy and store-form updates | Weakness 2 | M | Medium (native SDKs) | unit, e2e, Android build; iOS on Codemagic |
| U6 | In-game "Send feedback" (email with version and device, plus recent errors) | Weakness 4 | S | Low | e2e |
| U7 | Text size setting (100–150%) | Weakness 6 | S | Low (layout) | screenshots at 3 sizes |
| U8 | Google's third-party SKAdNetwork IDs | Research (a) | S | Low | needs the list from Google's page (blocked here) |
| U9 | Visual regression screenshots at 3 sizes + benchmark gate (fail if >5% worse) | Step 9 | M | None | itself |
| U10 | Fix the flaky Alien Duel test | Weakness 8 | S | None | repeat-each 10 |
| U11 | Store kit, CHANGELOG, credits, release plan, CLAUDE.md | Step 10–11 | S | None | review |
| Later | Mistake-check toggle, left-handed layout, translations, gamepad for Steam Deck, Next-Gen Android ads SDK before Jun 2027 | Research (d), (b) | M–L | | |

### ADD-ONS (installed or connected)

| Add-on | Maker | Cost | Adds | Alternatives | Decision |
|---|---|---|---|---|---|
| Sentry (`@sentry/capacitor`, `@sentry/browser`) | Sentry | Free Developer plan (1 user, about 5k errors/month) | Crash and error reports for phone, web and desktop, readable stack traces | Crashlytics only | **Yes** (Eddie, Nov 27) |
| Firebase Crashlytics (`@capacitor-firebase/crashlytics`) | Google (plugin by Capawesome) | Free | Native crash reports on iPhone and Android, crash-free rate | Sentry only | **Yes** (Eddie, Nov 27) |
| In-app review (`@capawesome/capacitor-app-review` 8.1.0) | Capawesome | Free, open source | The store's own rating card at a happy moment | Link to the store page only | **Yes** (Eddie, Nov 27) |
| Text zoom (`@capacitor/text-zoom` 8.0.1) | Ionic (official) | Free | Follows the phone's text-size setting on iPhone too | In-game setting only | **Yes** (Eddie, Nov 27) |
| Firebase Remote Config (`@capacitor-firebase/remote-config`) | Google / Capawesome | Free | Switch features off or show "please update" without a store release | None | **Yes** (Eddie, Nov 27) |
| Azure Artifact Signing | Microsoft | $9.99/month | Signed Windows installer (no "unknown publisher" warning over time) | Microsoft Store only (free signing) | **Not now** (Eddie, Nov 27) |
| rcodesign | Gregory Szorc (open source) | Free; needs the Apple membership | Sign and notarize the Mac app from Linux | Codemagic Mac build | **Not now** (Eddie, Nov 27) |
| PostHog analytics | PostHog | Free to 1M events/month | Funnels and A/B tests | None | **Not recommended**: breaks the "no analytics" promise in the privacy policy |

## Progress log

### Step 5-6: performance and graphics (U1-U3)
Graphics setting added (Settings → Graphics): Quality Auto/Low/Medium/High/Ultra, Resolution, Frame rate, Background motion, Glow and blur effects. High looks exactly like before; Auto starts from the device and steps down if frames keep running long. The map and Alien-board pulses now animate opacity only. Low uses new half-size backdrops (12 files, 1.2 MB).

Old build vs new build, alternating runs on the same machine (pooled frames, 4 runs x 8 s per scene; desktop: two extra 3-run pairs):

| Phone (CPU ÷4) | Before (2 runs) | After (2 runs, Auto) |
|---|---|---|
| Puzzle fps | 58.3 / 58.3 | **59.6 / 59.0** |
| Puzzle frames over 2x budget | 0.48% / 0.59% | **0.21% / 0.27%** |
| Map fps | 57.5 / 55.1 | **59.9 / 59.8** |
| Map frames over 2x budget | 0.82% / 1.93% | **0.10% / 0.10%** |
| Menu fps | 59.8 / 59.9 | 59.7 / 59.9 |

| Desktop | Before (2 runs) | After (2 runs) |
|---|---|---|
| Menu fps | 60.0 / 60.0 | 60.0 / 59.9 |
| Puzzle fps | 59.6 / 59.6 | 59.3 / 59.0 (within noise, under 1%) |
| Map fps | 59.9 / 59.8 | 59.7 / 60.0 |

Cold start and memory: unchanged within noise (1.1-1.4 s phone, 0.7-0.8 s desktop; 3.1-3.7 MB heap).

### Step 4: dependencies (U4)
Capacitor 8.6.0 → 8.6.3, Vite 8.3.5 → 8.4.0, Vitest 5.1.0 → 5.1.2, Electron 45.2.1 → **45.5.0**, `npm audit fix` (no breaking changes). Game advisories 8 → 4; the 4 left are in `vite-plugin-pwa`'s build-time file matching and only clear by downgrading it to 1.1.0. Desktop: 6 left, all in `electron-builder` (packaging only) and only clear by downgrading it to 24.x. Both stay on their current versions; nothing that ships to players is affected. Kept on purpose: AdMob plugin 8.3.0, Playwright 1.64.1 (see Research b). Unit 123/123, browser 44/44 (+2 skipped) after the update.

### Step 7-8: live tech, ease of use (U5, U6, U7 + approved add-ons)
- **Crash reporting: Sentry + Firebase Crashlytics** (Eddie's choice). `platform/crash.js`. Both are off until set up (Sentry: `VITE_SENTRY_DSN`; Firebase: the two config files), and they follow Settings → Privacy & data → **Send crash reports** (on by default; the switch appears once a service is set up). Native Crashlytics collection starts **off** (AndroidManifest / Info.plist) and is switched on from the setting, so a player who opted out sends nothing even right after a crash. No PII: `sendDefaultPii: false`, no tracing or replay. Android's Crashlytics Gradle plugin uploads the R8 map, applied only when `google-services.json` exists.
- **Remote switches: Firebase Remote Config** (`platform/remote.js`): `disable_ads`, `disable_interstitials`, `disable_rewarded`, `min_version` (soft "new version" note), `force_below_version` (must update), `update_message`. Shipped defaults change nothing; fetched values apply from the next launch, never mid-game.
- **Store rating card** (`platform/review.js`, Capawesome App Review): only after a won puzzle, never right after an ad, from the 3rd win and 2nd day, 120 days apart, at most 3 a year (Apple's limit); no pre-question, no reward (Play and App Review rules). Settings → **Rate Alien Sudoku** opens the store page (iPhone once `appStoreId` is known).
- **Text size** (`platform/textsize.js`, official Capacitor Text Zoom): Settings → Board → Text size: Auto (follows the phone, including iPhone Dynamic Type) or 100–150%. The Android WebView's own zoom is pinned to 100% so text isn't scaled twice. Checked: menu, settings and puzzle screen fit at 150% on phone and desktop.
- **Send feedback** (Settings): opens the player's email app with version, device, graphics level and recent errors (or the support page until the support email exists).
- When Sentry and Firebase are not set up, the build drops their code entirely (constant `VITE_SENTRY_DSN` / `__FIREBASE__`), so web and desktop bundles don't grow.
- Android: APK 10.1 → 15.4 MB, AAB 12.7 → 16.9 MB (Sentry and Firebase native SDKs). New native libraries (Sentry, AndroidX DataStore) are **16 KB-aligned** on all four ABIs (ELF LOAD alignment 0x4000; `zipalign -P 16` OK). All 10 plugins survive R8.
- Privacy policy (in the game and `store-launch/privacy-policy.md`), store-form answers and set-up steps C1-C2 updated in `store-launch/STEP-BY-STEP.md`.
- Tests: unit 130/130 (remote switches, rating rules, text size, crash switch); browser 48/48 (+2 skipped), including text size at 150% and Send feedback.

### Step 9: testing
- **Flaky Alien Duel test fixed** (U10): it compared the rival's progress read *before* the game saved, while the rival kept playing in real time. It now compares against the saved rival clock, and gets the same 180 s limit as the other full-solve test. 10/10 passes.
- **Visual regression** (U9): `tests/e2e/visual.spec.js`: menu, settings, campaign map and a puzzle at 360×640, Pixel 7 and 1280×800, compared with saved pictures (`visual.spec.js-snapshots/`, 12 files). The random space background is hidden. Repeat runs match.
- **Benchmark gate**: `npm run bench` fails if any headline number is >5% worse than `perf/baseline.json`. Final run: everything passed except desktop cold start (748 → 821 ms), and a 12-run alternating re-test of both builds put that at **714 vs 737 ms median (+3%)**, inside the 5% limit and the old build's own spread (655–810 ms).
- **Security**: no secrets or key files tracked in git (scan for API keys, private keys, tokens, keystores, .p8/.p12, Firebase files, .env). The Android app asks for exactly the same permissions as 1.2.0 (the new add-ons added none); `FOREGROUND_SERVICE`/`WAKE_LOCK` come from AdMob's WorkManager, with no typed foreground-service permission, so Play needs no foreground-service declaration (re-check in Play Console). `npm audit`: 4 + 6 moderate, build tools only (see Step 4).
- **Store pre-checks** (Play pre-launch report, TestFlight validation): need the store accounts; they run automatically on the first upload (guide G3, A5).

### Step 10: build and release package
- Version **1.3.0** (Android versionCode 4, iOS build 4). `CHANGELOG.md` for players; store "What's new" updated (367/500).
- CI: GitHub Actions still doesn't start jobs on this account. `codemagic.yaml` now has an **iOS** workflow (tests, build, sign, TestFlight) and an **Android** workflow (tests, signed .aab), both started by hand; a release rebuilds from its tag by choosing the tag in Codemagic.
- Signing: Android upload key with the owner (password manager), never in git; Play App Signing holds the app key. iOS: Apple cloud-managed certificate through the App Store Connect API key in Codemagic. Desktop: unsigned for now (owner's choice).
- `store-kit/`: index of every listing item, screenshot and video shot list, Accessibility Nutrition Label answers, credits (⚠️ the space backdrops), release plan with staged rollout and rollback.
- Builds at 1.3.0: web, one-file game, itch.io zip, website, store screenshots, Android (`.aab` + `.apk`, versionCode 4, signed, 16 KB OK), Linux (AppImage, deb; smoke test passes), macOS (Intel, Apple Silicon). **Windows could not be built**: the installer step runs Wine, and Wine now crashes on this cloud machine even during set-up (three failures, so stopped as the prompt requires). The Windows files stay at 1.2.0 until a build on a Windows PC or a working Wine.
- Published (both approved earlier): the website (privacy policy now covers crash reports, remote settings and feedback) and the game page in Claude.
- Nothing uploaded or submitted to any store.

## Before / after (run 1)

Same machine, same method (pooled frames, 4 runs × 8 s per scene). Before = the untouched build (commit 826fc25), re-measured; after = 1.3.0 at default settings (graphics Auto).

| | Phone before | Phone after | Desktop before | Desktop after |
|---|---|---|---|---|
| Cold start to menu | 1,092 ms | **938 ms** | 748 ms | 821 ms (12-run re-test: 714 → 737 ms, +3%, within noise) |
| JS memory, puzzle | 3.6 MB | 3.7 MB | 3.7 MB | 3.7 MB |
| Menu fps · frames over 2x budget | 59.8 · 0.10% | 60.0 · **0%** | 59.7 · 0.16% | 59.9 · **0%** |
| **Puzzle fps · 1% low · over 2x** | 58.3 · 29.9 · 0.48% | **59.7 · 59.5 · 0.05%** | 58.8 · 30 · 0.37% | 59.1 · 30 · **0.21%** |
| **Map fps · 1% low · over 2x** | 57.5 · 29.9 · 0.82% | **59.9 · 59.5 · 0%** | 59.6 · 59.5 · 0.21% | 59.7 · 59.5 · **0.05%** |
| Worst frame (puzzle / map) | 50 / 67 ms | **33 / 33 ms** | 67 / 50 ms | 50 / 50 ms |
| Android APK / AAB | 10.1 / 12.7 MB | 15.4 / 16.9 MB (Sentry + Firebase native SDKs) | | |
| Web bundle (JS) | 504 KB | 516 KB (+11 KB; Sentry/Firebase code is dropped until set up) | | |
| Crash-free rate | not measurable (no crash reporting) | measurable once Sentry/Crashlytics are set up | | |
| Tests | 116 unit + 42 browser | **130 unit + 48 browser + 3 screenshot tests (12 pictures)** | | |

Before/after screenshots of the same scenes (Pixel 7): `ALIEN-SUDOKU/upgrade-shots/` (`before-*` vs `after-*`, plus `after-low-quality-*` and `after-text-150-*`).

## What was deferred, and why
- **Translations** (all text is in the code): large job (L); worth it once the game is live and we know which countries play.
- **A mistake-check toggle and a left-handed layout** (what top Sudoku apps have; the game already has auto-fill notes and hints that explain the technique): gameplay additions, not upgrades; next run.
- **Gamepad support** (Steam Deck): needed before the Steam release.
- **Google's third-party SKAdNetwork IDs**: Google's list page is blocked from this workspace; paste the list or open the network for developers.google.com.
- **Next-Gen Google Mobile Ads SDK** (legacy v25 deprecated Jun 30, 2027): wait until the Capacitor AdMob plugin supports it.
- **Desktop code signing / notarization**: owner chose "not now".
- **Space backdrop rights**: needs the owner (see `store-kit/credits.md`).

## Open questions for Eddie
1. Where did the six space pictures come from? (keep them, or should Claude replace them with free-to-use images?)
2. The Sentry DSN and the two Firebase files, when you've made the accounts (guide C1, C2).
3. The support Gmail (guide step 1), still pending.

## Store-readiness checklist (pass / fail)

| Item | Google Play | App Store |
|---|---|---|
| Builds with the required SDK (API 36 / Xcode 26) | ✅ | ✅ (Codemagic, latest Xcode) |
| 16 KB memory pages (Feb 2027) | ✅ all native libraries aligned | n/a |
| Signed upload file | ✅ `.aab` 1.3.0 | ⏳ first Codemagic build needs the Apple account (A1–A5) |
| Privacy manifest / Data safety answers | ✅ answers ready (G4) | ✅ PrivacyInfo.xcprivacy + answers (A8) |
| Privacy policy URL, in-app link | ✅ live, updated for crash reports | ✅ |
| Support URL | ✅ live | ✅ live |
| Support email | ❌ waiting for the support Gmail | ❌ same |
| Age rating answers | ✅ (G4) | ✅ incl. the Nov 2026 questions (A8) |
| Ads: test IDs → real IDs | ❌ waiting for AdMob (G6) | ❌ waiting for AdMob (A7) |
| Consent (UMP), ATT prompt, Report an ad | ✅ | ✅ |
| Review prompt within store rules | ✅ | ✅ |
| Crash reporting | ⏳ built in, waiting for Sentry/Firebase accounts | ⏳ same |
| Screenshots and graphics, every size | ✅ | ✅ |
| Accessibility labels | n/a | ✅ answers ready (claim only after a TestFlight check) |
| Content rights | ⚠️ space backdrops unconfirmed | ⚠️ same |
| Developer account | ❌ G1 | ⏳ A1 in progress |
| Closed test (12 testers, 14 days) | ❌ after G1–G3 | n/a |

## The next 3 upgrades worth doing
1. **Gameplay parity with the top Sudoku apps**: an optional mistake-check toggle and a left-handed layout (the game already has auto-fill notes and hints that explain the technique).
2. **Translations**: move the text into string files and add Spanish, Portuguese, German, French and Japanese, the big Sudoku markets.
3. **Gamepad and Steam Deck support** plus the Next-Gen Google ads SDK before its June 2027 deadline.

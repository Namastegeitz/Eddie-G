# Upgrade ledger · Monkey See, Monkey Do

Append only. Each run of the Universal Upgrade + Release Build prompt adds a
dated entry. The next run reads this first, skips what is done, and only adds
new value. Details and numbers: `UPGRADE_REPORT.md`.

## 2026-11-27 · version 1.1.0 (build 2)

- **Engine / framework:** three.js r162 (pinned: r163+ drops WebGL 1; r162
  already has compileAsync, AgX/Neutral); esbuild 0.24.2 (pinned: the advisory
  is for its dev server, unused); Capacitor 8.5.3 → **8.6.3**; Electron 36.9.5
  → **45.5.0**; electron-builder 25.1.8 → **26.18.0**; cordova-plugin-purchase
  13.19.1 (13.20.0 deferred: needs a real-store entitlement test).
- **Branch:** `upgrade/2026-11-27-monkey-see-monkey-do` from `8ea014e`
  (tag `pre-upgrade-2026-11-27-monkey-see-monkey-do`, local only: the remote
  refused tag pushes from the build environment).
- **Upgrades done**
  - Benchmark with a 5% gate (`tests/benchmark.js`, baseline file kept).
  - Maps got ready ahead: build, texture upload, shader compile and a 1-pixel
    warm draw while the results card or level map is up (setting, on).
  - Error safety net and on-device error log; the main loop can't stop on an
    error; GPU reset (context loss) recovery card.
  - Settings > Help and privacy > Report a problem.
  - Game controller support (standard mapping, button names on the pad, D-pad
    menus); custom keyboard keys.
  - Graphics: Medium selectable, Sharpness, Frame-rate cap, Auto keeps
    watching during play (one step down after ~10 s of slow frames).
  - Calmer disco flashing with Reduce motion.
  - Web: "a new version is ready" bar, hourly update check.
  - Version script (`scripts/set_version.mjs`), CHANGELOG.md, `store-kit/`
    (credits, accessibility labels, release and rollback plan, shot list),
    CI on every push (`.github/workflows/monkey-see-monkey-do-ci.yml`),
    smoke test, desktop (Electron) test, old-save fixture, 23 new rule checks.
  - Store docs corrected: Steam wait 21 days; privacy page and Data safety
    generated/annotated for crash reports.
  - Settings rows with more than 3 options stack under their description
    (found by the before/after screenshots).
- **Tests at the end of the run:** rules 790/790, play-through 42/42, devices
  15/15, PC edition (real Electron 45) 5/5, smoke pass, benchmark at or better
  than baseline. New baseline: `tests/benchmark-baseline.json` (1.1.0); the
  pre-upgrade numbers are in `tests/benchmark-baseline-1.0.0.json`.
- **Not done:** publishing 1.1.0 (waits for Eddie), merging the branch, store
  pre-checks, native phone builds; GitHub Actions runs stop before starting
  (account setting).
- **Add-ons (Eddie's answers)**
  - Electron 45 + electron-builder 26: **yes**, done.
  - Crash reports: **Sentry and Firebase Crashlytics**, both free tiers.
    Integrated and **off until set up** (`release/config.json` `sentryDsn`,
    `firebaseCrashlytics` + Firebase files). Sentry is vendored from
    @sentry/browser 11.19.0 by `scripts/vendor_sentry.mjs`.
  - Store rating prompt (`@capacitor-community/in-app-review` 8.0.0): **yes**, done.
  - Android in-app updates (`@capawesome/capacitor-app-update`): **not now**.
  - Not asked (didn't fit yet): PostHog, Azure Artifact Signing, fastlane,
    Maestro, GdUnit4/GUT, EAS, Grafana k6.
- **Deferred:** translation-ready string files; 1206x2622 iPhone screenshots;
  three.js upgrade; cordova-plugin-purchase 13.20.0; native phone builds not
  compiled here (no Android SDK / Mac).
- **Sources checked (27 Nov 2026):** see the Research section of
  `UPGRADE_REPORT.md` (Apple upcoming requirements, age ratings, screenshot
  specs, third-party SDK privacy; Android target SDK, billing deprecation, 16 KB
  pages, developer verification, vitals; Play Data safety, Families; Steam
  Direct, Deck compatibility; Microsoft MSIX; itch.io HTML5; Epic requirements;
  three.js r163/r187 releases and migration guide; Capacitor releases; Electron
  timelines and advisories; electron-builder releases; esbuild advisory).

## 2026-11-27 (later the same day) · Eddie's change: watch-and-copy only

- Take turns ("YOUR MOVE!": add a move of your own) removed from every level
  at Eddie's request. Levels 2 and 3 restored to their original copy levels
  (Copy Cat 2-3-3 moves, Head Banana 3-3-3); Moon Echo (33) and Space Dance
  (37, was Space Duet) are regular copy levels. Saves unaffected (stars are by
  level number).
- The take-turns code is kept for a separate mini game (TWISTS.trade,
  generateRound's trade branch, tradeMove, tradeCopies, Game.startAdd /
  tradeAdd, the "YOUR MOVE!" phase); no level reaches it. Rule checks cover it
  through a pretend level.
- Store text, landing page, Apple review notes, GOG pitch, checklist, shot list,
  tester feedback page, README, CHANGELOG updated; store screenshots
  re-rendered (the take-turns shot became a moon shot; all shots now show the
  lush jungle).
- Next: the take-turns mini game, designed with Eddie.

## 2026-11-27 (evening) · Your Move! mini game

- Eddie's answers: Copycat Chain, title-screen button, bananas + best score,
  name "Your Move!".
- `Game.startYourMove()` / `yourMoveOver()` (js/game.js) reuse the take-turns
  engine: the monkey opens with one move, you copy and add, it copies and
  adds; one slip ends it. All six moves, no combos. Tempo 90 BPM rising 1.5
  per move to 126 (`yourMoveBpm`). Bananas: 1 per move of the longest dance
  copied, +5 every 5 moves, +10 for a new best (`yourMoveBananas`).
- Save record `yourMove: { best, bestScore, plays }` (old saves get it empty);
  Stats tile; Help section; pause menu restart; results card.
- Stats now count 40 levels / 120 stars (it still said 30 / 90).
- Title screen: Endless, Your Move! and Free Dance share one row by the length
  of their names; the text shrinks a little on 320 px phones so nothing runs
  off the side (found by the device-size checks).
- `tests/devices.js` closes each size's page even when a check fails (a page
  left running slowed every later size into a timeout).

## 2026-11-29 · 1.1.0 published (Eddie: "yes, publish")

- Beta link (`gh-pages` `monkey-see-monkey-do/` only; Off-Grid untouched):
  build 1.1.0 · 2026-11-29; `tests/beta_site.js` 13/13 on the live site.
- claude.ai pages republished: the game (single-file 1.1.0), the launch
  checklist data (tester tip now asks for Your Move!), Bug Reports (Your Move!
  and game controller added as places to report from).
- Branch not merged yet; native store builds not submitted.

## 2026-12-14 · Branch merged; Google Play kit (Eddie: "yes, merge the branch")

- `upgrade/2026-11-27-monkey-see-monkey-do` merged into
  `claude/nifty-lamport-bfm2ub` (no conflicts; unit tests 780/780).
- Release bundle built in the cloud for the first time: 1.1.0 (build 2),
  target API 36, min API 24, Play Billing 9.0.0, no native libraries (16 KB
  page rule met), unsigned until Eddie picks how the upload key is made.
- `mobile/capacitor.config.js`: Crashlytics left out of the Android build while
  crash reports are off (Families policy). Permissions now: vibrate, billing,
  internet + network state (both from the billing library).
- New `beta/terms.html` (Play trader declaration needs a terms link); privacy
  page says the Android app has no crash tool; support FAQ swaps "taking turns"
  for Your Move!. Not published yet.
- Store art: six phone shots (Your Move! added) and new 7-inch / 10-inch tablet
  sets; store text bullets no longer use the star symbol (Play metadata rule).
- `scripts/make_play_folder.mjs` fills the top-level `Monkey See Monkey Do/`
  folder: guide, bundle, listing text, graphics, App content answers, products,
  testing messages, production-access answers, release steps, sources.

## 2026-12-14 (later) · Eddie's Play answers: key, letters, email, publish

- Keyboard letters: new default **Auto** (`keyHints: 'auto'`): shown with a
  keyboard or mouse, hidden on touch screens (`pointer: coarse`) until a real
  key is pressed. Settings > Controls > Keyboard letters is now Auto / On / Off.
  Saves holding true/false keep that choice (`MIXED` validators in
  `js/save.js` merge; unit tests cover old On/Off, Auto, missing, broken).
- Touch screenshots re-rendered without letters (iPhone, Android phone, both
  tablets, iPad; the iPad set now renders as a touch screen). Desktop keeps them.
- Support email set in `release/config.json` (Eddie chose his usual address;
  public on the support and terms pages and the Play listing). The support
  text no longer promises a reply time.
- Upload key made in the session scratchpad (PKCS12, alias `upload`, SHA-256
  3A:90:FC:...:AF:4D), sent to Eddie privately with its password; never
  committed (kit folder `.gitignore` blocks key files). The kit's bundle is
  signed with it.
- Beta pages published (terms, privacy, support) with the game update.

## 2026-12-14 (evening) · Eddie: "each animal having a way only it can pull off"

- New `js/posekit.js` (shared pose helpers, moved out of `js/monkey.js`),
  `js/species.js` (which skin is which animal; 17 animals, monkey is the
  default) and `js/signatures.js` (one signature move and one subtle groove per
  animal). Skins stay looks only: the six dance moves are unchanged in every
  skin, signatures never play during watch/copy, grooves are halved then and
  can't be mistaken for a dance move (unit tests check sizes, speed, start and
  end at rest, and Reduce motion).
- Played: on trying on a skin, after alternate round clears (CHEER/SIG), in the
  victory dance, as a title fidget, and on buying/unlocking a skin. Effects
  (dust, stomp, shake, fire, sparkles, splash, dizzy stars) through
  `game.signatureFx`.
- Joint smoothing is now a per-joint spring (`JOINT_SPRING` in `js/monkey.js`),
  with Reduce motion forcing no overshoot. New pose channels: body slide x/z,
  wing flap/spread, tail wag/curl.
- Checked on the real model, frame by frame: nothing leaves the camera view and
  no body part sinks into the floor beyond the plain groove's own dip (the
  panda's roll lifts the hips by a measured table, `ROLL_LIFT`).
- Fixes found while checking: wing spread was inverted (now 1 = open flat,
  negative = wrapped round the body; default look unchanged); the dragon's fire
  shoots forward out of the mouth (`stage.sparks` takes an optional direction).
- Store "What's new" mentions signature moves. Still 1.1.0 build 2 (nothing
  uploaded to Play yet); kit bundle rebuilt and re-signed.
- Skin cards say only "Signature move: <name>" (animal skins only): the longer
  text squeezed the skin grid out of sight on a phone (found by the acceptance
  run). Acceptance: the Your Move! step now accepts the mistake card moving on
  by itself (2.2 s); with High graphics left on by the step before, the slow
  test renderer missed the click. The same failure happened on the code from
  before this change.

## 2026-12-19 · Published (Eddie: "yes, publish")

- Beta link and the claude.ai game page updated with the signature moves.
- Live check found a first-visit bug (there since the beta landing page got its
  own service worker): its worker also covers `play/`, so on the first tap of
  Play the game thought an older copy of itself was running and showed "A new
  version is ready" at once; on an iPhone-sized screen the bar covered the
  Right Leg button. `js/main.js` now only counts the game's own `sw.js` as an
  earlier copy, and `ui.updateReady()` waits for the menus (never over the pad
  mid-game). A real new version still shows the bar (checked locally).
- Android bundle not rebuilt for this: the app never runs the service worker.

## 2026-12-31 · Robo-Monkey, Ghost and Ninja moves (Eddie: "yes, give the robot, ghost and ninja signature moves too")

- Three new entries in `js/species.js` (skins `robot`, `ghost`, `ninja`), each
  with a signature move and a groove in `js/signatures.js`: Reboot (power down,
  boot back up joint by joint, head spins right round), Vanish and Boo (float,
  fade nearly away, pop up close), Shadow Flip (salute, smoke, side flip,
  silent landing, blade-hand slice, bow). Motor cards: `docs/motor-cards.md`.
- New pose channel `fade` (posekit) for the Ghost: applied only to see-through
  skins (`Monkey.applyFade`), so no shader is rebuilt mid-move. The head now
  turns right round on its spring like the hips (`smoothPose`), for the robot.
- New sounds (`js/audio.js`): powerdown, beep, ding, boo, puff. New effects in
  `game.signatureFx`: powerdown, boot, ding, vanish, boo, smoke, chop.
- A signature move now gets one last call at its very end, so a long frame
  never skips its final sound or effect (found on the slow test renderer: the
  robot's "ding" at 85% was skipped).
- Found while checking: the Ninja's first hand sign (index fingers up, hands
  apart) could read as a rude gesture from the back of the hand at phone size;
  it is a fist-in-palm salute with the hands together instead. For the same
  reason the Jazz Cat's finger snaps now flick a loose hand from a fist (no
  single raised finger).
- Checked: unit tests (new: these three skins move their own way; the head's
  whole turns count as none; Reduce motion has no spun head or flip on any hips
  axis), frame strips front and three-quarter, floor and framing measured on
  the real model (the ninja's flip was raised after its head dipped 10 cm into
  the floor upside down), a real-time run with sound (no errors).
- Store "What's new" names the robot and the ghost. Still 1.1.0 build 2.

## 2026-12-31 · Windows installer and Build One assessment (Ed)

- First Windows installer: `Monkey-See-Monkey-Do-Setup-1.1.0.exe`, 98 MB, not signed. The PC edition
  no longer downloads a spell-check dictionary at start-up. Installed and removed in Wine; not yet
  run on a real Windows PC. How to build it: `release/05-desktop/README.md`.
- Build One (neural rendering and compression) saved as a skill and measured: `build-one/`. No game
  code changed. No neural lane beat ordinary methods here; two ordinary ones look worthwhile.
  Waiting for Ed at gate 1 (`build-one/DECISIONS.md`).

## 2026-12-31 · Build One: Soften first and Lighter monkey (Ed: "Build both speed-ups")

- Two settings in Settings > Display, both off by default (`autoSharpness`, `lightMonkey`). Auto's
  step-down decisions moved to `js/autoquality.js`. Nothing neural. Report: `build-one/REPORT.md`.
- `scripts/build_sw.py` now skips `upgrade-shots/` and `build-one/`. Still 1.1.0 build 2. The Android
  bundle was not rebuilt.

# Canopy Crossing: notes for Claude sessions

## Every update goes live for beta testers

The owner has shared the playable web build with beta testers through this
public link, and wants every update to reach them there:

    https://claude.ai/artifact/NHzAQ2w4jCjWjLkoxLSdB3   (artifact slug ac6f0a1e-5e54-4bf4-91c9-f0aaf95bf4ce)

After any change to the game is tested, committed and pushed:

1. `tools/build_web.sh` (web export, packaging, phone-browser tap test; it
   must print `WEB BUILD OK`).
2. Republish to that same artifact (never a new one): read its current
   version, then publish `build/web_artifact/canopy-crossing.html` as
   `index.html` plus whichever of `index-gamedata.wasm`, `index.js`,
   `index.part0/1/2.wasm` changed (compare sha256 with the live files).
   The artifact is shared publicly, so the republish states that it is
   public (shared_live "public", title "Canopy Crossing").
3. Tell the owner the link is updated.

## Checks before a commit

`FAST=1 tools/run_tests.sh` (compile, first-person render, phase audit in
the project and an exported pack) and the 200-level sweep
(`godot --headless --path . res://tools/level_sweep.tscn`). See RUN.md.

## Store launch checklist and bug log

The live launch page is a separate artifact (not the game link):

    https://claude.ai/artifact/W8GbYN7jifz6X6fRE4QSNR   (slug ebdcd6af-9651-4a85-8037-504a82837946)

It stores data in its `db`: `progress/<step id>` ({done, note, by, at}),
`feedback/*` (bug and feedback reports: title, kind, severity, platform,
view, where, steps, status) and `activity/*`.

- At the start of a session, read `feedback` (db_list) for open reports and
  fix what you can; set a report's status to `fixing`, and let the owner set
  `fixed` after checking.
- When Claude finishes a checklist step, write `progress/<id>` with
  `done: true, by: "claude"` and a short note, plus an `activity` entry.
- The steps live in `LAUNCH/checklist.json`. After editing it, run
  `python3 tools/launch_docs.py` and republish `LAUNCH/page/checklist.json`
  (and `builds.json` after new builds) to that artifact. To refresh the
  README snapshot's green checks, export `progress` to
  `LAUNCH/progress.json` ({id: {done}}) first.

## Build, test, release, roll back (since the 2026-11-27 upgrade)

- **Upgrade runs** follow Eddie's *Universal Upgrade + Release Build* prompt:
  read `UPGRADE_LEDGER.md` first (skip what's done), write findings and the
  before/after table to `UPGRADE_REPORT.md`, append the run to the ledger.
- **Tests**: `FAST=1 tools/run_tests.sh` now also runs the performance gate
  (`tools/benchmark.tscn` + `tools/bench_check.py`: draw calls, objects and
  primitives must stay within 5% of `tests/perf_baseline.json`; re-record with
  `--record` only for a deliberate change, and say why in the commit) and a
  secret scan. `VISUAL=1` adds `tools/visual_check.py` (key screens at phone,
  tall-phone and tablet sizes vs `tests/visual/`, captured at Medium via the
  one-launch `--graphics=` switch). Plus the level sweep.
- **Size budget**: `tools/build_web.sh` fails if the game data grows over 5%
  past `tests/size_budget.json`. Folders of pictures that aren't game content
  (`upgrade-shots/`, `tests/visual/`) carry a `.gdignore`, or Godot packs them.
- **Android locally**: the SDK may be installed at `/root/android-sdk` (Google's
  hosts are reachable now). `tools/build_all.sh android` (needs a keystore: the
  `GODOT_ANDROID_KEYSTORE_RELEASE_*` variables; use a throwaway key outside the
  repo) and `tools/check_android.sh BUILDS/android/CanopyCrossing.apk`
  (16 KB pages, target API 36, permissions).
- **Release builds**: GitHub *Actions > Canopy Crossing release builds*. Order:
  web + APK, then the SDKs (`tools/install_sentry.sh` if `SENTRY_DSN`,
  `tools/install_review.sh`, `tools/build_crashlytics.sh` if
  `FIREBASE_ANDROID_CONFIG`), then `.aab`, iOS, desktop, then the Play checks.
  Build number = commit count. Never upload to a store without Eddie's go.
- **Crash reporting**: `autoload/crash_report.gd`; setup in
  `docs/CRASH_REPORTING.md`. Off without the keys (local builds, tests, beta link).
- **Remote switches**: `content/remote_config.json` (published by the beta
  workflow to GitHub Pages); `docs/REMOTE_CONFIG.md`. Switches may only turn
  shipped features off (App Review 2.5.19).
- **Three views**: bird's-eye (2D `WorldView`), from behind (`WorldView3D`
  mode "chase", with your animal built by `scripts/view/player_3d.gd`) and
  first person (mode "fpv"). The eye button, X/V and gamepad Y step through
  them (`GameScreen.views()`; the tutorial keeps to bird and fpv unless runs
  start from behind). Launch
  straight into one with `--play=... --chase` or `--fpv`. Remote switches:
  `first_person` (all 3D) and `chase_view`. The benchmark, perf gate and
  visual check cover all three.
- **Lively view from behind (since 2026-12-21)**: `Player3D.lively` (remote
  switch `lively_chase`): an inverted-hull outline as each material's
  `next_pass` (screen-space width, `_outline()`), rim light on model
  materials (`_define`), a wider contact shadow, landing dust (top-level, left
  where it lands), and springs in `_lively_moves` (squash bounce, nod, waddle
  roll, glances, balance sway; turn overshoot). The chase camera sits closer
  (`CHASE_CLOSE` via `chase_frame()`; the switch off restores `CHASE`) and adds a
  hop bob and a side lean (off with Reduce motion). Medium now has 2x MSAA in 3D
  (`Gfx.msaa_3d`; none on a software renderer, `Gfx.software()`, so tests and GPU-less browsers stay fast); `Models3D.sharpen` sets anisotropic filtering on model
  materials once per model. Tests: phase audit "lively" checks in the chase
  section.
- **Animal steps (since 2026-12-29)**: crossing animals walk by distance, not
  the clock (`Ent.walked()`, `Ent.peak_speed()`; looks only, nothing in
  `RunSim` reads them). 3D: `scripts/view/walk_3d.gd` (`Walk3D`) swaps a model
  creature's materials for a shader that copies the Meshy PBR material and
  moves the legs in the vertex shader; each copy's step is the instance
  uniform `walk` (no extra draw calls). Gaits, strides and each model's hips
  and feet are in `content/walk.json`; `tools/walk_rigs.py` fills the frames
  and fingerprints (`--plots DIR` to see the legs, `--check` in the tests:
  replace a model and you must set its rig again). The giraffe and the simple
  ant use `Walk3D.cycles()`; the bird's-eye painters use
  `HazardPainter._step()/_sweep()` with `"walk"` from `world_view.gd`.
  Contact sheets: `tools/walk_sheet.tscn` (`--2d`, `--monarch`). Remote switch
  `animal_steps`. Tests: phase audit `--only=steps` (foot slip under 5% of
  body length, measured with `Walk3D.deform`, the shader's sums in GDScript).
- **Animal legs, croc swim, angled view (since 2026-12-31)**: looks only,
  nothing in `RunSim` reads them. Your animal: `scripts/view/player_limbs.gd`
  (`PlayerLimbs`, switch `animal_legs`): built figures tag each limb's
  vertices in UV2 (`Scenery3D.Kit.tag`; 1 LF, 2 RF, 3 LH, 4 RH, 5 a snake's
  coils) and both the coat and the outline shader move them
  (`PlayerLimbs.SHADER`, uniforms `limbs`, `limb_pivot`, `limb_pose`): no
  extra draw calls (the mammal's separate Feet mesh is gone). Hop styles per
  animal and kind in `content/walk.json` "player" (`styles`, `animals`,
  `bases`); `Player3D.limb_pose()` adds `PlayerLimbs.grounded()` so no foot
  dips below the ground. Model animals (gorilla, orangutan, lemur, poison
  dart frog, cassowary) step through `Walk3D.setup_gait()` (rigs in
  walk.json "rigs", gaits `vault`, `bound`, `frog_hop`, `run2`; one cycle a
  hop; `Player3D._walk_outline()` so the outline follows). A model built
  turned carries its own `"yaw"` in its rig (the orangutan, 112): the rig
  runs along its body and `Player3D._detailed()` turns the model to match. 2D:
  `AnimalPainter._limb_off()` from anim "limbs" (`player_view.gd`).
  Pictures: `tools/limb_sheet.tscn` (`--only=`, `--yaw=`, `--pitch=`).
  Hazards: research in `docs/research/animal-motion/`; gaits `walk4`
  (lateral), `pace_walk` (giraffe), `gallop` (tiger, rig `fauna_tiger`),
  planted hooves stay level in the shader; `Critters3D.simple_legs()/step_legs()`
  for animals without a model; `HazardPainter.strike_reach()` for strikes.
  `tools/walk_sheet.tscn` takes `--yaw=`/`--pitch=`. Crocodiles:
  `scripts/view/swim.gd` (`Swim`, switch `croc_swim`). Angled trail view:
  GameScreen view `"angled"` = WorldView3D mode "chase" with `angled`
  (`ANGLED` framing; switch `angled_view`; launch with `--angled`). The
  desktop shortcut's brand-new game: the web page turns `#fresh` into
  `--new-game` (`tools/web_artifact/canopy-crossing.html`), `main.gd` calls
  `Save.start_fresh()` (its own file `Save.FRESH`, begun again each time,
  device settings kept, the players' list untouched; switch
  `fresh_shortcut`). Tests: phase audit `--only=legs`, `--only=swim`,
  `--only=angled`, `--only=fresh`.
- **Monarch butterflies (since 2026-12-29)**: `scripts/view/monarch_3d.gd`
  (`Monarch3D`): one mesh and one shared material (wing picture
  `assets/world/monarch_wing.png` from `tools/make_monarch.py`; flapping in
  the vertex shader, a seed per butterfly from the instance uniform or the
  MultiMesh custom data), 1.4x the old size, for the scenery fauna
  (`Scenery3D._fauna_node`, kind "monarch") and the trail critters; 2D:
  `HazardPainter._monarch`. Monarchs only in the American jungles
  (`Monarch3D.american(map)`, by longitude; set per run by `set_map()` in both
  views' `setup`); elsewhere the same wings take the species' colours
  (`Monarch3D.paint()`, instance uniforms `wing_tint`/`wing_edge`). Remote
  switch `monarch_butterflies`. Tests: phase
  audit `--only=monarch`. The elephant model was remade (one head).
- **Easy start (since 2026-12-30)**: `Game.boot()` opens Home always (switch
  `open_home`). No training run first (Eddie's choice): `Game.needs_training()`
  is true only with switch `training_first` (off as shipped); otherwise a new
  player's first run gives the welcome gift and sets `tutorial_done`
  (`GameScreen._settle`). `Game.start_view()` = "chase" (switch
  `start_from_behind`, setting `start_view` "behind"/"last"; "" without
  `Game.has_gpu()`: software renderer or headless, unless `Game.assume_gpu` /
  `--assume-gpu`): GameScreen starts there (not for autoplay, so the benchmark
  and perf gate are unchanged), `dive_view()` lands there, the tutorial allows
  it (its `look_around` step; the canopy tip only in bird's-eye). `NavBar`
  (`scripts/ui/nav_bar.gd`): the bottom bar, `NavBar.attach()` on World,
  Animals, Store, Pass, Settings (switch `bottom_bar_everywhere`). Home is the
  live jungle (`home_screen.gd` `_live()`, switch `live_home`): `LiveJungle`
  is the next level's `WorldView3D` in chase mode, the level clock running,
  the player never moved, the picture ending 420 px above the bottom so your
  animal stands over the Play card; the planet (`Hero`) on Low or without a
  GPU. Its Play passes `{"straight": true}` to `Game.play_journey()` (no dive
  once the jungle's story is seen); after the whole story the run skips the
  jungle's `IntroCard` (`dived` in the run config, switch
  `dive_replaces_intro`). Other layouts: `_friendly()`, `_tidy()`,
  `_path()` (`LevelPath`), by setting `home_layout` (Settings "Home layout
  (preview)", switch `home_layout_picker`) or `--home=`. Tests: phase audit
  `--only=start`.
- **Free look (since 2026-12-31, neural pilot gate 0)**: `WorldView3D`
  `look_begin/look_by/look_nudge/look_end/look_reset`, applied after the usual
  camera in `_apply_look()` (chase: the camera swings around the animal, down
  until it is overhead, up until `LOOK_FLOOR`, then only the gaze lifts; fpv:
  looking down moves the eye over the body and shows `Player3D`). Pitch
  `LOOK_MIN`..`LOOK_MAX` (-85..+85). GameScreen: a finger held still
  `LOOK_HOLD_MS` then dragged (`_look_input()`, `_touch.look`), wheel,
  right-drag, Page Up/Down, right stick; `can_look()` (3D view, run going,
  switch `free_look`, setting `free_look` default on). One-time tip (save flag
  `tip_free_look`, text in onboarding `store_prompts.look_tip`). Pictures:
  `tools/look_sheet.tscn` + `tools/look_sheet.py`. Tests: phase audit
  `--only=look`. The pilot's skill is `.claude/skills/neural-rendering`; its
  reports go in `docs/neural/`.
- **Gold and Diamonds (since 2026-12-31)**: `autoload/economy.gd`. Gold
  (earned: `run_gold()` first clear 20, replay 5, 1 per 10 rows, 250 a day
  for replays/endless/daily then a quarter; weekend and Gold Doubler 2x) and
  Diamonds (packs `diamonds_*`, Play/App Store ids kept as `amber_*` via
  `store_ids`, `legacy_ids` for old saves and receipts). Berries and Amber are
  trail pickups traded at the Trading Post (`trade()`, `trade_all()`,
  `jar()`); `exchange()` is Diamonds for Gold; early unlocks
  `buy_level()`/`buy_jungle()` (`mp.bought`, `Progress.stage_won()` with
  `mp.won`). Rates in `content/store/catalog.json` (`trading`, `exchange`,
  `early_unlock`, `run_gold`, `sandbox_prices`). Save VERSION 2: `Save._to_gold_and_diamonds()`
  converts once and keeps `.v1.json`. `Economy.worn_skin()` shows a skin
  only if owned. Switches `trading_post`, `diamond_exchange`, `early_unlocks`,
  `more_collectibles` (new fruit carries `"since"`; `_pick_item()` still draws
  once, so layouts are identical), `free_diamonds`. Report and rates:
  `docs/ECONOMY.md`. Tests: `--only=economy`.
- **Players (since 2026-12-31)**: local profiles, `autoload/accounts.gd`
  (before Save) and `scripts/platform/account_backend.gd` (the server seam:
  `pull`/`push`/`read_index`/`write_index`). `user://players.json`; player 1
  keeps `canopy_save.json`, others `canopy_save_pN.json`. Device settings and
  money-bought packs (`device_products`, `Store.share_device_products()`) are
  shared; Diamonds and the pass stay with the buyer. UI: `PlayersCard`, the
  chip on Home's top bar, Settings > Players, the start-up picker in
  `main.gd`. Switch `player_accounts`. `docs/ACCOUNTS.md`. Tests:
  `--only=accounts` (the audit points `Accounts.backend` at `test_*` files).
- **Endless Challenge (since 2026-12-31)**: the personal leaderboard
  `scripts/sim/leaderboard.gd` (`Leaderboard`, in each player's
  `Save.data.scores.endless`, filled by `Progress.record_run`), the seam
  `scripts/platform/leaderboard_backend.gd` (local only; no online board
  yet), `BestRunsCard`, `GameScreen._challenge_hud()`, `ResultsCard._challenge()`,
  `WorldMap._challenge()`. Switch `endless_challenge`. `docs/LEADERBOARD.md`.
  Tests: `--only=challenge`.
- **Promo codes (since 2026-12-28)**: the bar above Home's bottom bar
  (`scripts/ui/promo_bar.gd`, both home layouts) redeems codes from
  `content/store/promo_codes.json` (letters and digits only, any case:
  `Content.promo_key`) through `Store.redeem()`, which uses the product grant
  types and notes `promo_<code>` in save flags (not a purchase). `travel`
  gives every playable jungle. `Store.promo_offered()`: remote switch
  `promo_codes` and only with the sandbox backend (beta link, desktop, test
  APK), so Google Play / App Store builds never show it and keep their prices
  (`store_builds` in the file; Apple forbids own unlock codes, guideline
  3.1.1). On the web the field opens a real page text box
  (`scripts/platform/web_text_prompt.gd`, no eval) because phone browsers only
  raise the keyboard for one; the web smoke test types a code on a phone.
  Tests: phase audit `--only=promo`.
- **Level growth (since 2026-12-15)**: `Terrain.lush(row)` (0 on a jungle's
  level 1 .. 1 on level 10; endless +0.2 every 60 rows; daily 0.5) makes each
  level richer: more ground cover and edge plants in both views, fuller canopy
  rows, more critters, and warmer light in 3D. Set per run by
  `Terrain.set_growth()` in both views' `setup`; every cache key that depends
  on it includes it. Remote switch `level_growth`. Tests: phase audit
  `--only=growth`. Keep anything new inside the play columns ankle-high.
- **New opening (since 2026-12-20)**: the friendly home (`home_screen.gd`
  `_friendly()`, remote switch `new_home`; `_classic()` is the old one), the
  real-Earth globe (`assets/world/earth/earth.jpg` + 22 close-ups in `close/`,
  NASA Blue Marble from NASA GIBS, public domain; `earth.gdshader` /
  `EarthView`, and `globe.gdshader` `real_earth` for World, switch
  `real_earth`), free flight (`flight_screen.gd`, `content/flight.json`, switch
  `free_flight`: Mach 6.6 only by a press at full throttle) and the jump-in
  dive (`dive_screen.gd`, switch `jump_in` and setting `jump_in`): Journey
  levels from Home/World/flight start through `Game.play_journey()`, the whole
  story the first time per jungle (save flag `dive_<map>`), two seconds after,
  landing in first person (`Game.dive_view()`). Tests: phase audit
  `--only=opening`. Captures: `--no-nudges` opens home without pop-ups.
- **2D drawing**: painters draw through `Draw.*` helpers; entity views wrap
  their drawing in `Draw.begin_batch`/`end_batch` (one draw call per figure).
  New painter code must use `Draw.*` (and `Draw.set_transform`,
  `Draw.texture_rect`) rather than `ci.draw_*`, or its shapes land under the batch.
- **Google Play (since 2026-12-14)**: the step-by-step Play kit is the repo-root
  folder `CANOPY-CROSSING/` (listing text, graphics, form answers, the 35
  products, testing, signing). Owner's choices: personal account, free, **no
  ads** (`[canopy] ads/enabled=false`), real purchases, audience includes
  children. The "Android AAB" preset carries the custom feature `play`: the
  store uses `scripts/platform/google_play_billing.gd` over the
  GodotGooglePlayBilling 3.3.0 plugin (`addons/`, Play Billing Library 9.1.0;
  without the plugin purchases show "Unavailable", never the sandbox). The
  season pass is a new Play product per season (`expedition_pass.<pass id>`).
  Privacy policy and terms: `content/legal/*.md`, shown in Settings, with
  `<!-- crash -->`/`<!-- nocrash -->` blocks picked by whether a crash service
  is built in; `tools/legal_pages.py` makes the web pages. `tools/check_android.sh`
  checks the .aab for BILLING/INTERNET, no AD_ID, the billing classes and the
  `play` tag (CI uses the runnable `bundletool-all` jar).
- **Store kit**: `store-kit/` (credits, privacy answers, screenshots list,
  accessibility labels, review notes, release plan, where keys live).
- **Roll back**: each upgrade step is its own commit; the 2026-11-27 run
  started from commit 8ea014e (local tag `pre-upgrade-2026-11-27-canopy-crossing`;
  the proxy refused to push tags). Store side: halt the staged rollout, flip a
  remote switch, or ship the previous tag with a higher build number
  (`store-kit/release-plan.md`).

## Canopy Mind crew (agents; Phase 7, first card 2026-12-21)

Agents run on Eddie's computer from `tools/canopy_mind/`, never inside the
game, and see only content files, research, bot runs and made-up saves. Every
new idea lands in quarantine; nothing leaves it until the Critic passes it and
Eddie approves. Shared memory plan: `tools/canopy_mind/sql/001_bridge.sql`
(not applied yet).

- **Moment Maker** (`tools/canopy_mind/agents/moment_maker.md`; Claude Code
  agent `.claude/agents/canopy-moment-maker.md` at the repo root). One job: turn
  each power-up interaction (a real ally chasing a hazard away, a big jump, a
  clutch dodge) into a short, sourced, safe cinematic moment spec. Tools: Read,
  Glob, Grep, Write (only `tools/canopy_mind/quarantine/moments/`), Bash (only
  `check_moment.py` and `tools/capture.sh`), WebSearch, WebFetch. Memory: the
  research report `docs/reports/Canopy Crossing cinematic power ups.md`, approved
  moments in `tools/canopy_mind/moments/`, its eval set. Stop: 25 steps, $0.50 a
  run, the same call 3 times; done when each spec passes
  `python3 tools/canopy_mind/check_moment.py` or is filed with the rule it fails.
  Approvals: Critic (7-line rubric in its card) + Eddie before anything reaches
  `content/`.

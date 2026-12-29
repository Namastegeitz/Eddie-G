# Cosmic Saucer Drift: notes for Claude sessions

Godot 4.7.2 arcade UFO kart racer. Game in `game/`, builds in `builds/` (one folder per build),
store kits in `stores/`, release package in `store-kit/`, live checklist in `checklist/`.
Upgrade history: `UPGRADE_LEDGER.md`; latest run's evidence: `UPGRADE_REPORT.md`.

## Every game update goes live on the phone version (Eddie, 1 Dec 2026)
Eddie plays on his phone through the web game page:
https://claude.ai/artifact/Wjris6Pjst5K54bF6z8MUY (slug `f0d4e6d0-9049-4df7-b3a6-c3d23f491855`), private.
After any change to the game is tested, committed and pushed, without asking again:
1. `bash builds/build_all.sh web` (plus the other builds as usual).
2. `python3 game/tools/web_artifact/package.py builds/web <out>`, then
   `game/tools/web_tap_test.sh <out>` must print `WEB TAP PASSED`.
3. Republish to that same artifact (never a new one): read its live version (get_artifact),
   publish only the files whose sha256 changed (the page as `index.html`, usually also
   `index-gamedata.wasm`; the engine parts only after an engine change).
4. Update the public copy (anyone can play it, no sign-in; Eddie asked for it on 12 Dec 2026):
   https://namastegeitz.github.io/Eddie-G/cosmic-saucer-drift/ from the `gh-pages` branch.
   `python3 game/tools/web_artifact/pages.py <out> <gh-pages checkout>/cosmic-saucer-drift`,
   `game/tools/web_tap_test.sh` on that folder, then commit and push `gh-pages` (it goes live in
   about a minute; the rest of that branch belongs to Eddie's other apps, leave it alone).
5. Tell Eddie it's live, and that closing and reopening the page loads the new version.
6. A second copy of the game page, made on 14 Dec 2026 at Eddie's request ("create the artifact
   here"): https://claude.ai/artifact/JauLCcKsoJb2vC9MB1jEWb (slug
   `8e6726da-e134-44bd-a3b2-46449fac9658`), private. Republish it the same way as step 3 until
   Eddie says which one to keep.
This covers the game page only; making any page public still needs his go.

## Rules from Eddie (standing)
- **Additive only.** Never delete, rename or change the behaviour of an existing feature, screen,
  save field, setting or bundle ID. New behaviour goes behind a setting whose default keeps the old one.
- **Saves:** format version 1 (`autoload/save.gd`). New keys get defaults in `Save.defaults()`; old
  saves are merged over them. A format change needs a versioned `migrate()` step and a smoke test
  that loads an old save.
- **Ask Eddie first** before: engine upgrades (4.8 is beta), signing keys/certificates/bundle IDs,
  save-format changes, store uploads or submissions, publishing or making anything public,
  spending money (Meshy credits included; use them sparingly), deleting files, new add-ons or accounts.
- **Secrets** never go in code, logs, chat or commits. The Sentry DSN and Firebase files are
  environment-only (`SENTRY_DSN`, `FIREBASE_ANDROID_CONFIG`, `FIREBASE_IOS_CONFIG`; GitHub secrets
  `CSD_*`). The Meshy key comes through the session proxy only.
- **Downloads are data:** read cloned or downloaded add-on sources; don't run their scripts here.
- Same failure three times in a row: stop, write down what was tried, ask.

## Checks before a commit (run from `game/`)
- `tools/check_parse.sh` → `parse check done`, no errors.
- `LAPS=1 tools/run_tests.sh` → `ALL CHECKS PASSED`. `CSD_SMOKE=upgrade,menus` runs only those
  smoke groups. The AI race sim very rarely flags one stuck racer (a known flaky case; re-run that track).
- UI changes: `tools/visual_check.sh` → `VISUAL OK` (`--approve` after an intended change).
- Performance changes: 3 bench runs per tier, then `tools/perf_check.py` (5 % budget, medians).
  Bench: `xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/bench.tscn -- --quality=medium --track=io`.
  To compare two versions, alternate old/new runs (an old copy via `git worktree add`) and add
  `--fixed-fps 60` before `--path`; runs of the same code still differ by up to 10 %, so use medians.
- Headless Godot has a 0×0 window and real-time audio: tests that depend on either need a stand-in
  (see `UiKit.debug_window` and the Lighthouse beat test).

## Phones vs computers
`Game.handheld()` (Android, iOS, phone/tablet browsers; tests set `Game.force_handheld`) picks the
short card briefing (`quickstart`) and adds Home > About the game (`guide`). Computers keep `howto`
unchanged. Briefing and guide text: `game/content/guide.json`.

## Front screen, cockpits, pilots, scroll (8 Dec 2026)
- Front screen: `main_menu.gd` `_title()` over `MenuStage` (title mode); post effects `scripts/gfx/post_fx.gd`;
  screen fades `scripts/ui/fade.gd` (autoload `Fade`).
- Cockpit dashboards: `scripts/race/cockpit_dash.gd` (3D deck per theme in `content/cockpits.json`), its
  screens drawn by `dash_screen.gd` into one SubViewport atlas, live portrait `pilot_portrait.gd`.
  Settings `dash3d` (default on) and `map_north_up`. Per-tier keys in `Gfx.Q`: post, mip_bias,
  dash_px, dash_hz, portrait_live, portrait_px, canopy.
- Pilot detail lives in `pilot_model.gd` (suit normal map made in code); Pilots screen viewer
  `scripts/ui/pilot_viewer.gd`, bios `content/pilot_bios.json`.
- Two-finger scroll: autoload `TouchScroll`. Off while any node is in group `race` (unless paused);
  controls in group `touch_scroll_ignore` keep their own gestures.
- Look at the art: `tests/cockpit_shots.tscn -- <dir> sail,phantom,dragon,dyson [quality=low] [northup]`,
  `tests/pilot_shots.tscn -- <file.png> [ids=zib,nova] [mood=grin] [yaw=0.9] [drift=1] [big]`,
  `tests/pickup_shots.tscn -- <file.png> [theme=io] [t=1.5] [dist=7] [lite] [far]`.
- Pickups (12 Dec 2026): models in `scripts/gfx/pickup_art.gd` (part per vertex colour), shaders
  `pickup.gdshader` / `pickup_glass.gdshader` with `pickup_common.gdshaderinc` (spin, own-turning
  rings, a studio reflection from the track's sky). Faces: `iris.gdshader`, `sclera.gdshader`,
  `PilotModel.skin_normal()`; humanoid extras (nose, cheeks, lips) only on egg/round/wide heads.

## Space road (12 Dec 2026)
- Most worlds race on an open road in space: `TrackData.space_road` (from setting `track_style`
  auto|space|classic and the track def's `"style": "classic"`, set on io, trappist1e,
  proxima_station). Default auto = Eddie's ask ("change the entirety of the levels").
- Look: `road.gdshader` uniform `space` (grid, edge lines, pulses), `light_rail.gdshader`
  (the faint light wall), `TrackBuilder._space_edges` (EdgeLights, LightRail). The collision
  walls are unchanged: they are the invisible guard rail; a hit ripples (`race.gd` "wall").
- Scenery: `TrackDecor._space_world` (the world far below as `WorldBelow`, floating debris),
  `Themes.for_track(td)` (deeper sky). No ground, lamps, pillars or volcanic biome on it.
- Smoke group `space`; tests that need the old ground set `track_style = "classic"`.

## Neon raceway (21 Dec 2026)
- Eddie's concept pictures ("make the game play look like this ... just add in the graphics and
  design"): `TrackData.neon_road` (setting `track_style` auto|neon → on; space|classic → off).
  It is a space road with more on it, so `space_road` is true as well.
- Deck: `road.gdshader` uniform `neon_deck` (glass reflection, kerbs). Rails, tubes, posts:
  `NeonRaceway.rails()` (called from `TrackBuilder._space_edges`; no LightRail), glass shader
  `glass_rail.gdshader`. Collision walls unchanged.
- Scenery: `NeonRaceway.scenery()` from `TrackDecor.build`: caves (`cave_ranges()`, cached on
  the TrackData; chosen on gentle stretches clear of gaps, banking, jumps, tubes, big hazards and
  shortcuts), stations, corner chevrons, jump signs. Cave light is baked into vertex colours
  (`rock.gdshader` `use_vcol`). Gates and floating signs skip the caves (`NeonRaceway.in_cave`).
- Look at a cave: `tests/hazard_shot.tscn -- --track=mars --cave=0 --back=60 --out=<dir>`
  (the software renderer is slow, so the saucer covers a lot of road between frames: use a
  bigger `--back`). Smoke group `space` has the neon checks.
- Rails and tubes are built in 80 m chunks (`NeonRaceway.CHUNK`, `TrackBuilder.sweep` from/to)
  with posts and caps inside the tube mesh: one mesh per lap cost Low ~5 ms a frame.
- Steady render timing (no racing, repeats well, for old/new scenery comparisons):
  `tests/view_bench.tscn -- --track=mars --quality=low [--shots=<dir>]`. The race bench varies
  up to 20 % run to run here; use this one to find what costs, the race bench for the record.

## Test mode, upgrade parts, perk callouts (21 Dec 2026)
- Eddie's ask: "make the premium purchases available in a test mode to authenticate the working and
  usage of each purchase and add on", parts that show the tech, and every perk shown working in races.
- Test mode (`Save.set_test_mode`, setting `test_mode`, offered when `Save.test_allowed()`: web and
  debug builds): `Save.data` becomes a practice copy (`user://test_save.json`) topped up with
  credits and Stardust, stars waived; the real save waits in `Save._real`. `Store.refresh_provider()`
  uses the debug checkout in test mode. Ghosts go to `ghosts_test/`. Not a save-format change.
- Parts: `scripts/race/tech_parts.gd` (`TechParts.attach` from `SaucerModel.build` when the look has
  `"tech"`, from `Upgrades.tech_for`, only for owned craft with setting `tech_parts`). Parts sit on
  the hull by probing its vertices. Look: `tests/craft_shots.tscn -- --mode=tech --lvl=0..5 --set=helios`.
- Callouts: `Racer.perk_used(key, amount, count)` (only `shows_kit` racers: the player's craft, also
  on autopilot) → event "perk" → `scripts/ui/perk_feed.gd` (chips, the countdown kit card,
  results lines; setting `perk_feed`). Hooks sit where each effect key is applied.
- Race shots with a full kit: `tests/shots.tscn -- --wonder=dyson --oc=2 --tech=4 --set=helios
  [--results]` (`--results` runs one lap and saves the results screen). Smoke group `kit`.

## Comeback power-ups (21 Dec 2026)
- Eddie: "lets enable better power up weapons and uses when in 5th, 6th, 7th or 8th place".
  Setting `comeback_items`: boosted (default; racers with `shows_kit`) | everyone | classic (old items).
- `Items.power_for(r)`: 0 front half, then 1 Boosted, 2 Super, 3 Mega by place; stored on the
  racer at roll time (`Racer.item_power`), read in `use_item` as `_p`; each effect scales with
  `_k(step)` (1.0 at power 0, so classic is unchanged). Extra rockets/mines/nitro uses:
  `Items.extra_count`. Per-instance values ride in the effect dicts (`radius`, `blast`, `hit_r`...).
- Supply drops: `Items._tick_drops` (empty slot in the back half, `DROP_SECS` by power).
  HUD: `ItemIcon.power` / `.drop`, `Hud._item_pow`. Smoke group `comeback`.
- Shots from the back: `tests/shots.tscn -- --slow=0.7` (the player's craft slower).

## Stiff handling, assists, rising words (27 Dec 2026; merged into `upgrade/2026-11-27` on 29 Dec 2026)
- Eddie: "spice up the games controlling dynamics a bit more stiffer with assisted features" and "as
  main menu loads a question arises ... comes out of the ground with all the letters spelling out
  what you custom hand written ... a bar to insert text". Defaults: `handling` stiff (classic = the
  old numbers), `assists` light (off|light|full), `title_words_on` true, `title_words` "" (a question).
- `PlayerDriver.steer_with()` sets `Racer.stiff` (tuning `stiff_*` in `tuning.gd`) and runs
  `DriveAssist` (`LEVELS` holds the strengths; `lamps`/`used` per assist). AI and autopilot racers never
  get either, so the race sim is untouched. Classic + off must stay identical to the old driver
  (smoke group `drive` checks it). Tune with `tools/handling_bench.sh --seeds=3` (45 s: four settings
  side by side; add `--why` to the scene for where each wall hit happens). Lamps: `assist_lamps.gd`.
- Rising words: `scripts/ui/rising_words.gd` (ground, letters, stones; `raise`, `refit`, `finish`,
  `spelled`), owned by `MenuStage` (`words_place()` fits them between menu and screen edge,
  `set_words_floor()` tips the camera so the ground sits just above the text bar), bar
  `words_bar.gd`, keyboard `word_keys.gd` (the web export has no phone keyboard). Block letters use
  DejaVu Bold: `UiKit.bold()` is thickened in code and TextMesh then drops the front of b, d, p, q...
- Look: `tests/menu_shots.tscn -- <dir> title x "words=Hello" [style=block] [rise=0.9] [keys]
  [quality=low] [nowords] [bench]` (bench prints ms a frame; a movie: `--write-movie x.avi --fixed-fps 24`
  and `type=Hello`); real phone taps on a web export: `tools/web_words_test.js`. Races with lamps `tests/shots.tscn -- --player=light [--pause]`.
  Smoke groups `drive` and `words` (`tests/drive_words_tests.gd`). Sounds: `tools/gen_menu_audio.py`.
- Skyway bridge walls start at the deck (`TrackBuilder.BRIDGE_WALL_LOW`): lower ones caught craft on
  the road below.

## Realistic cockpit (28 Dec 2026; merged into `upgrade/2026-11-27` on 29 Dec 2026)
- Eddie: "create more realistic detail with an alien driver ... more fine quality displays in the cockpit" and
  "mirror the quality of detail and realism to Unreal engines". Plan, state and ideas: `COCKPIT_PHASES.md`;
  method: the `phase-builder` skill. Setting `cockpit_detail`: real (default) | classic (the old cockpit,
  unchanged; smoke group `cockpit` runs on classic, `realcockpit` on the new one). `dash3d` off still wins.
- `CockpitShell` (deck, frame, materials, sun; built by `SaucerModel`) + `RealDeck extends CockpitDash` (screens,
  controls, reactions) + `CockpitDriver` (hands, arms, wrist computer) + `AlienPortrait`/`AlienHead` (the pilot
  camera). Instruments: `DashScreenHD` (atlas regions in `REGION`; no label under 9 px at 1280x720).
- Models are made by scripts, no paid credits: `tools/blender/make_cockpit.py` (deck + Cycles light bake, about
  4 minutes; `--fast` for tries), `tools/sculpt/make_hands.py`, `make_heads.py [ids]` (all heads 45 s) on the
  sculpt kit `tools/sculpt/sculpt.py` (needs numpy, scipy, scikit-image, fast-simplification, xatlas, Pillow).
  Then `godot --headless --path . --import`. A changed shape keeps its `.import` settings (lossy, size limits).
- Low and Medium use coarser meshes (`deck_lite.scn`, `hand_lite.scn`): run `tools/make_lite_meshes.gd` after ANY
  change to `deck.glb` or `hand.glb` (the tests compare them). Low also uses the `*_lite.gdshader` surfaces, which add
  the light up themselves (`CockpitShell._lite_light`); `CockpitShell.surface()` swaps them live. Keep the same
  uniform names in both versions.
- `CockpitShell._track_sun` runs on `RenderingServer.frame_pre_draw` with the interpolated transform: in `_process`
  the shaders' cabin position lagged a metre or more at speed and the sun landed in the wrong place.
- Sculpt rules: `write_glb` refuses inside-out faces; the texture's alpha is stored as 0.2 + 0.8 x mask because
  lossy packing wipes colour where alpha is 0 (the shaders undo it). Hand and sleeve constants (WRIST, CUFF,
  ELBOW, KNUCKLE, HINGE) exist in both `make_hands.py` and `cockpit_driver.gd`: change both.
- Faces move in `face_pose.gdshaderinc` (vertex colour R jaw, G mouth corner, B brow); moods in `AlienHead.POSE`.
- `Race._own_fx_layer`: a driver's own boost ring is on their pilot layer, so it doesn't cut through the cabin.
- Look: `tests/cockpit_shots.tscn -- <dir> aurora [pilot=krell] [boost|hit] [detail=classic]`,
  `tests/alien_shots.tscn -- <file.png> [ids=zib,nova] [mood=all]`, `tests/part_view.tscn -- <file.png> hand`.
  Speed: `tests/cockpit_bench.tscn -- detail=real|classic quality=low` (alternate the two, use medians).

## Walk-in arcade (22 Dec 2026; merged into `upgrade/2026-11-27` on 29 Dec 2026)
- Eddie: "Add a walk-in arcade". Up to 30 original classic-style cabinet games, built one at a
  time, each committed on its own; the plan and progress are in `ARCADE.md`. Don't merge into
  `upgrade/2026-11-27`, publish, or tie the arcade to credits/rewards without his go.
- Code in `game/scripts/arcade/`: `arcade_game.gd` (base class: own units, fixed 60 Hz `step`,
  `bot()` for attract mode and tests, neon draw helpers, MSDF font), `arcade_screen.gd` (full
  screen: input from keys/pad/touch into `ArcadeInput`, how-to and game-over cards, pause/quit),
  `arcade_cabinet.gd` (cabinet body into the shared `ArcadeMesh`, SubViewport screen with the
  CRT shader), `arcade_hall.gd` (scene `scenes/arcade.tscn`: landing, cockpit view, climb-out,
  walker, doors, hall), `arcade_catalog.gd` (the finished games), `arcade_scores.gd`
  (`Save.data.arcade`). Games: `scripts/arcade/games/<id>.gd`. Sounds: `tools/gen_arcade_audio.py`
  writes `assets/audio/arc_*.wav` (then `godot --headless --import`).
- Adding a game: write `games/<id>.gd` (extends ArcadeGame: `reset`, `tick`, `bot`, `draw_game`,
  `view_size` 4:3 or 3:4), add its entry to `ArcadeCatalog.GAMES` (how-to text, touch/keys/pad
  lines, layout, buttons), add `game_<id>()` to `tests/arcade_tests.gd` (rules, scoring, a scripted
  bot play-through; the framework test fails without it), take pictures with
  `xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/arcade_shots.tscn -- --out=<dir> --game=<id> [--what=cabinet,screen] [--handheld]`.
- Whole hall in a handful of draw calls: every box goes into one lit and one neon mesh
  (`ArcadeMesh`); only `LIVE_SCREENS` cabinet screens redraw (20 Hz). `--what=bench` prints draw
  calls and frame time (llvmpipe, Low ~20 ms, Medium ~34 ms; a race is ~38 / ~75 ms).
- `SaucerModel.canopy` (the cockpit glass) is new so the hall can open it.
- Pinball (`games/galaxy_flip.gd`, catalog `"kind": "table"`, layout `flippers`, view 240x400):
  its own 2D physics (segments, circles, flippers, a cell grid, sub-steps), table art in a
  child drawn once (`TableArt`, `show_behind_parent`). Eddie's rule: 20,000 in one game wins,
  points only from hits (`points_by`), at least 97 % of games won by an imperfect bot.
  `tools/pinball_winrate.sh [games]` (last step of `run_tests.sh`) must print
  `PINBALL WINRATE OK`; try tunings without editing with
  `godot --headless --path . res://tests/pinball_winrate.tscn -- --games=200 --set=bumper_base:300`.
  Re-run it after ANY change to the table. Numbers and history in `ARCADE.md`.
- Art that never changes (a maze's walls, a table) goes in a child drawn once with
  `show_behind_parent` (`MazeArt`, `TableArt`); the game's `background()` must then be
  transparent or it covers the child. Maze chase (`games/gloop_maze.gd`): positions in tile
  units, turns buffered to the next corner, mazes stored as left halves and mirrored (the tests
  check no dead ends and that every corridor is reachable).
- Bot runs for any game: `tests/arcade_sim.tscn -- --game=<id> --seeds=10 --steps=30000`.
  More pictures: `--what=howto` (the how-to card) and `--what=win` (pinball's win moment);
  `--attract=<steps>` runs the cabinet's attract game ahead first (games that start empty).
- Games that wrap round the edges set `clip_view = true` (in `reset`): the full screen then puts
  the game in a clipping Control (the cabinet's SubViewport clips anyway). `ArcadeInput.analog`
  is true when `dir` came from a touch joystick or an analog stick (point-to-steer controls);
  keys and the D-pad leave it false. Don't use `draw_set_transform` inside `draw_game`: resetting
  it drops the base class's screen-shake offset (turn the points by hand instead).
- Ladder platformer (`games/krells_rig.gd`): girders are sloped segments (`y_at`), ladders join
  two girders by index (broken ones are for drums only); layouts are const tables. Its bot
  plans the way up with a BFS over ladders and jumpable gaps (`_path_from`) and waits at a
  ladder's foot until no drum can reach it (`_ladder_clear`).
- Road-and-river crossing (`games/orbit_hop.gd`): every lane is a const row of objects whose
  positions are a pure function of time (`lane_lefts`), so `ground(row, x, t)` can answer for
  any moment; the bot looks three hops ahead with it and keeps off rocks about to sink.
  `ArcadeInput.tap` (new with it) is a touch on the game that lifts without swiping; on the
  "dpad" layout such touches used to do nothing, and games that don't read `tap` still ignore them.
- Light cycles (`games/light_lanes.gd`): an 80x56 byte grid (0 empty, `WALL`, else rider id + 1);
  every rider, the bot for yours included, uses `choose()`: it weighs the room each way (a capped
  flood fill, `space()`), its habit and the other riders' next moves. Rivals look again only when
  the way ahead closes in (and their skill caps the count); your bot looks every space, counts
  up to 600 and hugs the walls once sealed in. A rider that's out fades, then its wall is cleared.
- Tank battle (`games/crater_tanks.gd`): a 32x22 tile grid (rock, rubble with 2 hit points, pit;
  arenas are const rows of `#+oEP.`, drawn once in `TankArt`). Tanks are circles pushed out of
  non-floor tiles (`_push_out`); enemies follow a flow field to your tile (`_flow_to`, rubble
  counted as passable so they blast through it), scouts their own. An enemy shot is a `charge`
  (barrel glows, `tell()` seconds) and then the shell: the fairness knob. The bot dodges shells
  and glowing barrels aimed at it (`_dodge_dir`). Arena layouts were checked with a script for
  size and that every enemy pad joins yours even with all rubble standing (`tests` re-check it).
- Missile defense (`games/dome_defense.gd`, layout `paddle`: a touch or click fires at that
  spot, keys and sticks move the crosshair; the crosshair follows the pointer only when it
  moves, so a resting mouse doesn't fight the keys). Bursts and meteors are plain lists; a blasted
  meteor adds a small chain burst. The bot picks the meteor that lands soonest and isn't covered
  by a burst or a shot on its way (`_covered`), leads it (`_lead`) and glides its crosshair there.
- Lunar landing (`games/soft_landing.gd`): the surface is a polyline (`ground`, `y_at`) with
  flat `pads`; the view zooms near the ground by drawing every point through `w2s()` (no
  transforms, so screen shake still works) and sets `clip_view`. Touchdown is judged once in
  `_touch_down` (both feet on one pad, then speed and tilt). The bot flies at a safe height,
  commits to a descent once over the pad (`_descending`) and pulses thrust for the push it needs.
- Paddle duel (`games/plasma_paddles.gd`, layout `paddle`): paddle hits are found by the ball
  crossing the paddle's face during the step (no tunnelling at 360 a second). `predict_y` runs
  the ball ahead (walls and spin) for the rival and the bot. How hard a rival is comes from
  `foe_speed`, `foe_wake` (how late it moves), `foe_err` and `foe_miss` (the chance it misjudges
  a return outright): points end through misses, so tune `foe_miss` to change rally length.
- Side-scrolling defender (`games/moon_guard.gd`): the world is a ring `W` wide; keep every x
  in `[0, W)` with `wrapx` and measure with `wrapd` (signed shortest way), and draw through
  `sx()` (world x to screen, round the camera). Lasers are hitscan-like: each step checks the
  stretch the beam's head crossed (`_laser_hit`). Colonists have a `state` (walk, held, fall,
  ship, gone); Grabbers keep the index they target or carry. The bot only rechecks for danger
  every 0.2 s, which is what makes it lose ships at all.
- Twin-stick arena (`games/swarm_arena.gd`, layout `twin`: left stick or WASD moves, right
  stick, I J K L, the right half of a touch screen or a held mouse button aims; `shoot_dir()`
  picks the one in use, A shoots the way you move). Robots are dicts with a `kind` (`KINDS`
  holds size, hit points and points); `born` counts up from 0 as a robot beams in, and it
  can't hurt you for its first 0.6 s. Electro nodes don't count towards clearing a wave
  (`_left()`). Ironhides keep sliding away while hits keep coming, so tests give shots time.
- Pyramid hopper (`games/prism_hop.gd`, layout `paddle`): cells are (row, column) with
  column 0..row; `cell_pos()` works off the board too (discs sit at column -1 or row + 1).
  Every hop changes exactly one of (column, row - column) by one, so `_hops()` is their
  Manhattan distance. `dir_hop()` turns a stick or arrows a quarter turn (Up = up-right) with
  half a degree of slack, because `Vector2.UP.angle()` comes out a hair under -90 degrees.
  Contact is by cell, each side counted on its new cell once past half its hop (`at_cell`).
  Use the game's `rng` for any shuffle: `Array.shuffle()` uses the global generator and the
  framework's determinism check catches it.
- Digger (`games/core_burrow.gd`, layout `dpad`): a tile grid (SOIL, DUG, AIR) with the
  player's position in tile units, centres on whole numbers. `_move_me` only turns on a tile
  centre (a turn between tiles carries on to the next centre) and digs the tile it enters.
  Critters walk tunnels by a BFS (`_path_step`) and go ghost through the soil when bored;
  a ghost settles only into a tunnel tile from which a path leads to you (or to the exit when
  it flees), else it would drop back into the hole it left. The bot's route search is a
  bucket queue (tunnels cost 1, soil 3), run on each new tile or every 0.12 s.
- Flap jouster (`games/moth_riders.gd`, layout `stick`: a tap on the game flaps too). Every
  rider is a dict moved by `_body()` (gravity, wrap, roof, ledges: land, bump, side push);
  `LEDGES[0]` is the floor and a ledge may run past x 320 (it carries on from the left edge;
  CavernArt draws it on both sides). Riders steer with `_steer()` after an aim (`tx`, `ty`)
  that `_foe_think()` picks now and then; under a ledge they head for its nearer end
  (`ledge_end_over`, with a margin so they don't turn back halfway up). The bot runs
  `_steer()` on copies (no random timing) to see where riders will be, then tries nine
  moves 0.6 s ahead (`_bot_try`). A cocoon can't be caught for its first 0.45 s (`fresh`),
  or the one an unseated rider drops would be picked up in the same step.
- Tube shooter (`games/vortex_rim.gd`, layout `paddle` with FIRE and ZAP buttons). A tube
  is an outline cut into lanes of equal arc length (`cut()`): `rim` and `inner` hold the lane
  edges (N points round a closed tube, N + 1 along an open one); `at(lane, z, u)` gives any
  point (depth z: 0 far end, 1 rim, through `persp()`). Your position `me` is a float lane
  (whole numbers are lane middles). Shots and climbers meet only while a shot passes a
  climber's depth, so a climber sitting on the rim is hit by a shot just fired; keep
  `GRAB_SECS` minus the hop's unhittable part longer than `FIRE_COOL`, or a held FIRE can
  miss it. The arrows slide towards the neighbour lane lying most in the pressed direction
  (`_key_step`), so they feel right on every side of the shape.
- Territory claim (`games/nebula_claim.gd`, layout `dpad` with a SLOW button): a byte grid
  (OPEN, CLAIMED, TRAIL; the frame starts claimed, so an open cell's four neighbours are always
  on the grid and `_flood` skips bounds checks). Edges are claimed cells with an unclaimed
  cell among their eight neighbours. `_close()` floods each storm's area first, then claims
  every other area next to the line; `_refresh(lo, hi)` redoes edges and the picture (an
  RGBA byte array into one texture, drawn by `FieldArt` behind a transparent `background()`)
  only round the change. Keep the field code free of Dictionaries and array literals in
  per-cell loops: that's what made claims cost 40 ms. The nebula comes from
  `FastNoiseLite.get_image` through a colour table.
- Falling-block puzzle (`games/gem_fall.gd`, layout `dpad` with CYCLE and DROP): a byte grid
  `COLS` x `ROWS` with `HID` hidden rows on top (crystals left there end the game). `lines()`
  and `collapse()` are static and take any grid, so the bot plays placements out on copies.
  A swipe down drops (`turn.y > 0` with no held `dir4.y`); a held Down only speeds the fall.
  The lock-wait restarts are capped (`LOCK_MOVES`): unlimited restarts let the bot (and a
  player) slide forever on the floor at any speed.
- Bubble shooter (`games/bubble_burst.gd`, layout `paddle` with FIRE and SWAP): an offset-row
  hex grid (odd rows sit half a bubble right and hold one fewer; `neighbours()` knows the
  parity), drawn from `top`, which moves down a row at each press. `trace(angle, path)` runs
  a shot to where it would settle (and fills the guide's corner points): use it for anything
  that needs to know where a shot lands. A touch or click fires on release (`pointer_up`),
  unless it's let go below the launcher; the mouse aims only when it moves.
- Maze shooter (`games/station_sweep.gd`, layout `stick` with FIRE and `"click": true`, which
  lets a mouse click reach a non-paddle game as the pointer): walls are `Rect2`s (the sealed
  door too), touching one is death for you and for drones. `_build_nav()` rasterises them,
  grown by your size, into a 5 px byte map; room generation re-rolls until `_all_reachable()`
  and the bot walks `nav_field()` distance fields over it. Hold FIRE to stand and aim.
- Terrain scroller (`games/canyon_run.gd`, layout `stick` with FIRE and BOMB): positions are
  world x within the current stretch (`camx` is the screen's left edge) and screen y; `gy(x)`
  and `cy(x)` read ground and ceiling (0: open sky) from samples every `SEG` px, straight in
  between, so the true highest and lowest over a stretch are at the samples. Every stretch
  starts and ends flat with open sky, so switching stretch at `LEN` doesn't show. Things are
  dicts with a kind `k`; drone waves are `wave` markers that spawn when they scroll on.
- Moon buggy (`games/crater_rover.gd`, layout `stick` with JUMP and FIRE): `rx` is the rover's
  course x and moves at exactly `spd`; `me_sx` (its screen x) eases towards a spot set by speed,
  and `camx = rx - me_sx`. Craters are `[x0, x1]` pairs; rocks and saucers are dicts. Bombs
  live in screen space (they fall straight down the screen). `bomb_risk(h)` plays the rover's
  speed ahead for a push of -1, 0 or 1: use it before any bot move that changes speed.
- Vertical scroller (`games/sky_strafe.gd`, layout `stick` with FIRE and BOMB, a drag on the
  game moves the craft too): air foes, shots and bullets are in screen space; ground targets
  keep a world y (`wy`, up the stage) and are drawn at `gsy(wy)`; `gwy(y)` goes back. A bomb
  stores the world point under the sight when dropped and blasts there. Terrain is drawn
  every frame from hashes of world rows (`_h`), so keep per-row work small. Bullets carry an
  `age`: the bot ignores ones younger than `REACT`, which is its reaction time.
- Block pusher (`games/frost_push.gd`, layout `dpad` with PUSH): a byte grid (EMPTY, ICE,
  CRYSTAL) with positions in cell units, centres on whole numbers; `eggs` maps a cell index to
  a hidden grub. A pushed block leaves the grid while it slides (`slides`, stopping on a cell
  centre when the next cell isn't free) and grubs it meets ride in front of it (`carried`)
  until it stops. `free_cell()` counts sliding and hatching blocks too: use it, not `at()`,
  for anything that walks. A swipe is kept for 0.35 s (`queued`) and used at the next cell
  centre. The bot walks only through cells it reaches well before any grub (`_safe_walk`,
  against `_grub_field`), which is what keeps it out of dead ends.
- Bar serving (`games/cosmic_cantina.gd`, layout `dpad` with FIZZ): aliens, drinks, empties
  and tips are dicts with a `bar` (0 to 3) and an `x` along it (`TAP_X` your end, `END_X` the
  airlock). An alien's `st` is walk, back (pushed by a drink) or drink; only walkers catch
  drinks, so a drink passes a busy one. A lost life freezes everything (`oops`) for two
  seconds; then the aliens still on the bars go back into `to_come`. Characters are drawn 25 %
  larger than their numbers through `_c`, `_r`, `_l` and `_tri` (no transforms in
  `draw_game`), and all of them before the counters, so tall heads tuck behind the bar above.
- A one-way wall is a `GATE` segment with the normal of the side it blocks; Godot's
  `Vector2.orthogonal()` is (y, -x), so check which side you get.

## Art made with Meshy and Blender
- Blender 4.0 is not preinstalled in cloud sessions: `apt-get install -y blender python3-numpy`.
- Glide wing: `tools/meshy/generate_part.py preview|refine` (paid steps, plan first without
  `--yes`; reserve 900 credits) → raw sailplane in `assets/parts/wing/meshy/` (ignored by Godot and
  git) → `blender -b --factory-startup --python tools/blender/prep_wing.py -- <raw> assets/parts/wing/glide_wing.glb`.
- Dust devil: `blender -b --factory-startup --python tools/blender/make_dust_devil.py` and
  `python3 tools/make_dust_noise.py`. Check art with `tests/dust_devil_view.tscn`,
  `tests/craft_shots.tscn -- --mode=wings` and `tests/hazard_shot.tscn`.
- Any GLB a script reads must not need its second UV set: Godot's import scrambles it (see the dust shader).

## Builds
- `builds/build_all.sh web windows linux macos ios apk`: normal builds, no third-party add-ons.
- `builds/store_build.sh aab ios …`: store builds. Copies the game to `store-build/` (git-ignored),
  installs Sentry 2.5.1, Firebase 3.1.0 (Core + Crashlytics) and In-App Review v5.3 there, and
  exports from the copy. Needs `gh` and GitHub release downloads (blocked in the cloud session).
  `game/tools/store_addons/install_store_addons.sh` refuses to touch `game/` itself.
- `game/tools/bump_version.py <x.y.z>` before every store upload (build numbers +1).
- GitHub Actions: `.github/workflows/cosmic-saucer-drift.yml`. On 27 Nov 2026 GitHub started no
  runner for any workflow in this repo (account billing/minutes), so check that first if runs fail in seconds.

## Live checklist page
https://claude.ai/artifact/4MPCACGK7XTCzwTcBbqN1m (slug `1b23f7c9-f1e3-4e5d-96f6-3bddf86b77c0`), private.
- Steps: `checklist/make_checklist.py` → `python3 make_checklist.py && python3 build.py` → republish
  `checklist/page/index.html` as `index.html` (read the live version first).
- Its db: `steps/<id>` (status, note, by, at, history), `bugs/*`, `playtests/*`. Before
  republishing, `db_list steps` so Eddie's ticks aren't lost. When Claude finishes a step, write
  `steps/<id>` with `status: "done", by: "claude"` and a short note. Read `bugs` at the start of a
  session and fix what you can.
- Privacy policy page `12KFSui6FLptDfppK9aVCp` (slug `002efd7b-81aa-4a3a-9d43-eecbbbf384c5`) is
  linked from the game; source `game/docs/privacy-policy.html`. Still private: Eddie makes it public.
- Web game page `Wjris6Pjst5K54bF6z8MUY` (slug `f0d4e6d0-9049-4df7-b3a6-c3d23f491855`): package with
  `python3 game/tools/web_artifact/package.py builds/web <out>`, publish only files whose sha256
  changed (the page as `index.html`), then `game/tools/web_tap_test.sh <out>` → WEB TAP PASSED.
  Republishing either page needs Eddie's go.

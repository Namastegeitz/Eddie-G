# PLAN: title screen, pilots, cockpits, mini map, portrait, two-finger scroll, presets

Request from Eddie, 8 Dec 2026. Branch `upgrade/2026-11-27`. Backup before any change: tag
`pre-cockpit-2026-12-08` (local) and branch `backup/pre-cockpit-2026-12-08` on GitHub, both at `f8c6a0e`.

## Step 0: what is there today
- **Engine:** Godot 4.7.2, GDScript, **Compatibility renderer** (OpenGL ES 3 / WebGL 2) on every platform.
  No SSAO/SSR; glow works; custom post effects go through a full-screen canvas shader.
- **Targets: both** phone and PC: Android, iOS, web (phones and desktops), Windows, macOS, Linux.
  `Game.handheld()` tells phones/tablets from computers.
- **Scenes:** `scenes/main.tscn` (menus, `scripts/ui/main_menu.gd`, 1,763 lines, one script builds every
  screen) over `MenuStage` (3D backdrop: Saturn, a glowing pad, the player's saucer). `scenes/race.tscn`
  (`scripts/race/race.gd`) builds the track, racers, HUD and cameras in code.
- **Crafts:** `scripts/race/saucer_model.gd` builds every craft in code (15 shapes); HD craft from Meshy
  (`content/craft_hd.json`). Premium: Solar Sail Yacht `sail`, Pulsar Phantom `phantom`, Quasar
  Dragon `dragon`, Dyson Racer `dyson` (each with a Technical Wonder, `scripts/race/wonder.gd`).
- **Cockpits:** first person (`Settings > Cockpit view`, COCKPIT tab). Every craft uses the HD Aurora's
  Meshy console + a code-built frame (`SaucerModel._build_cockpit`). There are no instruments in 3D:
  the 2D HUD (`scripts/ui/hud.gd`) shows speed, laps, place, energy cells and a mini map on top.
- **Pilots:** 16, built in code (`scripts/gfx/pilot_model.gd`): head shapes, eyes with highlights,
  eyelids that blink, mouths for 6 moods (focus, grin, shock, sad, cheer, dizzy), looks where you
  steer, arms on a yoke, accessories; far LOD drops the face. Pilots screen = a list with portraits
  (`PortraitStudio` renders still portraits), no 3D preview, no bios.
- **Menus scroll** in `ScrollContainer`s (one-finger drag + wheel work); no two-finger gesture, no momentum.
- **Graphics presets:** Low / Medium / High / Ultra + Auto (`scripts/gfx/gfx.gd`): MSAA, render scale,
  shadows, glow, fog, particles, LOD distance, face detail. Auto = device guess; races step down live.

## Approach per item
1. **New front screen** (replaces the "Tap or press any button" title):
   - Layered cosmic backdrop in `MenuStage`: nebula sky, 3 parallax star layers, drifting asteroids,
     planet with an atmosphere glow, rotating hangar pad with rim lights, craft cycling every 8 s.
   - Post: glow (bloom) from the environment, plus a vignette + light film-grain canvas shader.
   - Animated logo (shimmer + scanline sweep shader).
   - Menu: Play, Hangar, Pilots, Settings, Quit. Quit only on computers: Apple forbids it, and a browser can't quit.
   - Glow, sound and scale on hover/press; touch, mouse and controller.
   - Fade transitions between screens and into races.
2. **Pilot detail**
   - `pilot_model.gd`: suit detail (visor, shoulder patches, LED trim, chest emblem, gloves, belt),
     generated normal map for seams and stitching, eyebrows, breathing, hard-drift reaction, victory pose; LOD kept.
   - Pilots screen: rotatable and zoomable 3D preview (drag or two fingers, pinch or wheel), name, bio, stats.
3. **Cockpits** (new `scripts/race/cockpit_dash.gd`): a 3D dashboard per craft, themed for each premium craft.
   - Bezels, needles, levers and switches are real meshes; the displays are emissive screens fed by `SubViewport`s.
   - Instruments: speedometer (needle + digits), drift meter (angle, combo multiplier, score chain),
     boost/thrust gauge, energy cell bar, shield and hull bars, artificial horizon, lap timer, laps,
     place, best lap, warning lights (low energy, hull, overheat) with an alert tone.
   - Controls: stick/yoke and throttle that move with input, switches, backlit buttons, gloved hands on them.
   - Comms panel messages; canopy glass with a reflection, dust and scratches.
   - Feel: camera shake scaled to speed and drift, lean into turns, lights flare on boost, screens flicker on hits.
   - Other craft keep today's cockpit with a standard dash added.
4. **Mini map** on a dash screen: radar with the player at centre, rivals, next checkpoint, drift
   zones, boost pads, hazards. Heading-up by default (setting: north-up), zooms out at speed, themed per craft.
5. **Pilot portrait** on a dash screen: live render of the chosen pilot's head (own camera into a
   `SubViewport`), blinking; grin on big drift combos, grimace on hits, focused on the final lap;
   hologram scanlines. Static portrait on Low.
6. **Two-finger scroll** (new autoload `autoload/touch_scroll.gd`):
   - Two-finger touch drag, trackpad pan (`InputEventPanGesture`), mouse wheel and the right stick scroll
     the `ScrollContainer` under the gesture, with momentum, soft bounce and a thin scroll bar that fades.
   - A second finger cancels the first finger's pending button press.
   - Off while driving; on in the pause menu.
7. **Presets:** keep the tiers and Auto; add per-tier post effects (vignette/grain), texture size (mip
   bias), dash screen resolution, live vs still portrait. Measure FPS before/after (bench, chase + cockpit).

## Files I'll touch (existing, edited; nothing deleted or renamed)
`scripts/ui/main_menu.gd`, `scripts/ui/menu_stage.gd`, `scripts/ui/ui_kit.gd`, `scripts/ui/hud.gd`,
`scripts/race/saucer_model.gd`, `scripts/race/race.gd`, `scripts/race/race_camera.gd`,
`scripts/race/racer.gd` (drift combo/hull stats, display only), `scripts/gfx/pilot_model.gd`, `scripts/gfx/gfx.gd`,
`scripts/gfx/shader_warmup.gd`, `autoload/save.gd` (new settings with defaults), `autoload/game.gd`,
`project.godot` (autoload), `tests/smoke.gd`, `tests/bench.gd`, `tests/menu_shots.gd`,
`tools/visual_check.sh` + `tests/visual_baseline/`, `CHANGELOG.md`, `CLAUDE.md`.

## New files
`autoload/touch_scroll.gd`, `scripts/ui/fade.gd`, `scripts/gfx/post_fx.gd`, `shaders/post_fx.gdshader`,
`shaders/logo_shimmer.gdshader`, `shaders/canopy_glass.gdshader`, `shaders/hologram.gdshader`,
`scripts/race/cockpit_dash.gd`, `scripts/race/dash_screen.gd`, `scripts/race/pilot_portrait.gd`,
`scripts/ui/pilot_viewer.gd`, `content/cockpits.json`, `content/pilot_bios.json`,
`tools/make_suit_normals.py` → `assets/pilots/*.png`, `tests/cockpit_shots.gd/.tscn`.

## Progress
- [x] 0. Backup (tag + branch at `f8c6a0e`), baseline FPS (`before_*` bench runs)
- [x] 6. Two-finger scroll (`autoload/touch_scroll.gd`)
- [x] 1. Front screen (title menu, logo shimmer, post effects, fades)
- [x] 3/4/5. Cockpits, mini map, portrait (`cockpit_dash.gd`, `dash_screen.gd`, `pilot_portrait.gd`)
- [x] 2. Pilot detail + Pilots screen (`pilot_model.gd`, `pilot_viewer.gd`, `pilot_bios.json`)
- [x] 7. Presets + FPS after (new per-tier keys in `Gfx.Q`; first-launch auto-pick unchanged)
- [x] Tests, builds, live on the phone version, summary + Meshy prompts

## Changes from the plan
- No separate `shaders/hologram.gdshader`: the portrait's hologram look is a mode of `dash_screen.gdshader`.
- No `tools/make_suit_normals.py` / `assets/pilots/*.png`: the suit seam/stitch normal map is made in code
  at start-up (`PilotModel.suit_normal()`, 128 px, cached) and applied triplanar, so there are no files to ship.
- `scripts/ui/ui_kit.gd` didn't need changes; `scripts/race/pilot_portrait.gd` and
  `scripts/gfx/shader_warmup.gd` did (portrait copies the drift lean; warm-up covers the new shaders).
- Extra test tools: `tests/cockpit_shots.tscn` (cockpit screenshots per craft) and
  `tests/pilot_shots.tscn` (pilot contact sheet: mood, angle, drift lean).

## FPS before / after (8 Dec 2026)
Bench: `tests/bench.tscn -- --quality=X --track=io --frames=600 --craft=dragon [--cockpit]`, software
renderer (llvmpipe) in the cloud container, old and new runs alternated. Only the change between
columns means anything; real-device FPS still needs a check on a PC and a phone.

| Tier, view | Before (`f8c6a0e`) | After | Change |
|---|---|---|---|
| High, chase | 223.6 ms (4.5 FPS) | 196.9 ms (5.1 FPS) | 12 % faster |
| High, cockpit | 230.4 ms (4.3 FPS) | 202.6 ms (4.9 FPS) | 12 % faster |
| Medium, chase | 60.0 ms (16.7 FPS) | 62.4 ms (16.0 FPS) | 4 % slower (noise is about 8 %) |
| Medium, cockpit | 63.4 ms (15.8 FPS) | 61.8 ms (16.2 FPS) | 2.5 % faster |
| Low, chase | 38.1 ms (26.3 FPS) | 38.0 ms (26.3 FPS) | same |
| Low, cockpit | 36.7 ms (27.3 FPS) | 37.6 ms (26.6 FPS) | 2.6 % slower (noise) |

Video memory: High 75 → 62 MB, Medium 58 → 38 MB, Low 55 → 37 MB.
`tools/perf_check.py` (Medium, 3 runs): frame time and video memory pass; node count (+10 %, the new
pilot detail) and static memory (+14 %, the new screens' scripts) go over the 5 % budget.
`tests/perf_baseline.json` is left as it was until Eddie says to accept the new numbers.

## Meshy assets wanted (none generated yet; no credits spent)
Everything above works with geometry built in code. These would replace parts of it with sculpted
models. About 30 credits each (preview + texture), so roughly 210 of the 975 for all seven. Each
prompt is for Meshy text-to-3D, with the same text as the texture prompt.
1. Solar Sail Yacht console: "Stylized sci-fi spaceship cockpit dashboard console, curved wraparound
   panel, cream white and polished gold, slim gold ribs like sail battens, two small round tension
   gauge dials on the sides, three recessed empty rectangular screen bays, a centre slot for a control
   yoke, elegant yacht styling, game asset, no text, no logos, no pilot, no seat"
2. Pulsar Phantom console: "Stylized stealth spaceship cockpit dashboard console, curved wraparound
   panel, matte black faceted angular plates like a stealth jet, thin glowing blue seam lines between
   the facets, three recessed empty rectangular screen bays, a centre slot for a control yoke, low
   profile, game asset, no text, no logos, no pilot, no seat"
3. Quasar Dragon console: "Stylized dragon-themed spaceship cockpit dashboard console, curved
   wraparound panel covered in overlapping red and orange dragon scale armour plates, two curved
   horn-shaped braces at the sides, glowing ember orange trim, three recessed empty rectangular screen
   bays, a centre slot for a control yoke, game asset, no text, no logos, no pilot, no seat"
4. Dyson Racer console: "Stylized industrial spaceship cockpit dashboard console, curved wraparound
   panel, worn brushed steel with hexagonal plating, orange hazard stripes, rivets and bolts, small
   orange solar collector panels along the top edge, three recessed empty rectangular screen bays, a
   centre slot for a control yoke, game asset, no text, no logos, no pilot, no seat"
5. Flight yoke: "Stylized spaceship flight control yoke, two-handed U-shaped handle on a short
   column, rubber grips, small backlit buttons and a thumb switch on each grip, brushed metal and dark
   grey, game asset, no text, no logos"
6. Hangar pad: "Stylized circular sci-fi hangar landing pad, flat round platform with a ring of rim
   lights around the edge, concentric panel lines, small vents and bolts, brushed metal with dark grey
   insets, game asset, nothing on top, no text, no logos"
7. Asteroid (one model, reused at different sizes and turns): "Single space asteroid, irregular lumpy
   rock, cratered grey-brown stone with darker cracks and small bright mineral flecks, stylized game
   asset"
Each would go through Blender like the glide wing (centre, scale, decimate for phones) before use.

## Pickups and faces in full 3D (12 Dec 2026)
Request from Eddie: "upgrade ... the boxes and power stars ya have to collect ... a genuinely
articulated masterpiece of design. Also in the characters facial features". Backup tag before any
change: `pre-pickups-2026-12-12` (`37691ac`).
- Models built in code (`scripts/gfx/pickup_art.gd`): crate 1,388 triangles, pod 1,208, Star Shard
  680. Low uses slightly lighter crates and pods (1,132 / 1,088).
- First version drew every pod and crate on the track at full detail: Medium 6.5 % slower.
  Fix: one light batch for the whole track (crate 96 triangles, pod 72; the old ones were 76 and
  48), plus a detailed batch per row or line of pickups, shown only while a race camera (either one
  in split screen) is within the tier's detail distance (`Gfx.Q.lod`: 40 / 55 / 80 / 120 m).
  A first try with every row as its own batch near and far cost a draw call per row and was no
  faster.

### Speed, old (`37691ac`) vs new
Bench `tests/bench.tscn -- --quality=X --track=io --frames=600`, `--fixed-fps 60`, software
renderer, old and new alternated, 3 runs each. Runs of the same code still differ by up to 10 %
(the AI race goes differently each time), so only medians are compared.

| Tier | Old | New | Change |
|---|---|---|---|
| Medium | 71.3 ms | 71.2 ms | same |
| Low | 41.2 ms | 40.5 ms | 1.7 % faster |
| High | 246.6 ms | 252.1 ms | 2.2 % slower |

`tools/perf_check.py` (Medium): frame time 0.9 % from the baseline (OK). Node count and static
memory were already over the old baseline before this change (see 8 Dec) and still are; this change
has fewer nodes (1,144 vs 1,167) and adds under 1 MB.
`run_tests.sh` runs the smoke test headless, where MultiMesh data can't be read back (it comes back
as the identity), so the smoke check of the far batch reads it back only under a real renderer.

## Space road (12 Dec 2026)
Request from Eddie: "lets instead of having a racetrack, make it more of a open road with tron like
lighting for the sides and an invisible guard rail as if it was there ... make the track like flying
through space. not an actual race track. some levels we can have it but lets change the entirety of
the levels with this new ferature".
- Setting `track_style` (Settings > Track style): auto (default: space road, classic on Io,
  TRAPPIST-1e and Proxima Station), space (everywhere), classic (every world as before).
  Eddie asked for all levels to change, so the new look is the default; "Classic race tracks"
  brings back the old one exactly. No save-format change (a new settings key with a default).
- The road: same paths, widths, ramps, tubes and collision. Barrier and neon wall-top meshes are
  not built; the deck turns dark with a light grid and light lines at its edges (`road.gdshader`
  `space`), glowing strips run along its sides, and a faint additive light wall (1.7 m,
  `light_rail.gdshader`) stands where a rail is. The collision walls are the invisible rail; a hit
  sends a ripple and a flash across it at the contact point.
- The world: no ground plane, lamps, road pillars, skyway pillars or volcanic biome. The world's
  own planet hangs far below (radius 3 km, its top at least 700 m under the road), floating rocks
  and crystals in its colours, a darker sky with more nebula and stars, thinner fog.
- Worlds that were already in space (Ceres, Saturn's Rings, Alpha Centauri, HD 189733 b) keep
  their own sky and scenery; they only get the new road.

### Speed, old (`cf7b788`) vs new, Mars (a space road now)
Bench `tests/bench.tscn -- --quality=X --track=mars --frames=600`, `--fixed-fps 60`, software
renderer, old and new alternated, 3 runs each, medians.

| Tier | Old | New | Change |
|---|---|---|---|
| Low | 36.4 ms | 37.3 ms | 2.5 % slower |
| Medium | 73.1 ms | 75.5 ms | 3.3 % slower |
| High | 236.3 ms | 200.2 ms | 15 % faster (no ground haze or ground plane) |

More triangles on screen (floating rocks all round the road instead of the canyon walls), all in a
few batches. Io (still classic) old vs new, `--quality=medium`, no fixed fps: 92.9 vs 90.3 ms,
the same. `tools/perf_check.py` on Io fails the frame-time budget for old and new alike today
(92 ms vs a 70.5 ms baseline): this machine is slower than when the baseline was taken.

## Neon raceway (21 Dec 2026)
Request from Eddie, with two concept pictures (a hollow-asteroid tunnel with a neon sign, and a
crystal cave): "Lets make the game play look like this, ignore the asteroid game just add in the
graphics and design". Only the look was copied: no other game's name or logo; each cave's sign
shows the world's own name.
- Setting `track_style` gains `neon`; `auto` (default) now gives the neon raceway wherever it gave
  the space road (Io, TRAPPIST-1e and Proxima Station stay classic). `space` keeps the 12 Dec open
  road everywhere, `classic` the old tracks. No save-format change.
- Deck (`road.gdshader` `neon_deck`): blue glass over the surface, the nebula reflected from the
  view direction (fbm on High, two octaves on Medium, crossed waves on Low), sheen streaks,
  chequered kerbs, bright edge lines with pulses. The surface's own fine detail is skipped under
  the glass.
- Rails (`NeonRaceway.rails`): glass panes (`glass_rail.gdshader`), neon tubes on top in orange,
  the world's neon and violet by 30 m stretch, posts with lit caps every 10 m. Built in 80 m
  chunks so off-screen ones are culled. The collision walls are unchanged.
- Scenery (`NeonRaceway.scenery`): asteroid caves on the straightest free stretch (13 of 14
  worlds; two on tracks over 2.2 km; none on TRAPPIST-1b, too twisty), with a neon sign, arrows
  and flags at the way in, baked floodlight and crystal light inside, crystals, rock spikes,
  gantries with floodlights; two spectator stations near the start; chevrons on sharp corners;
  "JUMP AHEAD" boards before jumps. Gates and floating signs leave the caves clear.

### Speed, old (`5d0aa38`) vs new, Mars
Race bench `tests/bench.tscn -- --quality=X --track=mars --frames=600`, `--fixed-fps 60`,
software renderer, old and new alternated, 3 runs each, medians.

| Tier | Old | New | Change |
|---|---|---|---|
| Low | 40.3 ms | 43.4 ms | 7.6 % slower |
| Medium | 76.3 ms | 77.6 ms | 1.7 % slower |
| High | 169.9 ms | 167.4 ms | 1.4 % faster |

Low is over the 5 % budget. The first version was 13-23 % slower on Low and 20 % on Medium; the
steady bench (`tests/view_bench.tscn`) found the cost in the rail meshes (one mesh per lap: ~5 ms
on Low), the deck's hidden surface detail, and the cave interior. Fixed by chunking, posts inside
the tube mesh, skipping hidden detail, Medium/Low reflection maths, light shafts and cave strata
on High only, and draw distances for stations and glass. What is left on Low is spread over the
glass panes, tubes and deck (each about 1 ms on this software renderer, which is far harder on
thin triangles than a phone GPU). Built after the bench: Low also halves the crowd, like other
Low scenery. Memory: +10 MB static, +11 MB video. Phones and browsers also drop the render
resolution on their own when frames run long, and Settings > Track style > "Open space road
everywhere" is the lighter look.


## Test mode, upgrade parts, perk callouts (21 Dec 2026)
Request from Eddie, with a Hangar screenshot of the Dyson Racer: "lets finish the builds within the
upgrades and purchasable addons with updates to the tech itself with visual usage. make the premium
purchases available in a test mode to authenticate the working and usage of each purchase and add
on. but create with increased usage to each area of game and gameplay from a user. rendering every
aspect of its capabilities inside each new match and game".
- Test mode: a practice save (own file), plenty of credits and Stardust, star locks open, the
  debug checkout for the store's items, "own everything" and "start again". The real save is kept
  in memory untouched and written back when test mode goes off. Web and debug builds only.
- Upgrade parts: each of the 4 Hangar stats adds visible hardware per level (5 levels), plus
  parts for efficiency cells, overclock radiators, the three mod slots, a full set and the Wonder
  tier. Parts glow and flash with use (boosters on boost, cells with the core, intakes in
  slipstream, fans with speed).
- In each race: the kit card at the start, a callout chip whenever a perk or upgrade acts (about
  25 hooks: drift charge, boost time, pods, shield, drain, regen, slipstream, bumps, traction, top
  speed past stock...), and the results screen's "Your kit this race".
- Settings `test_mode` (off), `tech_parts` (on), `perk_feed` (on); all new keys have defaults, no
  save-format change.


### Speed, old (`c6ea337`) vs new, Mars
Race bench `tests/bench.tscn -- --quality=X --track=mars --frames=600`, `--fixed-fps 60`, software
renderer, alternated, 3 runs each, medians. New bench options: `--tech=0..5` (every upgrade at that
level plus the Helios mods fitted) and `--noparts` (Settings > Upgrade parts off).

| Case | Old | New | Change |
|---|---|---|---|
| Low, stock craft (a new player) | 45.2 ms | 45.0 ms | same |
| Medium, `--tech=5` (old has no parts) | 87.3 ms | 86.4 ms | same (noise) |
| Low, `--tech=5`, parts off vs on | 39.7 ms | 41.1 ms | 3.6 % slower |

The callouts and kit card cost nothing measurable. The parts on a fully upgraded craft cost about
1.4 ms on Low (inside the 5 % budget); only the player's craft carries them, and Settings >
"Upgrade parts on craft" turns them off.


## Comeback power-ups in 5th-8th (21 Dec 2026)
Request from Eddie, with a screenshot of his race in 7th with an empty item slot: "lets enable
better power up weapons and uses when in 5th, 6th, 7th or 8th place".
- Power by place at the moment the item is rolled (8 racers): 5th Boosted, 6th Super, 7th-8th
  Mega (back half of any field size). Stronger effects per item; two or three rockets and mines;
  extra nitro uses; Mega comets also hit second place; 5th rolls from the Chasers lineup.
- Supply drops for an empty slot in the back half (9/7/5 s).
- HUD: slot border and stars in the power colour, a line on what it adds, toasts; a burst on use.
- Setting `comeback_items`: boosted (players, default, Eddie's ask), everyone (AI too), classic.
  No save-format change. Effects at power 0 are exactly the old ones (multipliers of 1.0).
- Checks: smoke 1496 passed (new group `comeback`, 30 checks), sim all OK, VISUAL OK (How to Play
  baseline approved: one new paragraph). Effect pools: rocket and air reticle 6 → 8, comet and
  ground reticle 2 → 3 (a Mega rocket fires three, a Mega comet drops two).
- Speed, race bench Mars, `--fixed-fps 60`, software renderer, old/new alternated, medians of 3:
  Low 38.4 ms old vs 38.2 ms new; Medium 80.8 ms old vs 72.4 ms new (run noise; no added cost).

- Go-live (21 Dec 2026, build 9692e48): public copy updated (gh-pages 8dd7874). The two private
  game pages were NOT updated: at 16:33 UTC something other than this session put a different
  build on both ("Build 2026-12-21 - bf2a4d0", game data 9,404,384 bytes, sha256 e054d95a...);
  bf2a4d0 is not in the GitHub repo. Held until Eddie says whether to replace it.

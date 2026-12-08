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
- [ ] 7. Presets + FPS after
- [ ] Tests, builds, live on the phone version, summary + Meshy prompts

## Changes from the plan
- No separate `shaders/hologram.gdshader`: the portrait's hologram look is a mode of `dash_screen.gdshader`.
- No `tools/make_suit_normals.py` / `assets/pilots/*.png`: the suit seam/stitch normal map is made in code
  at start-up (`PilotModel.suit_normal()`, 128 px, cached) and applied triplanar, so there are no files to ship.
- `scripts/ui/ui_kit.gd` didn't need changes; `scripts/race/pilot_portrait.gd` and
  `scripts/gfx/shader_warmup.gd` did (portrait copies the drift lean; warm-up covers the new shaders).
- Extra test tools: `tests/cockpit_shots.tscn` (cockpit screenshots per craft) and
  `tests/pilot_shots.tscn` (pilot contact sheet: mood, angle, drift lean).

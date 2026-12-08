# Running Cosmic Saucer Drift

Godot **4.7.2** (standard build, not .NET). Everything below runs from this
folder (`COSMIC-SAUCER-DRIFT/game`).

## 1. Play it

- **Android phone:** download `COSMIC-SAUCER-DRIFT/builds/android-apk-debug/cosmicsaucerdrift-debug.apk` from
  GitHub on the phone, open it, and allow installs from that source. It's a
  debug build signed with a debug key: fine for testing, not for the store.
- **Browser:** the web build in `build/web` (or the packaged
  `build/web_artifact`) runs from any static web server:
  `python3 -m http.server -d build/web 8000`, then open
  <http://localhost:8000>.
- **Editor:** download Godot 4.7.2 from <https://godotengine.org/download>,
  *Import* `COSMIC-SAUCER-DRIFT/game/project.godot`, press **F5**.

## 2. Controls

| Action | Keyboard | Mouse (flight stick) | Gamepad | Touch |
|---|---|---|---|---|
| Steer | A / D or arrows | Slide left / right (the stick stays where you leave it) | Left stick / d-pad | Joystick: thumb down anywhere in the lower left and slide (Settings: ◀ ▶ buttons or tilt) |
| Gas | W / Up | Push forward (full power); middle band = cruise | RT or A | Drives itself at cruise speed; push the stick up or hold the GAS pedal for full power (Settings: Auto-drive off = hold GAS to go) |
| Brake / reverse | S / Down | Pull back | LT or B | Pull the stick down or hold the BRAKE pedal. Braking while steering turns tighter; hold it at a stop to reverse |
| Drift (in the air: trick) | Space | Left button | RB | DRIFT (shows TRICK in the air) |
| Glide (unfold energy wings while airborne) | Shift (hold) | Shift (hold) | D-pad up or L3 | automatic |
| Use item | E, Ctrl or F | Right button | X or LB | ITEM |
| Look back | Q or C | Middle button | Y | - |
| Technical Wonder (premium craft) | R (P2: `;` or keypad 1) | - | Right stick click or D-pad down | WONDER (only on craft with a Wonder) |

With a keyboard or mouse a small on-screen joystick (bottom left) shows what
you're pressing, with key chips bottom right (Settings: Key hints). The mouse
stick wakes on its first movement in a race; clicking captures the pointer so
it never hits the screen edge, Esc (pause) frees it. Settings: Mouse controls.
| Cockpit view on/off (first person) | V (P2: M) | Back / Select | COCKPIT tab on the left edge |
| Pause | Esc or P | Start | II (top right), Android back |

Rocket start: hold GAS right as the countdown hits GO (too early stalls on
keys or a pad; on touch it just misses the boost). Auto-drive never counts as
holding GAS on the grid.

**2 players** (split screen, top and bottom): P1 = WASD, Space drift, E item,
Q look back. P2 = arrows, `/` or Right Ctrl drift, `.` or Enter item, `,` look
back. With two gamepads each player gets one; with one gamepad it goes to P2.

## 3. How a race works

- **Drift** with DRIFT + steer. Sparks: blue (34%), orange (67%), purple
  (100%). Let go to boost: 0.55 s / 0.95 s / 1.5 s.
- **Rocket start:** press gas in the last half second before GO. Holding it
  from "3" stalls the engine for a moment.
- **Energy:** the core drains about 1.45/s at full throttle (less with a
  higher Energy Efficiency stat or Gloop). Pods +14, tricks +8, near misses +4,
  slipstream +4. Empty = Emergency Hover (55% top speed) until a pod.
- **Tricks:** press DRIFT while airborne (ramps, geysers, moss hops). Landing
  a finished trick gives a 0.9 s boost and energy; landing mid-spin wobbles.
- **Falling off** a gap or edge brings a rescue beam that puts you back
  (past any gap ahead) after about a second.
- **Shortcuts:** each track has one. TRAPPIST-1e's is a sky bridge: line up
  with the geyser on the straight before the big right-hander.

Unlocks: tracks open with their cup (star systems: Solar System from the
start, then TRAPPIST-1 at 8 stars, Alpha Centauri at 16, Exoplanet Extremes
at 24, the Galactic Grand Prix at 36); Reverse and Mirror open when you win
the Normal track; craft need stars + Race Credits (premium craft 12,000-22,000
credits); boss pilots need stars, then a 1-on-1 win.

Power-ups (20) depend on your place (five lineups: Leader, Front pack,
Midfield, Chasers, Last place). Nitro Rocket comes with 1-3 uses; a held Ion
Shield blocks one hit; the Pulse Laser fires straight ahead, so aim it (it
also clears mines and gravity wells). Leaders get defensive tools (Decoy
Drone, Frost Trail, Gravity Well); the back of the pack gets comeback tools
(Warp Jump, Comet Strike, Energy Leech, Overcharge).

## 4. Tests

```
tools/run_tests.sh
```

runs: parse check of every script, the **smoke test** (`tests/smoke.tscn`:
data integrity for all 42 track layouts, facts, lineups, craft and store
products, the power-ups in a live race (laser, EMP, held shield, nitro uses,
homing rocket, warp jump, decoy drone, energy leech, gravity well, frost
trail, overcharge, solar flare, chain lightning, plasma wall, stasis field,
phase cloak, repulsor pulse), premium perks, the store layer with the debug provider, the
Stardust-to-Race-Credits save migration, the v3 graphics (all four quality
tiers, the mesh toolkit, all 14 craft built and animated at every tier, every
pilot's eyes, lids, mouths and moods, pooled effects, per-race quality
switching, camera landing dip, AI catch-up bands), save round trip, unlock rules, every
challenge and daily goal, the ads layer with the debug provider, achievements,
full races in every mode including a 4-race cup, time trial ghost, boss,
daily, 2-player split-screen, mirror, pause, and every menu screen), and the
**race simulator** (`tests/sim.tscn`: 8 AI saucers race every track in all
three variants (42 layouts); fails if anyone doesn't finish or gets stuck).

Other tools:

```
# AI races with logic timing per subsystem
godot --headless --path . res://tests/sim.tscn --fixed-fps 60 -- --laps=3 --variants=0,1,2 --prof
# Screenshots (needs a display; on a server use xvfb-run)
xvfb-run -a godot --path . res://tests/shots.tscn --rendering-driver opengl3 -- --frames=600 --out=docs/screenshots
xvfb-run -a godot --path . res://tests/menu_shots.tscn --rendering-driver opengl3 -- docs/screenshots [garage,pilots,settings]
# Every craft (3/4 view) and every pilot's face in four moods; --quality=low|medium|high|ultra
xvfb-run -a godot --path . res://tests/craft_shots.tscn --rendering-driver opengl3 -- --out=docs/screenshots/craft --mode=all
# Load-time probe: ms per build stage (track data, road, scenery, racers,
# systems, views) on several tracks, plus the menu build; CPU only.
godot --headless --path . res://tests/loadtime.tscn -- --quality=high --tracks=io,saturn_rings
# Glide off a skyway ramp (chase + look back; needs a display)
xvfb-run -a godot --path . res://tests/glide_shot.tscn --rendering-driver opengl3 -- --out=/tmp/glide --track=io
# Sim debug hooks: CSD_FALLDBG=1 prints every rescue with where the racer last
# stood; CSD_ONLY=<item id> makes every crate give that power-up.
# Loading screen + first race frame of a normal start (needs a display)
xvfb-run -a godot --path . res://tests/loading_shot.tscn --rendering-driver opengl3 -- --out=/tmp/loading
# Performance probe: CPU time per frame, worst frame, game-logic profile,
# draw calls and triangles per frame at a tier (software GPU: compare runs,
# don't read as phone frame times)
xvfb-run -a godot --path . res://tests/bench.tscn --rendering-driver opengl3 -- --quality=medium --track=io --frames=400
# Every power-up fired in a live race (slows game time for the shot)
xvfb-run -a godot --path . res://tests/item_shots.tscn --rendering-driver opengl3 -- --out=/tmp/items [--only=laser,rocket]
# Portrait (phone held upright) shots, with the touch controls shown; the
# window flag is what actually sets the size under xvfb
xvfb-run -a godot --path . --resolution 720x1280 res://tests/shots.tscn --rendering-driver opengl3 -- --tracks=mars --frames=330 --portrait --touch [--cockpit]
xvfb-run -a godot --path . --resolution 720x1280 res://tests/menu_shots.tscn --rendering-driver opengl3 -- /tmp/shots quick,title portrait
# Race shots at a given graphics tier
xvfb-run -a godot --path . res://tests/shots.tscn --rendering-driver opengl3 -- --tracks=mars --frames=300 --quality=ultra
# Top-down maps of every track layout
godot --headless --path . --script res://tools/dump_tracks.gd
python3 tools/plot_tracks.py "<user data dir>/tracks_dump.json" tracks.png 0
# Content check (packs, effect keys, biome formations: source, triangles, LODs)
godot --headless --path . res://tools/content_report.tscn
# Regenerate biome meshes with Meshy (key saved as a network secret for api.meshy.ai),
# then import and bake LODs
# (shows the plan and cost first; spends credits only with --yes, max 60 a run,
# keeps 1000 in the account)
MESHY_API_KEY=proxy-injected python3 tools/meshy/generate.py --force --only cone --yes
godot --headless --path . --import && godot --headless --path . res://tools/meshy/bake_lods.tscn
# HD craft: generate one part (30 credits), extract maps, import, bake, look
MESHY_API_KEY=proxy-injected python3 tools/meshy/generate.py --source craft --only lancer/model --yes
python3 -I tools/meshy/extract_textures.py --only lancer && godot --headless --path . --import
python3 -I tools/meshy/extract_textures.py --only lancer --fix-imports && godot --headless --path . --import
godot --headless --path . res://tools/meshy/bake_craft.tscn -- --only=lancer
xvfb-run -a godot --path . res://tests/shots.tscn --rendering-driver opengl3 -- --tracks=ceres --frames=520 --craft=lancer --cockpit
# Raw craft GLBs are not in git: download them again for free by task id
MESHY_API_KEY=proxy-injected python3 tools/meshy/generate.py --source craft --refetch
# Store screenshots at exact sizes (High graphics; a big virtual screen for the large ones),
# then flatten and name them: COSMIC-SAUCER-DRIFT/stores/screenshots/finish.py
xvfb-run -a -s "-screen 0 3000x2200x24" godot --path . --resolution 2868x1320 res://tests/shots.tscn --rendering-driver opengl3 -- --size=2868x1320 --quality=high --touch --tracks=saturn_rings --frames=420 --out=../stores/screenshots/iphone-2868x1320
# Pretend phone notch (checks the safe area): add --notch to any shots run
# Trailer: record frames at a fixed 30 fps, then cut them with titles, captions and music
xvfb-run -a -s "-screen 0 2000x1200x24" godot --path . --resolution 1920x1080 --fixed-fps 30 res://tests/trailer.tscn --rendering-driver opengl3 -- --out=/tmp/frames
bash tools/make_trailer.sh /tmp/frames ../stores/trailer
# Drive a lap as a human holding only the gas key (plus a mouse nudge back) and report any
# time spent in reverse; must print reverse_s=0.00
xvfb-run -a godot --path . res://tests/drive_check.tscn --rendering-driver opengl3 -- --track=mars
# Meshy pipeline against a local mock (no network, no key)
python3 tools/meshy/test_pipeline.py
# Regenerate the import-slot test fixture (a game-made GLB, not a Meshy asset)
godot --headless --path . res://tools/make_fixture_glb.tscn
# Menu shots with some Super Upgrades progress
xvfb-run -a godot --path . res://tests/menu_shots.tscn --rendering-driver opengl3 -- /tmp/shots wonders,garage,racers landscape demo
# Regenerate the sounds and music
python3 tools/gen_audio.py
# App icon (space, planets and nebulas): render the art, then make every size,
# the Windows .ico, the Android adaptive layers, the Play icon and the
# desktop-shortcut package (../builds/desktop-shortcuts/)
xvfb-run -a godot --path . res://tools/make_space_icon.tscn --rendering-driver opengl3 -- --out=assets/icons/space_icon_1024.png
python3 tools/make_icons.py
python3 tools/make_desktop_shortcuts.py [game URL]
```

Before publishing a web build, also run `tools/web_tap_test.sh` (after
packaging it, see Export): it opens the build in headless Chromium as a
phone, taps the title screen and checks the menu opened. It caught a bug the
engine-level tests can't see: real taps on the title were swallowed by the
menu's controls, so the game never started on phones.

## 5. Export

```
godot --headless --path . --export-debug   "Android"         build/android/cosmicsaucerdrift.apk
godot --headless --path . --export-release "Android AAB"     build/android/cosmicsaucerdrift.aab
godot --headless --path . --export-release "Web"             build/web/index.html
godot --headless --path . --export-release "Windows Desktop" build/windows/CosmicSaucerDrift.exe
godot --headless --path . --export-release "macOS"           build/macos/CosmicSaucerDrift.zip
godot --headless --path . --export-release "Linux"           build/linux/CosmicSaucerDrift.x86_64
godot --headless --path . --export-release "iOS"             build/ios/CosmicSaucerDrift.ipa
```

- Android (APK, debug or release): Godot needs a JDK (17+) and an Android
  SDK with `build-tools` in *Editor Settings > Export > Android*. On a
  machine that can't download Google's build-tools, `tools/android/apksigner`
  is a small stand-in signer (APK Signature Scheme v2): put it at
  `<sdk>/build-tools/35.0.0/apksigner` and an empty `<sdk>/platform-tools/`.
  Godot 4.7.2 also wants `<sdk>/platform-tools/adb` to exist: a two-line shell
  script that exits 1 is enough (export never runs it).
  That's how the debug APK in `../builds/android-apk-debug/` was made.
- **Google Play needs the AAB** from the *Android AAB* preset, which uses a
  Gradle build and the real Android SDK: see
  [docs/STORE_EXPORT_CHECKLIST.md](docs/STORE_EXPORT_CHECKLIST.md).
- Web for size-capped hosts: `python3 tools/web_artifact/package.py build/web build/web_artifact`
  splits the engine into three parts and adds a loader page.

## 6. Change the game

- Content packs: drop a JSON file in `content/packs/` (or `user://packs/`)
  to add pilots, craft, mods, sets, Wonders or biomes; schemas and the list
  of effect keys are in [docs/SCHEMAS.md](docs/SCHEMAS.md). Check with
  `godot --headless --path . res://tools/content_report.tscn`. Example:
  `docs/examples/example_pack.json`.
- Super Upgrades and Wonders: `content/wonders.json` and `content/upgrades.json`.
- Volcanic biomes: `content/biomes.json`; Meshy meshes via
  `tools/meshy/generate.py` ([docs/ASSET_PIPELINE.md](docs/ASSET_PIPELINE.md)).
- HD craft and cockpits: `content/craft_hd.json` (prompts, seat, engines,
  cockpit offset). Assets live in `assets/craft/<id>/`.
- Driving numbers: `resources/tuning.tres` (open in the editor's inspector).
- Craft, pilots, power-ups, lineups, star systems, cups, challenges,
  cosmetics, rewards: `scripts/data/catalog.gd`.
- Tracks: `scripts/data/track_defs.gd`. Points are a closed loop; features
  are placed by control-point index (`"at": 10.5` = halfway between points 10
  and 11) so they stay put when you move points, and flip automatically for
  Reverse and Mirror. Plot the result with `tools/plot_tracks.py`, then run
  the simulator to check the AI can race it.
- Looks per world (sky, suns, planets, scenery): `scripts/track/themes.gd`.
  Real facts per track: `facts` in `track_defs.gd`.
- Real-money store: `resources/store_config.tres` and [docs/STORE_PLAN.md](docs/STORE_PLAN.md).
- Ads: `resources/ads_config.tres` and [docs/ADS_PLAN.md](docs/ADS_PLAN.md).
- Graphics tiers (what Low/Medium/High/Ultra turn on, how Auto picks):
  `scripts/gfx/gfx.gd`. Craft designs: `scripts/race/saucer_model.gd` (one
  function per craft, built from `MeshKit` lathe profiles and rounded
  shapes). Pilot faces, outfits and moods: `scripts/gfx/pilot_model.gd`
  (`LOOKS` per pilot). Check changes with `tests/craft_shots.tscn`.
- AI difficulty and catch-up: `AI_CLASSES` in `scripts/data/catalog.gd`
  (`band` = how much the AI eases off when ahead of you / speeds up when
  behind).

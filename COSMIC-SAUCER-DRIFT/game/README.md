# Cosmic Saucer Drift

Arcade UFO kart racing across real planets and star systems. Android
(Google Play first), plus Web, Windows, macOS and Linux from the same Godot
4.7 project. Pick-up-and-play handling, drifts that charge a Plasma Boost,
twenty power-ups, alien spacecraft, and a Dark Matter core you have to keep
charged.

Built from [`COSMIC-SAUCER-DRIFT/prompts/cosmic-saucer-drift.md`](../prompts/cosmic-saucer-drift.md)
(v1 concept + every add-on chosen, then v2: real systems, alien spacecraft,
premium craft, power-up lineups; v3: HD graphics, characters and feel).
Next steps:
[`COSMIC-SAUCER-DRIFT/prompts/cosmic-saucer-drift-next.md`](../prompts/cosmic-saucer-drift-next.md).

![Real worlds](docs/screenshots/worlds.png)

## Racers, Super Upgrades and volcanic biomes

- **RACE NOW** on the home screen repeats your last Quick Race in one tap
  (Enter or pad A). Every race then opens on the **Racers** page: pilot
  cards with portraits, a live close-up of your pilot in the cockpit, the
  rivals you'll face, and a big START (already focused).
- **Creature pilots**: Ember Imp, Moon Moth, Crystal Seer, Abyss Squid,
  Star Jelly, Void Wraith, Bog Troll and Hive Mind race amongst the field.
  Each has a passive. The Imp and the Moth are yours from the start; the
  Seer, Squid and Jelly cost Race Credits; beat the Wraith, Troll and Hive
  Mind in boss races.
- **Super Upgrades** (home > Super Upgrades, or Hangar > Wonder/Mods):
  **Stardust** comes from clean, long drifts with no walls, hits or long
  jumps. Every premium craft has a **Technical Wonder** with three tiers:
  Prototype, Refined and Transcendent. Fire it with R (pad: right stick
  click or D-pad down; touch: the WONDER button):
  - **Photon Spinnaker** (Solar Sail Yacht): drifting into the stellar wind
    tightens the turn and charges the sail; fire for a light slingshot.
  - **Lighthouse Cloak** (Pulsar Phantom): a magnetar pulse shoves rivals
    off their line, then you phase out on every other beat of the music.
  - **Relativistic Jet** (Quasar Dragon): drifts and flat-out speed spin up
    the accretion disk; vent it for a huge straight-line burst.
  - **Stellar Harvest** (Dyson Racer): clean drifts feed a Dyson swarm;
    fire for nova overdrive.

  Every craft also has Core, Field and Drive mod slots, and three mods of
  one set add a set bonus. **Overclock** pushes a Wonder to 120, 135 or 150 %
  for more power, but it builds heat; at 100 heat it burns out and the
  engine sputters. Taking any Wonder to Transcendent unlocks a global perk
  for every craft.
- **Volcanic biomes**: Eerie Caldera (black basalt ridges, molten veins,
  sulfur smoke) and Divine Summit (golden-black peaks, radiant lava,
  iridescent crystals, glowing mist) on Io, WASP-76 b, TRAPPIST-1 b and
  55 Cancri e. Settings > Volcanic biome turns them on for every rocky world
  or off. The ridges, volcanoes, basalt columns, obsidian shards, peaks,
  crystal clusters and arches are Meshy-generated meshes, baked low-poly
  with LODs ([docs/ASSET_PIPELINE.md](docs/ASSET_PIPELINE.md)); a
  procedural version stands in for any empty slot.
- **HD fleet and 3D cockpits**: realistic craft built from Meshy models
  (`content/craft_hd.json`). Each has a PBR hull and its own first-person
  interior, a Meshy console framed by canopy pillars, sills and light
  strips. The Aurora Interceptor is done inside and out. Every other craft
  borrows its cockpit in first person, so the old flat 2D dash is gone. Nine
  more HD craft are in the data and appear in the Hangar's HD fleet as soon
  as their models are generated and baked
  ([docs/ASSET_PIPELINE.md](docs/ASSET_PIPELINE.md)).
- Content is data: craft, pilots, Wonders, mods and biomes are JSON, and
  packs drop in without code ([docs/SCHEMAS.md](docs/SCHEMAS.md)). The
  full system audit and change list is in
  [docs/UPGRADE_AUDIT.md](docs/UPGRADE_AUDIT.md).

![Racers page](docs/screenshots/racers.png)
![Creature pilots](docs/screenshots/creatures.png)
![Super Upgrades](docs/screenshots/super_upgrades.png)
![Relativistic Jet with the Divine biome forced on Mars](docs/screenshots/wonder_jet.png)
![Aurora Interceptor in the Hangar's HD fleet](docs/screenshots/hd_hangar.png)
![The Aurora's 3D cockpit in first person](docs/screenshots/hd_cockpit.png)
![Eerie Caldera on Io](docs/screenshots/biome_eerie.png)
![Divine Summit on 55 Cancri e](docs/screenshots/biome_divine.png)

## HD graphics (v3)

Everything is still generated from code, now in much finer detail:

- **Craft:** all 14 rebuilt with smooth bevelled hulls (turned profiles and
  rounded shapes), panel seams and rivets, glossy paint, chrome trim, running
  lights that chase when you boost, red/green nav lights, real engine nozzles
  with live flickering flames, glass cockpits, a soft shadow or real
  shadows, and a hex-pattern Ion Shield. Static parts are baked into one mesh
  per material, so eight detailed craft stay cheap to draw.
- **Pilots:** every alien has its own face and outfit (Zib's antennae, Nova's
  goggles, Gloop's slime, Captain Krell's cap and tusks, Vexa's star crest,
  Bleep-0's camera eye, Mama Zorba's headscarf, Comet's ears and snout).
  Eyes blink and look where you steer; faces change with the race: a
  determined squint when drifting, a toothy grin on boost, dizzy spinning
  eyes and stars when hit, wide-eyed when the core runs dry, cheering after
  a podium finish. Arms work the control yoke and go up to celebrate.
- **Worlds:** plated, rippled, cracked or mossy road surfaces with bump
  detail, ice glints and glowing lava cracks; striped kerbs; barrier panels
  with light strips; eroded rock spires with layered strata; skies with
  layered nebulae, dust lanes, a galaxy band and coloured stars; planets with
  craters or storm bands and glowing atmospheres; sky reflections; shadows.
- **Effects & camera:** boost shockwaves, impact flashes and sparks, wall
  scrapes, landing dust, drift-spark glows by tier, speed lines; a chase
  camera that stretches with speed, swings out in drifts, punches the field
  of view on boosts and dips on hard landings; slow motion and a camera swing
  to your cheering pilot at the finish.
- **Graphics tiers:** Low, Medium, High and Ultra (Settings > Graphics, or
  Auto, which picks one from the device and steps down live if frames drop).
  Ultra/High add 4x/2x anti-aliasing, real-time shadows, reflections and full
  detail; Medium and Low keep phones smooth.
- **Smooth motion:** racers, power-ups and hazards are interpolated between
  physics steps (the camera follows the smoothed position), so motion stays
  smooth when a phone can't hold a steady frame rate; phones and browsers
  never pile up catch-up steps after a slow frame, and phone browsers start
  on Low. Physics jitter fix is off, as Godot advises with interpolation.
- **No hitches:** every power-up effect (rockets, mines, comets, beams, EMP
  domes and bolts, nitro boosters, shield badges, target markers) is built
  once when the race loads and reused all race, and every effect shader is
  compiled during the countdown by drawing each effect for a moment in front
  of the camera. Before, the first rocket or mine of a race built its mesh
  and compiled its shader on the spot: a visible stall on a phone.
- **Less work per frame:** craft animation runs once per drawn frame instead
  of 60 times a second; trails and drift sparks only run for craft near the
  camera; the on-screen controls and minimap only redraw when something
  changed; Low and Medium render fewer pixels (70% / 85%) and use a cheaper
  sky. `tests/bench.tscn` measures frame cost, draw calls and the game-logic
  profile at any tier.

![Craft](docs/screenshots/craft.png)
![Pilots](docs/screenshots/pilots.png)

## Real places

Each cup is a real star system and each track a real planet or moon, with
three fact cards (shown on track select, during the countdown, in pause and
on the results screen), the real star(s) drawn in the sky and gravity tuned
per world (Mars and Io float you further off jumps; 55 Cancri e is heavier).
Where science is unsure, the game says "may"; where the game makes things up
(TRAPPIST-1e's plants, Proxima Station) it says so.

| Cup | Tracks |
|---|---|
| Our Solar System | Mars: Valles Marineris · Ceres & the Asteroid Belt · Io: Volcano Moon · Saturn's Rings |
| TRAPPIST-1 (40 ly) | 1b Scorched World · 1e Twilight Garden · 1h Frozen Edge |
| Alpha Centauri (4.2-4.4 ly) | Proxima b: Flare Run · Proxima Station · Twin Suns circuit |
| Exoplanet Extremes | HD 189733 b: Blue Storm (supersonic winds, glass rain) · 55 Cancri e: Lava Planet · Kepler-16b: Two Sunsets · WASP-76 b: Iron Rain |
| Galactic Grand Prix | finale: reverse and mirror tracks from every system |

Every track has moving hazards (tumbling asteroids, Martian dust devils and
dust storms, solar flares, station lasers, snapping alien plants, geysers,
falling ice/glass/iron, lava eruptions, supersonic gusts), one hidden
shortcut, three Star Shards, and Reverse + Mirror versions that unlock when
you win it: 14 tracks, 42 layouts.

## Keyboard and mouse

On a computer the game shows a small on-screen joystick that mirrors
W/A/S/D (or the arrows), with key chips for drift, item, look back, cockpit
and pause. The mouse works as a flight stick and throttle lever: slide
left/right to steer, push forward to open the throttle, pull back to brake;
it stays where you leave it, like a real stick. Left button drifts, right
button fires your item, middle button looks back. Click to capture the
pointer during a race (Esc frees it). Both can be turned off in Settings.

## Handling and driving assists

Settings (or the pause menu) > **Handling**: Stiff (default: turns in fast, slides less, planted
landings) or Classic (as before). **Driving assists**: Off, Light (default) or Full. The lamps above
the energy bar show which one is helping: LINE (nose along the road), EDGE (off the wall), DRIFT
(holds the slide), GAS (Full only: slows for tight bends). They never add speed.
Numbers: `tools/handling_bench.sh`.

## Words on the front screen

A question rises out of the ground in 3D letters when the game opens. Type your own (up to 40
letters) in the text bar and press RISE; "Aa" switches handwriting and block letters; an empty bar
brings the questions back. Settings > Front screen words turns it off.

## Phone held upright (portrait)

The Android app always plays in landscape, but a browser can't lock the
orientation, so the web build works both ways. Held upright, the game
switches to a 720x1280 layout: the joystick and buttons keep their
thumb-sized dimensions (about 80 pt, well over the 44 pt / 48 dp platform
minimums), the energy cells and boost meter move up under the lap counter,
the pause button sits under the speed, menus go single-column, and the
camera keeps its field of view across the width so the road ahead stays in
sight (the cockpit view too). Rotating mid-race re-lays everything out, and
a one-time tip suggests turning the phone for the widest view.

## Icon and desktop shortcut

![Icon](assets/icons/icon_512.png)

The app icon is a rendered space scene (ringed gas giant, blue cloud world,
moon, nebulas) made with the game's own shaders
(`tools/make_space_icon.tscn`, sizes by `tools/make_icons.py`): Android
launcher and adaptive icon, Windows, Mac, Linux, web and the Play Store icon.
`../builds/desktop-shortcuts/Cosmic-Saucer-Drift-desktop-shortcut.zip` puts a desktop icon that
opens the game in the browser on Windows (one-click installer), Mac (small
app) or Linux; see the README inside.

## Cockpit view

A **COCKPIT** tab sits on the left edge of the race screen. Tap it (or press
V, or Back on a gamepad) at any moment in any race to fly first-person from
your pilot's seat, and again to go back to the chase camera. Inside you see
your craft's deck ahead of you, a canopy frame and a dashboard with a speed
dial and boost lamp; the view banks into turns, follows part of a drift, and
stays level through hits and tricks. Your own pilot is hidden only from your
view (in split-screen each player has their own tab). The choice is
remembered (also in Settings and the pause menu). The race simulator switches
the cockpit on and off on all 42 layouts and checks the camera every time.

Settings > Cockpit detail picks **Realistic** (default: a modelled deck with
baked light, finer displays, and your alien's own hands and face) or
**Classic** (the earlier cockpit). How it is made and what could come next:
`../COCKPIT_PHASES.md`.

## Power-ups and lineups

Twenty power-ups from glowing crates: **Homing Rocket**, **Pulse Laser**
(instant beam that hits everything in a line and clears mines), **Comet
Strike** (falls on the leader), **EMP Shockwave** (spins out everyone near you
and knocks their items loose), **Nitro Rocket** (1-3 boosts), **Ion Shield**
(use it for 6 s of protection, or just hold it to block one hit), **Gravity
Mine**, **Tractor Beam**, and six made for closer racing: **Warp Jump**
(teleports you 40-80 m down the track, further the further back you are),
**Decoy Drone** (a hologram of you that homing rockets and tractor beams
chase instead), **Energy Leech** (5 s of draining Dark Matter from every
racer near you into your core), **Gravity Well** (a vortex dropped behind
you that drags racers in and slows them), **Frost Trail** (lays comet ice
behind you; anyone on it slides) and **Overcharge** (burns 60% of your core
for a boost that lasts longer the fuller the core: risk for reward). The
third batch: **Solar Flare** (whites out the screen of every racer ahead
within 70 m for 2 s), **Chain Lightning** (hits the racer ahead and leaps on
to the next two), **Plasma Wall** (a shield slab across half the road behind
you that racers bounce off; three hits or a laser shatter it), **Stasis Field** (3 s dome
that holds everyone inside it near half speed), **Phase Cloak** (5 s out of
phase: nothing locks on, hits or slows you, and you pass through traps and
other racers) and **Repulsor Pulse** (a hard shove on everyone within 12 m).

**Glide.** Airborne off a ramp, a geyser or an edge, hold **Shift** (D-pad
up on a pad) to unfold energy wings: the craft floats softly down instead
of dropping, keeps the speed the jump gave it (the wings never climb or
accelerate) and steers almost like on the ground, so you can aim where you
land. Hold brake to flare and stretch the glide; let go to drop. On phones
and tablets the wings unfold by themselves whenever you're in the air long
enough (a Settings switch gives keyboard players the same), and the AI
racers glide too.

**Skyways (secret glide shortcuts).** On Io, Mars and Kepler-16b the
shortcut is now a skyway: a tall ramp at the edge of the road, angled out
over the landscape, launches you over nothing but air; a faint trail of
floating shards and the pillars flanking it show the line; a hidden landing
strip 85 m out carries you past the corner and comes back as a short bridge
over the road, where you drop off its end onto the tarmac. Only a glider
makes it across; a free fall comes down short. The AI never takes it and
stays off the ramp's lane. Skyways run forward and mirrored; Reverse keeps
the ordinary shortcut.

**Opens and runs smooth.** Starting a race shows a loading screen with a
progress bar and a tip while the world is built in stages across frames
(track, scenery, racers, systems), so the app never freezes; the menu
compiles every race shader in the background, so the first race has no
first-use stutter; a dynamic render scale eases the 3D resolution down
while frames run long and back up when they're comfortable, before Auto
quality drops a whole tier; and a 30 fps cap is available in Settings for
weak phones and battery.

Roads are a quarter wider than the v2 layouts, scraping a wall now costs
only a few percent of your speed (a head-on hit still bites), gusts push a
craft you can steer against, magnetic rails never fight the stick, and the
mouse flight stick straightens itself when you let go of it.

Each has its own detailed model and effects: the rocket (fins, flame, smoke
trail) shows a red lock-on ring over its target and warns them; the laser
fires a layered beam with pulses of light; the comet falls as a glowing ice
rock with a flaming tail onto a target marker; the EMP throws an electric
dome and lightning at everyone it hits; nitro straps two boosters onto your
craft; a held shield circles your craft as a hex badge; mines are spiked,
blink, and pulse a gravity ring; the tractor beam streams energy back to you.
Hits look different too: rockets and mines throw a craft up, a comet
squashes it, a laser jolts it, an EMP makes its lights flicker, a tractor
beam pulses it green.

What you can pull depends on your place, in five lineups: Leader (mostly
defence and mines), Front pack, Midfield, Chasers, Last place (Nitro x3,
Comet Strike, EMP). The further back you are, the stronger the comeback
items. Listed in-game under How to Play.

## Spacecraft

14 craft: the Classic Saucer, Bubble Pod, Rocket Fin, Ring Racer, Manta and
Mothership Jr, four new alien designs (Orb Drone, Crystal Shard, Bio-Ship
that slowly heals its core, Arrowhead Interceptor), and four **premium**
craft with perks: Solar Sail Yacht (boosting recharges your core), Pulsar
Phantom (shorter spin-outs), Quasar Dragon (longer drift boosts), Dyson Racer
(pods refill 50% more). Everything is unlocked with **Race Credits** earned
in races (premium craft cost 12,000-22,000 and need stars). Four stats to
upgrade per craft, plus paints, decals, domes and trails.

A **real-money store** is built in and switched off (premium craft, a
premium fleet bundle, credit packs, remove ads), ready for Google Play
Billing in an update: [`docs/STORE_PLAN.md`](docs/STORE_PLAN.md). Ads are
built in and switched off too: [`docs/ADS_PLAN.md`](docs/ADS_PLAN.md). v1
has no ads, no purchases and collects no data.

## Also

Drifting with blue/orange/purple Plasma Boosts, rocket starts, slipstream,
tricks off ramps/geysers/bouncy moss, near-miss energy, 8 alien pilots with
passives and boss races, Galactic Cups with 3 stars per race, Quick Race,
Time Trial with your ghost and medals, Daily Challenge with streaks (works
offline), 2-player split-screen, 26 achievements, career stats, touch joystick
with GAS and BRAKE pedals (auto-drive on by default), tilt, ◀ ▶ buttons,
gamepad/keyboard controls, automatic graphics step-down on slow phones.

Fine-tuning in v3: keys and touch buttons ease the steering in (taps make
small corrections), AI catch-up is fairer and depends on the difficulty
(easier classes ease off more when leading; nobody gets a catch-up push in
the last half lap), and rescues put you back with a running start.

## Folders

```
project.godot, export_presets.cfg
autoload/        Save, InputRouter, Events, Ads, Store, Audio, Game
scripts/data/    Catalog (craft, pilots, items, lineups, systems, cups, cosmetics), TrackDefs, Tuning, Achievements
scripts/track/   TrackPath, TrackData (variants, features), TrackBuilder (meshes), TrackDecor, Themes (skies, suns)
scripts/race/    Race, Racer (physics), AIDriver, PlayerDriver, Items, Pickups, Hazards, RaceCamera, SaucerModel (HD craft), RaceAudio
scripts/gfx/     Gfx (quality tiers, shared materials), MeshKit (lathe/blob/merge), PilotModel (faces, moods), RaceFx (pooled effects)
scripts/ui/      MainMenu, MenuStage, Hud, TouchControls, Minimap, ResultsScreen, PauseMenu, UiKit, ItemIcon
scripts/ads/     AdProvider, DebugAdProvider, AdMobAdProvider (template), AdsConfig
scripts/store/   StoreProvider, DebugStoreProvider, PlayBillingStoreProvider (template), StoreConfig
shaders/         road (HD surfaces), barrier, rock, sky, planet, atmo, ring, ground, hull, glass, flame, shield, speedlines, boost pad, spin
resources/       tuning.tres, ads_config.tres, store_config.tres
assets/          audio (generated), icons
tests/           sim (AI races on all 42 layouts), smoke (~670 checks), shots, menu_shots, craft_shots
tools/           run_tests.sh, gen_audio.py, dump/plot tracks, android/apksigner, web_artifact
docs/            store kit, ads + store plans, privacy policy, checklist, screenshots
../builds/       every build in its own folder (see ../builds/README.md)
```

How to run, test and export: [RUN.md](RUN.md).

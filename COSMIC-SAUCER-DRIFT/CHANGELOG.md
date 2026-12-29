# Changelog: Cosmic Saucer Drift

Not released to any store yet. The version stays 1.0.0 until the first upload
(`game/tools/bump_version.py` sets it everywhere).

## Unreleased: upgrade run 27 Nov 2026 (branch `upgrade/2026-11-27`)
Every change is additive: new behaviour sits behind a setting whose default keeps the old
behaviour, and old saves load unchanged.

### Added
- **Settings > Colour-blind filter:** Deuteranopia, Protanopia, Tritanopia (full-screen
  correction over game, HUD and menus). Default Off.
- **Settings > Reduce motion:** no camera shake, landing dip, boost zoom or speed lines. Default Off.
- **Settings > Interface size:** 100 / 115 / 130 %. Default 100 %.
- **Settings > Frame cap:** adds 60 and 120 fps. The iOS export allows ProMotion; "Off" stays
  60 fps on iPhone as before.
- **Settings > Credits & licences:** game credits, Meshy credit, the DejaVu font licence, Godot's
  MIT licence and every engine third-party notice (full texts on request).
- **Store rating prompt** after podium finishes (5+ races, 2+ podiums, at most 3 asks, 30 days
  apart). Works in store builds with the In-App Review plugin; does nothing elsewhere.
- **Crash reporting (opt-in):** Sentry (all platforms but web) and Firebase Crashlytics (Android,
  iOS). The player is asked once; nothing is sent without a yes. Only in store builds
  (`builds/store_build.sh`), which install the pinned add-ons into a git-ignored copy.
- **GitHub Actions workflow:** tests on every game change, web/Windows/Linux/debug APK builds,
  a store AAB on manual runs.
- **Checks:** `tools/perf_check.py` (5 % budget against `tests/perf_baseline.json`),
  `tools/visual_check.sh` (menus at 3 screen sizes against `tests/visual_baseline/`),
  `tools/bump_version.py`; 40 new smoke checks.
- **Release package:** `store-kit/` (credits, accessibility answers, shot list, release notes,
  release/rollback/signing plan), `stores/CRASH_REPORTING.md`, `stores/IN_APP_REVIEW.md`, and the
  2027 store rules in the Apple and Google Play kits.

### Added (30 Nov 2026)
- **Phones and tablets: a simpler first briefing.** Six big cards (steer, go & brake, drift =
  boost, power-ups, energy, stars) and a "Let's race!" button replace the long text screen on the
  first launch. Computers keep the original How to Play screen.
- **Game Guide:** the full explanation in big text, one tap-to-open topic at a time (controls,
  drifting, power-ups with icons, energy, jumps and gliding, camera, stars and unlocks, credits and
  pilots, Super Upgrades, modes, easier-to-see settings). On phones and tablets: Home > About the
  game; everywhere: Settings > About the game & full guide. Text lives in `game/content/guide.json`.
- **How phones and tablets are recognised:** the app builds (Android, iOS) and phone/tablet
  browsers. In a browser, a finger as the main input counts too, so iPads and phones set to
  "desktop site" also get the cards; touchscreen laptops stay on the computer screen. (The first
  version of this browser check misread the browser's answer and was fixed before release; checked
  in four browser set-ups.)
- Store art: all Steam capsules and library art (`stores/steam/art/`) and the itch.io cover and
  page text (`stores/itch-io/`), made from a 4K render of the title scene.

### Added (27 Dec 2026): stiffer controls with driving assists, words that rise from the ground
(merged and live 29 Dec 2026)
- **Stiff handling** (Settings > Handling, also in the pause menu): full lock in 0.08 s instead of
  0.13 s, 38 degrees of turn in half a second instead of 31, less skating, the nose settles in
  0.17 s instead of 0.27 s, firmer brakes, planted landings and a camera that follows closer. Only
  players' craft; rivals drive as before. "Classic" is the old handling, unchanged.
- **Driving assists** (Settings > Driving assists, also in the pause menu): Off, Light (default) or
  Full. LINE keeps the nose along the road with your hands off, lines you up for jumps and adds what's missing in a
  bend; EDGE eases you off a wall before you hit it (never at shortcut openings); DRIFT holds a slide on the bend; GAS
  (Full only) slows you for bends that are too tight. They never add speed. Lamps on the HUD
  light up while each one helps.
- Measured with a clumsy keyboard bot on five tracks (`tools/handling_bench.sh`), wall hits a lap:
  classic 2.5, stiff 1.9, stiff + Light 0.8, stiff + Full 0.7; laps 1 to 3 seconds quicker.
- **The front screen's ground and rising words:** the hangar pad now sits on a slab of moon rock.
  As the front screen opens a question breaks through the rock in 3D letters, one after another,
  with stones, dust, a rumble and a thud per letter.
- **Write your own:** type up to 40 letters into the text bar and press RISE. The old words sink,
  yours come up, and they come up again each time the game opens. "Aa" switches between
  handwriting (Permanent Marker, Apache licence) and block letters; an empty bar brings the
  questions back. Phones, tablets and gamepads get the game's own keyboard.
- Settings > Front screen words turns it all off (the front screen is then exactly as before);
  Reduce motion gives a calm version without stones.

### Added (28 Dec 2026): the realistic cockpit and its alien driver
(merged and live 29 Dec 2026)
- **A new flight deck:** modelled dash, leather, brushed metal, glass posts, switches and knobs in
  place of the stretched picture. Its light is worked out by a path tracer and baked in; the sun
  throws the window posts' shadows across it. Every craft theme keeps its colours.
- **Finer displays:** a wider main screen, redrawn instruments, a strip with the racers ahead and
  behind, and no label under 9 pixels at 1280x720. The hands no longer cover anything.
- **An alien at the controls:** sculpted hands and suit arms in your pilot's own skin. Fingers pull
  and press when you use the throttle, boost or an item; a wrist computer shows the heartbeat.
- **Sixteen sculpted pilots** on the cockpit's pilot camera, with wet eyes, blinking lids, a moving
  mouth and eight moods.
- **A cabin that reacts:** screens switch on at the start, hits and speed shake it, warnings turn
  the light strips red. Reduce motion turns the shaking off.
- **Lighter on phones:** Low graphics gets simpler meshes and surfaces that look nearly the same
  (about 10 % slower than Classic in the cockpit view; the first version was 48 %).
- Settings > Cockpit detail: Realistic (default) or Classic (the cockpit as it was).

### Fixed (29 Dec 2026, not live yet): computer racers snagging at the end of a shortcut
- On Saturn's Rings (mirror) a computer racer was sometimes rescued two or three times in a row at
  the shortcut and lost 20 to 40 seconds. Four causes, all fixed:
  - After a rescue the "stuck" timer still measured from the old spot, so a racer driving well was
    rescued again 4 seconds later. It now starts over after every rescue (players' craft too: it can
    only take away rescues nobody needed).
  - Rivals took the shortcut's last bend flat out, because they only planned speed for the main
    road, and aimed straight through its inside wall. They now slow for the shortcut's own bends
    and aim round them.
  - Near the shortcut's end they lost their place on it and steered at points behind them.
  - A rival knocked backwards on a shortcut drove back up it at full throttle; it now turns on the spot.
- Every track's rivals get this; their race times stay about the same. How players' craft drive is unchanged.
- 11 new checks (smoke group `shortcut`).

### Fixed (27 Dec 2026)
- The side walls of the skyway bridges on Mars, Io and Kepler-16b hung down through the bridge and
  caught craft on the road below ("hit something solid" where the skyway comes back). They now
  start at the bridge's deck.

### Added (22 Dec 2026): the walk-in arcade (merged and live 29 Dec 2026)
- **Visit the Arcade** on the home screen and on the results screen after a race (not in the
  middle of a cup). Your saucer lands on Pad 7 outside the Stardust Arcade; you see the landing
  from the HD cockpit, then your pilot climbs out (the canopy opens, the pilot gets legs and hops
  down) and the view becomes your pilot's eyes.
- **Walking:** floating joystick + drag to look (touch), WASD + mouse look (click to capture;
  J/L also turn), sticks + A (gamepad). Sliding doors open as you come near. Inside: a carpeted
  hall with neon strips, posters, a best-score board and rows of cabinets; places for games not
  built yet stand under dust covers.
- **Cabinets:** each screen plays the game's own attract loop (its bot playing, silently) with
  the game's name and your best score. Only the nearest three screens in view are live; the rest
  keep their last picture. Walk up and tap or press to play full screen.
- **Full screen:** how-to-play card on the first play (and from ?), touch controls in the side
  margins (swipe or joystick, buttons, flipper halves), keys and gamepad; ⏸ / Esc / Start / phone
  Back parks the game, frozen, on its cabinet (press it again to resume); ✕ Quit (tap twice) ends
  it; game-over card with the score, best and NEW BEST. Sounds on the SFX bus; Reduce motion turns
  off shake and softens flashes; haptics follow the Vibration setting.
- **Games (all 30):** 1. Comet's Tail (snake style). 2. Crystal Crusher (brick breaker style).
  3. Galaxy Flip (pinball, a table cabinet at the back of the hall). 4. Gloop's Maze Munch (maze
  chase style). 5. Hive Siege (fixed space shooter style).
  6. Swarm Dive (formation dive shooter style).
  7. Shard Storm (asteroid field style).
  8. Crystal Crawler (segmented-bug shooter style).
  9. Krell's Rig (ladder platformer style).
  10. Orbit Hop (road-and-river crossing style).
  11. Light Lanes (light cycles style).
  12. Crater Tanks (tank battle style).
  13. Dome Defense (missile defense style).
  14. Soft Landing (lunar landing style).
  15. Plasma Paddles (paddle duel style).
  16. Moon Guard (side-scrolling defender style).
  17. Swarm Arena (twin-stick arena style).
  18. Prism Hop (pyramid hopper style).
  19. Core Burrow (digger style).
  20. Moth Riders (flap jouster style).
  21. Vortex Rim (tube shooter style).
  22. Nebula Claim (territory claim style).
  23. Gem Fall (falling-block puzzle style).
  24. Bubble Burst (bubble shooter style).
  25. Station Sweep (maze shooter style).
  26. Canyon Run (terrain scroller style).
  27. Crater Rover (moon buggy style).
  28. Sky Strafe (vertical scroller style).
  29. Frost Push (block pusher style).
  30. Cosmic Cantina (bar serving style). The plan of 30 is in `ARCADE.md`; all 30 are done.
- **Galaxy Flip:** an original space table (planet bumpers, U-F-O and STAR targets, the Comet
  spinner, the Warp ramp, the Mothership lock and 3-ball multiball). 20,000 points in one game
  wins, with a big win moment (gold rays, fireworks, "YOU WIN!"); then play goes on for a high
  score. Tuned so an imperfect bot wins 99.8 % of 1,000 games (`tools/pinball_winrate.sh`, now
  part of `tools/run_tests.sh`).
- **Gloop's Maze Munch:** Gloop the blob slurps stardust round two original space stations while
  four Void Wraiths hunt him, each its own way (Drift chases, Snare heads him off, Flit dodges
  about near him, Lurk guards the energy cores). Cores turn them pale for 200/400/800/1,600;
  their eyes fly home to the reactor. Treats below the reactor, an extra Gloop at 10,000, turns
  remembered at the next corner (swipe, joystick, keys or pad).
- **Hive Siege:** five rows of Hive drones (royals, workers, grubs) march side to side above a
  moon colony, stepping down at each edge and speeding up as they thin out. Bleep-0's hover
  cannon shoots from behind four asteroid shields that crumble bite by bite; beams and stingers
  cancel out. The Hive Queen crosses the top (100-500) and drops a honey pod: catch it for a Twin
  Beam. If the Hive lands you lose a cannon and the swarm is pushed back up. Drag to move and
  hold to fire on a phone.
- **Swarm Dive:** Zippers, Mantas and two-hit Snatchers swoop in along looping paths, form up
  and breathe in and out, then peel off to dive (double points on a dive; Snatchers bring Manta
  escorts). A Snatcher's glowing net can carry your Comet Wing off; shoot that Snatcher on a
  later dive to free it and fly twin fighters (a hit then costs one fighter, not a life). Every
  third stage is a Glimmer Run of 40 fly-bys: 100 a hit, 800 a whole group, 5,000 for all 40.
- **Shard Storm:** fly the Prospector, a little mining ship that drifts as it thrusts, through
  a storm of crystal shards. Big shards split into two middle ones and those into two small
  ones (20, 50, 100); the field wraps round every edge. Rustler saucers fly through and shoot
  back (200 big, 1,000 small, and the small ones aim better as your score climbs). WARP jumps
  you somewhere random. On a phone or a stick, point where you want to fly and push further to
  thrust; keys and the D-pad turn and thrust. Extra ship every 10,000.
- **Crystal Crawler:** a Star Worm winds down through a field of space crystals to your
  Harvester's patch at the bottom. Every segment you shoot becomes a crystal and splits the worm
  in two (100 a head, 10 the body); fresh heads crawl in from the sides while it's in your
  patch. Skitterbots zigzag through (300 to 900, more when close), Seedpods sow new crystals
  (two hits, 200) and Sparkwings charge crystals so the worm dives straight down (1,000).
  Crystals take four hits; after a lost Harvester the chipped ones are mended for 5 points each.
- **Krell's Rig:** climb Captain Krell up the girders and ladders of a space-station rig to
  rescue Comet, a robot pup, from the Bog Troll, who rolls fuel drums down (they roll downhill,
  drop off the ends and sometimes take a ladder). Jump drums (100, more for two at once) or
  grab a plasma wrench and smash them (300 or 800). Blue drums light Sparklings in the fuel
  cell. Comet's scarf and bell are worth 300 to 800, and the bonus clock is yours if you reach
  the top in time. The sloping Fuel Rig and the Pump Deck (conveyor belts and gaps) take turns.
- **Orbit Hop:** hop Bleep-0 across six lanes of space traffic to a rocky ledge, then over a
  meteor stream by riding drifting comets and rocks (the stream itself, or riding off the edge,
  costs a robot; gold-rimmed rocks sink now and then) into the five docking bays at the top.
  10 points a new row; a docking is worth 50 plus 10 for each second left on the 30-second
  clock, a glimmer bug in the bay adds 200, and all five docked adds 1,000 and starts a faster
  orbit. From orbit 2 a snapper sometimes waits in an empty bay. On a phone, swipe to hop or
  tap to hop forward (taps are new to the swipe controls; other games ignore them).
- **Light Lanes:** your light cycle leaves a solid wall of light, and so do the rival riders;
  touching any wall, trail or the arena's edge ends a ride. Box the rivals in (500 each, 750 if
  one hits your wall) and be the last rider left to clear the round (1,000 and up). EMBER hunts
  you, MOTH hugs the walls and JADE wanders; each round adds a rival (up to three), speeds the
  cycles up, sharpens the rivals and moves to the next of four arenas (Open Grid, Four Pylons,
  Split Gate, The Ring). Hold BOOST for a burst of speed. 1 point a space; extra cycle every 15,000.
- **Crater Tanks:** drive a tank round a crater arena and blast every enemy tank to clear it.
  Rock stands firm and shells bounce off it once (shoot round corners); rubble crumbles after two
  hits (10); pits stop tanks but not shells. Scouts (100) dart about, Brawlers (200) charge and
  blast through rubble, Snipers (300) keep their distance and shoot fast, Bulwarks (500) take
  three hits and fire pairs; every enemy's barrel glows before it fires. Wrecks sometimes leave a
  crate (shield, rapid fire, extra tank). Four arenas take turns (Dust Bowl, Twin Craters, Rubble
  Maze, Rim Fort), each with more enemies and more at once; clearing one earns 500 plus 250 an
  arena. Extra tank every 10,000.
- **Dome Defense:** meteors rain down on six colony domes. Tap (or move the crosshair and fire)
  to send an interceptor from the nearest of three batteries (10 each a wave; the middle one's
  are fastest); it bursts where you aimed, and anything caught sets off a smaller burst of its
  own. Meteors 25, pink splitters (break in three) and blue comets 50, saucers that drop meteors
  100; points x2 from wave 3, up to x6. After a wave, 100 a dome standing and 5 an interceptor
  left. A bonus dome every 10,000, rebuilt after the wave; the game ends with the last dome.
- **Soft Landing:** turn a lander pod and fire its thruster to set it down on a flat pad (x1, x2,
  x3 or x5). Slow, level and not sliding lands it (50 x the pad); very slow and level is a smooth
  landing (100 x the pad and 60 fuel back). One tank of fuel lasts the game: a crash costs 150,
  every 2,000 points a fuel drop adds 150. Each landing moves on to a new world with its own
  gravity (Pale Moon, Cinder Rock, Gale Moon, Iron World, Storm Moon; two are windy). The speeds
  and tilt turn green when safe, and the view zooms in near the ground (not with Reduce motion).
- **Plasma Paddles:** a paddle duel against a ladder of rivals (Pip-9, Magna, Voltessa, Orb Warden,
  The Halo, then round again stronger). First to 7 wins the match; lose one and the game is over.
  The ball speeds up 8 % a return, leaves the paddle's ends at a steep angle and curves when hit
  by a moving paddle. 10 a return, 100 a point (x the match), 1,000 a match won (x the match),
  2,000 more for 7-0. A finger or the mouse pulls the paddle to it; keys and sticks move it.
- **Moon Guard:** fly round a small moon that wraps (four screens wide, all of it on the radar),
  shooting Grabbers before they lift colonists to the sky (a Grabber that makes it turns into a
  fast Mutant). Shoot a carrier and catch the colonist as they fall (500), set them down (500);
  dropped from low down they land safely (250). Mine Layers from wave 2, a Hunter when a wave
  drags on, 3 smart bombs, an extra ship and bomb every 15,000, and a bonus for each colonist
  left after a wave (100, rising to 500 by wave 5). A new lot of colonists every fifth wave.
- **Swarm Arena:** move one way and shoot another to clear waves of robots from a sealed arena:
  drones that shuffle after you, Zappers that dart about spitting sparks (wave 2), Nests that
  build drones and Ironhides that take 7 hits, get knocked back by each one and squash any pup
  they reach (wave 3), and electro nodes that never move but are deadly to touch. Space pups
  score 1,000 for the first in a wave, up to 5,000 each. An extra life every 40,000. On a phone
  the left thumb moves and the right half of the screen aims; on a computer WASD moves and
  I J K L or the mouse button shoots (at the cursor); on a pad, the two sticks.
- The "twin" control layout now also takes the mouse: holding the button on the game aims at
  the cursor (no earlier game uses this layout).
- **Prism Hop:** hop Bip, a one-eyed spring-bot, across a pyramid of 28 cubes, turning every
  top to the target colour. Red Bouncers roll down, a violet egg hatches into the Springer who
  chases you (lure it after you onto a lift disc and it falls: 500), a Frost orb stops
  everything for 3 seconds and a Smudge undoes tops (catch it: 300). Every three boards the
  rule changes: one hop a top, two hops, tops that turn back, finished tops that slip back.
  Board bonus 1,000 rising 250 a board (to 5,000) plus 50 a disc left; an extra life every
  12,000. Tap or click where to hop; arrows hop a quarter turn round (Up is up-right), or hold
  two arrows for the diagonal between them.
- **Core Burrow:** dig through four layers of moon soil (10 a tile) and clear out every
  critter to go deeper. The pulse gun reaches three tiles along your tunnel; three hits in a
  row pop a critter (200 to 500 by depth, Scorchers double). Pink Grubs follow your tunnels
  and drift through the soil as ghostly eyes when stuck; orange Scorchers breathe fire along
  their row; the last critter runs for the surface. Dig under a boulder and step aside: it
  drops and crushes what's below (1,000, 2,500, 4,000...). Two boulders down brings a moon
  crystal where you started. An extra life every 20,000. Stick, arrows or a swipe dig; PULSE,
  Space, A or a tap fires.
- **Moth Riders:** flap a Moon Moth round a cavern of floating ledges (the sides wrap). Clash
  with a Dusk Beetle rider and the higher lance wins: come down on one to unseat it (Skimmer
  500, Raider 750, Dread 1,500); level lances bounce apart. An unseated rider drops a cocoon:
  250, 500, 750, then 1,000 in a row (+500 caught in the air); left alone it hatches and the
  larva rides off one rank tougher. From wave 2 two spark geysers in the floor glow and erupt;
  every fifth wave is a cocoon wave; 2,000 for a wave without losing a moth; an extra moth
  every 30,000. FLAP, Space, Up, A or a tap flaps (hold to keep flapping); the stick, arrows
  or A and D steer.
- **Vortex Rim:** your saucer rides the rim of a neon tube (eight shapes: ring, box, clover,
  valley, delta, star, zigzag, hex; the valley and zigzag are open at the ends) and shoots
  down its lanes. Crawlers climb straight (150), Hoppers jump lanes and can't be hit mid-jump
  (150), Splitters burst into two Hoppers (100), Sparkers stop partway and send sparks up
  their lane (250, sparks 25). Anything that reaches the rim walks towards you and grabs you
  if it stays in your lane. One ZAP a tube clears every climber. Tube bonus 500 rising 250 a
  tube; an extra saucer every 30,000. Hold a finger or the mouse on the game to slide to that
  lane and fire; arrows slide the way you press; the stick points to a lane.
- **Nebula Claim:** walk the glowing edge of a dark field, draw lines out into it and back,
  and the part you fence off without the storm lights up as nebula (a new one each level).
  Claim 75 % to clear the level; 1 point a spot, 2 if the whole line was drawn holding SLOW
  (half speed), 1,000 for each percent over 75. The storm kills you if it touches your line;
  sparks run the edges (more each level, a second storm from level 3) but can't reach you
  while you draw; stop mid-line and a fuse burns towards you. An extra life every 40,000.
  Stick, swipes (you keep going), arrows or D-pad move.
- **Gem Fall:** columns of three crystals fall into a well six wide; slide them, cycle their
  order and set them down. Three or more alike in a line (across, down or slanting) shatter
  for 10 each times the level; crystals above fall, and lines that makes are chains (x2, x3...).
  Every 50 crystals a Nova column shatters every crystal of the kind it lands on. A level
  every 40 crystals, with faster falls and, from level 3, a sixth kind. Each kind has its own
  cut as well as its colour. Faint boxes show where the column will land.
- **Bubble Burst:** aim a launcher and fire bubbles (they bounce off the walls) at a cluster
  hanging from the ceiling. Three or more of a colour joined pop (10 each) and anything left
  hanging drops (20, 40, 60... each). Every few shots that pop nothing, the ceiling presses
  down a row; the cluster crossing the red line costs a life. Four board shapes, more colours
  and grey rocks (drop-only) as the levels go; you're only dealt colours still on the board.
  Drag on the game to aim and lift to fire (or FIRE), mouse aim and click, keys or the stick;
  SWAP trades for the next bubble. Each colour has its own mark.
- **Station Sweep:** walk a space station room by room. The walls are electrified; sentry
  drones walk your way and fire when you line up with them (across, up and down or
  slanting). 50 a drone, 10 more each for downing a whole room; drones also blunder into
  walls and each other. Leave by any open door (yours seals behind you). Stay too long and
  the Sweeper, which nothing stops, comes in through the walls after you. Every room is new
  and checked so each part and door can be reached. Stick or keys walk; hold FIRE and push
  a way to shoot that way; a tap or click on the room shoots towards it.
- **Canyon Run:** a fighter flies through five stretches of a scrolling alien canyon (Red
  Ridges, Drone Gorge, Meteor Flats, Crystal Spires, The Core). FIRE shoots ahead, BOMB drops
  bombs that fall forward. Pods lift off as you near them, drones come in fours, turrets fire
  at you, meteors take a hit or two. Fuel runs down: bomb or shoot fuel tanks to top it up.
  Bomb the Core at the end for 1,000 a loop and go round again, faster; miss it and fly that
  stretch again. A crash restarts the stretch with a full tank.
- **Crater Rover:** a six-wheeled rover drives across the moon to five beacons a course.
  Push right to speed up, left to slow down; JUMP craters and rocks; FIRE shoots ahead and
  straight up at once (rocks, rollers, two-hit boulders, saucers and their bombs). Saucer bombs
  fall straight down, so shoot them or drive out from under. Each beacon pays 500 plus 20 a
  second under the clock; a crash restarts that leg from its beacon.
- **Sky Strafe:** a strafer flies up over four alien worlds (Green Reach, Frost Sea, Rust
  Dunes, Glass City). FIRE is for what flies (darts, spinners, swoopers, risers from behind,
  gunships, carriers); BOMB lands on the spot under the sight, for turrets, tanks, domes,
  depots and the radar. Power-ups: more guns, big bombs, a shield. Each stage ends with the
  Warden: shoot out its two gun pods, then its core. Stick, keys, pad, or drag on the game.
- **Frost Push:** a frost robot in a maze of ice. PUSH slides the block you face until it
  stops, crushing Snow Grubs on the way (more in one push pay more), or breaks it if it can't
  move. Grubs hatch from eggs hidden in the ice. PUSH the electric fence to stun the grubs
  along it, then walk over them. Line up the three crystal blocks for 10,000. Slow grubs get
  angry and chew through ice. Stick or swipes, keys, pad; a tap on the game pushes.
- **Cosmic Cantina:** keep the bar at a space-port cantina. FIZZ pours a drink and slides it
  down one of four bars to the aliens coming in through the airlocks; it pushes them back (out
  of the airlock if close), then they slide the empty back for you to catch. A drink or an
  empty nobody catches, or an alien reaching you, costs a life. Tips start the band (nobody
  comes on for a while). Up and down hop bars, left and right walk; a tap on the game pours.
- Arcade full screen: a game's catalog entry can ask for mouse clicks on the game
  (`"click": true`); the paddle, aim and twin layouts had them already, so no other game changes.
- High scores are saved under a new `arcade` save key (default `{}`; not a format change). The
  arcade gives no credits or rewards (to be decided with Eddie).
- Tests: smoke group `arcade` (framework, every game's rules/scoring/scripted play, the full-screen
  player, the walk-in path from the landing to flying home). Pictures: `tests/arcade_shots.tscn`.

### Added (21 Dec 2026): comeback power-ups in 5th-8th
- **Stronger items at the back** (Settings > "Comeback power-ups (5th-8th)", default on for
  players): an item picked up in the back half of the field comes powered up, by place
  (8 racers): 5th **Boosted**, 6th **Super**, 7th-8th **Mega**.
  - Homing Rocket: two rockets at Super and three at Mega, each after a different racer ahead,
    and faster.
  - Gravity Mine: two or three mines across the road.
  - Chain Lightning jumps further and to more racers; Plasma Wall takes more hits.
  - Nitro gets extra uses; Comet Strike at Mega also hits second place.
  - Every other item is 25/50/75 % stronger: wider and longer Pulse Laser, bigger EMP,
    Repulsor, Stasis, Gravity Well and Leech, longer Warp, Shield, Cloak, Decoy, Flare and
    Frost, cheaper Overcharge.
  - 5th place now rolls from the Chasers lineup, like 6th and 7th.
- **Supply drops:** in 5th-8th an empty item slot fills up (a ring in the slot) and drops a
  free item: after 9 s in 5th, 7 s in 6th, 5 s in 7th-8th.
- **On screen:** the item slot takes the power's colour with one to three stars, the line under
  the item says what the power adds ("MEGA ★ 3 rockets"), a toast announces it, and a powered
  item goes off with a burst in its colour.
- The setting's other choices: "On for every racer" (AI racers behind get them too) and
  "Off: items as before".

### Added (21 Dec 2026): test mode, upgrade parts on the craft, perk callouts
- **Settings > Test mode** (web game and debug builds; store builds don't offer it): a practice
  copy of the save with 1,000,000 Race Credits, 100,000 Stardust and every star lock open, so
  every craft, upgrade, mod, Wonder tier, overclock and cosmetic can be bought and raced. Premium
  craft and the other shop items go through a test checkout card ("No money is charged").
  "Own everything now" and "Start the practice save again" (two taps) sit under it. The real save
  waits untouched and comes back when test mode goes off; settings changed meanwhile carry over.
  The practice save, its ghosts and purchases are kept apart (`test_save.json`, `ghosts_test/`).
  A "TEST MODE" tag shows in the menu header and the race HUD. Default off.
- **Upgrades as parts on the craft** (Settings > "Upgrade parts on craft", default on):
  - Top Speed: longer flames, a booster pod, an exhaust ring, twin side boosters, longer boosters
    with chrome bands, then afterburner rings.
  - Acceleration: intake scoops with fans that spin with speed, glowing at level 3, six blades at
    4, a turbo ring at 5.
  - Handling: tail fins, canards, taller fins with tip lights, a second pair, glowing edges.
  - Efficiency: power cells on a deck behind the dome that glow with the core's charge.
  - Overclock: red radiators that flicker with heat.
  - Mods: a reactor orb in a cage (core), a spinning ring with nodes round the hull (field), rings
    round every thruster (drive); a halo over the dome for a full set; orbiting orbs for a Wonder
    tier. Parts light up when the thing they stand for is used in a race.
  - The Hangar's Upgrades tab names the part each level adds. Only the player's craft carries
    them; AI craft look as before.
- **Perk callouts in races** (Settings > "Perk callouts in races", default on):
  - "Your kit" card during the countdown: craft perk, pilot passive, each upgrade with what it
    adds (e.g. "+12 km/h top speed"), every mod, set bonus, perk and the Wonder.
  - A small chip each time a perk or upgrade does something (e.g. "Drift Ace: drift charging 25%
    faster", "Top Speed upgrades: flying past stock top speed"), with a count when it repeats.
  - "Your kit this race" on the results screen: what each one did (Dark Matter saved, drifts
    charged faster, seconds of boost added, pods boosted...), or "not used this race".

### Changed (21 Dec 2026): the neon raceway (Eddie's concept pictures)
- **The space road now looks like Eddie's two concept pictures:** a glossy blue glass deck that
  mirrors the nebula, with streaks of light and chequered kerbs along both edges.
- **Glass guard rails:** see-through glass panels with glowing neon tubes along the top (orange,
  cyan and violet in turn), dark posts with lit caps every 10 m. They stand where the invisible
  rail was and hold you on the road the same way.
- **Asteroid caves:** on most worlds the road runs through a hollow asteroid on a gentle
  stretch (two on the longest tracks). Each has a neon sign over the way in with the world's own
  name, chevron arrows and chequered flags, and inside: floodlit rock, glowing violet, cyan
  and gold crystals that tint the walls, rock spikes hanging from the roof, and steel gantries
  with floodlights, walkways and hazard stripes.
- **Spectator stations:** two saucer-shaped stands near the start, packed with a cheering crowd,
  with a control tower and glowing rims.
- **Signs:** chevron boards on the outside of sharp corners, and a "JUMP AHEAD" board before
  every jump.
- **Settings > Track style:** "Neon raceway (a few classic tracks)" (default), "Neon raceway
  everywhere", "Open space road everywhere" (the 12 Dec look), or "Classic race tracks".
  Io, TRAPPIST-1e and Proxima Station keep their classic tracks under the default.
- Racing is unchanged: same lines, widths, jumps, shortcuts, pickups and walls.

### Changed (12 Dec 2026): the space road
- **Most worlds now race on an open road through space** instead of a walled race track: a dark
  deck with a fine light grid, bright light lines along both edges with pulses running along
  them, and a faint wall of light rising off each edge where the old barrier stood.
- **Invisible guard rail:** the old walls still hold you on the road, but you can't see them;
  hitting one makes it ripple with light where you hit it.
- No ground and no posts or pillars under the road: the world you used to race on now hangs far
  below, with floating rocks and crystals in its colours and a deeper space sky.
- **Io, TRAPPIST-1e and Proxima Station keep their classic race tracks.**
- **Settings > Track style:** "Space road (a few classic tracks)" (default), "Space road
  everywhere", or "Classic race tracks" (every world exactly as before). The track select
  screen shows which style each world has.
- Racing is unchanged: same lines, widths, jumps, shortcuts, pickups and walls.

### Changed (12 Dec 2026): pickups and faces, in full 3D detail
- **Item crates:** a gunmetal frame with chrome corner caps and glowing edges, tinted glass
  panels with a lit "?" on every face, and a white-hot core with a gyro ring turning inside.
- **Energy Pods:** a cut cyan crystal with a chrome waist band and tip caps, inside two glowing
  gyro rings with lights, each turning its own way.
- **Star Shards:** bevelled gold stars in a halo with five lights and a soft glow; shards you
  already have are silver.
- Metal and glass reflect each track's own sky and sun (worked out in the shader, so Low and
  Medium look the same as High). The crate's core is now part of its model: fewer draw calls.
- Pods and crates are drawn as one group per row or line on the track: groups off screen are skipped, and
  past the detail distance (Low 40 m, Medium 55 m, High 80 m, Ultra 120 m) a lighter model
  with the same look takes over.
- **Pilot faces (near pilots, cockpit portrait, Pilots screen):** irises with fibres, a warm
  ring round the pupil and a dark outer ring; pupils narrow in shock and widen in a grin; wet
  eye whites shaded to their edges; catchlights on the cornea; lash lines that blink with the
  lids; lower lids; noses with nostrils, soft cheeks and rosy lips on humanoid faces; separate
  teeth; fine skin pores (High and Ultra, and every close-up). Far pilots are unchanged.

### Added (8 Dec 2026): front screen, cockpits, pilots, two-finger scroll
- **New front screen** (replaces "Tap or press any button"): nebula sky, three parallax star layers,
  drifting asteroids, a planet with an atmosphere glow, the player's craft on a turning hangar pad
  with rim lights (cycles every 8 s), bloom, vignette and light film grain, an animated logo with a
  shimmer sweep, and a menu: Play, Hangar, Pilots, Settings, Quit (Quit on computers only). Buttons
  glow, click and grow on hover/press; touch, mouse and controller. Screens and races fade in.
- **Cockpit dashboards** (Settings > Cockpit instruments, default on; "Classic" keeps the old view).
  Each premium craft has its own: Solar Sail Yacht gold/white with sail-tension gauges, Pulsar
  Phantom dark stealth with pulsing blue, Quasar Dragon red/orange scale panels, Dyson Racer
  industrial with solar collector readouts. Other craft get a standard deck. Real 3D bezels, yoke,
  throttle, switches and backlit buttons; gloved hands follow your steering. Glowing screens show
  speed (needle + digits), drift angle, combo and score chain, boost ring, energy cells, shield and
  hull, artificial horizon, lap/time/place/best lap, warning lights with an alert tone, and a comms
  panel ("Checkpoint 2 cleared", "Rival closing"). Canopy glass with reflections, dust and scratches
  (Medium and up); lights flare on boost, screens flicker on hits, a little rumble at speed.
- **Cockpit mini map** on its own screen: you, rivals, next checkpoint, drift zones, boost pads and
  hazards; heading-up (Settings > Cockpit mini map: North up), zooms out with speed.
- **Live pilot portrait** in the cockpit: your pilot's head with name and hologram scanlines; grins on
  big drift combos, grimaces on hits, focuses on the final lap. A still picture on Low.
- **Pilots:** stitched flight suits (seam and stitching normal map), belt, harness, shoulder patches,
  LED piping, headset with mic and a flip-up reflective visor, eyebrows that move with the mood;
  breathing, glances with a head turn, leaning into hard drifts, a fist-pump victory pose, a
  gritted-teeth grimace. Fine detail drops out with distance as before.
- **Pilots screen:** a 3D pilot to turn (drag) and zoom (wheel or pinch), tap for expressions;
  callsign, species, bio and Drift/Speed/Handling/Nerve ratings (`game/content/pilot_bios.json`).
- **Two-finger scroll on every page:** two-finger touch drag, trackpad swipe, mouse wheel and the right
  stick, with momentum, a soft bounce and a thin bar that fades in. One-finger taps still press; two
  fingers never do. Off while driving, on in the pause menu.
- **Graphics presets** now also set post effects, texture sharpness, dash screen resolution and refresh,
  and live vs still portrait (Low / Medium / High / Ultra / Auto as before).
- Test tools: `tests/cockpit_shots.tscn`, `tests/pilot_shots.tscn`; new smoke groups `cockpit`, `pilots`.

### Added (1 Dec 2026)
- **Lightning on worlds with a big planet nearby** (Io, Saturn's Rings, Ceres, Proxima Station,
  HD 189733 b, TRAPPIST-1e, Alpha Centauri): one strike a minute of race time, the first about 20 s
  after GO, beside the road ahead. A jagged, forking bolt, a flash over the track that flickers like
  real lightning, a camera jolt when it lands close, and thunder that arrives later and quieter the
  further away it is (new `thunder` sound). Looks and sound only: it never hits a racer. Reduce motion
  keeps the flash gentle.
- **Every game update now also goes live on the phone (web) version** (standing rule in `CLAUDE.md`).

### Added (30 Nov 2026, later)
- **Realistic glide wings:** a sailplane wing made with Meshy (30 credits: a 20-credit model and a
  10-credit texture pass) and cut out and prepared in Blender
  (`tools/blender/prep_wing.py`), mirrored for the left side. The wings swing out from tucked-back
  and extend; red (left) and green (right) navigation lights and a white strobe, like a real
  aircraft. The old energy wings remain as the fallback.
- **Realistic Mars dust devils:** three twisting, see-through dust funnels and a dust skirt built in
  Blender (`tools/blender/make_dust_devil.py`), a dust shader that spirals and rises
  (`shaders/dust_devil.gdshader`) and dust puffs swirling up from the base (Medium and up). Low
  graphics draws the core and skirt only. Same size and hit area as before.

### Fixed
- The shipped DejaVu licence file was Debian's packaging copy; it's now the upstream text.
- Two tests that could pass or fail by machine speed: the Lighthouse Wonder beat check (music
  clock vs. physics clock) and the safe-area check (headless runs have no window).

### Changed
- Title screen replaced by the new front screen (Eddie's request, 8 Dec 2026).
- Privacy policy text: new "Crash reports (only if you agree)" section. Local file only; the live
  page is unchanged until Eddie approves republishing it.

## 1.0.0: first build (Nov 2026)
Five cups, 14 tracks on real planets, moons and exoplanets in normal, reverse and mirror
variants (42 layouts), 20 power-ups, 14 craft (HD Aurora), pilots with expressions, Super Upgrades and
Wonders, volcanic biomes, glide and secret skyways, time trials with ghosts, daily challenge,
split-screen versus, touch/keyboard/mouse/gamepad controls, quality tiers, and builds for web,
Android, iOS (Xcode project), Windows, macOS and Linux.

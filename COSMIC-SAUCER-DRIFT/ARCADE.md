# The walk-in arcade: plan and progress

Eddie, 22 Dec 2026: "Add a walk-in arcade to Cosmic Saucer Drift." Branch `arcade/walk-in`
(off `upgrade/2026-11-27`; merged back on 29 Dec 2026 on Eddie's word). Nothing is uploaded or published
without his go, and the arcade is not tied to credits or rewards until he says so.

## Research
The best-known classic arcade games, from the usual "greatest" lists (the KLOV reader top 10 at
arcade-museum.com/top100: Pac-Man, Galaga, Donkey Kong, Star Wars, Ms. Pac-Man, Dig Dug, Asteroids,
Defender, Tron, Tempest and Centipede; Wikipedia's golden-age article; Den of Geek's and
TechRadar's lists, which add Space Invaders, Galaxian, Pong, Breakout, Frogger, Missile Command,
Lunar Lander, Robotron, Q*bert, Joust, Qix, Berzerk, Scramble, Moon Patrol, Pengo, Tapper and
pinball). Each one below follows one classic *style* (a genre and its rules), never a specific
game's name, characters, look, music or levels. The heroes and villains come from Cosmic Saucer
Drift's own cast (Comet the Space Pup, Gloop, Captain Krell, Bleep-0, the Hive, Void Wraiths,
Moon Moths, the Bog Troll...), and every sound is synthesised by `tools/gen_arcade_audio.py`.

## The 30 games (build order)

| # | Game | Classic style | Core rules |
|---|------|---------------|------------|
| 1 | **Comet's Tail** | snake | Steer Comet the Space Pup round a starfield grid. Each star biscuit makes the glowing tail longer; hitting the edge or your own tail ends the run. Faster every 5 biscuits; a golden biscuit is worth more while its ring lasts. |
| 2 | **Crystal Crusher** | brick breaker | Bounce a plasma orb off your saucer paddle to shatter a wall of crystals. Some crystals take several hits; falling capsules give a wide paddle, triple orb, catch or twin lasers. Clear the wall to move on; 3 orbs. |
| 3 | **Galaxy Flip** | pinball | An original space table: pop bumpers, drop targets, an orbit ramp, a spinner and a saucer lock that starts multiball. Win at 20,000 points; then keep going for a high score. |
| 4 | **Gloop's Maze Munch** | maze chase | Gloop slurps stardust through a space-station maze while four Void Wraiths hunt him, each in its own way. Energy cores turn them pale so Gloop can send them home. Clear every dot to reach the next maze. |
| 5 | **Hive Siege** | fixed space shooter | Rows of Hive drones march side to side and step down. Shoot them from behind crumbling asteroid shields before they land; a Hive queen ship crosses the top for a bonus. |
| 6 | **Swarm Dive** | formation dive shooter | Drones swoop in, form up, then peel off in diving attacks. A tractor beam can steal your ship; win it back for double fire. Bonus stages between waves. |
| 7 | **Shard Storm** | asteroid field | Rotate, thrust and fire in a drifting ship. Big rocks split into smaller ones; the screen wraps; hunter saucers shoot back; hyperspace in an emergency. |
| 8 | **Crystal Crawler** | segmented-bug shooter | A segmented Star Worm winds down through a field of space crystals. Shooting a segment splits the worm and leaves a crystal; spiders and fleas raid your zone. |
| 9 | **Krell's Rig** | ladder platformer | Captain Krell climbs girders and ladders of a space-station rig to rescue Comet while the Bog Troll rolls fuel drums down. Jump drums for points or grab a plasma wrench to smash them. |
| 10 | **Orbit Hop** | road-and-river crossing | Guide Bleep-0 across lanes of space traffic, then over a meteor stream by riding drifting comets, into five docking bays before the timer runs out. |
| 11 | **Light Lanes** | light cycles | Your cycle leaves a solid wall of light. Turn to box in the rival riders; whoever crashes into a wall is out. Last rider standing wins the round. |
| 12 | **Crater Tanks** | tank battle | Top-down tank combat in crater arenas with walls you can blast. Shells bounce once; each enemy tank type fights differently. |
| 13 | **Dome Defense** | missile defense | Meteors rain down on six colony domes. Aim and fire interceptor bursts from three batteries with limited ammo; saved domes and spare ammo score a bonus. |
| 14 | **Soft Landing** | lunar landing | Rotate and fire the thruster to set a lander down on a pad. Land slowly and level; small pads multiply the score. Fuel is limited. |
| 15 | **Plasma Paddles** | paddle duel | A two-paddle duel against a rival. The ball speeds up with each return and takes spin from a moving paddle. First to 7 wins. |
| 16 | **Moon Guard** | side-scrolling defender | Fly left and right over a moon, shooting abductor craft before they carry colonists away. A radar shows the whole moon; smart bombs clear the screen. |
| 17 | **Swarm Arena** | twin-stick arena | Move and shoot in different directions to survive waves of robots in a sealed arena. Rescue stranded space pups for a growing bonus. |
| 18 | **Prism Hop** | pyramid hopper | Hop diagonally across a pyramid of cubes, turning every top to the target colour. Dodge bouncing orbs and a coiled chaser; ride a lift disc to escape. |
| 19 | **Core Burrow** | digger | Dig tunnels through layers of moon soil. Stun burrowing critters with a pulse gun, or loosen boulders to drop on them. |
| 20 | **Moth Riders** | flap jouster | Flap a Moon Moth to fly. Bump enemy riders from above to unseat them, and grab their eggs before they hatch. |
| 21 | **Vortex Rim** | tube shooter | Move around the rim of a geometric tube and shoot the climbers coming up its lanes. One emergency zap per level. |
| 22 | **Nebula Claim** | territory claim | Draw lines out from the edge to fence off parts of the nebula. Claim 75% to clear the level, while a roaming storm and edge sparks hunt your line. |
| 23 | **Gem Fall** | falling-block puzzle | Columns of three gems fall into a well. Cycle their order and drop them; three or more of a colour in a line clear, and chains score more. |
| 24 | **Bubble Burst** | bubble shooter | Aim and fire coloured bubbles into a cluster at the top. Three or more of a colour pop, and anything left hanging drops. The ceiling creeps down. |
| 25 | **Station Sweep** | maze shooter | Clear robots room by room in a space station with electrified walls, then leave by an exit. Linger too long and an unstoppable hunter bounces in. |
| 26 | **Canyon Run** | terrain scroller | Fly through a scrolling canyon, shooting ahead and dropping bombs below. Hit fuel tanks to keep flying; destroy the base at the end. |
| 27 | **Crater Rover** | moon buggy | Drive a six-wheeled rover over the moon. Jump craters and rocks, shoot boulders ahead and saucers above, and reach each checkpoint. |
| 28 | **Sky Strafe** | vertical scroller | A vertical shooter over an alien world, with air targets for your guns and ground targets for your bombs. Power-ups and a boss at the end of each stage. |
| 29 | **Frost Push** | block pusher | Push ice blocks to crush Snow Grubs in a maze of ice. Line up the three crystal blocks for a big bonus. |
| 30 | **Cosmic Cantina** | bar serving | Slide fizzy drinks down four bars to thirsty aliens and catch the empties. Don't let anyone reach the end of a bar. |

## The walk-in path (done 22 Dec)
Home or results screen > Visit the Arcade > landing on Pad 7 (outside view, then the HD cockpit)
> the canopy opens and the pilot climbs out > first person > walk through the sliding doors >
cabinets > play full screen > pause (parked on the cabinet) / resume / quit > walk back to the
saucer > Fly home. Tested end to end in smoke group `arcade`.

## Progress (each game is committed on its own once tested and polished)

| # | Game | Status |
|---|------|--------|
| 1 | Comet's Tail | done 22 Dec: rules, scoring and bot play-through tests; cabinet and full-screen pictures |
| 2 | Crystal Crusher | done 22 Dec: 8 sector layouts, 6 capsules, steel; tests and pictures |
| 3 | Galaxy Flip | done 22 Dec: pinball table, 20,000 win (99.8 % of 1,000 bot games), tests and pictures |
| 4 | Gloop's Maze Munch | done 22 Dec: 2 stations (checked: no dead ends), 4 wraiths with their own habits, 8 treats; tests and pictures |
| 5 | Hive Siege | done 22 Dec: 45-drone swarm, crumbling shields, the Hive Queen and her Twin Beam pod; tests and pictures |
| 6 | Swarm Dive | done 22 Dec: looping entries, a breathing formation, dives with escorts, the Snatcher net and twin fighters, Glimmer Run bonus stages; tests and pictures |
| 7 | Shard Storm | done 22 Dec: drifting Prospector with turn, thrust and fire (or point the stick), crystal shards that split in three sizes, a wrapping field, Rustler saucers, warp jumps; tests and pictures |
| 8 | Crystal Crawler | done 22 Dec: a Star Worm that splits into crystals where it's hit, heads from the sides, Skitterbots, Seedpods, Sparkwings and charged dives, mending after a lost Harvester; tests and pictures |
| 9 | Krell's Rig | done 22 Dec: two layouts that take turns (the sloping Fuel Rig, the Pump Deck with belts and gaps), drums that roll, fall and take ladders, the plasma wrench, Sparklings, Comet's items and the bonus clock; tests and pictures |
| 10 | Orbit Hop | done 22 Dec: six lanes of space traffic, a meteor stream of comets and rocks to ride (gold-rimmed rocks sink now and then), five docking bays with glimmer bugs and snappers, a 30-second clock per robot, faster orbits; tests and pictures |
| 11 | Light Lanes | done 22 Dec: walls of light, three rivals with their own habits (EMBER hunts, MOTH hugs walls, JADE wanders) who get sharper each round, BOOST, four arenas that take turns; tests and pictures |
| 12 | Crater Tanks | done 22 Dec: four crater arenas (rock, rubble you can blast, pits that stop tanks but not shells), shells that bounce once, Scouts, Brawlers, Snipers and Bulwarks that each fight their own way and glow before they fire, crates; tests and pictures |
| 13 | Dome Defense | done 22 Dec: six domes and three batteries of 10 interceptors, bursts that set off chain bursts, pink splitters, blue comets and saucers that drop meteors, points rising every two waves, a bonus dome every 10,000; tests and pictures |
| 14 | Soft Landing | done 22 Dec: a domed lander pod, five worlds with their own gravity (two windy, calmer near the ground), pads x1 to x5, one tank of fuel for the game, a view that zooms in near the ground (not with Reduce motion); tests and pictures |
| 15 | Plasma Paddles | done 22 Dec: a ladder of five rivals (then back round as MK 2, MK 3), first to 7, a ball that speeds up every return, steep angles off the paddle ends and spin that curves the ball; each rival misjudges less and moves faster; tests and pictures |
| 16 | Moon Guard | done 22 Dec: a moon that wraps round (four screens wide) with a radar of all of it; Grabbers come down for colonists, and one that reaches the sky turns Mutant; shoot a carrier and catch the faller, set them down for 500; Mine Layers from wave 2, a Hunter when a wave drags on, smart bombs; tests and pictures |
| 17 | Swarm Arena | done 22 Dec: move with one stick and shoot with the other (I J K L or the mouse on a computer); drones, Zappers that spit sparks, Nests that build drones, Ironhides knocked back by every hit that squash pups, and deadly electro nodes; pups worth 1,000 up to 5,000 each a wave; tests and pictures |
| 18 | Prism Hop | done 22 Dec: a 28-cube pyramid with a new palette each board; Bouncers, the Springer (hatched from an egg at the bottom, it chases and can be lured off onto a disc for 500), a Frost orb that stops everything, a Smudge that undoes tops; the rule changes every three boards (one hop, two hops, tops that turn back, tops that slip back); tap where to hop, or arrows rotated a quarter turn; tests and pictures |
| 19 | Core Burrow | done 22 Dec: a 20x15 tile field (surface, four soil layers); digging as you walk, turns kept for the next tile; a pulse beam three tiles along open tunnel (three hits pop); Grubs path through tunnels and turn ghost through soil when stuck, landing back in a tunnel that leads to you; Scorchers breathe fire through soil along their row; boulders wobble, fall and crush (1,000 / 2,500 / 4,000 ...); a crystal after two drops; the last critter flees; tests and pictures |
| 20 | Moth Riders | done 22 Dec: flap physics (gravity, flap impulse, a held flap repeats), ledges you land on and bump under, sides that wrap (two ledges run across the seam); higher lance wins, within 4 px bounce; Skimmer, Raider and Dread riders steer after an aim they pick again every 0.3 to 0.7 s and go round a ledge overhead; cocoons with a 250-1,000 run and an air catch, hatching into a tougher rider; spark geysers from wave 2; cocoon waves; a 2,000 clean-wave bonus; the bot looks 0.6 s ahead over nine moves, with the riders' own steering; tests and pictures |
| 21 | Vortex Rim | done 23 Dec: eight tube shapes cut into lanes of equal width (three open); depth 0 to 1 drawn with a perspective curve; Crawlers, Hoppers (not hittable mid-jump), Splitters, Sparkers and their sparks; rim walkers grab after 0.35 s in your lane (a held FIRE always gets one shot at them); one ZAP a tube; climbers near the top go back down when you lose a saucer; pointer/stick pick a lane, keys slide the way you press; tests and pictures |
| 22 | Nebula Claim | done 23 Dec: a 128x96 cell field; a closed line claims every area it touches that has no storm (the storms' areas are flooded first); edges are claimed cells next to unclaimed ones and are all you and the sparks walk; sparks fenced in come back on the far side after a wait; the fuse; SLOW for double points; field picture updated only round each claim (a claim costs 4 to 7 ms here, a step 30 microseconds on average); tests and pictures |
| 23 | Gem Fall | done 23 Dec: a 6 x 16 byte grid (3 hidden rows); lines of 3+ in four directions shatter together, then everything falls and chains are checked again; Nova columns; held left/right repeats (0.17 s, then every 0.06 s); a resting column sets after 0.45 s (shorter later), three moves may restart that; the bot tries all 18 placements on a copy of the well and plays out the chains; it gets to level 19 to 23 before the speed beats it; tests and pictures |
| 24 | Bubble Burst | done 23 Dec: an offset-row hex grid (8 and 7 bubbles a row) hanging from a ceiling that presses down; shots move in sub-steps, bounce off the walls and snap to the nearest free cell that has something to hang from; groups of 3+ pop, then everything not joined to the ceiling drops; `trace()` gives both the aiming guide and the bot's look-ahead (the bot checks three angles a step, ~2 ms); the bot reaches level 9 to 12; tests and pictures |
| 25 | Station Sweep | done 23 Dec: rooms are 5 x 3 cells with a wall from each of the eight inner posts in a random direction (re-rolled until a BFS on the bot's 5 px map reaches every cell and open door); everything is rectangles; drones step in eight directions, mostly look before they walk (less so early on) and fire only when lined up with a clear line; the Sweeper arrives after 16 s (down to 9) and speeds up; the bot dodges bolts, shoots what's in line and walks a distance field towards spots in line with drones; it reaches room 11 to 17; tests and pictures |
| 26 | Canyon Run | done 23 Dec: each stretch is ground and ceiling heights every 8 px from its own seed (so a restart flies the same canyon), flat at both ends so stretches join; pods lift off 55 px ahead or more (closer launches couldn't be dodged); meteors can be shot (one or two hits) after the bot kept getting cornered; fuel 2.5 a second against tanks of 20; the bot keeps to a safe height judged at the terrain's own points (it missed the spires' needle tips between samples), weighs a few heights against what's flying (pods by when they'll launch) and overlooks one thing on almost half its looks; it starts losing lives in loop 4; tests and pictures |
| 27 | Crater Rover | done 23 Dec: five legs of 1,100 px a course, built from the course's own seed (a restart drives the same ground); the rover sits further up the screen the faster it goes, and its speed is fixed in the air so a jump lands where it looks like it will; craters are always jumpable at cruising speed with room to spare, boulders take two hits or a fast jump; saucers bomb only when near you and their bombs fall straight down the screen (shoot them, or change speed to get out from under); the bot picks the speed that keeps it clear of every falling bomb, times jumps to a crater's middle with a few pixels of error, shoots what it can and jumps the rest; it starts losing rovers around course 4; tests and pictures |
| 28 | Sky Strafe | done 23 Dec: four worlds (Green Reach, Frost Sea, Rust Dunes, Glass City) drawn from world-y hashes each frame, waves and ground targets built from the stage's seed; a bomb lands on the ground point that was under the sight when it was dropped; ground targets kept off the river and canyon; the first runs were far too easy (no deaths in ten minutes), so foes fire more and faster each stage, risers come up from behind after a warning arrow, shields became rare and extra lives went to every 40,000; the Warden's pods and core got three times the health after full guns downed it in seconds; the bot notices a bullet a quarter second after it's fired, now and then overlooks one, and plans nine moves half a second ahead against what's near; it starts losing lives around stage 3 and the game ends around stage 5 or 6; tests and pictures |
| 29 | Frost Push | done 23 Dec: a 15 x 13 ice maze per level from its own seed (rooms joined by a random walk, some walls knocked out for loops, pillars kept; a test checks every open cell can be walked to), three crystals and the eggs placed in the ice well away from you; a pushed block slides at 14 cells a second, sweeping up any grub it meets, and breaks instead if it can't move; grubs hatch one at a time (the farthest egg first), chase you some of the time and get angry, faster and able to chew ice after a while or when one is left; the bot looked for pushes and stunned grubs only at first and walked into grubs in dead ends, so now it only walks through cells it reaches well before any grub and runs for the farthest safe one when a grub is two steps away; it clears a maze in 10 to 45 seconds and the game ends around maze 8 to 12; tests and pictures |
| 30 | Cosmic Cantina | done 23 Dec: four bars with a tap at your end and an airlock at the far end; a drink is caught by the first alien on its bar that isn't busy drinking, pushes it back (out of the airlock if it's close, else it drinks and slides the empty back); a lost life freezes the moment for two seconds, then everyone still on a bar comes back later in the round; four kinds of alien join over the first four rounds (the Grump is slow but hard to push); the first bot poured a second drink for the alien it had just served (it didn't count the drink still being poured), and once fixed it lasted 14 minutes, so rounds now grow faster (more aliens, faster walking, quicker empties); the bot looks every 0.12 to 0.22 s and overlooks one thing now and then; it starts losing lives around round 6 and the game ends around round 7 or 8; tests and pictures |

All 30 games are done (23 Dec 2026).

## Galaxy Flip: proving the 97 % win rate

Eddie's rule: winning means 20,000 points in one game, points only from hitting things on the
table, and the player should win at least 97 % of games.

- **Points** come only from the planet bumpers and slingshot bumpers, the U-F-O, STAR and
  Mothership targets, the Warp ramp and the Comet spinner. The game keeps `points_by`
  (bumpers, targets, ramps, spinners) and a test checks that they add up to the score.
- **Kind tuning:** a 25-second ball saver on every ball (15 more at multiball), one-way outlane
  guides that steer balls coming down the side walls into the inlanes, tractor-beam kickbacks in
  both outlanes, a shield post between the flippers after U-F-O, 250-point bumpers (+50 per
  U-F-O), an extra ball at 6,000 points and at the 3rd and 7th ramp, and 3-ball multiball with
  double points.
- **The test player** (`bot()` in `galaxy_flip.gd`) only reacts to a ball coming down near a
  flipper. For each approach it doesn't flip at all 5 % of the time, flips 0.1-0.25 s late 12 %
  of the time, and otherwise flips up to 0.07 s late. It holds each flip 0.12-0.3 s, never aims
  or cradles, and launches with a random pull.
- **Result (22 Dec 2026):** `tools/pinball_winrate.sh 1000` → 998 of 1,000 games won (99.8 %),
  about 100 s of play to win on average. A clumsier bot (10 % misses, 20 % late) still won 297
  of 300 (99 %). Before the outlane guides the same bot won about 65 %.
- The check runs as the last step of `tools/run_tests.sh` (about 30 s on 4 cores); the smoke
  group `arcade` also plays a fixed 50-game sample.


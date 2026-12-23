class_name ArcadeCatalog
## The cabinets in the walk-in arcade, in the order they stand in the hall.
## A game joins this list only once it is finished, tested and polished (the
## full plan of 30 is in ARCADE.md).
##
## Each entry:
##   id, name, style (the classic style it follows), script,
##   color (cabinet trim), art (second trim colour),
##   layout: touch controls ("dpad", "stick", "paddle", "flippers", "aim", "twin"),
##   buttons: touch button labels for A and B ([] = none),
##   how: the how-to-play lines, then the controls for touch, keys and pad.

## The full plan (ARCADE.md): 29 upright cabinets and one pinball table.
## Places not yet filled stand under dust covers.
const PLANNED_UPRIGHT := 29
const PLANNED_TABLES := 1

const GAMES := [
	{"id": "comet_tail", "name": "Comet's Tail", "style": "Snake", "script": "res://scripts/arcade/games/comet_tail.gd",
		"color": Color(0.3, 0.95, 1.0), "art": Color(1.0, 0.84, 0.3), "layout": "dpad", "buttons": [],
		"how": ["Steer Comet the Space Pup round the starfield.",
			"Each star biscuit makes your glowing tail longer, and every 5 you get faster.",
			"Gold biscuits are worth more the sooner you reach them.",
			"Hit the edge or your own tail and the run is over."],
		"touch": "Swipe anywhere, or use the joystick on the left.",
		"keys": "Arrow keys or WASD.",
		"pad": "D-pad or left stick."},
	{"id": "gloop_maze", "name": "Gloop's Maze Munch", "style": "Maze chase", "script": "res://scripts/arcade/games/gloop_maze.gd",
		"color": Color(0.35, 0.95, 0.45), "art": Color(0.7, 0.45, 1.0), "layout": "dpad", "buttons": [],
		"how": ["Steer Gloop through the space station and slurp up every speck of stardust to clear the sector.",
			"Four Void Wraiths hunt you, each its own way: Drift chases, Snare heads you off, Flit dodges about, Lurk guards the energy cores.",
			"Eat an energy core and the wraiths turn pale: gobble them for 200, 400, 800 and 1,600. Their eyes fly home to the reactor.",
			"Grab the treat that appears below the reactor for bonus points. Extra Gloop at 10,000."],
		"touch": "Swipe anywhere to turn, or use the joystick on the left. Gloop remembers your next turn.",
		"keys": "Arrow keys or WASD. Press a turn early and Gloop takes it at the next corner.",
		"pad": "D-pad or left stick."},
	{"id": "hive_siege", "name": "Hive Siege", "style": "Fixed space shooter", "script": "res://scripts/arcade/games/hive_siege.gd",
		"color": Color(1.0, 0.78, 0.25), "art": Color(1.0, 0.35, 0.8), "layout": "paddle", "buttons": [],
		"how": ["Rows of Hive drones march side to side, stepping down at each edge. Zap them all before they land on the colony.",
			"Grubs are 10 points, workers 20, royals 30. The fewer are left, the faster they march.",
			"Shelter behind the asteroid shields, but stingers and your own beams chip them away.",
			"Hit the Hive Queen as she crosses the top (100 to 500) and catch her honey pod for a Twin Beam. Extra cannon at 5,000."],
		"touch": "Drag anywhere to slide the cannon. It fires while your finger is down.",
		"keys": "Left/Right or A/D to move, Space to fire. The mouse moves it too (click to fire).",
		"pad": "Stick or D-pad to move, A to fire."},
	{"id": "swarm_dive", "name": "Swarm Dive", "style": "Formation dive shooter", "script": "res://scripts/arcade/games/swarm_dive.gd",
		"color": Color(0.3, 0.95, 1.0), "art": Color(1.0, 0.5, 0.3), "layout": "paddle", "buttons": [],
		"how": ["Zippers, Mantas and Snatchers swoop in, form up across the top, then dive at your Comet Wing. Shoot them all to clear the stage.",
			"Aliens are worth double when you hit them on a dive. Snatchers take two hits.",
			"A Snatcher's glowing net drags your fighter away. Shoot that Snatcher on a later dive to free it and fly two fighters at once.",
			"Every third stage is a Glimmer Run: nobody shoots back, so hit all 40 for a 5,000 bonus. Extra fighters at 20,000 and 70,000."],
		"touch": "Drag anywhere to slide the fighter. It fires while your finger is down.",
		"keys": "Left/Right or A/D to move, Space to fire. The mouse moves it too (click to fire).",
		"pad": "Stick or D-pad to move, A to fire."},
	{"id": "shard_storm", "name": "Shard Storm", "style": "Asteroid field", "script": "res://scripts/arcade/games/shard_storm.gd",
		"color": Color(0.4, 0.6, 1.0), "art": Color(1.0, 0.84, 0.3), "layout": "stick", "buttons": ["FIRE", "WARP"],
		"how": ["Fly the Prospector through a storm of crystal shards and smash every one to clear the wave.",
			"Big shards split into two smaller ones: 20, 50 and 100 points. Everything wraps round the edges.",
			"Rustler saucers fly through and shoot back: 200 for a big one, 1,000 for a small one.",
			"WARP jumps you out of a crash, but you might land somewhere worse. Extra ship every 10,000."],
		"touch": "Point the joystick where you want to fly; push it further to thrust. FIRE (hold to keep firing) and WARP on the right.",
		"keys": "Left/Right to turn, Up to thrust, Space to fire (hold to keep firing), Shift or X to warp.",
		"pad": "Left stick points the ship (push further to thrust), or D-pad to turn and thrust. A fires, B warps."},
	{"id": "crystal_crawler", "name": "Crystal Crawler", "style": "Segmented-bug shooter", "script": "res://scripts/arcade/games/crystal_crawler.gd",
		"color": Color(0.45, 1.0, 0.55), "art": Color(0.4, 0.75, 1.0), "layout": "paddle", "buttons": [],
		"how": ["A Star Worm winds down through the crystal field towards your Harvester. Shoot every segment to clear the wave.",
			"Each segment you hit becomes a crystal and splits the worm in two: 100 for a head, 10 for the body.",
			"Skitterbots zigzag through your patch (300 to 900, more when close), Seedpods sow crystals (two hits, 200), Sparkwings charge crystals so the worm dives (1,000).",
			"Crystals take four hits. Lose a Harvester and chipped crystals are mended, 5 points each. Extra Harvester every 12,000."],
		"touch": "Drag anywhere to move the Harvester around its patch. It fires while your finger is down.",
		"keys": "Arrows or WASD to move, Space to fire (hold to keep firing). The mouse moves it too (click to fire).",
		"pad": "Left stick or D-pad to move, A to fire (hold to keep firing)."},
	{"id": "krells_rig", "name": "Krell's Rig", "style": "Ladder platformer", "script": "res://scripts/arcade/games/krells_rig.gd",
		"color": Color(1.0, 0.35, 0.8), "art": Color(1.0, 0.6, 0.25), "layout": "stick", "buttons": ["JUMP"],
		"how": ["Climb Captain Krell up the rig's girders and ladders to rescue Comet, the robot pup, from the Bog Troll.",
			"The Troll rolls fuel drums down at you: jump them (100, more for two at once) or grab a plasma wrench and smash them (300 or 800).",
			"Broken ladders can't be climbed. Don't drop more than a short step. Blue drums light Sparklings in the fuel cell.",
			"Reach Comet before the bonus runs out to win it. The Fuel Rig and the Pump Deck (belts and gaps) take turns."],
		"touch": "Joystick on the left to walk and climb; JUMP on the right.",
		"keys": "Left/Right or A/D to walk, Up/Down or W/S to climb, Space to jump.",
		"pad": "Left stick or D-pad to walk and climb, A to jump."},
	{"id": "orbit_hop", "name": "Orbit Hop", "style": "Road-and-river crossing", "script": "res://scripts/arcade/games/orbit_hop.gd",
		"color": Color(0.45, 1.0, 0.55), "art": Color(0.3, 0.95, 1.0), "layout": "dpad", "buttons": [],
		"how": ["Hop Bleep-0 across six lanes of space traffic to the ledge, then over the meteor stream to the docking bays at the top.",
			"In the stream, ride the comets and rocks: they carry you along, and touching the stream itself (or riding off the edge) loses a robot. Gold-rimmed rocks sink now and then.",
			"Dock in all five bays to finish the orbit (+1,000). A docking is worth 50 plus 10 for each second left; a glimmer bug in a bay adds 200, but keep out of a bay with a snapper.",
			"10 points for each new row. Each robot has 30 seconds. Extra robot every 20,000."],
		"touch": "Swipe (or use the stick) to hop one space; a tap hops forward.",
		"keys": "Arrows or WASD to hop (hold to keep hopping).",
		"pad": "D-pad or left stick to hop (hold to keep hopping)."},
	{"id": "light_lanes", "name": "Light Lanes", "style": "Light cycles", "script": "res://scripts/arcade/games/light_lanes.gd",
		"color": Color(0.3, 0.95, 1.0), "art": Color(1.0, 0.5, 0.2), "layout": "dpad", "buttons": ["BOOST"],
		"how": ["Your light cycle leaves a solid wall of light behind it, and so do the rival riders. Touching any wall, trail or the arena's edge ends a ride.",
			"Turn to box the rivals in: each one out is worth 500, or 750 if it hits your wall. Be the last rider left to clear the round (1,000 and up).",
			"Hold BOOST for a burst of speed; the bar refills when you let go. Each round brings another rival (up to three), faster cycles and a new arena.",
			"1 point for every space you ride. Extra cycle every 15,000."],
		"touch": "Swipe (or use the stick) to turn; hold BOOST for speed.",
		"keys": "Arrows or WASD to turn, hold Space to boost.",
		"pad": "D-pad or left stick to turn, hold A to boost."},
	{"id": "crater_tanks", "name": "Crater Tanks", "style": "Tank battle", "script": "res://scripts/arcade/games/crater_tanks.gd",
		"color": Color(1.0, 0.55, 0.2), "art": Color(0.3, 0.95, 1.0), "layout": "stick", "buttons": ["FIRE"],
		"how": ["Drive your tank round the crater arena and blast every enemy tank to clear it. Rock walls stand firm; rubble walls crumble after two hits.",
			"Shells bounce once off rock, so you can shoot round corners. Pits stop tanks but not shells.",
			"A glowing barrel means a shot is coming: get out of the way. Scouts (100) dart about, Brawlers (200) charge, Snipers (300) keep their distance and shoot fast, Bulwarks (500) take three hits and fire pairs.",
			"Wrecks sometimes leave a crate: S a shield, R rapid fire, + an extra tank. Clearing an arena earns a bonus; extra tank every 10,000."],
		"touch": "Push the stick the way you want to drive (the tank turns to face it; a gentle push turns it on the spot). FIRE shoots straight ahead.",
		"keys": "Arrows or WASD to drive, Space to fire (hold to keep firing).",
		"pad": "Left stick or D-pad to drive, A to fire."},
	{"id": "dome_defense", "name": "Dome Defense", "style": "Missile defense", "script": "res://scripts/arcade/games/dome_defense.gd",
		"color": Color(0.4, 0.7, 1.0), "art": Color(1.0, 0.45, 0.25), "layout": "paddle", "buttons": [],
		"how": ["Meteors are falling on the six domes of your colony. Send interceptors up to meet them: each bursts where you aimed, and anything caught in a burst is blasted, setting off a smaller burst of its own.",
			"Each of the three batteries has 10 interceptors a wave. The nearest one with any left fires, and the middle one's are fastest. A battery that's hit is out until the next wave.",
			"Meteors 25, pink splitters (they break in three) and blue comets 50, saucers that drop meteors 100. Points double from wave 3 and keep rising.",
			"After each wave: 100 for every dome standing and 5 for every interceptor left. Every 10,000 points earns a dome, rebuilt after the wave. The game ends when the last dome falls."],
		"touch": "Tap where you want an interceptor to burst.",
		"keys": "Arrows or WASD to move the crosshair, Space to fire (hold to keep firing). Or point and click with the mouse.",
		"pad": "Left stick or D-pad to move the crosshair, A to fire."},
	{"id": "soft_landing", "name": "Soft Landing", "style": "Lunar landing", "script": "res://scripts/arcade/games/soft_landing.gd",
		"color": Color(0.55, 0.85, 1.0), "art": Color(1.0, 0.84, 0.3), "layout": "stick", "buttons": ["THRUST"],
		"how": ["Turn your lander pod and fire its thruster to set it down on a flat pad. Small pads multiply the points: x1, x2, x3 or x5.",
			"Touch down slowly, level and without sliding: the speeds and tilt at the top turn green when they're safe. Near the ground the view zooms in.",
			"A landing scores 50 x the pad; a smooth one (very slow and level) scores 100 x the pad and gives 60 fuel back. Every 2,000 points a fuel drop adds 150.",
			"One tank of fuel lasts the whole game and a crash costs 150. Each landing flies you on to a new world with its own gravity; some are windy. The game ends when the fuel runs out."],
		"touch": "Push the stick the way you want the pod's nose to point; hold THRUST to fire.",
		"keys": "Left and Right turn, Up or Space fires the thruster, X levels the pod.",
		"pad": "Left stick points the nose (or D-pad Left and Right turn, Up fires), A fires the thruster, B levels the pod."},
	{"id": "plasma_paddles", "name": "Plasma Paddles", "style": "Paddle duel", "script": "res://scripts/arcade/games/plasma_paddles.gd",
		"color": Color(0.3, 0.95, 1.0), "art": Color(1.0, 0.35, 0.8), "layout": "paddle", "buttons": [],
		"how": ["Bat the plasma ball past your rival. First to 7 points wins the match, then a tougher rival steps up. Lose a match and the game is over.",
			"The ball speeds up with every return. Hit it with the paddle's ends to send it off at a steep angle; hit it while your paddle is moving to put spin on it and make it curve.",
			"Points: 10 a return, 100 a point won (more against each new rival), 1,000 a match won (more each match), and 2,000 extra for winning a match 7-0."],
		"touch": "Touch and drag anywhere: your paddle follows your finger up and down.",
		"keys": "Up and Down (or W and S) move your paddle. Or just move the mouse.",
		"pad": "Left stick or D-pad up and down."},
	{"id": "moon_guard", "name": "Moon Guard", "style": "Side-scrolling defender", "script": "res://scripts/arcade/games/moon_guard.gd",
		"color": Color(0.4, 1.0, 0.45), "art": Color(1.0, 0.7, 0.4), "layout": "stick", "buttons": ["FIRE", "BOMB"],
		"how": ["Fly left and right round a small moon and shoot the Grabbers before they carry the colonists away. The radar at the top shows the whole moon: white dots are colonists, and one blinking is being taken.",
			"Shoot a Grabber that has a colonist and they fall: catch them (500) and fly low to set them down (500 more). Dropped from low down they land safely on their own (250); from high up they don't make it.",
			"A Grabber that gets its colonist up to the sky turns into a fast Mutant. Mine Layers (from wave 2) leave floating mines, and a Hunter comes out if a wave drags on. Grabbers and Mutants 150, Hunters 200, Mine Layers 250.",
			"BOMB destroys everything on the screen (3 to start). Colonists still there after a wave score 100 each, rising to 500 by wave 5. An extra ship and bomb every 15,000."],
		"touch": "Push the stick left or right to fly that way (pushing the other way turns you round), up and down to climb and dive. Hold FIRE; BOMB clears the screen.",
		"keys": "Left and Right fly (the other way turns you round), Up and Down climb and dive, Space fires (hold to keep firing), X is the smart bomb.",
		"pad": "Left stick or D-pad to fly, A fires, B is the smart bomb."},
	{"id": "swarm_arena", "name": "Swarm Arena", "style": "Twin-stick arena", "script": "res://scripts/arcade/games/swarm_arena.gd",
		"color": Color(1.0, 0.35, 0.3), "art": Color(0.4, 0.85, 1.0), "layout": "twin", "buttons": [],
		"how": ["Robots fill a sealed arena, wave after wave. Move one way and shoot another: clear every robot to win the wave. Touching a robot or its spark costs a life.",
			"Space pups are stranded in there too. Pick them up: 1,000 for the first in a wave, then 2,000, 3,000, 4,000 and 5,000 for each after that.",
			"Drones (100) shuffle after you. Zappers (150, from wave 2) dart about and spit sparks. Nests (500, 4 hits, from wave 3) build drones. Ironhides (300, 7 hits, from wave 3) get knocked back by every hit and squash any pup they reach.",
			"Electro nodes (25) never move but are deadly to touch; you don't need them to clear a wave. An extra life every 40,000."],
		"touch": "Left thumb: the stick moves you. Right half of the screen: drag to shoot that way.",
		"keys": "WASD or the arrows move; I J K L shoot (or hold the mouse button to shoot at the cursor). Space shoots the way you're moving.",
		"pad": "Left stick moves, right stick shoots that way. A shoots the way you're moving."},
	{"id": "prism_hop", "name": "Prism Hop", "style": "Pyramid hopper", "script": "res://scripts/arcade/games/prism_hop.gd",
		"color": Color(0.55, 0.95, 1.0), "art": Color(1.0, 0.86, 0.3), "layout": "paddle", "buttons": [],
		"how": ["Hop Bip from cube to cube and turn every top to the target colour (shown at the top right). Hop off the edge and you fall, unless a lift disc is waiting there: it carries you back to the top.",
			"Red Bouncers drop in and roll down the pyramid, and a violet egg hatches at the bottom into the Springer, who chases you. Touch either and you lose a life. If the Springer follows you onto a disc it falls off: 500.",
			"A green Frost orb stops everything for 3 seconds (100). From board 3 a purple Smudge hops down undoing tops: catch it for 300.",
			"25 for each top turned. Each board turned scores 1,000 more than the last (up to 5,000), plus 50 for each disc left. Every three boards the rule changes (two hops a top, tops that turn back...). An extra life every 12,000."],
		"touch": "Tap where you want to hop: above and right of Bip hops up-right, and so on. Keep your finger down and Bip keeps hopping towards it.",
		"keys": "Up hops up-right, Right down-right, Down down-left, Left up-left; or hold two arrows for the diagonal between them. A click hops towards the cursor.",
		"pad": "Push the stick the diagonal way to hop (the D-pad works like the arrow keys)."},
	{"id": "core_burrow", "name": "Core Burrow", "style": "Digger", "script": "res://scripts/arcade/games/core_burrow.gd",
		"color": Color(1.0, 0.5, 0.75), "art": Color(1.0, 0.5, 0.15), "layout": "dpad", "buttons": ["PULSE"],
		"how": ["Dig through four layers of moon soil (10 a tile) and clear out every critter to go deeper. Touching a critter costs a life.",
			"PULSE fires a short beam three tiles along your tunnel. Each hit stuns a critter, and three in a row pop it: 200 near the surface, then 300, 400 and 500 deeper down. Scorchers score double.",
			"Dig under a boulder and step aside: it wobbles and drops, crushing whatever is below (1,000 for one, 2,500 for two, more for more). After two boulders fall, a moon crystal appears where you started (400 and up).",
			"Grubs follow your tunnels and, when stuck, drift through the soil as ghostly eyes. Scorchers stop and breathe fire through the soil along their row. The last critter runs for the surface. An extra life every 20,000."],
		"touch": "The stick (or a swipe on the game) digs and walks; PULSE or a tap on the game fires.",
		"keys": "Arrows or WASD dig and walk; Space fires the pulse (hold it to keep firing).",
		"pad": "Left stick or D-pad digs and walks, A fires the pulse."},
	{"id": "moth_riders", "name": "Moth Riders", "style": "Flap jouster", "script": "res://scripts/arcade/games/moth_riders.gd",
		"color": Color(0.72, 0.82, 1.0), "art": Color(0.85, 0.45, 1.0), "layout": "stick", "buttons": ["FLAP"],
		"how": ["FLAP to beat your Moon Moth's wings and rise; let go and you sink. Hold it to keep flapping. Steer left and right; fly off one side and you come back on the other.",
			"Clash with a Dusk Beetle rider and the higher lance wins. Come down on one to unseat it (Skimmer 500, Raider 750, Dread 1,500). If its lance is higher, you lose a moth. Level lances bounce apart.",
			"An unseated rider drops a cocoon: grab it for 250, then 500, 750 and 1,000 in a row (+500 if you catch it in the air). Leave it and it hatches, and a beetle carries the larva off as a tougher rider.",
			"From wave 2 the spark geysers in the floor glow, then erupt. Every fifth wave is a cocoon wave. Clear a wave without losing a moth for 2,000. An extra moth every 30,000."],
		"touch": "The stick steers (push it up to flap); FLAP or a tap on the game flaps.",
		"keys": "Left and right (or A and D) steer; Space, Up or W flaps (hold to keep flapping).",
		"pad": "Left stick or D-pad steers; A or up flaps."},
	{"id": "vortex_rim", "name": "Vortex Rim", "style": "Tube shooter", "script": "res://scripts/arcade/games/vortex_rim.gd",
		"color": Color(0.35, 0.95, 1.0), "art": Color(1.0, 0.35, 0.85), "layout": "paddle", "buttons": ["FIRE", "ZAP"],
		"how": ["Your saucer rides the rim of a neon tube. Climbers come up its lanes from the far end: shoot down your lane to stop them (Crawler 150, Hopper 150, Splitter 100, Sparker 250).",
			"Hoppers jump from lane to lane (you can't hit one mid-jump). A Splitter bursts into two Hoppers. A Sparker stops partway and sends sparks up its lane: shoot them (25) or keep out of that lane.",
			"Anything that reaches the rim scuttles along it towards you and grabs you if it stays in your lane, so shoot it as it arrives. ZAP clears every climber, once a tube.",
			"Clear a tube for a bonus (500, rising 250 a tube) and warp to the next shape. An extra saucer every 30,000."],
		"touch": "Hold a finger on the game: the saucer slides to the lane nearest it and fires. ZAP button to zap.",
		"keys": "Arrows or WASD slide along the rim the way you press; Space fires (hold it); X zaps. Or point with the mouse and hold the button to fire.",
		"pad": "Left stick points to a lane (or the D-pad slides); A fires, B zaps."},
	{"id": "galaxy_flip", "name": "Galaxy Flip", "style": "Pinball", "kind": "table", "script": "res://scripts/arcade/games/galaxy_flip.gd",
		"color": Color(1.0, 0.35, 0.8), "art": Color(1.0, 0.84, 0.3), "layout": "flippers", "buttons": ["LAUNCH"],
		"how": ["Reach 20,000 points in one game to win, then keep going for a high score.",
			"Points come from the planet bumpers, the U-F-O and STAR targets, the Warp ramp and the Comet spinner.",
			"Knock down all four STAR targets to light the Mothership lock. Lock two balls for multiball: double points, 5,000 ramp jackpots.",
			"Your ball is saved for the first 25 seconds, tractor beams kick balls back out of the outlanes, and ramps earn extra balls."],
		"touch": "Tap the left or right half of the screen for each flipper. Hold LAUNCH, then let go to shoot the ball.",
		"keys": "Left flipper: Z, Left arrow or Shift. Right flipper: /, Right arrow or M. Hold Space, let go to launch.",
		"pad": "Left and right shoulders or triggers flip. Hold A, let go to launch."},
	{"id": "crystal_crusher", "name": "Crystal Crusher", "style": "Brick breaker", "script": "res://scripts/arcade/games/crystal_crusher.gd",
		"color": Color(0.72, 0.45, 1.0), "art": Color(0.3, 0.95, 1.0), "layout": "paddle", "buttons": [],
		"how": ["Bounce the plasma orb off your saucer to shatter every crystal in the sector.",
			"Blue crystals break in one hit, violet in two, gold in three. Steel never breaks.",
			"Catch falling capsules: W wide saucer, T triple orb, C catch, L lasers, S slow orb, + extra saucer.",
			"Where the orb meets your saucer sets its angle. Don't let it fall past you!"],
		"touch": "Drag anywhere to slide the saucer. Tap to launch; hold to fire lasers.",
		"keys": "Left/Right or A/D to move, Space to launch and fire. The mouse moves it too (click to launch).",
		"pad": "Stick or D-pad to move, A to launch and fire."},
]


static func all() -> Array:
	return GAMES


static func ids() -> Array:
	var out: Array = []
	for g: Dictionary in GAMES:
		out.append(g.id)
	return out


static func has(id: String) -> bool:
	return not get_def(id).is_empty()


static func get_def(id: String) -> Dictionary:
	for g: Dictionary in GAMES:
		if g.id == id:
			return g
	return {}


## A new game node for this id (not yet set up).
static func make(id: String) -> ArcadeGame:
	var d := get_def(id)
	if d.is_empty():
		return null
	var s: GDScript = load(String(d.script))
	var g: ArcadeGame = s.new()
	g.game_id = id
	g.name = "Game_" + id
	return g

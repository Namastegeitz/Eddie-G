extends ArcadeGame
## Crater Tanks (tank battle style). Drive your tank round a crater arena and
## blast every enemy tank to clear it. Rock walls stand firm and shells bounce
## off them once; rubble walls crumble; pits stop tanks but not shells. Each
## enemy type fights its own way. The tanks, arenas and look are this game's own.

const VW := 320.0
const VH := 240.0
const TILE := 10.0
const COLS := 32
const ROWS := 22
const TOP := 20.0
const FLOOR := 0
const ROCK := 1
const RUBBLE := 2
const PIT := 3
const TANK_R := 4.4
const SHELL_R := 1.4
const SHELL_SPEED := 150.0
const SPEED := 52.0
const TURN := 7.0
const FIRE_COOL := 0.32
const EXTRA_AT := 10000
const KINDS := {
	"scout": {"speed": 56.0, "hp": 1, "pts": 100, "cool": 2.2, "shell": 105.0, "turn": 6.0, "color": Color(0.45, 1.0, 0.45)},
	"brawler": {"speed": 40.0, "hp": 1, "pts": 200, "cool": 1.4, "shell": 115.0, "turn": 4.5, "color": Color(1.0, 0.55, 0.2)},
	"sniper": {"speed": 34.0, "hp": 1, "pts": 300, "cool": 1.15, "shell": 150.0, "turn": 3.5, "color": Color(0.78, 0.5, 1.0)},
	"bulwark": {"speed": 22.0, "hp": 3, "pts": 500, "cool": 2.1, "shell": 105.0, "turn": 2.4, "color": Color(1.0, 0.35, 0.35)},
}
const ARENAS := [
	{"name": "DUST BOWL", "rows": [
		"################################",
		"#...E..........E...........E...#",
		"#..............................#",
		"#....++++..............++++....#",
		"#....+....................+....#",
		"#....+.......######.......+....#",
		"#..........oo......oo..........#",
		"#..........oo......oo..........#",
		"#..##......................##..#",
		"#..##.......++++++++.......##..#",
		"#...........+......+...........#",
		"#...........+......+...........#",
		"#..##.......++++++++.......##..#",
		"#..##......................##..#",
		"#..........oo......oo..........#",
		"#..........oo......oo..........#",
		"#....+.......######.......+....#",
		"#....+....................+....#",
		"#....++++..............++++....#",
		"#..............................#",
		"#..............P...............#",
		"################################",
	]},
	{"name": "TWIN CRATERS", "rows": [
		"################################",
		"#...E..........E...........E...#",
		"#..............................#",
		"#..ooo....++........++....ooo..#",
		"#.ooooo...++........++...ooooo.#",
		"#.ooooo..................ooooo.#",
		"#..ooo.....##########.....ooo..#",
		"#..........#........#..........#",
		"#+++.......#........#.......+++#",
		"#..+........................+..#",
		"#..+.....oo..........oo.....+..#",
		"#..+.....oo..........oo.....+..#",
		"#..+........................+..#",
		"#+++.......#........#.......+++#",
		"#..........#........#..........#",
		"#..ooo.....##########.....ooo..#",
		"#.ooooo..................ooooo.#",
		"#.ooooo...++........++...ooooo.#",
		"#..ooo....++........++....ooo..#",
		"#..............................#",
		"#..............P...............#",
		"################################",
	]},
	{"name": "RUBBLE MAZE", "rows": [
		"################################",
		"#...E..........E...........E...#",
		"#..+++..+++..++++++..+++..+++..#",
		"#..+.....+............+.....+..#",
		"#..+..##.+..##....##..+.##..+..#",
		"#.....##.....##..##.....##.....#",
		"#.+++....+++........+++....+++.#",
		"#...+......+........+......+...#",
		"#.#.+..##..+..#..#..+..##..+.#.#",
		"#.#....##..............##....#.#",
		"#.#..+++..oo..++++..oo..+++..#.#",
		"#.#..+++..oo..++++..oo..+++..#.#",
		"#.#....##..............##....#.#",
		"#.#.+..##..+..#..#..+..##..+.#.#",
		"#...+......+........+......+...#",
		"#.+++....+++........+++....+++.#",
		"#.....##.....##..##.....##.....#",
		"#..+..##.+..##....##..+.##..+..#",
		"#..+.....+............+.....+..#",
		"#..+++..+++..++++++..+++..+++..#",
		"#..............P...............#",
		"################################",
	]},
	{"name": "RIM FORT", "rows": [
		"################################",
		"#...E..........E...........E...#",
		"#..............................#",
		"#..######...########...######..#",
		"#..#........................#..#",
		"#..#..oo................oo..#..#",
		"#..#..oo...++++..++++...oo..#..#",
		"#..........+........+..........#",
		"#....###...+........+...###....#",
		"#....#....................#....#",
		"#....#...oooo......oooo...#....#",
		"#....#...oooo......oooo...#....#",
		"#....#....................#....#",
		"#....###...+........+...###....#",
		"#..........+........+..........#",
		"#..#..oo...++++..++++...oo..#..#",
		"#..#..oo................oo..#..#",
		"#..#........................#..#",
		"#..######...########...######..#",
		"#..............................#",
		"#..............P...............#",
		"################################",
	]},
]

var tiles := PackedByteArray()
var rubble_hp := PackedByteArray()
var arena := 0
var pads: Array = []                   # enemy spawn tiles
var home := Vector2i.ZERO              # your spawn tile
var me := {}                           # {p, a, alive, shield, cool, rapid, v}
var foes: Array = []                   # {kind, p, a, hp, cool, warp, hit_t, v, goal, wander, think, id}
var shells: Array = []                 # {p, v, bounces, mine, life, owner}
var crates: Array = []                 # {p, kind, t}
var queue: Array = []                  # enemy kinds still to come this wave
var spawn_t := 0.0
var state := "intro"                   # intro / play / clear / out
var state_t := 0.0
var respawn_t := 0.0
var flow := PackedInt32Array()         # steps to your tile (enemy tanks follow it)
var flow_t := 0.0
var hunt := PackedInt32Array()         # steps to the nearest enemy (the bot follows it)
var hunt_t := 0.0
var next_extra := EXTRA_AT
var kills := 0
var _next_id := 1
var parts: Array = []
var rings: Array = []
var _art: Node2D = null


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)          # the arena art (a cached child) paints it


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "ARENA %d" % level, "TANKS %d" % kills]


func over_line() -> String:
	return "%d tanks blasted  ·  arena %d" % [kills, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	kills = 0
	if _art == null:
		_art = TankArt.new()
		_art.g = self
		_art.show_behind_parent = true
		add_child(_art)
	_start_wave()


func _start_wave() -> void:
	arena = (level - 1) % ARENAS.size()
	_load_arena()
	queue.clear()
	var n := 6 + 2 * mini(level - 1, 5)
	for k in n:
		queue.append(_pick_kind())
	foes.clear()
	shells.clear()
	crates.clear()
	parts.clear()
	rings.clear()
	_spawn_me()
	flow_t = 0.0
	hunt_t = 0.0
	spawn_t = 0.4
	state = "intro"
	state_t = 1.6
	sfx("level")


func _load_arena() -> void:
	var rows: Array = ARENAS[arena].rows
	tiles.resize(COLS * ROWS)
	rubble_hp.resize(COLS * ROWS)
	rubble_hp.fill(0)
	pads.clear()
	for r in ROWS:
		var line: String = rows[r]
		for c in COLS:
			var v := FLOOR
			match line[c]:
				"#":
					v = ROCK
				"+":
					v = RUBBLE
					rubble_hp[r * COLS + c] = 2
				"o":
					v = PIT
				"E":
					pads.append(Vector2i(c, r))
				"P":
					home = Vector2i(c, r)
			tiles[r * COLS + c] = v
	if _art:
		_art.queue_redraw()


func _pick_kind() -> String:
	var w := {"scout": 4.0, "brawler": 3.0, "sniper": 0.0, "bulwark": 0.0}
	if level >= 2:
		w.sniper = 2.0 + 0.3 * float(level)
	if level >= 3:
		w.bulwark = 1.0 + 0.25 * float(level)
	var total := 0.0
	for k in w:
		total += float(w[k])
	var x := rng.randf() * total
	for k in w:
		x -= float(w[k])
		if x <= 0.0:
			return String(k)
	return "scout"


func _spawn_me() -> void:
	me = {"p": center(home), "a": -PI * 0.5, "alive": true, "shield": 2.5, "cool": 0.0, "rapid": 0.0, "v": Vector2.ZERO}


# ---------------------------------------------------------------- the grid
func center(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * TILE, TOP + (float(c.y) + 0.5) * TILE)


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floorf(p.x / TILE)), int(floorf((p.y - TOP) / TILE)))


func tile(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
		return ROCK
	return tiles[c.y * COLS + c.x]


func tile_at(p: Vector2) -> int:
	return tile(cell_of(p))


## Can a shell or a line of sight pass? (Pits don't block.)
func open_for_shells(c: Vector2i) -> bool:
	var v := tile(c)
	return v == FLOOR or v == PIT


func los(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(d.length() / 3.0) + 1
	for k in range(1, n):
		if not open_for_shells(cell_of(a + d * (float(k) / float(n)))):
			return false
	return true


## Steps from every tile to `goal` (rubble counts as passable: tanks blast through it).
func _flow_to(goals: Array, out: PackedInt32Array) -> PackedInt32Array:
	out.resize(COLS * ROWS)
	out.fill(9999)
	var q: Array = []
	for gc: Vector2i in goals:
		if tile(gc) != ROCK and tile(gc) != PIT:
			out[gc.y * COLS + gc.x] = 0
			q.append(gc)
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		var dist := out[c.y * COLS + c.x] + 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			var v := tile(n)
			if v == ROCK or v == PIT:
				continue
			var i := n.y * COLS + n.x
			if out[i] > dist:
				out[i] = dist
				q.append(n)
	return out


## The next tile to head for, downhill on a flow field.
func _downhill(f: PackedInt32Array, p: Vector2) -> Vector2i:
	var c := cell_of(p)
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS or f.size() != COLS * ROWS:
		return c
	var best := c
	var bv := f[c.y * COLS + c.x]
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := c + d
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		var v := f[n.y * COLS + n.x]
		if v < bv:
			bv = v
			best = n
	return best


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	match state:
		"intro":
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			_play(dt, inp)
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_start_wave()
		"out":
			state_t -= dt
			if state_t <= 0.0:
				game_over()


func _play(dt: float, inp: ArcadeInput) -> void:
	if bool(me.alive):
		flow_t -= dt
		if flow_t <= 0.0:
			flow_t = 0.4
			flow = _flow_to([cell_of(me.p)], flow)
	_drive_me(dt, inp)
	_spawn(dt)
	for f in foes:
		_foe(f, dt)
	_separate()
	_move_shells(dt)
	_tick_crates(dt)
	if not bool(me.alive):
		respawn_t -= dt
		if respawn_t <= 0.0:
			if lives > 0:
				_spawn_me()
				flow_t = 0.0
			else:
				state = "out"
				state_t = 0.6
				return
	if queue.is_empty() and foes.is_empty():
		var bonus := 500 + 250 * level
		add_score(bonus)
		popup("ARENA CLEAR  +%s" % UiKit.num(bonus), Vector2(VW * 0.5, VH * 0.45), GOLD, 2.0)
		sfx("win")
		state = "clear"
		state_t = 2.2
		_check_extra()


func _drive_me(dt: float, inp: ArcadeInput) -> void:
	if not bool(me.alive):
		return
	me.shield = maxf(float(me.shield) - dt, 0.0)
	me.rapid = maxf(float(me.rapid) - dt, 0.0)
	me.cool = float(me.cool) - dt
	var before: Vector2 = me.p
	var d := inp.dir
	if d.length() > 0.12:
		var want := d.angle()
		me.a = _turn_to(float(me.a), want, TURN * dt)
		var diff := absf(angle_difference(float(me.a), want))
		var drive := clampf(d.length(), 0.0, 1.0) * clampf(cos(diff) * 1.4 - 0.4, 0.0, 1.0)
		me.p = _push_out(Vector2(me.p) + Vector2.from_angle(float(me.a)) * SPEED * drive * dt)
	me.v = (Vector2(me.p) - before) / dt
	var most := 3 if float(me.rapid) > 0.0 else 2
	if inp.a and float(me.cool) <= 0.0 and _shells_of(-1) < most:
		var fast := float(me.rapid) > 0.0
		_fire(me.p, float(me.a), SHELL_SPEED * (1.35 if fast else 1.0), true, -1)
		me.cool = FIRE_COOL * (0.6 if fast else 1.0)
		sfx("shoot", 1.0, -4.0)


func _turn_to(a: float, b: float, step: float) -> float:
	return a + clampf(angle_difference(a, b), -step, step)


## Tanks can't go into rock, rubble or pits: push a tank's circle back out.
func _push_out(p: Vector2) -> Vector2:
	for it in 2:
		var c0 := int(floorf((p.x - TANK_R) / TILE))
		var c1 := int(floorf((p.x + TANK_R) / TILE))
		var r0 := int(floorf((p.y - TOP - TANK_R) / TILE))
		var r1 := int(floorf((p.y - TOP + TANK_R) / TILE))
		for r in range(r0, r1 + 1):
			for c in range(c0, c1 + 1):
				if tile(Vector2i(c, r)) == FLOOR:
					continue
				var rect := Rect2(float(c) * TILE, TOP + float(r) * TILE, TILE, TILE)
				var q := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
				var dv := p - q
				var dist := dv.length()
				if dist < TANK_R:
					if dist > 0.001:
						p = q + dv / dist * TANK_R
					else:
						p.y = rect.position.y - TANK_R
	return p


func _separate() -> void:
	var all: Array = []
	if bool(me.alive):
		all.append(me)
	for f in foes:
		if float(f.warp) <= 0.0:
			all.append(f)
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			var d: Vector2 = Vector2(b.p) - Vector2(a.p)
			var l := d.length()
			if l < TANK_R * 2.0 and l > 0.001:
				var push := d / l * (TANK_R * 2.0 - l) * 0.5
				a.p = _push_out(Vector2(a.p) - push)
				b.p = _push_out(Vector2(b.p) + push)


func _fire(from: Vector2, a: float, spd: float, mine: bool, owner: int) -> void:
	var dirv := Vector2.from_angle(a)
	var p := from + dirv * (TANK_R + 2.0)
	if not open_for_shells(cell_of(p)):
		# Right against a wall: the shell hits it at once.
		_shell_hits_wall({"p": p, "v": dirv * spd, "bounces": 0, "mine": mine, "life": 0.0, "owner": owner}, cell_of(p))
		return
	shells.append({"p": p, "v": dirv * spd, "bounces": 1, "mine": mine, "life": 2.6, "owner": owner})


func _shells_of(owner: int) -> int:
	var n := 0
	for s in shells:
		if int(s.owner) == owner:
			n += 1
	return n


func _move_shells(dt: float) -> void:
	var i := shells.size() - 1
	while i >= 0:
		if i >= shells.size():
			i -= 1
			continue
		var s: Dictionary = shells[i]
		s.life = float(s.life) - dt
		if float(s.life) <= 0.0:
			shells.remove_at(i)
			i -= 1
			continue
		var p: Vector2 = s.p
		var np := p + Vector2(s.v) * dt
		var nc := cell_of(np)
		if not open_for_shells(nc):
			if tile(nc) == RUBBLE or int(s.bounces) <= 0:
				_shell_hits_wall(s, nc)
				shells.remove_at(i)
				i -= 1
				continue
			# Rock: bounce once.
			var v: Vector2 = s.v
			var flipped := false
			if not open_for_shells(cell_of(Vector2(np.x, p.y))):
				v.x = -v.x
				flipped = true
			if not open_for_shells(cell_of(Vector2(p.x, np.y))):
				v.y = -v.y
				flipped = true
			if not flipped:
				v = -v
			s.v = v
			s.bounces = int(s.bounces) - 1
			_spark(p, Color(1.0, 0.9, 0.6), 4)
			sfx("bounce", 1.5, -12.0)
			i -= 1
			continue
		s.p = np
		if _shell_hits_tank(s):
			shells.remove_at(i)
		i -= 1
	_shells_meet()


func _shell_hits_wall(s: Dictionary, c: Vector2i) -> void:
	var at: Vector2 = s.p
	if tile(c) == RUBBLE:
		var k := c.y * COLS + c.x
		rubble_hp[k] = rubble_hp[k] - 1
		_spark(at, Color(0.85, 0.6, 0.35), 8)
		if rubble_hp[k] <= 0:
			tiles[k] = FLOOR
			_spark(center(c), Color(0.7, 0.5, 0.3), 14)
			if bool(s.mine):
				add_score(10)
			sfx("pop", 0.8, -6.0)
			flow_t = 0.0
			hunt_t = 0.0
		else:
			sfx("hit", 0.7, -8.0)
	else:
		_spark(at, Color(1.0, 0.9, 0.6), 5)


func _shell_hits_tank(s: Dictionary) -> bool:
	var p: Vector2 = s.p
	if bool(s.mine):
		for f in foes:
			if float(f.warp) > 0.0:
				continue
			if p.distance_to(Vector2(f.p)) < TANK_R + SHELL_R:
				_hit_foe(f)
				return true
		return false
	if bool(me.alive) and p.distance_to(Vector2(me.p)) < TANK_R + SHELL_R:
		if float(me.shield) > 0.0:
			_spark(p, CYAN, 8)
			sfx("bounce", 0.8, -8.0)
		else:
			_lose_tank()
		return true
	return false


## Shells from opposite sides that meet knock each other out.
func _shells_meet() -> void:
	var gone := {}
	for i in shells.size():
		var a: Dictionary = shells[i]
		if not bool(a.mine) or gone.has(i):
			continue
		for j in shells.size():
			var b: Dictionary = shells[j]
			if gone.has(j) or bool(b.mine):
				continue
			if Vector2(a.p).distance_to(Vector2(b.p)) < 4.0:
				gone[i] = true
				gone[j] = true
				_spark(Vector2(a.p), WHITE, 6)
				break
	if gone.is_empty():
		return
	var keep: Array = []
	for i in shells.size():
		if not gone.has(i):
			keep.append(shells[i])
	shells = keep


func _hit_foe(f: Dictionary) -> void:
	f.hp = int(f.hp) - 1
	f.hit_t = 0.15
	var k: Dictionary = KINDS[f.kind]
	if int(f.hp) > 0:
		_spark(Vector2(f.p), k.color, 8)
		sfx("hit")
		return
	foes.erase(f)
	kills += 1
	add_score(int(k.pts), Vector2(f.p) + Vector2(0, -8), k.color)
	_burst(Vector2(f.p), k.color, 26)
	rings.append({"p": f.p, "t": 0.45, "c": k.color})
	sfx("boom")
	if not reduced:
		shake(1.6, 0.2)
	if rng.randf() < 0.18:
		var kind := "life" if rng.randf() < 0.15 else ("shield" if rng.randf() < 0.5 else "rapid")
		crates.append({"p": f.p, "kind": kind, "t": 10.0})
	_check_extra()


func _lose_tank() -> void:
	me.alive = false
	lives -= 1
	respawn_t = 1.8
	_burst(Vector2(me.p), CYAN, 30)
	rings.append({"p": me.p, "t": 0.6, "c": CYAN})
	sfx("die")
	flash(RED, 0.2)
	if not reduced:
		shake(3.0, 0.4)


func _check_extra() -> void:
	if score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA TANK!", Vector2(VW * 0.5, VH * 0.6), GREEN, 1.5)


func _tick_crates(dt: float) -> void:
	for i in range(crates.size() - 1, -1, -1):
		var c: Dictionary = crates[i]
		c.t = float(c.t) - dt
		if float(c.t) <= 0.0:
			crates.remove_at(i)
			continue
		if bool(me.alive) and Vector2(c.p).distance_to(Vector2(me.p)) < 8.0:
			match String(c.kind):
				"shield":
					me.shield = 6.0
					popup("SHIELD", Vector2(c.p) + Vector2(0, -8), CYAN, 1.0)
				"rapid":
					me.rapid = 10.0
					popup("RAPID FIRE", Vector2(c.p) + Vector2(0, -8), GOLD, 1.0)
				"life":
					lives += 1
					popup("EXTRA TANK!", Vector2(c.p) + Vector2(0, -8), GREEN, 1.0)
			sfx("powerup")
			crates.remove_at(i)


# ---------------------------------------------------------------- enemy tanks
func on_field() -> int:
	return 2 + mini(int(float(level) * 0.5), 3)


func _spawn(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0.0 or queue.is_empty() or foes.size() >= on_field():
		return
	var start := rng.randi() % pads.size()
	for k in pads.size():
		var pad: Vector2i = pads[(start + k) % pads.size()]
		var at := center(pad)
		var free := not (bool(me.alive) and at.distance_to(Vector2(me.p)) < 16.0)
		for f in foes:
			if at.distance_to(Vector2(f.p)) < 12.0:
				free = false
		if free:
			var kind: String = queue.pop_front()
			var kd: Dictionary = KINDS[kind]
			foes.append({"kind": kind, "p": at, "a": PI * 0.5, "hp": int(kd.hp), "cool": float(kd.cool) * 0.8,
				"warp": 0.9, "hit_t": 0.0, "v": Vector2.ZERO, "goal": Vector2i(-1, -1), "wander": PackedInt32Array(),
				"think": 0.0, "id": _next_id, "charge": 0.0})
			_next_id += 1
			sfx("warp", 1.2, -8.0)
			spawn_t = 1.6 - 0.1 * float(mini(level - 1, 6))
			return


func _foe(f: Dictionary, dt: float) -> void:
	if float(f.warp) > 0.0:
		f.warp = float(f.warp) - dt
		return
	f.hit_t = maxf(float(f.hit_t) - dt, 0.0)
	f.cool = float(f.cool) - dt
	var k: Dictionary = KINDS[f.kind]
	# Charging a shot: it holds still with its barrel glowing, then fires.
	if float(f.charge) > 0.0:
		f.charge = float(f.charge) - dt
		f.v = Vector2.ZERO
		if float(f.charge) <= 0.0:
			f.charge = 0.0
			if String(f.kind) == "bulwark":
				_fire(f.p, float(f.a) - 0.12, float(k.shell), false, int(f.id))
				_fire(f.p, float(f.a) + 0.12, float(k.shell), false, int(f.id))
			else:
				_fire(f.p, float(f.a), float(k.shell), false, int(f.id))
			f.cool = float(k.cool) * (1.0 - 0.06 * float(mini(level - 1, 6))) * rng.randf_range(0.85, 1.15)
			sfx("laser", 0.7, -10.0)
		return
	var p: Vector2 = f.p
	var alive := bool(me.alive)
	var to_me: Vector2 = (Vector2(me.p) - p) if alive else Vector2.ZERO
	var dist := to_me.length()
	var see := alive and los(p, me.p)
	var want := float(f.a)
	var drive := 0.0
	var aim := false
	match String(f.kind):
		"scout":
			# Darts between spots, shooting when it happens to line up.
			f.think = float(f.think) - dt
			var wf: PackedInt32Array = f.wander
			if float(f.think) <= 0.0 or wf.is_empty() or cell_of(p) == Vector2i(f.goal):
				f.think = rng.randf_range(2.5, 4.5)
				var gc := _random_floor()
				if alive and rng.randf() < 0.5:
					gc = cell_of(me.p)
				f.goal = gc
				wf = _flow_to([gc], PackedInt32Array())
				f.wander = wf
			want = (center(_downhill(wf, p)) - p).angle()
			drive = 1.0
			aim = see and absf(angle_difference(float(f.a), to_me.angle())) < 0.2
		"brawler":
			# Charges straight at you, blasting rubble in the way.
			if see and dist < 130.0:
				want = to_me.angle()
				drive = 1.0 if dist > 50.0 else 0.0
				aim = true
			elif not flow.is_empty():
				want = (center(_downhill(flow, p)) - p).angle()
				drive = 1.0
		"sniper":
			# Keeps its distance and shoots fast.
			if see and dist >= 55.0 and dist <= 170.0:
				var lead: Vector2 = Vector2(me.p) + Vector2(me.v) * (dist / float(k.shell)) * 0.6
				want = (lead - p).angle()
				aim = true
			elif see and dist < 55.0 and not flow.is_empty():
				# Too close: back off uphill.
				want = (p - Vector2(me.p)).angle()
				drive = 1.0
			elif not flow.is_empty():
				want = (center(_downhill(flow, p)) - p).angle()
				drive = 1.0
		"bulwark":
			# Rolls in slowly and fires a pair.
			if see and dist < 150.0:
				want = to_me.angle()
				drive = 1.0 if dist > 60.0 else 0.0
				aim = true
			elif not flow.is_empty():
				want = (center(_downhill(flow, p)) - p).angle()
				drive = 1.0
	# Rubble right ahead: blast it.
	var ahead := cell_of(p + Vector2.from_angle(want) * (TANK_R + 4.0))
	var blast := tile(ahead) == RUBBLE and drive > 0.0
	if blast:
		aim = true
	f.a = _turn_to(float(f.a), want, float(k.turn) * dt)
	var diff := absf(angle_difference(float(f.a), want))
	var before := p
	if drive > 0.0 and not blast:
		f.p = _push_out(p + Vector2.from_angle(float(f.a)) * float(k.speed) * drive * clampf(cos(diff) * 1.4 - 0.4, 0.0, 1.0) * dt)
	f.v = (Vector2(f.p) - before) / dt
	var most := 2 if String(f.kind) == "bulwark" else 1
	if aim and diff < 0.1 and float(f.cool) <= 0.0 and _shells_of(int(f.id)) < most:
		f.charge = tell()


## How long an enemy's barrel glows before it fires (shorter in later arenas).
func tell() -> float:
	return 0.4 - 0.03 * float(mini(level - 1, 6))


func _random_floor() -> Vector2i:
	for tries in 40:
		var c := Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(1, ROWS - 2))
		if tile(c) == FLOOR:
			return c
	return home


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Dodges shells coming its way, shoots any enemy it can see (leading it),
## and otherwise drives towards the nearest one, blasting rubble on the way.
func bot(inp: ArcadeInput) -> void:
	if state != "play" or not bool(me.alive):
		return
	var p: Vector2 = me.p
	var dodge := _dodge_dir()
	if dodge != Vector2.ZERO:
		inp.dir = dodge
		inp.analog = true
		return
	# A crate close by.
	for c in crates:
		if Vector2(c.p).distance_to(p) < 50.0 and los(p, c.p):
			inp.dir = (Vector2(c.p) - p).normalized()
			inp.analog = true
			return
	var target: Dictionary = {}
	var bd := INF
	for f in foes:
		if float(f.warp) > 0.0:
			continue
		var d := p.distance_to(Vector2(f.p))
		if d < bd and los(p, f.p):
			bd = d
			target = f
	if not target.is_empty():
		var lead: Vector2 = Vector2(target.p) + Vector2(target.v) * (bd / SHELL_SPEED)
		var want := (lead - p).angle()
		inp.dir = Vector2.from_angle(want) * (0.15 if bd < 70.0 else 0.35)
		inp.analog = true
		if absf(angle_difference(float(me.a), want)) < 0.08:
			inp.a = true
		return
	hunt_t -= STEP
	if hunt_t <= 0.0 or hunt.is_empty():
		hunt_t = 0.5
		var goals: Array = []
		for f in foes:
			goals.append(cell_of(f.p))
		if goals.is_empty():
			for pad: Vector2i in pads:
				goals.append(pad + Vector2i(0, 2))
		hunt = _flow_to(goals, hunt)
	var next := _downhill(hunt, p)
	var to := center(next) - p
	if tile(next) == RUBBLE:
		inp.dir = to.normalized() * 0.3
		if absf(angle_difference(float(me.a), to.angle())) < 0.1:
			inp.a = true
	elif to.length() > 0.5:
		inp.dir = to.normalized()
	inp.analog = true


## A way out of the path of a shell that's about to hit, or of a glowing
## barrel aimed this way (or ZERO).
func _dodge_dir() -> Vector2:
	var p: Vector2 = me.p
	var threats: Array = []
	for s in shells:
		if not bool(s.mine):
			threats.append([Vector2(s.p), Vector2(s.v)])
	for f in foes:
		if float(f.charge) > 0.0 and los(Vector2(f.p), p):
			var fv := Vector2.from_angle(float(f.a)) * float(KINDS[f.kind].shell)
			threats.append([Vector2(f.p), fv])
	for th: Array in threats:
		var sp: Vector2 = th[0]
		var v: Vector2 = th[1]
		var rel: Vector2 = p - sp
		var tt := rel.dot(v) / v.length_squared()
		if tt < 0.0 or tt > 0.75:
			continue
		var closest: Vector2 = sp + v * tt
		var miss := p.distance_to(closest)
		if miss < TANK_R + 4.0:
			var side := Vector2(-v.y, v.x).normalized()
			if (p - closest).dot(side) < 0.0:
				side = -side
			if tile_at(p + side * 9.0) != FLOOR:
				side = -side
			return side
	return Vector2.ZERO


# ---------------------------------------------------------------- sparks
func _spark(at: Vector2, c: Color, n: int) -> void:
	_burst(at, c, n, 30.0)


func _burst(at: Vector2, c: Color, n: int, spd := 70.0) -> void:
	if parts.size() > 220:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(0.2, 1.0) * spd, "t": rng.randf_range(0.25, 0.7), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.9
		i -= 1
	for j in range(rings.size() - 1, -1, -1):
		rings[j].t = float(rings[j].t) - dt
		if float(rings[j].t) <= 0.0:
			rings.remove_at(j)


# ---------------------------------------------------------------- drawing
## The floor, rock and pits: drawn once per arena into the art child.
func draw_arena(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.01, 0.04))
	ci.draw_rect(Rect2(0, TOP, VW, float(ROWS) * TILE), Color(0.13, 0.09, 0.12))
	# Little craters all over the floor.
	var r := RandomNumberGenerator.new()
	r.seed = 77 + arena
	for k in 70:
		var at := Vector2(r.randf_range(10.0, VW - 10.0), r.randf_range(TOP + 10.0, VH - 10.0))
		var rad := r.randf_range(2.0, 7.0)
		ci.draw_circle(at, rad, Color(0.09, 0.06, 0.09))
		ci.draw_arc(at, rad, PI * 1.1, PI * 1.9, 10, Color(0.24, 0.17, 0.2), 0.8)
	for row in ROWS:
		for c in COLS:
			var v := tiles[row * COLS + c]
			var rect := Rect2(float(c) * TILE, TOP + float(row) * TILE, TILE, TILE)
			if v == ROCK:
				ci.draw_rect(rect, Color(0.32, 0.27, 0.36))
				ci.draw_rect(Rect2(rect.position, Vector2(TILE, 2.0)), Color(0.5, 0.45, 0.58))
				ci.draw_rect(Rect2(rect.position + Vector2(0, TILE - 2.0), Vector2(TILE, 2.0)), Color(0.18, 0.15, 0.22))
				ci.draw_rect(rect, Color(0.62, 0.5, 0.9, 0.35), false, 0.6)
			elif v == PIT:
				ci.draw_rect(rect, Color(0.0, 0.0, 0.02))
				ci.draw_rect(rect.grow(-2.0), Color(0.05, 0.02, 0.12))
				ci.draw_circle(rect.get_center(), 1.0, Color(0.4, 0.3, 0.9, 0.4))
	for pad: Vector2i in pads:
		var at := center(pad)
		ci.draw_arc(at, 6.0, 0.0, TAU, 20, Color(1.0, 0.4, 0.4, 0.45), 1.0)
		ci.draw_arc(at, 3.0, 0.0, TAU, 12, Color(1.0, 0.4, 0.4, 0.3), 0.8)
	var hc := center(home)
	ci.draw_rect(Rect2(hc - Vector2(7, 7), Vector2(14, 14)), Color(0.3, 0.95, 1.0, 0.35), false, 1.0)


func draw_game() -> void:
	if _art:
		var off := Vector2.ZERO
		if _shake > 0.0 and not reduced:
			off = Vector2(sin(t * 91.0), cos(t * 73.0)) * _shake_amt * (_shake / 0.3)
		_art.position = off
	# Rubble.
	for i in tiles.size():
		if tiles[i] != RUBBLE:
			continue
		@warning_ignore("integer_division")
		var row := i / COLS
		var c := i % COLS
		var rect := Rect2(float(c) * TILE, TOP + float(row) * TILE, TILE, TILE)
		var hurt := rubble_hp[i] < 2
		draw_rect(rect.grow(-0.5), Color(0.5, 0.34, 0.22) if not hurt else Color(0.38, 0.26, 0.18))
		draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2(4, 3)), Color(0.66, 0.47, 0.3))
		draw_rect(Rect2(rect.position + Vector2(5, 5), Vector2(4, 4)), Color(0.6, 0.42, 0.27))
		if hurt:
			draw_line(rect.position + Vector2(2, 2), rect.position + Vector2(8, 8), Color(0.1, 0.05, 0.05), 0.8)
	# Crates.
	for cr in crates:
		var at: Vector2 = cr.p
		var col: Color = {"shield": CYAN, "rapid": GOLD, "life": GREEN}.get(String(cr.kind), WHITE)
		var blink := 1.0 if float(cr.t) > 2.5 or reduced else (0.4 + 0.6 * float(int(t * 8.0) % 2))
		draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Color(col.darkened(0.5), blink))
		draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), Color(col, blink), false, 0.8)
		text({"shield": "S", "rapid": "R", "life": "+"}.get(String(cr.kind), "?"), at, 6, Color(WHITE, blink), 0.5, false)
	# Tanks.
	for f in foes:
		var kd: Dictionary = KINDS[f.kind]
		if float(f.warp) > 0.0:
			var w := 1.0 - float(f.warp) / 0.9
			draw_arc(Vector2(f.p), 10.0 * (1.0 - w) + 2.0, 0.0, TAU, 16, Color(kd.color, 0.8), 1.0)
			if int(t * 20.0) % 2 == 0 or reduced:
				_draw_tank(Vector2(f.p), float(f.a), Color(kd.color, w), String(f.kind))
			continue
		_draw_tank(Vector2(f.p), float(f.a), WHITE if float(f.hit_t) > 0.0 else Color(kd.color), String(f.kind))
		if float(f.charge) > 0.0:
			var tip: Vector2 = Vector2(f.p) + Vector2.from_angle(float(f.a)) * (7.5 if String(f.kind) == "sniper" else 6.0)
			var ch := 1.0 - float(f.charge) / tell()
			draw_circle(tip, 1.2 + 2.6 * ch, Color(1.0, 0.85, 0.4, 0.35 + 0.5 * ch))
			draw_circle(tip, 1.0, WHITE)
	if bool(me.alive):
		_draw_tank(Vector2(me.p), float(me.a), CYAN, "you")
		if float(me.shield) > 0.0:
			var sa := 0.5 if reduced else 0.35 + 0.25 * sin(t * 12.0)
			draw_arc(Vector2(me.p), TANK_R + 3.0, 0.0, TAU, 20, Color(CYAN, sa + 0.2), 1.0)
			draw_circle(Vector2(me.p), TANK_R + 3.0, Color(CYAN, sa * 0.25))
	# Shells.
	for s in shells:
		var sp: Vector2 = s.p
		var col := CYAN if bool(s.mine) else Color(1.0, 0.55, 0.3)
		draw_line(sp, sp - Vector2(s.v).normalized() * 4.0, Color(col, 0.4), 1.4)
		draw_circle(sp, SHELL_R + 0.8, Color(col, 0.3))
		draw_circle(sp, SHELL_R, col.lightened(0.5))
	for rg in rings:
		var f := 1.0 - float(rg.t) / 0.5
		draw_arc(Vector2(rg.p), 3.0 + 14.0 * f, 0.0, TAU, 20, Color(rg.c, clampf(1.0 - f, 0.0, 1.0)), 1.2)
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(q.c, clampf(float(q.t) / 0.3, 0.0, 1.0)))
	# The top bar.
	draw_rect(Rect2(0, 0, VW, TOP), Color(0.0, 0.0, 0.03))
	text(UiKit.num(score), Vector2(6, 10), 10, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(74, 10), 7, GOLD, 0.0, false)
	text("ARENA %d  ·  %s" % [level, String(ARENAS[arena].name)], Vector2(176, 10), 7, WHITE, 0.5, false)
	var left := queue.size() + foes.size()
	for k in mini(left, 14):
		draw_rect(Rect2(232.0 + float(k % 7) * 6.0, 4.0 + float(int(float(k) / 7.0)) * 6.0, 4.0, 4.0), Color(1.0, 0.45, 0.4, 0.85))
	for k in mini(lives - 1, 3):
		_draw_tank(Vector2(VW - 8.0 - 11.0 * float(k), 10.0), -PI * 0.5, CYAN, "you", 0.75)
	if float(me.get("rapid", 0.0)) > 0.0:
		text("RAPID", Vector2(VW * 0.5, VH - 6.0), 7, GOLD, 0.5, false)
	if state == "intro":
		text("ARENA %d" % level, Vector2(VW * 0.5, VH * 0.4), 16, WHITE, 0.5)
		text(String(ARENAS[arena].name), Vector2(VW * 0.5, VH * 0.4 + 16.0), 9, GOLD, 0.5)


## A tank from above: two treads, a hull, a round turret and a barrel.
func _draw_tank(p: Vector2, a: float, col: Color, kind: String, k := 1.0) -> void:
	var f := Vector2.from_angle(a)
	var s := Vector2(-f.y, f.x)
	var big := 1.2 * (1.2 if kind == "bulwark" else (0.9 if kind == "scout" else 1.0))
	var m := k * big
	var tread := Color(0.12, 0.1, 0.14, col.a)
	for side in [-1.0, 1.0]:
		var o: Vector2 = s * 3.6 * side * m
		draw_colored_polygon(PackedVector2Array([p + o + (f * 4.6 - s * 1.4) * m, p + o + (f * 4.6 + s * 1.4) * m,
			p + o + (-f * 4.6 + s * 1.4) * m, p + o + (-f * 4.6 - s * 1.4) * m]), tread)
	var hull := PackedVector2Array([p + (f * 3.8 - s * 2.6) * m, p + (f * 3.8 + s * 2.6) * m,
		p + (-f * 3.8 + s * 2.6) * m, p + (-f * 3.8 - s * 2.6) * m])
	draw_colored_polygon(hull, col.darkened(0.35))
	hull.append(hull[0])
	draw_polyline(hull, col, 0.7)
	var barrel := 6.5 if kind == "sniper" else 5.0
	draw_line(p, p + f * barrel * m, col.lightened(0.3), 1.5 * m)
	draw_circle(p, 2.3 * m, col)
	draw_circle(p - f * 0.4 * m, 1.0 * m, col.lightened(0.5))


## Floor, rock and pits in their own canvas item: drawn once per arena.
class TankArt extends Node2D:
	var g: Node2D = null

	func _draw() -> void:
		if g:
			g.call("draw_arena", self)

extends ArcadeGame
## Core Burrow (digger style). Dig tunnels through four layers of moon soil.
## Stun the burrowing critters with the pulse gun (three pulses pop one) or
## dig under a boulder so it drops on them. The miner, critters, soil and
## look are this game's own.

const VW := 320.0
const VH := 240.0
const TS := 16.0                  # tile size
const COLS := 20
const ROWS := 15                  # row 0: the score line, row 1: the surface, 2..14: soil
const SOIL := 0
const DUG := 1
const AIR := 2
const START := Vector2i(10, 7)
const ME_SPEED := 3.6             # tiles a second (a little slower through soil)
const BEAM := 3                   # pulse reach in tiles
const PULSE_COOL := 0.28
const POPS := 3                   # pulses to pop a critter
const CK := 1.25                  # drawing size of the miner and the critters
const EXTRA_AT := 20000
const DIG_PTS := 10
const CRUSH_PTS := [0, 1000, 2500, 4000, 6000, 8000, 10000, 12000]
const LAYER_COLORS := [
	[Color(0.55, 0.36, 0.22), Color(0.45, 0.28, 0.17)],
	[Color(0.62, 0.25, 0.2), Color(0.5, 0.18, 0.15)],
	[Color(0.35, 0.22, 0.45), Color(0.27, 0.16, 0.36)],
	[Color(0.16, 0.22, 0.42), Color(0.11, 0.16, 0.33)],
]

var grid := PackedByteArray()
var me := Vector2(START)          # in tile units, centres on whole numbers
var move_dir := Vector2i.ZERO
var face := Vector2i.DOWN
var _want := Vector2i.ZERO        # a turn waiting for the next tile centre
var _sticky := Vector2i.ZERO      # the last swipe (keeps going until blocked)
var critters: Array = []          # {kind, home, pos, from, to, u, ghost, bored, stage, stun_t, face, flame, flame_t, charge, flee, id}
var boulders: Array = []          # {tile, y, state: rest/wobble/fall/break, t, crushed}
var beam_t := 0.0
var beam_len := 0.0
var pulse_cool := 0.0
var crystal_t := 0.0
var dropped := 0                  # boulders fallen this level
var state := "intro"              # intro / play / dead / clear
var state_t := 0.0
var next_extra := EXTRA_AT
var popped := 0
var crushed := 0
var _id := 0
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)       # the soil is drawn once by SoilArt behind


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "DEPTH %d" % level]


func over_line() -> String:
	return "%d critters popped  ·  %d crushed  ·  depth %d" % [popped, crushed, level]


# ---------------------------------------------------------------- the ground
static func gi(c: Vector2i) -> int:
	return c.y * COLS + c.x


static func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 1 and c.y < ROWS


func tile(c: Vector2i) -> int:
	if not inside(c):
		return -1
	return grid[gi(c)]


func open_tile(c: Vector2i) -> bool:
	var v := tile(c)
	return (v == DUG or v == AIR) and not boulder_at(c)


func boulder_at(c: Vector2i) -> bool:
	for b in boulders:
		if String(b.state) in ["rest", "wobble"] and Vector2i(b.tile) == c:
			return true
	return false


static func layer_of(row: int) -> int:
	return clampi((row - 2) / 3, 0, 3) if row < 11 else 3


static func px(t: Vector2) -> Vector2:
	return t * TS + Vector2(TS * 0.5, TS * 0.5)


func me_tile() -> Vector2i:
	return Vector2i(roundi(me.x), roundi(me.y))


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	popped = 0
	crushed = 0
	if art == null:
		art = SoilArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_level()


func _new_level() -> void:
	grid = PackedByteArray()
	grid.resize(COLS * ROWS)
	grid.fill(SOIL)
	for x in COLS:
		grid[gi(Vector2i(x, 0))] = AIR
		grid[gi(Vector2i(x, 1))] = AIR
	for y in range(2, START.y + 1):
		grid[gi(Vector2i(START.x, y))] = DUG
	critters.clear()
	boulders.clear()
	dropped = 0
	crystal_t = 0.0
	# Critters in short tunnels away from the start.
	var n := mini(3 + level, 8)
	var scorch := mini(1 + level / 2, 4)
	var tries := 0
	while critters.size() < n and tries < 400:
		tries += 1
		var horiz := rng.randf() < 0.6
		var len := rng.randi_range(3, 4)
		var c0 := Vector2i(rng.randi_range(1, COLS - 2 - (len if horiz else 0)), rng.randi_range(3, ROWS - 2 - (0 if horiz else len)))
		var cells: Array = []
		var ok := true
		for k in len:
			var c := c0 + (Vector2i(k, 0) if horiz else Vector2i(0, k))
			if not inside(c) or c.y < 3 or absi(c.x - START.x) <= 2 and c.y <= START.y + 2:
				ok = false
				break
			# Keep tunnels apart from each other.
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if tile(c + Vector2i(dx, dy)) == DUG:
						ok = false
			cells.append(c)
		if not ok:
			continue
		for c in cells:
			grid[gi(c)] = DUG
		var kind := "scorcher" if critters.size() < scorch else "grub"
		_add_critter(kind, cells[rng.randi_range(0, cells.size() - 1)])
	# Boulders in solid soil, not over a tunnel or the start shaft.
	var nb := 4 + mini(level / 2, 3)
	tries = 0
	while boulders.size() < nb and tries < 400:
		tries += 1
		var c := Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(3, 11))
		if tile(c) != SOIL or tile(c + Vector2i.DOWN) != SOIL or absi(c.x - START.x) <= 1:
			continue
		var near := false
		for b in boulders:
			near = near or Vector2i(b.tile).distance_to(c) < 3.0
		for dy in range(-1, 3):
			for dx in range(-1, 2):
				near = near or tile(c + Vector2i(dx, dy)) == DUG
		if near:
			continue
		boulders.append({"tile": c, "y": float(c.y), "state": "rest", "t": 0.0, "crushed": 0})
	_place_me()
	state = "intro"
	state_t = 2.0
	sfx("level")
	if art != null:
		art.queue_redraw()


func _add_critter(kind: String, at: Vector2i) -> Dictionary:
	_id += 1
	var cr := {"kind": kind, "home": at, "pos": Vector2(at), "from": at, "to": at, "u": 1.0, "ghost": false, "bored": 0.0,
		"stage": 0, "stun_t": 0.0, "face": Vector2i.LEFT if rng.randf() < 0.5 else Vector2i.RIGHT, "flame": 0.0, "charge": 0.0,
		"flee": false, "id": _id, "t": rng.randf() * 10.0, "gone": false}
	critters.append(cr)
	return cr


func _place_me() -> void:
	me = Vector2(START)
	move_dir = Vector2i.ZERO
	face = Vector2i.DOWN
	_want = Vector2i.ZERO
	_sticky = Vector2i.ZERO
	beam_t = 0.0


func _crawl_speed() -> float:
	return minf(2.2 + 0.15 * float(level - 1), 3.6)


func _ghost_speed() -> float:
	return minf(1.2 + 0.08 * float(level - 1), 2.0)


func _bored_secs() -> float:
	return maxf(7.0 - 0.5 * float(level - 1), 2.5)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	match state:
		"intro":
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			_move_me(dt, inp)
			_pulse(dt, inp)
			_move_critters(dt)
			_boulders(dt)
			if crystal_t > 0.0:
				crystal_t -= dt
				if me_tile() == START:
					var pts := mini(400 + 200 * (level - 1), 3000)
					add_score(pts, px(Vector2(START)) + Vector2(0, -10), GREEN)
					_check_extra()
					sfx("bonus")
					crystal_t = 0.0
			_hits()
			if state == "play" and critters.is_empty():
				state = "clear"
				state_t = 2.4
				sfx("win")
		"dead":
			_boulders(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_restart_after_death()
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_level()


## The way the input asks to go (keys, stick, or the last swipe).
func want_dir(inp: ArcadeInput) -> Vector2i:
	if inp.dir4 != Vector2i.ZERO:
		_sticky = Vector2i.ZERO
		return inp.dir4
	if inp.turn != Vector2i.ZERO:
		_sticky = inp.turn
	return _sticky


static func is_whole(v: float) -> bool:
	return absf(v - roundf(v)) < 0.0001


func _move_me(dt: float, inp: ArcadeInput) -> void:
	var d := want_dir(inp)
	if d == Vector2i.ZERO:
		move_dir = Vector2i.ZERO
		return
	var on_row := is_whole(me.y)      # free to move left and right
	var on_col := is_whole(me.x)      # free to move up and down
	var g := d
	var turning := false
	if (d.x != 0 and not on_row) or (d.y != 0 and not on_col):
		# A turn between tiles: carry on to the next tile centre and turn there.
		turning = true
		if not on_col:
			g = Vector2i(move_dir.x if move_dir.x != 0 else (1 if fposmod(me.x, 1.0) >= 0.5 else -1), 0)
		else:
			g = Vector2i(0, move_dir.y if move_dir.y != 0 else (1 if fposmod(me.y, 1.0) >= 0.5 else -1))
	var sgn := float(g.x + g.y)
	var cur := me.x if g.x != 0 else me.y
	if is_whole(cur) and not _passable(me_tile() + g):
		if g.x != 0:
			me.x = roundf(me.x)
		else:
			me.y = roundf(me.y)
		move_dir = Vector2i.ZERO
		face = d
		_sticky = Vector2i.ZERO
		return
	var into := Vector2i(roundi(me.x + float(g.x) * 0.51), roundi(me.y + float(g.y) * 0.51))
	var spd := ME_SPEED * (0.82 if tile(into) == SOIL else 1.0)
	var nxt := cur + sgn * spd * dt
	var centre := roundf(cur) + sgn if is_whole(cur) else (floorf(cur) + 1.0 if sgn > 0.0 else ceilf(cur) - 1.0)
	if (nxt - centre) * sgn >= 0.0:
		# Stop exactly on the centre to turn there, or when the way on is blocked.
		var at := Vector2i(roundi(centre), roundi(me.y)) if g.x != 0 else Vector2i(roundi(me.x), roundi(centre))
		if turning or not _passable(at + g):
			nxt = centre
	if g.x != 0:
		me.x = nxt
	else:
		me.y = nxt
	move_dir = g
	face = g
	_dig(me_tile())
	_dig(Vector2i(roundi(me.x + float(g.x) * 0.25), roundi(me.y + float(g.y) * 0.25)))


func _passable(c: Vector2i) -> bool:
	return inside(c) and not boulder_at(c)


func _dig(c: Vector2i) -> void:
	if tile(c) == SOIL and not boulder_at(c):
		grid[gi(c)] = DUG
		add_score(DIG_PTS)
		_check_extra()


func _pulse(dt: float, inp: ArcadeInput) -> void:
	pulse_cool -= dt
	beam_t = maxf(beam_t - dt, 0.0)
	var fire := inp.a_just or inp.tap or (inp.a and pulse_cool <= 0.0)
	if not fire or pulse_cool > 0.0:
		return
	pulse_cool = PULSE_COOL
	beam_t = 0.18
	sfx("laser", 0.7, -6.0)
	# The beam runs through open ground in the way you face.
	var c := me_tile()
	var reach := 0.0
	var hit: Dictionary = {}
	for k in range(1, BEAM + 1):
		var cell := c + face * k
		if not open_tile(cell):
			break
		reach = float(k)
		for cr in critters:
			if bool(cr.ghost) or bool(cr.gone):
				continue
			if Vector2(cr.pos).distance_to(Vector2(cell)) < 0.6:
				hit = cr
				break
		if not hit.is_empty():
			break
	beam_len = reach + 0.4
	# Also a critter right on top of us (half a tile away).
	if hit.is_empty():
		for cr in critters:
			if not bool(cr.ghost) and Vector2(cr.pos).distance_to(me + Vector2(face) * 0.4) < 0.6:
				hit = cr
	if hit.is_empty():
		return
	beam_len = Vector2(hit.pos).distance_to(me)
	hit.stage = int(hit.stage) + 1
	hit.stun_t = 1.4
	hit.charge = 0.0
	hit.flame = 0.0
	sfx("hit", 0.8 + 0.2 * float(hit.stage), -4.0)
	if int(hit.stage) >= POPS:
		_pop(hit)


func _pop(cr: Dictionary) -> void:
	critters.erase(cr)
	popped += 1
	var row := roundi(Vector2(cr.pos).y)
	var base: int = [200, 300, 400, 500][layer_of(row)]
	var pts := base * (2 if String(cr.kind) == "scorcher" else 1)
	add_score(pts, px(Vector2(cr.pos)) + Vector2(0, -10), GOLD)
	_check_extra()
	sfx("pop")
	_last_flees()


## When one critter is left it makes for the surface and away.
func _last_flees() -> void:
	if critters.size() == 1:
		critters[0].flee = true


func _move_critters(dt: float) -> void:
	var mt := me_tile()
	for cr in critters.duplicate():
		cr.t = float(cr.t) + dt
		# Stunned: frozen, slowly recovering.
		if int(cr.stage) > 0:
			cr.stun_t = float(cr.stun_t) - dt
			if float(cr.stun_t) <= 0.0:
				cr.stage = int(cr.stage) - 1
				cr.stun_t = 0.7
			continue
		# A scorcher's flame.
		if float(cr.flame) > 0.0:
			cr.flame = float(cr.flame) - dt
			continue
		if float(cr.charge) > 0.0:
			cr.charge = float(cr.charge) - dt
			if float(cr.charge) <= 0.0:
				cr.flame = 0.7
				sfx("thrust", 0.7, -6.0)
			continue
		var spd := _crawl_speed() * (1.25 if bool(cr.flee) else 1.0)
		if bool(cr.ghost):
			cr.bored = float(cr.bored) + dt
			# Drift straight through the soil; over a tunnel that leads to the goal, settle into it.
			var goal_t := Vector2i(0, 1) if bool(cr.flee) else mt
			var near := Vector2i(roundi(Vector2(cr.pos).x), roundi(Vector2(cr.pos).y))
			var land := float(cr.bored) > 1.0 and open_tile(near) and (near == goal_t or _path_step(near, goal_t) != near)
			var goal := Vector2(near) if land else (Vector2(0, 1) if bool(cr.flee) else me)
			var v := goal - Vector2(cr.pos)
			cr.pos = Vector2(cr.pos) + v.normalized() * minf(_ghost_speed() * dt, v.length())
			if land and Vector2(cr.pos).distance_to(Vector2(near)) < 0.02:
				cr.pos = Vector2(near)
				cr.from = near
				cr.to = near
				cr.u = 1.0
				cr.ghost = false
				cr.bored = 0.0
			if bool(cr.flee) and Vector2(cr.pos).distance_to(Vector2(0, 1)) < 0.1:
				critters.erase(cr)
			continue
		cr.u = float(cr.u) + spd * dt
		var from: Vector2i = cr.from
		var to: Vector2i = cr.to
		if float(cr.u) < 1.0 and from != to:
			cr.pos = Vector2(from).lerp(Vector2(to), float(cr.u))
			continue
		cr.pos = Vector2(to)
		cr.from = to
		cr.u = 0.0
		# At a tile centre: choose the next step.
		if bool(cr.flee) and to == Vector2i(0, 1):
			critters.erase(cr)
			popup("GOT AWAY", px(Vector2(0, 1)) + Vector2(14, 0), Color(0.8, 0.8, 0.9), 1.0)
			continue
		var goal_t := Vector2i(0, 1) if bool(cr.flee) else mt
		var nxt := _path_step(to, goal_t)
		if nxt == to:
			# Can't get there through the tunnels: wander, and in time go through the soil.
			cr.bored = float(cr.bored) + 1.0 / maxf(spd, 0.5)
			if float(cr.bored) > _bored_secs() or bool(cr.flee):
				cr.ghost = true
				cr.bored = 0.0
				continue
			nxt = _wander(cr)
		else:
			cr.bored = maxf(float(cr.bored) - 0.5, 0.0)
		if nxt != to:
			cr.face = nxt - to if (nxt - to).x != 0 else Vector2i(cr.face)
		cr.to = nxt
		if nxt == to:
			cr.u = 1.0
		# Scorchers breathe fire along their row when you're ahead of them.
		if String(cr.kind) == "scorcher" and not bool(cr.flee) and mt.y == to.y:
			var dx := mt.x - to.x
			if dx != 0 and signi(dx) == Vector2i(cr.face).x and absi(dx) <= 4 and rng.randf() < 0.35:
				cr.charge = 0.55
				cr.to = to
				cr.u = 1.0


## The first step from a to b through open ground (a when there's no way).
func _path_step(a: Vector2i, b: Vector2i) -> Vector2i:
	if a == b:
		return a
	var prev := {a: a}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		if c == b:
			break
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if prev.has(n) or not open_tile(n):
				continue
			prev[n] = c
			q.append(n)
	if not prev.has(b):
		return a
	var c2 := b
	while prev[c2] != a:
		c2 = prev[c2]
	return c2


func _wander(cr: Dictionary) -> Vector2i:
	var at: Vector2i = cr.to
	var opts: Array = []
	for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
		if open_tile(at + d):
			opts.append(at + d)
	if opts.is_empty():
		return at
	# Prefer not to turn straight back.
	var ahead: Vector2i = at + Vector2i(cr.face)
	if opts.has(ahead) and rng.randf() < 0.7:
		return ahead
	return opts[rng.randi_range(0, opts.size() - 1)]


func _boulders(dt: float) -> void:
	for b in boulders.duplicate():
		var c: Vector2i = b.tile
		match String(b.state):
			"rest":
				var below := c + Vector2i.DOWN
				if (tile(below) == DUG or tile(below) == AIR) and me_tile() != below:
					b.state = "wobble"
					b.t = 0.7
			"wobble":
				b.t = float(b.t) - dt
				if float(b.t) <= 0.0:
					b.state = "fall"
					grid[gi(c)] = DUG
					sfx("move", 0.6, -6.0)
			"fall":
				b.y = float(b.y) + 7.5 * dt
				var row := int(floor(float(b.y)))
				var under := Vector2i(c.x, row + 1)
				# Crush what's in the way.
				for cr in critters.duplicate():
					var p: Vector2 = cr.pos
					if absf(p.x - float(c.x)) < 0.7 and p.y > float(b.y) - 0.3 and p.y < float(b.y) + 0.9:
						critters.erase(cr)
						b.crushed = int(b.crushed) + 1
						crushed += 1
						_last_flees()
				if state == "play" and absf(me.x - float(c.x)) < 0.7 and me.y > float(b.y) - 0.2 and me.y < float(b.y) + 0.8:
					_die()
				if row + 1 >= ROWS or tile(under) == SOIL or boulder_at(under):
					b.y = float(row)
					b.state = "break"
					b.t = 0.6
					dropped += 1
					sfx("boom", 0.6, -2.0)
					if not reduced:
						shake(2.0, 0.25)
					var n := int(b.crushed)
					if n > 0:
						var pts: int = CRUSH_PTS[mini(n, CRUSH_PTS.size() - 1)]
						add_score(pts, px(Vector2(float(c.x), float(b.y))) + Vector2(0, -12), GREEN)
						_check_extra()
					if dropped == 2:
						crystal_t = 10.0
						sfx("powerup", 1.2, -4.0)
			"break":
				b.t = float(b.t) - dt
				if float(b.t) <= 0.0:
					boulders.erase(b)


func _hits() -> void:
	if state != "play":
		return
	for cr in critters:
		if int(cr.stage) > 0:
			continue
		if Vector2(cr.pos).distance_to(me) < 0.62:
			_die()
			return
		if float(cr.flame) > 0.0:
			var f0: Vector2 = cr.pos
			var fx: int = Vector2i(cr.face).x
			var dx := (me.x - f0.x) * float(fx)
			if absf(me.y - f0.y) < 0.5 and dx > 0.3 and dx < 3.4:
				_die()
				return


func _die() -> void:
	if state != "play":
		return
	lives -= 1
	state = "dead"
	state_t = 1.8
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
	flash(Color(1.0, 0.4, 0.3), 0.25)


func _restart_after_death() -> void:
	_place_me()
	for cr in critters:
		var h: Vector2i = cr.home
		if not open_tile(h):
			h = START
		cr.pos = Vector2(h)
		cr.from = h
		cr.to = h
		cr.u = 1.0
		cr.ghost = false
		cr.bored = 0.0
		cr.stage = 0
		cr.flame = 0.0
		cr.charge = 0.0
	state = "intro"
	state_t = 1.4


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 40), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Heads for the nearest critter (tunnels first), lines up with it and pulses
## until it pops; backs off from one that's too close and steps out of a
## scorcher's row when it's about to breathe fire.
var _bot_t := 0.0
var _bot_dir := Vector2i.ZERO
var _bot_tile := Vector2i(-1, -1)


func bot(inp: ArcadeInput) -> void:
	if state != "play":
		return
	var mt := me_tile()
	var centred := is_whole(me.x) and is_whole(me.y)
	_bot_t -= STEP
	if _bot_t <= 0.0 or centred and mt != _bot_tile:
		_bot_t = 0.12
		_bot_tile = mt
		_bot_dir = _bot_think(mt)
	inp.dir4 = _bot_dir
	inp.dir = Vector2(_bot_dir)
	# Fire when a critter is in the beam's line.
	for cr in critters:
		if bool(cr.ghost):
			continue
		var p: Vector2 = cr.pos
		var to := p - me
		var dist := to.length()
		if dist > float(BEAM) + 0.3:
			continue
		var line := (absf(to.y) < 0.3 and signf(to.x) == float(face.x) and face.x != 0) or (absf(to.x) < 0.3 and signf(to.y) == float(face.y) and face.y != 0)
		if line and _clear_line(mt, Vector2i(roundi(p.x), roundi(p.y))):
			inp.a = true
			inp.a_just = pulse_cool <= 0.0
			if int(cr.stage) > 0 or dist < 1.6:
				inp.dir4 = Vector2i.ZERO
				inp.dir = Vector2.ZERO
			break


func _clear_line(a: Vector2i, b: Vector2i) -> bool:
	var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var c := a
	for k in BEAM + 1:
		if c == b:
			return true
		c += d
		if c != b and not open_tile(c):
			return false
	return c == b


func _bot_think(mt: Vector2i) -> Vector2i:
	# Danger first: a scorcher about to breathe along my row.
	for cr in critters:
		var p: Vector2 = cr.pos
		if String(cr.kind) == "scorcher" and (float(cr.charge) > 0.0 or float(cr.flame) > 0.0) and absf(p.y - me.y) < 0.6 and absf(p.x - me.x) < 4.5:
			for d in [Vector2i.UP, Vector2i.DOWN]:
				if _passable(mt + d) and not _under_boulder(mt + d):
					return d
	# Anything close that can't be shot (a ghost, or not lined up): step away from it.
	var threats: Array = []
	for cr in critters:
		if int(cr.stage) > 0:
			continue
		var p: Vector2 = cr.pos
		var dist := p.distance_to(me)
		var lined := not bool(cr.ghost) and (absf(p.x - me.x) < 0.3 or absf(p.y - me.y) < 0.3) and _clear_line(mt, Vector2i(roundi(p.x), roundi(p.y)))
		if dist < (2.2 if bool(cr.ghost) else 1.7) and not lined:
			threats.append(p)
	if not threats.is_empty():
		var best_d := Vector2i.ZERO
		var best_s := -INF
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
			var n: Vector2i = mt + d
			if not _passable(n) or _under_boulder(n):
				continue
			var sc := INF
			for p in threats:
				sc = minf(sc, Vector2(n).distance_to(p))
			sc += 0.3 if open_tile(n) else 0.0
			if sc > best_s:
				best_s = sc
				best_d = d
		return best_d
	# Go after the nearest critter in the tunnels (ghosts can't be hit).
	var target: Dictionary = {}
	var best := INF
	for cr in critters:
		if bool(cr.ghost):
			continue
		var d := Vector2(cr.pos).distance_to(me)
		if d < best:
			best = d
			target = cr
	if target.is_empty():
		return Vector2i.ZERO
	var tp: Vector2 = target.pos
	var tt := Vector2i(roundi(tp.x), roundi(tp.y))
	# In line and in reach: face it (one step that way turns us).
	if (tt.y == mt.y or tt.x == mt.x) and best <= float(BEAM) and _clear_line(mt, tt):
		return Vector2i(signi(tt.x - mt.x), signi(tt.y - mt.y))
	return _route(mt, tt)


func _under_boulder(c: Vector2i) -> bool:
	for b in boulders:
		if String(b.state) in ["wobble", "fall"] and Vector2i(b.tile).x == c.x and c.y > Vector2i(b.tile).y:
			return true
	return false


## The first step of the cheapest way to a tile (tunnels cost 1, soil 3,
## boulders and the ground under a loose one blocked). Costs are small whole
## numbers, so a list per cost (a bucket queue) does for the priority queue.
func _route(a: Vector2i, b: Vector2i) -> Vector2i:
	if a == b:
		return Vector2i.ZERO
	var dist := PackedInt32Array()
	dist.resize(COLS * ROWS)
	dist.fill(1 << 30)
	var first := {}
	var buckets: Array = [[a]]
	dist[gi(a)] = 0
	var cost := 0
	while cost < buckets.size():
		var bucket: Array = buckets[cost]
		var k := 0
		while k < bucket.size():
			var c: Vector2i = bucket[k]
			k += 1
			if dist[gi(c)] != cost:
				continue
			if c == b:
				return first.get(b, Vector2i.ZERO)
			for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
				var n: Vector2i = c + d
				if not _passable(n) or _under_boulder(n):
					continue
				var nc := cost + (1 if open_tile(n) else 3)
				if nc < dist[gi(n)]:
					dist[gi(n)] = nc
					first[n] = d if c == a else first[c]
					while buckets.size() <= nc:
						buckets.append([])
					buckets[nc].append(n)
		cost += 1
	return Vector2i.ZERO


# ---------------------------------------------------------------- drawing
class SoilArt extends Node2D:
	func _draw() -> void:
		var g := get_parent() as ArcadeGame
		if g == null:
			return
		# Sky and the surface.
		draw_rect(Rect2(0, 0, 320, 32), Color(0.03, 0.02, 0.08))
		var r := RandomNumberGenerator.new()
		r.seed = 77
		for i in 40:
			draw_rect(Rect2(r.randf() * 320.0, r.randf() * 28.0, 1, 1), Color(0.8, 0.85, 1.0, r.randf_range(0.3, 0.9)))
		draw_circle(Vector2(232, 23), 5.0, Color(0.35, 0.55, 0.9, 0.8))
		draw_circle(Vector2(234.5, 21.5), 5.0, Color(0.03, 0.02, 0.08))
		# The layers, each speckled.
		for l in 4:
			var y0 := 32.0 + 48.0 * float(l)
			var h := 48.0 if l < 3 else 64.0
			var cols: Array = g.LAYER_COLORS[l]
			draw_rect(Rect2(0, y0, 320, h), cols[0])
			for i in 90:
				var p := Vector2(r.randf() * 320.0, y0 + r.randf() * h)
				draw_rect(Rect2(p, Vector2(r.randf_range(1.0, 3.0), 1.0)), cols[1])
		draw_line(Vector2(0, 32), Vector2(320, 32), Color(0.85, 0.65, 0.45), 1.5)


func draw_game() -> void:
	# Tunnels.
	var tun := Color(0.05, 0.03, 0.08)
	for y in range(2, ROWS):
		for x in COLS:
			if grid[y * COLS + x] != DUG:
				continue
			var p := Vector2(x, y) * TS
			draw_rect(Rect2(p + Vector2(2, 2), Vector2(12, 12)), tun)
			if x + 1 < COLS and grid[y * COLS + x + 1] == DUG:
				draw_rect(Rect2(p + Vector2(12, 2), Vector2(6, 12)), tun)
			if y + 1 < ROWS and grid[(y + 1) * COLS + x] == DUG:
				draw_rect(Rect2(p + Vector2(2, 12), Vector2(12, 6)), tun)
			if y == 2:
				draw_rect(Rect2(p + Vector2(2, -2), Vector2(12, 6)), tun)
	# The moon crystal.
	if crystal_t > 0.0:
		var cp := px(Vector2(START))
		var glow := 0.7 + 0.3 * sin(t * 6.0) if not reduced else 1.0
		var gem := PackedVector2Array([cp + Vector2(0, -6), cp + Vector2(5, -1), cp + Vector2(0, 6), cp + Vector2(-5, -1)])
		draw_colored_polygon(gem, Color(0.5, 1.0, 0.9, glow))
		draw_line(cp + Vector2(-5, -1), cp + Vector2(5, -1), WHITE, 0.7)
	for b in boulders:
		_draw_boulder(b)
	for cr in critters:
		_draw_critter(cr)
	if beam_t > 0.0:
		_draw_beam()
	if state != "dead" or fmod(t, 0.2) < 0.1 and not reduced:
		_draw_me()
	_draw_hud()


func _draw_boulder(b: Dictionary) -> void:
	var c: Vector2i = b.tile
	var p := px(Vector2(float(c.x), float(b.y)))
	if String(b.state) == "wobble" and not reduced:
		p.x += sin(t * 40.0) * 1.2
	if String(b.state) == "break":
		var k := 1.0 - float(b.t) / 0.6
		for i in 5:
			var d := Vector2.from_angle(float(i) * 1.3) * (3.0 + 8.0 * k)
			draw_circle(p + d, 2.5 * (1.0 - k) + 0.5, Color(0.55, 0.55, 0.6, 1.0 - k))
		return
	var pts := PackedVector2Array([p + Vector2(-6, 4), p + Vector2(-7, -1), p + Vector2(-3, -6), p + Vector2(3, -6), p + Vector2(7, -2), p + Vector2(6, 5), p + Vector2(0, 7)])
	draw_colored_polygon(pts, Color(0.55, 0.55, 0.62))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3, -6), p + Vector2(3, -6), p + Vector2(4, -3), p + Vector2(-4, -2)]), Color(0.75, 0.75, 0.82))
	draw_line(p + Vector2(-2, 0), p + Vector2(1, 3), Color(0.3, 0.3, 0.36), 0.8)
	draw_line(p + Vector2(1, 3), p + Vector2(4, 1), Color(0.3, 0.3, 0.36), 0.8)


func _draw_critter(cr: Dictionary) -> void:
	var p := px(Vector2(cr.pos))
	var ft := float(cr.t)
	var k := String(cr.kind)
	if bool(cr.ghost):
		# Only the eyes show while it moves through the soil.
		var bl := 0.6 + 0.4 * sin(ft * 8.0) if not reduced else 0.9
		draw_circle(p + Vector2(-2.5, 0) * CK, 2.0 * CK, Color(1, 1, 1, bl))
		draw_circle(p + Vector2(2.5, 0) * CK, 2.0 * CK, Color(1, 1, 1, bl))
		draw_circle(p + Vector2(-2.2, 0.3) * CK, 0.9 * CK, INK)
		draw_circle(p + Vector2(2.8, 0.3) * CK, 0.9 * CK, INK)
		return
	var st := int(cr.stage)
	var grow := (1.0 + 0.18 * float(st)) * CK
	var fx := float(Vector2i(cr.face).x) if Vector2i(cr.face).x != 0 else 1.0
	var wig := 0.0 if reduced else sin(ft * 10.0) * 0.7
	if k == "grub":
		var body := Color(1.0, 0.5, 0.75)
		for i in 3:
			draw_circle(p + Vector2((1.0 - float(i)) * 3.0 * fx, (wig if i == 1 else 0.0) + 1.0) * grow, (4.0 - 0.6 * float(i)) * grow, body.darkened(0.12 * float(i)))
		var head := p + Vector2(3.5 * fx, -0.5) * grow
		draw_circle(head + Vector2(0.8 * fx, -1.0) * grow, 1.3 * grow, WHITE)
		draw_circle(head + Vector2(1.2 * fx, -1.0) * grow, 0.6 * grow, INK)
		draw_line(head + Vector2(0, -3) * grow, head + Vector2(1.5 * fx, -6) * grow, body, 0.8)
	else:
		var shell := Color(1.0, 0.5, 0.15)
		var glow := 0.5 + 0.5 * sin(ft * 5.0) if not reduced else 0.8
		if float(cr.charge) > 0.0:
			glow = 1.0
		draw_circle(p + Vector2(-1.5 * fx, 0.5) * grow, 5.0 * grow, Color(1.0, 0.85, 0.3, 0.35 * glow))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5 * fx, 3) * grow, p + Vector2(-4 * fx, -3) * grow, p + Vector2(2 * fx, -4) * grow, p + Vector2(5 * fx, 0) * grow, p + Vector2(2 * fx, 4) * grow]), shell)
		draw_line(p + Vector2(-4 * fx, 0) * grow, p + Vector2(2 * fx, -1) * grow, Color(0.6, 0.2, 0.05), 0.8)
		draw_circle(p + Vector2(3 * fx, -1.2) * grow, 1.1 * grow, Color(1.0, 1.0, 0.6))
		draw_line(p + Vector2(5 * fx, 0) * grow, p + Vector2(7 * fx, -1.5) * grow, Color(0.5, 0.15, 0.05), 0.9)
		draw_line(p + Vector2(5 * fx, 0) * grow, p + Vector2(7 * fx, 1.5) * grow, Color(0.5, 0.15, 0.05), 0.9)
		for i in 3:
			var lx := (-2.0 + 2.0 * float(i)) * fx
			draw_line(p + Vector2(lx, 3) * grow, p + Vector2(lx - fx, 5.5 + (wig if i == 1 else -wig) * 0.5) * grow, Color(0.5, 0.2, 0.05), 0.7)
		if float(cr.flame) > 0.0:
			_draw_flame(cr)
	if st > 0:
		# Crackling with the pulse.
		var ac := Color(0.5, 0.95, 1.0, 0.85)
		for i in 2 + st:
			var a := float(i) * 2.4 + (0.0 if reduced else ft * 9.0)
			var q0 := p + Vector2.from_angle(a) * 4.0 * grow
			var q1 := p + Vector2.from_angle(a + 0.5) * 7.0 * grow
			draw_line(q0, q0.lerp(q1, 0.5) + Vector2(1, -1), ac, 0.8)
			draw_line(q0.lerp(q1, 0.5) + Vector2(1, -1), q1, ac, 0.8)


func _draw_flame(cr: Dictionary) -> void:
	var p := px(Vector2(cr.pos))
	var fx := float(Vector2i(cr.face).x)
	var k := clampf(1.0 - float(cr.flame) / 0.7, 0.0, 1.0)
	var len := 3.2 * TS * minf(k * 3.0, 1.0)
	for i in 6:
		var u := float(i) / 5.0
		var q := p + Vector2(fx * (6.0 + len * u), (sin(t * 30.0 + float(i)) * 1.5) if not reduced else 0.0)
		draw_circle(q, 3.5 - 1.5 * u, Color(1.0, 0.6 + 0.3 * u, 0.2, 0.85))
	draw_circle(p + Vector2(fx * 6.0, 0), 2.5, Color(1.0, 1.0, 0.7))


func _draw_beam() -> void:
	var a := px(me) + Vector2(face) * 6.0
	var b := px(me) + Vector2(face) * (beam_len * TS)
	var n := maxi(int(a.distance_to(b) / 4.0), 2)
	var side := Vector2(face).orthogonal()
	var pts := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n)
		var j := 0.0 if i == 0 or i == n else (rng.randf_range(-2.0, 2.0) if not reduced else (1.5 if i % 2 == 0 else -1.5))
		pts.append(a.lerp(b, u) + side * j)
	draw_polyline(pts, Color(0.4, 0.9, 1.0, 0.4), 3.0)
	draw_polyline(pts, Color(0.85, 1.0, 1.0), 1.0)
	draw_circle(b, 2.0, Color(0.7, 1.0, 1.0, 0.8))


func _draw_me() -> void:
	var p := px(me)
	var f := Vector2(face)
	var bob := 0.0 if reduced or move_dir == Vector2i.ZERO else absf(sin(t * 14.0)) * 0.8
	p.y -= bob
	# Boots, suit, helmet with a lamp, the pulse gun the way we face.
	var k := CK
	p.y += 0.8
	draw_rect(Rect2(p + Vector2(-3.5, 3.5) * k, Vector2(2.5, 2.5) * k), Color(0.35, 0.35, 0.45))
	draw_rect(Rect2(p + Vector2(1.0, 3.5) * k, Vector2(2.5, 2.5) * k), Color(0.35, 0.35, 0.45))
	draw_rect(Rect2(p + Vector2(-4, -1) * k, Vector2(8, 5.5) * k), Color(0.95, 0.95, 1.0))
	draw_circle(p + Vector2(0, -3.5) * k, 4.2 * k, Color(0.95, 0.95, 1.0))
	var vis := p + Vector2(f.x * 1.4, -3.5 + f.y * 0.8) * k
	draw_circle(vis, 2.4 * k, Color(0.25, 0.7, 1.0))
	draw_circle(vis + Vector2(-0.7, -0.8) * k, 0.7 * k, WHITE)
	draw_circle(p + Vector2(0, -7.4) * k, 1.1 * k, GOLD)
	var g0 := p + (Vector2(0, 1.5) + f * 2.0) * k
	draw_line(g0, g0 + f * 5.0 * k, Color(0.4, 0.45, 0.55), 2.4)
	draw_circle(g0 + f * 5.0 * k, 1.3 * k, CYAN)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(6, 8), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(92.0 + 9.0 * float(k), 9.0)
		draw_circle(p, 3.0, Color(0.95, 0.95, 1.0))
		draw_circle(p + Vector2(0.6, 0), 1.5, Color(0.25, 0.7, 1.0))
	text("DEPTH %d" % level, Vector2(VW * 0.5 + 30.0, 8), 8, WHITE, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 8), 7, GOLD, 1.0, false)
	match state:
		"intro":
			text("DEPTH %d" % level, Vector2(VW * 0.5, 100), 16, WHITE, 0.5)
			text("DIG IN!", Vector2(VW * 0.5, 120), 9, GOLD, 0.5, false)
		"clear":
			text("DEPTH %d CLEAR" % level, Vector2(VW * 0.5, 110), 14, GOLD, 0.5)

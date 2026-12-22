extends ArcadeGame
## Moon Guard (side-scrolling defender style). Fly left and right round a
## small moon, shooting the Grabbers before they carry colonists away. Shoot
## a Grabber that has someone and catch them as they fall; set them down for
## more points. A Grabber that gets its colonist to the sky turns into a
## Mutant. The radar shows the whole moon; smart bombs clear the screen.
## The moon, craft, creatures and look are this game's own.

const VW := 320.0
const VH := 240.0
const W := 1280.0                    # the moon's circumference: it wraps
const SKY := 34.0                    # top of the play area (the radar is above it)
const MAX_VX := 210.0
const ACCEL := 330.0
const DRAG := 1.8
const VY := 115.0
const LASER_SPEED := 760.0
const FIRE_COOL := 0.11
const MAX_LASERS := 4
const START_BOMBS := 3
const EXTRA_AT := 15000
const COLONISTS := 8
const STEP_X := 8.0                  # ground samples
const SZ := 1.25                     # drawing size of the ship, foes and colonists
const POINTS := {"grabber": 150, "mutant": 150, "layer": 250, "hunter": 200}
const CATCH_PTS := 500
const SET_DOWN_PTS := 500
const SAFE_LAND_PTS := 250
const SAFE_FALL := 55.0              # a colonist landing faster than this doesn't make it

var ship := Vector2(160, 120)
var svx := 0.0
var face := 1.0
var thrusting := false
var cam := 160.0                     # the world x at the middle of the view
var ground := PackedFloat32Array()
var colonists: Array = []            # {p, vx, state: walk / held / fall / ship / gone, vy, by}
var foes: Array = []                 # {kind, p, v, fire_t, target, carry, id, t, base_y}
var shots: Array = []                # enemy shots {p, v, t}
var mines: Array = []                # {p, t}
var lasers: Array = []               # {x0, x, y, dir, t, hit}
var parts: Array = []
var bombs := START_BOMBS
var state := "intro"                 # intro / play / dead / clear
var state_t := 0.0
var to_release := 0
var release_t := 0.0
var wave_t := 0.0
var hunter_t := 0.0
var invuln := 0.0
var fire_cool := 0.0
var next_extra := EXTRA_AT
var bonus_line := ""
var killed := 0
var rescued := 0
var _id := 0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.01, 0.0, 0.04)


func hud_lines() -> Array:
	return ["SHIPS %d" % lives, "BOMBS %d" % bombs, "WAVE %d" % level]


func over_line() -> String:
	return "%d foes downed  ·  %d colonists rescued  ·  wave %d" % [killed, rescued, level]


## Signed shortest way from a to b round the moon.
func wrapd(a: float, b: float) -> float:
	return fposmod(b - a + W * 0.5, W) - W * 0.5


func wrapx(x: float) -> float:
	return fposmod(x, W)


## World x to the screen.
func sx(x: float) -> float:
	return VW * 0.5 + wrapd(cam, x)


func on_screen(p: Vector2, margin := 0.0) -> bool:
	return absf(wrapd(cam, p.x)) <= VW * 0.5 + margin


func ground_y(x: float) -> float:
	var f := fposmod(x, W) / STEP_X
	var i := int(f)
	var n := ground.size()
	return lerpf(ground[i % n], ground[(i + 1) % n], f - float(i))


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 3
	bombs = START_BOMBS
	next_extra = EXTRA_AT
	killed = 0
	rescued = 0
	# Rolling hills from a few waves that fit the circumference.
	ground = PackedFloat32Array()
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var n := int(W / STEP_X)
	for k in n:
		var a := TAU * float(k) / float(n)
		ground.append(214.0 + 7.0 * sin(a * 3.0 + float(ph[0])) + 5.0 * sin(a * 7.0 + float(ph[1])) + 2.5 * sin(a * 17.0 + float(ph[2])))
	colonists.clear()
	_fill_colonists()
	ship = Vector2(rng.randf() * W, 120.0)
	cam = wrapx(ship.x + 70.0)
	_start_wave()


func _fill_colonists() -> void:
	var have := 0
	for c in colonists:
		if String(c.state) != "gone":
			have += 1
	var keep: Array = []
	for c in colonists:
		if String(c.state) != "gone":
			keep.append(c)
	colonists = keep
	for k in COLONISTS - have:
		var x := W * (float(k) + rng.randf_range(0.2, 0.8)) / float(COLONISTS - have)
		colonists.append({"p": Vector2(x, ground_y(x) - 3.0), "vx": rng.randf_range(4.0, 8.0) * (1.0 if rng.randf() < 0.5 else -1.0), "state": "walk", "vy": 0.0, "by": -1})


func _start_wave() -> void:
	foes.clear()
	shots.clear()
	mines.clear()
	lasers.clear()
	to_release = mini(10 + 3 * (level - 1), 22)
	release_t = 2.5
	wave_t = 0.0
	hunter_t = 0.0
	# Mine layers drift about from the second wave.
	if level >= 2:
		for k in mini(level - 1, 4):
			_spawn("layer", _far_x(), rng.randf_range(SKY + 30.0, 150.0))
	state = "intro"
	state_t = 2.0
	sfx("level")


## Somewhere well away from the ship.
func _far_x() -> float:
	return wrapx(ship.x + rng.randf_range(220.0, W - 220.0))


func _spawn(kind: String, x: float, y: float) -> Dictionary:
	_id += 1
	var f := {"kind": kind, "p": Vector2(x, y), "v": Vector2.ZERO, "fire_t": rng.randf_range(1.5, 3.5), "target": -1, "carry": -1, "id": _id, "t": rng.randf() * 10.0, "base_y": y, "cruise": rng.randf_range(SKY + 40.0, 130.0)}
	if kind == "layer":
		f.v = Vector2(rng.randf_range(18.0, 28.0) * (1.0 if rng.randf() < 0.5 else -1.0), 0.0)
	foes.append(f)
	return f


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	match state:
		"intro":
			state_t -= dt
			_fly(dt, inp)
			if state_t <= 0.0:
				state = "play"
		"play":
			wave_t += dt
			invuln = maxf(invuln - dt, 0.0)
			_fly(dt, inp)
			_weapons(dt, inp)
			_release(dt)
			_move_foes(dt)
			_move_colonists(dt)
			_move_shots(dt)
			_hits()
			if to_release <= 0 and foes.is_empty() and state == "play":
				_wave_clear()
		"dead":
			_move_foes(dt)
			_move_colonists(dt)
			_move_shots(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				state = "play"
				invuln = 2.5
				shots.clear()
				ship.y = 110.0
				svx = 0.0
		"clear":
			_move_colonists(dt)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				var alive := 0
				for c in colonists:
					if String(c.state) != "gone":
						alive += 1
				if alive == 0 or (level - 1) % 5 == 0:
					_fill_colonists()
				_start_wave()
	# The view leads the ship in the way it faces.
	var target := wrapx(ship.x + face * 70.0)
	cam = wrapx(cam + wrapd(cam, target) * (1.0 - exp(-3.2 * dt)))


func _fly(dt: float, inp: ArcadeInput) -> void:
	var push := 0.0
	if absf(inp.dir.x) > 0.3:
		face = signf(inp.dir.x)
		push = 1.0 if not inp.analog else clampf((absf(inp.dir.x) - 0.2) / 0.6, 0.0, 1.0)
	thrusting = push > 0.0
	if thrusting:
		svx += face * ACCEL * push * dt
	else:
		svx *= exp(-DRAG * dt)
	svx = clampf(svx, -MAX_VX, MAX_VX)
	ship.x = wrapx(ship.x + svx * dt)
	ship.y += clampf(inp.dir.y, -1.0, 1.0) * VY * dt
	ship.y = clampf(ship.y, SKY + 5.0, ground_y(ship.x) - 7.0)


func _weapons(dt: float, inp: ArcadeInput) -> void:
	fire_cool -= dt
	if (inp.a_just or (inp.a and fire_cool <= 0.0)) and lasers.size() < MAX_LASERS and fire_cool <= 0.0:
		fire_cool = FIRE_COOL
		var x0 := wrapx(ship.x + face * 9.0)
		lasers.append({"x0": x0, "x": x0, "y": ship.y + 0.5, "dir": face, "t": 0.0, "hit": false})
		sfx("laser", 1.0 + rng.randf_range(-0.05, 0.05), -8.0)
	if inp.b_just and bombs > 0:
		smart_bomb()
	# Lasers race out and stop at the edge of the view.
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		l.t = float(l.t) + dt
		var prev: float = l.x
		l.x = wrapx(prev + float(l.dir) * LASER_SPEED * dt)
		var hit := _laser_hit(prev, float(l.x), float(l.y), float(l.dir))
		if hit or absf(wrapd(cam, float(l.x))) > VW * 0.5 + 4.0 or float(l.t) > 0.6:
			lasers.remove_at(i)


## The first foe the beam's head passed this step.
func _laser_hit(x_from: float, x_to: float, y: float, dir: float) -> bool:
	var best: Dictionary = {}
	var bd := INF
	for f in foes:
		var fp: Vector2 = f.p
		if absf(fp.y - y) > 7.0:
			continue
		var along := wrapd(x_from, fp.x) * dir
		var span := absf(wrapd(x_from, x_to))
		if along >= -5.0 and along <= span + 5.0 and along < bd:
			bd = along
			best = f
	if best.is_empty():
		return false
	_kill(best)
	return true


func smart_bomb() -> void:
	bombs -= 1
	sfx("boom", 0.6)
	flash(Color(1.0, 1.0, 1.0), 0.3)
	if not reduced:
		shake(3.0, 0.4)
	for f in foes.duplicate():
		if on_screen(Vector2(f.p), 10.0):
			_kill(f)
	for s in shots.duplicate():
		if on_screen(Vector2(s.p)):
			shots.erase(s)
	for m in mines.duplicate():
		if on_screen(Vector2(m.p)):
			mines.erase(m)


func _kill(f: Dictionary) -> void:
	if not foes.has(f):
		return
	foes.erase(f)
	killed += 1
	var k := String(f.kind)
	add_score(int(POINTS.get(k, 100)), Vector2(sx(Vector2(f.p).x), Vector2(f.p).y - 8.0), GOLD)
	_check_extra()
	var c := _foe_color(k)
	_spark(Vector2(f.p), c, 14)
	sfx("boom", 1.3 if k != "layer" else 0.9, -5.0)
	# A carried colonist drops.
	var ci: int = f.carry
	if ci >= 0 and ci < colonists.size():
		var col: Dictionary = colonists[ci]
		if String(col.state) == "held":
			col.state = "fall"
			col.vy = 0.0
	if k == "hunter":
		hunter_t = 0.0


func _release(dt: float) -> void:
	release_t -= dt
	var live := 0
	for f in foes:
		if String(f.kind) == "grabber" or String(f.kind) == "mutant":
			live += 1
	# The next group comes on a timer, or sooner once few are left (but not straight after the last).
	if to_release > 0 and (release_t <= 0.0 or (live < 2 and release_t < 6.0)):
		var n := mini(4, to_release)
		for k in n:
			_spawn("grabber", _far_x(), SKY + 8.0)
		to_release -= n
		release_t = maxf(10.0 - 0.5 * float(level), 6.0)
		sfx("warp", 0.8, -12.0)
	# A wave that drags on brings out a Hunter.
	hunter_t += dt
	if wave_t > 60.0 and hunter_t > 15.0:
		var has := false
		for f in foes:
			has = has or String(f.kind) == "hunter"
		if not has:
			hunter_t = 0.0
			var hf := _spawn("hunter", wrapx(cam + (VW * 0.5 + 20.0) * (1.0 if rng.randf() < 0.5 else -1.0)), rng.randf_range(SKY + 20.0, 150.0))
			hf.fire_t = 1.0
			sfx("warp", 1.4, -6.0)


func _foe_speed() -> float:
	return 36.0 + 3.0 * float(mini(level - 1, 8))


func _move_foes(dt: float) -> void:
	for f in foes.duplicate():
		if not foes.has(f):
			continue
		f.t = float(f.t) + dt
		var p: Vector2 = f.p
		var v: Vector2 = f.v
		match String(f.kind):
			"grabber":
				v = _grabber(f, dt)
			"mutant":
				var to := Vector2(wrapd(p.x, ship.x), ship.y - p.y)
				var spd := 80.0 + 5.0 * float(mini(level - 1, 8))
				v = to.normalized() * spd + Vector2(sin(float(f.t) * 9.0 + float(f.id)), cos(float(f.t) * 7.0)) * 40.0
			"layer":
				p.y = float(f.base_y) + sin(float(f.t) * 0.8 + float(f.id)) * 22.0
				if fmod(float(f.t), 2.4) < dt and mines.size() < 14:
					mines.append({"p": p + Vector2(0, 6), "t": 7.0})
			"hunter":
				var to := Vector2(wrapd(p.x, ship.x), ship.y - p.y)
				v = v.lerp(to.normalized() * (140.0 + 5.0 * float(mini(level - 1, 6))), 1.0 - exp(-1.5 * dt))
		p = Vector2(wrapx(p.x + v.x * dt), clampf(p.y + v.y * dt, SKY + 4.0, ground_y(p.x) - 6.0))
		f.p = p
		f.v = v
		# Firing at the ship, only from the screen.
		f.fire_t = float(f.fire_t) - dt
		if float(f.fire_t) <= 0.0:
			var gap := absf(wrapd(p.x, ship.x))
			if state == "play" and on_screen(p) and gap > 30.0 and String(f.kind) != "layer":
				_fire_at(p)
			var base := {"grabber": 2.6, "mutant": 1.3, "hunter": 0.9, "layer": 99.0}.get(String(f.kind), 3.0) as float
			f.fire_t = base * maxf(1.0 - 0.06 * float(level - 1), 0.5) * rng.randf_range(0.7, 1.3)


func _grabber(f: Dictionary, dt: float) -> Vector2:
	var p: Vector2 = f.p
	var ci: int = f.carry
	if ci >= 0:
		var col: Dictionary = colonists[ci]
		if String(col.state) != "held":
			f.carry = -1
			return Vector2.ZERO
		col.p = p + Vector2(0, 7)
		if p.y <= SKY + 6.0:
			# Away with them: the colonist is lost and the Grabber turns.
			col.state = "gone"
			f.carry = -1
			f.kind = "mutant"
			sfx("die", 1.4, -6.0)
			popup("COLONIST LOST", Vector2(sx(p.x), p.y + 14.0), RED, 1.2)
			return Vector2.ZERO
		return Vector2(0.0, -(16.0 + 1.5 * float(mini(level - 1, 8))))
	var ti: int = f.target
	if ti < 0 or ti >= colonists.size() or String(colonists[ti].state) != "walk" or _targeted_by_other(ti, int(f.id)):
		ti = _pick_colonist(f)
		f.target = ti
	if ti < 0:
		# Nobody left to take: drift about.
		return Vector2(_foe_speed() * (1.0 if fmod(float(f.id), 2.0) < 1.0 else -1.0), sin(float(f.t)) * 20.0)
	var col: Dictionary = colonists[ti]
	var cp: Vector2 = col.p
	var dx := wrapd(p.x, cp.x)
	if absf(dx) > 3.0:
		var vy := clampf((float(f.cruise) - p.y) * 1.5, -30.0, 30.0)
		return Vector2(signf(dx) * minf(_foe_speed(), absf(dx) / dt), vy)
	if p.y >= cp.y - 8.0:
		col.state = "held"
		f.carry = ti
		f.target = -1
		sfx("blip", 0.6, -4.0)
		return Vector2.ZERO
	return Vector2(float(col.vx), 28.0 + 2.0 * float(mini(level - 1, 8)))


func _targeted_by_other(ti: int, id: int) -> bool:
	for f in foes:
		if int(f.id) != id and (int(f.target) == ti or int(f.carry) == ti):
			return true
	return false


func _pick_colonist(f: Dictionary) -> int:
	var best := -1
	var bd := INF
	for i in colonists.size():
		if String(colonists[i].state) != "walk" or _targeted_by_other(i, int(f.id)):
			continue
		var d := absf(wrapd(Vector2(f.p).x, Vector2(colonists[i].p).x))
		if d < bd:
			bd = d
			best = i
	return best


func _fire_at(from: Vector2) -> void:
	var spd := minf(75.0 + 6.0 * float(level - 1), 140.0)
	var to := Vector2(wrapd(from.x, ship.x), ship.y - from.y)
	var lead := to + Vector2(svx, 0.0) * (to.length() / spd) * 0.5
	shots.append({"p": from, "v": lead.normalized() * spd, "t": 4.0})
	sfx("shoot", 0.8, -14.0)


func _move_colonists(dt: float) -> void:
	for c in colonists:
		var p: Vector2 = c.p
		match String(c.state):
			"walk":
				p.x = wrapx(p.x + float(c.vx) * dt)
				p.y = ground_y(p.x) - 3.0
				if rng.randf() < 0.004:
					c.vx = -float(c.vx)
			"fall":
				c.vy = minf(float(c.vy) + 50.0 * dt, 80.0)
				p.y += float(c.vy) * dt
				var gy := ground_y(p.x) - 3.0
				if p.y >= gy:
					p.y = gy
					if float(c.vy) > SAFE_FALL:
						c.state = "gone"
						_spark(p, Color(1.0, 0.6, 0.6), 8)
						sfx("die", 1.6, -8.0)
					else:
						c.state = "walk"
						add_score(SAFE_LAND_PTS, Vector2(sx(p.x), p.y - 12.0), GREEN)
						_check_extra()
			"ship":
				p = ship + Vector2(0, 7)
				if ship.y >= ground_y(ship.x) - 15.0:
					p.y = ground_y(p.x) - 3.0
					c.state = "walk"
					rescued += 1
					add_score(SET_DOWN_PTS, Vector2(sx(p.x), p.y - 14.0), GREEN)
					_check_extra()
					sfx("bonus")
		c.p = p


func _move_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s.t = float(s.t) - dt
		var p: Vector2 = Vector2(s.p) + Vector2(s.v) * dt
		p.x = wrapx(p.x)
		s.p = p
		if float(s.t) <= 0.0 or p.y < SKY or p.y > ground_y(p.x):
			shots.remove_at(i)
	for i in range(mines.size() - 1, -1, -1):
		mines[i].t = float(mines[i].t) - dt
		if float(mines[i].t) <= 0.0:
			mines.remove_at(i)


func _hits() -> void:
	# Catching a falling colonist.
	for c in colonists:
		if String(c.state) == "fall" and _near_ship(Vector2(c.p), 10.0, 9.0) and not _carrying():
			c.state = "ship"
			add_score(CATCH_PTS, Vector2(sx(ship.x), ship.y - 12.0), GREEN)
			_check_extra()
			sfx("powerup")
	if invuln > 0.0:
		return
	for s in shots:
		if _near_ship(Vector2(s.p), 8.0, 4.0):
			_die()
			return
	for m in mines:
		if _near_ship(Vector2(m.p), 8.0, 4.5):
			_die()
			return
	for f in foes:
		if _near_ship(Vector2(f.p), 12.5, 8.0):
			_kill(f)
			_die()
			return


func _near_ship(p: Vector2, rx: float, ry: float) -> bool:
	return absf(wrapd(ship.x, p.x)) < rx and absf(p.y - ship.y) < ry


func _carrying() -> bool:
	for c in colonists:
		if String(c.state) == "ship":
			return true
	return false


func _die() -> void:
	lives -= 1
	state = "dead"
	state_t = 2.2
	lasers.clear()
	_spark(ship, CYAN, 30)
	_spark(ship, WHITE, 16)
	sfx("die")
	if not reduced:
		shake(4.0, 0.5)
	flash(Color(1.0, 0.4, 0.3), 0.25)
	for c in colonists:
		if String(c.state) == "ship":
			c.state = "fall"
			c.vy = 0.0


func _wave_clear() -> void:
	var alive := 0
	for c in colonists:
		if String(c.state) != "gone":
			alive += 1
		if String(c.state) == "ship" or String(c.state) == "fall":
			c.state = "walk"
			c.p = Vector2(Vector2(c.p).x, ground_y(Vector2(c.p).x) - 3.0)
	var per := 100 * mini(level, 5)
	add_score(alive * per)
	_check_extra()
	bonus_line = "%d COLONISTS x %d" % [alive, per]
	mines.clear()
	shots.clear()
	state = "clear"
	state_t = 3.0
	sfx("win")


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		bombs += 1
		sfx("extra")
		popup("EXTRA SHIP + BOMB", Vector2(VW * 0.5, 70), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Catches anyone falling and sets them down, otherwise hunts the nearest foe
## (a Grabber with a colonist first), lining up and firing; steps aside from
## shots, mines and Mutants, and bombs a crowded screen.
func bot(inp: ArcadeInput) -> void:
	if state != "play" and state != "intro":
		return
	var want := Vector2(-1, -1)          # where to be
	var face_to := 0.0
	var fire := false
	if _carrying():
		want = Vector2(ship.x, ground_y(ship.x))
	else:
		var fallen: Dictionary = {}
		var fd := INF
		for c in colonists:
			if String(c.state) == "fall":
				var d := absf(wrapd(ship.x, Vector2(c.p).x))
				if d < fd:
					fd = d
					fallen = c
		if not fallen.is_empty():
			var cp: Vector2 = fallen.p
			want = cp + Vector2(0, 6.0 + float(fallen.vy) * 0.25)
		else:
			var tgt := _bot_target()
			if not tgt.is_empty():
				var tp: Vector2 = tgt.p
				var dx := wrapd(ship.x, tp.x)
				face_to = signf(dx)
				var stand := 90.0 if String(tgt.kind) != "hunter" else 60.0
				want = Vector2(wrapx(tp.x - signf(dx) * stand), tp.y)
				if absf(tp.y - ship.y) < 4.5 and absf(dx) < 240.0 and signf(dx) == face and on_screen(tp):
					fire = true
	var dirx := 0.0
	var diry := 0.0
	if want.x >= 0.0:
		var dx := wrapd(ship.x, want.x)
		dirx = clampf(dx / 40.0, -1.0, 1.0)
		# Braking: let it coast when moving fast towards a near point.
		if absf(dx) < 60.0 and signf(svx) == signf(dx) and absf(svx) > absf(dx) * 2.0:
			dirx = 0.0
		diry = clampf((want.y - ship.y) / 8.0, -1.0, 1.0)
	if face_to != 0.0 and face_to != face and absf(dirx) < 0.35:
		dirx = face_to * 0.4          # turn round
	# Step aside from what's coming (it notices about every fifth of a second).
	_bot_look -= STEP
	if _bot_look <= 0.0:
		_bot_look = 0.2
		_bot_dodge = _bot_danger()
	if _bot_dodge != 0.0:
		diry = _bot_dodge
	inp.analog = true
	inp.dir = Vector2(dirx, diry)
	inp.a = fire
	# Smart bomb: a crowd on screen, or something about to hit.
	if bombs > 0 and state == "play":
		var near := 0
		var close := false
		for f in foes:
			if on_screen(Vector2(f.p)):
				near += 1
				if Vector2(wrapd(ship.x, Vector2(f.p).x), Vector2(f.p).y - ship.y).length() < 26.0:
					close = true
		if near >= 6 or (close and invuln <= 0.0):
			inp.b = true
			inp.b_just = true


var _bot_look := 0.0
var _bot_dodge := 0.0


func _bot_target() -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for f in foes:
		var d := absf(wrapd(ship.x, Vector2(f.p).x)) + absf(Vector2(f.p).y - ship.y) * 0.5
		if int(f.carry) >= 0:
			d *= 0.3
		if String(f.kind) == "layer":
			d *= 1.4
		if d < bd:
			bd = d
			best = f
	return best


## Up or down away from a shot, a mine or a Mutant close by (0 when clear).
func _bot_danger() -> float:
	var worst := INF
	var away := 0.0
	var things: Array = []
	for s in shots:
		things.append([Vector2(s.p), Vector2(s.v)])
	for m in mines:
		things.append([Vector2(m.p), Vector2.ZERO])
	for f in foes:
		if String(f.kind) == "mutant" or String(f.kind) == "hunter":
			things.append([Vector2(f.p), Vector2(f.v)])
	for th in things:
		var p: Vector2 = th[0]
		var v: Vector2 = th[1]
		for k in 4:
			var tt := float(k) * 0.12
			var rel := Vector2(wrapd(ship.x + svx * tt, p.x + v.x * tt), p.y + v.y * tt - ship.y)
			if absf(rel.x) < 16.0 and absf(rel.y) < 10.0:
				var d := rel.length()
				if d < worst:
					worst = d
					away = -1.0 if rel.y >= 0.0 else 1.0
					if ship.y < SKY + 16.0:
						away = 1.0
					elif ship.y > ground_y(ship.x) - 16.0:
						away = -1.0
				break
	return away


# ---------------------------------------------------------------- sparks
func _spark(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 200:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(15.0, 80.0), "t": rng.randf_range(0.3, 0.8), "c": c})


func _tick_parts(dt: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(wrapx(Vector2(q.p).x + Vector2(q.v).x * dt), Vector2(q.p).y + Vector2(q.v).y * dt)
			q.v = Vector2(q.v) * 0.94


# ---------------------------------------------------------------- drawing
func _foe_color(kind: String) -> Color:
	match kind:
		"grabber":
			return Color(0.4, 1.0, 0.45)
		"mutant":
			return Color(0.8, 0.4, 1.0)
		"layer":
			return Color(1.0, 0.4, 0.75)
		"hunter":
			return Color(1.0, 0.35, 0.25)
	return WHITE


func draw_game() -> void:
	# Two layers of stars and a far ridge, slower than the ground.
	_star_layer(40, 0.15, 7, 0.5)
	_star_layer(30, 0.35, 11, 0.8)
	var ridge := PackedVector2Array()
	for k in 42:
		var x := float(k) * 8.0 - 8.0
		var wx := cam * 0.5 + x
		ridge.append(Vector2(x, 186.0 - 14.0 * absf(sin(wx * 0.013)) - 6.0 * sin(wx * 0.041)))
	ridge.append(Vector2(VW + 8.0, VH))
	ridge.append(Vector2(-8.0, VH))
	draw_colored_polygon(ridge, Color(0.1, 0.06, 0.18))
	# The ground.
	var poly := PackedVector2Array()
	var edge := PackedVector2Array()
	var x := -8.0
	while x <= VW + 8.0:
		var wx := wrapx(cam - VW * 0.5 + x)
		var p := Vector2(x, ground_y(wx))
		poly.append(p)
		edge.append(p)
		x += 4.0
	poly.append(Vector2(VW + 8.0, VH))
	poly.append(Vector2(-8.0, VH))
	draw_colored_polygon(poly, Color(0.2, 0.15, 0.27))
	draw_polyline(edge, Color(0.95, 0.6, 0.35, 0.3), 2.4)
	draw_polyline(edge, Color(1.0, 0.7, 0.4), 0.9)
	# Colonists, foes, mines, shots.
	for c in colonists:
		if String(c.state) != "gone":
			_draw_colonist(c)
	for m in mines:
		var mp: Vector2 = m.p
		if on_screen(mp, 6.0):
			var s := Vector2(sx(mp.x), mp.y)
			var blink := 1.0 if reduced else 0.5 + 0.5 * sin(t * 10.0 + mp.x)
			draw_line(s + Vector2(-2, -2), s + Vector2(2, 2), Color(1.0, 0.9, 0.3, blink), 1.0)
			draw_line(s + Vector2(-2, 2), s + Vector2(2, -2), Color(1.0, 0.9, 0.3, blink), 1.0)
	for f in foes:
		if on_screen(Vector2(f.p), 12.0):
			_draw_foe(f)
	for s in shots:
		var sp: Vector2 = s.p
		if on_screen(sp, 4.0):
			glow_circle(Vector2(sx(sp.x), sp.y), 1.3, Color(1.0, 0.85, 0.5))
	for l in lasers:
		var a := sx(float(l.x0))
		var b := sx(float(l.x))
		var y := float(l.y)
		var lc := CYAN if reduced else Color.from_hsv(fposmod(t * 2.0 + float(l.x0) * 0.01, 1.0), 0.6, 1.0)
		if absf(b - a) < VW:
			draw_line(Vector2(a, y), Vector2(b, y), Color(lc, 0.3), 3.4)
			draw_line(Vector2(a, y), Vector2(b, y), Color(lc, 0.6), 1.0)
			draw_line(Vector2(lerpf(a, b, 0.4), y), Vector2(b, y), lc.lightened(0.3), 1.4)
			draw_circle(Vector2(b, y), 1.3, WHITE)
	for q in parts:
		var qp: Vector2 = q.p
		if on_screen(qp, 4.0):
			draw_rect(Rect2(Vector2(sx(qp.x), qp.y) - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) * 2.5, 0.0, 1.0)))
	if state != "dead" and not (invuln > 0.0 and not reduced and fmod(t, 0.2) < 0.1):
		_draw_ship()
	_draw_radar()
	_draw_hud()


func _star_layer(n: int, k: float, seed_v: int, alpha: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for i in n:
		var x := fposmod(r.randf() * VW * 2.0 - cam * k, VW * 2.0) - VW * 0.5
		var y := r.randf_range(SKY, 200.0)
		if x >= 0.0 and x <= VW:
			draw_rect(Rect2(x, y, 1.0, 1.0), Color(0.75, 0.8, 1.0, alpha * (0.6 + 0.4 * sin(t * 1.5 + float(i)))))


func _draw_ship() -> void:
	var s := Vector2(sx(ship.x), ship.y)
	var f := face
	var pts := func(lp: Vector2) -> Vector2: return s + Vector2(lp.x * f, lp.y) * SZ
	if thrusting:
		var fl := 1.0 if reduced else 0.7 + 0.4 * sin(t * 47.0)
		draw_colored_polygon(PackedVector2Array([pts.call(Vector2(-8, -1.6)), pts.call(Vector2(-8, 1.6)), pts.call(Vector2(-8.0 - 6.0 * fl, 0.0))]), Color(1.0, 0.6, 0.2, 0.9))
	var body := PackedVector2Array()
	for lp in [Vector2(10, 0.8), Vector2(3, -2.6), Vector2(-5, -3.6), Vector2(-8, -1.8), Vector2(-8, 2.6), Vector2(4, 2.6)]:
		body.append(pts.call(lp))
	draw_colored_polygon(body, Color(0.82, 0.88, 0.98))
	draw_line(pts.call(Vector2(-6, 0.6)), pts.call(Vector2(8, 0.6)), Color(0.3, 0.85, 1.0), 0.9)
	draw_circle(pts.call(Vector2(1.5, -1.0)), 1.5 * SZ, Color(1.0, 0.6, 0.2))
	draw_line(pts.call(Vector2(-5, -3.6)), pts.call(Vector2(-7.5, -5.5)), Color(0.82, 0.88, 0.98), 1.0)


func _draw_colonist(c: Dictionary) -> void:
	var p: Vector2 = c.p
	if not on_screen(p, 6.0):
		return
	var s := Vector2(sx(p.x), p.y)
	var st := String(c.state)
	var suit := Color(0.95, 0.95, 1.0) if st == "walk" else (GOLD if st == "ship" else Color(1.0, 0.6, 0.6))
	var step := 0.0 if st != "walk" or reduced else sin(t * 8.0 + p.x) * 0.8
	draw_line(s + SZ * Vector2(-0.6, 1.0), s + SZ * Vector2(-0.8 - step, 3.0), suit, 0.8)
	draw_line(s + SZ * Vector2(0.6, 1.0), s + SZ * Vector2(0.8 + step, 3.0), suit, 0.8)
	draw_rect(Rect2(s + SZ * Vector2(-1.2, -1.5), SZ * Vector2(2.4, 2.8)), suit)
	draw_circle(s + SZ * Vector2(0, -2.6), 1.3 * SZ, suit)
	draw_circle(s + SZ * Vector2(0.4, -2.7), 0.6 * SZ, Color(0.3, 0.7, 1.0))
	if st == "fall" or st == "held":
		var blink := 1.0 if reduced else (1.0 if fmod(t, 0.4) < 0.2 else 0.3)
		draw_arc(s + SZ * Vector2(0, -0.5), 4.5 * SZ, 0.0, TAU, 12, Color(1.0, 0.5, 0.5, 0.5 * blink), 0.8)


func _draw_foe(f: Dictionary) -> void:
	var p: Vector2 = f.p
	var s := Vector2(sx(p.x), p.y)
	var k := String(f.kind)
	var c := _foe_color(k)
	match k:
		"grabber":
			draw_circle(s + SZ * Vector2(0, -1.5), 3.6 * SZ, Color(c, 0.25))
			draw_colored_polygon(PackedVector2Array([s + SZ * Vector2(-5, 0), s + SZ * Vector2(-3, -3), s + SZ * Vector2(3, -3), s + SZ * Vector2(5, 0), s + SZ * Vector2(3, 2), s + SZ * Vector2(-3, 2)]), c)
			draw_circle(s + SZ * Vector2(0, -3.0), 2.0 * SZ, Color(0.9, 1.0, 0.9))
			var open := 1.5 if int(f.carry) < 0 else 0.5
			draw_line(s + SZ * Vector2(-2.5, 2), s + SZ * Vector2(-2.5 - open, 5.5), c, 0.9)
			draw_line(s + SZ * Vector2(2.5, 2), s + SZ * Vector2(2.5 + open, 5.5), c, 0.9)
		"mutant":
			var pts := PackedVector2Array()
			for i in 10:
				var a := TAU * float(i) / 10.0 + (0.0 if reduced else float(f.t) * 3.0)
				var r := (5.5 if i % 2 == 0 else 2.6) * SZ
				pts.append(s + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, c)
			draw_circle(s, 1.6 * SZ, Color(1.0, 0.9, 1.0))
		"layer":
			draw_circle(s, 6.0 * SZ, Color(c, 0.2))
			draw_circle(s, 4.0 * SZ, c)
			draw_arc(s, 5.5 * SZ, 0.0, TAU, 16, Color(1.0, 0.8, 0.9), 0.8)
			draw_circle(s, 1.5 * SZ, Color(0.3, 0.05, 0.2))
		"hunter":
			var d := signf(Vector2(f.v).x) if absf(Vector2(f.v).x) > 1.0 else 1.0
			draw_colored_polygon(PackedVector2Array([s + SZ * Vector2(7 * d, 0), s + SZ * Vector2(-5 * d, -4), s + SZ * Vector2(-3 * d, 0), s + SZ * Vector2(-5 * d, 4)]), c)
			draw_circle(s + SZ * Vector2(1 * d, 0), 1.2 * SZ, GOLD)


func _draw_radar() -> void:
	var r := Rect2(84, 3, 152, 27)
	draw_rect(r, Color(0.05, 0.05, 0.12))
	draw_rect(r, Color(0.4, 0.5, 0.9, 0.6), false, 0.8)
	var to_r := func(p: Vector2) -> Vector2:
		var fx := (wrapd(cam, p.x) + W * 0.5) / W
		return Vector2(r.position.x + fx * r.size.x, r.position.y + 2.0 + (p.y - SKY) / (VH - SKY) * (r.size.y - 4.0))
	# The ground line and the view's window.
	var gl := PackedVector2Array()
	for k in 39:
		var wx := wrapx(cam - W * 0.5 + W * float(k) / 38.0)
		gl.append(to_r.call(Vector2(wx, ground_y(wx))))
	draw_polyline(gl, Color(1.0, 0.7, 0.4, 0.5), 0.6)
	var wl: float = r.position.x + r.size.x * (0.5 - VW * 0.5 / W)
	var wr: float = r.position.x + r.size.x * (0.5 + VW * 0.5 / W)
	draw_line(Vector2(wl, r.position.y), Vector2(wl, r.end.y), Color(1, 1, 1, 0.35), 0.6)
	draw_line(Vector2(wr, r.position.y), Vector2(wr, r.end.y), Color(1, 1, 1, 0.35), 0.6)
	for c in colonists:
		if String(c.state) != "gone":
			var blink := String(c.state) == "held" and not reduced and fmod(t, 0.3) < 0.15
			if not blink:
				draw_rect(Rect2(to_r.call(Vector2(c.p)) - Vector2(0.5, 0.5), Vector2(1.2, 1.2)), WHITE)
	for f in foes:
		draw_rect(Rect2(to_r.call(Vector2(f.p)) - Vector2(0.8, 0.8), Vector2(1.8, 1.8)), _foe_color(String(f.kind)))
	if state != "dead":
		draw_rect(Rect2(to_r.call(ship) - Vector2(1.0, 0.8), Vector2(2.4, 1.8)), CYAN)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(6, 8), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(9.0 + 9.0 * float(k), 22.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(4, 0), p + Vector2(-3, -2), p + Vector2(-3, 2)]), Color(0.82, 0.88, 0.98))
	for k in mini(bombs, 6):
		var p := Vector2(9.0 + 7.0 * float(k), 29.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2), p + Vector2(2, 0), p + Vector2(0, 2), p + Vector2(-2, 0)]), PINK)
	text("WAVE %d" % level, Vector2(VW - 6.0, 8), 8, WHITE, 1.0, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 20), 6, GOLD, 1.0, false)
	var alive := 0
	for c in colonists:
		if String(c.state) != "gone":
			alive += 1
	text("COLONISTS %d" % alive, Vector2(VW - 6.0, 29), 6, Color(0.9, 0.95, 1.0), 1.0, false)
	match state:
		"intro":
			text("WAVE %d" % level, Vector2(VW * 0.5, 100), 16, WHITE, 0.5)
			text("GUARD THE COLONISTS", Vector2(VW * 0.5, 118), 8, GOLD, 0.5, false)
		"clear":
			text("WAVE %d CLEAR" % level, Vector2(VW * 0.5, 96), 14, GOLD, 0.5)
			text(bonus_line, Vector2(VW * 0.5, 114), 8, WHITE, 0.5, false)

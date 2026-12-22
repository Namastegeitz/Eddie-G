extends ArcadeGame
## Shard Storm (asteroid field style). Pilot the Prospector, a little mining
## ship drifting through a storm of glowing crystal shards. Big shards split
## into smaller ones; everything wraps round the edges. Rustler saucers swoop
## through and shoot back, and a warp jump gets you out of a tight spot (if
## you don't land somewhere worse). The ship, shards, saucers and waves are
## this game's own.

const VW := 320.0
const VH := 240.0
const SHIP_R := 5.0
const TURN := 4.4                 # rad/s with keys / D-pad
const TURN_ANALOG := 8.0          # rad/s towards the stick's direction
const THRUST := 170.0
const DRAG := 0.45
const MAX_V := 210.0
const SHOT_SPEED := 300.0
const SHOT_LIFE := 0.8
const MAX_SHOTS := 5
const AUTO_FIRE := 0.22
const SIZES := [0.0, 6.0, 11.5, 20.0]      # radius by size 1..3
const PTS := [0, 100, 50, 20]
const HUNTER_PTS := {"big": 200, "small": 1000}
const EXTRA_EVERY := 10000
const WARP_COOL := 2.0

var ship := {}                    # p, v, a (angle; 0 = up), alive, inv (invulnerable secs), thrust
var rocks: Array = []             # p, v, size, rot, spin, pts (shape), hue
var shots: Array = []             # p, v, life
var hunters: Array = []           # p, v, kind, fire_t, zig_t
var hbolts: Array = []            # p, v, life
var parts: Array = []
var lines: Array = []             # ship wreck pieces: p, v, a, spin, len, life
var dead_t := 0.0
var clear_t := 0.0
var hunter_t := 14.0
var warp_t := 0.0                 # > 0 while warping (ship hidden)
var warp_cool := 0.0
var fire_cd := 0.0
var next_extra := EXTRA_EVERY
var smashed := 0
var hunters_hit := 0
var warps := 0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "WAVE %d" % level]


func over_line() -> String:
	return "%d shards smashed  ·  %d Rustlers  ·  wave %d" % [smashed, hunters_hit, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 3
	next_extra = EXTRA_EVERY
	smashed = 0
	hunters_hit = 0
	warps = 0
	_spawn_ship()
	_new_wave()


func _spawn_ship() -> void:
	ship = {"p": Vector2(VW * 0.5, VH * 0.5), "v": Vector2.ZERO, "a": 0.0, "alive": true, "inv": 2.0, "thrust": false}


func _new_wave() -> void:
	rocks.clear()
	hunters.clear()
	hbolts.clear()
	shots.clear()
	clear_t = 0.0
	hunter_t = rng.randf_range(12.0, 18.0)
	var n := mini(3 + level, 11)
	for k in n:
		# Start at the edges, away from the ship.
		var p := Vector2.ZERO
		for tries in 20:
			p = Vector2(rng.randf() * VW, rng.randf() * VH)
			if rng.randf() < 0.5:
				p.x = 0.0 if rng.randf() < 0.5 else VW - 1.0
			else:
				p.y = 0.0 if rng.randf() < 0.5 else VH - 1.0
			if wrap_delta(Vector2(ship.p), p).length() > 80.0:
				break
		add_rock(p, 3)


func add_rock(p: Vector2, size: int, base_v := Vector2.ZERO) -> Dictionary:
	var spd_k := 1.0 + 0.06 * float(mini(level - 1, 8))
	var spd: float = [0.0, rng.randf_range(50.0, 85.0), rng.randf_range(32.0, 58.0), rng.randf_range(18.0, 36.0)][size] * spd_k
	var a := rng.randf() * TAU
	var shape := PackedVector2Array()
	var n := rng.randi_range(7, 10)
	for k in n:
		var ang := TAU * float(k) / float(n) + rng.randf_range(-0.2, 0.2)
		shape.append(Vector2(cos(ang), sin(ang)) * rng.randf_range(0.72, 1.08))
	var r := {"p": p, "v": base_v * 0.4 + Vector2(cos(a), sin(a)) * spd, "size": size, "rot": rng.randf() * TAU,
		"spin": rng.randf_range(-1.6, 1.6), "pts": shape, "hue": rng.randf()}
	rocks.append(r)
	return r


func rock_r(r: Dictionary) -> float:
	return float(SIZES[int(r.size)])


## The shortest way from a to b on the wrapping screen.
func wrap_delta(a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	d.x = wrapf(d.x, -VW * 0.5, VW * 0.5)
	d.y = wrapf(d.y, -VH * 0.5, VH * 0.5)
	return d


func _wrap(p: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, VW), fposmod(p.y, VH))


func ship_dir() -> Vector2:
	return Vector2(sin(float(ship.a)), -cos(float(ship.a)))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	fire_cd = maxf(fire_cd - dt, 0.0)
	warp_cool = maxf(warp_cool - dt, 0.0)
	# Rocks drift and spin.
	for r in rocks:
		r.p = _wrap(Vector2(r.p) + Vector2(r.v) * dt)
		r.rot = float(r.rot) + float(r.spin) * dt
	if bool(ship.alive):
		_fly(dt, inp)
	else:
		dead_t -= dt
		if dead_t <= 0.0:
			if lives <= 0:
				game_over()
				return
			# Wait until the middle is clear.
			var clear := true
			for r in rocks:
				if wrap_delta(Vector2(VW, VH) * 0.5, r.p).length() < rock_r(r) + 34.0:
					clear = false
			for h in hunters:
				if wrap_delta(Vector2(VW, VH) * 0.5, h.p).length() < 40.0:
					clear = false
			if clear:
				_spawn_ship()
	_tick_shots(dt)
	_tick_hunters(dt)
	_tick_hbolts(dt)
	if bool(ship.alive) and warp_t <= 0.0 and float(ship.inv) <= 0.0:
		for r in rocks:
			if wrap_delta(ship.p, r.p).length() < rock_r(r) * 0.88 + SHIP_R:
				_smash(r, Vector2(ship.v))
				_crash()
				break
	if bool(ship.alive) and warp_t <= 0.0 and float(ship.inv) <= 0.0:
		for h in hunters:
			if wrap_delta(ship.p, h.p).length() < _hunter_r(h) + SHIP_R:
				_kill_hunter(h, true)
				_crash()
				break
	if score >= next_extra:
		next_extra += EXTRA_EVERY
		lives += 1
		sfx("extra")
		popup("EXTRA SHIP!", Vector2(VW * 0.5, 70), GREEN, 1.5)
	# Wave over?
	if rocks.is_empty():
		if clear_t <= 0.0:
			clear_t = 2.2
			sfx("level")
			popup("WAVE %d CLEAR" % level, Vector2(VW * 0.5, 90), CYAN, 1.8)
		else:
			clear_t -= dt
			if clear_t <= 0.0:
				level += 1
				_new_wave()


func _fly(dt: float, inp: ArcadeInput) -> void:
	ship.inv = maxf(float(ship.inv) - dt, 0.0)
	if warp_t > 0.0:
		warp_t -= dt
		if warp_t <= 0.0:
			sfx("warp", 1.3, -3.0)
		return
	var thrust := 0.0
	if inp.analog and inp.dir.length() > 0.25:
		# Point the stick where you want to go; push it further to thrust.
		var want := atan2(inp.dir.x, -inp.dir.y)
		var diff := wrapf(want - float(ship.a), -PI, PI)
		ship.a = float(ship.a) + clampf(diff, -TURN_ANALOG * dt, TURN_ANALOG * dt)
		if inp.dir.length() > 0.65 and absf(diff) < 1.0:
			thrust = clampf((inp.dir.length() - 0.55) / 0.4, 0.0, 1.0)
	else:
		ship.a = float(ship.a) + inp.dir.x * TURN * dt
		if inp.dir.y < -0.5:
			thrust = 1.0
	var v: Vector2 = ship.v
	if thrust > 0.0:
		v += ship_dir() * THRUST * thrust * dt
		if not bool(ship.thrust):
			sfx("thrust", 1.0, -10.0)
	ship.thrust = thrust > 0.0
	v *= exp(-DRAG * dt)
	v = v.limit_length(MAX_V)
	ship.v = v
	ship.p = _wrap(Vector2(ship.p) + v * dt)
	# Fire: a tap fires at once; holding keeps firing.
	if (inp.a_just or (inp.a and fire_cd <= 0.0)) and shots.size() < MAX_SHOTS:
		fire_cd = AUTO_FIRE
		var d := ship_dir()
		shots.append({"p": Vector2(ship.p) + d * 7.0, "v": d * SHOT_SPEED + v * 0.5, "life": SHOT_LIFE})
		sfx("laser", 1.2, -6.0)
	# Warp.
	if inp.b_just and warp_cool <= 0.0:
		warp()


## Jump to a random spot (you might land somewhere worse).
func warp() -> void:
	warps += 1
	warp_cool = WARP_COOL
	warp_t = 0.45
	_burst(ship.p, VIOLET, 14)
	ship.p = Vector2(rng.randf_range(12.0, VW - 12.0), rng.randf_range(12.0, VH - 12.0))
	ship.v = Vector2.ZERO
	sfx("warp", 0.8)


func _crash() -> void:
	lives -= 1
	ship.alive = false
	dead_t = 1.8
	warp_t = 0.0
	var p: Vector2 = ship.p
	_burst(p, Color(1.0, 0.8, 0.5), 24)
	for k in 5:
		var a := rng.randf() * TAU
		lines.append({"p": p, "v": Vector2(cos(a), sin(a)) * rng.randf_range(15.0, 45.0), "a": rng.randf() * TAU, "spin": rng.randf_range(-5.0, 5.0), "len": rng.randf_range(4.0, 8.0), "life": 1.6})
	sfx("die")
	flash(Color(1, 0.5, 0.3), 0.15)
	if not reduced:
		shake(3.0, 0.45)


func _tick_shots(dt: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		s.life = float(s.life) - dt
		var gone := float(s.life) <= 0.0
		if not gone:
			s.p = _wrap(Vector2(s.p) + Vector2(s.v) * dt)
			for r in rocks:
				if wrap_delta(s.p, r.p).length() < rock_r(r):
					_smash(r, Vector2(s.v))
					add_score(int(PTS[int(r.size)]))
					gone = true
					break
			if not gone:
				for h in hunters:
					if wrap_delta(s.p, h.p).length() < _hunter_r(h) + 1.0:
						_kill_hunter(h, false)
						gone = true
						break
		if gone:
			shots.remove_at(i)
		i -= 1


## Breaks a shard in two (or into dust if it's the smallest).
func _smash(r: Dictionary, hit_v: Vector2) -> void:
	var size := int(r.size)
	var p: Vector2 = r.p
	rocks.erase(r)
	smashed += 1
	_burst(p, _rock_color(r), 6 + size * 4)
	sfx("boom", [0.0, 1.5, 1.1, 0.8][size] as float, -2.0)
	if size > 1:
		for k in 2:
			var kid := add_rock(p, size - 1, Vector2(r.v) + hit_v * 0.08)
			kid.hue = float(r.hue)


func _hunter_r(h: Dictionary) -> float:
	return 9.0 if String(h.kind) == "big" else 5.5


func _tick_hunters(dt: float) -> void:
	hunter_t -= dt
	if hunter_t <= 0.0 and hunters.is_empty() and not rocks.is_empty():
		hunter_t = rng.randf_range(12.0, 20.0) * pow(0.92, float(mini(level - 1, 6)))
		var small_odds := clampf(float(score - 4000) / 20000.0, 0.0, 0.8)
		var kind := "small" if rng.randf() < small_odds else "big"
		var from_left := rng.randf() < 0.5
		var y := rng.randf_range(30.0, VH - 30.0)
		var spd := 55.0 if kind == "big" else 75.0
		hunters.append({"p": Vector2(-10.0 if from_left else VW + 10.0, y), "v": Vector2(spd if from_left else -spd, 0.0),
			"kind": kind, "fire_t": 1.0, "zig_t": 1.2})
		sfx("warp", 0.6, -6.0)
	var i := hunters.size() - 1
	while i >= 0:
		var h: Dictionary = hunters[i]
		h.zig_t = float(h.zig_t) - dt
		if float(h.zig_t) <= 0.0:
			h.zig_t = rng.randf_range(0.8, 1.6)
			var vv: Vector2 = h.v
			h.v = Vector2(vv.x, [0.0, 35.0, -35.0][rng.randi() % 3] as float)
		var p := Vector2(h.p) + Vector2(h.v) * dt
		p.y = fposmod(p.y, VH)
		h.p = p
		h.fire_t = float(h.fire_t) - dt
		if float(h.fire_t) <= 0.0 and hbolts.size() < 4:
			h.fire_t = 1.3 if String(h.kind) == "big" else 0.9
			var dir: Vector2
			if String(h.kind) == "small" and bool(ship.alive):
				var miss := clampf(0.5 - float(score) / 80000.0, 0.08, 0.5)
				dir = wrap_delta(h.p, ship.p).normalized().rotated(rng.randf_range(-miss, miss))
			else:
				dir = Vector2.from_angle(rng.randf() * TAU)
			hbolts.append({"p": Vector2(h.p) + dir * 8.0, "v": dir * 170.0, "life": 1.1})
			sfx("shoot", 0.7, -8.0)
		# Rustlers smash shards they fly into (no points for you).
		for r in rocks:
			if wrap_delta(h.p, r.p).length() < rock_r(r) + _hunter_r(h) * 0.8:
				_smash(r, Vector2.ZERO)
				hunters.remove_at(i)
				_burst(h.p, GOLD, 16)
				break
		if hunters.has(h) and (p.x < -20.0 or p.x > VW + 20.0):
			hunters.remove_at(i)
		i -= 1


func _kill_hunter(h: Dictionary, crashed: bool) -> void:
	var pts := int(HUNTER_PTS[String(h.kind)])
	add_score(pts, Vector2(h.p) + Vector2(0, -10), PINK)
	hunters_hit += 1
	_burst(h.p, GOLD, 22)
	sfx("hit", 0.7)
	hunters.erase(h)
	if not crashed and not reduced:
		shake(1.5, 0.2)


func _tick_hbolts(dt: float) -> void:
	var i := hbolts.size() - 1
	while i >= 0:
		var b: Dictionary = hbolts[i]
		b.life = float(b.life) - dt
		b.p = _wrap(Vector2(b.p) + Vector2(b.v) * dt)
		var gone := float(b.life) <= 0.0
		if not gone and bool(ship.alive) and warp_t <= 0.0 and float(ship.inv) <= 0.0 and wrap_delta(b.p, ship.p).length() < SHIP_R + 1.5:
			gone = true
			hbolts.remove_at(i)
			_crash()
			return
		if not gone:
			for r in rocks:
				if wrap_delta(b.p, r.p).length() < rock_r(r):
					_smash(r, Vector2(b.v))
					gone = true
					break
		if gone:
			hbolts.remove_at(i)
		i -= 1


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 200:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 90.0), "t": rng.randf_range(0.3, 0.7), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = _wrap(Vector2(q.p) + Vector2(q.v) * dt)
			q.v = Vector2(q.v) * 0.95
		i -= 1
	i = lines.size() - 1
	while i >= 0:
		var l: Dictionary = lines[i]
		l.life = float(l.life) - dt
		if float(l.life) <= 0.0:
			lines.remove_at(i)
		else:
			l.p = Vector2(l.p) + Vector2(l.v) * dt
			l.a = float(l.a) + float(l.spin) * dt
		i -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Turns to lead the nearest shard (or a Rustler) and fires; nudges away from
## anything closing in, and warps if a crash is a moment away.
func bot(inp: ArcadeInput) -> void:
	if not bool(ship.alive) or warp_t > 0.0:
		return
	var sp: Vector2 = ship.p
	var sv: Vector2 = ship.v
	# The most urgent threat: time to closest approach.
	var danger := INF
	var away := Vector2.ZERO
	var things: Array = []
	for r in rocks:
		things.append([r.p, r.v, rock_r(r) * 0.88])
	for h in hunters:
		things.append([h.p, h.v, _hunter_r(h)])
	for b in hbolts:
		things.append([b.p, b.v, 1.5])
	for th: Array in things:
		var d := wrap_delta(sp, th[0])
		var rv: Vector2 = Vector2(th[1]) - sv
		var reach: float = th[2] + SHIP_R + 6.0
		var tca := clampf(-d.dot(rv) / maxf(rv.length_squared(), 0.001), 0.0, 2.0)
		var miss := (d + rv * tca).length()
		if miss < reach and tca < danger:
			danger = tca
			away = -(d + rv * tca)
	if danger < 0.18 and warp_cool <= 0.0 and float(ship.inv) <= 0.0:
		inp.b_just = true
		return
	# Target: the nearest shard or Rustler, led for the shot's flight time.
	var aim := Vector2.ZERO
	var best := INF
	for r in rocks:
		var d := wrap_delta(sp, r.p)
		var tt := d.length() / SHOT_SPEED
		var lead := d + (Vector2(r.v) - sv * 0.5) * tt
		var cost := lead.length() - (40.0 if int(r.size) == 1 else 0.0)
		if cost < best:
			best = cost
			aim = lead
	for h in hunters:
		var d := wrap_delta(sp, h.p)
		var lead := d + Vector2(h.v) * d.length() / SHOT_SPEED
		if lead.length() - 60.0 < best:
			best = lead.length() - 60.0
			aim = lead
	var want := atan2(aim.x, -aim.y) if aim != Vector2.ZERO else float(ship.a)
	var thrust := false
	if danger < 0.9 and away != Vector2.ZERO:
		# Swing round and get out of the way.
		var flee := atan2(away.x, -away.y)
		if absf(wrapf(flee - float(ship.a), -PI, PI)) < 0.7:
			thrust = true
		want = flee
	elif sv.length() > 60.0:
		# Too fast: turn against the drift and brake.
		var back := atan2(-sv.x, sv.y)
		if absf(wrapf(back - float(ship.a), -PI, PI)) < 0.5:
			thrust = true
	var diff := wrapf(want - float(ship.a), -PI, PI)
	inp.dir.x = clampf(diff / (TURN * STEP * 2.0), -1.0, 1.0)
	if thrust:
		inp.dir.y = -1.0
	var in_range := best < 150.0
	inp.a = absf(diff) < 0.14 and in_range and danger >= 0.9
	inp.a_just = inp.a and fire_cd <= 0.0 and shots.size() < MAX_SHOTS


# ---------------------------------------------------------------- drawing
func _rock_color(r: Dictionary) -> Color:
	var base: Color = [CYAN, Color(0.4, 0.6, 1.0), VIOLET, PINK][int(r.size)]
	return base.lerp(Color(0.6, 0.9, 1.0), float(r.hue) * 0.3)


## Where to draw something of radius rad so it shows across the wrap edges.
func _copies(p: Vector2, rad: float) -> Array:
	var out: Array = [p]
	var xs: Array = [0.0]
	var ys: Array = [0.0]
	if p.x < rad:
		xs.append(VW)
	elif p.x > VW - rad:
		xs.append(-VW)
	if p.y < rad:
		ys.append(VH)
	elif p.y > VH - rad:
		ys.append(-VH)
	for x: float in xs:
		for y: float in ys:
			if x != 0.0 or y != 0.0:
				out.append(p + Vector2(x, y))
	return out


func draw_game() -> void:
	# A faint nebula and stars.
	# Soft nebula glows: rings of faint colour, densest in the middle.
	for i in 6:
		var f := 1.0 - float(i) / 6.0
		draw_circle(Vector2(240, 70), 30.0 + 70.0 * f, Color(0.35, 0.15, 0.5, 0.018))
		draw_circle(Vector2(70, 180), 24.0 + 56.0 * f, Color(0.1, 0.3, 0.5, 0.018))
	stars(60, 11)
	for r in rocks:
		for at: Vector2 in _copies(r.p, rock_r(r) + 2.0):
			_draw_rock(r, at)
	for h in hunters:
		for at: Vector2 in _copies(h.p, 12.0):
			_draw_hunter(h, at)
	for s in shots:
		var p: Vector2 = s.p
		var d := Vector2(s.v).normalized()
		draw_line(p - d * 4.0, p, Color(1.0, 0.95, 0.6, 0.4), 3.0)
		draw_line(p - d * 4.0, p, Color(1.0, 0.98, 0.8), 1.2)
	for b in hbolts:
		var bp: Vector2 = b.p
		draw_circle(bp, 3.0, Color(RED, 0.3))
		draw_circle(bp, 1.4, Color(1.0, 0.6, 0.5))
	if bool(ship.alive) and warp_t <= 0.0:
		var blink := float(ship.inv) > 0.0 and int(float(ship.inv) * 8.0) % 2 == 0
		for at: Vector2 in _copies(ship.p, 9.0):
			_draw_ship(at, float(ship.a), bool(ship.thrust), blink)
		if float(ship.inv) > 0.0:
			draw_arc(ship.p, 10.0, 0.0, TAU, 20, Color(CYAN, 0.35 * float(ship.inv) / 2.0 + 0.1), 1.0)
	elif bool(ship.alive):
		# Warping: a shrinking ring where the ship will appear.
		draw_arc(ship.p, 4.0 + warp_t * 30.0, 0.0, TAU, 20, Color(VIOLET, 0.7), 1.2)
	for l in lines:
		var lp: Vector2 = l.p
		var dv := Vector2.from_angle(float(l.a)) * float(l.len) * 0.5
		draw_line(lp - dv, lp + dv, Color(0.9, 0.95, 1.0, clampf(float(l.life), 0.0, 1.0)), 1.2)
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) / 0.35, 0.0, 1.0)))
	# HUD.
	text(UiKit.num(score), Vector2(6, 9), 11, GREEN)
	for k in mini(lives - 1, 8):
		_draw_ship(Vector2(10.0 + 11.0 * float(k), 24.0), 0.0, false, false, 0.6)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 9), 9, GOLD, 0.5)
	text("WAVE %d" % level, Vector2(VW - 6, 9), 9, VIOLET, 1.0)
	if warp_cool > 0.0 and bool(ship.alive):
		draw_rect(Rect2(VW - 46.0, 20.0, 40.0 * (1.0 - warp_cool / WARP_COOL), 2.0), Color(VIOLET, 0.8))
	if not bool(ship.alive) and dead_t <= 0.0 and lives > 0:
		text("clearing the way...", Vector2(VW * 0.5, VH * 0.5 + 24.0), 8, Color(1, 1, 1, 0.6), 0.5, false)


## A crystal shard: a dark faceted body, lighter facets and a neon rim.
func _draw_rock(r: Dictionary, at: Vector2) -> void:
	var rad := rock_r(r)
	var c := _rock_color(r)
	var shape: PackedVector2Array = r.pts
	var rot := float(r.rot)
	var pts := PackedVector2Array()
	for v in shape:
		pts.append(at + v.rotated(rot) * rad)
	draw_colored_polygon(pts, Color(c.darkened(0.72), 0.95))
	# Facets from a bright core.
	var core := at + Vector2(-0.2, -0.25).rotated(rot) * rad
	for k in range(0, pts.size(), 2):
		var tri := PackedVector2Array([core, pts[k], pts[(k + 1) % pts.size()]])
		draw_colored_polygon(tri, Color(c.darkened(0.45), 0.8))
	for k in pts.size():
		draw_line(core, pts[k], Color(c, 0.25), 0.8)
	pts.append(pts[0])
	draw_polyline(pts, Color(c, 0.35), 2.6)
	draw_polyline(pts, c, 1.0)
	draw_circle(core, maxf(rad * 0.1, 0.8), Color(1, 1, 1, 0.55))


## A Rustler: a battered saucer with a red eye that sweeps.
func _draw_hunter(h: Dictionary, at: Vector2) -> void:
	var big := String(h.kind) == "big"
	var k := 1.0 if big else 0.62
	var hull := Color(0.75, 0.6, 0.35) if big else Color(1.0, 0.45, 0.35)
	draw_circle(at, 12.0 * k, Color(hull, 0.12))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-11, 1) * k, at + Vector2(-5, -3) * k, at + Vector2(5, -3) * k, at + Vector2(11, 1) * k, at + Vector2(6, 4) * k, at + Vector2(-6, 4) * k]), hull)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -3) * k, at + Vector2(-2.5, -7) * k, at + Vector2(2.5, -7) * k, at + Vector2(4, -3) * k]), Color(0.6, 0.9, 1.0, 0.8))
	draw_line(at + Vector2(-10, 1) * k, at + Vector2(10, 1) * k, hull.darkened(0.5), 1.0)
	var sweep := sin(t * 5.0) * 6.0 * k
	draw_circle(at + Vector2(sweep, 2.0 * k), 1.4 * k + 0.4, RED)
	# Rivets and a dent or two.
	for i in 3:
		draw_circle(at + Vector2(-6.0 + 6.0 * float(i), -1.0) * k, 0.5, hull.darkened(0.4))


## The Prospector: a stubby triangle with a gold cockpit and drill nose.
## (Points are turned by hand: draw_set_transform would drop the screen shake.)
func _draw_ship(at: Vector2, a: float, thrust: bool, blink: bool, k := 1.0) -> void:
	if blink:
		return
	var xf := func(v: Vector2) -> Vector2: return at + v.rotated(a) * k
	var poly := func(vs: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v: Vector2 in vs:
			out.append(xf.call(v))
		return out
	if thrust:
		var fl := 6.0 + (0.0 if reduced else 3.0 * sin(t * 40.0))
		draw_colored_polygon(poly.call([Vector2(-2.5, 5), Vector2(2.5, 5), Vector2(0, 5 + fl)]), Color(1.0, 0.55, 0.2, 0.9))
		draw_colored_polygon(poly.call([Vector2(-1.2, 5), Vector2(1.2, 5), Vector2(0, 5 + fl * 0.6)]), Color(1.0, 0.95, 0.6))
	if k >= 1.0:
		draw_circle(at, 8.0, Color(CYAN, 0.1))
	var hull: Array = [Vector2(0, -8), Vector2(5.5, 5), Vector2(2, 3.5), Vector2(-2, 3.5), Vector2(-5.5, 5)]
	draw_colored_polygon(poly.call(hull), Color(0.9, 0.93, 1.0))
	var rim: PackedVector2Array = poly.call(hull)
	rim.append(rim[0])
	draw_polyline(rim, Color(CYAN, 0.8), 0.8 * k)
	draw_circle(xf.call(Vector2(0, -0.5)), 1.8 * k, GOLD)
	draw_line(xf.call(Vector2(0, -8)), xf.call(Vector2(0, -10)), Color(0.8, 0.8, 0.9), k)

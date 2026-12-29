extends ArcadeGame
## Canyon Run (terrain scroller style). Fly a fighter through five stretches
## of an alien canyon that scrolls by on its own: shoot ahead, drop bombs below,
## hit fuel tanks to keep flying, and bomb the Core at the far end to go round
## again, faster. The canyon, the enemies and the Core are this game's own.

const VW := 320.0
const VH := 240.0
const SEG := 8.0                   # terrain samples every 8 px
const TOP := 20.0                  # below the score line
const FLAT_Y := 206.0              # every stretch starts and ends on flat ground
const LEN := 1800.0                # each stretch, before its flat run-out
const SHIP_SPEED := 82.0
const LASER_SPEED := 300.0
const MAX_LASERS := 4
const LASER_COOL := 0.16
const MAX_BOMBS := 2
const BOMB_COOL := 0.35
const GRAVITY := 170.0
const FUEL_MAX := 100.0
const TANK_FUEL := 20.0
const EXTRA_AT := 10000
const STRETCHES := [
	{"name": "RED RIDGES", "sky": Color(0.12, 0.04, 0.08), "rock": Color(0.55, 0.16, 0.18), "edge": Color(1.0, 0.45, 0.35)},
	{"name": "DRONE GORGE", "sky": Color(0.05, 0.04, 0.14), "rock": Color(0.3, 0.2, 0.55), "edge": Color(0.75, 0.55, 1.0)},
	{"name": "METEOR FLATS", "sky": Color(0.1, 0.06, 0.03), "rock": Color(0.45, 0.3, 0.12), "edge": Color(1.0, 0.75, 0.3)},
	{"name": "CRYSTAL SPIRES", "sky": Color(0.02, 0.07, 0.1), "rock": Color(0.12, 0.38, 0.45), "edge": Color(0.4, 0.95, 1.0)},
	{"name": "THE CORE", "sky": Color(0.06, 0.06, 0.07), "rock": Color(0.3, 0.32, 0.36), "edge": Color(0.75, 0.85, 0.95)},
]

var stretch := 0                   # 0..4
var seeds: Array = []              # one per stretch, so a restart rebuilds the same canyon
var gnd := PackedFloat32Array()    # ground height (screen y) every SEG px
var cei := PackedFloat32Array()    # ceiling height (0: open sky)
var camx := 0.0                    # how far into this stretch the screen's left edge is
var me := Vector2(70, 110)
var fuel := FUEL_MAX
var lasers: Array = []             # world positions {p, v}
var bombs: Array = []              # {p, v}
var things: Array = []             # pods, tanks, drones, turrets, the core, wave markers
var rocks: Array = []              # meteors {p, v, r, spin}
var ebul: Array = []               # turret shots {p, v}
var bits: Array = []
var laser_t := 0.0
var bomb_t := 0.0
var meteor_t := 0.0
var state := "fly"                 # fly / dead / clear (the Core's gone) / missed
var state_t := 0.0
var next_extra := EXTRA_AT
var cores := 0
var why := ""
var _rng2 := RandomNumberGenerator.new()


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return (STRETCHES[stretch].sky as Color)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "LOOP %d" % level, "FUEL %d%%" % int(fuel)]


func over_line() -> String:
	return "loop %d, %s  ·  %d cores" % [level, String(STRETCHES[stretch].name).to_lower(), cores]


# ---------------------------------------------------------------- difficulty
func speed() -> float:
	return minf(46.0 + 5.0 * float(level - 1), 70.0)


func drain() -> float:
	return minf(2.5 + 0.2 * float(level - 1), 3.8)


## How far ahead of a pod you can be before it launches (0..1 of the time it waits).
func pod_eager() -> float:
	return minf(0.45 + 0.15 * float(level - 1), 1.0)


## How close (px, ahead of you) a pod lets you come before it lifts off.
func launch_at(th: Dictionary) -> float:
	return 55.0 + float(th.wait) * pod_eager()


func drone_speed() -> float:
	return minf(40.0 + 5.0 * float(level - 1), 70.0)


func turret_cool() -> float:
	return maxf(2.2 - 0.2 * float(level - 1), 1.0)


func meteor_every() -> float:
	return maxf(0.9 - 0.08 * float(level - 1), 0.45)


# ---------------------------------------------------------------- terrain
## Ground and ceiling heights at world x within this stretch.
func gy(x: float) -> float:
	return _sample(gnd, x)


func cy(x: float) -> float:
	return _sample(cei, x)


static func _sample(a: PackedFloat32Array, x: float) -> float:
	var f := clampf(x / SEG, 0.0, float(a.size() - 1) - 0.001)
	var i := int(f)
	return lerpf(a[i], a[i + 1], f - float(i))


func reset() -> void:
	clip_view = true      # the terrain runs a little past both edges
	lives = 3
	next_extra = EXTRA_AT
	cores = 0
	_new_loop()


func _new_loop() -> void:
	seeds.clear()
	for k in STRETCHES.size():
		seeds.append(rng.randi())
	_start(0)


## Builds stretch i (the same canyon every time it's flown this loop) and
## puts the fighter at its start with a full tank.
func _start(i: int) -> void:
	stretch = i
	_rng2.seed = int(seeds[i])
	_make_ground(i)
	_place_things(i)
	camx = 0.0
	me = Vector2(60, 110)
	fuel = FUEL_MAX if i == 0 or state == "dead" or state == "missed" else fuel
	lasers.clear()
	bombs.clear()
	rocks.clear()
	ebul.clear()
	meteor_t = 1.5
	state = "fly"
	state_t = 0.0
	popup(String(STRETCHES[i].name), Vector2(VW * 0.5, 70), (STRETCHES[i].edge as Color), 2.0)


func _make_ground(i: int) -> void:
	var n := int((LEN + VW + 40.0) / SEG) + 2
	gnd.resize(n)
	cei.resize(n)
	var r := _rng2
	var p1 := r.randf() * TAU
	var p2 := r.randf() * TAU
	var p3 := r.randf() * TAU
	var spires: Array = []          # [x, from ground?, tip y]
	if i == 3:
		var x := 300.0
		var up := true
		while x < LEN - 200.0:
			spires.append([x, up, r.randf_range(118.0, 140.0) if up else r.randf_range(95.0, 118.0)])
			x += r.randf_range(95.0, 140.0)
			up = not up if r.randf() < 0.75 else up
	for k in n:
		var x := float(k) * SEG
		var g := FLAT_Y
		var c := 0.0
		match i:
			0:
				g = 186.0 + 22.0 * sin(x * 0.011 + p1) + 12.0 * sin(x * 0.029 + p2) + 5.0 * sin(x * 0.07 + p3)
			1:
				g = 200.0 + 9.0 * sin(x * 0.021 + p1)
				c = 54.0 + 18.0 * sin(x * 0.013 + p2) + 8.0 * sin(x * 0.043 + p3)
			2:
				g = 211.0 + 5.0 * sin(x * 0.03 + p1)
			3:
				g = 212.0
				c = 32.0
				for s in spires:
					var sx: float = s[0]
					var d := absf(x - sx)
					if d < 18.0:
						var tip: float = s[2]
						var k2 := 1.0 - d / 18.0
						if bool(s[1]):
							g = minf(g, lerpf(212.0, tip, k2 * 0.6 + (0.4 if d < 6.0 else 0.0) * k2))
						else:
							c = maxf(c, lerpf(32.0, tip, k2 * 0.6 + (0.4 if d < 6.0 else 0.0) * k2))
			4:
				g = 208.0
				# Bunkers, and the pit the Core sits in near the end.
				var bx := fmod(x, 260.0)
				if x > 300.0 and x < LEN - 260.0 and bx > 170.0 and bx < 206.0:
					g = 188.0
				if absf(x - (LEN - 150.0)) < 26.0:
					g = 224.0
		# Blend to flat ground and open sky at both ends of the stretch.
		var lead := clampf(minf((x - 120.0) / 200.0, (LEN - x) / 160.0), 0.0, 1.0)
		lead = lead * lead * (3.0 - 2.0 * lead)
		if i == 4 and x < LEN:
			lead = maxf(lead, 1.0 if x > 300.0 else lead)
		gnd[k] = clampf(lerpf(FLAT_Y, g, lead), 120.0, 228.0)
		cei[k] = lerpf(0.0, c, lead) if c > 0.0 else 0.0


func _place_things(i: int) -> void:
	things.clear()
	var r := _rng2
	var x := 260.0
	var tanks_since := 0.0
	while x < LEN - 140.0:
		var roll := r.randf()
		var flat := absf(gy(x - 6.0) - gy(x + 6.0)) < 6.0
		var kind := ""
		if tanks_since > 120.0 and (roll < 0.35 or tanks_since > 220.0):
			kind = "tank"
		else:
			match i:
				0:
					kind = "pod" if roll < 0.75 else ""
				1:
					kind = "pod" if roll < 0.3 else ""
				2:
					kind = "pod" if roll < 0.25 else ""
				3:
					kind = "turret" if roll < 0.45 else ""
				4:
					kind = "turret" if roll < 0.4 else ("pod" if roll < 0.75 else "")
		if kind != "" and (flat or kind == "pod"):
			things.append({"k": kind, "x": x, "y": gy(x), "air": false, "vy": 0.0, "cool": r.randf_range(0.5, turret_cool()), "wait": r.randf_range(0.0, 110.0)})
			if kind == "tank":
				tanks_since = 0.0
		var stepx := r.randf_range(34.0, 70.0)
		x += stepx
		tanks_since += stepx
	if i == 1:
		var w := 320.0
		while w < LEN - 200.0:
			things.append({"k": "wave", "x": w})
			w += r.randf_range(170.0, 240.0)
	if i == 4:
		things.append({"k": "core", "x": LEN - 150.0, "y": gy(LEN - 150.0), "air": false})


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	match state:
		"fly":
			camx += speed() * dt
			_fly(dt, inp)
			if state != "fly":
				return
			_move_weapons(dt)
			_move_things(dt)
			_move_rocks(dt)
			_move_ebul(dt)
			_crashes()
			if state == "fly" and camx >= LEN:
				if stretch == 4:
					state = "missed"
					state_t = 1.6
					popup("THE CORE GOT AWAY", Vector2(VW * 0.5, 80), RED, 1.6)
					popup("ROUND AGAIN", Vector2(VW * 0.5, 96), WHITE, 1.6)
				else:
					_start(stretch + 1)
		"dead":
			_move_rocks(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_start(stretch)
		"clear":
			camx += speed() * dt
			me.x += 60.0 * dt
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_loop()
		"missed":
			camx += speed() * dt
			state_t -= dt
			if state_t <= 0.0:
				_start(4)


func _fly(dt: float, inp: ArcadeInput) -> void:
	var d := inp.dir
	if d.length() > 1.0:
		d = d.normalized()
	fuel = maxf(fuel - drain() * dt, 0.0)
	if fuel <= 0.0:
		# Out of fuel: the engine dies and down you go.
		d.y = maxf(d.y, 0.0)
		me.y += 45.0 * dt
	me += d * SHIP_SPEED * dt
	me.x = clampf(me.x, 14.0, 210.0)
	me.y = clampf(me.y, TOP + 4.0, VH - 4.0)
	laser_t -= dt
	bomb_t -= dt
	if inp.a and laser_t <= 0.0 and lasers.size() < MAX_LASERS and fuel > 0.0:
		lasers.append({"p": Vector2(camx + me.x + 9.0, me.y + 0.5), "v": speed() + LASER_SPEED})
		laser_t = LASER_COOL
		sfx("laser", 1.4, -8.0)
	if inp.b_just and bomb_t <= 0.0 and bombs.size() < MAX_BOMBS and fuel > 0.0:
		bombs.append({"p": Vector2(camx + me.x, me.y + 4.0), "v": Vector2(speed() + 28.0, 25.0)})
		bomb_t = BOMB_COOL
		sfx("drain", 1.6, -6.0)


func _move_weapons(dt: float) -> void:
	for l in lasers:
		var p: Vector2 = l.p
		var hit := false
		for k in 3:
			p.x += float(l.v) * dt / 3.0
			if p.y >= gy(p.x) or (cy(p.x) > 0.0 and p.y <= cy(p.x)):
				hit = true
				_spark(p, CYAN, 2)
				break
			var th := _thing_at(p, 5.0, false)
			if not th.is_empty():
				_destroy(th)
				hit = true
				break
			for m in rocks:
				if not bool(m.get("dead", false)) and (m.p as Vector2).distance_to(p) < float(m.r) + 1.5:
					hit = true
					m.hp = int(m.hp) - 1
					if int(m.hp) <= 0:
						m.dead = true
						add_score(30 * int(m.size), (m.p as Vector2) - Vector2(camx, 10), Color(1.0, 0.7, 0.35))
						_spark(m.p, Color(1.0, 0.6, 0.25), 8)
						sfx("boom", 1.6, -7.0)
						_check_extra()
					else:
						_spark(p, GOLD, 3)
						sfx("hit", 0.7, -9.0)
					break
			if hit:
				break
		l.p = p
		l["dead"] = hit or p.x > camx + VW + 10.0
	lasers = lasers.filter(func(l: Dictionary) -> bool: return not bool(l.dead))
	for b in bombs:
		var p: Vector2 = b.p
		var v: Vector2 = b.v
		v.y += GRAVITY * dt
		p += v * dt
		b.v = v
		b.p = p
		var air := _thing_at(p, 4.0, true)
		if not air.is_empty():
			_destroy(air)
			b["dead"] = true
		elif p.y >= gy(p.x) - 1.0 or (cy(p.x) > 0.0 and p.y <= cy(p.x)):
			_blast(Vector2(p.x, minf(p.y, gy(p.x))))
			b["dead"] = true
	bombs = bombs.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))


## A ground blast takes out what's on the ground nearby.
func _blast(p: Vector2) -> void:
	_spark(p, GOLD, 8)
	sfx("boom", 1.4, -6.0)
	for th in things:
		var k := String(th.k)
		if k == "wave" or bool(th.get("air", false)) or bool(th.get("dead", false)):
			continue
		if absf(float(th.x) - p.x) < 11.0 and absf(float(th.y) - p.y) < 14.0:
			_destroy(th)


## The thing (if any) at world point p: in the air only, or anything a laser
## can hit (the Core takes bombs only).
func _thing_at(p: Vector2, r: float, air_only: bool) -> Dictionary:
	for th in things:
		var k := String(th.k)
		if k == "wave" or bool(th.get("dead", false)):
			continue
		if air_only and not bool(th.get("air", false)) and k != "drone":
			continue
		if k == "core" and not air_only:
			continue
		var c := thing_pos(th)
		var half := thing_half(k)
		if absf(c.x - p.x) < half.x + r * 0.3 and absf(c.y - p.y) < half.y + r * 0.3:
			return th
	return {}


## Where a thing's middle is (world).
static func thing_pos(th: Dictionary) -> Vector2:
	var k := String(th.k)
	var y: float = th.y
	match k:
		"pod":
			return Vector2(float(th.x), y - 6.0)
		"tank":
			return Vector2(float(th.x), y - 5.0)
		"turret":
			return Vector2(float(th.x), y - 4.0)
		"core":
			return Vector2(float(th.x), y - 9.0)
	return Vector2(float(th.x), y)


static func thing_half(k: String) -> Vector2:
	match k:
		"pod":
			return Vector2(3.0, 6.0)
		"tank":
			return Vector2(6.0, 5.0)
		"turret":
			return Vector2(6.0, 4.0)
		"core":
			return Vector2(10.0, 9.0)
		"drone":
			return Vector2(5.0, 5.0)
	return Vector2(4.0, 4.0)


func _destroy(th: Dictionary) -> void:
	if bool(th.get("dead", false)):
		return
	th.dead = true
	var k := String(th.k)
	var at := thing_pos(th) - Vector2(camx, 0)
	match k:
		"pod":
			add_score(80 if bool(th.air) else 50, at + Vector2(0, -8), GOLD)
			_spark(thing_pos(th), RED, 8)
			sfx("boom", 1.3, -4.0)
		"tank":
			add_score(150, at + Vector2(0, -8), GREEN)
			fuel = minf(fuel + TANK_FUEL, FUEL_MAX)
			_spark(thing_pos(th), GREEN, 10)
			sfx("powerup", 1.2, -3.0)
		"drone":
			add_score(100, at + Vector2(0, -8), VIOLET)
			_spark(thing_pos(th), VIOLET, 8)
			sfx("pop", 1.0, -3.0)
		"turret":
			add_score(120, at + Vector2(0, -8), CYAN)
			_spark(thing_pos(th), CYAN, 8)
			sfx("boom", 1.1, -4.0)
		"core":
			var pts := 1000 * level
			add_score(pts, at + Vector2(0, -16), WHITE)
			cores += 1
			_spark(thing_pos(th), WHITE, 30)
			_spark(thing_pos(th), GOLD, 20)
			popup("CORE DESTROYED", Vector2(VW * 0.5, 80), GOLD, 2.5)
			sfx("win")
			if not reduced:
				shake(4.0, 0.6)
				flash(Color(1.0, 0.9, 0.6), 0.3)
			state = "clear"
			state_t = 2.8
			ebul.clear()
	_check_extra()


func _move_things(dt: float) -> void:
	for th in things:
		if bool(th.get("dead", false)):
			continue
		var k := String(th.k)
		var sx := float(th.x) - camx
		match k:
			"wave":
				if sx < VW + 10.0:
					th.dead = true
					var base := _rng2.randf_range(TOP + 40.0, 150.0)
					for n in 4:
						things.append({"k": "drone", "x": camx + VW + 12.0 + 22.0 * float(n), "y": base, "base": base, "ph": float(n) * 0.9, "air": true, "age": 0.0})
			"pod":
				if not bool(th.air):
					# Each pod waits until you're within its own distance, then lifts off.
					if sx > me.x - 8.0 and sx - me.x < launch_at(th):
						th.air = true
						th.vy = -_rng2.randf_range(45.0, 70.0)
						sfx("launch", 1.5, -8.0)
				else:
					th.vy = float(th.vy) - 30.0 * dt
					th.y = float(th.y) + float(th.vy) * dt
					if float(th.y) < -12.0:
						th.dead = true
			"drone":
				th.age = float(th.age) + dt
				th.x = float(th.x) - (drone_speed() - speed() * 0.0) * dt
				th.y = clampf(float(th.base) + 34.0 * sin(float(th.age) * 2.6 + float(th.ph)), TOP + 6.0, gy(float(th.x)) - 10.0)
				if cy(float(th.x)) > 0.0:
					th.y = maxf(float(th.y), cy(float(th.x)) + 8.0)
			"turret":
				th.cool = float(th.cool) - dt
				if float(th.cool) <= 0.0 and sx < VW - 10.0 and sx > me.x + 20.0:
					var from := thing_pos(th) + Vector2(-3, -5)
					var to := Vector2(camx + me.x, me.y) - from
					if to.x < 0.0:
						ebul.append({"p": from, "v": to.normalized() * 70.0})
						sfx("shoot", 0.8, -9.0)
					th.cool = turret_cool()
		if float(th.x) - camx < -30.0:
			th.dead = true
	things = things.filter(func(th: Dictionary) -> bool: return not bool(th.get("dead", false)))


func _move_rocks(dt: float) -> void:
	if stretch == 2 and state == "fly" and camx > 160.0 and camx < LEN - 120.0:
		meteor_t -= dt
		if meteor_t <= 0.0:
			meteor_t = meteor_every() * _rng2.randf_range(0.7, 1.3)
			var y := _rng2.randf_range(TOP, 150.0)
			var v := Vector2(-_rng2.randf_range(70.0, 110.0), _rng2.randf_range(15.0, 45.0))
			var big := _rng2.randf() < 0.45
			rocks.append({"p": Vector2(camx + VW + 12.0, y), "v": v, "r": _rng2.randf_range(5.8, 7.0) if big else _rng2.randf_range(3.8, 5.0),
				"hp": 2 if big else 1, "size": 2 if big else 1, "spin": _rng2.randf() * TAU})
	for m in rocks:
		m.p = (m.p as Vector2) + (m.v as Vector2) * dt
		m.spin = float(m.spin) + dt * 3.0
		var p: Vector2 = m.p
		if p.y + float(m.r) >= gy(p.x):
			m.dead = true
			_spark(p, Color(1.0, 0.6, 0.25), 5)
		elif p.x - camx < -20.0:
			m.dead = true
	rocks = rocks.filter(func(m: Dictionary) -> bool: return not bool(m.get("dead", false)))


func _move_ebul(dt: float) -> void:
	for b in ebul:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		var p: Vector2 = b.p
		b["dead"] = p.y >= gy(p.x) or (cy(p.x) > 0.0 and p.y <= cy(p.x)) or p.x - camx < -10.0 or p.y < 0.0
	ebul = ebul.filter(func(b: Dictionary) -> bool: return not bool(b.dead))


## Ground, ceiling, anything flying or the turrets' shots.
func _crashes() -> void:
	var w := Vector2(camx + me.x, me.y)
	for pt in [Vector2(8, 0.5), Vector2(-7, 3), Vector2(-7, -3), Vector2(0, 3), Vector2(2, -2.5)]:
		var q: Vector2 = w + (pt as Vector2)
		if q.y >= gy(q.x):
			_crash("ground")
			return
		var c := cy(q.x)
		if c > 0.0 and q.y <= c:
			_crash("rock")
			return
	for th in things:
		var k := String(th.k)
		if k == "wave" or k == "core" or bool(th.get("dead", false)):
			continue
		if k == "tank" or k == "turret" or (k == "pod" and not bool(th.air)):
			if Rect2(thing_pos(th) - thing_half(k), thing_half(k) * 2.0).intersects(Rect2(w - Vector2(7, 3), Vector2(15, 6))):
				_destroy(th)
				_crash(k)
				return
			continue
		if thing_pos(th).distance_to(w) < 8.0:
			_destroy(th)
			_crash(k)
			return
	for m in rocks:
		if (m.p as Vector2).distance_to(w) < float(m.r) + 4.0:
			_crash("meteor")
			return
	for b in ebul:
		if (b.p as Vector2).distance_to(w) < 5.0:
			_crash("shot")
			return


func _crash(reason: String) -> void:
	if state != "fly":
		return
	why = reason
	lives -= 1
	state = "dead"
	state_t = 2.0
	_spark(Vector2(camx + me.x, me.y), CYAN, 16)
	_spark(Vector2(camx + me.x, me.y), GOLD, 10)
	sfx("die")
	if not reduced:
		shake(3.5, 0.5)
		flash(Color(1.0, 0.6, 0.3), 0.2)


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 50), GREEN, 1.5)


func _spark(p: Vector2, c: Color, n: int) -> void:
	if reduced:
		n = mini(n, 4)
	for k in n:
		bits.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0), "life": rng.randf_range(0.3, 0.7), "c": c})


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) * 0.93 + Vector2(0, 30.0 * dt)
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Keeps to a safe height over the stretch ahead (low enough to bomb, higher
## where meteors fall), picks among a few heights the one that stays furthest
## from anything flying, fires all the time and drops a bomb when one would
## land on a ground target. It looks again only every 0.1 to 0.18 s and
## sometimes overlooks a threat.
var _lapse := -1                   # the index of a threat overlooked this look (-1: none)
var _want_y := 110.0
var _want_x := 64.0
var _think := 0.0


func bot(inp: ArcadeInput) -> void:
	if state != "fly":
		return
	_think -= STEP
	if _think <= 0.0:
		_think = rng.randf_range(0.1, 0.18)
		_bot_think(inp)
	var dy := _want_y - me.y
	var dx := _want_x - me.x
	inp.dir = Vector2(clampf(dx / 8.0, -1.0, 1.0), clampf(dy / 6.0, -1.0, 1.0))
	inp.a = true


func _bot_think(inp: ArcadeInput) -> void:
	var lo := TOP + 8.0
	var hi := VH - 6.0
	# The terrain is straight between its points every SEG px, so its highest
	# and lowest over a stretch are at those points (or the stretch's ends).
	var x0 := floorf((camx + me.x - 12.0) / SEG) * SEG
	for k in 8:
		var x := x0 + float(k) * SEG
		hi = minf(hi, gy(x) - 13.0)
		var c := cy(x)
		if c > 0.0:
			lo = maxf(lo, c + 12.0)
	if hi < lo:
		var mid := (hi + lo) * 0.5
		hi = mid
		lo = mid
	var pref := hi - 26.0
	if stretch == 2:
		pref = lerpf(lo, hi, 0.75)
	if fuel < 40.0:
		pref = hi - 16.0
	pref = clampf(pref, lo, hi)
	# A lapse now and then: something flying goes unnoticed this look.
	_lapse = rng.randi() % 9 if rng.randf() < 0.45 else -1
	var best_y := pref
	var best_v := -1.0e9
	for o in [0.0, -22.0, 22.0, -44.0, 44.0, -70.0, 70.0]:
		var y := clampf(pref + float(o), lo, hi)
		var v := minf(_clearance(y), 34.0) * 3.0 - absf(y - pref) * 0.25
		if v > best_v:
			best_v = v
			best_y = y
	_want_y = best_y
	_want_x = 64.0 if best_v > 60.0 else 40.0
	# A bomb that would land on something?
	if bombs.size() < MAX_BOMBS and bomb_t <= 0.0:
		var land := _bomb_lands()
		for th in things:
			var k := String(th.k)
			if (k == "tank" or k == "turret" or k == "core" or (k == "pod" and not bool(th.air))) and absf(float(th.x) - land) < 6.0:
				inp.b = true
				inp.b_just = true
				break


## How close anything flying comes to a fighter heading for height y over
## the next second (it misses some now and then).
func _clearance(y: float) -> float:
	var best := 999.0
	var sp := speed()
	for tau in [0.15, 0.35, 0.55, 0.8]:
		var tt: float = tau
		var my := me.y + clampf(y - me.y, -SHIP_SPEED * tt, SHIP_SPEED * tt)
		var mp := Vector2(camx + me.x + sp * tt, my)
		var n := -1
		for th in things:
			var k := String(th.k)
			if k == "drone" or k == "pod":
				n += 1
				if n == _lapse:
					continue
			if k == "drone":
				var age := float(th.age) + tt
				var dp := Vector2(float(th.x) - drone_speed() * tt, float(th.base) + 34.0 * sin(age * 2.6 + float(th.ph)))
				best = minf(best, dp.distance_to(mp) - 6.0)
			elif k == "pod":
				var pp := thing_pos(th)
				if bool(th.air):
					pp.y += float(th.vy) * tt - 15.0 * tt * tt
				else:
					# When will it lift off? Then it climbs at about 57 px/s.
					var ahead := float(th.x) - camx - me.x
					if ahead < -10.0 or ahead > 220.0:
						continue
					var wait := maxf((ahead - launch_at(th)) / sp, 0.0)
					var up := maxf(tt - wait, 0.0)
					pp.y -= 57.0 * up + 15.0 * up * up
				best = minf(best, Vector2(pp.x, pp.y).distance_to(mp) - 7.0)
		for m in rocks:
			if rng.randf() < 0.06:
				continue
			var rp: Vector2 = (m.p as Vector2) + (m.v as Vector2) * tt
			best = minf(best, rp.distance_to(mp) - float(m.r) - 4.0)
		for b in ebul:
			var bp: Vector2 = (b.p as Vector2) + (b.v as Vector2) * tt
			best = minf(best, bp.distance_to(mp) - 4.0)
	return best


## Where (world x) a bomb dropped now would hit the ground.
func _bomb_lands() -> float:
	var p := Vector2(camx + me.x, me.y + 4.0)
	var v := Vector2(speed() + 28.0, 25.0)
	for k in 120:
		v.y += GRAVITY / 30.0
		p += v / 30.0
		if p.y >= gy(p.x):
			return p.x
	return -1000.0


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	var st: Dictionary = STRETCHES[stretch]
	_draw_far(st)
	_draw_ground(st)
	for th in things:
		_draw_thing(th)
	for m in rocks:
		_draw_rock(m)
	for b in ebul:
		var p: Vector2 = (b.p as Vector2) - Vector2(camx, 0)
		glow_circle(p, 1.8, Color(1.0, 0.45, 0.3), true)
	for l in lasers:
		var p2: Vector2 = (l.p as Vector2) - Vector2(camx, 0)
		glow_line(p2 - Vector2(9, 0), p2, CYAN, 1.4)
	for b in bombs:
		var p3: Vector2 = (b.p as Vector2) - Vector2(camx, 0)
		draw_circle(p3, 2.2, Color(1.0, 0.8, 0.3))
		draw_circle(p3 + Vector2(-0.6, -0.6), 0.9, Color(1, 1, 1))
	if state == "fly" or state == "clear" or state == "missed":
		_draw_ship(me)
	for b in bits:
		var a := clampf(float(b.life) * 2.5, 0.0, 1.0)
		var bp: Vector2 = (b.p as Vector2) - Vector2(camx, 0)
		draw_rect(Rect2(bp - Vector2(0.9, 0.9), Vector2(1.8, 1.8)), Color(b.c as Color, a))
	_draw_hud(st)


## Far-off canyon walls (slower, for depth) and a few stars.
func _draw_far(st: Dictionary) -> void:
	stars(30, 77 + stretch, Color(0.8, 0.8, 1.0))
	var far := Color((st.rock as Color).darkened(0.55), 1.0)
	var pts := PackedVector2Array()
	var off := fmod(camx * 0.3, 64.0)
	pts.append(Vector2(0, VH))
	for k in 12:
		var x := float(k) * 32.0 - off
		var wx := camx * 0.3 + float(k) * 32.0 - off
		pts.append(Vector2(x, 150.0 + 18.0 * sin(wx * 0.02) + 10.0 * sin(wx * 0.057)))
	pts.append(Vector2(VW + 32.0, VH))
	draw_colored_polygon(pts, far)


func _draw_ground(st: Dictionary) -> void:
	var rock: Color = st.rock
	var edge: Color = st.edge
	var x0 := floorf(camx / SEG) * SEG
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var has_ceiling := false
	var x := x0
	while x <= camx + VW + SEG:
		top.append(Vector2(x - camx, gy(x)))
		var c := cy(x)
		bot.append(Vector2(x - camx, c))
		has_ceiling = has_ceiling or c > 0.0
		x += SEG
	var poly := top.duplicate()
	poly.append(Vector2(top[top.size() - 1].x, VH))
	poly.append(Vector2(top[0].x, VH))
	draw_colored_polygon(poly, rock)
	# A darker band under the edge, then the neon edge.
	for i in range(top.size() - 1):
		var a := top[i]
		var b := top[i + 1]
		draw_colored_polygon(PackedVector2Array([a + Vector2(0, 5), b + Vector2(0, 5), b + Vector2(0, 14), a + Vector2(0, 14)]), Color(rock.darkened(0.3), 1.0))
	glow_poly(top, edge, 1.4, false)
	if has_ceiling:
		var cpoly := PackedVector2Array()
		for p in bot:
			cpoly.append(Vector2(p.x, maxf(p.y, TOP - 2.0)))
		var cp := cpoly.duplicate()
		cp.append(Vector2(cpoly[cpoly.size() - 1].x, TOP - 2.0))
		cp.append(Vector2(cpoly[0].x, TOP - 2.0))
		draw_colored_polygon(cp, rock)
		glow_poly(cpoly, edge, 1.4, false)


func _draw_thing(th: Dictionary) -> void:
	var k := String(th.k)
	if k == "wave":
		return
	var p := thing_pos(th) - Vector2(camx, 0)
	if p.x < -20.0 or p.x > VW + 20.0:
		return
	match k:
		"pod":
			var c := Color(1.0, 0.35, 0.35)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(2.5, -3), p + Vector2(2.5, 5), p + Vector2(-2.5, 5), p + Vector2(-2.5, -3)]), Color(0.9, 0.9, 0.95))
			draw_rect(Rect2(p + Vector2(-2.5, -1), Vector2(5, 1.5)), c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, 2), p + Vector2(-4.5, 6), p + Vector2(-2.5, 5)]), c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(2.5, 2), p + Vector2(4.5, 6), p + Vector2(2.5, 5)]), c)
			if bool(th.air):
				var fl := 3.0 + (0.0 if reduced else sin(t * 40.0) * 1.5)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-1.8, 6), p + Vector2(1.8, 6), p + Vector2(0, 6 + fl + 3.0)]), Color(1.0, 0.75, 0.3))
		"tank":
			var g := Color(0.35, 0.9, 0.45)
			draw_rect(Rect2(p + Vector2(-6, -4), Vector2(12, 9)), Color(0.18, 0.4, 0.22))
			draw_circle(p + Vector2(-3, -4), 3.0, Color(0.25, 0.55, 0.3))
			draw_circle(p + Vector2(3, -4), 3.0, Color(0.25, 0.55, 0.3))
			draw_rect(Rect2(p + Vector2(-6, -1), Vector2(12, 2)), g)
			# A fuel drop on the side.
			draw_circle(p + Vector2(0, 3), 1.6, Color(1.0, 0.85, 0.3))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-1.4, 2.4), p + Vector2(1.4, 2.4), p + Vector2(0, 0)]), Color(1.0, 0.85, 0.3))
		"drone":
			var spin := t * 5.0 + float(th.ph)
			var w := 5.0 * absf(cos(spin))
			draw_arc(p, 5.0, 0.0, TAU, 16, Color(0.75, 0.5, 1.0), 2.0)
			draw_line(p - Vector2(w, 0), p + Vector2(w, 0), Color(1.0, 0.85, 1.0), 1.2)
			draw_circle(p, 1.4, Color(1.0, 0.4, 0.9))
		"turret":
			var to := (Vector2(me.x, me.y) - p).normalized()
			if to.x > 0.0:
				to = Vector2(-0.3, -1).normalized()
			draw_line(p + Vector2(0, -2), p + Vector2(0, -2) + to * 7.0, Color(0.75, 0.9, 1.0), 2.0)
			draw_arc(p + Vector2(0, 2), 6.0, PI, TAU, 12, Color(0.35, 0.75, 0.9), 3.0)
			draw_rect(Rect2(p + Vector2(-7, 1), Vector2(14, 4)), Color(0.25, 0.45, 0.6))
			draw_circle(p + Vector2(0, -1), 1.2, RED if float(th.cool) < 0.4 else Color(0.4, 0.2, 0.2))
		"core":
			var pulse := 0.0 if reduced else sin(t * 4.0) * 1.2
			draw_rect(Rect2(p + Vector2(-16, 2), Vector2(32, 8)), Color(0.35, 0.37, 0.42))
			glow_circle(p, 9.0 + pulse, Color(1.0, 0.55, 0.85), true)
			draw_circle(p, 6.5 + pulse * 0.5, Color(1.0, 0.85, 0.95))
			for n in 3:
				var a := t * 1.5 + TAU * float(n) / 3.0
				draw_arc(p, 11.5, a, a + 0.9, 8, Color(1.0, 0.6, 0.9, 0.8), 1.2)
			text("CORE", p + Vector2(0, -15), 6, Color(1.0, 0.8, 0.95), 0.5, false)


func _draw_rock(m: Dictionary) -> void:
	var p: Vector2 = (m.p as Vector2) - Vector2(camx, 0)
	var r: float = m.r
	var v := (m.v as Vector2).normalized()
	draw_colored_polygon(PackedVector2Array([p + v.orthogonal() * r * 0.7, p - v * r * 3.2, p - v.orthogonal() * r * 0.7]), Color(1.0, 0.55, 0.2, 0.45))
	var pts := PackedVector2Array()
	for k in 7:
		var a := float(m.spin) + TAU * float(k) / 7.0
		pts.append(p + Vector2.from_angle(a) * r * (0.8 + 0.25 * sin(float(k) * 2.3)))
	draw_colored_polygon(pts, Color(0.55, 0.4, 0.3))
	draw_circle(p + Vector2(-r * 0.25, -r * 0.25), r * 0.3, Color(0.75, 0.6, 0.45))


func _draw_ship(p: Vector2) -> void:
	var hull := Color(0.85, 0.92, 1.0)
	var flame := 3.0 + (0.0 if reduced else sin(t * 50.0) * 1.2)
	if fuel > 0.0:
		draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -1.5), p + Vector2(-7, 1.5), p + Vector2(-8.0 - flame * 1.6, 0)]), Color(1.0, 0.7, 0.3))
	draw_colored_polygon(PackedVector2Array([p + Vector2(9, 0.5), p + Vector2(-7, -2.5), p + Vector2(-7, 3), p + Vector2(4, 2.5)]), hull)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-3, -1), p + Vector2(-8, -6), p + Vector2(-5, -1)]), Color(0.4, 0.8, 1.0))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 2.5), p + Vector2(-6, 6), p + Vector2(-4, 2.5)]), Color(0.3, 0.6, 0.9))
	draw_circle(p + Vector2(1.5, -0.6), 1.7, CYAN)
	draw_line(p + Vector2(-6, 1), p + Vector2(5, 1), Color(0.3, 0.6, 0.9), 0.8)


func _draw_hud(st: Dictionary) -> void:
	draw_rect(Rect2(0, 0, VW, TOP - 2.0), Color(0, 0, 0, 0.55))
	text(UiKit.num(score), Vector2(6, 13), 10, CYAN)
	for k in mini(lives, 5):
		_draw_mini_ship(Vector2(80.0 + 14.0 * float(k), 9.0))
	# Fuel gauge.
	var fx := 160.0
	text("FUEL", Vector2(fx - 26.0, 12), 6, GOLD, 0.0, false)
	draw_rect(Rect2(fx, 6, 60, 6), Color(0.15, 0.15, 0.2))
	var fc := GREEN if fuel > 40.0 else (GOLD if fuel > 20.0 else RED)
	if fuel <= 20.0 and not reduced and fmod(t, 0.4) < 0.2:
		fc = Color(fc, 0.4)
	draw_rect(Rect2(fx, 6, 60.0 * fuel / FUEL_MAX, 6), fc)
	# Five stretches, the current one lit, and how far through it you are.
	for k in 5:
		var r := Rect2(232.0 + 12.0 * float(k), 6, 10, 6)
		draw_rect(r, Color(0.2, 0.2, 0.28))
		if k < stretch:
			draw_rect(r, Color(0.55, 0.6, 0.7))
		elif k == stretch:
			draw_rect(Rect2(r.position, Vector2(10.0 * clampf(camx / LEN, 0.0, 1.0), 6)), (st.edge as Color))
	text("L%d" % level, Vector2(VW - 6.0, 12), 6, WHITE, 1.0, false)


func _draw_mini_ship(p: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(5, 0), p + Vector2(-4, -2), p + Vector2(-4, 2)]), Color(0.85, 0.92, 1.0))

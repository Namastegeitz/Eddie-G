extends ArcadeGame
## Soft Landing (lunar landing style). Turn the lander pod and fire its
## thruster to set it down gently on a flat pad: small pads multiply the
## points. One tank of fuel lasts the whole game; a crash costs fuel and a
## smooth landing earns a little back. The worlds, pod and look are this
## game's own.

const VW := 320.0
const VH := 240.0
const THRUST := 24.0                 # units/s² from the engine
const TURN_RATE := 2.6               # rad/s
const MAX_TILT := 1.6
const BURN := 26.0                   # fuel a second of thrust
const START_FUEL := 1000.0
const CRASH_FUEL := 150.0
const SMOOTH_FUEL := 60.0
const FUEL_EVERY := 2000             # points for a fuel drop
const FUEL_DROP := 150.0
const FOOT := Vector2(4.2, 4.6)      # the feet, from the pod's centre
const BODY_R := 3.4
const SAFE_VY := 10.0                # a landing (slower than this, level enough, on a pad)
const SAFE_VX := 5.0
const SAFE_TILT := 0.22
const SMOOTH_VY := 4.5               # a smooth one
const SMOOTH_VX := 2.0
const SMOOTH_TILT := 0.1
const ZOOM := 2.2
const PAD_W := {1: 44.0, 2: 30.0, 3: 21.0, 5: 14.0}
const WORLDS := [
	{"name": "PALE MOON", "g": 7.0, "wind": 0.0, "sky": Color(0.02, 0.02, 0.07), "rock": Color(0.28, 0.28, 0.36), "edge": Color(0.75, 0.8, 1.0), "planet": Color(0.3, 0.55, 0.9)},
	{"name": "CINDER ROCK", "g": 9.0, "wind": 0.0, "sky": Color(0.07, 0.02, 0.03), "rock": Color(0.36, 0.17, 0.14), "edge": Color(1.0, 0.55, 0.35), "planet": Color(0.95, 0.6, 0.25)},
	{"name": "GALE MOON", "g": 8.0, "wind": 2.5, "sky": Color(0.02, 0.05, 0.06), "rock": Color(0.16, 0.3, 0.3), "edge": Color(0.45, 1.0, 0.85), "planet": Color(0.6, 0.9, 0.85)},
	{"name": "IRON WORLD", "g": 11.0, "wind": 0.0, "sky": Color(0.04, 0.03, 0.06), "rock": Color(0.3, 0.26, 0.24), "edge": Color(0.95, 0.8, 0.55), "planet": Color(0.75, 0.5, 0.95)},
	{"name": "STORM MOON", "g": 9.5, "wind": 3.5, "sky": Color(0.05, 0.02, 0.08), "rock": Color(0.26, 0.17, 0.36), "edge": Color(0.85, 0.55, 1.0), "planet": Color(0.4, 0.85, 1.0)},
]

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var ang := 0.0                       # 0 upright; positive leans the nose right
var thrusting := false
var fuel := START_FUEL
var ground := PackedVector2Array()   # the surface, left to right
var pads: Array = []                 # {x0, x1, y, mult}
var state := "ready"                 # ready / fly / landed / crashed
var state_t := 0.0
var landings := 0
var smooth_landings := 0
var crashes := 0
var result := ""
var result2 := ""                    # the points or fuel under it
var wind_now := 0.0
var zoom := 1.0
var cam := Vector2(VW * 0.5, VH * 0.5)
var next_fuel := FUEL_EVERY
var parts: Array = []                # exhaust and sparks, in world units
var debris: Array = []               # bits of a crashed pod
var _snd_t := 0.0
var _beep_t := 0.0
var _phase := 0.0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return world().sky


func hud_lines() -> Array:
	return ["FUEL %d" % int(fuel), "LANDINGS %d" % landings, world().name]


func over_line() -> String:
	return "%d landings (%d smooth)  ·  %s" % [landings, smooth_landings, String(world().name).capitalize()]


func world() -> Dictionary:
	return WORLDS[(level - 1) % WORLDS.size()]


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true      # the zoomed view runs past the edges
	lives = 0
	fuel = START_FUEL
	landings = 0
	smooth_landings = 0
	crashes = 0
	next_fuel = FUEL_EVERY
	_make_ground()
	_spawn()


## A new surface for this level: four flat pads (x1, x2, x3, x5) in a random
## order with jagged rock between them, narrower and rougher as levels go on.
func _make_ground() -> void:
	var shrink := maxf(1.0 - 0.04 * float(level - 1), 0.72)
	var mults := [1, 2, 3, 5]
	for k in range(mults.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp: int = mults[k]
		mults[k] = mults[j]
		mults[j] = tmp
	var widths: Array = []
	var total := 0.0
	for m in mults:
		var w := maxf(float(PAD_W[m]) * shrink, 11.0 if int(m) == 5 else 14.0)
		widths.append(w)
		total += w
	# Five gaps (edges and between pads), each at least 16.
	var free := VW - total - 5.0 * 16.0
	var weights: Array = []
	var wsum := 0.0
	for k in 5:
		var wk := rng.randf_range(0.5, 1.5)
		weights.append(wk)
		wsum += wk
	pads.clear()
	var x := 0.0
	for k in 4:
		x += 16.0 + free * float(weights[k]) / wsum
		var py := rng.randf_range(150.0, 222.0)
		pads.append({"x0": x, "x1": x + float(widths[k]), "y": py, "mult": mults[k]})
		x += float(widths[k])
	# Rock between the pads.
	var rough := 18.0 + 4.0 * float(mini(level - 1, 8))
	ground = PackedVector2Array()
	var cx := 0.0
	var cy := rng.randf_range(120.0, 200.0)
	ground.append(Vector2(0.0, cy))
	for pd in pads + [{"x0": VW, "x1": VW, "y": rng.randf_range(120.0, 200.0), "mult": 0}]:
		var x0: float = pd.x0
		var ty: float = pd.y
		while x0 - cx > 14.0:
			cx += rng.randf_range(5.0, 11.0)
			if x0 - cx < 5.0:
				break
			# Wander, pulled towards the next pad's height as it nears.
			var pull := clampf(1.0 - (x0 - cx) / 60.0, 0.0, 1.0)
			cy += rng.randf_range(-rough, rough)
			cy = lerpf(cy, ty - rng.randf_range(0.0, 14.0), pull * 0.6)
			cy = clampf(cy, 106.0, 230.0)
			ground.append(Vector2(cx, cy))
		ground.append(Vector2(x0, ty))
		if float(pd.x1) > x0:
			ground.append(Vector2(float(pd.x1), ty))
		cx = float(pd.x1)
		cy = ty
	_phase = rng.randf() * TAU


func _spawn() -> void:
	var left := rng.randf() < 0.5
	pos = Vector2(22.0 if left else VW - 22.0, 44.0)
	var sx := 12.0 + 1.5 * float(mini(level - 1, 8))
	vel = Vector2(sx if left else -sx, 0.0)
	ang = 0.0
	thrusting = false
	zoom = 1.0
	cam = Vector2(VW * 0.5, VH * 0.5)
	state = "ready"
	state_t = 1.4
	result = ""
	result2 = ""
	_bot_pad = {}
	_descending = false


# ---------------------------------------------------------------- the surface
## Height of the surface at x (bigger is lower down).
func y_at(x: float) -> float:
	if x <= ground[0].x:
		return ground[0].y
	var lo := 0
	var hi := ground.size() - 1
	while hi - lo > 1:
		@warning_ignore("integer_division")
		var mid := (lo + hi) / 2
		if ground[mid].x <= x:
			lo = mid
		else:
			hi = mid
	var a := ground[lo]
	var b := ground[hi]
	if b.x - a.x < 0.0001:
		return minf(a.y, b.y)
	return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))


## The pad under x, or an empty dictionary.
func pad_at(x: float) -> Dictionary:
	for pd in pads:
		if x >= float(pd.x0) and x <= float(pd.x1):
			return pd
	return {}


func nose() -> Vector2:
	return Vector2(sin(ang), -cos(ang))


func to_world(local: Vector2) -> Vector2:
	return pos + local.rotated(ang)


func feet() -> Array:
	return [to_world(Vector2(-FOOT.x, FOOT.y)), to_world(Vector2(FOOT.x, FOOT.y))]


## Height above the surface straight below.
func altitude() -> float:
	return y_at(pos.x) - (pos.y + FOOT.y)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	var w := world()
	# Gusts that come and go (and now and then turn round), calmer near the ground.
	wind_now = float(w.wind) * (0.55 + 0.45 * sin(t * 0.45 + _phase)) * (1.0 if sin(t * 0.13 + _phase) > -0.6 else -1.0)
	wind_now *= clampf(altitude() / 40.0, 0.3, 1.0)
	match state:
		"ready":
			state_t -= dt
			_attitude(dt, inp)
			if state_t <= 0.0:
				state = "fly"
				sfx("launch", 0.8, -8.0)
		"fly":
			_attitude(dt, inp)
			_fly(dt, inp)
		"landed", "crashed":
			state_t -= dt
			if state_t <= 0.0:
				if fuel <= 0.0:
					game_over()
					return
				if state == "landed":
					level += 1
					_make_ground()
					sfx("level")
				_spawn()
	_camera(dt)


func _attitude(dt: float, inp: ArcadeInput) -> void:
	if inp.analog and inp.dir.length() > 0.35:
		# A stick points the nose where it's pushed.
		var target := clampf(atan2(inp.dir.x, -inp.dir.y), -MAX_TILT, MAX_TILT)
		ang = move_toward(ang, target, TURN_RATE * dt)
	elif inp.b:
		ang = move_toward(ang, 0.0, TURN_RATE * dt)       # level up
	else:
		ang += clampf(inp.dir.x, -1.0, 1.0) * TURN_RATE * dt
	ang = clampf(ang, -MAX_TILT, MAX_TILT)


func _fly(dt: float, inp: ArcadeInput) -> void:
	var want := inp.a or (not inp.analog and inp.dir.y < -0.5)
	thrusting = want and fuel > 0.0
	var acc := Vector2(wind_now, float(world().g))
	if thrusting:
		acc += nose() * THRUST
		fuel = maxf(fuel - BURN * dt, 0.0)
		_snd_t -= dt
		if _snd_t <= 0.0:
			_snd_t = 0.12
			sfx("thrust", 1.0, -14.0)
		if parts.size() < 160:
			var back := -nose()
			var p0 := to_world(Vector2(0, 3.6))
			parts.append({"p": p0, "v": vel + back.rotated(rng.randf_range(-0.3, 0.3)) * rng.randf_range(25.0, 45.0), "t": rng.randf_range(0.2, 0.45), "c": Color(1.0, 0.7, 0.3), "s": 1.0})
	else:
		_snd_t = 0.0
	if fuel < 150.0 and fuel > 0.0:
		_beep_t -= dt
		if _beep_t <= 0.0:
			_beep_t = 1.0
			sfx("blip", 1.6, -10.0)
	vel += acc * dt
	pos += vel * dt
	# Side walls and a ceiling well above the view.
	if pos.x < 6.0:
		pos.x = 6.0
		vel.x = maxf(vel.x, 0.0)
	elif pos.x > VW - 6.0:
		pos.x = VW - 6.0
		vel.x = minf(vel.x, 0.0)
	if pos.y < -70.0:
		pos.y = -70.0
		vel.y = maxf(vel.y, 0.0)
	if _touching():
		_touch_down()


func _touching() -> bool:
	for f in feet():
		var fp: Vector2 = f
		if fp.y >= y_at(fp.x):
			return true
	for k in range(-3, 4):
		var x := pos.x + float(k) * BODY_R / 3.0
		var dy := y_at(x) - pos.y
		if dy < sqrt(maxf(BODY_R * BODY_R - pow(x - pos.x, 2.0), 0.0)):
			return true
	return false


## Down on something: a landing if it's a pad under both feet, slow and level enough.
func _touch_down() -> void:
	var fs := feet()
	var fl: Vector2 = fs[0]
	var fr: Vector2 = fs[1]
	var pd := pad_at(fl.x)
	var on_pad := not pd.is_empty() and pad_at(fr.x) == pd and fl.y >= float(pd.y) - 2.5 and fr.y >= float(pd.y) - 2.5
	var ok := on_pad and absf(ang) <= SAFE_TILT and vel.y <= SAFE_VY and absf(vel.x) <= SAFE_VX
	thrusting = false
	if ok:
		var smooth := vel.y <= SMOOTH_VY and absf(vel.x) <= SMOOTH_VX and absf(ang) <= SMOOTH_TILT
		var m: int = pd.mult
		var pts := (100 if smooth else 50) * m
		landings += 1
		pos.y = float(pd.y) - FOOT.y
		ang = 0.0
		vel = Vector2.ZERO
		add_score(pts)
		if smooth:
			smooth_landings += 1
			fuel += SMOOTH_FUEL
			result = "SMOOTH LANDING"
			result2 = "+%d   ·   +%d FUEL" % [pts, int(SMOOTH_FUEL)]
			sfx("win")
		else:
			result = "LANDED"
			result2 = "+%d" % pts
			sfx("bonus")
		_check_fuel_drop()
		state = "landed"
		state_t = 2.6
	else:
		crashes += 1
		fuel = maxf(fuel - CRASH_FUEL, 0.0)
		if not on_pad:
			result = "CRASHED"
		elif absf(ang) > SAFE_TILT:
			result = "CRASHED: NOT LEVEL"
		elif absf(vel.x) > SAFE_VX:
			result = "CRASHED: SLIDING SIDEWAYS"
		else:
			result = "CRASHED: TOO FAST"
		result2 = "-%d FUEL" % int(CRASH_FUEL)
		_explode()
		vel = Vector2.ZERO
		state = "crashed"
		state_t = 2.6
		sfx("boom", 0.8)
		sfx("die", 0.9, -4.0)
		if not reduced:
			shake(3.0, 0.4)
		flash(Color(1.0, 0.5, 0.2), 0.2)


func _check_fuel_drop() -> void:
	while score >= next_fuel:
		next_fuel += FUEL_EVERY
		fuel += FUEL_DROP
		sfx("extra")
		popup("FUEL DROP +%d" % int(FUEL_DROP), Vector2(VW * 0.5, 130), CYAN, 2.0)


func _explode() -> void:
	for k in 24:
		var a := rng.randf() * TAU
		parts.append({"p": pos, "v": Vector2(cos(a), sin(a) - 0.6) * rng.randf_range(10.0, 50.0), "t": rng.randf_range(0.5, 1.2), "c": Color(1.0, rng.randf_range(0.4, 0.8), 0.25), "s": 1.4})
	debris.clear()
	for k in 6:
		var a := rng.randf() * TAU
		debris.append({"p": pos, "v": Vector2(cos(a) * 30.0, -rng.randf_range(15.0, 45.0)), "a": rng.randf() * TAU, "w": rng.randf_range(-8.0, 8.0), "len": rng.randf_range(2.0, 4.0)})


func _tick_parts(dt: float) -> void:
	var g := float(world().g)
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
			continue
		q.v = Vector2(q.v) * 0.97 + Vector2(0, g * 0.5 * dt)
		q.p = Vector2(q.p) + Vector2(q.v) * dt
	for d in debris:
		var dp: Vector2 = d.p
		if dp.y < y_at(dp.x) - 0.5:
			d.v = Vector2(d.v) + Vector2(0, g * dt)
			d.p = dp + Vector2(d.v) * dt
			d.a = float(d.a) + float(d.w) * dt
		else:
			d.p = Vector2(dp.x, y_at(dp.x) - 0.5)


## Zooms in near the surface so the landing can be judged (not with Reduce motion).
func _camera(dt: float) -> void:
	var want := 1.0
	if not reduced and state != "crashed":
		var alt := altitude()
		if alt < 50.0 or (zoom > 1.01 and alt < 75.0):
			want = ZOOM
	zoom = move_toward(zoom, want, 2.4 * dt)
	var k := (zoom - 1.0) / (ZOOM - 1.0)
	var target := Vector2(VW * 0.5, VH * 0.5).lerp(pos, k)
	var hw := VW * 0.5 / zoom
	var hh := VH * 0.5 / zoom
	target = Vector2(clampf(target.x, hw, VW - hw), clampf(target.y, hh, VH - hh))
	cam = cam.lerp(target, 1.0 - exp(-8.0 * dt))
	if zoom <= 1.001:
		cam = Vector2(VW * 0.5, VH * 0.5)


## World units to the screen (the zoom).
func w2s(p: Vector2) -> Vector2:
	return (p - cam) * zoom + Vector2(VW * 0.5, VH * 0.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Picks a pad, flies over the rock at a safe height, stops above the pad and
## comes straight down slowly, upright. Thrust is pulsed to give the push it needs.
var _bot_pad: Dictionary = {}
var _duty := 0.0
var _descending := false


func bot(inp: ArcadeInput) -> void:
	if state != "fly" and state != "ready":
		return
	if _bot_pad.is_empty():
		var weights := {1: 1.0, 2: 1.4, 3: 1.4, 5: 1.0}
		var tot := 0.0
		for pd in pads:
			tot += float(weights[int(pd.mult)])
		var r := rng.randf() * tot
		for pd in pads:
			r -= float(weights[int(pd.mult)])
			if r <= 0.0:
				_bot_pad = pd
				break
		if _bot_pad.is_empty():
			_bot_pad = pads[0]
	var pd := _bot_pad
	var px := (float(pd.x0) + float(pd.x1)) * 0.5
	var dx := px - pos.x
	var land_y := float(pd.y) - FOOT.y
	var g := float(world().g)
	# The highest rock between here and the pad (a little beyond, both ways).
	var top := land_y
	var x0 := minf(pos.x, px) - 10.0
	var x1 := maxf(pos.x, px) + 10.0
	var xx := x0
	while xx <= x1:
		top = minf(top, y_at(xx) - FOOT.y)
		xx += 3.0
	var half := (float(pd.x1) - float(pd.x0)) * 0.5 - FOOT.x - 0.5   # how far off-centre the feet still fit
	var h := land_y - pos.y
	if not _descending and absf(dx) < half * 0.7 and absf(vel.x) < 2.0:
		_descending = true
	elif _descending and absf(dx) > half + 8.0:
		_descending = false
	var vx_des: float
	var vy_des: float
	var lim := 1.0
	if _descending:
		# Straight down, slowing near the pad; hold height while re-centring.
		vx_des = clampf(dx * 0.6, -3.0, 3.0)
		vy_des = clampf(h * 0.28, 1.8, 16.0) if absf(dx) < half else 0.0
		lim = 0.3 if h > 5.0 else 0.08
	else:
		vx_des = clampf(dx * 0.4, -20.0, 20.0)
		vy_des = clampf((top - 26.0 - pos.y) * 0.9, -14.0, 10.0)
	var a_des := Vector2((vx_des - vel.x) * (2.5 if _descending else 1.8), (vy_des - vel.y) * 2.2)
	var need := a_des - Vector2(wind_now, g)
	var target := 0.0
	var power := 0.0
	if need.y < -0.5:
		target = clampf(atan2(need.x, -need.y), -lim, lim)
		power = need.length() / THRUST
		if lim < 0.5:
			power = maxf(-need.y, 0.0) / THRUST / cos(target)
	inp.analog = true
	inp.dir = Vector2(sin(target), -cos(target))
	_duty += clampf(power, 0.0, 1.0)
	if _duty >= 1.0 and absf(ang - target) < 0.45:
		_duty -= 1.0
		inp.a = true
	_duty = minf(_duty, 1.5)


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	var w := world()
	stars(80, 31 + (level - 1) % WORLDS.size())
	# A planet hanging in the sky (it doesn't zoom: it's far away).
	var pc := Vector2(70.0 + 180.0 * float((level * 37) % 5) / 4.0, 58.0)
	var pcol: Color = w.planet
	draw_circle(pc, 26.0, Color(pcol, 0.12))
	draw_circle(pc, 20.0, pcol.darkened(0.45))
	draw_circle(pc + Vector2(-5, -5), 14.0, Color(pcol, 0.55))
	draw_circle(pc + Vector2(-8, -8), 7.0, Color(pcol.lightened(0.3), 0.35))
	_draw_ground(w)
	for q in parts:
		var qp := w2s(Vector2(q.p))
		var s := float(q.s) * zoom * 0.7
		draw_rect(Rect2(qp - Vector2(s, s) * 0.5, Vector2(s, s)), Color(q.c, clampf(float(q.t) * 3.0, 0.0, 1.0)))
	if state == "crashed":
		for d in debris:
			var dp := w2s(Vector2(d.p))
			var dv := Vector2(cos(float(d.a)), sin(float(d.a))) * float(d.len) * zoom * 0.5
			draw_line(dp - dv, dp + dv, Color(0.8, 0.85, 0.95), maxf(0.8, 0.5 * zoom))
	else:
		_draw_pod()
	_draw_hud(w)


func _draw_ground(w: Dictionary) -> void:
	var rock: Color = w.rock
	var edge: Color = w.edge
	var bottom := VH + 4.0
	for k in ground.size() - 1:
		var a := w2s(ground[k])
		var b := w2s(ground[k + 1])
		if b.x < -2.0 or a.x > VW + 2.0:
			continue
		draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, bottom), Vector2(a.x, bottom)]), rock)
	var line := PackedVector2Array()
	for p in ground:
		line.append(w2s(p))
	draw_polyline(line, Color(edge, 0.25), 2.6)
	draw_polyline(line, edge, 0.9)
	# Pads: a bright deck, beacons, and the multiplier.
	for pd in pads:
		var a := w2s(Vector2(float(pd.x0), float(pd.y)))
		var b := w2s(Vector2(float(pd.x1), float(pd.y)))
		var m: int = pd.mult
		var col := GREEN if m == 1 else (CYAN if m == 2 else (GOLD if m == 3 else PINK))
		glow_line(a, b, col, 1.6)
		var blink := 1.0 if reduced else 0.55 + 0.45 * sin(t * 4.0 + float(m))
		draw_circle(a + Vector2(0, -1.5), 1.1, Color(col, blink))
		draw_circle(b + Vector2(0, -1.5), 1.1, Color(col, blink))
		text("x%d" % m, (a + b) * 0.5 + Vector2(0, 7.0 + 2.0 * zoom), 7 if zoom < 1.5 else 10, col, 0.5, false)


func _draw_pod() -> void:
	var z := zoom
	var pts := func(local: Vector2) -> Vector2: return w2s(to_world(local))
	var body := Color(0.85, 0.88, 0.95)
	var trim := GOLD
	# Legs and feet.
	for sx in [-1.0, 1.0]:
		var hip: Vector2 = pts.call(Vector2(sx * 2.4, 1.8))
		var knee: Vector2 = pts.call(Vector2(sx * 3.6, 3.0))
		var foot: Vector2 = pts.call(Vector2(sx * FOOT.x, FOOT.y))
		draw_line(hip, knee, body, maxf(0.7, 0.45 * z))
		draw_line(knee, foot, body, maxf(0.7, 0.45 * z))
		var fa: Vector2 = pts.call(Vector2(sx * FOOT.x - 0.9, FOOT.y))
		var fb: Vector2 = pts.call(Vector2(sx * FOOT.x + 0.9, FOOT.y))
		draw_line(fa, fb, trim, maxf(0.8, 0.5 * z))
	# Flame.
	if thrusting:
		var fl := 1.0 if reduced else 0.75 + 0.35 * sin(t * 50.0)
		var tip: Vector2 = pts.call(Vector2(0, 3.4 + 5.0 * fl))
		var l: Vector2 = pts.call(Vector2(-1.2, 3.2))
		var r: Vector2 = pts.call(Vector2(1.2, 3.2))
		draw_colored_polygon(PackedVector2Array([l, r, tip]), Color(1.0, 0.6, 0.2, 0.85))
		var tip2: Vector2 = pts.call(Vector2(0, 3.4 + 2.6 * fl))
		draw_colored_polygon(PackedVector2Array([pts.call(Vector2(-0.6, 3.2)), pts.call(Vector2(0.6, 3.2)), tip2]), Color(1.0, 0.95, 0.7))
	# Nozzle, hull ring and glass dome.
	draw_colored_polygon(PackedVector2Array([pts.call(Vector2(-1.0, 2.0)), pts.call(Vector2(1.0, 2.0)), pts.call(Vector2(1.5, 3.4)), pts.call(Vector2(-1.5, 3.4))]), Color(0.45, 0.47, 0.55))
	var hull := PackedVector2Array()
	for lp in [Vector2(-4.2, 0.6), Vector2(-3.0, -0.6), Vector2(3.0, -0.6), Vector2(4.2, 0.6), Vector2(3.0, 2.2), Vector2(-3.0, 2.2)]:
		hull.append(pts.call(lp))
	draw_colored_polygon(hull, body)
	draw_line(pts.call(Vector2(-4.2, 0.6)), pts.call(Vector2(4.2, 0.6)), trim, maxf(0.7, 0.4 * z))
	var dome := PackedVector2Array()
	for k in 9:
		var a := PI + PI * float(k) / 8.0
		dome.append(pts.call(Vector2(cos(a) * 2.6, -0.6 + sin(a) * 2.6)))
	draw_colored_polygon(dome, Color(0.35, 0.85, 1.0, 0.85))
	draw_circle(pts.call(Vector2(-0.9, -2.0)), maxf(0.35, 0.3 * z), Color(1, 1, 1, 0.8))
	# Lights on the hull.
	var blink := 1.0 if reduced else (1.0 if fmod(t, 1.0) < 0.5 else 0.3)
	draw_circle(pts.call(Vector2(-3.6, 0.6)), maxf(0.4, 0.3 * z), Color(1.0, 0.3, 0.3, blink))
	draw_circle(pts.call(Vector2(3.6, 0.6)), maxf(0.4, 0.3 * z), Color(0.3, 1.0, 0.4, blink))
	# Off the top of the view: a marker.
	var sp := w2s(pos)
	if sp.y < 14.0:
		var mx := clampf(sp.x, 8.0, VW - 8.0)
		draw_colored_polygon(PackedVector2Array([Vector2(mx, 15), Vector2(mx - 3, 20), Vector2(mx + 3, 20)]), CYAN)
		text("%d" % int(altitude()), Vector2(mx, 25), 6, CYAN, 0.5, false)


## A small arrow pointing along d (nothing when d is zero).
func _arrow(at: Vector2, d: Vector2, c: Color) -> void:
	if d == Vector2.ZERO:
		return
	var tip := at + d * 3.0
	var tail := at - d * 3.0
	var side := Vector2(-d.y, d.x) * 1.6
	draw_line(tail, tip, c, 0.8)
	draw_colored_polygon(PackedVector2Array([tip, tip - d * 2.0 + side, tip - d * 2.0 - side]), c)


func _draw_hud(w: Dictionary) -> void:
	text(UiKit.num(score), Vector2(6, 8), 10, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 8), 7, GOLD, 0.5, false)
	text(String(w.name), Vector2(VW - 6.0, 8), 7, WHITE, 1.0, false)
	# Fuel gauge.
	var low := fuel < 150.0
	var fc := RED if low else Color(1.0, 0.8, 0.35)
	if low and not reduced and fmod(t, 0.5) < 0.25:
		fc = Color(fc, 0.4)
	text("FUEL", Vector2(6, 20), 6, fc, 0.0, false)
	draw_rect(Rect2(24, 17, 60, 5), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(24, 17, 60.0 * clampf(fuel / START_FUEL, 0.0, 1.0), 5), fc)
	text("%d" % int(fuel), Vector2(88, 20), 6, fc, 0.0, false)
	# Speeds and height, green when they'd make a landing.
	var vx_ok := absf(vel.x) <= SAFE_VX
	var vy_ok := vel.y <= SAFE_VY
	var tilt_ok := absf(ang) <= SAFE_TILT
	text("ALT %d" % maxi(int(altitude()), 0), Vector2(VW - 6.0, 20), 6, WHITE, 1.0, false)
	text("ACROSS %.1f" % absf(vel.x), Vector2(118, 20), 6, GREEN if vx_ok else RED, 0.0, false)
	_arrow(Vector2(112, 19.5), Vector2(signf(vel.x), 0.0) if absf(vel.x) > 0.3 else Vector2.ZERO, GREEN if vx_ok else RED)
	text("DOWN %.1f" % maxf(vel.y, 0.0) if vel.y >= 0.0 else "UP %.1f" % -vel.y, Vector2(170, 20), 6, GREEN if vy_ok else RED, 0.0, false)
	text("TILT %d" % int(round(rad_to_deg(ang))), Vector2(216, 20), 6, GREEN if tilt_ok else RED, 0.0, false)
	if absf(wind_now) > 0.5:
		text("WIND", Vector2(VW - 14.0, 30), 6, Color(0.7, 0.9, 1.0), 1.0, false)
		_arrow(Vector2(VW - 9.0, 29.5), Vector2(signf(wind_now), 0.0), Color(0.7, 0.9, 1.0))
	match state:
		"ready":
			text(String(w.name), Vector2(VW * 0.5, 84), 14, WHITE, 0.5)
			text("GRAVITY %.1f%s" % [float(w.g), "   ·   WINDY" if float(w.wind) > 0.0 else ""], Vector2(VW * 0.5, 101), 7, GOLD, 0.5, false)
		"landed":
			text(result, Vector2(VW * 0.5, 70), 14, GREEN if result.begins_with("SMOOTH") else GOLD, 0.5)
			text(result2, Vector2(VW * 0.5, 88), 9, WHITE, 0.5)
		"crashed":
			text(result, Vector2(VW * 0.5, 70), 12, RED, 0.5)
			text(result2 if fuel > 0.0 else "OUT OF FUEL", Vector2(VW * 0.5, 88), 9, RED, 0.5)

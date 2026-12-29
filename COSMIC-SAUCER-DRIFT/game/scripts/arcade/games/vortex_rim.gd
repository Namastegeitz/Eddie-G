extends ArcadeGame
## Vortex Rim (tube shooter style). Ride the rim of a neon tube in a little
## saucer and shoot down its lanes at whatever climbs up from the far end.
## Anything that reaches the rim scuttles along it towards you. One ZAP a
## level clears every climber. The tubes, climbers and saucer are this game's own.

const VW := 320.0
const VH := 240.0
const C := Vector2(160, 132)      # the tube's middle
const SCALE := 100.0
const VP := Vector2(0, -12)       # where the far end sits, from the middle
const FAR := 0.17                 # far end size
const SHOT_SPEED := 2.4           # depth units a second (1 = the whole tube)
const FIRE_COOL := 0.16
const MAX_SHOTS := 4
const MOVE_SPEED := 9.0           # lanes a second (keys)
const SEEK_SPEED := 11.0          # lanes a second (pointer / stick)
const GRAB_SECS := 0.35           # a rim walker in your lane takes this long to grab
const SOLID_AT := 0.6             # a hopping climber can be hit once this far through its hop
# (so a held FIRE always gets one shot at a walker hopping into your lane: the
# gap between them, 0.13 to 0.35 s, is longer than FIRE_COOL)
const SPARK_SPEED := 0.7
const EXTRA_AT := 30000
const PTS := {"crawler": 150, "hopper": 150, "splitter": 100, "sparker": 250, "spark": 25}
const SHAPES := [
	{"name": "RING", "closed": true, "lanes": 16, "col": Color(0.3, 0.6, 1.0)},
	{"name": "BOX", "closed": true, "lanes": 16, "col": Color(1.0, 0.35, 0.6)},
	{"name": "CLOVER", "closed": true, "lanes": 16, "col": Color(0.4, 1.0, 0.55)},
	{"name": "VALLEY", "closed": false, "lanes": 14, "col": Color(1.0, 0.75, 0.25)},
	{"name": "DELTA", "closed": true, "lanes": 15, "col": Color(0.75, 0.45, 1.0)},
	{"name": "STAR", "closed": true, "lanes": 20, "col": Color(0.35, 0.95, 1.0)},
	{"name": "ZIGZAG", "closed": false, "lanes": 16, "col": Color(1.0, 0.5, 0.3)},
	{"name": "HEX", "closed": true, "lanes": 18, "col": Color(0.9, 0.9, 0.4)},
]

var rim := PackedVector2Array()   # lane edge points on the rim (N + 1 for an open tube)
var inner := PackedVector2Array() # the same at the far end
var lanes := 16
var closed := true
var tube_col := Color.WHITE
var me := 0.0                     # lane position (whole numbers are lane middles)
var target := -1.0                # lane we're sliding to (pointer / stick), -1 none
var shots: Array = []             # {lane, z}
var foes: Array = []              # {kind, lane, z, t, hop_t, from, flip, rim, walk_t, fired, grab}
var sparks: Array = []            # {lane, z}
var queue: Array = []             # kinds still to come out of the far end
var spawn_t := 0.0
var fire_t := 0.0
var zap_ready := true
var zap_t := 0.0
var state := "intro"              # intro / play / dead / warp
var state_t := 0.0
var next_extra := EXTRA_AT
var destroyed := 0
var _last_ptr := Vector2(-1, -1)


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.01, 0.01, 0.04)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "TUBE %d" % level]


func over_line() -> String:
	return "%d climbers destroyed  ·  tube %d" % [destroyed, level]


# ---------------------------------------------------------------- the tube
## Depth 0 is the far end, 1 the rim. Things far away move slowly on screen.
static func persp(z: float) -> float:
	return z * (0.35 + 0.65 * z)


static func outline(name: String) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match name:
		"RING":
			for k in 64:
				var a := PI * 0.5 + TAU * float(k) / 64.0
				pts.append(Vector2(cos(a), sin(a)))
		"BOX":
			pts = PackedVector2Array([Vector2(0, 0.95), Vector2(-0.95, 0.95), Vector2(-0.95, -0.95), Vector2(0.95, -0.95), Vector2(0.95, 0.95)])
		"CLOVER":
			for k in 96:
				var a := PI * 0.5 + TAU * float(k) / 96.0
				var r := 0.8 + 0.2 * cos(4.0 * (a - PI * 0.5))
				pts.append(Vector2(cos(a), sin(a)) * r)
		"VALLEY":
			pts = PackedVector2Array([Vector2(-1.35, 0.1), Vector2(-0.45, 0.88), Vector2(0.45, 0.88), Vector2(1.35, 0.1)])
		"DELTA":
			pts = PackedVector2Array([Vector2(0, 0.78), Vector2(-1.05, 0.78), Vector2(0, -1.0), Vector2(1.05, 0.78)])
		"STAR":
			for k in 10:
				var a := PI * 0.5 + TAU * float(k) / 10.0
				pts.append(Vector2(cos(a), sin(a)) * (1.0 if k % 2 == 0 else 0.52))
		"ZIGZAG":
			pts = PackedVector2Array([Vector2(-1.4, 0.5), Vector2(-0.7, 0.95), Vector2(0, 0.45), Vector2(0.7, 0.95), Vector2(1.4, 0.5)])
		_:
			for k in 6:
				var a := PI * 0.5 + TAU * float(k) / 6.0
				pts.append(Vector2(cos(a), sin(a)))
	return pts


## Cuts an outline into lanes of equal width: N points round a closed tube,
## N + 1 along an open one.
static func cut(pts: PackedVector2Array, n: int, is_closed: bool) -> PackedVector2Array:
	var path := PackedVector2Array(pts)
	if is_closed:
		path.append(pts[0])
	var total := 0.0
	for k in path.size() - 1:
		total += path[k].distance_to(path[k + 1])
	var out := PackedVector2Array()
	var step := total / float(n)
	var seg := 0
	var into := 0.0
	var count := n if is_closed else n + 1
	for i in count:
		var want := step * float(i)
		while seg < path.size() - 2 and into + path[seg].distance_to(path[seg + 1]) < want - 0.0001:
			into += path[seg].distance_to(path[seg + 1])
			seg += 1
		var l := path[seg].distance_to(path[seg + 1])
		var u := clampf((want - into) / maxf(l, 0.0001), 0.0, 1.0)
		out.append(path[seg].lerp(path[seg + 1], u))
	return out


func _build_tube() -> void:
	var sh: Dictionary = SHAPES[(level - 1) % SHAPES.size()]
	lanes = int(sh.lanes)
	closed = bool(sh.closed)
	tube_col = sh.col
	var pts := cut(outline(String(sh.name)), lanes, closed)
	rim = PackedVector2Array()
	inner = PackedVector2Array()
	for q in pts:
		var p := C + q * SCALE
		rim.append(p)
		inner.append(C + VP + q * SCALE * FAR)


func edge(i: int) -> int:
	return posmod(i, lanes) if closed else clampi(i, 0, lanes)


func lane_ok(l: int) -> bool:
	return closed or (l >= 0 and l < lanes)


func wrap_lane(l: int) -> int:
	return posmod(l, lanes) if closed else clampi(l, 0, lanes - 1)


## A point in lane l at depth z; u runs across the lane (0.5 = middle).
func at(l: float, z: float, u := 0.5) -> Vector2:
	var li := int(floor(l))
	var frac := l - float(li) + u - 0.5
	if frac < 0.0:
		li -= 1
		frac += 1.0
	elif frac > 1.0:
		li += 1
		frac -= 1.0
	var e0 := edge(li)
	var e1 := edge(li + 1)
	if not closed:
		e0 = clampi(li, 0, lanes)
		e1 = clampi(li + 1, 0, lanes)
	var s := persp(z)
	var a := inner[e0].lerp(rim[e0], s)
	var b := inner[e1].lerp(rim[e1], s)
	return a.lerp(b, frac)


func lane_width(l: int, z: float) -> float:
	var s := persp(z)
	var e0 := edge(l)
	var e1 := edge(l + 1)
	return inner[e0].distance_to(inner[e1]) * (1.0 - s) + rim[e0].distance_to(rim[e1]) * s


func me_lane() -> int:
	return wrap_lane(roundi(me))


## Signed lane steps from a to b (the short way round a closed tube).
func lane_gap(a: int, b: int) -> int:
	var d := b - a
	if closed:
		d = posmod(d + lanes / 2, lanes) - lanes / 2
	return d


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	destroyed = 0
	_new_tube()


static func tube_kinds(lv: int) -> Array:
	var n := mini(10 + 3 * (lv - 1), 36)
	var out: Array = []
	for i in n:
		var k := "crawler"
		var r := (i * 7 + lv * 3) % 10
		if lv >= 2 and r < 3:
			k = "hopper"
		if lv >= 3 and (r == 3 or (lv >= 8 and r == 7)):
			k = "splitter"
		if lv >= 4 and (r == 4 or (lv >= 7 and r == 5) or (lv >= 10 and r == 6)):
			k = "sparker"
		if lv >= 6 and r >= 8:
			k = "hopper"
		out.append(k)
	return out


func _new_tube() -> void:
	_build_tube()
	me = 0.0
	# Start at the lane nearest the bottom middle.
	var best := INF
	for l in lanes:
		var d := at(float(l), 1.0).distance_to(Vector2(160, 240))
		if d < best:
			best = d
			me = float(l)
	target = -1.0
	shots.clear()
	foes.clear()
	sparks.clear()
	queue = tube_kinds(level)
	spawn_t = 1.0
	zap_ready = true
	state = "intro"
	state_t = 1.6


func _climb_speed(kind: String) -> float:
	var base := 0.22 + 0.022 * float(level - 1)
	match kind:
		"splitter":
			base *= 0.7
		"sparker":
			base *= 0.85
	return minf(base, 0.5)


func _add_foe(kind: String, l: int, z: float) -> Dictionary:
	var f := {"kind": kind, "lane": wrap_lane(l), "z": z, "t": 0.0, "hop_t": rng.randf_range(0.6, 1.2),
		"from": wrap_lane(l), "flip": 1.0, "rim": false, "walk_t": 0.0, "fired": 0, "grab": 0.0, "fire_t": 1.0}
	foes.append(f)
	return f


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	zap_t = maxf(zap_t - dt, 0.0)
	match state:
		"intro":
			_move_me(dt, inp)
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			_move_me(dt, inp)
			_fire(dt, inp)
			if inp.b_just and zap_ready:
				_zap()
			_spawn(dt)
			_move_shots(dt)
			_move_foes(dt)
			_move_sparks(dt)
			if state == "play" and queue.is_empty() and foes.is_empty() and sparks.is_empty():
				state = "warp"
				state_t = 2.0
				var bonus := mini(500 + 250 * (level - 1), 5000)
				add_score(bonus, Vector2(160, 120), GOLD)
				popup("TUBE CLEAR", Vector2(160, 100), WHITE, 1.6)
				sfx("warp")
				_check_extra()
		"dead":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				state = "intro"
				state_t = 1.2
		"warp":
			_move_shots(dt)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_tube()


func _move_me(dt: float, inp: ArcadeInput) -> void:
	var p := inp.pointer
	var moved := p != _last_ptr
	_last_ptr = p
	if p.x >= 0.0 and (inp.pointer_down or moved):
		target = float(_lane_near(p))
	elif inp.analog and inp.dir.length() > 0.5:
		target = float(_lane_toward(inp.dir))
	elif inp.dir.length() > 0.5:
		target = -1.0
		var step := _key_step(inp.dir)
		if step != 0:
			me += float(step) * MOVE_SPEED * dt
	if target >= 0.0:
		var d := float(lane_gap(me_lane(), int(target))) + (float(me_lane()) - me)
		if closed:
			d = float(lane_gap(roundi(floor(me)), int(target))) - (me - floor(me))
		var stepv := clampf(d, -SEEK_SPEED * dt, SEEK_SPEED * dt)
		me += stepv
		if absf(d) < 0.02:
			me = target
			target = -1.0
	else:
		# Ease onto the nearest lane middle when nothing's pushing.
		if inp.dir.length() <= 0.5 or inp.analog:
			me = move_toward(me, roundf(me), 6.0 * dt)
	if closed:
		me = fposmod(me, float(lanes))
	else:
		me = clampf(me, 0.0, float(lanes - 1))


## Which way along the rim the keys push: the neighbour lane that lies most
## in the pressed direction on screen (0 when neither does).
func _key_step(dir: Vector2) -> int:
	var l := me_lane()
	var here := at(float(l), 1.0)
	var best := 0
	var best_dot := 0.15
	for s in [-1, 1]:
		var n := l + int(s)
		if not lane_ok(n):
			continue
		var d := (at(float(wrap_lane(n)), 1.0) - here).normalized().dot(dir.normalized())
		if d > best_dot:
			best_dot = d
			best = int(s)
	return best


func _lane_near(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for l in lanes:
		var d := at(float(l), 1.0).distance_to(p)
		if d < bd:
			bd = d
			best = l
	return best


func _lane_toward(dir: Vector2) -> int:
	var best := 0
	var bd := -INF
	for l in lanes:
		var d := (at(float(l), 1.0) - C).normalized().dot(dir.normalized())
		if d > bd:
			bd = d
			best = l
	return best


func _fire(dt: float, inp: ArcadeInput) -> void:
	fire_t = maxf(fire_t - dt, 0.0)
	var want := inp.a or inp.pointer_down
	if want and fire_t <= 0.0 and shots.size() < MAX_SHOTS:
		shots.append({"lane": me_lane(), "z": 1.0, "pz": 1.0})
		fire_t = FIRE_COOL
		sfx("shoot", 1.2, 0.35)


func _zap() -> void:
	zap_ready = false
	zap_t = 0.6
	flash(Color(0.7, 0.9, 1.0), 0.35)
	if not reduced:
		shake(2.0, 0.3)
	sfx("boom", 0.8)
	for f in foes.duplicate():
		_kill(f, false)
	for s in sparks:
		add_score(int(PTS.spark), at(float(s.lane), float(s.z)), WHITE)
	sparks.clear()


func _spawn(dt: float) -> void:
	if queue.is_empty():
		return
	spawn_t -= dt
	if spawn_t > 0.0:
		return
	spawn_t = maxf(1.2 - 0.07 * float(level - 1), 0.45) * rng.randf_range(0.7, 1.3)
	var kind: String = queue.pop_front()
	_add_foe(kind, rng.randi() % lanes, 0.0)
	# Now and then two come out together.
	if not queue.is_empty() and rng.randf() < minf(0.15 + 0.04 * float(level), 0.5):
		_add_foe(String(queue.pop_front()), rng.randi() % lanes, 0.0)


func _move_shots(dt: float) -> void:
	for s in shots.duplicate():
		s.pz = float(s.z)
		s.z = float(s.z) - SHOT_SPEED * dt
		if float(s.z) < 0.0:
			shots.erase(s)
			continue
		for f in foes:
			if int(f.lane) != int(s.lane) or float(f.flip) < SOLID_AT:
				continue
			var fz: float = f.z
			if fz <= float(s.pz) + 0.03 and fz >= float(s.z) - 0.03:
				_kill(f, true)
				shots.erase(s)
				break
		if not shots.has(s):
			continue
		for sp in sparks:
			if int(sp.lane) == int(s.lane) and float(sp.z) <= float(s.pz) + 0.03 and float(sp.z) >= float(s.z) - 0.03:
				sparks.erase(sp)
				shots.erase(s)
				add_score(int(PTS.spark), at(float(s.lane), float(s.z)), WHITE)
				sfx("pop", 1.4, 0.4)
				break


func _kill(f: Dictionary, by_shot: bool) -> void:
	var kind := String(f.kind)
	var l: int = f.lane
	var z: float = f.z
	foes.erase(f)
	destroyed += 1
	add_score(int(PTS[kind]), at(float(l), z) + Vector2(0, -8), _kind_col(kind))
	sfx("hit" if by_shot else "pop", 1.0, 0.6)
	if kind == "splitter" and by_shot:
		for s in [-1, 1]:
			var n := l + int(s)
			if lane_ok(n):
				var h := _add_foe("hopper", n, z)
				h.hop_t = rng.randf_range(0.8, 1.4)
	_check_extra()


func _move_foes(dt: float) -> void:
	var ml := me_lane()
	for f in foes.duplicate():
		f.t = float(f.t) + dt
		var kind := String(f.kind)
		if float(f.flip) < 1.0:
			f.flip = minf(float(f.flip) + dt / 0.22, 1.0)
		if bool(f.rim):
			# On the rim: scuttle towards you a lane at a time.
			if int(f.lane) == ml:
				f.grab = float(f.grab) + dt
				if float(f.grab) >= GRAB_SECS:
					_lose()
					return
				continue
			f.grab = 0.0
			f.walk_t = float(f.walk_t) - dt
			if float(f.walk_t) <= 0.0 and float(f.flip) >= 1.0:
				var g := lane_gap(int(f.lane), ml)
				var n := int(f.lane) + signi(g)
				if lane_ok(n):
					f.from = f.lane
					f.lane = wrap_lane(n)
					f.flip = 0.0
				f.walk_t = maxf(0.4 - 0.02 * float(level - 1), 0.2)
			continue
		if kind == "sparker" and int(f.fired) < 4 and float(f.z) >= 0.5:
			f.fire_t = float(f.fire_t) - dt
			if float(f.fire_t) <= 0.0:
				sparks.append({"lane": f.lane, "z": float(f.z) + 0.03})
				f.fired = int(f.fired) + 1
				f.fire_t = maxf(1.4 - 0.04 * float(level - 1), 0.8)
				sfx("laser", 0.7, 0.35)
			continue
		f.z = minf(float(f.z) + _climb_speed(kind) * dt, 1.0)
		if kind == "hopper" and float(f.z) < 0.92:
			f.hop_t = float(f.hop_t) - dt
			if float(f.hop_t) <= 0.0 and float(f.flip) >= 1.0:
				var dirn := 1 if rng.randf() < 0.5 else -1
				var g := lane_gap(int(f.lane), ml)
				if g != 0 and rng.randf() < 0.6:
					dirn = signi(g)
				var n := int(f.lane) + dirn
				if not lane_ok(n):
					n = int(f.lane) - dirn
				f.from = f.lane
				f.lane = wrap_lane(n)
				f.flip = 0.0
				f.hop_t = rng.randf_range(0.45, 0.9)
		if float(f.z) >= 1.0:
			f.rim = true
			f.walk_t = 0.35
			sfx("step", 0.8, 0.5)


func _move_sparks(dt: float) -> void:
	var ml := me_lane()
	for s in sparks.duplicate():
		s.z = float(s.z) + minf(SPARK_SPEED + 0.03 * float(level - 1), 1.1) * dt
		if float(s.z) >= 1.0:
			if int(s.lane) == ml:
				_lose()
				return
			sparks.erase(s)


func _lose() -> void:
	if state != "play":
		return
	lives -= 1
	state = "dead"
	state_t = 1.6
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
	flash(Color(1.0, 0.5, 0.3), 0.3)
	# Climbers that got close go back down to the far end and come again.
	for f in foes.duplicate():
		if bool(f.rim) or float(f.z) > 0.4:
			f.z = 0.0
			f.rim = false
			f.grab = 0.0
			f.fired = 0
			f.fire_t = 1.0
	sparks.clear()
	shots.clear()


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA SAUCER", Vector2(VW * 0.5, 40), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Slides to the most pressing climber within five lanes (nearest the rim,
## sparks first) and keeps firing; keeps out of lanes with a spark about to
## arrive; zaps when a rim walker is next to it and the rim is busy, or the rim
## gets crowded. It looks again every 0.25 s and one time in six picks one of
## the next best lanes instead.
var _bot_t := 0.0
var _bot_lane := 0


func bot(inp: ArcadeInput) -> void:
	if state != "play" and state != "intro":
		return
	_bot_t -= STEP
	if _bot_t <= 0.0:
		_bot_t = 0.3
		_bot_lane = _bot_pick()
	inp.pointer = at(float(_bot_lane), 1.0)
	inp.pointer_down = true
	inp.pointer_just = false
	# Zap when it's getting tight.
	var ml := me_lane()
	var close := 0
	var walker_next := false
	for f in foes:
		if bool(f.rim) and absi(lane_gap(int(f.lane), ml)) <= 1:
			walker_next = true
		if float(f.z) > 0.8:
			close += 1
	if zap_ready and state == "play" and (walker_next and close >= 3 or close >= 5):
		inp.b = true
		inp.b_just = true


func _bot_pick() -> int:
	var ml := me_lane()
	var scores: Array = []
	for l in lanes:
		scores.append(0.0)
	for f in foes:
		var l: int = f.lane
		var urgency := float(f.z) * 2.0 + (1.5 if bool(f.rim) else 0.0)
		scores[l] = maxf(float(scores[l]), urgency)
	for sp in sparks:
		var l: int = sp.lane
		var z: float = sp.z
		if z > 0.88:
			scores[l] = -5.0       # too late to meet it there
		else:
			scores[l] = maxf(float(scores[l]), 1.6 + z * 2.0)
	var ranked: Array = []
	for l in lanes:
		var g := absi(lane_gap(ml, l))
		if g > 5 or float(scores[l]) <= 0.0:
			continue
		ranked.append([float(scores[l]) - 0.08 * float(g), l])
	if ranked.is_empty():
		return ml if float(scores[ml]) > -1.0 else wrap_lane(ml + 2)
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	if ranked.size() > 1 and rng.randf() < 0.17:
		return int(ranked[1 + rng.randi() % mini(ranked.size() - 1, 2)][1])
	return int(ranked[0][1])


# ---------------------------------------------------------------- drawing
func _kind_col(kind: String) -> Color:
	match kind:
		"crawler":
			return Color(0.45, 1.0, 0.45)
		"hopper":
			return Color(1.0, 0.35, 0.85)
		"splitter":
			return Color(1.0, 0.6, 0.2)
		"sparker":
			return Color(0.4, 0.95, 1.0)
	return WHITE


func draw_game() -> void:
	var zoom := 1.0
	var fade := 1.0
	if state == "warp":
		var u := 1.0 - state_t / 2.0
		zoom = 1.0 + u * u * 3.0
		fade = clampf(1.0 - u * 1.3, 0.0, 1.0)
	elif state == "intro" and not reduced:
		fade = clampf(1.0 - state_t / 1.6 + 0.4, 0.0, 1.0)
	stars(70, 2121, Color(0.6, 0.7, 1.0))
	_draw_tube(zoom, fade)
	if state != "warp":
		for s in sparks:
			_draw_spark(s)
		for f in foes:
			_draw_foe(f)
		for s in shots:
			var p := at(float(s.lane), float(s.z))
			var r := 1.2 + 1.8 * persp(float(s.z))
			draw_circle(p, r * 1.8, Color(1.0, 0.4, 0.8, 0.35))
			draw_circle(p, r, Color(1.0, 0.85, 0.95))
		if state != "dead" or (fmod(t, 0.2) < 0.1 and not reduced):
			_draw_saucer()
		if state == "dead" and not reduced:
			var p := at(me, 1.0)
			var u := 1.0 - state_t / 1.6
			for k in 10:
				var a := TAU * float(k) / 10.0
				draw_circle(p + Vector2(cos(a), sin(a)) * u * 30.0, 2.0 * (1.0 - u) + 0.5, Color(1.0, 0.7, 0.3, 1.0 - u))
	if zap_t > 0.0:
		var u := zap_t / 0.6
		for k in rim.size():
			draw_line(C + VP, rim[k], Color(0.7, 0.95, 1.0, 0.5 * u), 1.5)
	_draw_hud()


func _z(p: Vector2, zoom: float) -> Vector2:
	return C + (p - C) * zoom


func _draw_tube(zoom: float, fade: float) -> void:
	var col := Color(tube_col, 0.55 * fade)
	var dim := Color(tube_col, 0.22 * fade)
	var n := rim.size()
	for k in n:
		draw_line(_z(inner[k], zoom), _z(rim[k], zoom), dim, 1.0)
	var rp := PackedVector2Array()
	var ip := PackedVector2Array()
	for k in n:
		rp.append(_z(rim[k], zoom))
		ip.append(_z(inner[k], zoom))
	if closed:
		rp.append(rp[0])
		ip.append(ip[0])
	draw_polyline(rp, Color(tube_col, 0.25 * fade), 4.0)
	draw_polyline(rp, col, 1.6)
	draw_polyline(ip, dim, 1.0)
	# Your lane lit up.
	if state != "warp" and state != "dead":
		var l := me_lane()
		var e0 := edge(l)
		var e1 := edge(l + 1)
		var hl := Color(1.0, 0.95, 0.5, 0.75 * fade)
		draw_line(inner[e0], rim[e0], hl, 1.4)
		draw_line(inner[e1], rim[e1], hl, 1.4)
		draw_line(rim[e0], rim[e1], Color(1.0, 0.95, 0.6, fade), 2.2)


func _draw_saucer() -> void:
	var p := at(me, 1.0)
	var l := me_lane()
	var e0 := rim[edge(l)]
	var e1 := rim[edge(l + 1)]
	var along := (e1 - e0).normalized()
	var outw := Vector2(along.y, -along.x)
	if outw.dot(p - C) < 0.0:
		outw = -outw
	var w := clampf(e0.distance_to(e1) * 0.55, 6.0, 12.0)
	var c := p + outw * 3.0
	# A tilted disc: rim, glowing underside, dome.
	var disc := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		disc.append(c + along * cos(a) * w + outw * sin(a) * w * 0.35)
	draw_colored_polygon(disc, Color(0.55, 0.6, 0.75))
	draw_polyline(disc + PackedVector2Array([disc[0]]), Color(1.0, 0.45, 0.85), 1.4)
	draw_circle(c + outw * w * 0.35, w * 0.42, Color(0.4, 0.9, 1.0, 0.9))
	draw_circle(c + outw * w * 0.45 - along * w * 0.12, w * 0.14, Color(1, 1, 1, 0.8))
	for k in 3:
		var lp := c + along * (float(k) - 1.0) * w * 0.55 - outw * w * 0.18
		draw_circle(lp, 1.1, GOLD if fmod(t * 4.0 + float(k) * 0.33, 1.0) < 0.6 or reduced else Color(0.4, 0.3, 0.1))


func _foe_pos(f: Dictionary) -> Vector2:
	var z: float = f.z
	if float(f.flip) < 1.0:
		var g := float(lane_gap(int(f.from), int(f.lane)))
		var u := float(f.flip)
		var p := at(float(f.from) + g * u, z)
		var lift := sin(PI * u) * lane_width(int(f.lane), z) * 0.45
		return p + (p - (C + VP)).normalized() * lift
	return at(float(f.lane), z)


func _draw_foe(f: Dictionary) -> void:
	var kind := String(f.kind)
	var z: float = f.z
	var p := _foe_pos(f)
	var w := maxf(lane_width(int(f.lane), z) * 0.5, 3.0)
	var col := _kind_col(kind)
	var out := (p - (C + VP)).normalized()
	var side := Vector2(-out.y, out.x)
	var wig := 0.0 if reduced else sin(float(f.t) * 14.0) * 0.15
	match kind:
		"crawler":
			# A six-legged crawler.
			var body := PackedVector2Array([p + side * w * 0.6, p + out * w * 0.45 + side * w * 0.3, p + out * w * 0.45 - side * w * 0.3,
				p - side * w * 0.6, p - out * w * 0.45 - side * w * 0.3, p - out * w * 0.45 + side * w * 0.3])
			draw_colored_polygon(body, Color(col, 0.35))
			draw_polyline(body + PackedVector2Array([body[0]]), col, 1.2)
			for k in 3:
				var o := (float(k) - 1.0) * 0.4
				for s in [-1.0, 1.0]:
					draw_line(p + out * w * o + side * w * 0.5 * s, p + out * w * (o + wig) + side * w * 1.0 * s, col, 1.0)
			draw_circle(p + out * w * 0.25, maxf(w * 0.12, 0.8), WHITE)
		"hopper":
			# A spring-legged kite.
			var kite := PackedVector2Array([p + out * w * 0.7, p + side * w * 0.55, p - out * w * 0.35, p - side * w * 0.55])
			draw_colored_polygon(kite, Color(col, 0.4))
			draw_polyline(kite + PackedVector2Array([kite[0]]), col, 1.2)
			for sgn in [-1.0, 1.0]:
				var sv: float = sgn
				var a := p - out * w * 0.3 + side * w * 0.3 * sv
				var b := a - out * w * 0.35 + side * w * 0.25 * sv
				draw_line(a, b, col, 1.0)
			draw_circle(p + out * w * 0.2, maxf(w * 0.13, 0.8), WHITE)
		"splitter":
			var r := maxf(w * 0.4, 1.2)
			draw_circle(p + side * r * 0.75, r, Color(col, 0.5))
			draw_circle(p - side * r * 0.75, r, Color(col, 0.5))
			draw_arc(p + side * r * 0.75, r, 0.0, TAU, 12, col, 1.0)
			draw_arc(p - side * r * 0.75, r, 0.0, TAU, 12, col, 1.0)
			draw_line(p + side * r * 0.75, p - side * r * 0.75, WHITE, 1.0)
		"sparker":
			var spikes := PackedVector2Array()
			var spin := float(f.t) * (0.0 if reduced else 3.0)
			for k in 12:
				var a := spin + TAU * float(k) / 12.0
				var rr := w * (0.75 if k % 2 == 0 else 0.35)
				spikes.append(p + (out * cos(a) + side * sin(a)) * rr)
			draw_colored_polygon(spikes, Color(col, 0.35))
			draw_polyline(spikes + PackedVector2Array([spikes[0]]), col, 1.1)
			draw_circle(p, maxf(w * 0.18, 0.9), WHITE)
	if bool(f.rim) and float(f.grab) > 0.0:
		draw_arc(p, w * 1.2, 0.0, TAU * float(f.grab) / GRAB_SECS, 14, RED, 1.5)


func _draw_spark(s: Dictionary) -> void:
	var z: float = s.z
	var p := at(float(s.lane), z)
	var w := lane_width(int(s.lane), z) * 0.3
	var out := (p - (C + VP)).normalized()
	var side := Vector2(-out.y, out.x)
	var flick := 1.0 if reduced else (0.6 + 0.4 * sin(t * 40.0))
	draw_polyline(PackedVector2Array([p - out * w, p - out * w * 0.3 + side * w * 0.6, p + out * w * 0.3 - side * w * 0.6, p + out * w]), Color(1.0, 0.95, 0.4, flick), 1.6)
	draw_circle(p, maxf(w * 0.35, 1.0), Color(1.0, 1.0, 0.8, 0.6 * flick))


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(6, 9), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(90.0 + 11.0 * float(k), 10.0)
		draw_rect(Rect2(p + Vector2(-4, -0.5), Vector2(8, 2.5)), Color(0.6, 0.65, 0.8))
		draw_circle(p + Vector2(0, -1), 2.2, Color(0.4, 0.9, 1.0))
	text("TUBE %d" % level, Vector2(VW * 0.5 + 20.0, 9), 8, WHITE, 0.5, false)
	text("ZAP" if zap_ready else "zap used", Vector2(VW * 0.5 + 62.0, 9), 7, Color(0.6, 0.95, 1.0) if zap_ready else Color(0.4, 0.4, 0.5), 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 9), 7, GOLD, 1.0, false)
	if state == "intro":
		var sh: Dictionary = SHAPES[(level - 1) % SHAPES.size()]
		text("TUBE %d" % level, Vector2(VW * 0.5, C.y - 8.0), 16, WHITE, 0.5)
		text(String(sh.name), Vector2(VW * 0.5, C.y + 12.0), 9, tube_col, 0.5, false)

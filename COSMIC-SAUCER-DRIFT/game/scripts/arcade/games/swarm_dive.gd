extends ArcadeGame
## Swarm Dive (formation dive shooter style). Zippers, Mantas and Snatchers
## swoop in along looping paths, form up across the top of the screen and
## breathe in and out, then peel off in diving attacks. A Snatcher can cast a
## glowing net and drag your Comet Wing fighter away; shoot that Snatcher on a
## later dive to free it and fly two fighters side by side. Every third stage is
## a Glimmer Run bonus. The aliens, ships, paths and stages are this game's own.

const VW := 240.0
const VH := 320.0
const PY := 298.0
const SHIP_HALF := 6.5
const TWIN_GAP := 15.0
const SHIP_SPEED := 125.0
const SHOT_SPEED := 330.0
const ROW_Y := 44.0
const DXS := 20.0
const DYS := 18.0
const PTS := {"zip": [50, 100], "manta": [80, 160], "snatch": [150, 400]}
const BONUS_HIT := 100
const BONUS_GROUP := 800
const BONUS_PERFECT := 5000
const EXTRA_AT := [20000, 70000]
const ROW_KIND := ["snatch", "manta", "zip", "zip"]
## The four entry groups of a stage: Vector2i(row, column) of each slot.
const GROUPS := [
	[Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6)],
	[Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 5), Vector2i(1, 5), Vector2i(0, 6), Vector2i(1, 6)],
	[Vector2i(1, 1), Vector2i(1, 8), Vector2i(1, 2), Vector2i(1, 7), Vector2i(2, 1), Vector2i(2, 8), Vector2i(2, 2), Vector2i(2, 7)],
	[Vector2i(2, 0), Vector2i(2, 9), Vector2i(3, 0), Vector2i(3, 9), Vector2i(3, 1), Vector2i(3, 8), Vector2i(3, 2), Vector2i(3, 7)],
]
## Entry paths (cubic curves, chained): down from the top curling left, and in
## from the left side with a loop. Their mirror images make the other two.
const ENTRY_TOP := [[Vector2(96, -12), Vector2(96, 100), Vector2(20, 170), Vector2(44, 210)],
	[Vector2(44, 210), Vector2(64, 250), Vector2(140, 215), Vector2(116, 160)]]
const ENTRY_SIDE := [[Vector2(-12, 250), Vector2(70, 250), Vector2(140, 190), Vector2(116, 130)],
	[Vector2(116, 130), Vector2(100, 90), Vector2(52, 98), Vector2(64, 140)]]
## Glimmer Run fly-bys (they come in and leave again).
const FLYBYS := [
	[[Vector2(-12, 70), Vector2(90, 30), Vector2(170, 200), Vector2(110, 210)], [Vector2(110, 210), Vector2(50, 220), Vector2(60, 90), Vector2(252, 120)]],
	[[Vector2(80, -12), Vector2(80, 180), Vector2(200, 180), Vector2(160, 100)], [Vector2(160, 100), Vector2(130, 40), Vector2(30, 120), Vector2(-12, 260)]],
	[[Vector2(-12, 170), Vector2(80, 60), Vector2(160, 270), Vector2(252, 150)]],
]
const BONUS_KINDS := ["zip", "manta", "zip", "manta", "snatch"]

var enemies: Array = []
var queue: Array = []             # spawns waiting: {at, slot, path, kind, group}
var shots: Array = []             # the fighter's bolts: {p}
var bolts: Array = []             # alien shots: {p, v}
var parts: Array = []
var px := VW * 0.5
var twin := false
var ship_st := "ok"               # ok | dead | captured | gone
var ship_t := 0.0
var cap_id := -1                  # the Snatcher pulling the fighter up
var rescue := {}                  # a freed fighter on its way down: {p}
var form_t := 0.0
var sway := 1.0                   # side-to-side while they arrive
var breath := 0.0                 # in-and-out once they're all in
var dive_t := 3.0
var stage_t := 0.0
var clear_t := 0.0
var bonus := false
var bonus_hits := 0
var bonus_total := 0
var group_hits := {}
var extra_i := 0
var shot_down := 0
var rescued := 0
var clock := 0.0                  # seconds since the stage began
var ready_t := 0.0                # a new fighter blinks in (no firing)
var _next_id := 0
var _scroll := 0.0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "STAGE %d" % level]


func over_line() -> String:
	return "%d aliens shot down  ·  %d fighters rescued  ·  stage %d" % [shot_down, rescued, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	extra_i = 0
	shot_down = 0
	rescued = 0
	twin = false
	_start_stage()


func is_bonus_stage(n: int) -> bool:
	return n % 3 == 0


func _start_stage() -> void:
	enemies.clear()
	queue.clear()
	shots.clear()
	bolts.clear()
	rescue = {}
	bonus = is_bonus_stage(level)
	bonus_hits = 0
	bonus_total = 0
	group_hits = {}
	form_t = 0.0
	sway = 1.0
	breath = 0.0
	dive_t = 3.0
	stage_t = 1.6
	clear_t = 0.0
	clock = 0.0
	if bonus:
		for g in 5:
			var tpl: Array = FLYBYS[g % FLYBYS.size()]
			var path := _chain(tpl, g % 2 == 1)
			for k in 8:
				queue.append({"at": 1.6 + 2.6 * float(g) + 0.13 * float(k), "slot": Vector2i(-1, -1), "path": path, "kind": BONUS_KINDS[g], "group": g})
				bonus_total += 1
	else:
		for g in GROUPS.size():
			var members: Array = GROUPS[g]
			for k in members.size():
				var slot: Vector2i = members[k]
				var path: PackedVector2Array
				if g < 2:
					path = _chain(ENTRY_TOP, g == 1)
				else:
					path = _chain(ENTRY_SIDE, slot.y >= 5)
				queue.append({"at": 1.6 + 2.1 * float(g) + 0.12 * float(k), "slot": slot, "path": path, "kind": ROW_KIND[slot.x], "group": g})


func _chain(tpl: Array, mirror: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for seg: Array in tpl:
		var q: Array = []
		for v: Vector2 in seg:
			q.append(Vector2(VW - v.x, v.y) if mirror else v)
		var pts := _bez(q[0], q[1], q[2], q[3])
		if not out.is_empty():
			pts.remove_at(0)
		out.append_array(pts)
	return out


func _bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / float(n)
		var m := 1.0 - u
		out.append(a * m * m * m + b * 3.0 * m * m * u + c * 3.0 * m * u * u + d * u * u * u)
	return out


# ---------------------------------------------------------------- formation
func slot_pos(s: Vector2i) -> Vector2:
	var sc := 1.0 + 0.08 * breath * sin(form_t * 1.7)
	var off := 12.0 * sway * sin(form_t * 0.9)
	return Vector2(VW * 0.5 + off + (float(s.y) - 4.5) * DXS * sc, ROW_Y + float(s.x) * DYS * (1.0 + (sc - 1.0) * 0.6))


func all_formed() -> bool:
	if not queue.is_empty():
		return false
	for e in enemies:
		if String(e.st) in ["enter", "to_slot"] and int(e.slot.x) >= 0 and not e.get("returning", false):
			return false
	return true


func diving(e: Dictionary) -> bool:
	return String(e.st) in ["dive", "to_web", "web"]


func find_enemy(id: int) -> Dictionary:
	for e in enemies:
		if int(e.id) == id:
			return e
	return {}


func _speed_k() -> float:
	return 1.0 + 0.05 * float(mini(level - 1, 8))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_scroll += dt * (12.0 if reduced else 30.0)
	_tick_parts(dt)
	form_t += dt
	if all_formed():
		sway = move_toward(sway, 0.0, dt * 0.5)
		breath = move_toward(breath, 1.0, dt * 0.5)
	_move_ship(dt, inp)
	_tick_ship_state(dt)
	if over:
		return
	stage_t = maxf(stage_t - dt, 0.0)
	ready_t = maxf(ready_t - dt, 0.0)
	clock += dt
	# Spawns.
	var i := 0
	while i < queue.size():
		var q: Dictionary = queue[i]
		if float(q.at) <= clock:
			queue.remove_at(i)
			_spawn(q)
		else:
			i += 1
	# Fire.
	var want := inp.a or inp.pointer_down
	if want and ship_st == "ok" and stage_t <= 0.0 and ready_t <= 0.0 and shots.size() < (4 if twin else 2):
		var last_y: float = float(shots[shots.size() - 1].p.y) if not shots.is_empty() else INF
		if shots.is_empty() or last_y < PY - 40.0:
			shots.append({"p": Vector2(px, PY - 8.0)})
			if twin:
				shots.append({"p": Vector2(px + TWIN_GAP, PY - 8.0)})
			sfx("shoot", 1.1, -4.0)
	_tick_shots(dt)
	_tick_enemies(dt)
	_tick_bolts(dt)
	_tick_rescue(dt)
	if not bonus and ship_st == "ok" and all_formed() and not enemies.is_empty():
		_tick_dives(dt)
	if extra_i < EXTRA_AT.size() and score >= int(EXTRA_AT[extra_i]):
		extra_i += 1
		lives += 1
		sfx("extra")
		popup("EXTRA FIGHTER!", Vector2(VW * 0.5, 200), GREEN, 1.5)
	# Stage over?
	if clear_t > 0.0:
		clear_t -= dt
		if clear_t <= 0.0:
			level += 1
			_start_stage()
	elif enemies.is_empty() and queue.is_empty() and stage_t <= 0.0 and ship_st == "ok" and rescue.is_empty():
		if bonus:
			var perfect := bonus_hits == bonus_total
			if perfect:
				add_score(BONUS_PERFECT)
				popup("PERFECT!  +%s" % UiKit.num(BONUS_PERFECT), Vector2(VW * 0.5, 170), GOLD, 2.4)
				sfx("bonus")
			popup("GLIMMER RUN: %d OF %d" % [bonus_hits, bonus_total], Vector2(VW * 0.5, 145), CYAN, 2.4)
			clear_t = 2.6
		else:
			clear_t = 1.6
			sfx("level")


func _spawn(q: Dictionary) -> void:
	var path: PackedVector2Array = q.path
	var kind := String(q.kind)
	enemies.append({"id": _next_id, "kind": kind, "slot": q.slot, "p": path[0], "v": Vector2.ZERO,
		"st": "fly" if bonus else "enter", "path": path, "pi": 0, "hp": 2 if kind == "snatch" and not bonus else 1,
		"cocoon": false, "fire": [], "web_t": 0.0, "group": int(q.group), "returning": false})
	_next_id += 1


func _move_ship(dt: float, inp: ArcadeInput) -> void:
	if ship_st != "ok":
		return
	px += inp.dir.x * SHIP_SPEED * dt
	if inp.pointer_down:
		if _last_ptr.x >= 0.0 and not inp.pointer_just:
			px += (inp.pointer.x - _last_ptr.x) * 1.25
		_last_ptr = inp.pointer
	elif inp.pointer.x >= 0.0 and inp.pointer != _last_ptr and not inp.pointer_up:
		px = move_toward(px, inp.pointer.x - (TWIN_GAP * 0.5 if twin else 0.0), SHIP_SPEED * 1.6 * dt)
		_last_ptr = inp.pointer
	if inp.pointer_up:
		_last_ptr = Vector2(-1, -1)
	px = clampf(px, SHIP_HALF + 2.0, VW - SHIP_HALF - 2.0 - (TWIN_GAP if twin else 0.0))


var _last_ptr := Vector2(-1, -1)


func _tick_ship_state(dt: float) -> void:
	match ship_st:
		"dead", "gone":
			ship_t -= dt
			if ship_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				# Wait for the divers to get home before the next fighter.
				for e in enemies:
					if diving(e):
						return
				ship_st = "ok"
				px = VW * 0.5
				ready_t = 0.8
		"captured":
			ship_t += dt
			var cap := find_enemy(cap_id)
			if cap.is_empty():
				# The Snatcher was shot: the fighter drops back, safe.
				ship_st = "ok"
				cap_id = -1
				return
			if ship_t >= 1.6:
				cap.cocoon = true
				cap.st = "to_slot"
				cap.returning = true
				cap_id = -1
				lives -= 1
				ship_st = "gone"
				ship_t = 1.8
				popup("FIGHTER CAPTURED!", Vector2(VW * 0.5, 230), RED, 1.6)
				sfx("die", 0.6)


func _tick_shots(dt: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		var travel := SHOT_SPEED * dt
		var hit := false
		while travel > 0.0 and not hit:
			var stp := minf(travel, 3.0)
			travel -= stp
			s.p = Vector2(s.p) + Vector2(0, -stp)
			hit = _shot_hits(s.p)
		if hit or float(s.p.y) < 0.0:
			shots.remove_at(i)
		i -= 1


func _shot_hits(p: Vector2) -> bool:
	for k in enemies.size():
		var e: Dictionary = enemies[k]
		var r := 8.0 if String(e.kind) == "snatch" else 6.5
		if Vector2(e.p).distance_to(p) < r:
			_hit(k)
			return true
	return false


func _hit(k: int) -> void:
	var e: Dictionary = enemies[k]
	var kind := String(e.kind)
	if int(e.hp) > 1:
		e.hp = int(e.hp) - 1
		sfx("target", 1.2)
		_burst(e.p, Color(0.6, 0.7, 1.0), 5)
		return
	var at: Vector2 = e.p
	var pts: int
	if bonus:
		pts = BONUS_HIT
		bonus_hits += 1
		var g := int(e.group)
		group_hits[g] = int(group_hits.get(g, 0)) + 1
		if int(group_hits[g]) == 8:
			add_score(BONUS_GROUP)
			popup("+%d" % BONUS_GROUP, at + Vector2(0, -12), GOLD, 1.0)
	else:
		pts = int(PTS[kind][1 if diving(e) else 0])
	add_score(pts, at + Vector2(0, -6), PINK if pts >= 400 else GOLD)
	shot_down += 1
	_burst(at, _kind_color(kind), 14)
	sfx("hit", 0.85 if kind == "snatch" else 1.0)
	# A Snatcher carrying a captured fighter on a dive lets it go.
	if bool(e.cocoon):
		if diving(e) and not twin and ship_st == "ok":
			rescue = {"p": at + Vector2(0, -10)}
			popup("FIGHTER FREED!", at + Vector2(0, 14), CYAN, 1.4)
		else:
			_burst(at + Vector2(0, -10), CYAN, 10)
	enemies.remove_at(k)


func _tick_enemies(dt: float) -> void:
	var k := enemies.size() - 1
	var speed_k := _speed_k()
	while k >= 0:
		var e: Dictionary = enemies[k]
		var old: Vector2 = e.p
		match String(e.st):
			"enter":
				if _follow(e, 135.0 * speed_k * dt):
					e.st = "to_slot"
			"to_slot":
				var target := slot_pos(e.slot)
				var p: Vector2 = e.p
				var spd := 140.0 * speed_k * dt
				if p.distance_to(target) <= spd:
					e.p = target
					e.st = "form"
					e.returning = false
				else:
					e.p = p + (target - p).normalized() * spd
			"form":
				e.p = slot_pos(e.slot)
			"dive":
				var spd2 := (118.0 if String(e.kind) == "snatch" else 128.0) * speed_k
				if _follow(e, spd2 * dt):
					var sp := slot_pos(e.slot)
					e.p = Vector2(sp.x, -14.0)
					e.st = "to_slot"
					e.returning = true
				_maybe_fire(e, old)
			"to_web":
				if _follow(e, 120.0 * speed_k * dt):
					e.st = "web"
					e.web_t = 0.0
					sfx("warp", 1.4, -4.0)
			"web":
				e.web_t = float(e.web_t) + dt
				if ship_st == "ok" and not twin and web_open(e) and absf(px - float(e.p.x)) < web_half(e, PY) * 0.8:
					ship_st = "captured"
					ship_t = 0.0
					cap_id = int(e.id)
					shots.clear()
					sfx("powerup", 0.6)
				if float(e.web_t) > 2.8 and cap_id != int(e.id):
					e.st = "to_slot"
					e.returning = true
			"fly":
				if _follow(e, 140.0 * speed_k * dt):
					enemies.remove_at(k)
					k -= 1
					continue
		e.v = (Vector2(e.p) - old) / maxf(dt, 0.0001)
		# A diving alien that rams the fighter.
		if ship_st == "ok" and diving(e) and _ship_hit(e.p, 7.0):
			_hit(k)
			_lose_ship(e.p)
		k -= 1


func web_open(e: Dictionary) -> bool:
	return String(e.st) == "web" and float(e.web_t) > 0.45 and float(e.web_t) < 2.5


## The net's half width at height y (a cone below the Snatcher).
func web_half(e: Dictionary, y: float) -> float:
	var top := float(e.p.y) + 8.0
	var grow := clampf(float(e.web_t) / 0.45, 0.0, 1.0) * clampf((2.8 - float(e.web_t)) / 0.3, 0.0, 1.0)
	return maxf(y - top, 0.0) / (PY + 8.0 - top) * 22.0 * grow


func _follow(e: Dictionary, dist: float) -> bool:
	var path: PackedVector2Array = e.path
	var i: int = e.pi
	var p: Vector2 = e.p
	while dist > 0.0 and i < path.size():
		var to := path[i] - p
		var l := to.length()
		if l <= dist:
			p = path[i]
			dist -= l
			i += 1
		else:
			p += to / l * dist
			dist = 0.0
	e.pi = i
	e.p = p
	return i >= path.size()


func _maybe_fire(e: Dictionary, old: Vector2) -> void:
	var fire: Array = e.fire
	if fire.is_empty() or ship_st != "ok":
		return
	var y: float = fire[0]
	if old.y < y and float(e.p.y) >= y:
		fire.remove_at(0)
		if bolts.size() < 3 + mini(level, 5):
			var p: Vector2 = e.p
			var vy := 150.0 * _speed_k()
			var vx := clampf((px - p.x) / maxf(PY - p.y, 30.0) * vy, -50.0, 50.0)
			bolts.append({"p": p + Vector2(0, 6), "v": Vector2(vx, vy)})


func _tick_dives(dt: float) -> void:
	dive_t -= dt
	if dive_t > 0.0:
		return
	var left := enemies.size()
	dive_t = rng.randf_range(1.1, 2.6) * pow(0.9, float(mini(level - 1, 6))) * (0.6 if left <= 5 else 1.0)
	var divers := 0
	for e in enemies:
		if diving(e):
			divers += 1
	if divers >= 2 + mini(int(level / 2.0), 3):
		return
	var pool: Array = []
	for e in enemies:
		if String(e.st) == "form":
			pool.append(e)
	if pool.is_empty():
		return
	var e: Dictionary = pool[rng.randi() % pool.size()]
	if String(e.kind) == "snatch" and not bool(e.cocoon) and not twin and cap_id < 0 and rng.randf() < 0.45 and not _any_cocoon():
		_send_web(e)
		return
	_send_dive(e, Vector2.ZERO, PackedVector2Array())
	# Snatchers bring up to two Manta escorts.
	if String(e.kind) == "snatch":
		var n := 0
		for m in enemies:
			if n < 2 and String(m.kind) == "manta" and String(m.st) == "form" and absi(int(m.slot.y) - int(e.slot.y)) <= 1:
				_send_dive(m, Vector2(-12.0 if n == 0 else 12.0, 10.0), e.path)
				n += 1


func _any_cocoon() -> bool:
	for e in enemies:
		if bool(e.cocoon):
			return true
	return false


func _send_dive(e: Dictionary, offset: Vector2, lead_path: PackedVector2Array) -> void:
	var path := PackedVector2Array([e.p])
	if lead_path.is_empty():
		var p0: Vector2 = e.p
		var side := -1.0 if p0.x < VW * 0.5 else 1.0
		var tx := clampf(px + rng.randf_range(-24.0, 24.0), 20.0, VW - 20.0)
		path.append_array(_bez(p0, p0 + Vector2(side * 8.0, -24.0), p0 + Vector2(side * 34.0, -16.0), p0 + Vector2(side * 30.0, 16.0), 10))
		var mid := p0 + Vector2(side * 30.0, 16.0)
		path.append_array(_bez(mid, Vector2(tx + side * 70.0, 140.0), Vector2(tx - side * 40.0, 240.0), Vector2(tx + side * 20.0, VH + 20.0)))
	else:
		for q in lead_path:
			path.append(q + offset)
	e.path = path
	e.pi = 0
	e.st = "dive"
	e.fire = [rng.randf_range(130.0, 170.0), rng.randf_range(190.0, 215.0)] if rng.randf() < 0.55 + 0.05 * float(mini(level, 6)) else [rng.randf_range(140.0, 200.0)]
	sfx("move", 0.8, -8.0)


func _send_web(e: Dictionary) -> void:
	var p0: Vector2 = e.p
	var side := -1.0 if p0.x < VW * 0.5 else 1.0
	var wx := clampf(px, 26.0, VW - 26.0)
	var path := PackedVector2Array([p0])
	path.append_array(_bez(p0, p0 + Vector2(side * 8.0, -24.0), p0 + Vector2(side * 34.0, -16.0), p0 + Vector2(side * 30.0, 16.0), 10))
	path.append_array(_bez(p0 + Vector2(side * 30.0, 16.0), Vector2(p0.x + side * 40.0, 120.0), Vector2(wx, 140.0), Vector2(wx, 182.0)))
	e.path = path
	e.pi = 0
	e.st = "to_web"
	e.fire = []


func _tick_bolts(dt: float) -> void:
	var i := bolts.size() - 1
	while i >= 0:
		var b: Dictionary = bolts[i]
		b.p = Vector2(b.p) + Vector2(b.v) * dt
		var p: Vector2 = b.p
		if ship_st == "ok" and _ship_hit(p, 3.5):
			bolts.remove_at(i)
			_lose_ship(p)
			return
		if p.y > VH + 4.0 or p.x < -4.0 or p.x > VW + 4.0:
			bolts.remove_at(i)
		i -= 1


## Does something at p touch the fighter (or either of the twin fighters)?
func _ship_hit(p: Vector2, r: float) -> bool:
	if absf(p.y - PY) > 5.0 + r:
		return false
	if absf(p.x - px) < SHIP_HALF + r * 0.5:
		return true
	return twin and absf(p.x - px - TWIN_GAP) < SHIP_HALF + r * 0.5


func _lose_ship(at: Vector2) -> void:
	if twin:
		# One of the pair goes; the other flies on.
		twin = false
		var right := at.x > px + TWIN_GAP * 0.5
		_burst(Vector2(px + (TWIN_GAP if right else 0.0), PY), CYAN, 22)
		if not right:
			px += TWIN_GAP
		sfx("boom", 1.2)
		if not reduced:
			shake(2.0, 0.3)
		return
	lives -= 1
	ship_st = "dead"
	ship_t = 1.6
	bolts.clear()
	shots.clear()
	_burst(Vector2(px, PY), CYAN, 30)
	sfx("die")
	flash(Color(1, 0.4, 0.3), 0.15)
	if not reduced:
		shake(3.0, 0.4)
	for e in enemies:
		if String(e.st) in ["dive", "to_web", "web"]:
			e.st = "to_slot"
			e.returning = true


func _tick_rescue(dt: float) -> void:
	if rescue.is_empty():
		return
	var target := Vector2(px + TWIN_GAP, PY)
	if ship_st != "ok":
		rescue.p = Vector2(rescue.p) + Vector2(0, 40.0 * dt)
		if float(rescue.p.y) > VH:
			rescue = {}
		return
	var p: Vector2 = rescue.p
	var spd := 110.0 * dt
	if p.distance_to(target) <= spd or p.y >= PY:
		rescue = {}
		twin = true
		rescued += 1
		px = minf(px, VW - SHIP_HALF - 2.0 - TWIN_GAP)
		popup("TWIN FIGHTER!", Vector2(px + TWIN_GAP * 0.5, PY - 22.0), CYAN, 1.4)
		sfx("powerup")
	else:
		rescue.p = p + (target - p).normalized() * spd


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 180:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 85.0), "t": rng.randf_range(0.25, 0.6), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.93
		i -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Lets the swarm form up, then lines up under the nearest alien (leading
## divers), keeps out from under Snatcher nets, and picks the nearest spot
## no bolt or diver will reach first.
func bot(inp: ArcadeInput) -> void:
	if ship_st != "ok":
		return
	var cx := px + (TWIN_GAP * 0.5 if twin else 0.0)
	var target := cx
	var best := INF
	for e in enemies:
		var p: Vector2 = e.p
		if p.y > PY - 30.0 or p.y < 0.0 or p.x < 0.0 or p.x > VW:
			continue
		if not bonus and String(e.st) in ["enter", "to_slot"]:
			continue
		var v: Vector2 = e.v
		var lead := p.x + v.x * (PY - p.y) / SHOT_SPEED
		var cost := absf(lead - cx) - p.y * 0.3 + (0.0 if diving(e) or bonus else 30.0)
		if cost < best:
			best = cost
			target = lead
	target = clampf(target, 12.0, VW - 12.0)
	# Threats: x and the window when each bolt or diver crosses the fighter's line.
	var threats: Array = []
	for b in bolts:
		var bp: Vector2 = b.p
		var bv: Vector2 = b.v
		if bv.y <= 0.0:
			continue
		var t0 := (PY - 8.0 - bp.y) / bv.y
		var t1 := (PY + 8.0 - bp.y) / bv.y
		threats.append([bp.x + bv.x * maxf(t0, 0.0), t0, t1, 5.0])
	for e in enemies:
		if not diving(e):
			continue
		var ep: Vector2 = e.p
		var ev: Vector2 = e.v
		if ev.y > 15.0 and ep.y < PY + 8.0:
			var t0e := (PY - 14.0 - ep.y) / ev.y
			threats.append([ep.x + ev.x * maxf(t0e, 0.0), t0e - 0.1, (PY + 12.0 - ep.y) / ev.y + 0.1, 10.0])
	var nets: Array = []
	for e in enemies:
		if String(e.st) in ["to_web", "web"]:
			var path: PackedVector2Array = e.path
			nets.append(path[path.size() - 1].x if String(e.st) == "to_web" else float(e.p.x))
	var go := px
	var go_cost := INF
	var span := TWIN_GAP if twin else 0.0
	for k in range(-14, 15):
		var x := clampf(px + 4.0 * float(k), SHIP_HALF + 2.0, VW - SHIP_HALF - 2.0 - span)
		var cost := absf(x + span * 0.5 - target)
		for n: float in nets:
			if x + span > n - 30.0 and x < n + 30.0:
				cost += 600.0
		for th: Array in threats:
			var tx: float = th[0]
			var ta: float = th[1]
			var tb: float = th[2]
			var w: float = th[3]
			if tb < 0.0 or ta > 1.3:
				continue
			var reach := absf(x - px) / SHIP_SPEED
			if tx > x - SHIP_HALF - w and tx < x + span + SHIP_HALF + w and tb > reach - 0.1:
				cost += 1000.0 + 100.0 * tb
			elif (tx - px) * (x - tx) > 0.0:
				var tp := absf(tx - px) / SHIP_SPEED
				if tp > ta - 0.12 and tp < tb + 0.12:
					cost += 1000.0
		if cost < go_cost:
			go_cost = cost
			go = x
	inp.dir.x = clampf((go - px) / 4.0, -1.0, 1.0)
	inp.a = absf(target - cx) < 7.0 + span * 0.5 and (bonus or all_formed())


# ---------------------------------------------------------------- drawing
func _kind_color(kind: String) -> Color:
	match kind:
		"zip":
			return CYAN
		"manta":
			return Color(1.0, 0.5, 0.3)
	return VIOLET


func draw_game() -> void:
	# A scrolling starfield (three depths).
	for layer in 3:
		var spd := [0.35, 0.7, 1.2][layer] as float
		var a := [0.3, 0.5, 0.85][layer] as float
		for k in 22:
			var h := float((k * 7919 + layer * 104729) % 1000) / 1000.0
			var h2 := float((k * 6151 + layer * 3571) % 1000) / 1000.0
			var y := fposmod(h2 * VH + _scroll * spd * 3.0, VH)
			draw_rect(Rect2(h * VW, y, 1.0, 1.0 + float(layer) * 0.6), Color(0.75, 0.8, 1.0, a))
	# Nets under the Snatchers.
	for e in enemies:
		if String(e.st) == "web":
			_draw_web(e)
	for e in enemies:
		_draw_alien(e)
	# The fighter.
	match ship_st:
		"ok":
			if ready_t <= 0.0 or int(ready_t * 8.0) % 2 == 0:
				_draw_fighter(Vector2(px, PY))
				if twin:
					_draw_fighter(Vector2(px + TWIN_GAP, PY))
		"captured":
			var cap := find_enemy(cap_id)
			if not cap.is_empty():
				var k := clampf(ship_t / 1.6, 0.0, 1.0)
				var at := Vector2(px, PY).lerp(Vector2(cap.p) + Vector2(0, -12), k * k)
				_draw_fighter(at, 1.0, ship_t * 9.0)
	if not rescue.is_empty():
		_draw_fighter(rescue.p, 1.0, sin(t * 10.0) * 0.4)
	for s in shots:
		var sp: Vector2 = s.p
		draw_line(sp, sp + Vector2(0, 6), Color(CYAN, 0.35), 3.0)
		draw_line(sp, sp + Vector2(0, 6), Color(0.9, 1.0, 1.0), 1.2)
	for b in bolts:
		var bp: Vector2 = b.p
		draw_circle(bp, 3.2, Color(PINK, 0.25))
		draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -2.6), bp + Vector2(1.6, 0), bp + Vector2(0, 2.6), bp + Vector2(-1.6, 0)]), Color(1.0, 0.55, 0.9))
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(q.c, clampf(float(q.t) / 0.35, 0.0, 1.0)))
	# HUD.
	draw_rect(Rect2(0, 0, VW, 18), Color(0.01, 0.0, 0.04, 0.9))
	text(UiKit.num(score), Vector2(6, 9), 11, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 9), 9, GOLD, 0.5)
	text("STAGE %d" % level, Vector2(VW - 6, 9), 9, VIOLET, 1.0)
	for k in mini(lives - 1, 6):
		_draw_fighter(Vector2(10.0 + 13.0 * float(k), 313.0), 0.55)
	# Stage flags.
	for k in mini(level, 8):
		var fx := VW - 8.0 - 8.0 * float(k)
		draw_line(Vector2(fx, 317), Vector2(fx, 309), Color(0.8, 0.8, 0.9), 0.8)
		draw_colored_polygon(PackedVector2Array([Vector2(fx, 309), Vector2(fx + 5, 311), Vector2(fx, 313)]), GOLD if is_bonus_stage(k + 1) else RED)
	if stage_t > 0.0 and clear_t <= 0.0:
		text("GLIMMER RUN!" if bonus else "STAGE %d" % level, Vector2(VW * 0.5, 170), 13, GOLD if bonus else CYAN, 0.5)
		if bonus and stage_t > 0.4:
			text("shoot them all for a big bonus", Vector2(VW * 0.5, 186), 8, WHITE, 0.5, false)


func _draw_web(e: Dictionary) -> void:
	var top: Vector2 = Vector2(e.p) + Vector2(0, 8)
	var bottom_y := PY + 8.0
	var hw := web_half(e, bottom_y)
	if hw < 1.0:
		return
	var c := Color(0.75, 0.55, 1.0, 0.5 + 0.2 * sin(t * 14.0))
	draw_colored_polygon(PackedVector2Array([top, Vector2(top.x + hw, bottom_y), Vector2(top.x - hw, bottom_y)]), Color(0.6, 0.4, 1.0, 0.12))
	for k in 5:
		var f := -1.0 + 0.5 * float(k)
		draw_line(top, Vector2(top.x + hw * f, bottom_y), c, 0.8)
	for k in 6:
		var y := top.y + (bottom_y - top.y) * (float(k) + 1.0 + fposmod(t * 2.0, 1.0)) / 7.0
		if y > bottom_y:
			continue
		var w := web_half(e, y)
		draw_line(Vector2(top.x - w, y), Vector2(top.x + w, y), c, 0.7)


func _draw_alien(e: Dictionary) -> void:
	var at: Vector2 = e.p
	var v: Vector2 = e.v
	var kind := String(e.kind)
	var moving := String(e.st) != "form" and v.length() > 5.0
	var ang := v.angle() - PI * 0.5 if moving else 0.0
	draw_set_transform(at, ang, Vector2.ONE)
	var flap := sin(t * 10.0 + float(e.id)) if not reduced else 0.5
	match kind:
		"zip":
			# Zipper: a slim crystal dart with a glowing tail.
			draw_circle(Vector2.ZERO, 6.5, Color(CYAN, 0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(0, 6), Vector2(3.4, -2), Vector2(1.2, -5), Vector2(-1.2, -5), Vector2(-3.4, -2)]), CYAN)
			draw_colored_polygon(PackedVector2Array([Vector2(3.0, -1.5), Vector2(6.0 + flap, -4.0), Vector2(3.0, 1.5)]), Color(0.6, 1.0, 1.0, 0.8))
			draw_colored_polygon(PackedVector2Array([Vector2(-3.0, -1.5), Vector2(-6.0 - flap, -4.0), Vector2(-3.0, 1.5)]), Color(0.6, 1.0, 1.0, 0.8))
			var tail := 9.0 + (0.0 if reduced else 2.0 * sin(t * 25.0 + float(e.id)))
			draw_colored_polygon(PackedVector2Array([Vector2(-1.6, -4.5), Vector2(1.6, -4.5), Vector2(0, -tail)]), Color(0.6, 1.0, 1.0, 0.45))
			draw_circle(Vector2(0, 1.5), 1.1, Color(0.05, 0.1, 0.2))
		"manta":
			# Manta: a broad ray with rippling wingtips.
			draw_circle(Vector2.ZERO, 7.5, Color(1.0, 0.5, 0.3, 0.12))
			var w := 7.5
			draw_colored_polygon(PackedVector2Array([Vector2(0, 5), Vector2(w, -1.0 + flap * 1.6), Vector2(3.0, -3.5), Vector2(0, -2.0), Vector2(-3.0, -3.5), Vector2(-w, -1.0 + flap * 1.6)]), Color(1.0, 0.5, 0.3))
			draw_colored_polygon(PackedVector2Array([Vector2(0, 3.5), Vector2(2.4, 0), Vector2(0, -1.5), Vector2(-2.4, 0)]), Color(1.0, 0.85, 0.4))
			draw_line(Vector2(0, -2), Vector2(0, -7), Color(1.0, 0.5, 0.3), 1.0)
			draw_circle(Vector2(-1.8, 1.0), 0.9, Color(0.15, 0.03, 0.05))
			draw_circle(Vector2(1.8, 1.0), 0.9, Color(0.15, 0.03, 0.05))
		_:
			# Snatcher: a domed squid with four tentacles; blue once it's been hit.
			var c := VIOLET if int(e.hp) > 1 or bonus else Color(0.4, 0.6, 1.0)
			draw_circle(Vector2.ZERO, 9.0, Color(c, 0.14))
			for k in 4:
				var x := -4.2 + 2.8 * float(k)
				var wig := sin(t * 7.0 + float(k) * 1.3) * (1.6 if not reduced else 0.5)
				var curl := (-1.0 if k < 2 else 1.0) * 2.2
				draw_polyline(PackedVector2Array([Vector2(x, -1.5), Vector2(x + wig * 0.6, -5.0), Vector2(x - wig * 0.4, -8.5), Vector2(x + curl, -11.0)]), c.darkened(0.15), 1.5)
				draw_circle(Vector2(x + curl, -11.0), 0.9, c.lightened(0.35))
			draw_colored_polygon(_dome(Vector2(0, 1.0), 6.0, 5.5), c)
			draw_circle(Vector2(-2.3, 2.0), 1.6, Color.WHITE)
			draw_circle(Vector2(2.3, 2.0), 1.6, Color.WHITE)
			draw_circle(Vector2(-2.3, 1.6), 0.8, Color(0.1, 0.0, 0.25))
			draw_circle(Vector2(2.3, 1.6), 0.8, Color(0.1, 0.0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if bool(e.cocoon):
		var cp := at + Vector2(0, -12)
		draw_circle(cp, 7.0, Color(0.6, 0.4, 1.0, 0.25))
		_draw_fighter(cp, 0.75, PI)
		draw_arc(cp, 7.0, 0.0, TAU, 16, Color(0.75, 0.55, 1.0, 0.7), 1.0)


func _dome(at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 13:
		var a := PI * float(k) / 12.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	pts.append(at + Vector2(-rx, -1.5))
	pts.append(at + Vector2(rx, -1.5))
	return pts


## The Comet Wing: a white arrowhead fighter with red wingtips.
func _draw_fighter(at: Vector2, k := 1.0, spin := 0.0) -> void:
	draw_set_transform(at, spin, Vector2(k, k))
	if k >= 1.0:
		draw_circle(Vector2(0, 1), 8.5, Color(CYAN, 0.12))
		var fl := 2.0 + (0.0 if reduced else sin(t * 30.0))
		draw_colored_polygon(PackedVector2Array([Vector2(-2, 5), Vector2(2, 5), Vector2(0, 7.5 + fl)]), Color(1.0, 0.6, 0.2, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(2.2, -2), Vector2(6.5, 3), Vector2(6.5, 5), Vector2(2, 4), Vector2(-2, 4), Vector2(-6.5, 5), Vector2(-6.5, 3), Vector2(-2.2, -2)]), Color(0.92, 0.95, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(6.5, 3), Vector2(6.5, 5.5), Vector2(4.5, 4.5)]), RED)
	draw_colored_polygon(PackedVector2Array([Vector2(-6.5, 3), Vector2(-6.5, 5.5), Vector2(-4.5, 4.5)]), RED)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -5), Vector2(1.3, -1), Vector2(0, 0.5), Vector2(-1.3, -1)]), Color(0.3, 0.8, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

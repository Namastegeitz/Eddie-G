extends ArcadeGame
## Dome Defense (missile defense style). Meteors rain down on six colony domes.
## Tap (or aim and fire) to send an interceptor from the nearest battery; it
## bursts where you aimed and anything in the burst is blasted, setting off
## more bursts. Saved domes and spare interceptors score a bonus after each
## wave. The colony, domes and look are this game's own.

const VW := 320.0
const VH := 240.0
const GROUND := 222.0
const BATTERY_X := [22.0, 160.0, 298.0]
const BATTERY_Y := 211.0
const DOME_X := [62.0, 96.0, 130.0, 190.0, 224.0, 258.0]
const DOME_Y := 219.0
const AMMO := 10
const SHOT_SPEED := [190.0, 290.0, 190.0]
const BURST_R := 17.0
const GROW := 0.35
const HOLD := 0.3
const SHRINK := 0.35
const CHAIN_R := 9.0
const CROSS_SPEED := 230.0
const EXTRA_AT := 10000
const TOP_Y := 15.0                    # meteors come in under the score line

var domes: Array = []                  # true = standing
var ammo: Array = []                   # interceptors left per battery
var knocked: Array = []                # a battery hit this wave
var shots: Array = []                  # {from, to, p, v}
var bursts: Array = []                 # {p, t, r_max, chain}
var meteors: Array = []                # {p0, p, v, target, kind, split_y, id}
var saucers: Array = []                # {p, v, drops, drop_t}
var impacts: Array = []                # {p, t}
var cross := Vector2(VW * 0.5, 110.0)
var state := "intro"                   # intro / play / tally / out
var state_t := 0.0
var to_come := 0                       # meteors still to fall this wave
var volley_t := 0.0
var saucer_t := 0.0
var hold_t := 0.0
var _last_ptr := Vector2(-1, -1)
var next_extra := EXTRA_AT
var spare_domes := 0                   # extra domes earned, rebuilt after a wave
var blasted := 0
var tally_lines: Array = []
var parts: Array = []
var _id := 0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.01, 0.0, 0.05)


func hud_lines() -> Array:
	return ["DOMES %d" % domes_left(), "WAVE %d" % level, "x%d POINTS" % mult()]


func over_line() -> String:
	return "%d meteors blasted  ·  wave %d" % [blasted, level]


func domes_left() -> int:
	var n := 0
	for d in domes:
		if bool(d):
			n += 1
	return n


## Points multiplier: x1 for waves 1-2, x2 for 3-4 ... up to x6.
func mult() -> int:
	return mini(1 + int(float(level - 1) * 0.5), 6)


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 0
	domes = [true, true, true, true, true, true]
	next_extra = EXTRA_AT
	spare_domes = 0
	blasted = 0
	_start_wave()


func _start_wave() -> void:
	ammo = [AMMO, AMMO, AMMO]
	knocked = [false, false, false]
	shots.clear()
	bursts.clear()
	meteors.clear()
	saucers.clear()
	impacts.clear()
	to_come = 10 + 3 * mini(level - 1, 10)
	volley_t = 1.0
	saucer_t = rng.randf_range(6.0, 10.0)
	state = "intro"
	state_t = 1.8
	sfx("level")


func speed() -> float:
	return 18.0 + 3.2 * float(mini(level - 1, 11))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	match state:
		"intro":
			state_t -= dt
			_aim(dt, inp, false)
			if state_t <= 0.0:
				state = "play"
		"play":
			_aim(dt, inp, true)
			_release(dt)
			_move(dt)
			if to_come <= 0 and meteors.is_empty() and saucers.is_empty() and bursts.is_empty() and shots.is_empty():
				_tally()
			elif domes_left() == 0 and bursts.is_empty():
				state = "out"
				state_t = 2.0
				popup("THE COLONY HAS FALLEN", Vector2(VW * 0.5, 100), RED, 2.0)
		"tally":
			_move(dt)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_start_wave()
		"out":
			_move(dt)
			state_t -= dt
			if state_t <= 0.0:
				game_over()


## The crosshair: a tap or click puts it there and fires; keys and sticks move it.
func _aim(dt: float, inp: ArcadeInput, can_fire: bool) -> void:
	# A tap, a click or a mouse that moved puts the crosshair there.
	if inp.pointer.x >= 0.0 and (inp.pointer != _last_ptr or inp.pointer_just):
		cross = inp.pointer
	_last_ptr = inp.pointer
	cross += inp.dir * CROSS_SPEED * dt
	cross = Vector2(clampf(cross.x, 4.0, VW - 4.0), clampf(cross.y, 14.0, GROUND - 22.0))
	if not can_fire:
		return
	var fire := inp.pointer_just or inp.a_just
	if inp.a and not inp.a_just:
		hold_t += dt
		if hold_t >= 0.3:
			hold_t = 0.0
			fire = true
	else:
		hold_t = 0.0
	if fire:
		fire_at(cross)


## Sends an interceptor from the nearest battery that has one. False if none can.
func fire_at(at: Vector2) -> bool:
	var best := -1
	var bd := INF
	for i in 3:
		if int(ammo[i]) <= 0 or bool(knocked[i]):
			continue
		var d := absf(float(BATTERY_X[i]) - at.x)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		sfx("blip", 0.5, -10.0)
		return false
	ammo[best] = int(ammo[best]) - 1
	var from := Vector2(float(BATTERY_X[best]), BATTERY_Y - 4.0)
	var to := Vector2(at.x, minf(at.y, GROUND - 22.0))
	shots.append({"from": from, "to": to, "p": from, "v": (to - from).normalized() * float(SHOT_SPEED[best])})
	sfx("launch", 1.4 if best == 1 else 1.1, -8.0)
	return true


func _release(dt: float) -> void:
	volley_t -= dt
	if volley_t <= 0.0 and to_come > 0:
		var n := mini(rng.randi_range(2, 3 + int(float(level) * 0.3)), to_come)
		for k in n:
			var kind := "rock"
			var x := rng.randf() * 100.0
			if level >= 2 and x < 18.0:
				kind = "splitter"
			elif level >= 3 and x < 32.0:
				kind = "comet"
			_drop(Vector2(rng.randf_range(10.0, VW - 10.0), TOP_Y), kind)
		to_come -= n
		volley_t = maxf(2.6 - 0.13 * float(level), 1.1) + rng.randf_range(0.0, 0.8)
	if level >= 3:
		saucer_t -= dt
		if saucer_t <= 0.0 and to_come > 0:
			saucer_t = rng.randf_range(9.0, 14.0)
			var left := rng.randf() < 0.5
			saucers.append({"p": Vector2(-12.0 if left else VW + 12.0, rng.randf_range(40.0, 90.0)),
				"v": Vector2(32.0 if left else -32.0, 0.0), "drops": 2, "drop_t": rng.randf_range(1.5, 3.0)})
			sfx("warp", 0.7, -10.0)


## A meteor falling from `from` towards a standing dome or a battery.
func _drop(from: Vector2, kind: String) -> void:
	var targets: Array = []
	for i in 6:
		if bool(domes[i]):
			targets.append(Vector2(float(DOME_X[i]), DOME_Y))
	if rng.randf() < 0.3 or targets.is_empty():
		var b := rng.randi() % 3
		targets = [Vector2(float(BATTERY_X[b]), BATTERY_Y)]
	var to: Vector2 = targets[rng.randi() % targets.size()]
	var spd := speed() * (1.8 if kind == "comet" else 1.0)
	_id += 1
	meteors.append({"p0": from, "p": from, "v": (to - from).normalized() * spd, "target": to, "kind": kind,
		"split_y": rng.randf_range(60.0, 120.0) if kind == "splitter" else -1.0, "id": _id})


func _move(dt: float) -> void:
	# Interceptors.
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var np: Vector2 = Vector2(s.p) + Vector2(s.v) * dt
		if (Vector2(s.to) - np).dot(Vector2(s.v)) <= 0.0:
			_burst(Vector2(s.to), BURST_R, false)
			shots.remove_at(i)
		else:
			s.p = np
	# Bursts grow, hold and shrink; anything inside is blasted.
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b.t = float(b.t) + dt
		if float(b.t) >= GROW + HOLD + SHRINK:
			bursts.remove_at(i)
	for b in bursts.duplicate():
		var r := burst_r(b)
		for m in meteors.duplicate():
			if Vector2(m.p).distance_to(Vector2(b.p)) <= r + 1.5:
				_blast(m)
		for sc in saucers.duplicate():
			if Vector2(sc.p).distance_to(Vector2(b.p)) <= r + 5.0:
				saucers.erase(sc)
				add_score(100 * mult(), Vector2(sc.p) + Vector2(0, -8), GREEN)
				_spark(Vector2(sc.p), GREEN, 18)
				_burst(Vector2(sc.p), CHAIN_R + 3.0, true)
				sfx("boom", 0.8)
	# Meteors.
	for m in meteors.duplicate():
		var np: Vector2 = Vector2(m.p) + Vector2(m.v) * dt
		if float(m.split_y) > 0.0 and np.y >= float(m.split_y):
			meteors.erase(m)
			for k in 3:
				_drop(np, "rock")
			sfx("pop", 1.2, -8.0)
			continue
		m.p = np
		if np.y >= Vector2(m.target).y - 1.0:
			meteors.erase(m)
			_impact(Vector2(m.target))
	# Saucers drop meteors as they cross.
	for sc in saucers.duplicate():
		sc.p = Vector2(sc.p) + Vector2(sc.v) * dt
		sc.drop_t = float(sc.drop_t) - dt
		if float(sc.drop_t) <= 0.0 and int(sc.drops) > 0 and Vector2(sc.p).x > 20.0 and Vector2(sc.p).x < VW - 20.0:
			sc.drops = int(sc.drops) - 1
			sc.drop_t = rng.randf_range(1.5, 3.0)
			_drop(Vector2(sc.p) + Vector2(0, 5), "rock")
		if Vector2(sc.p).x < -20.0 or Vector2(sc.p).x > VW + 20.0:
			saucers.erase(sc)
	for i in range(impacts.size() - 1, -1, -1):
		impacts[i].t = float(impacts[i].t) - dt
		if float(impacts[i].t) <= 0.0:
			impacts.remove_at(i)


func burst_r(b: Dictionary) -> float:
	var t0: float = b.t
	var rm: float = b.r_max
	if t0 < GROW:
		return rm * t0 / GROW
	if t0 < GROW + HOLD:
		return rm
	return rm * maxf(1.0 - (t0 - GROW - HOLD) / SHRINK, 0.0)


func _burst(at: Vector2, r: float, chain: bool) -> void:
	bursts.append({"p": at, "t": 0.0, "r_max": r, "chain": chain})
	if not chain:
		sfx("boom", 1.3, -6.0)


func _blast(m: Dictionary) -> void:
	if not meteors.has(m):
		return
	meteors.erase(m)
	blasted += 1
	var pts := {"rock": 25, "splitter": 50, "comet": 50}.get(String(m.kind), 25) as int
	add_score(pts * mult(), Vector2(m.p) + Vector2(0, -6), GOLD)
	_spark(Vector2(m.p), Color(1.0, 0.7, 0.35), 10)
	_burst(Vector2(m.p), CHAIN_R, true)
	_check_extra()


func _impact(at: Vector2) -> void:
	impacts.append({"p": at, "t": 0.6})
	_spark(at, Color(1.0, 0.5, 0.2), 22)
	sfx("die", 0.9, -2.0)
	if not reduced:
		shake(2.5, 0.35)
	for i in 6:
		if bool(domes[i]) and absf(float(DOME_X[i]) - at.x) < 10.0:
			domes[i] = false
			flash(Color(1.0, 0.4, 0.2), 0.2)
			popup("DOME LOST", Vector2(float(DOME_X[i]), DOME_Y - 22.0), RED, 1.2)
	for i in 3:
		if absf(float(BATTERY_X[i]) - at.x) < 10.0:
			knocked[i] = true
			ammo[i] = 0


## End of a wave: points for every dome still standing and every interceptor left.
func _tally() -> void:
	var m := mult()
	var spare := 0
	for i in 3:
		spare += int(ammo[i])
	var standing := domes_left()
	add_score(spare * 5 * m + standing * 100 * m)
	tally_lines = ["SPARE INTERCEPTORS  %d x %d" % [spare, 5 * m], "DOMES SAVED  %d x %d" % [standing, 100 * m]]
	_check_extra()
	# Earned domes are rebuilt now.
	while spare_domes > 0 and standing < 6:
		for i in 6:
			if not bool(domes[i]):
				domes[i] = true
				spare_domes -= 1
				standing += 1
				tally_lines.append("DOME REBUILT!")
				break
	state = "tally"
	state_t = 2.6
	sfx("win")


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		spare_domes += 1
		sfx("extra")
		popup("BONUS DOME!", Vector2(VW * 0.5, 150), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Picks the meteor that will land soonest and isn't already covered, works out
## where it will be when an interceptor gets there (plus the burst's growth),
## glides the crosshair there like a hand would and fires.
var _bot_cool := 0.0
var _hand := Vector2(VW * 0.5, 110.0)


func bot(inp: ArcadeInput) -> void:
	_bot_cool -= STEP
	if state != "play":
		return
	var best: Dictionary = {}
	var soon := INF
	for m in meteors:
		var v: Vector2 = m.v
		var left := (Vector2(m.target).y - Vector2(m.p).y) / maxf(v.y, 1.0)
		if _covered(m) or (Vector2(m.p).y < 50.0 and left > 4.0):
			continue
		var tgt: Vector2 = m.target
		var worth := 1.0
		for i in 6:
			if absf(float(DOME_X[i]) - tgt.x) < 10.0 and not bool(domes[i]):
				worth = 0.3        # a dome already lost: less urgent
		if left / worth < soon:
			soon = left / worth
			best = m
	if best.is_empty():
		return
	var aim := _lead(best)
	if aim.y > GROUND - 24.0:
		return
	var reach := 600.0 * STEP
	if _hand.distance_to(aim) > reach:
		_hand += (aim - _hand).normalized() * reach
		inp.pointer = _hand
		return
	_hand = aim
	inp.pointer = _hand
	if _bot_cool <= 0.0:
		inp.pointer_just = true
		inp.pointer_down = true
		_bot_cool = 0.22


func _covered(m: Dictionary) -> bool:
	for b in bursts:
		if not bool(b.chain) and Vector2(b.p).distance_to(Vector2(m.p) + Vector2(m.v) * 0.3) < float(b.r_max) - 2.0:
			return true
	for s in shots:
		var eta := Vector2(s.p).distance_to(Vector2(s.to)) / Vector2(s.v).length() + GROW * 0.6
		if Vector2(s.to).distance_to(Vector2(m.p) + Vector2(m.v) * eta) < BURST_R - 3.0:
			return true
	return false


## Where meteor m will be when a shot from the nearest battery bursts there.
func _lead(m: Dictionary) -> Vector2:
	var p: Vector2 = m.p
	var v: Vector2 = m.v
	var at := p
	for it in 4:
		var bi := -1
		var bd := INF
		for i in 3:
			if int(ammo[i]) > 0 and not bool(knocked[i]) and absf(float(BATTERY_X[i]) - at.x) < bd:
				bd = absf(float(BATTERY_X[i]) - at.x)
				bi = i
		if bi < 0:
			return p
		var from := Vector2(float(BATTERY_X[bi]), BATTERY_Y - 4.0)
		var tt := from.distance_to(at) / float(SHOT_SPEED[bi]) + GROW * 0.6
		at = p + v * tt
	return at


# ---------------------------------------------------------------- sparks
func _spark(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 220:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(10.0, 60.0), "t": rng.randf_range(0.3, 0.7), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.92 + Vector2(0, 30.0 * dt)
		i -= 1


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	stars(70, 13)
	# A ringed planet in the sky: the back of the ring, the planet, then the front.
	var pc := Vector2(262, 64)
	draw_polyline(_ring(pc, true), Color(0.7, 0.55, 1.0, 0.3), 1.4)
	draw_circle(pc, 22.0, Color(0.22, 0.12, 0.35))
	draw_circle(pc + Vector2(-6, -6), 15.0, Color(0.32, 0.18, 0.48, 0.6))
	draw_polyline(_ring(pc, false), Color(0.75, 0.6, 1.0, 0.55), 1.6)
	# Ground with mounds for the batteries.
	draw_rect(Rect2(0, GROUND, VW, VH - GROUND), Color(0.2, 0.12, 0.16))
	draw_line(Vector2(0, GROUND), Vector2(VW, GROUND), Color(0.6, 0.35, 0.4), 1.0)
	for i in 3:
		var bx: float = BATTERY_X[i]
		draw_colored_polygon(PackedVector2Array([Vector2(bx - 16, GROUND), Vector2(bx - 7, BATTERY_Y), Vector2(bx + 7, BATTERY_Y), Vector2(bx + 16, GROUND)]), Color(0.3, 0.18, 0.22))
		_draw_battery(i)
	for i in 6:
		_draw_dome(i)
	# Meteor trails and heads.
	for m in meteors:
		var head: Vector2 = m.p
		var tail: Vector2 = m.p0
		var col := Color(1.0, 0.45, 0.25) if String(m.kind) != "comet" else Color(0.5, 0.85, 1.0)
		if String(m.kind) == "splitter":
			col = Color(1.0, 0.3, 0.75)
		# The trail brightens towards the head.
		var a0 := tail.lerp(head, 0.45)
		var a1 := tail.lerp(head, 0.8)
		draw_line(tail, a0, Color(col, 0.18), 1.0)
		draw_line(a0, a1, Color(col, 0.4), 1.4)
		draw_line(a1, head, Color(col, 0.8), 1.8)
		draw_circle(head, 3.6, Color(col, 0.25))
		draw_circle(head, 2.2, Color(col, 0.8))
		draw_circle(head, 1.2, col.lightened(0.7))
	for sc in saucers:
		var p: Vector2 = sc.p
		draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 1), p + Vector2(-5, -2), p + Vector2(5, -2), p + Vector2(9, 1), p + Vector2(5, 3), p + Vector2(-5, 3)]), Color(0.3, 0.8, 0.45))
		draw_circle(p + Vector2(0, -2.5), 3.0, Color(0.6, 1.0, 0.8, 0.8))
		var blink := 1.0 if reduced else 0.5 + 0.5 * sin(t * 12.0)
		draw_circle(p + Vector2(-6, 1), 0.9, Color(1.0, 1.0, 0.4, blink))
		draw_circle(p + Vector2(6, 1), 0.9, Color(1.0, 1.0, 0.4, 1.0 - blink))
	# Interceptors and their targets.
	for s in shots:
		draw_line(Vector2(s.from), Vector2(s.p), Color(CYAN, 0.35), 1.0)
		draw_circle(Vector2(s.p), 1.3, WHITE)
		var to: Vector2 = s.to
		draw_line(to + Vector2(-2.5, -2.5), to + Vector2(2.5, 2.5), Color(CYAN, 0.7), 0.8)
		draw_line(to + Vector2(-2.5, 2.5), to + Vector2(2.5, -2.5), Color(CYAN, 0.7), 0.8)
	for b in bursts:
		var r := burst_r(b)
		if r <= 0.2:
			continue
		var bc := CYAN if reduced else Color.from_hsv(fposmod(t * 1.7 + float(b.p.x) * 0.01, 1.0), 0.55, 1.0)
		if bool(b.chain):
			bc = Color(1.0, 0.75, 0.4)
		draw_circle(Vector2(b.p), r, Color(bc, 0.35))
		draw_circle(Vector2(b.p), r * 0.6, Color(bc.lightened(0.4), 0.45))
		draw_arc(Vector2(b.p), r, 0.0, TAU, 24, Color(bc, 0.9), 1.0)
	for im in impacts:
		var f := 1.0 - float(im.t) / 0.6
		draw_circle(Vector2(im.p), 4.0 + 10.0 * f, Color(1.0, 0.5, 0.2, 0.5 * (1.0 - f)))
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) / 0.3, 0.0, 1.0)))
	# The crosshair.
	if state == "play" or state == "intro":
		var cc := Color(CYAN, 0.9)
		draw_arc(cross, 4.0, 0.0, TAU, 14, cc, 0.8)
		draw_line(cross + Vector2(-7, 0), cross + Vector2(-2, 0), cc, 0.8)
		draw_line(cross + Vector2(2, 0), cross + Vector2(7, 0), cc, 0.8)
		draw_line(cross + Vector2(0, -7), cross + Vector2(0, -2), cc, 0.8)
		draw_line(cross + Vector2(0, 2), cross + Vector2(0, 7), cc, 0.8)
	# The top line.
	text(UiKit.num(score), Vector2(6, 8), 10, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 8), 7, GOLD, 0.5, false)
	text("WAVE %d  x%d" % [level, mult()], Vector2(VW - 6.0, 8), 7, WHITE, 1.0, false)
	if state == "intro":
		text("WAVE %d" % level, Vector2(VW * 0.5, 96), 16, WHITE, 0.5)
		text("DEFEND THE DOMES", Vector2(VW * 0.5, 114), 9, GOLD, 0.5)
		if mult() > 1:
			text("x%d POINTS" % mult(), Vector2(VW * 0.5, 128), 9, GREEN, 0.5)
	elif state == "tally":
		text("WAVE %d CLEAR" % level, Vector2(VW * 0.5, 84), 14, GOLD, 0.5)
		for k in tally_lines.size():
			text(String(tally_lines[k]), Vector2(VW * 0.5, 104.0 + 12.0 * float(k)), 8, WHITE, 0.5, false)


func _draw_battery(i: int) -> void:
	var bx: float = BATTERY_X[i]
	var top := Vector2(bx, BATTERY_Y)
	if bool(knocked[i]):
		draw_rect(Rect2(top + Vector2(-6, -2), Vector2(12, 3)), Color(0.25, 0.15, 0.15))
		draw_line(top + Vector2(-4, -2), top + Vector2(3, -5), Color(0.5, 0.3, 0.3), 1.0)
		return
	draw_rect(Rect2(top + Vector2(-6, -3), Vector2(12, 4)), Color(0.3, 0.5, 0.7))
	draw_line(top + Vector2(0, -3), top + Vector2(0, -8), Color(0.7, 0.9, 1.0), 1.4)
	# Interceptors left, as little pips under the mound's top.
	var n: int = ammo[i]
	for k in n:
		var row := int(float(k) / 5.0)
		var col := k % 5
		draw_rect(Rect2(Vector2(bx - 7.0 + float(col) * 3.0, BATTERY_Y + 3.0 + float(row) * 3.0), Vector2(2, 2)), CYAN)


func _draw_dome(i: int) -> void:
	var c := Vector2(float(DOME_X[i]), DOME_Y + 3.0)
	if not bool(domes[i]):
		for k in 4:
			draw_rect(Rect2(c + Vector2(-8.0 + float(k) * 4.0, -2.0 - float((k * 7) % 3)), Vector2(3, 2 + (k * 5) % 3)), Color(0.35, 0.25, 0.3))
		return
	draw_rect(Rect2(c + Vector2(-10, -1), Vector2(20, 2)), Color(0.4, 0.4, 0.55))
	draw_arc(c, 9.0, PI, TAU, 18, Color(0.6, 0.85, 1.0, 0.9), 1.1)
	draw_colored_polygon(_half_disc(c, 9.0), Color(0.35, 0.65, 1.0, 0.22))
	for k in 3:
		var lit := 1.0 if reduced else 0.6 + 0.4 * sin(t * 2.0 + float(i * 3 + k))
		draw_rect(Rect2(c + Vector2(-5.0 + float(k) * 4.0, -4.0 - float(k % 2) * 2.0), Vector2(2, 3)), Color(1.0, 0.85, 0.4, lit))


## Half of a tilted ellipse round the planet: the back (top) half or the front.
func _ring(c: Vector2, back: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 17:
		var a := (PI if back else 0.0) + PI * float(k) / 16.0
		var e := Vector2(cos(a) * 36.0, sin(a) * 8.0)
		pts.append(c + e.rotated(-0.3))
	return pts


func _half_disc(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

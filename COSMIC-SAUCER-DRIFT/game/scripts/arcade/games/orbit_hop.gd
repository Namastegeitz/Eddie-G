extends ArcadeGame
## Orbit Hop (road-and-river crossing style). Guide Bleep-0, a little hopping
## robot, across six lanes of space traffic, then over a meteor stream by
## riding drifting comets and rocks, into the five docking bays at the top
## before the clock runs out. The robot, craft, stream and bays are this
## game's own.

const VW := 240.0
const VH := 320.0
const CELL := 16.0                    # one sideways hop
const ROW_H := 18.0                   # one row
const TOP := 28.0                     # y of row 0's top edge
const ROWS := 15
const BAY_ROW := 0
const MEDIAN := 7
const START := 14
const HOP_T := 0.15                   # nine steps
const REPEAT_DELAY := 0.24
const REPEAT_T := 0.17
const LIFE_SECS := 30.0
const PERIOD_PAD := 80.0               # objects leave the screen fully before they wrap
const BAYS := [24.0, 72.0, 120.0, 168.0, 216.0]
const BAY_HALF := 10.0
const EXTRA_AT := 20000

# Lanes: row, kind, direction, speed, length, starting x of each object, phasing.
const LANES := [
	[1, "rock", -1.0, 34.0, 42.0, [0.0, 110.0, 220.0], true],
	[2, "comet", 1.0, 40.0, 56.0, [0.0, 105.0, 210.0], false],
	[3, "rock", -1.0, 26.0, 28.0, [10.0, 90.0, 170.0, 250.0], false],
	[4, "comet", 1.0, 30.0, 80.0, [0.0, 160.0], false],
	[5, "rock", -1.0, 30.0, 42.0, [20.0, 130.0, 240.0], true],
	[6, "comet", 1.0, 22.0, 48.0, [0.0, 107.0, 214.0], false],
	[8, "patrol", 1.0, 45.0, 16.0, [0.0, 160.0], false],
	[9, "freighter", -1.0, 28.0, 40.0, [30.0, 190.0], false],
	[10, "racer", 1.0, 72.0, 14.0, [0.0], false],
	[11, "drone", -1.0, 20.0, 16.0, [0.0, 22.0, 120.0, 142.0, 240.0], false],
	[12, "shuttle", 1.0, 32.0, 16.0, [0.0, 107.0, 214.0], false],
	[13, "pod", -1.0, 24.0, 18.0, [40.0, 140.0, 240.0], false],
]

var lanes: Array = []                 # {row, kind, dir, speed, len, xs, phase}
var clock := 0.0
var row := START
var bx := VW * 0.5                    # Bleep-0's centre x
var hop_t := 0.0                      # > 0 while in the air
var hop_from := Vector2.ZERO
var hop_to := Vector2.ZERO
var hop_dir := Vector2i(0, -1)
var held_t := 0.0
var best_row := START
var life_t := LIFE_SECS
var dead_t := 0.0
var dead_why := ""
var alive := true
var filled := [false, false, false, false, false]
var bug_bay := -1                     # a glimmer bug sits in this bay (bonus)
var bug_t := 8.0
var snap_bay := -1                    # a snapper waits in this bay (danger)
var snap_t := 10.0
var clear_t := 0.0
var next_extra := EXTRA_AT
var docked := 0
var parts: Array = []


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "ORBIT %d" % level, "DOCKED %d" % docked]


func over_line() -> String:
	return "%d robots docked  ·  orbit %d" % [docked, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 3
	next_extra = EXTRA_AT
	docked = 0
	_new_orbit()


func _new_orbit() -> void:
	lanes.clear()
	var k := 1.0 + 0.12 * float(mini(level - 1, 8))
	for l: Array in LANES:
		lanes.append({"row": int(l[0]), "kind": String(l[1]), "dir": float(l[2]), "speed": float(l[3]) * k,
			"len": float(l[4]), "xs": l[5], "phase": bool(l[6]) and level >= 1})
	filled = [false, false, false, false, false]
	bug_bay = -1
	snap_bay = -1
	bug_t = 8.0
	snap_t = 12.0
	clear_t = 0.0
	_new_robot()


func _new_robot() -> void:
	row = START
	bx = VW * 0.5
	hop_t = 0.0
	best_row = START
	life_t = LIFE_SECS
	alive = true
	held_t = 0.0


func row_y(r: int) -> float:
	return TOP + (float(r) + 0.5) * ROW_H


func lane_for(r: int) -> Dictionary:
	for l in lanes:
		if int(l.row) == r:
			return l
	return {}


func is_stream(r: int) -> bool:
	return r >= 1 and r <= 6


## Left edges of a lane's objects at time tt.
func lane_lefts(l: Dictionary, tt: float) -> Array:
	var out: Array = []
	var period := VW + PERIOD_PAD
	for x0 in l.xs:
		out.append(fposmod(float(x0) + float(l.dir) * float(l.speed) * tt, period) - PERIOD_PAD * 0.5)
	return out


## Phasing rocks sink out of reach for a moment every six seconds.
func phased(l: Dictionary, idx: int, tt: float) -> bool:
	if not bool(l.phase) or idx % 2 == 1:
		return false
	return fposmod(tt + float(idx) * 1.7, 6.0) > 4.8


func phase_warn(l: Dictionary, idx: int, tt: float) -> bool:
	if not bool(l.phase) or idx % 2 == 1:
		return false
	var f := fposmod(tt + float(idx) * 1.7, 6.0)
	return f > 4.0 and f <= 4.8


## What Bleep-0 would stand on at (r, x) at time tt: "safe", "ride" (with the
## speed), "hit", "stream" (fell in), or a bay result.
func ground(r: int, x: float, tt: float, careful := false) -> Dictionary:
	if r == START or r == MEDIAN:
		return {"what": "safe", "v": 0.0}
	if r == BAY_ROW:
		for i in BAYS.size():
			if absf(x - float(BAYS[i])) <= BAY_HALF - 3.0:
				if bool(filled[i]):
					return {"what": "wall"}
				if snap_bay == i:
					return {"what": "snapper"}
				return {"what": "bay", "bay": i}
		return {"what": "wall"}
	var l := lane_for(r)
	if l.is_empty():
		return {"what": "safe", "v": 0.0}
	var lefts := lane_lefts(l, tt)
	var ln := float(l.len)
	if is_stream(r):
		for i in lefts.size():
			var x0: float = lefts[i]
			if x >= x0 + 2.0 and x <= x0 + ln - 2.0 and not phased(l, i, tt):
				# The bot keeps off rocks that are about to sink.
				if careful and (phased(l, i, tt + 0.5) or phased(l, i, tt + 1.0)):
					continue
				return {"what": "ride", "v": float(l.dir) * float(l.speed)}
		return {"what": "stream"}
	for x0: float in lefts:
		if x + 5.0 > x0 + 1.0 and x - 5.0 < x0 + ln - 1.0:
			return {"what": "hit"}
	return {"what": "safe", "v": 0.0}


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	clock += dt
	_tick_bays(dt)
	if not alive:
		dead_t -= dt
		if dead_t <= 0.0:
			if lives <= 0:
				game_over()
				return
			_new_robot()
		return
	if clear_t > 0.0:
		clear_t -= dt
		if clear_t <= 0.0:
			level += 1
			_new_orbit()
			popup("ORBIT %d" % level, Vector2(VW * 0.5, 150), CYAN, 1.5)
		return
	life_t -= dt
	if life_t <= 0.0:
		_die("time")
		return
	if hop_t > 0.0:
		hop_t -= dt
		if hop_t <= 0.0001:
			hop_t = 0.0
			_land()
		return
	# Hops: a fresh press, or holding a direction.
	var d := inp.turn
	if d == Vector2i.ZERO and inp.dir4 != Vector2i.ZERO:
		held_t += dt
		if held_t >= REPEAT_DELAY:
			held_t -= REPEAT_T
			d = inp.dir4
	elif inp.dir4 == Vector2i.ZERO:
		held_t = 0.0
	if d == Vector2i.ZERO and (inp.tap or inp.pointer_just):
		d = Vector2i(0, -1)      # a tap hops forward
	if d != Vector2i.ZERO:
		hop(d)
		if hop_t > 0.0:
			return
	# Riding the stream.
	if is_stream(row):
		var g := ground(row, bx, clock)
		if String(g.what) != "ride":
			_die("stream")
			return
		bx += float(g.v) * dt
		if bx < 4.0 or bx > VW - 4.0:
			_die("away")
			return
	elif row != START and row != MEDIAN:
		if String(ground(row, bx, clock).what) == "hit":
			_die("hit")
			return


func hop(d: Vector2i) -> void:
	var nr := clampi(row + d.y, 0, START)
	var nx := clampf(bx + float(d.x) * CELL, 8.0, VW - 8.0)
	if nr == row and is_equal_approx(nx, bx):
		return
	hop_from = Vector2(bx, row_y(row))
	hop_to = Vector2(nx, row_y(nr))
	hop_dir = d
	row = nr
	bx = nx
	hop_t = HOP_T
	if d.y != 0:
		held_t = 0.0
	sfx("jump", 1.3, -10.0)


func _land() -> void:
	var g := ground(row, bx, clock)
	match String(g.what):
		"hit":
			_die("hit")
			return
		"stream":
			_die("stream")
			return
		"wall":
			_die("wall")
			return
		"snapper":
			_die("snapper")
			return
		"bay":
			_dock(int(g.bay))
			return
	if row < best_row:
		best_row = row
		add_score(10)
	sfx("step", 1.4, -14.0)


func _dock(i: int) -> void:
	filled[i] = true
	docked += 1
	var pts := 50 + int(life_t) * 10
	if bug_bay == i:
		pts += 200
		bug_bay = -1
		popup("GLIMMER BUG +200", Vector2(float(BAYS[i]), row_y(0) + 18.0), GOLD, 1.3)
	add_score(pts, Vector2(float(BAYS[i]), row_y(0) + 8.0), GREEN)
	_burst(Vector2(float(BAYS[i]), row_y(0)), GREEN, 16)
	sfx("bonus")
	var all := true
	for f in filled:
		all = all and bool(f)
	if all:
		add_score(1000, Vector2(VW * 0.5, 120), GOLD)
		popup("ALL DOCKED!", Vector2(VW * 0.5, 140), GOLD, 2.0)
		sfx("win")
		clear_t = 2.2
	_new_robot()
	_check_extra()


func _check_extra() -> void:
	if score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA ROBOT!", Vector2(VW * 0.5, 160), GREEN, 1.5)


func _die(why: String) -> void:
	alive = false
	dead_why = why
	lives -= 1
	dead_t = 1.4
	hop_t = 0.0
	var at := Vector2(bx, row_y(row))
	_burst(at, CYAN if why in ["stream", "away"] else Color(1.0, 0.75, 0.4), 20)
	sfx("drain" if why in ["stream", "away"] else "die")
	if why == "time":
		popup("OUT OF TIME", Vector2(VW * 0.5, 150), RED, 1.3)
	if not reduced and why != "stream":
		shake(2.0, 0.3)


## Glimmer bugs (a bonus) and snappers (a danger) visit empty bays.
func _tick_bays(dt: float) -> void:
	bug_t -= dt
	if bug_t <= 0.0:
		if bug_bay >= 0:
			bug_bay = -1
			bug_t = rng.randf_range(6.0, 10.0)
		else:
			bug_bay = _empty_bay()
			bug_t = 5.0
	if level < 2:
		return
	snap_t -= dt
	if snap_t <= 0.0:
		if snap_bay >= 0:
			snap_bay = -1
			snap_t = rng.randf_range(7.0, 11.0)
		else:
			snap_bay = _empty_bay()
			# Never right in front of Bleep-0 as it hops in (that would be unfair).
			if snap_bay == bug_bay or (snap_bay >= 0 and row <= 1 and absf(bx - float(BAYS[snap_bay])) < 24.0):
				snap_bay = -1
			snap_t = 4.0


func _empty_bay() -> int:
	var free: Array = []
	for i in 5:
		if not bool(filled[i]):
			free.append(i)
	return -1 if free.is_empty() else int(free[rng.randi() % free.size()])


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 160:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(15.0, 60.0), "t": rng.randf_range(0.3, 0.6), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.92
		i -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Looks three hops ahead (up, left, right, down or wait), keeps only plans
## that stay safe, and picks the one that gets furthest up, lined up with an
## empty bay.
func bot(inp: ArcadeInput) -> void:
	if not alive or hop_t > 0.0 or clear_t > 0.0:
		return
	var target_x := _bay_target()
	var best := -INF
	var best_a := Vector2i.ZERO
	for a: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i.ZERO, Vector2i(0, 1)]:
		var v := _plan_value(row, bx, clock + STEP, a, 3, target_x)
		if a == Vector2i.ZERO:
			v -= 0.05
		if v > best:
			best = v
			best_a = a
	if best_a != Vector2i.ZERO:
		inp.turn = best_a


func _bay_target() -> float:
	var best := VW * 0.5
	var bd := INF
	for i in 5:
		if bool(filled[i]) or snap_bay == i:
			continue
		var d := absf(float(BAYS[i]) - bx) - (40.0 if bug_bay == i else 0.0)
		if d < bd:
			bd = d
			best = float(BAYS[i])
	return best


## Seconds (up to horizon) that Bleep-0 lasts at (r, x) from time tt if it stays put.
func _survive(r: int, x: float, tt: float, horizon: float) -> float:
	var cx := x
	var tm := 0.0
	while tm < horizon:
		tm += 0.1
		var g := ground(r, cx, tt + tm, true)
		match String(g.what):
			"ride":
				cx += float(g.v) * 0.1
				if cx < 6.0 or cx > VW - 6.0:
					return tm
			"safe":
				pass
			_:
				return tm
	return horizon


## How good it is to take action a from (r, x) at time tt, looking depth deep.
func _plan_value(r: int, x: float, tt: float, a: Vector2i, depth: int, tx: float) -> float:
	var nr := r
	var nx := x
	var t1 := tt
	if a == Vector2i.ZERO:
		# Wait a moment where we are (riding if on the stream), checking as we go.
		for k in 3:
			t1 += 0.06
			var g := ground(r, nx, t1, true)
			if String(g.what) == "ride":
				nx += float(g.v) * 0.06
				if nx < 6.0 or nx > VW - 6.0:
					return -1000.0
			elif String(g.what) != "safe":
				return -1000.0
	else:
		nr = clampi(r + a.y, 0, START)
		nx = clampf(x + float(a.x) * CELL, 8.0, VW - 8.0)
		if nr == r and is_equal_approx(nx, x):
			return -1000.0
		t1 += HOP_T
		var g := ground(nr, nx, t1, true)
		match String(g.what):
			"hit", "stream", "wall", "snapper":
				return -1000.0
			"bay":
				return 100.0
		# And it must stay safe for a moment after landing.
		var g2 := ground(nr, nx + float(g.get("v", 0.0)) * 0.1, t1 + 0.1, true)
		if String(g2.what) in ["hit", "stream"]:
			return -1000.0
	var value := float(START - nr) * 2.0
	if nr <= MEDIAN:
		# Line up with the bay; a row flowing the wrong way makes that dearer.
		var dx := tx - nx
		var w := 0.02
		if is_stream(nr):
			var l := lane_for(nr)
			w = 0.015 if signf(float(l.dir)) == signf(dx) else 0.12
			# Riding towards an edge: the sooner it comes, the worse.
			var to_edge := (nx - 6.0) if float(l.dir) < 0.0 else (VW - 6.0 - nx)
			var secs := to_edge / float(l.speed)
			if secs < 2.5:
				value -= (2.5 - secs) * 4.0
		value -= absf(dx) * w
	if depth <= 1:
		# How long would we last just staying here? Sinking rocks and the edge count.
		var live := _survive(nr, nx, t1, 1.4)
		if live < 1.4:
			value -= (1.4 - live) * 12.0
		return value
	var best := -1000.0
	for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i.ZERO]:
		best = maxf(best, _plan_value(nr, nx, t1, b, depth - 1, tx))
	return maxf(value, best) if best > -1000.0 else value - 50.0


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	# The station wall with its docking bays.
	draw_rect(Rect2(0, TOP - 6.0, VW, ROW_H + 6.0), Color(0.12, 0.14, 0.28))
	for i in 5:
		var cx := float(BAYS[i])
		var r := Rect2(cx - BAY_HALF, TOP + 1.0, BAY_HALF * 2.0, ROW_H - 2.0)
		draw_rect(r, Color(0.02, 0.03, 0.08))
		draw_rect(r, Color(CYAN, 0.7), false, 0.8)
		if bool(filled[i]):
			_draw_bleep(Vector2(cx, row_y(0)), 0.85, Vector2i(0, 1))
		elif bug_bay == i:
			_draw_bug(Vector2(cx, row_y(0)))
		elif snap_bay == i:
			_draw_snapper(Vector2(cx, row_y(0)))
	for k in 6:
		var x := 48.0 * float(k)
		draw_line(Vector2(x, TOP - 6.0), Vector2(x, TOP + ROW_H), Color(0.4, 0.45, 0.7, 0.6), 1.0)
	# The meteor stream.
	var s_top := TOP + ROW_H
	draw_rect(Rect2(0, s_top, VW, ROW_H * 6.0), Color(0.03, 0.06, 0.2))
	var flow := 0.0 if reduced else clock
	for k in 26:
		var y := s_top + fposmod(float(k) * 37.0, ROW_H * 6.0)
		var x := fposmod(float(k) * 53.0 + flow * (18.0 + float(k % 5) * 6.0) * (1.0 if k % 2 == 0 else -1.0), VW + 20.0) - 10.0
		draw_line(Vector2(x, y), Vector2(x + 6.0, y), Color(0.4, 0.6, 1.0, 0.25), 0.8)
	# The ledge and the start pad.
	draw_rect(Rect2(0, row_y(MEDIAN) - ROW_H * 0.5, VW, ROW_H), Color(0.2, 0.15, 0.25))
	for k in 12:
		draw_circle(Vector2(10.0 + 20.0 * float(k), row_y(MEDIAN) + (2.0 if k % 2 == 0 else -2.0)), 2.0, Color(0.35, 0.28, 0.4))
	draw_rect(Rect2(0, row_y(START) - ROW_H * 0.5, VW, ROW_H), Color(0.12, 0.2, 0.25))
	# Traffic lanes.
	draw_rect(Rect2(0, row_y(8) - ROW_H * 0.5, VW, ROW_H * 6.0), Color(0.04, 0.04, 0.07))
	for r in range(8, 14):
		var y := row_y(r) + ROW_H * 0.5
		var x := 0.0
		while x < VW:
			draw_line(Vector2(x, y), Vector2(x + 6.0, y), Color(0.9, 0.8, 0.3, 0.25), 0.7)
			x += 14.0
	for l in lanes:
		var lefts := lane_lefts(l, clock)
		for i in lefts.size():
			_draw_thing(l, i, float(lefts[i]))
	if alive:
		var p := Vector2(bx, row_y(row))
		var lift := 0.0
		if hop_t > 0.0:
			var f := 1.0 - hop_t / HOP_T
			p = hop_from.lerp(hop_to, f)
			lift = sin(f * PI) * 4.0
		_draw_bleep(p + Vector2(0, -lift), 1.0, hop_dir)
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) / 0.3, 0.0, 1.0)))
	# HUD and the clock.
	draw_rect(Rect2(0, 0, VW, 20.0), Color(0.0, 0.0, 0.03, 0.85))
	text(UiKit.num(score), Vector2(5, 9), 10, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 9), 8, GOLD, 0.5)
	for k in mini(lives - 1, 5):
		_draw_bleep(Vector2(VW - 10.0 - 11.0 * float(k), 10.0), 0.6, Vector2i(0, -1))
	var by := row_y(START) + ROW_H * 0.5 + 6.0
	var f := clampf(life_t / LIFE_SECS, 0.0, 1.0)
	draw_rect(Rect2(40.0, by, VW - 80.0, 5.0), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(40.0, by, (VW - 80.0) * f, 5.0), GREEN if f > 0.3 else RED)
	text("TIME", Vector2(20.0, by + 3.0), 7, WHITE, 0.5, false)
	text("ORBIT %d" % level, Vector2(VW - 20.0, by + 3.0), 7, VIOLET, 0.5, false)


func _draw_thing(l: Dictionary, i: int, x0: float) -> void:
	var r := int(l.row)
	var y := row_y(r)
	var ln := float(l.len)
	var dir := float(l.dir)
	var kind := String(l.kind)
	if x0 > VW + 2.0 or x0 + ln < -2.0:
		return
	match kind:
		"comet":
			# An icy head with a glowing tail behind it.
			var head := Vector2(x0 + ln - 8.0 if dir > 0.0 else x0 + 8.0, y)
			var tail_end := Vector2(x0 if dir > 0.0 else x0 + ln, y)
			draw_colored_polygon(PackedVector2Array([head + Vector2(0, -6), tail_end + Vector2(0, -2), tail_end + Vector2(0, 2), head + Vector2(0, 6)]), Color(0.5, 0.8, 1.0, 0.45))
			draw_rect(Rect2(x0 + 2.0, y - 5.0, ln - 4.0, 10.0), Color(0.75, 0.9, 1.0, 0.18))
			draw_circle(head, 7.0, Color(0.7, 0.9, 1.0, 0.3))
			draw_circle(head, 5.5, Color(0.85, 0.95, 1.0))
			draw_circle(head + Vector2(-1.5, -1.5), 2.0, WHITE)
		"rock":
			var n := int(ln / 14.0)
			var ph := phased(l, i, clock)
			var warn := phase_warn(l, i, clock)
			if ph:
				for k in n:
					draw_arc(Vector2(x0 + 7.0 + 14.0 * float(k), y), 5.0, 0.0, TAU, 12, Color(0.5, 0.7, 1.0, 0.25), 0.8)
				return
			var a := 0.55 if warn and int(clock * 10.0) % 2 == 0 else 1.0
			for k in n:
				var c := Vector2(x0 + 7.0 + 14.0 * float(k), y)
				var pts := PackedVector2Array([c + Vector2(-6, -2), c + Vector2(-3, -6), c + Vector2(3, -6), c + Vector2(6, -1), c + Vector2(4, 5), c + Vector2(-4, 6)])
				draw_colored_polygon(pts, Color(0.45, 0.38, 0.32, a))
				pts.append(pts[0])
				draw_polyline(pts, Color(GOLD if bool(l.phase) else Color(0.8, 0.7, 0.6), 0.8 * a), 0.8)
				draw_circle(c + Vector2(-1.5, -1.0), 1.5, Color(0.3, 0.25, 0.2, a))
		"freighter":
			draw_rect(Rect2(x0, y - 5.5, ln, 11.0), Color(0.35, 0.3, 0.45))
			for k in int(ln / 10.0):
				draw_rect(Rect2(x0 + 2.0 + 10.0 * float(k), y - 4.0, 8.0, 8.0), Color(0.55, 0.45, 0.3))
			var nose := x0 if dir < 0.0 else x0 + ln
			draw_circle(Vector2(nose, y), 3.0, GOLD)
			draw_rect(Rect2(x0, y - 5.5, ln, 11.0), Color(VIOLET, 0.8), false, 0.8)
		"racer":
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + (ln if dir > 0.0 else 0.0), y), Vector2(x0 + (0.0 if dir > 0.0 else ln), y - 4.5), Vector2(x0 + (0.0 if dir > 0.0 else ln), y + 4.5)]), RED)
			draw_line(Vector2(x0 + (0.0 if dir > 0.0 else ln), y), Vector2(x0 + (0.0 if dir > 0.0 else ln) - dir * 10.0, y), Color(1.0, 0.5, 0.3, 0.6), 2.0)
		_:
			var c: Color = {"patrol": CYAN, "drone": GREEN, "shuttle": PINK, "pod": GOLD}.get(kind, WHITE)
			draw_rect(Rect2(x0 + 1.0, y - 5.0, ln - 2.0, 10.0), c.darkened(0.5))
			draw_rect(Rect2(x0 + 1.0, y - 5.0, ln - 2.0, 10.0), c, false, 0.9)
			var front := x0 + ln - 4.0 if dir > 0.0 else x0 + 4.0
			draw_circle(Vector2(front, y), 2.0, Color(0.8, 0.95, 1.0))
			draw_line(Vector2(x0 + 3.0, y + 5.5), Vector2(x0 + ln - 3.0, y + 5.5), Color(c, 0.5), 1.0)


## Bleep-0: a round little robot with an antenna and springy feet.
func _draw_bleep(p: Vector2, k: float, facing: Vector2i) -> void:
	draw_circle(p, 6.5 * k, Color(CYAN, 0.12))
	draw_line(p + Vector2(-3, 3) * k, p + Vector2(-4, 6) * k, Color(0.7, 0.75, 0.85), 1.2 * k)
	draw_line(p + Vector2(3, 3) * k, p + Vector2(4, 6) * k, Color(0.7, 0.75, 0.85), 1.2 * k)
	draw_circle(p, 4.6 * k, Color(0.88, 0.92, 1.0))
	draw_line(p + Vector2(0, -4.5) * k, p + Vector2(1.5, -8) * k, Color(0.7, 0.75, 0.85), 0.8 * k)
	draw_circle(p + Vector2(1.5, -8) * k, 1.1 * k, RED)
	var e := Vector2(float(facing.x), float(facing.y)) * 1.5 * k
	draw_circle(p + Vector2(0, -0.5) * k + e, 2.0 * k, Color(0.1, 0.5, 0.9))
	draw_circle(p + Vector2(0.5, -1.0) * k + e, 0.7 * k, WHITE)


func _draw_bug(p: Vector2) -> void:
	var f := 1.0 if reduced else 0.7 + 0.3 * sin(clock * 10.0)
	draw_circle(p, 6.0, Color(GOLD, 0.25 * f))
	draw_circle(p, 2.5, GOLD)
	draw_line(p + Vector2(-5, -2), p + Vector2(-1, 0), Color(1, 1, 1, 0.7), 1.0)
	draw_line(p + Vector2(5, -2), p + Vector2(1, 0), Color(1, 1, 1, 0.7), 1.0)


func _draw_snapper(p: Vector2) -> void:
	var open := 0.0 if reduced else absf(sin(clock * 5.0)) * 2.5
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -1 - open), p + Vector2(7, -1 - open), p + Vector2(0, -6)]), RED)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 1 + open), p + Vector2(7, 1 + open), p + Vector2(0, 6)]), RED.darkened(0.2))
	for k in 4:
		var x := -5.0 + 3.3 * float(k)
		draw_line(p + Vector2(x, -1 - open), p + Vector2(x + 1.0, 1 - open), WHITE, 0.6)

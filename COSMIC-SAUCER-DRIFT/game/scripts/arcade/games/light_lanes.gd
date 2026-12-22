extends ArcadeGame
## Light Lanes (light cycles style). Your cycle leaves a solid wall of light
## behind it, and so do the rival riders. Turn to box them in and be the last
## rider left to clear the round. The riders, arenas and look are this game's own.

const VW := 320.0
const VH := 240.0
const CELL := 4.0
const COLS := 80
const ROWS := 56
const TOP := 16.0
const WALL := 255
const BOOST_K := 1.65
const BOOST_SECS := 1.6                # a full boost bar lasts this long
const RECHARGE_SECS := 6.0             # and refills in this long
const EXTRA_AT := 15000
const RIVAL_PTS := 500
const CUT_PTS := 750

## Start cell and heading for you (0) and up to three rivals.
const STARTS := [
	[Vector2i(36, 50), Vector2i(0, -1)],
	[Vector2i(44, 5), Vector2i(0, 1)],
	[Vector2i(6, 26), Vector2i(1, 0)],
	[Vector2i(73, 30), Vector2i(-1, 0)],
]
const RIVALS := [
	{"name": "EMBER", "kind": "hunter", "color": Color(1.0, 0.5, 0.2)},
	{"name": "MOTH", "kind": "hugger", "color": Color(0.8, 0.45, 1.0)},
	{"name": "JADE", "kind": "wander", "color": Color(0.45, 1.0, 0.5)},
]
const ARENAS := [
	{"name": "OPEN GRID", "blocks": []},
	{"name": "FOUR PYLONS", "blocks": [Rect2i(18, 12, 5, 5), Rect2i(57, 12, 5, 5), Rect2i(18, 39, 5, 5), Rect2i(57, 39, 5, 5)]},
	{"name": "SPLIT GATE", "blocks": [Rect2i(39, 8, 2, 14), Rect2i(39, 34, 2, 14)]},
	{"name": "THE RING", "blocks": [Rect2i(22, 16, 12, 1), Rect2i(46, 16, 12, 1), Rect2i(22, 39, 12, 1), Rect2i(46, 39, 12, 1),
		Rect2i(22, 16, 1, 8), Rect2i(22, 32, 1, 8), Rect2i(57, 16, 1, 8), Rect2i(57, 32, 1, 8)]},
]

var riders: Array = []                 # {id, name, kind, color, skill, c, d, alive, acc, pts, q, fade, gone, boost, boosting}
var grid := PackedByteArray()          # 0 empty, WALL a block, else rider id + 1
var arena := 0
var state := "ready"                   # ready / play / crash / clear
var state_t := 0.0
var speed := 15.0                      # cells a second
var next_extra := EXTRA_AT
var rivals_out := 0
var rounds_won := 0
var parts: Array = []
var _mark := PackedInt32Array()
var _queue := PackedInt32Array()
var _stamp := 0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.01, 0.01, 0.04)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "ROUND %d" % level, "RIVALS OUT %d" % rivals_out]


func over_line() -> String:
	return "%d rounds won  ·  %d rivals out" % [rounds_won, rivals_out]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	rivals_out = 0
	rounds_won = 0
	_mark.resize(COLS * ROWS)
	_mark.fill(0)
	_queue.resize(COLS * ROWS)
	_start_round()


func _start_round() -> void:
	arena = (level - 1) % ARENAS.size()
	speed = 15.0 + 1.2 * float(mini(level - 1, 8))
	grid = PackedByteArray()
	grid.resize(COLS * ROWS)
	grid.fill(0)
	for b: Rect2i in ARENAS[arena].blocks:
		for y in range(b.position.y, b.end.y):
			for x in range(b.position.x, b.end.x):
				grid[y * COLS + x] = WALL
	riders.clear()
	var n := mini(level, 3)
	for i in n + 1:
		var s: Array = STARTS[i]
		var r := {"id": i, "c": s[0], "d": s[1], "alive": true, "acc": 0.0, "pts": [s[0]], "q": [],
			"fade": 1.0, "gone": false, "boost": 1.0, "boosting": false}
		if i == 0:
			r.name = "YOU"
			r.kind = "you"
			r.color = CYAN
			r.skill = 1.0
		else:
			var rv: Dictionary = RIVALS[i - 1]
			r.name = rv.name
			r.kind = rv.kind
			r.color = rv.color
			r.skill = clampf(0.3 + 0.12 * float(level - 1) - 0.05 * float(i - 1), 0.25, 0.92)
		grid[_idx(s[0])] = i + 1
		riders.append(r)
	parts.clear()
	state = "ready"
	state_t = 1.8
	sfx("level")


func _idx(c: Vector2i) -> int:
	return c.y * COLS + c.x


func _center(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * CELL, TOP + (float(c.y) + 0.5) * CELL)


func blocked(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS or grid[c.y * COLS + c.x] != 0


func rivals_left() -> int:
	var n := 0
	for r in riders:
		if int(r.id) > 0 and bool(r.alive):
			n += 1
	return n


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	for r in riders:
		if not bool(r.alive) and not bool(r.gone):
			r.fade = float(r.fade) - dt * 1.25
			if float(r.fade) <= 0.0:
				_clear_trail(r)
	match state:
		"ready":
			state_t -= dt
			_controls(inp, dt)
			if state_t <= 0.0:
				state = "play"
				sfx("launch", 1.2, -6.0)
		"play":
			_controls(inp, dt)
			_ride(dt)
		"crash":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_start_round()
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_start_round()


func _controls(inp: ArcadeInput, dt: float) -> void:
	var p: Dictionary = riders[0]
	if not bool(p.alive):
		return
	if inp.turn != Vector2i.ZERO:
		queue_turn(p, inp.turn)
	elif inp.dir4 != Vector2i.ZERO and (p.q as Array).is_empty():
		queue_turn(p, inp.dir4)
	# Boost: hold for speed; it drains, then refills when you let go.
	var want := inp.a and state == "play"
	if bool(p.boosting):
		p.boost = float(p.boost) - dt / BOOST_SECS
		if float(p.boost) <= 0.0 or not want:
			p.boost = maxf(float(p.boost), 0.0)
			p.boosting = false
	else:
		if want and float(p.boost) >= 0.15 and inp.a_just:
			p.boosting = true
			sfx("thrust", 1.4, -6.0)
		else:
			p.boost = minf(1.0, float(p.boost) + dt / RECHARGE_SECS)


## Turns wait for the next space, two at most (so a quick U-turn works).
func queue_turn(r: Dictionary, d: Vector2i) -> void:
	var q: Array = r.q
	var last: Vector2i = q.back() if not q.is_empty() else r.d
	if d == last or d == -last or q.size() >= 2:
		return
	q.append(d)


func _ride(dt: float) -> void:
	for r in riders:
		if not bool(r.alive):
			continue
		r.acc = float(r.acc) + dt * speed * (BOOST_K if bool(r.boosting) else 1.0)
		while float(r.acc) >= 1.0 and bool(r.alive) and state == "play":
			r.acc = float(r.acc) - 1.0
			_advance(r)
		if state != "play":
			return


func _advance(r: Dictionary) -> void:
	if int(r.id) == 0:
		var q: Array = r.q
		if not q.is_empty():
			_turn(r, q.pop_front())
	else:
		_turn(r, choose(r))
	var nc: Vector2i = Vector2i(r.c) + Vector2i(r.d)
	if blocked(nc):
		_crash(r, nc)
		return
	grid[_idx(nc)] = int(r.id) + 1
	r.c = nc
	if int(r.id) == 0:
		score += 1
		_check_extra()


func _turn(r: Dictionary, d: Vector2i) -> void:
	if d == Vector2i(r.d) or d == -Vector2i(r.d):
		return
	(r.pts as Array).append(r.c)
	r.d = d
	if int(r.id) == 0:
		sfx("move", 1.7, -16.0)


func _crash(r: Dictionary, nc: Vector2i) -> void:
	r.alive = false
	r.fade = 1.0
	r.boosting = false
	var hit := 0
	if nc.x >= 0 and nc.y >= 0 and nc.x < COLS and nc.y < ROWS:
		hit = grid[_idx(nc)]
	var at := _center(r.c) + Vector2(Vector2i(r.d)) * CELL * 0.5
	_burst(at, r.color, 26)
	if int(r.id) == 0:
		lives -= 1
		state = "crash"
		state_t = 2.0
		sfx("die")
		flash(Color(r.color), 0.2)
		if not reduced:
			shake(3.0, 0.4)
		popup("CRASHED", Vector2(VW * 0.5, VH * 0.5), RED, 1.6)
		return
	sfx("boom", 1.0, -4.0)
	var p: Dictionary = riders[0]
	if not bool(p.alive):
		return
	rivals_out += 1
	add_score(CUT_PTS if hit == 1 else RIVAL_PTS, at + Vector2(0, -6), r.color)
	if hit == 1:
		popup("CUT OFF!", at + Vector2(0, -16), GOLD, 1.0)
	if rivals_left() == 0:
		var bonus := 1000 + 250 * (level - 1)
		add_score(bonus)
		rounds_won += 1
		popup("ROUND CLEAR  +%s" % UiKit.num(bonus), Vector2(VW * 0.5, VH * 0.45), GOLD, 2.2)
		state = "clear"
		state_t = 2.4
		sfx("win")
	_check_extra()


## A rider that's out fades, then its wall goes (opening the space again).
func _clear_trail(r: Dictionary) -> void:
	var v := int(r.id) + 1
	for k in grid.size():
		if grid[k] == v:
			grid[k] = 0
	r.gone = true
	r.fade = 0.0


func _check_extra() -> void:
	if score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA CYCLE!", Vector2(VW * 0.5, VH * 0.62), GREEN, 1.5)


# ---------------------------------------------------------------- riders' minds (rivals, attract mode, tests)
## The heading a rider would take from here: it keeps going unless the way
## ahead closes in (or its habit says look again), then it weighs the room
## each way, its own habit and the other riders' next moves. Skill sets how
## far it looks and how much room it measures.
func choose(r: Dictionary) -> Vector2i:
	var c: Vector2i = r.c
	var d: Vector2i = r.d
	var skill: float = r.skill
	var kind := String(r.kind)
	var look := 2 + int(skill * 7.0)
	var rethink := _run(c, d, look + 1) <= look
	if not rethink:
		match kind:
			"wander":
				rethink = rng.randf() < 0.05
			"hunter":
				rethink = rng.randf() < 0.08 + 0.2 * skill
			"you":
				rethink = true          # full skill: weighs every space
			"hugger":
				rethink = rng.randf() < 0.04
	if not rethink:
		return d
	var cap := 600 if kind == "you" else 40 + int(skill * 260.0)
	var aim := _aim_for(r)
	var best := -INF
	var best_d := d
	for nd: Vector2i in [d, Vector2i(d.y, -d.x), Vector2i(-d.y, d.x)]:
		var nc := c + nd
		if blocked(nc):
			continue
		var room := space(nc, cap)
		var v := float(room) + float(_run(c, nd, 16)) * 0.4
		if nd == d:
			v += 1.5
		if room >= cap:
			# Plenty of room: ride the way this rider likes to.
			match kind:
				"hunter", "you":
					if aim.x >= 0:
						v -= Vector2(nc).distance_to(Vector2(aim)) * 3.0
				"hugger":
					v += float(_walls_near(nc)) * 3.0
		elif kind == "you":
			# Sealed in: hug the walls to fill the space rather than split it.
			v += float(_walls_near(nc)) * 2.0
		if _near_head(nc, int(r.id)):
			v -= 25.0 * skill + 5.0
		v += rng.randf() * (1.0 - skill) * 30.0
		if v > best:
			best = v
			best_d = nd
	return best_d


## Where a chaser heads: a few spaces in front of its quarry.
func _aim_for(r: Dictionary) -> Vector2i:
	var target: Dictionary = {}
	if int(r.id) == 0:
		var bd := INF
		for o in riders:
			if int(o.id) > 0 and bool(o.alive):
				var dd := Vector2(Vector2i(o.c)).distance_to(Vector2(Vector2i(r.c)))
				if dd < bd:
					bd = dd
					target = o
	elif bool(riders[0].alive):
		target = riders[0]
	if target.is_empty():
		return Vector2i(-1, -1)
	var a: Vector2i = Vector2i(target.c) + Vector2i(target.d) * 6
	return Vector2i(clampi(a.x, 0, COLS - 1), clampi(a.y, 0, ROWS - 1))


func _near_head(nc: Vector2i, own: int) -> bool:
	for o in riders:
		if int(o.id) != own and bool(o.alive):
			var oc: Vector2i = o.c
			if absi(oc.x - nc.x) + absi(oc.y - nc.y) <= 1:
				return true
	return false


## Free spaces straight ahead (up to n).
func _run(c: Vector2i, d: Vector2i, n: int) -> int:
	var k := 0
	var p := c + d
	while k < n and not blocked(p):
		k += 1
		p += d
	return k


func _walls_near(c: Vector2i) -> int:
	var n := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx != 0 or dy != 0) and blocked(c + Vector2i(dx, dy)):
				n += 1
	return n


## How many open spaces can be reached from c (counting stops at cap).
func space(c: Vector2i, cap: int) -> int:
	if blocked(c):
		return 0
	_stamp += 1
	var head := 0
	var tail := 0
	var s := _idx(c)
	_mark[s] = _stamp
	_queue[tail] = s
	tail += 1
	while head < tail and tail < cap:
		var k := _queue[head]
		head += 1
		var x := k % COLS
		if x > 0 and grid[k - 1] == 0 and _mark[k - 1] != _stamp:
			_mark[k - 1] = _stamp
			_queue[tail] = k - 1
			tail += 1
		if x < COLS - 1 and grid[k + 1] == 0 and _mark[k + 1] != _stamp:
			_mark[k + 1] = _stamp
			_queue[tail] = k + 1
			tail += 1
		if k >= COLS and grid[k - COLS] == 0 and _mark[k - COLS] != _stamp:
			_mark[k - COLS] = _stamp
			_queue[tail] = k - COLS
			tail += 1
		if k < COLS * (ROWS - 1) and grid[k + COLS] == 0 and _mark[k + COLS] != _stamp:
			_mark[k + COLS] = _stamp
			_queue[tail] = k + COLS
			tail += 1
	return mini(tail, cap)


## The bot plays your cycle with the same mind as the rivals, at full skill,
## deciding just before each space.
func bot(inp: ArcadeInput) -> void:
	if state != "play":
		return
	var p: Dictionary = riders[0]
	if not bool(p.alive) or not (p.q as Array).is_empty():
		return
	if float(p.acc) + STEP * speed < 1.0:
		return
	var nd := choose(p)
	if nd != Vector2i(p.d):
		inp.turn = nd


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 200:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(15.0, 80.0), "t": rng.randf_range(0.35, 0.8), "c": c})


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


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	var floor_r := Rect2(0, TOP, VW, float(ROWS) * CELL)
	draw_rect(floor_r, Color(0.02, 0.03, 0.08))
	var gc := Color(0.25, 0.5, 1.0, 0.12)
	for x in range(0, COLS + 1, 5):
		draw_line(Vector2(float(x) * CELL, TOP), Vector2(float(x) * CELL, VH), gc, 0.6)
	for y in range(0, ROWS + 1, 4):
		draw_line(Vector2(0, TOP + float(y) * CELL), Vector2(VW, TOP + float(y) * CELL), gc, 0.6)
	for b: Rect2i in ARENAS[arena].blocks:
		var br := Rect2(Vector2(b.position) * CELL + Vector2(0, TOP), Vector2(b.size) * CELL)
		draw_rect(br, Color(0.14, 0.1, 0.28))
		draw_rect(br.grow(0.6), Color(VIOLET, 0.25), false, 1.6)
		draw_rect(br, VIOLET, false, 0.8)
	draw_rect(floor_r.grow(-0.6), Color(CYAN, 0.25), false, 2.4)
	draw_rect(floor_r.grow(-0.6), Color(CYAN, 0.85), false, 0.8)
	for r in riders:
		_draw_trail(r)
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(q.c, clampf(float(q.t) / 0.35, 0.0, 1.0)))
	# The top bar.
	draw_rect(Rect2(0, 0, VW, TOP), Color(0.0, 0.0, 0.03))
	text(UiKit.num(score), Vector2(6, 8), 10, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(78, 8), 7, GOLD, 0.0, false)
	text("ROUND %d  ·  %s" % [level, String(ARENAS[arena].name)], Vector2(178, 8), 7, WHITE, 0.5, false)
	var p: Dictionary = riders[0]
	var bf := clampf(float(p.boost), 0.0, 1.0)
	draw_rect(Rect2(232, 5, 36, 6), Color(1, 1, 1, 0.1))
	draw_rect(Rect2(232, 5, 36.0 * bf, 6), GOLD if bool(p.boosting) else (CYAN if bf >= 0.15 else Color(CYAN, 0.4)))
	for k in mini(lives - 1, 4):
		_draw_cycle(Vector2(VW - 8.0 - 10.0 * float(k), 9.0), Vector2i(0, -1), CYAN, 0.8)
	# The countdown.
	if state == "ready":
		var msg := "READY" if state_t > 0.6 else "GO!"
		text("ROUND %d" % level, Vector2(VW * 0.5, VH * 0.36), 16, WHITE, 0.5)
		text(String(ARENAS[arena].name), Vector2(VW * 0.5, VH * 0.36 + 16.0), 9, VIOLET, 0.5)
		text(msg, Vector2(VW * 0.5, VH * 0.58), 14, GOLD, 0.5)
		for r in riders:
			var at := _center(r.c)
			var f := Vector2(Vector2i(r.d))
			var blink := 1.0 if reduced else 0.5 + 0.5 * sin(t * 10.0)
			draw_line(at + f * 6.0, at + f * 14.0, Color(Color(r.color), 0.6 * blink), 1.2)
			draw_line(at + f * 14.0, at + f * 11.0 + Vector2(-f.y, f.x) * 3.0, Color(Color(r.color), 0.6 * blink), 1.2)
			draw_line(at + f * 14.0, at + f * 11.0 - Vector2(-f.y, f.x) * 3.0, Color(Color(r.color), 0.6 * blink), 1.2)


func _draw_trail(r: Dictionary) -> void:
	if bool(r.gone):
		return
	var a := 1.0 if bool(r.alive) else clampf(float(r.fade), 0.0, 1.0)
	if not bool(r.alive) and not reduced:
		a *= 0.6 + 0.4 * sin(t * 30.0)    # a dying wall flickers
	var col: Color = r.color
	var pts := PackedVector2Array()
	for c: Vector2i in r.pts:
		pts.append(_center(c))
	var head := _center(r.c)
	if bool(r.alive) and state == "play":
		head += Vector2(Vector2i(r.d)) * CELL * minf(float(r.acc), 0.95)
	pts.append(head)
	if pts.size() >= 2:
		draw_polyline(pts, Color(col, 0.16 * a), 4.2)
		draw_polyline(pts, Color(col, 0.45 * a), 2.2)
		draw_polyline(pts, Color(col.lightened(0.45), a), 1.1)
	if bool(r.alive):
		if bool(r.boosting):
			var f := Vector2(Vector2i(r.d))
			draw_line(head - f * 4.0, head - f * 10.0, Color(GOLD, 0.7), 2.0)
		_draw_cycle(head, r.d, col, 1.0)


## A light cycle seen from above: a pointed body, a bright nose and a glow.
func _draw_cycle(p: Vector2, d: Vector2i, col: Color, k: float) -> void:
	var f := Vector2(d)
	var s := Vector2(-f.y, f.x)
	draw_circle(p, 5.5 * k, Color(col, 0.14))
	var poly := PackedVector2Array([p + f * 3.5 * k, p + (s * 2.0 - f * 0.5) * k, p + (s * 1.7 - f * 4.0) * k,
		p - (s * 1.7 + f * 4.0) * k, p - (s * 2.0 + f * 0.5) * k])
	draw_colored_polygon(poly, col.darkened(0.35))
	poly.append(poly[0])
	draw_polyline(poly, col.lightened(0.4), 0.8)
	draw_circle(p + f * 2.6 * k, 1.0 * k, WHITE)

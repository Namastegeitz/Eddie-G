extends ArcadeGame
## Krell's Rig (ladder platformer style). Captain Krell climbs the girders and
## ladders of a space-station rig to rescue Comet, a little robot pup, from
## the Bog Troll, who rolls fuel drums down at him. Jump drums for points or
## grab a plasma wrench and smash them. Two original layouts take turns: the
## sloping Fuel Rig and the Pump Deck with its conveyor belts and gaps.

const VW := 240.0
const VH := 320.0
const WALK := 40.0
const CLIMB := 30.0
const JUMP_V := 105.0
const GRAV := 300.0
const SAFE_FALL := 26.0
const DRUM_R := 4.5
const LADDER_GRAB := 4.0
const WRENCH_SECS := 9.0
const EXTRA_AT := 10000
const ITEM_PTS := [300, 500, 800]

# Layouts. Girders: x0, x1, y at x0, y at x1, belt speed. Ladders: lower
# girder, upper girder, x, whole (broken ones only drums can use).
const RIG_GIRDERS := [
	[0.0, 240.0, 306.0, 298.0, 0.0],
	[0.0, 222.0, 254.0, 262.0, 0.0],
	[18.0, 240.0, 218.0, 210.0, 0.0],
	[0.0, 222.0, 166.0, 174.0, 0.0],
	[18.0, 240.0, 130.0, 122.0, 0.0],
	[0.0, 222.0, 80.0, 86.0, 0.0],
	[88.0, 152.0, 44.0, 44.0, 0.0],
]
const RIG_LADDERS := [
	[0, 1, 180.0, true], [0, 1, 70.0, false],
	[1, 2, 40.0, true], [1, 2, 150.0, false],
	[2, 3, 190.0, true], [2, 3, 100.0, true],
	[3, 4, 50.0, true], [3, 4, 140.0, false],
	[4, 5, 200.0, true], [4, 5, 110.0, false],
	[5, 6, 140.0, true],
]
const DECK_GIRDERS := [
	[0.0, 240.0, 300.0, 300.0, 0.0],
	[0.0, 100.0, 254.0, 254.0, 20.0],
	[116.0, 240.0, 254.0, 254.0, -20.0],
	[20.0, 240.0, 208.0, 208.0, -18.0],
	[0.0, 110.0, 162.0, 162.0, 0.0],
	[130.0, 220.0, 162.0, 162.0, 0.0],
	[0.0, 220.0, 116.0, 116.0, 18.0],
	[0.0, 200.0, 70.0, 70.0, 0.0],
	[150.0, 220.0, 36.0, 36.0, 0.0],
]
const DECK_LADDERS := [
	[0, 1, 60.0, false], [0, 2, 200.0, true],
	[1, 3, 40.0, true], [2, 3, 170.0, true],
	[3, 4, 50.0, true], [3, 5, 180.0, true],
	[4, 6, 90.0, true], [5, 6, 150.0, true],
	[6, 7, 70.0, true], [6, 7, 140.0, false],
	[7, 8, 190.0, true],
]

var stage := "rig"                     # rig | deck
var girders: Array = []                # {x0, x1, yl, yr, belt}
var ladders: Array = []                # {lo, hi, x, whole, y_bot, y_top}
var troll_g := 5
var perch_g := 6
var edges: Array = []                  # the way up, for the bot

# Captain Krell.
var px := 30.0
var py := 0.0                          # feet
var pvx := 0.0
var pvy := 0.0
var pst := "walk"                      # walk | climb | jump | fall | dead | win
var pg := 0                            # girder (walk)
var plad := -1                         # ladder (climb)
var face := 1.0
var fall_from := 0.0
var jumped: Array = []                 # drums scored on this jump
var jump_pts := 0
var wrench_t := 0.0
var walk_anim := 0.0

var drums: Array = []                  # {p, mode, g, lad, dir, vy, blue, rot}
var sparks: Array = []                 # sparklings: {p, mode, g, lad, dir, t}
var items: Array = []                  # {p, kind}
var parts: Array = []
var throw_t := 2.0
var lift_t := 0.0                      # the Troll's wind-up
var spark_t := 10.0
var bonus := 5000
var bonus_t := 2.0
var dead_t := 0.0
var win_t := 0.0
var next_extra := EXTRA_AT
var drums_jumped := 0
var drums_smashed := 0
var rescues := 0
var cell_lit := false


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "RIG %d" % level, "BONUS %d" % bonus]


func over_line() -> String:
	return "%d rescues  ·  %d drums jumped  ·  %d smashed" % [rescues, drums_jumped, drums_smashed]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	drums_jumped = 0
	drums_smashed = 0
	rescues = 0
	_build()


func _build() -> void:
	stage = "rig" if level % 2 == 1 else "deck"
	var gd: Array = RIG_GIRDERS if stage == "rig" else DECK_GIRDERS
	var ld: Array = RIG_LADDERS if stage == "rig" else DECK_LADDERS
	girders.clear()
	for g: Array in gd:
		girders.append({"x0": g[0], "x1": g[1], "yl": g[2], "yr": g[3], "belt": g[4]})
	ladders.clear()
	for l: Array in ld:
		var lad := {"lo": int(l[0]), "hi": int(l[1]), "x": float(l[2]), "whole": bool(l[3])}
		lad.y_bot = y_at(int(l[0]), float(l[2]))
		lad.y_top = y_at(int(l[1]), float(l[2]))
		ladders.append(lad)
	troll_g = 5 if stage == "rig" else 7
	perch_g = girders.size() - 1
	_find_edges()
	_restart_stage()


## The stage from the start: Krell at the bottom, no drums, items back, bonus full.
func _restart_stage() -> void:
	drums.clear()
	sparks.clear()
	items.clear()
	px = 30.0
	pg = 0
	py = y_at(0, px)
	pst = "walk"
	pvx = 0.0
	pvy = 0.0
	plad = -1
	face = 1.0
	wrench_t = 0.0
	throw_t = 1.5
	lift_t = 0.0
	spark_t = 10.0
	bonus = 5000 + 500 * mini(level - 1, 4)
	bonus_t = 2.0
	cell_lit = false
	var pts := ITEM_PTS[mini(level - 1, 2)] as int
	if stage == "rig":
		_item("wrench", 1, 150.0)
		_item("wrench", 4, 60.0)
		_item("scarf", 3, 165.0, pts)
		_item("bell", 2, 60.0, pts)
	else:
		_item("wrench", 3, 110.0)
		_item("wrench", 6, 180.0)
		_item("scarf", 5, 200.0, pts)
		_item("bell", 4, 20.0, pts)


func _item(kind: String, g: int, x: float, pts := 0) -> void:
	items.append({"p": Vector2(x, y_at(g, x) - 9.0), "kind": kind, "pts": pts})


func y_at(g: int, x: float) -> float:
	var gd: Dictionary = girders[g]
	var f := clampf((x - float(gd.x0)) / maxf(float(gd.x1) - float(gd.x0), 1.0), 0.0, 1.0)
	return lerpf(float(gd.yl), float(gd.yr), f)


func on_girder(g: int, x: float) -> bool:
	return x >= float(girders[g].x0) and x <= float(girders[g].x1)


## Which way a drum rolls on girder g: downhill, or with the belt, or on as it was.
func roll_dir(g: int, cur: float) -> float:
	var gd: Dictionary = girders[g]
	if float(gd.belt) != 0.0:
		return signf(float(gd.belt))
	if float(gd.yl) != float(gd.yr):
		return 1.0 if float(gd.yr) > float(gd.yl) else -1.0
	return cur if cur != 0.0 else 1.0


## The girder whose surface a thing at x crosses going from y0 down to y1 (or -1).
func landing(x: float, y0: float, y1: float) -> int:
	var best := -1
	var best_y := INF
	for g in girders.size():
		if not on_girder(g, x):
			continue
		var gy := y_at(g, x)
		if gy >= y0 - 0.01 and gy <= y1 and gy < best_y:
			best = g
			best_y = gy
	return best


## The bot's map: ladders up and the short gaps you can jump.
func _find_edges() -> void:
	edges.clear()
	for i in ladders.size():
		var l: Dictionary = ladders[i]
		if bool(l.whole):
			edges.append({"kind": "ladder", "from": int(l.lo), "to": int(l.hi), "lad": i})
			edges.append({"kind": "ladder", "from": int(l.hi), "to": int(l.lo), "lad": i})
	for a in girders.size():
		for b in girders.size():
			if a == b:
				continue
			var ga: Dictionary = girders[a]
			var gb: Dictionary = girders[b]
			var gap := float(gb.x0) - float(ga.x1)
			if gap > 0.0 and gap <= 22.0 and absf(float(ga.yr) - float(gb.yl)) < 4.0:
				edges.append({"kind": "jump", "from": a, "to": b, "x": float(ga.x1), "dir": 1.0})
				edges.append({"kind": "jump", "from": b, "to": a, "x": float(gb.x0), "dir": -1.0})


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	walk_anim += dt
	if pst == "dead":
		dead_t -= dt
		if dead_t <= 0.0:
			if lives <= 0:
				game_over()
				return
			_restart_stage()
		return
	if pst == "win":
		win_t -= dt
		if win_t <= 0.0:
			level += 1
			_build()
			popup("RIG %d" % level if stage == "rig" else "PUMP DECK %d" % level, Vector2(VW * 0.5, 150), CYAN, 1.6)
		return
	bonus_t -= dt
	if bonus_t <= 0.0:
		bonus_t = 2.0
		bonus = maxi(bonus - 100, 0)
		if bonus == 0:
			popup("OUT OF TIME", Vector2(VW * 0.5, 150), RED, 1.5)
			_die()
			return
	wrench_t = maxf(wrench_t - dt, 0.0)
	_move_krell(dt, inp)
	if pst == "dead" or pst == "win":
		return
	_tick_troll(dt)
	_tick_drums(dt)
	_tick_sparks(dt)
	_touches()
	if score >= next_extra:
		next_extra += EXTRA_AT * 2
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE!", Vector2(VW * 0.5, 140), GREEN, 1.5)


func _move_krell(dt: float, inp: ArcadeInput) -> void:
	var mx := 0.0
	if absf(inp.dir.x) > 0.3:
		mx = signf(inp.dir.x)
		face = mx
	var up := inp.dir.y < -0.5
	var down := inp.dir.y > 0.5
	match pst:
		"walk":
			# Ladders.
			if wrench_t <= 0.0 and (up or down):
				for i in ladders.size():
					var l: Dictionary = ladders[i]
					if not bool(l.whole) or absf(px - float(l.x)) > LADDER_GRAB:
						continue
					if (up and int(l.lo) == pg) or (down and int(l.hi) == pg):
						pst = "climb"
						plad = i
						px = float(l.x)
						return
			if inp.a_just and wrench_t <= 0.0:
				pst = "jump"
				pvx = mx * WALK
				pvy = -JUMP_V
				fall_from = py
				jumped.clear()
				jump_pts = 0
				sfx("jump", 1.0, -6.0)
				return
			var belt := float(girders[pg].belt)
			px += (mx * WALK + belt) * dt
			px = clampf(px, 3.0, VW - 3.0)
			if not on_girder(pg, px):
				pst = "fall"
				pvx = mx * WALK * 0.4 + belt * 0.5
				pvy = 0.0
				fall_from = py
				return
			py = y_at(pg, px)
		"climb":
			var l: Dictionary = ladders[plad]
			if up:
				py -= CLIMB * dt
				if py <= float(l.y_top):
					py = float(l.y_top)
					pg = int(l.hi)
					pst = "walk"
					if pg == perch_g:
						_rescue()
			elif down:
				py += CLIMB * dt
				if py >= float(l.y_bot):
					py = float(l.y_bot)
					pg = int(l.lo)
					pst = "walk"
		"jump", "fall":
			var y0 := py
			pvy += GRAV * dt
			px = clampf(px + pvx * dt, 3.0, VW - 3.0)
			py += pvy * dt
			if pst == "jump":
				_score_jumps()
			if pvy < 0.0:
				return
			var g := landing(px, y0, py)
			if g >= 0:
				py = y_at(g, px)
				pg = g
				var drop := py - fall_from
				pst = "walk"
				if drop > SAFE_FALL:
					_die()
					return
				sfx("step", 1.0, -12.0)
				if g == perch_g:
					_rescue()
			elif py > VH + 20.0:
				_die()


## Points for every drum (or sparkling) that passes under Krell in one jump.
func _score_jumps() -> void:
	for d in drums + sparks:
		if jumped.has(d):
			continue
		var p: Vector2 = d.p
		if absf(p.x - px) < 6.0 and p.y > py and p.y - py < 26.0:
			jumped.append(d)
			jump_pts += 1
			var pts := 100 if jump_pts == 1 else 200
			add_score(pts, Vector2(px, py - 16.0), GOLD)
			drums_jumped += 1
			sfx("coin", 1.0 + 0.2 * float(jump_pts), -6.0)


func _rescue() -> void:
	pst = "win"
	win_t = 2.6
	rescues += 1
	add_score(bonus, Vector2(px, py - 20.0), GREEN)
	popup("COMET RESCUED!", Vector2(VW * 0.5, 120), GOLD, 2.2)
	sfx("win")
	drums.clear()
	sparks.clear()


func _die() -> void:
	if pst == "dead":
		return
	pst = "dead"
	lives -= 1
	dead_t = 2.2
	wrench_t = 0.0
	_burst(Vector2(px, py - 6.0), Color(1.0, 0.8, 0.5), 24)
	sfx("die")
	flash(Color(1.0, 0.4, 0.3), 0.15)
	if not reduced:
		shake(2.5, 0.4)


func _tick_troll(dt: float) -> void:
	if lift_t > 0.0:
		lift_t -= dt
		if lift_t <= 0.0:
			var tx := 36.0
			var blue := rng.randf() < 0.15 + 0.03 * float(mini(level, 5))
			drums.append({"p": Vector2(tx, y_at(troll_g, tx) - DRUM_R), "mode": "roll", "g": troll_g, "lad": -1,
				"dir": 1.0, "vy": 0.0, "blue": blue, "rot": 0.0, "vx": 0.0})
			sfx("bounce", 0.7, -4.0)
		return
	throw_t -= dt
	if throw_t <= 0.0:
		throw_t = maxf(2.6 - 0.15 * float(level - 1), 1.4) + rng.randf_range(-0.4, 0.4)
		lift_t = 0.45


func drum_speed(g: int) -> float:
	return 52.0 + 4.0 * float(mini(level - 1, 6)) + absf(float(girders[g].belt)) * 0.6


func _tick_drums(dt: float) -> void:
	var i := drums.size() - 1
	while i >= 0:
		var d: Dictionary = drums[i]
		var p: Vector2 = d.p
		var gone := false
		match String(d.mode):
			"roll":
				var g := int(d.g)
				d.dir = roll_dir(g, float(d.dir))
				var nx := p.x + float(d.dir) * drum_speed(g) * dt
				d.rot = float(d.rot) + float(d.dir) * drum_speed(g) * dt / DRUM_R
				# Down a ladder?
				for li in ladders.size():
					var l: Dictionary = ladders[li]
					if int(l.hi) != g:
						continue
					var lx := float(l.x)
					if (p.x - lx) * (nx - lx) <= 0.0 and p.x != lx:
						var odds := 0.22
						if pst in ["walk", "climb"] and py > float(l.y_top) + 4.0 and absf(px - lx) < 60.0:
							odds = 0.45
						if rng.randf() < odds:
							d.mode = "ladder"
							d.lad = li
							nx = lx
							break
				p.x = nx
				if String(d.mode) == "roll":
					if not on_girder(g, p.x):
						d.mode = "fall"
						d.vx = float(d.dir) * 28.0
						d.vy = 0.0
					else:
						p.y = y_at(g, p.x) - DRUM_R
					# Into the fuel cell (Fuel Rig) or off the deck.
					if g == 0 and (p.x < 14.0 and stage == "rig" or p.x < -6.0 or p.x > VW + 6.0):
						gone = true
						if p.x < 20.0:
							_into_cell(bool(d.blue))
			"ladder":
				var l: Dictionary = ladders[int(d.lad)]
				p.y += 40.0 * dt
				if p.y >= float(l.y_bot) - DRUM_R:
					p.y = float(l.y_bot) - DRUM_R
					d.mode = "roll"
					d.g = int(l.lo)
					d.dir = roll_dir(int(l.lo), -float(d.dir))
			"fall":
				var y0 := p.y + DRUM_R
				d.vy = float(d.vy) + GRAV * 1.3 * dt
				p.x += float(d.vx) * dt
				p.y += float(d.vy) * dt
				var g := landing(p.x, y0, p.y + DRUM_R)
				if g >= 0:
					p.y = y_at(g, p.x) - DRUM_R
					d.mode = "roll"
					d.g = g
					d.dir = roll_dir(g, float(d.dir))
					sfx("bounce2", 0.8, -14.0)
				elif p.y > VH + 10.0 or p.x < -10.0 or p.x > VW + 10.0:
					gone = true
		d.p = p
		if gone:
			drums.remove_at(i)
		i -= 1


## A drum reaching the fuel cell: a blue one sets loose a Sparkling.
func _into_cell(blue: bool) -> void:
	cell_lit = true
	if blue and sparks.size() < 2 + mini(level, 3):
		_spawn_spark()


func _spawn_spark() -> void:
	sparks.append({"p": Vector2(16.0, y_at(0, 16.0) - 5.0), "mode": "walk", "g": 0, "lad": -1, "dir": 1.0, "t": 1.0})
	sfx("powerup", 0.6, -8.0)


func _tick_sparks(dt: float) -> void:
	if stage == "deck":
		spark_t -= dt
		if spark_t <= 0.0:
			spark_t = maxf(11.0 - float(level), 6.0)
			if sparks.size() < 1 + mini(int(float(level) * 0.5), 3):
				_spawn_spark()
	for s in sparks:
		var p: Vector2 = s.p
		s.t = float(s.t) - dt
		match String(s.mode):
			"walk":
				var g := int(s.g)
				if float(s.t) <= 0.0:
					s.t = rng.randf_range(0.8, 2.2)
					# Wander, but drift towards Krell's side.
					s.dir = signf(px - p.x) if rng.randf() < 0.6 else (1.0 if rng.randf() < 0.5 else -1.0)
				var spd := 20.0 + 2.0 * float(mini(level, 6))
				var nx := p.x + float(s.dir) * spd * dt
				if not on_girder(g, nx) or nx < 6.0 or nx > VW - 6.0:
					s.dir = -float(s.dir)
					nx = p.x
				# Climb towards Krell.
				for li in ladders.size():
					var l: Dictionary = ladders[li]
					if not bool(l.whole) or absf(nx - float(l.x)) > 0.8:
						continue
					if int(l.lo) == g and py < p.y - 10.0 and rng.randf() < 0.5:
						s.mode = "climb"
						s.lad = li
						s.dir = -1.0
					elif int(l.hi) == g and py > p.y + 10.0 and rng.randf() < 0.3:
						s.mode = "climb"
						s.lad = li
						s.dir = 1.0
				if String(s.mode) == "climb":
					nx = float(ladders[int(s.lad)].x)
				p.x = nx
				if String(s.mode) == "walk":
					p.y = y_at(g, p.x) - 5.0
			"climb":
				var l: Dictionary = ladders[int(s.lad)]
				p.y += float(s.dir) * 18.0 * dt
				if float(s.dir) < 0.0 and p.y <= float(l.y_top) - 5.0:
					s.mode = "walk"
					s.g = int(l.hi)
					s.t = 0.0
				elif float(s.dir) > 0.0 and p.y >= float(l.y_bot) - 5.0:
					s.mode = "walk"
					s.g = int(l.lo)
					s.t = 0.0
		s.p = p


## What Krell touches: drums and sparklings hurt (unless the wrench gets
## them first), items are picked up.
func _touches() -> void:
	var body := Rect2(px - 2.5, py - 11.0, 5.0, 11.0)
	if wrench_t > 0.0:
		var hp := Vector2(px + face * 7.0, py - 12.0 + (4.0 if int(walk_anim * 8.0) % 2 == 0 else -2.0))
		for d in drums.duplicate():
			if Vector2(d.p).distance_to(hp) < 9.0 or Vector2(d.p).distance_to(Vector2(px, py - 6.0)) < 7.0:
				var pts := 800 if rng.randf() < 0.2 else 300
				add_score(pts, Vector2(d.p) + Vector2(0, -8), PINK)
				drums_smashed += 1
				_burst(d.p, GOLD, 14)
				sfx("hit", 0.9)
				drums.erase(d)
		for s in sparks.duplicate():
			if Vector2(s.p).distance_to(hp) < 9.0 or Vector2(s.p).distance_to(Vector2(px, py - 6.0)) < 7.0:
				add_score(500, Vector2(s.p) + Vector2(0, -8), PINK)
				_burst(s.p, CYAN, 14)
				sfx("hit", 1.2)
				sparks.erase(s)
	for d in drums:
		if _hits(body, d.p, DRUM_R - 0.5):
			_die()
			return
	for s in sparks:
		if _hits(body, s.p, 3.5):
			_die()
			return
	# The Troll himself.
	if pg == troll_g and pst == "walk" and px < 38.0:
		_die()
		return
	for it in items.duplicate():
		if Vector2(it.p).distance_to(Vector2(px, py - 6.0)) < 8.0:
			items.erase(it)
			if String(it.kind) == "wrench":
				wrench_t = WRENCH_SECS
				sfx("powerup")
				popup("PLASMA WRENCH!", Vector2(px, py - 22.0), CYAN, 1.2)
			else:
				add_score(int(it.pts), Vector2(it.p) + Vector2(0, -8), GOLD)
				sfx("bonus")


func _hits(r: Rect2, c: Vector2, rad: float) -> bool:
	var q := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	return q.distance_to(c) < rad


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 160:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 75.0), "t": rng.randf_range(0.3, 0.6), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.93 + Vector2(0, 60.0 * dt)
		i -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Follows the shortest way up (ladders and jumpable gaps), jumps drums and
## sparklings as they reach it, and waits when one is about to cross its ladder.
func bot(inp: ArcadeInput) -> void:
	if pst == "climb":
		var l: Dictionary = ladders[plad]
		var going_up := _climb_up(l)
		# A drum heading for the top: in the lower half, back down and wait.
		var low_half := py > (float(l.y_top) + float(l.y_bot)) * 0.5
		if going_up and low_half and not _ladder_clear(plad, 60.0, 0.0):
			going_up = false
		inp.dir.y = -1.0 if going_up else 1.0
		return
	if pst != "walk":
		return
	var step := _next_edge()
	var target := px
	if not step.is_empty():
		target = float(ladders[int(step.lad)].x) if String(step.kind) == "ladder" else float(step.x)
	# Threats on this girder.
	var threat := INF
	var threat_dir := 0.0
	for d in drums + sparks:
		var dp: Vector2 = d.p
		var on_level := absf(dp.y - (py - 5.0)) < 9.0
		if not on_level:
			continue
		var rel := dp.x - px
		var moving := float(d.dir) if (d.has("mode") and String(d.mode) in ["roll", "walk"]) else 0.0
		var closing := (rel > 0.0 and moving < 0.0) or (rel < 0.0 and moving > 0.0) or absf(rel) < 12.0
		if closing and absf(rel) < absf(threat):
			threat = rel
			threat_dir = signf(rel)
	# Drums falling or coming down a ladder overhead: step aside.
	for d in drums:
		var over := String(d.mode) == "fall" or (String(d.mode) == "ladder" and int(ladders[int(d.lad)].lo) == pg)
		if over and absf(Vector2(d.p).x - px) < 10.0 and Vector2(d.p).y < py and py - Vector2(d.p).y < 60.0:
			inp.dir.x = -signf(Vector2(d.p).x - px) if Vector2(d.p).x != px else 1.0
			return
	if absf(threat) < 40.0 and wrench_t <= 0.0:
		if absf(threat) <= 20.0:
			inp.a_just = true
			inp.a = true
		# Hold still while it comes (don't walk into it).
		return
	if wrench_t > 0.0 and absf(threat) < 60.0:
		inp.dir.x = threat_dir
		return
	if step.is_empty():
		return
	if String(step.kind) == "ladder":
		var l: Dictionary = ladders[int(step.lad)]
		if absf(px - float(l.x)) <= 1.2:
			# Start only when no drum could reach the ladder while Krell is on it.
			if not _ladder_clear(int(step.lad)):
				return
			inp.dir.y = -1.0 if int(l.lo) == pg else 1.0
		else:
			inp.dir.x = signf(target - px)
	else:
		var dir := float(step.dir)
		var spot := float(step.x) - dir * 2.5
		if absf(px - spot) < 2.5:
			inp.dir.x = dir
			inp.a_just = true
			inp.a = true
		else:
			inp.dir.x = signf(spot - px)


## True when no drum is on this ladder, rolling towards its top, or about
## to roll past its foot.
func _ladder_clear(li: int, top_reach := 95.0, foot_reach := 30.0) -> bool:
	var l: Dictionary = ladders[li]
	var lx := float(l.x)
	for d in drums:
		var dp: Vector2 = d.p
		match String(d.mode):
			"ladder":
				if int(d.lad) == li:
					return false
			"roll":
				var toward := signf(lx - dp.x) == float(d.dir) or absf(lx - dp.x) < 6.0
				if int(d.g) == int(l.hi) and toward and absf(lx - dp.x) < top_reach:
					return false
				if int(d.g) == int(l.lo) and toward and absf(lx - dp.x) < foot_reach:
					return false
			"fall":
				if absf(dp.x - lx) < 30.0 and dp.y < float(l.y_bot):
					return false
	return true


## While climbing, keep going the way the route says (up unless it says down).
func _climb_up(l: Dictionary) -> bool:
	var li := ladders.find(l)
	var path := _path_from(int(l.hi))
	if not path.is_empty() and String(path[0].kind) == "ladder" and int(path[0].lad) == li and int(path[0].to) == int(l.lo):
		return false
	# Something coming down this ladder: back off.
	for d in drums:
		if String(d.mode) == "ladder" and int(d.lad) == li and Vector2(d.p).y < py:
			return false
	return true


func _next_edge() -> Dictionary:
	var path := _path_from(pg)
	return path[0] if not path.is_empty() else {}


## Shortest list of edges from girder g to the perch.
func _path_from(g: int) -> Array:
	if g == perch_g:
		return []
	var prev := {g: null}
	var queue: Array = [g]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		if cur == perch_g:
			break
		for e: Dictionary in edges:
			if int(e.from) == cur and not prev.has(int(e.to)):
				prev[int(e.to)] = e
				queue.append(int(e.to))
	if not prev.has(perch_g):
		return []
	var out: Array = []
	var at := perch_g
	while at != g:
		var e: Dictionary = prev[at]
		out.push_front(e)
		at = int(e.from)
	return out


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	var neon := PINK if stage == "rig" else CYAN
	stars(40, 31 + level)
	# Girders: a lit steel truss.
	for g in girders.size():
		_draw_girder(girders[g], neon, float(girders[g].belt))
	for l in ladders:
		_draw_ladder(l)
	# The fuel cell (rig) or the pump (deck) at the bottom left.
	_draw_cell(Vector2(10.0, y_at(0, 10.0)))
	for it in items:
		_draw_item(it)
	_draw_troll(Vector2(22.0, y_at(troll_g, 22.0)))
	_draw_comet(Vector2((float(girders[perch_g].x0) + float(girders[perch_g].x1)) * 0.5 + 8.0, y_at(perch_g, 0.0)))
	for d in drums:
		_draw_drum(d)
	for s in sparks:
		_draw_spark(s.p)
	if pst != "dead":
		_draw_krell(Vector2(px, py))
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) / 0.3, 0.0, 1.0)))
	# HUD.
	draw_rect(Rect2(0, 0, VW, 20.0), Color(0.0, 0.0, 0.03, 0.85))
	text(UiKit.num(score), Vector2(5, 7), 10, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.42, 7), 8, GOLD, 0.5)
	var bc := RED if bonus <= 1000 else WHITE
	draw_rect(Rect2(VW - 58.0, 2.0, 54.0, 15.0), Color(neon, 0.15))
	draw_rect(Rect2(VW - 58.0, 2.0, 54.0, 15.0), neon, false, 0.8)
	text("BONUS %d" % bonus, Vector2(VW - 31.0, 10), 7, bc, 0.5)
	for k in mini(lives - 1, 5):
		_draw_krell(Vector2(VW * 0.62 + 8.0 * float(k), 17.0), 0.55)
	if wrench_t > 0.0:
		draw_rect(Rect2(px - 8.0, py - 24.0, 16.0 * wrench_t / WRENCH_SECS, 1.5), Color(CYAN, 0.8))


func _draw_girder(g: Dictionary, c: Color, belt: float) -> void:
	var a := Vector2(float(g.x0), float(g.yl))
	var b := Vector2(float(g.x1), float(g.yr))
	var dn := Vector2(0, 4.0)
	draw_colored_polygon(PackedVector2Array([a, b, b + dn, a + dn]), Color(c.darkened(0.7), 0.95))
	draw_line(a, b, c, 1.0)
	draw_line(a + dn, b + dn, Color(c, 0.6), 0.8)
	# Truss zigzag.
	var n := int((b.x - a.x) / 8.0)
	for k in n:
		var p0 := a.lerp(b, float(k) / float(n))
		var p1 := a.lerp(b, float(k + 1) / float(n))
		draw_line(p0 + (dn if k % 2 == 0 else Vector2.ZERO), p1 + (Vector2.ZERO if k % 2 == 0 else dn), Color(c, 0.45), 0.6)
	if belt != 0.0:
		# Conveyor chevrons that run the way the belt goes.
		var off := fposmod(t * belt * (0.0 if reduced else 1.0), 10.0)
		var x := float(g.x0) + off
		while x < float(g.x1) - 2.0:
			var y := lerpf(float(g.yl), float(g.yr), (x - float(g.x0)) / (float(g.x1) - float(g.x0))) + 2.0
			var s := signf(belt)
			draw_line(Vector2(x - s * 1.5, y - 1.2), Vector2(x + s * 0.5, y), GOLD, 0.6)
			draw_line(Vector2(x + s * 0.5, y), Vector2(x - s * 1.5, y + 1.2), GOLD, 0.6)
			x += 10.0


func _draw_ladder(l: Dictionary) -> void:
	var x := float(l.x)
	var y0 := float(l.y_top) + 4.0
	var y1 := float(l.y_bot)
	var c := Color(0.75, 0.85, 1.0, 0.85) if bool(l.whole) else Color(0.55, 0.6, 0.75, 0.6)
	if bool(l.whole):
		draw_line(Vector2(x - 3.5, y0), Vector2(x - 3.5, y1), c, 0.8)
		draw_line(Vector2(x + 3.5, y0), Vector2(x + 3.5, y1), c, 0.8)
		var y := y0 + 3.0
		while y < y1:
			draw_line(Vector2(x - 3.5, y), Vector2(x + 3.5, y), c, 0.7)
			y += 5.0
	else:
		# Broken: a stub at each end and nothing in the middle.
		for seg in [[y0, y0 + 8.0], [y1 - 9.0, y1]]:
			draw_line(Vector2(x - 3.5, seg[0]), Vector2(x - 3.5, seg[1]), c, 0.8)
			draw_line(Vector2(x + 3.5, seg[0]), Vector2(x + 3.5, seg[1]), c, 0.8)
			var y: float = float(seg[0]) + 3.0
			while y < float(seg[1]):
				draw_line(Vector2(x - 3.5, y), Vector2(x + 3.5, y), c, 0.7)
				y += 5.0


func _draw_cell(p: Vector2) -> void:
	var r := Rect2(p.x - 8.0, p.y - 16.0, 16.0, 16.0)
	draw_rect(r, Color(0.15, 0.25, 0.45))
	draw_rect(r, Color(0.5, 0.8, 1.0), false, 0.8)
	draw_line(Vector2(r.position.x, r.position.y + 5.0), Vector2(r.end.x, r.position.y + 5.0), Color(0.5, 0.8, 1.0, 0.7), 0.6)
	if cell_lit or stage == "deck":
		var fl := 1.0 if reduced else 0.75 + 0.25 * sin(t * 18.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -16), p + Vector2(0, -16 - 9.0 * fl), p + Vector2(6, -16)]), Color(0.4, 0.9, 1.0, 0.8))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-3, -16), p + Vector2(0, -16 - 5.0 * fl), p + Vector2(3, -16)]), Color(1, 1, 1, 0.8))


func _draw_item(it: Dictionary) -> void:
	var p: Vector2 = it.p
	var bob := 0.0 if reduced else sin(t * 3.0 + p.x) * 1.0
	p.y += bob
	match String(it.kind):
		"wrench":
			draw_circle(p, 6.0, Color(CYAN, 0.15))
			draw_line(p + Vector2(-4, 4), p + Vector2(3, -3), Color(0.8, 0.85, 0.95), 1.6)
			draw_arc(p + Vector2(3.5, -3.5), 2.2, -2.4, 1.6, 8, CYAN, 1.2)
		"scarf":
			draw_circle(p, 6.0, Color(PINK, 0.15))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -2), p + Vector2(5, -2), p + Vector2(4, 1), p + Vector2(-4, 1)]), PINK)
			draw_colored_polygon(PackedVector2Array([p + Vector2(2, 0), p + Vector2(4, 0), p + Vector2(3, 5), p + Vector2(1, 5)]), PINK.darkened(0.2))
		"bell":
			draw_circle(p, 6.0, Color(GOLD, 0.15))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3), p + Vector2(-3, -2), p + Vector2(0, -4), p + Vector2(3, -2), p + Vector2(4, 3)]), GOLD)
			draw_circle(p + Vector2(0, 4), 1.2, GOLD.darkened(0.3))


func _draw_drum(d: Dictionary) -> void:
	var p: Vector2 = d.p
	var c := Color(0.35, 0.6, 1.0) if bool(d.blue) else Color(1.0, 0.6, 0.25)
	draw_circle(p, DRUM_R + 1.5, Color(c, 0.15))
	draw_circle(p, DRUM_R, c.darkened(0.45))
	draw_arc(p, DRUM_R, 0.0, TAU, 14, c, 0.9)
	var a := float(d.rot)
	for k in 2:
		var v := Vector2.from_angle(a + PI * float(k)) * (DRUM_R - 1.0)
		draw_line(p - v, p + v, Color(c, 0.8), 0.7)
	draw_circle(p, 1.0, Color(1, 1, 1, 0.6))


## A Sparkling: a hopping wisp of blue fire.
func _draw_spark(p: Vector2) -> void:
	var fl := 1.0 if reduced else 0.8 + 0.2 * sin(t * 20.0 + p.x)
	draw_circle(p, 6.0, Color(CYAN, 0.15))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(-3, -1), p + Vector2(0, -6.0 * fl), p + Vector2(3, -1), p + Vector2(4, 4)]), Color(0.3, 0.8, 1.0, 0.9))
	draw_circle(p + Vector2(0, 1), 2.3, Color(0.85, 0.97, 1.0))
	draw_circle(p + Vector2(-1.0, 0.5), 0.6, INK)
	draw_circle(p + Vector2(1.0, 0.5), 0.6, INK)


## The Bog Troll: a big shaggy swamp-green brute with one horn.
func _draw_troll(feet: Vector2) -> void:
	var lift := lift_t > 0.0
	var arm := -10.0 if lift else -2.0
	var c := Color(0.35, 0.6, 0.3)
	var body := PackedVector2Array([feet + Vector2(-11, 0), feet + Vector2(-13, -12), feet + Vector2(-8, -22), feet + Vector2(0, -25), feet + Vector2(8, -22), feet + Vector2(13, -12), feet + Vector2(11, 0)])
	draw_colored_polygon(body, c)
	body.append(body[0])
	draw_polyline(body, Color(0.6, 0.95, 0.4), 0.9)
	# Shaggy fringe.
	for k in 6:
		var x := -10.0 + 4.0 * float(k)
		draw_line(feet + Vector2(x, -10), feet + Vector2(x + 1.5, -5), c.darkened(0.4), 0.8)
	draw_colored_polygon(PackedVector2Array([feet + Vector2(-2, -24), feet + Vector2(0, -31), feet + Vector2(2, -24)]), Color(0.95, 0.9, 0.7))
	draw_circle(feet + Vector2(-3.5, -18), 2.2, WHITE)
	draw_circle(feet + Vector2(3.5, -18), 2.2, WHITE)
	draw_circle(feet + Vector2(-3.0, -18), 1.0, RED)
	draw_circle(feet + Vector2(4.0, -18), 1.0, RED)
	draw_line(feet + Vector2(-4, -12), feet + Vector2(4, -12), INK, 1.0)
	draw_line(feet + Vector2(-11, -14), feet + Vector2(-15, -14 + arm), c, 2.5)
	draw_line(feet + Vector2(11, -14), feet + Vector2(15, -14 + arm), c, 2.5)
	if lift:
		_draw_drum({"p": feet + Vector2(0, -32), "blue": false, "rot": 0.0})


## Comet: a little robot pup on the top girder, waving for help.
func _draw_comet(feet: Vector2) -> void:
	var wag := 0.0 if reduced else sin(t * 9.0) * 2.0
	draw_rect(Rect2(feet.x - 5.0, feet.y - 7.0, 10.0, 5.0), Color(0.8, 0.85, 0.95))
	draw_rect(Rect2(feet.x + 3.0, feet.y - 11.0, 6.0, 6.0), Color(0.85, 0.9, 1.0))
	draw_circle(feet + Vector2(7.0, -9.0), 0.9, CYAN)
	draw_line(feet + Vector2(4.0, -11.0), feet + Vector2(3.0, -14.0), Color(0.85, 0.9, 1.0), 1.0)
	draw_line(feet + Vector2(-5.0, -6.0), feet + Vector2(-8.0, -9.0 + wag), GOLD, 1.0)
	for x in [-4.0, -1.0, 2.0, 4.0]:
		draw_line(feet + Vector2(x, -2.0), feet + Vector2(x, 0.0), Color(0.6, 0.65, 0.75), 1.0)
	if pst != "win" and int(t * 1.5) % 2 == 0:
		text("HELP!", feet + Vector2(-12.0, -18.0), 6, WHITE, 0.5, false)
	elif pst == "win":
		draw_circle(feet + Vector2(-14.0, -14.0), 3.0, Color(PINK, 0.8))


## Captain Krell: a stocky astronaut with an orange visor.
func _draw_krell(feet: Vector2, k := 1.0) -> void:
	var step := 0.0
	if pst == "walk" and k >= 1.0 and not reduced:
		step = sin(walk_anim * 16.0) * 1.5
	var f := face if k >= 1.0 else 1.0
	var suit := Color(0.9, 0.92, 1.0)
	draw_line(feet + Vector2(-1.5, -4) * k, feet + Vector2(-1.5 - step * 0.5, 0) * k, suit.darkened(0.3), 1.6 * k)
	draw_line(feet + Vector2(1.5, -4) * k, feet + Vector2(1.5 + step * 0.5, 0) * k, suit.darkened(0.3), 1.6 * k)
	draw_rect(Rect2(feet + Vector2(-3, -9) * k, Vector2(6, 5.5) * k), suit)
	draw_rect(Rect2(feet + Vector2(-3.5 - f * 1.0, -8.5) * k, Vector2(2, 4) * k), Color(0.5, 0.55, 0.7))
	draw_circle(feet + Vector2(0, -11.5) * k, 3.4 * k, suit)
	draw_circle(feet + Vector2(f * 1.0, -11.5) * k, 2.2 * k, Color(1.0, 0.6, 0.2))
	draw_circle(feet + Vector2(f * 1.6, -12.2) * k, 0.6 * k, Color(1, 1, 1, 0.8))
	if pst == "climb" and k >= 1.0:
		draw_line(feet + Vector2(-3, -8), feet + Vector2(-3.5, -12.0 + step), suit, 1.4)
		draw_line(feet + Vector2(3, -8), feet + Vector2(3.5, -12.0 - step), suit, 1.4)
	if wrench_t > 0.0 and k >= 1.0:
		var up := int(walk_anim * 8.0) % 2 == 0
		var hp := feet + Vector2(face * 7.0, -12.0 + (4.0 if up else -2.0))
		draw_line(feet + Vector2(face * 2.0, -8.0), hp, Color(0.8, 0.85, 0.95), 1.4)
		draw_circle(hp, 2.5, Color(CYAN, 0.5))
		draw_circle(hp, 1.4, WHITE)

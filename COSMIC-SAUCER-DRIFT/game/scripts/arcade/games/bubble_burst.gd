extends ArcadeGame
## Bubble Burst (bubble shooter style). Aim the launcher and fire coloured
## bubbles into the cluster hanging from the ceiling. Three or more of one
## colour joined together pop, and anything left hanging drops for more. Every
## few shots the ceiling presses down; if the cluster reaches the line by the
## launcher, a life is lost. The bubbles, the press and the boards are this
## game's own.

const VW := 240.0
const VH := 320.0
const R := 12.0                    # bubble radius
const RH := 20.7846                # row spacing (R * sqrt 3)
const COLS := 8                    # bubbles in an even row (odd rows hold 7)
const ROWS := 16
const FX0 := 24.0                  # field walls
const FX1 := 216.0
const CEIL0 := 36.0                # the ceiling's first height
const LAUNCH := Vector2(120, 294)
const DANGER_Y := 262.0            # a bubble reaching below this costs a life
const SPEED := 360.0
const MAX_ANGLE := 1.36            # radians each side of straight up
const TURN_SPEED := 1.6            # radians a second with keys or the D-pad
const ROCK := 7
const AUTO_SECS := 10.0            # fire by itself after this long
const EXTRA_AT := 50000
const COLORS := [Color(0, 0, 0), Color(1.0, 0.33, 0.4), Color(1.0, 0.75, 0.25), Color(0.4, 0.95, 0.45),
	Color(0.3, 0.9, 1.0), Color(0.4, 0.5, 1.0), Color(0.85, 0.45, 1.0), Color(0.55, 0.55, 0.62)]

var grid := PackedByteArray()      # ROWS x COLS, 0 empty, 1-6 colours, 7 rock
var top := CEIL0                   # the ceiling's height now
var presses := 0
var shots_left := 8                # shots until the ceiling presses
var aim := 0.0                     # radians from straight up (negative: left)
var cur := 1
var nxt := 2
var shot: Dictionary = {}          # {p, v} while a bubble flies
var falling: Array = []            # dropped and popped bubbles {p, v, c, pop, life}
var state := "intro"               # intro / aim / fly / dead / clear
var state_t := 0.0
var idle_t := 0.0                  # seconds since the last shot
var next_extra := EXTRA_AT
var popped := 0
var _last_ptr := Vector2(-1, -1)
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


## Transparent: BoardArt (drawn behind) paints the backdrop.
func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "LEVEL %d" % level]


func over_line() -> String:
	return "level %d  ·  %d bubbles popped" % [level, popped]


static func gi(r: int, c: int) -> int:
	return r * COLS + c


## Columns in row r (odd rows sit half a bubble right and hold one fewer).
static func row_len(r: int) -> int:
	return COLS if r % 2 == 0 else COLS - 1


static func valid(r: int, c: int) -> bool:
	return r >= 0 and r < ROWS and c >= 0 and c < row_len(r)


func centre(r: int, c: int) -> Vector2:
	return Vector2(FX0 + R + float(c) * 2.0 * R + (R if r % 2 == 1 else 0.0), top + R + float(r) * RH)


func at(r: int, c: int) -> int:
	return grid[gi(r, c)] if valid(r, c) else 0


static func neighbours(r: int, c: int) -> Array:
	if r % 2 == 0:
		return [Vector2i(r, c - 1), Vector2i(r, c + 1), Vector2i(r - 1, c - 1), Vector2i(r - 1, c), Vector2i(r + 1, c - 1), Vector2i(r + 1, c)]
	return [Vector2i(r, c - 1), Vector2i(r, c + 1), Vector2i(r - 1, c), Vector2i(r - 1, c + 1), Vector2i(r + 1, c), Vector2i(r + 1, c + 1)]


## Colours in play this level: 4, then 5 from level 3, 6 from level 5.
func colours() -> int:
	return mini(3 + (level + 1) / 2, 6)


## Shots between presses of the ceiling.
func press_every() -> int:
	return maxi(9 - level / 2, 5)


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	popped = 0
	if art == null:
		art = BoardArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_board()


## A fresh board for this level: a shape, colours that clump, rocks later on.
func _new_board() -> void:
	grid = PackedByteArray()
	grid.resize(ROWS * COLS)
	top = CEIL0
	presses = 0
	shots_left = press_every()
	var rows := mini(4 + (level + 1) / 2, 8)
	var k := colours()
	var shape := (level - 1) % 4
	for r in rows:
		for c in row_len(r):
			var keep := true
			var mid := float(row_len(r) - 1) * 0.5
			match shape:
				1:   # a wedge narrowing downwards
					keep = absf(float(c) - mid) <= float(rows - r) * 0.75 + 0.6
				2:   # two hanging blocks
					keep = r < 2 or absf(float(c) - mid) > 1.2
				3:   # a net with holes
					keep = r < 2 or (c + r) % 3 != 0
			if not keep:
				continue
			var col := 1 + rng.randi() % k
			if rng.randf() < 0.55:
				var left := at(r, c - 1)
				var up := at(r - 1, c if r % 2 == 1 else maxi(c - 1, 0))
				var pick := left if rng.randf() < 0.5 else up
				if pick > 0 and pick != ROCK:
					col = pick
			grid[gi(r, c)] = col
	if level >= 4:
		var want := mini(level - 3, 6)
		for tries in 60:
			if want <= 0:
				break
			var r := 2 + rng.randi() % maxi(rows - 2, 1)
			var c := rng.randi() % row_len(r)
			if grid[gi(r, c)] != 0 and grid[gi(r, c)] != ROCK:
				grid[gi(r, c)] = ROCK
				want -= 1
	_drop_loose(false)
	cur = _deal()
	nxt = _deal()
	aim = 0.0
	shot = {}
	idle_t = 0.0
	state = "intro"
	state_t = 1.4


## A colour that's still on the board (any, if none are).
func _deal() -> int:
	var have: Array = []
	for v in grid:
		if v > 0 and v != ROCK and not have.has(int(v)):
			have.append(int(v))
	if have.is_empty():
		return 1 + rng.randi() % colours()
	return int(have[rng.randi() % have.size()])


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_falling(dt)
	match state:
		"intro":
			_steer(dt, inp)
			state_t -= dt
			if state_t <= 0.0:
				state = "aim"
		"aim":
			_steer(dt, inp)
			idle_t += dt
			if inp.b_just:
				var s := cur
				cur = nxt
				nxt = s
				sfx("blip", 1.3, -4.0)
			var fire := inp.a_just or idle_t >= AUTO_SECS
			if inp.pointer_up and inp.pointer.y < LAUNCH.y - 6.0:
				fire = true
			if fire:
				_fire()
		"fly":
			_steer(dt, inp)
			_fly(dt)
		"dead":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_new_board()
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_board()


## Aiming: a finger or the mouse points the launcher (the mouse only once it
## moves, so it doesn't fight the keys); an analog stick points it too; keys
## and the D-pad turn it.
func _steer(dt: float, inp: ArcadeInput) -> void:
	if inp.pointer.x >= 0.0 and (inp.pointer_down or inp.pointer != _last_ptr):
		var d := inp.pointer - LAUNCH
		if d.y < -4.0:
			aim = clampf(atan2(d.x, -d.y), -MAX_ANGLE, MAX_ANGLE)
	_last_ptr = inp.pointer
	if inp.analog and inp.dir.length() > 0.5 and inp.dir.y < 0.2:
		aim = clampf(atan2(inp.dir.x, -minf(inp.dir.y, -0.05)), -MAX_ANGLE, MAX_ANGLE)
	elif inp.dir.x != 0.0 and not inp.analog:
		aim = clampf(aim + signf(inp.dir.x) * TURN_SPEED * dt * (0.45 if inp.dir.y > 0.5 else 1.0), -MAX_ANGLE, MAX_ANGLE)


func _fire() -> void:
	shot = {"p": LAUNCH, "v": Vector2(sin(aim), -cos(aim)) * SPEED, "c": cur}
	cur = nxt
	nxt = _deal()
	state = "fly"
	idle_t = 0.0
	sfx("shoot", 1.1, -3.0)


func _fly(dt: float) -> void:
	var p: Vector2 = shot.p
	var v: Vector2 = shot.v
	var n := 3
	for k in n:
		p += v * dt / float(n)
		if p.x < FX0 + R:
			p.x = 2.0 * (FX0 + R) - p.x
			v.x = absf(v.x)
			sfx("bounce", 1.4, -8.0)
		elif p.x > FX1 - R:
			p.x = 2.0 * (FX1 - R) - p.x
			v.x = -absf(v.x)
			sfx("bounce", 1.4, -8.0)
		if p.y <= top + R or _touching(p):
			shot.p = p
			_stick(p, int(shot.c))
			return
	shot.p = p
	shot.v = v


## Whether a bubble at p touches one on the board (a little forgiving).
func _touching(p: Vector2) -> bool:
	var rr := int(floor((p.y - top - R) / RH))
	var cc := int(floor((p.x - FX0 - R) / (2.0 * R)))
	var reach := (2.0 * R * 0.86) * (2.0 * R * 0.86)
	for r in range(maxi(rr - 1, 0), mini(rr + 3, ROWS)):
		for c in range(maxi(cc - 1, 0), mini(cc + 3, row_len(r))):
			if grid[r * COLS + c] != 0 and centre(r, c).distance_squared_to(p) < reach:
				return true
	return false


## The free cell a bubble stopping at p settles into.
func snap(p: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 1.0e9
	var rr := int(round((p.y - top - R) / RH))
	for r in range(maxi(rr - 1, 0), mini(rr + 2, ROWS)):
		for c in row_len(r):
			if grid[gi(r, c)] != 0:
				continue
			if r > 0 and not _held(r, c):
				continue
			var d := centre(r, c).distance_squared_to(p)
			if d < bd:
				bd = d
				best = Vector2i(r, c)
	return best


## Whether a cell has something to hang from (the ceiling or a bubble).
func _held(r: int, c: int) -> bool:
	if r == 0:
		return true
	for nb in neighbours(r, c):
		var n: Vector2i = nb
		if at(n.x, n.y) != 0:
			return true
	return false


func _stick(p: Vector2, col: int) -> void:
	shot = {}
	var cell := snap(p)
	if cell.x < 0:
		state = "aim"
		return
	grid[gi(cell.x, cell.y)] = col
	sfx("hit", 1.5, -6.0)
	var group := _group(cell.x, cell.y)
	var got := 0
	if col != ROCK and group.size() >= 3:
		for g in group:
			var gc: Vector2i = g
			_burst(gc, true)
			grid[gi(gc.x, gc.y)] = 0
		got = group.size()
		popped += got
		add_score(got * 10, centre(cell.x, cell.y), GOLD)
		sfx("pop", 1.0 + 0.04 * float(got), 0.0)
		var dropped := _drop_loose(true)
		if dropped > 0:
			var pts := 10 * dropped * (dropped + 1)
			add_score(pts, centre(cell.x, cell.y) + Vector2(0, 16), PINK)
			if dropped >= 8:
				popup("AVALANCHE!", Vector2(VW * 0.5, 150), PINK, 1.4)
			sfx("bonus", 1.0, -2.0)
		_check_extra()
	else:
		shots_left -= 1
		if shots_left <= 0:
			_press()
	if _empty():
		var bonus := 1000 * level
		add_score(bonus, Vector2(VW * 0.5, 140), GREEN)
		popup("BOARD CLEAR", Vector2(VW * 0.5, 120), WHITE, 2.0)
		sfx("win")
		_check_extra()
		state = "clear"
		state_t = 2.4
		return
	if _too_low():
		_lose()
		return
	state = "aim"


## The bubbles of one colour joined to (r, c).
func _group(r: int, c: int) -> Array:
	var col := at(r, c)
	var out: Array = [Vector2i(r, c)]
	var seen := {Vector2i(r, c): true}
	var k := 0
	while k < out.size():
		var cur_c: Vector2i = out[k]
		k += 1
		for nb in neighbours(cur_c.x, cur_c.y):
			var n: Vector2i = nb
			if not seen.has(n) and valid(n.x, n.y) and grid[gi(n.x, n.y)] == col:
				seen[n] = true
				out.append(n)
	return out


## Drops every bubble no longer hanging from the ceiling; returns how many.
func _drop_loose(show: bool) -> int:
	var seen := PackedByteArray()
	seen.resize(ROWS * COLS)
	var q: Array = []
	for c in row_len(0):
		if grid[gi(0, c)] != 0:
			seen[gi(0, c)] = 1
			q.append(Vector2i(0, c))
	var k := 0
	while k < q.size():
		var cell: Vector2i = q[k]
		k += 1
		for nb in neighbours(cell.x, cell.y):
			var n: Vector2i = nb
			if valid(n.x, n.y) and seen[gi(n.x, n.y)] == 0 and grid[gi(n.x, n.y)] != 0:
				seen[gi(n.x, n.y)] = 1
				q.append(n)
	var n_drop := 0
	for r in ROWS:
		for c in row_len(r):
			if grid[gi(r, c)] != 0 and seen[gi(r, c)] == 0:
				if show:
					_burst(Vector2i(r, c), false)
				grid[gi(r, c)] = 0
				n_drop += 1
	return n_drop


func _burst(cell: Vector2i, pop: bool) -> void:
	var p := centre(cell.x, cell.y)
	var v := Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-60.0, -10.0) if not pop else rng.randf_range(-30.0, 10.0))
	falling.append({"p": p, "v": v, "c": grid[gi(cell.x, cell.y)], "pop": pop, "life": 0.35 if pop else 1.4})


func _move_falling(dt: float) -> void:
	for f in falling:
		f.p = (f.p as Vector2) + (f.v as Vector2) * dt
		f.v = (f.v as Vector2) + Vector2(0, 0 if bool(f.pop) else 520) * dt
		f.life = float(f.life) - dt
	falling = falling.filter(func(f: Dictionary) -> bool: return float(f.life) > 0.0)


## The ceiling presses down a row.
func _press() -> void:
	presses += 1
	top += RH
	shots_left = press_every()
	sfx("thrust", 0.7, 0.0)
	if not reduced:
		shake(2.0, 0.25)
	popup("PRESS!", Vector2(VW * 0.5, top - 6.0), RED, 1.0)


func _empty() -> bool:
	for v in grid:
		if v != 0:
			return false
	return true


func _too_low() -> bool:
	for r in range(ROWS - 1, -1, -1):
		for c in row_len(r):
			if grid[gi(r, c)] != 0:
				return centre(r, c).y + R > DANGER_Y
	return false


func _lose() -> void:
	lives -= 1
	state = "dead"
	state_t = 2.0
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
	flash(Color(1.0, 0.4, 0.5), 0.25)
	for r in ROWS:
		for c in row_len(r):
			if grid[gi(r, c)] != 0:
				_burst(Vector2i(r, c), false)
	grid.fill(0)


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 60), GREEN, 1.5)


## Where a bubble fired at angle a would end up: the cell, or (-1, -1).
## Also returns the path's corner points in path (for the aiming guide).
func trace(a: float, path: Array = []) -> Vector2i:
	var p := LAUNCH
	var v := Vector2(sin(a), -cos(a)) * 5.0
	path.append(p)
	for k in 160:
		p += v
		if p.x < FX0 + R:
			p.x = 2.0 * (FX0 + R) - p.x
			v.x = absf(v.x)
			path.append(p)
		elif p.x > FX1 - R:
			p.x = 2.0 * (FX1 - R) - p.x
			v.x = -absf(v.x)
			path.append(p)
		if p.y <= top + R or _touching(p):
			path.append(p)
			return snap(p)
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Looks along 41 angles (three each step, while it "thinks"), traces where
## each would land, and rates the spot: a pop and what it drops score most,
## then sitting by its own colour, then staying high. A little noise, a
## moment to think and turning the launcher at key speed keep it beatable.
var _scan := 0
var _best_a := 0.0
var _best_v := -1.0e9
var _swap_v := -1.0e9
var _swap_a := 0.0
var _plan_t := 0.0
var _scanned_for := -1
var _shots := 0


func bot(inp: ArcadeInput) -> void:
	if state != "aim":
		_scan = 0
		return
	if _scanned_for != _shots_fired():
		_scanned_for = _shots_fired()
		_scan = 0
		_best_v = -1.0e9
		_swap_v = -1.0e9
		_plan_t = 0.25 + rng.randf() * 0.3
	if _scan < 41:
		for k in 3:
			if _scan >= 41:
				break
			var a := -1.25 + 2.5 * float(_scan) / 40.0
			var v := _rate(a, cur) + rng.randf() * 3.0
			if v > _best_v:
				_best_v = v
				_best_a = a
			var sv := _rate(a, nxt) + rng.randf() * 3.0 - 2.0
			if sv > _swap_v:
				_swap_v = sv
				_swap_a = a
			_scan += 1
		return
	if _swap_v > _best_v + 4.0:
		inp.b = true
		inp.b_just = true
		_best_v = _swap_v
		_best_a = _swap_a
		_swap_v = -1.0e9
		return
	_plan_t -= STEP
	var want := _best_a
	if absf(want - aim) > 0.02:
		inp.dir = Vector2(signf(want - aim), 0)
		return
	if _plan_t <= 0.0:
		inp.a = true
		inp.a_just = true


func _shots_fired() -> int:
	return popped * 1000 + presses * 100 + shots_left + level * 100000 + lives * 7


func _rate(a: float, col: int) -> float:
	var cell := trace(a)
	if cell.x < 0:
		return -100.0
	grid[gi(cell.x, cell.y)] = col
	var group := _group(cell.x, cell.y)
	var v := 0.0
	if group.size() >= 3:
		v += 10.0 * float(group.size())
		# What would drop: count bubbles not hanging once the group is gone.
		var saved: Array = []
		for g in group:
			var gc: Vector2i = g
			saved.append(grid[gi(gc.x, gc.y)])
			grid[gi(gc.x, gc.y)] = 0
		v += 12.0 * float(_count_loose())
		for i in group.size():
			var gc2: Vector2i = group[i]
			grid[gi(gc2.x, gc2.y)] = saved[i]
	else:
		v += 3.0 * float(group.size() - 1)
		var rocks := 0
		for nb in neighbours(cell.x, cell.y):
			var n: Vector2i = nb
			if at(n.x, n.y) == ROCK:
				rocks += 1
		v -= float(rocks)
		v -= float(cell.x) * 0.8
	grid[gi(cell.x, cell.y)] = 0
	return v


func _count_loose() -> int:
	var seen := PackedByteArray()
	seen.resize(ROWS * COLS)
	var q: Array = []
	for c in row_len(0):
		if grid[gi(0, c)] != 0:
			seen[gi(0, c)] = 1
			q.append(Vector2i(0, c))
	var k := 0
	while k < q.size():
		var cell: Vector2i = q[k]
		k += 1
		for nb in neighbours(cell.x, cell.y):
			var n: Vector2i = nb
			if valid(n.x, n.y) and seen[gi(n.x, n.y)] == 0 and grid[gi(n.x, n.y)] != 0:
				seen[gi(n.x, n.y)] = 1
				q.append(n)
	var n_loose := 0
	for i in grid.size():
		if grid[i] != 0 and seen[i] == 0:
			n_loose += 1
	return n_loose


# ---------------------------------------------------------------- drawing
class BoardArt extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.06))
		var r := RandomNumberGenerator.new()
		r.seed = 2424
		for k in 60:
			var p := Vector2(r.randf() * VW, r.randf() * VH)
			draw_rect(Rect2(p, Vector2.ONE * (0.6 + r.randf() * 0.8)), Color(0.7, 0.75, 1.0, 0.15 + r.randf() * 0.35))
		draw_rect(Rect2(FX0, CEIL0, FX1 - FX0, VH - CEIL0), Color(0.05, 0.04, 0.12, 0.85))
		for x in [FX0, FX1]:
			draw_line(Vector2(x, CEIL0 - 4.0), Vector2(x, VH), Color(0.45, 0.8, 1.0, 0.2), 5.0)
			draw_line(Vector2(x, CEIL0 - 4.0), Vector2(x, VH), Color(0.55, 0.85, 1.0, 0.85), 1.5)
		# The line the cluster mustn't cross.
		var y := DANGER_Y
		var xx := FX0 + 2.0
		while xx < FX1 - 2.0:
			draw_line(Vector2(xx, y), Vector2(minf(xx + 6.0, FX1 - 2.0), y), Color(1.0, 0.35, 0.45, 0.5), 1.0)
			xx += 10.0


func draw_game() -> void:
	_draw_ceiling()
	for r in ROWS:
		for c in row_len(r):
			var v := grid[gi(r, c)]
			if v != 0:
				draw_bubble(centre(r, c), v, R, 1.0)
	for f in falling:
		var a := clampf(float(f.life) * 3.0, 0.0, 1.0)
		if bool(f.pop):
			var grow := 1.0 + (0.35 - float(f.life)) * 2.0
			draw_arc(f.p as Vector2, R * grow, 0.0, TAU, 20, Color(COLORS[int(f.c)], a), 2.0)
		else:
			draw_bubble(f.p as Vector2, int(f.c), R, a)
	if not shot.is_empty():
		draw_bubble(shot.p as Vector2, int(shot.c), R, 1.0)
	_draw_launcher()
	_draw_hud()


func _draw_ceiling() -> void:
	var shaking := shots_left == 1 and not reduced and state == "aim"
	var jig := Vector2(sin(t * 40.0) * 0.8, 0) if shaking else Vector2.ZERO
	var plate := Rect2(Vector2(FX0, CEIL0 - 6.0) + jig, Vector2(FX1 - FX0, top - CEIL0 + 6.0))
	draw_rect(plate, Color(0.16, 0.14, 0.26))
	draw_rect(Rect2(plate.position.x, plate.end.y - 3.0, plate.size.x, 3.0), Color(0.85, 0.45, 1.0, 0.85))
	var xx := FX0 + 10.0
	while xx < FX1:
		draw_circle(Vector2(xx, plate.end.y - 8.0) + jig, 1.4, Color(0.6, 0.6, 0.8))
		xx += 22.0


## One bubble: a glassy ball in its colour with its own mark (so colour isn't
## the only clue); rocks are grey and cracked.
func draw_bubble(p: Vector2, v: int, rad: float, a: float) -> void:
	var c: Color = COLORS[v]
	draw_circle(p, rad, Color(c.darkened(0.45), a))
	draw_circle(p + Vector2(-0.8, -0.8), rad * 0.85, Color(c, a))
	draw_circle(p + Vector2(-rad * 0.35, -rad * 0.4), rad * 0.28, Color(1, 1, 1, 0.6 * a))
	var m := Color(c.darkened(0.55), 0.85 * a)
	var s := rad * 0.32
	match v:
		1:
			draw_circle(p + Vector2(0.5, 1.0), s * 0.7, m)
		2:
			draw_arc(p + Vector2(0.5, 1.0), s, 0.0, TAU, 14, m, 1.5)
		3:
			draw_line(p + Vector2(-s, 1.0), p + Vector2(s, 1.0), m, 1.6)
			draw_line(p + Vector2(0, 1.0 - s), p + Vector2(0, 1.0 + s), m, 1.6)
		4:
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, 1.0 - s), p + Vector2(s, 1.0 + s * 0.8), p + Vector2(-s, 1.0 + s * 0.8)]), m)
		5:
			draw_rect(Rect2(p + Vector2(-s * 0.8, 1.0 - s * 0.8), Vector2(s, s) * 1.6), m, false, 1.5)
		6:
			for k in 3:
				var ang := PI * float(k) / 3.0
				draw_line(p + Vector2(0, 1) - Vector2.from_angle(ang) * s, p + Vector2(0, 1) + Vector2.from_angle(ang) * s, m, 1.3)
		ROCK:
			draw_line(p + Vector2(-s, -s), p + Vector2(0, 0), m, 1.4)
			draw_line(p, p + Vector2(s * 0.6, s), m, 1.4)
			draw_line(p, p + Vector2(s, -s * 0.3), m, 1.4)
	draw_arc(p, rad, 0.0, TAU, 24, Color(c.lightened(0.4), 0.7 * a), 1.0)


func _draw_launcher() -> void:
	# The aiming guide (in play, while aiming).
	if state == "aim" or state == "intro":
		var path: Array = []
		trace(aim, path)
		var left := 150.0
		var dot_t := 0.0 if reduced else fmod(t * 30.0, 10.0)
		for i in range(1, path.size()):
			var a: Vector2 = path[i - 1]
			var b: Vector2 = path[i]
			var seg := a.distance_to(b)
			var d := 10.0 - dot_t
			while d < seg and left > 0.0:
				draw_circle(a.lerp(b, d / seg), 1.3, Color(1, 1, 1, 0.55 * left / 150.0))
				d += 10.0
				left -= 10.0
			if left <= 0.0:
				break
	# The launcher: a little saucer turret.
	var dir := Vector2(sin(aim), -cos(aim))
	draw_line(LAUNCH, LAUNCH + dir * 24.0, Color(0.55, 0.85, 1.0, 0.3), 7.0)
	draw_line(LAUNCH, LAUNCH + dir * 24.0, Color(0.75, 0.92, 1.0), 3.0)
	draw_colored_polygon(PackedVector2Array([LAUNCH + Vector2(-26, 14), LAUNCH + Vector2(-16, 4), LAUNCH + Vector2(16, 4), LAUNCH + Vector2(26, 14)]), Color(0.35, 0.3, 0.55))
	draw_rect(Rect2(LAUNCH + Vector2(-26, 14), Vector2(52, 3)), Color(0.85, 0.45, 1.0))
	if state == "aim" or state == "intro":
		draw_bubble(LAUNCH, cur, R, 1.0)
	# The next bubble, and the shots left before the press.
	text("NEXT", Vector2(FX0 + 22.0, 287), 6, Color(0.7, 0.8, 1.0), 0.5, false)
	draw_bubble(Vector2(FX0 + 22.0, 303), nxt, R * 0.8, 1.0)
	for k in press_every():
		var lit := k < shots_left
		var p := Vector2(FX1 - 40.0 + float(k % 5) * 8.0, 290.0 + float(k / 5) * 8.0)
		draw_circle(p, 2.4, Color(0.4, 0.9, 1.0) if lit else Color(1.0, 0.3, 0.35, 0.5))
	if state == "aim" and idle_t > AUTO_SECS - 3.0:
		text(str(ceili(AUTO_SECS - idle_t)), LAUNCH + Vector2(0, -30), 12, RED, 0.5)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(8, 12), 12, CYAN)
	for k in mini(lives, 5):
		draw_circle(Vector2(100.0 + 10.0 * float(k), 12.0), 3.5, Color(0.4, 0.9, 1.0))
	text("LEVEL %d" % level, Vector2(162, 12), 8, WHITE, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 12), 7, GOLD, 1.0, false)
	if state == "intro":
		text("LEVEL %d" % level, Vector2(VW * 0.5, 200), 16, WHITE, 0.5)
		text("AIM AND FIRE", Vector2(VW * 0.5, 220), 8, GOLD, 0.5, false)

extends ArcadeGame
## Gloop's Maze Munch (maze chase style). Gloop, a hungry green blob, slurps
## stardust through a space station's corridors while four Void Wraiths hunt
## him, each in its own way. Energy cores turn the wraiths pale for a few
## seconds so Gloop can gobble them and send their eyes back to the reactor.
## Clear every speck of stardust to reach the next sector. The stations, the
## characters and the wraiths' habits are this game's own.

const VW := 240.0
const VH := 320.0
const W := 21
const H := 25
const CELL := 11.0
const OX := 4.5
const OY := 24.0
const START := Vector2(10, 12)
const DOOR := Vector2i(10, 8)
const ABOVE_DOOR := Vector2(10, 7)
const TUNNEL_ROW := 9

## The stations, drawn as left halves (columns 0-10) and mirrored. Checked by
## the tests: no dead ends, every corridor reachable, one wrap tunnel.
## '#' wall, '.' stardust, 'o' energy core, ' ' open, '-' reactor door, 'H' reactor.
const MAZES := [
	["###########", "#o...##....", "#.##.##.###", "#.#.......#", "#.#.##.##.#", "#.........#",
	 "##.###.#.##", "##.#...#...", "##.#.#####-", "  ...#HHHHH", "##.#.#HHHHH", "##.#.######",
	 "##.#.......", "#....##.###", "#.##.#....#", "#.#..#.##.#", "#.#.##.##..", "#.........#",
	 "###.#.###.#", "#...#...#..", "#.#####.#.#", "#.......#.#", "#.#.#.#...#", "#o..#...#..",
	 "###########"],
	["###########", "#o........#", "#.###.###.#", "#.#...#....", "#.#.#.#.#.#", "#...#...#..",
	 "###.###.#.#", "###.....#..", "###.#.####-", "  ..#.#HHHH", "###.#.#HHHH", "###.#.#####",
	 "#...#......", "#.#.#.###.#", "#.#.......#", "#.###.#.#.#", "#.....#.#..", "#.###.#.###",
	 "#...#.....#", "###.#.###.#", "#o..#.#....", "#.###.#.#.#", "#.#...#.#.#", "#...#...#..",
	 "###########"],
]
const DIRS := [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]
const BONUS_NAMES := ["Comet Cookie", "Moon Cheese", "Star Fruit", "Rocket Pop", "Nebula Jelly", "Space Donut", "Galaxy Gem", "Golden Saucer"]
const BONUS_PTS := [100, 300, 500, 700, 1000, 2000, 3000, 5000]
const EXTRA_LIFE := 10000

var grid: Array = []              # rows of the current maze (full width)
var dots := PackedByteArray()     # 0 none, 1 stardust, 2 energy core
var dots_left := 0
var dots_total := 0
var eaten := 0
var gloop := {}                   # p: Vector2 (tile units), d: Vector2i, want: Vector2i, mouth
var wraiths: Array = []
var mode := "scatter"
var mode_t := 0.0
var mode_i := 0
var fright_t := 0.0
var chain := 0
var ready_t := 0.0
var dying := 0.0
var clear_t := 0.0
var freeze_t := 0.0
var bonus_t := 0.0
var bonus_given := 0
var next_extra := EXTRA_LIFE
var wraiths_eaten := 0
var _art: Node2D = null
var _flit_t := 0.0
var _flit_off := Vector2i.ZERO
var _bot_dir := Vector2i.ZERO


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)       # the maze art (a cached child) paints it


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "SECTOR %d" % level]


func over_line() -> String:
	return "%d specks of stardust  ·  %d wraiths gobbled  ·  sector %d" % [eaten, wraiths_eaten, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	eaten = 0
	wraiths_eaten = 0
	next_extra = EXTRA_LIFE
	if _art == null:
		_art = MazeArt.new()
		_art.g = self
		_art.show_behind_parent = true
		add_child(_art)
	_load_maze()


func _load_maze() -> void:
	var half: Array = MAZES[(level - 1) % MAZES.size()]
	grid.clear()
	for row: String in half:
		grid.append(row + row.substr(0, 10).reverse())
	dots.resize(W * H)
	dots_left = 0
	for y in H:
		for x in W:
			var ch: String = grid[y][x]
			var v := 1 if ch == "." else (2 if ch == "o" else 0)
			dots[y * W + x] = v
			if v > 0:
				dots_left += 1
	dots_total = dots_left
	bonus_given = 0
	bonus_t = 0.0
	clear_t = 0.0
	_start_positions()
	if _art:
		_art.queue_redraw()


func _start_positions() -> void:
	gloop = {"p": START, "d": Vector2i(-1, 0), "want": Vector2i(-1, 0), "mouth": 0.0}
	wraiths = [
		_wraith("Drift", Color(0.7, 0.45, 1.0), ABOVE_DOOR, "out", 0.0, Vector2i(W - 3, -2)),
		_wraith("Snare", Color(0.25, 0.95, 0.85), Vector2(10, 9.5), "home", 1.0, Vector2i(2, -2)),
		_wraith("Flit", Color(1.0, 0.8, 0.25), Vector2(8.5, 9.5), "home", 4.0, Vector2i(0, H + 1)),
		_wraith("Lurk", Color(1.0, 0.45, 0.45), Vector2(11.5, 9.5), "home", 7.0, Vector2i(W - 1, H + 1)),
	]
	mode = "scatter"
	mode_t = 0.0
	mode_i = 0
	fright_t = 0.0
	ready_t = 2.0
	dying = 0.0
	freeze_t = 0.0
	_bot_dir = Vector2i.ZERO


func _wraith(n: String, c: Color, at: Vector2, st: String, release: float, corner: Vector2i) -> Dictionary:
	return {"name": n, "c": c, "p": at, "d": Vector2i(-1, 0), "st": st, "home": at, "release": release, "fright": false, "corner": corner}


# ---------------------------------------------------------------- the maze
func tile(c: Vector2i) -> String:
	if c.y < 0 or c.y >= H:
		return "#"
	return String(grid[c.y][posmod(c.x, W)])


func gloop_open(c: Vector2i) -> bool:
	var ch := tile(c)
	return ch != "#" and ch != "-" and ch != "H"


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(posmod(roundi(p.x), W), roundi(p.y))


func dot_at(c: Vector2i) -> int:
	if c.y < 0 or c.y >= H:
		return 0
	return dots[c.y * W + posmod(c.x, W)]


func _speeds() -> Dictionary:
	var k := minf(float(level - 1), 6.0)
	return {"gloop": 7.0 + 0.15 * k, "wraith": 6.4 + 0.2 * k, "fright": 4.0, "tunnel": 3.5, "eyes": 14.0}


func _fright_secs() -> float:
	return maxf(7.0 - float(level - 1), 2.0)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	gloop.mouth = float(gloop.mouth) + dt
	if inp.turn != Vector2i.ZERO:
		gloop.want = inp.turn
	elif inp.dir4 != Vector2i.ZERO:
		gloop.want = inp.dir4
	if clear_t > 0.0:
		clear_t -= dt
		if int(clear_t * 4.0) != int((clear_t + dt) * 4.0) and _art:
			_art.queue_redraw()
		if clear_t <= 0.0:
			level += 1
			_load_maze()
		return
	if dying > 0.0:
		dying -= dt
		if dying <= 0.0:
			if lives <= 0:
				game_over()
			else:
				_start_positions()
		return
	if ready_t > 0.0:
		ready_t -= dt
		return
	if freeze_t > 0.0:
		freeze_t -= dt
		return
	# Scatter and chase take turns (the wraiths turn round at each change).
	if fright_t > 0.0:
		fright_t -= dt
		if fright_t <= 0.0:
			for w in wraiths:
				w.fright = false
	else:
		mode_t += dt
		var plan := [6.0, 20.0, 6.0, 20.0, 4.0] if level < 3 else [4.0, 22.0, 3.0, 25.0, 2.0]
		if mode_i < plan.size() and mode_t >= float(plan[mode_i]):
			mode_t = 0.0
			mode_i += 1
			mode = "chase" if mode_i % 2 == 1 else "scatter"
			for w in wraiths:
				if String(w.st) == "out":
					w.d = -Vector2i(w.d)
	if bonus_t > 0.0:
		bonus_t -= dt
	_flit_t -= dt
	if _flit_t <= 0.0:
		_flit_t = 3.0
		_flit_off = Vector2i(rng.randi_range(-5, 5), rng.randi_range(-5, 5))
	var sp := _speeds()
	_move_gloop(float(sp.gloop) * dt)
	_eat()
	if clear_t > 0.0:
		return
	for w in wraiths:
		_move_wraith(w, dt, sp)
	_collide()


func _move_gloop(dist: float) -> void:
	var guard := 0
	while dist > 0.0001 and guard < 6:
		guard += 1
		var p: Vector2 = gloop.p
		var d: Vector2i = gloop.d
		var want: Vector2i = gloop.want
		var c := Vector2i(roundi(p.x), roundi(p.y))
		if absf(p.x - c.x) < 0.001 and absf(p.y - c.y) < 0.001:
			p = Vector2(c)
			if want != Vector2i.ZERO and gloop_open(c + want):
				d = want
			elif not gloop_open(c + d):
				d = Vector2i.ZERO
			gloop.d = d
			if d == Vector2i.ZERO:
				gloop.p = p
				return
			var stp := minf(dist, 1.0)
			p += Vector2(d) * stp
			dist -= stp
		else:
			if want == -d and d != Vector2i.ZERO:
				d = want
				gloop.d = d
			var to_c := _to_center(p, d)
			var stp2 := minf(dist, to_c)
			p += Vector2(d) * stp2
			dist -= stp2
		gloop.p = _wrap(p)


func _to_center(p: Vector2, d: Vector2i) -> float:
	if d.x > 0:
		return ceilf(p.x - 0.0005) - p.x if ceilf(p.x - 0.0005) > p.x else 1.0
	if d.x < 0:
		return p.x - floorf(p.x + 0.0005) if floorf(p.x + 0.0005) < p.x else 1.0
	if d.y > 0:
		return ceilf(p.y - 0.0005) - p.y if ceilf(p.y - 0.0005) > p.y else 1.0
	if d.y < 0:
		return p.y - floorf(p.y + 0.0005) if floorf(p.y + 0.0005) < p.y else 1.0
	return 0.0


func _wrap(p: Vector2) -> Vector2:
	if p.x < -0.5:
		p.x += W
	elif p.x > W - 0.5:
		p.x -= W
	return p


func _eat() -> void:
	var c := _cell(gloop.p)
	if Vector2(gloop.p).distance_to(Vector2(roundi(gloop.p.x), roundi(gloop.p.y))) > 0.4:
		return
	var v := dot_at(c)
	if v > 0:
		dots[c.y * W + c.x] = 0
		dots_left -= 1
		eaten += 1
		if v == 1:
			add_score(10)
			sfx("eat", 1.0 + 0.12 * float(eaten % 2), -6.0)
		else:
			add_score(50, _px(Vector2(c)) + Vector2(0, -8), CYAN)
			sfx("powerup")
			fright_t = _fright_secs()
			chain = 0
			for w in wraiths:
				if String(w.st) == "out":
					w.fright = true
					w.d = -Vector2i(w.d)
				elif String(w.st) in ["home", "leave"]:
					w.fright = true
		var done := dots_total - dots_left
		if (done == 70 or done == 170) and bonus_given < 2:
			bonus_given += 1
			bonus_t = 9.5
		_check_extra()
		if dots_left == 0:
			clear_t = 2.2
			add_score(0)
			sfx("level")
	# The bonus treat below the reactor.
	if bonus_t > 0.0 and Vector2(gloop.p).distance_to(START) < 0.5:
		var pts: int = BONUS_PTS[mini(level - 1, BONUS_PTS.size() - 1)]
		add_score(pts, _px(START) + Vector2(0, -8), PINK)
		popup(String(BONUS_NAMES[mini(level - 1, BONUS_NAMES.size() - 1)]).to_upper(), _px(START) + Vector2(0, 10), PINK, 1.2)
		bonus_t = 0.0
		sfx("bonus")
		_check_extra()


func _check_extra() -> void:
	if score >= next_extra:
		next_extra += EXTRA_LIFE * 2
		lives += 1
		sfx("extra")
		popup("EXTRA GLOOP!", Vector2(VW * 0.5, 160), GREEN, 1.5)


func _move_wraith(w: Dictionary, dt: float, sp: Dictionary) -> void:
	match String(w.st):
		"home":
			w.release = float(w.release) - dt
			var hp: Vector2 = w.home
			w.p = Vector2(hp.x, hp.y + 0.25 * sin(t * 6.0 + hp.x))
			if float(w.release) <= 0.0:
				w.st = "leave"
		"leave":
			var p: Vector2 = w.p
			var spd := 3.0 * dt
			if absf(p.x - 10.0) > 0.01:
				p.x = move_toward(p.x, 10.0, spd)
			else:
				p.y = move_toward(p.y, ABOVE_DOOR.y, spd)
			w.p = p
			if p.distance_to(ABOVE_DOOR) < 0.01:
				w.p = ABOVE_DOOR
				w.st = "out"
				w.d = Vector2i(-1, 0) if rng.randf() < 0.5 else Vector2i(1, 0)
		"enter":
			var p2: Vector2 = w.p
			p2.y = move_toward(p2.y, 9.5, 8.0 * dt)
			w.p = p2
			if p2.y >= 9.49:
				w.st = "leave"
				w.fright = false
		"out", "eaten":
			var speed: float = sp.wraith
			if String(w.st) == "eaten":
				speed = sp.eyes
			elif w.fright:
				speed = sp.fright
			if roundi(float(w.p.y)) == TUNNEL_ROW and (float(w.p.x) < 4.5 or float(w.p.x) > 15.5) and String(w.st) != "eaten":
				speed = sp.tunnel
			_advance_wraith(w, speed * dt)


func _advance_wraith(w: Dictionary, dist: float) -> void:
	var guard := 0
	while dist > 0.0001 and guard < 6:
		guard += 1
		var p: Vector2 = w.p
		var d: Vector2i = w.d
		var c := Vector2i(roundi(p.x), roundi(p.y))
		if absf(p.x - c.x) < 0.001 and absf(p.y - c.y) < 0.001:
			p = Vector2(c)
			if String(w.st) == "eaten" and p.distance_to(ABOVE_DOOR) < 0.01:
				w.p = p
				w.st = "enter"
				return
			d = _choose(w, c)
			w.d = d
			var stp := minf(dist, 1.0)
			p += Vector2(d) * stp
			dist -= stp
		else:
			var stp2 := minf(dist, _to_center(p, d))
			p += Vector2(d) * stp2
			dist -= stp2
		w.p = _wrap(p)


## At a crossing: never straight back (unless it must); frightened wraiths
## wander at random, the others take the way that gets closest to their target.
func _choose(w: Dictionary, c: Vector2i) -> Vector2i:
	var back := -Vector2i(w.d)
	var opts: Array = []
	for dir: Vector2i in DIRS:
		if dir == back:
			continue
		if gloop_open(c + dir):
			opts.append(dir)
	if opts.is_empty():
		return back
	if w.fright and String(w.st) == "out":
		return opts[rng.randi() % opts.size()]
	var target := _target(w)
	var best: Vector2i = opts[0]
	var bd := INF
	for dir: Vector2i in opts:
		var n := c + dir
		var dd := Vector2(n - target).length_squared()
		if dd < bd:
			bd = dd
			best = dir
	return best


## Each wraith's own habit.
func _target(w: Dictionary) -> Vector2i:
	if String(w.st) == "eaten":
		return Vector2i(ABOVE_DOOR)
	if mode == "scatter":
		return w.corner
	var g := _cell(gloop.p)
	match String(w.name):
		"Drift":
			return g                                         # straight for Gloop
		"Snare":
			return g + Vector2i(gloop.d) * 3                 # where Gloop is heading
		"Flit":
			return g + _flit_off                             # near Gloop, never quite on him
		"Lurk":
			# Guards the energy core nearest Gloop; pounces when he's close.
			if _cell(w.p).distance_to(g) < 5.0:
				return g
			var best := g
			var bd := INF
			for y in H:
				for x in W:
					if dots[y * W + x] == 2:
						var dd := Vector2(x - g.x, y - g.y).length_squared()
						if dd < bd:
							bd = dd
							best = Vector2i(x, y)
			return best
	return g


func _collide() -> void:
	var gp: Vector2 = gloop.p
	for w in wraiths:
		if String(w.st) != "out":
			continue
		var wp: Vector2 = w.p
		var dx := absf(wp.x - gp.x)
		dx = minf(dx, W - dx)
		if dx + absf(wp.y - gp.y) > 0.7:
			continue
		if w.fright:
			w.fright = false
			w.st = "eaten"
			chain += 1
			wraiths_eaten += 1
			var pts := 100 * int(pow(2, chain))
			add_score(pts, _px(wp) + Vector2(0, -8), CYAN)
			freeze_t = 0.45
			sfx("hit", 0.8 + 0.15 * float(chain))
			_check_extra()
		else:
			lives -= 1
			dying = 1.8
			sfx("die")
			if not reduced:
				shake(2.5, 0.4)
			return


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Heads for the nearest stardust (or a pale wraith) along a path that keeps
## clear of the dangerous wraiths; with no safe path, runs from the closest one.
func bot(inp: ArcadeInput) -> void:
	if dying > 0.0 or clear_t > 0.0:
		return
	var p: Vector2 = gloop.p
	var c := Vector2i(roundi(p.x), roundi(p.y))
	if p.distance_to(Vector2(c)) > 0.45:
		return
	c = Vector2i(posmod(c.x, W), c.y)
	var danger := {}
	for w in wraiths:
		if String(w.st) != "out" or w.fright:
			continue
		var wc := _cell(w.p)
		_mark(danger, wc, 3 if level < 4 else 4)
	var dir := _bfs_dir(c, danger)
	if dir == Vector2i.ZERO:
		dir = _flee_dir(c)
	if dir != Vector2i.ZERO and dir != _bot_dir:
		inp.turn = dir
	_bot_dir = dir
	inp.dir4 = dir


func _mark(danger: Dictionary, from: Vector2i, depth: int) -> void:
	var frontier := [from]
	danger[from] = true
	for k in depth:
		var nxt: Array = []
		for cc: Vector2i in frontier:
			for dir: Vector2i in DIRS:
				var n := Vector2i(posmod(cc.x + dir.x, W), cc.y + dir.y)
				if gloop_open(n) and not danger.has(n):
					danger[n] = true
					nxt.append(n)
		frontier = nxt


func _bfs_dir(start: Vector2i, danger: Dictionary) -> Vector2i:
	var first := {}
	var q: Array = []
	for dir: Vector2i in DIRS:
		var n := Vector2i(posmod(start.x + dir.x, W), start.y + dir.y)
		if gloop_open(n) and not danger.has(n):
			first[n] = dir
			q.append(n)
	var head := 0
	while head < q.size():
		var cc: Vector2i = q[head]
		head += 1
		if dot_at(cc) > 0 or (bonus_t > 0.0 and cc == Vector2i(START)) or _pale_at(cc):
			return first[cc]
		for dir: Vector2i in DIRS:
			var n := Vector2i(posmod(cc.x + dir.x, W), cc.y + dir.y)
			if gloop_open(n) and not danger.has(n) and not first.has(n):
				first[n] = first[cc]
				q.append(n)
	return Vector2i.ZERO


func _pale_at(c: Vector2i) -> bool:
	if fright_t < 1.5:
		return false
	for w in wraiths:
		if w.fright and String(w.st) == "out" and _cell(w.p) == c:
			return true
	return false


func _flee_dir(c: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	var bd := -1.0
	for dir: Vector2i in DIRS:
		var n := Vector2i(posmod(c.x + dir.x, W), c.y + dir.y)
		if not gloop_open(n):
			continue
		var near := INF
		for w in wraiths:
			if String(w.st) == "out" and not w.fright:
				near = minf(near, Vector2(n).distance_to(Vector2(w.p)))
		if near > bd:
			bd = near
			best = dir
	return best


# ---------------------------------------------------------------- drawing
func _px(p: Vector2) -> Vector2:
	return Vector2(OX + (p.x + 0.5) * CELL, OY + (p.y + 0.5) * CELL)


func draw_game() -> void:
	if _art:
		var off := Vector2.ZERO
		if _shake > 0.0 and not reduced:
			off = Vector2(sin(t * 91.0), cos(t * 73.0)) * _shake_amt * (_shake / 0.3)
		_art.position = off
	# Stardust and energy cores.
	var pulse := 0.5 + 0.5 * sin(t * 8.0)
	for y in H:
		for x in W:
			var v := dots[y * W + x]
			if v == 0:
				continue
			var at := _px(Vector2(x, y))
			if v == 1:
				draw_rect(Rect2(at - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color(1.0, 0.92, 0.7))
			else:
				draw_circle(at, 4.6, Color(CYAN, 0.18 + 0.15 * pulse))
				draw_circle(at, 3.0, Color(0.6, 1.0, 1.0))
				draw_circle(at + Vector2(-0.8, -0.8), 1.0, Color.WHITE)
	# Bonus treat.
	if bonus_t > 0.0 and (bonus_t > 2.0 or int(bonus_t * 6.0) % 2 == 0):
		_treat(_px(START), mini(level - 1, BONUS_PTS.size() - 1))
	# Wraiths.
	for w in wraiths:
		_draw_wraith(w)
	# Gloop.
	_draw_gloop()
	# Score bar.
	draw_rect(Rect2(0, 0, VW, 20), Color(0, 0, 0, 0.6))
	text(UiKit.num(score), Vector2(6, 10), 11, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 10), 9, GOLD, 0.5)
	text("SECTOR %d" % level, Vector2(VW - 6, 10), 9, VIOLET, 1.0)
	# Lives and treats at the bottom.
	for k in mini(lives - 1, 6):
		_gloop_icon(Vector2(12 + 14 * k, 310), 4.5)
	for k in mini(level, 6):
		_treat(Vector2(VW - 12 - 14 * k, 310), mini(level - 1 - k, BONUS_PTS.size() - 1), 0.8)
	if ready_t > 0.0 and dying <= 0.0:
		text("READY!", _px(START) + Vector2(0, 1), 11, GOLD, 0.5)
	if clear_t > 0.0:
		text("SECTOR CLEAR!", Vector2(VW * 0.5, _px(START).y), 13, CYAN, 0.5)


func _draw_gloop() -> void:
	var at := _px(gloop.p)
	var d: Vector2i = gloop.d
	var face := Vector2(d) if d != Vector2i.ZERO else Vector2(-1, 0)
	var r := 5.0
	if dying > 0.0:
		# Gloop melts into a puddle.
		var k := clampf(1.0 - dying / 1.8, 0.0, 1.0)
		draw_colored_polygon(_blob(at + Vector2(0, k * 3.0), r * (1.0 + k * 0.6), r * (1.0 - k * 0.75)), Color(0.35, 0.95, 0.45))
		return
	# A wobbly blob of a body.
	var body := PackedVector2Array()
	for k in 20:
		var a := TAU * float(k) / 20.0
		var wob := 1.0 + (0.0 if reduced else 0.07 * sin(t * 10.0 + float(k) * 1.7))
		body.append(at + Vector2(cos(a) * r * 1.08, sin(a) * r * 0.95) * wob)
	draw_circle(at, r + 2.2, Color(GREEN, 0.15))
	draw_colored_polygon(body, Color(0.35, 0.95, 0.45))
	draw_circle(at + Vector2(-1.8, -1.8), 1.2, Color(1, 1, 1, 0.55))
	# A round slurping mouth on the side he's heading (it opens and closes).
	var open := 0.35 + 0.65 * absf(sin(float(gloop.mouth) * 12.0)) if d != Vector2i.ZERO else 0.3
	var side := Vector2(-face.y, face.x)
	var mc := at + face * 2.4
	var mouth := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		mouth.append(mc + side * cos(a) * 2.6 + face * sin(a) * 1.9 * open)
	draw_colored_polygon(mouth, Color(0.12, 0.25, 0.12))
	if open > 0.6:
		draw_circle(mc + face * 0.4, 0.9, Color(1.0, 0.45, 0.6))
	# One eye on a stalk, looking ahead.
	var stalk := at + Vector2(-face.x * 1.2, -r - 2.0)
	draw_line(at + Vector2(0, -r + 1.5), stalk, Color(0.3, 0.8, 0.4), 1.2)
	draw_circle(stalk, 2.1, Color.WHITE)
	draw_circle(stalk + face * 0.8, 1.0, Color(0.05, 0.1, 0.05))


func _blob(at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 20:
		var a := TAU * float(k) / 20.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _gloop_icon(at: Vector2, r: float) -> void:
	var pts := PackedVector2Array([at])
	for k in 13:
		var a := PI + 0.5 + (TAU - 1.0) * float(k) / 12.0
		pts.append(at + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(0.35, 0.95, 0.45))
	draw_circle(at + Vector2(0, -r - 1.0), 1.3, Color.WHITE)


## A Void Wraith: a horned wisp of flame, head up, tapering to a swaying tip.
func _draw_wraith(w: Dictionary) -> void:
	var at := _px(w.p)
	var st := String(w.st)
	var d: Vector2i = w.d
	var look := Vector2(d) if d != Vector2i.ZERO else Vector2(0, 1)
	var eyes_only := st == "eaten" or st == "enter"
	if not eyes_only:
		var c: Color = w.c
		if w.fright:
			var late := fright_t < 2.0 and int(fright_t * 5.0) % 2 == 0
			c = Color(0.95, 0.95, 1.0) if late else Color(0.55, 0.65, 1.0)
		var sway := 0.0 if reduced else sin(t * 7.0 + at.x * 0.3) * 1.6
		var head := at + Vector2(0, -1.2)
		var pts := PackedVector2Array()
		for k in 13:
			var a := PI + PI * float(k) / 12.0
			pts.append(head + Vector2(cos(a), sin(a)) * 4.6)
		pts.append(head + Vector2(4.2, 2.6))
		pts.append(at + Vector2(1.6 + sway * 0.5, 4.6))
		pts.append(at + Vector2(sway, 7.0))
		pts.append(at + Vector2(-1.6 + sway * 0.5, 4.6))
		pts.append(head + Vector2(-4.2, 2.6))
		draw_circle(head, 6.4, Color(c, 0.15))
		# Little horns.
		draw_colored_polygon(PackedVector2Array([head + Vector2(-3.6, -2.4), head + Vector2(-2.0, -3.9), head + Vector2(-4.6, -5.6)]), c.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([head + Vector2(3.6, -2.4), head + Vector2(2.0, -3.9), head + Vector2(4.6, -5.6)]), c.darkened(0.2))
		draw_colored_polygon(pts, c)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-1.2, 3.5), at + Vector2(1.2, 3.5), at + Vector2(sway * 0.8, 6.0)]), c.lightened(0.35))
		if w.fright:
			draw_polyline(PackedVector2Array([head + Vector2(-2.6, 1.6), head + Vector2(-1.3, 0.8), head + Vector2(0, 1.6), head + Vector2(1.3, 0.8), head + Vector2(2.6, 1.6)]), Color(0.2, 0.2, 0.4), 0.8)
			draw_circle(head + Vector2(-1.7, -1.0), 0.8, Color(0.2, 0.2, 0.4))
			draw_circle(head + Vector2(1.7, -1.0), 0.8, Color(0.2, 0.2, 0.4))
			return
	# Slanted glowing eyes (all that's left of a gobbled wraith).
	var hp := at + Vector2(0, -1.2)
	for sx: float in [-1.0, 1.0]:
		var e := hp + Vector2(sx * 1.9, -0.6)
		var eye := PackedVector2Array([e + Vector2(-1.5 * sx, -0.9), e + Vector2(1.5 * sx, 0.2), e + Vector2(0.4 * sx, 1.2), e + Vector2(-1.4 * sx, 0.6)])
		draw_colored_polygon(eye, Color.WHITE)
		draw_circle(e + look * 0.6, 0.7, Color(0.1, 0.0, 0.2))


func _treat(at: Vector2, kind: int, k := 1.0) -> void:
	match kind:
		0:  # Comet Cookie
			draw_circle(at, 4.0 * k, Color(0.85, 0.6, 0.3))
			for c: Vector2 in [Vector2(-1.5, -1), Vector2(1.2, 0.8), Vector2(0.5, -2)]:
				draw_circle(at + c * k, 0.7 * k, Color(0.35, 0.2, 0.1))
			draw_line(at + Vector2(3, -3) * k, at + Vector2(6, -6) * k, Color(CYAN, 0.8), 1.0)
		1:  # Moon Cheese
			draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 3) * k, at + Vector2(4, 3) * k, at + Vector2(3, -3) * k]), GOLD)
			draw_circle(at + Vector2(1, 1) * k, 0.8 * k, Color(0.8, 0.6, 0.1))
		2:  # Star Fruit
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + TAU * float(i) / 10.0
				pts.append(at + Vector2(cos(a), sin(a)) * (4.5 if i % 2 == 0 else 2.0) * k)
			draw_colored_polygon(pts, Color(1.0, 0.9, 0.3))
		3:  # Rocket Pop
			draw_rect(Rect2(at + Vector2(-2, -4) * k, Vector2(4, 6) * k), RED)
			draw_rect(Rect2(at + Vector2(-2, -1) * k, Vector2(4, 2) * k), WHITE)
			draw_line(at + Vector2(0, 2) * k, at + Vector2(0, 5) * k, Color(0.8, 0.7, 0.5), 1.0)
		4:  # Nebula Jelly
			draw_circle(at, 3.8 * k, Color(PINK, 0.85))
			draw_circle(at + Vector2(-1, -1) * k, 1.2 * k, Color(1, 1, 1, 0.7))
		5:  # Space Donut
			draw_arc(at, 3.2 * k, 0.0, TAU, 16, Color(1.0, 0.6, 0.8), 2.4 * k)
		6:  # Galaxy Gem
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4.5) * k, at + Vector2(4, 0) * k, at + Vector2(0, 4.5) * k, at + Vector2(-4, 0) * k]), CYAN)
		_:  # Golden Saucer
			draw_colored_polygon(PackedVector2Array([at + Vector2(-5, 1) * k, at + Vector2(5, 1) * k, at + Vector2(3, 3) * k, at + Vector2(-3, 3) * k]), GOLD)
			draw_circle(at + Vector2(0, 0) * k, 2.4 * k, Color(1.0, 0.95, 0.6))


## The station walls: neon outlines around every block, drawn once per maze.
func draw_maze(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, VW, VH), INK)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for k in 70:
		ci.draw_rect(Rect2(Vector2(r.randf() * VW, r.randf() * VH), Vector2.ONE * (0.5 + r.randf())), Color(0.7, 0.75, 1.0, 0.2 + 0.3 * r.randf()))
	var flash := clear_t > 0.0 and int(clear_t * 4.0) % 2 == 0
	var col := Color(1, 1, 1) if flash else (Color(0.3, 0.55, 1.0) if (level - 1) % 2 == 0 else Color(0.85, 0.35, 0.95))
	var inset := 2.2
	for y in H:
		for x in W:
			if tile(Vector2i(x, y)) != "#":
				continue
			var tl := Vector2(OX + x * CELL, OY + y * CELL)
			ci.draw_rect(Rect2(tl, Vector2(CELL, CELL)), Color(col.darkened(0.82), 0.9))
			# An edge wherever the wall meets an open corridor, joined neatly at
			# corners: trimmed at an outer corner, stretched at an inner one.
			var cen := tl + Vector2(CELL, CELL) * 0.5
			for dir: Vector2i in DIRS:
				var n := Vector2i(x, y) + dir
				if _solid(n):
					continue
				var tan := Vector2i(-dir.y, dir.x)
				var ends := [0.0, 0.0]
				for e in 2:
					var sgn := -1 if e == 0 else 1
					var along := Vector2i(x, y) + tan * sgn
					if not _solid(along):
						ends[e] = -inset
					elif _solid(along + dir):
						ends[e] = inset
				var mid := cen + Vector2(dir) * (CELL * 0.5 - inset)
				var a := mid - Vector2(tan) * (CELL * 0.5 + float(ends[0]))
				var b := mid + Vector2(tan) * (CELL * 0.5 + float(ends[1]))
				ci.draw_line(a, b, Color(col, 0.25), 3.0)
				ci.draw_line(a, b, col, 1.1)
	# The reactor (wraith home) and its door.
	var h0 := Vector2(OX + 6 * CELL, OY + 9 * CELL)
	var hr := Rect2(h0 + Vector2(CELL * 0.5, 1), Vector2(CELL * 8.0, CELL * 2.0 - 2.0))
	ci.draw_rect(hr, Color(0.25, 0.05, 0.3, 0.55))
	ci.draw_rect(hr, Color(PINK, 0.7), false, 1.0)
	var dp := Vector2(OX + DOOR.x * CELL, OY + DOOR.y * CELL)
	ci.draw_rect(Rect2(dp + Vector2(0, CELL * 0.55), Vector2(CELL, 2.0)), Color(1.0, 0.6, 0.9))


func _solid(c: Vector2i) -> bool:
	if c.x < 0 or c.x >= W:
		return c.y != TUNNEL_ROW
	var ch := tile(c)
	return ch == "#" or ch == "H"


## Walls and background in their own canvas item: drawn once per maze.
class MazeArt extends Node2D:
	var g: Node2D = null

	func _draw() -> void:
		if g:
			g.call("draw_maze", self)

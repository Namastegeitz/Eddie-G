extends ArcadeGame
## Gem Fall (falling-block puzzle style). Columns of three crystals drop into a
## well: slide them, cycle their order and set them down. Three or more of one
## kind in a line (across, down or slanting) shatter; what was above falls, and
## any line that makes is a chain worth more. Every 50 crystals a Nova column
## comes, and it shatters every crystal of the kind it lands on. The crystals,
## the Nova and the well are this game's own.

const VW := 240.0
const VH := 320.0
const COLS := 6
const ROWS := 16                   # rows 0-2 hidden above the well, 3-15 seen
const HID := 3
const CS := 20.0                   # cell size
const WELL := Vector2(14, 44)      # top-left corner of the first seen row
const NOVA := 7
const LOCK_MOVES := 3              # moves that restart the lock wait, per column
const CLEAR_SECS := 0.45
const DROP_SECS := 0.14            # the pause while crystals above a clear fall
const DAS := 0.17                  # held left/right: the first repeat after this
const ARR := 0.06                  # ... then one column each time
const PER_LEVEL := 40              # crystals shattered for each level
const NOVA_EVERY := 50
const SPAWN_COL := 2
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
## Crystal kinds 1-6 (index 0 unused): each has its own colour and cut.
const COLORS := [Color(0, 0, 0), Color(1.0, 0.32, 0.42), Color(0.35, 0.92, 0.45), Color(0.35, 0.6, 1.0),
	Color(1.0, 0.82, 0.25), Color(0.82, 0.42, 1.0), Color(0.3, 0.95, 0.95)]

var grid := PackedByteArray()
var marked := PackedByteArray()    # crystals shattering now
var piece: Array = [1, 2, 3]       # top to bottom
var next_piece: Array = [1, 2, 3]
var pcol := SPAWN_COL
var prow := HID - 1                # the bottom crystal's row
var fall_t := 0.0
var lock_t := 0.0
var lock_moves := 0
var state := "intro"               # intro / fall / clear / drop / end
var state_t := 0.0
var chain := 0
var best_chain := 0
var gems := 0                      # crystals shattered
var to_nova := NOVA_EVERY
var pieces := 0                    # columns dealt so far
var bits: Array = []               # shards from shattered crystals {p, v, c, life}
var _hold_dir := 0
var _hold_t := 0.0
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


## Transparent: WellArt (drawn behind) paints the backdrop and the well.
func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LEVEL %d" % level, "GEMS %d" % gems]


func over_line() -> String:
	return "level %d  ·  %d crystals  ·  best chain %d" % [level, gems, best_chain]


static func idx(c: int, r: int) -> int:
	return r * COLS + c


static func cell_pos(c: int, r: int) -> Vector2:
	return WELL + Vector2(float(c) * CS, float(r - HID) * CS)


## Kinds of crystal dealt: five on the first two levels, then six.
func kinds() -> int:
	return 5 if level <= 2 else 6


## Seconds a resting column waits before it sets (shorter as levels go up).
func lock_secs() -> float:
	return maxf(0.45 - 0.012 * float(level - 1), 0.22)


## Seconds a column takes to fall one row.
func fall_secs() -> float:
	return maxf(0.8 * pow(0.85, float(level - 1)), 0.05)


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 1
	grid = PackedByteArray()
	grid.resize(COLS * ROWS)
	marked = PackedByteArray()
	marked.resize(COLS * ROWS)
	gems = 0
	to_nova = NOVA_EVERY
	chain = 0
	best_chain = 0
	pieces = 0
	bits.clear()
	if art == null:
		art = WellArt.new()
		art.show_behind_parent = true
		add_child(art)
	next_piece = _deal()
	_spawn()
	state = "intro"
	state_t = 1.2


func _deal() -> Array:
	if to_nova <= 0:
		to_nova += NOVA_EVERY
		return [NOVA, NOVA, NOVA]
	var k := kinds()
	return [1 + rng.randi() % k, 1 + rng.randi() % k, 1 + rng.randi() % k]


func _spawn() -> void:
	piece = next_piece
	next_piece = _deal()
	pcol = SPAWN_COL
	prow = HID - 1
	fall_t = 0.0
	lock_t = 0.0
	lock_moves = 0
	pieces += 1
	state = "fall"
	if not fits(pcol, prow):
		_end()


## Whether the column fits with its bottom crystal at (c, r).
func fits(c: int, r: int) -> bool:
	if c < 0 or c >= COLS or r >= ROWS:
		return false
	for k in 3:
		var rr := r - k
		if rr >= 0 and grid[idx(c, rr)] != 0:
			return false
	return true


## The row the column would come to rest on, dropped from where it is.
func landing_row() -> int:
	var r := prow
	while fits(pcol, r + 1):
		r += 1
	return r


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	match state:
		"intro":
			state_t -= dt
			if state_t <= 0.0:
				state = "fall"
		"fall":
			_control(dt, inp)
			if state == "fall":
				_gravity(dt, inp)
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				_shatter()
		"drop":
			state_t -= dt
			if state_t <= 0.0:
				collapse(grid)
				_resolve()
		"end":
			state_t -= dt
			if state_t <= 0.0:
				game_over()


func _control(dt: float, inp: ArcadeInput) -> void:
	# Left and right: a press (or swipe) moves a column; held, it repeats.
	var dx := inp.turn.x
	var held := inp.dir4.x
	if held != 0 and held == _hold_dir:
		_hold_t += dt
		if _hold_t >= DAS:
			_hold_t -= ARR
			dx = held
	else:
		_hold_dir = held
		_hold_t = 0.0
	if dx != 0 and fits(pcol + dx, prow):
		pcol += dx
		sfx("step", 1.4, -6.0)
		_lock_wait()
	# Cycle: A, Up or a tap (the bottom crystal goes to the top).
	if inp.a_just or inp.turn.y < 0 or inp.tap:
		piece = [piece[2], piece[0], piece[1]]
		sfx("blip", 1.5, -4.0)
		_lock_wait()
	# Set it down: B, or a swipe down (a held Down only speeds the fall).
	if inp.b_just or (inp.turn.y > 0 and inp.dir4.y <= 0):
		var r := landing_row()
		if r > prow:
			add_score(2 * (r - prow))
		prow = r
		_lock()


## Moving a resting column gives it a little longer before it sets.
func _lock_wait() -> void:
	if not fits(pcol, prow + 1) and lock_moves < LOCK_MOVES:
		lock_t = 0.0
		lock_moves += 1


func _gravity(dt: float, inp: ArcadeInput) -> void:
	var soft := inp.dir4.y > 0
	var secs := fall_secs()
	if soft:
		secs = minf(secs, 0.035)
	if fits(pcol, prow + 1):
		lock_t = 0.0
		fall_t += dt
		if fall_t >= secs:
			fall_t = 0.0
			prow += 1
			if soft:
				add_score(1)
	else:
		fall_t = 0.0
		lock_t += dt
		if lock_t >= lock_secs() or (soft and lock_t >= 0.12):
			_lock()


func _lock() -> void:
	for k in 3:
		var r := prow - 2 + k
		if r >= 0:
			grid[idx(pcol, r)] = piece[k]
	sfx("hit", 1.3, -3.0)
	chain = 0
	if int(piece[0]) == NOVA:
		_nova()
	else:
		_resolve()


## A Nova shatters itself and every crystal of the kind it landed on.
func _nova() -> void:
	marked.fill(0)
	var kind := grid[idx(pcol, prow + 1)] if prow + 1 < ROWS else 0
	for i in grid.size():
		if grid[i] == NOVA or (kind != 0 and grid[i] == kind):
			marked[i] = 1
	sfx("warp", 1.0)
	if not reduced:
		flash(Color(1.0, 0.95, 0.8), 0.3)
	_start_clear(true)


## Looks for lines; shatters them (a chain if this isn't the first), or deals
## the next column once all is still.
func _resolve() -> void:
	if lines(grid, marked) == 0:
		chain = 0
		for i in HID * COLS:
			if grid[i] != 0:
				_end()
				return
		_spawn()
		return
	_start_clear(false)


func _start_clear(nova: bool) -> void:
	chain += 1
	best_chain = maxi(best_chain, chain)
	var n := 0
	var crystals := 0
	var mid := Vector2.ZERO
	for i in marked.size():
		if marked[i] == 0:
			continue
		n += 1
		if grid[i] != NOVA:
			crystals += 1
		mid += cell_pos(i % COLS, i / COLS) + Vector2(CS, CS) * 0.5
	mid /= float(maxi(n, 1))
	var pts := crystals * (20 if nova else 10) * chain * level
	if pts > 0:
		add_score(pts, mid, GOLD if chain == 1 else PINK)
	if chain >= 2:
		popup("CHAIN x%d" % chain, Vector2(WELL.x + CS * 3.0, mid.y - 14.0), PINK, 1.2)
	sfx("pop", 1.0 + 0.12 * float(chain - 1))
	gems += crystals
	to_nova -= crystals
	while gems >= level * PER_LEVEL:
		level += 1
		popup("LEVEL %d" % level, Vector2(VW * 0.5, 30), GREEN, 1.6)
		sfx("level")
	state = "clear"
	state_t = CLEAR_SECS


func _shatter() -> void:
	for i in marked.size():
		if marked[i] == 0:
			continue
		var g := grid[i]
		var p := cell_pos(i % COLS, i / COLS) + Vector2(CS, CS) * 0.5
		var c: Color = WHITE if g == NOVA else COLORS[g]
		for k in (1 if reduced else 4):
			var a := rng.randf() * TAU
			bits.append({"p": p, "v": Vector2.from_angle(a) * rng.randf_range(30.0, 90.0) + Vector2(0, -40), "c": c, "life": 0.6})
		grid[i] = 0
	marked.fill(0)
	state = "drop"
	state_t = DROP_SECS


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) + Vector2(0, 220) * dt
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


## The well is full: the crystals dim from the top down, then the game ends.
func _end() -> void:
	state = "end"
	state_t = 1.6
	sfx("die")
	if not reduced:
		shake(2.5, 0.4)


## Marks every line of three or more alike (across, down, both slants) in mark;
## returns how many crystals it marked.
static func lines(gr: PackedByteArray, mark: PackedByteArray) -> int:
	mark.fill(0)
	for r in ROWS:
		for c in COLS:
			var g := gr[r * COLS + c]
			if g == 0 or g == NOVA:
				continue
			for dv in DIRS:
				var d: Vector2i = dv
				var pc := c - d.x
				var pr := r - d.y
				if pc >= 0 and pc < COLS and pr >= 0 and pr < ROWS and gr[pr * COLS + pc] == g:
					continue
				var n := 1
				var cc := c + d.x
				var rr := r + d.y
				while cc >= 0 and cc < COLS and rr >= 0 and rr < ROWS and gr[rr * COLS + cc] == g:
					n += 1
					cc += d.x
					rr += d.y
				if n >= 3:
					for k in n:
						mark[(r + d.y * k) * COLS + c + d.x * k] = 1
	var total := 0
	for v in mark:
		total += v
	return total


## Lets every crystal fall to rest on the one below.
static func collapse(gr: PackedByteArray) -> void:
	for c in COLS:
		var w := ROWS - 1
		for r in range(ROWS - 1, -1, -1):
			var g := gr[r * COLS + c]
			if g != 0:
				gr[r * COLS + c] = 0
				gr[w * COLS + c] = g
				w -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Tries every column and order for the column it holds: drops it on a copy of
## the well, plays out the shattering and chains, and weighs the points against
## how high and lumpy the well gets (and how many alike neighbours it leaves,
## for later). A little noise in that weighing, a moment to think and one move
## at a time keep it beatable; as the falls speed up it runs out of time.
var _plan_for := -1
var _plan_col := SPAWN_COL
var _plan_cycles := 0
var _think_t := 0.0
var _act_t := 0.0


func bot(inp: ArcadeInput) -> void:
	if state != "fall":
		return
	if _plan_for != pieces:
		_plan_for = pieces
		_think_t = 0.3 + rng.randf() * 0.25
		_bot_choose()
	if _think_t > 0.0:
		_think_t -= STEP
		return
	_act_t -= STEP
	if _act_t > 0.0:
		return
	if _plan_cycles > 0:
		inp.a = true
		inp.a_just = true
		_plan_cycles -= 1
		_act_t = 0.13
		return
	if pcol != _plan_col:
		var d := signi(_plan_col - pcol)
		inp.turn = Vector2i(d, 0)
		inp.dir4 = Vector2i(d, 0)
		_act_t = 0.11
		return
	inp.b = true
	inp.b_just = true


func _bot_choose() -> void:
	var best := -1.0e9
	var options: Array = []
	var p: Array = piece.duplicate()
	for cyc in 3:
		for c in COLS:
			if not _reachable(c):
				continue
			var v := _bot_value(c, p) + rng.randf() * 14.0
			options.append([v, c, cyc])
			if int(p[0]) == NOVA:
				pass
		p = [p[2], p[0], p[1]]
		if int(piece[0]) == NOVA:
			break
	if options.is_empty():
		_plan_col = pcol
		_plan_cycles = 0
		return
	options.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var pick: Array = options[0]
	if options.size() > 2 and rng.randf() < 0.15:
		pick = options[1 + rng.randi() % 2]
	_plan_col = int(pick[1])
	_plan_cycles = int(pick[2])


func _reachable(c: int) -> bool:
	var step := signi(c - pcol)
	var cc := pcol
	while cc != c:
		cc += step
		if not fits(cc, prow):
			return false
	return true


func _bot_value(c: int, p: Array) -> float:
	var g := grid.duplicate()
	var r := HID - 1
	while r + 1 < ROWS and g[idx(c, r + 1)] == 0:
		r += 1
	var pts := 0.0
	if int(p[0]) == NOVA:
		var kind := g[idx(c, r + 1)] if r + 1 < ROWS else 0
		if kind == 0:
			return -50.0
		var n := 0
		for i in g.size():
			if g[i] == kind:
				n += 1
				g[i] = 0
		collapse(g)
		pts += float(n) * 4.0
	else:
		for k in 3:
			var rr := r - 2 + k
			if rr >= 0:
				g[idx(c, rr)] = p[k]
	var mark := PackedByteArray()
	mark.resize(g.size())
	var ch := 0
	while true:
		var n := lines(g, mark)
		if n == 0:
			break
		ch += 1
		pts += float(n) * 3.0 * float(ch)
		for i in g.size():
			if mark[i] != 0:
				g[i] = 0
		collapse(g)
	# How the well looks afterwards.
	var tallest := 0
	var sum := 0
	var hs: Array = []
	for cc in COLS:
		var h := 0
		for rr in ROWS:
			if g[idx(cc, rr)] != 0:
				h = ROWS - rr
				break
		hs.append(h)
		tallest = maxi(tallest, h)
		sum += h
	var lumpy := 0
	for cc in COLS - 1:
		lumpy += absi(int(hs[cc]) - int(hs[cc + 1]))
	var pairs := 0
	for rr in ROWS:
		for cc in COLS:
			var v := g[idx(cc, rr)]
			if v == 0:
				continue
			for dv in DIRS:
				var d: Vector2i = dv
				var c2 := cc + d.x
				var r2 := rr + d.y
				if c2 >= 0 and c2 < COLS and r2 >= 0 and r2 < ROWS and g[idx(c2, r2)] == v:
					pairs += 1
	var value := pts * 10.0 + float(pairs) * 2.0 - float(sum) * 0.6 - float(lumpy) * 1.2
	value -= float(tallest * tallest) * 0.25
	if int(hs[SPAWN_COL]) > ROWS - HID - 4:
		value -= 200.0
	if tallest > ROWS - HID:
		value -= 1000.0
	return value


# ---------------------------------------------------------------- drawing
class WellArt extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.015, 0.05))
		var r := RandomNumberGenerator.new()
		r.seed = 2323
		for k in 70:
			var p := Vector2(r.randf() * VW, r.randf() * VH)
			draw_rect(Rect2(p, Vector2.ONE * (0.6 + r.randf() * 0.8)), Color(0.7, 0.75, 1.0, 0.2 + r.randf() * 0.4))
		# The well: a dark glass shaft with faint column lines.
		var well := Rect2(WELL, Vector2(COLS, ROWS - HID) * CS)
		draw_rect(well, Color(0.04, 0.035, 0.1, 0.95))
		for c in range(1, COLS):
			var x := WELL.x + float(c) * CS
			draw_line(Vector2(x, WELL.y), Vector2(x, well.end.y), Color(0.4, 0.5, 1.0, 0.07), 1.0)
		draw_rect(well.grow(2.0), Color(0.4, 0.7, 1.0, 0.18), false, 5.0)
		draw_rect(well.grow(1.0), Color(0.55, 0.85, 1.0, 0.85), false, 1.5)
		# The side panel boxes.
		var nb := Rect2(150, 52, 76, 86)
		draw_rect(nb, Color(0.06, 0.05, 0.13, 0.9))
		draw_rect(nb, Color(0.85, 0.45, 1.0, 0.7), false, 1.2)
		var sb := Rect2(150, 150, 76, 150)
		draw_rect(sb, Color(0.06, 0.05, 0.13, 0.9))
		draw_rect(sb, Color(0.4, 0.8, 1.0, 0.5), false, 1.0)


func draw_game() -> void:
	var dim := 0.0
	if state == "end":
		dim = clampf(1.0 - state_t / 1.4, 0.0, 1.0)
	# Danger: the well glows red when crystals near the top.
	var top := ROWS
	for i in grid.size():
		if grid[i] != 0:
			top = i / COLS
			break
	if top < HID + 3 and state != "end":
		var a := 0.25 if reduced else 0.15 + 0.15 * sin(t * 8.0)
		draw_rect(Rect2(WELL, Vector2(COLS, ROWS - HID) * CS).grow(2.0), Color(1.0, 0.2, 0.25, a), false, 3.0)
	# Settled crystals.
	for r in range(HID, ROWS):
		for c in COLS:
			var g := grid[idx(c, r)]
			if g == 0:
				continue
			var lit := 0.0
			if state == "clear" and marked[idx(c, r)] != 0:
				lit = 0.75 if reduced else 0.5 + 0.5 * absf(sin(t * 22.0))
			var gone := dim > 0.0 and float(r - HID) / float(ROWS - HID) < dim
			draw_gem(cell_pos(c, r) + Vector2(CS, CS) * 0.5, g, CS * 0.46, lit, gone)
	# The column in play, and where it would land.
	if state == "fall" or state == "intro":
		var lr := landing_row()
		if lr > prow:
			for k in 3:
				var rr := lr - 2 + k
				if rr >= HID:
					var gp := cell_pos(pcol, rr)
					draw_rect(Rect2(gp + Vector2(2, 2), Vector2(CS - 4, CS - 4)), Color(1, 1, 1, 0.12), false, 1.0)
		for k in 3:
			var rr := prow - 2 + k
			if rr >= HID:
				draw_gem(cell_pos(pcol, rr) + Vector2(CS, CS) * 0.5, int(piece[k]), CS * 0.46, 0.0, false)
	for b in bits:
		var bp: Vector2 = b.p
		var bc: Color = b.c
		var s := 2.2
		draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -s), bp + Vector2(s, s), bp + Vector2(-s, s)]), Color(bc, clampf(float(b.life) * 2.0, 0.0, 1.0)))
	_draw_panel()
	if state == "intro":
		text("READY", Vector2(WELL.x + CS * 3.0, 150), 16, WHITE, 0.5)


## One crystal: a cut per kind (so colour isn't the only clue), a light facet
## and a bright rim. lit whitens it (shattering); gone greys it (game end).
func draw_gem(at: Vector2, g: int, rad: float, lit: float, gone: bool) -> void:
	var c: Color = Color(1, 1, 1) if g == NOVA else COLORS[g]
	if g == NOVA and not reduced:
		c = Color.from_hsv(fmod(t * 0.6, 1.0), 0.55, 1.0)
	if gone:
		c = Color(0.3, 0.3, 0.38)
	c = c.lerp(WHITE, lit)
	var pts := PackedVector2Array()
	match g:
		1:  # rhombus
			pts = PackedVector2Array([at + Vector2(0, -rad), at + Vector2(rad * 0.8, 0), at + Vector2(0, rad), at + Vector2(-rad * 0.8, 0)])
		2:  # hexagon
			for k in 6:
				pts.append(at + Vector2.from_angle(PI / 6.0 + TAU * float(k) / 6.0) * rad * 0.95)
		3:  # round brilliant
			for k in 10:
				pts.append(at + Vector2.from_angle(TAU * float(k) / 10.0) * rad * 0.92)
		4:  # square cut
			var q := rad * 0.78
			pts = PackedVector2Array([at + Vector2(-q, -q), at + Vector2(q, -q), at + Vector2(q, q), at + Vector2(-q, q)])
		5:  # triangle
			pts = PackedVector2Array([at + Vector2(0, -rad), at + Vector2(rad * 0.95, rad * 0.75), at + Vector2(-rad * 0.95, rad * 0.75)])
		6:  # octagon
			for k in 8:
				pts.append(at + Vector2.from_angle(PI / 8.0 + TAU * float(k) / 8.0) * rad * 0.95)
		_:  # the Nova: a four-point star
			for k in 8:
				var rr := rad if k % 2 == 0 else rad * 0.42
				pts.append(at + Vector2.from_angle(-PI * 0.5 + TAU * float(k) / 8.0) * rr)
	if g == NOVA and not gone:
		draw_circle(at, rad * 1.15, Color(c, 0.22))
		c = c.lerp(WHITE, 0.45)
	draw_colored_polygon(pts, Color(c.darkened(0.35), 1.0))
	# The facet: the upper part of the shape, lighter.
	var facet := PackedVector2Array()
	for p in pts:
		facet.append(at + (p - at) * 0.62 + Vector2(-1.0, -1.5))
	draw_colored_polygon(facet, c)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-rad * 0.35, -rad * 0.45), at + Vector2(-rad * 0.05, -rad * 0.5), at + Vector2(-rad * 0.3, -rad * 0.15)]), Color(1, 1, 1, 0.75))
	var rim := pts.duplicate()
	rim.append(pts[0])
	draw_polyline(rim, c.lightened(0.45), 1.0)


func _draw_panel() -> void:
	text(UiKit.num(score), Vector2(8, 14), 12, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 8.0, 14), 8, GOLD, 1.0, false)
	text("NEXT", Vector2(188, 62), 8, VIOLET, 0.5, false)
	for k in 3:
		draw_gem(Vector2(188, 82 + float(k) * 19.0), int(next_piece[k]), 8.6, 0.0, false)
	text("LEVEL", Vector2(188, 164), 7, Color(0.7, 0.8, 1.0), 0.5, false)
	text(str(level), Vector2(188, 180), 13, WHITE, 0.5)
	text("CRYSTALS", Vector2(188, 202), 7, Color(0.7, 0.8, 1.0), 0.5, false)
	text(str(gems), Vector2(188, 217), 11, GREEN, 0.5)
	text("NOVA IN", Vector2(188, 240), 7, Color(0.7, 0.8, 1.0), 0.5, false)
	text(str(maxi(to_nova, 0)), Vector2(188, 255), 11, VIOLET, 0.5)
	text("BEST CHAIN", Vector2(188, 276), 7, Color(0.7, 0.8, 1.0), 0.5, false)
	text("x%d" % best_chain, Vector2(188, 290), 11, PINK, 0.5)

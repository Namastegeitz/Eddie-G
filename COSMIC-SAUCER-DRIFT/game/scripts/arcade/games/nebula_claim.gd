extends ArcadeGame
## Nebula Claim (territory claim style). Walk the glowing edges, then draw a
## line out into the dark and back to fence part of it off: the part without
## the storm becomes yours and lights up as nebula. Claim 75 % to clear the
## level. The storm, the sparks, the fuse and the nebulae are this game's own.

const VW := 320.0
const VH := 240.0
const W := 128                     # cells across
const H := 96                      # cells down
const CELL := 2.0
const FIELD := Vector2(32, 42)     # where cell (0, 0) is drawn
const OPEN := 0
const CLAIMED := 1
const TRAIL := 2
const TARGET := 0.75
const EDGE_SPEED := 40.0           # cells a second
const DRAW_SPEED := 30.0
const SLOW_SPEED := 15.0
const FUSE_WAIT := 0.7             # stopped this long while drawing lights the fuse
const FUSE_SPEED := 22.0
const STORM_R := 1.8               # storm points touch within this many cells
const EXTRA_AT := 40000
const PALETTES := [
	[Color(0.1, 0.05, 0.3), Color(0.55, 0.2, 0.8), Color(1.0, 0.45, 0.7), Color(1.0, 0.85, 0.6)],
	[Color(0.02, 0.15, 0.3), Color(0.1, 0.5, 0.8), Color(0.3, 0.95, 0.9), Color(0.9, 1.0, 0.95)],
	[Color(0.25, 0.05, 0.05), Color(0.8, 0.25, 0.1), Color(1.0, 0.65, 0.2), Color(1.0, 0.95, 0.7)],
	[Color(0.05, 0.2, 0.08), Color(0.2, 0.65, 0.35), Color(0.6, 1.0, 0.5), Color(1.0, 1.0, 0.8)],
	[Color(0.15, 0.05, 0.25), Color(0.25, 0.35, 0.9), Color(0.85, 0.5, 1.0), Color(1.0, 0.9, 1.0)],
]

var grid := PackedByteArray()
var edge := PackedByteArray()
var neb := PackedByteArray()       # the nebula picture (RGBA per cell, this level)
var pic := PackedByteArray()       # the field picture as it is now (RGBA per cell)
var me := Vector2i(W / 2, H - 1)
var mdir := Vector2i.ZERO          # the way we're moving (for the drawing)
var acc := 0.0                     # progress to the next cell
var drawing := false
var trail: Array = []              # cells of the line being drawn (Vector2i)
var trail_start := Vector2i.ZERO
var trail_slow := true
var still_t := 0.0                 # stopped while drawing this long
var fuse := -1.0                   # how far the fuse has burned along the trail (-1 none)
var storms: Array = []             # {pos, ang, speed, hist}
var sparks: Array = []             # {cell, dir, hand, acc}
var spark_t := 0.0
var claimed := 0                   # claimed cells inside the frame
var state := "intro"               # intro / play / dead / clear
var state_t := 0.0
var next_extra := EXTRA_AT
var best_pct := 0.0
var why := ""                      # what cost the last life (tests and tuning)
var _sticky := Vector2i.ZERO
var img: Image
var tex: ImageTexture
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


## Transparent: FieldArt (drawn behind) paints the backdrop and the field.
func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "LEVEL %d" % level]


func over_line() -> String:
	return "best claim %d%%  ·  level %d" % [int(best_pct * 100.0), level]


static func gi(c: Vector2i) -> int:
	return c.y * W + c.x


static func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


static func px(c: Vector2) -> Vector2:
	return FIELD + (c + Vector2(0.5, 0.5)) * CELL


static func interior() -> int:
	return (W - 2) * (H - 2)


func cell(c: Vector2i) -> int:
	return grid[gi(c)] if inside(c) else CLAIMED


func is_edge(c: Vector2i) -> bool:
	return inside(c) and edge[gi(c)] == 1


func pct() -> float:
	return float(claimed) / float(interior())


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	best_pct = 0.0
	if art == null:
		art = FieldArt.new()
		art.game = self
		art.show_behind_parent = true
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(art)
	_new_level()


func _new_level() -> void:
	grid = PackedByteArray()
	grid.resize(W * H)
	grid.fill(OPEN)
	for x in W:
		grid[gi(Vector2i(x, 0))] = CLAIMED
		grid[gi(Vector2i(x, H - 1))] = CLAIMED
	for y in H:
		grid[gi(Vector2i(0, y))] = CLAIMED
		grid[gi(Vector2i(W - 1, y))] = CLAIMED
	claimed = 0
	_make_nebula()
	edge = PackedByteArray()
	edge.resize(W * H)
	pic = PackedByteArray()
	pic.resize(W * H * 4)
	_refresh(Vector2i.ZERO, Vector2i(W - 1, H - 1))
	me = Vector2i(W / 2, H - 1)
	mdir = Vector2i.ZERO
	acc = 0.0
	drawing = false
	trail.clear()
	fuse = -1.0
	_sticky = Vector2i.ZERO
	storms.clear()
	for k in (2 if level >= 3 else 1):
		storms.append(_storm(Vector2(W * (0.35 + 0.3 * float(k)), H * 0.4)))
	_reset_sparks()
	spark_t = 0.0
	state = "intro"
	state_t = 1.6


func _storm(at: Vector2) -> Dictionary:
	var hist: Array = []
	for k in 36:
		hist.append(at)
	return {"pos": at, "ang": rng.randf() * TAU, "hist": hist}


func _storm_speed() -> float:
	return minf(20.0 + 2.5 * float(level - 1), 40.0)


func _spark_speed() -> float:
	return minf(16.0 + 1.5 * float(level - 1), 30.0)


func spark_count() -> int:
	return mini(2 + (level - 1) / 2, 5)


func _reset_sparks() -> void:
	sparks.clear()
	var home := spark_home()
	for k in spark_count():
		sparks.append({"cell": home, "dir": Vector2i.LEFT if k % 2 == 0 else Vector2i.RIGHT, "hand": 1 if k % 2 == 0 else -1, "acc": -float(k / 2) * 1.5, "wait": 0.0})


## Where sparks come onto the edge: the edge cell nearest the point opposite you.
func spark_home() -> Vector2i:
	return _nearest_edge(Vector2i(W - 1 - me.x, H - 1 - me.y))


## The nebula picture for this level: two layers of noise through the level's
## palette (the noise images are made natively, then mapped through a table).
func _make_nebula() -> void:
	var n := FastNoiseLite.new()
	n.seed = 7000 + level * 131
	n.frequency = 0.035
	n.fractal_octaves = 4
	var n2 := FastNoiseLite.new()
	n2.seed = 9100 + level * 17
	n2.frequency = 0.09
	var a := n.get_image(W, H).get_data()
	var b := n2.get_image(W, H).get_data()
	var pal: Array = PALETTES[(level - 1) % PALETTES.size()]
	var lut := PackedByteArray()
	lut.resize(256 * 4)
	for k in 256:
		var u := float(k) / 256.0 * 3.0
		var seg := int(u)
		var c: Color = (pal[seg] as Color).lerp(pal[mini(seg + 1, 3)], u - float(seg))
		lut[k * 4] = int(c.r * 255.0)
		lut[k * 4 + 1] = int(c.g * 255.0)
		lut[k * 4 + 2] = int(c.b * 255.0)
		lut[k * 4 + 3] = 255
	neb = PackedByteArray()
	neb.resize(W * H * 4)
	for i in W * H:
		var k := (int(a[i]) * 3 + int(b[i])) >> 2
		var o := i * 4
		var lo := k * 4
		neb[o] = lut[lo]
		neb[o + 1] = lut[lo + 1]
		neb[o + 2] = lut[lo + 2]
		neb[o + 3] = 255


## Works out the edges (claimed cells next to unclaimed ones: you and the sparks
## walk these) and repaints the picture, for the cells from lo to hi and one round them.
func _refresh(lo: Vector2i, hi: Vector2i) -> void:
	lo = Vector2i(maxi(lo.x - 1, 0), maxi(lo.y - 1, 0))
	hi = Vector2i(mini(hi.x + 1, W - 1), mini(hi.y + 1, H - 1))
	for y in range(lo.y, hi.y + 1):
		var up := -W if y > 0 else 0
		var dn := W if y < H - 1 else 0
		for x in range(lo.x, hi.x + 1):
			var i := y * W + x
			var o := i * 4
			if grid[i] != CLAIMED:
				edge[i] = 0
				pic[o + 3] = 0
				continue
			var l := -1 if x > 0 else 0
			var r := 1 if x < W - 1 else 0
			var e := grid[i + up + l] != CLAIMED or grid[i + up] != CLAIMED or grid[i + up + r] != CLAIMED \
				or grid[i + l] != CLAIMED or grid[i + r] != CLAIMED \
				or grid[i + dn + l] != CLAIMED or grid[i + dn] != CLAIMED or grid[i + dn + r] != CLAIMED
			edge[i] = 1 if e else 0
			if e:
				pic[o] = 140
				pic[o + 1] = 255
				pic[o + 2] = 255
				pic[o + 3] = 255
			else:
				pic[o] = neb[o]
				pic[o + 1] = neb[o + 1]
				pic[o + 2] = neb[o + 2]
				pic[o + 3] = 255
	if img == null:
		img = Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, pic)
		tex = ImageTexture.create_from_image(img)
	else:
		img.set_data(W, H, false, Image.FORMAT_RGBA8, pic)
		tex.update(img)
	if art:
		art.queue_redraw()


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	match state:
		"intro":
			_move_storms(dt)
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			_move_me(dt, inp)
			if state != "play":
				return
			_move_storms(dt)
			_move_sparks(dt)
			_fuse(dt)
			_hits()
		"dead":
			_move_storms(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_reset_sparks()
				state = "intro"
				state_t = 1.0
		"clear":
			_move_storms(dt)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_level()


func want_dir(inp: ArcadeInput) -> Vector2i:
	if inp.dir4 != Vector2i.ZERO:
		_sticky = Vector2i.ZERO
		return inp.dir4
	if inp.turn != Vector2i.ZERO:
		_sticky = inp.turn
	return _sticky


func _move_me(dt: float, inp: ArcadeInput) -> void:
	var d := want_dir(inp)
	var slow := inp.a or inp.b
	if d == Vector2i.ZERO:
		mdir = Vector2i.ZERO
		acc = 0.0
		if drawing:
			still_t += dt
		return
	var speed := EDGE_SPEED
	if drawing or cell(me + d) == OPEN:
		speed = SLOW_SPEED if slow else DRAW_SPEED
	acc += speed * dt
	var moved := false
	while acc >= 1.0:
		acc -= 1.0
		if not _step(d, slow):
			acc = 0.0
			_sticky = Vector2i.ZERO
			break
		moved = true
		if state != "play":
			return
	mdir = d if moved or acc > 0.0 else Vector2i.ZERO
	if drawing:
		still_t = 0.0 if moved or acc > 0.0 else still_t + dt
		if moved:
			fuse = -1.0                # moving on puts the fuse out


## One cell in direction d; false if that way is shut.
func _step(d: Vector2i, slow: bool) -> bool:
	var n := me + d
	if not inside(n):
		return false
	var s := grid[gi(n)]
	if drawing:
		if s == TRAIL:
			return false
		if not trail.is_empty() and n == (trail[trail.size() - 2] if trail.size() >= 2 else trail_start):
			return false
		if s == CLAIMED:
			if not is_edge(n):
				return false
			me = n
			_close()
			return true
		me = n
		grid[gi(n)] = TRAIL
		trail.append(n)
		if not slow:
			trail_slow = false
		return true
	if s == CLAIMED:
		if not is_edge(n):
			return false
		me = n
		return true
	# Off the edge into the dark: start a line.
	drawing = true
	trail_start = me
	trail = [n]
	trail_slow = slow
	still_t = 0.0
	fuse = -1.0
	grid[gi(n)] = TRAIL
	me = n
	sfx("blip", 1.3, 0.3)
	return true


## The line reached an edge again: it and everything fenced off from the storms is claimed.
func _close() -> void:
	var lo := Vector2i(W, H)
	var hi := Vector2i(-1, -1)
	for c in trail:
		var cv: Vector2i = c
		grid[gi(cv)] = CLAIMED
		lo = Vector2i(mini(lo.x, cv.x), mini(lo.y, cv.y))
		hi = Vector2i(maxi(hi.x, cv.x), maxi(hi.y, cv.y))
	var got := trail.size()
	var line: Array = trail.duplicate()
	trail.clear()
	drawing = false
	_sticky = Vector2i.ZERO
	fuse = -1.0
	# Mark the storms' areas (they stay dark), then claim every other area the
	# line touches.
	var mark := PackedByteArray()
	mark.resize(W * H)
	for s in storms:
		var sp: Vector2 = s.pos
		var sc := Vector2i(clampi(roundi(sp.x), 1, W - 2), clampi(roundi(sp.y), 1, H - 2))
		if grid[gi(sc)] != OPEN:
			sc = _storm_off_line(s, sc)
		if sc.x >= 0 and mark[gi(sc)] == 0:
			_flood(mark, gi(sc), false)
	var box := [lo, hi]
	for c in line:
		var i := gi(c as Vector2i)
		for k in [i - 1, i + 1, i - W, i + W]:
			var ki: int = k
			if ki >= 0 and ki < W * H and grid[ki] == OPEN and mark[ki] == 0:
				got += _flood(mark, ki, true, box)
	claimed += got
	_refresh(box[0], box[1])
	if not is_edge(me):
		me = _nearest_edge(me)
	var pts := got * (2 if trail_slow else 1)
	add_score(pts, px(Vector2(me)) + Vector2(0, -8), GOLD if trail_slow else CYAN)
	sfx("bonus" if got > 300 else "coin", 1.0, 0.7)
	if not reduced and got > 600:
		flash(Color(1.0, 0.9, 0.7), 0.2)
	best_pct = maxf(best_pct, pct())
	_check_extra()
	# Sparks fenced in by the claim come back on the far side after a while.
	var back := 0
	for sp in sparks:
		if not is_edge(sp.cell):
			sp.cell = spark_home()
			sp.wait = 2.0 + 1.2 * float(back)
			back += 1
	if pct() >= TARGET:
		var extra := int(floor((pct() - TARGET) * 100.0))
		var bonus := 1000 * extra
		if bonus > 0:
			add_score(bonus, Vector2(160, 150), GREEN)
		popup("%d%% CLAIMED" % int(pct() * 100.0), Vector2(160, 125), WHITE, 2.0)
		state = "clear"
		state_t = 2.6
		sfx("win")
		_check_extra()


## Floods the open area (4-way) round cell si, marking it; with claim set it
## claims it instead and grows box ([lo, hi]) round it. Returns its size. The
## frame is always claimed, so an open cell's neighbours are all on the grid.
func _flood(mark: PackedByteArray, si: int, claim: bool, box: Array = []) -> int:
	var stack := PackedInt32Array()
	stack.resize(64)
	var top := 1
	stack[0] = si
	mark[si] = 1
	var n := 0
	var lo: Vector2i = box[0] if claim else Vector2i.ZERO
	var hi: Vector2i = box[1] if claim else Vector2i.ZERO
	while top > 0:
		top -= 1
		var i := stack[top]
		n += 1
		if claim:
			grid[i] = CLAIMED
			var x := i % W
			var y := i / W
			lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
			hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
		if top + 4 > stack.size():
			stack.resize(stack.size() * 2)
		var k := i - 1
		if grid[k] == OPEN and mark[k] == 0:
			mark[k] = 1
			stack[top] = k
			top += 1
		k = i + 1
		if grid[k] == OPEN and mark[k] == 0:
			mark[k] = 1
			stack[top] = k
			top += 1
		k = i - W
		if grid[k] == OPEN and mark[k] == 0:
			mark[k] = 1
			stack[top] = k
			top += 1
		k = i + W
		if grid[k] == OPEN and mark[k] == 0:
			mark[k] = 1
			stack[top] = k
			top += 1
	if claim:
		box[0] = lo
		box[1] = hi
	return n


## A storm sitting on the line just closed (only possible between its checks)
## moves into the bigger open area beside it. Returns its new cell (x -1: none).
func _storm_off_line(s: Dictionary, sc: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bs := -1
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := sc + Vector2i(dx, dy)
			if not inside(c) or grid[gi(c)] != OPEN:
				continue
			var scratch := PackedByteArray()
			scratch.resize(W * H)
			var n := _flood(scratch, gi(c), false)
			if n > bs:
				bs = n
				best = c
	if best.x >= 0:
		_place_storm(s, Vector2(best))
	return best


func _place_storm(s: Dictionary, at: Vector2) -> void:
	s.pos = at
	var hist: Array = s.hist
	for k in hist.size():
		hist[k] = at


## The edge cell nearest from, looking round it in growing squares.
func _nearest_edge(from: Vector2i) -> Vector2i:
	if is_edge(from):
		return from
	for r in range(1, W):
		for k in range(-r, r + 1):
			if is_edge(from + Vector2i(k, -r)):
				return from + Vector2i(k, -r)
			if is_edge(from + Vector2i(k, r)):
				return from + Vector2i(k, r)
			if is_edge(from + Vector2i(-r, k)):
				return from + Vector2i(-r, k)
			if is_edge(from + Vector2i(r, k)):
				return from + Vector2i(r, k)
	return Vector2i(W / 2, 0)


func _move_storms(dt: float) -> void:
	for s in storms:
		var p: Vector2 = s.pos
		var ang: float = s.ang
		ang += rng.randf_range(-1.0, 1.0) * 4.0 * dt
		var v := Vector2.from_angle(ang) * _storm_speed()
		var nxt := p + v * dt
		if not _storm_free(nxt):
			if _storm_free(p + Vector2(-v.x, v.y) * dt):
				ang = PI - ang
			elif _storm_free(p + Vector2(v.x, -v.y) * dt):
				ang = -ang
			else:
				ang += PI
			v = Vector2.from_angle(ang) * _storm_speed()
			nxt = p + v * dt
			if not _storm_free(nxt):
				nxt = p
		s.pos = nxt
		s.ang = ang
		var hist: Array = s.hist
		hist.push_front(nxt)
		hist.pop_back()


func _storm_free(p: Vector2) -> bool:
	var c := Vector2i(roundi(p.x), roundi(p.y))
	if not inside(c):
		return false
	var v := grid[gi(c)]
	return v == OPEN or v == TRAIL


## The points of a storm that can touch things (its head and some of its tail).
func storm_points(s: Dictionary) -> Array:
	var hist: Array = s.hist
	return [hist[0], hist[6], hist[12], hist[18], hist[24], hist[30], hist[35]]


func _move_sparks(dt: float) -> void:
	spark_t += dt
	if spark_t > 25.0 and sparks.size() < spark_count() + 2:
		spark_t = 0.0
		sparks.append({"cell": spark_home(), "dir": Vector2i.LEFT, "hand": 1, "acc": 0.0, "wait": 1.0})
	for sp in sparks:
		if float(sp.wait) > 0.0:
			sp.wait = float(sp.wait) - dt
			continue
		sp.acc = float(sp.acc) + _spark_speed() * dt
		while float(sp.acc) >= 1.0:
			sp.acc = float(sp.acc) - 1.0
			var c: Vector2i = sp.cell
			var d: Vector2i = sp.dir
			var hand: int = sp.hand
			var left := Vector2i(d.y, -d.x) * hand
			var moved := false
			for nd in [left, d, -left]:
				var nv: Vector2i = nd
				if is_edge(c + nv):
					sp.cell = c + nv
					sp.dir = nv
					moved = true
					break
			if not moved:
				if is_edge(c - d):
					sp.cell = c - d
				sp.dir = -d


func _fuse(dt: float) -> void:
	if not drawing:
		return
	if still_t >= FUSE_WAIT:
		if fuse < 0.0:
			fuse = 0.0
			sfx("thrust", 1.6, 0.3)
		fuse += FUSE_SPEED * dt
		if fuse >= float(trail.size()):
			_lose("fuse")


func _hits() -> void:
	var mp := Vector2(me)
	for s in storms:
		for q in storm_points(s):
			var sp: Vector2 = q
			if drawing and sp.distance_squared_to(mp) < STORM_R * STORM_R * 2.0:
				_lose("storm")
				return
			if drawing:
				for c in trail:
					if sp.distance_squared_to(Vector2(c)) < STORM_R * STORM_R:
						_lose("storm line")
						return
	if not drawing:
		for sp in sparks:
			if float(sp.wait) <= 0.0 and Vector2(sp.cell).distance_squared_to(mp) < 2.1:
				_lose("spark")
				return


func _lose(reason: String) -> void:
	if state != "play":
		return
	why = reason
	lives -= 1
	state = "dead"
	state_t = 1.6
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
	flash(Color(1.0, 0.5, 0.6), 0.25)
	# The line is lost; you go back to where it started.
	for c in trail:
		grid[gi(c)] = OPEN
	trail.clear()
	if drawing:
		me = trail_start
	drawing = false
	fuse = -1.0
	mdir = Vector2i.ZERO
	acc = 0.0
	_sticky = Vector2i.ZERO


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 40), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Claims small boxes: walks the edge a little, goes out into the dark, along,
## and back. Heads straight back to an edge when a storm comes near, draws
## slowly (double points) only while the storms are far off, and steps away
## from sparks (into the dark if it's safe). It looks again every 0.1 s.
var _plan: Array = []             # [dir, cells] legs still to draw
var _walk := 0                     # edge cells to walk before going out
var _wdir := Vector2i.LEFT
var _bot_t := 0.0
var _bot_d := Vector2i.ZERO
var _bot_slow := false
var _last_cell := Vector2i(-1, -1)
var _leg_from := Vector2i(-1, -1)


func bot(inp: ArcadeInput) -> void:
	if state != "play":
		_plan.clear()
		return
	_bot_t -= STEP
	if _bot_t <= 0.0 or me != _last_cell:
		_bot_t = 0.1
		_last_cell = me
		_bot_think()
	inp.dir4 = _bot_d
	inp.dir = Vector2(_bot_d)
	inp.a = _bot_slow


func _storm_near(r: float) -> bool:
	for s in storms:
		for q in storm_points(s):
			var sp: Vector2 = q
			if sp.distance_to(Vector2(me)) < r:
				return true
	return false


func _bot_think() -> void:
	if drawing:
		_bot_slow = trail_slow and not _storm_near(40.0)
		if _storm_near(22.0) or _plan.is_empty():
			_plan.clear()
			_bot_d = _land(_way_home())
			return
		var leg: Array = _plan[0]
		var d: Vector2i = leg[0]
		var n: int = leg[1]
		if _leg_from == Vector2i(-1, -1):
			_leg_from = me
		var done := absi((me - _leg_from).x) + absi((me - _leg_from).y)
		if done >= n or not _can_go(d):
			_plan.pop_front()
			_leg_from = me
			if _plan.is_empty():
				_bot_d = _land(_way_home())
				return
			leg = _plan[0]
			d = leg[0]
		_bot_d = _land(d)
		return
	_bot_slow = false
	# Sparks coming along the edge: go out into the dark (safe from them), or walk away.
	var near := _sparks_near(me, 12)
	if near < 12:
		var into := _inward()
		if into != Vector2i.ZERO and not _storm_near(30.0):
			_start_box(into)
			return
		_bot_d = _away_step()
		_walk = 0
		return
	if _walk > 0 or _storm_near(30.0):
		_walk -= 1
		_bot_d = _edge_step(_wdir)
		if _bot_d == Vector2i.ZERO:
			_wdir = -_wdir
			_bot_d = _edge_step(_wdir)
		return
	var into := _inward()
	if into == Vector2i.ZERO:
		_walk = 4 + rng.randi() % 10
		_bot_d = _edge_step(_wdir)
		return
	_start_box(into)


## Edge steps from c to the nearest live spark (cap if none that close).
func _sparks_near(c: Vector2i, cap: int) -> int:
	var dist := {c: 0}
	var q: Array = [c]
	var k := 0
	var live := {}
	for sp in sparks:
		if float(sp.wait) <= 0.0:
			live[sp.cell] = true
	while k < q.size():
		var cur: Vector2i = q[k]
		k += 1
		var dc: int = dist[cur]
		if live.has(cur):
			return dc
		if dc >= cap:
			continue
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = cur + d
			if is_edge(n) and not dist.has(n):
				dist[n] = dc + 1
				q.append(n)
	return cap


## The edge step that puts the most edge between us and the sparks.
func _away_step() -> Vector2i:
	var best := Vector2i.ZERO
	var bd := _sparks_near(me, 20)
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var dv: Vector2i = d
		if not is_edge(me + dv):
			continue
		var sd := _sparks_near(me + dv, 20)
		if sd > bd:
			bd = sd
			best = dv
	return best


## While drawing: don't step onto the edge in front of a spark. Slide along the
## edge against the spark's way (past it, safe in the dark) and land behind it.
func _land(d: Vector2i) -> Vector2i:
	if d == Vector2i.ZERO or not is_edge(me + d):
		return d
	var l := me + d
	var near: Dictionary = {}
	var nd := 99
	for sp in sparks:
		if float(sp.wait) > 0.0:
			continue
		var c: Vector2i = sp.cell
		var md := absi(c.x - l.x) + absi(c.y - l.y)
		if md < nd:
			nd = md
			near = sp
	if near.is_empty() or nd > 8:
		return d
	var c: Vector2i = near.cell
	var sd: Vector2i = near.dir
	var gone := absi(c.x + sd.x - l.x) + absi(c.y + sd.y - l.y) > nd
	if gone and nd >= 3:
		return d
	var tries: Array = []
	if sd.x * d.x + sd.y * d.y == 0:
		tries = [-sd, sd]
	else:
		var side := Vector2i(d.y, d.x)
		if (c - l).x * side.x + (c - l).y * side.y > 0:
			side = -side
		tries = [side, -side]
	for s in tries:
		var sv: Vector2i = s
		if _can_go(sv) and grid[gi(me + sv)] == OPEN:
			return sv
	return Vector2i.ZERO


func _start_box(into: Vector2i) -> void:
	var room := _room(me, into, 40)
	var depth := clampi(4 + rng.randi() % 12, 2, maxi(room - 3, 2))
	var side := Vector2i(into.y, into.x) * (1 if rng.randf() < 0.5 else -1)
	var turn_at := me + into * depth
	var sroom := _room(turn_at, side, 40)
	if sroom < 4:
		side = -side
		sroom = _room(turn_at, side, 40)
	var length := clampi(6 + rng.randi() % 18, 2, maxi(sroom - 2, 2))
	_plan = [[into, depth], [side, length], [-into, 999]]
	_leg_from = me
	_bot_d = into
	_walk = 3 + rng.randi() % 14


func _can_go(d: Vector2i) -> bool:
	var n := me + d
	return inside(n) and grid[gi(n)] != TRAIL and (grid[gi(n)] == OPEN or is_edge(n))


## Open cells straight ahead, up to cap.
func _room(from: Vector2i, d: Vector2i, cap: int) -> int:
	var k := 0
	var c := from + d
	while k < cap and inside(c) and grid[gi(c)] == OPEN:
		k += 1
		c += d
	return k


func _inward() -> Vector2i:
	var best := Vector2i.ZERO
	var br := 6
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var r := _room(me, d, 40)
		if r > br:
			br = r
			best = d
	return best


func _edge_step(want: Vector2i) -> Vector2i:
	for d in [want, Vector2i(want.y, want.x), Vector2i(-want.y, -want.x)]:
		var dv: Vector2i = d
		if dv != Vector2i.ZERO and is_edge(me + dv):
			return dv
	return Vector2i.ZERO


## The first step of the shortest way back to an edge through open cells.
func _way_home() -> Vector2i:
	var seen := {me: Vector2i.ZERO}
	var q: Array = [me]
	var k := 0
	while k < q.size() and k < 6000:
		var c: Vector2i = q[k]
		k += 1
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var dv: Vector2i = d
			var n := c + dv
			if not inside(n) or seen.has(n):
				continue
			var v := grid[gi(n)]
			if v == TRAIL:
				continue
			var first: Vector2i = dv if c == me else seen[c]
			if v == CLAIMED:
				if is_edge(n) and not (c == me and trail.size() == 1 and n == trail_start):
					return first
				continue
			seen[n] = first
			q.append(n)
	return Vector2i.ZERO


# ---------------------------------------------------------------- drawing
class FieldArt extends Node2D:
	var game: Node2D

	func _draw() -> void:
		var g = game
		if g == null or g.tex == null:
			return
		draw_rect(Rect2(Vector2.ZERO, Vector2(VW, VH)), Color(0.01, 0.01, 0.03))
		draw_rect(Rect2(FIELD, Vector2(W, H) * CELL), Color(0.02, 0.02, 0.06))
		draw_texture_rect(g.tex, Rect2(FIELD, Vector2(W, H) * CELL), false)


func draw_game() -> void:
	stars(80, 2222, Color(0.6, 0.65, 0.9))
	# The frame glow.
	draw_rect(Rect2(FIELD - Vector2(1.5, 1.5), Vector2(W, H) * CELL + Vector2(3, 3)), Color(0.4, 0.9, 1.0, 0.25), false, 2.0)
	# The line being drawn.
	if not trail.is_empty():
		var col := Color(1.0, 0.85, 0.3) if trail_slow else Color(1.0, 0.45, 0.6)
		for c in trail:
			var cv: Vector2i = c
			draw_rect(Rect2(FIELD + Vector2(cv) * CELL, Vector2(CELL, CELL)), col)
		if fuse >= 0.0:
			var fi := clampi(int(fuse), 0, trail.size() - 1)
			var fp := px(Vector2(trail[fi] as Vector2i))
			var fl := 1.0 if reduced else 0.6 + 0.4 * sin(t * 50.0)
			draw_circle(fp, 3.0, Color(1.0, 0.5, 0.1, 0.5 * fl))
			draw_circle(fp, 1.5, Color(1.0, 1.0, 0.7, fl))
	for s in storms:
		_draw_storm(s)
	for sp in sparks:
		var p := px(Vector2(sp.cell as Vector2i))
		var fl := 1.0 if reduced else 0.7 + 0.3 * sin(t * 30.0 + p.x)
		if float(sp.wait) > 0.0:
			fl *= 0.3
		draw_circle(p, 5.0, Color(1.0, 0.85, 0.3, 0.25 * fl))
		draw_circle(p, 3.0, Color(1.0, 0.95, 0.5, 0.45 * fl))
		for k in 4:
			var a := t * (0.0 if reduced else 9.0) + PI * 0.5 * float(k)
			draw_line(p, p + Vector2.from_angle(a) * 5.0, Color(1.0, 1.0, 0.8, fl), 1.2)
		draw_circle(p, 1.6, WHITE)
	if state != "dead" or (fmod(t, 0.2) < 0.1 and not reduced):
		_draw_me()
	_draw_hud()


func _draw_storm(s: Dictionary) -> void:
	var hist: Array = s.hist
	var pts := PackedVector2Array()
	for k in range(0, hist.size(), 2):
		var q: Vector2 = hist[k]
		var j := Vector2.ZERO
		if not reduced:
			j = Vector2(sin(t * 23.0 + float(k) * 1.7), cos(t * 19.0 + float(k) * 2.3)) * 1.6
		pts.append(px(q) + j)
	draw_polyline(pts, Color(0.85, 0.4, 1.0, 0.3), 7.0)
	draw_polyline(pts, Color(0.95, 0.55, 1.0, 0.8), 2.5)
	draw_polyline(pts, Color(1.0, 0.9, 1.0), 1.0)
	var head := px(hist[0] as Vector2)
	draw_circle(head, 4.5, Color(0.9, 0.5, 1.0, 0.35))
	draw_circle(head, 2.0, WHITE)


func _draw_me() -> void:
	var p := px(Vector2(me) + Vector2(mdir) * acc)
	var r := 4.0
	draw_circle(p, r + 2.0, Color(0.4, 0.95, 1.0, 0.25))
	var diamond := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	draw_colored_polygon(diamond, Color(0.85, 1.0, 1.0) if not drawing else (Color(1.0, 0.9, 0.4) if trail_slow else Color(1.0, 0.55, 0.7)))
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), WHITE, 1.0)
	draw_circle(p, 1.2, INK)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(6, 9), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(88.0 + 10.0 * float(k), 10.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3.5), p + Vector2(3.5, 0), p + Vector2(0, 3.5), p + Vector2(-3.5, 0)]), Color(0.85, 1.0, 1.0))
	text("LEVEL %d" % level, Vector2(VW * 0.5 + 14.0, 9), 8, WHITE, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 9), 7, GOLD, 1.0, false)
	# The claim meter.
	var mw := 200.0
	var m0 := Vector2(60, 26)
	draw_rect(Rect2(m0, Vector2(mw, 6)), Color(0.15, 0.15, 0.25))
	draw_rect(Rect2(m0, Vector2(mw * minf(pct(), 1.0), 6)), Color(0.5, 1.0, 0.8))
	draw_line(m0 + Vector2(mw * TARGET, -2), m0 + Vector2(mw * TARGET, 8), GOLD, 1.5)
	text("%d%%" % int(pct() * 100.0), Vector2(m0.x + mw + 22.0, 29), 8, WHITE, 0.5, false)
	match state:
		"intro":
			text("LEVEL %d" % level, Vector2(VW * 0.5, 120), 16, WHITE, 0.5)
			text("CLAIM 75%", Vector2(VW * 0.5, 140), 9, GOLD, 0.5, false)
		"clear":
			text("LEVEL %d CLEAR" % level, Vector2(VW * 0.5, 104), 14, GOLD, 0.5)

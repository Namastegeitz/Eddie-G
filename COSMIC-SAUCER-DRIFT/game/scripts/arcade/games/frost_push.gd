extends ArcadeGame
## Frost Push (block pusher style). A little frost robot in a maze of ice:
## PUSH slides a block until it hits something, crushing any Snow Grubs in
## its way; a block that can't slide breaks. Grubs hatch from eggs hidden
## in the ice. Push the electric fence to stun grubs along it, then walk
## over them. Line up the three crystal blocks for a big bonus. The robot,
## the grubs and the mazes are this game's own.

const VW := 320.0
const VH := 240.0
const COLS := 15
const ROWS := 13
const CELL := 16.0
const FX := 40.0                   # the field's top-left corner
const FY := 26.0
const EMPTY := 0
const ICE := 1
const CRYSTAL := 2
const ME_SPEED := 5.0              # cells a second
const SLIDE_SPEED := 14.0
const START := Vector2i(6, 6)
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const EXTRA_AT := 30000

var cells := PackedByteArray()
var eggs: Dictionary = {}          # cell index -> true: a grub waiting in that ice block
var cracking: Array = []           # {c: Vector2i, t}: an egg hatching
var me := Vector2(6, 6)            # cell units, centres on whole numbers
var me_to := Vector2i(6, 6)
var face := Vector2i(0, 1)
var grubs: Array = []              # {p: Vector2, to: Vector2i, d: Vector2i, stun, chew, carried, dead}
var slides: Array = []             # {pos: Vector2, d: Vector2i, kind, egg, carried: Array}
var crumbles: Array = []           # {c: Vector2i, t}
var shake_side := Vector2i.ZERO
var shake_t := 0.0
var lined := false                 # the crystal bonus paid this level
var hatch_t := 0.0
var level_t := 0.0
var reveal_t := 0.0
var state := "play"                # play / dead / clear
var state_t := 0.0
var inv := 0.0
var bits: Array = []
var next_extra := EXTRA_AT
var why := ""
var crushed := 0                   # grubs crushed in all (for the game-over line)
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "MAZE %d" % level, "GRUBS %d" % grubs_left()]


func over_line() -> String:
	return "maze %d  ·  %d grubs crushed" % [level, crushed]


func grubs_left() -> int:
	var n := eggs.size() + cracking.size()
	for g in grubs:
		if not bool(g.dead):
			n += 1
	return n


# ---------------------------------------------------------------- difficulty
func grubs_total() -> int:
	return mini(5 + level, 12)


func max_active() -> int:
	return mini(3 + level / 2, 5)


func grub_speed() -> float:
	return minf(2.6 + 0.2 * float(level - 1), 4.4)


func chase() -> float:
	return minf(0.35 + 0.06 * float(level - 1), 0.8)


func anger_secs() -> float:
	return maxf(32.0 - 2.0 * float(level - 1), 14.0)


# ---------------------------------------------------------------- the grid
func idx(c: Vector2i) -> int:
	return c.y * COLS + c.x


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func at(c: Vector2i) -> int:
	if not inside(c):
		return -1
	return cells[idx(c)]


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.y))


func px(p: Vector2) -> Vector2:
	return Vector2(FX, FY) + (p + Vector2(0.5, 0.5)) * CELL


## A cell nothing solid stands in (no block, no block on its way in).
func free_cell(c: Vector2i) -> bool:
	if at(c) != EMPTY:
		return false
	for s in slides:
		if cell_of(s.pos) == c:
			return false
	for k in cracking:
		if k.c == c:
			return false
	return true


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	crushed = 0
	if art == null:
		art = FloorArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_level()


func _new_level() -> void:
	_make_maze()
	me = Vector2(START)
	me_to = START
	face = Vector2i(0, 1)
	queued_t = 0.0
	grubs.clear()
	slides.clear()
	crumbles.clear()
	cracking.clear()
	lined = false
	level_t = 0.0
	reveal_t = 2.5
	hatch_t = 2.5
	state = "play"
	inv = 0.0
	shake_t = 0.0


## A maze: rooms on even cells joined by a random walk, a few more walls
## knocked out for loops, three crystals, and the eggs (well away from you).
func _make_maze() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = rng.randi()
	cells.resize(COLS * ROWS)
	cells.fill(ICE)
	var seen := {}
	var stack: Array = [START]
	cells[idx(START)] = EMPTY
	seen[START] = true
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var opts: Array = []
		for d in DIRS:
			var n: Vector2i = c + d * 2
			if inside(n) and not seen.has(n):
				opts.append(d)
		if opts.is_empty():
			stack.pop_back()
			continue
		var d2: Vector2i = opts[r.randi_range(0, opts.size() - 1)]
		var n2: Vector2i = c + d2 * 2
		cells[idx(c + d2)] = EMPTY
		cells[idx(n2)] = EMPTY
		seen[n2] = true
		stack.append(n2)
	# Knock out some walls (never the pillars on odd-odd cells).
	for y in ROWS:
		for x in COLS:
			if (x % 2) != (y % 2) and cells[idx(Vector2i(x, y))] == ICE and r.randf() < 0.14:
				cells[idx(Vector2i(x, y))] = EMPTY
	var ice: Array = []
	for y in ROWS:
		for x in COLS:
			if cells[idx(Vector2i(x, y))] == ICE:
				ice.append(Vector2i(x, y))
	# Three crystals, off the edges and not touching each other.
	var placed: Array = []
	var tries := 0
	while placed.size() < 3 and tries < 400:
		tries += 1
		var c3: Vector2i = ice[r.randi_range(0, ice.size() - 1)]
		if c3.x == 0 or c3.y == 0 or c3.x == COLS - 1 or c3.y == ROWS - 1:
			continue
		var ok := true
		for q in placed:
			if absi(q.x - c3.x) + absi(q.y - c3.y) < 4:
				ok = false
		if ok:
			placed.append(c3)
			cells[idx(c3)] = CRYSTAL
	eggs.clear()
	tries = 0
	while eggs.size() < grubs_total() and tries < 600:
		tries += 1
		var c4: Vector2i = ice[r.randi_range(0, ice.size() - 1)]
		if cells[idx(c4)] == ICE and absi(c4.x - START.x) + absi(c4.y - START.y) >= 5:
			eggs[idx(c4)] = true


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	shake_t = maxf(shake_t - dt, 0.0)
	reveal_t = maxf(reveal_t - dt, 0.0)
	match state:
		"dead":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_respawn()
			return
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_level()
			return
	level_t += dt
	inv = maxf(inv - dt, 0.0)
	_control(dt, inp)
	_move_slides(dt)
	_hatch(dt)
	_move_grubs(dt)
	_crumble(dt)
	_touches()
	_check_extra()
	if state == "play" and grubs_left() == 0:
		_clear_level()


## A swipe (or a key tapped mid-step) is kept for a moment and used at
## the next cell centre.
var queued := Vector2i.ZERO
var queued_t := 0.0


func _control(dt: float, inp: ArcadeInput) -> void:
	if inp.turn != Vector2i.ZERO:
		queued = inp.turn
		queued_t = 0.35
	queued_t = maxf(queued_t - dt, 0.0)
	var want := inp.dir4
	if want == Vector2i.ZERO and queued_t > 0.0:
		want = queued
	var at_centre := me.distance_to(Vector2(me_to)) < 0.001
	# Turn back at once mid-step.
	if not at_centre and want != Vector2i.ZERO:
		var mv := Vector2i(signi(roundi((float(me_to.x) - me.x) * 1000.0)), signi(roundi((float(me_to.y) - me.y) * 1000.0)))
		if want == -mv:
			me_to -= mv
			face = want
			queued_t = 0.0
	if at_centre and want != Vector2i.ZERO:
		face = want
		queued_t = 0.0
		var n := me_to + want
		if free_cell(n) and not _slide_into(n):
			me_to = n
	me = me.move_toward(Vector2(me_to), ME_SPEED * dt)
	if inp.a_just or inp.tap:
		_push()


## Whether a sliding block is heading into that cell right now.
func _slide_into(c: Vector2i) -> bool:
	for s in slides:
		var front: Vector2i = cell_of(s.pos) + (s.d as Vector2i)
		if front == c:
			return true
	return false


func _push() -> void:
	var c := cell_of(me)
	if me.distance_to(Vector2(c)) > 0.35:
		return
	var tgt := c + face
	if not inside(tgt):
		_jolt_fence(face)
		return
	var k := at(tgt)
	if k == EMPTY:
		return
	var beyond := tgt + face
	if free_cell(beyond) and not _blocked_by_me(beyond):
		cells[idx(tgt)] = EMPTY
		var egg := eggs.has(idx(tgt))
		eggs.erase(idx(tgt))
		slides.append({"pos": Vector2(tgt), "d": face, "kind": k, "egg": egg, "carried": []})
		sfx("launch", 1.4 if k == ICE else 1.0, -6.0)
	elif k == ICE:
		cells[idx(tgt)] = EMPTY
		crumbles.append({"c": tgt, "t": 0.3})
		add_score(30, px(Vector2(tgt)), WHITE)
		_spark(px(Vector2(tgt)), Color(0.75, 0.9, 1.0), 6)
		sfx("pop", 1.3, -6.0)
		if eggs.has(idx(tgt)):
			eggs.erase(idx(tgt))
			add_score(500, px(Vector2(tgt)) + Vector2(0, -8), GOLD)
			sfx("hit", 0.8, -4.0)
	else:
		sfx("bounce", 0.6, -8.0)


func _blocked_by_me(c: Vector2i) -> bool:
	return cell_of(me) == c or me_to == c


## Push the electric fence: grubs touching that side are stunned.
func _jolt_fence(side: Vector2i) -> void:
	if shake_t > 0.0:
		return
	shake_side = side
	shake_t = 0.6
	sfx("thrust", 1.6, -4.0)
	for g in grubs:
		if bool(g.dead):
			continue
		var gc: Vector2i = cell_of(g.p)
		var on := (side.x < 0 and gc.x == 0) or (side.x > 0 and gc.x == COLS - 1) or (side.y < 0 and gc.y == 0) or (side.y > 0 and gc.y == ROWS - 1)
		if on:
			g.stun = 4.0


func _move_slides(dt: float) -> void:
	for s in slides:
		var d: Vector2i = s.d
		var pos: Vector2 = s.pos
		var cur := cell_of(pos)
		if pos == Vector2(cur):
			# At a cell centre: on to the next cell, or stop here.
			var nxt := cur + d
			if not free_cell_for_slide(nxt, s) or _blocked_by_me(nxt):
				_stop(s, cur)
				continue
			s.target = nxt
		pos = pos.move_toward(Vector2(s.target as Vector2i), SLIDE_SPEED * dt)
		s.pos = pos
		# Grubs in front are swept along.
		for g in grubs:
			if bool(g.dead) or bool(g.carried):
				continue
			var gp: Vector2 = g.p
			var rel := gp - pos
			if Vector2(d).dot(rel) > 0.0 and Vector2(d).dot(rel) < 1.05 and absf(Vector2(d).orthogonal().dot(rel)) < 0.6:
				g.carried = true
				(s.carried as Array).append(g)
				sfx("hit", 1.6, -6.0)
		for g in s.carried:
			g.p = pos + Vector2(d)
	slides = slides.filter(func(s: Dictionary) -> bool: return not bool(s.get("done", false)))


func free_cell_for_slide(c: Vector2i, s: Dictionary) -> bool:
	if at(c) != EMPTY:
		return false
	for o in slides:
		if o != s and cell_of(o.pos) == c:
			return false
	for k in cracking:
		if k.c == c:
			return false
	return true


func _stop(s: Dictionary, c: Vector2i) -> void:
	s.done = true
	cells[idx(c)] = int(s.kind)
	if bool(s.egg):
		eggs[idx(c)] = true
	var n := 0
	for g in s.carried:
		g.carried = false
		if not bool(g.dead):
			g.dead = true
			n += 1
	if n > 0:
		var pts: int = [0, 400, 1600, 3200, 6400][mini(n, 4)]
		add_score(pts, px(Vector2(c)) + Vector2(0, -10), GOLD)
		crushed += n
		_spark(px(Vector2(c)), Color(0.6, 1.0, 0.5), 10)
		sfx("boom", 1.3, -4.0)
		_check_extra()
	else:
		sfx("step", 0.7, -8.0)
	if int(s.kind) == CRYSTAL:
		_check_line()


## Three crystals side by side in a row or a column.
func _check_line() -> void:
	if lined:
		return
	var cs: Array = []
	for y in ROWS:
		for x in COLS:
			if cells[idx(Vector2i(x, y))] == CRYSTAL:
				cs.append(Vector2i(x, y))
	if cs.size() != 3:
		return
	cs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.y == b.y else a.y < b.y)
	var row: bool = cs[0].y == cs[1].y and cs[1].y == cs[2].y and cs[1].x == cs[0].x + 1 and cs[2].x == cs[1].x + 1
	cs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.x == b.x else a.x < b.x)
	var col: bool = cs[0].x == cs[1].x and cs[1].x == cs[2].x and cs[1].y == cs[0].y + 1 and cs[2].y == cs[1].y + 1
	if not (row or col):
		return
	lined = true
	var edge := false
	for c in cs:
		if c.x == 0 or c.y == 0 or c.x == COLS - 1 or c.y == ROWS - 1:
			edge = true
	var pts := 5000 if edge else 10000
	add_score(pts, px(Vector2(cs[1])) + Vector2(0, -12), PINK)
	popup("CRYSTAL LINE!", Vector2(VW * 0.5, 110), PINK, 2.0)
	for g in grubs:
		if not bool(g.dead):
			g.stun = 6.0
	sfx("win")
	if not reduced:
		flash(Color(0.9, 0.6, 1.0), 0.3)
	_check_extra()


func _hatch(dt: float) -> void:
	for k in cracking:
		k.t = float(k.t) - dt
		if float(k.t) <= 0.0:
			k.done = true
			cells[idx(k.c)] = EMPTY
			grubs.append({"p": Vector2(k.c), "to": k.c, "d": Vector2i.ZERO, "stun": 0.0, "chew": 0.0, "carried": false, "dead": false})
			_spark(px(Vector2(k.c)), Color(0.75, 0.9, 1.0), 5)
	cracking = cracking.filter(func(k: Dictionary) -> bool: return not bool(k.get("done", false)))
	grubs = grubs.filter(func(g: Dictionary) -> bool: return not bool(g.dead) or bool(g.carried))
	hatch_t -= dt
	var active := cracking.size()
	for g in grubs:
		if not bool(g.dead):
			active += 1
	if hatch_t <= 0.0 and active < max_active() and not eggs.is_empty():
		hatch_t = 2.0 if active > 0 else 0.6
		var keys: Array = eggs.keys()
		var best := -1
		var best_d := -1
		for key in keys:
			var c := Vector2i(int(key) % COLS, int(key) / COLS)
			var d := absi(c.x - cell_of(me).x) + absi(c.y - cell_of(me).y) + rng.randi_range(0, 4)
			if d > best_d:
				best_d = d
				best = int(key)
		eggs.erase(best)
		cracking.append({"c": Vector2i(best % COLS, best / COLS), "t": 0.8})
		sfx("door", 1.4, -8.0)
	elif hatch_t <= 0.0:
		hatch_t = 0.5


func angry(g: Dictionary) -> bool:
	return level_t > anger_secs() or (eggs.is_empty() and cracking.is_empty() and grubs.size() == 1)


func _move_grubs(dt: float) -> void:
	for g in grubs:
		if bool(g.dead) or bool(g.carried):
			continue
		if float(g.stun) > 0.0:
			g.stun = float(g.stun) - dt
			continue
		var p: Vector2 = g.p
		var to: Vector2i = g.to
		# A block landed where it was going: back the way it came.
		if float(g.chew) <= 0.0 and at(to) != EMPTY:
			var back: Vector2i = to - (g.d as Vector2i)
			if at(back) == EMPTY and back != to:
				g.to = back
				g.d = -(g.d as Vector2i)
				to = back
			elif at(cell_of(p)) != EMPTY:
				g.dead = true
				continue
		if float(g.chew) > 0.0:
			g.chew = float(g.chew) - dt
			if float(g.chew) <= 0.0 and at(to) == ICE:
				cells[idx(to)] = EMPTY
				crumbles.append({"c": to, "t": 0.3})
				if eggs.has(idx(to)):
					eggs.erase(idx(to))
					cracking.append({"c": to, "t": 0.1})
					cells[idx(to)] = ICE
				sfx("pop", 0.8, -10.0)
			continue
		if p.distance_to(Vector2(to)) < 0.001:
			var nxt := _grub_choice(g)
			g.d = nxt
			var n: Vector2i = to + nxt
			if nxt == Vector2i.ZERO:
				continue
			if at(n) == ICE:
				g.chew = 0.5
				g.to = n
				continue
			g.to = n
			to = n
		var sp := grub_speed() * (1.3 if angry(g) else 1.0)
		g.p = p.move_toward(Vector2(to), sp * dt)


## At a cell centre: which way next. Never back the way it came unless it
## must; heads for you some of the time; angry ones chew through ice.
func _grub_choice(g: Dictionary) -> Vector2i:
	var c: Vector2i = g.to
	var back: Vector2i = -(g.d as Vector2i)
	var opts: Array = []
	var mad := angry(g)
	for d in DIRS:
		var n: Vector2i = c + d
		if free_cell(n) or (mad and at(n) == ICE and rng.randf() < 0.5):
			opts.append(d)
	if opts.is_empty():
		return Vector2i.ZERO
	if opts.size() > 1 and opts.has(back):
		opts.erase(back)
	var mc := cell_of(me)
	if rng.randf() < chase():
		var best: Vector2i = opts[0]
		var bd := 9999
		for d in opts:
			var n2: Vector2i = c + d
			var dd := absi(n2.x - mc.x) + absi(n2.y - mc.y)
			if dd < bd:
				bd = dd
				best = d
		return best
	return opts[rng.randi_range(0, opts.size() - 1)]


func _crumble(dt: float) -> void:
	for k in crumbles:
		k.t = float(k.t) - dt
	crumbles = crumbles.filter(func(k: Dictionary) -> bool: return float(k.t) > 0.0)


func _touches() -> void:
	for g in grubs:
		if bool(g.dead) or bool(g.carried):
			continue
		if (g.p as Vector2).distance_to(me) < 0.6:
			if float(g.stun) > 0.0:
				g.dead = true
				add_score(100, px(g.p) + Vector2(0, -8), CYAN)
				crushed += 1
				_spark(px(g.p), Color(0.6, 1.0, 0.5), 6)
				sfx("eat", 1.0, -4.0)
				_check_extra()
			elif inv <= 0.0:
				_die("grub")
				return


func _die(reason: String) -> void:
	why = reason
	lives -= 1
	state = "dead"
	state_t = 1.6
	_spark(px(me), Color(1.0, 0.6, 0.3), 14)
	sfx("die")
	if not reduced:
		shake(2.5, 0.35)


func _respawn() -> void:
	state = "play"
	me = Vector2(START)
	me_to = START
	inv = 2.0
	if at(START) != EMPTY:
		cells[idx(START)] = EMPTY
		eggs.erase(idx(START))
	# Grubs near the start are sent off to a far corner of the maze.
	for g in grubs:
		if bool(g.dead):
			continue
		var gc: Vector2i = cell_of(g.p)
		if absi(gc.x - START.x) + absi(gc.y - START.y) < 5:
			var far := _far_cell()
			g.p = Vector2(far)
			g.to = far
			g.d = Vector2i.ZERO
			g.chew = 0.0


func _far_cell() -> Vector2i:
	var best := Vector2i(0, 0)
	var bd := -1
	for y in ROWS:
		for x in COLS:
			var c := Vector2i(x, y)
			if cells[idx(c)] == EMPTY:
				var d := absi(x - START.x) + absi(y - START.y) + rng.randi_range(0, 3)
				if d > bd:
					bd = d
					best = c
	return best


func _clear_level() -> void:
	state = "clear"
	state_t = 2.5
	var bonus := 0
	if level_t < 20.0:
		bonus = 5000
	elif level_t < 30.0:
		bonus = 2000
	elif level_t < 40.0:
		bonus = 1000
	elif level_t < 60.0:
		bonus = 500
	if bonus > 0:
		add_score(bonus, Vector2(VW * 0.5, 130), GREEN)
	popup("MAZE CLEAR", Vector2(VW * 0.5, 110), GOLD, 2.0)
	sfx("level")
	_check_extra()


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 90), GREEN, 1.5)


func _spark(p: Vector2, c: Color, n: int) -> void:
	if reduced:
		n = mini(n, 4)
	for k in n:
		bits.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 60.0), "life": rng.randf_range(0.3, 0.6), "c": c})


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) * 0.92
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## At each cell it looks for a push that would sweep a grub (now, or from
## a spot it can walk to), goes for stunned grubs, runs from grubs that get
## close and shakes the fence when a grub is on it. It looks again every
## 0.1 to 0.18 s and sometimes misses the nearest grub.
var _think := 0.0
var _want := Vector2i.ZERO
var _push_now := false


func bot(inp: ArcadeInput) -> void:
	if state != "play":
		return
	_think -= STEP
	var at_centre := me.distance_to(Vector2(me_to)) < 0.001
	if _think <= 0.0 and at_centre:
		_think = rng.randf_range(0.1, 0.18)
		_plan()
	if _push_now and at_centre:
		inp.dir4 = _want
		inp.dir = Vector2(_want)
		inp.a = true
		inp.a_just = true
		_push_now = false
		_want = Vector2i.ZERO
		return
	inp.dir4 = _want
	inp.dir = Vector2(_want)


## Cells a block pushed from b along d would pass through.
func slide_path(b: Vector2i, d: Vector2i) -> Array:
	var out: Array = []
	var c := b + d
	while free_cell(c) and c != cell_of(me):
		out.append(c)
		c += d
	return out


func _grub_cells(ignore: int) -> Array:
	var out: Array = []
	var i := 0
	for g in grubs:
		if not bool(g.dead) and not bool(g.carried):
			if i != ignore:
				out.append({"c": cell_of(g.p), "to": g.to, "stun": float(g.stun) > 0.0})
		i += 1
	return out


## Distances over open cells from c (-1: can't get there).
func walk_field(c: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(COLS * ROWS)
	dist.fill(-1)
	dist[idx(c)] = 0
	var q: Array = [c]
	var h := 0
	while h < q.size():
		var cur: Vector2i = q[h]
		h += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if inside(n) and dist[idx(n)] < 0 and free_cell(n):
				dist[idx(n)] = dist[idx(cur)] + 1
				q.append(n)
	return dist


func _plan() -> void:
	_want = Vector2i.ZERO
	_push_now = false
	var c := cell_of(me)
	var ignore := -1
	if rng.randf() < 0.12 and not grubs.is_empty():
		ignore = rng.randi_range(0, grubs.size() - 1)
	var gs := _grub_cells(ignore)
	var hot: Dictionary = {}
	for g in gs:
		if not bool(g.stun):
			hot[g.c] = true
			hot[g.to] = true
	# A push from here that sweeps a grub.
	for d in DIRS:
		var b: Vector2i = c + d
		if at(b) == ICE or at(b) == CRYSTAL:
			var path := slide_path(b, d)
			for pc in path:
				if hot.has(pc):
					_want = d
					_push_now = true
					return
	# Shake the fence when a grub is on our side of it.
	for d in DIRS:
		if not inside(c + d):
			for g in gs:
				var gc: Vector2i = g.c
				var on: bool = (d.x < 0 and gc.x == 0) or (d.x > 0 and gc.x == COLS - 1) or (d.y < 0 and gc.y == 0) or (d.y > 0 and gc.y == ROWS - 1)
				if on and not bool(g.stun) and absi(gc.x - c.x) + absi(gc.y - c.y) <= 5 and shake_t <= 0.0:
					_want = d
					_push_now = true
					return
	var gdist := _grub_field(gs)
	_safe_walk(c, gdist)
	var dist := _sw_dist
	# Danger: a grub two steps away or less. Run for the cell farthest from
	# the grubs that we can reach first all the way; in a dead end, push out.
	var gc0: int = gdist[idx(c)]
	if gc0 >= 0 and gc0 <= 2:
		var run := Vector2i(-1, -1)
		var far := -1
		for y in ROWS:
			for x in COLS:
				var n := Vector2i(x, y)
				if n != c and dist[idx(n)] > 0:
					var fd: int = gdist[idx(n)] if gdist[idx(n)] >= 0 else 30
					if fd > far:
						far = fd
						run = n
		if run.x >= 0:
			_want = _first_step(run)
			return
		for d in DIRS:
			var b4: Vector2i = c + d
			if at(b4) == ICE or (at(b4) == CRYSTAL and free_cell(b4 + d)):
				_want = d
				_push_now = true
				return
		_want = _flee(c, gdist)
		return
	# Stunned grubs: go and squash them.
	var target := Vector2i(-1, -1)
	var best := 9999
	for g in gs:
		if bool(g.stun):
			var sd: int = dist[idx(g.c)]
			if sd >= 0 and sd < best:
				best = sd
				target = g.c
	# Or a spot to push from, with a grub on the slide's way.
	if target.x < 0:
		for y in ROWS:
			for x in COLS:
				var b2 := Vector2i(x, y)
				if at(b2) != ICE and at(b2) != CRYSTAL:
					continue
				for d in DIRS:
					var stand: Vector2i = b2 - d
					if not inside(stand) or dist[idx(stand)] < 0:
						continue
					var cost: int = dist[idx(stand)]
					if cost >= best:
						continue
					var hit := false
					var b3: Vector2i = b2 + d
					var steps := 0
					while free_cell(b3) and steps < 14:
						if hot.has(b3):
							hit = true
							break
						b3 += d
						steps += 1
					if hit:
						best = cost
						target = stand
	# Or break an egg's block where it can't slide.
	if target.x < 0:
		for key in eggs.keys():
			var e := Vector2i(int(key) % COLS, int(key) / COLS)
			for d in DIRS:
				var stand2: Vector2i = e - d
				if inside(stand2) and dist[idx(stand2)] >= 0 and dist[idx(stand2)] < best and not free_cell(e + d):
					best = dist[idx(stand2)]
					target = stand2
		if target == c:
			for d in DIRS:
				if eggs.has(idx(c + d)) and inside(c + d) and not free_cell(c + d + d):
					_want = d
					_push_now = true
					return
	if target.x < 0 or target == c:
		return
	_want = _first_step(target)


var _sw_dist := PackedInt32Array()
var _sw_first := PackedInt32Array()


## Walks out from c only through cells we'd reach well before any grub,
## keeping each cell's distance and the first step of the way there.
func _safe_walk(c: Vector2i, gdist: PackedInt32Array) -> void:
	_sw_dist.resize(COLS * ROWS)
	_sw_dist.fill(-1)
	_sw_first.resize(COLS * ROWS)
	_sw_first.fill(-1)
	_sw_dist[idx(c)] = 0
	var gsp := grub_speed() * (1.3 if level_t > anger_secs() else 1.0)
	var q: Array = [c]
	var h := 0
	while h < q.size():
		var cur: Vector2i = q[h]
		h += 1
		for k in 4:
			var n: Vector2i = cur + (DIRS[k] as Vector2i)
			if not inside(n) or _sw_dist[idx(n)] >= 0 or not free_cell(n):
				continue
			var nd: int = _sw_dist[idx(cur)] + 1
			var gd: int = gdist[idx(n)]
			if gd >= 0 and float(nd) / ME_SPEED + 0.4 >= float(gd) / gsp:
				continue
			_sw_dist[idx(n)] = nd
			_sw_first[idx(n)] = k if cur == c else _sw_first[idx(cur)]
			q.append(n)


func _first_step(t: Vector2i) -> Vector2i:
	var k: int = _sw_first[idx(t)]
	return Vector2i.ZERO if k < 0 else DIRS[k]


## How many steps the nearest wide-awake grub is from each cell.
func _grub_field(gs: Array) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(COLS * ROWS)
	dist.fill(-1)
	var q: Array = []
	for g in gs:
		if bool(g.stun):
			continue
		for gc in [g.c, g.to]:
			if inside(gc) and dist[idx(gc)] < 0:
				dist[idx(gc)] = 0
				q.append(gc)
	var h := 0
	while h < q.size():
		var cur: Vector2i = q[h]
		h += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if inside(n) and dist[idx(n)] < 0 and free_cell(n):
				dist[idx(n)] = dist[idx(cur)] + 1
				q.append(n)
	return dist


## The neighbour cell farthest from the grubs (by walking), with room to
## keep running.
func _flee(c: Vector2i, gdist: PackedInt32Array) -> Vector2i:
	var best := Vector2i.ZERO
	var best_s := -999.0
	for d in [Vector2i.ZERO] + DIRS:
		var n: Vector2i = c + d
		if d != Vector2i.ZERO and not free_cell(n):
			continue
		var gd: int = gdist[idx(n)]
		var room := 0
		for d2 in DIRS:
			if free_cell(n + d2):
				room += 1
		var sc := (float(gd) if gd >= 0 else 20.0) + 0.3 * float(room)
		if sc > best_s:
			best_s = sc
			best = d
	return best


# ---------------------------------------------------------------- drawing
class FloorArt extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.03, 0.08))
		var f := Rect2(Vector2(FX, FY), Vector2(COLS, ROWS) * CELL)
		draw_rect(f, Color(0.06, 0.11, 0.2))
		for x in COLS + 1:
			draw_line(Vector2(FX + float(x) * CELL, FY), Vector2(FX + float(x) * CELL, FY + float(ROWS) * CELL), Color(0.1, 0.17, 0.3), 1.0)
		for y in ROWS + 1:
			draw_line(Vector2(FX, FY + float(y) * CELL), Vector2(FX + float(COLS) * CELL, FY + float(y) * CELL), Color(0.1, 0.17, 0.3), 1.0)
		var r := RandomNumberGenerator.new()
		r.seed = 2929
		for k in 120:
			var p := f.position + Vector2(r.randf() * f.size.x, r.randf() * f.size.y)
			draw_rect(Rect2(p, Vector2.ONE), Color(0.6, 0.8, 1.0, 0.12 + r.randf() * 0.15))
		# Stars, a band of aurora and frosty moon rocks either side of the field.
		for k in 60:
			var side := 0.0 if k % 2 == 0 else FX + float(COLS) * CELL + 2.0
			var p3 := Vector2(side + r.randf() * 38.0, r.randf() * VH)
			draw_rect(Rect2(p3, Vector2.ONE), Color(0.8, 0.9, 1.0, 0.3 + r.randf() * 0.5))
		for k in 160:
			var x := float(k) * 2.0 + 1.0
			if x > FX and x < FX + float(COLS) * CELL:
				continue
			var y := 6.0 + sin(x * 0.11) * 5.0
			var tall := 50.0 + 22.0 * sin(x * 0.07 + 1.0)
			var steps := 6
			for j in steps:
				var y0 := y + tall * float(j) / float(steps)
				var y1 := y + tall * float(j + 1) / float(steps)
				var a := 0.16 * (1.0 - float(j) / float(steps)) * (0.6 + 0.4 * sin(x * 0.23))
				draw_line(Vector2(x, y0), Vector2(x, y1), Color(0.3, 1.0, 0.7, a), 2.0)
		for k in 24:
			var side2 := 0.0 if k % 2 == 0 else FX + float(COLS) * CELL + 4.0
			var p2 := Vector2(side2 + r.randf() * 34.0, FY + 60.0 + r.randf() * (float(ROWS) * CELL - 60.0))
			var rr := 2.0 + r.randf() * 4.0
			draw_circle(p2, rr, Color(0.12, 0.16, 0.26))
			draw_circle(p2 - Vector2(rr, rr) * 0.3, rr * 0.5, Color(0.5, 0.65, 0.85, 0.25))


func draw_game() -> void:
	_draw_fence()
	for y in ROWS:
		for x in COLS:
			var k := cells[idx(Vector2i(x, y))]
			if k != EMPTY:
				var c := Vector2i(x, y)
				_draw_block(Vector2(c), k, eggs.has(idx(c)))
	for s in slides:
		_draw_block(s.pos, int(s.kind), bool(s.egg))
	for k in cracking:
		var p := px(Vector2(k.c as Vector2i))
		var f := clampf(1.0 - float(k.t) / 0.8, 0.0, 1.0)
		_draw_block(Vector2(k.c as Vector2i), ICE, false)
		_draw_egg(p, 0.4 + 0.6 * f)
		var jig := 0.0 if reduced else sin(t * 50.0) * 0.6 * f
		for j in 4:
			var a := float(j) * 1.6 + 0.5
			var mid := p + Vector2.from_angle(a) * 4.0 * f + Vector2(jig, 0)
			draw_line(p, mid, Color(0.15, 0.3, 0.5), 1.2)
			draw_line(mid, mid + Vector2.from_angle(a + 0.6) * 3.5 * f, Color(0.15, 0.3, 0.5), 1.0)
	for k in crumbles:
		var p2 := px(Vector2(k.c as Vector2i))
		var f2 := 1.0 - float(k.t) / 0.3
		for j in 4:
			var o := Vector2(-4.0 + 8.0 * float(j % 2), -4.0 + 8.0 * float(j / 2)) * (1.0 + f2)
			draw_rect(Rect2(p2 + o - Vector2(2, 2), Vector2(4, 4)), Color(0.7, 0.88, 1.0, 1.0 - f2))
	for g in grubs:
		if not bool(g.dead):
			_draw_grub(g)
	if state != "dead" and (inv <= 0.0 or reduced or int(t * 10.0) % 2 == 0):
		_draw_me()
	for b in bits:
		var a2 := clampf(float(b.life) * 2.5, 0.0, 1.0)
		draw_rect(Rect2((b.p as Vector2) - Vector2(1, 1), Vector2(2, 2)), Color(b.c as Color, a2))
	_draw_hud()


func _draw_fence() -> void:
	var r := Rect2(Vector2(FX, FY), Vector2(COLS, ROWS) * CELL).grow(2.0)
	var wob := 0.0 if reduced else sin(t * 60.0) * 1.5 * shake_t / 0.6
	var base := Color(0.3, 0.6, 1.0, 0.7)
	var hot := Color(0.8, 0.95, 1.0)
	var sides := [[Vector2i(-1, 0), r.position, r.position + Vector2(0, r.size.y), Vector2(wob, 0)],
		[Vector2i(1, 0), r.position + Vector2(r.size.x, 0), r.end, Vector2(wob, 0)],
		[Vector2i(0, -1), r.position, r.position + Vector2(r.size.x, 0), Vector2(0, wob)],
		[Vector2i(0, 1), r.position + Vector2(0, r.size.y), r.end, Vector2(0, wob)]]
	for sd in sides:
		var on: bool = shake_t > 0.0 and shake_side == (sd[0] as Vector2i)
		var off: Vector2 = sd[3] if on else Vector2.ZERO
		if on:
			glow_line((sd[1] as Vector2) + off, (sd[2] as Vector2) + off, hot, 2.0)
		else:
			draw_line(sd[1], sd[2], base, 2.0)
	# Posts at the corners.
	for p in [r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
		draw_circle(p, 2.5, Color(0.5, 0.75, 1.0))


func _draw_block(cp: Vector2, kind: int, egg: bool) -> void:
	var p := Vector2(FX, FY) + cp * CELL
	var r := Rect2(p + Vector2(0.5, 0.5), Vector2(CELL - 1.0, CELL - 1.0))
	if kind == CRYSTAL:
		draw_rect(r, Color(0.45, 0.25, 0.75))
		var c := r.get_center()
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color(0.8, 0.55, 1.0))
		draw_line(c + Vector2(0, -6), c + Vector2(0, 6), Color(1, 0.9, 1, 0.6), 1.0)
		draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), Color(1, 0.9, 1, 0.4), 1.0)
		var gl := 0.5 if reduced else 0.5 + 0.5 * sin(t * 4.0 + cp.x)
		draw_circle(c + Vector2(-2.5, -2.5), 1.2, Color(1, 1, 1, gl))
		draw_rect(r, Color(0.9, 0.7, 1.0), false, 1.0)
		return
	# Each block has its own frost: a shade and a few marks from its cell.
	var h := (int(cp.x * 7.0 + 0.5) * 73 + int(cp.y * 7.0 + 0.5) * 151) & 255
	var shade := 0.94 + 0.06 * float(h & 7) / 7.0
	draw_rect(r, Color(0.5, 0.76, 0.93) * shade)
	draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color(0.6, 0.84, 0.97) * shade)
	draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(0.92, 0.98, 1.0), 1.5)
	draw_line(r.position, r.position + Vector2(0, r.size.y), Color(0.85, 0.95, 1.0), 1.5)
	draw_line(r.position + Vector2(r.size.x, 0), r.end, Color(0.24, 0.45, 0.66), 1.5)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(0.24, 0.45, 0.66), 1.5)
	if h & 1:
		draw_line(r.position + Vector2(3, 9), r.position + Vector2(8, 4), Color(1, 1, 1, 0.55), 1.0)
	else:
		draw_line(r.position + Vector2(4, 11), r.position + Vector2(11, 4), Color(1, 1, 1, 0.45), 1.0)
		draw_line(r.position + Vector2(8, 12), r.position + Vector2(12, 8), Color(1, 1, 1, 0.3), 1.0)
	if (h >> 3) & 3 == 0:
		draw_line(r.position + Vector2(10, 3), r.position + Vector2(12, 7), Color(0.3, 0.55, 0.78, 0.6), 1.0)
	if egg and reveal_t > 0.0 and (reduced or int(t * 6.0) % 2 == 0):
		_draw_egg(r.get_center(), 1.0)


## A grub curled up inside a block, about to hatch.
func _draw_egg(c: Vector2, a: float) -> void:
	draw_circle(c, 5.0, Color(0.45, 0.85, 0.3, 0.35 * a))
	draw_circle(c + Vector2(-1.5, 1.0), 2.6, Color(0.4, 0.78, 0.28, a))
	draw_circle(c + Vector2(1.5, -1.0), 3.0, Color(0.48, 0.88, 0.32, a))
	draw_circle(c + Vector2(2.2, -1.8), 0.8, Color(1, 1, 1, a))


func _draw_grub(g: Dictionary) -> void:
	var p := px(g.p)
	var d := Vector2(g.d as Vector2i)
	if d == Vector2.ZERO:
		d = Vector2.DOWN
	var stun := float(g.stun) > 0.0
	var body := Color(0.45, 0.85, 0.3)
	if stun:
		body = Color(0.55, 0.65, 0.75)
	elif angry(g):
		body = Color(0.95, 0.45, 0.3)
	var wig := 0.0 if reduced or stun else sin(t * 12.0 + p.x) * 1.2
	var side := d.orthogonal()
	draw_circle(p - d * 5.0 + side * wig, 3.0, body.darkened(0.25))
	draw_circle(p - d * 1.5 - side * wig, 3.8, body.darkened(0.1))
	draw_circle(p + d * 2.5, 4.4, body)
	var eye := p + d * 3.5
	draw_circle(eye + side * 1.8, 1.3, WHITE)
	draw_circle(eye - side * 1.8, 1.3, WHITE)
	draw_circle(eye + side * 1.8 + d * 0.5, 0.6, INK)
	draw_circle(eye - side * 1.8 + d * 0.5, 0.6, INK)
	if stun and not reduced:
		for k in 3:
			var a := t * 5.0 + TAU * float(k) / 3.0
			draw_circle(p + Vector2(cos(a) * 5.0, -7.0 + sin(a) * 1.5), 1.0, GOLD)


func _draw_me() -> void:
	var p := px(me)
	var f := Vector2(face)
	var bob := 0.0 if reduced else absf(sin(t * 14.0)) * (1.0 if me.distance_to(Vector2(me_to)) > 0.01 else 0.0)
	draw_circle(p + Vector2(-3, 5), 1.8, Color(0.3, 0.3, 0.35))
	draw_circle(p + Vector2(3, 5), 1.8, Color(0.3, 0.3, 0.35))
	draw_circle(p + Vector2(0, -bob), 6.0, Color(1.0, 0.6, 0.2))
	draw_circle(p + Vector2(-1.5, -2.0 - bob), 2.0, Color(1.0, 0.8, 0.5))
	# The visor looks the way you face.
	var vc := p + f * 2.5 + Vector2(0, -bob)
	draw_line(vc - f.orthogonal() * 3.5, vc + f.orthogonal() * 3.5, Color(0.15, 0.2, 0.35), 3.0)
	draw_line(vc - f.orthogonal() * 2.5, vc + f.orthogonal() * 2.5, Color(0.4, 0.9, 1.0), 1.2)
	draw_line(p + Vector2(2, -5 - bob), p + Vector2(4, -10 - bob), Color(0.8, 0.8, 0.85), 1.0)
	draw_circle(p + Vector2(4, -10.5 - bob), 1.2, GREEN)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(FX, 17), 11, CYAN)
	for k in mini(lives, 5):
		var lp := Vector2(FX + 100.0 + 13.0 * float(k), 12)
		draw_circle(lp, 4.5, Color(1.0, 0.6, 0.2))
		draw_line(lp + Vector2(-3, 0.5), lp + Vector2(3, 0.5), Color(0.15, 0.2, 0.35), 2.0)
		draw_line(lp + Vector2(-2, 0.5), lp + Vector2(2, 0.5), Color(0.4, 0.9, 1.0), 1.0)
	var left := grubs_left()
	for k in mini(left, 12):
		var gp := Vector2(FX + COLS * CELL - 5.0 - 9.0 * float(k), 12)
		draw_circle(gp + Vector2(-1.5, 1.0), 2.0, Color(0.38, 0.72, 0.26))
		draw_circle(gp + Vector2(1.0, -0.5), 2.6, Color(0.45, 0.85, 0.3))
		draw_circle(gp + Vector2(1.8, -1.2), 0.7, WHITE)
	text("M%d" % level, Vector2(VW - 6.0, 17), 8, WHITE, 1.0, false)

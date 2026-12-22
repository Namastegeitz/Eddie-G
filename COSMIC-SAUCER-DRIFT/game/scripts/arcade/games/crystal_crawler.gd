extends ArcadeGame
## Crystal Crawler (segmented-bug shooter style). A Star Worm winds down
## through a field of space crystals towards your Harvester. Every segment
## you shoot turns into a new crystal and splits the worm in two; Skitterbots
## zigzag through your patch, Seedpods drop in sowing new crystals, and
## Sparkwings charge crystals so the worm dives straight at you. The
## creatures, crystals, colours and waves are this game's own.

const VW := 240.0
const VH := 320.0
const CELL := 10.0
const COLS := 24
const ROWS := 30
const TOP := 16.0                      # y of row 0
const ZONE_TOP := 24                   # first row of the Harvester's patch
const BOTTOM := ROWS - 1
const PLAYER_R := 4.0
const PLAYER_SPEED := 105.0
const SHOT_SPEED := 520.0
const WORM_LEN := 12
const CRYSTAL_HP := 4
const PTS := {"head": 100, "body": 10, "crystal": 1, "charged": 5, "seedpod": 200, "sparkwing": 1000, "repair": 5}
const EXTRA_EVERY := 12000
# Colours change every wave: [worm, crystals].
const PALETTES := [
	[Color(0.45, 1.0, 0.55), Color(0.4, 0.75, 1.0)],
	[Color(1.0, 0.55, 0.85), Color(0.5, 1.0, 0.85)],
	[Color(1.0, 0.8, 0.3), Color(0.75, 0.5, 1.0)],
	[Color(0.4, 0.9, 1.0), Color(1.0, 0.55, 0.45)],
	[Color(0.8, 0.6, 1.0), Color(0.55, 1.0, 0.4)],
	[Color(1.0, 0.45, 0.4), Color(1.0, 0.85, 0.4)],
]

var crystals := {}                     # Vector2i -> {hp, charged}
var worms: Array = []                  # chains: Array of segments {c, r, pc, pr, dx, dy, dive}
var worm_t := 0.0                      # 0..1 between cell moves (for smooth drawing)
var pp := Vector2.ZERO                 # the Harvester
var alive := true
var dead_t := 0.0
var shot := Vector2(-1, -1)            # one shot at a time (x < 0: none)
var skitter := {}                      # p, v, t (empty when none)
var seedpod := {}                      # p, hits, speed
var sparkwing := {}                    # p, dx
var parts: Array = []
var skitter_t := 6.0
var spark_t := 18.0
var zone_head_t := 7.0
var clear_t := 0.0
var next_extra := EXTRA_EVERY
var segs_hit := 0
var heads_hit := 0
var skitters_hit := 0
var _last_ptr := Vector2(-1, -1)


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "WAVE %d" % level]


func over_line() -> String:
	return "%d segments  ·  %d heads  ·  wave %d" % [segs_hit, heads_hit, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_EVERY
	segs_hit = 0
	heads_hit = 0
	skitters_hit = 0
	crystals.clear()
	# A field of crystals, thinner in the Harvester's patch.
	var n := 0
	while n < 46:
		var c := rng.randi_range(0, COLS - 1)
		var r := rng.randi_range(1, BOTTOM - 1)
		if r >= ZONE_TOP and rng.randf() < 0.7:
			continue
		var k := Vector2i(c, r)
		if not crystals.has(k):
			crystals[k] = {"hp": CRYSTAL_HP, "charged": false}
			n += 1
	_start_wave()


func _start_wave() -> void:
	worms.clear()
	skitter = {}
	seedpod = {}
	sparkwing = {}
	shot = Vector2(-1, -1)
	alive = true
	pp = Vector2(VW * 0.5, cell_pos(Vector2i(0, BOTTOM)).y)
	crystals.erase(cell_of(pp))
	worm_t = 0.0
	clear_t = 0.0
	skitter_t = rng.randf_range(4.0, 8.0)
	spark_t = rng.randf_range(14.0, 22.0)
	zone_head_t = 7.0
	# One long worm plus a loose head for every wave after the first.
	var extra := mini(level - 1, 6)
	var c0 := rng.randi_range(8, COLS - 9)
	worms.append(make_worm(c0, 0, WORM_LEN - extra, 1 if rng.randf() < 0.5 else -1))
	for k in extra:
		worms.append(make_worm(rng.randi_range(1, COLS - 2), 0, 1, 1 if k % 2 == 0 else -1))


## A worm whose body waits above the top edge and unrolls as the head moves.
func make_worm(c: int, r: int, n: int, dx: int) -> Array:
	var chain: Array = []
	for k in n:
		var rr := r if k == 0 else -1
		chain.append({"c": c, "r": rr, "pc": c, "pr": rr - (1 if k == 0 else 0), "dx": dx, "dy": 1, "dive": false})
	return chain


func cell_pos(k: Vector2i) -> Vector2:
	return Vector2((float(k.x) + 0.5) * CELL, TOP + (float(k.y) + 0.5) * CELL)


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floorf(p.x / CELL)), int(floorf((p.y - TOP) / CELL)))


func seg_pos(s: Dictionary) -> Vector2:
	var a := cell_pos(Vector2i(int(s.pc), int(s.pr)))
	var b := cell_pos(Vector2i(int(s.c), int(s.r)))
	return a.lerp(b, worm_t)


func move_period() -> float:
	return 1.0 / (8.0 + 0.6 * float(mini(level - 1, 8)))


func segment_count() -> int:
	var n := 0
	for w: Array in worms:
		n += w.size()
	return n


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	if not alive:
		dead_t -= dt
		if dead_t <= 0.0:
			if lives <= 0:
				game_over()
				return
			_repair()
			_start_wave()
		return
	_move_player(dt, inp)
	_tick_shot(dt, inp)
	# The worms move cell by cell.
	worm_t += dt / move_period()
	while worm_t >= 1.0:
		worm_t -= 1.0
		for w: Array in worms:
			_advance(w)
	_tick_zone_heads(dt)
	_tick_skitter(dt)
	_tick_seedpod(dt)
	_tick_sparkwing(dt)
	if not alive:
		return
	# Touching anything that crawls is the end of this Harvester.
	for w: Array in worms:
		for s: Dictionary in w:
			if int(s.r) >= 0 and seg_pos(s).distance_to(pp) < PLAYER_R + 3.8:
				_die()
				return
	if not skitter.is_empty() and Vector2(skitter.p).distance_to(pp) < PLAYER_R + 5.0:
		_die()
		return
	if not seedpod.is_empty() and Vector2(seedpod.p).distance_to(pp) < PLAYER_R + 4.0:
		_die()
		return
	if score >= next_extra:
		next_extra += EXTRA_EVERY
		lives += 1
		sfx("extra")
		popup("EXTRA HARVESTER!", Vector2(VW * 0.5, 140), GREEN, 1.5)
	if worms.is_empty():
		clear_t += dt
		if clear_t > 1.2:
			level += 1
			sfx("level")
			popup("WAVE %d" % level, Vector2(VW * 0.5, 120), CYAN, 1.5)
			var keep_p := pp
			_start_wave()
			pp = keep_p


func _move_player(dt: float, inp: ArcadeInput) -> void:
	var d := inp.dir
	if inp.pointer_down:
		# Touch: drag anywhere and the Harvester follows your finger's moves.
		if _last_ptr.x >= 0.0 and not inp.pointer_just:
			var delta := (inp.pointer - _last_ptr) * 1.25
			_slide(delta)
		_last_ptr = inp.pointer
	elif inp.pointer.x >= 0.0 and inp.pointer != _last_ptr and not inp.pointer_up:
		# Mouse on a computer: the Harvester heads for the pointer.
		var want := inp.pointer - pp
		_slide(want.limit_length(PLAYER_SPEED * 1.6 * dt))
		_last_ptr = inp.pointer
	else:
		if inp.pointer_up:
			_last_ptr = Vector2(-1, -1)
	if d.length() > 0.05:
		_slide(d.limit_length(1.0) * PLAYER_SPEED * dt)


## Moves the Harvester, one axis at a time, stopping at crystals and the patch's edges.
func _slide(delta: Vector2) -> void:
	var lo := Vector2(PLAYER_R + 1.0, TOP + float(ZONE_TOP) * CELL + PLAYER_R)
	var hi := Vector2(VW - PLAYER_R - 1.0, TOP + float(ROWS) * CELL - PLAYER_R)
	var steps := int(ceilf(delta.length() / 3.0))
	if steps <= 0:
		return
	var part := delta / float(steps)
	for i in steps:
		var nx := clampf(pp.x + part.x, lo.x, hi.x)
		if not _blocked(Vector2(nx, pp.y)):
			pp.x = nx
		var ny := clampf(pp.y + part.y, lo.y, hi.y)
		if not _blocked(Vector2(pp.x, ny)):
			pp.y = ny


func _blocked(p: Vector2) -> bool:
	var k := cell_of(p)
	for ox in range(-1, 2):
		for oy in range(-1, 2):
			var q := Vector2i(k.x + ox, k.y + oy)
			if crystals.has(q):
				var cp := cell_pos(q)
				if absf(p.x - cp.x) < 4.0 + PLAYER_R - 0.5 and absf(p.y - cp.y) < 4.0 + PLAYER_R - 0.5:
					return true
	return false


func _tick_shot(dt: float, inp: ArcadeInput) -> void:
	if shot.x < 0.0:
		if inp.a or inp.a_just or inp.pointer_down:
			shot = pp + Vector2(0, -6)
			sfx("shoot", 1.5, -10.0)
		else:
			return
	# Sub-steps so the fast shot can't skip over anything.
	var travel := SHOT_SPEED * dt
	var n := int(ceilf(travel / 4.0))
	for i in n:
		shot.y -= travel / float(n)
		if shot.y < TOP:
			shot = Vector2(-1, -1)
			return
		if _shot_hits():
			shot = Vector2(-1, -1)
			return


func _shot_hits() -> bool:
	# Worm segments.
	for wi in worms.size():
		var w: Array = worms[wi]
		for si in w.size():
			var s: Dictionary = w[si]
			if int(s.r) < 0:
				continue
			if seg_pos(s).distance_to(shot) < 5.0:
				_hit_segment(wi, si)
				return true
	if not skitter.is_empty() and Vector2(skitter.p).distance_to(shot) < 6.0:
		var dist := Vector2(skitter.p).distance_to(pp)
		var pts := 900 if dist < 26.0 else (600 if dist < 52.0 else 300)
		add_score(pts, Vector2(skitter.p) + Vector2(0, -8), PINK)
		skitters_hit += 1
		_burst(skitter.p, PINK, 18)
		sfx("hit", 0.8)
		skitter = {}
		skitter_t = rng.randf_range(4.0, 9.0)
		return true
	if not seedpod.is_empty() and Vector2(seedpod.p).distance_to(shot) < 5.5:
		seedpod.hits = int(seedpod.hits) + 1
		if int(seedpod.hits) >= 2:
			add_score(int(PTS.seedpod), Vector2(seedpod.p), GOLD)
			_burst(seedpod.p, GOLD, 14)
			sfx("pop")
			seedpod = {}
		else:
			seedpod.speed = float(seedpod.speed) * 2.2
			sfx("bounce", 1.4, -6.0)
		return true
	if not sparkwing.is_empty() and Vector2(sparkwing.p).distance_to(shot) < 7.0:
		add_score(int(PTS.sparkwing), Vector2(sparkwing.p) + Vector2(0, -8), RED)
		_burst(sparkwing.p, RED, 20)
		sfx("bonus")
		sparkwing = {}
		return true
	var k := cell_of(shot)
	if crystals.has(k):
		var cp := cell_pos(k)
		if absf(shot.x - cp.x) < 4.5 and absf(shot.y - cp.y) < 4.5:
			var cr: Dictionary = crystals[k]
			cr.hp = int(cr.hp) - 1
			if int(cr.hp) <= 0:
				add_score(int(PTS.charged if bool(cr.charged) else PTS.crystal))
				crystals.erase(k)
				_burst(cp, palette()[1], 6)
				sfx("pop", 1.6, -8.0)
			else:
				sfx("hit", 1.8, -12.0)
			return true
	return false


## A shot segment becomes a crystal; the worm splits there.
func _hit_segment(wi: int, si: int) -> void:
	var w: Array = worms[wi]
	var s: Dictionary = w[si]
	var head := si == 0
	add_score(int(PTS.head if head else PTS.body), seg_pos(s) + Vector2(0, -6), GOLD if head else WHITE)
	segs_hit += 1
	if head:
		heads_hit += 1
	_burst(seg_pos(s), palette()[0], 10)
	sfx("hit" if not head else "boom", 1.2, -4.0)
	var k := Vector2i(int(s.c), int(s.r))
	if k.y >= 0 and k.y < ROWS and k.x >= 0 and k.x < COLS and not crystals.has(k) and cell_of(pp) != k:
		crystals[k] = {"hp": CRYSTAL_HP, "charged": false}
	var front := w.slice(0, si)
	var back := w.slice(si + 1)
	worms.remove_at(wi)
	if not back.is_empty():
		worms.insert(wi, back)
	if not front.is_empty():
		worms.insert(wi, front)


## One cell move for a worm: the head steers, the body follows.
func _advance(w: Array) -> void:
	for i in range(w.size() - 1, 0, -1):
		var s: Dictionary = w[i]
		var a: Dictionary = w[i - 1]
		s.pc = s.c
		s.pr = s.r
		s.c = a.c
		s.r = a.r
		s.dx = a.dx
		s.dy = a.dy
		s.dive = a.dive
	var h: Dictionary = w[0]
	h.pc = h.c
	h.pr = h.r
	var c := int(h.c)
	var r := int(h.r)
	if bool(h.dive):
		if r < BOTTOM:
			h.r = r + 1
			return
		h.dive = false
		h.dy = -1
	var nc := c + int(h.dx)
	var k := Vector2i(nc, r)
	var blocked := nc < 0 or nc >= COLS or crystals.has(k)
	if blocked:
		if crystals.has(k) and bool(crystals[k].charged) and r < ZONE_TOP:
			h.dive = true
		var nr := r + int(h.dy)
		if nr > BOTTOM:
			h.dy = -1
			nr = r - 1
		elif int(h.dy) < 0 and nr < ZONE_TOP:
			h.dy = 1
			nr = r + 1
		h.r = nr
		h.dx = -int(h.dx)
	else:
		h.c = nc


## While any of the worm is in your patch, fresh heads crawl in from the sides.
func _tick_zone_heads(dt: float) -> void:
	var in_zone := false
	for w: Array in worms:
		for s: Dictionary in w:
			if int(s.r) >= ZONE_TOP:
				in_zone = true
	if not in_zone:
		zone_head_t = maxf(zone_head_t, 3.0)
		return
	zone_head_t -= dt
	if zone_head_t <= 0.0:
		zone_head_t = maxf(7.0 - 0.5 * float(level), 3.5)
		var left := rng.randf() < 0.5
		var head: Array = make_worm(0 if left else COLS - 1, ZONE_TOP, 1, 1 if left else -1)
		head[0].pr = ZONE_TOP
		head[0].pc = -1 if left else COLS
		worms.append(head)
		sfx("move", 0.7, -6.0)


func _tick_skitter(dt: float) -> void:
	if skitter.is_empty():
		skitter_t -= dt
		if skitter_t <= 0.0:
			var left := rng.randf() < 0.5
			var y := TOP + (float(ZONE_TOP) - 2.0) * CELL
			var dir_x := 1.0 if left else -1.0
			skitter = {"p": Vector2(-6.0 if left else VW + 6.0, y), "v": Vector2(dir_x, 1.0), "dir_x": dir_x, "t": 0.6}
			sfx("warp", 1.6, -8.0)
		return
	var spd := 62.0 + 4.0 * float(mini(level, 6))
	skitter.t = float(skitter.t) - dt
	var v: Vector2 = skitter.v
	if float(skitter.t) <= 0.0:
		# Zigzag: mostly diagonal across the patch, now and then straight up or down.
		skitter.t = rng.randf_range(0.35, 0.9)
		v.x = float(skitter.dir_x) if rng.randf() < 0.7 else 0.0
	var p: Vector2 = Vector2(skitter.p) + Vector2(v.x * 0.6, v.y) * spd * dt
	var top_y := TOP + (float(ZONE_TOP) - 3.0) * CELL
	var bot_y := TOP + float(ROWS) * CELL - 5.0
	if p.y < top_y:
		p.y = top_y
		v.y = 1.0
	elif p.y > bot_y:
		p.y = bot_y
		v.y = -1.0
	skitter.v = v
	skitter.p = p
	# It nibbles crystals it runs over.
	var k := cell_of(p)
	if crystals.has(k) and rng.randf() < 0.05:
		crystals.erase(k)
	if p.x < -10.0 or p.x > VW + 10.0:
		skitter = {}
		skitter_t = rng.randf_range(3.0, 8.0)


## Seedpods drop in when your patch is short of crystals, sowing new ones.
func _tick_seedpod(dt: float) -> void:
	if seedpod.is_empty():
		if level < 2:
			return
		var in_zone := 0
		for k: Vector2i in crystals:
			if k.y >= ZONE_TOP:
				in_zone += 1
		if in_zone < 4 + mini(level, 5) and rng.randf() < dt * 0.4:
			var c := rng.randi_range(0, COLS - 1)
			seedpod = {"p": Vector2(cell_pos(Vector2i(c, 0)).x, TOP - 4.0), "hits": 0, "speed": 90.0, "last_r": -1}
			sfx("drain", 1.6, -8.0)
		return
	var p: Vector2 = seedpod.p
	p.y += float(seedpod.speed) * dt
	seedpod.p = p
	var k := cell_of(p)
	if k.y != int(seedpod.last_r) and k.y >= 0 and k.y < BOTTOM:
		seedpod.last_r = k.y
		if rng.randf() < 0.28 and not crystals.has(k) and cell_of(pp) != k:
			crystals[k] = {"hp": CRYSTAL_HP, "charged": false}
	if p.y > VH + 6.0:
		seedpod = {}


## Sparkwings glide across the upper field, charging crystals they pass.
func _tick_sparkwing(dt: float) -> void:
	if sparkwing.is_empty():
		if level < 3:
			return
		spark_t -= dt
		if spark_t <= 0.0:
			spark_t = rng.randf_range(14.0, 22.0)
			var left := rng.randf() < 0.5
			var r := rng.randi_range(3, ZONE_TOP - 5)
			sparkwing = {"p": Vector2(-8.0 if left else VW + 8.0, cell_pos(Vector2i(0, r)).y), "dx": 1.0 if left else -1.0}
			sfx("warp", 0.9, -8.0)
		return
	var p: Vector2 = sparkwing.p
	p.x += float(sparkwing.dx) * 42.0 * dt
	sparkwing.p = p
	var k := cell_of(p)
	if crystals.has(k):
		crystals[k].charged = true
	if p.x < -12.0 or p.x > VW + 12.0:
		sparkwing = {}


func _die() -> void:
	alive = false
	lives -= 1
	dead_t = 2.0
	shot = Vector2(-1, -1)
	_burst(pp, Color(1.0, 0.85, 0.5), 30)
	sfx("die")
	flash(Color(1.0, 0.4, 0.3), 0.15)
	if not reduced:
		shake(2.5, 0.4)


## After a lost Harvester, damaged and charged crystals are made whole (5 each).
func _repair() -> void:
	var n := 0
	for k: Vector2i in crystals:
		var cr: Dictionary = crystals[k]
		if int(cr.hp) < CRYSTAL_HP or bool(cr.charged):
			cr.hp = CRYSTAL_HP
			cr.charged = false
			n += 1
	if n > 0:
		add_score(n * int(PTS.repair))
		popup("REPAIRED %d  +%d" % [n, n * int(PTS.repair)], Vector2(VW * 0.5, 150), GREEN, 1.4)
		sfx("coin", 1.0, -6.0)


func palette() -> Array:
	return PALETTES[(level - 1) % PALETTES.size()]


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 180:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 80.0), "t": rng.randf_range(0.25, 0.6), "c": c})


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
## Keeps firing, lines up under the most urgent segment, and steps to the
## safest nearby spot in its patch when something crawls close.
func bot(inp: ArcadeInput) -> void:
	if not alive:
		return
	inp.a = true
	# Danger map: cells that a worm, Skitterbot or Seedpod will soon be in.
	var danger := {}
	for w: Array in worms:
		for s: Dictionary in w:
			var r := int(s.r)
			if r < ZONE_TOP - 3:
				continue
			var c := int(s.c)
			var dx := int(s.dx)
			for k in range(-1, 5):
				danger[Vector2i(c + dx * k, r)] = true
			for k in range(-2, 3):
				danger[Vector2i(c + k, r + int(s.dy))] = true
				danger[Vector2i(c + k, r + 1)] = true
	if not skitter.is_empty():
		var sp: Vector2 = skitter.p
		for pt: Vector2 in [sp, sp + Vector2(skitter.v) * 30.0, sp + Vector2(Vector2(skitter.v).x, -Vector2(skitter.v).y) * 30.0]:
			var kc := cell_of(pt)
			for ox in range(-2, 3):
				for oy in range(-2, 3):
					danger[Vector2i(kc.x + ox, kc.y + oy)] = true
	if not seedpod.is_empty():
		var kc := cell_of(seedpod.p)
		for oy in range(0, ROWS):
			for ox in range(-1, 2):
				danger[Vector2i(kc.x + ox, oy)] = true
	# Target: the lowest segment, led along its row for the shot's flight time.
	var aim_x := pp.x
	var best := -INF
	for w: Array in worms:
		for i in w.size():
			var s: Dictionary = w[i]
			if int(s.r) < 0:
				continue
			var sp := seg_pos(s)
			var tt := (pp.y - sp.y) / SHOT_SPEED
			var lead := sp.x + float(s.dx) * tt / move_period() * CELL
			var pri := sp.y + (12.0 if i == 0 else 0.0)
			if pri > best:
				best = pri
				aim_x = clampf(lead, 4.0, VW - 4.0)
	if not skitter.is_empty() and Vector2(skitter.p).distance_to(pp) < 60.0:
		aim_x = Vector2(skitter.p).x
	# Choose a spot: safe, near the aim column, low in the patch.
	var here := cell_of(pp)
	var goal := pp
	var best_cost := INF
	for oy in range(ZONE_TOP, ROWS):
		for ox in range(-4, 5):
			var k := Vector2i(here.x + ox, oy)
			if k.x < 0 or k.x >= COLS or crystals.has(k):
				continue
			var cp := cell_pos(k)
			var cost := absf(cp.x - aim_x) * 0.08 + float(BOTTOM - oy) * 0.35 + absf(float(ox)) * 0.1
			if danger.has(k):
				cost += 30.0
			# Crossing danger on the way there.
			var steps := maxi(absi(ox), absi(oy - here.y))
			for st in range(1, steps + 1):
				var mid := Vector2i(here.x + roundi(float(ox) * float(st) / float(steps)), here.y + roundi(float(oy - here.y) * float(st) / float(steps)))
				if danger.has(mid):
					cost += 8.0
				if crystals.has(mid):
					cost += 4.0
			if cost < best_cost:
				best_cost = cost
				goal = cp
	if absf(goal.y - pp.y) < 2.0 and absf(aim_x - pp.x) < 5.0 and not danger.has(here):
		goal.x = aim_x
	var to := goal - pp
	if to.length() > 1.0:
		inp.dir = (to / 6.0).limit_length(1.0)


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	# Soft glow over the patch and a faint grid.
	var zy := TOP + float(ZONE_TOP) * CELL
	draw_rect(Rect2(0, zy, VW, VH - zy), Color(0.3, 0.6, 1.0, 0.04))
	draw_line(Vector2(0, zy), Vector2(VW, zy), Color(0.3, 0.6, 1.0, 0.18), 1.0)
	stars(45, 23)
	var pal := palette()
	for k: Vector2i in crystals:
		_draw_crystal(k, crystals[k], pal[1])
	for w: Array in worms:
		for i in range(w.size() - 1, -1, -1):
			var s: Dictionary = w[i]
			if int(s.r) < 0:
				continue
			_draw_segment(s, i == 0, pal[0], i)
	if not skitter.is_empty():
		_draw_skitter(skitter.p)
	if not seedpod.is_empty():
		_draw_seedpod(seedpod.p, int(seedpod.hits))
	if not sparkwing.is_empty():
		_draw_sparkwing(sparkwing.p, float(sparkwing.dx))
	if shot.x >= 0.0:
		draw_line(shot, shot + Vector2(0, 6), Color(1.0, 1.0, 0.7, 0.4), 3.0)
		draw_line(shot, shot + Vector2(0, 6), Color(1.0, 1.0, 0.85), 1.2)
	if alive:
		_draw_harvester(pp, 1.0)
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) / 0.3, 0.0, 1.0)))
	# HUD.
	draw_rect(Rect2(0, 0, VW, TOP - 2.0), Color(0.0, 0.0, 0.03, 0.85))
	text(UiKit.num(score), Vector2(5, 7), 10, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 7), 8, GOLD, 0.5)
	text("WAVE %d" % level, Vector2(VW - 5, 7), 8, VIOLET, 1.0)
	for k in mini(lives - 1, 6):
		_draw_harvester(Vector2(VW * 0.5 + 50.0 + 9.0 * float(k), 7.5), 0.6)


## A space crystal: a faceted gem that shrinks as it's chipped; charged ones glow red.
func _draw_crystal(k: Vector2i, cr: Dictionary, c: Color) -> void:
	var p := cell_pos(k)
	var f := 0.45 + 0.55 * float(cr.hp) / float(CRYSTAL_HP)
	var col := c
	if bool(cr.charged):
		col = RED.lerp(GOLD, 0.5 + 0.5 * sin(t * 6.0 + float(k.x)))
	var h := 4.6 * f
	var w := 3.4 * f
	draw_circle(p, 4.8 * f, Color(col, 0.12))
	var gem := PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, -h * 0.25), p + Vector2(w * 0.7, h), p + Vector2(-w * 0.7, h), p + Vector2(-w, -h * 0.25)])
	draw_colored_polygon(gem, Color(col.darkened(0.55), 0.95))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, -h * 0.25), p + Vector2(0, h * 0.2)]), Color(col.lightened(0.2), 0.75))
	gem.append(gem[0])
	draw_polyline(gem, col, 0.8)
	if bool(cr.charged):
		draw_circle(p, 5.5, Color(RED, 0.15))


## A worm segment: a round glowing bead with little legs; the head has eyes and feelers.
func _draw_segment(s: Dictionary, head: bool, c: Color, i: int) -> void:
	var p := seg_pos(s)
	var wob := 0.0 if reduced else sin(t * 14.0 + float(i) * 0.9) * 0.8
	draw_circle(p, 5.6, Color(c, 0.18))
	# Legs.
	for side in [-1.0, 1.0]:
		draw_line(p + Vector2(-2.5, 2.0), p + Vector2(-3.5, 4.5 + wob * side), Color(c.darkened(0.3), 0.9), 0.8)
		draw_line(p + Vector2(2.5, 2.0), p + Vector2(3.5, 4.5 - wob * side), Color(c.darkened(0.3), 0.9), 0.8)
	draw_circle(p, 4.2, c.darkened(0.35))
	draw_circle(p + Vector2(-0.8, -1.0), 2.6, c)
	draw_circle(p + Vector2(-1.4, -1.7), 0.9, Color(1, 1, 1, 0.7))
	if head:
		var dx := float(s.dx)
		var e := p + Vector2(dx * 1.8, -0.5)
		draw_circle(e + Vector2(0, -1.2), 1.2, WHITE)
		draw_circle(e + Vector2(0, 1.2), 1.2, WHITE)
		draw_circle(e + Vector2(dx * 0.4, -1.2), 0.6, INK)
		draw_circle(e + Vector2(dx * 0.4, 1.2), 0.6, INK)
		draw_line(p + Vector2(dx * 2.5, -3.0), p + Vector2(dx * 5.0, -6.0 + wob), c, 0.8)
		draw_line(p + Vector2(dx * 2.5, -3.0), p + Vector2(dx * 1.0, -6.5 - wob), c, 0.8)
		draw_circle(p + Vector2(dx * 5.0, -6.0 + wob), 0.8, GOLD)
		draw_circle(p + Vector2(dx * 1.0, -6.5 - wob), 0.8, GOLD)


## A Skitterbot: a little round robot on six springy legs.
func _draw_skitter(p: Vector2) -> void:
	var bob := 0.0 if reduced else sin(t * 22.0) * 1.0
	for k in 3:
		var a := -0.5 + 0.5 * float(k)
		draw_line(p, p + Vector2(-6.5, 3.5 + a * 4.0 + bob), PINK, 0.9)
		draw_line(p, p + Vector2(6.5, 3.5 + a * 4.0 - bob), PINK, 0.9)
	draw_circle(p, 6.5, Color(PINK, 0.15))
	draw_circle(p, 3.8, Color(0.45, 0.1, 0.35))
	draw_arc(p, 3.8, 0.0, TAU, 16, PINK, 0.9)
	draw_circle(p + Vector2(-1.3, -0.6), 0.9, GOLD)
	draw_circle(p + Vector2(1.3, -0.6), 0.9, GOLD)


## A Seedpod: a falling husk trailing sparks; cracked once hit.
func _draw_seedpod(p: Vector2, hits: int) -> void:
	draw_line(p + Vector2(0, -10), p + Vector2(0, -3), Color(GOLD, 0.35), 2.0)
	draw_circle(p, 5.0, Color(GOLD, 0.15))
	var pod := PackedVector2Array([p + Vector2(0, 5), p + Vector2(3.5, 0), p + Vector2(2.5, -4), p + Vector2(-2.5, -4), p + Vector2(-3.5, 0)])
	draw_colored_polygon(pod, Color(0.55, 0.4, 0.1))
	pod.append(pod[0])
	draw_polyline(pod, GOLD, 0.9)
	if hits > 0:
		draw_line(p + Vector2(-1.5, -3), p + Vector2(1.0, 0.5), WHITE, 0.8)
		draw_line(p + Vector2(1.0, 0.5), p + Vector2(-0.5, 3), WHITE, 0.8)


## A Sparkwing: a moth of red light with crackling wings.
func _draw_sparkwing(p: Vector2, dx: float) -> void:
	var flap := 1.0 if reduced else 0.6 + 0.4 * absf(sin(t * 12.0))
	draw_circle(p, 8.0, Color(RED, 0.12))
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(-4.0, -6.0 * flap), p + Vector2(-7.0, -2.0)]), Color(1.0, 0.4, 0.3, 0.8))
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(4.0, -6.0 * flap), p + Vector2(7.0, -2.0)]), Color(1.0, 0.4, 0.3, 0.8))
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(-5.0, 3.0 * flap), p + Vector2(-2.0, 4.0)]), Color(1.0, 0.7, 0.3, 0.8))
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(5.0, 3.0 * flap), p + Vector2(2.0, 4.0)]), Color(1.0, 0.7, 0.3, 0.8))
	draw_line(p + Vector2(-dx * 2.0, 0), p + Vector2(dx * 3.0, 0), GOLD, 1.6)
	draw_circle(p + Vector2(dx * 3.0, 0), 1.0, WHITE)


## The Harvester: a small domed crystal-cutter with a glowing tip.
func _draw_harvester(p: Vector2, k: float) -> void:
	if k >= 1.0:
		draw_circle(p, 7.0, Color(CYAN, 0.12))
	var body := PackedVector2Array([p + Vector2(-4.5, 3.5) * k, p + Vector2(-3.5, -1.0) * k, p + Vector2(0, -5.5) * k, p + Vector2(3.5, -1.0) * k, p + Vector2(4.5, 3.5) * k])
	draw_colored_polygon(body, Color(0.85, 0.9, 1.0))
	body.append(body[0])
	draw_polyline(body, CYAN, 0.8 * k)
	draw_circle(p + Vector2(0, 0.5) * k, 1.7 * k, Color(0.2, 0.5, 0.9))
	draw_circle(p + Vector2(0, -5.5) * k, 1.0 * k, GOLD)
	draw_line(p + Vector2(-3.0, 3.5) * k, p + Vector2(3.0, 3.5) * k, Color(GOLD, 0.8), k)

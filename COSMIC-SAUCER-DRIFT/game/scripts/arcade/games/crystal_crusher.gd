extends ArcadeGame
## Crystal Crusher (brick breaker style). Bounce a plasma orb off your saucer
## paddle to shatter walls of space crystals. Blue crystals break in one hit,
## violet in two, gold in three; steel never breaks. Broken crystals sometimes
## drop a capsule: W wide saucer, T triple orb, C catch, L lasers, S slow orb,
## + an extra saucer. Clear every breakable crystal to reach the next sector.

const VW := 240.0
const VH := 320.0
const TOP := 24.0                 # score bar
const COLS := 10
const BW := 22.0
const BH := 9.0
const GAP := 2.0
const ROW0 := 46.0
const PAD_Y := 296.0
const PAD_W := 36.0
const PAD_H := 7.0
const PAD_SPEED := 230.0
const BALL_R := 3.2
const SPEED0 := 150.0
const SPEED_MAX := 265.0
const CAP_FALL := 55.0
const POWER_SECS := 14.0
const EXTRA_EVERY := 5000

## Sector layouts: one string per row, one char per column.
## . empty  1 one-hit  2 two-hit  3 three-hit  # steel
const LAYOUTS := [
	["..........", "1111111111", "1111111111", "2222222222", "1111111111", "1111111111"],
	["....11....", "...1221...", "..122221..", ".12233221.", "..122221..", "...1221...", "....11...."],
	["1.1.1.1.1.", ".2.2.2.2.2", "1.1.1.1.1.", ".2.2.2.2.2", "1.1.1.1.1.", ".1.1.1.1.1"],
	["...2222...", "..211112..", ".21111112.", "2222222222", ".1.1..1.1.", "1........1"],
	["3333333333", "2........2", "2.111111.2", "2.1####1.2", "2.111111.2", "2........2", "2222222222"],
	["1........1", "21......12", "321....123", "#321..123#", "..321123..", "...3223...", "....##...."],
	["2.2.2.2.2.", "#1#1#1#1#1", "2.2.2.2.2.", "1#1#1#1#1#", "2.2.2.2.2.", "3333333333"],
	["..######..", ".#333333#.", "#32222223#", "#21111112#", "#21111112#", ".#222222#.", "..1....1.."],
]

var paddle_x := VW * 0.5
var paddle_w := PAD_W
var balls: Array = []             # {p: Vector2, v: Vector2, stuck: bool, off: float}
var bricks: Array = []            # {r: Rect2, hp: int, max: int, steel: bool, c: Color}
var caps: Array = []              # {p: Vector2, kind: String}
var bolts: Array = []             # laser bolts {p: Vector2}
var power := {"wide": 0.0, "catch": 0.0, "laser": 0.0, "slow": 0.0}
var speed := SPEED0
var serve_t := 0.0
var clear_t := 0.0
var lost_t := 0.0
var next_extra := EXTRA_EVERY
var hits := 0
var broken := 0
var _laser_cd := 0.0
var _last_ptr := Vector2(-1, -1)
var _sparks: Array = []           # {p, v, t, c}


func view_size() -> Vector2:
	return Vector2(VW, VH)


func reset() -> void:
	lives = 3
	next_extra = EXTRA_EVERY
	broken = 0
	_build_level()


func hud_lines() -> Array:
	return ["SAUCERS %d" % lives, "SECTOR %d" % level]


func over_line() -> String:
	return "%d crystals shattered  ·  reached sector %d" % [broken, level]


# ---------------------------------------------------------------- levels
func _build_level() -> void:
	bricks.clear()
	caps.clear()
	bolts.clear()
	_sparks.clear()
	var lay: Array = LAYOUTS[(level - 1) % LAYOUTS.size()]
	var tough := (level - 1) / LAYOUTS.size()       # later loops: everything one hit tougher
	var row_c := [Color(0.35, 0.85, 1.0), Color(0.3, 1.0, 0.75), Color(0.55, 0.65, 1.0), Color(1.0, 0.5, 0.85), Color(1.0, 0.75, 0.35), Color(0.6, 1.0, 0.4), Color(0.45, 0.9, 1.0), Color(1.0, 0.6, 0.6)]
	for r in lay.size():
		var row: String = lay[r]
		for c in COLS:
			var ch := row[c] if c < row.length() else "."
			if ch == ".":
				continue
			var rect := Rect2(GAP + c * (BW + GAP) - 1.0, ROW0 + r * (BH + GAP), BW, BH)
			if ch == "#":
				bricks.append({"r": rect, "hp": 999, "max": 999, "steel": true, "c": Color(0.62, 0.64, 0.7), "row": r})
			else:
				var hp := int(ch) + tough
				var col: Color = row_c[r % row_c.size()]
				if hp == 2:
					col = Color(0.72, 0.45, 1.0)
				elif hp >= 3:
					col = GOLD
				bricks.append({"r": rect, "hp": hp, "max": hp, "steel": false, "c": col, "row": r})
	speed = SPEED0 + minf(12.0 * float(level - 1), 60.0)
	power = {"wide": 0.0, "catch": 0.0, "laser": 0.0, "slow": 0.0}
	paddle_w = PAD_W
	_serve()


func _serve() -> void:
	balls = [{"p": Vector2(paddle_x, PAD_Y - BALL_R - 1.0), "v": Vector2.ZERO, "stuck": true, "off": 0.0}]
	serve_t = 0.0


func breakable_left() -> int:
	var n := 0
	for b in bricks:
		if not b.steel:
			n += 1
	return n


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_sparks(dt)
	if clear_t > 0.0:
		clear_t -= dt
		if clear_t <= 0.0:
			level += 1
			_build_level()
		return
	if lost_t > 0.0:
		lost_t -= dt
		if lost_t <= 0.0:
			if lives <= 0:
				game_over()
			else:
				_serve()
		return
	for k: String in power:
		power[k] = maxf(float(power[k]) - dt, 0.0)
	paddle_w = lerpf(paddle_w, PAD_W * (1.6 if power.wide > 0.0 else 1.0), 0.2)
	_move_paddle(dt, inp)
	# Serve / release a caught orb.
	var fire := inp.a_just or inp.pointer_up and not _dragged
	serve_t += dt
	for b in balls:
		if b.stuck:
			b.p = Vector2(paddle_x + b.off, PAD_Y - BALL_R - 1.0)
			if fire or serve_t > 4.0:
				b.stuck = false
				var ang := deg_to_rad(-60.0 + 120.0 * clampf(0.5 + b.off / maxf(paddle_w, 1.0), 0.0, 1.0)) if b.off != 0.0 else deg_to_rad(rng.randf_range(-25.0, 25.0))
				b.v = Vector2(sin(ang), -cos(ang)) * _speed()
				sfx("bounce", 0.8)
	# Lasers.
	_laser_cd = maxf(_laser_cd - dt, 0.0)
	if power.laser > 0.0 and (inp.a or inp.pointer_down) and _laser_cd <= 0.0 and not _any_stuck():
		_laser_cd = 0.28
		bolts.append({"p": Vector2(paddle_x - paddle_w * 0.4, PAD_Y - 4.0)})
		bolts.append({"p": Vector2(paddle_x + paddle_w * 0.4, PAD_Y - 4.0)})
		sfx("laser")
	_tick_bolts(dt)
	_tick_balls(dt)
	_tick_caps(dt)
	if score >= next_extra:
		next_extra += EXTRA_EVERY
		lives += 1
		sfx("extra")
		popup("EXTRA SAUCER!", Vector2(VW * 0.5, 200), GREEN, 1.5)


var _dragged := false


func _move_paddle(dt: float, inp: ArcadeInput) -> void:
	var half := paddle_w * 0.5
	paddle_x += inp.dir.x * PAD_SPEED * dt
	if inp.pointer_down:
		# Touch: drag anywhere; the saucer follows the finger's movement.
		if _last_ptr.x >= 0.0 and not inp.pointer_just:
			var d := inp.pointer.x - _last_ptr.x
			paddle_x += d * 1.25
			if absf(d) > 0.5:
				_dragged = true
		else:
			_dragged = false
		_last_ptr = inp.pointer
	elif inp.pointer.x >= 0.0 and inp.pointer != _last_ptr and not inp.pointer_up:
		# Mouse on a computer: the saucer goes where the pointer is.
		paddle_x = lerpf(paddle_x, inp.pointer.x, 0.5)
		_last_ptr = inp.pointer
	if inp.pointer_up:
		_last_ptr = Vector2(-1, -1)
	paddle_x = clampf(paddle_x, half + 1.0, VW - half - 1.0)


func _speed() -> float:
	return speed * (0.7 if power.slow > 0.0 else 1.0)


func _any_stuck() -> bool:
	for b in balls:
		if b.stuck:
			return true
	return false


func _tick_balls(dt: float) -> void:
	for k in range(balls.size() - 1, -1, -1):
		if clear_t > 0.0:
			break
		var b: Dictionary = balls[k]
		if b.stuck:
			continue
		# Keep speed (with slow-down) and never go too flat.
		var want := _speed()
		var v: Vector2 = b.v
		if absf(v.y) < want * 0.25:
			v.y = signf(v.y if v.y != 0.0 else -1.0) * want * 0.25
		b.v = v.normalized() * want
		var sub := 3
		for s in sub:
			_ball_move(b, dt / float(sub))
			if b.p.y > VH + 6.0:
				break
		if b.p.y > VH + 6.0 and clear_t <= 0.0:
			balls.remove_at(k)
	if clear_t > 0.0:
		balls.clear()
		return
	if balls.is_empty() and lost_t <= 0.0:
		lives -= 1
		lost_t = 1.4
		power = {"wide": 0.0, "catch": 0.0, "laser": 0.0, "slow": 0.0}
		caps.clear()
		bolts.clear()
		sfx("die")
		shake(3.0, 0.35)
		flash(RED, 0.2)


func _ball_move(b: Dictionary, dt: float) -> void:
	var p: Vector2 = b.p
	var v: Vector2 = b.v
	# x then y, each with its own bounce (robust on a grid of crystals).
	p.x += v.x * dt
	if p.x < BALL_R:
		p.x = BALL_R
		v.x = absf(v.x)
		sfx("bounce2", 1.2, -6.0)
	elif p.x > VW - BALL_R:
		p.x = VW - BALL_R
		v.x = -absf(v.x)
		sfx("bounce2", 1.2, -6.0)
	var hit := _brick_at(p)
	if hit >= 0:
		var r: Rect2 = bricks[hit].r
		p.x = r.position.x - BALL_R - 0.01 if v.x > 0.0 else r.end.x + BALL_R + 0.01
		v.x = -v.x
		_damage(hit)
	p.y += v.y * dt
	if p.y < TOP + BALL_R:
		p.y = TOP + BALL_R
		v.y = absf(v.y)
		sfx("bounce2", 1.2, -6.0)
	hit = _brick_at(p)
	if hit >= 0:
		var r2: Rect2 = bricks[hit].r
		p.y = r2.position.y - BALL_R - 0.01 if v.y > 0.0 else r2.end.y + BALL_R + 0.01
		v.y = -v.y
		_damage(hit)
	# The saucer paddle: where it hits sets the angle.
	var half := paddle_w * 0.5
	if v.y > 0.0 and p.y + BALL_R >= PAD_Y - PAD_H * 0.5 and p.y - BALL_R <= PAD_Y + PAD_H * 0.5 \
			and p.x >= paddle_x - half - BALL_R and p.x <= paddle_x + half + BALL_R:
		var off := clampf((p.x - paddle_x) / (half + BALL_R), -1.0, 1.0)
		var ang := deg_to_rad(60.0 * off)
		v = Vector2(sin(ang), -cos(ang)) * v.length()
		p.y = PAD_Y - PAD_H * 0.5 - BALL_R - 0.01
		hits += 1
		speed = minf(speed + 1.5, SPEED_MAX)
		sfx("bounce", 1.0 + 0.2 * absf(off))
		if power.catch > 0.0:
			b.stuck = true
			b.off = p.x - paddle_x
			serve_t = 0.0
	b.p = p
	b.v = v


func _brick_at(p: Vector2) -> int:
	if p.y > ROW0 + 12.0 * (BH + GAP) + BALL_R:
		return -1
	for i in bricks.size():
		var r: Rect2 = bricks[i].r
		if p.x + BALL_R > r.position.x and p.x - BALL_R < r.end.x and p.y + BALL_R > r.position.y and p.y - BALL_R < r.end.y:
			return i
	return -1


func _damage(i: int) -> void:
	var br: Dictionary = bricks[i]
	var at: Vector2 = br.r.get_center()
	if br.steel:
		sfx("hit", 1.6, -4.0)
		_burst(at, Color(0.8, 0.8, 0.9), 3)
		return
	br.hp -= 1
	if br.hp > 0:
		add_score(20)
		sfx("target", 0.9 + 0.1 * float(br.hp))
		_burst(at, br.c, 4)
		return
	var rows := 8
	var pts := 10 * maxi(1, rows - int(br.row)) + 20 * (int(br.max) - 1)
	add_score(pts, at, br.c.lightened(0.3))
	broken += 1
	sfx("pop", 0.9 + 0.05 * float(int(br.row) % 6))
	_burst(at, br.c, 10)
	bricks.remove_at(i)
	# Capsule?
	if rng.randf() < 0.12 and caps.size() < 3:
		var kinds := ["wide", "wide", "triple", "triple", "catch", "laser", "laser", "slow", "life"]
		caps.append({"p": at, "kind": kinds[rng.randi() % kinds.size()]})
	if breakable_left() == 0:
		clear_t = 1.8
		add_score(500 * level, Vector2(VW * 0.5, 150), CYAN)
		sfx("level")
		flash(CYAN, 0.25)


func _tick_bolts(dt: float) -> void:
	for k in range(bolts.size() - 1, -1, -1):
		var p: Vector2 = bolts[k].p
		p.y -= 300.0 * dt
		bolts[k].p = p
		var hit := _brick_at(p)
		if hit >= 0:
			_damage(hit)
			bolts.remove_at(k)
		elif p.y < TOP:
			bolts.remove_at(k)


func _tick_caps(dt: float) -> void:
	for k in range(caps.size() - 1, -1, -1):
		var c: Dictionary = caps[k]
		c.p.y += CAP_FALL * dt
		var half := paddle_w * 0.5
		if c.p.y >= PAD_Y - 6.0 and c.p.y <= PAD_Y + 6.0 and absf(c.p.x - paddle_x) < half + 8.0:
			_collect(String(c.kind), c.p)
			caps.remove_at(k)
		elif c.p.y > VH + 8.0:
			caps.remove_at(k)


func _collect(kind: String, at: Vector2) -> void:
	add_score(50, at, GREEN)
	sfx("powerup")
	match kind:
		"wide":
			power.wide = POWER_SECS
			popup("WIDE SAUCER", at + Vector2(0, -14), CYAN)
		"catch":
			power.catch = POWER_SECS
			popup("CATCH", at + Vector2(0, -14), GREEN)
		"laser":
			power.laser = POWER_SECS * 0.8
			popup("LASERS", at + Vector2(0, -14), RED)
		"slow":
			power.slow = POWER_SECS
			popup("SLOW ORB", at + Vector2(0, -14), VIOLET)
		"triple":
			popup("TRIPLE ORB", at + Vector2(0, -14), GOLD)
			var src: Dictionary = balls[0] if not balls.is_empty() else {}
			if not src.is_empty():
				if src.stuck:
					src.stuck = false
					src.v = Vector2(0, -1) * _speed()
				for a: float in [-0.45, 0.45]:
					balls.append({"p": src.p, "v": Vector2(src.v).rotated(a), "stuck": false, "off": 0.0})
		"life":
			lives += 1
			popup("EXTRA SAUCER!", at + Vector2(0, -14), GREEN)
			sfx("extra")


func _burst(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		var a := rng.randf() * TAU
		_sparks.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 70.0), "t": rng.randf_range(0.25, 0.5), "c": c})
	while _sparks.size() > 80:
		_sparks.pop_front()


func _tick_sparks(dt: float) -> void:
	for k in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[k]
		s.t -= dt
		s.p += s.v * dt
		s.v.y += 60.0 * dt
		if s.t <= 0.0:
			_sparks.remove_at(k)


# ---------------------------------------------------------------- bot (attract mode and tests)
## Meet the lowest falling orb where it will cross the paddle line (walls
## folded in), aiming a little off-centre so it angles towards crystals.
func bot(inp: ArcadeInput) -> void:
	if clear_t > 0.0 or lost_t > 0.0:
		return
	var target := VW * 0.5
	var best_t := INF
	for b in balls:
		if b.stuck:
			inp.a_just = serve_t > 0.4
			continue
		var v: Vector2 = b.v
		if v.y <= 0.0:
			continue
		var tt: float = (PAD_Y - float(b.p.y)) / v.y
		if tt < best_t:
			best_t = tt
			target = _fold(b.p.x + v.x * tt)
	if best_t == INF:
		# Nothing falling: catch a capsule if one is near, else follow the orb.
		for c in caps:
			if c.p.y > PAD_Y - 90.0 and String(c.kind) != "slow":
				target = c.p.x
		if not balls.is_empty() and caps.is_empty():
			target = balls[0].p.x
	else:
		# Aim: hit with the side away from the nearest crystals' centre.
		var aim := _crystals_x()
		target += clampf((target - aim) * 0.12, -paddle_w * 0.3, paddle_w * 0.3)
	var d := target - paddle_x
	inp.dir.x = clampf(d / 6.0, -1.0, 1.0)
	if power.laser > 0.0:
		inp.a = true


func _fold(x: float) -> float:
	var w := VW - BALL_R * 2.0
	var u := fposmod(x - BALL_R, w * 2.0)
	return BALL_R + (u if u <= w else w * 2.0 - u)


func _crystals_x() -> float:
	var sx := 0.0
	var n := 0
	for b in bricks:
		if not b.steel:
			sx += b.r.get_center().x
			n += 1
	return sx / float(n) if n > 0 else VW * 0.5


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	# Nebula backdrop.
	for k in 6:
		var y := TOP + k * (VH - TOP) / 6.0
		draw_rect(Rect2(0, y, VW, (VH - TOP) / 6.0), Color(0.06 + 0.015 * k, 0.02, 0.1 + 0.02 * k))
	stars(50, 23)
	draw_rect(Rect2(0, 0, VW, TOP), Color(0, 0, 0, 0.6))
	text(UiKit.num(score), Vector2(6, 12), 11, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 12), 9, GOLD, 0.5)
	for k in mini(lives, 6):
		_saucer_icon(Vector2(VW - 10.0 - 13.0 * k, 12), 0.45)
	glow_line(Vector2(0.5, TOP), Vector2(0.5, VH), Color(0.4, 0.5, 1.0), 1.0)
	glow_line(Vector2(VW - 0.5, TOP), Vector2(VW - 0.5, VH), Color(0.4, 0.5, 1.0), 1.0)
	glow_line(Vector2(0, TOP + 0.5), Vector2(VW, TOP + 0.5), Color(0.4, 0.5, 1.0), 1.0)
	for br in bricks:
		_crystal(br)
	for s in _sparks:
		draw_rect(Rect2(s.p - Vector2.ONE, Vector2(2, 2)), Color(s.c, clampf(s.t * 3.0, 0.0, 1.0)))
	for c in caps:
		_capsule(c.p, String(c.kind))
	for bo in bolts:
		glow_line(bo.p, bo.p + Vector2(0, 7), RED, 1.4)
	for b in balls:
		var bp: Vector2 = b.p
		if not b.stuck:
			draw_line(bp, bp - Vector2(b.v).normalized() * 9.0, Color(CYAN, 0.25), BALL_R * 1.6)
		glow_circle(bp, BALL_R, Color(0.75, 1.0, 1.0))
		draw_circle(bp, BALL_R * 0.5, Color.WHITE)
	if lost_t <= 0.0 or int(lost_t * 10.0) % 2 == 0:
		_paddle()
	if clear_t > 0.0:
		text("SECTOR CLEAR!", Vector2(VW * 0.5, 160), 18, CYAN, 0.5)
	elif _any_stuck() and not over:
		text("TAP / SPACE TO LAUNCH", Vector2(VW * 0.5, 250), 9, Color(1, 1, 1, 0.55 + 0.45 * sin(t * 5.0)), 0.5)
	if steps < 150 and not over:
		text("SECTOR %d" % level, Vector2(VW * 0.5, 200), 16, Color(VIOLET, clampf(2.5 - t, 0.0, 1.0)), 0.5)
	# power timers
	var py := PAD_Y + 12.0
	var px := 6.0
	for k: String in ["wide", "catch", "laser", "slow"]:
		if power[k] > 0.0:
			draw_rect(Rect2(px, py, 30.0 * power[k] / POWER_SECS, 2), {"wide": CYAN, "catch": GREEN, "laser": RED, "slow": VIOLET}[k])
			px += 34.0


func _crystal(br: Dictionary) -> void:
	var r: Rect2 = br.r
	var c: Color = br.c
	if br.steel:
		draw_rect(r, Color(0.35, 0.37, 0.42))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(0.75, 0.78, 0.85))
		draw_rect(r, Color(0.8, 0.82, 0.9), false, 0.8)
		for k in 2:
			draw_circle(r.position + Vector2(3 + k * (r.size.x - 6), r.size.y * 0.5), 0.8, Color(0.2, 0.2, 0.25))
		return
	# A faceted gem: a darker body, a bright upper facet and a glint.
	var p := r.position
	var s := r.size
	var body := PackedVector2Array([p + Vector2(2, 0), p + Vector2(s.x - 2, 0), p + Vector2(s.x, s.y * 0.5), p + Vector2(s.x - 2, s.y), p + Vector2(2, s.y), p + Vector2(0, s.y * 0.5)])
	draw_colored_polygon(body, c.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([p + Vector2(2, 0), p + Vector2(s.x - 2, 0), p + Vector2(s.x - 5, s.y * 0.45), p + Vector2(5, s.y * 0.45)]), c.lightened(0.25))
	draw_polyline(body + PackedVector2Array([body[0]]), c.lightened(0.5), 0.6)
	var glint := 0.5 + 0.5 * sin(t * 2.0 + p.x * 0.1 + p.y * 0.2)
	draw_line(p + Vector2(4, 1.5), p + Vector2(8, 1.5), Color(1, 1, 1, 0.4 + 0.4 * glint), 0.8)
	if int(br.hp) < int(br.max):
		draw_line(p + Vector2(s.x * 0.3, 0), p + Vector2(s.x * 0.45, s.y), Color(0, 0, 0, 0.6), 0.8)
		draw_line(p + Vector2(s.x * 0.45, s.y * 0.5), p + Vector2(s.x * 0.7, s.y * 0.2), Color(0, 0, 0, 0.5), 0.7)


func _capsule(at: Vector2, kind: String) -> void:
	var c: Color = {"wide": CYAN, "triple": GOLD, "catch": GREEN, "laser": RED, "slow": VIOLET, "life": PINK}[kind]
	var r := Rect2(at - Vector2(9, 4), Vector2(18, 8))
	draw_rect(r.grow(1.5), Color(c, 0.25))
	draw_rect(r, c.darkened(0.3))
	draw_rect(Rect2(r.position, Vector2(18, 3)), c.lightened(0.3))
	var letter: String = {"wide": "W", "triple": "T", "catch": "C", "laser": "L", "slow": "S", "life": "+"}[kind]
	text(letter, at + Vector2(0, 0.5), 8, Color.WHITE, 0.5, false)


func _paddle() -> void:
	var half := paddle_w * 0.5
	var at := Vector2(paddle_x, PAD_Y)
	var hull := PackedVector2Array()
	for k in 17:
		var a := PI * float(k) / 16.0
		hull.append(at + Vector2(-cos(a) * half, sin(a) * PAD_H * 0.55))
	for k in 17:
		var a := PI * float(k) / 16.0
		hull.append(at + Vector2(cos(a) * half, -sin(a) * PAD_H * 0.35))
	draw_colored_polygon(hull, Color(0.7, 0.72, 0.82))
	draw_polyline(hull, Color(0.95, 0.95, 1.0), 0.8)
	draw_circle(at + Vector2(0, -PAD_H * 0.4), PAD_H * 0.55, Color(0.5, 0.9, 1.0, 0.8))
	for k in 5:
		var x := -half * 0.7 + half * 1.4 * float(k) / 4.0
		draw_circle(at + Vector2(x, PAD_H * 0.15), 0.9, CYAN if (int(t * 6.0) + k) % 2 == 0 else PINK)
	if power.laser > 0.0:
		for sx: float in [-0.4, 0.4]:
			draw_rect(Rect2(at + Vector2(paddle_w * sx - 1.0, -PAD_H * 0.9), Vector2(2, 4)), RED)
	if power.catch > 0.0:
		draw_line(at + Vector2(-half * 0.8, -PAD_H * 0.35), at + Vector2(half * 0.8, -PAD_H * 0.35), Color(GREEN, 0.7), 1.0)


func _saucer_icon(at: Vector2, k: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-10, 0) * k, at + Vector2(10, 0) * k, at + Vector2(6, 3) * k, at + Vector2(-6, 3) * k]), Color(0.8, 0.82, 0.9))
	draw_circle(at + Vector2(0, -1.5) * k, 4.0 * k, Color(0.5, 0.9, 1.0))

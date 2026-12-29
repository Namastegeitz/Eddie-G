extends ArcadeGame
## Plasma Paddles (paddle duel style). Bat a plasma ball past a rival; first
## to 7 wins the match and a tougher rival steps up. The ball speeds up with
## every return, leaves the paddle's ends at a steep angle, and curves when
## hit by a moving paddle. Rivals, court and look are this game's own.

const VW := 320.0
const VH := 240.0
const TOP := 22.0                    # the court's top and bottom walls
const BOT := 234.0
const PAD_X := 14.0                  # your paddle's centre (the rival's is VW - PAD_X)
const PAD_W := 5.0
const PAD_H := 36.0
const KEY_SPEED := 250.0
const PTR_SPEED := 420.0
const BALL_R := 3.0
const SPEED_UP := 1.08
const MAX_SPEED := 360.0
const SPIN_K := 0.5                  # spin from the paddle's speed
const SPIN_FADE := 1.5
const WIN_AT := 7
const RIVALS := [
	{"name": "PIP-9", "c": Color(1.0, 0.35, 0.8)},
	{"name": "MAGNA", "c": Color(1.0, 0.84, 0.3)},
	{"name": "VOLTESSA", "c": Color(0.45, 1.0, 0.45)},
	{"name": "ORB WARDEN", "c": Color(0.65, 0.45, 1.0)},
	{"name": "THE HALO", "c": Color(1.0, 0.35, 0.3)},
]

var me_y := (TOP + BOT) * 0.5
var me_v := 0.0                      # your paddle's speed (for spin)
var foe_y := (TOP + BOT) * 0.5
var foe_v := 0.0
var ball := Vector2(VW * 0.5, (TOP + BOT) * 0.5)
var bvel := Vector2.ZERO
var spin := 0.0
var my_pts := 0
var foe_pts := 0
var state := "intro"                 # intro / serve / play / point / match
var state_t := 0.0
var serve_dir := -1.0                # which way the next serve goes
var rally := 0
var won := false                     # the last match
var matches := 0
var trail: Array = []
var parts: Array = []
var _last_ptr := Vector2(-1, -1)
var _ptr_target := -1.0
var _foe_target := (TOP + BOT) * 0.5
var _foe_err := 0.0
var _foe_planned := false


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.01, 0.01, 0.05)


func hud_lines() -> Array:
	return ["%d - %d" % [my_pts, foe_pts], "VS %s" % rival_name(), "MATCH %d" % level]


func over_line() -> String:
	return "%d matches won  ·  lost %d-%d to %s" % [matches, my_pts, foe_pts, rival_name()]


func rival() -> Dictionary:
	return RIVALS[(level - 1) % RIVALS.size()]


## The rival's name; on later laps of the line-up they come back as MK 2, MK 3...
func rival_name() -> String:
	@warning_ignore("integer_division")
	var lap := (level - 1) / RIVALS.size()
	return String(rival().name) + ("" if lap == 0 else " MK %d" % (lap + 1))


## The rival's paddle height, speed, how late it reacts and how far off it aims.
func foe_h() -> float:
	return maxf(PAD_H - 1.5 * float(level - 1), 26.0)


func foe_speed() -> float:
	return minf(110.0 + 30.0 * float(level - 1), 320.0)


func foe_wake() -> float:
	return maxf(0.6 - 0.06 * float(level - 1), 0.15) * VW      # the ball's x before it starts moving


func foe_err() -> float:
	return maxf(8.0 - 1.2 * float(level - 1), 2.0)


## The chance the rival misjudges a return completely.
func foe_miss() -> float:
	return maxf(0.22 - 0.034 * float(level - 1), 0.05)


func serve_speed() -> float:
	return minf(140.0 + 6.0 * float(level - 1), 190.0)


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 0
	matches = 0
	_new_match()


func _new_match() -> void:
	my_pts = 0
	foe_pts = 0
	me_y = (TOP + BOT) * 0.5
	foe_y = me_y
	serve_dir = -1.0 if rng.randf() < 0.5 else 1.0
	state = "intro"
	state_t = 2.0
	_park_ball()
	sfx("level")


func _park_ball() -> void:
	ball = Vector2(VW * 0.5, (TOP + BOT) * 0.5)
	bvel = Vector2.ZERO
	spin = 0.0
	rally = 0
	trail.clear()


func _serve() -> void:
	var a := rng.randf_range(-0.45, 0.45)
	bvel = Vector2(cos(a) * serve_dir, sin(a)) * serve_speed()
	ball = Vector2(VW * 0.5, rng.randf_range(TOP + 40.0, BOT - 40.0))
	state = "play"
	_foe_planned = false
	sfx("launch", 1.3, -8.0)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	_move_me(dt, inp)
	_move_foe(dt)
	match state:
		"intro":
			state_t -= dt
			if state_t <= 0.0:
				state = "serve"
				state_t = 0.9
		"serve":
			state_t -= dt
			if state_t <= 0.0:
				_serve()
		"play":
			_move_ball(dt)
		"point":
			state_t -= dt
			if state_t <= 0.0:
				if my_pts >= WIN_AT or foe_pts >= WIN_AT:
					_end_match()
				else:
					_park_ball()
					state = "serve"
					state_t = 0.6
		"match":
			state_t -= dt
			if state_t <= 0.0:
				if won:
					level += 1
					_new_match()
				else:
					game_over()


## Keys and sticks move the paddle; a touch or the mouse pulls it to the pointer.
func _move_me(dt: float, inp: ArcadeInput) -> void:
	var y0 := me_y
	if inp.pointer.x >= 0.0 and (inp.pointer != _last_ptr or inp.pointer_just or inp.pointer_down):
		_ptr_target = inp.pointer.y
	_last_ptr = inp.pointer
	if absf(inp.dir.y) > 0.05:
		_ptr_target = -1.0
		me_y += clampf(inp.dir.y, -1.0, 1.0) * KEY_SPEED * dt
	elif _ptr_target >= 0.0:
		me_y = move_toward(me_y, _ptr_target, PTR_SPEED * dt)
	var h := PAD_H * 0.5
	me_y = clampf(me_y, TOP + h, BOT - h)
	me_v = (me_y - y0) / dt


func _move_foe(dt: float) -> void:
	var y0 := foe_y
	var h := foe_h() * 0.5
	if state == "play" and bvel.x > 0.0:
		if ball.x >= foe_wake() or _foe_planned:
			if not _foe_planned:
				_foe_planned = true
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				_foe_err = rng.randf_range(-1.0, 1.0) * foe_err()
				if rng.randf() < foe_miss():
					_foe_err = (h + BALL_R + rng.randf_range(4.0, 14.0)) * side
				elif level >= 3 and rng.randf() < 0.45:
					# From the third rival on, it aims to hit with the paddle's end now and then.
					_foe_err += h * 0.6 * side
			_foe_target = predict_y(ball, bvel, spin, VW - PAD_X - PAD_W * 0.5 - BALL_R) + _foe_err
	else:
		_foe_planned = false
		_foe_target = lerpf(_foe_target, (TOP + BOT) * 0.5, 1.0 - exp(-1.0 * dt))
	foe_y = move_toward(foe_y, _foe_target, foe_speed() * dt)
	foe_y = clampf(foe_y, TOP + h, BOT - h)
	foe_v = (foe_y - y0) / dt


## Where the ball will cross x (walls and spin included).
func predict_y(p: Vector2, v: Vector2, s: float, x: float) -> float:
	var pp := p
	var vv := v
	var ss := s
	var dt := 1.0 / 60.0
	for k in 240:
		if (vv.x > 0.0 and pp.x >= x) or (vv.x < 0.0 and pp.x <= x) or absf(vv.x) < 1.0:
			break
		vv.y += ss * dt
		ss *= exp(-SPIN_FADE * dt)
		pp += vv * dt
		if pp.y < TOP + BALL_R:
			pp.y = 2.0 * (TOP + BALL_R) - pp.y
			vv.y = absf(vv.y)
			ss *= 0.5
		elif pp.y > BOT - BALL_R:
			pp.y = 2.0 * (BOT - BALL_R) - pp.y
			vv.y = -absf(vv.y)
			ss *= 0.5
	return pp.y


func _move_ball(dt: float) -> void:
	bvel.y += spin * dt
	spin *= exp(-SPIN_FADE * dt)
	var prev := ball
	ball += bvel * dt
	if ball.y < TOP + BALL_R:
		ball.y = 2.0 * (TOP + BALL_R) - ball.y
		bvel.y = absf(bvel.y)
		spin *= 0.5
		_wall_hit()
	elif ball.y > BOT - BALL_R:
		ball.y = 2.0 * (BOT - BALL_R) - ball.y
		bvel.y = -absf(bvel.y)
		spin *= 0.5
		_wall_hit()
	# Paddles: did the ball cross the paddle's face this step?
	var mx := PAD_X + PAD_W * 0.5 + BALL_R
	if bvel.x < 0.0 and prev.x >= mx and ball.x < mx:
		var yy := lerpf(prev.y, ball.y, (prev.x - mx) / maxf(prev.x - ball.x, 0.0001))
		if absf(yy - me_y) <= PAD_H * 0.5 + BALL_R:
			_hit(true, yy)
	var fx := VW - PAD_X - PAD_W * 0.5 - BALL_R
	if bvel.x > 0.0 and prev.x <= fx and ball.x > fx:
		var yy := lerpf(prev.y, ball.y, (fx - prev.x) / maxf(ball.x - prev.x, 0.0001))
		if absf(yy - foe_y) <= foe_h() * 0.5 + BALL_R:
			_hit(false, yy)
	trail.push_front(ball)
	if trail.size() > 12:
		trail.pop_back()
	if ball.x < -8.0:
		_point(false)
	elif ball.x > VW + 8.0:
		_point(true)


func _wall_hit() -> void:
	sfx("bounce2", 1.3, -10.0)
	_spark(ball, Color(0.6, 0.8, 1.0), 4)


## Off a paddle: back the other way, faster, angled by where it hit and
## curving if the paddle was moving.
func _hit(mine: bool, at_y: float) -> void:
	var py := me_y if mine else foe_y
	var h := (PAD_H if mine else foe_h()) * 0.5
	var pv := me_v if mine else foe_v
	var off := clampf((at_y - py) / h, -1.0, 1.0)
	var spd := minf(bvel.length() * SPEED_UP, MAX_SPEED)
	var a := off * 0.85
	var dir := Vector2(cos(a) * (1.0 if mine else -1.0), sin(a))
	bvel = dir * spd
	bvel.y += clampf(pv, -320.0, 320.0) * 0.15
	if absf(bvel.y) > absf(bvel.x) * 1.2:
		bvel.y = signf(bvel.y) * absf(bvel.x) * 1.2
	spin = clampf(pv, -320.0, 320.0) * SPIN_K
	ball.x = (PAD_X + PAD_W * 0.5 + BALL_R) if mine else (VW - PAD_X - PAD_W * 0.5 - BALL_R)
	ball.y = at_y
	rally += 1
	_foe_planned = false
	if mine:
		add_score(10)
	sfx("bounce", 0.9 + minf(spd / MAX_SPEED, 1.0) * 0.6, -4.0)
	_spark(ball, CYAN if mine else Color(rival().c), 8)


func _point(mine: bool) -> void:
	state = "point"
	state_t = 0.8
	if mine:
		my_pts += 1
		add_score(100 * level, Vector2(VW * 0.25, 84), GOLD)
		serve_dir = 1.0        # the one who lost the point gets the serve
		sfx("coin")
	else:
		foe_pts += 1
		serve_dir = -1.0
		sfx("die", 1.0, -4.0)
		if not reduced:
			shake(2.0, 0.25)
		flash(Color(rival().c), 0.15)


func _end_match() -> void:
	won = my_pts >= WIN_AT
	state = "match"
	state_t = 2.8
	if won:
		matches += 1
		add_score(1000 * level)
		if foe_pts == 0:
			add_score(2000)
		sfx("win")
	else:
		sfx("gameover")


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Reads the ball like the rival does, but sooner and more exactly, and now and
## then hits with the paddle's end or moves through the hit for spin.
var _bot_off := 0.0
var _bot_planned := false


func bot(inp: ArcadeInput) -> void:
	var target := (TOP + BOT) * 0.5
	if state == "play" and bvel.x < 0.0 and (ball.x < VW * 0.8 or _bot_planned):
		if not _bot_planned:
			_bot_planned = true
			_bot_off = rng.randf_range(-0.55, 0.55) * PAD_H * 0.5 + rng.randf_range(-3.0, 3.0)
			if rng.randf() < 0.03 + 0.07 * pow(bvel.length() / MAX_SPEED, 2.0):
				_bot_off = (PAD_H * 0.5 + BALL_R + rng.randf_range(4.0, 12.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
		target = predict_y(ball, bvel, spin, PAD_X + PAD_W * 0.5 + BALL_R) - _bot_off
	else:
		_bot_planned = false
	inp.analog = true
	inp.dir = Vector2(0.0, clampf((target - me_y) / 10.0, -1.0, 1.0))


# ---------------------------------------------------------------- sparks
func _spark(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 120:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 70.0), "t": rng.randf_range(0.2, 0.45), "c": c})


func _tick_parts(dt: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.9


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	var rc: Color = rival().c
	# The court: a faint grid, the walls and the centre line.
	for k in 9:
		var x := 32.0 * float(k + 1)
		draw_line(Vector2(x, TOP), Vector2(x, BOT), Color(0.3, 0.4, 0.8, 0.06), 1.0)
	for k in 6:
		var y := TOP + (BOT - TOP) * float(k + 1) / 7.0
		draw_line(Vector2(0, y), Vector2(VW, y), Color(0.3, 0.4, 0.8, 0.06), 1.0)
	# Walls shading from your colour to the rival's, goal lines, a centre ring.
	for k in 8:
		var x0 := VW * float(k) / 8.0
		var x1 := VW * float(k + 1) / 8.0
		var c := CYAN.lerp(rc, (float(k) + 0.5) / 8.0)
		glow_line(Vector2(x0, TOP), Vector2(x1, TOP), Color(c, 0.75), 1.3)
		glow_line(Vector2(x0, BOT), Vector2(x1, BOT), Color(c, 0.75), 1.3)
	draw_line(Vector2(1.5, TOP), Vector2(1.5, BOT), Color(CYAN, 0.25), 2.0)
	draw_line(Vector2(VW - 1.5, TOP), Vector2(VW - 1.5, BOT), Color(rc, 0.25), 2.0)
	var mid := Vector2(VW * 0.5, (TOP + BOT) * 0.5)
	draw_arc(mid, 26.0, 0.0, TAU, 40, Color(0.7, 0.8, 1.0, 0.18), 1.2)
	draw_circle(mid, 2.0, Color(0.7, 0.8, 1.0, 0.25))
	var y := TOP + 4.0
	while y < BOT - 2.0:
		var pulse := 0.25 if reduced else 0.2 + 0.15 * sin(t * 3.0 + y * 0.1)
		draw_rect(Rect2(VW * 0.5 - 0.8, y, 1.6, 5.0), Color(0.7, 0.8, 1.0, pulse))
		y += 10.0
	# The match score, big, and the rival's name.
	text(str(my_pts), Vector2(VW * 0.25, 46), 28, Color(CYAN, 0.55), 0.5)
	text(str(foe_pts), Vector2(VW * 0.75, 46), 28, Color(rc, 0.55), 0.5)
	text("YOU", Vector2(VW * 0.25, 66), 7, Color(CYAN, 0.6), 0.5, false)
	text(rival_name(), Vector2(VW * 0.75, 66), 7, Color(rc, 0.6), 0.5, false)
	# Paddles.
	_draw_paddle(PAD_X, me_y, PAD_H, CYAN)
	_draw_paddle(VW - PAD_X, foe_y, foe_h(), rc)
	# The ball, its trail and its spin.
	if state == "play" or state == "point":
		var spd := clampf(bvel.length() / MAX_SPEED, 0.0, 1.0)
		var bc := Color(1.0, 1.0 - spd * 0.5, 1.0 - spd * 0.8)
		for k in trail.size():
			var f := 1.0 - float(k) / float(trail.size())
			draw_circle(Vector2(trail[k]), BALL_R * (0.4 + 0.6 * f), Color(bc, (0.2 + 0.2 * spd) * f))
		draw_circle(ball, BALL_R * (2.2 + spd), Color(bc, 0.12 + 0.1 * spd))
		glow_circle(ball, BALL_R, bc)
		draw_circle(ball, BALL_R * 0.45, Color(1, 1, 1, 0.9))
		if absf(spin) > 15.0:
			var ra := t * signf(spin) * 14.0
			for k in 3:
				var a := ra + TAU * float(k) / 3.0
				draw_circle(ball + Vector2(cos(a), sin(a)) * (BALL_R + 1.6), 0.6, Color(0.6, 0.9, 1.0, clampf(absf(spin) / 120.0, 0.3, 1.0)))
	elif state == "serve":
		var blink := 1.0 if reduced else (0.4 + 0.6 * absf(sin(t * 6.0)))
		glow_circle(ball, BALL_R, Color(1, 1, 1, blink))
	for q in parts:
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), Color(q.c, clampf(float(q.t) * 3.0, 0.0, 1.0)))
	# The top line.
	text(UiKit.num(score), Vector2(6, 9), 10, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 9), 7, GOLD, 0.5, false)
	text("MATCH %d" % level, Vector2(VW - 6.0, 9), 7, WHITE, 1.0, false)
	match state:
		"intro":
			text("MATCH %d" % level, Vector2(VW * 0.5, 104), 9, WHITE, 0.5, false)
			text(rival_name(), Vector2(VW * 0.5, 122), 18, rc, 0.5)
			text("FIRST TO %d" % WIN_AT, Vector2(VW * 0.5, 142), 8, GOLD, 0.5, false)
		"match":
			if won:
				text("YOU WIN THE MATCH", Vector2(VW * 0.5, 118), 15, GOLD, 0.5)
				if foe_pts == 0:
					text("7-0!  +2,000", Vector2(VW * 0.5, 138), 9, GREEN, 0.5)
			else:
				text("%s WINS" % rival_name(), Vector2(VW * 0.5, 118), 15, rc, 0.5)


func _draw_paddle(x: float, y: float, h: float, c: Color) -> void:
	var r := Rect2(x - PAD_W * 0.5, y - h * 0.5, PAD_W, h)
	draw_rect(r.grow(4.0), Color(c, 0.06))
	draw_rect(r.grow(2.0), Color(c, 0.14))
	draw_rect(r, Color(c, 0.85))
	draw_rect(Rect2(r.position + Vector2(1.0, 1.5), Vector2(PAD_W - 2.0, h - 3.0)), Color(c.lightened(0.6), 0.8))
	# Little plasma arcs at the ends.
	if not reduced:
		var k := sin(t * 9.0 + x)
		draw_line(Vector2(x, y - h * 0.5), Vector2(x + k * 2.0, y - h * 0.5 - 2.0), Color(c, 0.6), 0.8)
		draw_line(Vector2(x, y + h * 0.5), Vector2(x - k * 2.0, y + h * 0.5 + 2.0), Color(c, 0.6), 0.8)

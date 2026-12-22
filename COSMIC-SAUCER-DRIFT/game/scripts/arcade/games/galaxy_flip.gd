extends ArcadeGame
## Galaxy Flip (pinball). An original space table: three planet pop bumpers,
## the U-F-O standup targets, a bank of four STAR drop targets, the Comet
## spinner lane, the Warp ramp and the Mothership scoop that locks balls for
## multiball. Points come only from hitting things on the table (bumpers,
## slingshot bumpers, targets, the ramp and the spinner). Reaching 20,000
## points in one game wins; then the game goes on for a high score.
##
## Kind to players on purpose (Eddie: "the player wins at least 97% of
## games"): a long ball saver on every ball, tractor-beam kickbacks in both
## outlanes, posts at the outlane mouths, a shield post between the flippers,
## extra balls from the ramp, high-scoring bumpers and 3-ball multiball.
## tests/pinball_winrate.gd proves the rate with an imperfect bot.

const VW := 240.0
const VH := 400.0
const WIN_SCORE := 20000
const BALLS := 3
const BALL_R := 4.5
const G := 380.0                  # the table's slope, in units/s^2
const DRAG := 0.10
const MAX_V := 860.0
const CELL := 20.0
const MAX_MOVE := 2.2             # most a ball moves in one physics sub-step

const FLIP_L := 32.0
const FLIP_R0 := 4.6
const FLIP_R1 := 2.6
const FLIP_REST := 0.4887         # 28 degrees below level
const FLIP_UP := -0.3840          # 22 degrees above level
const W_UP := 24.0                # flipper swing speed, rad/s
const W_DOWN := 13.0
const E_FLIP := 0.32
const PIVOT_L := Vector2(76, 348)
const PIVOT_R := Vector2(150, 348)

## Inlane guide: parallel to the resting flipper, 3.1 above its pivot (the
## flipper's pivot radius less the guide's own), ending over the pivot.
const GUIDE_END := Vector2(77.45, 345.26)
const GUIDE_TOP := Vector2(20, 314.7)
const LANE_X := 220.0             # plunger lane inner wall
const PLUNGER_AT := Vector2(228, 384)
const SCOOP := Vector2(186, 80)
const SPIN_Y := 150.0
const RAMP_MOUTH := Rect2(44, 160, 18, 30)
const RAMP_SPEED := 170.0         # up-speed needed to make the ramp
const RAMP_SECS := 1.1
const RAMP_OUT := Vector2(199, 284)
const BUMPERS := [Vector2(96, 128), Vector2(142, 120), Vector2(119, 163)]
const BUMPER_R := 11.0
const UFO_AT := [Vector2(86, 66), Vector2(113, 60), Vector2(140, 66)]
const DROP_X := 214.0
const DROP_Y0 := 150.0
const CENTER_POST := Vector2(113, 375)

# Tuning (kept as vars so tests can check the effect of each).
var ball_save_secs := 25.0
var shield_secs := 30.0
var bumper_base := 250
var extra_ball_ramps := [3, 7]
var extra_ball_score := 6000
var outlane_guard := 276.0       # how far down the outlane guide reaches

enum K { WALL, SLING, DROP, UFO, GATE, POST, BUMPER, CENTER }

# Colliders (packed arrays: quick in GDScript). Circles are stored in the
# grid as -(i + 1).
var _sa := PackedVector2Array()
var _sb := PackedVector2Array()
var _sr := PackedFloat32Array()
var _se := PackedFloat32Array()
var _sk := PackedInt32Array()
var _sid := PackedInt32Array()
var _sn := PackedVector2Array()
var _ca := PackedVector2Array()
var _cr := PackedFloat32Array()
var _ce := PackedFloat32Array()
var _ck := PackedInt32Array()
var _cid := PackedInt32Array()
var _cells: Array = []
var _gw := 0
var _gh := 0
var _arch := PackedVector2Array()
var _ramp_path := PackedVector2Array()
var _ramp_len := PackedFloat32Array()

# Table state.
var balls: Array = []             # {p, v, s: play|plunger|ramp|scoop|lock, t, still, auto}
var flips: Array = []             # {p, a, w, rest, up, sgn, held}
var drops := [true, true, true, true]
var drop_reset := 0.0
var ufo := [false, false, false]
var bumper_value := 150
var lock_lit := false
var locks := 0
var mult := 1
var kick := [true, true]
var shield_t := 0.0
var save_t := 0.0
var save_armed := true
var ramps := 0
var ball_no := 1
var extra_balls := 0
var won := false
var celebrate := 0.0
var keep_going := 0.0
var plunge := 0.0
var msg := ""
var msg_t := 0.0
var msg_c := GOLD
var hits := {"bumper": 0, "sling": 0, "drop": 0, "ufo": 0, "ramp": 0, "spinner": 0, "scoop": 0}
## Where every point came from: only things hit on the table (Eddie's rule).
var points_by := {"bumpers": 0, "targets": 0, "ramps": 0, "spinners": 0}
var drains := {"center": 0, "left_out": 0, "right_out": 0, "saved": 0, "kickback": 0, "lane": 0}
var _spin_left := 0
var _spin_tick := 0.0
var _spin_a := 0.0
var _spin_w := 0.0
var _bflash := [0.0, 0.0, 0.0]
var _sflash := [0.0, 0.0]
var _bcool := [0.0, 0.0, 0.0]
var _scool := [0.0, 0.0]
var _fw: Array = []
var _art: Node2D = null
var _extra_score_given := false

# The bot: flipper timing with random errors (attract mode and the win-rate test).
var bot_miss := 0.05              # chance it doesn't flip at all for a ball
var bot_late := 0.12              # chance it flips late
var bot_jitter := 0.07            # normal reaction time spread, seconds
var _brng := RandomNumberGenerator.new()
var _bst: Array = [{"m": 0, "t": 0.0}, {"m": 0, "t": 0.0}]
var _bp_wait := -1.0
var _bp_hold := 0.0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)       # the table art (a cached child) paints it


func hud_lines() -> Array:
	return ["BALL %d" % ball_no, "YOU WON!" if won else "GOAL 20,000"]


func over_line() -> String:
	if won:
		return "Galaxy conquered!  %d ramps  ·  %d bumper hits" % [ramps, int(hits.bumper)]
	return "Reach 20,000 to win  ·  %d ramps  ·  %d bumper hits" % [ramps, int(hits.bumper)]


# ---------------------------------------------------------------- the table
func reset() -> void:
	if _sa.is_empty():
		_build_table()
	_brng.seed = rng.seed ^ 0x5bd1e995
	lives = BALLS
	ball_no = 1
	balls.clear()
	flips = [
		{"p": PIVOT_L, "a": FLIP_REST, "w": 0.0, "rest": FLIP_REST, "up": FLIP_UP, "held": false},
		{"p": PIVOT_R, "a": PI - FLIP_REST, "w": 0.0, "rest": PI - FLIP_REST, "up": PI - FLIP_UP, "held": false},
	]
	drops = [true, true, true, true]
	ufo = [false, false, false]
	bumper_value = bumper_base
	lock_lit = false
	locks = 0
	mult = 1
	kick = [true, true]
	shield_t = 0.0
	save_t = 0.0
	save_armed = true
	ramps = 0
	extra_balls = 0
	won = false
	celebrate = 0.0
	keep_going = 0.0
	plunge = 0.0
	msg = ""
	msg_t = 0.0
	_extra_score_given = false
	for k: String in hits:
		hits[k] = 0
	for k: String in drains:
		drains[k] = 0
	for k: String in points_by:
		points_by[k] = 0
	_fw.clear()
	_bst = [{"m": 0, "t": 0.0}, {"m": 0, "t": 0.0}]
	_bp_wait = -1.0
	_serve()
	if _art == null:
		_art = TableArt.new()
		_art.g = self
		_art.show_behind_parent = true
		add_child(_art)


func _build_table() -> void:
	# The arch across the top.
	_arch = PackedVector2Array()
	for k in 19:
		var a := PI + PI * float(k) / 18.0
		_arch.append(Vector2(121.0 + 115.0 * cos(a), 80.0 + 58.0 * sin(a)))
	_poly(_arch)
	_seg(Vector2(6, 420), Vector2(6, 80))                     # left wall
	_seg(Vector2(236, 80), Vector2(236, 420))                 # right wall
	_seg(Vector2(LANE_X, 420), Vector2(LANE_X, 112))          # plunger lane wall
	# One-way gate at the top of the plunger lane: balls leave the lane but
	# can't fall back into it from the playfield.
	_seg(Vector2(LANE_X, 112), Vector2(236, 82), 1.2, 0.3, K.GATE, 0, Vector2(-30, -16).normalized())
	# Comet spinner lane (upper left).
	_seg(Vector2(28, 100), Vector2(28, 190))
	# Warp ramp mouth.
	_seg(Vector2(42, 160), Vector2(42, 194))
	_seg(Vector2(64, 160), Vector2(64, 194))
	_seg(Vector2(42, 160), Vector2(53, 152))                   # a roof, so nothing rests on it
	_seg(Vector2(53, 152), Vector2(64, 160))
	# Lower table, built for the left side and mirrored.
	for side in 2:
		var m := func(p: Vector2) -> Vector2: return p if side == 0 else Vector2(226.0 - p.x, p.y)
		_seg(m.call(Vector2(20, 294)), m.call(GUIDE_TOP))                 # outlane / inlane
		# The inlane guide meets the flipper's pivot at a tangent, so a ball
		# rolls straight onto the flipper (no notch to sit in).
		_seg(m.call(GUIDE_TOP), m.call(GUIDE_END))
		var A: Vector2 = m.call(Vector2(34, 276))
		var B: Vector2 = m.call(Vector2(34, 306))
		var C: Vector2 = m.call(Vector2(58, 320))
		_seg(A, B)
		_seg(B, C)
		_seg(C, A, 1.5, 0.55, K.SLING, side)                               # the kicking face
		_circle(m.call(Vector2(20, 292)), 3.2, 0.5, K.POST)                # outlane post
		# Outlane guide: a one-way rail above the outlane. A ball coming down
		# the side wall is steered into the inlane; a kickback passes up through.
		var g_end := Vector2(18, outlane_guard)
		var g_dir := (g_end - Vector2(6, 214)).orthogonal().normalized()   # up-right: the side it blocks
		_seg(m.call(Vector2(6, 214)), m.call(g_end), 1.2, 0.3, K.GATE, 0, g_dir if side == 0 else Vector2(-g_dir.x, g_dir.y))
		_circle(m.call(Vector2(34, 276)), 2.0, 0.4, K.POST)
	# Bumpers, targets, the shield post.
	for i in BUMPERS.size():
		_circle(BUMPERS[i], BUMPER_R, 0.6, K.BUMPER, i)
	for i in 3:
		var u: Vector2 = UFO_AT[i]
		_seg(u + Vector2(-6, 0), u + Vector2(6, 0), 2.0, 0.45, K.UFO, i)
	for i in 4:
		var y := DROP_Y0 + 14.0 * i
		_seg(Vector2(DROP_X, y), Vector2(DROP_X, y + 11.0), 2.2, 0.4, K.DROP, i)
	_circle(CENTER_POST, 2.8, 0.5, K.CENTER)
	# Little posts guarding the scoop and the spinner lane top.
	_circle(Vector2(174, 70), 2.0, 0.4, K.POST)
	_circle(Vector2(199, 92), 2.0, 0.4, K.POST)
	_make_grid()
	# The ramp's path (drawn; a ball rides it).
	_ramp_path = PackedVector2Array([Vector2(53, 176), Vector2(52, 132), Vector2(56, 94), Vector2(70, 62), Vector2(96, 44), Vector2(128, 38), Vector2(160, 44), Vector2(190, 58), Vector2(205, 88), Vector2(208, 130), Vector2(206, 180), Vector2(202, 230), Vector2(199, 266), RAMP_OUT])
	_ramp_len = PackedFloat32Array([0.0])
	for k in range(1, _ramp_path.size()):
		_ramp_len.append(_ramp_len[k - 1] + _ramp_path[k].distance_to(_ramp_path[k - 1]))


func _poly(pts: PackedVector2Array) -> void:
	for k in range(1, pts.size()):
		_seg(pts[k - 1], pts[k])


func _seg(a: Vector2, b: Vector2, r := 1.5, e := 0.35, kind := K.WALL, id := 0, one_way := Vector2.ZERO) -> void:
	_sa.append(a)
	_sb.append(b)
	_sr.append(r)
	_se.append(e)
	_sk.append(kind)
	_sid.append(id)
	_sn.append(one_way)


func _circle(c: Vector2, r: float, e: float, kind: int, id := 0) -> void:
	_ca.append(c)
	_cr.append(r)
	_ce.append(e)
	_ck.append(kind)
	_cid.append(id)


func _make_grid() -> void:
	_gw = int(ceil(VW / CELL))
	_gh = int(ceil((VH + 30.0) / CELL))
	_cells.clear()
	for k in _gw * _gh:
		_cells.append(PackedInt32Array())
	var pad := BALL_R + 1.0
	for i in _sa.size():
		var lo := Vector2(minf(_sa[i].x, _sb[i].x), minf(_sa[i].y, _sb[i].y)) - Vector2.ONE * (_sr[i] + pad)
		var hi := Vector2(maxf(_sa[i].x, _sb[i].x), maxf(_sa[i].y, _sb[i].y)) + Vector2.ONE * (_sr[i] + pad)
		_grid_add(lo, hi, i)
	for i in _ca.size():
		var rr := _cr[i] + pad
		_grid_add(_ca[i] - Vector2.ONE * rr, _ca[i] + Vector2.ONE * rr, -(i + 1))


func _grid_add(lo: Vector2, hi: Vector2, v: int) -> void:
	for gy in range(maxi(int(lo.y / CELL), 0), mini(int(hi.y / CELL), _gh - 1) + 1):
		for gx in range(maxi(int(lo.x / CELL), 0), mini(int(hi.x / CELL), _gw - 1) + 1):
			var c: PackedInt32Array = _cells[gy * _gw + gx]
			c.append(v)
			_cells[gy * _gw + gx] = c


# ---------------------------------------------------------------- balls
func _serve(auto := -1.0) -> void:
	balls.append({"p": PLUNGER_AT, "v": Vector2.ZERO, "s": "plunger", "t": 0.0, "still": 0.0, "auto": auto})


func _next_ball() -> void:
	ball_no += 1
	save_armed = true
	plunge = 0.0
	_say("BALL %d" % ball_no, CYAN)
	_serve()


func balls_active() -> int:
	var n := 0
	for b in balls:
		if String(b.s) != "lock":
			n += 1
	return n


func _say(s: String, c := GOLD, secs := 1.6) -> void:
	msg = s
	msg_c = c
	msg_t = secs


## Points from a hit on the table (multiball doubles them). kind: bumpers,
## targets, ramps or spinners. Winning is checked here.
func _pts(n: int, at: Vector2, c: Color, kind: String) -> void:
	add_score(n * mult, at, c)
	points_by[kind] += n * mult
	if not _extra_score_given and score >= extra_ball_score:
		_extra_score_given = true
		_extra_ball()
	if not won and score >= WIN_SCORE:
		_win()


func _extra_ball() -> void:
	lives += 1
	extra_balls += 1
	_say("EXTRA BALL!", GREEN, 2.0)
	sfx("extra")


func _win() -> void:
	won = true
	celebrate = 3.4
	keep_going = 0.0
	sfx("win")
	flash(GOLD, 0.6)
	shake(4.0, 0.5)
	# Fireworks: bursts across the table, one after another.
	for burst in 7:
		var at := Vector2(rng.randf_range(40, 190), rng.randf_range(80, 300))
		var c: Color = [GOLD, CYAN, PINK, GREEN, VIOLET, WHITE, GOLD][burst]
		var delay := 0.35 * burst
		for k in 22:
			var a := TAU * float(k) / 22.0 + rng.randf() * 0.2
			_fw.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(50, 95), "t": rng.randf_range(1.0, 1.8), "c": c, "d": delay})
	if not attract:
		ArcadeScores.set_flag(game_id, "won")


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	msg_t = maxf(msg_t - dt, 0.0)
	_tick_fw(dt)
	for k in 3:
		_bflash[k] = maxf(_bflash[k] - dt, 0.0)
		_bcool[k] = maxf(_bcool[k] - dt, 0.0)
	for k in 2:
		_sflash[k] = maxf(_sflash[k] - dt, 0.0)
		_scool[k] = maxf(_scool[k] - dt, 0.0)
	if celebrate > 0.0:
		# The win moment: the table holds still while the fireworks go.
		celebrate -= dt
		if celebrate <= 0.0:
			keep_going = 3.0
		return
	keep_going = maxf(keep_going - dt, 0.0)
	flips[0].held = inp.left
	flips[1].held = inp.right
	if inp.left_just or inp.right_just:
		sfx("flip", 1.0 if inp.left_just else 1.08, -4.0)
	shield_t = maxf(shield_t - dt, 0.0)
	var in_play := false
	for b in balls:
		if String(b.s) == "play" or String(b.s) == "ramp":
			in_play = true
	if in_play:
		save_t = maxf(save_t - dt, 0.0)
	if drop_reset > 0.0:
		drop_reset -= dt
		if drop_reset <= 0.0:
			drops = [true, true, true, true]
	_tick_special(dt, inp)
	_physics(dt)
	_tick_spinner(dt)


func _tick_special(dt: float, inp: ArcadeInput) -> void:
	var any_plunger := false
	for b in balls.duplicate():
		match String(b.s):
			"plunger":
				any_plunger = true
				b.p = PLUNGER_AT
				b.v = Vector2.ZERO
				if float(b.auto) >= 0.0:
					b.auto = float(b.auto) - dt
					if float(b.auto) < 0.0:
						_launch(b, rng.randf_range(0.35, 0.7))
			"ramp":
				b.t = float(b.t) + dt
				var u := clampf(float(b.t) / RAMP_SECS, 0.0, 1.0)
				b.p = _ramp_at(u)
				if u >= 1.0:
					b.s = "play"
					b.p = RAMP_OUT
					b.v = Vector2(0, 70)
			"scoop":
				b.t = float(b.t) + dt
				b.p = SCOOP
				b.v = Vector2.ZERO
				if float(b.t) >= 0.9:
					b.s = "play"
					b.p = SCOOP + Vector2(-7, 8)
					b.v = Vector2(rng.randf_range(-190, -120), rng.randf_range(140, 200))
					sfx("launch", 1.3, -4.0)
	# Pull the plunger back while the button is held; let go to launch.
	if any_plunger:
		if inp.a:
			plunge = minf(plunge + dt / 0.8, 1.0)
		elif plunge > 0.0:
			for b in balls:
				if String(b.s) == "plunger" and float(b.auto) < 0.0:
					_launch(b, plunge)
					break
			plunge = 0.0
	else:
		plunge = 0.0


func _launch(b: Dictionary, power: float) -> void:
	b.s = "play"
	b.p = PLUNGER_AT
	b.v = Vector2(0, -(570.0 + 280.0 * clampf(power, 0.0, 1.0)))
	b.auto = -1.0
	if save_armed:
		save_t = ball_save_secs
		save_armed = false
	sfx("launch")


func _ramp_at(u: float) -> Vector2:
	var d := u * _ramp_len[_ramp_len.size() - 1]
	for k in range(1, _ramp_path.size()):
		if d <= _ramp_len[k]:
			var seg := _ramp_len[k] - _ramp_len[k - 1]
			return _ramp_path[k - 1].lerp(_ramp_path[k], (d - _ramp_len[k - 1]) / maxf(seg, 0.001))
	return _ramp_path[_ramp_path.size() - 1]


# ---------------------------------------------------------------- physics
func _physics(dt: float) -> void:
	var fast := 0.0
	var low := false
	for b in balls:
		if String(b.s) == "play":
			fast = maxf(fast, Vector2(b.v).length())
			if float(b.p.y) > 300.0:
				low = true
	var n := clampi(int(ceil(fast * dt / MAX_MOVE)), 2, 12)
	var moving := false
	for f in flips:
		var target: float = f.up if f.held else f.rest
		if absf(target - float(f.a)) > 0.0001:
			moving = true
	if moving and low:
		n = maxi(n, 7)
	var h := dt / float(n)
	for s in n:
		for f in flips:
			_move_flipper(f, h)
		for b in balls:
			if String(b.s) != "play":
				continue
			var prev: Vector2 = b.p
			var v: Vector2 = b.v
			v.y += G * h
			v *= 1.0 - DRAG * h
			b.v = v
			b.p = prev + v * h
			_collide(b, h)
			if float(b.p.y) > 296.0:
				_hit_flipper(b, flips[0])
				_hit_flipper(b, flips[1])
			_check_features(b, prev)
			var sp := Vector2(b.v).length()
			if sp > MAX_V:
				b.v = Vector2(b.v) * (MAX_V / sp)
		if balls.size() > 1:
			_ball_ball()
	_after_physics(dt)


func _move_flipper(f: Dictionary, h: float) -> void:
	var target: float = f.up if f.held else f.rest
	var a: float = f.a
	var da := target - a
	var spd := W_UP if f.held else W_DOWN
	var stp := spd * h
	if absf(da) <= stp:
		f.w = da / h
		f.a = target
	else:
		f.w = signf(da) * spd
		f.a = a + signf(da) * stp


func _collide(b: Dictionary, _h: float) -> void:
	var p: Vector2 = b.p
	var gx := int(p.x / CELL)
	var gy := int(p.y / CELL)
	if gx < 0 or gy < 0 or gx >= _gw or gy >= _gh:
		return
	var cell: PackedInt32Array = _cells[gy * _gw + gx]
	for idx in cell:
		if idx >= 0:
			_hit_seg(b, idx)
		else:
			_hit_circle(b, -idx - 1)


func _hit_seg(b: Dictionary, i: int) -> void:
	var kind := _sk[i]
	if kind == K.DROP and not drops[_sid[i]]:
		return
	var p: Vector2 = b.p
	var a := _sa[i]
	var ab := _sb[i] - a
	var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := p - (a + ab * u)
	var rr := BALL_R + _sr[i]
	var d2 := d.length_squared()
	if d2 >= rr * rr:
		return
	var v: Vector2 = b.v
	var dist := sqrt(d2)
	var nrm := d / dist if dist > 0.0001 else Vector2(-ab.y, ab.x).normalized()
	if kind == K.GATE:
		# Only blocks a ball coming from the playfield side, moving into the lane.
		if nrm.dot(_sn[i]) <= 0.0 or v.dot(_sn[i]) >= 0.0:
			return
	b.p = p + nrm * (rr - dist)
	var vn := v.dot(nrm)
	if vn >= 0.0:
		return
	v -= (1.0 + _se[i]) * vn * nrm
	match kind:
		K.SLING:
			var side := _sid[i]
			if _scool[side] <= 0.0 and -vn > 40.0:
				_scool[side] = 0.12
				_sflash[side] = 0.15
				v += nrm * 240.0
				hits.sling += 1
				_pts(50, Vector2(b.p) + nrm * 6.0, PINK, "bumpers")
				sfx("bounce", 1.4, -3.0)
		K.DROP:
			var id := _sid[i]
			drops[id] = false
			hits.drop += 1
			_pts(250, Vector2(DROP_X - 8.0, DROP_Y0 + 14.0 * id + 5.0), GOLD, "targets")
			sfx("target", 1.1)
			if not drops.has(true):
				_pts(2000, Vector2(180, 200), GOLD, "targets")
				drop_reset = 1.6
				if not lock_lit:
					lock_lit = true
					_say("LOCK IS LIT", PINK)
				sfx("bonus")
		K.UFO:
			var id2 := _sid[i]
			hits.ufo += 1
			if not ufo[id2]:
				ufo[id2] = true
				_pts(300, Vector2(UFO_AT[id2]) + Vector2(0, 10), GREEN, "targets")
				sfx("target", 1.3)
				if not ufo.has(false):
					ufo = [false, false, false]
					bumper_value = mini(bumper_value + 50, 500)
					kick = [true, true]
					shield_t = shield_secs
					_pts(1500, Vector2(113, 90), GREEN, "targets")
					_say("U-F-O! SHIELD UP", GREEN)
					sfx("bonus")
			else:
				_pts(100, Vector2(UFO_AT[id2]) + Vector2(0, 10), GREEN, "targets")
				sfx("target", 1.0, -4.0)
		_:
			if -vn > 120.0:
				sfx("bounce2", 0.9 + minf(-vn / 900.0, 0.5), -10.0)
	b.v = v


func _hit_circle(b: Dictionary, i: int) -> void:
	var kind := _ck[i]
	if kind == K.CENTER and shield_t <= 0.0:
		return
	var p: Vector2 = b.p
	var d := p - _ca[i]
	var rr := BALL_R + _cr[i]
	var d2 := d.length_squared()
	if d2 >= rr * rr:
		return
	var dist := sqrt(d2)
	var nrm := d / dist if dist > 0.0001 else Vector2.UP
	b.p = _ca[i] + nrm * rr
	var v: Vector2 = b.v
	var vn := v.dot(nrm)
	if vn < 0.0:
		v -= (1.0 + _ce[i]) * vn * nrm
	if kind == K.BUMPER:
		var id := _cid[i]
		if _bcool[id] <= 0.0:
			_bcool[id] = 0.08
			_bflash[id] = 0.18
			v += nrm * 230.0
			if v.dot(nrm) < 300.0:
				v += nrm * (300.0 - v.dot(nrm))
			hits.bumper += 1
			_pts(bumper_value, _ca[i] + Vector2(0, -14), CYAN, "bumpers")
			sfx("bumper", 0.9 + 0.1 * float(id))
	b.v = v


func _hit_flipper(b: Dictionary, f: Dictionary) -> void:
	var piv: Vector2 = f.p
	var a: float = f.a
	var dir := Vector2(cos(a), sin(a))
	var p: Vector2 = b.p
	var along := clampf((p - piv).dot(dir), 0.0, FLIP_L)
	var q := piv + dir * along
	var d := p - q
	var rr := BALL_R + lerpf(FLIP_R0, FLIP_R1, along / FLIP_L)
	var d2 := d.length_squared()
	if d2 >= rr * rr:
		return
	var dist := sqrt(d2)
	var nrm := d / dist if dist > 0.0001 else Vector2(dir.y, -dir.x)
	b.p = q + nrm * rr
	var r := q - piv
	var vf := float(f.w) * Vector2(-r.y, r.x)
	var vrel: Vector2 = Vector2(b.v) - vf
	var vn := vrel.dot(nrm)
	if vn < 0.0:
		vrel -= (1.0 + E_FLIP) * vn * nrm
		b.v = vrel + vf


func _ball_ball() -> void:
	for i in balls.size():
		var bi: Dictionary = balls[i]
		if String(bi.s) != "play":
			continue
		for j in range(i + 1, balls.size()):
			var bj: Dictionary = balls[j]
			if String(bj.s) != "play":
				continue
			var d: Vector2 = Vector2(bj.p) - Vector2(bi.p)
			var l := d.length()
			if l >= BALL_R * 2.0 or l < 0.0001:
				continue
			var nrm := d / l
			var push := (BALL_R * 2.0 - l) * 0.5
			bi.p = Vector2(bi.p) - nrm * push
			bj.p = Vector2(bj.p) + nrm * push
			var rel := (Vector2(bj.v) - Vector2(bi.v)).dot(nrm)
			if rel < 0.0:
				var imp := nrm * rel * 0.95
				bi.v = Vector2(bi.v) + imp
				bj.v = Vector2(bj.v) - imp


## Things a ball sets off by passing: the spinner, the ramp, the scoop,
## kickbacks, and the plunger lane catching a weak launch.
func _check_features(b: Dictionary, prev: Vector2) -> void:
	var p: Vector2 = b.p
	var v: Vector2 = b.v
	# Comet spinner.
	if p.x < 28.0 and (prev.y - SPIN_Y) * (p.y - SPIN_Y) <= 0.0 and prev.y != p.y:
		var spins := clampi(int(absf(v.y) / 40.0), 1, 16)
		_spin_left += spins
		_spin_w = absf(v.y) * 0.06
		hits.spinner += 1
	# Warp ramp.
	if RAMP_MOUTH.has_point(p) and v.y < -RAMP_SPEED:
		b.s = "ramp"
		b.t = 0.0
		_ramp_hit()
		return
	# Mothership scoop.
	if p.distance_to(SCOOP) < 6.0:
		_scoop_hit(b)
		return
	# Tractor-beam kickbacks in the outlanes.
	if p.y > 336.0 and (p.x < 20.0 or (p.x > 206.0 and p.x < LANE_X)):
		var side := 0 if p.x < 113.0 else 1
		if kick[side]:
			kick[side] = false
			drains.kickback += 1
			# Straight up the middle of the outlane (it's narrow), out through the guide.
			b.p = Vector2(13.0 if side == 0 else 213.0, 334.0)
			b.v = Vector2(0.0, -rng.randf_range(600, 680))
			_say("TRACTOR BEAM!", CYAN, 1.2)
			sfx("launch", 0.8)


func _ramp_hit() -> void:
	ramps += 1
	hits.ramp += 1
	sfx("ramp")
	if mult > 1:
		_pts(2500, Vector2(60, 110), PINK, "ramps")              # doubled: 5,000
		_say("JACKPOT!", PINK, 1.8)
		flash(PINK, 0.25)
	else:
		_pts(1000 + mini(ramps - 1, 4) * 250, Vector2(60, 110), CYAN, "ramps")
		_say("WARP %d" % ramps, CYAN, 1.0)
	if ramps in extra_ball_ramps:
		_extra_ball()


func _scoop_hit(b: Dictionary) -> void:
	hits.scoop += 1
	_pts(500, SCOOP + Vector2(0, 14), PINK, "targets")
	b.p = SCOOP
	b.v = Vector2.ZERO
	b.t = 0.0
	if lock_lit:
		lock_lit = false
		locks += 1
		b.s = "lock"
		sfx("powerup")
		if locks >= 2:
			_start_multiball()
		else:
			_say("BALL LOCKED", PINK)
			_serve(0.9)
	else:
		b.s = "scoop"
		sfx("target", 0.7)


func _start_multiball() -> void:
	locks = 0
	mult = 2
	var k := 0
	for b in balls:
		if String(b.s) == "lock":
			b.s = "scoop"
			b.t = 0.4 - 0.7 * float(k)
			k += 1
	_serve(1.2)
	save_t = maxf(save_t, 15.0)
	_say("MULTIBALL!", GOLD, 2.4)
	sfx("multiball")
	flash(GOLD, 0.3)


func _after_physics(dt: float) -> void:
	for b in balls.duplicate():
		if String(b.s) != "play":
			continue
		var p: Vector2 = b.p
		var v: Vector2 = b.v
		if is_nan(p.x) or is_nan(p.y) or p.x < -4.0 or p.x > VW + 4.0 or p.y < -4.0:
			# Lost track of it (should never happen): back to the plunger, no ball lost.
			b.s = "plunger"
			b.auto = 0.5
			continue
		# A weak launch rolls back down the lane.
		if p.x > LANE_X and p.y >= PLUNGER_AT.y - 1.0 and v.y >= 0.0:
			b.s = "plunger"
			b.auto = -1.0 if balls_active() <= 1 and mult == 1 else 0.4
			continue
		# A ball that stops moving (and isn't held on a flipper) gets a nudge.
		# (Holding a flipper pauses the count: that's a cradle, not a stuck ball.)
		if v.length() < 12.0:
			if not (flips[0].held or flips[1].held):
				b.still = float(b.still) + dt
			if float(b.still) > 2.0:
				b.still = 0.0
				b.v = Vector2(rng.randf_range(-140, 140), -260)
		else:
			b.still = 0.0
		if p.y > VH + 8.0:
			_drain(b)


func _drain(b: Dictionary) -> void:
	balls.erase(b)
	var dx := float(b.p.x)
	drains["left_out" if dx < 20.0 else ("right_out" if dx > 206.0 and dx < LANE_X else ("lane" if dx >= LANE_X else "center"))] += 1
	if save_t > 0.0:
		drains.saved += 1
		_serve(0.8)
		_say("SAVED! SHOOT AGAIN", GREEN, 1.6)
		sfx("powerup", 1.2)
		return
	sfx("drain")
	if balls_active() > 0:
		if mult > 1 and balls_active() <= 1:
			mult = 1
			_say("MULTIBALL OVER", VIOLET)
		return
	mult = 1
	lives -= 1
	shake(2.0, 0.3)
	if lives <= 0:
		game_over()
	else:
		_next_ball()


func _tick_spinner(dt: float) -> void:
	_spin_a += _spin_w * dt * TAU
	_spin_w = maxf(_spin_w - dt * 18.0, 0.0)
	if _spin_left > 0:
		_spin_tick -= dt
		if _spin_tick <= 0.0:
			_spin_tick = 0.045
			_spin_left -= 1
			_pts(30, Vector2(17, 140 - (_spin_left % 3) * 6), VIOLET, "spinners")
			sfx("spinner", 1.0 + 0.04 * float(_spin_left % 5), -6.0)


func _tick_fw(dt: float) -> void:
	for k in range(_fw.size() - 1, -1, -1):
		var s: Dictionary = _fw[k]
		if float(s.d) > 0.0:
			s.d = float(s.d) - dt
			continue
		s.t = float(s.t) - dt
		s.p = Vector2(s.p) + Vector2(s.v) * dt
		s.v = Vector2(s.v) * (1.0 - 0.8 * dt) + Vector2(0, 40.0 * dt)
		if float(s.t) <= 0.0:
			_fw.remove_at(k)


# ---------------------------------------------------------------- the bot
## An imperfect player: it flips when a ball comes near a flipper, a little
## late or early by chance, sometimes much too late, and now and then not at
## all. It never aims or cradles. It launches with a random pull.
func bot(inp: ArcadeInput) -> void:
	for b in balls:
		if String(b.s) == "plunger" and float(b.auto) < 0.0:
			if _bp_wait < 0.0:
				_bp_wait = _brng.randf_range(0.2, 0.9)
				_bp_hold = _brng.randf_range(0.05, 0.8)
			if _bp_wait > 0.0:
				_bp_wait = maxf(_bp_wait - STEP, 0.0)
			elif _bp_hold > 0.0:
				_bp_hold -= STEP
				inp.a = true
			else:
				_bp_wait = -1.0
			break
	for side in 2:
		var st: Dictionary = _bst[side]
		match int(st.m):
			0:
				if _ball_near_flipper(side):
					var r := _brng.randf()
					if r < bot_miss:
						st.m = 3
						st.t = 0.7
					elif r < bot_miss + bot_late:
						st.m = 1
						st.t = _brng.randf_range(0.1, 0.25)
					else:
						st.m = 1
						st.t = _brng.randf_range(0.0, bot_jitter)
			1:
				st.t = float(st.t) - STEP
				if float(st.t) <= 0.0:
					st.m = 2
					st.t = _brng.randf_range(0.12, 0.3)
			2:
				st.t = float(st.t) - STEP
				if float(st.t) <= 0.0:
					st.m = 3
					st.t = 0.12
			3:
				st.t = float(st.t) - STEP
				if float(st.t) <= 0.0:
					st.m = 0
	inp.left = int(_bst[0].m) == 2
	inp.right = int(_bst[1].m) == 2


func _ball_near_flipper(side: int) -> bool:
	var f: Dictionary = flips[side]
	var piv: Vector2 = f.p
	var tip := piv + Vector2(cos(float(f.rest)), sin(float(f.rest))) * FLIP_L
	var x0 := minf(piv.x, tip.x) - 6.0
	var x1 := maxf(piv.x, tip.x) + 6.0
	for b in balls:
		if String(b.s) != "play":
			continue
		var p: Vector2 = b.p
		if p.x < x0 or p.x > x1:
			continue
		var k := (p.x - piv.x) / (tip.x - piv.x)
		var line_y := lerpf(piv.y, tip.y, clampf(k, 0.0, 1.0))
		var above := line_y - p.y
		if above > -2.0 and above < 30.0 and Vector2(b.v).y > -80.0:
			return true
	return false


# ---------------------------------------------------------------- drawing (moving parts)
func draw_game() -> void:
	if _art:
		var off := Vector2.ZERO
		if _shake > 0.0 and not reduced:
			off = Vector2(sin(t * 91.0), cos(t * 73.0)) * _shake_amt * (_shake / 0.3)
		_art.position = off
	_draw_lamps()
	# Bumpers: little ringed planets.
	var pc := [Color(1.0, 0.55, 0.3), Color(0.35, 0.8, 1.0), Color(0.85, 0.45, 1.0)]
	for i in 3:
		var at: Vector2 = BUMPERS[i]
		var lit: bool = _bflash[i] > 0.0
		var c: Color = pc[i]
		draw_circle(at, BUMPER_R + 3.0, Color(c, 0.18 if not lit else 0.45))
		_ring(at, c, false)
		draw_circle(at, BUMPER_R - 1.5, c.darkened(0.35) if not lit else Color.WHITE)
		draw_circle(at + Vector2(-2.5, -2.5), BUMPER_R * 0.45, Color(c.lightened(0.4), 0.55))
		draw_line(at + Vector2(-BUMPER_R + 3, 2), at + Vector2(BUMPER_R - 3, 1), Color(c.darkened(0.6), 0.5), 1.2)
		_ring(at, c, true)
	# Slingshot flash.
	for side in 2:
		if _sflash[side] > 0.0:
			var A := Vector2(34, 276)
			var C := Vector2(58, 320)
			if side == 1:
				A.x = 226.0 - A.x
				C.x = 226.0 - C.x
			glow_line(A, C, Color.WHITE, 2.0)
	# UFO targets.
	for i in 3:
		var u: Vector2 = UFO_AT[i]
		var on: bool = ufo[i]
		draw_rect(Rect2(u + Vector2(-7, -3), Vector2(14, 6)), GREEN if on else Color(0.2, 0.45, 0.25))
		draw_rect(Rect2(u + Vector2(-7, -3), Vector2(14, 6)), Color(1, 1, 1, 0.7), false, 0.6)
		text(["U", "F", "O"][i], u + Vector2(0, 0.3), 6, Color(0.05, 0.1, 0.05) if on else Color(0.75, 1, 0.75), 0.5, false)
	# STAR drop targets.
	for i in 4:
		var y := DROP_Y0 + 14.0 * i
		if drops[i]:
			draw_rect(Rect2(DROP_X - 2.5, y - 0.5, 5, 12), GOLD)
			draw_rect(Rect2(DROP_X - 2.5, y - 0.5, 5, 3), GOLD.lightened(0.5))
			text(["S", "T", "A", "R"][i], Vector2(DROP_X, y + 6.5), 5, Color(0.3, 0.15, 0.0), 0.5, false)
		else:
			draw_rect(Rect2(DROP_X - 2.5, y + 4.0, 5, 3), Color(0.25, 0.2, 0.1))
	# Spinner: a flat plate turning on its axle.
	var sw := 9.0 * absf(cos(_spin_a))
	draw_rect(Rect2(17.0 - 10.0, SPIN_Y - 1.0, 20.0, 2.0), Color(0.3, 0.3, 0.4))
	draw_rect(Rect2(17.0 - 9.5, SPIN_Y - sw * 0.5, 19.0, maxf(sw, 1.0)), Color(0.75, 0.8, 0.95, 0.9))
	# Shield post.
	if shield_t > 0.0:
		var blink := shield_t > 4.0 or int(shield_t * 6.0) % 2 == 0
		if blink:
			glow_circle(CENTER_POST, 2.8, CYAN)
	# The ramp's ball, raised above the table.
	for b in balls:
		if String(b.s) == "ramp":
			_ball(Vector2(b.p), 1.2)
	# The Mothership over its scoop.
	_mothership()
	# Flippers.
	for f in flips:
		_flipper(f)
	# Plunger.
	var spring_top := PLUNGER_AT.y + BALL_R + 1.0 + plunge * 9.0
	draw_rect(Rect2(LANE_X + 3.0, spring_top, 10.0, 4.0), Color(0.85, 0.85, 0.9))
	for k in 5:
		var y := spring_top + 4.0 + k * (VH - spring_top - 4.0) / 5.0
		draw_line(Vector2(LANE_X + 3.5, y), Vector2(LANE_X + 12.5, y + 2.0), Color(0.6, 0.62, 0.7), 1.0)
	# Balls on the table.
	for b in balls:
		var s := String(b.s)
		if s == "play" or s == "plunger" or s == "scoop":
			_ball(Vector2(b.p), 1.0)
	_draw_hud()
	if msg_t > 0.0 and celebrate <= 0.0:
		var a := clampf(msg_t * 3.0, 0.0, 1.0)
		draw_rect(Rect2(20, 222, 186, 26), Color(0, 0, 0, 0.45 * a))
		text(msg, Vector2(113, 235), 15, Color(msg_c, a), 0.5)
	_draw_win()


func _ring(at: Vector2, c: Color, front: bool) -> void:
	var pts := PackedVector2Array()
	for k in 13:
		var a := (PI if not front else 0.0) + PI * float(k) / 12.0
		pts.append(at + Vector2(cos(a) * BUMPER_R * 1.55, sin(a) * BUMPER_R * 0.42).rotated(-0.25))
	draw_polyline(pts, Color(c.lightened(0.35), 0.9), 1.6)


func _ball(p: Vector2, k: float) -> void:
	var r := BALL_R * k
	draw_circle(p + Vector2(1.2, 1.6), r, Color(0, 0, 0, 0.35))
	draw_circle(p, r, Color(0.72, 0.74, 0.8))
	draw_circle(p + Vector2(0.6, 0.8), r * 0.75, Color(0.55, 0.57, 0.65))
	draw_circle(p + Vector2(-1.3, -1.4), r * 0.38, Color(1, 1, 1, 0.95))
	draw_arc(p, r, 0.0, TAU, 14, Color(0.3, 0.95, 1.0, 0.35), 0.8)


func _flipper(f: Dictionary) -> void:
	var piv: Vector2 = f.p
	var a: float = f.a
	var dir := Vector2(cos(a), sin(a))
	var nrm := Vector2(-dir.y, dir.x)
	var tip := piv + dir * FLIP_L
	var poly := PackedVector2Array([piv + nrm * FLIP_R0, tip + nrm * FLIP_R1, tip - nrm * FLIP_R1, piv - nrm * FLIP_R0])
	draw_colored_polygon(poly, Color(0.95, 0.3, 0.75))
	draw_circle(piv, FLIP_R0, Color(0.95, 0.3, 0.75))
	draw_circle(tip, FLIP_R1, Color(0.95, 0.3, 0.75))
	draw_line(piv + nrm * FLIP_R0, tip + nrm * FLIP_R1, Color(1, 0.85, 0.95), 1.0)
	draw_line(piv - nrm * FLIP_R0, tip - nrm * FLIP_R1, Color(1, 0.85, 0.95), 1.0)
	draw_circle(piv, 1.6, Color(1, 1, 1, 0.9))


func _mothership() -> void:
	var at := SCOOP + Vector2(0, -12)
	var lit := lock_lit
	draw_circle(SCOOP, 6.0, Color(0, 0, 0, 0.85))
	draw_arc(SCOOP, 6.0, 0.0, TAU, 16, PINK if lit else Color(0.5, 0.3, 0.5), 1.0)
	var hull := PackedVector2Array()
	for k in 13:
		var a := PI * float(k) / 12.0
		hull.append(at + Vector2(-cos(a) * 16.0, sin(a) * 3.5))
	for k in 13:
		var a := PI * float(k) / 12.0
		hull.append(at + Vector2(cos(a) * 16.0, -sin(a) * 2.5))
	draw_colored_polygon(hull, Color(0.55, 0.58, 0.7))
	draw_circle(at + Vector2(0, -2.5), 5.5, Color(0.45, 0.9, 1.0, 0.85))
	for k in 7:
		var x := -12.0 + 4.0 * k
		var on := lit and (int(t * 8.0) + k) % 3 == 0
		draw_circle(at + Vector2(x, 0.6), 0.9, PINK if on else (GOLD if lit else Color(0.4, 0.4, 0.5)))
	if lit:
		text("LOCK", at + Vector2(0, -10), 6, Color(PINK, 0.6 + 0.4 * sin(t * 6.0)), 0.5)
	if locks > 0:
		for k in locks:
			draw_circle(at + Vector2(-20 + 5 * k, 6), 1.8, PINK)


func _draw_lamps() -> void:
	# Kickback lamps in the outlanes, the shoot-again lamp, lock arrows.
	for side in 2:
		var x := 13.0 if side == 0 else 213.0
		var c := CYAN if kick[side] else Color(0.15, 0.25, 0.3)
		draw_circle(Vector2(x, 352), 3.0, c)
		if kick[side]:
			draw_circle(Vector2(x, 352), 5.0, Color(CYAN, 0.25 + 0.15 * sin(t * 5.0)))
	var save_on := save_t > 0.0 and (save_t > 3.0 or int(save_t * 6.0) % 2 == 0)
	draw_circle(Vector2(113, 392), 4.0, GREEN if save_on else Color(0.12, 0.25, 0.12))
	if save_on:
		draw_circle(Vector2(113, 392), 6.5, Color(GREEN, 0.25))
	# Arrows showing what's lit.
	if lock_lit:
		_arrow(Vector2(176, 112), -0.6, PINK)
	if mult > 1:
		_arrow(Vector2(53, 206), -PI * 0.5, PINK)
	elif ramps + 1 in extra_ball_ramps:
		_arrow(Vector2(53, 206), -PI * 0.5, GREEN)
	else:
		_arrow(Vector2(53, 206), -PI * 0.5, Color(CYAN, 0.5))


func _arrow(at: Vector2, ang: float, c: Color) -> void:
	var on := int(t * 4.0) % 2 == 0
	var pts := PackedVector2Array([Vector2(6, 0), Vector2(-4, -5), Vector2(-4, 5)])
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + p.rotated(ang))
	draw_colored_polygon(out, c if on else Color(c, 0.35))


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(4, 8), 10, CYAN)
	text("BALL %d" % ball_no, Vector2(236, 8), 8, VIOLET, 1.0)
	# Progress to the 20,000 win.
	var x0 := 70.0
	var w := 100.0
	var k := clampf(float(score) / float(WIN_SCORE), 0.0, 1.0)
	draw_rect(Rect2(x0, 4, w, 4), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(x0, 4, w * k, 4), GOLD if won else CYAN)
	text("WON!" if won else "20,000 WINS", Vector2(x0 + w * 0.5, 14), 6, GOLD if won else Color(1, 1, 1, 0.6), 0.5, false)
	if keep_going > 0.0:
		text("KEEP GOING FOR A HIGH SCORE!", Vector2(113, 212), 9, Color(GOLD, clampf(keep_going, 0.0, 1.0)), 0.5)


func _draw_win() -> void:
	for s in _fw:
		if float(s.d) > 0.0:
			continue
		var c: Color = s.c
		var fade := clampf(float(s.t), 0.0, 1.0)
		var sp := Vector2(s.p)
		draw_line(sp, sp - Vector2(s.v) * 0.06, Color(c, 0.5 * fade), 1.2)
		draw_circle(sp, 3.2, Color(c, 0.25 * fade))
		draw_circle(sp, 1.6, Color(c.lightened(0.4), fade))
	if celebrate <= 0.0:
		return
	var a := clampf(celebrate * 1.5, 0.0, 1.0)
	var mid := Vector2(113, 212)
	# Gold rays behind the banner (still when Reduce motion is on).
	var spin := 0.0 if reduced else t * 0.6
	for k in 16:
		var ang := spin + TAU * float(k) / 16.0
		var tip1 := mid + Vector2(cos(ang - 0.08), sin(ang - 0.08)) * 106.0
		var tip2 := mid + Vector2(cos(ang + 0.08), sin(ang + 0.08)) * 106.0
		draw_colored_polygon(PackedVector2Array([mid, tip1, tip2]), Color(GOLD, 0.10 * a))
	var pulse := 1.0 + (0.0 if reduced else 0.07 * sin(t * 9.0))
	var box := Rect2(8, 164, 210, 98)
	draw_rect(box, Color(0.02, 0.0, 0.08, 0.78 * a))
	draw_rect(box.grow(2.0), Color(GOLD, 0.35 * a), false, 3.0)
	draw_rect(box, Color(GOLD, a), false, 1.5)
	text("YOU WIN!", Vector2(113, 190), int(30 * pulse), Color(GOLD, a), 0.5)
	text("GALAXY CONQUERED", Vector2(113, 218), 12, Color(CYAN, a), 0.5)
	text("20,000 POINTS IN ONE GAME", Vector2(113, 236), 9, Color(1, 1, 1, a), 0.5)
	text("now keep going for a high score", Vector2(113, 251), 7, Color(PINK, a), 0.5)


# ---------------------------------------------------------------- drawing (the table, drawn once)
func draw_table(ci: CanvasItem) -> void:
	# Deep space, a nebula and a spiral galaxy under the glass.
	for k in 10:
		var y := VH * float(k) / 10.0
		ci.draw_rect(Rect2(0, y, VW, VH / 10.0 + 1.0), Color(0.03 + 0.008 * k, 0.02 + 0.004 * k, 0.09 + 0.012 * k))
	ci.draw_circle(Vector2(60, 230), 70.0, Color(0.6, 0.2, 0.7, 0.07))
	ci.draw_circle(Vector2(170, 150), 80.0, Color(0.1, 0.5, 0.8, 0.07))
	ci.draw_circle(Vector2(113, 250), 46.0, Color(0.9, 0.6, 1.0, 0.06))
	var r := RandomNumberGenerator.new()
	r.seed = 44
	for k in 140:
		ci.draw_rect(Rect2(Vector2(r.randf() * VW, r.randf() * VH), Vector2.ONE * (0.5 + r.randf())), Color(0.8, 0.85, 1.0, 0.25 + 0.4 * r.randf()))
	var gc := Vector2(113, 250)
	for arm in 2:
		for k in 120:
			var a := float(k) * 0.075 + PI * arm
			var rad := 3.0 + float(k) * 0.33
			var p := gc + Vector2(cos(a) * rad, sin(a) * rad * 0.55)
			ci.draw_circle(p, 1.6 - float(k) / 110.0, Color(0.85, 0.7, 1.0, 0.5 - float(k) / 260.0))
	ci.draw_circle(gc, 5.0, Color(1.0, 0.9, 0.7, 0.55))
	# Title under the flippers.
	_ci_text(ci, "GALAXY FLIP", Vector2(113, 300), 13, Color(1.0, 0.85, 0.4, 0.35))
	_ci_text(ci, "SPIN", Vector2(17, 176), 6, Color(VIOLET, 0.7))
	_ci_text(ci, "WARP", Vector2(53, 216), 6, Color(CYAN, 0.7))
	_ci_text(ci, "STAR", Vector2(200, 214), 6, Color(GOLD, 0.7))
	_ci_text(ci, "SHOOT AGAIN", Vector2(113, 384), 5, Color(GREEN, 0.5))
	# Plunger lane.
	ci.draw_rect(Rect2(LANE_X, 112, 16, VH - 112), Color(0.02, 0.02, 0.05, 0.6))
	# The Warp ramp: a clear tube with two rails.
	ci.draw_polyline(_ramp_path, Color(0.3, 0.9, 1.0, 0.10), 11.0)
	var left_rail := PackedVector2Array()
	var right_rail := PackedVector2Array()
	for k in _ramp_path.size():
		var a := _ramp_path[maxi(k - 1, 0)]
		var b := _ramp_path[mini(k + 1, _ramp_path.size() - 1)]
		var n := (b - a).normalized().orthogonal()
		left_rail.append(_ramp_path[k] + n * 5.5)
		right_rail.append(_ramp_path[k] - n * 5.5)
	ci.draw_polyline(left_rail, Color(0.5, 0.95, 1.0, 0.45), 1.0)
	ci.draw_polyline(right_rail, Color(0.5, 0.95, 1.0, 0.45), 1.0)
	# Walls: neon tubes.
	for i in _sa.size():
		var kind := _sk[i]
		if kind == K.DROP or kind == K.UFO:
			continue
		var c := Color(0.4, 0.6, 1.0)
		if kind == K.SLING:
			continue
		if kind == K.GATE:
			c = Color(0.9, 0.9, 1.0, 0.6)
		ci.draw_line(_sa[i], _sb[i], Color(c, 0.2), 4.5)
		ci.draw_line(_sa[i], _sb[i], c, 1.6)
	# Slingshots: saucer-shaped kickers with white rubber faces.
	for side in 2:
		var pts := PackedVector2Array([Vector2(34, 276), Vector2(34, 306), Vector2(58, 320)])
		if side == 1:
			for k in 3:
				pts[k] = Vector2(226.0 - pts[k].x, pts[k].y)
		ci.draw_colored_polygon(pts, Color(0.45, 0.2, 0.7))
		ci.draw_line(pts[2], pts[0], Color(0.95, 0.95, 1.0), 2.0)
		var mid := (pts[0] + pts[1] + pts[2]) / 3.0
		ci.draw_circle(mid, 3.0, Color(1.0, 0.85, 0.3, 0.7))
	# Posts.
	for i in _ca.size():
		if _ck[i] == K.POST:
			ci.draw_circle(_ca[i], _cr[i], Color(0.85, 0.85, 0.95))
	# Lamp sockets (lit ones are drawn over these).
	ci.draw_circle(CENTER_POST, 2.8, Color(0.15, 0.2, 0.3))


func _ci_text(ci: CanvasItem, s: String, at: Vector2, size: int, c: Color) -> void:
	var f := font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(f, Vector2(at.x - w * 0.5, at.y + size * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## The table art lives in its own canvas item, drawn once (cheap on phones).
class TableArt extends Node2D:
	var g: Node2D = null

	func _draw() -> void:
		if g:
			g.call("draw_table", self)

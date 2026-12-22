extends ArcadeGame
## Moth Riders (flap jouster style). Flap a Moon Moth round a cavern of
## floating ledges. Bump a Dusk Beetle rider from above to unseat it, then grab
## the cocoon it drops before it hatches into a tougher rider. The moth, the
## beetles, the cavern and its spark geysers are this game's own.

const VW := 320.0
const VH := 240.0
const CEIL := 24.0
const FLOOR_Y := 214.0
const G := 300.0
const FLAP_IMP := 115.0
const MAX_UP := 140.0
const MAX_FALL := 165.0
const MAX_VX := 100.0
const AIR_ACC := 170.0
const GROUND_ACC := 300.0
const FRICTION := 280.0
const HALF_W := 6.0
const BODY_H := 16.0
const LANCE := 12.0               # the lance rides this far above the feet
const TIE := 4.0                  # lances closer than this just bounce apart
const FOE_FLAP := 100.0           # riders flap weaker and climb slower than you
const FOE_UP := 115.0
const REACH := Vector2(13, 14)    # how close two riders must be to clash
const HOLD_REPEAT := 0.2          # a held flap repeats this often
const BEAM_SECS := 0.9            # a rider beaming in can't clash yet
const LARVA_SECS := 2.6           # a hatched larva waits this long for its mount
const EXTRA_AT := 30000
const CLEAN_PTS := 2000
const POD_PTS := [250, 500, 750, 1000]
const AIR_CATCH := 500
const FRESH_SECS := 0.45          # a cocoon just dropped can't be caught yet
const K := 1.35                   # drawing size of the riders
## The floor, then the ledges. Two of them run across the wrap seam (they
## end past x 320 and carry on from the left edge).
const LEDGES := [Rect2(0, 214, 320, 26), Rect2(118, 160, 84, 6), Rect2(270, 148, 100, 6),
	Rect2(28, 104, 72, 6), Rect2(222, 100, 72, 6), Rect2(124, 62, 72, 6), Rect2(286, 50, 68, 6)]
const PADS := [Vector2(160, 214), Vector2(64, 104), Vector2(258, 100), Vector2(160, 62)]
const VENTS := [80.0, 240.0]
const VENT_TOP := 138.0
const VENT_HALF := 9.0
const POD_SPOTS := [Vector2(25, 148), Vector2(295, 148), Vector2(140, 160), Vector2(180, 160), Vector2(64, 104), Vector2(258, 100)]
const TIERS := [
	{"name": "SKIMMER", "pts": 500, "speed": 55.0, "think": 0.7, "chase": 0.25, "over": 0.0, "flap": 0.32, "col": Color(0.45, 1.0, 0.5)},
	{"name": "RAIDER", "pts": 750, "speed": 80.0, "think": 0.45, "chase": 0.6, "over": 8.0, "flap": 0.24, "col": Color(1.0, 0.6, 0.2)},
	{"name": "DREAD", "pts": 1500, "speed": 96.0, "think": 0.3, "chase": 0.85, "over": 16.0, "flap": 0.19, "col": Color(0.85, 0.45, 1.0)},
]

var me: Dictionary = {}          # pos (feet), vel, ground, face, wing, beam
var foes: Array = []              # {tier, pos, vel, ground, face, state: beam/fly, t, think, tx, ty, flap_cd, wing, bump, hover}
var pods: Array = []              # {tier, pos, vel, rest, hatch, larva (-1 until hatched), fresh}
var strays: Array = []            # riderless mounts flying off {pos, vel, t, tier (-1: your moth)}
var vents: Array = []             # {x, t, phase: idle/warn/blow}
var queue: Array = []             # tiers still to beam in this wave
var spawn_t := 0.0
var state := "intro"              # intro / play / dead / clear
var state_t := 0.0
var streak := 0                   # cocoons in a row (resets when you lose a moth)
var lost_this_wave := false
var clean_bonus := false
var next_extra := EXTRA_AT
var unseated := 0
var pods_got := 0
var _hold_t := 0.0
var _up_prev := false
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)       # the cavern is drawn once by CavernArt behind


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "WAVE %d" % level]


func over_line() -> String:
	return "%d riders unseated  ·  %d cocoons  ·  wave %d" % [unseated, pods_got, level]


static func wrapd(d: float) -> float:
	return fposmod(d + VW * 0.5, VW) - VW * 0.5


static func gap(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(wrapd(a.x - b.x), a.y - b.y)


## The riders each wave sends: 0 Skimmer, 1 Raider, 2 Dread. Every fifth wave
## is a cocoon wave (cocoons on the ledges and a few riders).
static func wave_riders(w: int) -> Array:
	var out: Array = []
	if w % 5 == 0:
		for i in mini(1 + w / 10, 3):
			out.append(1)
		return out
	var n := mini(3 + (w - 1) / 2, 8)
	var dreads := clampi((w - 4) / 2, 0, n)
	var raiders := clampi(w - 1, 0, n - dreads)
	for i in n:
		out.append(2 if i < dreads else (1 if i < dreads + raiders else 0))
	return out


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 3
	next_extra = EXTRA_AT
	unseated = 0
	pods_got = 0
	streak = 0
	if art == null:
		art = CavernArt.new()
		art.show_behind_parent = true
		add_child(art)
	vents = []
	for x in VENTS:
		vents.append({"x": float(x), "t": 0.0, "phase": "idle"})
	_new_me(PADS[0], 0.0)
	_new_wave()


func _new_me(at: Vector2, beam: float) -> void:
	me = {"pos": at, "vel": Vector2.ZERO, "ground": true, "face": 1, "wing": 0.0, "beam": beam}
	_hold_t = 0.0


func _new_wave() -> void:
	foes.clear()
	pods.clear()
	strays.clear()
	queue = wave_riders(level)
	lost_this_wave = false
	clean_bonus = false
	spawn_t = 0.6
	if level % 5 == 0:
		for s in POD_SPOTS:
			var pd := _pod(0, s, Vector2.ZERO, true)
			pd.hatch = 9.0 + rng.randf() * 3.0
			pods.append(pd)
	for vt in vents:
		vt.phase = "idle"
		vt.t = _vent_wait()
	state = "intro"
	state_t = 1.8


func _pod(tier: int, at: Vector2, v: Vector2, rest: bool) -> Dictionary:
	return {"tier": tier, "pos": at, "vel": v, "rest": rest, "hatch": _hatch_secs(), "larva": -1.0, "fresh": 0.0 if rest else FRESH_SECS}


func _foe(tier: int, at: Vector2) -> Dictionary:
	return {"tier": tier, "pos": at, "vel": Vector2.ZERO, "ground": true, "face": 1 if rng.randf() < 0.5 else -1,
		"state": "beam", "t": 0.0, "think": 0.0, "tx": at.x, "ty": at.y - 40.0, "flap_cd": 0.0, "wing": 0.0,
		"bump": 0.0, "hover": rng.randf_range(60.0, 190.0)}


func _hatch_secs() -> float:
	return maxf(7.5 - 0.35 * float(level - 1), 4.0)


func _vent_wait() -> float:
	return rng.randf_range(maxf(9.0 - 0.3 * float(level), 4.5), maxf(14.0 - 0.4 * float(level), 7.0))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_strays(dt)
	match state:
		"intro":
			_move_me(dt, inp)
			_move_pods(dt)
			_contacts()
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			_move_me(dt, inp)
			_spawn(dt)
			_move_foes(dt)
			_move_pods(dt)
			_vents(dt)
			_contacts()
			_vent_hits()
			if state == "play" and foes.is_empty() and pods.is_empty() and queue.is_empty():
				state = "clear"
				state_t = 2.4
				sfx("win")
				if not lost_this_wave:
					clean_bonus = true
					add_score(CLEAN_PTS, Vector2(VW * 0.5, 132), GOLD)
					_check_extra()
		"dead":
			_move_foes(dt)
			_move_pods(dt)
			_vents(dt)
			_vent_hits()
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_new_me(_safe_pad(), 2.5)
				state = "play"
		"clear":
			_move_me(dt, inp)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_wave()


## Moves a rider (or anything with pos, vel and ground) one step: gravity,
## the wrap round the sides, the ceiling and the ledges (land on top, bump
## your head underneath, bounce off the ends).
func _body(r: Dictionary, dt: float) -> void:
	var p: Vector2 = r.pos
	var v: Vector2 = r.vel
	var prev := p
	if not bool(r.ground):
		v.y = minf(v.y + G * dt, MAX_FALL)
	p += v * dt
	p.x = fposmod(p.x, VW)
	if p.y - BODY_H < CEIL:
		p.y = CEIL + BODY_H
		v.y = maxf(v.y, 30.0)
	var on := false
	for L in LEDGES:
		var rr: Rect2 = L
		for off in [0.0, VW, -VW]:
			var lx: float = rr.position.x + float(off)
			var w := rr.size.x
			if p.x + HALF_W <= lx or p.x - HALF_W >= lx + w:
				continue
			var top := rr.position.y
			var bot := top + rr.size.y
			var feet_on := p.x >= lx - 3.0 and p.x <= lx + w + 3.0
			if feet_on and v.y >= 0.0 and prev.y <= top + 0.5 and p.y >= top:
				p.y = top
				v.y = 0.0
				on = true
			elif v.y < 0.0 and prev.y - BODY_H >= bot - 0.5 and p.y - BODY_H < bot:
				p.y = bot + BODY_H
				v.y = 25.0
			elif p.y > top + 0.5 and p.y - BODY_H < bot:
				p.x = fposmod(lx - HALF_W if p.x < lx + w * 0.5 else lx + w + HALF_W, VW)
				v.x = -v.x * 0.4
	r.ground = on
	r.pos = p
	r.vel = v


func _move_me(dt: float, inp: ArcadeInput) -> void:
	var v: Vector2 = me.vel
	var sx := clampf(inp.dir.x, -1.0, 1.0)
	if absf(sx) < 0.2:
		sx = 0.0
	var up := inp.dir.y < -0.55
	var flap := inp.a_just or inp.pointer_just or (up and not _up_prev)
	var hold := inp.a or inp.pointer_down or up
	_up_prev = up
	if flap:
		_hold_t = HOLD_REPEAT
	elif hold:
		_hold_t -= dt
		if _hold_t <= 0.0:
			flap = true
			_hold_t = HOLD_REPEAT
	if bool(me.ground):
		v.x = move_toward(v.x, sx * MAX_VX, (GROUND_ACC if sx != 0.0 else FRICTION) * dt)
	else:
		v.x = move_toward(v.x, sx * MAX_VX, (AIR_ACC if sx != 0.0 else 25.0) * dt)
	if flap:
		v.y = maxf(v.y - FLAP_IMP, -MAX_UP)
		me.ground = false
		me.wing = 1.0
		sfx("jump", 1.35, 0.25)
	if sx != 0.0:
		me.face = 1 if sx > 0.0 else -1
	elif absf(v.x) > 10.0:
		me.face = 1 if v.x > 0.0 else -1
	var b: float = me.beam
	if b > 0.0:
		b -= dt
		if (flap or sx != 0.0) and b < 2.1:
			b = 0.0
		me.beam = maxf(b, 0.0)
	me.wing = maxf(float(me.wing) - dt * 4.0, 0.0)
	me.vel = v
	_body(me, dt)


func _spawn(dt: float) -> void:
	if queue.is_empty():
		return
	spawn_t -= dt
	if spawn_t > 0.0:
		return
	var free: Array = []
	for p in PADS:
		var pad: Vector2 = p
		if gap(pad, me.pos).length() < 60.0:
			continue
		var busy := false
		for f in foes:
			if gap(f.pos, pad).length() < 18.0:
				busy = true
		if not busy:
			free.append(pad)
	if free.is_empty():
		spawn_t = 0.2
		return
	spawn_t = 0.8
	var tier: int = queue.pop_front()
	foes.append(_foe(tier, free[rng.randi() % free.size()]))
	sfx("warp", 1.2, 0.4)


func _speed_mult() -> float:
	return minf(1.0 + 0.03 * float(level - 1), 1.3)


func _move_foes(dt: float) -> void:
	var mult := _speed_mult()
	for f in foes:
		f.t = float(f.t) + dt
		f.bump = maxf(float(f.bump) - dt, 0.0)
		f.wing = maxf(float(f.wing) - dt * 4.0, 0.0)
		if String(f.state) == "beam":
			if float(f.t) >= BEAM_SECS:
				f.state = "fly"
			continue
		var tier: Dictionary = TIERS[int(f.tier)]
		f.think = float(f.think) - dt
		if float(f.think) <= 0.0:
			f.think = float(tier.think) * rng.randf_range(0.7, 1.3)
			_foe_think(f, tier)
		_steer(f, tier, mult, dt, false)


## One step of a rider flying after its aim (tx, ty). The bot runs this too,
## on copies, to see where riders will be (then without the random timing).
func _steer(f: Dictionary, tier: Dictionary, mult: float, dt: float, guess: bool) -> void:
	var p: Vector2 = f.pos
	# Keep clear of a geyser that's about to blow.
	for vt in vents:
		if String(vt.phase) != "idle" and absf(wrapd(p.x - float(vt.x))) < 28.0 and p.y > VENT_TOP - 10.0:
			f.ty = VENT_TOP - 26.0
			f.tx = fposmod(float(vt.x) + (60.0 if wrapd(p.x - float(vt.x)) >= 0.0 else -60.0), VW)
	# Under a ledge but aiming above it: go round its nearer end first.
	var aim_x: float = f.tx
	if float(f.ty) < p.y - BODY_H - 4.0:
		var end := ledge_end_over(p)
		if end >= 0.0:
			aim_x = end
	var v: Vector2 = f.vel
	var spd := float(tier.speed) * mult
	var dx := wrapd(aim_x - p.x)
	var acc := (GROUND_ACC if bool(f.ground) else AIR_ACC) * 0.9
	if absf(dx) > 6.0:
		v.x = move_toward(v.x, signf(dx) * spd, acc * dt)
	else:
		v.x = move_toward(v.x, 0.0, acc * 0.5 * dt)
	f.flap_cd = float(f.flap_cd) - dt
	if p.y > float(f.ty) + 3.0 and float(f.flap_cd) <= 0.0 and v.y > -70.0:
		v.y = maxf(v.y - FOE_FLAP, -FOE_UP)
		f.ground = false
		f.flap_cd = float(tier.flap) * (1.0 if guess else rng.randf_range(0.8, 1.2))
		f.wing = 1.0
	if absf(v.x) > 8.0:
		f.face = 1 if v.x > 0.0 else -1
	f.vel = v
	_body(f, dt)


func _foe_think(f: Dictionary, tier: Dictionary) -> void:
	if state == "play" and float(me.beam) <= 0.0 and rng.randf() < float(tier.chase):
		var mp: Vector2 = me.pos
		f.tx = fposmod(mp.x + rng.randf_range(-20.0, 20.0), VW)
		f.ty = mp.y - float(tier.over) + rng.randf_range(-6.0, 6.0)
	else:
		f.tx = rng.randf() * VW
		f.ty = float(f.hover) + rng.randf_range(-30.0, 30.0)
	f.ty = clampf(float(f.ty), CEIL + BODY_H, FLOOR_Y)


func _move_pods(dt: float) -> void:
	for pd in pods.duplicate():
		pd.fresh = maxf(float(pd.fresh) - dt, 0.0)
		if not bool(pd.rest):
			var p: Vector2 = pd.pos
			var v: Vector2 = pd.vel
			var prev := p
			v.y = minf(v.y + G * dt, MAX_FALL)
			v.x = move_toward(v.x, 0.0, 30.0 * dt)
			p += v * dt
			p.x = fposmod(p.x, VW)
			if p.y - 8.0 < CEIL:
				p.y = CEIL + 8.0
				v.y = maxf(v.y, 0.0)
			for L in LEDGES:
				var rr: Rect2 = L
				for off in [0.0, VW, -VW]:
					var lx: float = rr.position.x + float(off)
					if p.x < lx - 1.0 or p.x > lx + rr.size.x + 1.0:
						continue
					if v.y >= 0.0 and prev.y <= rr.position.y + 0.5 and p.y >= rr.position.y:
						p.y = rr.position.y
						v = Vector2.ZERO
						pd.rest = true
			pd.pos = p
			pd.vel = v
			continue
		if float(pd.larva) < 0.0:
			pd.hatch = float(pd.hatch) - dt
			if float(pd.hatch) <= 0.0:
				pd.larva = 0.0
				sfx("pop", 0.8, 0.5)
		else:
			pd.larva = float(pd.larva) + dt
			if float(pd.larva) >= LARVA_SECS and state != "clear":
				# A fresh beetle swoops in and the larva rides off, one rank tougher.
				var f := _foe(mini(int(pd.tier) + 1, 2), pd.pos)
				f.t = BEAM_SECS * 0.5
				foes.append(f)
				pods.erase(pd)
				sfx("powerup", 0.8, 0.5)


func _contacts() -> void:
	var mp: Vector2 = me.pos
	if float(me.beam) <= 0.0 and state == "play":
		for f in foes.duplicate():
			if String(f.state) != "fly" or float(f.bump) > 0.0:
				continue
			var d := gap(f.pos, mp)
			if absf(d.x) >= REACH.x or absf(d.y) >= REACH.y:
				continue
			var mine := mp.y - LANCE
			var its := float(f.pos.y) - LANCE
			if mine < its - TIE:
				_unseat(f)
			elif its < mine - TIE:
				_lose()
				return
			else:
				var s := 1.0 if d.x >= 0.0 else -1.0
				var mv: Vector2 = me.vel
				var fv: Vector2 = f.vel
				me.vel = Vector2(-s * 80.0, mv.y)
				f.vel = Vector2(s * 80.0, fv.y)
				f.bump = 0.3
				popup("CLANG", mp + Vector2(d.x * 0.5, -16), WHITE, 0.5)
				sfx("bounce", 1.0, 0.6)
	if state == "dead":
		return
	for pd in pods.duplicate():
		if float(pd.fresh) > 0.0:
			continue
		var d := gap(pd.pos + Vector2(0, -3), mp + Vector2(0, -7))
		if d.length() < 11.0:
			_collect(pd)


func _unseat(f: Dictionary) -> void:
	var tier: Dictionary = TIERS[int(f.tier)]
	var p: Vector2 = f.pos
	var v: Vector2 = f.vel
	add_score(int(tier.pts), p + Vector2(0, -20), tier.col)
	unseated += 1
	pods.append(_pod(int(f.tier), p + Vector2(0, -6), Vector2(v.x * 0.6, -60.0), false))
	strays.append({"pos": p, "vel": Vector2(90.0 if v.x >= 0.0 else -90.0, -50.0), "t": 0.0, "tier": int(f.tier)})
	foes.erase(f)
	var mv: Vector2 = me.vel
	me.vel = Vector2(mv.x, minf(mv.y, -30.0))
	sfx("hit")
	if not reduced:
		shake(1.5, 0.15)
	_check_extra()


func _collect(pd: Dictionary) -> void:
	var pts: int = POD_PTS[mini(streak, POD_PTS.size() - 1)]
	streak += 1
	var p: Vector2 = pd.pos
	if not bool(pd.rest):
		pts += AIR_CATCH
		popup("AIR CATCH", p + Vector2(0, -24), CYAN, 0.9)
	add_score(pts, p + Vector2(0, -12), GOLD)
	pods_got += 1
	pods.erase(pd)
	sfx("coin")
	_check_extra()


func _lose() -> void:
	if state != "play":
		return
	lives -= 1
	lost_this_wave = true
	streak = 0
	var mp: Vector2 = me.pos
	strays.append({"pos": mp, "vel": Vector2(-70.0 * float(me.face), -60.0), "t": 0.0, "tier": -1})
	state = "dead"
	state_t = 1.6
	sfx("die")
	if not reduced:
		shake(3.0, 0.35)
	flash(Color(1.0, 0.4, 0.5), 0.25)


## The landing pad furthest from every rider (where you come back).
func _safe_pad() -> Vector2:
	var best: Vector2 = PADS[0]
	var best_d := -1.0
	for p in PADS:
		var pad: Vector2 = p
		var near := 999.0
		for f in foes:
			near = minf(near, gap(f.pos, pad).length())
		if near > best_d:
			best_d = near
			best = pad
	return best


func _vents(dt: float) -> void:
	if level < 2:
		return
	for vt in vents:
		vt.t = float(vt.t) - dt
		if float(vt.t) > 0.0:
			continue
		match String(vt.phase):
			"idle":
				vt.phase = "warn"
				vt.t = 1.1
				sfx("thrust", 0.6, 0.35)
			"warn":
				vt.phase = "blow"
				vt.t = 1.0
				sfx("boom", 1.4, 0.45)
			"blow":
				vt.phase = "idle"
				vt.t = _vent_wait()


## If a ledge is overhead (within 24 of the head, or just past one of its
## ends), the x just past its nearer end; else -1. Climbing beside the end
## keeps it overhead until the head is past it, so riders don't turn back
## under it halfway up.
const LEDGE_MARGIN := 12.0


static func ledge_end_over(p: Vector2) -> float:
	for L in LEDGES:
		var rr: Rect2 = L
		var bot_y := rr.position.y + rr.size.y
		if rr.position.y >= FLOOR_Y or bot_y > p.y - BODY_H + 1.0 or bot_y < p.y - BODY_H - 24.0:
			continue
		for off in [0.0, VW, -VW]:
			var lx: float = rr.position.x + float(off)
			if p.x + HALF_W + LEDGE_MARGIN > lx and p.x - HALF_W - LEDGE_MARGIN < lx + rr.size.x:
				var left := p.x - lx < lx + rr.size.x - p.x
				return fposmod(lx - HALF_W - LEDGE_MARGIN if left else lx + rr.size.x + HALF_W + LEDGE_MARGIN, VW)
	return -1.0


static func in_column(p: Vector2, vx: float) -> bool:
	return absf(wrapd(p.x - vx)) < VENT_HALF + HALF_W * 0.5 and p.y > VENT_TOP and p.y - BODY_H < FLOOR_Y


func _vent_hits() -> void:
	for vt in vents:
		if String(vt.phase) != "blow":
			continue
		var vx: float = vt.x
		if state == "play" and float(me.beam) <= 0.0 and in_column(me.pos, vx):
			_lose()
		for f in foes.duplicate():
			if String(f.state) == "fly" and in_column(f.pos, vx):
				# Scorched off its mount: the cocoon still drops (no points for this).
				var p: Vector2 = f.pos
				pods.append(_pod(int(f.tier), p + Vector2(0, -6), Vector2(0, -90.0), false))
				strays.append({"pos": p, "vel": Vector2(80.0 * float(f.face), -60.0), "t": 0.0, "tier": int(f.tier)})
				foes.erase(f)
				sfx("hit", 0.7, 0.5)
		for pd in pods:
			var pp: Vector2 = pd.pos
			if bool(pd.rest) and absf(wrapd(pp.x - vx)) < VENT_HALF + 2.0 and pp.y >= FLOOR_Y - 1.0:
				pd.rest = false
				pd.vel = Vector2(rng.randf_range(-40.0, 40.0), -150.0)


func _strays(dt: float) -> void:
	for s in strays.duplicate():
		s.t = float(s.t) + dt
		var v: Vector2 = s.vel
		v.y -= 40.0 * dt
		s.vel = v
		s.pos = Vector2(s.pos) + v * dt
		if float(s.t) > 2.5:
			strays.erase(s)


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA MOTH", Vector2(VW * 0.5, 40), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Picks a goal (above the nearest rider, onto it once above, a cocoon, or out
## of a geyser's way), then tries nine moves for a third of a second ahead
## with the game's own physics (left, still or right; no flap, one flap or
## keep flapping) and takes the one that ends nearest the goal without a
## clash it would lose. It looks again every 0.1 s, now and then only every
## 0.3 s, and it guesses the riders keep their current speed.
var _bot_t := 0.0
var _bot_sx := 0.0
var _bot_mode := 0                # 0 no flap, 1 flap once, 2 keep flapping
var _bot_flaps := 0
var _bot_flap := 0.0
var _goal := Vector2(160, 120)
var _target: Dictionary = {}
var _detour := Vector2(-1, -1)    # a way round a ledge, kept until reached
var _detour_t := 0.0


func bot(inp: ArcadeInput) -> void:
	if state == "dead":
		return
	_bot_t -= STEP
	_bot_flap -= STEP
	if _bot_t <= 0.0:
		_bot_t = 0.3 if rng.randf() < 0.12 else 0.1
		_bot_plan()
		_bot_pick()
	inp.dir = Vector2(_bot_sx, 0.0)
	inp.dir4 = Vector2i(signi(roundi(_bot_sx)), 0)
	var go := (_bot_mode == 1 and _bot_flaps == 0) or (_bot_mode == 2 and _bot_flap <= 0.0)
	if go:
		inp.a = true
		inp.a_just = true
		_bot_flap = 0.12
		_bot_flaps += 1


func _bot_plan() -> void:
	var p: Vector2 = me.pos
	for vt in vents:
		var vx: float = vt.x
		if String(vt.phase) != "idle" and absf(wrapd(p.x - vx)) < 26.0 and p.y > VENT_TOP - 8.0:
			_goal = Vector2(fposmod(vx + (50.0 if wrapd(p.x - vx) >= 0.0 else -50.0), VW), VENT_TOP - 30.0)
			return
	if _detour.x >= 0.0:
		_detour_t -= 0.1
		if gap(_detour, p).length() < 10.0 or bool(me.ground) or p.y < _detour.y + 4.0 or _detour_t <= 0.0:
			_detour = Vector2(-1, -1)
		else:
			_goal = _detour
			return
	var pod: Dictionary = {}
	var pbest := 999.0
	for pd in pods:
		var dl := gap(pd.pos, p).length()
		if dl < pbest:
			pbest = dl
			pod = pd
	# The rider to go for: near and low; stick with the last one unless
	# another is clearly better.
	var target: Dictionary = {}
	var fbest := INF
	for f in foes:
		var sc := gap(f.pos, p).length() - float(f.pos.y) * 0.4
		if f == _target:
			sc -= 30.0
		if sc < fbest:
			fbest = sc
			target = f
	_target = target
	if not pod.is_empty() and (target.is_empty() or pbest < 90.0):
		_goal = _round_ledge(p, Vector2(pod.pos) + Vector2(0, -2))
		return
	if target.is_empty():
		_goal = Vector2(160, 130)
		return
	var tp: Vector2 = target.pos
	var d := gap(tp, p)
	_goal = tp + Vector2(0, -2) if d.y > 6.0 and absf(d.x) < 60.0 else tp + Vector2(0, -24)
	_goal = _round_ledge(p, _goal)


## A goal above a ledge we're under: first fly out past the ledge's nearer
## end and up beside it (kept as a detour until reached).
func _round_ledge(p: Vector2, goal: Vector2) -> Vector2:
	for L in LEDGES:
		var rr: Rect2 = L
		var bot_y := rr.position.y + rr.size.y
		if rr.position.y >= FLOOR_Y or bot_y > p.y - BODY_H + 1.0 or goal.y > rr.position.y:
			continue
		for off in [0.0, VW, -VW]:
			var lx: float = rr.position.x + float(off)
			if p.x + HALF_W + LEDGE_MARGIN > lx and p.x - HALF_W - LEDGE_MARGIN < lx + rr.size.x:
				var go_left := p.x - lx < lx + rr.size.x - p.x
				_detour = Vector2(fposmod(lx - HALF_W - LEDGE_MARGIN - 2.0 if go_left else lx + rr.size.x + HALF_W + LEDGE_MARGIN + 2.0, VW), rr.position.y - 6.0)
				_detour_t = 1.5
				return _detour
	return goal


const SIM_DT := 1.0 / 30.0
const SIM_N := 18                 # 0.6 s ahead


func _bot_pick() -> void:
	# Where each rider will be if it keeps after its current aim.
	var paths: Array = []
	var mult := _speed_mult()
	for f in foes:
		var path := PackedVector2Array()
		var c := {"pos": f.pos, "vel": f.vel, "ground": f.ground, "tx": f.tx, "ty": f.ty, "flap_cd": f.flap_cd, "face": f.face, "wing": 0.0}
		var tier: Dictionary = TIERS[int(f.tier)]
		for k in SIM_N:
			var at := float(f.t) + SIM_DT * float(k + 1)
			if String(f.state) == "beam" and at < BEAM_SECS:
				path.append(Vector2(-999, -999))
				continue
			_steer(c, tier, mult, SIM_DT, true)
			path.append(c.pos)
		paths.append(path)
	var best := -INF
	for sx in [-1.0, 0.0, 1.0]:
		for mode in 3:
			var sc := _bot_try(sx, mode, paths)
			if sc > best:
				best = sc
				_bot_sx = sx
				_bot_mode = mode
	_bot_flaps = 0


func _bot_try(sx: float, mode: int, paths: Array) -> float:
	var r := {"pos": me.pos, "vel": me.vel, "ground": me.ground}
	var done: Array = []
	var score := 0.0
	var cd := 0.0
	for k in SIM_N:
		var v: Vector2 = r.vel
		if (mode == 1 and k == 0) or (mode == 2 and cd <= 0.0):
			v.y = maxf(v.y - FLAP_IMP, -MAX_UP)
			r.ground = false
			cd = 0.12
		cd -= SIM_DT
		var acc := GROUND_ACC if bool(r.ground) else AIR_ACC
		v.x = move_toward(v.x, sx * MAX_VX, (acc if sx != 0.0 else (FRICTION if bool(r.ground) else 25.0)) * SIM_DT)
		r.vel = v
		_body(r, SIM_DT)
		var p: Vector2 = r.pos
		for i in paths.size():
			if done.has(i):
				continue
			var fp: Vector2 = (paths[i] as PackedVector2Array)[k]
			var d := gap(fp, p)
			if absf(d.x) < REACH.x + 3.0 and absf(d.y) < REACH.y + 3.0:
				if p.y < fp.y - TIE - 3.0:
					score += 60.0
					done.append(i)
				else:
					return score - 1000.0 * (1.0 - float(k) / float(SIM_N + 6)) - gap(_goal, p).length()
		if state == "play":
			for vt in vents:
				if String(vt.phase) == "blow" or (String(vt.phase) == "warn" and float(vt.t) < SIM_DT * float(k + 1)):
					if in_column(p, float(vt.x)):
						return score - 800.0
	var end: Vector2 = r.pos
	return score - gap(_goal, end).length() + (FLOOR_Y - end.y) * 0.08


# ---------------------------------------------------------------- drawing
class CavernArt extends Node2D:
	func _draw() -> void:
		var bands := 24
		for i in bands:
			var u := float(i) / float(bands - 1)
			draw_rect(Rect2(0, 240.0 * float(i) / float(bands), 320, 240.0 / float(bands) + 1.0),
				Color(0.07, 0.03, 0.14).lerp(Color(0.02, 0.05, 0.12), u))
		var r := RandomNumberGenerator.new()
		r.seed = 2020
		for i in 80:
			var s := Vector2(r.randf() * 320.0, 24.0 + r.randf() * 180.0)
			draw_circle(s, r.randf_range(0.4, 1.0), Color(1, 1, 1, r.randf_range(0.25, 0.8)))
		# A ringed giant rising behind the floor.
		var pc := Vector2(170, 262)
		draw_circle(pc, 112.0, Color(0.2, 0.14, 0.32))
		draw_circle(pc + Vector2(-14, -10), 100.0, Color(0.26, 0.18, 0.4))
		for k in 4:
			draw_arc(pc, 112.0 - 22.0 * float(k) - 8.0, PI * 1.08, PI * 1.92, 48, Color(0.36, 0.26, 0.52, 0.5), 3.0)
		var ring := PackedVector2Array()
		for k in 40:
			var a := PI + PI * float(k) / 39.0
			ring.append(pc + Vector2(cos(a) * 160.0, sin(a) * 26.0) + Vector2(0, -44))
		draw_polyline(ring, Color(0.75, 0.6, 1.0, 0.55), 2.5)
		draw_polyline(ring, Color(1.0, 0.85, 1.0, 0.25), 6.0)
		# Ledges: floating moon rock with a glowing crystal rim (one that runs
		# across the wrap seam is drawn on both sides).
		var all: Array = []
		for L in LEDGES:
			var rr: Rect2 = L
			if rr.position.y >= 214.0:
				continue
			all.append(rr)
			if rr.end.x > 320.0:
				all.append(Rect2(rr.position.x - 320.0, rr.position.y, rr.size.x, rr.size.y))
		for L in all:
			var rr: Rect2 = L
			var top := rr.position.y
			var poly := PackedVector2Array([Vector2(rr.position.x, top), Vector2(rr.end.x, top)])
			var n := int(rr.size.x / 6.0)
			for k in range(n, -1, -1):
				var x := rr.position.x + rr.size.x * float(k) / float(n)
				var depth := 6.0 + (r.randf() * 5.0 if k > 0 and k < n else 0.0)
				poly.append(Vector2(x, top + depth))
			draw_colored_polygon(poly, Color(0.2, 0.17, 0.28))
			draw_rect(Rect2(rr.position.x, top, rr.size.x, 2.5), Color(0.33, 0.29, 0.45))
			for k in int(rr.size.x / 14.0):
				var cx := rr.position.x + 7.0 + 14.0 * float(k) + r.randf() * 4.0
				var cl := 3.0 + r.randf() * 4.0
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 1.5, top + 6), Vector2(cx + 1.5, top + 6), Vector2(cx, top + 6 + cl)]), Color(0.4, 0.95, 1.0, 0.7))
			draw_line(Vector2(rr.position.x, top), Vector2(rr.end.x, top), Color(0.35, 0.95, 1.0, 0.35), 3.0)
			draw_line(Vector2(rr.position.x, top), Vector2(rr.end.x, top), Color(0.6, 1.0, 1.0), 1.0)
		# The cavern floor and its two vents.
		draw_rect(Rect2(0, 214, 320, 26), Color(0.17, 0.14, 0.24))
		for i in 60:
			draw_rect(Rect2(r.randf() * 320.0, 217.0 + r.randf() * 21.0, r.randf_range(1.0, 3.0), 1.0), Color(0.28, 0.24, 0.38))
		draw_line(Vector2(0, 214), Vector2(320, 214), Color(0.35, 0.95, 1.0, 0.35), 3.0)
		draw_line(Vector2(0, 214), Vector2(320, 214), Color(0.6, 1.0, 1.0), 1.0)
		for vx in VENTS:
			var x: float = vx
			draw_rect(Rect2(x - 9.0, 212.0, 18.0, 6.0), Color(0.05, 0.02, 0.04))
			draw_line(Vector2(x - 10.0, 213.0), Vector2(x + 10.0, 213.0), Color(1.0, 0.45, 0.15), 1.5)
		# Landing pads.
		for p in PADS:
			var pad: Vector2 = p
			draw_line(pad + Vector2(-10, -0.5), pad + Vector2(10, -0.5), Color(1.0, 0.4, 0.85, 0.9), 1.5)
			draw_line(pad + Vector2(-6, -1.5), pad + Vector2(6, -1.5), Color(1.0, 0.7, 0.95, 0.6), 1.0)


func draw_game() -> void:
	for vt in vents:
		_draw_vent(vt)
	for pd in pods:
		_draw_pod(pd)
	for f in foes:
		_wrapped(f.pos, func(p: Vector2) -> void: _draw_beetle(p, f))
	for s in strays:
		_draw_stray(s)
	if state != "dead" and (float(me.beam) <= 0.0 or fmod(t, 0.16) < 0.1 or reduced):
		_wrapped(me.pos, func(p: Vector2) -> void: _draw_moth(p, int(me.face), float(me.wing), bool(me.ground), 1.0, true))
	_draw_hud()


## Draws something twice when it sits on the wrap seam.
func _wrapped(at: Vector2, f: Callable) -> void:
	f.call(at)
	if at.x < 20.0:
		f.call(at + Vector2(VW, 0))
	elif at.x > VW - 20.0:
		f.call(at - Vector2(VW, 0))


func _ellipse(c: Vector2, r: Vector2, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	draw_colored_polygon(pts, col)


func _draw_vent(vt: Dictionary) -> void:
	var x: float = vt.x
	match String(vt.phase):
		"warn":
			var k := 1.0 - float(vt.t) / 1.1
			for i in 5:
				var s := Vector2(x + sin(t * 23.0 + float(i) * 1.7) * 6.0, FLOOR_Y - 2.0 - fmod(t * 40.0 + float(i) * 5.0, 10.0 + 14.0 * k))
				draw_circle(s, 1.0, Color(1.0, 0.7, 0.3, 0.9))
			draw_rect(Rect2(x - VENT_HALF, FLOOR_Y - 3.0, VENT_HALF * 2.0, 3.0), Color(1.0, 0.5, 0.2, 0.4 + 0.4 * k))
		"blow":
			var fl := 1.0 if reduced else 0.85 + 0.15 * sin(t * 40.0)
			var poly := PackedVector2Array([Vector2(x - VENT_HALF, FLOOR_Y)])
			var n := 8
			for i in n + 1:
				var u := float(i) / float(n)
				var y := lerpf(FLOOR_Y, VENT_TOP, u)
				var wob := 0.0 if reduced else sin(t * 30.0 + u * 9.0) * 2.0
				poly.append(Vector2(x - VENT_HALF * (1.0 - u * 0.5) + wob, y))
			for i in range(n, -1, -1):
				var u := float(i) / float(n)
				var y := lerpf(FLOOR_Y, VENT_TOP, u)
				var wob := 0.0 if reduced else sin(t * 27.0 + u * 7.0) * 2.0
				poly.append(Vector2(x + VENT_HALF * (1.0 - u * 0.5) + wob, y))
			draw_colored_polygon(poly, Color(1.0, 0.45, 0.12, 0.75 * fl))
			draw_rect(Rect2(x - 3.0, VENT_TOP + 4.0, 6.0, FLOOR_Y - VENT_TOP - 4.0), Color(1.0, 0.9, 0.5, 0.8 * fl))
			for i in 6:
				var sy := FLOOR_Y - fmod(t * 160.0 + float(i) * 13.0, FLOOR_Y - VENT_TOP + 10.0)
				draw_circle(Vector2(x + sin(float(i) * 2.3 + t * 9.0) * 7.0, sy), 1.2, Color(1.0, 1.0, 0.8))


func _draw_pod(pd: Dictionary) -> void:
	var p: Vector2 = pd.pos
	var col: Color = TIERS[int(pd.tier)].col
	if float(pd.larva) >= 0.0:
		# A larva, waiting for its beetle.
		var wig := 0.0 if reduced else sin(t * 12.0) * 1.2
		for k in 3:
			draw_circle(p + Vector2((-3.0 + 3.0 * float(k)) * K, -2.2 * K + (wig if k == 1 else 0.0)), 2.2 * K, col.darkened(0.15 * float(k)))
		draw_circle(p + Vector2(3.5, -3.5) * K, 0.8 * K, WHITE)
		var left := 1.0 - float(pd.larva) / LARVA_SECS
		draw_arc(p + Vector2(0, -3) * K, 7.0, -PI * 0.5, -PI * 0.5 + TAU * left, 16, Color(col, 0.7), 1.0)
		return
	var wob := 0.0
	if bool(pd.rest) and float(pd.hatch) < 1.6 and not reduced:
		wob = sin(t * 30.0) * 0.18
	var c := p + Vector2(0, -4.5 * K)
	var glow := 0.35 + (0.0 if reduced else 0.15 * sin(t * 5.0))
	draw_circle(c, 6.5 * K, Color(col, glow * 0.5))
	_ellipse(c, Vector2(3.4, 4.6) * K, Color(0.93, 0.91, 0.98), wob)
	for k in 3:
		var y := -2.5 + 2.4 * float(k)
		draw_line(c + Vector2(-3.0, y).rotated(wob) * K, c + Vector2(3.0, y + 1.2).rotated(wob) * K, Color(0.72, 0.7, 0.82), 0.8)
	draw_circle(c + Vector2(-1.0, -1.8) * K, 0.9 * K, Color(1, 1, 1, 0.9))


func _draw_beetle(p: Vector2, f: Dictionary) -> void:
	var tier: Dictionary = TIERS[int(f.tier)]
	var col: Color = tier.col
	var a := 1.0
	if String(f.state) == "beam":
		a = clampf(float(f.t) / BEAM_SECS, 0.15, 1.0)
		var h := 40.0 * (1.0 - a) + 10.0
		draw_rect(Rect2(p.x - 7.0, p.y - BODY_H - h, 14.0, BODY_H + h), Color(col, 0.18))
		draw_arc(p + Vector2(0, -8), 12.0 * (1.2 - a), 0.0, TAU, 20, Color(col, 0.7), 1.0)
	_draw_mount_beetle(p, int(f.face), float(f.wing), bool(f.ground), col, a)
	_draw_rider(p, int(f.face), col, a, false)


func _draw_mount_beetle(p: Vector2, fc: int, wing: float, ground: bool, col: Color, a: float) -> void:
	var f := float(fc)
	var dark := Color(0.13, 0.1, 0.18, a)
	# Buzzing wings behind.
	if not ground:
		var buzz := 0.0 if reduced else sin(t * 50.0) * 0.5
		var up := -0.9 - wing * 0.6 + buzz
		_ellipse(p + Vector2(-3.0 * f, -9.0) * K, Vector2(7.0, 2.0) * K, Color(0.7, 0.8, 0.9, 0.35 * a), up * f)
	for k in 3:
		var lx := (-4.0 + 3.5 * float(k)) * f
		draw_line(p + Vector2(lx, -3.0) * K, p + Vector2(lx + 1.5 * f, 0.0) * K, Color(0.3, 0.25, 0.35, a), 1.0)
	_ellipse(p + Vector2(-1.0 * f, -5.0) * K, Vector2(7.5, 4.0) * K, dark)
	draw_arc(p + Vector2(-1.0 * f, -5.0) * K, 6.5 * K, PI * 1.05, PI * 1.95, 12, Color(col, 0.9 * a), 1.2)
	draw_line(p + Vector2(-1.0 * f, -9.0) * K, p + Vector2(-1.0 * f, -1.5) * K, Color(col, 0.4 * a), 0.8)
	draw_circle(p + Vector2(6.0 * f, -5.0) * K, 2.4 * K, dark)
	draw_circle(p + Vector2(7.2 * f, -5.6) * K, 0.9 * K, Color(1.0, 0.25, 0.2, a))
	draw_line(p + Vector2(8.0 * f, -4.0) * K, p + Vector2(10.0 * f, -2.8) * K, Color(col, a), 1.0)


func _draw_rider(p: Vector2, fc: int, col: Color, a: float, hero: bool) -> void:
	var f := float(fc)
	var suit := Color(0.94, 0.95, 1.0, a) if hero else Color(0.22, 0.18, 0.28, a)
	draw_rect(Rect2(p + Vector2(-2.5, -12.0) * K, Vector2(5.0, 4.5) * K), suit)
	var hp := p + Vector2(0.0, -14.5) * K
	if hero:
		draw_circle(hp, 3.2 * K, suit)
		draw_circle(hp + Vector2(1.2 * f, 0.2) * K, 1.9 * K, Color(0.25, 0.75, 1.0, a))
		draw_circle(hp + Vector2(0.6 * f, -0.6) * K, 0.6 * K, Color(1, 1, 1, a))
	else:
		draw_circle(hp, 3.0 * K, Color(0.16, 0.12, 0.2, a))
		draw_line(hp + Vector2(-1.5, -2.0) * K, hp + Vector2(-3.0, -5.0) * K, Color(col, a), 1.2)
		draw_line(hp + Vector2(1.5, -2.0) * K, hp + Vector2(3.0, -5.0) * K, Color(col, a), 1.2)
		draw_line(hp + Vector2(0.2 * f, -0.2) * K, hp + Vector2(2.6 * f, -0.2) * K, Color(1.0, 0.3, 0.2, a), 1.2)
	# The lance.
	var l0 := p + Vector2(1.0 * f, -10.0) * K
	var l1 := p + Vector2(14.0 * f, -LANCE - 0.5) * K
	draw_line(l0, l1, Color(0.8, 0.82, 0.9, a), 1.4)
	var tip := CYAN if hero else col
	draw_circle(l1, 1.6, Color(tip, 0.5 * a))
	draw_circle(l1, 0.9, Color(1, 1, 1, a))


func _draw_moth(p: Vector2, fc: int, wing: float, ground: bool, a: float, rider: bool) -> void:
	var f := float(fc)
	# How far down the wings are: a flap sweeps them down and back up.
	var down := 0.0
	if ground:
		down = -0.2
	elif wing > 0.0:
		down = sin(PI * (1.0 - wing))
	elif not reduced:
		down = 0.12 + 0.08 * sin(t * 6.0)
	var tip_y := lerpf(-19.0, 2.0, down)
	var far := PackedVector2Array([Vector2(0.0, -7.5), Vector2(-5.0 * f, -7.5), Vector2(-10.0 * f, tip_y + 1.0), Vector2(-3.0 * f, tip_y - 1.5)])
	var near := PackedVector2Array([Vector2(1.5 * f, -6.5), Vector2(-4.0 * f, -6.5), Vector2(-8.5 * f, tip_y + 3.0), Vector2(-1.0 * f, tip_y)])
	var fp := PackedVector2Array()
	for q in far:
		fp.append(p + Vector2(q) * K)
	draw_colored_polygon(fp, Color(0.45, 0.55, 0.85, 0.75 * a))
	# Legs, body, head and feathery feelers.
	draw_line(p + Vector2(-3.0 * f, -3.0) * K, p + Vector2(-4.0 * f, 0.0) * K, Color(0.6, 0.55, 0.7, a), 1.1)
	draw_line(p + Vector2(2.0 * f, -3.0) * K, p + Vector2(3.0 * f, 0.0) * K, Color(0.6, 0.55, 0.7, a), 1.1)
	_ellipse(p + Vector2(-4.0 * f, -5.0) * K, Vector2(6.0, 3.0) * K, Color(0.78, 0.74, 0.9, a))
	for k in 3:
		var sx := (-7.0 + 2.6 * float(k)) * f
		draw_line(p + Vector2(sx, -7.5) * K, p + Vector2(sx, -2.5) * K, Color(0.6, 0.55, 0.75, a), 0.8)
	draw_circle(p + Vector2(2.0 * f, -5.5) * K, 3.3 * K, Color(0.95, 0.93, 1.0, a))
	draw_circle(p + Vector2(6.0 * f, -6.0) * K, 2.4 * K, Color(0.85, 0.82, 0.95, a))
	draw_circle(p + Vector2(7.0 * f, -6.6) * K, 1.0 * K, Color(0.1, 0.1, 0.2, a))
	for s in [-1.0, 1.0]:
		var base := p + Vector2(6.5 * f, -8.0) * K
		var end := base + Vector2((3.5 + s) * f, -4.0 + s * 0.6) * K
		draw_line(base, end, Color(0.95, 0.9, 0.7, a), 0.9)
		draw_line(end, end + Vector2(1.5 * f, 1.0) * K, Color(0.95, 0.9, 0.7, a), 0.8)
	if rider:
		_draw_rider(p, fc, CYAN, a, true)
	var np := PackedVector2Array()
	for q in near:
		np.append(p + Vector2(q) * K)
	draw_colored_polygon(np, Color(0.72, 0.82, 1.0, 0.88 * a))
	draw_polyline(PackedVector2Array([np[1], np[2], np[3], np[0]]), Color(0.5, 1.0, 1.0, 0.8 * a), 1.0)
	var spot := (np[0] + np[1] + np[2] + np[3]) * 0.25
	draw_circle(spot, 2.0 * K, Color(1.0, 0.8, 0.3, a))
	draw_circle(spot, 1.0 * K, Color(0.15, 0.1, 0.3, a))


func _draw_stray(s: Dictionary) -> void:
	var p: Vector2 = s.pos
	var v: Vector2 = s.vel
	var a := clampf(2.5 - float(s.t), 0.0, 1.0)
	var fc := 1 if v.x >= 0.0 else -1
	var wing := fmod(float(s.t) * 4.0, 1.0)
	if int(s.tier) < 0:
		_draw_moth(p, fc, wing, false, a, false)
		# Your pilot tumbles away below.
		var q := p + Vector2(-8.0 * float(fc), 8.0 + 60.0 * float(s.t) * float(s.t))
		draw_circle(q, 3.0 * K, Color(0.94, 0.95, 1.0, a))
		draw_circle(q + Vector2(1.0, 0.0), 1.8 * K, Color(0.25, 0.75, 1.0, a))
	else:
		_draw_mount_beetle(p, fc, wing, false, TIERS[int(s.tier)].col, a)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(6, 9), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(84.0 + 11.0 * float(k), 10.0)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(-4, -4), p + Vector2(-4, 3)]), Color(0.72, 0.82, 1.0))
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(4, -4), p + Vector2(4, 3)]), Color(0.72, 0.82, 1.0))
		draw_line(p + Vector2(0, -3), p + Vector2(0, 3), Color(0.95, 0.93, 1.0), 1.5)
	text("WAVE %d" % level, Vector2(VW * 0.5 + 22.0, 9), 8, WHITE, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 9), 7, GOLD, 1.0, false)
	match state:
		"intro":
			text("WAVE %d" % level, Vector2(VW * 0.5, 120), 16, WHITE, 0.5)
			var sub := ""
			if level % 5 == 0:
				sub = "COCOON WAVE: GRAB THEM ALL!"
			elif level == 1:
				sub = "FLAP ABOVE THEM AND DROP ON THEM!"
			elif level == 2:
				sub = "MIND THE SPARK GEYSERS!"
			if sub != "":
				text(sub, Vector2(VW * 0.5, 140), 8, GOLD, 0.5, false)
		"clear":
			text("WAVE %d CLEAR" % level, Vector2(VW * 0.5, 112), 14, GOLD, 0.5)
			if clean_bonus:
				text("NO MOTH LOST  +%s" % UiKit.num(CLEAN_PTS), Vector2(VW * 0.5, 148), 8, GREEN, 0.5, false)

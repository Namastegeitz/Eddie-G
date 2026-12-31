class_name ToadCritter
extends Critter
## Toad plan (critter-motion skill): it sits square on four feet, throat
## pulsing. To hop it crouches, launches off the hind legs (they straighten
## and trail), reaches ahead with the front feet and lands on them first;
## then the body sinks and the hind feet tuck back under. Turns are small
## shuffling hops, so the feet always step. To swallow it pulls its eyes down.
##
## The MOSSBACK TOAD lives in the backyard's west flower bed with a tiny
## garden on its back (moss, a clover, a toadstool, a bud) that sways after
## every hop. It hunts the midges over the bed (its signature: the tongue
## flick, the catch, the eyes-down swallow). Curious, it shuffles round to
## face you and its throat goes faster; scared, it hops away two or three
## times and flattens into the soil.

enum Mode { SIT, HOP }

const LEGS := ["FL", "FR", "HL", "HR"]
const TONGUE_T := 0.24
const TONGUE_REACH := 2.4

var mode := Mode.SIT
var mode_t := 2.0
## Tests and shots.
var hops := 0
var steps := 0
var flicks := 0
var catches := 0
var swallows := 0
var flat := 0.0
var midge := Vector3.ZERO
var midge_on := true
var hunting := true
## Tests and shots: the midge hovers where it is put.
var midge_hold := false
## Chance a flick catches the midge (tests and shots set 1).
var catch_odds := 0.7

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fb := Basis.IDENTITY
var _tb := Basis.IDENTITY
var _ht := 0.0
var _c := 0.1
var _d := 0.4
var _s := 0.16
var _height := 0.8
var _big := true
var _landed := true
var _queue := 0
var _goal := Vector3.ZERO
var _legs: Array[Dictionary] = []
var _clock := 0.0
var _blink := 0.0
var _blink_t := 2.0
var _swallow := 0.0
var _tongue := -1.0
var _tongue_hit := false
var _caught := false
var _tongue_to := Vector3.ZERO
var _look := Vector3.ZERO
var _look_t := 0.0
var _midge_home := Vector3.ZERO
var _midge_cool := 0.0
var _hunt_rest := 0.0
var _sat := 0
var _throat := 0.0
var _head_y := Vector2.ZERO
var _head_p := Vector2.ZERO
var _sprout: Array[Vector2] = []
var _acc_l := Vector3.ZERO
var _v_prev := Vector3.ZERO
var _p_prev := Vector3.ZERO
var _mouth := Vector3.ZERO
var _b := {}


func _setup() -> void:
	for n: String in ["Body", "Chest", "Head", "Jaw", "Tongue", "TongueTip", "Throat", "EyeL", "EyeR", "Midge",
			"Sp1", "Sp2", "Sp3", "Sp4"]:
		_b[n] = bone(n)
	global_position = def.home
	global_basis = Basis(Vector3.UP, rng.randf() * TAU)
	for ln: String in LEGS:
		var ft := bone(ln + "_Ft")
		var end := rest_gx(ft).origin
		var L := leg(bone(ln + "_Up"), bone(ln + "_Lo"), end, Vector3.UP)
		L["ft"] = ft
		L["side"] = -1.0 if ln.ends_with("L") else 1.0
		L["front"] = ln.begins_with("F")
		L["rest"] = end
		L["planted"] = global_transform * end
		L["from"] = L["planted"]
		L["to"] = L["planted"]
		_legs.append(L)
	for i in 8:
		_sprout.append(Vector2.ZERO)
	_mouth = rest_gx(_b["Tongue"]).origin
	_p_prev = global_position
	_look = global_position - global_basis.z * 4.0
	_view_c = Vector3(0, 0.8, 0)
	_view_r = 7.0
	_blink_t = rng.randf_range(1.0, 4.0)
	_spawn_midge()


## Plants every foot where it stands now.
func _land_all() -> void:
	mode = Mode.SIT
	for L: Dictionary in _legs:
		L["planted"] = global_transform * (L["rest"] as Vector3)
		L["from"] = L["planted"]
		L["to"] = L["planted"]


func _spawn_midge() -> void:
	var a := rng.randf() * TAU
	_midge_home = global_position + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(2.5, 4.0)
	midge_on = true
	_caught = false


func _may_look() -> bool:
	return mode == Mode.SIT and _tongue < 0.0


func _yaw() -> float:
	var f := -global_basis.z
	return atan2(-f.x, -f.z)


# --- Hops --------------------------------------------------------------------

func _begin(dest: Vector3, yaw: float, big: bool, quick: bool) -> void:
	_from = global_position
	_to = Vector3(dest.x, def.home.y, dest.z)
	_fb = global_basis
	_tb = Basis(Vector3.UP, yaw)
	_big = big
	var l := _from.distance_to(_to)
	_c = 0.06 if quick else 0.11
	_d = (0.3 + 0.06 * l) * (0.85 if quick else 1.0) if big else 0.2
	_s = 0.16 if big else 0.07
	_height = 0.25 + 0.2 * l if big else 0.1
	_ht = 0.0
	_landed = false
	var txf := Transform3D(_tb, _to)
	for L: Dictionary in _legs:
		L["from"] = L["planted"]
		L["to"] = txf * (L["rest"] as Vector3)
	mode = Mode.HOP
	steps += 4
	if big:
		hops += 1


## One shuffle on the spot toward `p` (at most `max_turn` of a turn).
func _turn_to(p: Vector3, max_turn: float = 0.7, quick: bool = false) -> void:
	var to := p - global_position
	var dy := wrapf(atan2(-to.x, -to.z) - _yaw(), -PI, PI)
	_begin(global_position - global_basis.z * 0.04, _yaw() + clampf(dy, -max_turn, max_turn), false, quick)


## A hop of up to `length` toward `p`, turning as it goes.
func _hop_to(p: Vector3, length: float, quick: bool = false) -> void:
	var to := p - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.2:
		return
	var dest := global_position + to / dist * minf(length, dist)
	dest = clamp_area(dest)
	_begin(dest, atan2(-to.x, -to.z), true, quick)


func _angle_to(p: Vector3) -> float:
	var to := p - global_position
	return absf(wrapf(atan2(-to.x, -to.z) - _yaw(), -PI, PI))


## Advances the hop; true once it has settled.
func _hop_step(dt: float) -> bool:
	_ht += dt
	var h := clampf((_ht - _c) / _d, 0.0, 1.0)
	global_position = _from.lerp(_to, h) + Vector3.UP * _height * 4.0 * h * (1.0 - h)
	global_basis = _fb.slerp(_tb, smoothstep(0.0, 1.0, h)).orthonormalized()
	if h >= 1.0 and not _landed:
		_landed = true
		for L: Dictionary in _legs:
			L["planted"] = L["to"]
	return _ht >= _c + _d + _s


# --- Its day -----------------------------------------------------------------

func _think(dt: float) -> void:
	_clock += dt
	_midge_cool = maxf(_midge_cool - dt, 0.0)
	_tick_midge(dt)
	_tick_tongue(dt)
	_blink_t -= dt
	if _blink_t <= 0.0:
		_blink = 0.16
		_blink_t = rng.randf_range(2.0, 6.0)
	_blink = maxf(_blink - dt, 0.0)
	_swallow = maxf(_swallow - dt / 0.7, 0.0)
	flat = smooth(flat, 1.0 if state == State.HIDE else 0.0, 5.0, dt)
	if mode == Mode.HOP:
		if not _hop_step(dt):
			return
		mode = Mode.SIT
	match state:
		State.BOLT:
			_bolt_next()
		State.HIDE:
			pass
		State.CURIOUS:
			_curious_next(dt)
		_:
			_routine_next(dt)


func _tick_midge(dt: float) -> void:
	if not midge_on:
		if _midge_cool <= 0.0 and hunting:
			_spawn_midge()
		return
	if _caught:
		midge = global_transform * _mouth.lerp(global_transform.affine_inverse() * _tongue_to, _tongue_ext())
		return
	# Midges dance in a loose cloud that drifts about the bed, lower now
	# and then (where a toad can reach).
	var t := _clock
	if midge_hold:
		midge = _midge_home + Vector3(sin(t * 7.0), sin(t * 9.0), cos(t * 8.0)) * 0.05
		return
	var ahead := global_position - global_basis.z * 1.8
	_midge_home = _midge_home.lerp(ahead, 1.0 - exp(-0.06 * dt))
	midge = _midge_home + Vector3(sin(t * 0.83) * 1.4 + sin(t * 2.9) * 0.25, 1.0 + 0.7 * sin(t * 0.61) + 0.2 * sin(t * 3.7),
		cos(t * 0.71) * 1.4 + cos(t * 3.1) * 0.25)
	midge.y = maxf(midge.y, def.home.y + 0.35)


func _tongue_ext() -> float:
	if _tongue < 0.0:
		return 0.0
	if _tongue < 0.09:
		return smoothstep(0.0, 1.0, _tongue / 0.09)
	return 1.0 - smoothstep(0.0, 1.0, (_tongue - 0.09) / (TONGUE_T - 0.09))


func flick(at: Vector3, hit: bool) -> void:
	_tongue = 0.0
	_tongue_to = at
	_tongue_hit = hit
	flicks += 1
	_look = at


func _tick_tongue(dt: float) -> void:
	if _tongue < 0.0:
		return
	_tongue += dt
	if _tongue >= 0.09 and _tongue_hit and not _caught and midge_on:
		_caught = true
	if _tongue >= TONGUE_T:
		_tongue = -1.0
		if _caught:
			midge_on = false
			_caught = false
			catches += 1
			swallows += 1
			_swallow = 1.0
			_midge_cool = rng.randf_range(6.0, 14.0)
		else:
			# Missed: the midge jinks away.
			_midge_home += Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))


func _routine_next(dt: float) -> void:
	if _tongue >= 0.0:
		return
	mode_t -= dt
	_look_t -= dt
	_hunt_rest -= dt
	# A midge in reach: turn to it, then the tongue (a rest after each try,
	# so it goes on hopping about between them).
	if midge_on and hunting and not _caught and _hunt_rest <= 0.0:
		var head := global_transform * _mouth
		var m := midge - head
		if Vector2(m.x, m.z).length() < TONGUE_REACH and m.y < 1.8:
			_look = midge
			if _angle_to(midge) > 0.4:
				_turn_to(midge)
			elif mode_t <= 0.6:
				flick(midge, rng.randf() < catch_odds)
				mode_t = rng.randf_range(0.8, 1.6)
				_hunt_rest = rng.randf_range(2.5, 5.0)
			return
	if _look_t <= 0.0:
		_look_t = rng.randf_range(1.0, 3.5)
		_look = global_transform * Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.0, 1.5), -4.0)
	if mode_t > 0.0:
		return
	if _queue > 0:
		_queue -= 1
		if _angle_to(_goal) > 1.0:
			_turn_to(_goal)
			_queue += 1
		else:
			_hop_to(_goal, rng.randf_range(1.2, 2.2))
		mode_t = rng.randf_range(0.25, 0.7)
		return
	# Never two sits in a row: a sit, then some hops.
	var r := rng.randf()
	if r < 0.55 or _sat > 0:
		_sat = 0
		_goal = def.spots[rng.randi() % def.spots.size()] if def.spots.size() > 0 and rng.randf() < 0.5 else random_spot()
		_queue = rng.randi_range(1, 3)
		mode_t = 0.0
		return
	elif r < 0.7:
		_turn_to(global_position + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)))
	_sat += 1
	mode_t = rng.randf_range(1.5, 4.0)


func _curious_next(dt: float) -> void:
	var pp := player_pos()
	_look = pp
	mode_t -= dt
	if mode_t > 0.0:
		return
	var to := pp - global_position
	to.y = 0.0
	var d := to.length()
	if d < def.shy_radius:
		_hop_to(global_position - to.normalized() * 2.0, 1.6)
	elif _angle_to(pp) > 0.3:
		_turn_to(pp)
	elif d > def.curious_radius * 0.7:
		_hop_to(pp, 1.2)
	mode_t = rng.randf_range(0.4, 1.0)


func _on_bolt() -> void:
	# Still crouching for a hop: that hop is called off for the escape.
	if mode == Mode.HOP and _ht < _c:
		mode = Mode.SIT
		global_position = _from
		global_basis = _fb
	var i := pick_hide(danger)
	_goal = def.hides[i * 2] if i >= 0 else global_position + (global_position - danger).normalized() * 8.0
	_queue = rng.randi_range(2, 3)
	_tongue = -1.0
	_caught = false
	_look = danger


func _bolt_next() -> void:
	if _queue <= 0 or global_position.distance_to(_goal) < 0.6:
		hide_now()
		return
	_queue -= 1
	# A startled toad twists in the air rather than shuffling round first.
	_hop_to(_goal, def.bolt_speed * 0.38, true)


func _on_return() -> void:
	_queue = 0
	mode_t = 1.0


# --- Posing ------------------------------------------------------------------

func _foot(L: Dictionary, h: float, xf: Transform3D) -> Vector3:
	if mode != Mode.HOP:
		return L["planted"]
	var from: Vector3 = L["from"]
	var to: Vector3 = L["to"]
	var rest: Vector3 = L["rest"]
	if bool(L["front"]):
		var t := clampf((h - 0.06) / 0.79, 0.0, 1.0)
		var p := from.lerp(to, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(PI * t) * (0.3 if _big else 0.14)
		if _big:
			p = p.lerp(xf * (rest + Vector3(0, -0.35, -0.4)), sin(PI * t) * 0.6)
		return p
	if not _big:
		var t2 := clampf((h - 0.2) / 0.8, 0.0, 1.0)
		return from.lerp(to, smoothstep(0.0, 1.0, t2)) + Vector3.UP * sin(PI * t2) * 0.14
	if h < 0.22:
		return from
	var trail := xf * (rest + Vector3(0, -0.15, 1.1))
	if h < 0.65:
		return from.lerp(trail, smoothstep(0.22, 0.42, h))
	return trail.lerp(to, smoothstep(0.65, 1.0, h))


func _animate(dt: float, stale: bool) -> void:
	var xf := global_transform
	var inv := xf.affine_inverse()
	# Acceleration, for the garden on its back.
	var v := (global_position - _p_prev) / dt
	_p_prev = global_position
	if stale:
		_v_prev = v
	var a := (v - _v_prev) / dt
	_v_prev = v
	_acc_l = _acc_l.lerp((global_basis.inverse() * a).limit_length(60.0), 0.5)
	var h := clampf((_ht - _c) / _d, 0.0, 1.0) if mode == Mode.HOP else 1.0
	var crouch := 0.0
	var pitch := 0.0
	var trail := 0.0
	if mode == Mode.HOP:
		if _ht < _c:
			crouch = _ht / _c * (1.0 if _big else 0.4)
		elif h < 1.0:
			var k := 1.0 if _big else 0.2
			pitch = (0.35 * sin(PI * h / 0.6) if h < 0.6 else -0.28 * sin(PI * (h - 0.6) / 0.4)) * k
			trail = smoothstep(0.22, 0.4, h) * (1.0 - smoothstep(0.65, 0.95, h)) if _big else 0.0
		else:
			crouch = sin(PI * clampf((_ht - _c - _d) / _s, 0.0, 1.0)) * (0.8 if _big else 0.3)
	var fl := flat
	var breath := sin(_clock * 2.2) * 0.012
	# It sits with its front raised.
	put(_b["Body"], Basis(Vector3.RIGHT, pitch + 0.14 * (1.0 - fl)) * Basis.from_scale(Vector3(1.0 + 0.08 * fl, 1.0 - 0.15 * fl, 1.0)),
		Vector3(0, -0.14 * crouch - 0.24 * fl + breath, 0))
	# Head (it has hardly any neck) toward what it watches.
	put(_b["Chest"], Basis.IDENTITY)
	var chest := gx(_b["Chest"])
	var d := chest.basis.inverse() * (inv * _look - chest.origin)
	var yaw := clampf(atan2(-d.x, -d.z), -0.35, 0.35) if d.length() > 0.3 else 0.0
	var pt := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.2, 0.45) if d.length() > 0.3 else 0.0
	if stale:
		_head_y = Vector2(yaw, 0)
		_head_p = Vector2(pt, 0)
	_head_y = spring(_head_y, yaw, 16.0, 0.9, dt)
	_head_p = spring(_head_p, pt * 0.6 - 0.1 * fl, 16.0, 0.9, dt)
	put(_b["Head"], Basis(Vector3.UP, _head_y.x) * Basis(Vector3.RIGHT, _head_p.x))
	# The throat: a steady pulse, faster when it is wary.
	_throat += dt * TAU * (3.2 if state == State.CURIOUS or state == State.BOLT else 1.7)
	var tp := maxf(sin(_throat), 0.0)
	tp *= tp * (1.0 - fl)
	put(_b["Throat"], Basis.from_scale(Vector3(1.0 + 0.12 * tp, 1.0 + 0.45 * tp, 1.0 + 0.15 * tp)), Vector3(0, -0.035 * tp, -0.02 * tp))
	# The tongue: the jaw drops, the tongue shoots out and snaps back.
	var ext := _tongue_ext()
	put(_b["Jaw"], Basis(Vector3.RIGHT, -0.28 * minf(ext * 3.0, 1.0)))
	if ext > 0.001:
		var to := gx(_b["Tongue"])
		var dir := inv * _tongue_to - to.origin
		var reach := maxf(dir.length() * ext, 0.05)
		var sc := maxf(reach / 0.28, 0.4)
		var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.BACK
		put_global(_b["Tongue"], Basis.looking_at(dir.normalized(), up) * Basis.from_scale(Vector3(1, 1, sc)))
		put(_b["TongueTip"], Basis.from_scale(Vector3(1, 1, 1.0 / sc)))
	else:
		put(_b["Tongue"], Basis.IDENTITY)
		put(_b["TongueTip"], Basis.IDENTITY)
	# Eyes: a blink, the swallow (eyes pulled right down), shut when flat.
	var blink := sin(PI * (1.0 - _blink / 0.16)) if _blink > 0.0 else 0.0
	var shut := maxf(maxf(blink, sin(PI * (1.0 - _swallow)) if _swallow > 0.0 else 0.0), fl * 0.7)
	for e: String in ["EyeL", "EyeR"]:
		put(_b[e], Basis.from_scale(Vector3(1.0, 1.0 - 0.7 * shut, 1.0)), Vector3(0, -0.09 * shut, 0))
	# The garden on its back: springy, a little late after every hop.
	for i in 4:
		var breeze := 0.05 * sin(_clock * 1.4 + i * 1.9) + 0.03 * sin(_clock * 3.3 + i)
		var want_p := clampf(-_acc_l.z * 0.012, -0.7, 0.7) + breeze
		var want_r := clampf(_acc_l.x * 0.012, -0.7, 0.7) + breeze * 0.5
		if stale:
			_sprout[i * 2] = Vector2(want_p, 0)
			_sprout[i * 2 + 1] = Vector2(want_r, 0)
		_sprout[i * 2] = spring(_sprout[i * 2], want_p, 26.0, 0.22, dt)
		_sprout[i * 2 + 1] = spring(_sprout[i * 2 + 1], want_r, 26.0, 0.22, dt)
		put(_b["Sp%d" % (i + 1)], Basis(Vector3.RIGHT, _sprout[i * 2].x) * Basis(Vector3.BACK, _sprout[i * 2 + 1].x))
	# Legs: planted feet, IK, feet flat on the soil (or trailing in a leap).
	var flat_b := global_basis.inverse() * Basis(Vector3.UP, _yaw())
	for L: Dictionary in _legs:
		var side := float(L["side"])
		var front := bool(L["front"])
		var pole := Vector3(side * 0.7, 0.4, 0.8) if front else Vector3(side * 0.8, 0.5, -1.0)
		ik2(L, inv * _foot(L, h, xf), pole)
		put_global(L["ft"], flat_b if front else flat_b * Basis(Vector3.RIGHT, 2.0 * trail))
	# The midge.
	var mi: int = _b["Midge"]
	if midge_on:
		var buzz := Basis.from_euler(Vector3(sin(_clock * 41.0), sin(_clock * 29.0), sin(_clock * 33.0)) * 0.6)
		put_xf(mi, Transform3D(buzz, inv * midge))
	else:
		put_xf(mi, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))

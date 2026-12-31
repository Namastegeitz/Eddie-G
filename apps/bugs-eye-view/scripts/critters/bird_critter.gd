class_name BirdCritter
extends Critter
## Small-bird plan (critter-motion skill): two-footed hops (crouch, spring,
## tuck, land together, the tail flicking up to balance); a head that snaps
## between fixed looks instead of sweeping; wings that open root to tip.
##
## The TEACUP WREN lives on the backyard's bird bath, in blue-and-white
## crackle-glaze feathers with a cocked tail curved like a cup handle. It
## hops round the rim, drops into the water to bathe (dip, flutter, shake),
## then hops out to fluff and preen (its signature is the bath). Curious, it
## turns side-on and tilts its head to look at you with one eye; scared, it
## flies up to the fence top and comes back later.
## Reduced motion: slower wingbeats when bathing and flying.

enum Mode { PERCH, HOP, FLY, BATHE, PREEN }

const BATH := Vector3(55.0, 23.02, 72.0)
const RIM_R := 7.6
const WATER_Y := 23.15

var mode := Mode.PERCH
var mode_t := 1.5
## Tests and shots.
var hops := 0
var steps := 0
var baths := 0
var dips := 0
var snaps := 0
var in_water := false
var wing := 0.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fb := Basis.IDENTITY
var _tb := Basis.IDENTITY
var _ht := 0.0
var _hd := 0.2
var _hh := 0.35
var _landed := true
var _path: Array[Vector3] = []
var _after := Mode.PERCH
var _fly_t := 0.0
var _fly_d := 1.0
var _fly_h := 3.0
var _perch_on := Vector3.ZERO
var _legs: Array[Dictionary] = []
var _clock := 0.0
var _look := Vector3.ZERO
var _look_t := 0.0
var _head_y := Vector2.ZERO
var _head_p := Vector2.ZERO
var _tilt := Vector2.ZERO
var _tail := Vector2.ZERO
var _flap := 0.0
var _bathe_t := 0.0
var _dip := 0.0
var _shake := 0.0
var _fluff := 0.0
var _preen := 0.0
var _b := {}


func _setup() -> void:
	for n: String in ["Body", "Neck", "Head", "BeakLo", "Tail", "Tail2", "WL", "WL2", "WR", "WR2"]:
		_b[n] = bone(n)
	global_position = def.home
	_face_rim_tangent(1.0)
	for ln: String in ["L", "R"]:
		var ft := bone(ln + "_Ft")
		var end := rest_gx(ft).origin
		var L := leg(bone(ln + "_Up"), bone(ln + "_Lo"), end, Vector3.UP)
		L["ft"] = ft
		L["side"] = -1.0 if ln == "L" else 1.0
		L["rest"] = end
		L["planted"] = global_transform * end
		L["from"] = L["planted"]
		L["to"] = L["planted"]
		_legs.append(L)
	_look = global_position - global_basis.z * 5.0
	_view_c = Vector3(0, 1.0, 0)
	_view_r = 3.0
	mode_t = rng.randf_range(0.8, 2.0)


func _face_rim_tangent(dir: float) -> void:
	var r := global_position - BATH
	r.y = 0.0
	var t := Vector3.UP.cross(r.normalized()) * dir
	global_basis = Basis.looking_at(t, Vector3.UP)


func _yaw() -> float:
	var f := -global_basis.z
	return atan2(-f.x, -f.z)


func _rim_angle(p: Vector3) -> float:
	return atan2(p.z - BATH.z, p.x - BATH.x)


func _rim_point(a: float) -> Vector3:
	return Vector3(BATH.x + RIM_R * cos(a), BATH.y, BATH.z + RIM_R * sin(a))


func _may_look() -> bool:
	return mode == Mode.PERCH


# --- Hops and flight -----------------------------------------------------------

func _hop(dest: Vector3, yaw: float, height: float = 0.35) -> void:
	_from = global_position
	_to = dest
	_fb = global_basis
	_tb = Basis(Vector3.UP, yaw)
	var l := _from.distance_to(_to)
	_hd = 0.16 + 0.07 * l
	_hh = height + 0.1 * l
	_ht = 0.0
	_landed = false
	var txf := Transform3D(_tb, _to)
	for L: Dictionary in _legs:
		L["from"] = L["planted"]
		L["to"] = txf * (L["rest"] as Vector3)
	mode = Mode.HOP
	hops += 1
	steps += 2


## Hops along the rim toward rim angle `a` (or turns on the spot).
func _hop_rim_toward(a: float) -> void:
	var cur := _rim_angle(global_position)
	var da := wrapf(a - cur, -PI, PI)
	var stepa := clampf(da, -0.12, 0.12)
	var dest := _rim_point(cur + stepa)
	var to := dest - global_position
	var yaw := atan2(-to.x, -to.z) if to.length() > 0.05 else _yaw()
	_hop(dest, yaw)


func _fly(dest: Vector3, after: Mode, speed: float) -> void:
	_from = global_position
	_to = dest
	_fb = global_basis
	var to := dest - _from
	to.y = 0.0
	_tb = Basis(Vector3.UP, atan2(-to.x, -to.z)) if to.length() > 0.1 else global_basis
	_fly_d = maxf(_from.distance_to(_to) / speed, 0.6)
	_fly_h = 1.5 + _from.distance_to(_to) * 0.08
	_fly_t = 0.0
	_after = after
	mode = Mode.FLY


func _think(dt: float) -> void:
	_clock += dt
	_dip = maxf(_dip - dt / 0.45, 0.0)
	_shake = maxf(_shake - dt / 0.5, 0.0)
	_fluff = smooth(_fluff, 1.0 if mode == Mode.PREEN or _shake > 0.0 else 0.0, 4.0, dt)
	var open := 0.0
	match mode:
		Mode.HOP:
			_ht += dt
			var h := clampf(_ht / _hd, 0.0, 1.0)
			global_position = _from.lerp(_to, h) + Vector3.UP * _hh * 4.0 * h * (1.0 - h)
			global_basis = _fb.slerp(_tb, smoothstep(0.0, 1.0, minf(h * 1.5, 1.0))).orthonormalized()
			if h >= 1.0:
				if not _landed:
					_landed = true
					for L: Dictionary in _legs:
						L["planted"] = L["to"]
					_tail.y += 3.0
				if _ht >= _hd + 0.06:
					mode = Mode.BATHE if in_water and state == State.ROUTINE else Mode.PERCH
					if mode == Mode.BATHE:
						_bathe_t = rng.randf_range(2.5, 4.0)
						baths += 1
		Mode.FLY:
			_fly_t += dt
			var f := clampf(_fly_t / _fly_d, 0.0, 1.0)
			var e := smoothstep(0.0, 1.0, f)
			global_position = _from.lerp(_to, e) + Vector3.UP * _fly_h * sin(PI * f)
			global_basis = _fb.slerp(_tb, smoothstep(0.0, 0.3, f)).orthonormalized()
			open = 1.0
			if f >= 1.0:
				_land_here()
				mode = _after
				mode_t = rng.randf_range(0.5, 1.5)
		Mode.BATHE:
			_bathe(dt)
			return
		Mode.PREEN:
			mode_t -= dt
			_preen = smooth(_preen, 1.0 if mode_t > 0.4 else 0.0, 5.0, dt)
			if mode_t <= 0.0:
				mode = Mode.PERCH
				mode_t = rng.randf_range(0.8, 2.0)
		_:
			_preen = smooth(_preen, 0.0, 5.0, dt)
	wing = smooth(wing, open, 9.0 if open > wing else 6.0, dt)
	_flap += dt * TAU * (4.5 if reduced else 11.0) * wing
	if mode != Mode.PERCH:
		return
	match state:
		State.BOLT:
			_bolt_next()
		State.HIDE:
			_glance(dt, 0.4)
		State.CURIOUS:
			_curious_next(dt)
		_:
			_routine_next(dt)


func _land_here() -> void:
	for L: Dictionary in _legs:
		L["planted"] = global_transform * (L["rest"] as Vector3)
	_tail.y += 4.0


## The head snaps to a new fixed look now and then.
func _glance(dt: float, rate: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = rng.randf_range(0.3, 1.1) / maxf(rate, 0.1)
		var side := rng.randf_range(-1.6, 1.6)
		_look = global_transform * Vector3(sin(side) * 5.0, rng.randf_range(-1.0, 2.5), -cos(side) * 5.0)
		snaps += 1
		if rng.randf() < 0.3:
			_tail.y += 2.0


func _routine_next(dt: float) -> void:
	mode_t -= dt
	_glance(dt, 1.0)
	if mode_t > 0.0:
		return
	if in_water:
		# Out of the bath: back up to the rim, a shake, a preen.
		var a := _rim_angle(global_position)
		var dest := _rim_point(a)
		var to := dest - global_position
		in_water = false
		_hop(dest, atan2(-to.x, -to.z), 0.6)
		_shake = 1.0
		mode_t = 0.4
		_after = Mode.PREEN
		return
	if _after == Mode.PREEN:
		_after = Mode.PERCH
		mode = Mode.PREEN
		mode_t = rng.randf_range(1.4, 2.4)
		return
	if not _path.is_empty():
		var tgt: Vector3 = _path[0]
		var ta := _rim_angle(tgt)
		if absf(wrapf(ta - _rim_angle(global_position), -PI, PI)) < 0.05:
			_path.pop_front()
			mode_t = rng.randf_range(0.2, 0.8)
		else:
			_hop_rim_toward(ta)
			mode_t = rng.randf_range(0.05, 0.3)
		return
	var r := rng.randf()
	if r < 0.3:
		# Into the water to bathe.
		var a := _rim_angle(global_position)
		var dest := Vector3(BATH.x + 5.6 * cos(a), WATER_Y - 0.4, BATH.z + 5.6 * sin(a))
		var to := dest - global_position
		in_water = true
		_hop(dest, atan2(-to.x, -to.z), 0.5)
	elif r < 0.65 and def.spots.size() > 0:
		_path = [def.spots[rng.randi() % def.spots.size()]]
		mode_t = 0.0
	elif r < 0.8:
		# Turn about on the spot with a hop.
		var yaw := _yaw() + rng.randf_range(-2.4, 2.4)
		_hop(global_position, yaw, 0.2)
	mode_t = rng.randf_range(0.8, 2.5)


func _bathe(dt: float) -> void:
	_bathe_t -= dt
	_glance(dt, 0.6)
	if _dip <= 0.0 and rng.randf() < dt * 1.6:
		_dip = 1.0
		dips += 1
	wing = smooth(wing, 0.55, 8.0, dt)
	_flap += dt * TAU * (5.0 if reduced else 14.0)
	if _bathe_t <= 0.0 or state != State.ROUTINE:
		mode = Mode.PERCH
		mode_t = 0.0
		wing = 0.3


func _curious_next(dt: float) -> void:
	var pp := player_pos()
	_look = pp
	mode_t -= dt
	if mode_t > 0.0:
		return
	if in_water:
		_routine_next(999.0)
		return
	# Side-on to it, so one eye looks.
	var to := pp - global_position
	to.y = 0.0
	var side_yaw := atan2(-to.x, -to.z) + (PI * 0.5 if wrapf(atan2(-to.x, -to.z) - _yaw(), -PI, PI) < 0.0 else -PI * 0.5)
	if absf(wrapf(side_yaw - _yaw(), -PI, PI)) > 0.5:
		_hop(global_position, side_yaw, 0.15)
	mode_t = rng.randf_range(0.6, 1.4)


func _on_bolt() -> void:
	in_water = false
	_path.clear()
	var i := pick_hide(danger)
	_perch_on = def.hides[i * 2] if i >= 0 else _rim_point(_rim_angle(global_position) + PI)
	if mode == Mode.FLY:
		return
	_fly(_perch_on, Mode.PERCH, def.bolt_speed)
	_look = danger


func _bolt_next() -> void:
	if global_position.distance_to(_perch_on) < 0.5:
		hide_now()
	else:
		_fly(_perch_on, Mode.PERCH, def.bolt_speed)


func _on_return() -> void:
	var a := rng.randf_range(-2.6, -0.4)
	_fly(_rim_point(a), Mode.PERCH, def.speed * 3.0)


# --- Posing ------------------------------------------------------------------

func _animate(dt: float, stale: bool) -> void:
	var xf := global_transform
	var inv := xf.affine_inverse()
	var h := clampf(_ht / _hd, 0.0, 1.0) if mode == Mode.HOP else 1.0
	var crouch := 0.0
	if mode == Mode.HOP:
		crouch = (1.0 - smoothstep(0.0, 0.2, h)) * 0.6 + smoothstep(0.85, 1.0, h) * (1.0 - smoothstep(1.0, 1.3, _ht / _hd)) * 0.7
	var dip := sin(PI * _dip)
	var shake := sin(_clock * 38.0) * _shake * 0.35
	var pitch := -0.55 * dip + (0.25 * wing if mode == Mode.FLY else 0.0)
	var fl := _fluff * 0.08
	put(_b["Body"], Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, shake) * Basis.from_scale(Vector3(1.0 + fl, 1.0 + fl, 1.0 + fl * 0.5)),
		Vector3(0, -0.22 * crouch - 0.25 * dip + 0.01 * sin(_clock * 3.0), 0))
	# The head: snaps to each look and holds it; a tilt to see with one eye.
	var nk := gx(_b["Body"])
	var d := nk.basis.inverse() * (inv * _look - nk.origin)
	var yaw := clampf(atan2(-d.x, -d.z), -2.2, 2.2) if d.length() > 0.3 else 0.0
	var pt := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.7) if d.length() > 0.3 else 0.0
	var tilt := 0.0
	if state == State.CURIOUS:
		tilt = -0.55 * signf(yaw) if absf(yaw) > 0.4 else 0.35
	if _preen > 0.01:
		yaw = lerpf(yaw, 1.75, _preen)
		pt = lerpf(pt, -0.8, _preen)
		tilt = lerpf(tilt, 0.5 * sin(_clock * 7.0), _preen)
	if stale:
		_head_y = Vector2(yaw, 0)
		_head_p = Vector2(pt, 0)
	_head_y = spring(_head_y, yaw, 55.0, 1.0, dt)
	_head_p = spring(_head_p, pt, 55.0, 1.0, dt)
	_tilt = spring(_tilt, tilt, 30.0, 0.9, dt)
	put(_b["Neck"], Basis(Vector3.UP, _head_y.x * 0.55) * Basis(Vector3.RIGHT, _head_p.x * 0.35 + 0.35 * dip))
	put(_b["Head"], Basis(Vector3.UP, _head_y.x * 0.45) * Basis(Vector3.RIGHT, _head_p.x * 0.65) * Basis(Vector3.BACK, _tilt.x))
	var chirp := maxf(sin(_clock * 1.7) * sin(_clock * 4.3), 0.0)
	put(_b["BeakLo"], Basis(Vector3.RIGHT, -0.25 * chirp * chirp + (-0.2 * _preen)))
	# The tail: cocked, flicking up after every landing and look.
	_tail = spring(_tail, 0.0, 34.0, 0.35, dt)
	# (A negative turn about +X lifts the tail.)
	var cock := -0.3 * _tail.x + 0.06 * sin(_clock * 2.1) - 0.3 * dip
	put(_b["Tail"], Basis(Vector3.RIGHT, clampf(cock, -0.7, 0.5)) * Basis(Vector3.UP, shake * 0.6))
	put(_b["Tail2"], Basis(Vector3.RIGHT, 0.4 + clampf(cock * 0.6, -0.4, 0.3)))
	# Wings: folded on the back; open root to tip and beat; a bath flutter.
	var w := wing
	var beat := sin(_flap) * w
	for e in 2:
		var sd := -1.0 if e == 0 else 1.0
		var nm := "WL" if e == 0 else "WR"
		var root_open := smoothstep(0.0, 0.6, w)
		var tip_open := smoothstep(0.3, 1.0, w)
		# Folded they lie back along the sides; open, they swing out root
		# first, the hand following, and beat about the body's long axis.
		put(_b[nm], Basis(Vector3.BACK, sd * (0.9 * beat + 0.1 * root_open)) * Basis(Vector3.UP, sd * 1.45 * root_open)
			* Basis(Vector3.BACK, sd * 0.45 * root_open))
		put(_b[nm + "2"], Basis(Vector3.UP, -sd * (0.12 + 0.9 * root_open * (1.0 - tip_open))) * Basis(Vector3.RIGHT, -0.4 * sin(_flap - 0.7) * w))
	# Legs: both feet together; tucked in flight.
	for L: Dictionary in _legs:
		var side := float(L["side"])
		var rest: Vector3 = L["rest"]
		var foot: Vector3
		if mode == Mode.FLY:
			var tuck := smoothstep(0.0, 0.15, _fly_t / _fly_d) * (1.0 - smoothstep(0.8, 1.0, _fly_t / _fly_d))
			foot = xf * (rest + Vector3(0, 0.45, 0.35) * tuck)
		elif mode == Mode.HOP:
			var from: Vector3 = L["from"]
			var to: Vector3 = L["to"]
			if h < 0.12:
				foot = from
			else:
				var t := clampf((h - 0.12) / 0.88, 0.0, 1.0)
				foot = from.lerp(to, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(PI * t) * _hh * 0.6
				foot = foot.lerp(xf * (rest + Vector3(0, 0.3, 0.15)), sin(PI * t) * 0.5)
		else:
			foot = L["planted"]
		ik2(L, inv * foot, Vector3(side * 0.2, 0.0, 1.0))
		put_global(L["ft"], global_basis.inverse() * Basis(Vector3.UP, _yaw()))

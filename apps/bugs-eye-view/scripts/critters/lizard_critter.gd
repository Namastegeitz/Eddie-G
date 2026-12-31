class_name LizardCritter
extends Critter
## Gecko plan (critter-motion skill): diagonal pairs (front left with hind
## right), feet stuck where they land, the spine bending side to side, toes
## that peel up as a foot lifts, a head that holds steady on what it watches
## while the body sways, and a tail that arrives last.
##
## The KETTLE GECKO lives on the kitchen's back wall. It hunts a gnat (a speck
## in its own mesh, so it costs no extra draw): it stalks in starts and
## freezes, crouches, lunges and flicks its tongue. Resting, it curls its tail
## up into a wisp like kettle steam (its signature). Curious, it turns to face
## you and does push-ups; scared, it sprints for the air vent or the gap
## behind the fridge.

enum Mode { WANDER, PAUSE, STALK, LUNGE, CURL, PUSHUP }

const SWING := 0.42
const LEGS := ["FL", "FR", "HL", "HR"]

var mode := Mode.PAUSE
var mode_t := 1.0
var speed := 0.0
## Tests and shots: gnats caught, lunges made.
var catches := 0
var lunges := 0
var steps := 0
var curl := 0.0

var _target := Vector3.ZERO
var _cruise := 3.0
var _phase := 0.0
var _legs: Array[Dictionary] = []
var _last_pos := Vector3.ZERO
var _last_fwd := Vector3.FORWARD
var _sway := 0.0
var _clock := 0.0
var _look := Vector3.ZERO
var _head_y := Vector2.ZERO
var _head_p := Vector2.ZERO
var _tail_y: Array[Vector2] = []
var _tail_p: Array[Vector2] = []
var _tongue := -1.0
var _crouch := 0.0
var _push := 0.0
var _push_t := 0.0
var _stalk_go := false
var _stalk_t := 0.0
var _resolved := false
var _hide_i := -1
var _hide_stage := -1
var _free := false
var _tx := Vector3.RIGHT
var _ty := Vector3.UP
var _b := {}
# The gnat it hunts.
var gnat := Vector3.ZERO
var gnat_on := true
var gnat_rest := false
var _gnat_anchor := Vector3.ZERO
var _gnat_t := 2.0
var _gnat_cool := 0.0


func _setup() -> void:
	for n: String in ["Pelvis", "Spine", "Chest", "Neck", "Head", "Jaw", "Tongue", "Gnat",
			"T1", "T2", "T3", "T4", "T5", "T6"]:
		_b[n] = bone(n)
	var n_out := def.normal.normalized()
	_tx = n_out.cross(Vector3.UP)
	if _tx.length() < 0.1:
		_tx = Vector3.RIGHT
	_tx = _tx.normalized()
	_ty = n_out.cross(_tx).normalized()
	global_position = def.home
	global_basis = Basis.looking_at(-_ty if _ty.dot(Vector3.UP) < 0.0 else _ty, n_out)
	_last_pos = global_position
	_last_fwd = -global_basis.z
	for ln: String in LEGS:
		var side := -1.0 if ln.ends_with("L") else 1.0
		var ft := bone(ln + "_Ft")
		var toe := bone(ln + "_Toe")
		var end := rest_gx(ft).origin
		var L := leg(bone(ln + "_Up"), bone(ln + "_Lo"), end, Vector3.UP)
		var td := rest_gx(toe).origin - end
		td.y = 0.0
		L["ft"] = ft
		L["toe"] = toe
		L["toe_axis"] = td.normalized().cross(Vector3.UP).normalized()
		L["side"] = side
		L["front"] = ln.begins_with("F")
		L["pair"] = 0 if ln == "FL" or ln == "HR" else 1
		L["rest"] = end
		L["planted"] = global_transform * end
		L["swing"] = false
		L["armed"] = true
		L["from"] = L["planted"]
		L["to"] = L["planted"]
		L["t"] = 0.0
		_legs.append(L)
	for i in 6:
		_tail_y.append(Vector2.ZERO)
		_tail_p.append(Vector2.ZERO)
	_gnat_anchor = _near_spot(3.0)
	gnat = _gnat_anchor + n_out * 2.0
	_look = global_position - global_basis.z * 3.0
	_set_mode(Mode.PAUSE, 0.5 + rng.randf())


func _may_look() -> bool:
	return mode != Mode.LUNGE and mode != Mode.STALK


func _set_mode(m: Mode, t: float) -> void:
	mode = m
	mode_t = t
	_resolved = false


func head_world() -> Vector3:
	return global_transform * (Vector3(0, 0.25, -1.35) * _scale_k())


func _scale_k() -> float:
	return def.size / 5.0


# --- Moving ----------------------------------------------------------------

func _think(dt: float) -> void:
	_clock += dt
	_gnat_update(dt)
	_push = smooth(_push, 0.0, 3.0, dt)
	if _tongue >= 0.0:
		_tongue += dt
		if _tongue > 0.18:
			_tongue = -1.0
	match state:
		State.BOLT:
			_bolt_move(dt)
		State.HIDE:
			speed = 0.0
		State.CURIOUS:
			_curious(dt)
		_:
			if _hide_stage == 2:
				var d := _walk_to(def.hides[_hide_i * 2], 3.0, dt, 6.0, true)
				if d >= 0.0 and d < 0.3:
					_hide_stage = -1
			else:
				_routine(dt)
	var want_curl := 1.0 if state == State.ROUTINE and mode == Mode.CURL and mode_t > 0.6 else 0.0
	curl = smooth(curl, want_curl, 1.4 if want_curl > curl else 4.0, dt)


## Walks toward `t` on the surface; returns the distance left (-1: blocked).
func _walk_to(t: Vector3, v: float, dt: float, turn: float = 5.0, free: bool = false) -> float:
	var n := def.normal
	var to := t - global_position
	if not free:
		to -= n * to.dot(n)
	var dist := to.length()
	if dist < 0.05:
		speed = smooth(speed, 0.0, 10.0, dt)
		return dist
	face(to, n, turn, dt)
	var fwd := -global_basis.z
	var align := clampf(fwd.dot((to - n * to.dot(n)).normalized()), 0.0, 1.0)
	speed = smooth(speed, v * align * align * clampf(dist / 0.6, 0.3, 1.0), 7.0, dt)
	var step := fwd * speed * dt
	if free:
		step = to.normalized() * speed * dt
	var next := global_position + step
	if free or in_area(next):
		global_position = next
		return dist
	speed = 0.0
	return -1.0


func _routine(dt: float) -> void:
	mode_t -= dt
	match mode:
		Mode.WANDER:
			var d := _walk_to(_target, _cruise, dt)
			if d < 0.0 or d < 0.35 or mode_t <= 0.0:
				_next_mode()
		Mode.STALK:
			_stalk(dt)
		Mode.LUNGE:
			_lunge(dt)
		_:
			speed = smooth(speed, 0.0, 8.0, dt)
			if mode == Mode.PUSHUP and fmod(mode_t, 0.7) > 0.6 and _push < 0.2:
				_push = 1.0
			if mode_t <= 0.0:
				_next_mode()
	if gnat_on and gnat_rest and (mode == Mode.WANDER or mode == Mode.PAUSE or mode == Mode.CURL) \
			and head_world().distance_to(gnat) < 9.0 * _scale_k():
		_set_mode(Mode.STALK, 20.0)
	if mode == Mode.STALK or mode == Mode.LUNGE:
		_look = gnat
	elif mode == Mode.PAUSE and fmod(_clock, 2.7) < dt:
		_look = global_position + (-global_basis.z * 3.0 + _tx * rng.randf_range(-3.0, 3.0) + _ty * rng.randf_range(-2.0, 2.0)) * _scale_k()
	elif mode == Mode.WANDER:
		_look = _target


func _next_mode() -> void:
	var r := rng.randf()
	if r < 0.45:
		_target = def.spots[rng.randi() % def.spots.size()] if def.spots.size() > 0 and rng.randf() < 0.4 else random_spot()
		_cruise = def.speed * rng.randf_range(0.7, 1.2)
		_set_mode(Mode.WANDER, 12.0)
	elif r < 0.7:
		_set_mode(Mode.PAUSE, rng.randf_range(1.5, 3.5))
	elif r < 0.92:
		_set_mode(Mode.CURL, rng.randf_range(4.5, 8.0))
	else:
		_set_mode(Mode.PUSHUP, 2.2)


func _stalk(dt: float) -> void:
	if not gnat_on or not gnat_rest:
		_set_mode(Mode.PAUSE, 1.0)
		return
	var head := head_world()
	var dg := head.distance_to(gnat)
	if dg < 0.85 * _scale_k():
		_set_mode(Mode.LUNGE, 0.34)
		lunges += 1
		return
	_stalk_t -= dt
	if _stalk_t <= 0.0:
		_stalk_go = not _stalk_go
		_stalk_t = rng.randf_range(0.4, 0.8) if _stalk_go else rng.randf_range(0.5, 1.1)
	if _stalk_go:
		var aim := gnat - (gnat - global_position).normalized() * 1.25 * _scale_k()
		if _walk_to(aim, 1.2 * _scale_k(), dt, 3.0) < 0.0:
			_set_mode(Mode.PAUSE, 1.0)
	else:
		speed = smooth(speed, 0.0, 12.0, dt)
		face(gnat - global_position, def.normal, 2.0, dt)


func _lunge(dt: float) -> void:
	var t := 0.34 - mode_t
	if t < 0.09:
		_crouch = smooth(_crouch, 1.0, 30.0, dt)
		speed = 0.0
	elif t < 0.2:
		_crouch = smooth(_crouch, -0.6, 30.0, dt)
		var fwd := -global_basis.z
		var next := global_position + fwd * 4.5 * _scale_k() * dt
		if in_area(next):
			global_position = next
		if _tongue < 0.0:
			_tongue = 0.0
	else:
		_crouch = smooth(_crouch, 0.0, 10.0, dt)
	if t > 0.17 and not _resolved:
		_resolved = true
		if gnat_on and head_world().distance_to(gnat) < 1.3 * _scale_k() and rng.randf() < 0.65:
			catches += 1
			gnat_on = false
			_gnat_cool = rng.randf_range(6.0, 14.0)
		else:
			gnat_rest = false
			_gnat_t = rng.randf_range(2.0, 3.5)
			_gnat_anchor = _near_spot(4.0)
	if mode_t <= 0.0:
		_set_mode(Mode.PAUSE, rng.randf_range(1.2, 2.2))


func _curious(dt: float) -> void:
	var pp := player_pos()
	_look = pp
	var n := def.normal
	var proj := clamp_area(pp - n * (pp - def.home).dot(n))
	var d3 := pp.distance_to(global_position)
	if d3 < def.shy_radius:
		var away := global_position - proj
		away -= n * away.dot(n)
		_walk_to(global_position + away.normalized() * 3.0, def.speed * 1.4, dt, 8.0)
	elif d3 > def.curious_radius * 0.55:
		if _walk_to(proj, def.speed * 0.8, dt, 5.0) < 0.0:
			speed = 0.0
	else:
		speed = smooth(speed, 0.0, 8.0, dt)
		face(proj - global_position, n, 3.0, dt)
		_push_t -= dt
		if _push_t <= 0.0:
			_push = 1.0
			_push_t = rng.randf_range(1.6, 3.2) if fmod(state_time, 4.0) < 2.0 else 0.6


func _on_bolt() -> void:
	_hide_i = pick_hide(danger)
	_hide_stage = 0
	_look = danger
	_set_mode(Mode.PAUSE, 1.0)
	_crouch = 0.0
	_tongue = -1.0


func _bolt_move(dt: float) -> void:
	if _hide_i < 0:
		var away := global_position - danger
		_walk_to(global_position + away.normalized() * 4.0, def.bolt_speed, dt, 10.0)
		if state_time > 1.5:
			hide_now()
		return
	var entry := def.hides[_hide_i * 2]
	var inside := def.hides[_hide_i * 2 + 1]
	if _hide_stage == 0:
		var d := _walk_to(entry, def.bolt_speed * _scale_k(), dt, 14.0)
		if d < 0.0:
			d = _walk_to(entry, def.bolt_speed * _scale_k(), dt, 14.0, true)
		if d < 0.45 * _scale_k():
			_hide_stage = 1
	else:
		var d2 := _walk_to(inside, 5.0 * _scale_k(), dt, 10.0, true)
		if d2 < 0.12:
			hide_now()
			_visual.visible = false


func _on_return() -> void:
	_visual.visible = true
	_hide_stage = 2 if _hide_i >= 0 else -1
	_set_mode(Mode.PAUSE, 1.0)


# --- The gnat --------------------------------------------------------------

func _near_spot(r: float) -> Vector3:
	for _i in 16:
		var p := global_position + (_tx * rng.randf_range(-r, r) + _ty * rng.randf_range(-r, r)) * _scale_k()
		if in_area(p):
			return p
	return global_position


func _gnat_update(dt: float) -> void:
	var n := def.normal
	if not gnat_on:
		_gnat_cool -= dt
		if _gnat_cool <= 0.0:
			gnat_on = true
			gnat_rest = false
			_gnat_t = rng.randf_range(2.0, 4.0)
			_gnat_anchor = _near_spot(5.0)
			gnat = _gnat_anchor + n * 3.0 + _tx * 2.0
		return
	_gnat_t -= dt
	if global_position.distance_to(_gnat_anchor) > 7.0 * _scale_k():
		_gnat_anchor = _near_spot(4.0)
		gnat_rest = false
	if _gnat_t <= 0.0:
		gnat_rest = not gnat_rest
		_gnat_t = rng.randf_range(3.0, 6.0) if gnat_rest else rng.randf_range(1.5, 3.5)
		if not gnat_rest:
			_gnat_anchor = _near_spot(3.0)
	var want := _gnat_anchor + n * 0.08
	if not gnat_rest:
		var c := _clock
		want = _gnat_anchor + n * (0.6 + 0.25 * sin(c * 3.1)) + _tx * 0.6 * sin(c * 4.3) + _ty * 0.45 * sin(c * 5.9 + 1.0)
	gnat = gnat.lerp(want, 1.0 - exp(-8.0 * dt))


# --- Posing ----------------------------------------------------------------

func _animate(dt: float, stale: bool) -> void:
	var k := _scale_k()
	var xf := global_transform
	var inv := xf.affine_inverse()
	var fwd := -global_basis.z
	var moved := global_position.distance_to(_last_pos) + absf(_last_fwd.signed_angle_to(fwd, def.normal)) * 0.45 * k
	_last_pos = global_position
	_last_fwd = fwd
	if stale:
		for L: Dictionary in _legs:
			L["planted"] = xf * (L["rest"] as Vector3)
			L["swing"] = false
		moved = 0.0
	var stride := maxf(0.8 * k, speed / 6.0)
	var adv := moved / stride
	var need := 0.0
	var swinging := false
	for L: Dictionary in _legs:
		need = maxf(need, (inv * (L["planted"] as Vector3) - (L["rest"] as Vector3)).length())
		swinging = swinging or bool(L["swing"])
	if adv < 0.002 and (need > 0.3 * k or swinging):
		adv = dt * 2.6
	_phase += adv
	var p := fposmod(_phase, 1.0)
	var go := clampf(speed / (1.0 * k), 0.0, 1.0)
	var up_w := def.normal
	for L: Dictionary in _legs:
		var w := fposmod(p - (0.0 if int(L["pair"]) == 0 else 0.5), 1.0)
		var in_win := w < SWING
		var lead := Vector3(0, 0, -stride * 0.42 * go)
		if in_win and not bool(L["swing"]) and bool(L["armed"]) and adv > 0.0:
			L["swing"] = true
			L["armed"] = false
			steps += 1
			L["from"] = L["planted"]
		if not in_win:
			L["armed"] = true
		if bool(L["swing"]):
			L["to"] = xf * ((L["rest"] as Vector3) + lead)
			if not in_win:
				L["swing"] = false
				L["planted"] = L["to"]
				L["t"] = 0.0
			else:
				L["t"] = maxf(float(L["t"]), w / SWING)
	# Spine: the S-bend of a sprawling walk; the head holds steady.
	_sway = smooth(_sway, 0.22 * go * (1.4 if state == State.BOLT else 1.0), 6.0, dt)
	var s := sin(TAU * _phase)
	var bob := -0.012 * k * absf(cos(TAU * _phase)) * go
	var crouch := _crouch * 0.06 * k
	put(_b["Pelvis"], Basis(Vector3.UP, s * _sway) * Basis(Vector3.BACK, s * _sway * 0.25), Vector3(0, bob - crouch, crouch * 0.6))
	put(_b["Spine"], Basis(Vector3.UP, -s * _sway * 0.9), Vector3(0, 0.006 * k * sin(_clock * 2.3), 0))
	var push := sin(clampf(_push, 0.0, 1.0) * PI)
	put(_b["Chest"], Basis(Vector3.UP, -s * _sway * 0.9) * Basis(Vector3.RIGHT, 0.32 * push), Vector3(0, 0.16 * k * push - crouch, 0))
	# The head finds its target and holds there.
	var chest := gx(_b["Chest"])
	var tgt := inv * _look if state != State.HIDE else chest.origin + Vector3(0, 0, -3)
	var d := chest.basis.inverse() * (tgt - chest.origin)
	var yaw := clampf(atan2(-d.x, -d.z), -1.1, 1.1) if d.length() > 0.3 else 0.0
	var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.45, 0.6) if d.length() > 0.3 else 0.0
	_head_y = spring(_head_y, yaw, 14.0, 0.9, dt)
	_head_p = spring(_head_p, pitch, 14.0, 0.9, dt)
	put(_b["Neck"], Basis(Vector3.UP, _head_y.x * 0.45) * Basis(Vector3.RIGHT, _head_p.x * 0.4))
	put(_b["Head"], Basis(Vector3.UP, _head_y.x * 0.55) * Basis(Vector3.RIGHT, _head_p.x * 0.6))
	var tongue := sin(clampf(_tongue / 0.18, 0.0, 1.0) * PI) if _tongue >= 0.0 else 0.0
	put(_b["Jaw"], Basis(Vector3.RIGHT, -0.4 * tongue))
	put(_b["Tongue"], Basis.IDENTITY, Vector3(0, -0.01, -0.85 * k * tongue))
	# The tail: the walk's wave travelling back, a lag on every joint, and
	# the steam curl when it rests.
	for i in 6:
		var wave := -_sway * sin(TAU * _phase - 0.9 * (i + 1)) * (0.5 + 0.2 * i)
		var waft := 0.1 * sin(_clock * 1.3 - i * 0.8) * (0.3 + curl)
		var ty := wave + waft + curl * (0.1 + 0.12 * i)
		var tp := -curl * 0.07 * i
		if stale:
			_tail_y[i] = Vector2(ty, 0.0)
			_tail_p[i] = Vector2(tp, 0.0)
		_tail_y[i] = spring(_tail_y[i], ty, 9.0 - i * 0.6, 0.55, dt)
		_tail_p[i] = spring(_tail_p[i], tp, 6.0, 0.7, dt)
		put(_b["T%d" % (i + 1)], Basis(Vector3.UP, _tail_y[i].x) * Basis(Vector3.RIGHT, _tail_p[i].x))
	# Legs: stuck feet, IK, toes that peel up and spread again.
	var lift := (0.16 + 0.12 * go) * k
	for L: Dictionary in _legs:
		var foot_w: Vector3 = L["planted"]
		var peel := 0.0
		if bool(L["swing"]):
			var t := float(L["t"])
			foot_w = (L["from"] as Vector3).lerp(L["to"], smoothstep(0.0, 1.0, t)) + up_w * sin(PI * t) * lift
			peel = 0.9 * sin(PI * minf(t * 1.5, 1.0))
		var side := float(L["side"])
		var pole := Vector3(side, 0.9, 0.5) if bool(L["front"]) else Vector3(side, 0.9, -0.4)
		ik2(L, inv * foot_w, pole)
		put_global(L["ft"], Basis.IDENTITY)
		put(L["toe"], Basis(L["toe_axis"], peel))
	# The gnat: buzzing about, resting on the wall, or gone.
	var gi: int = _b["Gnat"]
	if gnat_on and state != State.HIDE:
		var jitter := Basis.from_euler(Vector3(sin(_clock * 37.0), sin(_clock * 23.0), 0.0) * (0.0 if gnat_rest else 0.5))
		put_xf(gi, Transform3D(jitter, inv * gnat))
	else:
		put_xf(gi, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))

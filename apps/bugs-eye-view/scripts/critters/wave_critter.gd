class_name WaveCritter
extends Critter
## Silverfish plan (critter-motion skill): the body pours along the path its
## head took, every segment following the one in front, with a small
## side-to-side wave on top; antennae sweep and point; three whip tails trail
## behind and snap when it stops dead.
##
## The CRUMBWHIP lives in the kitchen's toe-kick gap: it darts, stops, feels
## the air and pours on. Curious, it comes to the lip of the gap and reaches
## its antennae toward you; scared, it races for the end of the gap and
## flattens into the dark (its signature is the pour).

enum Mode { DASH, PAUSE }

const SEGS := 6
const TRAIL_STEP := 0.035
const TAILS := ["TL", "TM", "TR"]

var mode := Mode.PAUSE
var mode_t := 1.0
var speed := 0.0
## Tests and shots.
var dashes := 0
var flat := 0.0

var _target := Vector3.ZERO
var _want := 0.0
var _trail := PackedVector3Array()
var _seg_d := PackedFloat32Array()
var _clock := 0.0
var _look := Vector3.ZERO
var _ant: Array[Vector2] = []
var _tail: Array[Vector2] = []
var _tail_kick := 0.0
var _yaw_prev := 0.0
var _yaw_rate := 0.0
var _hide_i := -1
var _hide_stage := -1
var _dart_t := 0.0
var _fast := false
var _b := {}


func _setup() -> void:
	for i in SEGS:
		_b["S%d" % i] = bone("S%d" % i)
		_seg_d.append(_rest[bone("S%d" % i)].origin.z if i > 0 else 0.0)
	# Rest offsets are relative to the parent segment: make them cumulative.
	var acc := 0.0
	for i in range(1, SEGS):
		acc += _seg_d[i]
		_seg_d[i] = acc
	for n: String in ["AL1", "AL2", "AR1", "AR2", "TL1", "TL2", "TL3", "TM1", "TM2", "TM3", "TR1", "TR2", "TR3"]:
		_b[n] = bone(n)
	for i in 4:
		_ant.append(Vector2.ZERO)
	for i in 9:
		_tail.append(Vector2.ZERO)
	global_position = def.home
	global_basis = Basis.looking_at(Vector3.LEFT, Vector3.UP)
	_reset_trail()
	_look = global_position - global_basis.z * 3.0
	_view_c = Vector3(0, 0, def.size * 0.4)
	_set_mode(Mode.PAUSE, 0.5 + rng.randf())


func _reset_trail() -> void:
	_trail.clear()
	var back := global_basis.z
	var n := int(ceil((_seg_d[SEGS - 1] + 0.3) / TRAIL_STEP)) + 2
	for i in n:
		_trail.append(global_position + back * TRAIL_STEP * i)


func _set_mode(m: Mode, t: float) -> void:
	mode = m
	mode_t = t


func _may_look() -> bool:
	return mode == Mode.PAUSE


# --- Moving ----------------------------------------------------------------

func _think(dt: float) -> void:
	_clock += dt
	match state:
		State.BOLT:
			_bolt_move(dt)
		State.HIDE:
			speed = smooth(speed, 0.0, 20.0, dt)
		State.CURIOUS:
			_curious(dt)
		_:
			if _hide_stage == 2:
				if _run_to(def.hides[_hide_i * 2], 4.0, dt) < 0.2:
					_hide_stage = -1
			else:
				_routine(dt)
	flat = smooth(flat, 1.0 if state == State.HIDE else 0.0, 6.0, dt)
	# A dead stop from a dash snaps the whip tails.
	if speed > 3.0:
		_fast = true
	elif speed < 1.0 and _fast:
		_fast = false
		_tail_kick = 1.0
	_record()


## Runs toward `t` along the floor; returns the distance left.
func _run_to(t: Vector3, v: float, dt: float, turn: float = 9.0) -> float:
	var to := t - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.06:
		_brake(dt)
		return dist
	face(to, Vector3.UP, turn, dt)
	var fwd := -global_basis.z
	var align := clampf(fwd.dot(to / dist), 0.0, 1.0)
	var want := v * align * clampf(dist / 0.5, 0.25, 1.0)
	# Silverfish start fast and stop dead.
	speed = smooth(speed, want, 14.0 if want > speed else 22.0, dt)
	var next := global_position + fwd * speed * dt
	next = clamp_area(next)
	next.y = def.home.y
	global_position = next
	return dist


func _brake(dt: float) -> void:
	speed = smooth(speed, 0.0, 22.0, dt)


## The head's path, one point every TRAIL_STEP however fast it runs.
func _record() -> void:
	if _trail.is_empty():
		_trail.append(global_position)
		return
	var last := _trail[0]
	var d := global_position.distance_to(last)
	if d < TRAIL_STEP:
		return
	var n := mini(int(d / TRAIL_STEP), 64)
	for k in range(1, n + 1):
		_trail.insert(0, last.lerp(global_position, float(k) * TRAIL_STEP / d))
	var keep := int(ceil((_seg_d[SEGS - 1] + 0.3) / TRAIL_STEP)) + 2
	if _trail.size() > keep:
		_trail.resize(keep)


func _routine(dt: float) -> void:
	mode_t -= dt
	if mode == Mode.DASH:
		var d := _run_to(_target, _want, dt)
		if d < 0.15 or mode_t <= 0.0:
			_brake(dt)
			_set_mode(Mode.PAUSE, rng.randf_range(0.6, 2.4))
			_look = global_position - global_basis.z * 2.0 + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	else:
		_brake(dt)
		if mode_t <= 0.0:
			var x := global_position.x + rng.randf_range(4.0, 14.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			_target = random_spot()
			if rng.randf() < 0.6:
				_target.x = clampf(x, def.area.position.x + 0.5, def.area.end.x - 0.5)
			if def.spots.size() > 0 and rng.randf() < 0.25:
				_target = def.spots[rng.randi() % def.spots.size()]
			_want = def.speed * rng.randf_range(0.75, 1.3)
			dashes += 1
			_set_mode(Mode.DASH, 6.0)
			_look = _target


func _curious(dt: float) -> void:
	var pp := player_pos()
	_look = pp
	var lip := Vector3(clampf(pp.x, def.area.position.x + 0.4, def.area.end.x - 0.4), def.home.y, def.area.end.z - 0.18)
	var dp := Vector2(pp.x - global_position.x, pp.z - global_position.z).length()
	if dp < def.shy_radius:
		_run_to(Vector3(global_position.x, def.home.y, def.area.position.z + 0.2), def.speed, dt)
		return
	_dart_t -= dt
	if global_position.distance_to(lip) > 0.35 and _dart_t > -0.4:
		_run_to(lip, def.speed * 0.55, dt)
	else:
		_brake(dt)
		face(pp - global_position, Vector3.UP, 4.0, dt)
		if _dart_t <= -1.2:
			_dart_t = rng.randf_range(0.25, 0.4)
			lip.z -= 0.5


func _on_bolt() -> void:
	_hide_i = pick_hide(danger)
	_hide_stage = 0
	_look = danger


func _bolt_move(dt: float) -> void:
	if _hide_i < 0:
		_run_to(global_position + (global_position - danger).normalized() * 3.0, def.bolt_speed, dt)
		if state_time > 1.2:
			hide_now()
		return
	if _hide_stage == 0:
		if _run_to(def.hides[_hide_i * 2], def.bolt_speed, dt, 14.0) < 0.3:
			_hide_stage = 1
	elif _run_to(def.hides[_hide_i * 2 + 1], 3.0, dt, 10.0) < 0.12:
		hide_now()


func _on_return() -> void:
	_hide_stage = 2 if _hide_i >= 0 else -1
	_set_mode(Mode.PAUSE, 1.0)


# --- Posing ----------------------------------------------------------------

## The trail point `d` behind the head (world).
func _at(d: float) -> Vector3:
	var f := d / TRAIL_STEP
	var i := int(f)
	if i + 1 >= _trail.size():
		var last := _trail[_trail.size() - 1]
		var dir := (last - _trail[maxi(_trail.size() - 2, 0)]).normalized() if _trail.size() > 1 else global_basis.z
		return last + dir * (d - TRAIL_STEP * (_trail.size() - 1))
	var a := _trail[i]
	var b := _trail[i + 1]
	if i == 0:
		a = global_position
	return a.lerp(b, f - i)


func _animate(dt: float, stale: bool) -> void:
	if stale:
		_reset_trail()
	var inv := global_transform.affine_inverse()
	var yaw := atan2(-global_basis.z.x, -global_basis.z.z)
	_yaw_rate = smooth(_yaw_rate, wrapf(yaw - _yaw_prev, -PI, PI) / maxf(dt, 0.001), 10.0, dt)
	_yaw_prev = yaw
	var go := clampf(speed / 8.0, 0.0, 1.0)
	var pts: Array[Vector3] = []
	for i in SEGS:
		pts.append(inv * _at(_seg_d[i]))
	# Pour: each segment sits on the trail, a travelling wave across it.
	var g := Transform3D.IDENTITY
	var y0 := 0.08 - 0.035 * flat
	for i in SEGS:
		var fwd := (pts[i - 1] - pts[i]) if i > 0 else (pts[0] - pts[1])
		fwd.y = 0.0
		if fwd.length() < 0.0001:
			fwd = Vector3.FORWARD
		var side := fwd.normalized().cross(Vector3.UP)
		var wave := (0.03 * go + 0.006) * sin(_clock * (9.0 + 12.0 * go) - i * 1.1) * (float(i) / SEGS)
		var at := pts[i] + side * wave + Vector3(0, y0, 0)
		var want := Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), at)
		_pose[_b["S%d" % i]] = g.affine_inverse() * want
		g = want
	# Antennae: sweep in turn, point at what it watches, lag a turn.
	var head := gx(_b["S0"])
	var d := head.basis.inverse() * (inv * _look - head.origin)
	var aim := clampf(atan2(-d.x, -d.z), -0.8, 0.8) if state != State.BOLT else 0.0
	for e in 2:
		var sd := -1.0 if e == 0 else 1.0
		var sweep := 0.35 * sin(_clock * 2.6 + e * PI) * (1.0 - go)
		var ty := aim * 0.7 + sweep - _yaw_rate * 0.05 - sd * 0.15 * go
		var tp := 0.12 + 0.25 * (1.0 - go) * (0.5 + 0.5 * sin(_clock * 1.7 + e)) - 0.3 * flat
		if stale:
			_ant[e * 2] = Vector2(ty, 0)
			_ant[e * 2 + 1] = Vector2(tp, 0)
		_ant[e * 2] = spring(_ant[e * 2], ty, 12.0, 0.6, dt)
		_ant[e * 2 + 1] = spring(_ant[e * 2 + 1], tp, 10.0, 0.6, dt)
		var nm := "AL" if e == 0 else "AR"
		put(_b[nm + "1"], Basis(Vector3.UP, _ant[e * 2].x) * Basis(Vector3.RIGHT, _ant[e * 2 + 1].x))
		put(_b[nm + "2"], Basis(Vector3.UP, _ant[e * 2].x * 0.6) * Basis(Vector3.RIGHT, -0.15 + 0.2 * sin(_clock * 3.1 + e)))
	# Tails: trail the turn, whip on a stop, twitch at rest.
	_tail_kick = smooth(_tail_kick, 0.0, 3.0, dt)
	for t in 3:
		for j in 3:
			var k := t * 3 + j
			var ty := -_yaw_rate * 0.04 * (j + 1) + 0.08 * sin(_clock * 4.0 + t * 2.0 + j) * (1.0 - go)
			var tp := -0.5 * _tail_kick * sin(_clock * 18.0 - j) - 0.06 * j * go + 0.25 * flat
			if stale:
				_tail[k] = Vector2(ty, 0)
			_tail[k] = spring(_tail[k], ty, 11.0 - j * 2.0, 0.45, dt)
			put(_b[TAILS[t] + str(j + 1)], Basis(Vector3.UP, _tail[k].x) * Basis(Vector3.RIGHT, tp))

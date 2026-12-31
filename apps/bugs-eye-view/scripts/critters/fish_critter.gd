class_name FishCritter
extends Critter
## Fish plan (critter-motion skill): an S-wave that grows toward the tail,
## faster when it swims faster; fins that trim and scull; never quite still.
## Several fish share ONE skinned mesh (one draw), each fish a root bone of
## its own that swims where it likes.
##
## The TASSELFISH are three fish with curtain-tassel fins that take the
## place of the living room aquarium's sphere fish: they wander in a loose
## school, the fringe of their tails trailing. Curious, they crowd the front
## glass to look at you; scared (the cat comes close, a swat lands near the
## tank), they dart to the back corner and huddle (their signature is the
## fringe that flares and settles as they turn).

const FISH := 3

var speed := PackedFloat32Array()
## Tests and shots.
var turns := 0

var _pos := PackedVector3Array()
var _basis: Array[Basis] = []
var _target := PackedVector3Array()
var _want := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _retarget := PackedFloat32Array()
var _fringe: Array[Vector2] = []
var _yaw_rate := PackedFloat32Array()
var _clock := 0.0
var _hide_i := -1
var _b: Array[Dictionary] = []


func _setup() -> void:
	global_position = def.home
	global_basis = Basis.IDENTITY
	_view_c = Vector3.ZERO
	_view_r = maxf(def.area.size.x, def.area.size.y) * 0.65
	for i in FISH:
		var d := {}
		for n: String in ["", "_T1", "_T2", "_Tail", "_PL", "_PR", "_D"]:
			d[n] = bone("F%d%s" % [i, n])
		_b.append(d)
		var p := random_spot(false)
		_pos.append(p)
		_basis.append(Basis(Vector3.UP, rng.randf() * TAU))
		_target.append(random_spot(false))
		speed.append(1.0)
		_want.append(def.speed * 0.5)
		_phase.append(rng.randf() * TAU)
		_retarget.append(rng.randf_range(1.0, 4.0))
		_yaw_rate.append(0.0)
		_fringe.append(Vector2.ZERO)
		_fringe.append(Vector2.ZERO)


func fish_pos(i: int) -> Vector3:
	return _pos[i]


func fish_fwd(i: int) -> Vector3:
	return -_basis[i].z


# --- Moving ----------------------------------------------------------------

func _think(dt: float) -> void:
	_clock += dt
	var pp := player_pos()
	for i in FISH:
		_retarget[i] -= dt
		var v := def.speed
		match state:
			State.BOLT, State.HIDE:
				var c := def.hides[_hide_i * 2] if _hide_i >= 0 else def.home
				_target[i] = c + Vector3(sin(i * 2.1) * 1.2, sin(i * 1.3) * 0.5, cos(i * 2.1) * 0.6)
				v = def.bolt_speed if state == State.BOLT else 0.6
				if state == State.BOLT and state_time > 1.6:
					hide_now()
			State.CURIOUS:
				var front := Vector3(clampf(pp.x, def.area.position.x + 1.5, def.area.end.x - 1.5) + (i - 1) * 1.8,
					clampf(pp.y, def.area.position.y + 1.0, def.area.end.y - 1.0) + sin(_clock + i) * 0.6, def.area.position.z + 0.6)
				_target[i] = front
				v = def.speed * 0.7
			_:
				if _retarget[i] <= 0.0 or _pos[i].distance_to(_target[i]) < 0.8:
					# A loose school: the next spot stays near the others.
					var c := Vector3.ZERO
					for j in FISH:
						c += _pos[j]
					c /= FISH
					_target[i] = clamp_area(random_spot(false).lerp(c, 0.35))
					_retarget[i] = rng.randf_range(2.5, 6.0)
					_want[i] = def.speed * rng.randf_range(0.4, 1.0)
				v = _want[i]
		_swim(i, v, dt)
	# The node follows the school, so distances (and tests) see it move.
	var mid := Vector3.ZERO
	for i in FISH:
		mid += _pos[i]
	global_position = mid / FISH


func _swim(i: int, v: float, dt: float) -> void:
	var to := _target[i] - _pos[i]
	var dist := to.length()
	var b := _basis[i]
	var fwd := -b.z
	if dist > 0.05:
		var want_dir := to / dist
		want_dir.y = clampf(want_dir.y, -0.45, 0.45)
		var wb := Basis.looking_at(want_dir.normalized(), Vector3.UP)
		var before := atan2(-fwd.x, -fwd.z)
		b = b.slerp(wb, 1.0 - exp(-(3.0 if state != State.BOLT else 9.0) * dt)).orthonormalized()
		var nf := -b.z
		var yr := wrapf(atan2(-nf.x, -nf.z) - before, -PI, PI) / maxf(dt, 0.001)
		if absf(yr) > 1.6 and absf(_yaw_rate[i]) <= 1.6:
			turns += 1
		_yaw_rate[i] = smooth(_yaw_rate[i], yr, 8.0, dt)
	var align := clampf((-b.z).dot(to.normalized()) if dist > 0.05 else 0.0, 0.0, 1.0)
	var want := maxf(v * clampf(dist / 1.5, 0.2, 1.0) * (0.3 + 0.7 * align), 0.35)
	speed[i] = smooth(speed[i], want, 6.0 if want > speed[i] else 3.0, dt)
	_pos[i] = clamp_area(_pos[i] + (-b.z) * speed[i] * dt)
	_basis[i] = b
	_phase[i] += dt * (5.0 + speed[i] * 2.5)


func _on_bolt() -> void:
	_hide_i = pick_hide(danger)


# --- Posing ----------------------------------------------------------------

func _animate(dt: float, stale: bool) -> void:
	var inv := global_transform.affine_inverse()
	for i in FISH:
		var d: Dictionary = _b[i]
		var go := clampf(speed[i] / 3.0, 0.0, 1.0)
		var amp := 0.35 + 0.65 * go
		var ph := _phase[i]
		var bank := clampf(-_yaw_rate[i] * 0.08, -0.35, 0.35)
		var body := _basis[i] * Basis(Vector3.BACK, bank) * Basis(Vector3.UP, -0.05 * amp * sin(ph + 0.6))
		put_xf(d[""], Transform3D(inv.basis * body, inv * _pos[i]))
		put(d["_T1"], Basis(Vector3.UP, 0.12 * amp * sin(ph)))
		put(d["_T2"], Basis(Vector3.UP, 0.24 * amp * sin(ph - 1.0)))
		# The tassel tail: the wave's tip, plus a fringe that lags the turns.
		var fy := 0.4 * amp * sin(ph - 2.0) - _yaw_rate[i] * 0.12
		if stale:
			_fringe[i * 2] = Vector2(fy, 0)
		_fringe[i * 2] = spring(_fringe[i * 2], fy, 7.0, 0.45, dt)
		_fringe[i * 2 + 1] = spring(_fringe[i * 2 + 1], -0.12 * go + 0.06 * sin(_clock * 1.3 + i), 5.0, 0.6, dt)
		put(d["_Tail"], Basis(Vector3.UP, _fringe[i * 2].x) * Basis(Vector3.RIGHT, _fringe[i * 2 + 1].x))
		# Pectoral tassels scull in turn; the dorsal one sways behind.
		var scull := 0.45 * sin(_clock * (3.0 + go * 3.0) + i)
		put(d["_PL"], Basis(Vector3.UP, 0.3 + scull) * Basis(Vector3.BACK, -0.2))
		put(d["_PR"], Basis(Vector3.UP, -0.3 + scull * -1.0) * Basis(Vector3.BACK, 0.2))
		put(d["_D"], Basis(Vector3.UP, -_yaw_rate[i] * 0.06 + 0.1 * sin(ph - 1.5)) * Basis(Vector3.RIGHT, 0.15 * go))

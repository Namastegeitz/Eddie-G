class_name MothCritter
extends Critter
## Moth plan (critter-motion skill): an erratic, looping flight (never two
## laps the same), wings beating with the hindwings a little behind the
## forewings and the outer halves flexing, the body banking into its turns.
## Landed, the wings fold back into a tent and now and then fan open slowly.
##
## The LAMPMOTH circles the living room's floor lamp, more while it is lit;
## it rests on the shade with its pleated wings folded like the shade's own
## pleats (its signature is the slow fan). Curious, it flutters down to
## circle you; scared, it darts up into the shade.
## Reduced motion: slower, smaller wingbeats.

enum Mode { CIRCLE, LAND, REST }

var mode := Mode.CIRCLE
var mode_t := 6.0
var vel := Vector3.ZERO
## Tests and shots.
var flaps := 0.0
var wing_open := 1.0
var fans := 0

var _orbit := 0.0
var _orbit_dir := 1.0
var _clock := 0.0
var _flap := 0.0
var _bank := 0.0
var _rest_i := 0
var _rest_n := Vector3.UP
var _fan := 0.0
var _fan_t := 3.0
var _look := Vector3.ZERO
var _hide_stage := -1
var _hover := Vector3.ZERO
var _clear_t := 0.0
var _ant: Array[Vector2] = []
var _abd := Vector2.ZERO
var _b := {}


func _setup() -> void:
	for n: String in ["Thorax", "Head", "AntL", "AntR", "Abd1", "Abd2", "WFL", "WFL2", "WFR", "WFR2", "WHL", "WHR"]:
		_b[n] = bone(n)
	for i in 4:
		_ant.append(Vector2.ZERO)
	_orbit = rng.randf() * TAU
	_orbit_dir = 1.0 if rng.randf() < 0.5 else -1.0
	global_position = _orbit_point(0.0)
	_view_r = def.size * 0.9
	_view_c = Vector3.ZERO
	_set_mode(Mode.CIRCLE, rng.randf_range(6.0, 12.0))


func _set_mode(m: Mode, t: float) -> void:
	mode = m
	mode_t = t


func _may_look() -> bool:
	return mode == Mode.CIRCLE


func lamp_on() -> bool:
	return HouseClock.is_active(&"reading")


## A point on the loop round the shade, with a moth's wobble. The shade
## (82, 47.5..56.5, -44; radius 7 to 4) stands almost against the wall, so
## the loop runs round its front low and back over its top.
func _orbit_point(t: float) -> Vector3:
	var a := fposmod(_orbit, TAU)
	var p := Vector3(82.0 + 10.5 * cos(a), 50.0, -44.0)
	if a < PI:
		p.z += 9.0 * sin(a)
		p.y += 1.2 * sin(a * 3.0)
	else:
		p.y -= 10.0 * sin(a)
		p.z -= 1.5 * sin(a)
	p.y += 1.2 * sin(t * 0.6) + 0.6 * sin(t * 1.7)
	p += Vector3(sin(t * 2.3), sin(t * 3.1 + 1.0) * 0.6, cos(t * 2.9)) * 0.6
	return clamp_area(p)


## Keeps a flying moth out of the shade: it slides round it instead (it
## only touches the shade to land, and goes inside only to hide).
func _off_shade(p: Vector3) -> Vector3:
	if state == State.HIDE or (state == State.BOLT and _hide_stage == 1) or p.y < 46.8 or p.y > 57.4:
		return p
	var margin := 0.05 if mode == Mode.LAND or mode == Mode.REST else 0.8
	var r := lerpf(7.0, 4.0, clampf((p.y - 47.5) / 9.0, 0.0, 1.0)) + margin
	var q := Vector2(p.x - 82.0, p.z + 44.0)
	if q.length() >= r:
		return p
	q = (q.normalized() if q.length() > 0.01 else Vector2(0, 1)) * r
	return Vector3(82.0 + q.x, p.y, q.y - 44.0)


## Shade normal at a rest spot (the shade narrows upward: 7 -> 4 over 9).
func _shade_normal(p: Vector3) -> Vector3:
	var r := Vector3(p.x - 82.0, 0.0, p.z + 44.0).normalized()
	return (r * 9.0 + Vector3.UP * 3.0).normalized()


# --- Moving ----------------------------------------------------------------

func _think(dt: float) -> void:
	_clock += dt
	var rate := 3.5 if reduced else 9.0
	if mode == Mode.REST and state != State.BOLT and state != State.CURIOUS:
		rate = 0.0
	_flap += TAU * rate * dt
	flaps += rate * dt
	match state:
		State.BOLT:
			_bolt_move(dt)
		State.HIDE:
			vel = Vector3.ZERO
		State.CURIOUS:
			_curious(dt)
		_:
			if _hide_stage == 2:
				_fly_to(def.hides[0] + Vector3(0, -2.0, 4.0), 6.0, dt)
				if state_time > 1.0:
					_hide_stage = -1
			else:
				_routine(dt)
	var want_open := 0.0 if mode == Mode.REST and state == State.ROUTINE else 1.0
	wing_open = smooth(wing_open, want_open, 5.0, dt)


func _fly_to(t: Vector3, vmax: float, dt: float) -> float:
	var to := t - global_position
	var want := to * 3.0
	if want.length() > vmax:
		want = want.normalized() * vmax
	var acc := (want - vel)
	vel = vel.lerp(want, 1.0 - exp(-4.0 * dt))
	global_position = _off_shade(global_position + vel * dt)
	if vel.length() > 0.3:
		var side := (-global_basis.x).dot(acc)
		_bank = smooth(_bank, clampf(side * 0.15, -0.7, 0.7), 4.0, dt)
		var fwd := vel.normalized()
		var up := (Vector3.UP + global_basis.x * _bank).normalized()
		face(fwd, up, 6.0, dt)
	return to.length()


func _routine(dt: float) -> void:
	mode_t -= dt
	match mode:
		Mode.CIRCLE:
			_orbit += _orbit_dir * dt * (0.55 + 0.18 * sin(_clock * 0.4))
			_fly_to(_orbit_point(_clock), 9.0, dt)
			_look = global_position + vel
			if mode_t <= 0.0:
				if rng.randf() < (0.35 if lamp_on() else 0.65) and def.spots.size() > 0:
					_rest_i = rng.randi() % def.spots.size()
					_set_mode(Mode.LAND, 8.0)
				else:
					_orbit_dir = -_orbit_dir if rng.randf() < 0.3 else _orbit_dir
					_set_mode(Mode.CIRCLE, rng.randf_range(5.0, 11.0))
		Mode.LAND:
			var spot := def.spots[_rest_i]
			_rest_n = _shade_normal(spot)
			var near := global_position.distance_to(spot) < 2.0
			var d := _fly_to(spot + _rest_n * (0.1 if near else 1.6), 4.0 if near else 7.0, dt)
			if near and d < 0.15:
				vel = Vector3.ZERO
				_fan_t = rng.randf_range(1.5, 3.0)
				_set_mode(Mode.REST, rng.randf_range(5.0, 12.0) * (0.6 if lamp_on() else 1.4))
			elif mode_t <= 0.0:
				_set_mode(Mode.CIRCLE, 6.0)
		Mode.REST:
			var spot := def.spots[_rest_i]
			global_position = global_position.lerp(spot + _rest_n * 0.2, 1.0 - exp(-8.0 * dt))
			var up_shade := (Vector3.UP - _rest_n * _rest_n.dot(Vector3.UP)).normalized()
			face(up_shade, _rest_n, 6.0, dt)
			_fan_t -= dt
			if _fan_t <= 0.0 and _fan <= 0.0:
				_fan = 1.0
				fans += 1
				_fan_t = rng.randf_range(3.0, 6.0)
			_fan = maxf(_fan - dt / 2.4, 0.0)
			_look = global_position + up_shade * 2.0
			if mode_t <= 0.0:
				vel = _rest_n * 2.0
				_set_mode(Mode.CIRCLE, rng.randf_range(6.0, 12.0))


func _curious(dt: float) -> void:
	var pp := player_pos()
	_look = pp
	_clear_t -= dt
	if _clear_t <= 0.0:
		_clear_t = 0.5
		var a := _clock * 0.9
		_hover = pp + Vector3(cos(a) * 4.0, 5.0 + sin(_clock * 1.3), sin(a) * 4.0)
		if not _clear(global_position, _hover):
			set_state(State.ROUTINE)
			_curious_cool = 8.0
			_set_mode(Mode.CIRCLE, 6.0)
			return
	if mode == Mode.REST:
		vel = _rest_n * 2.0
		_set_mode(Mode.CIRCLE, 6.0)
	var a2 := _clock * 0.9
	var hover := pp + Vector3(cos(a2) * 4.0, 5.0 + sin(_clock * 1.3), sin(a2) * 4.0)
	if pp.distance_to(global_position) < def.shy_radius:
		hover = global_position + (global_position - pp).normalized() * 3.0 + Vector3.UP * 2.0
	_fly_to(clamp_area(hover), 5.0, dt)


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") is CharacterBody3D


func _on_bolt() -> void:
	_hide_stage = 0
	if mode == Mode.REST:
		vel = _rest_n * 3.0
	_set_mode(Mode.CIRCLE, 6.0)


func _bolt_move(dt: float) -> void:
	if def.hides.size() < 2:
		_fly_to(global_position + (global_position - danger).normalized() * 6.0, def.bolt_speed, dt)
		if state_time > 1.2:
			hide_now()
		return
	var entry := def.hides[0]
	var inside := def.hides[1]
	if _hide_stage == 0:
		if _fly_to(entry, def.bolt_speed, dt) < 0.8:
			_hide_stage = 1
	elif _fly_to(inside, 6.0, dt) < 0.4:
		hide_now()
		_visual.visible = false


func _on_return() -> void:
	_visual.visible = true
	global_position = def.hides[0] if def.hides.size() > 0 else global_position
	vel = Vector3(0, -2.0, 2.0)
	_hide_stage = 2
	_set_mode(Mode.CIRCLE, 6.0)


# --- Posing ----------------------------------------------------------------

func _animate(dt: float, _stale: bool) -> void:
	var open := wing_open
	var amp := (0.45 if reduced else 0.95) * open
	var f := sin(_flap) * amp
	var fh := sin(_flap - 0.75) * amp * 0.9
	var fan := sin(clampf(_fan, 0.0, 1.0) * PI) * 0.6
	var fold := (1.0 - open) * (1.0 - fan)
	# Folded flat against the shade, not drooping into it.
	var droop := 0.08 * fold
	for e in 2:
		var sd := -1.0 if e == 0 else 1.0
		var yaw := 1.3 * fold * -sd
		var nm := "L" if e == 0 else "R"
		put(_b["WF" + nm], Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, (f - droop) * sd))
		put(_b["WF" + nm + "2"], Basis(Vector3.BACK, (sin(_flap - 0.5) * amp * 0.3 - 0.35 * fold) * sd))
		put(_b["WH" + nm], Basis(Vector3.UP, yaw * 1.05) * Basis(Vector3.BACK, (fh - droop * 1.1) * sd))
	# The body: a bob against the wingbeat, the abdomen trailing.
	var lift := -sin(_flap) * 0.03 * open
	put(_b["Thorax"], Basis(Vector3.RIGHT, -0.12 * open), Vector3(0, lift, 0))
	_abd = spring(_abd, -cos(_flap) * 0.12 * open + 0.05 * sin(_clock * 1.1), 9.0, 0.5, dt)
	put(_b["Abd1"], Basis(Vector3.RIGHT, _abd.x))
	put(_b["Abd2"], Basis(Vector3.RIGHT, _abd.x * 0.8))
	# Head and feathered antennae toward what it watches.
	var th := gx(_b["Thorax"])
	var d := th.basis.inverse() * (global_transform.affine_inverse() * _look - th.origin)
	var yaw_h := clampf(atan2(-d.x, -d.z), -0.6, 0.6) if d.length() > 0.2 else 0.0
	put(_b["Head"], Basis(Vector3.UP, yaw_h))
	for e in 2:
		var sd := -1.0 if e == 0 else 1.0
		var ty := yaw_h * 0.5 + 0.12 * sin(_clock * 2.2 + e * 1.7)
		var tp := 0.25 * vel.length() / 8.0 + 0.1 * sin(_clock * 1.6 + e)
		_ant[e * 2] = spring(_ant[e * 2], ty, 9.0, 0.5, dt)
		_ant[e * 2 + 1] = spring(_ant[e * 2 + 1], tp, 9.0, 0.5, dt)
		put(_b["Ant" + ("L" if e == 0 else "R")], Basis(Vector3.UP, _ant[e * 2].x - sd * 0.05) * Basis(Vector3.RIGHT, -_ant[e * 2 + 1].x))

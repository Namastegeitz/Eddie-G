class_name PetRig
extends RefCounted
## Motor v2 for the cat, the dog and the puppy (run 4, phase 3, critter-motion
## skill). `Pet.motor_v2`, Medium and up; Low and the flag off keep the run-3
## body and its pose exactly as before.
##
## The run-3 pose (Pet.pose_body) still runs every frame and still poses the
## old pivots. Here it is the intent - where the head looks, how the ears and
## tail sit, how the legs fold to sit, lie, groom, scratch, stretch, dig and
## drink, the crouch - so every test and every line of code that reads those
## pivots keeps working. This rig turns that intent into the one skinned body
## (PetBody) and adds what the old pose could not:
##   - paws planted on the floor, the gait driven by distance travelled (each
##     hip's own travel, spin included, so turning on the spot steps): a
##     four-beat walk, a diagonal trot, and at a run a bound with the spine
##     flexing and extending; stride first, then rate;
##   - shoulder blades that rise under the fur as a front leg takes weight
##     (most when the cat stalks low), paws that spread when loaded and curl
##     in the air, the hind paws treading;
##   - a head that leads and stays level while the body bobs, ears, jaw,
##     whiskers and a five-joint tail that arrive late on springs, ribs that
##     breathe, a jaw for every bark, meow, hiss, growl, yelp and lap, a yawn
##     on waking;
##   - the cat's wiggle before a pounce, the dog's shake travelling nose to
##     tail with its skin and floppy ears lagging, the puppy overshooting its
##     turns and now and then tripping over its own front feet.
## Attack timing and the warning tells (the crouch, the squash, the ring, the
## sound) are Pet's and are untouched; nothing here changes where the pet is,
## how fast it moves or what it can do. Motor cards: docs/creatures/.

class Leg:
	var front := true
	var side := 1.0
	var parent := 0
	var up := 0
	var lo := 0
	var me := 0
	var pa := 0
	var off_up := Vector3.ZERO
	var off_lo := Vector3.ZERO
	var off_me := Vector3.ZERO
	var off_pa := Vector3.ZERO
	var l1 := 1.0
	var l2 := 1.0
	var l3 := 1.0
	## Rest (skeleton space): hip joint, ball of the paw, segment directions,
	## the leg plane's normal, the knee's pole (front elbows point back, hind
	## stifles forward).
	var hip_rest := Vector3.ZERO
	var home := Vector3.ZERO
	var meta_rest := Vector3.UP
	var f1 := Basis.IDENTITY
	var f2 := Basis.IDENTITY
	var f3 := Basis.IDENTITY
	var pole := Vector3.BACK
	var swing_rest := 0.0
	# Gait state (world).
	var planted := Vector3.ZERO
	var fwd := Vector3.FORWARD
	var swinging := false
	var s := 0.0
	var sf := 0.4
	var lift_from := Vector3.ZERO
	var cool := true
	var foot_w := Vector3.ZERO
	var hip_prev := Vector3.ZERO
	var hip_vel := Vector3.ZERO
	var weight := Vector2.ZERO
	var fk := Vector2.ZERO
	var swing_ang := 0.0
	var scap_lift := Vector2.ZERO
	var overreach := 0.0
	var trip := false
	## Seconds left with no corrective step (a stumble stays put a moment).
	var hold := 0.0

const WALK := [0.25, 0.75, 0.0, 0.5]
const TROT := [0.5, 1.0, 0.0, 0.5]
const BOUND := [0.5, 0.6, 0.0, 0.1]
const TAIL_HZ := [9.0, 7.5, 6.2, 5.2, 4.4]

var pet: Pet
var sk: Skeleton3D
var body: MeshInstance3D
var kind := "dog"
var k := 1.0
## Off for tests and shots that need every frame posed.
var lod := true
var on := false
var _ok := true
var _seeded := false
var _check := 0.0
var _acc := 0.0
var _v1: Array[GeometryInstance3D] = []
var _n := 0
var _par := PackedInt32Array()
var _off: Array[Vector3] = []
var _pose: Array[Transform3D] = []
var _g: Array[Transform3D] = []
var legs: Array[Leg] = []
var _spine := 0
var _chest := 0
var _hips := 0
var _neck := 0
var _head := 0
var _jaw := 0
var _tongue := 0
var _scap: Array[int] = []
var _ears: Array[int] = []
var _ears2: Array[int] = []
var _lids: Array[int] = []
var _lid_ax: Array[Vector3] = []
var _whisk: Array[int] = []
var _tail: Array[int] = []
var _ball_h := 0.4
var _leg_len := 5.0
var _lid_open := 2.3
var _rng := RandomNumberGenerator.new()

## Gait phase (cycles), smoothed speed (u/s), blends toward trot and bound.
var phase := 0.0
var _speed := 0.0
var _gt := 0.0
var _gb := 0.0
var _settle := 0.0
var _fwd_speed := 0.0
var _accel := 0.0
var _yaw_rate := 0.0
var _last_fwd := Vector3.ZERO
var _t := 0.0
## Springs: [value, velocity].
var _pitch := Vector2.ZERO
var _roll := Vector2.ZERO
var _lift := Vector2.ZERO
var _drop := Vector2.ZERO
var _yaw_lag := Vector2.ZERO
var _air := Vector2.ZERO
var _was_air := false
var _wig := Vector2.ZERO
var _jaw_s := Vector2.ZERO
var _tongue_s := Vector2.ZERO
var _blink := Vector2.ZERO
var _ear_s: Array[Vector4] = []
var _flap: Array[Vector4] = []
var _whisk_s := Vector2.ZERO
var _tail_s: Array[Vector4] = []
var _stalk := Vector2.ZERO
## Habit pose (sit, lie, stretch, drink, dig, groom, scratch): its blend and
## which one.
var _hab := Vector2.ZERO
var _hab_kind: StringName = &""
var _swell := 1.0
var _tongue_want := false
var _blink_want := false
var _was_sleeping := false
var _yawn := 0.0
var _trip_t := 0.0
var _trip_cd := 6.0
var _shake := 0.0
var _flinch := 0.0
var _reduced := false
var _head_prev := Basis.IDENTITY
## Measured for the tests: the body's flex, the cat's hip wiggle, the head's
## pitch in the world, and how far the puppy's body lags its heading.
var spine_flex := 0.0
var hip_wiggle := 0.0
var head_world_pitch := 0.0
var yaw_lag := 0.0
var trips := 0


func _init(p: Pet) -> void:
	pet = p
	var v := p._visual
	sk = v.get_node("Skeleton") as Skeleton3D
	body = sk.get_node("Body") as MeshInstance3D
	var anchor := v.get_node_or_null("Skin") as SkinAnchor
	if anchor and anchor.has_model_file():
		# (A hero model, when one is dropped in, replaces both bodies.)
		_ok = false
		return
	for g in v.find_children("*", "GeometryInstance3D", true, false):
		if not sk.is_ancestor_of(g):
			_v1.append(g)
	var meta: Dictionary = sk.get_meta(&"pet_motor", {})
	kind = String(meta.get("kind", "dog"))
	k = float(meta.get("k", 1.0))
	_ball_h = float(meta.get("ball_h", 0.4))
	_lid_open = float(meta.get("lid_open", 2.3))
	_n = sk.get_bone_count()
	var rest_g: Array[Transform3D] = []
	for i in _n:
		_par.append(sk.get_bone_parent(i))
		var r := sk.get_bone_rest(i)
		_off.append(r.origin)
		_pose.append(r)
		var g := r if _par[i] < 0 else rest_g[_par[i]] * r
		rest_g.append(g)
		_g.append(g)
	_spine = sk.find_bone("Spine")
	_chest = sk.find_bone("Chest")
	_hips = sk.find_bone("Hips")
	_neck = sk.find_bone("Neck")
	_head = sk.find_bone("Head")
	_jaw = sk.find_bone("Jaw")
	_tongue = sk.find_bone("Tongue")
	var names := ["FL", "FR", "HL", "HR"]
	for i in 4:
		var ln: String = names[i]
		var L := Leg.new()
		L.front = ln.begins_with("F")
		L.side = -1.0 if ln.ends_with("L") else 1.0
		L.up = sk.find_bone(ln + "_Upper")
		L.lo = sk.find_bone(ln + "_Lower")
		L.me = sk.find_bone(ln + "_Meta")
		L.pa = sk.find_bone(ln + "_Paw")
		L.parent = _par[L.up]
		L.off_up = _off[L.up]
		L.off_lo = _off[L.lo]
		L.off_me = _off[L.me]
		L.off_pa = _off[L.pa]
		L.l1 = L.off_lo.length()
		L.l2 = L.off_me.length()
		L.l3 = L.off_pa.length()
		L.hip_rest = rest_g[L.up].origin
		L.home = rest_g[L.pa].origin
		var wr := rest_g[L.me].origin
		var kr := rest_g[L.lo].origin
		L.meta_rest = (wr - L.home).normalized()
		L.pole = Vector3(0, 0, 1) if L.front else Vector3(0, 0, -1)
		var dr := (wr - L.hip_rest).normalized()
		var n := _plane_n(dr, L.pole)
		L.f1 = _frame(kr - L.hip_rest, n)
		L.f2 = _frame(wr - kr, n)
		L.f3 = _frame(L.home - wr, n)
		L.swing_rest = atan2(-dr.z, -dr.y)
		legs.append(L)
		if L.front:
			_scap.append(L.parent)
	_leg_len = 0.0
	for L in legs:
		_leg_len += (L.l1 + L.l2 + L.l3) * 0.25
	for e in ["L", "R"]:
		var a := sk.find_bone("Ear" + e)
		if a >= 0:
			_ears.append(a)
			_ear_s.append(Vector4.ZERO)
		var b := sk.find_bone("Ear" + e + "2")
		if b >= 0:
			_ears2.append(b)
			_flap.append(Vector4.ZERO)
		var l := sk.find_bone("Lid" + e)
		if l >= 0:
			_lids.append(l)
			var side := -1.0 if e == "L" else 1.0
			var gaze := Vector3(side * float(meta.get("eye_out", 0.4)), 0.05, -1.0).normalized()
			_lid_ax.append(Vector3.UP.cross(gaze).normalized())
		var w := sk.find_bone("Whisker" + e)
		if w >= 0:
			_whisk.append(w)
	for i in 5:
		var t := sk.find_bone("Tail%d" % (i + 1))
		if t >= 0:
			_tail.append(t)
			_tail_s.append(Vector4.ZERO)
	_rng.randomize()
	_trip_cd = _rng.randf_range(5.0, 12.0)
	p.stunned.connect(func(_who: Threat) -> void: flinch())


func _plane_n(d: Vector3, pole: Vector3) -> Vector3:
	var perp := (pole - d * pole.dot(d)).normalized()
	return d.cross(perp).normalized()


## A frame with +Y along `d` and +X along `n` (made perpendicular).
func _frame(d: Vector3, n: Vector3) -> Basis:
	var y := d.normalized()
	var x := (n - y * n.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## A damped spring, implicit (stable at any frame time).
static func _spring(s: Vector2, target: float, hz: float, zeta: float, dt: float) -> Vector2:
	var w := TAU * hz
	var v := (s.y - dt * w * w * (s.x - target)) / (1.0 + 2.0 * zeta * w * dt + dt * dt * w * w)
	return Vector2(s.x + v * dt, v)


func is_v2() -> bool:
	return on


## Startle (stunned, dazzled): the body drops, the ears pin back, the tail
## tucks, then everything overshoots and settles.
func flinch() -> void:
	if not on:
		return
	_flinch = 0.6
	_drop.y -= 3.0 * k
	_pitch.y += 1.5


func _set_on(want: bool) -> void:
	if want == on and _seeded:
		return
	_seeded = true
	on = want and _ok
	body.visible = on
	for g in _v1:
		if is_instance_valid(g):
			g.visible = not on
	if on:
		_plant_all()


func _xf() -> Transform3D:
	return pet.get_global_transform_interpolated() * pet._visual.transform


func _plant_all() -> void:
	if not pet.is_inside_tree():
		return
	var bx := pet.get_global_transform_interpolated()
	var xf := _xf()
	var up_w := bx.basis.y.normalized()
	for L in legs:
		L.planted = _floor_pt(xf * L.home, bx.origin, up_w)
		L.foot_w = L.planted
		L.swinging = false
		L.cool = true
		L.fwd = -bx.basis.z.normalized()
		L.hip_prev = xf * L.hip_rest
		L.hip_vel = Vector3.ZERO
	_last_fwd = -bx.basis.z.normalized()


static func _floor_pt(p: Vector3, o: Vector3, up: Vector3) -> Vector3:
	return p - up * (p - o).dot(up)


## Called by Pet after its own pose every frame it is drawn.
func update(delta: float) -> void:
	if not _ok:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_set_on(Pet.motor_v2 and GameManager.quality_at_least("medium"))
	if not on:
		return
	var v := pet._visual
	# The run-3 pose is the intent; its own parts stay hidden.
	if pet._tongue:
		_tongue_want = pet._tongue.visible
		pet._tongue.visible = false
	_blink_want = pet._lids != null and pet._lids.visible
	# The ribs breathe, not the whole animal; the shake travels along the
	# body instead of rolling it stiffly.
	_swell = v.scale.x
	v.scale.x = 1.0
	v.scale.z = 1.0
	if pet.idle_act == &"shake":
		_shake = clampf(pet._act_left / 1.2, 0.2, 1.0)
		v.rotation.z = 0.0
	else:
		_shake = 0.0
	_acc += delta
	if lod and not _due():
		return
	var dt := clampf(_acc, 0.0001, 0.1)
	_acc = 0.0
	_pose_all(dt)


## Full rate near the camera, half and a third further out, nothing off screen.
func _due() -> bool:
	var cam := pet.get_viewport().get_camera_3d()
	if cam == null:
		return true
	var c := pet.global_position + Vector3.UP * 5.0 * k
	var r := 15.0 * k
	for pl: Plane in cam.get_frustum():
		if pl.distance_to(c) > r:
			return false
	var d := cam.global_position.distance_to(c)
	var every := 1 if d < 70.0 else (2 if d < 160.0 else 3)
	return every == 1 or (Engine.get_process_frames() + pet.get_instance_id()) % every == 0


func _put(i: int, local: Transform3D) -> void:
	_pose[i] = local
	_g[i] = _g[_par[i]] * local if _par[i] >= 0 else local


## A child's local transform for a wanted global basis (removes any scale the
## parent carries, such as the breathing chest).
func _local(i: int, global_basis: Basis) -> Transform3D:
	return Transform3D(_g[_par[i]].basis.inverse() * global_basis, _off[i])


func _pose_all(dt: float) -> void:
	_t += dt
	var v := pet._visual
	var bx := pet.get_global_transform_interpolated()
	var xf := bx * v.transform
	var inv := xf.affine_inverse()
	var up_w := bx.basis.y.normalized()
	var fwd_w := -bx.basis.z.normalized()
	var floor_o := bx.origin
	var up_l := (inv.basis * up_w).normalized()
	var sy := xf.basis.y.length()
	var bh := _ball_h * sy
	_reduced = not bool(SaveSystem.get_setting("screen_shake", true))

	# --- Travel, speed, turn rate -------------------------------------------------------
	var dmax := 0.0
	for L in legs:
		var hw := xf * L.hip_rest
		var d := hw - L.hip_prev
		d -= up_w * d.dot(up_w)
		if d.length() > 3.0 * k:
			_plant_all()
			return
		L.hip_vel = L.hip_vel.lerp(d / dt, 1.0 - exp(-12.0 * dt))
		dmax = maxf(dmax, d.length())
		L.hip_prev = hw
	_speed = lerpf(_speed, dmax / dt, 1.0 - exp(-10.0 * dt))
	var vflat := pet.velocity - up_w * pet.velocity.dot(up_w)
	var fs := vflat.dot(fwd_w)
	_accel = lerpf(_accel, (fs - _fwd_speed) / dt, 1.0 - exp(-8.0 * dt))
	_fwd_speed = fs
	var yr := 0.0
	var dyaw := 0.0
	if _last_fwd != Vector3.ZERO:
		dyaw = _last_fwd.signed_angle_to(fwd_w, up_w)
		yr = dyaw / dt
	_yaw_rate = lerpf(_yaw_rate, yr, 1.0 - exp(-10.0 * dt))
	_last_fwd = fwd_w

	# --- What the pet is doing ---------------------------------------------------------------
	var leaping := pet._pounce == Pet.Pounce.LEAP or pet._perch_state == 2 or pet._perch_state == 4
	var leap_u := 0.0
	if pet._pounce == Pet.Pounce.LEAP:
		leap_u = clampf(pet._pounce_t / maxf(pet.leap_time, 0.01), 0.0, 1.0)
	elif pet._perch_state == 2 or pet._perch_state == 4:
		leap_u = clampf(pet._perch_t / 0.5, 0.0, 1.0)
	_air = _spring(_air, 1.0 if leaping else 0.0, 7.0, 0.8, dt)
	if _was_air and not leaping:
		# Landing: front paws first, the body sinks into it.
		_drop.y -= 2.2 * k
		_pitch.y -= 0.8
		for L in legs:
			L.swinging = false
			L.planted = _floor_pt(L.foot_w, floor_o, up_w)
	_was_air = leaping
	var stalking := pet.mood == Pet.Mood.ALERT and not pet.barks and pet.alert.state == AlertState.SEARCHING
	var windup := pet._pounce == Pet.Pounce.WINDUP
	_stalk = _spring(_stalk, 1.0 if (stalking or windup) and not pet.barks else 0.0, 2.5, 1.0, dt)
	# The run-3 crouch: 1 when stalking or winding up, 1.8 lying down.
	var crouch := clampf(-v.position.y / maxf(1.5 * pet.scale.x, 0.001), 0.0, 2.0)
	if pet.sleeping and not _was_sleeping:
		_yawn = 0.0
	if _was_sleeping and not pet.sleeping:
		_yawn = 1.7
	_was_sleeping = pet.sleeping
	_yawn = maxf(_yawn - dt, 0.0)
	_flinch = maxf(_flinch - dt, 0.0)

	# --- Gait: stride first, then rate ------------------------------------------------------
	var chase := maxf(pet.config.chase_speed * pet.speed_mult(), 1.0)
	var r := _speed / chase
	var tw := smoothstep(0.5, 0.62, r)
	var bw := smoothstep(0.78, 0.9, r)
	if stalking:
		tw = 0.0
		bw = 0.0
	_gt = lerpf(_gt, tw, 1.0 - exp(-4.0 * dt))
	_gb = lerpf(_gb, bw, 1.0 - exp(-4.0 * dt))
	var duty := lerpf(lerpf(0.78 if stalking else 0.7, 0.5, _gt), 0.36, _gb)
	var swing_frac := 1.0 - duty
	var stride := _leg_len * (0.55 + 0.5 * clampf(r, 0.0, 1.2))
	if _speed > 0.1:
		stride = minf(stride, _speed / lerpf(0.85, lerpf(1.8, 1.4, _gb), clampf(r, 0.0, 1.0)))
	stride = maxf(stride, 0.3 * _leg_len)
	stride = minf(stride, 0.95 * _leg_len / duty)
	if _speed / stride > 3.5:
		stride = _speed / 3.5
	var dphi := dmax / stride
	var stopped := _speed < 0.6
	if stopped:
		if _settle > 0.0:
			var add := maxf(dphi, 1.6 * dt)
			dphi = add
			_settle -= add
	else:
		_settle = 1.05
	phase += dphi

	# --- Body: weight on springs ------------------------------------------------------------
	var gk := clampf(_speed / chase, 0.0, 1.0)
	var walk_bob := -0.05 * _leg_len * gk * (0.5 - 0.5 * cos(phase * TAU * 2.0)) * (1.0 - _gb)
	var bound_bob := 0.07 * _leg_len * _gb * sin(phase * TAU - 0.6)
	var flex := (0.32 * _gb + 0.03 * _gt * (1.0 - _gb)) * cos(TAU * (phase - swing_frac * 0.5))
	if leaping:
		# Reaching out in the air, gathering to land.
		flex = lerpf(-0.18, 0.12, leap_u)
	spine_flex = flex
	_pitch = _spring(_pitch, clampf(-0.012 * _accel, -0.12, 0.12) - 0.05 * _gb * sin(phase * TAU), 2.6, 0.5, dt)
	var lean := clampf(0.035 * _yaw_rate * clampf(_speed / 6.0, 0.0, 1.0), -0.14, 0.14)
	_roll = _spring(_roll, lean, 2.5, 0.6, dt)
	_lift = _spring(_lift, walk_bob + bound_bob, 5.0, 0.7, dt)
	var over := 0.0
	for L in legs:
		if not L.swinging and L.fk.x < 0.5:
			over = maxf(over, L.overreach)
	# A planted leg at full stretch pulls the body down to it at once.
	_drop = _spring(_drop, -over * 1.6 - (0.12 * k if _flinch > 0.0 else 0.0), 8.0 if over > 0.0 else 4.0, 0.7, dt)
	# The puppy's body swings on past each turn and has to come back.
	var lag_k := 1.0 if kind == "puppy" else 0.35
	_yaw_lag.x -= dyaw * lag_k
	_yaw_lag = _spring(_yaw_lag, 0.0, 2.2 if kind == "puppy" else 4.0, 0.28 if kind == "puppy" else 0.8, dt)
	_yaw_lag.x = clampf(_yaw_lag.x, -0.45, 0.45)
	yaw_lag = _yaw_lag.x
	# The cat's wiggle before the pounce (visual only; the wind-up is Pet's).
	_wig = _spring(_wig, 1.0 if windup and not pet.barks and pet._pounce_t > 0.12 else 0.0, 6.0, 0.9, dt)
	var wig_hz := 2.2 if _reduced else 4.5
	var wig := _wig.x * sin(_t * TAU * wig_hz)
	hip_wiggle = wig
	# The puppy trips now and then at a run or a hard turn.
	if kind == "puppy":
		_trip_cd -= dt
		_trip_t = maxf(_trip_t - dt, 0.0)
		if _trip_cd <= 0.0 and _trip_t <= 0.0 and r > 0.6 and not leaping:
			_trip_cd = _rng.randf_range(8.0, 16.0)
			if absf(_yaw_rate) > 1.2 or _rng.randf() < 0.7:
				start_trip()
	var tripping := _trip_t > 0.0
	# The shake: a wave from the head down to the tail.
	var sw := (17.0 if _reduced else 34.0)
	var sa := 0.42 * _shake
	var roll_head := sa * sin(_t * sw)
	var roll_chest := sa * 0.8 * sin(_t * sw - 0.7)
	var roll_hips := sa * 0.6 * sin(_t * sw - 1.4)

	# Habits: the body takes its own pose (rump down to sit, belly down to
	# lie, chest down to stretch or drink), in place of the run-3 body tilt.
	var hab := _habit_name()
	if hab != &"":
		_hab_kind = hab
	_hab = _spring(_hab, 1.0 if hab != &"" else 0.0, 2.0, 1.0, dt)
	var habw := clampf(_hab.x, 0.0, 1.0)
	var hab_body := Transform3D.IDENTITY
	var body_c := Transform3D.IDENTITY
	if habw > 0.001:
		hab_body = _habit_body(_hab_kind)
		var vt := v.transform
		var want := Transform3D(hab_body.basis * Basis.from_scale(vt.basis.get_scale()), hab_body.origin)
		body_c = vt.affine_inverse() * vt.interpolate_with(want, habw)
	var bend := clampf(_yaw_rate * 0.1, -0.25, 0.25) * clampf(_speed / 3.0, 0.3, 1.0)
	_put(_spine, body_c * Transform3D(Basis.from_euler(Vector3(_pitch.x, _yaw_lag.x, _roll.x)),
		_off[_spine] + Vector3(0, _lift.x + _drop.x - 0.035 * _leg_len, 0)))
	var breath := (_swell - 1.0) * 1.8
	_put(_chest, Transform3D(Basis.from_euler(Vector3(-flex * 0.55, bend * 0.55, roll_chest)) * Basis.from_scale(Vector3(1.0 + breath, 1.0 + breath * 1.2, 1.0)), _off[_chest]))
	_put(_hips, Transform3D(Basis.from_euler(Vector3(flex * 0.6, -bend * 0.5 + wig * 0.13, roll_hips + wig * 0.06)), _off[_hips]))
	for i in _scap.size():
		var L := legs[i]
		var want := (0.08 + 0.26 * clampf(crouch, 0.0, 1.0)) * k * (1.0 if not L.swinging and L.fk.x < 0.5 else 0.25)
		L.scap_lift = _spring(L.scap_lift, want, 5.0, 0.7, dt)
		var sb := _scap[i]
		var sl := Transform3D(Basis(Vector3.RIGHT, 0.4 * L.swing_ang), _off[sb] + Vector3(0, L.scap_lift.x, 0))
		_pose[sb] = sl
		_g[sb] = _g[_par[sb]] * Transform3D(_g[_par[sb]].basis.inverse() * (_g[_par[sb]].basis.orthonormalized() * sl.basis), sl.origin)
		_pose[sb] = Transform3D(_g[_par[sb]].basis.inverse() * _g[sb].basis, sl.origin)

	# --- Legs ----------------------------------------------------------------------------
	var lead_len := duty * stride * 0.5 + 0.14 * _leg_len * _gb
	var lift_h := _leg_len * lerpf(lerpf(0.1, 0.16, _gt), 0.22, _gb) * sy
	if kind == "puppy":
		lift_h *= 1.25
	for i in 4:
		var L := legs[i]
		var home_f := _floor_pt(xf * L.home, floor_o, up_w)
		# Placed by a habit, or standing on its own feet.
		L.fk = Vector2(habw, 0.0)
		var off := lerpf(lerpf(float(WALK[i]), float(TROT[i]), _gt), float(BOUND[i]), _gb)
		var p := fposmod(phase + off, 1.0)
		var in_win := p < swing_frac
		var ball_w: Vector3
		var curl := 0.0
		var tilt := 0.0
		# Gait.
		var hv := L.hip_vel
		var spd := hv.length()
		var lead := Vector3.ZERO
		if spd > 0.3:
			lead = hv / spd * lead_len * clampf(spd / 1.5, 0.0, 1.0)
		var target_f := home_f + lead
		if not L.swinging:
			# A planted paw keeps its spot on the floor but follows the
			# floor's height (landing, a rug, a step).
			L.planted = _floor_pt(L.planted, floor_o, up_w)
		if L.trip:
			# The paw lands across in front of the other one.
			target_f = home_f - xf.basis.x.normalized() * L.side * 1.5 * absf(L.home.x) * xf.basis.x.length() - fwd_w * 0.15 * _leg_len
		if L.swinging:
			L.s += maxf(dphi / L.sf, dt / 0.45)
			if L.s >= 1.0:
				L.swinging = false
				L.planted = _floor_pt(target_f, floor_o, up_w)
				# Landed inside its own lift window: stay down until it passes.
				if in_win:
					L.cool = false
				L.fwd = fwd_w
				if L.trip:
					L.trip = false
					L.hold = 0.3
					_drop.y -= 2.4 * k
					_pitch.y += 1.6
		elif in_win and L.cool:
			L.cool = false
			if not (stopped and L.planted.distance_to(target_f) < 0.08 * _leg_len):
				_lift_off(L, swing_frac)
		elif not in_win:
			L.cool = true
		L.hold = maxf(L.hold - dt, 0.0)
		if not L.swinging and L.fk.x < 0.5 and _air.x < 0.5 and L.hold <= 0.0:
			var hip_w := xf * (_g[L.parent] * L.off_up - (_g[_chest].basis * Vector3(0, L.scap_lift.x, 0) if L.front else Vector3.ZERO))
			var reach := (L.l1 + L.l2 + L.l3) * 1.02 * sy
			if (L.planted + up_w * bh).distance_to(hip_w) > reach or L.planted.distance_to(home_f) > stride * 0.8 + 0.3 * _leg_len \
					or L.overreach > 0.03 * _leg_len:
				# An early step lands when this leg's own stance would start, so
				# the gait stays in step; too early for that, a quick step.
				var rem := fposmod(swing_frac - p, 1.0)
				_lift_off(L, rem if rem <= swing_frac * 1.35 else clampf(1.0 - p - 0.02, 0.1, 0.25))
		if L.swinging:
			var e := L.s * L.s * (3.0 - 2.0 * L.s)
			var pos := L.lift_from.lerp(_floor_pt(target_f, floor_o, up_w), e)
			ball_w = pos + up_w * (bh + lift_h * sin(PI * L.s))
			curl = (-1.1 if L.front else -0.6) * sin(PI * L.s)
			tilt = (-1.2 if L.front else -0.45) * sin(PI * L.s)
			L.fwd = L.fwd.slerp(fwd_w, clampf(dt * 8.0, 0.0, 1.0))
		else:
			ball_w = L.planted + up_w * bh
			if not L.front and _wig.x > 0.01:
				# Treading: the back paws knead in turn before the leap.
				ball_w += up_w * 0.09 * _leg_len * sy * _wig.x * maxf(0.0, sin(_t * TAU * wig_hz * 0.5 + (0.0 if L.side > 0.0 else PI)))
		if L.fk.x > 0.001:
			ball_w = ball_w.lerp(bx * _habit_paw(_hab_kind, i, L, hab_body, v.transform), L.fk.x)
			curl = lerpf(curl, 0.0, L.fk.x)
			tilt = lerpf(tilt, 0.0, L.fk.x)
		if _air.x > 0.001:
			var rise := 1.0 - smoothstep(0.35, 0.75, leap_u)
			var reach_v := Vector3(0, 0.3 * _leg_len, -0.38 * _leg_len) if L.front else Vector3(0, 0.32 * _leg_len, 0.48 * _leg_len)
			var land_v := Vector3(0, 0.08 * _leg_len, -0.3 * _leg_len) if L.front else Vector3(0, 0.42 * _leg_len, 0.08 * _leg_len)
			var air_l := L.home + reach_v.lerp(land_v, 1.0 - rise)
			ball_w = ball_w.lerp(xf * air_l, _air.x)
			curl = lerpf(curl, -0.5 if L.front else -0.8, _air.x)
		if L.fk.x > 0.01 or _air.x > 0.01:
			L.swinging = false
			L.planted = _floor_pt(ball_w, floor_o, up_w)
			L.fwd = fwd_w
		var loaded := 1.0 if not L.swinging and L.fk.x < 0.5 and _air.x < 0.5 else 0.0
		L.weight = _spring(L.weight, loaded, 6.0, 0.5, dt)
		L.foot_w = ball_w
		_solve(L, inv * ball_w, (inv.basis * L.fwd), up_l, curl, tilt)

	# --- Head, neck, jaw, tongue, eyes, ears, whiskers ------------------------------------
	_upper(dt, xf, up_l, stalking, windup, roll_head, tripping)

	# --- Tail ------------------------------------------------------------------------------
	_tail_pose(dt, roll_hips)

	for i in range(1, _n):
		sk.set_bone_pose(i, _pose[i])


## Which habit pose the pet is in, if any.
func _habit_name() -> StringName:
	if pet.sleeping or pet.mood == Pet.Mood.SLEEP:
		return &"lie"
	if pet.idle_act in [&"sit", &"groom", &"scratch", &"lie", &"stretch", &"drink", &"dig"]:
		return pet.idle_act
	return &""


## The body's place for a habit (pet space): turned about the hind hips and
## lowered.
func _habit_body(h: StringName) -> Transform3D:
	var hip := Vector3(0, legs[2].hip_rest.y, legs[2].hip_rest.z)
	var a := 0.0
	var drop := 0.0
	match h:
		&"sit", &"groom", &"scratch":
			a = 0.62
			drop = 0.5 * hip.y
		&"lie":
			drop = 0.6 * hip.y
		&"stretch":
			a = -0.32
			drop = 0.04 * hip.y
		&"drink":
			a = -0.15
		&"dig":
			a = -0.1
	return Transform3D(Basis.IDENTITY, Vector3(0, -drop, 0) + hip) * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) \
		* Transform3D(Basis.IDENTITY, -hip)


## Where a paw goes for a habit (ball of the paw, pet space): on the floor,
## except the one at work - a cat's front paw up to its face to groom, a dog's
## hind paw up to its neck to scratch, front paws paddling to dig.
func _habit_paw(h: StringName, i: int, L: Leg, pose: Transform3D, vt: Transform3D) -> Vector3:
	var joint := pose * L.hip_rest
	var under := Vector3(joint.x, _ball_h, joint.z)
	var home := Vector3(L.home.x, _ball_h, L.home.z)
	match h:
		&"sit", &"groom", &"scratch":
			if h == &"groom" and i == 0:
				var lick := 0.12 * k * sin(_t * 9.0)
				return vt * (_g[_head] * Vector3(0.35 * k, -1.3 * k + lick, -1.1 * k))
			if h == &"scratch" and i == 2:
				return vt * (_g[_neck].origin + Vector3(L.side * 1.5 * k, -0.4 * k + 0.35 * k * sin(_t * 28.0), 0.7 * k + 0.25 * k * cos(_t * 28.0)))
			if L.front:
				return under + Vector3(0, 0, -0.25 * k)
			return Vector3(joint.x * 1.15, _ball_h, joint.z - 1.4 * k)
		&"lie":
			if L.front:
				return Vector3(L.home.x * 0.85, _ball_h, L.home.z - 2.2 * k)
			return Vector3(joint.x * 1.4, _ball_h, joint.z - 1.6 * k)
		&"stretch":
			if L.front:
				return home + Vector3(0, 0, -3.0 * k)
			return home
		&"drink":
			if L.front:
				return under + Vector3(0, 0, -0.4 * k)
			return home
		&"dig":
			if L.front:
				var ph := _t * 13.0 + (0.0 if L.side < 0.0 else PI)
				return under + Vector3(0, 0.75 * k * maxf(0.0, cos(ph)), -1.1 * k + 0.7 * k * sin(ph))
			return home
	return home


func _lift_off(L: Leg, swing_frac: float) -> void:
	L.swinging = true
	L.s = 0.0
	L.sf = maxf(swing_frac, 0.2)
	L.lift_from = L.planted


## The puppy's front feet get in each other's way.
func start_trip() -> void:
	if not on:
		return
	_trip_t = 0.6
	trips += 1
	var L := legs[0] if legs[0].swinging or not legs[1].swinging else legs[1]
	L.trip = true
	if not L.swinging:
		_lift_off(L, 0.3)
	_pitch.y += 2.0
	for i in _flap.size():
		var f := _flap[i]
		f.z += 6.0
		_flap[i] = f


## Two-bone knee solve to the wrist (above the ball along the pastern), then
## the pastern, then the paw flat on the floor along its own heading.
func _solve(L: Leg, ball: Vector3, fwd_l: Vector3, up_l: Vector3, curl: float, tilt: float) -> void:
	var pb := _g[L.parent].basis
	var hip := _g[L.parent] * L.off_up
	if L.front:
		# The blade rises under the fur; the shoulder joint stays put.
		hip -= _g[_chest].basis * Vector3(0, L.scap_lift.x, 0)
	var up_off := _g[L.parent].affine_inverse() * hip
	var side_ax := pb.x.normalized()
	var md := L.meta_rest
	md = (pb.orthonormalized() * md).normalized()
	if absf(tilt) > 0.0001:
		md = md.rotated(side_ax, tilt)
	var wrist := ball + md * L.l3
	# At full stretch the pastern swings round toward the hip (as it does at
	# the end of a stride) before the paw would have to leave its spot.
	var reach := (L.l1 + L.l2) * 0.999
	if wrist.distance_to(hip) > reach:
		var to_hip := (hip - ball).normalized()
		var lo := 0.0
		var hi := 1.0
		for it in 10:
			var mid := (lo + hi) * 0.5
			if (ball + md.slerp(to_hip, mid) * L.l3).distance_to(hip) > reach:
				lo = mid
			else:
				hi = mid
		md = md.slerp(to_hip, hi)
		wrist = ball + md * L.l3
	var dv := wrist - hip
	var dist := dv.length()
	var dc := clampf(dist, absf(L.l1 - L.l2) + 0.01, (L.l1 + L.l2) * 0.999)
	L.overreach = maxf(dist - dc, 0.0)
	var dir := dv / maxf(dist, 0.0001)
	wrist = hip + dir * dc
	var pole := (pb.orthonormalized() * L.pole).normalized()
	var perp := (pole - dir * pole.dot(dir))
	if perp.length() < 0.001:
		perp = pb.orthonormalized() * Vector3(0, 0, 1)
	perp = perp.normalized()
	var a := acos(clampf((L.l1 * L.l1 + dc * dc - L.l2 * L.l2) / (2.0 * L.l1 * dc), -1.0, 1.0))
	var knee := hip + dir * cos(a) * L.l1 + perp * sin(a) * L.l1
	var n := dir.cross(perp).normalized()
	var b1 := _frame(knee - hip, n) * L.f1.transposed()
	var b2 := _frame(wrist - knee, n) * L.f2.transposed()
	var b3 := _frame(ball - wrist, n) * L.f3.transposed()
	var y := up_l
	var z := -(fwd_l - y * fwd_l.dot(y))
	if z.length() < 0.001:
		z = Vector3.BACK
	z = z.normalized()
	var b4 := Basis(y.cross(z), y, z)
	if absf(curl) > 0.0001:
		b4 = b4 * Basis(Vector3.RIGHT, curl)
	var dl := pb.inverse() * dv
	L.swing_ang = atan2(-dl.z, -dl.y) - L.swing_rest
	_pose[L.up] = Transform3D(pb.inverse() * b1, up_off)
	_g[L.up] = Transform3D(b1, hip)
	_pose[L.lo] = Transform3D(b1.transposed() * b2, L.off_lo)
	_g[L.lo] = Transform3D(b2, knee)
	_pose[L.me] = Transform3D(b2.transposed() * b3, L.off_me)
	_g[L.me] = Transform3D(b3, wrist)
	var spread := L.weight.x
	_pose[L.pa] = Transform3D((b3.transposed() * b4) * Basis.from_scale(Vector3(1.0 + 0.14 * spread, 1.0 - 0.1 * spread, 1.0 + 0.05 * spread)), L.off_pa)
	# Where the paw really is (the wrist may have been pulled in short).
	_g[L.pa] = Transform3D(b4, wrist + (ball - wrist).normalized() * L.l3)


func _upper(dt: float, xf: Transform3D, up_l: Vector3, stalking: bool, windup: bool, roll_head: float, tripping: bool) -> void:
	var hv1 := pet._head.rotation if pet._head else Vector3.ZERO
	var desired := Basis.from_euler(Vector3(hv1.x, hv1.y, 0.0))
	if _yawn > 0.0:
		desired = desired * Basis(Vector3.RIGHT, 0.25 * sin(PI * clampf(1.0 - _yawn / 1.7, 0.0, 1.0)))
	if tripping:
		desired = desired * Basis(Vector3.RIGHT, -0.35 * sin(PI * clampf(1.0 - _trip_t / 0.6, 0.0, 1.0)))
	if absf(roll_head) > 0.0001:
		desired = desired * Basis(Vector3.BACK, roll_head)
	var oc := _g[_chest].basis.orthonormalized()
	var q_total := Quaternion(oc.inverse() * desired)
	# The neck carries part of the turn; stalking, it sinks while the head
	# stays level, eyes on the target.
	var qn := Quaternion.IDENTITY.slerp(q_total, 0.42) * Quaternion(Vector3.RIGHT, -0.32 * _stalk.x)
	var bn := oc * Basis(qn)
	_put(_neck, Transform3D(_g[_chest].basis.inverse() * bn, _off[_neck]))
	var bh := oc * Basis(q_total)
	_put(_head, Transform3D(bn.transposed() * bh, _off[_head]))
	var hw := xf.basis.orthonormalized() * bh
	head_world_pitch = asin(clampf(-hw.z.normalized().y, -1.0, 1.0))
	# Head turning speed (for the ears and whiskers).
	var dq := (bh * _head_prev.transposed()).get_rotation_quaternion()
	var ang := dq.get_axis() * dq.get_angle() / dt if dq.get_angle() > 0.0001 else Vector3.ZERO
	_head_prev = bh

	# Jaw: every sound from the mouth, panting, a yawn.
	var open := 0.0
	var vt := pet.voice_t
	match pet.voice:
		&"bark":
			open = 0.42 * _pulse(vt, 0.06, 0.22)
		&"meow":
			open = 0.3 * _pulse(vt, 0.12, 0.55)
		&"hiss":
			open = 0.5 * _pulse(vt, 0.08, 0.8)
		&"growl":
			open = 0.12 * _pulse(vt, 0.1, 0.7)
		&"yelp":
			open = 0.36 * _pulse(vt, 0.05, 0.3)
		&"lap":
			open = 0.12 * _pulse(vt, 0.05, 0.35)
	if _tongue_want:
		open = maxf(open, 0.17 + 0.05 * sin(_t * (6.0 + 8.0 * pet._pant)))
	if _yawn > 0.0:
		open = maxf(open, 0.75 * sin(PI * clampf(1.0 - _yawn / 1.7, 0.0, 1.0)))
	_jaw_s = _spring(_jaw_s, open, 14.0, 0.7, dt)
	_put(_jaw, Transform3D(Basis(Vector3.RIGHT, -maxf(_jaw_s.x, 0.0)), _off[_jaw]))
	var lap := pet.idle_act == &"drink" or (pet.voice == &"lap" and vt < 0.4)
	var tongue_out := 1.0 if _tongue_want or lap or (_yawn > 0.3 and _yawn < 1.3) else 0.0
	_tongue_s = _spring(_tongue_s, tongue_out, 8.0, 0.75, dt)
	var to := clampf(_tongue_s.x, 0.0, 1.2)
	var flick := 0.5 + 0.5 * sin(_t * 9.0) if lap else 0.0
	var sc := lerpf(0.04, 1.0, minf(to, 1.0))
	_put(_tongue, Transform3D(Basis(Vector3.RIGHT, -0.45 * to - 0.3 * flick) * Basis.from_scale(Vector3(sc, sc, sc)),
		_off[_tongue] + Vector3(0, -0.12 * k * to, -(0.45 + 0.3 * flick) * k * to)))

	# Eyelids: blink, sleep, and shut tight through a yawn.
	var shut := 1.0 if _blink_want or (_yawn > 0.25 and _yawn < 1.45) else 0.0
	_blink = _spring(_blink, shut, 16.0, 1.0, dt)
	for i in _lids.size():
		_put(_lids[i], Transform3D(Basis(_lid_ax[i], _lid_open * clampf(_blink.x, 0.0, 1.0)), _off[_lids[i]]))

	# Ears: the run-3 ear on a spring (overshoot, settle); a dog's long flap
	# hangs from it like a pendulum and swings with every turn of the head.
	var ear_nodes := pet._ears
	for i in _ears.size():
		var want := Vector3.ZERO
		if i < ear_nodes.size():
			want = ear_nodes[i].rotation
		if _flinch > 0.0:
			want += Vector3(0.6, 0.0, (-0.6 if i == 0 else 0.6) * (-1.0 if _ears2.is_empty() else 0.4))
		var es := _ear_s[i]
		var ex := _spring(Vector2(es.x, es.y), want.x * (0.45 if not _ears2.is_empty() else 1.0), 9.0, 0.35, dt)
		var ez := _spring(Vector2(es.z, es.w), want.z * (0.45 if not _ears2.is_empty() else 1.0), 9.0, 0.35, dt)
		_ear_s[i] = Vector4(ex.x, ex.y, ez.x, ez.y)
		_put(_ears[i], Transform3D(Basis.from_euler(Vector3(ex.x, 0.0, ez.x)), _off[_ears[i]]))
	for i in _ears2.size():
		var eb := _ears2[i]
		var parent_b := _g[_par[eb]].basis.orthonormalized()
		var g := (parent_b.inverse() * -up_l).normalized()
		var tx := atan2(-g.z, -g.y) * 0.7
		var tz := atan2(g.x, -g.y) * 0.7
		var side := -1.0 if i == 0 else 1.0
		# Running: the flaps lift and stream back a little.
		tx += 0.25 * clampf(_speed / 10.0, 0.0, 1.0)
		tz += side * 0.12 * clampf(_speed / 10.0, 0.0, 1.0)
		var f := _flap[i]
		f.y -= ang.x * 0.35 * dt * 60.0 * 0.05
		f.w -= ang.z * 0.5 * dt * 60.0 * 0.05
		var fx := _spring(Vector2(f.x, f.y), tx, 3.2, 0.16, dt)
		var fz := _spring(Vector2(f.z, f.w), tz, 3.0, 0.16, dt)
		fx.x = clampf(fx.x, -1.3, 1.3)
		fz.x = clampf(fz.x, -1.2, 1.2)
		_flap[i] = Vector4(fx.x, fx.y, fz.x, fz.y)
		_put(eb, Transform3D(Basis.from_euler(Vector3(fx.x, 0.0, fz.x)), _off[eb]))
	# Whiskers: forward when hunting, pinned back to hiss, a twitch at a sniff.
	if not _whisk.is_empty():
		var wt := 0.0
		if stalking or windup:
			wt = 0.32
		if pet.voice == &"hiss" and vt < 0.8:
			wt = -0.45
		if pet.voice == &"sniff" and vt < 0.4:
			wt = 0.15 + 0.1 * sin(_t * 30.0)
		_whisk_s = _spring(_whisk_s, wt, 6.0, 0.45, dt)
		_whisk_s.y += ang.y * 0.02
		for i in _whisk.size():
			var side := -1.0 if i == 0 else 1.0
			_put(_whisk[i], Transform3D(Basis(Vector3.UP, side * _whisk_s.x), _off[_whisk[i]]))


## 0 -> 1 -> 0 over `length` seconds, quick to open (`rise`).
static func _pulse(t: float, rise: float, length: float) -> float:
	if t < 0.0 or t > length:
		return 0.0
	if t < rise:
		return t / rise
	return 1.0 - smoothstep(rise, length, t)


## Five joints, each following the one before it a little later: the run-3
## tail's angle at the root, its tip curl spread along the end, a wag that
## becomes a whip, the tail swinging out of a turn and streaming out behind a
## run.
func _tail_pose(dt: float, roll_hips: float) -> void:
	if _tail.is_empty():
		return
	var base := pet._tail.rotation if pet._tail else Vector3.ZERO
	var tip := pet._tail_tip.rotation.x if pet._tail_tip else 0.0
	var run := _gb
	for i in _tail.size():
		var tx := 0.0
		var ty := 0.0
		if i == 0:
			tx = lerpf(base.x, maxf(base.x, -0.35), run)
			ty = base.y
		else:
			tx = (0.06 if base.x < -0.3 else 0.02) + tip * (0.0 if i < 2 else 0.34) + run * 0.04 * sin(TAU * phase - 0.8 * i)
			ty = base.y * 0.14 - _yaw_rate * 0.025 * i
		if _stalk.x > 0.3 and i >= 3:
			# A hunting cat's tail tip flicks.
			ty += _stalk.x * (0.22 if i == 4 else 0.1) * sin(_t * 7.0 + 0.9 * i) * (0.5 + 0.5 * sin(_t * 1.3))
		if _flinch > 0.0:
			tx += 0.35 if i == 0 else 0.12
		if _shake > 0.0:
			ty += 0.5 * _shake * sin(_t * (17.0 if _reduced else 34.0) - 2.0 - 0.4 * i)
		if i == 0 and absf(roll_hips) > 0.0:
			ty -= roll_hips * 0.5
		var s := _tail_s[i]
		var hz := float(TAIL_HZ[i])
		var ax := _spring(Vector2(s.x, s.y), tx, hz, 0.42, dt)
		var ay := _spring(Vector2(s.z, s.w), ty, hz, 0.42, dt)
		_tail_s[i] = Vector4(ax.x, ax.y, ay.x, ay.y)
		_put(_tail[i], Transform3D(Basis.from_euler(Vector3(ax.x, ay.x, 0.0)), _off[_tail[i]]))


# --- For tests and shots ---------------------------------------------------------------

func leg_count() -> int:
	return legs.size()


func paw_planted(i: int) -> bool:
	var L := legs[i]
	return not L.swinging and L.fk.x < 0.01 and _air.x < 0.5


## The ball of a paw as drawn, in the world (the bone pose, through the
## transform it was solved against).
func paw_world(i: int) -> Vector3:
	return _xf() * _g[legs[i].pa].origin


## The bottom of a paw as drawn, in the world.
func paw_floor_world(i: int) -> Vector3:
	var bx := pet.get_global_transform_interpolated()
	return paw_world(i) - bx.basis.y.normalized() * _ball_h * _xf().basis.y.length()


func paw_overreach(i: int) -> float:
	return legs[i].overreach


func bone_global(name: String) -> Transform3D:
	var i := sk.find_bone(name)
	return _g[i] if i >= 0 else Transform3D.IDENTITY

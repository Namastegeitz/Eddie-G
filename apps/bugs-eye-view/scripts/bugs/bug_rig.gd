class_name BugRig
extends Node
## Brings a bug's body to life. Purely visual; reads the parent BugBase.
##
## Motor v1 (Low, and bugs without a skinned body): a time-driven gait for the
## jointed legs (tripod for six legs, alternating for eight), swaying
## antennae, breathing, legs tucked in flight, and an antenna-cleaning idle.
##
## Motor v2 (run 4, `motor_v2`, Medium and up, bugs built with a Skeleton):
## the pivots become a control rig for one skinned body. Feet are planted in
## the world and the gait is driven by distance travelled (each hip's own
## motion, spin included, so turning in place steps too); every leg is a
## two-bone knee solve with a rolling tarsus. On top: body bob and lean,
## springy weight (start, stop, land, flinch, dodge skid), antennae and cerci
## on springs, palps that twitch, plates that breathe and part to show the
## pale skin between, wall grip, grooming and other idles on random timers,
## and each bug's signature move (the cockroach's Squeeze: flat, legs
## rippling; the others in phase 2: the ant's recruit drum, the stink bug's
## stink stance, the ladybug's tuck and unfolding wings, the cricket's coil
## and kick, the spider's ripple listen, the fly's hand-rub, the firefly's
## lantern flare). Player input is never delayed: weight is overlaid on
## movement that is already happening. Motor cards: docs/creatures/.

## "tripod" (insects) or "alternate" (spiders).
@export var gait: String = "tripod"
@export var swing_amount: float = 0.38
@export var lift_amount: float = 0.35

## Rollback switch for the run-4 motor layer (on from Medium up).
static var motor_v2 := true

var bug: BugBase
const FP_FRONT_REACH := 0.45
var legs: Array[Node3D] = []
var antennae: Array[Node3D] = []
var abdomen: Node3D
## Gait phase in radians (the first-person bob reads it).
var phase := 0.0
var _t := 0.0
var _abdomen_scale := Vector3.ONE


func _ready() -> void:
	bug = get_parent() as BugBase
	var v := get_parent().get_node_or_null("Visual")
	if v == null:
		return
	for c in v.get_children():
		var n := c as Node3D
		if n == null:
			continue
		if n.has_meta(&"group"):
			legs.append(n)
		elif n.has_meta(&"base") and String(n.name).begins_with("Antenna"):
			antennae.append(n)
	abdomen = v.get_node_or_null("Abdomen") as Node3D
	if abdomen:
		_abdomen_scale = abdomen.scale
	_v2_setup(v as Node3D)


func _process(delta: float) -> void:
	if bug == null or bug.dead:
		return
	_t += delta
	if _sk:
		_v2_check -= delta
		if _v2_check <= 0.0:
			_v2_check = 0.5
			_set_v2(motor_v2 and GameManager.quality_at_least("medium"))
		if _v2_on:
			_process_v2(delta)
			return
	_process_v1(delta)


func _process_v1(delta: float) -> void:
	var speed := bug.motion_speed()
	var airborne := bug is Fly and (bug as Fly).flying
	var moving := clampf(speed / 3.0, 0.0, 1.0) if not airborne else 0.0
	phase += delta * (5.0 + speed * 0.9) * moving
	var grooming := bug.motion == BugBase.Motion.STILL and bug.still_time > 3.0 and fmod(_t, 5.0) < 1.6
	var k := clampf(12.0 * delta, 0.0, 1.0)
	# Through the bug's own eyes the front pair reaches forward, so you see
	# your legs step into the bottom corners of the view.
	var fp := bug.in_first_person()
	for leg in legs:
		var side := float(leg.get_meta(&"side"))
		var g := int(leg.get_meta(&"group"))
		var base_yaw := float(leg.get_meta(&"base_yaw"))
		if fp and String(leg.name).ends_with("1"):
			base_yaw += side * FP_FRONT_REACH
		var base_z := float(leg.get_meta(&"base_z"))
		var p := phase + (PI if g == 1 else 0.0)
		var yaw := base_yaw + sin(p) * swing_amount * moving * side
		var lift := maxf(cos(p), 0.0) * lift_amount * moving
		if airborne:
			# Legs dangle and fold under the body in flight.
			lift = -0.45
			yaw = base_yaw * 0.6
		elif grooming and String(leg.name).ends_with("1") and side < 0.0:
			# Front leg reaches up to clean the antenna.
			lift = 0.9
			yaw = base_yaw + 0.5 * side
		leg.rotation.y = lerp_angle(leg.rotation.y, yaw, k)
		leg.rotation.z = lerp_angle(leg.rotation.z, base_z + side * lift, k)
	var sensing := bug.sense_active
	for a in antennae:
		var side := float(a.get_meta(&"side"))
		var base: Vector3 = a.get_meta(&"base")
		var rate := 9.0 if sensing else 2.6
		var amp := 0.28 if sensing else 0.12
		var target := base + Vector3(sin(_t * rate + side) * amp, cos(_t * rate * 0.7 + side * 2.0) * amp * side, 0)
		if grooming and side < 0.0:
			target = base + Vector3(-0.8, 0.3, 0)
		a.rotation = a.rotation.lerp(target, k)
	if abdomen:
		var b := 1.0 + sin(_t * (6.0 if speed > 1.0 else 2.2)) * 0.035
		abdomen.scale = _abdomen_scale * Vector3(b, b, 1.0 + (b - 1.0) * 0.5)


# --- Motor v2 ------------------------------------------------------------------------------

## One leg of the v2 rig.
class Foot:
	var leg: Node3D
	var knee: Node3D
	var ankle: Node3D
	var side := 1.0
	var group := 0
	var row := 0
	## Wave order for the creep (back to front, left side then right).
	var order := 0
	var femur := 0.4
	var tibia := 0.5
	var tarsus := 0.2
	## Rest hip and rest foot tip (Visual space), rest tarsus elevation.
	var hip := Vector3.ZERO
	var home := Vector3.ZERO
	var tarsus_el := -0.4
	var planted := Vector3.ZERO
	var lift_from := Vector3.ZERO
	var swinging := false
	var s := 0.0
	var sf := 0.4
	var cool := true
	## Posed: the foot follows a target in Visual space on a spring (in the
	## air, grooming, playing dead) instead of standing.
	var posed := false
	var pose := Vector3.ZERO
	var pose_vel := Vector3.ZERO
	var hip_prev := Vector3.ZERO
	var hip_vel := Vector3.ZERO
	var foot_w := Vector3.ZERO
	## Clamped by the knee solve last frame (out of reach), in units.
	var overreach := 0.0


## Antenna springs: base, middle and tip joints.
class Feeler:
	var node: Node3D
	var tip: Node3D
	var tip2: Node3D
	var side := 1.0
	var base := Vector3.ZERO
	var rest_head := Transform3D.IDENTITY
	var tip_rest := Vector3.ZERO
	var tip2_rest := Vector3.ZERO
	var off := Vector2.ZERO
	var vel := Vector2.ZERO
	var t_off := Vector2.ZERO
	var t_vel := Vector2.ZERO
	var t2_off := Vector2.ZERO
	var t2_vel := Vector2.ZERO
	var look := Vector2.ZERO
	var next_look := 0.0


var _sk: Skeleton3D
var _body: MeshInstance3D
var _bones: Array[Node3D] = []
var _rest := {}
var _v1_meshes: Array[GeometryInstance3D] = []
var _v2_on := false
var _v2_check := 0.0
var _cfg := {}
var _feet: Array[Foot] = []
var _feelers: Array[Feeler] = []
var _thorax: Node3D
var _head: Node3D
var _belly: Node3D
var _plates: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _palps: Array[Node3D] = []
var _cerci: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _query := PhysicsRayQueryParameters3D.new()
## Which bug's moves this is ("roach", "ant", "stink", "lady", "cricket",
## "spider", "fly", "firefly"), from the skeleton's motor settings.
var _kind := "roach"
var _rows := 3
## Pivots under the Visual that gameplay moves itself (a ladybug's shells):
## their bones ride the thorax. Flight wings the rig poses itself.
var _ride: Array[int] = []
var _wing_bones: Array[int] = []
var _wing_nodes: Array[Node3D] = []
var _blurs: Array[Node3D] = []
var _hind: Array[Node3D] = []
## A ladybug's wing cases (ShellL/R, which ladybug.gd opens): posed from
## their front hinge by the rig.
## One standing foot re-checked every few frames (one ray): a crumb it stood
## on may have been eaten, a pushed item moved away, or it was set down while
## the bug was still dropping after a teleport.
var _reground_t := 0.0
var _reground_i := 0
var _shell_bones: Array[int] = []
var _shell_nodes: Array[Node3D] = []
var _shell_extra := Vector2.ZERO
var _was_flutter := false
## A fly's proboscis (folded under the head; dabs to taste).
var _proboscis: Node3D
var _dab := Vector2.ZERO
var _jaws: Array[Node3D] = []
var _gaster: Node3D
var _glow_mat: StandardMaterial3D
var _glow_base := 1.0
var _flare := 0.0
## The thorax's move this frame, in the Visual's space.
var _T := Transform3D.IDENTITY
var _reduced := false
## The signature move on now ("" none), how far through, how long.
var _sig := ""
var _sig_t := 0.0
var _sig_len := 1.0
var _flap := 0.0
var _fold := Vector2.ZERO
var _hind_open := Vector2.ZERO
var _tuck := Vector2.ZERO
var _coil := Vector2.ZERO
var _kick := 0.0
var _stance := Vector2.ZERO
var _listen := Vector2.ZERO
var _curl := Vector2.ZERO
var _shiver := 0.0
var _was_still := 0.0
var _glow_k := 0.06

var _phi := 0.0
var _speed := 0.0
var _settle_left := 0.0
var _fwd_speed := 0.0
var _accel := 0.0
var _side_accel := 0.0
var _yaw_rate := 0.0
var _last_fwd := Vector3.ZERO
var _was_air := false
var _last_vy := 0.0
var _was_dodge := false
var _skid := 0.0
var _flinch_t := 0.0
var _prev_scatter := 0.0
var _floor_y := -0.35
## The longest half-stance every leg can reach (body lengths).
var _half_max := 1.0
## The body transform the legs were last solved against (what is drawn).
var _last_xf := Transform3D.IDENTITY
var _breath := 0.0
var _seeded := false
## Springs: [value, velocity].
var _pitch := Vector2.ZERO
var _roll := Vector2.ZERO
var _lift := Vector2.ZERO
var _push := Vector2.ZERO
var _squeeze := Vector2.ZERO
var _rear := Vector2.ZERO
var _pull := Vector2.ZERO
var _grip := Vector2.ZERO
var _head_yaw := Vector2.ZERO
var _head_pitch := Vector2.ZERO
var _belly_yaw := Vector2.ZERO
var _belly_pitch := Vector2.ZERO
var _wing_lift := Vector2.ZERO
var _cerci_yaw := Vector2.ZERO
var _palp_off: Array[Vector4] = []
var _palp_next: Array[float] = []
## The idle on now ("" none), how far through it, which side.
var _act := ""
var _act_t := 0.0
var _act_len := 1.0
var _act_side := -1.0
var _idle_wait := 2.0


func _v2_setup(v: Node3D) -> void:
	_sk = v.get_node_or_null("Skeleton") as Skeleton3D
	var anchor := v.get_node_or_null("Skin") as SkinAnchor
	if _sk == null or not _sk.has_meta(&"pivots") or (anchor and anchor.has_model_file()):
		# (A hero model, when one is dropped in, replaces both bodies.)
		_sk = null
		return
	_body = _sk.get_node_or_null("Body") as MeshInstance3D
	_cfg = _sk.get_meta(&"motor", {})
	_kind = String(_cfg.get("kind", "roach"))
	for path: String in (_sk.get_meta(&"pivots") as PackedStringArray):
		var n := v.get_node_or_null(path) as Node3D
		_bones.append(n)
		if n:
			_rest[n] = n.transform
	for g in v.find_children("*", "GeometryInstance3D", true, false):
		if not _sk.is_ancestor_of(g):
			_v1_meshes.append(g)
	_thorax = v.get_node_or_null("Thorax") as Node3D
	_head = v.get_node_or_null("Thorax/Head") as Node3D
	_belly = v.get_node_or_null("Thorax/Belly") as Node3D
	_gaster = v.get_node_or_null("Thorax/Belly/Gaster") as Node3D
	var pl: Node = _gaster if _gaster else _belly
	while pl:
		pl = pl.get_node_or_null("Plate%d" % (_plates.size() + 1))
		if pl:
			_plates.append(pl)
	for n in ["WingCoverL", "WingCoverR"]:
		var w := v.get_node_or_null("Thorax/" + n) as Node3D
		if w:
			_wings.append(w)
	for n in ["PalpL", "PalpR"]:
		var p := v.get_node_or_null("Thorax/Head/" + n) as Node3D
		if p == null and _sk:
			# A spider's palps hang from the front of the body itself.
			p = v.get_node_or_null(n) as Node3D
		if p:
			_palps.append(p)
			_palp_off.append(Vector4.ZERO)
			_palp_next.append(0.0)
	_proboscis = v.get_node_or_null("Thorax/Head/Proboscis") as Node3D
	for n in ["JawL", "JawR"]:
		var j := v.get_node_or_null("Thorax/Head/" + n) as Node3D
		if j:
			_jaws.append(j)
	var paths := _sk.get_meta(&"pivots") as PackedStringArray
	for path: String in _cfg.get("ride", []):
		var i := paths.find(path)
		if i > 0:
			_ride.append(i)
	for path: String in _cfg.get("wings", []):
		var i := paths.find(path)
		if i > 0:
			_wing_bones.append(i)
			_wing_nodes.append(v.get_node(path))
	for path: String in _cfg.get("shells", []):
		var i := paths.find(path)
		if i > 0:
			_shell_bones.append(i)
			_shell_nodes.append(v.get_node(path))
	for n in ["Thorax/BlurL", "Thorax/BlurR"]:
		var b := v.get_node_or_null(n) as Node3D
		if b:
			_blurs.append(b)
	for n in ["Thorax/HindWingL", "Thorax/HindWingR"]:
		var h := v.get_node_or_null(n) as Node3D
		if h:
			_hind.append(h)
	if _body and _cfg.has("glow_surface"):
		var gi := int(_cfg["glow_surface"])
		var gm := _body.mesh.surface_get_material(gi) as StandardMaterial3D
		if gm:
			_glow_mat = gm.duplicate() as StandardMaterial3D
			_glow_base = gm.emission_energy_multiplier
			_body.set_surface_override_material(gi, _glow_mat)
	if not _plates.is_empty():
		for n in ["CercusL", "CercusR"]:
			var c := _plates[_plates.size() - 1].get_node_or_null(n) as Node3D
			if c:
				_cerci.append(c)
	for leg in legs:
		if not leg.has_meta(&"femur_len"):
			continue
		var f := Foot.new()
		f.leg = leg
		f.knee = leg.get_node("Knee")
		f.ankle = leg.get_node("Knee/Ankle")
		f.side = float(leg.get_meta(&"side"))
		f.group = int(leg.get_meta(&"group"))
		f.row = int(String(leg.name).right(1)) - 1
		f.femur = float(leg.get_meta(&"femur_len"))
		f.tibia = float(leg.get_meta(&"tibia_len"))
		f.tarsus = float(leg.get_meta(&"tarsus_len"))
		f.hip = leg.position
		f.home = (leg.transform * f.knee.transform * f.ankle.transform) * Vector3(f.side * f.tarsus, 0, 0)
		if leg.has_meta(&"foot_home"):
			f.home = leg.get_meta(&"foot_home")
		f.tarsus_el = f.side * (leg.rotation.z + f.knee.rotation.z + f.ankle.rotation.z)
		if leg.has_meta(&"tarsus_el"):
			f.tarsus_el = float(leg.get_meta(&"tarsus_el"))
		_feet.append(f)
	_rows = 1
	for f in _feet:
		_rows = maxi(_rows, f.row + 1)
	for f in _feet:
		# Wave order for the creep: back to front, left side then right.
		f.order = (0 if f.side < 0.0 else _rows) + (_rows - 1 - f.row)
	var head_rest := (_rest[_thorax] as Transform3D) * (_rest[_head] as Transform3D) if _thorax and _head else Transform3D.IDENTITY
	for a in antennae:
		var e := Feeler.new()
		e.node = a
		e.tip = a.get_node_or_null("Tip") as Node3D
		e.tip2 = a.get_node_or_null("Tip/Tip2") as Node3D
		e.side = float(a.get_meta(&"side"))
		e.base = a.get_meta(&"base")
		e.rest_head = head_rest.affine_inverse() * a.transform
		e.tip_rest = e.tip.rotation if e.tip else Vector3.ZERO
		e.tip2_rest = e.tip2.rotation if e.tip2 else Vector3.ZERO
		# The run-3 antennae lean in toward each other; real ones spread in a
		# V (and the whip curves out): mirror the sideways lean.
		e.base.y = -e.base.y * float(_cfg.get("antenna_spread", 1.0))
		e.tip_rest.y = -e.tip_rest.y
		e.tip2_rest.y = -e.tip2_rest.y
		_feelers.append(e)
	_rng.randomize()
	_query.collision_mask = Phys.WORLD | Phys.PROP
	if bug:
		_query.exclude = [bug.get_rid()]
		bug.hit_taken.connect(func(_h: int) -> void: flinch())
		bug.knocked_out.connect(func(_s: float) -> void: flinch())
		bug.move_used.connect(_on_move_used)
	PerceptionSystem.strike_incoming.connect(_on_strike)


func _on_strike(pos: Vector3, _t_hit: float, radius: float) -> void:
	if _v2_on and is_instance_valid(bug) and bug.is_inside_tree() and pos.distance_to(bug.global_position) < radius + 6.0:
		flinch()


## Startle: crouch, legs and antennae snap in, then overshoot and settle.
func flinch() -> void:
	if not _v2_on:
		return
	_flinch_t = 0.09
	_lift.y -= 0.9
	_pitch.y += 3.0
	_wing_lift.y += 3.5
	_cerci_yaw.y += 4.0 * (1.0 if _rng.randf() < 0.5 else -1.0)
	for e in _feelers:
		e.vel += Vector2(9.0, 5.0)
	if _act != "":
		_end_act()


func is_v2() -> bool:
	return _v2_on


func _set_v2(on: bool) -> void:
	if on == _v2_on and _seeded:
		return
	_seeded = true
	_v2_on = on
	if _body:
		_body.visible = on
	for g in _v1_meshes:
		if is_instance_valid(g):
			g.visible = not on
	if on:
		_plant_all()
	else:
		# Back to the rest pose for the v1 rig.
		for n: Node3D in _rest.keys():
			if is_instance_valid(n):
				n.transform = _rest[n]


## Implicit spring step (stable at any frame rate): toward `target` at `hz`.
static func _spring(s: Vector2, target: float, hz: float, zeta: float, dt: float) -> Vector2:
	var w := TAU * hz
	var v := (s.y + dt * w * w * (target - s.x)) / (1.0 + 2.0 * zeta * w * dt + w * w * dt * dt)
	return Vector2(s.x + dt * v, v)


func _body_xf() -> Transform3D:
	return bug.get_global_transform_interpolated() * bug.visual.transform


func _plant_all() -> void:
	if bug == null or bug.visual == null or not bug.is_inside_tree():
		return
	var xf := _body_xf()
	for f in _feet:
		f.planted = xf * f.home
		f.foot_w = f.planted
		f.swinging = false
		f.posed = false
		f.cool = true
		f.hip_prev = xf * f.hip
		f.hip_vel = Vector3.ZERO
	_last_fwd = -xf.basis.z.normalized()


func _process_v2(delta: float) -> void:
	var v := bug.visual
	if v == null:
		return
	var dt := clampf(delta, 0.0001, 0.05)
	var xf := _body_xf()
	_last_xf = xf
	var inv := xf.affine_inverse()
	var rot := xf.basis.orthonormalized()
	var up := rot.y
	var fwd := -rot.z
	var fp := bug.in_first_person()
	var still_body := not bug.can_process()
	var on_ground := bug.is_on_floor() or bug.climbing or bug.on_surface() or still_body
	if bug is Fly:
		on_ground = (on_ground or (bug as Fly).clinging) and not (bug as Fly).flying
	if bug is Spider and (bug as Spider).zipping:
		on_ground = false
	_reduced = not bool(SaveSystem.get_setting("screen_shake", true))
	var sy := xf.basis.y.length()
	var ground_pt := bug.get_global_transform_interpolated().origin - up * 0.35 * maxf(sy / maxf(v.scale.y, 0.01), 0.0001)
	_floor_y = (inv * ground_pt).y

	# --- Travel, speed, turn rate ------------------------------------------------------
	var dmax := 0.0
	for f in _feet:
		var hw := xf * f.hip
		var d := hw - f.hip_prev
		d -= up * d.dot(up)
		if d.length() > 3.0:
			_plant_all()
			return
		f.hip_vel = f.hip_vel.lerp(d / dt, 1.0 - exp(-14.0 * dt))
		dmax = maxf(dmax, d.length())
		f.hip_prev = hw
	_speed = lerpf(_speed, dmax / dt, 1.0 - exp(-12.0 * dt))
	var vel := bug.velocity if not still_body else Vector3.ZERO
	var vflat := vel - up * vel.dot(up)
	var fs := vflat.dot(fwd)
	_accel = lerpf(_accel, (fs - _fwd_speed) / dt, 1.0 - exp(-10.0 * dt))
	_side_accel = lerpf(_side_accel, vflat.dot(rot.x) * _yaw_rate, 1.0 - exp(-8.0 * dt))
	_fwd_speed = fs
	var yr := 0.0
	if _last_fwd != Vector3.ZERO:
		yr = _last_fwd.signed_angle_to(fwd, up) / dt
	_yaw_rate = lerpf(_yaw_rate, yr, 1.0 - exp(-10.0 * dt))
	_last_fwd = fwd

	# --- Events: landing, dodge, scatter -----------------------------------------------
	var vy := vel.dot(up)
	if _was_air and on_ground:
		var impact := clampf(-_last_vy, 0.0, 20.0)
		_lift.y -= impact * 0.06
		_pitch.y -= impact * 0.08
		_wing_lift.y -= impact * 0.25
		for f in _feet:
			f.posed = false
			f.swinging = false
			f.planted = _ground(f.foot_w, up, xf)
	_was_air = not on_ground
	_last_vy = vy
	var dodging := bug._dodge_time > 0.0
	if _was_dodge and not dodging:
		_skid = 0.22
		for f in _feet:
			if not f.posed:
				f.swinging = false
				f.planted = _ground(xf * f.home + vflat.normalized() * 0.25, up, xf)
	_was_dodge = dodging
	_skid = maxf(_skid - dt, 0.0)
	var scatter := float(bug.get("_scatter")) if bug is Cockroach else 0.0
	if scatter > _prev_scatter + 0.5:
		flinch()
	_prev_scatter = scatter
	_flinch_t = maxf(_flinch_t - dt, 0.0)

	# --- Gait: stride first, then rate (capped); wave when creeping ------------------------
	var squeezing := bug.is_squeezing
	var creep := _speed < 3.0 or bug.motion == BugBase.Motion.CREEP or squeezing
	var duty := 0.83 if creep else lerpf(0.62, 0.45, clampf((_speed - 6.0) / 12.0, 0.0, 1.0))
	var swing_frac := 1.0 - duty
	var stride := 0.3 + 0.115 * _speed
	var fmax := 6.0 if delta > 1.0 / 40.0 else 8.0
	if _speed > stride * fmax:
		stride = _speed / fmax
	# No longer than the legs can reach: past that the steps come faster.
	stride = minf(stride, 2.0 * _half_max / duty)
	var dphi := dmax / stride
	if _speed < 0.5:
		if _settle_left > 0.0:
			var add := maxf(dphi, 2.5 * dt)
			dphi = add
			_settle_left -= add
	else:
		_settle_left = 1.05
	if dodging:
		dphi = maxf(dphi, fmax * dt)
	_phi += dphi
	phase = _phi * TAU

	# --- Body: weight on springs --------------------------------------------------------
	var act_k := _act_tick(dt, on_ground)
	var sg := _sig_tick(dt, on_ground)
	if sg.get("idle", false):
		# A bug's own flavour of the idle on now.
		act_k.merge(sg, true)
	elif not sg.is_empty():
		if _act != "":
			_end_act()
		act_k = sg
	var gait_k := clampf(_speed / 9.0, 0.0, 1.0)
	var rear_want := 0.0
	if _cfg.has("rear") and on_ground and not bug.climbing and not squeezing:
		var rr: Vector2 = _cfg["rear"]
		rear_want = smoothstep(rr.x, rr.y, _speed)
	_rear = _spring(_rear, rear_want, 3.0, 0.9, dt)
	_squeeze = _spring(_squeeze, 1.0 if squeezing else 0.0, 4.0, 0.8, dt)
	_pull = _spring(_pull, 1.0 if _flinch_t > 0.0 else 0.0, 12.0, 0.45, dt)
	_grip = _spring(_grip, 1.0 if bug.climbing else 0.0, 4.0, 0.9, dt)
	var bob := 0.0
	var sway := 0.0
	if not creep:
		bob = -0.022 * gait_k * (0.5 - 0.5 * cos(_phi * TAU * 2.0))
		sway = 0.035 * gait_k * sin(_phi * TAU)
	var skid_k := _skid / 0.22
	var pitch_want := clampf(-0.009 * _accel, -0.12, 0.12) + 0.2 * _rear.x + 0.12 * skid_k
	var roll_want := clampf(0.06 * _yaw_rate * clampf(_speed / 6.0, 0.0, 1.0), -0.18, 0.18) + sway
	if dodging:
		var dd: Vector3 = bug._dodge_dir
		roll_want += 0.22 * dd.dot(rot.x)
	var lift_want := bob + 0.07 * _rear.x - 0.04 * _grip.x - 0.05 * _pull.x + float(act_k.get("lift_body", 0.0))
	pitch_want += float(act_k.get("pitch", 0.0))
	roll_want += float(act_k.get("roll", 0.0))
	_pitch = _spring(_pitch, pitch_want, 3.2, 0.42, dt)
	_roll = _spring(_roll, roll_want, 3.5, 0.5, dt)
	_lift = _spring(_lift, lift_want, 4.0, 0.42, dt)
	_push = _spring(_push, 0.04 * _pull.x, 8.0, 0.5, dt)
	var body_k := 0.0 if fp else 1.0
	var drop := float(_cfg.get("squeeze_drop", 0.4)) * _squeeze.x
	if _thorax:
		var th_rest: Transform3D = _rest[_thorax]
		var y := (_lift.x + float(act_k.get("lift", 0.0))) * body_k - drop * (0.35 if fp else 1.0)
		var shake: Vector3 = act_k.get("shake", Vector3.ZERO)
		_thorax.transform = Transform3D(Basis.from_euler(Vector3(_pitch.x, 0.0, _roll.x) * body_k + shake * body_k), th_rest.origin + Vector3(0, y, _push.x * body_k))
	var T: Transform3D = _thorax.transform * (_rest[_thorax] as Transform3D).affine_inverse() if _thorax else Transform3D.IDENTITY
	var Tinv := T.affine_inverse()
	_T = T

	# --- Legs -------------------------------------------------------------------------
	var stopped := _speed < 0.5
	var lead_len := duty * stride * 0.5
	var lift_h := clampf(0.1 + 0.018 * _speed, 0.1, 0.3) * lerpf(1.0, 0.3, _squeeze.x)
	var splay := 1.0 + 0.28 * _squeeze.x + 0.15 * _grip.x - 0.16 * _pull.x + float(act_k.get("splay", 0.0))
	var dead := (bug is Cockroach and (bug as Cockroach).is_playing_dead()) or absf(v.rotation.z) > 1.5
	var down := bug.knockdown > 0.0 or bug.knocked_out_left > 0.0
	var reach_up := _rear.x > 0.5
	var player := bug.can_process()
	var chord_min := 9.0
	var recheck: Foot = null
	_reground_t -= dt
	if player and _reground_t <= 0.0 and not _feet.is_empty():
		_reground_t = 0.05
		_reground_i = (_reground_i + 1) % _feet.size()
		recheck = _feet[_reground_i]
	for f in _feet:
		var home := f.home
		if fp and f.row == 0:
			home = f.hip + Basis(Vector3.UP, f.side * FP_FRONT_REACH) * (home - f.hip)
			# Long legs reach further out in first person (the spider's), so
			# their knees come down in front of the eyes, not above them.
			var out_k := float(_cfg.get("fp_front_out", 1.0))
			home = f.hip + Vector3((home.x - f.hip.x) * out_k, home.y - f.hip.y, (home.z - f.hip.z) * out_k)
		var rel := home - f.hip
		home = f.hip + Vector3(rel.x * splay, rel.y, rel.z * (1.0 + 0.1 * _squeeze.x))
		# On the floor: never above it, and never below (the spider's long
		# run-3 legs rest a quarter-unit under it).
		home.y = _floor_y
		var want_pose := ""
		if dead:
			want_pose = "dead"
		elif down:
			want_pose = "down"
		elif not on_ground and not (act_k.get("pose_air", false) and (act_k["pose"] as Callable).call(f) != null):
			want_pose = "air"
		elif f.row == 0 and reach_up:
			want_pose = "rear"
		elif act_k.get("leg", null) == f:
			want_pose = "groom"
		elif act_k.has("pose") and (act_k["pose"] as Callable).call(f) != null:
			want_pose = "sig"
		var foot: Vector3
		var tel := f.tarsus_el + 0.12 * _squeeze.x + 0.15 * _grip.x + float(act_k.get("tarsus", 0.0))
		if want_pose != "":
			if not f.posed:
				f.posed = true
				f.swinging = false
				f.pose = inv * f.foot_w
				f.pose_vel = Vector3.ZERO
			var target := _pose_target(f, want_pose, home, act_k, vy)
			var hz := 2.5 if want_pose == "dead" else (float(act_k.get("pose_hz", 7.0)) if want_pose == "sig" else 7.0)
			for i in 3:
				var sp := _spring(Vector2(f.pose[i], f.pose_vel[i]), target[i], hz, 0.7, dt)
				f.pose[i] = sp.x
				f.pose_vel[i] = sp.y
			foot = xf * (T * (Tinv * f.pose))
			tel = f.tarsus_el + (0.5 if want_pose == "air" else 0.25)
		else:
			if f.posed:
				# Back on its feet: stand where the foot is, then step home.
				f.posed = false
				f.planted = _ground(f.foot_w, up, xf, player)
				f.cool = false
			var home_w := xf * home
			# Land ahead along the hip's own travel, by half the stance, and
			# slide the stance along that line to stay inside the leg's
			# reach (front feet work behind their rest spot, back feet ahead).
			var hv := inv.basis * f.hip_vel
			hv.y = 0.0
			var lead := Vector3.ZERO
			var spd := hv.length()
			if spd > 0.3:
				var u := Vector2(hv.x, hv.z) / spd
				var h := lead_len * clampf(spd / 2.0, 0.0, 1.0)
				var hy := _floor_y - f.hip.y - f.tarsus * sin(f.tarsus_el)
				var r_reach := sqrt(maxf(pow(0.95 * (f.femur + f.tibia), 2.0) - hy * hy, 0.01)) + f.tarsus * cos(f.tarsus_el)
				var o := Vector2(home.x - f.hip.x, home.z - f.hip.z)
				var ou := o.dot(u)
				var disc := ou * ou - (o.length_squared() - r_reach * r_reach)
				var c := 0.0
				if disc > 0.0:
					var s_lo := -ou - sqrt(disc)
					var s_hi := -ou + sqrt(disc)
					chord_min = minf(chord_min, s_hi - s_lo)
					c = clampf(0.0, s_lo + h, s_hi - h) if s_hi - s_lo >= 2.0 * h else 0.5 * (s_lo + s_hi)
				lead = xf.basis * Vector3(u.x, 0.0, u.y) * (c + h)
			var target_w := home_w + lead
			var off := (-float(f.order) / (2.0 * _rows)) if creep else (0.5 * f.group)
			var p := fposmod(_phi + off, 1.0)
			var in_win := p < swing_frac
			if f.swinging:
				f.s += maxf(dphi / f.sf, dt / 0.3)
				if f.s >= 1.0:
					f.swinging = false
					f.planted = _ground(target_w, up, xf, player)
			elif in_win and f.cool:
				f.cool = false
				if not (stopped and f.planted.distance_to(_on_plane(target_w, inv, xf)) < 0.04):
					_lift_off(f, swing_frac)
			elif not in_win:
				f.cool = true
			if not f.swinging:
				if _skid > 0.0:
					# Braced feet slide with the skid.
					f.planted += vflat * dt * 0.55
				var hip_w := xf * (T * f.hip)
				var reach := (f.femur + f.tibia + f.tarsus) * 1.02 * sy
				if f.planted.distance_to(hip_w) > reach or f.planted.distance_to(home_w) > stride * 0.9 + 0.35:
					_lift_off(f, swing_frac)
				elif f == recheck and f.planted.distance_to(_ground(f.planted, up, xf, player)) > 0.04:
					# What it stood on is gone (or has moved): step down onto
					# whatever is there now.
					_lift_off(f, swing_frac)
			if f.swinging:
				var e := f.s * f.s * (3.0 - 2.0 * f.s)
				var tw := _on_plane(target_w, inv, xf)
				foot = f.lift_from.lerp(tw, e) + up * lift_h * sy * sin(PI * f.s)
				tel = f.tarsus_el + 0.35 * sin(PI * f.s) - 0.15 * smoothstep(0.7, 1.0, f.s)
			else:
				foot = f.planted
				var u := (Tinv * (inv * foot) - home).dot(Vector3(0, 0, -1)) / maxf(lead_len, 0.1)
				tel += clampf(-u, -1.0, 1.0) * 0.16
		f.foot_w = foot
		_solve(f, Tinv * (inv * foot), tel, T)

	_half_max = maxf(chord_min * 0.5, 0.15)

	# --- Head, antennae, palps, abdomen, cerci, wing covers --------------------------------
	_upper_body(dt, act_k, fp)
	_copy_bones()


## Steps the leg off from where it stands.
func _lift_off(f: Foot, swing_frac: float) -> void:
	f.swinging = true
	f.s = 0.0
	f.sf = maxf(swing_frac, 0.12)
	f.lift_from = f.planted


## A world point moved onto the local floor plane.
func _on_plane(p: Vector3, inv: Transform3D, xf: Transform3D) -> Vector3:
	var l := inv * p
	l.y = _floor_y
	return xf * l


## Where a foot lands: the real surface for the player's bug (one ray at
## touchdown), else the floor plane.
func _ground(p: Vector3, up: Vector3, xf: Transform3D, ray: bool = true) -> Vector3:
	var inv := xf.affine_inverse()
	var flat := _on_plane(p, inv, xf)
	if not ray or bug == null or not bug.can_process() or not bug.is_inside_tree():
		return flat
	var h := 0.5 * xf.basis.y.length()
	_query.from = flat + up * h
	_query.to = flat - up * h
	var hit := bug.get_world_3d().direct_space_state.intersect_ray(_query)
	return hit.position if not hit.is_empty() else flat


func _pose_target(f: Foot, kind: String, home: Vector3, act: Dictionary, vy: float) -> Vector3:
	var out := Vector3(f.side, 0, 0)
	match kind:
		"dead":
			# On its back: legs curled toward the belly, a slow twitch.
			var tw := sin(_t * (1.3 + f.order * 0.37) + f.order) * 0.06 * float(sin(_t * 0.7 + f.order) > 0.6)
			return f.hip + out * 0.2 + Vector3(0, -0.26 + tw, (f.row - 1) * 0.12)
		"down":
			var k := sin(_t * (3.0 + f.order * 0.5) + f.order * 1.7) * 0.08
			return f.hip + out * 0.3 + Vector3(0, -0.15 + k, (f.row - 1) * 0.2)
		"air":
			# Rising: legs trail back; falling: they reach down for the landing.
			var reach := clampf(-vy / 6.0, 0.0, 1.0)
			var trail := home + Vector3(-f.side * 0.05, 0.16, 0.18)
			var land := home + Vector3(f.side * 0.06, -0.08, -0.04 * (1 - f.row))
			return trail.lerp(land, reach)
		"rear":
			return f.hip + out * 0.22 + Vector3(0, 0.16, -0.32 + 0.04 * sin(_t * 9.0 + f.side))
		"groom":
			return act.get("target", home)
		"sig":
			return (act["pose"] as Callable).call(f)
	return home


## Two-bone knee solve in the leg's own vertical plane, plus the tarsus.
## `foot_b` is in the body's rest frame; T places the body.
func _solve(f: Foot, foot_b: Vector3, tel: float, T: Transform3D) -> void:
	var to := foot_b - f.hip
	var hd := Vector2(to.x, to.z)
	var hlen := hd.length()
	if hlen < 0.02:
		hd = Vector2(f.side, 0.0)
		hlen = 0.02
	else:
		hd /= hlen
	var ah := hlen - f.tarsus * cos(tel)
	var av := to.y - f.tarsus * sin(tel)
	var d := sqrt(ah * ah + av * av)
	var dc := clampf(d, absf(f.femur - f.tibia) + 0.02, (f.femur + f.tibia) * 0.999)
	f.overreach = d - dc
	var g := atan2(av, ah)
	var a1 := acos(clampf((f.femur * f.femur + dc * dc - f.tibia * f.tibia) / (2.0 * f.femur * dc), -1.0, 1.0))
	var alpha := g + a1
	var kx := f.femur * cos(alpha)
	var ky := f.femur * sin(alpha)
	var sc := dc / maxf(d, 0.0001)
	var ax := ah * sc
	var ay := av * sc
	var beta := atan2(ay - ky, ax - kx)
	var t_el := atan2(to.y - ay, hlen - ax)
	var yaw := atan2(-f.side * hd.y, f.side * hd.x)
	f.leg.transform = T * Transform3D(Basis.from_euler(Vector3(0.0, yaw, f.side * alpha)), f.hip)
	f.knee.rotation = Vector3(0.0, 0.0, f.side * (beta - alpha))
	f.ankle.rotation = Vector3(0.0, 0.0, f.side * (t_el - beta))


## The foot tip in the world as drawn this frame (forward kinematics of the
## pivots against the body transform they were solved for).
func foot_tip_world(i: int) -> Vector3:
	var f := _feet[i]
	return _last_xf * ((f.leg.transform * f.knee.transform * f.ankle.transform) * Vector3(f.side * f.tarsus, 0, 0))


func foot_overreach(i: int) -> float:
	return _feet[i].overreach


func foot_count() -> int:
	return _feet.size()


func foot_planted(i: int) -> bool:
	return not _feet[i].swinging and not _feet[i].posed


func _upper_body(dt: float, act: Dictionary, fp: bool) -> void:
	var sensing := bug.sense_active
	var moving := clampf(_speed / 6.0, 0.0, 1.0)
	# Head leads the turn; dips to taste; startles back.
	if _head:
		var hy_want := clampf(_yaw_rate * 0.07, -0.25, 0.25) + float(act.get("head_yaw", 0.0))
		var hp_want := (-0.18 if sensing else 0.0) + 0.14 * _pull.x + float(act.get("head_pitch", 0.0)) - 0.1 * _rear.x
		_head_yaw = _spring(_head_yaw, hy_want, 4.5, 0.6, dt)
		_head_pitch = _spring(_head_pitch, hp_want, 4.5, 0.55, dt)
		var hr: Transform3D = _rest[_head]
		var k := 0.25 if fp else 1.0
		var hb := float(act.get("head_back", 0.0)) * k
		_head.transform = Transform3D(Basis.from_euler(Vector3(_head_pitch.x * k, _head_yaw.x * k, 0.0)), hr.origin + Vector3(0, -0.4 * hb, hb))
	var head_now := _thorax.transform * _head.transform if _thorax and _head else Transform3D.IDENTITY
	# Antennae: a new look every so often (faster while sensing), lag on
	# acceleration, tips follow late; swept back flat in the Squeeze.
	for e in _feelers:
		if _t >= e.next_look:
			e.next_look = _t + (_rng.randf_range(0.15, 0.45) if sensing else _rng.randf_range(0.4, 1.6))
			var amp := 0.6 if sensing else 0.32
			e.look = Vector2(_rng.randf_range(-0.2, 0.32) * amp / 0.32, _rng.randf_range(-amp, amp))
		var want := e.look * (1.0 - 0.5 * moving) + Vector2(-0.12 * moving, -0.1 * moving)
		want.x += clampf(-_accel * 0.012, -0.4, 0.4)
		want.y += clampf(-_side_accel * 0.01, -0.3, 0.3) * e.side
		want = want.lerp(Vector2(-0.35, -0.75), _squeeze.x)
		want = want.lerp(Vector2(0.35, 0.15), _rear.x * 0.7)
		if act.get("feeler", 0.0) == e.side:
			want = Vector2(-0.95, 0.35)
		if act.has("feelers"):
			want = (act["feelers"] as Callable).call(e, want)
		var hz := 7.0 if sensing else 4.5
		var sx := _spring(Vector2(e.off.x, e.vel.x), want.x, hz, 0.55, dt)
		var syv := _spring(Vector2(e.off.y, e.vel.y), want.y, hz, 0.55, dt)
		e.off = Vector2(sx.x, syv.x)
		e.vel = Vector2(sx.y, syv.y)
		var t1 := _spring(Vector2(e.t_off.x, e.t_vel.x), clampf(-e.vel.x * 0.05, -0.5, 0.5) - 0.04, 6.5, 0.4, dt)
		var t2 := _spring(Vector2(e.t_off.y, e.t_vel.y), clampf(-e.vel.y * 0.05, -0.5, 0.5), 6.5, 0.4, dt)
		e.t_off = Vector2(t1.x, t2.x)
		e.t_vel = Vector2(t1.y, t2.y)
		var u1 := _spring(Vector2(e.t2_off.x, e.t2_vel.x), clampf(-e.t_vel.x * 0.05, -0.5, 0.5) - 0.03, 8.0, 0.35, dt)
		var u2 := _spring(Vector2(e.t2_off.y, e.t2_vel.y), clampf(-e.t_vel.y * 0.05, -0.5, 0.5), 8.0, 0.35, dt)
		e.t2_off = Vector2(u1.x, u2.x)
		e.t2_vel = Vector2(u1.y, u2.y)
		var vis := e.node.visible
		# An elbowed antenna's scape stands higher, and some spread wider
		# (not in first person, where the antennae frame the view).
		var lift := 0.0 if fp else float(_cfg.get("antenna_lift", 0.0))
		var base := e.base
		if fp:
			# First person keeps today's framing: the antennae lean in.
			base.y = -base.y / float(_cfg.get("antenna_spread", 1.0))
		e.node.transform = head_now * Transform3D(Basis.from_euler(base + Vector3(lift + e.off.x, e.off.y * e.side, 0.0)), e.rest_head.origin)
		e.node.visible = vis
		if e.tip:
			e.tip.rotation = e.tip_rest + Vector3(e.t_off.x, e.t_off.y * e.side, 0.0)
		if e.tip2:
			e.tip2.rotation = e.tip2_rest + Vector3(e.t2_off.x, e.t2_off.y * e.side, 0.0)
	# Palps: small twitches often, quick while sensing or grooming.
	for i in _palps.size():
		if _t >= _palp_next[i]:
			var busy := sensing or act.has("feeler") or _act == "taste"
			_palp_next[i] = _t + (_rng.randf_range(0.06, 0.18) if busy else _rng.randf_range(0.25, 1.1))
			_palp_off[i] = Vector4(_rng.randf_range(-0.35, 0.3), _rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.4, 0.3), 0.0)
		var p := _palps[i]
		var side := float(p.get_meta(&"side", 1.0))
		var cur := p.rotation - (_rest[p] as Transform3D).basis.get_euler()
		var kk := clampf(18.0 * dt, 0.0, 1.0)
		var po := _palp_off[i]
		if act.has("palps"):
			var o: Vector3 = (act["palps"] as Callable).call(i, side)
			po = Vector4(o.x, o.y, o.z, 0.0)
		p.rotation = (_rest[p] as Transform3D).basis.get_euler() + cur.lerp(Vector3(po.x, po.y * side, 0.0), kk)
		var tipn := p.get_node_or_null("Tip") as Node3D
		if tipn:
			tipn.rotation.x = lerpf(tipn.rotation.x, po.z, kk)
	# Abdomen: breathes, trails the turn, droops when rearing; the plates
	# part (pale skin shows) when it stretches.
	_breath += dt * lerpf(2.2, 6.0, moving)
	var stretch := 0.005 * (0.5 + 0.5 * sin(_breath)) + 0.024 * _squeeze.x + 0.008 * _rear.x - 0.006 * _pull.x + float(act.get("stretch", 0.0))
	for i in _plates.size():
		var pr: Transform3D = _rest[_plates[i]]
		_plates[i].position = pr.origin + Vector3(0, -0.006 * _squeeze.x, stretch)
	if _belly:
		_belly_yaw = _spring(_belly_yaw, clampf(-_yaw_rate * 0.05, -0.16, 0.16), 2.8, 0.45, dt)
		_belly_pitch = _spring(_belly_pitch, clampf(_accel * 0.004, -0.08, 0.08) - 0.12 * _rear.x + 0.05 * _squeeze.x + float(act.get("belly", 0.0)), 2.8, 0.45, dt)
		var br: Transform3D = _rest[_belly]
		_belly.transform = Transform3D(br.basis * Basis.from_euler(Vector3(_belly_pitch.x, _belly_yaw.x, 0.0)), br.origin)
	_cerci_yaw = _spring(_cerci_yaw, clampf(-_belly_yaw.y * 0.4, -0.4, 0.4), 4.0, 0.3, dt)
	for c in _cerci:
		var cr: Transform3D = _rest[c]
		var side := float(c.get_meta(&"side", 1.0))
		c.transform = Transform3D(cr.basis * Basis.from_euler(Vector3(-0.15 * _squeeze.x, _cerci_yaw.x + 0.1 * side * _squeeze.x, 0.0)), cr.origin)
	# Wing covers: lift in the air and on a startle, settle with a wobble
	# (a cricket's chirp raises them and shivers them against each other).
	var air := 1.0 if _was_air else 0.0
	_wing_lift = _spring(_wing_lift, 0.22 * air - 0.03 * _squeeze.x + 0.05 * _rear.x + float(act.get("covers", 0.0)), 5.0, 0.35, dt)
	for w in _wings:
		var wr: Transform3D = _rest[w]
		var side := float(w.get_meta(&"side", 1.0))
		var sh := _shiver * sin(_t * 75.0 + side) if not _reduced else 0.0
		w.transform = Transform3D(wr.basis * Basis.from_euler(Vector3(-maxf(_wing_lift.x, -0.04), side * (maxf(_wing_lift.x, 0.0) * 0.35 + sh), 0.0)), wr.origin)
	# Jaws (mandibles, fangs): small chews often, wide while busy.
	for j in _jaws:
		var jr: Transform3D = _rest[j]
		var side := float(j.get_meta(&"side", 1.0))
		var busy := sensing or _act == "taste" or act.has("jaws")
		var open := float(act.get("jaws", 0.0)) + (0.25 * maxf(sin(_t * 9.0 + side), 0.0) if busy else 0.06 * maxf(sin(_t * 2.1 + side * 1.3), 0.0))
		j.transform = Transform3D(jr.basis * Basis(Vector3.UP, -side * open), jr.origin)
	# A fly's proboscis: folded under the head, swung down to dab.
	if _proboscis:
		_dab = _spring(_dab, float(act.get("proboscis", 0.0)), 7.0, 0.6, dt)
		var pr: Transform3D = _rest[_proboscis]
		_proboscis.transform = Transform3D(pr.basis * Basis(Vector3.RIGHT, lerpf(-1.0, -0.35, clampf(_dab.x, 0.0, 1.0))), pr.origin)
	# The ant's gaster: pumps with the breath, tips down to lay a trail.
	if _gaster:
		var gr: Transform3D = _rest[_gaster]
		_curl = _spring(_curl, float(act.get("gaster", 0.0)), 3.5, 0.5, dt)
		_gaster.transform = Transform3D(gr.basis * Basis(Vector3.RIGHT, _curl.x + 0.03 * sin(_breath)), gr.origin)
	_wings_tick(dt, act)
	if _glow_mat:
		# Lantern: lit while it flies, breathing slowly (under 1 Hz); a flare
		# on Flash; dark the moment it lands (the game's own rule).
		var lit := bug.has_method("is_glowing") and bool(bug.call("is_glowing"))
		_flare = maxf(_flare - dt * 2.2, 0.0)
		var breathe := 0.85 + 0.15 * sin(_t * TAU * 0.6)
		_glow_k = lerpf(_glow_k, (breathe if lit else 0.06), 1.0 - exp(-6.0 * dt))
		_glow_mat.emission_energy_multiplier = _glow_base * (_glow_k + 5.0 * _flare * _flare)


## Idles on random timers (small ones often, big ones rarely). Returns what
## the current idle asks of the body.
func _act_tick(dt: float, on_ground: bool) -> Dictionary:
	var out := {}
	var still := bug.motion == BugBase.Motion.STILL and on_ground and not bug.is_squeezing and bug.knockdown <= 0.0
	if _act != "" and not still:
		_end_act()
	if _act == "":
		if not still:
			_idle_wait = maxf(_idle_wait, _rng.randf_range(0.8, 2.0))
			return out
		_idle_wait -= dt
		if _idle_wait <= 0.0:
			var r := _rng.randf()
			if r < 0.32 and bug.still_time > 1.5 and not _feelers.is_empty():
				_start_act("groom", 2.4)
			elif r < 0.32 and bug.still_time > 1.5 and _cfg.has("habit"):
				# No antennae to groom (the fly): its own habit instead.
				_start_act(String(_cfg["habit"]), float(_cfg.get("habit_len", 1.0)))
			elif r < 0.55:
				_start_act("look", _rng.randf_range(0.7, 1.4))
			elif r < 0.75:
				_start_act("taste", 1.0)
			elif r < 0.9:
				_start_act("shift", 0.3)
			else:
				# The rare big idle: each kind's own habit (a push-up by default).
				_start_act(String(_cfg.get("habit", "pushup")), float(_cfg.get("habit_len", 1.0)))
		return out
	_act_t += dt
	var k := clampf(_act_t / _act_len, 0.0, 1.0)
	match _act:
		"groom":
			# A front leg lifts the antenna and draws it down through the mouth.
			var f := _front_foot(_act_side)
			if f and _head:
				var head_now := _thorax.transform * _head.transform
				var mid := head_now * ((_rest[_head] as Transform3D).affine_inverse() * Vector3(_act_side * 0.16, 0.12, -1.05))
				var mouth := head_now * ((_rest[_head] as Transform3D).affine_inverse() * Vector3(_act_side * 0.05, -0.18, -0.88))
				var tgt := mid
				if k > 0.25:
					tgt = mid.lerp(mouth, smoothstep(0.25, 0.85, k))
				if k > 0.88:
					tgt = mouth.lerp(f.home, smoothstep(0.88, 1.0, k))
				out["leg"] = f
				out["target"] = tgt
			out["feeler"] = _act_side
			out["head_pitch"] = -0.2
			out["head_yaw"] = 0.12 * _act_side
		"look":
			out["head_yaw"] = sin(k * PI) * 0.22 * _act_side
		"taste":
			out["head_pitch"] = -0.28 * sin(k * PI)
		"shift":
			if _act_t <= dt * 1.5 and not _feet.is_empty():
				var f := _feet[_rng.randi_range(0, _feet.size() - 1)]
				if not f.swinging and not f.posed:
					_lift_off(f, 0.3)
		"pushup":
			out["lift"] = 0.05 * sin(k * PI)
			out["stretch"] = 0.006 * sin(k * PI)
	if _act_t >= _act_len:
		_end_act()
	return out


func _start_act(a: String, length: float) -> void:
	_act = a
	_act_t = 0.0
	_act_len = length
	_act_side = -1.0 if _rng.randf() < 0.5 else 1.0


func _end_act() -> void:
	_act = ""
	_idle_wait = _rng.randf_range(1.2, 4.5)


func _front_foot(side: float) -> Foot:
	for f in _feet:
		if f.row == 0 and f.side == side:
			return f
	return null


## The skinned body follows the pivots; a hidden pivot (the first-person view
## hides the body's antennae) folds its bones away.
func _copy_bones() -> void:
	for i in range(1, _bones.size()):
		var n := _bones[i]
		if n == null:
			continue
		var t := n.transform
		if i in _ride:
			t = _T * t
		if not n.visible:
			t = t.scaled_local(Vector3.ONE * 0.001)
		_sk.set_bone_pose(i, t)
	for k in _wing_bones.size():
		_sk.set_bone_pose(_wing_bones[k], _wing_pose(k))
	for k in _shell_bones.size():
		_sk.set_bone_pose(_shell_bones[k], _shell_pose(k))


# --- Wings ----------------------------------------------------------------------------------

## Flight wings (fly, firefly): folded back over the body at rest, spread
## and beating in flight (a see-through blur card shows the stroke; reduced
## motion holds them still mid-stroke), held spread in a glide. A ladybug's
## hind wings unfold from under its lifted shells the same way.
func _wings_tick(dt: float, act: Dictionary) -> void:
	var flying := bug is Fly and (bug as Fly).flying
	var gliding := flying and (bug as Fly).gliding
	var fluttering := bug is Ladybug and (bug as Ladybug).fluttering
	var beating := (flying and not gliding) or fluttering
	_flap += dt * TAU * 9.5
	if not _wing_bones.is_empty():
		_fold = _spring(_fold, 0.0 if flying else 1.0, 5.0 if flying else 2.4, 0.75, dt)
	if not _hind.is_empty():
		_hind_open = _spring(_hind_open, 1.0 if fluttering else float(act.get("hind", 0.0)), 4.0, 0.8, dt)
		var open := clampf(_hind_open.x, 0.0, 1.0)
		for h in _hind:
			var hr: Transform3D = _rest[h]
			var side := -1.0 if String(h.name).ends_with("L") else 1.0
			var yaw := -side * (PI * 0.5 - 0.2) * (1.0 - open)
			var b := hr.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -side * _wing_stroke(beating, false) * open)
			h.transform = Transform3D(b.scaled(Vector3.ONE * lerpf(0.05, 1.0, smoothstep(0.0, 0.35, open))), hr.origin)
	_shell_extra = _spring(_shell_extra, float(act.get("shells", 0.0)), 6.0, 0.5, dt)
	for b in _blurs:
		b.visible = beating and not _reduced and (_hind.is_empty() or _hind_open.x > 0.6)


func _wing_stroke(beating: bool, gliding: bool) -> float:
	if gliding:
		return 0.35
	if not beating:
		return 0.0
	return 0.25 if _reduced else sin(_flap) * 0.9


func _wing_pose(k: int) -> Transform3D:
	var n := _wing_nodes[k]
	var r: Transform3D = _rest[n]
	var side := -1.0 if String(n.name).ends_with("L") else 1.0
	var flying := bug is Fly and (bug as Fly).flying
	var stroke := _wing_stroke(flying and not (bug as Fly).gliding, flying and (bug as Fly).gliding) if bug is Fly else 0.0
	var f := clampf(_fold.x, 0.0, 1.0)
	var yaw := -side * float(_cfg.get("wing_fold", PI * 0.5 - 0.42)) * f
	var b := r.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -side * (stroke * (1.0 - f) - 0.08 * f))
	if _cfg.get("wing_hide", false):
		# Folded away under the wing cases (the firefly's).
		b = b.scaled(Vector3.ONE * lerpf(1.0, 0.05, smoothstep(0.55, 1.0, f)))
	return _T * Transform3D(b, r.origin)


## A wing case: lifted tail-first from its front hinge, rolled out and its
## tail swung wide (how far: ladybug.gd's own opening, or a signature move).
func _shell_pose(k: int) -> Transform3D:
	var n := _shell_nodes[k]
	var r: Transform3D = _rest[n]
	var side := -1.0 if String(n.name).ends_with("L") else 1.0
	var open := clampf(maxf(absf(n.rotation.z) / 0.9, _shell_extra.x), 0.0, 1.0)
	var h := Vector3(0.0, 0.1, -0.26)
	var R := Basis(Vector3.UP, side * 0.6 * open) * Basis(Vector3.BACK, side * 0.7 * open) * Basis(Vector3.RIGHT, -0.62 * open)
	return _T * (Transform3D(r.basis, r.origin) * Transform3D(R, h - R * h))


# --- Signature moves ---------------------------------------------------------------------

func _on_move_used(move: StringName) -> void:
	if not _v2_on:
		return
	match move:
		&"decoys":
			_start_sig("drum", 1.5)
		&"stink":
			_start_sig("stink", 1.7)
		&"chirp":
			_start_sig("chirp", 0.9)
		&"leap":
			_kick = 0.3
		&"flash":
			_flare = 1.0
			_start_sig("flare", 0.9)
		&"takeoff":
			_start_sig("takeoff", 0.25)
		&"web":
			_start_sig("web", 0.4)


func _start_sig(n: String, length: float) -> void:
	_sig = n
	_sig_t = 0.0
	_sig_len = length


## What the bug's own moves ask of the body this frame ({} for nothing):
## the same keys an idle uses (head_pitch, feeler, ...) plus pitch, roll,
## lift_body, splay, tarsus, pose (Callable(foot) -> Visual-space target or
## null), feelers (Callable(feeler, want) -> want), covers, jaws, gaster,
## hind.
func _sig_tick(dt: float, on_ground: bool) -> Dictionary:
	var k := 0.0
	if _sig != "":
		_sig_t += dt
		k = clampf(_sig_t / _sig_len, 0.0, 1.0)
		if _sig_t >= _sig_len:
			_sig = ""
	var env := smoothstep(0.0, 0.15, k) * smoothstep(1.0, 0.8, k)
	match _kind:
		"ant":
			return _sig_ant(k, env, on_ground)
		"stink":
			return _sig_stink(k, env, on_ground)
		"lady":
			return _sig_lady(dt, k, env, on_ground)
		"cricket":
			return _sig_cricket(dt, env, on_ground)
		"spider":
			return _sig_spider(dt)
		"fly", "firefly":
			return _sig_fly(k, env, on_ground)
	return {}


## Ant, the recruit drum (decoys): gaster tip down to lay a trail, head low,
## antennae drumming the floor left-right (slow in reduced motion).
## Idle "taste" taps the floor with the antennae tips (trail check).
func _sig_ant(_k: float, env: float, on_ground: bool) -> Dictionary:
	if _sig == "drum" and on_ground:
		var rate := TAU * (1.5 if _reduced else 5.0)
		return {"gaster": 0.7 * env, "head_pitch": -0.28 * env, "lift_body": -0.02 * env, "jaws": 0.2 * env,
			"feelers": func(e: Feeler, want: Vector2) -> Vector2:
				var tap := 0.5 + 0.5 * sin(_t * rate + (PI * 0.5 if e.side > 0.0 else 0.0))
				return want.lerp(Vector2(-0.55 - 0.35 * tap, 0.25), env)}
	if _act == "taste":
		var tap_k := sin(_act_t / _act_len * PI)
		return {"idle": true, "head_pitch": -0.2 * tap_k, "feelers": func(e: Feeler, want: Vector2) -> Vector2:
			var tap := 0.5 + 0.5 * sin(_t * TAU * 2.2 + (PI if e.side > 0.0 else 0.0))
			return want.lerp(Vector2(-0.5 - 0.3 * tap, 0.15), tap_k)}
	return {}


## Stink bug, the stink stance (Stink): a quick crouch, then up on straight
## legs with the rear tipped up toward the threat, a short shudder as it
## fires (none in reduced motion), antennae flicked back.
## Idle "tremor" (its habit): body braced and still, antennae low, the
## abdomen drumming a vibration message into the floor.
func _sig_stink(k: float, _env: float, on_ground: bool) -> Dictionary:
	if _sig == "stink" and on_ground:
		var crouch := smoothstep(0.0, 0.04, k) * smoothstep(0.13, 0.06, k)
		var up := smoothstep(0.06, 0.2, k) * smoothstep(1.0, 0.78, k)
		var fire := smoothstep(0.12, 0.17, k) * smoothstep(0.4, 0.3, k)
		var out := {"lift_body": -0.035 * crouch + 0.09 * up, "pitch": -0.16 * up, "splay": -0.14 * up, "tarsus": 0.15 * up,
			"head_pitch": -0.12 * up, "stretch": 0.012 * fire,
			"feelers": func(e: Feeler, want: Vector2) -> Vector2:
				return want.lerp(Vector2(0.3, -0.65 - 0.05 * e.side * 0.0), maxf(up, crouch))}
		if not _reduced:
			out["shake"] = Vector3(0.0, 0.0, 0.045 * fire * sin(_t * TAU * 11.0))
		return out
	if _act == "tremor":
		var hold := smoothstep(0.0, 0.15, _act_t / _act_len) * smoothstep(1.0, 0.85, _act_t / _act_len)
		var hz := 2.0 if _reduced else 13.0
		var pulse := sin(_t * TAU * hz) * (0.5 + 0.5 * sin(_t * TAU * 1.4))
		var out := {"idle": true, "lift_body": -0.015 * hold, "head_pitch": -0.1 * hold,
			"stretch": (0.003 if _reduced else 0.006) * hold * pulse,
			"feelers": func(_e: Feeler, want: Vector2) -> Vector2:
				return want.lerp(Vector2(-0.4, 0.05), hold)}
		if not _reduced:
			out["shake"] = Vector3(0.006 * hold * pulse, 0.0, 0.0)
		return out
	return {}


## Ladybug. Shell up: the full tuck - legs and antennae drawn under the
## dome, head pulled in, the dome pressed to the floor. Flutter: the cases
## lift and the hind wings unfold and beat (_wings_tick). After a flutter,
## and now and then standing still (its habit), the wing tidy: the cases
## crack open twice and the hind-wing tips are tucked back in.
func _sig_lady(dt: float, k: float, env: float, on_ground: bool) -> Dictionary:
	var lb := bug as Ladybug
	_tuck = _spring(_tuck, 1.0 if lb.shelled else 0.0, 4.0, 0.9, dt)
	if lb.fluttering:
		_was_flutter = true
	elif _was_flutter and on_ground:
		_was_flutter = false
		_sig = "tidy"
		_sig_t = 0.0
		_sig_len = 1.4
	if _tuck.x > 0.01:
		var tk := clampf(_tuck.x, 0.0, 1.0)
		return {"lift_body": -0.07 * tk, "head_back": 0.07 * tk, "head_pitch": 0.2 * tk, "pose_hz": 9.0, "tarsus": 0.3 * tk,
			"pose": func(f: Foot) -> Variant:
				if tk <= 0.3:
					return null
				return f.hip + Vector3(f.side * 0.05, -0.12, 0.02 * (1 - f.row)),
			"feelers": func(_e: Feeler, want: Vector2) -> Vector2:
				return want.lerp(Vector2(-0.9, -0.9), tk)}
	var tidy := 0.0
	if _sig == "tidy" and on_ground:
		tidy = k
	elif _act == "tidy":
		tidy = clampf(_act_t / _act_len, 0.0, 1.0)
	if tidy > 0.0:
		# Two cracks open; the hind-wing tips peek out, then are tucked in.
		var crack := maxf(sin(clampf(tidy / 0.45, 0.0, 1.0) * PI), sin(clampf((tidy - 0.5) / 0.45, 0.0, 1.0) * PI))
		var out := {"shells": 0.16 * crack, "hind": 0.1 * crack, "head_pitch": -0.08 * crack}
		if _act == "tidy":
			out["idle"] = true
		return out
	if _sig != "" and _sig != "tidy":
		return {"head_pitch": -0.1 * env}
	return {}


## Cricket. Charging a leap: the coil - body low, the hind legs fold tight
## with the knees high, front legs braced. The leap: the hind legs kick
## straight back (0.3 s), then trail; the front legs reach ahead to land.
## Chirp: the wing covers lift and shiver against each other (only lift in
## reduced motion). Its habit, the long sweep: one antenna swept right back
## along the body, then the other.
func _sig_cricket(dt: float, env: float, on_ground: bool) -> Dictionary:
	var cr := bug as Cricket
	_coil = _spring(_coil, clampf(0.4 + cr.charge / Cricket.MAX_CHARGE, 0.0, 1.0) if cr.charging else 0.0, 6.0, 0.8, dt)
	_kick = maxf(_kick - dt, 0.0)
	_shiver = env if _sig == "chirp" else 0.0
	if _kick > 0.0:
		var kk := _kick / 0.3
		return {"pose_air": true, "pose_hz": 24.0 if kk > 0.4 else 12.0, "pitch": 0.1 * kk,
			"pose": func(f: Foot) -> Variant:
				if f.row == 2:
					return f.hip + Vector3(f.side * 0.12, -0.18, 1.12)
				if f.row == 0:
					return f.hip + Vector3(f.side * 0.12, -0.08, -0.45)
				return null,
			"feelers": func(_e: Feeler, want: Vector2) -> Vector2:
				return want.lerp(Vector2(0.15, -0.35), kk)}
	if _coil.x > 0.01 and on_ground:
		var ck := clampf(_coil.x, 0.0, 1.0)
		return {"lift_body": -0.05 * ck, "pitch": 0.07 * ck, "head_pitch": 0.08 * ck, "pose_hz": 9.0, "tarsus": 0.2 * ck,
			"pose": func(f: Foot) -> Variant:
				if f.row != 2:
					return null
				return f.home.lerp(f.hip + Vector3(f.side * 0.2, f.home.y - f.hip.y + 0.03, 0.08), 0.75 * ck),
			"splay": 0.1 * ck,
			"feelers": func(_e: Feeler, want: Vector2) -> Vector2:
				return want.lerp(Vector2(0.2, -0.25), 0.6 * ck)}
	if _sig == "chirp":
		return {"covers": 0.3 * env, "head_pitch": -0.05 * env, "lift_body": 0.015 * env}
	if _act == "sweep":
		var kk := clampf(_act_t / _act_len, 0.0, 1.0)
		# First one antenna, then the other, swept back along the body.
		var first := sin(clampf(kk / 0.5, 0.0, 1.0) * PI)
		var second := sin(clampf((kk - 0.5) / 0.5, 0.0, 1.0) * PI)
		return {"idle": true, "head_yaw": 0.1 * _act_side * (first - second),
			"feelers": func(e: Feeler, want: Vector2) -> Vector2:
				var mine := first if e.side == _act_side else second
				return want.lerp(Vector2(0.25, -2.0), mine)}
	return {}


## Spider. Ripple listen (while its sense is on): legs planted wide, body
## low, the front pair raised and hovering, palps up. On the web zip its legs
## tuck in close. Its habit: palp drumming, the two palps tapping the floor
## in turn (slow in reduced motion).
func _sig_spider(dt: float) -> Dictionary:
	var sp := bug as Spider
	_listen = _spring(_listen, 1.0 if sp.sense_active and sp.on_surface() and _speed < 1.0 else 0.0, 4.0, 0.85, dt)
	if sp.zipping:
		return {"pose_air": true, "pose_hz": 10.0, "head_pitch": 0.1,
			"pose": func(f: Foot) -> Variant:
				return f.hip + Vector3(f.side * 0.32, 0.08, (f.row - 1.5) * 0.14),
			"palps": func(_i: int, _side: float) -> Vector3:
				return Vector3(0.5, -0.2, 0.4)}
	if _listen.x > 0.01:
		var lk := clampf(_listen.x, 0.0, 1.0)
		var hz := 0.5 if _reduced else 1.3
		return {"splay": 0.16 * lk, "lift_body": -0.06 * lk, "pitch": 0.05 * lk, "pose_hz": 6.0,
			"pose": func(f: Foot) -> Variant:
				if f.row != 0 or lk < 0.3:
					return null
				return f.hip + Vector3(f.side * 0.42, 0.32 + 0.04 * sin(_t * TAU * hz + f.side), -0.62),
			"palps": func(_i: int, side: float) -> Vector3:
				return Vector3(-0.35 * lk, 0.12 * lk, -0.2 * lk + 0.05 * sin(_t * TAU * hz * 1.5 + side))}
	if _act == "drum":
		var kk := clampf(_act_t / _act_len, 0.0, 1.0)
		var env := sin(kk * PI)
		var hz := 1.2 if _reduced else 4.0
		return {"idle": true, "head_pitch": -0.06 * env, "lift_body": -0.015 * env,
			"palps": func(i: int, _side: float) -> Vector3:
				var tap := maxf(sin(_t * TAU * hz + float(i) * PI), 0.0)
				return Vector3((0.45 * tap - 0.1) * env, 0.0, 0.35 * tap * env)}
	return {}


## Fly and firefly. Take-off: the legs kick down. In flight: legs dangle
## (the firefly's wing cases held up and out). Landed: the fly's signature
## hand-rub - front feet rubbed together, then wiped over the eyes, then
## the hind legs drawn over the wings; it tastes with a proboscis dab (its
## habit). The firefly's Flash: the abdomen dips and the lantern flares;
## its habit, the hind legs polishing the lantern.
func _sig_fly(_k: float, env: float, on_ground: bool) -> Dictionary:
	var fl := bug as Fly
	var firefly := _kind == "firefly"
	if _sig == "takeoff":
		return {"pose_air": true, "pose_hz": 20.0, "covers": 0.5 if firefly else 0.0,
			"pose": func(f: Foot) -> Variant:
				return f.hip + Vector3(f.side * 0.14, -0.34, 0.02 * (f.row - 1))}
	if fl.flying and not on_ground:
		var out := {"pose_air": true, "pose_hz": 6.0, "covers": 0.55 if firefly else 0.0,
			"pose": func(f: Foot) -> Variant:
				var sway := 0.02 * sin(_t * 2.3 + f.order)
				return f.hip + Vector3(f.side * 0.17, -0.22 + sway, 0.05 + 0.07 * f.row)}
		if firefly and _sig == "flare":
			out["belly"] = 0.3 * env
		return out
	if firefly and _sig == "flare":
		return {"belly": 0.25 * env, "covers": 0.3 * env, "head_pitch": -0.08 * env}
	if _act == "rub":
		var kk := clampf(_act_t / _act_len, 0.0, 1.0)
		var rate := TAU * (1.0 if _reduced else 3.2)
		var front := smoothstep(0.0, 0.08, kk) * smoothstep(0.72, 0.64, kk)
		var eyes := smoothstep(0.42, 0.48, kk) * smoothstep(0.72, 0.66, kk)
		var hind := smoothstep(0.7, 0.78, kk) * smoothstep(1.0, 0.94, kk)
		return {"idle": true, "pitch": 0.1 * front - 0.07 * hind, "head_pitch": -0.12 * front, "pose_hz": 12.0,
			"head_yaw": 0.08 * sin(_t * rate * 0.5) * eyes,
			"pose": func(f: Foot) -> Variant:
				if f.row == 0 and front > 0.3:
					var rub := Vector3(f.side * (0.035 + 0.025 * sin(_t * rate)), -0.16 + 0.02 * cos(_t * rate), -0.62)
					var wipe := Vector3(f.side * 0.2, 0.04 + 0.06 * sin(_t * rate * 0.6 + f.side), -0.5)
					return rub.lerp(wipe, eyes)
				if f.row == 2 and hind > 0.3:
					return f.hip + Vector3(f.side * 0.12, 0.22 + 0.04 * sin(_t * rate * 0.8), 0.32 + 0.08 * sin(_t * rate * 0.8 + 1.0))
				return null}
	if _act == "taste" and not firefly:
		var dab := sin(clampf(_act_t / _act_len, 0.0, 1.0) * PI)
		return {"idle": true, "proboscis": dab, "head_pitch": -0.18 * dab, "lift_body": -0.02 * dab}
	if _act == "polish":
		var kk := clampf(_act_t / _act_len, 0.0, 1.0)
		var on := smoothstep(0.0, 0.12, kk) * smoothstep(1.0, 0.88, kk)
		var rate := TAU * (0.8 if _reduced else 2.4)
		return {"idle": true, "pitch": -0.06 * on, "belly": 0.12 * on, "pose_hz": 10.0,
			"pose": func(f: Foot) -> Variant:
				if f.row != 2 or on < 0.3:
					return null
				return f.hip + Vector3(f.side * (0.04 + 0.04 * sin(_t * rate + f.side)), -0.08, 0.5 + 0.06 * cos(_t * rate))}
	return {}

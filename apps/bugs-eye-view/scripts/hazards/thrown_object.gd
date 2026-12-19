class_name ThrownObject
extends Hazard
## Something a person throws at a bug they can't reach: a slipper, a kitchen
## sponge or a balled-up sheet of paper. It sits in their hand while they wind
## up (a ring already marks where it will land), flies in an arc, hits like a
## swat where it lands, bounces, lies there a moment and fades away.
##
## A lob (`lob = true`, Dec 2026): trash tossed at a bug seen from across the
## room - a banana peel, an apple core, a crushed can, an empty chip bag or a
## ball of paper. It goes up, hangs in the air a moment (floating, turning
## over), then drops onto the marked spot. `landed` tells the thrower.

signal landed(hit: bool)

enum Kind { SLIPPER, SPONGE, PAPER, BANANA, CORE, CAN, CHIPS }
enum { HELD, FLY, BOUNCE, REST, FADE }

const REST_TIME := 3.0
const FADE_TIME := 0.4
const BOUNCE_TIME := 0.35

var kind: int = Kind.PAPER
## Did it hit the bug where it landed (for tests).
var hit_bug := false
## A floaty lob (trash) rather than a fast throw.
var lob := false
## Flight time of a lob (set before `release`).
var lob_time := 1.8
## How long the lob takes to rise, how long it hangs (fractions of the flight).
const LOB_RISE := 0.38
const LOB_HANG := 0.24
var _phase := HELD
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _windup := 0.6
var _flight := 0.7
var _apex := 6.0
var _rest_y := 0.6
var _bounce_dir := Vector3.ZERO
var _spin := Vector3.RIGHT
var _holder: Human
var _mesh: MeshInstance3D


static func make(k: int) -> ThrownObject:
	var o := ThrownObject.new()
	o.kind = k
	o.name = "Thrown" + ["Slipper", "Sponge", "Paper", "BananaPeel", "AppleCore", "Can", "ChipBag"][k]
	return o


## Is this kind a piece of trash (what's lobbed from across the room)?
static func is_trash(k: int) -> bool:
	return k == Kind.PAPER or k >= Kind.BANANA


func _setup() -> void:
	hit_cause = &"trash" if lob else &"thrown"
	can_rebound = false
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mesh"
	match kind:
		Kind.SLIPPER:
			# A soft slipper: a long, flat, rounded shape (built here, at
			# run time, so no builder code is needed in the game).
			var c := CapsuleMesh.new()
			c.radius = 1.8
			c.height = 9.0
			c.radial_segments = 14
			c.rings = 4
			_mesh.mesh = c
			_mesh.rotation = Vector3(PI * 0.5, 0, 0)
			_mesh.scale = Vector3(1.0, 1.0, 0.45)
			_mesh.material_override = load("res://assets/materials/cloth_blue.tres")
			impact_radius = 3.0
			_rest_y = 0.8
		Kind.SPONGE:
			var b := BoxMesh.new()
			b.size = Vector3(3.6, 1.5, 2.4)
			_mesh.mesh = b
			_mesh.material_override = load("res://assets/materials/sponge.tres")
			impact_radius = 2.6
			_rest_y = 0.75
		Kind.BANANA:
			# A peel: a soft yellow curve, a dark stem at one end.
			var c := CapsuleMesh.new()
			c.radius = 1.0
			c.height = 7.0
			c.radial_segments = 10
			c.rings = 3
			_mesh.mesh = c
			_mesh.rotation = Vector3(PI * 0.5, 0, 0.3)
			_mesh.scale = Vector3(1.3, 1.0, 0.55)
			_mesh.material_override = load("res://assets/materials/cheese.tres")
			_add_part(CylinderMesh.new(), "dark_wood", Vector3(0, 0, -3.8), Vector3(0.35, 0.9, 0.35), Vector3(PI * 0.5, 0, 0))
			impact_radius = 2.4
			_rest_y = 0.6
		Kind.CORE:
			# An apple core: pale flesh pinched in the middle, red at both ends.
			var cy := CylinderMesh.new()
			cy.top_radius = 0.7
			cy.bottom_radius = 0.7
			cy.height = 3.2
			cy.radial_segments = 10
			_mesh.mesh = cy
			_mesh.material_override = load("res://assets/materials/ceramic_skin.tres")
			for y: float in [-1.6, 1.6]:
				_add_part(SphereMesh.new(), "apple_red", Vector3(0, y, 0), Vector3(1.35, 0.55, 1.35))
			impact_radius = 2.2
			_rest_y = 1.3
		Kind.CAN:
			# A crushed soda can.
			var cy := CylinderMesh.new()
			cy.top_radius = 1.2
			cy.bottom_radius = 1.2
			cy.height = 4.0
			cy.radial_segments = 12
			_mesh.mesh = cy
			_mesh.scale = Vector3(1.0, 0.55, 1.15)
			_mesh.rotation = Vector3(0.25, 0, 0.15)
			_mesh.material_override = load("res://assets/materials/soda_red.tres")
			impact_radius = 2.4
			_rest_y = 1.0
		Kind.CHIPS:
			# An empty chip bag, scrunched flat.
			var b := BoxMesh.new()
			b.size = Vector3(3.6, 0.7, 4.4)
			_mesh.mesh = b
			_mesh.rotation = Vector3(0.2, 0.4, -0.15)
			_mesh.material_override = load("res://assets/materials/chip_bag.tres")
			impact_radius = 2.6
			_rest_y = 0.5
		_:
			# Balled-up paper: a few big facets read as crumpled.
			var s := SphereMesh.new()
			s.radius = 1.5
			s.height = 2.7
			s.radial_segments = 7
			s.rings = 4
			_mesh.mesh = s
			_mesh.material_override = load("res://assets/materials/paper.tres")
			impact_radius = 2.3
			_rest_y = 1.3
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh)
	_spin = Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()


## A second piece (a stem, an apple's ends), riding on the main mesh.
func _add_part(m: PrimitiveMesh, material: String, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	if m is SphereMesh:
		(m as SphereMesh).radial_segments = 8
		(m as SphereMesh).rings = 4
		(m as SphereMesh).radius = 1.0
		(m as SphereMesh).height = 2.0
	elif m is CylinderMesh:
		(m as CylinderMesh).radial_segments = 6
		(m as CylinderMesh).top_radius = 1.0
		(m as CylinderMesh).bottom_radius = 1.0
		(m as CylinderMesh).height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	mi.material_override = load("res://assets/materials/%s.tres" % material)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.add_child(mi)


## Picked up for a throw at `target`: held in the hand for `windup` seconds
## (the ring warns from now) until Human releases it.
func hold(by: Human, target: Vector3, windup: float) -> void:
	owner_threat = by
	_holder = by
	_to = target
	_windup = maxf(windup, 0.2)
	_phase = HELD
	_t = 0.0
	busy = true
	var est := lob_time if lob else clampf(by.hand_position().distance_to(target) / 50.0, 0.45, 1.0)
	PerceptionSystem.warn_strike(target, _windup + est, impact_radius)


## Let go from `from`: it flies in an arc onto the marked spot.
func release(from: Vector3) -> void:
	_from = from
	var dist := from.distance_to(_to)
	_flight = clampf(dist / 50.0, 0.45, 1.0)
	_apex = clampf(dist * 0.15, 2.0, 9.0)
	if lob:
		_flight = lob_time
		# Up well above the hand: a high, slow toss.
		_apex = clampf(dist * 0.22, 9.0, 18.0)
	var flat := Vector3(_to.x - from.x, 0, _to.z - from.z)
	_bounce_dir = flat.normalized() if flat.length() > 0.1 else Vector3.ZERO
	_phase = FLY
	_t = 0.0


## Dropped before it was thrown (they got stunned or lost you).
func drop() -> void:
	_holder = null
	hide_telegraph()
	_phase = FADE
	_t = 0.0
	busy = false


func _physics_process(delta: float) -> void:
	_t += delta
	match _phase:
		HELD:
			if _holder == null or not is_instance_valid(_holder):
				drop()
				return
			global_position = _holder.hand_position()
			show_telegraph(_to, impact_radius, _t / (_windup + 0.7))
		FLY:
			var s := minf(_t / _flight, 1.0)
			if lob:
				global_position = lob_point(_from, _to, _apex, s)
				# Tumbles slowly; light things (paper, a bag, a peel) flutter
				# while they hang (a slow sway, well under 3 Hz).
				var hang := 1.0 - absf(s - (LOB_RISE + LOB_HANG * 0.5)) * 3.0
				_mesh.rotate(_spin, delta * (2.5 if kind == Kind.CAN else 1.6))
				if kind != Kind.CAN and hang > 0.0:
					_mesh.rotation.z += sin(_t * 9.0) * hang * delta * 1.5
			else:
				global_position = _from.lerp(_to, s) + Vector3.UP * (4.0 * _apex * s * (1.0 - s))
				_mesh.rotate(_spin, delta * 9.0)
			show_telegraph(_to, impact_radius, (_windup + _t) / (_windup + _flight))
			if s >= 1.0:
				_land()
		BOUNCE:
			var u := minf(_t / BOUNCE_TIME, 1.0)
			var base := _to + Vector3.UP * (_rest_y - 0.5)
			global_position = base + _bounce_dir * (u * 1.6) + Vector3.UP * (sin(PI * u) * 1.3)
			_mesh.rotate(_spin, delta * 4.0 * (1.0 - u))
			if u >= 1.0:
				_phase = REST
				_t = 0.0
		REST:
			if _t >= REST_TIME:
				_phase = FADE
				_t = 0.0
		FADE:
			var f := minf(_t / FADE_TIME, 1.0)
			scale = Vector3.ONE * maxf(1.0 - f, 0.01)
			if f >= 1.0:
				queue_free()


## Where a lob is at `s` (0..1) of its flight: rises (most of the way across),
## hangs near the top drifting on, then drops almost straight down.
static func lob_point(from: Vector3, to: Vector3, apex: float, s: float) -> Vector3:
	var top := maxf(from.y, to.y) + apex
	var hang_end := top - apex * 0.08
	var y: float
	if s < LOB_RISE:
		var u := s / LOB_RISE
		y = lerpf(from.y, top, 1.0 - (1.0 - u) * (1.0 - u))
	elif s < LOB_RISE + LOB_HANG:
		var u := (s - LOB_RISE) / LOB_HANG
		y = lerpf(top, hang_end, u * u)
	else:
		var u := (s - LOB_RISE - LOB_HANG) / (1.0 - LOB_RISE - LOB_HANG)
		y = lerpf(hang_end, to.y, u * u)
	var h := 1.0 - pow(1.0 - s, 1.6)
	var flat := Vector3(from.x, 0, from.z).lerp(Vector3(to.x, 0, to.z), h)
	return Vector3(flat.x, y, flat.z)


func _land() -> void:
	var p := PerceptionSystem.player
	var before := p.health if p else 0.0
	resolve_impact(_to)
	hit_bug = p != null and (p.dead or p.health < before)
	var snd := &"thud"
	if kind == Kind.PAPER or kind == Kind.CHIPS:
		snd = &"clatter"
	elif kind == Kind.CAN:
		snd = &"clink"
	elif kind == Kind.BANANA or kind == Kind.CORE:
		snd = &"splat"
	AudioManager.play_at(snd, _to, -2.0 if not lob else -5.0, 1.4 if kind == Kind.SLIPPER else 1.8 if kind == Kind.PAPER else 1.2)
	PerceptionSystem.emit_world_noise(_to, 0.4)
	busy = false
	_phase = BOUNCE
	_t = 0.0
	landed.emit(hit_bug)

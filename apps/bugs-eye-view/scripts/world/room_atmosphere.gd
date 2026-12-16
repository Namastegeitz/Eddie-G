class_name RoomAtmosphere
extends Node3D
## Realism pass for every room (Dec 2026). Added by Level at start.
##  - Light from a dome instead of a flat ambient colour: brighter from above,
##    dim bounce from the floor, and glossy surfaces reflect it (all tiers;
##    costs nothing per frame). The backyard gets a real sky with a sun.
##  - More contrast: the sun carries more of the light, ambient less.
##  - Sunbeams through every window: an additive light shaft with drifting
##    dust (Medium+) and a pool of sunlight with shadows on the floor
##    (High+). They fade with the time of day and are off at night.
## Feature flag: RoomAtmosphere.enabled (on). Off = the rooms as before.

static var enabled := true

## Share of the old ambient light that stays (the dome adds direction).
const AMBIENT_SCALE := 0.7
## The sun carries more of the light.
const SUN_SCALE := 1.15
## How brightly the indoor dome fills the shade.
const INDOOR_FILL := 0.55
const BEAM_INTENSITY := 0.8
const DUST_MEDIUM := 40
const DUST_HIGH := 80

var env: Environment
var outdoor := false
var beams: Array[MeshInstance3D] = []
var dusts: Array[CPUParticles3D] = []
var pools: Array[SpotLight3D] = []
var _daylight := 1.0
var _beam_mat: ShaderMaterial


func setup(level: Node3D, environment: Environment, background: Color) -> void:
	name = "Atmosphere"
	env = environment
	outdoor = background.get_luminance() > 0.35
	_build_sky(background, env.ambient_light_color)
	if not outdoor:
		_build_window_beams(level)
	apply_quality()


func _build_sky(background: Color, ambient: Color) -> void:
	var m := ProceduralSkyMaterial.new()
	if outdoor:
		# A clear morning sky: deep blue overhead, pale haze at the horizon,
		# a warm sun disc where the room's sun light comes from.
		m.sky_top_color = Color(0.26, 0.45, 0.82)
		m.sky_horizon_color = Color(0.74, 0.82, 0.9)
		m.sky_curve = 0.12
		m.ground_horizon_color = Color(0.66, 0.68, 0.64)
		m.ground_bottom_color = Color(0.24, 0.25, 0.2)
		m.sun_angle_max = 12.0
		m.sun_curve = 0.08
		env.background_mode = Environment.BG_SKY
	else:
		# Indoors the "sky" is the room around you: light from the ceiling and
		# windows above, the walls at eye level, dark floor bounce below.
		m.sky_top_color = ambient
		m.sky_horizon_color = ambient * 0.78
		m.sky_curve = 0.3
		m.ground_horizon_color = (ambient * 0.5).lerp(background, 0.3)
		m.ground_bottom_color = (ambient * 0.26).lerp(Color(0.3, 0.2, 0.12), 0.3)
		m.sun_angle_max = 0.01
		m.sun_curve = 0.01
	# Indoors the dome only fills the shade a little: keep the deep shadows.
	m.sky_energy_multiplier = 1.0 if outdoor else INDOOR_FILL
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Filmic with more headroom: bright floors no longer wash out to white.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.0
	env.tonemap_exposure = 1.0


## Every "Window..." box in the room gets a sunbeam slanting down into it.
func _build_window_beams(level: Node3D) -> void:
	var center := Vector3.ZERO
	var floor_node := level.find_child("Floor", true, false) as Node3D
	if floor_node:
		center = floor_node.global_position
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = load("res://shaders/sunbeam.gdshader")
	_beam_mat.set_shader_parameter("intensity", BEAM_INTENSITY)
	_beam_mat.set_shader_parameter("beam_color", Color(1.0, 0.86, 0.62))
	for n in level.find_children("Window*", "MeshInstance3D", true, false):
		var w := n as MeshInstance3D
		var bm := w.mesh as BoxMesh
		if bm == null:
			continue
		var size := bm.size * w.global_basis.get_scale()
		# The window's normal is its thinnest axis, pointing into the room.
		var axis := Vector3.RIGHT if size.x <= minf(size.y, size.z) else (Vector3.BACK if size.z <= size.y else Vector3.UP)
		if axis == Vector3.UP:
			continue
		var inward := (w.global_basis * axis).normalized()
		var to_center := center - w.global_position
		to_center.y = 0.0
		if inward.dot(to_center) < 0.0:
			inward = -inward
		_add_beam(w.global_position, inward, size)


func _add_beam(origin: Vector3, inward: Vector3, size: Vector3) -> void:
	var dir := (inward * 0.78 + Vector3.DOWN * 0.62).normalized()
	var length := clampf(origin.y / maxf(-dir.y, 0.1), 10.0, 140.0)
	var radius := maxf(size.y, maxf(size.x, size.z)) * 0.42
	var beam := MeshInstance3D.new()
	beam.name = "Sunbeam"
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.45
	cyl.height = length
	cyl.radial_segments = 20
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var mid := origin + dir * length * 0.5
	var up := -dir
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	beam.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), mid)
	beams.append(beam)
	# Dust drifting in the beam.
	var d := CPUParticles3D.new()
	d.name = "SunbeamDust"
	d.amount = DUST_MEDIUM
	d.lifetime = 14.0
	d.preprocess = 14.0
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = Vector3(radius * 0.7, length * 0.35, radius * 0.7)
	d.direction = Vector3(0.2, 0.3, 0.1)
	d.spread = 180.0
	d.gravity = Vector3(0, -0.02, 0)
	d.initial_velocity_min = 0.05
	d.initial_velocity_max = 0.3
	d.scale_amount_min = 0.5
	d.scale_amount_max = 1.3
	d.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color = Color(1.0, 0.85, 0.6, 0.5)
	qm.albedo_texture = _dot()
	qm.disable_fog = true
	q.material = qm
	d.mesh = q
	add_child(d)
	d.global_transform = beam.global_transform
	dusts.append(d)
	# A pool of sunlight on the floor (High+, with shadows).
	var s := SpotLight3D.new()
	s.name = "SunPool"
	s.light_color = Color(1.0, 0.86, 0.64)
	s.light_energy = 5.0
	s.spot_range = length * 1.5
	s.spot_angle = rad_to_deg(atan(radius * 1.2 / length)) + 4.0
	s.spot_angle_attenuation = 0.6
	s.spot_attenuation = 0.4
	s.shadow_enabled = true
	s.shadow_blur = 1.5
	add_child(s)
	s.look_at_from_position(origin - dir * 2.0, origin + dir * length, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	pools.append(s)


func _dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t


func apply_quality() -> void:
	var med := GameManager.quality_at_least("medium")
	var high := GameManager.quality_at_least("high")
	var still := not bool(SaveSystem.get_setting("screen_shake", true))
	var lit := _daylight > 0.05
	# Low has no sunbeams adding light: a touch more exposure keeps it as
	# bright as before the realism pass.
	if env:
		env.tonemap_exposure = 1.0 if med else 1.2
	for b in beams:
		b.visible = med and lit
	for d in dusts:
		d.visible = med and lit
		var amount := DUST_HIGH if high else DUST_MEDIUM
		if d.amount != amount:
			d.amount = amount  # (setting it restarts the particles)
		d.speed_scale = 0.0 if still else 1.0
	for s in pools:
		s.visible = high and lit
	if _beam_mat:
		_beam_mat.set_shader_parameter("intensity", BEAM_INTENSITY * clampf(_daylight, 0.0, 1.0))
	for s in pools:
		s.light_energy = 5.0 * clampf(_daylight, 0.0, 1.0)


## 0 = night / lights out, 1 = full day (from Level._update_ambient).
func set_daylight(f: float) -> void:
	_daylight = f
	apply_quality()

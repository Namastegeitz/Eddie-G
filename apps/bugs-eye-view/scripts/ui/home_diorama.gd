class_name HomeDiorama
extends Node3D
## The home screen's set (visual upgrade, Dec 2026): a stone kitchen counter
## at bug scale with a tiled backsplash and a sunny window, real props as
## giant set pieces, the last-played bug alive on a crumb in front and the
## other unlocked bugs idling behind it, filmed in a slow dolly arc.
##
## Tiers (GameManager.quality_at_least): every tier gets the set, the warm
## key light, fog and the light shaft; Medium+ adds the drifting dust and the
## rim light; High+ adds shadows, glow and a reflection probe; Ultra adds
## ambient occlusion. Reduced motion (screen_shake off) holds the camera and
## the dust still.

## Feature flag: tap the scene to show the next unlocked bug as the hero.
static var hero_cycle_enabled := false

const MOTES_MEDIUM := 60
const MOTES_HIGH := 120
## Where the hero stands (top of its crumb) and what the camera looks at.
const HERO_CRUMB_SCALE := 2.4
const DOLLY_SECONDS := 28.0

var set_root: Node3D
var cam: Camera3D
var hero: Node3D
var hero_id: StringName = &""
var bugs: Array[Node3D] = []
var dust: CPUParticles3D
var env: Environment
var key_light: SpotLight3D
var room_light: DirectionalLight3D
var rim_light: OmniLight3D
var fill_light: DirectionalLight3D
var probe: ReflectionProbe
var shaft: MeshInstance3D
## Trophy shelf placement (main_menu builds the shelf into set_root).
var shelf_position := Vector3(-30, 0, -31)
var shelf_scale := 2.4

var focus := Vector3(0, 3.1, 0)
var portrait := false
var aspect := 16.0 / 9.0
var _t := 0.0
var _hero_top := 2.6
var _mats := {}


func build() -> Node3D:
	set_root = Node3D.new()
	set_root.name = "Set"
	add_child(set_root)
	_build_environment()
	_build_lights()
	_build_counter()
	_build_window()
	_build_props()
	_build_fork()
	_build_dominoes()
	_build_bugs()
	_build_air()
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.05
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	apply_quality()
	set_layout(false, 16.0 / 9.0)
	return set_root


# --- Look -----------------------------------------------------------------------

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.16, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.56, 0.52)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.06
	# Distance falloff: the far counter softens into warm haze (fakes depth of
	# field together with the pre-blurred window view).
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.7, 0.55)
	env.fog_light_energy = 0.7
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.0
	env.fog_height = 5.0
	env.fog_height_density = 0.0
	env.glow_intensity = 0.4
	env.glow_strength = 0.95
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.5
	we.environment = env
	add_child(we)


func _build_lights() -> void:
	# Warm morning sun through the window (back left), a cool fill from the
	# room, and a rim light behind the hero that traces its shell.
	key_light = SpotLight3D.new()
	key_light.name = "KeySun"
	key_light.light_color = Color(1.0, 0.84, 0.6)
	key_light.light_energy = 9.0
	key_light.spot_range = 130.0
	key_light.spot_angle = 24.0
	key_light.spot_angle_attenuation = 0.7
	key_light.spot_attenuation = 0.35
	key_light.shadow_blur = 1.4
	add_child(key_light)
	key_light.look_at_from_position(Vector3(-40, 50, -38), Vector3(-3, 0, -2), Vector3.UP)
	# Soft daylight bouncing around the room (keeps the shadows readable).
	room_light = DirectionalLight3D.new()
	room_light.name = "RoomLight"
	room_light.light_color = Color(1.0, 0.92, 0.82)
	room_light.light_energy = 0.45
	add_child(room_light)
	room_light.look_at_from_position(Vector3(-20, 40, 10), Vector3.ZERO, Vector3.UP)
	fill_light = DirectionalLight3D.new()
	var fill := fill_light
	fill.name = "Fill"
	fill.light_color = Color(0.62, 0.72, 1.0)
	fill.light_energy = 0.32
	add_child(fill)
	fill.look_at_from_position(Vector3(30, 18, 30), Vector3.ZERO, Vector3.UP)
	rim_light = OmniLight3D.new()
	rim_light.name = "Rim"
	rim_light.light_color = Color(1.0, 0.9, 0.72)
	rim_light.light_energy = 2.4
	rim_light.omni_range = 7.0
	rim_light.position = Vector3(-1.6, 5.2, -3.6)
	add_child(rim_light)


func apply_quality() -> void:
	var med := GameManager.quality_at_least("medium")
	var high := GameManager.quality_at_least("high")
	key_light.shadow_enabled = high
	env.glow_enabled = high
	env.ssao_enabled = GameManager.quality() == "ultra"
	rim_light.visible = med
	fill_light.visible = med
	if shaft:
		shaft.visible = med
	for m: StandardMaterial3D in _mats.values():
		if m.normal_texture:
			m.normal_enabled = med
	if dust:
		dust.visible = med
		dust.amount = MOTES_HIGH if high else MOTES_MEDIUM
	if high and probe == null:
		probe = ReflectionProbe.new()
		probe.name = "Probe"
		probe.size = Vector3(90, 40, 70)
		probe.position = Vector3(0, 12, -8)
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.intensity = 0.3
		probe.interior = true
		add_child(probe)
	elif probe and not high:
		probe.queue_free()
		probe = null


# --- Set --------------------------------------------------------------------------

## A set material from the game's .tres (or plain). `tiles` > 0: plain UV
## tiling (that many repeats across a plane) instead of the costlier
## triplanar mapping the game's materials use.
func _mat(base: String, tint: Color, rough: float, uv_units: float = 0.0, tiles: Vector2 = Vector2.ZERO) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [base, tint, rough, uv_units, tiles]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	var path := "res://assets/materials/%s.tres" % base
	if base != "" and ResourceLoader.exists(path):
		m = (load(path) as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		m = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	if uv_units > 0.0:
		m.uv1_scale = Vector3.ONE / uv_units
	if tiles != Vector2.ZERO:
		m.uv1_triplanar = false
		m.uv1_scale = Vector3(tiles.x, tiles.y, 1.0)
	_mats[key] = m
	return m


func _plane(size: Vector2, pos: Vector3, normal_up: bool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if normal_up:
		var pm := PlaneMesh.new()
		pm.size = size
		mi.mesh = pm
	else:
		var qm := QuadMesh.new()
		qm.size = size
		mi.mesh = qm
	mi.position = pos
	mi.material_override = mat
	set_root.add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	(parent if parent else set_root).add_child(mi)
	return mi


func _build_counter() -> void:
	# Polished granite counter (top at y = 0) and glazed cream tiles up to
	# the top of the frame (no empty sky). Flat planes with plain UV tiling.
	var stone := _mat("counter_stone", Color(0.44, 0.42, 0.41), 0.36, 0.0, Vector2(280.0 / 22.0, 190.0 / 22.0))
	_plane(Vector2(280, 190), Vector3(0, 0, -36), true, stone)
	var tiles := _mat("tile", Color(0.86, 0.8, 0.71), 0.16, 0.0, Vector2(280.0 / 34.0, 160.0 / 34.0))
	tiles.metallic_specular = 0.7
	_plane(Vector2(280, 160), Vector3(0, 80, -40.0), false, tiles)
	# The grout cove where counter meets wall.
	_box(Vector3(280, 0.7, 1.6), Vector3(0, 0.35, -39.6), _mat("", Color(0.46, 0.42, 0.36), 0.9))


func _build_window() -> void:
	# The right edge of a window in the backsplash, sunlit garden beyond
	# (pre-blurred: it always reads as far away).
	var frame := _mat("", Color(0.95, 0.93, 0.88), 0.55)
	var x0 := -78.0
	var x1 := -12.0
	var y0 := 12.0
	var y1 := 104.0
	var z := -39.6
	var pane := MeshInstance3D.new()
	pane.name = "WindowView"
	var q := QuadMesh.new()
	q.size = Vector2(x1 - x0, y1 - y0)
	pane.mesh = q
	pane.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_texture = load("res://assets/textures/home_backdrop.png")
	pm.albedo_color = Color(1.0, 0.97, 0.92)
	pm.disable_fog = true
	pane.material_override = pm
	set_root.add_child(pane)
	# Frame: sill, right jamb, a mullion.
	_box(Vector3(x1 - x0 + 6, 2.2, 6), Vector3((x0 + x1) * 0.5, y0 - 1.1, z + 2.0), frame)
	_box(Vector3(3.5, y1 - y0, 3.5), Vector3(x1 + 1.75, (y0 + y1) * 0.5, z + 0.8), frame)
	_box(Vector3(2.0, y1 - y0, 2.0), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z + 0.6), frame)
	# The sunbeam from the window across the counter.
	shaft = MeshInstance3D.new()
	shaft.name = "LightShaft"
	var a := Vector3(-40, 50, -38)
	var b := Vector3(-6, -2, -4)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 11.0
	cyl.bottom_radius = 17.0
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	shaft.mesh = cyl
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/light_shaft.gdshader")
	shaft.material_override = sm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_root.add_child(shaft)
	shaft.position = (a + b) * 0.5
	var up := (a - b).normalized()
	shaft.basis = Basis(up.cross(Vector3.FORWARD).normalized(), up, up.cross(Vector3.FORWARD).normalized().cross(up)).orthonormalized()


func _place(path: String, pos: Vector3, scl: float, yaw: float = 0.0) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.process_mode = Node.PROCESS_MODE_DISABLED
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	set_root.add_child(n)
	n.scale = Vector3.ONE * scl
	n.position = pos
	n.rotation.y = yaw
	return n


func _build_props() -> void:
	# The hero's crumb, front and centre: a giant bread crumb (the game's
	# crumb scenes are set dressing further back).
	var hero_crumb := _bread_crumb(Vector3(2.2, 1.3, 1.9), 3)
	hero_crumb.name = "HeroCrumb"
	set_root.add_child(hero_crumb)
	hero_crumb.position = Vector3(0, 0.55, 0)
	_hero_top = _top_of(hero_crumb)
	var side := _bread_crumb(Vector3(1.1, 0.7, 1.0), 8)
	set_root.add_child(side)
	side.position = Vector3(2.9, 0.3, 1.6)
	# Giant set pieces (scaled up: the camera is at bug height).
	_place("res://scenes/props/mug.tscn", Vector3(-31, 6.4, -27), 3.2, 0.8)
	_place("res://scenes/props/cereal_box.tscn", Vector3(23, 13.5, -28), 3.0, -0.25)
	_place("res://scenes/props/teacup.tscn", Vector3(13, 2.1, -11), 2.6, 2.4)
	for g in [Vector3(-15, 1.4, -13), Vector3(-17.2, 1.4, -14.6), Vector3(-16.0, 3.6, -13.9)]:
		_place("res://scenes/props/grape.tscn", g, 1.6)
	_place("res://scenes/props/pea.tscn", Vector3(4.6, 0.7, 2.6), 1.4)
	_place("res://scenes/props/pea.tscn", Vector3(5.8, 0.7, 1.4), 1.4)
	_place("res://scenes/props/bottle_cap.tscn", Vector3(-6.4, 0.45, 1.8), 2.2, 0.3)
	_place("res://scenes/world/crumb.tscn", Vector3(6.5, 0.48, -3.5), 1.5, 1.1)
	_place("res://scenes/world/crumb.tscn", Vector3(-3.2, 0.61, -11), 1.9, 2.0)
	_place("res://scenes/world/crumb.tscn", Vector3(8.5, 0.32, 4.5), 1.0, 0.2)
	var gold := _place("res://scenes/world/golden_crumb.tscn", Vector3(-13, 0.9, -4.5), 1.2, 0.6)
	if gold:
		var glow := gold.find_child("Glow", true, false) as OmniLight3D
		if glow:
			glow.light_energy *= 0.6


## A lumpy bread crumb: a noise-shaped sphere with a flat-ish base, toasted
## crust colours in the vertices and the stone map for pores.
func _bread_crumb(size: Vector3, seed_i: int) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 28
	sphere.rings = 16
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var nz := FastNoiseLite.new()
	nz.seed = seed_i
	nz.frequency = 1.0
	var golden := Color(0.93, 0.74, 0.44)
	var toast := Color(0.62, 0.38, 0.17)
	for i in verts.size():
		var n := verts[i].normalized()
		var d := 1.0 + nz.get_noise_3dv(n * 1.6) * 0.32 + nz.get_noise_3dv(n * 5.5) * 0.07
		var v := n * d
		if v.y < -0.3:
			v.y = -0.3 + (v.y + 0.3) * 0.15
		verts[i] = v * size
		cols[i] = golden.lerp(toast, clampf(0.45 + nz.get_noise_3dv(n * 3.0) * 0.9 + n.y * 0.25, 0.0, 1.0))
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat("", Color(1, 1, 1), 0.8)
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://assets/textures/stone.png")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/stone_n.png")
	m.normal_scale = 1.6
	m.uv1_triplanar = false
	m.uv1_scale = Vector3(4.0, 2.0, 1.0)
	mi.material_override = m
	return mi


func _top_of(n: Node3D) -> float:
	if n == null:
		return 2.6
	var top := 0.0
	var all: Array[Node] = n.find_children("*", "VisualInstance3D", true, false)
	all.append(n)
	for c in all:
		if not (c is VisualInstance3D):
			continue
		var vi := c as VisualInstance3D
		if vi is Light3D:
			continue
		top = maxf(top, (vi.global_transform * vi.get_aabb()).end.y)
	return top


func _build_fork() -> void:
	# A real fork lying on the counter: handle, neck, head and four tines,
	# brushed stainless steel.
	var steel := _mat("", Color(0.8, 0.81, 0.84), 0.32)
	steel.metallic = 0.92
	steel.albedo_texture = load("res://assets/textures/metal.png")
	steel.uv1_scale = Vector3(0.2, 3.0, 1.0)
	var fork := Node3D.new()
	fork.name = "Fork"
	set_root.add_child(fork)
	fork.position = Vector3(19, 0.0, 0)
	fork.rotation.y = 0.62
	# Built along -Z: handle at +Z, tines toward -Z.
	_box(Vector3(2.4, 0.55, 16), Vector3(0, 0.45, 8), steel, fork)
	var end := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.2
	cm.height = 0.55
	end.mesh = cm
	end.position = Vector3(0, 0.45, 16)
	end.material_override = steel
	fork.add_child(end)
	_box(Vector3(1.3, 0.5, 6), Vector3(0, 0.75, -2.6), steel, fork).rotation.x = 0.1
	_box(Vector3(3.4, 0.45, 3.0), Vector3(0, 1.05, -6.6), steel, fork)
	for i in 4:
		var x := -1.3 + i * 0.866
		var tine := _box(Vector3(0.42, 0.4, 7.0), Vector3(x, 1.2, -11.4), steel, fork)
		tine.rotation.x = -0.05
		var tip := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.21
		sp.height = 0.4
		tip.mesh = sp
		tip.position = Vector3(x, 1.38, -14.9)
		tip.material_override = steel
		fork.add_child(tip)


func _build_dominoes() -> void:
	# Toy dominoes in a short row, the last one tipped (the game's colours).
	var cols := [Color(0.85, 0.2, 0.18), Color(0.2, 0.45, 0.85), Color(0.95, 0.78, 0.2), Color(0.3, 0.7, 0.35)]
	for i in 4:
		var m := _mat("", cols[i], 0.4)
		var d := _box(Vector3(1.9, 3.8, 0.7), Vector3(15.5 + i * 2.1, 1.9, -4.5 - i * 0.6), m)
		d.rotation.y = 0.5
		if i == 3:
			d.rotation.x = -0.55
			d.position.y = 1.55


# --- Bugs ---------------------------------------------------------------------------

const EXTRA_SPOTS := [
	Vector3(-6.4, 1.35, 1.8), Vector3(-8.5, 0.6, -4.5), Vector3(-10, 0.6, -11.5),
	Vector3(2.5, 0.6, -9), Vector3(-2.5, 0.6, -13.5), Vector3(-13, 0.6, -5), Vector3(6, 0.6, -15),
]


func unlocked_bug_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in GameManager.BUG_IDS:
		if GameManager.get_bug_stats(id) and SaveSystem.is_bug_unlocked(id):
			out.append(id)
	return out


func _build_bugs() -> void:
	var ids := unlocked_bug_ids()
	if ids.is_empty():
		return
	var last := StringName(String(SaveSystem.data.get("last_bug", "cockroach")))
	hero_id = last if last in ids else ids[0]
	_spawn_bugs(ids)


func _spawn_bugs(ids: Array[StringName]) -> void:
	for b in bugs:
		b.queue_free()
	bugs.clear()
	hero = _spawn_bug(hero_id, Vector3(0, _hero_top + 0.55, 0.2), PI + 0.95)
	var i := 0
	for id in ids:
		if id == hero_id or i >= EXTRA_SPOTS.size():
			continue
		_spawn_bug(id, EXTRA_SPOTS[i], 0.4 + i * 0.9)
		i += 1


## A bug that lives but doesn't play: its gameplay is off, its rig keeps
## breathing, swaying its antennae and now and then cleaning them.
func _spawn_bug(id: StringName, pos: Vector3, yaw: float) -> Node3D:
	var stats := GameManager.get_bug_stats(id)
	var bug := (load(stats.scene_path) as PackedScene).instantiate() as Node3D
	bug.process_mode = Node.PROCESS_MODE_DISABLED
	set_root.add_child(bug)
	bug.position = pos
	bug.rotation.y = yaw
	if bug is BugBase:
		(bug as BugBase).still_time = 10.0
	for c in bug.get_children():
		if c is BugRig:
			c.process_mode = Node.PROCESS_MODE_ALWAYS
			(c as BugRig)._t = randf() * 5.0
	_hero_skin(bug, id)
	bugs.append(bug)
	return bug


## Optional art drop: assets/models/bugs/<id>_hero.glb replaces the built
## body for the home screen only.
func _hero_skin(bug: Node3D, id: StringName) -> void:
	var path := "res://assets/models/bugs/%s_hero.glb" % id
	if not ResourceLoader.exists(path):
		return
	var vis := bug.get_node_or_null("Visual") as Node3D
	var skin := (load(path) as PackedScene).instantiate() as Node3D
	if vis:
		vis.visible = false
	bug.add_child(skin)


func next_hero() -> void:
	var ids := unlocked_bug_ids()
	if ids.size() < 2:
		return
	hero_id = ids[(ids.find(hero_id) + 1) % ids.size()]
	_spawn_bugs(ids)


# --- Air ------------------------------------------------------------------------------

func _build_air() -> void:
	dust = CPUParticles3D.new()
	dust.name = "DustMotes"
	dust.amount = MOTES_MEDIUM
	dust.lifetime = 16.0
	dust.preprocess = 16.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(10, 12, 9)
	dust.direction = Vector3(0.3, 0.2, 0.1)
	dust.spread = 180.0
	dust.gravity = Vector3(0, -0.02, 0)
	dust.initial_velocity_min = 0.05
	dust.initial_velocity_max = 0.35
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.82, 0.55, 0.55)
	m.albedo_texture = _dot_texture()
	m.disable_fog = true
	q.material = m
	dust.mesh = q
	dust.position = Vector3(-16, 16, -18)
	set_root.add_child(dust)


func _dot_texture() -> Texture2D:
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


# --- Camera ----------------------------------------------------------------------------

## Portrait: hero in the middle third (logo above, buttons below).
## Landscape: hero in the left half, the menu on the right.
func set_layout(is_portrait: bool, view_aspect: float) -> void:
	portrait = is_portrait
	aspect = maxf(view_aspect, 0.2)
	_place_camera(_dolly())


func reduced_motion() -> bool:
	return not bool(SaveSystem.get_setting("screen_shake", true))


func _dolly() -> float:
	return 0.0 if reduced_motion() else sin(_t * TAU / DOLLY_SECONDS)


func _process(delta: float) -> void:
	var still := reduced_motion()
	if dust:
		dust.speed_scale = 0.0 if still else 1.0
	if still:
		return
	_t += delta
	_place_camera(_dolly())


func _place_camera(s: float) -> void:
	if cam == null:
		return
	focus = Vector3(0, _hero_top + 0.6, 0)
	var yaw := 0.2 + s * 0.24
	var dist := (6.8 if portrait else 6.2) - absf(s) * 0.4
	var height := 1.7
	cam.fov = 60.0 if portrait else 44.0
	cam.position = focus + Vector3(sin(yaw) * dist, height, cos(yaw) * dist)
	cam.look_at(focus, Vector3.UP)
	var half_v := tan(deg_to_rad(cam.fov) * 0.5) * dist
	var half_h := half_v * aspect
	if portrait:
		cam.h_offset = 0.0
		cam.v_offset = -0.16 * half_v
	else:
		cam.h_offset = 0.42 * half_h
		cam.v_offset = -0.06 * half_v

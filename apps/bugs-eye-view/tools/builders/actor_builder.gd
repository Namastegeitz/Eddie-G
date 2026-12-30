class_name ActorBuilder
## Builds the reusable actor scenes (bugs, threats, hazards, pickups, props,
## FX, camera) from primitives. Every scene keeps its look under a "Visual"
## node so real models can replace it without touching gameplay.

static func mat(n: String) -> Material:
	return load("res://assets/materials/%s.tres" % n)


static func own_all(root: Node, node: Node = null) -> void:
	if node == null:
		node = root
	for c in node.get_children():
		c.owner = root
		if c.scene_file_path == "":
			own_all(root, c)


static func pack(root: Node, path: String, force: bool) -> void:
	if not force and ResourceLoader.exists(path):
		root.free()
		return
	own_all(root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("pack failed %s" % path)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	err = ResourceSaver.save(ps, path)
	if err != OK:
		push_error("save failed %s" % path)
	root.free()


static func mesh(parent: Node, name: String, m: Mesh, material: String, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var unique := name
	var i := 2
	while parent.has_node(NodePath(unique)):
		unique = "%s%d" % [name, i]
		i += 1
	mi.name = unique
	mi.mesh = m
	mi.material_override = mat(material)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## A smooth tapered limb from joint point `a` (radius ra) to `b` (radius
## rb): its rounded ends sit exactly on the joints, so a limb that starts at
## `b` with the same radius meets it in a seamless ball joint at any angle.
static func bone(parent: Node, name: String, a: Vector3, b: Vector3, ra: float, rb: float, material: String,
		sx: float = 1.0, sz: float = 1.0) -> MeshInstance3D:
	var mi := mesh(parent, name, SmoothMesh.limb(ra, rb, a.distance_to(b), 14, 4, sx, sz), material)
	mi.transform = SmoothMesh.between(a, b)
	return mi


## Merges the plain mesh children of `parent` that share a material into one
## mesh per material (far fewer draw calls on phones, same look). Pivots
## (nodes with children) and names in `skip` stay separate. A merged mesh keeps
## the first part's name. Every part first gets soft shading baked into its
## vertex colours (undersides a touch darker), so parts blend into each other.
static func merge_meshes(parent: Node, skip: Array = []) -> void:
	var groups := {}
	var order: Array = []
	# Faces are built from many overlapping pieces: shade them only lightly so
	# no piece shows its own edge.
	var low := 0.95 if String(parent.name) in ["Head", "Gaze", "Lids"] else 0.82
	for c in parent.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_child_count() > 0 or mi.mesh == null or skip.has(String(mi.name)):
			continue
		mi.mesh = SmoothMesh.toned(mi.mesh, mi.transform.basis, low)
		var key: Material = mi.material_override
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		groups[key].append(mi)
	for key: Material in order:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var first := list[0] as MeshInstance3D
		var merged := MeshInstance3D.new()
		# Compressed vertices (16-bit positions, packed normals): about half the
		# download for the same shape.
		merged.mesh = st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		merged.material_override = key
		merged.cast_shadow = first.cast_shadow
		var keep_name := first.name
		var idx := first.get_index()
		for mi: MeshInstance3D in list:
			parent.remove_child(mi)
			mi.free()
		parent.add_child(merged)
		parent.move_child(merged, mini(idx, parent.get_child_count() - 1))
		merged.name = keep_name


## Small things stop drawing far away (they'd be a pixel or two anyway):
## fewer draw calls, smoother on phones. Lights fade out too.
static func _cull_far(root: Node, dist: float) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		g.visibility_range_end = dist
		g.visibility_range_end_margin = dist * 0.15
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		l.distance_fade_enabled = true
		l.distance_fade_begin = dist * 0.8
		l.distance_fade_length = dist * 0.2


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sphere(r: float, h: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = 20
	s.rings = 10
	return s


static func cyl(r: float, h: float, r2: float = -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	c.rings = 1
	return c


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c


static func shape(parent: Node, s: Shape3D, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, name: String = "Shape") -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = name
	cs.shape = s
	cs.position = pos
	cs.rotation = rot
	parent.add_child(cs)
	return cs


static func sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


static func box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func node3d(parent: Node, name: String, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


## Adds a model slot to a visual: a generated model with this id replaces
## every placeholder child except those named in `keep`.
static func add_skin(visual: Node3D, model_id: String, fit: Vector3, center: Vector3 = Vector3.ZERO,
		keep: Array = [], yaw_deg: float = 180.0) -> SkinAnchor:
	var a := SkinAnchor.new()
	a.name = "Skin"
	a.model_id = model_id
	a.fit_size = fit
	a.position = center
	a.yaw_offset_deg = yaw_deg
	var paths: Array[NodePath] = []
	for c in visual.get_children():
		if not keep.has(String(c.name)):
			paths.append(NodePath("../" + String(c.name)))
	a.hide_paths = paths
	visual.add_child(a)
	return a


static func scripted(type_node: Node, script_path: String, name: String) -> Node:
	type_node.name = name
	type_node.set_script(load(script_path))
	return type_node


# --- Bugs ---------------------------------------------------------------------

## One jointed leg: hip pivot (swings around Y, lifts around Z) -> femur ->
## knee pivot -> tibia -> foot. `fwd` angles it forward (+) or back (-).
## BugRig animates the pivots using the metadata stored here.
static func _leg(v: Node3D, name: String, side: float, fwd: float, hip: Vector3, femur: float, tibia: float,
		up: float, down: float, mat_f: String, mat_t: String, thick: float, group: int, spines: bool = false) -> Node3D:
	var pivot := node3d(v, name, hip)
	pivot.rotation = Vector3(0, side * fwd, side * up)
	pivot.set_meta(&"side", side)
	pivot.set_meta(&"group", group)
	pivot.set_meta(&"base_yaw", side * fwd)
	pivot.set_meta(&"base_z", side * up)
	# Tapered segments whose rounded ends meet at the joints (the same radius
	# either side), so the leg bends smoothly instead of kinking at a box edge.
	bone(pivot, "Femur", Vector3.ZERO, Vector3(side * femur, 0, 0), thick * 0.58, thick * 0.42, mat_f, 1.0, 0.85)
	var knee := node3d(pivot, "Knee", Vector3(side * femur, 0, 0))
	knee.rotation = Vector3(0, 0, -side * (up + down))
	mesh(knee, "Joint", sphere(thick * 0.4), mat_t)
	bone(knee, "Tibia", Vector3.ZERO, Vector3(side * tibia, 0, 0), thick * 0.42, thick * 0.28, mat_t, 1.0, 0.85)
	var ankle := Vector3(side * tibia, 0, 0)
	bone(knee, "Foot", ankle, ankle + Vector3(side * cos(0.6), sin(0.6), 0) * tibia * 0.32, thick * 0.28, thick * 0.15, mat_t, 1.0, 0.85)
	if spines:
		for k in 2:
			mesh(knee, "Spine", box(Vector3(0.015, 0.09, 0.015)), "roach_dark",
				Vector3(side * tibia * (0.35 + k * 0.3), thick * 0.5, 0), Vector3(0, 0, -side * 0.5))
	return pivot


## A two-segment antenna on a pivot (BugRig sways it).
static func _antenna(v: Node3D, name: String, side: float, pos: Vector3, seg: float, thick: float, material: String) -> Node3D:
	var a := node3d(v, name, pos)
	a.rotation = Vector3(0.3, side * 0.35, 0)
	a.set_meta(&"side", side)
	a.set_meta(&"base", a.rotation)
	bone(a, "Base", Vector3.ZERO, Vector3(0, 0, -seg), thick * 0.62, thick * 0.45, material)
	var tip := node3d(a, "Tip", Vector3(0, 0, -seg))
	tip.rotation = Vector3(0.12, side * 0.15, 0)
	bone(tip, "Whip", Vector3.ZERO, Vector3(0, 0, -seg * 1.15), thick * 0.45, thick * 0.2, material)
	return a


static func _merge_bug(v: Node3D) -> void:
	merge_meshes(v, ["Abdomen"])
	for n: Node in _pivots(v).slice(1):
		merge_meshes(n)


## `root` and every non-mesh node under it (collected before any merging).
static func _pivots(root: Node) -> Array:
	var out: Array = [root]
	for n in root.find_children("*", "Node3D", true, false):
		if not n is MeshInstance3D:
			out.append(n)
	return out


## A bug body: script, stats, collision; the caller fills "Visual".
static func _bug_root(script: String, node_name: String, stats_id: String) -> CharacterBody3D:
	var b := scripted(CharacterBody3D.new(), script, node_name) as CharacterBody3D
	b.set("stats", load("res://resources/bugs/%s.tres" % stats_id))
	shape(b, sphere_shape(0.35))
	return b


## The crumb-finding arrow the ground bugs' antennae sense shows.
static func _sense_arrow(b: Node) -> void:
	var arrow := node3d(b, "SenseArrow", Vector3(0, 1.4, 0))
	var am := mesh(arrow, "Arrow", PrismMesh.new(), "arrow", Vector3(0, 0, -0.6), Vector3(-PI * 0.5, 0, 0), Vector3(0.6, 0.8, 0.15))
	am.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _six_legs(v: Node3D, mat_f: String, mat_t: String, femur: float, tibia: float, up: float, down: float,
		thick: float, hip_x: float, hip_y: float, z0: float, dz: float, spines: bool = false) -> void:
	var fwd := [0.6, 0.0, -0.6]
	for i in 3:
		for x in [-1.0, 1.0]:
			_leg(v, "Leg%s%d" % ["L" if x < 0.0 else "R", i + 1], x, fwd[i], Vector3(x * hip_x, hip_y, z0 + i * dz),
				femur, tibia, up, down, mat_f, mat_t, thick, (i + (1 if x > 0.0 else 0)) % 2, spines)


## The five newer bugs: ant, cricket, ladybug, firefly, stink bug.
static func new_bugs(force: bool) -> void:
	# Ant: three-part body, pinched waist, elbowed antennae, mandibles.
	var a := _bug_root("res://scripts/bugs/ant.gd", "Ant", "ant")
	var av := node3d(a, "Visual")
	mesh(av, "Abdomen", sphere(0.3), "ant", Vector3(0, 0.02, 0.42), Vector3.ZERO, Vector3(0.85, 0.75, 1.2))
	mesh(av, "Waist", sphere(0.09), "ant", Vector3(0, -0.02, 0.1))
	mesh(av, "Thorax", sphere(0.17), "ant", Vector3(0, 0.0, -0.14), Vector3.ZERO, Vector3(0.8, 0.75, 1.5))
	mesh(av, "Head", sphere(0.19), "ant", Vector3(0, 0.03, -0.46), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
	for x in [-1.0, 1.0]:
		mesh(av, "Mandible", box(Vector3(0.04, 0.03, 0.15)), "ant", Vector3(x * 0.06, -0.05, -0.64), Vector3(0, x * 0.45, 0))
		mesh(av, "Eye", sphere(0.05), "spider_eye", Vector3(x * 0.14, 0.07, -0.52))
		_antenna(av, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.07, 0.12, -0.58), 0.3, 0.025, "ant")
	_six_legs(av, "ant", "ant", 0.3, 0.36, 0.55, 1.15, 0.035, 0.08, -0.04, -0.24, 0.08)
	_merge_bug(av)
	AntBody.build(av)
	add_skin(av, "bug_ant", Vector3(0.9, 0.5, 1.5), Vector3(0, 0.0, -0.05))
	_rig(a, "tripod")
	_sense_arrow(a)
	pack(a, "res://scenes/bugs/ant.tscn", force)

	# Cricket: long body, folded wings, huge jumping hind legs, long antennae.
	var c := _bug_root("res://scripts/bugs/cricket.gd", "Cricket", "cricket")
	var cv := node3d(c, "Visual")
	mesh(cv, "Abdomen", sphere(0.3), "cricket", Vector3(0, 0.05, 0.35), Vector3.ZERO, Vector3(0.85, 0.8, 1.6))
	mesh(cv, "Thorax", sphere(0.3), "cricket_dark", Vector3(0, 0.12, -0.25), Vector3.ZERO, Vector3(0.88, 0.68, 0.9))
	mesh(cv, "Head", sphere(0.24), "cricket_dark", Vector3(0, 0.12, -0.6))
	for x in [-1.0, 1.0]:
		mesh(cv, "Eye", sphere(0.07), "spider_eye", Vector3(x * 0.17, 0.22, -0.66))
		mesh(cv, "Wing", sphere(1.0), "cricket_dark", Vector3(x * 0.11, 0.33, 0.25), Vector3(0, -x * 0.05, 0), Vector3(0.12, 0.022, 0.5))
		mesh(cv, "Cercus", cyl(0.03, 0.4, 0.005), "cricket", Vector3(x * 0.09, 0.05, 0.95), Vector3(PI * 0.5, 0, -x * 0.3))
		_antenna(cv, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.08, 0.2, -0.78), 0.75, 0.02, "cricket")
	for i in 2:
		for x in [-1.0, 1.0]:
			_leg(cv, "Leg%s%d" % ["L" if x < 0.0 else "R", i + 1], x, [0.55, 0.05][i], Vector3(x * 0.2, -0.05, -0.35 + i * 0.2),
				0.3, 0.38, 0.4, 1.1, "cricket", "cricket_dark", 0.05, (i + (1 if x > 0.0 else 0)) % 2)
	for x in [-1.0, 1.0]:
		# The big jumping legs, folded high along the body.
		_leg(cv, "Leg%s3" % ("L" if x < 0.0 else "R"), x, -0.95, Vector3(x * 0.22, 0.0, 0.1),
			0.62, 0.66, 1.0, 1.75, "cricket", "cricket_dark", 0.1, 0 if x < 0.0 else 1, true)
	_merge_bug(cv)
	CricketBody.build(cv)
	add_skin(cv, "bug_cricket", Vector3(1.0, 0.8, 2.2), Vector3(0, 0.1, 0.0))
	_rig(c, "tripod")
	_sense_arrow(c)
	pack(c, "res://scenes/bugs/cricket.tscn", force)

	# Ladybug: red spotted dome (two wing cases that lift to flutter).
	var l := _bug_root("res://scripts/bugs/ladybug.gd", "Ladybug", "ladybug")
	var lv := node3d(l, "Visual")
	mesh(lv, "Underside", sphere(0.42), "ladybug_black", Vector3(0, -0.02, 0.05), Vector3.ZERO, Vector3(1.0, 0.45, 1.15))
	mesh(lv, "Pronotum", sphere(0.26), "ladybug_black", Vector3(0, 0.1, -0.38), Vector3.ZERO, Vector3(1.25, 0.6, 0.7))
	mesh(lv, "Head", sphere(0.15), "ladybug_black", Vector3(0, 0.02, -0.54))
	for x in [-1.0, 1.0]:
		mesh(lv, "Cheek", sphere(0.07), "plastic_white", Vector3(x * 0.22, 0.14, -0.44), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		_antenna(lv, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.06, 0.08, -0.64), 0.17, 0.02, "ladybug_black")
		var half := node3d(lv, "ShellL" if x < 0.0 else "ShellR", Vector3(x * 0.02, 0.12, 0.0))
		mesh(half, "Case", sphere(0.45), "ladybug_red", Vector3(x * 0.2, 0.0, 0.08), Vector3.ZERO, Vector3(0.52, 0.62, 1.08))
		for spot in [Vector3(0.2, 0.25, -0.12), Vector3(0.26, 0.2, 0.18), Vector3(0.12, 0.27, 0.36)]:
			mesh(half, "Spot", sphere(0.07), "ladybug_black", Vector3(x * spot.x, spot.y, spot.z), Vector3.ZERO, Vector3(1.0, 0.45, 1.0))
	_six_legs(lv, "ladybug_black", "ladybug_black", 0.2, 0.25, 0.2, 1.1, 0.04, 0.2, -0.08, -0.2, 0.2)
	_merge_bug(lv)
	LadybugBody.build(lv)
	add_skin(lv, "bug_ladybug", Vector3(1.0, 0.6, 1.2), Vector3(0, 0.0, 0.0))
	_rig(l, "tripod")
	_sense_arrow(l)
	pack(l, "res://scenes/bugs/ladybug.tscn", force)

	# Firefly: dark body, orange shield, glowing lantern tail, wings.
	var f := _bug_root("res://scripts/bugs/firefly.gd", "Firefly", "firefly")
	var fv := node3d(f, "Visual")
	mesh(fv, "Thorax", sphere(0.22), "firefly_body", Vector3(0, 0.05, -0.1), Vector3.ZERO, Vector3(1, 0.8, 1.3))
	mesh(fv, "Abdomen", sphere(0.24), "firefly_body", Vector3(0, 0.0, 0.4), Vector3.ZERO, Vector3(0.9, 0.75, 1.6))
	mesh(fv, "Lantern", sphere(0.2), "firefly_glow", Vector3(0, -0.03, 0.78), Vector3.ZERO, Vector3(0.85, 0.7, 1.0))
	mesh(fv, "Shield", sphere(0.22), "firefly_orange", Vector3(0, 0.15, -0.38), Vector3.ZERO, Vector3(1.25, 0.5, 0.9))
	mesh(fv, "Head", sphere(0.12), "firefly_body", Vector3(0, 0.05, -0.53))
	for x in [-1.0, 1.0]:
		mesh(fv, "Eye", sphere(0.06), "spider_eye", Vector3(x * 0.09, 0.07, -0.58))
		_antenna(fv, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.05, 0.1, -0.62), 0.3, 0.02, "firefly_body")
		var wing := node3d(fv, "WingL" if x < 0.0 else "WingR", Vector3(x * 0.15, 0.24, 0.0))
		mesh(wing, "Wing", sphere(0.5), "wing", Vector3(x * 0.42, 0, 0.15), Vector3(0, x * 0.2, 0), Vector3(0.85, 0.04, 0.38))
		mesh(wing, "Case", sphere(0.3), "firefly_body", Vector3(x * 0.12, 0.02, 0.3), Vector3.ZERO, Vector3(0.45, 0.2, 1.4))
	_six_legs(fv, "firefly_body", "firefly_body", 0.25, 0.3, 0.2, 1.1, 0.04, 0.13, -0.18, -0.22, 0.16)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(0.8, 1.0, 0.35)
	glow.omni_range = 6.0
	glow.light_energy = 1.4
	glow.position = Vector3(0, -0.05, 0.85)
	fv.add_child(glow)
	_merge_bug(fv)
	FireflyBody.build(fv)
	add_skin(fv, "bug_firefly", Vector3(0.9, 0.6, 1.5), Vector3(0, 0.0, 0.1), ["WingL", "WingR", "Glow"])
	_rig(f, "tripod")
	pack(f, "res://scenes/bugs/firefly.tscn", force)

	# Stink bug: broad shield shape, mottled, banded edges and legs.
	var k := _bug_root("res://scripts/bugs/stink_bug.gd", "StinkBug", "stink_bug")
	var kv := node3d(k, "Visual")
	mesh(kv, "Rim", sphere(0.56), "stink_edge", Vector3(0, -0.02, 0.15), Vector3.ZERO, Vector3(1.08, 0.24, 1.08))
	mesh(kv, "Shield", sphere(0.55), "stink", Vector3(0, 0.04, 0.15), Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	mesh(kv, "Shoulders", sphere(0.3), "stink", Vector3(0, 0.1, -0.36), Vector3.ZERO, Vector3(1.65, 0.45, 0.8))
	mesh(kv, "Head", sphere(0.15), "stink", Vector3(0, 0.07, -0.6), Vector3.ZERO, Vector3(1.0, 0.7, 1.1))
	for spot in [Vector3(-0.18, 0.22, 0.0), Vector3(0.2, 0.21, 0.1), Vector3(0.0, 0.23, 0.3), Vector3(-0.25, 0.18, 0.35), Vector3(0.28, 0.17, -0.2)]:
		mesh(kv, "Mottle", sphere(0.07), "stink_edge", spot, Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	for x in [-1.0, 1.0]:
		mesh(kv, "Eye", sphere(0.04), "spider_eye", Vector3(x * 0.1, 0.1, -0.68))
		_antenna(kv, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.06, 0.08, -0.72), 0.3, 0.025, "stink_edge")
	_six_legs(kv, "stink", "stink_edge", 0.28, 0.32, 0.3, 1.1, 0.05, 0.25, -0.06, -0.25, 0.22)
	_merge_bug(kv)
	StinkBugBody.build(kv)
	add_skin(kv, "bug_stink_bug", Vector3(1.4, 0.5, 1.4), Vector3(0, 0.0, 0.1))
	_rig(k, "tripod")
	_sense_arrow(k)
	pack(k, "res://scenes/bugs/stink_bug.tscn", force)


## Where each bug's eyes are on its sculpt (Visual space): just inside the
## front of the head, between the eyes, so the bug's-eye camera sees past its
## own antennae, mouthparts and front legs exactly as they're modelled.
const EYE_POINTS := {
	"Cockroach": Vector3(0, 0.0, -0.81), "Fly": Vector3(0, 0.08, -0.73), "Spider": Vector3(0, 0.17, -0.5),
	"Ant": Vector3(0, 0.08, -0.67), "Cricket": Vector3(0, 0.2, -0.86), "Ladybug": Vector3(0, 0.06, -0.71),
	"Firefly": Vector3(0, 0.08, -0.67), "StinkBug": Vector3(0, 0.1, -0.78),
}


static func _rig(bug: Node, gait: String) -> void:
	var rig := scripted(Node.new(), "res://scripts/bugs/bug_rig.gd", "Rig")
	rig.set("gait", gait)
	bug.add_child(rig)
	var v := bug.get_node_or_null("Visual") as Node3D
	if v and EYE_POINTS.has(String(bug.name)):
		var eye := Marker3D.new()
		eye.name = "EyePoint"
		eye.position = EYE_POINTS[String(bug.name)]
		v.add_child(eye)


static func bugs(force: bool) -> void:
	# Cockroach: pale-ringed head shield, glossy wing covers, segmented
	# abdomen, long two-part antennae, tail cerci, spiny jointed legs.
	var r := scripted(CharacterBody3D.new(), "res://scripts/bugs/cockroach.gd", "Cockroach")
	r.set("stats", load("res://resources/bugs/cockroach.tres"))
	shape(r, sphere_shape(0.35))
	var rv := node3d(r, "Visual")
	mesh(rv, "Abdomen", sphere(0.5), "roach", Vector3(0, -0.04, 0.15), Vector3.ZERO, Vector3(0.7, 0.36, 1.2))
	for i in 3:
		mesh(rv, "Segment", sphere(0.5), "roach_dark", Vector3(0, -0.1, 0.42 + i * 0.13), Vector3.ZERO,
			Vector3(0.62 - i * 0.12, 0.2, 0.18))
	for x in [-1.0, 1.0]:
		mesh(rv, "WingCover", sphere(0.5), "roach_wing", Vector3(x * 0.15, 0.1, 0.22), Vector3(0, -x * 0.06, 0),
			Vector3(0.42, 0.13, 1.28))
	mesh(rv, "Shield", sphere(0.32), "roach_light", Vector3(0, 0.06, -0.47), Vector3(-0.15, 0, 0), Vector3(1.15, 0.32, 0.85))
	for x in [-1.0, 1.0]:
		mesh(rv, "ShieldSpot", sphere(0.1), "roach_dark", Vector3(x * 0.1, 0.15, -0.47), Vector3.ZERO, Vector3(1.0, 0.3, 1.3))
	mesh(rv, "Head", sphere(0.19), "roach_dark", Vector3(0, -0.05, -0.68), Vector3.ZERO, Vector3(1, 0.8, 0.9))
	for x in [-1.0, 1.0]:
		mesh(rv, "Eye", sphere(0.075), "spider_eye", Vector3(x * 0.13, 0.0, -0.73), Vector3.ZERO, Vector3(0.7, 1.2, 0.7))
		bone(rv, "Palp", Vector3(x * 0.05, -0.1, -0.72), Vector3(x * 0.08, -0.2, -0.88), 0.025, 0.016, "roach")
		mesh(rv, "Cercus", cyl(0.035, 0.28, 0.005), "roach", Vector3(x * 0.1, -0.02, 0.92), Vector3(PI * 0.5, 0, -x * 0.35))
		_antenna(rv, "AntennaL" if x < 0.0 else "AntennaR", x, Vector3(x * 0.08, 0.02, -0.78), 0.55, 0.035, "roach")
	var roach_fwd := [0.65, 0.05, -0.6]
	for i in 3:
		for x in [-1.0, 1.0]:
			_leg(rv, "Leg%s%d" % ["L" if x < 0.0 else "R", i + 1], x, roach_fwd[i], Vector3(x * 0.17, -0.08, -0.25 + i * 0.25),
				0.36 + i * 0.04, 0.48 + i * 0.06, 0.35, 1.0, "roach", "roach_dark", 0.06, (i + (1 if x > 0.0 else 0)) % 2, true)
	_merge_bug(rv)
	# Run 4: the same pivots drive one skinned body (Medium and up).
	BugBodies.cockroach(rv, [0.48, 0.54, 0.60])
	add_skin(rv, "bug_cockroach", Vector3(1.1, 0.6, 2.2), Vector3(0, -0.05, -0.3))
	_rig(r, "tripod")
	var arrow := node3d(r, "SenseArrow", Vector3(0, 1.4, 0))
	var am := mesh(arrow, "Arrow", PrismMesh.new(), "arrow", Vector3(0, 0, -0.6), Vector3(-PI * 0.5, 0, 0), Vector3(0.6, 0.8, 0.15))
	am.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack(r, "res://scenes/bugs/cockroach.tscn", force)

	# Fly: huge red compound eyes, striped bristly thorax, checkered abdomen,
	# proboscis, veined wings with halteres, jointed legs with sticky pads.
	var f := scripted(CharacterBody3D.new(), "res://scripts/bugs/fly.gd", "Fly")
	f.set("stats", load("res://resources/bugs/fly.tres"))
	shape(f, sphere_shape(0.35))
	var fv := node3d(f, "Visual")
	mesh(fv, "Thorax", sphere(0.33), "fly", Vector3(0, 0.05, -0.1), Vector3.ZERO, Vector3(1, 0.95, 1.1))
	for x in [-0.12, 0.0, 0.12]:
		mesh(fv, "Stripe", box(Vector3(0.05, 0.03, 0.5)), "fly_stripe", Vector3(x, 0.36, -0.1))
	for i in 6:
		var bx := (i % 3 - 1) * 0.15
		mesh(fv, "Bristle", box(Vector3(0.02, 0.14, 0.02)), "fly", Vector3(bx, 0.36, -0.25 + floorf(i / 3.0) * 0.3), Vector3(0.4, 0, bx))
	mesh(fv, "Abdomen", sphere(0.32), "fly_belly", Vector3(0, 0.0, 0.36), Vector3.ZERO, Vector3(0.95, 0.78, 1.15))
	for i in 3:
		for x in [-1.0, 1.0]:
			if (i + (1 if x > 0.0 else 0)) % 2 == 0:
				mesh(fv, "Checker", sphere(0.14), "fly", Vector3(x * 0.12, 0.2, 0.22 + i * 0.13), Vector3.ZERO, Vector3(1.0, 0.35, 0.8))
	mesh(fv, "Head", sphere(0.24), "fly", Vector3(0, 0.02, -0.46))
	for x in [-1.0, 1.0]:
		mesh(fv, "Eye", sphere(0.2), "fly_eye", Vector3(x * 0.16, 0.07, -0.5), Vector3.ZERO, Vector3(0.85, 1.1, 0.95))
		mesh(fv, "Feeler", box(Vector3(0.025, 0.025, 0.12)), "fly", Vector3(x * 0.05, 0.12, -0.68), Vector3(0.5, x * 0.3, 0))
	mesh(fv, "Proboscis", cyl(0.04, 0.24), "fly", Vector3(0, -0.2, -0.56), Vector3(0.35, 0, 0))
	mesh(fv, "Pad", sphere(0.07), "fly", Vector3(0, -0.32, -0.6), Vector3.ZERO, Vector3(1.4, 0.6, 1.0))
	for x in [-1.0, 1.0]:
		var wing := node3d(fv, "WingL" if x < 0.0 else "WingR", Vector3(x * 0.2, 0.3, 0.05))
		mesh(wing, "Wing", sphere(0.5), "wing", Vector3(x * 0.45, 0, 0.12), Vector3(0, x * 0.2, 0), Vector3(0.95, 0.04, 0.42))
		for k in 3:
			mesh(wing, "Vein", box(Vector3(0.8 - k * 0.15, 0.015, 0.012)), "wing_vein",
				Vector3(x * (0.42 - k * 0.04), 0.012, 0.0 + k * 0.1), Vector3(0, x * (0.2 + k * 0.08), 0))
		mesh(fv, "Haltere", sphere(0.04), "fly_stripe", Vector3(x * 0.16, 0.15, 0.22))
	var fly_fwd := [0.55, 0.0, -0.55]
	for i in 3:
		for x in [-1.0, 1.0]:
			_leg(fv, "Leg%s%d" % ["L" if x < 0.0 else "R", i + 1], x, fly_fwd[i], Vector3(x * 0.14, -0.2, -0.25 + i * 0.17),
				0.27, 0.32, 0.2, 1.1, "fly", "fly", 0.045, (i + (1 if x > 0.0 else 0)) % 2)
	_merge_bug(fv)
	FlyBody.build(fv)
	add_skin(fv, "bug_fly", Vector3(0.9, 0.7, 1.3), Vector3(0, -0.05, -0.05), ["WingL", "WingR"])
	_rig(f, "tripod")
	pack(f, "res://scenes/bugs/fly.tscn", force)

	# Spider: eight eyes, fangs, pedipalps, chevron-marked abdomen with
	# spinnerets, tall-kneed banded legs.
	var s := scripted(CharacterBody3D.new(), "res://scripts/bugs/spider.gd", "Spider")
	s.set("stats", load("res://resources/bugs/spider.tres"))
	shape(s, sphere_shape(0.35))
	var sv := node3d(s, "Visual")
	mesh(sv, "Abdomen", sphere(0.42), "spider", Vector3(0, 0.1, 0.45), Vector3.ZERO, Vector3(1, 0.85, 1.15))
	mesh(sv, "Stripe", box(Vector3(0.06, 0.03, 0.5)), "spider_mark", Vector3(0, 0.45, 0.42), Vector3(-0.1, 0, 0))
	for i in 3:
		for x in [-1.0, 1.0]:
			mesh(sv, "Chevron", box(Vector3(0.22 - i * 0.04, 0.025, 0.05)), "spider_mark",
				Vector3(x * 0.09, 0.44 - i * 0.03, 0.38 + i * 0.13), Vector3(0, x * 0.6, 0))
	for x in [-1.0, 1.0]:
		mesh(sv, "Spinneret", cyl(0.05, 0.12, 0.02), "spider_band", Vector3(x * 0.04, 0.02, 0.93), Vector3(PI * 0.5, 0, 0))
	mesh(sv, "Thorax", sphere(0.28), "spider", Vector3(0, 0.02, -0.15), Vector3.ZERO, Vector3(1, 0.7, 1.1))
	mesh(sv, "ThoraxBand", box(Vector3(0.1, 0.03, 0.4)), "spider_band", Vector3(0, 0.21, -0.15))
	for x in [-1.0, 1.0]:
		mesh(sv, "EyeBig", sphere(0.065), "spider_eye", Vector3(x * 0.055, 0.13, -0.42))
		mesh(sv, "EyeSide", sphere(0.045), "spider_eye", Vector3(x * 0.13, 0.12, -0.38))
		mesh(sv, "EyeTop", sphere(0.035), "spider_eye", Vector3(x * 0.06, 0.19, -0.34))
		mesh(sv, "EyeBack", sphere(0.035), "spider_eye", Vector3(x * 0.14, 0.18, -0.3))
		mesh(sv, "Chelicera", sphere(0.07), "spider", Vector3(x * 0.06, -0.04, -0.44), Vector3.ZERO, Vector3(0.8, 1.3, 0.8))
		mesh(sv, "Fang", cyl(0.025, 0.1, 0.0), "fang", Vector3(x * 0.06, -0.14, -0.46))
		var palp := node3d(sv, "Palp" + ("L" if x < 0.0 else "R"), Vector3(x * 0.11, -0.02, -0.4))
		bone(palp, "Seg", Vector3.ZERO, Vector3(x * 0.04, -0.05, -0.19), 0.028, 0.02, "spider")
		mesh(palp, "Club", sphere(0.04), "spider_band", Vector3(0, -0.02, -0.2))
	var spider_fwd := [0.95, 0.35, -0.3, -0.9]
	for i in 4:
		for x in [-1.0, 1.0]:
			_leg(sv, "Leg%s%d" % ["L" if x < 0.0 else "R", i + 1], x, spider_fwd[i], Vector3(x * 0.16, 0.0, -0.3 + i * 0.1),
				0.75, 0.95, 0.9, 1.3, "spider", "spider_band", 0.07, (i + (1 if x > 0.0 else 0)) % 2)
	_merge_bug(sv)
	SpiderBody.build(sv)
	add_skin(sv, "bug_spider", Vector3(2.3, 0.8, 2.3), Vector3(0, 0.0, 0.1))
	_rig(s, "alternate")
	var zl := mesh(s, "ZipLine", box(Vector3(0.06, 0.06, 1.0)), "web")
	zl.top_level = true
	zl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack(s, "res://scenes/bugs/spider.tscn", force)

	new_bugs(force)

	var w := scripted(StaticBody3D.new(), "res://scripts/bugs/web_strand.gd", "WebStrand")
	shape(w, box_shape(Vector3(0.6, 0.15, 1.0)))
	var wm := mesh(w, "Mesh", box(Vector3(0.12, 0.06, 1.0)), "web")
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack(w, "res://scenes/bugs/web_strand.tscn", force)

	var t := scripted(Area3D.new(), "res://scripts/bugs/web_trap.gd", "WebTrap")
	var cs := CylinderShape3D.new()
	cs.radius = 3.0
	cs.height = 2.0
	shape(t, cs)
	var disc := cyl(3.0, 0.05)
	disc.radial_segments = 8
	mesh(t, "Web", disc, "web")
	for i in 4:
		mesh(t, "Strand", box(Vector3(6.0, 0.06, 0.06)), "web", Vector3(0, 0.04, 0), Vector3(0, PI * i / 4.0, 0))
	pack(t, "res://scenes/bugs/web_trap.tscn", force)


# --- Threats ----------------------------------------------------------------

static func foot(force: bool) -> void:
	var f := scripted(Node3D.new(), "res://scripts/hazards/foot_hazard.gd", "Foot")
	var body := AnimatableBody3D.new()
	body.name = "Body"
	f.add_child(body)
	shape(body, box_shape(Vector3(4.0, 2.5, 10.0)), Vector3(0, 1.25, 0))
	var v := node3d(f, "Visual")
	# A rounded sneaker: a soft upper on a white rubber sole, a toe cap,
	# laces across the top and the opening at the ankle.
	# Built heel (t = -5) to toe (t = +6), turned so t runs forward (-Z) and
	# the cross-section's second axis is height.
	mesh(v, "Shoe", SmoothMesh.lathe([
		[-5.0, 0.0, 0.0, 0.0, 1.3], [-4.6, 1.5, 1.3, 0.0, 1.35], [-3.4, 1.95, 1.5, 0.0, 1.5],
		[-1.0, 2.1, 1.55, 0.0, 1.55], [2.0, 2.15, 1.45, 0.0, 1.45], [4.4, 2.0, 1.25, 0.0, 1.25],
		[5.6, 1.4, 0.95, 0.0, 1.1], [6.0, 0.0, 0.0, 0.0, 1.05]], 18), "shoe", Vector3(0, 0, -0.8), Vector3(-PI * 0.5, 0, 0))
	mesh(v, "Sole", SmoothMesh.lathe([
		[-5.4, 0.0, 0.0, 0.0, 0.0], [-4.6, 2.15, 0.32, 0.0, 0.0], [-1.0, 2.3, 0.32, 0.0, 0.0],
		[4.6, 2.2, 0.32, 0.0, 0.0], [5.9, 1.5, 0.3, 0.0, 0.0], [6.3, 0.0, 0.0, 0.0, 0.0]], 18),
		"plastic_white", Vector3(0, 0.32, -0.8), Vector3(-PI * 0.5, 0, 0))
	mesh(v, "ToeCap", sphere(1.9), "plastic_white", Vector3(0, 0.95, -5.6), Vector3.ZERO, Vector3(1.0, 0.5, 0.62))
	for i in 4:
		mesh(v, "Lace", capsule(0.16, 2.4), "plastic_white", Vector3(0, 2.95 - i * 0.08, -1.0 - i * 0.95), Vector3(0, 0, PI * 0.5))
	mesh(v, "Opening", sphere(1.3), "dog_black", Vector3(0, 3.05, 2.3), Vector3.ZERO, Vector3(1.1, 0.25, 1.35))
	mesh(v, "HeelTab", box(Vector3(1.2, 1.5, 0.5)), "plastic_white", Vector3(0, 2.6, 3.9), Vector3(-0.2, 0, 0))
	merge_meshes(v)
	add_skin(v, "human_sneaker", Vector3(4.6, 3.2, 11.6), Vector3(0, 1.6, -1.0))
	pack(f, "res://scenes/hazards/foot.tscn", force)


## A person: jointed arms with hands, a face, hair, and legs that bend at the
## knee to reach each foot (posed every frame by human.gd). Forward is -Z;
## the body's centre line is at z = 2 (above the heels).
## outfit: "casual" (t-shirt, watch), "reader" (cardigan, glasses),
## "hazmat" (exterminator suit, hood, goggles, respirator, tank).
static func human(force: bool, path: String, config: String, outfit: String, has_paper: bool) -> void:
	var h := scripted(CharacterBody3D.new(), "res://scripts/threats/human.gd", "Human")
	h.set("config", load(config))
	h.set("icon_height", 80.0)
	var cap := CapsuleShape3D.new()
	cap.radius = 6.0
	cap.height = 34.0
	shape(h, cap, Vector3(0, 55, 0))
	var top: String = {"casual": "shirt", "reader": "cloth_blue", "hazmat": "hazmat"}[outfit]
	var pants := "hazmat" if outfit == "hazmat" else "jeans"
	var hand := "shoe" if outfit == "hazmat" else "skin"
	var sleeve_long := outfit != "casual"

	var torso := node3d(h, "Torso")
	# One smooth body from the hips to the neck (no seams between chest,
	# waist and pelvis): [height, half-width, half-depth, x, z centre].
	mesh(torso, "Pelvis", SmoothMesh.lathe([
		[32.0, 0.0, 0.0, 0.0, 2.3], [32.5, 3.6, 2.8, 0.0, 2.3], [33.8, 6.0, 4.1, 0.0, 2.4],
		[36.2, 7.2, 4.8, 0.0, 2.5], [39.0, 7.3, 4.75, 0.0, 2.3], [41.6, 6.85, 4.4, 0.0, 2.15],
		[43.8, 6.45, 4.2, 0.0, 2.05]]), pants)
	mesh(torso, "Belt", cyl(6.95, 1.6), "belt" if outfit != "hazmat" else "dark_metal", Vector3(0, 42.5, 2.1), Vector3.ZERO, Vector3(1, 1, 0.66))
	mesh(torso, "Buckle", box(Vector3(2.0, 1.4, 0.4)), "metal", Vector3(0, 42.5, -2.55))
	mesh(torso, "Chest", SmoothMesh.lathe([
		[41.0, 6.5, 4.25, 0.0, 2.1], [43.8, 6.25, 4.05, 0.0, 2.0], [46.4, 6.15, 4.0, 0.0, 1.95],
		[49.4, 6.85, 4.55, 0.0, 1.75], [52.4, 7.6, 5.05, 0.0, 1.6], [55.4, 8.0, 5.1, 0.0, 1.75],
		[57.9, 8.35, 4.85, 0.0, 2.05], [59.8, 8.4, 4.35, 0.0, 2.3], [61.2, 6.4, 3.5, 0.0, 2.35],
		[62.3, 3.6, 2.95, 0.0, 2.2], [62.9, 2.7, 2.55, 0.0, 2.1], [63.2, 0.0, 0.0, 0.0, 2.1]], 22), top)
	mesh(torso, "Neck", SmoothMesh.lathe([
		[60.4, 2.9, 2.7, 0.0, 2.3], [62.4, 2.55, 2.4, 0.0, 2.15], [64.4, 2.4, 2.3, 0.0, 2.1],
		[66.4, 2.45, 2.35, 0.0, 2.2], [67.8, 0.0, 0.0, 0.0, 2.3]]), "skin" if outfit != "hazmat" else "hazmat")
	if outfit == "reader":
		for x in [-1.0, 1.0]:
			mesh(torso, "Button", sphere(0.35), "belt", Vector3(0, 50 + x * 3.0, -3.25))
		mesh(torso, "Placket", box(Vector3(0.5, 16, 0.3)), "belt", Vector3(0, 52, -3.1), Vector3(0.06, 0, 0))
	if outfit == "hazmat":
		mesh(torso, "Tank", cyl(2.6, 14.0), "metal", Vector3(0, 52, 9.2))
		mesh(torso, "TankCap", cyl(1.0, 1.6), "dark_metal", Vector3(0, 59.8, 9.2))
		mesh(torso, "Strap", box(Vector3(1.2, 16, 0.4)), "dark_metal", Vector3(-3.5, 53, -3.2), Vector3(0.06, 0, 0))
		mesh(torso, "Strap", box(Vector3(1.2, 16, 0.4)), "dark_metal", Vector3(3.5, 53, -3.2), Vector3(0.06, 0, 0))

	var head := node3d(torso, "Head", Vector3(0, 65.5, 2))
	# One smooth head from chin to crown: the jaw, cheekbones, temples and
	# forehead flow into each other (no seams between separate balls).
	mesh(head, "Skull", SmoothMesh.lathe([
		[0.6, 0.0, 0.0, 0.0, -1.6], [1.0, 1.6, 1.5, 0.0, -1.7], [1.8, 2.7, 2.6, 0.0, -1.2],
		[2.8, 3.4, 3.6, 0.0, -0.6], [4.0, 4.0, 4.4, 0.0, -0.25], [5.4, 4.3, 4.75, 0.0, 0.0],
		[6.9, 4.35, 4.85, 0.0, 0.15], [8.3, 3.9, 4.45, 0.0, 0.3], [9.4, 2.7, 3.2, 0.0, 0.45],
		[10.0, 1.2, 1.5, 0.0, 0.5], [10.25, 0.0, 0.0, 0.0, 0.5]], 24), "skin")
	# Eyes that move (Gaze: irises and pupils) and blink (Lids, shown briefly).
	var gaze := node3d(head, "Gaze")
	var lids := node3d(head, "Lids")
	lids.visible = false
	for x in [-1.0, 1.0]:
		var side := "L" if x < 0.0 else "R"
		mesh(head, "Eye" + side, sphere(0.7), "eye_white", Vector3(x * 1.6, 5.3, -4.05))
		mesh(gaze, "Iris" + side, sphere(0.36), "iris", Vector3(x * 1.6, 5.3, -4.65), Vector3.ZERO, Vector3(1, 1, 0.6))
		mesh(gaze, "Pupil" + side, sphere(0.17), "pupil", Vector3(x * 1.6, 5.3, -4.86), Vector3.ZERO, Vector3(1, 1, 0.5))
		mesh(lids, "Lid" + side, sphere(0.86), "skin", Vector3(x * 1.6, 5.35, -4.3), Vector3.ZERO, Vector3(1.05, 0.95, 1.0))
		mesh(head, "Brow" + side, box(Vector3(1.9, 0.35, 0.45)), "hair", Vector3(x * 1.6, 6.55, -4.25), Vector3(0, 0, -x * 0.08))
		mesh(head, "Crease" + side, sphere(0.75), "skin", Vector3(x * 1.6, 5.95, -4.05), Vector3.ZERO, Vector3(1.05, 0.35, 0.9))
		mesh(head, "Ear" + side, sphere(0.9), "skin_blush", Vector3(x * 4.3, 4.8, 0.4), Vector3.ZERO, Vector3(0.45, 1.3, 1))
		mesh(head, "EarLobe" + side, sphere(0.33), "skin_blush", Vector3(x * 4.35, 3.75, 0.2))
		mesh(head, "Nostril" + side, sphere(0.2), "skin_blush", Vector3(x * 0.4, 3.78, -4.88))
		mesh(head, "Lash" + side, capsule(0.09, 1.55), "hair", Vector3(x * 1.6, 5.82, -4.62), Vector3(0, 0, PI * 0.5 - x * 0.12))
	mesh(head, "Nose", sphere(0.6), "skin", Vector3(0, 4.2, -4.85), Vector3.ZERO, Vector3(0.8, 1.25, 1.3))
	mesh(head, "NoseBridge", capsule(0.32, 1.6), "skin", Vector3(0, 4.9, -4.55), Vector3(0.25, 0, 0))
	mesh(head, "UpperLip", capsule(0.17, 1.9), "lips", Vector3(0, 2.74, -4.16), Vector3(0, 0, PI * 0.5), Vector3(1.0, 1.0, 0.8))
	mesh(head, "LowerLip", capsule(0.2, 1.7), "lips", Vector3(0, 2.42, -4.04), Vector3(0, 0, PI * 0.5), Vector3(1.0, 1.0, 0.8))
	if outfit == "hazmat":
		mesh(head, "Hood", sphere(4.9), "hazmat", Vector3(0, 5.6, 0.6), Vector3.ZERO, Vector3(1.05, 1.15, 1.12))
		mesh(head, "Goggles", box(Vector3(6.4, 1.8, 1.2)), "goggles", Vector3(0, 5.4, -4.3))
		mesh(head, "Respirator", cyl(1.5, 1.8, 1.1), "dark_metal", Vector3(0, 2.6, -4.6), Vector3(PI * 0.5, 0, 0))
		for x in [-1.0, 1.0]:
			mesh(head, "Filter", cyl(0.9, 1.0), "dark_metal", Vector3(x * 2.0, 2.2, -4.2), Vector3(PI * 0.5, 0, x * 0.6))
	else:
		mesh(head, "Hair", sphere(4.6), "hair", Vector3(0, 7.2, 0.7), Vector3.ZERO, Vector3(1.04, 0.8, 1.1))
		mesh(head, "HairBack", sphere(4.3), "hair", Vector3(0, 5.0, 2.6), Vector3.ZERO, Vector3(1.0, 1.0, 0.62))
		mesh(head, "Fringe", sphere(2.2), "hair", Vector3(-0.9, 8.6, -3.2), Vector3(0.2, 0, 0.25), Vector3(1.5, 0.55, 0.7))
		for x in [-1.0, 1.0]:
			mesh(head, "Temple", sphere(1.4), "hair", Vector3(x * 3.95, 6.4, 0.2), Vector3.ZERO, Vector3(0.45, 1.1, 1.3))
	if outfit == "reader":
		for x in [-1.0, 1.0]:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.95
			ring.outer_radius = 1.25
			mesh(head, "Lens", ring, "dark_metal", Vector3(x * 1.65, 5.3, -4.75), Vector3(PI * 0.5, 0, 0))
		mesh(head, "Bridge", box(Vector3(0.9, 0.2, 0.2)), "dark_metal", Vector3(0, 5.5, -4.95))

	for x in [-1.0, 1.0]:
		var side := "L" if x < 0.0 else "R"
		var sh := node3d(torso, "Shoulder" + side, Vector3(x * 8.4, 59.5, 2))
		sh.rotation = Vector3(0, 0, -x * 0.07)
		mesh(sh, "Deltoid", sphere(2.3), top, Vector3(0, -0.7, 0), Vector3.ZERO, Vector3(1.0, 1.15, 1.0))
		# Shoulder to elbow, elbow to wrist: the radius where two meet is the
		# same, so the elbow is one smooth rounded joint at any bend.
		var elbow_r := 1.7 if sleeve_long else 1.55
		if sleeve_long:
			bone(sh, "UpperArm", Vector3(0, -0.4, 0), Vector3(0, -12.0, 0), 2.1, elbow_r, top)
		else:
			bone(sh, "Sleeve", Vector3(0, 0.2, 0), Vector3(0, -6.0, 0), 2.3, 2.15, top)
			bone(sh, "UpperArm", Vector3(0, -1.0, 0), Vector3(0, -12.0, 0), 1.85, elbow_r, "skin")
		var el := node3d(sh, "Elbow", Vector3(0, -12.0, 0))
		el.rotation = Vector3(0.15, 0, 0)
		var arm_mat := "skin" if not sleeve_long else top
		bone(el, "Forearm", Vector3.ZERO, Vector3(0, -11.3, 0), elbow_r, 1.12 if not sleeve_long else 1.3, arm_mat, 1.12, 0.95)
		if outfit == "hazmat":
			mesh(el, "Cuff", cyl(1.55, 1.2), "dark_metal", Vector3(0, -10.4, 0))
		elif x < 0.0 and outfit == "casual":
			mesh(el, "Watch", cyl(1.38, 1.0), "dark_metal", Vector3(0, -9.6, 0))
		var hd := node3d(el, "Hand", Vector3(0, -11.3, 0))
		# The wrist: a ball the forearm and the palm both melt into.
		mesh(hd, "Wrist", sphere(1.12), hand, Vector3.ZERO, Vector3.ZERO, Vector3(1.12, 1.0, 0.92))
		mesh(hd, "Palm", sphere(1.0), hand, Vector3(0, -1.55, -0.05), Vector3.ZERO, Vector3(1.42, 1.75, 0.72))
		bone(hd, "Thumb", Vector3(-x * 1.0, -0.9, -0.45), Vector3(-x * 1.75, -2.65, -1.05), 0.5, 0.36, hand)
		for i in 4:
			var fx := lerpf(-1.0, 1.0, i / 3.0)
			var flen: float = [2.0, 2.5, 2.6, 2.2][i] if x > 0.0 else [2.2, 2.6, 2.5, 2.0][i]
			bone(hd, "Finger", Vector3(fx, -3.0, -0.05), Vector3(fx * 1.08, -3.0 - flen, -0.3), 0.38, 0.3, hand)
			mesh(hd, "Knuckle", sphere(0.3), hand, Vector3(fx, -2.95, -0.42), Vector3.ZERO, Vector3(1.0, 0.8, 0.6))
		if x > 0.0 and outfit != "hazmat":
			# A phone they check on their rounds (shown only then).
			var ph := node3d(hd, "PhoneHold", Vector3(0, -2.6, -1.1))
			ph.visible = false
			mesh(ph, "Phone", box(Vector3(1.7, 3.2, 0.3)), "dark_metal", Vector3.ZERO, Vector3(-0.5, 0, 0))
			mesh(ph, "Screen", box(Vector3(1.4, 2.7, 0.05)), "tv_screen", Vector3(0, 0.07, -0.17), Vector3(-0.5, 0, 0))

	for n: Node in _pivots(torso):
		merge_meshes(n)
	if has_paper:
		# Held up while reading (human.gd shows it); kept separate from merges.
		var reading := mesh(torso, "ReadingPaper", box(Vector3(18, 13, 0.3)), "paper", Vector3(0, 64, -13.5), Vector3(-0.15, 0, 0))
		reading.visible = false

	# Legs: posed every frame from the hip sockets to the feet (two-bone IK).
	var legs := node3d(h, "Legs")
	legs.top_level = true
	# Built at rest length between the joint centres (human.gd stretches them
	# to fit): wide at the hip, the knee and shin the same radius where they
	# meet, slimmer at the ankle.
	for side in ["L", "R"]:
		mesh(legs, "Thigh" + side, SmoothMesh.limb(3.15, 2.3, Human.THIGH, 20, 6, 1.0, 1.08), pants)
		# Just a marker at the joint: the two rounded ends make the knee itself.
		node3d(legs, "Knee" + side, Vector3.ZERO)
		mesh(legs, "Shin" + side, SmoothMesh.limb(2.3, 1.55, Human.SHIN, 20, 6, 1.0, 1.06), pants)

	var foot_scene: PackedScene = load("res://scenes/hazards/foot.tscn")
	var lf := foot_scene.instantiate()
	lf.name = "LeftFoot"
	lf.position = Vector3(-1.7, 0, 0)
	h.add_child(lf)
	var rf := foot_scene.instantiate()
	rf.name = "RightFoot"
	rf.position = Vector3(1.7, 0, 0)
	h.add_child(rf)
	if has_paper:
		var np := scripted(Node3D.new(), "res://scripts/hazards/newspaper.gd", "Newspaper")
		var paper := node3d(np, "Paper")
		mesh(paper, "Roll", cyl(1.2, 16.0), "paper", Vector3(0, 0, -8.0), Vector3(PI * 0.5, 0, 0))
		add_skin(paper, "rolled_newspaper", Vector3(2.6, 2.6, 16.0), Vector3(0, 0, -8.0), [], 90.0)
		h.add_child(np)
		h.set("has_newspaper", true)
	pack(h, path, force)


## A cat or dog with a head that turns, ears that perk or flatten, a
## two-part tail, four jointed legs and a face. pet.gd animates the pivots
## (walk cycle, tail wag/swish, ears, head tracking, play bow, sleeping curl).
## size: 1.0 cat, 1.4 dog, 0.8 puppy.
static func pet(force: bool, path: String, config: String, color: String, size: float, is_dog: bool,
		node_name: String = "") -> void:
	var p := scripted(CharacterBody3D.new(), "res://scripts/threats/pet.gd", node_name if node_name != "" else ("Dog" if is_dog else "Cat"))
	p.set("config", load(config))
	p.set("barks", is_dog)
	p.set("uses_perches", not is_dog)
	p.set("pounce_height", 4.0 * size if is_dog else 8.0)
	var k := size
	p.set("icon_height", 11.0 * k)
	var cap := CapsuleShape3D.new()
	cap.radius = 2.4 * k
	cap.height = 10.0 * k
	# Bottom of the capsule at the origin so the pet's origin matches the navmesh.
	shape(p, cap, Vector3(0, 2.4 * k, 0), Vector3(PI * 0.5, 0, 0))
	var v := node3d(p, "Visual")
	# Dogs: a beagle-style tri-colour coat (tan body, white chest, muzzle, legs
	# and tail tip, a black saddle). Cats: an orange tabby.
	var dark := "fur_dark" if is_dog else "cat_stripe"
	var white := "dog_white"
	var black := "dog_black"
	# One smooth animal from rump to chest (haunches, a tucked belly, a deep
	# chest, shoulders rising into the neck): [along, half-width,
	# half-height, -, height of the middle]. Built along +Y, turned to run
	# forward (-Z) with the second axis as height.
	var prof: Array = [
		[-6.7, 0.0, 0.0, 0.0, 5.4], [-6.2, 1.3, 1.5, 0.0, 5.4], [-5.2, 2.0, 2.2, 0.0, 5.35],
		[-3.8, 2.3, 2.5, 0.0, 5.3], [-1.8, 2.1, 2.35, 0.0, 5.2], [0.0, 1.95, 2.05, 0.0, 5.3],
		[2.0, 2.15, 2.45, 0.0, 5.15], [3.4, 2.35, 2.65, 0.0, 5.15], [4.6, 2.2, 2.5, 0.0, 5.4],
		[5.6, 1.6, 1.9, 0.0, 5.9], [6.1, 0.0, 0.0, 0.0, 6.2]]
	var body_rings: Array = []
	for r: Array in prof:
		body_rings.append([r[0] * k, r[1] * k, r[2] * k, 0.0, r[4] * k])
	mesh(v, "Body", SmoothMesh.lathe(body_rings, 22), color, Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
	# The chest bib (white on the dog, cream on the tabby) and the tabby's belly.
	mesh(v, "Chest", sphere(2.35 * k), white if is_dog else "cat_cream", Vector3(0, 4.9 * k, -3.7 * k), Vector3.ZERO, Vector3(0.94, 1.0, 1.0))
	if not is_dog:
		mesh(v, "Belly", sphere(1.9 * k), "cat_cream", Vector3(0, 3.55 * k, 0.4 * k), Vector3.ZERO, Vector3(0.9, 0.62, 2.3))
	if is_dog:
		mesh(v, "Saddle", sphere(2.4 * k), black, Vector3(0, 6.75 * k, 1.4 * k), Vector3.ZERO, Vector3(0.98, 0.5, 1.65))
		var collar := TorusMesh.new()
		collar.inner_radius = 1.55 * k
		collar.outer_radius = 2.0 * k
		mesh(v, "Collar", collar, "cloth_red", Vector3(0, 6.3 * k, -4.9 * k), Vector3(PI * 0.5 - 0.5, 0, 0))
		mesh(v, "Tag", cyl(0.45 * k, 0.15 * k), white, Vector3(0, 4.75 * k, -5.95 * k), Vector3(PI * 0.5, 0, 0))
	else:
		# Tabby bands that follow the body's own shape round the back.
		for i in 4:
			var z := -2.2 + i * 2.0
			var r := _profile_at(prof, -z)
			mesh(v, "Stripe", sphere(1.0), dark, Vector3(0, r[2] * k, z * k), Vector3.ZERO,
				Vector3(r[0] * 1.03, r[1] * 1.03, 0.26) * k)
	# The neck rises out of the shoulders into the head.
	bone(v, "Neck", Vector3(0, 5.6 * k, -3.9 * k), Vector3(0, 7.0 * k, -6.0 * k), 1.75 * k, 1.35 * k, color, 1.0, 1.05)
	var head := node3d(v, "Head", Vector3(0, 7.0 * k, -6.2 * k))
	if is_dog:
		mesh(head, "Skull", sphere(2.2 * k), color, Vector3(0, 0.35 * k, -0.4 * k), Vector3.ZERO, Vector3(1.0, 0.95, 1.05))
		for x in [-1.0, 1.0]:
			mesh(head, "Brow", sphere(0.55 * k), color, Vector3(x * 0.9 * k, 1.35 * k, -1.85 * k), Vector3.ZERO, Vector3(1.2, 0.6, 0.8))
		mesh(head, "Snout", capsule(0.95 * k, 3.6 * k), color, Vector3(0, -0.45 * k, -2.7 * k), Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.0, 0.82))
		mesh(head, "Muzzle", sphere(1.1 * k), white, Vector3(0, -0.75 * k, -3.6 * k), Vector3.ZERO, Vector3(1.0, 0.75, 1.15))
		mesh(head, "Blaze", box(Vector3(0.55, 0.2, 3.2) * k), white, Vector3(0, 0.3 * k, -2.4 * k), Vector3(-0.25, 0, 0))
		for x in [-1.0, 1.0]:
			mesh(head, "Jowl", sphere(0.62 * k), white, Vector3(x * 0.7 * k, -1.15 * k, -3.25 * k), Vector3.ZERO, Vector3(0.9, 1.1, 1.3))
		mesh(head, "Nose", sphere(0.5 * k), black, Vector3(0, -0.15 * k, -4.4 * k), Vector3.ZERO, Vector3(1.25, 0.85, 0.8))
		var tongue := mesh(head, "Tongue", box(Vector3(0.9, 0.15, 1.6) * k), "lips", Vector3(0, -1.55 * k, -3.8 * k), Vector3(0.5, 0, 0))
		tongue.visible = false
	else:
		mesh(head, "Skull", sphere(2.2 * k), color, Vector3(0, 0.2 * k, -0.6 * k))
		mesh(head, "Muzzle", sphere(1.15 * k), white, Vector3(0, -0.55 * k, -2.25 * k), Vector3.ZERO, Vector3(1.25, 0.8, 0.9))
		mesh(head, "Nose", sphere(0.32 * k), "lips", Vector3(0, -0.15 * k, -3.1 * k))
		for x in [-1.0, 1.0]:
			for i in 3:
				mesh(head, "Whisker", box(Vector3(2.6, 0.05, 0.05) * k), white,
					Vector3(x * 1.7 * k, -0.6 * k + (i - 1) * 0.25 * k, -2.5 * k), Vector3(0, x * 0.15, x * (i - 1) * 0.15))
	var lids := node3d(head, "Lids")
	lids.visible = false
	for x in [-1.0, 1.0]:
		var side := "L" if x < 0.0 else "R"
		mesh(head, "Eye" + side, sphere(0.46 * k), "pet_eye_dog" if is_dog else "pet_eye_cat", Vector3(x * 0.95 * k, 0.75 * k, -2.05 * k))
		mesh(lids, "Lid" + side, sphere(0.56 * k), color, Vector3(x * 0.95 * k, 0.78 * k, -2.18 * k))
		var pupil: Mesh = box(Vector3(0.12, 0.6, 0.1) * k)
		if is_dog:
			pupil = sphere(0.22 * k)
		mesh(head, "Pupil" + side, pupil, black if is_dog else "spider", Vector3(x * 0.95 * k, 0.78 * k, -2.48 * k))
		var ear := node3d(head, "Ear" + side, Vector3(x * (1.3 if not is_dog else 2.05) * k, (1.9 if not is_dog else 1.2) * k, -0.2 * k))
		ear.set_meta(&"side", x)
		if is_dog:
			# Long, soft, floppy ears.
			mesh(ear, "Flap", capsule(0.95 * k, 4.4 * k), dark, Vector3(x * 0.3 * k, -1.9 * k, 0.1 * k), Vector3(0, 0, 0), Vector3(0.45, 1.0, 1.0))
		else:
			mesh(ear, "Point", PrismMesh.new(), color, Vector3(0, 0.8 * k, 0), Vector3.ZERO, Vector3(1.5, 1.9, 0.6) * k)
			mesh(ear, "Inner", PrismMesh.new(), "lips", Vector3(0, 0.72 * k, -0.2 * k), Vector3.ZERO, Vector3(0.95, 1.3, 0.3) * k)

	var tail := node3d(v, "Tail", Vector3(0, 6.3 * k, 5.8 * k))
	var tail_len := 4.2 if is_dog else 5.0
	tail.rotation = Vector3(-0.7 if is_dog else -0.5, 0, 0)
	# Two tapered pieces meeting in a round joint, so the wag bends smoothly.
	bone(tail, "Base", Vector3.ZERO, Vector3(0, 0, tail_len * k), 0.62 * k, 0.45 * k, color)
	var tip := node3d(tail, "Tip", Vector3(0, 0, tail_len * k))
	bone(tip, "Fluff", Vector3.ZERO, Vector3(0, 0, tail_len * 0.8 * k), 0.45 * k, 0.2 * k, white if is_dog else dark)

	for leg_name in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		var x := -1.0 if leg_name.ends_with("L") else 1.0
		var z := -3.6 if leg_name.contains("F") else 3.6
		var leg := node3d(v, leg_name, Vector3(x * 1.45 * k, 4.3 * k, z * k))
		leg.set_meta(&"front", z < 0.0)
		# Hip to knee to paw: tapered, the same radius where they meet, so the
		# knee is one smooth joint whichever way the walk bends it.
		bone(leg, "Upper", Vector3(0, 0.4 * k, 0), Vector3(0, -2.5 * k, 0), 0.98 * k, 0.6 * k, color, 1.0, 1.18)
		var knee := node3d(leg, "Knee", Vector3(0, -2.5 * k, 0))
		var lower := white if is_dog else color
		mesh(knee, "Joint", sphere(0.56 * k), lower)
		bone(knee, "Lower", Vector3.ZERO, Vector3(0, -1.55 * k, -0.05 * k), 0.6 * k, 0.42 * k, lower)
		mesh(knee, "Paw", sphere(0.72 * k), lower, Vector3(0, -1.78 * k, -0.28 * k), Vector3.ZERO, Vector3(1, 0.56, 1.3))
		for t in 3:
			mesh(knee, "Toe", sphere(0.28 * k), lower, Vector3((t - 1) * 0.36 * k, -1.85 * k, -0.95 * k), Vector3.ZERO, Vector3(1, 0.8, 1.1))
	for n: Node in _pivots(v):
		merge_meshes(n)
	# Run 4 (phase 3): one skinned body over the same Visual, for Medium and
	# up (PetRig shows one body or the other).
	PetBody.build(v, "puppy" if node_name == "Puppy" else ("dog" if is_dog else "cat"), k)
	add_skin(v, "pet_dog" if is_dog else "pet_cat", Vector3(5.5, 10.0, 18.0) * k, Vector3(0, 5.0 * k, 0.5))
	var agent := NavigationAgent3D.new()
	agent.name = "Agent"
	agent.path_desired_distance = 2.0
	agent.target_desired_distance = 2.0
	agent.radius = 2.0 * k
	agent.height = 6.0 * k
	agent.path_max_distance = 6.0
	p.add_child(agent)
	pack(p, path, force)


## [half-width, half-height, middle height] of a pet body profile at `t`.
static func _profile_at(prof: Array, t: float) -> Array:
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		if t >= float(a[0]) and t <= float(b[0]):
			var f := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
			return [lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[4], b[4], f)]
	return [1.0, 1.0, 5.0]


static func vacuum(force: bool) -> void:
	var v := scripted(CharacterBody3D.new(), "res://scripts/threats/robot_vacuum.gd", "RobotVacuum")
	v.set("config", load("res://resources/threats/vacuum.tres"))
	v.set("icon_height", 5.0)
	var cs := CylinderShape3D.new()
	cs.radius = 4.0
	cs.height = 2.4
	shape(v, cs, Vector3(0, 1.3, 0))
	var vis := node3d(v, "Visual")
	mesh(vis, "Shell", cyl(4.0, 2.2), "vacuum", Vector3(0, 1.2, 0))
	mesh(vis, "Bumper", cyl(4.1, 0.8), "golden", Vector3(0, 0.8, 0))
	mesh(vis, "Sensor", cyl(0.8, 0.6), "screen_glow", Vector3(0, 2.5, -1.5))
	var brush := cyl(1.2, 0.2)
	mesh(vis, "Brush", brush, "metal", Vector3(-2.8, 0.15, -2.8))
	add_skin(vis, "robot_vacuum", Vector3(8.4, 2.8, 8.4), Vector3(0, 1.4, 0))
	pack(v, "res://scenes/threats/robot_vacuum.tscn", force)


static func threats(force: bool) -> void:
	foot(force)
	human(force, "res://scenes/threats/human.tscn", "res://resources/threats/human.tres", "casual", false)
	human(force, "res://scenes/threats/human_reader.tscn", "res://resources/threats/human.tres", "reader", true)
	human(force, "res://scenes/threats/exterminator.tscn", "res://resources/threats/exterminator.tres", "hazmat", false)
	pet(force, "res://scenes/threats/cat.tscn", "res://resources/threats/cat.tres", "cat_orange", 1.0, false)
	pet(force, "res://scenes/threats/dog.tscn", "res://resources/threats/dog.tres", "dog_brown", 1.4, true)
	pet(force, "res://scenes/threats/puppy.tscn", "res://resources/threats/puppy.tres", "fridge_white", 0.8, true, "Puppy")
	vacuum(force)


# --- Hazards, FX, pickups, props --------------------------------------------

static func hazards(force: bool) -> void:
	var s := scripted(Node3D.new(), "res://scripts/hazards/swatter.gd", "Swatter")
	s.set("impact_radius", 3.2)
	var paddle := node3d(s, "Paddle")
	mesh(paddle, "Head", box(Vector3(7.0, 0.35, 7.5)), "swatter", Vector3(0, 0.2, 0))
	for i in 4:
		mesh(paddle, "Slot", box(Vector3(5.6, 0.4, 0.25)), "dark_metal", Vector3(0, 0.22, -2.4 + i * 1.6))
	mesh(paddle, "Handle", box(Vector3(0.7, 0.5, 22.0)), "swatter", Vector3(0, 3.5, 14.5), Vector3(0.32, 0, 0))
	add_skin(paddle, "fly_swatter", Vector3(7.5, 8.0, 29.0), Vector3(0, 4.0, 10.75))
	pack(s, "res://scenes/hazards/swatter.tscn", force)

	var c := scripted(Node3D.new(), "res://scripts/hazards/spray_cloud.gd", "SprayCloud")
	var m := mesh(c, "Mesh", sphere(1.0), "spray")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack(c, "res://scenes/hazards/spray_cloud.tscn", force)

	# The snap trap: a wooden base, a cheese bait and a sprung bar.
	var mt := scripted(Node3D.new(), "res://scripts/hazards/mouse_trap.gd", "MouseTrap")
	var base := StaticBody3D.new()
	base.name = "Base"
	base.collision_layer = Phys.WORLD
	base.collision_mask = 0
	base.set_meta(&"surface", &"wood")
	mt.add_child(base)
	shape(base, box_shape(Vector3(3.6, 0.35, 7.0)), Vector3(0, 0.175, 0))
	mesh(base, "Plank", box(Vector3(3.6, 0.35, 7.0)), "wood", Vector3(0, 0.175, 0))
	mesh(base, "Plate", box(Vector3(1.6, 0.08, 1.8)), "metal", Vector3(0, 0.39, 1.4))
	mesh(base, "Bait", box(Vector3(0.9, 0.5, 0.8)), "cheese", Vector3(0, 0.62, 1.4), Vector3(0, 0.4, 0))
	mesh(base, "Spring", cyl(0.35, 2.6), "metal", Vector3(0, 0.55, -0.4), Vector3(0, 0, PI * 0.5))
	merge_meshes(base)
	var bar := node3d(mt, "Bar", Vector3(0, 0.45, -0.4))
	for x in [-1.5, 1.5]:
		mesh(bar, "Side", box(Vector3(0.18, 0.18, 3.4)), "metal", Vector3(x, 0, 1.7))
	mesh(bar, "Cross", box(Vector3(3.2, 0.18, 0.18)), "metal", Vector3(0, 0, 3.4))
	merge_meshes(bar)
	var trig := Area3D.new()
	trig.name = "Trigger"
	mt.add_child(trig)
	shape(trig, box_shape(Vector3(3.4, 1.6, 4.0)), Vector3(0, 1.0, 1.4))
	_cull_far(mt, 80.0)
	pack(mt, "res://scenes/hazards/mouse_trap.tscn", force)

	var fog := scripted(Node3D.new(), "res://scripts/hazards/fog_front.gd", "FogFront")
	var fm := mesh(fog, "Mesh", box(Vector3(200, 40, 60)), "fog", Vector3(0, 20, 30))
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack(fog, "res://scenes/hazards/fog_front.tscn", force)

	var rp := scripted(Node3D.new(), "res://scripts/fx/ripple.gd", "Ripple")
	pack(rp, "res://scenes/fx/ripple.tscn", force)

	var cam := scripted(Node3D.new(), "res://scripts/camera/follow_camera.gd", "FollowCamera")
	var arm := SpringArm3D.new()
	arm.name = "Arm"
	cam.add_child(arm)
	var c3 := Camera3D.new()
	c3.name = "Camera"
	arm.add_child(c3)
	pack(cam, "res://scenes/camera/follow_camera.tscn", force)


static func pickups(force: bool) -> void:
	for golden in [false, true]:
		var c := scripted(Area3D.new(), "res://scripts/world/crumb.gd", "GoldenCrumb" if golden else "Crumb")
		c.set("golden", golden)
		shape(c, sphere_shape(1.2))
		var v := node3d(c, "Visual", Vector3(0, 0.15, 0))
		var mname := "golden" if golden else "crumb"
		mesh(v, "A", box(Vector3(0.9, 0.6, 0.7)), mname, Vector3.ZERO, Vector3(0.3, 0.5, 0.2))
		mesh(v, "B", box(Vector3(0.6, 0.5, 0.8)), mname, Vector3(0.25, 0.15, 0.1), Vector3(-0.4, 1.1, 0.3))
		mesh(v, "C", box(Vector3(0.4, 0.4, 0.4)), mname, Vector3(-0.35, 0.05, -0.2), Vector3(0.7, 0.2, 0.9))
		merge_meshes(v)
		add_skin(v, "golden_crumb" if golden else "crumb", Vector3(1.3, 0.9, 1.3), Vector3(0, 0.05, 0))
		if golden:
			var glow := OmniLight3D.new()
			glow.name = "Glow"
			glow.light_color = Color(1, 0.8, 0.3)
			glow.omni_range = 6.0
			glow.light_energy = 1.5
			v.add_child(glow)
		_cull_far(c, 90.0)
		pack(c, "res://scenes/world/%s.tscn" % ("golden_crumb" if golden else "crumb"), force)

	# Gem shards (the mini maps' crumbs): a small glowing crystal.
	var sh := scripted(Area3D.new(), "res://scripts/world/crumb.gd", "GemShard")
	shape(sh, sphere_shape(1.2))
	var sv := node3d(sh, "Visual", Vector3(0, 0.6, 0))
	var top_cone := cyl(0.42, 0.7, 0.0)
	top_cone.radial_segments = 5
	mesh(sv, "Top", top_cone, "shard", Vector3(0, 0.3, 0))
	var bottom_cone := cyl(0.0, 0.45, 0.42)
	bottom_cone.radial_segments = 5
	mesh(sv, "Bottom", bottom_cone, "shard", Vector3(0, -0.22, 0))
	mesh(sv, "Chip", cyl(0.0, 0.4, 0.2), "shard", Vector3(0.35, 0.05, 0.1), Vector3(0.3, 0, -0.5))
	merge_meshes(sv)
	_cull_far(sh, 70.0)
	pack(sh, "res://scenes/world/gem_shard.tscn", force)

	var g := scripted(Area3D.new(), "res://scripts/world/goal.gd", "Goal")
	shape(g, box_shape(Vector3(5, 5, 5)), Vector3(0, 2.5, 0))
	var beacon := node3d(g, "Beacon")
	var beam := mesh(beacon, "Beam", cyl(1.6, 40.0, 0.4), "beacon", Vector3(0, 20, 0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = 2.4
	ring.outer_radius = 3.0
	mesh(beacon, "Ring", ring, "arrow", Vector3(0, 0.3, 0))
	pack(g, "res://scenes/world/goal.tscn", force)


## Bug food and crumb gems: one scene per item, all using PickupItem.
static func items(force: bool) -> void:
	var foods := ["sugar_cube", "cheese", "mint_leaf", "honey_drop", "coffee_bean", "kibble"]
	var gems := ["gem_amethyst", "gem_amber", "gem_emerald", "gem_ruby", "gem_diamond", "gem_sapphire"]
	for id: String in foods + gems:
		var gem := id.begins_with("gem_")
		var it := scripted(Area3D.new(), "res://scripts/world/pickup_item.gd", id.to_pascal_case())
		it.set("def", load("res://resources/items/%s.tres" % id))
		var h := 1.7 if gem else 0.65
		shape(it, sphere_shape(1.5 if gem else 1.3), Vector3(0, h, 0))
		var v := node3d(it, "Visual", Vector3(0, h, 0))
		var fit := _item_visual(v, id)
		merge_meshes(v)
		var keep := ["Glow", "Sparkles"]
		add_skin(v, id, fit, Vector3.ZERO, keep, 180.0)
		if gem:
			var glow := OmniLight3D.new()
			glow.name = "Glow"
			glow.light_color = (load("res://resources/items/%s.tres" % id) as ItemDef).color
			glow.omni_range = 5.0
			glow.light_energy = 1.2
			v.add_child(glow)
			var sp := node3d(v, "Sparkles")
			for i in 4:
				var a := TAU * i / 4.0
				var m := mesh(sp, "Sparkle", box(Vector3(0.12, 0.12, 0.12)), "sparkle",
					Vector3(cos(a) * 1.1, 0.35 * sin(a * 2.0), sin(a) * 1.1), Vector3(0.6, a, 0.6))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			merge_meshes(sp)
		_cull_far(it, 110.0)
		pack(it, "res://scenes/items/%s.tscn" % id, force)
	# Power-ups: a glowing coin with a raised symbol on both faces, low enough
	# to fit under the fridge. One material, so one draw call each.
	for id: String in ["power_turbo", "power_spring", "power_radar", "power_double", "power_shrink"]:
		var it := scripted(Area3D.new(), "res://scripts/world/pickup_item.gd", id.to_pascal_case())
		it.set("def", load("res://resources/items/%s.tres" % id))
		shape(it, sphere_shape(1.2), Vector3(0, 0.85, 0))
		var v := node3d(it, "Visual", Vector3(0, 0.85, 0))
		_power_visual(v, id)
		merge_meshes(v)
		add_skin(v, id, Vector3(1.2, 1.2, 0.5), Vector3.ZERO, [], 180.0)
		_cull_far(it, 45.0)
		pack(it, "res://scenes/items/%s.tscn" % id, force)


	# The mini maps' brass key (opens the way out).
	var key := scripted(Area3D.new(), "res://scripts/world/pickup_item.gd", "BrassKey")
	key.set("def", load("res://resources/items/brass_key.tres"))
	shape(key, sphere_shape(1.6), Vector3(0, 1.2, 0))
	var kv := node3d(key, "Visual", Vector3(0, 1.2, 0))
	mesh(kv, "Bow", _torus(0.3, 0.55), "brass", Vector3(0, 0.75, 0), Vector3(PI * 0.5, 0, 0))
	mesh(kv, "Shaft", box(Vector3(0.22, 1.5, 0.22)), "brass", Vector3(0, -0.2, 0))
	mesh(kv, "Bit", box(Vector3(0.55, 0.22, 0.2)), "brass", Vector3(0.3, -0.8, 0))
	mesh(kv, "Bit", box(Vector3(0.4, 0.2, 0.2)), "brass", Vector3(0.22, -0.45, 0))
	merge_meshes(kv)
	var kglow := OmniLight3D.new()
	kglow.name = "Glow"
	kglow.light_color = Color(1.0, 0.8, 0.35)
	kglow.omni_range = 6.0
	kglow.light_energy = 1.4
	kv.add_child(kglow)
	_cull_far(key, 120.0)
	pack(key, "res://scenes/items/brass_key.tscn", force)

	# Treasures: lost trinkets for the showcase, glowing in their rarity's
	# colour; epic and legendary ones send up a beam you can spot from afar.
	for d: Array in ResBuilder.TREASURES:
		var id: String = d[0]
		var rarity: int = d[2]
		var it := scripted(Area3D.new(), "res://scripts/world/pickup_item.gd", id.to_pascal_case())
		it.set("def", load("res://resources/items/%s.tres" % id))
		shape(it, sphere_shape(1.5), Vector3(0, 1.2, 0))
		var v := node3d(it, "Visual", Vector3(0, 1.2, 0))
		_treasure_visual(v, id)
		merge_meshes(v)
		var keep := ["Glow", "Sparkles"]
		add_skin(v, id, Vector3(1.6, 1.6, 1.6), Vector3.ZERO, keep, 180.0)
		var tint := ItemDef.RARITY_COLORS[rarity]
		if rarity >= 1:
			var glow := OmniLight3D.new()
			glow.name = "Glow"
			glow.light_color = tint
			glow.omni_range = 4.0 + rarity * 1.5
			glow.light_energy = 0.8 + rarity * 0.35
			v.add_child(glow)
		if rarity >= 2:
			var sp := node3d(v, "Sparkles")
			for i in 2 + rarity * 2:
				var a := TAU * i / float(2 + rarity * 2)
				var m := mesh(sp, "Sparkle", box(Vector3(0.12, 0.12, 0.12)), "sparkle",
					Vector3(cos(a) * 1.2, 0.4 * sin(a * 2.0), sin(a) * 1.2), Vector3(0.6, a, 0.6))
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			merge_meshes(sp)
		if rarity >= 2:
			var beam := mesh(it, "Beam", cyl(0.55, 36.0, 0.3), "rarity_beam" if rarity == 3 else "rarity_beam_epic", Vector3(0, 18.5, 0))
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Epic and legendary pieces (and their beams) show from across the
		# room; the everyday ones pop in closer.
		_cull_far(it, 150.0 if rarity >= 2 else 50.0)
		pack(it, "res://scenes/items/%s.tscn" % id, force)


## The trinket itself, about the size of a bug, from a few simple shapes.
static func _treasure_visual(v: Node3D, id: String) -> void:
	match id:
		"treasure_button":
			mesh(v, "Disc", cyl(0.8, 0.22), "label_red", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			mesh(v, "Lip", _torus(0.66, 0.8), "label_red", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			for hx in [-0.2, 0.2]:
				for hy in [-0.2, 0.2]:
					mesh(v, "Hole", cyl(0.09, 0.26), "dark_metal", Vector3(hx, hy, 0), Vector3(PI * 0.5, 0, 0))
		"treasure_bead":
			mesh(v, "Bead", sphere(0.62), "gem_sapphire")
			mesh(v, "Hole", cyl(0.17, 1.26), "dark_metal", Vector3.ZERO, Vector3(0, 0, PI * 0.5))
		"treasure_teaspoon":
			mesh(v, "Handle", box(Vector3(0.2, 0.08, 1.5)), "silver", Vector3(0, 0.1, -0.35), Vector3(0.15, 0, 0))
			mesh(v, "Bowl", sphere(0.38), "silver", Vector3(0, -0.02, 0.6), Vector3.ZERO, Vector3(1.0, 0.45, 1.3))
			mesh(v, "Tip", sphere(0.14), "silver", Vector3(0, 0.22, -1.08))
		"treasure_sea_glass":
			mesh(v, "Glass", sphere(0.62), "gem_emerald", Vector3.ZERO, Vector3(0.3, 0.4, 0.2), Vector3(1.25, 0.5, 0.9))
		"treasure_thimble":
			mesh(v, "Cup", cyl(0.6, 1.0, 0.48), "gold", Vector3(0, -0.1, 0))
			mesh(v, "Top", sphere(0.48, 0.5), "gold", Vector3(0, 0.4, 0))
			mesh(v, "Band", cyl(0.64, 0.12), "gold", Vector3(0, -0.55, 0))
		"treasure_ring":
			mesh(v, "Band", _torus(0.45, 0.62), "gold", Vector3(0, -0.1, 0), Vector3(PI * 0.5, 0, 0))
			mesh(v, "Setting", cyl(0.16, 0.2, 0.22), "gold", Vector3(0, 0.55, 0))
			mesh(v, "Stone", sphere(0.27, 0.42), "gem_diamond", Vector3(0, 0.78, 0))
		"treasure_toy_brick":
			mesh(v, "Brick", box(Vector3(1.3, 0.75, 0.85)), "label_red")
			for sx in [-0.32, 0.32]:
				for sz in [-0.2, 0.2]:
					mesh(v, "Stud", cyl(0.15, 0.2), "label_red", Vector3(sx, 0.47, sz))
		"treasure_marble":
			mesh(v, "Glass", sphere(0.62), "gem_sapphire")
			mesh(v, "Swirl", box(Vector3(0.14, 0.95, 0.32)), "gem_amber", Vector3.ZERO, Vector3(0.3, 0.5, 0.4))
		"treasure_pearl":
			mesh(v, "Pearl", sphere(0.58), "pearl")
		"treasure_gear":
			mesh(v, "Wheel", cyl(0.6, 0.18), "gold", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			for i in 10:
				var a := TAU * i / 10.0
				mesh(v, "Tooth", box(Vector3(0.2, 0.22, 0.18)), "gold", Vector3(cos(a) * 0.68, sin(a) * 0.68, 0), Vector3(0, 0, a))
			mesh(v, "Hub", cyl(0.14, 0.24), "dark_metal", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
		"treasure_earring":
			mesh(v, "Hook", _torus(0.16, 0.24), "silver", Vector3(0, 0.75, 0), Vector3(PI * 0.5, 0, 0))
			mesh(v, "Crystal", sphere(0.42), "gem_amethyst", Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(0.75, 1.35, 0.75))
			mesh(v, "Drop", sphere(0.18), "gem_amethyst", Vector3(0, 0.5, 0))
		"treasure_brooch":
			for i in 5:
				var a := TAU * i / 5.0
				mesh(v, "Ray", box(Vector3(0.32, 0.7, 0.16)), "gold", Vector3(sin(a) * 0.42, cos(a) * 0.42, 0), Vector3(0, 0, -a))
			mesh(v, "Centre", cyl(0.36, 0.2), "gold", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			mesh(v, "Ruby", sphere(0.24), "gem_ruby", Vector3(0, 0, 0.12))
		"treasure_acorn_cap":
			var cap := sphere(0.6, 0.6)
			cap.is_hemisphere = true
			mesh(v, "Cap", cap, "acorn", Vector3(0, 0.1, 0), Vector3(PI, 0, 0))
			mesh(v, "Stem", cyl(0.07, 0.4), "acorn", Vector3(0, 0.25, 0))
		"treasure_snail_shell":
			mesh(v, "Whorl", _torus(0.3, 0.62), "shell", Vector3(0, -0.15, 0), Vector3(PI * 0.5, 0, 0.2))
			mesh(v, "Whorl", _torus(0.15, 0.36), "shell", Vector3(0.05, -0.05, 0.15), Vector3(PI * 0.5, 0, 0.2))
			mesh(v, "Core", sphere(0.2), "shell", Vector3(0.08, 0.0, 0.25))
		"treasure_old_coin":
			mesh(v, "Coin", cyl(0.72, 0.14), "gold", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			mesh(v, "Rim", _torus(0.62, 0.74), "gold", Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			mesh(v, "Face", sphere(0.28), "gold", Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.5))
		"treasure_beetle_shell":
			mesh(v, "Shell", sphere(0.58), "gem_emerald", Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 0.55, 1.25))
			mesh(v, "Seam", box(Vector3(0.05, 0.62, 1.4)), "gold", Vector3(0, 0.02, 0))
		"treasure_clover":
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				mesh(v, "Leaf", sphere(0.32), "leaf_green", Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3), Vector3(0, -a, 0), Vector3(1.3, 0.25, 1.0))
			mesh(v, "Stem", cyl(0.05, 0.8), "leaf_green", Vector3(0, -0.35, 0.1), Vector3(0.3, 0, 0))
		"treasure_golden_acorn":
			mesh(v, "Nut", sphere(0.5), "gold", Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1.0, 1.3, 1.0))
			var cap2 := sphere(0.56, 0.56)
			cap2.is_hemisphere = true
			mesh(v, "Cap", cap2, "gold", Vector3(0, 0.3, 0))
			mesh(v, "Stem", cyl(0.07, 0.35), "gold", Vector3(0, 0.75, 0))


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	return t


static func _power_visual(v: Node3D, id: String) -> void:
	var m := id
	# The coin: a disc standing on edge with a rim.
	mesh(v, "Coin", cyl(0.55, 0.14), m, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.5
	rim.outer_radius = 0.62
	rim.rings = 20
	rim.ring_segments = 8
	mesh(v, "Rim", rim, m, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	for face in [-1.0, 1.0]:
		var z: float = face * 0.09
		match id:
			"power_turbo":
				# A lightning bolt.
				mesh(v, "Bolt", box(Vector3(0.12, 0.42, 0.06)), m, Vector3(0.06, 0.16, z), Vector3(0, 0, -0.45))
				mesh(v, "Bolt", box(Vector3(0.12, 0.42, 0.06)), m, Vector3(-0.06, -0.16, z), Vector3(0, 0, -0.45))
				mesh(v, "Bolt", box(Vector3(0.3, 0.08, 0.06)), m, Vector3(0.0, 0.0, z))
			"power_spring":
				# A spring's zigzag.
				for i in 4:
					var y := 0.27 - i * 0.18
					mesh(v, "Coil", box(Vector3(0.42, 0.07, 0.06)), m, Vector3(0, y, z), Vector3(0, 0, 0.35 if i % 2 == 0 else -0.35))
			"power_radar":
				# Radar rings around a dot.
				var ring := TorusMesh.new()
				ring.inner_radius = 0.24
				ring.outer_radius = 0.3
				ring.rings = 16
				ring.ring_segments = 6
				mesh(v, "Ring", ring, m, Vector3(0, 0, z), Vector3(PI * 0.5, 0, 0), Vector3(1, 0.3, 1))
				mesh(v, "Dot", sphere(0.08), m, Vector3(0, 0, z))
			"power_double":
				# Two crumbs side by side.
				for x in [-0.17, 0.17]:
					mesh(v, "Crumb", box(Vector3(0.2, 0.2, 0.08)), m, Vector3(x, 0, z), Vector3(0, 0, 0.5))
			"power_shrink":
				# Arrows pointing in.
				for x in [-1.0, 1.0]:
					var pm := PrismMesh.new()
					pm.size = Vector3(0.22, 0.2, 0.06)
					mesh(v, "Arrow", pm, m, Vector3(x * 0.2, 0, z), Vector3(0, 0, x * PI * 0.5))


## Builds an item's placeholder look; returns the box a generated model fits in.
static func _item_visual(v: Node3D, id: String) -> Vector3:
	match id:
		"sugar_cube":
			mesh(v, "Cube", box(Vector3(1.1, 1.1, 1.1)), "sugar", Vector3.ZERO, Vector3(0.1, 0.4, 0.05))
			for p in [Vector3(0.8, -0.45, 0.3), Vector3(-0.7, -0.5, -0.4), Vector3(0.2, -0.5, -0.85)]:
				mesh(v, "Grain", box(Vector3(0.22, 0.22, 0.22)), "sugar", p, Vector3(0.5, p.x, 0.3))
			return Vector3(1.8, 1.3, 1.8)
		"cheese":
			var w := PrismMesh.new()
			w.size = Vector3(1.6, 1.0, 1.2)
			w.left_to_right = 0.0
			mesh(v, "Wedge", w, "cheese", Vector3(0, -0.1, 0))
			for p in [Vector3(-0.2, -0.05, 0.61), Vector3(0.25, -0.35, 0.61), Vector3(-0.45, -0.4, -0.61), Vector3(0.1, -0.2, -0.61)]:
				mesh(v, "Hole", sphere(0.13), "cheese_hole", p, Vector3.ZERO, Vector3(1, 1, 0.4))
			return Vector3(1.7, 1.1, 1.3)
		"mint_leaf":
			mesh(v, "Leaf", sphere(0.75), "mint", Vector3(0, -0.4, 0), Vector3(0, 0.3, 0), Vector3(0.8, 0.12, 1.5))
			mesh(v, "Rib", box(Vector3(0.06, 0.06, 1.9)), "leaf_green", Vector3(0, -0.3, 0), Vector3(0, 0.3, 0))
			mesh(v, "Stem", cyl(0.05, 0.6), "leaf_green", Vector3(0.38, -0.35, 0.95), Vector3(PI * 0.5, 0.3, 0))
			return Vector3(1.4, 0.4, 2.4)
		"honey_drop":
			mesh(v, "Drop", sphere(0.55), "honey", Vector3(0, -0.1, 0))
			mesh(v, "Tip", cyl(0.53, 0.75, 0.02), "honey", Vector3(0, 0.45, 0))
			mesh(v, "Puddle", cyl(0.75, 0.08), "honey", Vector3(0, -0.6, 0))
			return Vector3(1.5, 1.4, 1.5)
		"coffee_bean":
			mesh(v, "Bean", sphere(0.55), "coffee", Vector3(0, -0.2, 0), Vector3.ZERO, Vector3(0.85, 0.6, 1.2))
			mesh(v, "Crease", box(Vector3(0.07, 0.06, 1.15)), "roach_dark", Vector3(0, 0.12, 0), Vector3(0, 0, 0))
			return Vector3(1.0, 0.8, 1.4)
		"kibble":
			for p in [Vector3(-0.35, -0.4, 0.1), Vector3(0.4, -0.4, -0.15), Vector3(0.05, -0.05, 0.05)]:
				var k := cyl(0.42, 0.32)
				k.radial_segments = 6
				mesh(v, "Kibble", k, "kibble", p, Vector3(0.2 * p.x, p.z * 3.0, 0.15))
			return Vector3(1.7, 0.9, 1.3)
		"gem_amethyst":
			var col := cyl(0.42, 1.1)
			col.radial_segments = 6
			mesh(v, "Crystal", col, id, Vector3(0, -0.15, 0))
			var tip := cyl(0.42, 0.55, 0.0)
			tip.radial_segments = 6
			mesh(v, "Tip", tip, id, Vector3(0, 0.67, 0))
			var small := cyl(0.22, 0.7)
			small.radial_segments = 6
			mesh(v, "Shard", small, id, Vector3(0.45, -0.35, 0.1), Vector3(0, 0, -0.5))
			return Vector3(1.2, 1.9, 1.0)
		"gem_amber":
			mesh(v, "Amber", sphere(0.7), id, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 1.0, 0.7))
			# A tiny ancient bug trapped inside.
			mesh(v, "Fossil", sphere(0.16), "roach_dark", Vector3(0, -0.05, 0), Vector3.ZERO, Vector3(0.7, 0.5, 1.4))
			return Vector3(1.2, 1.4, 1.0)
		"gem_emerald":
			mesh(v, "Table", box(Vector3(0.8, 1.2, 0.45)), id)
			mesh(v, "Bevel", box(Vector3(0.6, 1.0, 0.6)), id, Vector3.ZERO, Vector3(0, PI * 0.25, 0))
			return Vector3(1.0, 1.3, 1.0)
		"gem_ruby", "gem_diamond":
			var segs := 8 if id == "gem_diamond" else 6
			var crown := cyl(0.75, 0.32, 0.5)
			crown.radial_segments = segs
			mesh(v, "Crown", crown, id, Vector3(0, 0.25, 0))
			var pav := cyl(0.0, 0.85, 0.75)
			pav.radial_segments = segs
			mesh(v, "Pavilion", pav, id, Vector3(0, -0.33, 0))
			return Vector3(1.6, 1.3, 1.6)
		"gem_sapphire":
			var ov := sphere(0.6)
			ov.radial_segments = 8
			ov.rings = 4
			mesh(v, "Oval", ov, id, Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 1.15, 0.55))
			return Vector3(1.1, 1.5, 0.8)
	return Vector3.ONE


static func _prop(force: bool, name: String, m: Mesh, s: Shape3D, material: String, mass: float,
		trip: bool, noise: float, sound: String, offset: Vector3 = Vector3.ZERO, extra: Dictionary = {}) -> void:
	var p := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", name.capitalize().replace(" ", ""))
	p.set("mass", mass)
	p.set("trip_hazard", trip)
	p.set("noise_on_impact", noise)
	p.set("impact_sound", StringName(sound))
	for k: String in extra:
		p.set(k, extra[k])
	shape(p, s, offset)
	var v := node3d(p, "Visual")
	mesh(v, "Mesh", m, material, offset)
	add_skin(v, "prop_" + name, m.get_aabb().size, offset + m.get_aabb().get_center())
	_cull_far(p, 100.0)
	pack(p, "res://scenes/props/%s.tscn" % name, force)


static func _set_all(n: Object, values: Dictionary) -> void:
	for k: String in values:
		n.set(k, values[k])


## Things that crash when they're knocked off a table or a counter and make
## everyone look (PhysicsProp.commotion): a drinking glass and a teacup that
## shatter, a clay-potted plant that breaks and spills, and the domino (its
## row draws all of them as one multimesh: see LevelGeo.domino_run).
static func _crash_props(force: bool) -> void:
	var fragile := {"commotion": 3.5, "fragile": true, "crash_sound": &"shatter", "crash_speed": 12.0}
	# Glazed china, glass and a clay pot slide easily on a counter or a
	# bench: even the lightest bug (the ant) can push them along.
	var slick := PhysicsMaterial.new()
	slick.friction = 0.25
	var glass_shape := CylinderShape3D.new()
	glass_shape.radius = 1.1
	glass_shape.height = 3.6
	var g := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", "Glass")
	_set_all(g, {"mass": 0.4, "noise_on_impact": 1.4, "impact_sound": &"clatter", "physics_material_override": slick}.merged(fragile))
	shape(g, glass_shape)
	var gv := node3d(g, "Visual")
	mesh(gv, "Mesh", cyl(1.1, 3.6, 0.9), "glass")
	_cull_far(g, 70.0)
	pack(g, "res://scenes/props/glass.tscn", force)

	var cup_shape := CylinderShape3D.new()
	cup_shape.radius = 1.3
	cup_shape.height = 1.6
	var c := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", "Teacup")
	_set_all(c, {"mass": 0.3, "noise_on_impact": 1.3, "impact_sound": &"clang", "physics_material_override": slick}.merged(fragile))
	shape(c, cup_shape)
	var cv := node3d(c, "Visual")
	mesh(cv, "Cup", cyl(1.35, 1.6, 0.95), "plastic_white")
	var handle := TorusMesh.new()
	handle.inner_radius = 0.3
	handle.outer_radius = 0.55
	mesh(cv, "Handle", handle, "plastic_white", Vector3(1.45, 0.05, 0), Vector3(PI * 0.5, 0, 0))
	merge_meshes(cv)
	_cull_far(c, 70.0)
	pack(c, "res://scenes/props/teacup.tscn", force)

	var pot_shape := CylinderShape3D.new()
	pot_shape.radius = 1.9
	pot_shape.height = 3.2
	var pl := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", "PottedPlant")
	_set_all(pl, {"mass": 0.6, "noise_on_impact": 1.8, "impact_sound": &"thud", "commotion": 4.5, "fragile": true,
		"crash_sound": &"pot_crash", "crash_speed": 12.0, "physics_material_override": slick})
	shape(pl, pot_shape)
	var pv := node3d(pl, "Visual")
	mesh(pv, "Pot", cyl(2.0, 3.2, 1.5), "terracotta")
	mesh(pv, "Rim", cyl(2.15, 0.5), "terracotta", Vector3(0, 1.45, 0))
	for i in 5:
		# Five leaves fanning out of the pot.
		var a := TAU * i / 5.0
		mesh(pv, "Leaf", sphere(0.75), "leaf_green", Vector3(cos(a) * 0.9, 3.4, sin(a) * 0.9),
			Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45), Vector3(0.8, 2.6, 0.35))
	mesh(pv, "Stem", cyl(0.18, 2.6), "leaf_green", Vector3(0, 2.8, 0))
	# Two materials, two meshes (pot, leaves): small on a phone past 60.
	merge_meshes(pv)
	_cull_far(pl, 60.0)
	pack(pl, "res://scenes/props/potted_plant.tscn", force)

	# A domino: just the body (its row draws them all at once).
	var d := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", "Domino")
	_set_all(d, {"mass": 0.15, "noise_on_impact": 0.5, "impact_sound": &"domino", "stuns_threats": false,
		"tip_height": 1.4, "impact_speed": 2.0})
	shape(d, box_shape(Vector3(2.0, 4.0, 0.7)))
	pack(d, "res://scenes/props/domino.tscn", force)


static func props(force: bool) -> void:
	_prop(force, "grape", sphere(0.9), sphere_shape(0.9), "grape", 0.5, true, 0.8, "squish")
	_prop(force, "pea", sphere(0.5), sphere_shape(0.5), "pea", 0.1, false, 1.4, "clatter")
	var cap_shape := CylinderShape3D.new()
	cap_shape.radius = 1.0
	cap_shape.height = 0.4
	_prop(force, "bottle_cap", cyl(1.0, 0.4), cap_shape, "metal", 0.2, false, 2.2, "clatter")
	var mug_shape := CylinderShape3D.new()
	mug_shape.radius = 2.0
	mug_shape.height = 4.0
	_prop(force, "mug", cyl(2.0, 4.0), mug_shape, "plastic_white", 3.0, false, 2.5, "clang", Vector3.ZERO,
		{"commotion": 3.0})
	_prop(force, "cereal_box", box(Vector3(5, 9, 2)), box_shape(Vector3(5, 9, 2)), "chip_bag", 1.2, false, 1.6, "thud",
		Vector3.ZERO, {"commotion": 2.5})
	_crash_props(force)
	_prop(force, "ball", sphere(1.6), sphere_shape(1.6), "ball", 0.6, true, 1.0, "thud")
	_prop(force, "acorn", sphere(0.7, 1.0), sphere_shape(0.6), "dark_wood", 0.2, false, 1.2, "clatter")
	_household_props(force)
	_more_household_props(force)


static func _phys(friction: float, bounce: float = 0.0) -> PhysicsMaterial:
	var m := PhysicsMaterial.new()
	m.friction = friction
	m.bounce = bounce
	return m


## `m` with every vertex painted `c` (several colours in one merged mesh).
static func _painted(m: Mesh, c: Color) -> ArrayMesh:
	var arrays := m.surface_get_arrays(0)
	var cols := PackedColorArray()
	cols.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(c)
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _body(node_name: String, values: Dictionary) -> RigidBody3D:
	var p := scripted(RigidBody3D.new(), "res://scripts/stealth/physics_prop.gd", node_name) as RigidBody3D
	_set_all(p, values)
	return p


## The points of a mesh (each once), placed by `xf`, as a convex collision
## shape: an egg or an apple rolls the way its real shape does.
static func _hull(m: Mesh, xf: Transform3D = Transform3D.IDENTITY) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	var seen := {}
	for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := xf * v
		var key := at.snapped(Vector3.ONE * 0.001)
		if not seen.has(key):
			seen[key] = true
			pts.append(at)
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


## Circles of points (radius, height) as a convex shape: a flower pot, a gnome.
static func _rings_hull(rings: Array, apex: float = INF) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for r: Vector2 in rings:
		for i in 12:
			var a := TAU * i / 12.0
			pts.append(Vector3(cos(a) * r.x, r.y, sin(a) * r.x))
	if apex < INF:
		pts.append(Vector3(0, apex, 0))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


## Household things to push, knock over, roll, or roll into each other: salt
## and pepper shakers, a soda can, an egg, a marble and soup cans (kitchen);
## toy blocks, a toy car and a book (living room); an apple, a pinecone, a
## clay pot and a garden gnome (backyard). 1 unit ~ 2.5 cm.
static func _household_props(force: bool) -> void:
	_shaker(force, "salt_shaker", "salt")
	_shaker(force, "pepper_shaker", "pepper")
	_soda_can(force)
	_egg(force)
	_marble(force)
	_stack_pieces(force)
	_toy_car(force)
	_book(force)
	_apple(force)
	_pinecone(force)
	_clay_pot(force)
	_garden_gnome(force)


## Thick glass with a column of salt (or pepper) and a domed steel cap. Tall
## and light: a push near the top tips it over, then it rolls.
static func _shaker(force: bool, id: String, fill: String) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = 0.8
	sh.height = 3.5
	var p := _body(id.to_pascal_case(), {"mass": 0.25, "noise_on_impact": 1.2, "impact_sound": &"clink", "impact_speed": 4.0,
		"commotion": 2.0, "crash_sound": &"clatter", "crash_speed": 14.0, "tip_height": 1.2, "topple_sound": &"clink",
		"physics_material_override": _phys(0.5)})
	shape(p, sh)
	var v := node3d(p, "Visual")
	mesh(v, "Glass", cyl(0.8, 2.8, 0.74), "glass", Vector3(0, -0.35, 0))
	mesh(v, "Fill", cyl(0.66, 1.9), fill, Vector3(0, -0.68, 0))
	mesh(v, "Cap", cyl(0.8, 0.36), "metal", Vector3(0, 1.23, 0))
	mesh(v, "Cap", sphere(0.8), "metal", Vector3(0, 1.41, 0), Vector3.ZERO, Vector3(1.0, 0.4, 1.0))
	merge_meshes(v)
	_cull_far(p, 60.0)
	pack(p, "res://scenes/props/%s.tscn" % id, force)


## A full can of soda: slides along upright, rolls once it's on its side.
static func _soda_can(force: bool) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = 1.32
	sh.height = 4.9
	var p := _body("SodaCan", {"mass": 0.9, "noise_on_impact": 1.8, "impact_sound": &"clang", "impact_speed": 4.0,
		"commotion": 2.5, "crash_sound": &"clang", "crash_speed": 14.0, "physics_material_override": _phys(0.35)})
	shape(p, sh)
	var v := node3d(p, "Visual")
	mesh(v, "Body", cyl(1.32, 4.1), "soda_red", Vector3(0, -0.05, 0))
	# The brand's white swoosh round the middle.
	mesh(v, "Wave", cyl(1.335, 0.5), "plastic_white", Vector3(0, 0.45, 0), Vector3(0.12, 0, 0.05))
	mesh(v, "Tin", cyl(1.0, 0.35, 1.32), "metal", Vector3(0, -2.275, 0))
	mesh(v, "Tin", cyl(1.32, 0.38, 1.1), "metal", Vector3(0, 2.19, 0))
	mesh(v, "Tin", cyl(1.08, 0.06), "metal", Vector3(0, 2.36, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 1.0
	rim.outer_radius = 1.16
	mesh(v, "Tin", rim, "metal", Vector3(0, 2.38, 0))
	mesh(v, "Tin", box(Vector3(0.55, 0.05, 0.32)), "metal", Vector3(0.25, 2.42, 0))
	merge_meshes(v)
	_cull_far(p, 70.0)
	pack(p, "res://scenes/props/soda_can.tscn", force)


## A hen's egg lying on its side. Its real (lopsided) shape is its collision
## shape, so it rolls round in an arc; off a counter it cracks open with a
## splat, leaves a puddle and everyone turns to look.
static func _egg(force: bool) -> void:
	var rings: Array = []
	var n := 12
	for k in n + 1:
		var u := -cos(PI * k / n)
		var r := 0.9 * sqrt(maxf(1.0 - u * u, 0.0)) * (1.0 - 0.13 * u)
		rings.append([u * 1.15, r, r])
	var egg := SmoothMesh.lathe(rings, 16)
	# On its side: the pointed end towards +X.
	var lie := Vector3(0, 0, -PI * 0.5)
	var p := _body("Egg", {"mass": 0.3, "noise_on_impact": 0.7, "impact_sound": &"clink", "impact_speed": 4.0,
		"stuns_threats": false, "commotion": 3.5, "fragile": true, "splat": true, "crash_sound": &"splat",
		"crash_speed": 9.0, "physics_material_override": _phys(0.7)})
	shape(p, _hull(egg, Transform3D(Basis.from_euler(lie), Vector3.ZERO)))
	var v := node3d(p, "Visual")
	mesh(v, "Shell", egg, "eggshell", Vector3.ZERO, lie)
	merge_meshes(v)
	_cull_far(p, 55.0)
	pack(p, "res://scenes/props/egg.tscn", force)


## A big glass shooter marble: light and round, it rolls off fast and far,
## and a person who steps on one goes flying (trip hazard).
static func _marble(force: bool) -> void:
	var p := _body("Marble", {"mass": 0.15, "noise_on_impact": 1.0, "impact_sound": &"clink", "impact_speed": 3.0,
		"trip_hazard": true, "physics_material_override": _phys(0.4, 0.3)})
	shape(p, sphere_shape(0.55))
	var v := node3d(p, "Visual")
	mesh(v, "Glass", sphere(0.55), "glass")
	mesh(v, "Swirl", sphere(0.42), "marble_core", Vector3.ZERO, Vector3(0.5, 0.3, 0.9), Vector3(1.0, 0.22, 0.62))
	mesh(v, "Swirl", sphere(0.36), "marble_core", Vector3.ZERO, Vector3(-0.7, 1.2, 0.2), Vector3(0.95, 0.2, 0.5))
	merge_meshes(v)
	_cull_far(p, 45.0)
	pack(p, "res://scenes/props/marble.tscn", force)


## Pieces of a stack (LevelGeo.can_pyramid / block_tower): just the bodies,
## the stack draws them all at once.
static func _stack_pieces(force: bool) -> void:
	var can_shape := CylinderShape3D.new()
	can_shape.radius = 1.5
	can_shape.height = 4.0
	# Tins on a stone counter slide easily (a roll of the soda can shifts one).
	var sc := _body("SoupCan", {"mass": 0.4, "noise_on_impact": 1.6, "impact_sound": &"clang", "impact_speed": 4.0,
		"commotion": 3.0, "crash_sound": &"clang", "crash_speed": 14.0, "physics_material_override": _phys(0.2)})
	shape(sc, can_shape)
	pack(sc, "res://scenes/props/soup_can.tscn", force)
	var tb := _body("ToyBlock", {"mass": 0.2, "noise_on_impact": 0.8, "impact_sound": &"domino", "impact_speed": 3.0,
		"stuns_threats": false, "physics_material_override": _phys(0.6)})
	shape(tb, box_shape(Vector3.ONE * 1.8))
	pack(tb, "res://scenes/props/toy_block.tscn", force)


## A die-cast toy car (faces +X): rolls a long way when pushed from behind,
## grips sideways (ToyCar). Step on it and you go flying.
static func _toy_car(force: bool) -> void:
	var car := scripted(RigidBody3D.new(), "res://scripts/stealth/toy_car.gd", "ToyCar") as RigidBody3D
	_set_all(car, {"mass": 0.35, "noise_on_impact": 1.2, "impact_sound": &"clatter", "impact_speed": 4.0,
		"trip_hazard": true, "physics_material_override": _phys(0.05)})
	shape(car, box_shape(Vector3(3.0, 0.8, 1.25)), Vector3(0, 0.22, 0), Vector3.ZERO, "Body")
	for x in [-0.95, 0.95]:
		for z in [-0.55, 0.55]:
			shape(car, sphere_shape(0.3), Vector3(x, -0.22, z), Vector3.ZERO,
				"Wheel%s%s" % ["F" if x > 0.0 else "R", "L" if z < 0.0 else "R"])
	var v := node3d(car, "Visual")
	mesh(v, "Paint", box(Vector3(3.0, 0.42, 1.2)), "toy_car", Vector3(0, -0.02, 0))
	mesh(v, "Paint", box(Vector3(1.45, 0.42, 1.04)), "toy_car", Vector3(-0.15, 0.4, 0))
	mesh(v, "Paint", box(Vector3(0.5, 0.14, 1.1)), "toy_car", Vector3(1.25, 0.24, 0), Vector3(0, 0, -0.35))
	mesh(v, "Windows", box(Vector3(1.47, 0.24, 1.06)), "goggles", Vector3(-0.15, 0.4, 0))
	for x in [-0.95, 0.95]:
		for z in [-0.6, 0.6]:
			mesh(v, "Tyre", cyl(0.3, 0.22), "rubber", Vector3(x, -0.22, z), Vector3(PI * 0.5, 0, 0))
			mesh(v, "Chrome", cyl(0.15, 0.24), "metal", Vector3(x, -0.22, z), Vector3(PI * 0.5, 0, 0))
	for x in [-1.52, 1.52]:
		mesh(v, "Chrome", box(Vector3(0.12, 0.16, 1.22)), "metal", Vector3(x, -0.1, 0))
	for z in [-0.4, 0.4]:
		mesh(v, "Chrome", sphere(0.1), "metal", Vector3(1.5, 0.08, z))
	merge_meshes(v)
	_cull_far(car, 60.0)
	pack(car, "res://scenes/props/toy_car.tscn", force)


## A hardback standing on its end (cover to the front): a light push tips it
## over with a slap; off a shelf it lands with a thud everyone hears.
static func _book(force: bool) -> void:
	var bk := _body("Book", {"mass": 1.2, "noise_on_impact": 2.0, "impact_sound": &"thud", "impact_speed": 4.0,
		"commotion": 3.0, "crash_sound": &"thud", "crash_speed": 14.0, "tip_height": 3.0, "topple_sound": &"smack",
		"physics_material_override": _phys(0.6)})
	shape(bk, box_shape(Vector3(6.0, 8.8, 1.0)))
	# One material, the colours painted on, so the whole book is one mesh.
	var cloth := Color(0.16, 0.38, 0.22)
	var pages := Color(0.92, 0.9, 0.84)
	var gold := Color(0.85, 0.65, 0.25)
	var v := node3d(bk, "Visual")
	mesh(v, "Cover", _painted(box(Vector3(6.0, 8.8, 0.1)), cloth), "bookbinding", Vector3(0, 0, -0.45))
	mesh(v, "BackCover", _painted(box(Vector3(6.0, 8.8, 0.1)), cloth), "bookbinding", Vector3(0, 0, 0.45))
	mesh(v, "Spine", _painted(box(Vector3(0.12, 8.8, 1.0)), cloth), "bookbinding", Vector3(-2.94, 0, 0))
	mesh(v, "Pages", _painted(box(Vector3(5.8, 8.56, 0.82)), pages), "bookbinding", Vector3(0.04, 0, 0))
	# A gold title on the front and on the spine.
	mesh(v, "Title", _painted(box(Vector3(3.6, 0.5, 0.04)), gold), "bookbinding", Vector3(0.2, 2.6, -0.51))
	mesh(v, "SpineTitle", _painted(box(Vector3(0.04, 1.8, 0.6)), gold), "bookbinding", Vector3(-3.01, 1.6, 0))
	merge_meshes(v)
	_cull_far(bk, 55.0)
	pack(bk, "res://scenes/props/book.tscn", force)


## A red apple (stalk and leaf): its own lopsided shape rolls it a little off
## line. Heavy enough to knock a clay pot off a table.
static func _apple(force: bool) -> void:
	var prof := [[-1.36, 0.0], [-1.34, 0.42], [-1.25, 0.82], [-1.04, 1.18], [-0.66, 1.48], [-0.16, 1.63], [0.34, 1.66],
		[0.8, 1.53], [1.1, 1.25], [1.27, 0.88], [1.34, 0.5], [1.37, 0.2], [1.38, 0.0]]
	var rings: Array = []
	for r: Array in prof:
		rings.append([r[0], r[1], float(r[1]) * 0.96])
	var apple := SmoothMesh.lathe(rings, 14)
	var p := _body("Apple", {"mass": 0.8, "noise_on_impact": 1.4, "impact_sound": &"thud", "impact_speed": 4.0,
		"commotion": 2.0, "crash_sound": &"thud", "crash_speed": 16.0, "physics_material_override": _phys(0.6)})
	shape(p, _hull(apple))
	var v := node3d(p, "Visual")
	mesh(v, "Peel", apple, "apple_red")
	mesh(v, "Stalk", cyl(0.07, 0.6, 0.045), "dark_wood", Vector3(0.06, 1.55, 0), Vector3(0, 0, -0.25))
	mesh(v, "Leaf", sphere(0.3), "leaf_green", Vector3(0.42, 1.6, 0.1), Vector3(0.0, 0.4, 0.35), Vector3(1.6, 0.18, 0.7))
	merge_meshes(v)
	_cull_far(p, 70.0)
	pack(p, "res://scenes/props/apple.tscn", force)


## A pine cone lying on its side: ridged scales, light (even the ant can
## roll it), and it wobbles off in an arc.
static func _pinecone(force: bool) -> void:
	var rings: Array = []
	var n := 14
	for k in n + 1:
		var u := float(k) / n
		var r := pow(sin(PI * pow(u, 0.75)), 0.8) * (1.0 - 0.35 * u)
		if k % 2 == 1:
			r *= 0.82
		rings.append([-1.6 + 3.2 * u, r, r])
	var cone := SmoothMesh.lathe(rings, 10)
	var lie := Vector3(0, 0, -PI * 0.5)
	var p := _body("Pinecone", {"mass": 0.12, "noise_on_impact": 0.6, "impact_sound": &"clatter", "impact_speed": 3.0,
		"stuns_threats": false, "physics_material_override": _phys(0.7)})
	shape(p, _hull(cone, Transform3D(Basis.from_euler(lie), Vector3.ZERO)))
	var v := node3d(p, "Visual")
	mesh(v, "Scales", cone, "pinecone", Vector3.ZERO, lie)
	merge_meshes(v)
	_cull_far(p, 50.0)
	pack(p, "res://scenes/props/pinecone.tscn", force)


## A small terracotta pot with a seedling. Slides easily (glazed clay on a
## table) and breaks when it falls.
static func _clay_pot(force: bool) -> void:
	var p := _body("ClayPot", {"mass": 0.5, "noise_on_impact": 1.6, "impact_sound": &"thud", "impact_speed": 4.0,
		"commotion": 4.0, "fragile": true, "crash_sound": &"pot_crash", "crash_speed": 12.0,
		"physics_material_override": _phys(0.25)})
	shape(p, _rings_hull([Vector2(1.4, -1.8), Vector2(2.15, 1.85)]))
	var v := node3d(p, "Visual")
	mesh(v, "Pot", cyl(1.4, 3.4, 1.95), "terracotta", Vector3(0, -0.1, 0))
	mesh(v, "Pot", cyl(2.05, 0.55), "terracotta", Vector3(0, 1.35, 0))
	var lip := TorusMesh.new()
	lip.inner_radius = 1.7
	lip.outer_radius = 2.2
	mesh(v, "Pot", lip, "terracotta", Vector3(0, 1.6, 0))
	mesh(v, "Soil", cyl(1.85, 0.04), "soil", Vector3(0, 1.645, 0))
	mesh(v, "Sprout", cyl(0.06, 0.9), "leaf_green", Vector3(0, 2.1, 0))
	for side in [-1.0, 1.0]:
		mesh(v, "Sprout", sphere(0.35), "leaf_green", Vector3(side * 0.35, 2.5, 0), Vector3(0, 0, side * 0.4), Vector3(1.4, 0.15, 0.7))
	merge_meshes(v)
	_cull_far(p, 60.0)
	pack(p, "res://scenes/props/clay_pot.tscn", force)


## A little glazed garden gnome (17 cm): heavy, so only the strongest pusher
## (the cockroach) can tip it, or something knocked into it. Off a rock it
## shatters.
static func _garden_gnome(force: bool) -> void:
	var p := _body("GardenGnome", {"mass": 5.0, "noise_on_impact": 2.5, "impact_sound": &"thud", "impact_speed": 4.0,
		"commotion": 4.0, "fragile": true, "crash_sound": &"pot_crash", "crash_speed": 13.0, "tip_height": 2.5,
		"topple_sound": &"thud", "nudge_strength": 1.0, "physics_material_override": _phys(0.8)})
	shape(p, _rings_hull([Vector2(1.3, -3.5), Vector2(1.28, -1.6), Vector2(0.95, 1.0)], 3.5))
	var v := node3d(p, "Visual")
	mesh(v, "Stump", cyl(1.3, 0.35, 1.2), "dark_wood", Vector3(0, -3.325, 0))
	var coat := SmoothMesh.lathe([[-3.15, 1.15, 1.1], [-2.4, 1.22, 1.17], [-1.6, 1.25, 1.2], [-0.8, 1.12, 1.07],
		[-0.2, 0.92, 0.88], [0.2, 0.7, 0.68], [0.35, 0.0, 0.0]], 16)
	mesh(v, "Coat", coat, "ceramic_blue")
	for side in [-1.0, 1.0]:
		bone(v, "Coat", Vector3(side * 0.85, 0.0, 0.1), Vector3(side * 0.78, -1.15, 0.72), 0.27, 0.22, "ceramic_blue")
		mesh(v, "Face", sphere(0.25), "ceramic_skin", Vector3(side * 0.72, -1.3, 0.85))
	mesh(v, "Stump", cyl(1.27, 0.22), "dark_wood", Vector3(0, -1.3, 0))
	mesh(v, "Buckle", box(Vector3(0.38, 0.3, 0.08)), "brass", Vector3(0, -1.3, 1.27))
	mesh(v, "Beard", sphere(0.8), "ceramic_white", Vector3(0, -0.25, 0.62), Vector3(0.12, 0, 0), Vector3(1.0, 1.45, 0.55))
	mesh(v, "Beard", sphere(0.3), "ceramic_white", Vector3(0, 0.5, 0.64), Vector3.ZERO, Vector3(1.7, 0.55, 0.6))
	mesh(v, "Face", sphere(0.72), "ceramic_skin", Vector3(0, 0.75, 0.05))
	mesh(v, "Face", sphere(0.24), "ceramic_skin", Vector3(0, 0.72, 0.74))
	mesh(v, "Hat", cyl(0.86, 2.6, 0.02), "ceramic_red", Vector3(0, 2.2, -0.05), Vector3(-0.12, 0, 0.08))
	merge_meshes(v)
	_cull_far(p, 80.0)
	pack(p, "res://scenes/props/garden_gnome.tscn", force)


# --- More household things (Dec 2026) ------------------------------------------

## More things to push, roll, spin and knock into each other: a lemon, a wine
## cork, a wooden spoon, a matchbox and a roll of tape (kitchen); dice,
## crayons, cork coasters, a rubber duck and a toy bowling set (living room);
## a golf ball, flat pebbles, a toy bucket of sand, a shuttlecock and a twig
## (backyard). Each draws as one mesh (colours painted on), or as part of its
## stack's multimesh. 1 unit ~ 2.5 cm.
static func _more_household_props(force: bool) -> void:
	_lemon(force)
	_wine_cork(force)
	_wooden_spoon(force)
	_matchbox(force)
	_tape_roll(force)
	_die(force)
	_rubber_duck(force)
	_bowling_ball(force)
	_golf_ball(force)
	_sand_bucket(force)
	_shuttlecock(force)
	_twig(force)
	_more_stack_pieces(force)


## `m` painted `c`, added under `parent` (several painted parts on one white
## material merge into a single mesh).
static func _paint(parent: Node, part: String, m: Mesh, material: String, c: Color, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	return mesh(parent, part, _painted(m, c), material, pos, rot, scl)


## Points of every listed mesh (each placed by its transform) as one convex
## collision shape.
static func _hull_of(parts: Array) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	var seen := {}
	for part: Array in parts:
		var xf: Transform3D = part[1]
		for v: Vector3 in (part[0] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := xf * v
			var key := at.snapped(Vector3.ONE * 0.001)
			if not seen.has(key):
				seen[key] = true
				pts.append(at)
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s


## A box with rounded edges and corners (a die): `n` steps across each face.
static func _rounded_box(size: float, radius: float, n: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var inner := h - radius
	for axis in 3:
		for sgn: float in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := nrm.cross(u)
			var grid: Array = []
			for i in n + 1:
				var row: Array = []
				for j in n + 1:
					var q := nrm * h + u * lerpf(-h, h, float(i) / n) + v * lerpf(-h, h, float(j) / n)
					var core := q.clamp(Vector3.ONE * -inner, Vector3.ONE * inner)
					var out := q - core
					var nn := out.normalized() if out.length() > 0.0001 else nrm
					row.append([core + nn * radius, nn])
				grid.append(row)
			for i in n:
				for j in n:
					var quad: Array = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
					for tri: Array in [[0, 1, 2], [0, 2, 3]]:
						var a: Array = quad[tri[0]]
						var b: Array = quad[tri[1]]
						var c: Array = quad[tri[2]]
						# Godot's front faces wind clockwise seen from outside.
						if ((b[0] as Vector3) - (a[0] as Vector3)).cross((c[0] as Vector3) - (a[0] as Vector3)).dot(nrm) > 0.0:
							var t := b
							b = c
							c = t
						for corner: Array in [a, b, c]:
							st.set_normal(corner[1])
							st.add_vertex(corner[0])
	# Indexed like the built-in meshes, so merge_meshes keeps it when it is
	# merged with them (mixed in unindexed, it would be dropped).
	st.index()
	return st.commit()


## A lemon lying on its side (pointed ends along X): rolls along when pushed
## side-on, wobbling a little on its nubs. Heavier than it looks: the ant
## only just gets it going. Off a table it lands with a thud.
static func _lemon(force: bool) -> void:
	var prof := [[-1.5, 0.0], [-1.42, 0.12], [-1.32, 0.3], [-1.12, 0.6], [-0.8, 0.88], [-0.4, 1.04], [0.0, 1.1],
		[0.4, 1.04], [0.8, 0.88], [1.12, 0.6], [1.32, 0.3], [1.42, 0.12], [1.5, 0.0]]
	var rings: Array = []
	for r: Array in prof:
		rings.append([r[0], r[1], r[1]])
	var lemon := SmoothMesh.lathe(rings, 16)
	var lie := Vector3(0, 0, -PI * 0.5)
	var p := _body("Lemon", {"mass": 1.0, "noise_on_impact": 1.4, "impact_sound": &"thud", "impact_speed": 4.0,
		"commotion": 2.0, "crash_sound": &"thud", "crash_speed": 16.0, "physics_material_override": _phys(0.7)})
	shape(p, _hull(lemon, Transform3D(Basis.from_euler(lie), Vector3.ZERO)))
	var v := node3d(p, "Visual")
	mesh(v, "Peel", lemon, "lemon", Vector3.ZERO, lie)
	merge_meshes(v)
	_cull_far(p, 55.0)
	pack(p, "res://scenes/props/lemon.tscn", force)


## A wine cork lying on its side (along X), one end stained: so light even
## the ant sends it rolling off in a straight line.
static func _wine_cork(force: bool) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = 0.48
	sh.height = 1.76
	var side := Vector3(0, 0, PI * 0.5)
	var p := _body("WineCork", {"mass": 0.08, "noise_on_impact": 0.4, "impact_sound": &"clatter", "impact_speed": 5.0,
		"stuns_threats": false, "physics_material_override": _phys(0.8)})
	shape(p, sh, Vector3.ZERO, side)
	var v := node3d(p, "Visual")
	_paint(v, "Cork", cyl(0.48, 1.7), "cork", Color.WHITE, Vector3.ZERO, side)
	_paint(v, "Cork", cyl(0.47, 0.06), "cork", Color(0.62, 0.3, 0.42), Vector3(0.85, 0, 0), side)
	merge_meshes(v)
	_cull_far(p, 40.0)
	pack(p, "res://scenes/props/wine_cork.tscn", force)


## A wooden spoon lying flat (handle along -X, bowl at +X). Push one end and
## it swings round (PhysicsProp.swings); push the middle and it slides.
static func _wooden_spoon(force: bool) -> void:
	var p := _body("WoodenSpoon", {"mass": 0.35, "noise_on_impact": 0.9, "impact_sound": &"domino", "impact_speed": 3.5,
		"stuns_threats": false, "commotion": 2.0, "crash_sound": &"clatter", "crash_speed": 16.0, "swings": true,
		"physics_material_override": _phys(0.4)})
	var t := 0.35
	shape(p, box_shape(Vector3(7.6, t, 0.62)), Vector3(-2.2, 0, 0), Vector3.ZERO, "Handle")
	var bowl_pts := PackedVector3Array()
	for i in 14:
		var a := TAU * i / 14.0
		for y: float in [-t * 0.5, t * 0.5]:
			bowl_pts.append(Vector3(3.6 + cos(a) * 1.75, y, sin(a) * 1.15))
	var bowl_shape := ConvexPolygonShape3D.new()
	bowl_shape.points = bowl_pts
	shape(p, bowl_shape, Vector3.ZERO, Vector3.ZERO, "Bowl")
	var v := node3d(p, "Visual")
	var handle := cyl(0.3, 7.8, 0.24)
	# Flattened (local X ends up upright once it lies along the world X).
	mesh(v, "Wood", handle, "spoon_wood", Vector3(-2.1, 0, 0), Vector3(0, 0, -PI * 0.5), Vector3(0.58, 1.0, 1.0))
	# The bowl: a shallow oval, dished on top.
	mesh(v, "Wood", sphere(1.0), "spoon_wood", Vector3(3.6, -0.02, 0), Vector3.ZERO, Vector3(1.75, 0.15, 1.15))
	mesh(v, "Wood", cyl(0.95, 0.05), "spoon_wood", Vector3(3.6, 0.13, 0), Vector3.ZERO, Vector3(1.75, 1.0, 1.15))
	mesh(v, "Wood", sphere(0.36), "spoon_wood", Vector3(1.7, 0, 0), Vector3.ZERO, Vector3(1.6, 0.42, 0.9))
	mesh(v, "Wood", sphere(0.3), "spoon_wood", Vector3(-6.0, 0, 0), Vector3.ZERO, Vector3(0.8, 0.58, 1.0))
	merge_meshes(v)
	_cull_far(p, 50.0)
	pack(p, "res://scenes/props/wooden_spoon.tscn", force)


## A box of kitchen matches lying flat: slides easily on a counter, rattles
## when it lands. Light: any bug can shove it along.
static func _matchbox(force: bool) -> void:
	var size := Vector3(2.1, 0.6, 1.45)
	var p := _body("Matchbox", {"mass": 0.12, "noise_on_impact": 1.0, "impact_sound": &"rattle", "impact_speed": 3.5,
		"stuns_threats": false, "commotion": 1.5, "crash_sound": &"rattle", "crash_speed": 14.0,
		"physics_material_override": _phys(0.4)})
	shape(p, box_shape(size))
	var v := node3d(p, "Visual")
	_paint(v, "Box", box(size), "paper_paint", Color(0.95, 0.9, 0.78))
	_paint(v, "Box", box(Vector3(1.7, 0.02, 1.1)), "paper_paint", Color(0.82, 0.16, 0.12), Vector3(0, 0.305, 0))
	_paint(v, "Box", box(Vector3(0.7, 0.02, 0.5)), "paper_paint", Color(1.0, 0.8, 0.2), Vector3(-0.2, 0.312, 0))
	for z: float in [-0.73, 0.73]:
		_paint(v, "Box", box(Vector3(1.9, 0.42, 0.02)), "paper_paint", Color(0.36, 0.22, 0.14), Vector3(0, 0, z))
	merge_meshes(v)
	_cull_far(p, 45.0)
	pack(p, "res://scenes/props/matchbox.tscn", force)


## A roll of masking tape standing on its edge (axis along Z): push it along
## and it rolls away like a wheel until it wobbles over and lies flat.
static func _tape_roll(force: bool) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = 1.5
	sh.height = 1.0
	var edge := Vector3(PI * 0.5, 0, 0)
	var p := _body("TapeRoll", {"mass": 0.25, "noise_on_impact": 0.6, "impact_sound": &"thud", "impact_speed": 3.5,
		"stuns_threats": false, "physics_material_override": _phys(0.7)})
	shape(p, sh, Vector3.ZERO, edge)
	var v := node3d(p, "Visual")
	_paint(v, "Tape", cyl(1.5, 1.0), "paper_paint", Color(0.93, 0.86, 0.66), Vector3.ZERO, edge)
	_paint(v, "Tape", cyl(1.0, 1.02), "paper_paint", Color(0.6, 0.45, 0.28), Vector3.ZERO, edge)
	_paint(v, "Tape", cyl(0.88, 1.04), "paper_paint", Color(0.13, 0.1, 0.08), Vector3.ZERO, edge)
	merge_meshes(v)
	_cull_far(p, 50.0)
	pack(p, "res://scenes/props/tape_roll.tscn", force)


## A big toy die: a push lands high, so it tumbles over onto the next face
## instead of sliding.
static func _die(force: bool) -> void:
	var s := 1.0
	var p := _body("Die", {"mass": 0.1, "noise_on_impact": 0.6, "impact_sound": &"domino", "impact_speed": 3.0,
		"stuns_threats": false, "tip_height": 0.4, "physics_material_override": _phys(0.7)})
	shape(p, box_shape(Vector3.ONE * s))
	var v := node3d(p, "Visual")
	_paint(v, "Die", _rounded_box(s, 0.14), "plastic_paint", Color(0.97, 0.96, 0.92))
	# Pips: 1 on top, 6 below; 2 and 5, 3 and 4 opposite.
	var faces := {Vector3.UP: [Vector2.ZERO], Vector3.DOWN: [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1),
		Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)], Vector3.RIGHT: [Vector2(-1, -1), Vector2(1, 1)],
		Vector3.LEFT: [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2.ZERO],
		Vector3.BACK: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		Vector3.FORWARD: [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]}
	var pip := sphere(0.09)
	pip.radial_segments = 8
	pip.rings = 4
	for nrm: Vector3 in faces:
		# (The arc from up to straight down is ambiguous: flip it explicitly.)
		var basis := Basis(Vector3.RIGHT, PI) if nrm == Vector3.DOWN else Basis(Quaternion(Vector3.UP, nrm))
		for at: Vector2 in faces[nrm]:
			var pos := nrm * (s * 0.5 - 0.01) + basis * Vector3(at.x * 0.25 * s, 0, at.y * 0.25 * s)
			_paint(v, "Die", pip, "plastic_paint", Color(0.08, 0.08, 0.1), pos, basis.get_euler(), Vector3(1.0, 0.35, 1.0))
	merge_meshes(v)
	_cull_far(p, 40.0)
	pack(p, "res://scenes/props/die.tscn", force)


## A rubber duck (beak to +X). Light and grippy with its weight down low: a
## push rocks it over and it wobbles back upright, squeaking.
static func _rubber_duck(force: bool) -> void:
	var p := _body("RubberDuck", {"mass": 0.25, "noise_on_impact": 1.2, "impact_sound": &"squeak", "impact_speed": 2.5,
		"stuns_threats": false, "tip_height": 0.7, "center_of_mass_mode": RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM,
		"center_of_mass": Vector3(0, -0.45, 0), "physics_material_override": _phys(0.9, 0.3)})
	var body := sphere(1.0)
	var head := sphere(0.55)
	var body_xf := Transform3D(Basis.from_scale(Vector3(1.2, 0.75, 0.9)), Vector3.ZERO)
	var head_xf := Transform3D(Basis.IDENTITY, Vector3(0.55, 0.85, 0))
	shape(p, _hull_of([[body, body_xf], [head, head_xf]]))
	var v := node3d(p, "Visual")
	var yellow := Color(1.0, 0.82, 0.1)
	_paint(v, "Duck", body, "plastic_paint", yellow, Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.75, 0.9))
	_paint(v, "Duck", sphere(0.45), "plastic_paint", yellow, Vector3(-1.0, 0.35, 0), Vector3(0, 0, 0.6), Vector3(1.0, 0.55, 0.8))
	_paint(v, "Duck", head, "plastic_paint", yellow, head_xf.origin)
	_paint(v, "Duck", sphere(0.3), "plastic_paint", Color(1.0, 0.45, 0.08), Vector3(1.05, 0.78, 0), Vector3.ZERO, Vector3(1.2, 0.38, 0.85))
	for z: float in [-0.3, 0.3]:
		_paint(v, "Duck", sphere(0.09), "plastic_paint", Color(0.05, 0.05, 0.06), Vector3(0.92, 1.05, z * 0.93))
	_paint(v, "Duck", sphere(0.42), "plastic_paint", Color(0.98, 0.72, 0.05), Vector3(-0.05, 0.25, 0), Vector3.ZERO, Vector3(1.4, 0.5, 2.25))
	merge_meshes(v)
	_cull_far(p, 55.0)
	pack(p, "res://scenes/props/rubber_duck.tscn", force)


## The wooden ball from a toy bowling set (LevelGeo.skittles): roll it into
## the pins.
static func _bowling_ball(force: bool) -> void:
	var p := _body("BowlingBall", {"mass": 0.45, "noise_on_impact": 0.9, "impact_sound": &"domino", "impact_speed": 3.0,
		"trip_hazard": true, "physics_material_override": _phys(0.5, 0.1)})
	shape(p, sphere_shape(0.9))
	var v := node3d(p, "Visual")
	_paint(v, "Ball", sphere(0.9), "toy_paint", Color(0.85, 0.15, 0.12))
	var band := TorusMesh.new()
	band.inner_radius = 0.84
	band.outer_radius = 0.93
	band.rings = 24
	band.ring_segments = 6
	_paint(v, "Ball", band, "toy_paint", Color(1.0, 0.8, 0.2), Vector3.ZERO, Vector3(0.4, 0, 0.3))
	merge_meshes(v)
	_cull_far(p, 45.0)
	pack(p, "res://scenes/props/bowling_ball.tscn", force)


## A golf ball: rolls a long way across the patio (and bounces); step on it
## and you go flying.
static func _golf_ball(force: bool) -> void:
	var p := _body("GolfBall", {"mass": 0.4, "noise_on_impact": 1.1, "impact_sound": &"clink", "impact_speed": 3.0,
		"trip_hazard": true, "physics_material_override": _phys(0.4, 0.5)})
	shape(p, sphere_shape(0.85))
	var v := node3d(p, "Visual")
	mesh(v, "Ball", sphere(0.85), "golf_ball")
	_cull_far(p, 45.0)
	pack(p, "res://scenes/props/golf_ball.tscn", force)


## A child's sand pail filled to the brim: heavy, so only the strongest
## pusher (the cockroach) can tip it over; then it rolls round on its rim.
static func _sand_bucket(force: bool) -> void:
	var p := _body("SandBucket", {"mass": 2.5, "noise_on_impact": 1.8, "impact_sound": &"thud", "impact_speed": 4.0,
		"tip_height": 1.3, "topple_sound": &"thud", "nudge_strength": 1.0, "physics_material_override": _phys(0.8)})
	shape(p, _rings_hull([Vector2(1.3, -1.3), Vector2(1.7, 1.3)]))
	var v := node3d(p, "Visual")
	var blue := Color(0.15, 0.5, 0.95)
	_paint(v, "Bucket", cyl(1.3, 2.6, 1.7), "plastic_paint", blue)
	var rim := TorusMesh.new()
	rim.inner_radius = 1.6
	rim.outer_radius = 1.82
	rim.rings = 28
	rim.ring_segments = 6
	_paint(v, "Bucket", rim, "plastic_paint", blue, Vector3(0, 1.28, 0))
	# Damp sand heaped above the rim.
	_paint(v, "Bucket", sphere(1.62), "plastic_paint", Color(0.86, 0.72, 0.48), Vector3(0, 1.3, 0), Vector3.ZERO, Vector3(1.0, 0.22, 1.0))
	# The handle, folded down over one side.
	var handle := TorusMesh.new()
	handle.inner_radius = 1.72
	handle.outer_radius = 1.84
	handle.rings = 28
	handle.ring_segments = 6
	_paint(v, "Bucket", handle, "plastic_paint", Color(1.0, 0.78, 0.1), Vector3(0, 0.55, 0), Vector3(0, 0, 0.35))
	merge_meshes(v)
	_cull_far(p, 60.0)
	pack(p, "res://scenes/props/sand_bucket.tscn", force)


## A badminton shuttlecock (cork nose at the origin, skirt along +X). Lying
## on its side it rests on its nose and the rim of its skirt, so a push sends
## it rolling round in a circle. Feather light.
static func _shuttlecock(force: bool) -> void:
	var nose := sphere(0.5)
	var skirt := cyl(0.42, 2.6, 1.3)
	var skirt_xf := Transform3D(Basis.from_euler(Vector3(0, 0, -PI * 0.5)), Vector3(1.5, 0, 0))
	var p := _body("Shuttlecock", {"mass": 0.05, "noise_on_impact": 0.3, "impact_sound": &"clatter", "impact_speed": 5.0,
		"stuns_threats": false, "physics_material_override": _phys(0.7)})
	shape(p, _hull_of([[nose, Transform3D.IDENTITY], [skirt, skirt_xf]]))
	var v := node3d(p, "Visual")
	_paint(v, "Shuttle", nose, "plastic_paint", Color(0.82, 0.66, 0.44))
	_paint(v, "Shuttle", cyl(0.5, 0.18), "plastic_paint", Color(0.2, 0.45, 0.85), Vector3(0.12, 0, 0), Vector3(0, 0, -PI * 0.5))
	_paint(v, "Shuttle", skirt, "plastic_paint", Color(0.97, 0.97, 0.95), skirt_xf.origin, Vector3(0, 0, -PI * 0.5))
	merge_meshes(v)
	_cull_far(p, 45.0)
	pack(p, "res://scenes/props/shuttlecock.tscn", force)


## A forked twig lying in the grass (main stick along X, a side shoot): push
## one end and it swings round; the fork stops it rolling.
static func _twig(force: bool) -> void:
	var p := _body("Twig", {"mass": 0.15, "noise_on_impact": 0.5, "impact_sound": &"snap", "impact_speed": 4.0,
		"stuns_threats": false, "swings": true, "physics_material_override": _phys(0.8)})
	var main := CapsuleShape3D.new()
	main.radius = 0.25
	main.height = 9.0
	shape(p, main, Vector3.ZERO, Vector3(0, 0, PI * 0.5), "Stick")
	# The side shoot is thinner: dropped a little so its tip rests on the
	# ground too and the twig lies steady on three points.
	var fork_a := Vector3(1.2, -0.07, 0)
	var fork_b := Vector3(3.6, -0.07, 1.9)
	var shoot := CapsuleShape3D.new()
	shoot.radius = 0.18
	shoot.height = fork_a.distance_to(fork_b) + 0.36
	shape(p, shoot, (fork_a + fork_b) * 0.5, Vector3(0, -atan2(fork_b.z - fork_a.z, fork_b.x - fork_a.x), PI * 0.5), "Shoot")
	var v := node3d(p, "Visual")
	bone(v, "Bark", Vector3(-4.5, 0, 0), Vector3(0.2, 0, 0), 0.25, 0.22, "bark")
	bone(v, "Bark", Vector3(0.2, 0, 0), Vector3(4.5, 0, -0.15), 0.22, 0.15, "bark")
	bone(v, "Bark", fork_a + Vector3(0, 0.04, 0), fork_b - Vector3(0, 0.08, 0), 0.18, 0.1, "bark")
	merge_meshes(v)
	_cull_far(p, 50.0)
	pack(p, "res://scenes/props/twig.tscn", force)


## Pieces of the new stacks and sets (LevelGeo.crayon_pile / coaster_stack /
## skittles / pebble_cairn): just the bodies, the stack draws them.
static func _more_stack_pieces(force: bool) -> void:
	var crayon_shape := CylinderShape3D.new()
	crayon_shape.radius = 0.44
	crayon_shape.height = 3.6
	var cr := _body("Crayon", {"mass": 0.06, "noise_on_impact": 0.3, "impact_sound": &"clatter", "impact_speed": 5.0,
		"stuns_threats": false, "swings": true, "physics_material_override": _phys(0.5)})
	shape(cr, crayon_shape, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	pack(cr, "res://scenes/props/crayon.tscn", force)

	var coaster_shape := CylinderShape3D.new()
	coaster_shape.radius = 2.0
	coaster_shape.height = 0.35
	var co := _body("Coaster", {"mass": 0.08, "noise_on_impact": 0.8, "impact_sound": &"clatter", "impact_speed": 4.0,
		"stuns_threats": false, "physics_material_override": _phys(0.45)})
	shape(co, coaster_shape)
	pack(co, "res://scenes/props/coaster.tscn", force)

	var sk := _body("Skittle", {"mass": 0.1, "noise_on_impact": 0.7, "impact_sound": &"domino", "impact_speed": 2.5,
		"stuns_threats": false, "tip_height": 1.0, "physics_material_override": _phys(0.5)})
	shape(sk, _hull(skittle_mesh()))
	pack(sk, "res://scenes/props/skittle.tscn", force)

	var pb := _body("Pebble", {"mass": 0.15, "noise_on_impact": 1.0, "impact_sound": &"clatter", "impact_speed": 3.0,
		"stuns_threats": false, "physics_material_override": _phys(0.5)})
	shape(pb, _hull(pebble_mesh()))
	pack(pb, "res://scenes/props/pebble.tscn", force)


## A jumbo wax crayon lying along X (tip at +X), with a paper wrapper (a touch
## darker: the stack paints each crayon its own colour).
static func crayon_mesh() -> ArrayMesh:
	var wax := SmoothMesh.lathe([[-1.8, 0.0, 0.0], [-1.8, 0.4, 0.4], [-1.74, 0.42, 0.42], [1.05, 0.42, 0.42],
		[1.12, 0.4, 0.4], [1.68, 0.14, 0.14], [1.75, 0.0, 0.0]], 12)
	var paper := _painted(cyl(0.44, 2.4), Color(0.72, 0.72, 0.72))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lie := Basis.from_euler(Vector3(0, 0, -PI * 0.5))
	st.append_from(_painted(wax, Color.WHITE), 0, Transform3D(lie, Vector3.ZERO))
	st.append_from(paper, 0, Transform3D(lie, Vector3(-0.35, 0, 0)))
	return st.commit()


## A cork coaster (the stack paints each one its own shade).
static func coaster_mesh() -> CylinderMesh:
	var c := cyl(2.0, 0.35)
	c.radial_segments = 24
	return c


## A toy wooden skittle standing on its flat base (origin at its middle), a
## darker band round the neck.
static func skittle_mesh() -> ArrayMesh:
	var rings: Array = []
	for r: Array in [[-1.5, 0.0], [-1.5, 0.36], [-1.36, 0.45], [-1.0, 0.53], [-0.65, 0.55], [-0.3, 0.5], [0.05, 0.38],
			[0.3, 0.3, 0.7], [0.45, 0.27, 0.7], [0.6, 0.29, 0.7], [0.75, 0.31], [0.95, 0.36], [1.2, 0.33], [1.4, 0.2],
			[1.5, 0.0]]:
		rings.append([r[0], r[1], r[1], 0.0, 0.0, r[2] if r.size() > 2 else 1.0])
	return SmoothMesh.lathe(rings, 14)


## A flat river stone (origin at its middle), its top and bottom flat enough
## to stack.
static func pebble_mesh() -> ArrayMesh:
	return SmoothMesh.lathe([[-0.275, 0.0, 0.0], [-0.275, 1.0, 0.86], [-0.2, 1.28, 1.1], [-0.08, 1.4, 1.2], [0.08, 1.4, 1.2],
		[0.2, 1.28, 1.1], [0.275, 1.0, 0.86], [0.275, 0.0, 0.0]], 16)

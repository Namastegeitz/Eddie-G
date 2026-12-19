class_name LevelGeo
extends RefCounted
## Level-building vocabulary used by the layout scripts: static geometry with
## surface/camo tags, light zones, hiding spots, pickups, lures, props,
## passages, hazards, threats, lighting. Produces an editable .tscn.

var root: Node3D
var nav: NavigationRegion3D
var geo: Node3D
var zones: Node3D
var pickups: Node3D
var props: Node3D
var actors: Node3D
var lights: Node3D
var decor: Node3D
var skins: Node3D
var _names: Dictionary = {}


func _init(level_name: String) -> void:
	root = Node3D.new()
	root.name = level_name
	nav = NavigationRegion3D.new()
	nav.name = "NavRegion"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Phys.WORLD
	nm.agent_radius = 2.0
	nm.agent_height = 8.0
	nm.agent_max_climb = 1.0
	nm.agent_max_slope = 30.0
	nm.cell_size = 0.5
	nm.cell_height = 0.25
	nav.navigation_mesh = nm
	root.add_child(nav)
	geo = _group("Geometry", nav)
	zones = _group("Zones", root)
	pickups = _group("Pickups", root)
	props = _group("Props", root)
	actors = _group("Actors", root)
	lights = _group("Lights", root)
	decor = _group("Decor", root)
	skins = _group("Skins", root)


func _group(n: String, parent: Node) -> Node3D:
	var g := Node3D.new()
	g.name = n
	parent.add_child(g)
	return g


func uniq(n: String) -> String:
	var i: int = _names.get(n, 0) + 1
	_names[n] = i
	return n if i == 1 else "%s%d" % [n, i]


static func mat(n: String) -> Material:
	return load("res://assets/materials/%s.tres" % n)


func _mesh_child(parent: Node, m: Mesh, material: String, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m
	mi.material_override = mat(material)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- Geometry -----------------------------------------------------------------

func box(n: String, center: Vector3, size: Vector3, material: String, surface: StringName = &"default",
		camo: StringName = &"", rot_y: float = 0.0, shadow: bool = true, parent: Node = null) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = uniq(n)
	b.collision_layer = Phys.WORLD
	b.collision_mask = 0
	b.position = center
	b.rotation.y = rot_y
	b.set_meta(&"surface", surface)
	if camo != &"":
		b.set_meta(&"camo", camo)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var bm := BoxMesh.new()
	bm.size = size
	_mesh_child(b, bm, material, shadow)
	(parent if parent else geo).add_child(b)
	return b


## A sloped board from `a` to `b` (points on its top surface).
func ramp(n: String, a: Vector3, b: Vector3, width: float, material: String,
		surface: StringName = &"wood", camo: StringName = &"") -> StaticBody3D:
	var thickness := 0.8
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var basis := Basis.looking_at(dir, Vector3.UP)
	var center := (a + b) * 0.5 - basis.y * thickness * 0.5
	var body := box(n, center, Vector3(width, thickness, length), material, surface, camo)
	body.transform = Transform3D(basis, center)
	return body


func cylinder(n: String, center: Vector3, radius: float, height: float, material: String,
		surface: StringName = &"default", camo: StringName = &"", collide: bool = true) -> Node3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 1
	if not collide:
		var mi := MeshInstance3D.new()
		mi.name = uniq(n)
		mi.mesh = cm
		mi.material_override = mat(material)
		mi.position = center
		decor.add_child(mi)
		return mi
	var b := StaticBody3D.new()
	b.name = uniq(n)
	b.collision_layer = Phys.WORLD
	b.position = center
	b.set_meta(&"surface", surface)
	if camo != &"":
		b.set_meta(&"camo", camo)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	b.add_child(cs)
	_mesh_child(b, cm, material)
	geo.add_child(b)
	return b


func deco(n: String, m: Mesh, material: String, pos: Vector3, rot: Vector3 = Vector3.ZERO,
		scl: Vector3 = Vector3.ONE, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = uniq(n)
	mi.mesh = m
	mi.material_override = mat(material)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decor.add_child(mi)
	return mi


## A hinged door (the fridge): people open it and it swings out as a solid
## obstacle; `light` is the zone that lights up while it's open. The door
## runs from the hinge along -X (local), `size` = (width, height, thickness).
func swing_door(n: String, hinge: Vector3, size: Vector3, material: String, open_angle: float,
		light: LightZone = null, handle_material: String = "metal") -> SwingDoor:
	var d := SwingDoor.new()
	d.name = n
	d.position = hinge
	d.open_angle = open_angle
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = Vector3(-size.x * 0.5, 0, size.z * 0.5)
	d.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Panel"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(material)
	mi.position = cs.position
	# It moves: keep it out of the static mesh batches.
	mi.add_to_group(&"no_batch", true)
	d.add_child(mi)
	var hm := MeshInstance3D.new()
	hm.name = "Handle"
	var hb := BoxMesh.new()
	hb.size = Vector3(1.5, size.y * 0.42, 1.2)
	hm.mesh = hb
	hm.material_override = mat(handle_material)
	hm.position = Vector3(-size.x + 2.5, size.y * 0.1, size.z + 0.6)
	hm.add_to_group(&"no_batch", true)
	d.add_child(hm)
	geo.add_child(d)
	if light:
		d.light_zone_path = d.get_path_to(light)
	return d


## Curtains over a window (people draw and open them; the sunbeam follows).
## `center` is the window's centre, panels hang along Z, `width` wide.
func curtains(center: Vector3, width: float, height: float, sunbeam: LightZone, material: String = "cloth_red") -> Curtains:
	var c := Curtains.new()
	c.name = "Curtains"
	c.position = center
	c.width = width
	var panel := Node3D.new()
	panel.name = "Panel"
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, height, width)
	mi.mesh = bm
	mi.material_override = mat(material)
	mi.add_to_group(&"no_batch", true)
	panel.add_child(mi)
	c.add_child(panel)
	var rod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = width + 6.0
	rod.mesh = cm
	rod.material_override = mat("dark_metal")
	rod.rotation = Vector3(PI * 0.5, 0, 0)
	rod.position = Vector3(0, height * 0.5 + 1.0, 0)
	c.add_child(rod)
	decor.add_child(c)
	if sunbeam:
		c.sunbeam_path = c.get_path_to(sunbeam)
	return c


## A pet water bowl; pets come over for a drink, standing on the `approach`
## side (a unit vector).
func water_bowl(pos: Vector3, approach: Vector3, add_deco: bool = true) -> Marker3D:
	if add_deco:
		cylinder("WaterBowl", pos, 5.0, 3, "metal", &"metal")
		deco("BowlWater", _cyl_mesh(4.2, 0.2), "water", pos + Vector3(0, 1.4, 0), Vector3.ZERO, Vector3.ONE, false)
	var m := Marker3D.new()
	m.name = uniq("BowlSpot")
	m.position = pos
	m.set_meta(&"approach", approach.normalized())
	m.add_to_group(&"water_bowl", true)
	zones.add_child(m)
	return m


func _cyl_mesh(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	return c


func deco_box(n: String, pos: Vector3, size: Vector3, material: String, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return deco(n, bm, material, pos, rot, Vector3.ONE, shadow)


## Floor, four walls and (optionally) a ceiling for a room centred on `c`
## (x/z; the floor is always at y = 0).
func room(size: Vector3, floor_mat: String, floor_surface: StringName, wall_mat: String, ceiling: bool,
		c: Vector3 = Vector3.ZERO) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	c.y = 0.0
	box("Floor", c + Vector3(0, -1, 0), Vector3(size.x + 4, 2, size.z + 4), floor_mat, floor_surface)
	box("WallBack", c + Vector3(0, size.y * 0.5, -hz - 1), Vector3(size.x + 4, size.y, 2), wall_mat, &"default", &"", 0.0, false)
	box("WallFront", c + Vector3(0, size.y * 0.5, hz + 1), Vector3(size.x + 4, size.y, 2), wall_mat, &"default", &"", 0.0, false)
	box("WallLeft", c + Vector3(-hx - 1, size.y * 0.5, 0), Vector3(2, size.y, size.z + 4), wall_mat, &"default", &"", 0.0, false)
	box("WallRight", c + Vector3(hx + 1, size.y * 0.5, 0), Vector3(2, size.y, size.z + 4), wall_mat, &"default", &"", 0.0, false)
	if ceiling:
		box("Ceiling", c + Vector3(0, size.y + 1, 0), Vector3(size.x + 4, 2, size.z + 4), "ceiling", &"default", &"", 0.0, false)


## Collision-only boundary (keeps flyers inside open levels).
func invisible_wall(n: String, center: Vector3, size: Vector3) -> void:
	var b := box(n, center, size, "glass")
	(b.get_node("Mesh") as Node3D).visible = false
	# Bugs climb walls, but not the edge of the world.
	b.set_meta(&"no_climb", true)


# --- Zones --------------------------------------------------------------------

func _area(node: Area3D, n: String, center: Vector3, size: Vector3, parent: Node = null) -> Area3D:
	node.name = uniq(n)
	node.position = center
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	node.add_child(cs)
	(parent if parent else zones).add_child(node)
	return node


## level: 0 shadow, 1 dim, 2 lit, 3 bright. Adds a floor tint so it reads visually.
func light_zone(n: String, center: Vector3, size: Vector3, level: int, priority: int = 1,
		active: Array = [], inactive: Array = [], tint: bool = true, light_energy: float = 0.0) -> LightZone:
	var z := LightZone.new()
	_area(z, n, center, size)
	z.light_level = level
	z.zone_priority = priority
	z.active_events = PackedStringArray(active)
	z.inactive_events = PackedStringArray(inactive)
	var links: Array[NodePath] = []
	if tint:
		var t := MeshInstance3D.new()
		t.name = "Tint"
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x, 0.05, size.z)
		t.mesh = bm
		t.material_override = mat("shadow_tint" if level <= 1 else "light_tint")
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.position = Vector3(0, -size.y * 0.5 + 0.06, 0)
		z.add_child(t)
		links.append(NodePath("Tint"))
	if light_energy > 0.0:
		var l := OmniLight3D.new()
		l.name = "Light"
		l.light_energy = light_energy
		l.omni_range = maxf(size.x, size.z) * 0.9
		l.light_color = Color(1.0, 0.92, 0.75)
		l.position = Vector3(0, size.y * 0.5, 0)
		z.add_child(l)
		links.append(NodePath("Light"))
	z.linked_nodes = links
	return z


func hiding_spot(n: String, center: Vector3, size: Vector3, squeeze: bool = true,
		allowed: Array = ["cockroach"], hint: String = "Hold SQUEEZE to hide") -> HidingSpot:
	var h := HidingSpot.new()
	_area(h, n, center, size)
	h.requires_squeeze = squeeze
	h.allowed_bugs = PackedStringArray(allowed)
	h.hint = hint
	return h


func scent_wiper(n: String, center: Vector3, size: Vector3, active: Array = [], visual: bool = true) -> ScentWiper:
	var w := ScentWiper.new()
	_area(w, n, center, size)
	w.active_events = PackedStringArray(active)
	if visual:
		var mi := MeshInstance3D.new()
		mi.name = "Water"
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x, 0.08, size.z)
		mi.mesh = bm
		mi.material_override = mat("water")
		mi.position = Vector3(0, -size.y * 0.5 + 0.05, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(mi)
	return w


func sticky_trap(n: String, center: Vector3, size: Vector3, flyers: bool = false) -> StickyTrap:
	var s := StickyTrap.new()
	_area(s, n, center, size)
	s.catches_flyers = flyers
	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, 0.1, size.z) if not flyers else size
	mi.mesh = bm
	mi.material_override = mat("chip_bag")
	mi.position = Vector3(0, -size.y * 0.5 + 0.05, 0) if not flyers else Vector3.ZERO
	s.add_child(mi)
	return s


func wind(n: String, center: Vector3, size: Vector3, dir: Vector3, strength: float, active: Array) -> WindZone:
	var w := WindZone.new()
	_area(w, n, center, size)
	w.direction = dir
	w.strength = strength
	w.active_events = PackedStringArray(active)
	for i in 3:
		var g := MeshInstance3D.new()
		g.name = "Gust%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x * 0.9, 0.1, 0.6) if absf(dir.x) > 0.5 else Vector3(0.6, 0.1, size.z * 0.9)
		g.mesh = bm
		g.material_override = mat("gust")
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(0, -size.y * 0.3 + i * size.y * 0.3, (i - 1) * size.z * 0.25)
		w.add_child(g)
	return w


## Warm rising air: lifts a flying fly and refills its stamina.
func thermal(n: String, center: Vector3, size: Vector3, lift: float = 7.0, active: Array = []) -> Thermal:
	var t := Thermal.new()
	_area(t, n, center, size)
	t.lift = lift
	t.active_events = PackedStringArray(active)
	for i in 1:
		var ring := MeshInstance3D.new()
		ring.name = "Shimmer%d" % i
		var tm := TorusMesh.new()
		tm.inner_radius = minf(size.x, size.z) * 0.3
		tm.outer_radius = minf(size.x, size.z) * 0.36
		tm.rings = 12
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = mat("heat")
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = -size.y * 0.5 + i * size.y / 3.0
		t.add_child(ring)
	return t


func drain(n: String, center: Vector3, radius: float, respawn: Vector3, active: Array) -> Drain:
	var d := Drain.new()
	_area(d, n, center, Vector3(radius * 2, 2.0, radius * 2))
	d.active_events = PackedStringArray(active)
	var grate := MeshInstance3D.new()
	grate.name = "Grate"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4
	cm.bottom_radius = 1.4
	cm.height = 0.1
	grate.mesh = cm
	grate.material_override = mat("dark_metal")
	grate.position = Vector3(0, -0.95, 0)
	d.add_child(grate)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var wm := CylinderMesh.new()
	wm.top_radius = radius
	wm.bottom_radius = radius
	wm.height = 0.08
	water.mesh = wm
	water.material_override = mat("water")
	water.position = Vector3(0, -0.9, 0)
	d.add_child(water)
	var sp := Marker3D.new()
	sp.name = "Respawn"
	sp.position = respawn - center
	d.add_child(sp)
	d.respawn_path = NodePath("Respawn")
	return d


func ambient(n: String, pos: Vector3, radius: float, level: float, sound: String, active: Array = [],
		inactive: Array = [], volume: float = -8.0) -> AmbientNoise:
	var a := AmbientNoise.new()
	a.name = uniq(n)
	a.position = pos
	a.radius = radius
	a.level = level
	a.sound_key = StringName(sound)
	a.volume_db = volume
	a.active_events = PackedStringArray(active)
	a.inactive_events = PackedStringArray(inactive)
	zones.add_child(a)
	return a


func rebounder(n: String, pos: Vector3, radius: float) -> Rebounder:
	var r := Rebounder.new()
	r.name = uniq(n)
	r.position = pos
	r.radius = radius
	zones.add_child(r)
	return r


func perch(n: String, base: Vector3, top_offset: Vector3, knock_radius: float = 7.0) -> CatPerch:
	var p := CatPerch.new()
	p.name = uniq(n)
	p.position = base
	p.top_offset = top_offset
	p.knock_radius = knock_radius
	zones.add_child(p)
	return p


# --- Climbing: junk towers and bounce pads ------------------------------------

## A collision-only block (the look comes from decor stacked inside it).
func solid(n: String, center: Vector3, size: Vector3, surface: StringName, cylinder_radius: float = 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = uniq(n)
	b.collision_layer = Phys.WORLD
	b.collision_mask = 0
	b.position = center
	b.set_meta(&"surface", surface)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	if cylinder_radius > 0.0:
		var c := CylinderShape3D.new()
		c.radius = cylinder_radius
		c.height = size.y
		cs.shape = c
	else:
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
	b.add_child(cs)
	geo.add_child(b)
	return b


## A spiral staircase of stacked household junk round a tall middle stack:
## scramble up it step by step (each step a little higher than the last,
## with small gaps to hop) to the summit. Themes: "groceries" (boxes and
## tins), "books", "garden" (flowerpots and bricks). Returns the top centre
## of every step, the summit last.
func junk_tower(n: String, center: Vector3, theme: String, steps: int = 7, rise: float = 4.5,
		radius: float = 7.0, start_angle: float = 0.0, turn: float = deg_to_rad(50.0)) -> Array[Vector3]:
	var tops: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	for i in steps + 1:
		var summit := i == steps
		var h := rise * (i + 1) if not summit else rise * steps + rise * 0.55
		var a := start_angle + turn * i
		var c := center if summit else center + Vector3(cos(a), 0.0, sin(a)) * radius
		var w := 6.0 if summit else 4.5
		var round_step := not summit and theme != "books" and i % 2 == 1
		var surface: StringName = {"groceries": &"paper", "books": &"paper", "garden": &"stone"}.get(theme, &"default")
		solid("%sStep" % n, c + Vector3.UP * h * 0.5, Vector3(w, h, w), surface, w * 0.5 if round_step else 0.0)
		_stack_look(n, c, w, h, theme, round_step, rng)
		tops.append(c + Vector3.UP * h)
	return tops


## The decor for one step: items piled up to height `h` inside a w x w footprint.
func _stack_look(n: String, base: Vector3, w: float, h: float, theme: String, round_step: bool, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	var k := 0
	while y < h - 0.05:
		var piece := minf(h - y, rng.randf_range(0.9, 1.6) if theme == "books" else rng.randf_range(3.2, 4.8))
		if h - y - piece < 0.8:
			piece = h - y
		var look := ""
		match theme:
			"books":
				look = ["cloth_red", "book_green", "cloth_blue", "paper"][rng.randi() % 4]
			"groceries":
				look = (["label_red", "label_blue"][rng.randi() % 2]) if round_step else (["cardboard", "chip_bag", "label_red", "cardboard"][k % 4])
			"garden":
				look = "terracotta" if round_step else ["brick", "patio", "brick"][k % 3]
		var p := base + Vector3.UP * (y + piece * 0.5)
		if round_step:
			var cm := CylinderMesh.new()
			cm.top_radius = w * 0.5 * (0.98 if theme != "garden" else 1.0)
			cm.bottom_radius = w * 0.5 * (0.98 if theme != "garden" else 0.86)
			cm.height = piece - 0.06
			cm.radial_segments = 16
			cm.rings = 1
			deco(n + "Tin", cm, look, p, Vector3(0, rng.randf() * TAU, 0))
			if theme == "groceries":
				# A shiny rim on each tin.
				var rim := CylinderMesh.new()
				rim.top_radius = w * 0.5
				rim.bottom_radius = w * 0.5
				rim.height = 0.2
				rim.radial_segments = 16
				rim.rings = 1
				deco(n + "Rim", rim, "metal", p + Vector3.UP * (piece * 0.5 - 0.1))
		else:
			var shrink := rng.randf_range(0.0, 0.12) if theme == "books" else 0.0
			var sz := Vector3(w * (1.0 - shrink), piece - 0.04, w * (1.0 - rng.randf_range(0.0, 0.1)))
			var yaw := rng.randf_range(-0.08, 0.08) if theme == "books" else 0.0
			deco_box(n + "Piece", p, sz, look, Vector3(0, yaw, 0))
			if theme == "books":
				# Pages: a pale edge on one side.
				deco_box(n + "Pages", p + Vector3(sz.x * 0.5 - 0.06, 0, 0), Vector3(0.14, sz.y * 0.8, sz.z * 0.92), "paper", Vector3(0, yaw, 0))
			elif theme == "groceries" and look == "cardboard":
				deco_box(n + "Tape", p + Vector3.UP * (piece * 0.5 - 0.02), Vector3(w * 1.01, 0.08, 0.8), "chip_bag")
		y += piece
		k += 1


## Something springy that flings bugs up in an arc onto `target` (see
## BouncePad): kinds "sponge", "cushion", "mushroom".
func bounce_pad(n: String, base: Vector3, size: Vector3, kind: String, target: Vector3, apex: float = 6.0) -> BouncePad:
	var b := StaticBody3D.new()
	b.name = uniq(n)
	b.collision_layer = Phys.WORLD
	b.position = base + Vector3.UP * size.y * 0.5
	b.set_meta(&"surface", &"cloth")
	b.set_meta(&"no_climb", true)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var vis := Node3D.new()
	vis.name = "Mesh"
	vis.position = Vector3.DOWN * size.y * 0.5
	b.add_child(vis)
	var parts: Array[MeshInstance3D] = []
	match kind:
		"sponge":
			var body := BoxMesh.new()
			body.size = Vector3(size.x, size.y * 0.72, size.z)
			parts.append(_part(vis, body, "sponge", Vector3.UP * size.y * 0.36))
			var top := BoxMesh.new()
			top.size = Vector3(size.x, size.y * 0.28, size.z)
			parts.append(_part(vis, top, "scourer", Vector3.UP * size.y * 0.86))
		"cushion":
			var pad := BoxMesh.new()
			pad.size = size
			parts.append(_part(vis, pad, "cloth_blue", Vector3.UP * size.y * 0.5))
			var puff := SphereMesh.new()
			puff.radius = minf(size.x, size.z) * 0.5
			puff.height = size.y * 0.7
			parts.append(_part(vis, puff, "cloth_blue", Vector3.UP * size.y * 0.95, Vector3(size.x / minf(size.x, size.z), 1.0, size.z / minf(size.x, size.z))))

		_:
			var stem := CylinderMesh.new()
			stem.top_radius = size.x * 0.16
			stem.bottom_radius = size.x * 0.2
			stem.height = size.y * 0.6
			parts.append(_part(vis, stem, "paper", Vector3.UP * size.y * 0.3))
			var cap := SphereMesh.new()
			cap.radius = size.x * 0.5
			cap.height = size.y * 0.9
			cap.is_hemisphere = true
			parts.append(_part(vis, cap, "mushroom", Vector3.UP * size.y * 0.55))
			for i in 5:
				var a := TAU * i / 5.0
				var dot := SphereMesh.new()
				dot.radius = size.x * 0.07
				dot.height = size.x * 0.05
				parts.append(_part(vis, dot, "plastic_white", Vector3(cos(a) * size.x * 0.27, size.y * 0.55 + size.y * 0.62, sin(a) * size.x * 0.27)))
	ActorBuilder.merge_meshes(vis)
	for m in vis.get_children():
		# It squashes when it fires: keep it out of the static batches.
		m.add_to_group(&"no_batch", true)
	var pad_area := BouncePad.new()
	pad_area.name = "Pad"
	pad_area.target = target
	pad_area.apex_above = apex
	pad_area.label = kind
	var acs := CollisionShape3D.new()
	acs.name = "Shape"
	var ash := BoxShape3D.new()
	ash.size = Vector3(size.x * 0.9, 1.6, size.z * 0.9)
	acs.shape = ash
	acs.position = Vector3.UP * (size.y * 0.5 + 0.6)
	pad_area.add_child(acs)
	b.add_child(pad_area)
	geo.add_child(b)
	return pad_area


func _part(parent: Node3D, m: Mesh, material: String, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Part"
	mi.mesh = m
	mi.material_override = mat(material)
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi, true)
	return mi


# --- Mini map pieces ---------------------------------------------------------

## A solid pipe (or wire, duct, rolled rug) from `a` to `b`.
func pipe(n: String, a: Vector3, b: Vector3, radius: float, material: String, surface: StringName = &"metal") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = uniq(n)
	body.collision_layer = Phys.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", surface)
	var dir := b - a
	var length := dir.length()
	var up := dir / length
	var side := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := side.cross(up).normalized()
	var z := x.cross(up).normalized()
	body.transform = Transform3D(Basis(x, up, z), (a + b) * 0.5)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = length
	cs.shape = sh
	body.add_child(cs)
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 12
	cm.rings = 1
	_mesh_child(body, cm, material)
	geo.add_child(body)
	return body


## A wall bugs can't pass but the camera sees through (the open side of a
## cut-away space like the inside of a wall).
func glass_wall(n: String, center: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.name = uniq(n)
	b.collision_layer = Phys.WEB
	b.collision_mask = 0
	b.position = center
	b.set_meta(&"no_climb", true)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	root.add_child(b)


func mouse_trap(pos: Vector3, yaw: float) -> Node3D:
	var t := (load("res://scenes/hazards/mouse_trap.tscn") as PackedScene).instantiate() as Node3D
	t.name = uniq("MouseTrap")
	t.position = pos
	t.rotation.y = yaw
	zones.add_child(t)
	return t


## A gem shard (counts like a crumb in the mini maps).
func shard(pos: Vector3) -> Node3D:
	var c := (load("res://scenes/world/gem_shard.tscn") as PackedScene).instantiate() as Node3D
	c.name = uniq("GemShard")
	c.position = pos
	pickups.add_child(c)
	return c


# --- Pickups, goal, spawn -------------------------------------------------------

func crumb(pos: Vector3, golden: bool = false) -> Node3D:
	var c := (load("res://scenes/world/%s.tscn" % ("golden_crumb" if golden else "crumb")) as PackedScene).instantiate() as Node3D
	c.name = uniq("GoldenCrumb" if golden else "Crumb")
	c.position = pos
	pickups.add_child(c)
	return c


## Bug food or a crumb gem resting on the surface at `base`.
func item(id: String, base: Vector3) -> Node3D:
	var it := (load("res://scenes/items/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	it.name = uniq(id.to_pascal_case())
	it.position = base
	pickups.add_child(it)
	return it


func goal(pos: Vector3, label: String, rot_y: float = 0.0) -> Node3D:
	var g := (load("res://scenes/world/goal.tscn") as PackedScene).instantiate() as Node3D
	g.name = "Goal"
	g.position = pos
	g.rotation.y = rot_y
	g.set("label", label)
	pickups.add_child(g)
	return g


func spawn(pos: Vector3, yaw: float) -> void:
	var m := Marker3D.new()
	m.name = "PlayerSpawn"
	m.position = pos
	m.rotation.y = yaw
	root.add_child(m)


# --- Interactables --------------------------------------------------------------

func lure(n: String, kind: int, pos: Vector3, size: Vector3, material: String, loud: float = 2.5,
		model_id: String = "") -> LureProp:
	var l := LureProp.new()
	_area(l, n, pos, size + Vector3(2.0, 2.0, 2.0), props)
	l.kind = kind as LureProp.Kind
	l.loudness = loud
	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(material)
	l.add_child(mi)
	if model_id != "":
		skin(n, model_id, pos, size, [mi])
	if kind == LureProp.Kind.PHONE:
		var glow := MeshInstance3D.new()
		glow.name = "Glow"
		var gm := BoxMesh.new()
		gm.size = Vector3(size.x * 0.85, 0.05, size.z * 0.85)
		glow.mesh = gm
		glow.material_override = mat("screen_glow")
		glow.position = Vector3(0, size.y * 0.5 + 0.03, 0)
		l.add_child(glow)
		var light := OmniLight3D.new()
		light.name = "GlowLight"
		light.light_color = Color(0.7, 0.85, 1.0)
		light.omni_range = 10.0
		light.light_energy = 2.0
		glow.add_child(light)
		l.glow_path = NodePath("Glow")
	return l


func prop(kind: String, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> RigidBody3D:
	var p := (load("res://scenes/props/%s.tscn" % kind) as PackedScene).instantiate() as RigidBody3D
	p.name = uniq(kind.capitalize().replace(" ", ""))
	p.position = pos
	p.rotation = rot
	props.add_child(p)
	return p


## A prop placed exactly at rest on a surface: it starts asleep, so it costs
## nothing (and doesn't count toward the level's awake-prop budget, which
## would freeze other props) until a bug, a pet or a person disturbs it.
func resting_prop(kind: String, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> RigidBody3D:
	var p := prop(kind, pos, rot)
	p.sleeping = true
	return p


## A row of toy dominoes standing on a surface: the first at `start` (on the
## surface), the rest along `dir`. Push the first over and the row goes down
## and everyone turns to look (DominoRun). Drawn as one multimesh.
func domino_run(n: String, start: Vector3, dir: Vector3, count: int = 8, spacing: float = 2.3) -> DominoRun:
	var run := DominoRun.new()
	run.name = uniq(n)
	run.position = start
	props.add_child(run)
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var yaw := atan2(d.x, d.z)
	var scene := load("res://scenes/props/domino.tscn") as PackedScene
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 4.0, 0.7)
	mm.mesh = bm
	mm.instance_count = count
	for i in count:
		var xf := Transform3D(Basis(Vector3.UP, yaw), d * spacing * i + Vector3.UP * 2.02)
		var dm := scene.instantiate() as RigidBody3D
		dm.name = "Domino%d" % (i + 1)
		dm.transform = xf
		run.add_child(dm)
		mm.set_instance_transform(i, xf)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pieces"
	mmi.multimesh = mm
	mmi.material_override = mat("plastic_white")
	mmi.visibility_range_end = 90.0
	mmi.visibility_range_end_margin = 12.0
	run.add_child(mmi)
	return run


## A tower of painted wooden toy blocks standing on a surface at `base`, each
## a little off true the way a child stacks them. Knock it (or roll a toy car
## into it) and it topples; once a few blocks are down everyone looks.
func block_tower(n: String, base: Vector3, count: int = 7, yaw: float = 0.0) -> PropStack:
	var s := 1.8
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	var spots: Array[Transform3D] = []
	for i in count:
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.18, 0.18)),
			Vector3(rng.randf_range(-0.12, 0.12), s * 0.5 + i * s, rng.randf_range(-0.12, 0.12))))
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * s
	var colors := PackedColorArray([Color(0.88, 0.2, 0.16), Color(0.2, 0.45, 0.88), Color(1.0, 0.78, 0.15),
		Color(0.25, 0.7, 0.3), Color(0.96, 0.92, 0.82), Color(1.0, 0.5, 0.12), Color(0.6, 0.3, 0.75)])
	return _prop_stack(n, "toy_block", base, yaw, spots, [[cube, "toy_paint", true, "Blocks"]], colors, &"clatter", 3)


## A supermarket-style pyramid of soup cans standing upright on a surface at
## `base` (rows of 3, 2, 1 along local X). Pull one out of the bottom row and
## the lot comes down; off a counter they crash to the floor.
func can_pyramid(n: String, base: Vector3, rows: int = 3, yaw: float = 0.0) -> PropStack:
	var h := 4.0
	var gap := 3.04
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	var spots: Array[Transform3D] = []
	for row in rows:
		var count := rows - row
		for i in count:
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU),
				Vector3((i - (count - 1) * 0.5) * gap, h * 0.5 + row * h, 0)))
	# Paper label (painted per can), a white band, steel rims top and bottom.
	var label := CylinderMesh.new()
	label.top_radius = 1.5
	label.bottom_radius = 1.5
	label.height = 3.3
	label.radial_segments = 18
	var band := CylinderMesh.new()
	band.top_radius = 1.505
	band.bottom_radius = 1.505
	band.height = 0.9
	band.radial_segments = 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [-1.825, 1.825]:
		var rim := CylinderMesh.new()
		rim.bottom_radius = 1.42 if y < 0.0 else 1.5
		rim.top_radius = 1.5 if y < 0.0 else 1.42
		rim.height = 0.35
		rim.radial_segments = 18
		st.append_from(rim, 0, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)))
	var tins := st.commit()
	var colors := PackedColorArray([Color(0.8, 0.16, 0.12), Color(0.95, 0.82, 0.45), Color(0.25, 0.55, 0.3),
		Color(0.85, 0.45, 0.15), Color(0.2, 0.4, 0.75), Color(0.8, 0.16, 0.12)])
	return _prop_stack(n, "soup_can", base, yaw, spots,
		[[label, "can_label", true, "Labels"], [band, "paper", false, "Bands"], [tins, "metal", false, "Tins"]],
		colors, &"clang", 3)


## A handful of jumbo crayons dropped on the floor at `base`, lying every
## which way. They roll apart when pushed (a push on one end swings it
## round); far too quiet for anyone to look. One multimesh draws them all.
func crayon_pile(n: String, base: Vector3, yaw: float = 0.0) -> PropStack:
	var r := 0.44
	var spots: Array[Transform3D] = []
	for c: Array in [[0.3, -2.9, 0.12], [-0.5, -1.45, -0.06], [0.6, 0.0, 0.1], [-0.2, 1.45, -0.12], [0.4, 2.9, 0.05]]:
		spots.append(Transform3D(Basis(Vector3.UP, float(c[2])), Vector3(float(c[0]), r, float(c[1]))))
	var colors := PackedColorArray([Color(0.9, 0.15, 0.12), Color(0.15, 0.4, 0.9), Color(1.0, 0.82, 0.1),
		Color(0.2, 0.7, 0.25), Color(0.6, 0.25, 0.75)])
	var stack := _prop_stack(n, "crayon", base, yaw, spots, [[ActorBuilder.crayon_mesh(), "crayon_wax", true, "Crayons"]],
		colors, &"clatter", spots.size() + 1, 45.0)
	return stack


## A stack of cork coasters on a table at `base`. Push it and they slide
## apart; once three have gone over the edge (and clattered down) everyone
## looks.
func coaster_stack(n: String, base: Vector3, count: int = 6, yaw: float = 0.0) -> PropStack:
	var h := 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	# The physics lets light stacked discs sink into each other a hair (about
	# 0.024 a layer): placed like that already, the stack doesn't settle
	# (drop) the moment something wakes it.
	var sink := 0.024
	var spots: Array[Transform3D] = []
	for i in count:
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU),
			Vector3(rng.randf_range(-0.15, 0.15), h * 0.5 + i * h - sink * (i + 1), rng.randf_range(-0.15, 0.15))))
	var colors := PackedColorArray([Color(1.0, 1.0, 1.0), Color(0.82, 0.78, 0.74), Color(0.95, 0.9, 0.85)])
	var stack := _prop_stack(n, "coaster", base, yaw, spots, [[ActorBuilder.coaster_mesh(), "cork", true, "Coasters"]],
		colors, &"clatter", 3, 50.0)
	# Only the ones that leave the table count (sliding about on it is quiet).
	stack.displaced = 8.0
	stack.commotion_time = 2.5
	return stack


## A toy bowling set standing on the floor: six wooden skittles in a
## triangle, the point towards -X (local), and their wooden ball `lane` units
## in front of it. Roll the ball into them: three down and everyone looks.
func skittles(n: String, base: Vector3, yaw: float = 0.0, lane: float = 7.0) -> PropStack:
	var spots: Array[Transform3D] = []
	for row in 3:
		for i in row + 1:
			spots.append(Transform3D(Basis.IDENTITY, Vector3(row * 1.35, 1.5, (i - row * 0.5) * 1.5)))
	var colors := PackedColorArray([Color(0.95, 0.2, 0.15), Color(0.2, 0.5, 0.95), Color(1.0, 0.8, 0.15),
		Color(0.25, 0.75, 0.3), Color(1.0, 0.5, 0.12), Color(0.65, 0.3, 0.8)])
	var stack := _prop_stack(n, "skittle", base, yaw, spots, [[ActorBuilder.skittle_mesh(), "toy_paint", true, "Pins"]],
		colors, &"clatter", 3, 50.0)
	stack.commotion_time = 2.5
	resting_prop("bowling_ball", base + Basis(Vector3.UP, yaw) * Vector3(-lane, 0.9, 0))
	return stack


## A little cairn of flat stones stacked by a child at `base`, leaning a
## little toward +X (turned by `yaw`): it stands, just. Knock the bottom
## stones from the -X side and the top ones lean out past the edge and
## clatter down (everyone looks).
func pebble_cairn(n: String, base: Vector3, yaw: float = 0.0) -> PropStack:
	var h := 0.55
	var lean := [0.0, 0.25, 0.5, 0.7, 0.85]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	var spots: Array[Transform3D] = []
	for i in lean.size():
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU),
			Vector3(float(lean[i]), h * 0.5 + i * h, rng.randf_range(-0.08, 0.08))))
	var colors := PackedColorArray([Color(0.62, 0.6, 0.57), Color(0.5, 0.46, 0.42), Color(0.7, 0.66, 0.58),
		Color(0.45, 0.47, 0.5)])
	var stack := _prop_stack(n, "pebble", base, yaw, spots, [[ActorBuilder.pebble_mesh(), "pebble", true, "Stones"]],
		colors, &"clatter", 2, 70.0)
	stack.commotion_time = 2.5
	return stack


## A stack of loose pieces of one prop kind (see PropStack): `spots` are the
## pieces' transforms in the stack's space, `layers` the meshes that draw them
## all at once ([mesh, material, painted per piece, node name]). The pieces
## start asleep, so a stack costs nothing until something disturbs it. Past
## `draw_dist` from the camera the stack isn't drawn.
func _prop_stack(n: String, kind: String, base: Vector3, yaw: float, spots: Array[Transform3D], layers: Array,
		colors: PackedColorArray, sound: StringName, needed: int, draw_dist: float = 90.0) -> PropStack:
	var stack := PropStack.new()
	stack.name = uniq(n)
	stack.position = base
	stack.rotation.y = yaw
	stack.colors = colors
	stack.collapse_sound = sound
	stack.needed = needed
	props.add_child(stack)
	var scene := load("res://scenes/props/%s.tscn" % kind) as PackedScene
	for i in spots.size():
		var piece := scene.instantiate() as RigidBody3D
		piece.name = "%s%d" % [kind.capitalize().replace(" ", ""), i + 1]
		piece.transform = spots[i]
		piece.sleeping = true
		stack.add_child(piece)
	for layer: Array in layers:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bool(layer[2])
		mm.mesh = layer[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(layer[3])
		mmi.multimesh = mm
		mmi.material_override = mat(String(layer[1]))
		mmi.visibility_range_end = draw_dist
		mmi.visibility_range_end_margin = 12.0 * draw_dist / 90.0
		stack.add_child(mmi)
	return stack


func passage(n: String, entry: Vector3, exit: Vector3, allowed: Array, label: String,
		exit_up: Vector3 = Vector3.UP, size: Vector3 = Vector3(4, 4, 4)) -> Passage:
	var p := Passage.new()
	_area(p, n, entry, size, props)
	p.allowed_bugs = PackedStringArray(allowed)
	p.label = label
	var m := Marker3D.new()
	m.name = "Exit"
	var up := exit_up.normalized()
	var fwd := Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT
	var x := fwd.cross(up).normalized()
	m.transform = Transform3D(Basis(x, up, x.cross(up)), exit - entry)
	p.add_child(m)
	p.exit_path = NodePath("Exit")
	var mark := MeshInstance3D.new()
	mark.name = "Marker"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.3
	mark.mesh = tm
	mark.material_override = mat("hole")
	mark.scale = Vector3(1, 0.3, 1)
	p.add_child(mark)
	return p


# --- Threats & directors --------------------------------------------------------

func human(scene: String, route: Array, active: Array, opts: Dictionary = {}) -> Node3D:
	var h := (load(scene) as PackedScene).instantiate() as Node3D
	h.name = uniq(String(opts.get("name", "Human")))
	var pts := PackedVector3Array()
	for p: Vector3 in route:
		pts.append(p)
	h.set("route", pts)
	h.set("active_events", PackedStringArray(active))
	for k: String in opts.keys():
		if k != "name":
			h.set(k, opts[k])
	h.position = route[0] if not route.is_empty() else Vector3.ZERO
	actors.add_child(h)
	return h


func pet(scene: String, pos: Vector3, waypoints: Array, nap: Array, active: Array = []) -> Node3D:
	var p := (load(scene) as PackedScene).instantiate() as Node3D
	p.name = uniq(p.name)
	p.position = pos
	var pts := PackedVector3Array()
	for w: Vector3 in waypoints:
		pts.append(w)
	p.set("waypoints", pts)
	p.set("nap_events", PackedStringArray(nap))
	p.set("active_events", PackedStringArray(active))
	actors.add_child(p)
	return p


func vacuum(pos: Vector3, bmin: Vector3, bmax: Vector3, active: Array) -> Node3D:
	var v := (load("res://scenes/threats/robot_vacuum.tscn") as PackedScene).instantiate() as Node3D
	v.name = "RobotVacuum"
	v.position = pos
	v.set("bounds_min", bmin)
	v.set("bounds_max", bmax)
	v.set("active_events", PackedStringArray(active))
	actors.add_child(v)
	return v


func fog(pos: Vector3, yaw: float, travel: float, duration: float, width: float) -> Node3D:
	var f := (load("res://scenes/hazards/fog_front.tscn") as PackedScene).instantiate() as Node3D
	f.name = "FogFront"
	f.position = pos
	f.rotation.y = yaw
	f.set("travel", travel)
	f.set("duration", duration)
	f.set("width", width)
	actors.add_child(f)
	return f


func boss(kind: int, boss_name: String, subtitle: String, targets: Dictionary) -> BossDirector:
	var b := BossDirector.new()
	b.name = "BossDirector"
	b.kind = kind as BossDirector.Kind
	b.boss_name = boss_name
	b.subtitle = subtitle
	root.add_child(b)
	for k: String in targets.keys():
		b.set(k, NodePath("../" + String(root.get_path_to(targets[k] as Node))))
	return b


func escalation() -> void:
	var e := EscalationDirector.new()
	e.name = "EscalationDirector"
	root.add_child(e)


# --- Lighting -------------------------------------------------------------------

func environment(bg: Color, ambient_color: Color, energy: float = 0.8) -> void:
	var we := WorldEnvironment.new()
	we.name = "Environment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient_color
	e.ambient_light_energy = energy
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	lights.add_child(we)


func sun(rot_deg: Vector3, energy: float, color: Color = Color(1.0, 0.94, 0.82)) -> void:
	var s := DirectionalLight3D.new()
	s.name = "Sun"
	s.rotation_degrees = rot_deg
	s.light_energy = energy
	s.light_color = color
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 180.0
	lights.add_child(s)


# --- Cover & model slots --------------------------------------------------------

func _cover_marker(n: String, center: Vector3, kind: String, label: String) -> Marker3D:
	var m := Marker3D.new()
	m.name = uniq(n + "Cover")
	m.position = center
	m.set_meta(&"kind", kind)
	m.set_meta(&"label", label)
	m.add_to_group(Phys.GROUP_COVER, true)
	zones.add_child(m)
	return m


## A hollow shelter any bug can crawl into (a paper cup on its side, a shoe, a
## bag, a pillow tent): a roof and two side walls, open at both ends, with a
## hiding spot and shade inside. `base` is the centre of its footprint on the
## floor; `size` is its outer size; `along_x` says which way it is open.
func shelter(n: String, base: Vector3, size: Vector3, material: String, along_x: bool,
		label: String, model_id: String = "", surface: StringName = &"paper",
		camo: StringName = &"") -> Array[StaticBody3D]:
	var t := 0.45
	var h := size.y
	var parts: Array[StaticBody3D] = []
	parts.append(box(n + "Roof", base + Vector3(0, h - t * 0.5, 0), Vector3(size.x, t, size.z), material, surface, camo))
	var wall_h := h - t
	if along_x:
		for side in [-1.0, 1.0]:
			parts.append(box(n + "Side", base + Vector3(0, wall_h * 0.5, side * (size.z - t) * 0.5),
				Vector3(size.x, wall_h, t), material, surface, camo))
	else:
		for side in [-1.0, 1.0]:
			parts.append(box(n + "Side", base + Vector3(side * (size.x - t) * 0.5, wall_h * 0.5, 0),
				Vector3(t, wall_h, size.z), material, surface, camo))
	var inner := Vector3(size.x - 0.4, wall_h - 0.2, size.z - 2.0 * t - 0.2) if along_x \
		else Vector3(size.x - 2.0 * t - 0.2, wall_h - 0.2, size.z - 0.4)
	var mid := base + Vector3(0, wall_h * 0.5, 0)
	hiding_spot(n + "Inside", mid, inner, false, [], "Hidden in the " + label)
	light_zone(n + "Shade", mid, inner + Vector3(0.2, 0.2, 0.2), 0, 3)
	_cover_marker(n, mid, "shelter", label)
	if model_id != "":
		skin(n, model_id, base + Vector3(0, h * 0.5, 0), size, parts)
	return parts


## A solid object that blocks sight lines (a stack of mail, a rock, toy blocks).
func cover_block(n: String, base: Vector3, size: Vector3, material: String, label: String,
		model_id: String = "", surface: StringName = &"default", camo: StringName = &"") -> StaticBody3D:
	var b := box(n, base + Vector3(0, size.y * 0.5, 0), size, material, surface, camo)
	_cover_marker(n, base + Vector3(0, size.y * 0.5, 0), "block", label)
	if model_id != "":
		skin(n, model_id, base + Vector3(0, size.y * 0.5, 0), size, [b])
	return b


## Tall grass or leafy shade: dims the light (no collision).
func tall_grass(n: String, base: Vector3, size: Vector3) -> void:
	light_zone(n + "Shade", base + Vector3(0, size.y * 0.5, 0), size, 1, 2, [], [], false)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.35, size.y, 0.35)
	var count := int(clampf(size.x * size.z / 6.0, 6.0, 40.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	for i in count:
		var p := base + Vector3(rng.randf_range(-size.x, size.x) * 0.5, size.y * 0.5, rng.randf_range(-size.z, size.z) * 0.5)
		deco(n + "Blade", blade, "leaf_green", p, Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)))
	_cover_marker(n, base + Vector3(0, size.y * 0.5, 0), "grass", "tall grass")


## A model slot for a piece of furniture built from several parts: every
## geometry/decor node whose name starts with one of `prefixes` and that sits
## inside the box is replaced by the model.
func skin_region(n: String, model_id: String, center: Vector3, size: Vector3, prefixes: Array,
		yaw_deg: float = 180.0) -> SkinAnchor:
	var region := AABB(center - size * 0.5, size).grow(1.0)
	var found: Array = []
	for parent in [geo, decor]:
		for c in (parent as Node).get_children():
			var c3 := c as Node3D
			if c3 == null or not region.has_point(c3.position):
				continue
			for pre: String in prefixes:
				if String(c3.name).begins_with(pre):
					found.append(c3)
					break
	assert(not found.is_empty(), "skin_region %s matched nothing" % n)
	return skin(n, model_id, center, size, found, yaw_deg)


## A slot for a generated model fitted to `size` around `center`, replacing
## the meshes of `bodies` (StaticBody3D with a "Mesh" child, or meshes).
func skin(n: String, model_id: String, center: Vector3, size: Vector3, bodies: Array, yaw_deg: float = 180.0) -> SkinAnchor:
	var a := SkinAnchor.new()
	a.name = uniq(n + "Skin")
	a.model_id = model_id
	a.fit_size = size
	a.yaw_offset_deg = yaw_deg
	a.position = center
	skins.add_child(a)
	var paths: Array[NodePath] = []
	for b in bodies:
		var node := b as Node
		var mesh := node.get_node_or_null("Mesh") if not node is MeshInstance3D else node
		if mesh:
			paths.append(a.get_path_to(mesh))
	a.hide_paths = paths
	return a


# --- Finish ---------------------------------------------------------------------

func finalize(script_path: String, level_id: StringName, path: String, tree: SceneTree) -> void:
	# Bake the pets' navmesh from the static colliders (walkable floor only).
	root.remove_child(nav)
	tree.root.add_child(nav)
	nav.bake_navigation_mesh(false)
	var polys := nav.navigation_mesh.get_polygon_count()
	print("  navmesh %s: %d polygons" % [level_id, polys])
	tree.root.remove_child(nav)
	root.add_child(nav)
	root.move_child(nav, 0)
	root.set_script(load(script_path))
	root.set("level_id", level_id)
	ActorBuilder.own_all(root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("pack failed %s" % path)
	err = ResourceSaver.save(ps, path)
	if err != OK:
		push_error("save failed %s" % path)
	root.free()
	LevelGeo.strip_instance_scripts(path)


## Instanced actors re-state their (identical) script in the level file. In
## exported binary scenes that line can be applied after the level's own
## overrides and reset them (routes, schedules), so remove it.
static func strip_instance_scripts(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var lines := f.get_as_text().split("\n")
	f.close()
	var out: PackedStringArray = []
	var in_instance := false
	var removed := 0
	for line in lines:
		if line.begins_with("["):
			in_instance = line.begins_with("[node ") and line.contains(" instance=")
		elif in_instance and line.begins_with("script = ExtResource("):
			removed += 1
			continue
		out.append(line)
	var w := FileAccess.open(path, FileAccess.WRITE)
	w.store_string("\n".join(out))
	w.close()
	print("  %s: removed %d redundant instance script lines" % [path.get_file(), removed])

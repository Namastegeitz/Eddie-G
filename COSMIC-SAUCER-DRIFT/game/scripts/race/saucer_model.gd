class_name SaucerModel
extends Node3D
## A craft built from code in HD: smooth turned hulls with panel seams,
## rivets and running lights (hull shader), chrome trim, nav lights, engine
## nozzles with live flames, a glass cockpit with the animated alien pilot,
## underglow, a soft shadow, drift sparks, engine trail and the Ion Shield.
## Static parts are baked into one mesh per material. Forward is -Z.

var pivot: Node3D          # tilts/spins for drift, tricks, hits
var thruster: Node3D       # first engine flame (kept for older callers)
var thrusters: Array[Node3D] = []
var underglow: MeshInstance3D
var shadow: MeshInstance3D
var shield: MeshInstance3D
var trail: CPUParticles3D
var sparks: Array[CPUParticles3D] = []
var spin_ring: Node3D = null
var spin_ring2: Node3D = null
var wobble: Array[Node3D] = []       # parts that sway (tendrils, dragon body)
var flaps: Array[Node3D] = []        # wings that flap
var pilot_model: PilotModel
var trail_color := Color(0.3, 0.9, 1.0)
var breath: Node3D = null            # Quasar Dragon fire while boosting
var rim_r := 1.9                     # hull radius (for strap-on parts)
var wings: Node3D = null             # energy wings (glide), unfold from the hull sides
var _wing_mats: Array[StandardMaterial3D] = []
var _wing_edges: Array[Node3D] = []
var _hd_wings: Array[MeshInstance3D] = []   # realistic sailplane wings (Meshy + Blender), when present
var _strobes: Array[Node3D] = []
var _glide_k := 0.0
var top_y := 0.4                     # height of the hull top
var eye := Vector3(0, 1.0, 0)        # pilot's eye in pivot space (cockpit camera)
var hd_hull: MeshInstance3D = null   # HD craft: the baked Meshy hull
var canopy: MeshInstance3D = null    # the cockpit glass (the walk-in arcade opens it to climb out)
## Upgrades and add-ons shown as parts (look "tech"; see TechParts), or null.
var tech_parts: TechParts = null
## 3D cockpit interior seen in first person (a Meshy console in front of the
## pilot's eyes). Its layers stay 0 (drawn by no camera) until a race gives
## it the viewing player's cockpit layer with set_cockpit_layer().
var cockpit: Node3D = null
var _cockpit_meshes: Array[GeometryInstance3D] = []
var _cockpit_light: OmniLight3D = null
var _ck_inner: Node3D = null
var _chassis := {}
## The 3D dashboard (CockpitDash) in the interior, once a race attaches one.
## (Loaded on first use, so the menus don't carry the cockpit code.)
var dash: Node3D = null
const _DASH_SCRIPT := "res://scripts/race/cockpit_dash.gd"
const _REAL_SCRIPT := "res://scripts/race/real_deck.gd"
var _ck_mask := 0
var _saucer_id := ""
## The interior is built life-size and then shrunk round the eye: the view
## from the eye is the same, but walls and other craft close by can't poke
## through it.
const COCKPIT_SHRINK := 0.45
## Realistic glide wing: one sailplane wing made with Meshy and cut out in
## Blender (tools/blender/prep_wing.py); span 1, root at the origin, leading
## edge forward. Mirrored for the left side.
const WING_SCENE := "res://assets/parts/wing/glide_wing.glb"
const WING_SPAN := 3.0
static var _wing_mesh: Mesh = null
static var _wing_mesh_tried := false

# Set by the racer every frame.
var mood := 0
var steer := 0.0
var grounded := true
var flash := 0.0

var _spark_mats: Array[StandardMaterial3D] = []
var _spark_glow: Array[MeshInstance3D] = []
var _hulls: Array[ShaderMaterial] = []
var _flame_mats: Array[ShaderMaterial] = []
var _merge: MeshKit.Merger
var _seg := 40
var _qs: Dictionary
var _shadows := false
var _t := 0.0
var _boost_k := 0.0
var _last_boost := -1.0
var _flame_r := PackedFloat32Array()
var _flame_len := PackedFloat32Array()
var _pilot_lod := 30.0
var _fx_dist := 60.0
var _last_flash := 0.0
var _react := ""
var _react_t := 0.0
var _react_len := 1.0

## How each power-up hit looks on the craft: colour and how long.
const REACT := {
	"rocket": [Color(1.0, 0.55, 0.2), 0.9], "mine": [Color(1.0, 0.8, 0.25), 0.9],
	"comet": [Color(0.6, 0.9, 1.0), 0.85], "laser": [Color(0.35, 1.0, 0.95), 0.6],
	"emp": [Color(1.0, 0.95, 0.4), 1.2], "tractor": [Color(0.45, 1.0, 0.5), 1.4],
	"block": [Color(0.4, 0.85, 1.0), 0.45], "hazard": [Color(1.0, 1.0, 1.0), 0.6],
	"overcharge": [Color(1.0, 0.65, 0.2), 0.9], "leech": [Color(0.72, 0.3, 1.0), 0.6],
	"chain": [Color(0.6, 0.9, 1.0), 0.6], "plasma": [Color(1.0, 0.3, 0.75), 0.55], "repulsor": [Color(1.0, 0.45, 0.2), 0.45],
	"flare": [Color(1.0, 0.95, 0.6), 0.3],
}
static var _mats := {}

const SPARK_COLORS := [Color(0.3, 0.7, 1.0), Color(1.0, 0.55, 0.15), Color(0.85, 0.35, 1.0)]


static func soft_dot() -> ImageTexture:
	return Gfx.soft_dot()


static func _std(c: Color, metallic := 0.6, rough := 0.3, emission := 0.0, coat := 0.0) -> StandardMaterial3D:
	var key := "%s|%f|%f|%f|%f" % [c, metallic, rough, emission, coat]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	if coat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = coat
		m.clearcoat_roughness = 0.1
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func _glow(c: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow|%s|%f" % [c, energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	m.disable_receive_shadows = true
	_mats[key] = m
	return m


static func _xf(pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl), pos)


func _add(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, into: MeshKit.Merger = null) -> void:
	(into if into else _merge).add(mesh, mat, _xf(pos, rot, scl))


func _bake(parent: Node3D, m: MeshKit.Merger, cast := true) -> MeshInstance3D:
	if m.empty():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (cast and _shadows) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _lathe(pts: Array, creases: Array = [], seg := -1) -> ArrayMesh:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(v)
	return MeshKit.lathe(p, _seg if seg < 0 else seg, PackedInt32Array(creases))


## Fraction along a profile at point i (for the hull two-tone split).
static func _v_at(pts: Array, i: int) -> float:
	var total := 0.0
	var upto := 0.0
	for k in pts.size() - 1:
		var d: float = (pts[k + 1] - pts[k]).length()
		if k < i:
			upto += d
		total += d
	return upto / maxf(total, 0.0001)


## Torus as a lathe profile (proper UVs for seams/lights).
static func _torus_pts(big_r: float, small_r: float, n := 10) -> Array:
	var out := []
	for k in n + 1:
		var a := deg_to_rad(90.0 - 360.0 * float(k) / float(n))
		out.append(Vector2(big_r + small_r * cos(a), small_r * sin(a)))
	return out


func _hull_mat(paint: Color, under: Color, opts := {}) -> ShaderMaterial:
	var o := {"metal": 0.55 if _qs.reflect else 0.2, "rough": 0.24}
	o.merge(opts, true)
	var m := Gfx.hull(paint, under, trail_color, o)
	_hulls.append(m)
	return m


## look: {saucer, pilot, paint, decal, dome, trail} (ids); paint "stock" = chassis colour.
func build(look: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	_saucer_id = String(look.get("saucer", ""))
	dash = null
	sparks.clear()
	_spark_mats.clear()
	_spark_glow.clear()
	wobble.clear()
	flaps.clear()
	thrusters.clear()
	_flame_r.clear()
	_flame_len.clear()
	_hulls.clear()
	_flame_mats.clear()
	spin_ring = null
	spin_ring2 = null
	breath = null
	hd_hull = null
	tech_parts = null
	_qs = Gfx.q()
	_seg = int(_qs.seg)
	_shadows = int(_qs.shadows) > 0
	_merge = MeshKit.Merger.new()
	var chassis := Catalog.saucer(look.get("saucer", "classic"))
	var pilot := Catalog.pilot(look.get("pilot", "zib"))
	var paint_def := Catalog.find(Catalog.PAINTS, look.get("paint", "stock"))
	var paint: Color = chassis.paint if paint_def.id == "stock" else paint_def.color
	var dome_c: Color = Catalog.find(Catalog.DOMES, look.get("dome", "clear")).color
	trail_color = Catalog.find(Catalog.TRAILS, look.get("trail", "cyan")).color
	var decal: String = look.get("decal", "none")
	var gold_paint: bool = paint_def.id == "gold"
	pivot = Node3D.new()
	pivot.name = "Pivot"
	add_child(pivot)
	var under := paint.darkened(0.5).lerp(Color(0.12, 0.12, 0.16), 0.35)
	var hull_opts := {"metal": 0.9 if gold_paint else (0.55 if _qs.reflect else 0.2)}
	var chrome := _std(Color(0.78, 0.8, 0.86), 0.9 if _qs.reflect else 0.4, 0.16, 0.0, 1.0)
	var dark := _std(Color(0.09, 0.09, 0.12), 0.7, 0.45)
	var glow := _glow(trail_color, 2.2)
	var shape: String = chassis.shape
	var d := {"dome_r": 0.85, "dome_y": 0.22, "dome_z": 0.0, "rim_r": 1.9, "nav": true, "pilot_k": 1.0}
	match shape:
		"classic":
			_classic(paint, under, hull_opts, chrome, dark, glow, d)
		"bubble":
			_bubble(paint, under, hull_opts, chrome, dark, glow, d)
		"rocket":
			_rocket(paint, under, hull_opts, chrome, dark, glow, d)
		"ring":
			_ring(paint, under, hull_opts, chrome, dark, glow, d)
		"manta":
			_manta(paint, under, hull_opts, chrome, dark, glow, d)
		"mothership":
			_mothership(paint, under, hull_opts, chrome, dark, glow, d)
		"orb":
			_orb(paint, under, hull_opts, chrome, dark, glow, d)
		"crystal":
			_crystal(paint, under, chrome, glow, d)
		"bioship":
			_bioship(paint, under, dark, glow, d)
		"arrow":
			_arrow(paint, under, hull_opts, chrome, dark, glow, d)
		"sail":
			_sail(paint, under, hull_opts, chrome, dark, glow, d)
		"phantom":
			_phantom(paint, chrome, glow, d)
		"dragon":
			_dragon(paint, under, chrome, dark, glow, d)
		"dyson":
			_dyson(paint, under, hull_opts, chrome, dark, glow, d)
		"model":
			_hd(chassis, String(paint_def.id), paint, under, hull_opts, chrome, dark, glow, d)
		_:
			_classic(paint, under, hull_opts, chrome, dark, glow, d)
	rim_r = d.rim_r
	top_y = d.dome_y
	var dome_r: float = d.dome_r
	var dome_y: float = d.dome_y
	var dome_at := Vector3(0, dome_y, d.dome_z)
	if d.nav:
		_add(MeshKit.blob(Vector3.ONE * 0.07, 1.0, 1.0, 8, 6), _glow(Color(1.0, 0.15, 0.1), 2.5), Vector3(-rim_r - 0.04, 0.0, 0.0))
		_add(MeshKit.blob(Vector3.ONE * 0.07, 1.0, 1.0, 8, 6), _glow(Color(0.2, 1.0, 0.3), 2.5), Vector3(rim_r + 0.04, 0.0, 0.0))
	if shape != "model":
		_decal(decal, paint, rim_r, shape)
	# Cockpit: chrome base ring, pilot, glass (an HD craft has its own frame).
	if shape != "model":
		_add(MeshKit.lathe(PackedVector2Array(_torus_pts(dome_r * 1.02, 0.06 + dome_r * 0.04, 8)), _seg), chrome, dome_at)
	var h := dome_r * 0.4 * float(d.pilot_k)
	pilot_model = PilotModel.new()
	pilot_model.position = dome_at + Vector3(0, dome_r * (0.12 if shape == "model" else 0.55), 0)
	pivot.add_child(pilot_model)
	_pilot_lod = float(_qs.lod) * 0.45
	_fx_dist = float(_qs.get("fx_dist", 60.0))
	pilot_model.build(pilot, h, bool(_qs.face), _pilot_lod)
	eye = pilot_model.position + Vector3(0, h * 0.2, -h * 0.75)
	# The interior is built only when a camera takes it (set_cockpit_layer),
	# so AI craft and menu models never carry one.
	_chassis = chassis
	cockpit = null
	_cockpit_meshes.clear()
	_cockpit_light = null
	var glass := MeshInstance3D.new()
	var dome_pts := []
	for k in 9:
		var a := deg_to_rad(90.0 * float(k) / 8.0)
		dome_pts.append(Vector2(sin(a), cos(a)) * dome_r)
	glass.mesh = _lathe(dome_pts, [], maxi(16, _seg - 8))
	glass.material_override = Gfx.glass(dome_c)
	glass.position = dome_at
	glass.scale = Vector3(0.8, 0.75, 1.45) if shape == "model" else Vector3(1.0, 1.15, 1.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(glass)
	canopy = glass
	# Bake the static hull.
	var hull_mi := _bake(pivot, _merge)
	# Underglow and soft shadow.
	underglow = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(rim_r * 2.6, rim_r * 2.6)
	qm.orientation = PlaneMesh.FACE_Y
	underglow.mesh = qm
	underglow.material_override = Gfx.additive(Color(trail_color.r, trail_color.g, trail_color.b, 0.55))
	underglow.position = Vector3(0, -0.62, 0)
	underglow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(underglow)
	if not _shadows:
		shadow = MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(rim_r * 2.4, rim_r * 2.6)
		sq.orientation = PlaneMesh.FACE_Y
		shadow.mesh = sq
		shadow.material_override = Gfx.blob_shadow_mat()
		shadow.position = Vector3(0, -0.84, 0)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)
	# Ion Shield bubble (hidden until used).
	shield = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = maxf(2.6, rim_r + 0.6)
	sph.height = sph.radius * 2.2
	sph.radial_segments = 32
	sph.rings = 16
	shield.mesh = sph
	shield.material_override = Gfx.shield(Color(0.35, 0.8, 1.0))
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.visible = false
	add_child(shield)
	# Engine trail.
	var tail_z := rim_r + 0.4
	if not thrusters.is_empty():
		tail_z = thrusters[0].position.z + 0.3
	trail = _particles(Vector3(0, 0.0, tail_z), trail_color, int(30 * float(_qs.particles)), 0.55, 0.75)
	# Drift sparks at both rear corners, with a hot glow while drifting.
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * rim_r * 0.8, -0.35, rim_r * 0.6)
		var p := _particles(at, SPARK_COLORS[0], int(26 * float(_qs.particles)) + 6, 0.32, 0.14)
		p.emitting = false
		p.spread = 40.0
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 11.0
		p.direction = Vector3(sx * 0.5, 0.7, 1.0)
		p.gravity = Vector3(0, -14, 0)
		p.particle_flag_align_y = true
		var mat: StandardMaterial3D = p.mesh.surface_get_material(0)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		(p.mesh as QuadMesh).size = Vector2(0.08, 0.5)
		sparks.append(p)
		_spark_mats.append(mat)
		var g := MeshInstance3D.new()
		var gq := QuadMesh.new()
		gq.size = Vector2(1.6, 1.6)
		g.mesh = gq
		g.material_override = Gfx.additive(Color(1, 1, 1, 0.9), null, true)
		g.position = at + Vector3(0, 0.1, 0)
		g.visible = false
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(g)
		_spark_glow.append(g)
	# Upgrades and add-ons as parts (the player's craft; AI craft carry no "tech").
	var tech: Dictionary = look.get("tech", {})
	if not tech.is_empty() and TechParts.count_levels(tech) > 0:
		var box := AABB(Vector3(-rim_r, -0.4, -rim_r), Vector3(rim_r * 2.0, 0.8, rim_r * 2.0))
		if hull_mi:
			box = hull_mi.get_aabb()
		if hd_hull:
			var hb := hd_hull.transform * hd_hull.get_aabb()
			box = hb if hull_mi == null else box.merge(hb)
		var verts := PackedVector3Array()
		if hull_mi:
			for si in hull_mi.mesh.get_surface_count():
				verts.append_array(hull_mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
		if hd_hull:
			var hv := PackedVector3Array()
			for si in hd_hull.mesh.get_surface_count():
				hv.append_array(hd_hull.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
			verts.append_array(hd_hull.transform * hv)
		tech_parts = TechParts.attach(self, tech, {"box": box, "dome_at": dome_at, "dome_r": dome_r, "verts": verts})
	if not thrusters.is_empty():
		thruster = thrusters[0]


# ---------------------------------------------------------------- HD craft (Meshy)
## A craft from content/craft_hd.json: the baked Meshy hull with its own
## PBR material (a paint job tints it), the pilot under a glass canopy at the
## data's seat, and flames at its engines. Until the hull is baked, the
## classic saucer stands in.
func _hd(chassis: Dictionary, paint_id: String, paint: Color, under: Color, hull_opts: Dictionary,
		chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var m: Dictionary = chassis.get("model", {})
	var base := String(m.get("mesh", "")).get_basename()
	if base == "" or not ResourceLoader.exists(base + "_lod.res"):
		_classic(paint, under, hull_opts, chrome, dark, glow, d)
		return
	var L := float(m.get("length", 4.4))
	var mi := MeshInstance3D.new()
	mi.name = "HDHull"
	mi.mesh = load(base + "_lod.res")
	var mat: Material = load(base + "_mat.tres") if ResourceLoader.exists(base + "_mat.tres") else null
	if mat and paint_id != "stock":
		mat = mat.duplicate()
		(mat as StandardMaterial3D).albedo_color = Color.WHITE.lerp(paint, 0.5)
	mi.material_override = mat
	mi.scale = Vector3.ONE * L
	mi.position = Vector3(0, float(m.get("lift", 0.0)) * L, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	hd_hull = mi
	var box := mi.mesh.get_aabb()
	d.rim_r = clampf(box.size.x * L * 0.5, 1.1, 2.6)
	var seat: Array = m.get("seat", [0.0, 0.1, -0.1])
	var cr := float(m.get("canopy", 0.1)) * L
	d.dome_r = cr
	d.dome_y = float(seat[1]) * L + float(m.get("lift", 0.0)) * L - cr * 0.3
	d.dome_z = float(seat[2]) * L
	d.pilot_k = 1.0
	d.nav = false
	var fr := float(m.get("flame", 0.045)) * L
	for e: Array in m.get("engines", [[0.0, 0.0, 0.5]]):
		_flame(Vector3(float(e[0]), float(e[1]) + float(m.get("lift", 0.0)), float(e[2])) * L, fr, fr * 5.0)


## The first-person interior: this craft's own Meshy cockpit, or the shared
## one (craft_hd.json "default_cockpit") for craft without their own.
func _build_cockpit(chassis: Dictionary) -> void:
	cockpit = null
	_cockpit_meshes.clear()
	var ck: Dictionary = chassis.get("cockpit", {})
	if ck.is_empty() or not ResourceLoader.exists(String(ck.get("mesh", "")).get_basename() + "_lod.res"):
		var other := Content.default_cockpit
		ck = Catalog.saucer(other).get("cockpit", {}) if other != "" and Catalog.has_saucer_id(other) else {}
	var base := String(ck.get("mesh", "")).get_basename()
	# The premium craft have their own themed flight deck (CockpitDash) in
	# place of the shared console (Settings > Cockpit instruments).
	var own_deck := false
	var th := {}
	if bool(Save.setting("dash3d")):
		var dc: GDScript = load(_DASH_SCRIPT)
		th = dc.theme_for(_saucer_id)
		own_deck = bool(dc.has_own_theme(_saucer_id)) and not bool(th.get("console", true))
	if not own_deck and not CockpitShell.available() and (base == "" or not ResourceLoader.exists(base + "_lod.res")):
		return
	cockpit = Node3D.new()
	cockpit.name = "CockpitInterior"
	# Placed by the first-person camera every frame (at the eye, facing its
	# way), so it stays put in view through spins, tricks and the camera's
	# own softened lean; nothing else ever draws it.
	cockpit.top_level = true
	cockpit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pivot.add_child(cockpit)
	_ck_inner = Node3D.new()
	_ck_inner.scale = Vector3.ONE * COCKPIT_SHRINK
	cockpit.add_child(_ck_inner)
	if CockpitShell.available():
		# Settings > Cockpit detail: the modelled flight deck.
		var shell := CockpitShell.new()
		_ck_inner.add_child(shell)
		shell.setup(th)
		_cockpit_meshes.append_array(shell.meshes)
		_cockpit_cabin_light(ck)
		return
	if own_deck:
		# a roomier canopy than the console's, so the side screens fit
		_cockpit_frame(2.0, Color(String(th.get("accent", "#4fd8ff"))), Color(String(th.get("metal", "#262930"))).darkened(0.3))
		_cockpit_cabin_light(ck)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = load(base + "_lod.res")
	if ResourceLoader.exists(base + "_mat.tres"):
		mi.material_override = load(base + "_mat.tres")
	var off: Array = ck.get("offset", [0.0, -0.42, -0.95])
	mi.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
	mi.rotation_degrees = Vector3(0, float(ck.get("turn", 0.0)), 0)
	mi.scale = Vector3.ONE * float(ck.get("width", 1.7))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	_ck_inner.add_child(mi)
	_cockpit_meshes.append(mi)
	if bool(ck.get("frame", true)):
		_cockpit_frame(float(ck.get("width", 1.7)), Color(ck.get("accent", "#4fd8ff")))
	_cockpit_cabin_light(ck)


## A soft cabin light that only touches the interior.
func _cockpit_cabin_light(ck: Dictionary) -> void:
	_cockpit_light = OmniLight3D.new()
	_cockpit_light.position = Vector3(0, 0.25, 0.1)
	_cockpit_light.omni_range = 2.6 * COCKPIT_SHRINK
	_cockpit_light.light_energy = float(ck.get("light", 0.9))
	_cockpit_light.light_color = Color(0.85, 0.92, 1.0)
	_cockpit_light.light_cull_mask = 0
	_cockpit_light.visible = false
	_ck_inner.add_child(_cockpit_light)
	var shell := _ck_inner.get_node_or_null("CockpitShell") as CockpitShell
	if shell:
		shell.dome = _cockpit_light


## Canopy framing round the Meshy console, in eye space (-Z ahead): side
## sills down by the pilot's elbows, two windscreen pillars bowing over the
## head to a frame hoop behind, and thin light strips along the sills, so
## the view out is framed like a real cockpit and not a floating dash.
func _cockpit_frame(w: float, accent: Color, metal_c := Color(0.15, 0.16, 0.18)) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = metal_c
	metal.metallic = 0.75
	metal.roughness = 0.42
	var pad := StandardMaterial3D.new()
	pad.albedo_color = Color(0.07, 0.07, 0.08)
	pad.roughness = 0.85
	var strip := StandardMaterial3D.new()
	strip.albedo_color = accent
	strip.emission_enabled = true
	strip.emission = accent
	strip.emission_energy_multiplier = 2.2
	strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var x := w * 0.42
	for sx: float in [-1.0, 1.0]:
		# Sill: a padded top on a metal side wall.
		_ck_box(Vector3(sx * x, -0.78, -0.55), Vector3(0.26, 0.86, 2.3), metal)
		_ck_box(Vector3(sx * (x - 0.04), -0.33, -0.55), Vector3(0.3, 0.06, 2.3), pad)
		_ck_box(Vector3(sx * (x - 0.19), -0.34, -0.55), Vector3(0.018, 0.018, 2.2), strip)
		# Windscreen pillar: from the dash corner, up and over the head.
		var pts := [Vector3(sx * x, -0.32, -1.6), Vector3(sx * x * 0.86, 0.22, -1.2),
			Vector3(sx * x * 0.62, 0.62, -0.7), Vector3(sx * x * 0.34, 0.84, -0.05)]
		for k in pts.size() - 1:
			_ck_bar(pts[k], pts[k + 1], 0.07, metal)
	# The hoop behind the head joins the two pillars.
	_ck_bar(Vector3(-x * 0.34, 0.84, -0.05), Vector3(x * 0.34, 0.84, -0.05), 0.08, metal)


func _ck_box(at: Vector3, size: Vector3, mat: Material) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	_ck_inner.add_child(mi)
	_cockpit_meshes.append(mi)


func _ck_bar(a: Vector3, b: Vector3, thick: float, mat: Material) -> void:
	var len := a.distance_to(b)
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, len + thick * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	_ck_inner.add_child(mi)
	var mid := (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	mi.transform = Transform3D(Basis.looking_at(dir, up), mid)
	_cockpit_meshes.append(mi)


## Show the interior to one camera (its cockpit layer bit), or to none (0).
## Builds it the first time. Call before set_pilot_layer (which then also
## moves the exterior onto the owner's layer).
func set_cockpit_layer(mask: int) -> void:
	if mask != 0 and cockpit == null and pivot:
		_build_cockpit(_chassis)
	_ck_mask = mask
	if dash:
		dash.call("set_layer", mask)
	for g in _cockpit_meshes:
		g.layers = mask
	if _cockpit_light:
		_cockpit_light.light_cull_mask = mask
		_cockpit_light.visible = mask != 0



## Give the interior its 3D dashboard (screens, mini map, live portrait,
## moving controls) for the racer this camera follows. Off with Settings >
## Cockpit instruments: classic, which keeps the old interior unchanged.
func attach_dash(race: Node, racer: Racer) -> void:
	if cockpit == null or _ck_inner == null or dash != null or not bool(Save.setting("dash3d")):
		return
	var dc: GDScript = load(_DASH_SCRIPT)
	dash = (load(_REAL_SCRIPT) as GDScript).new() if _ck_inner.has_node("CockpitShell") else dc.new()
	_ck_inner.add_child(dash)
	dash.call("setup", race, racer, dc.theme_for(_saucer_id), _ck_mask)

# ---------------------------------------------------------------- parts
## Engine nozzle facing backwards (+Z) at pos, with a live flame.
func _nozzle(pos: Vector3, r: float, length: float, chrome: Material, dark: Material, glow: Material, into: MeshKit.Merger = null) -> void:
	var rot := Vector3(90, 0, 0)
	var scl := Vector3(r, length, r)
	_add(_lathe([Vector2(0.9, 1.0), Vector2(1.0, 0.94), Vector2(0.95, 0.5), Vector2(0.8, 0.0), Vector2(0.5, -0.12), Vector2(0, -0.14)], [1], 16), chrome, pos, rot, scl, into)
	_add(_lathe([Vector2(0.78, 0.3), Vector2(0.9, 1.0)], [], 16), dark, pos, rot, scl, into)
	_add(_lathe([Vector2(0, 0.32), Vector2(0.8, 0.32)], [], 16), glow, pos, rot, scl, into)
	_flame(pos + Vector3(0, 0, length * 0.95), r * 0.85, length * 3.0)


func _flame(pos: Vector3, r: float, length: float, forward := false) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation_degrees = Vector3(90 if forward else -90, 0, 0)
	pivot.add_child(node)
	var prof := [Vector2(0, 0), Vector2(1.0, 0.0), Vector2(0.95, -0.25), Vector2(0.6, -0.65), Vector2(0, -1.0)]
	var outer := MeshInstance3D.new()
	outer.mesh = _lathe(prof, [1], 14)
	var om := Gfx.flame(trail_color, false)
	outer.material_override = om
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(outer)
	var inner := MeshInstance3D.new()
	inner.mesh = outer.mesh
	var im := Gfx.flame(trail_color, true)
	inner.material_override = im
	inner.scale = Vector3(0.5, 0.65, 0.5)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(inner)
	node.set_meta("r", r)
	node.set_meta("len", length)
	node.scale = Vector3(r, length * 0.4, r)
	if not forward:
		thrusters.append(node)
		_flame_r.append(r)
		_flame_len.append(length)
		_flame_mats.append(om)
		_flame_mats.append(im)
	return node


## Trim band with running lights (lathe ring around Y).
func _trim_band(r: float, y: float, hgt: float, out: float, mat: Material, into: MeshKit.Merger = null) -> void:
	_add(_lathe([Vector2(r - 0.02, y + hgt * 0.5), Vector2(r + out, y + hgt * 0.3), Vector2(r + out, y - hgt * 0.3), Vector2(r - 0.02, y - hgt * 0.5)], [1, 2]), mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, into)


func _lights_mat(base: Color, count: float, opts := {}) -> ShaderMaterial:
	var o := {"lights": 1.0, "light_count": count, "light_v": 0.5, "light_w": 0.22, "pattern": 3, "metal": 0.8 if _qs.reflect else 0.35, "rough": 0.3}
	o.merge(opts, true)
	return _hull_mat(base, base, o)


# ---------------------------------------------------------------- craft designs
func _classic(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 0.4), Vector2(0.6, 0.39), Vector2(1.05, 0.33), Vector2(1.45, 0.22), Vector2(1.75, 0.11), Vector2(1.95, 0.03),
		Vector2(1.95, -0.05), Vector2(1.75, -0.13), Vector2(1.35, -0.21), Vector2(0.85, -0.27), Vector2(0.62, -0.29), Vector2(0.6, -0.4), Vector2(0, -0.42)]
	var o := {"panels_u": 16.0, "panels_v": 5.0, "under_v": _v_at(pts, 6)}
	o.merge(ho, true)
	var hm := _hull_mat(paint, under, o)
	_add(_lathe(pts, [5, 6, 10, 11]), hm)
	_trim_band(1.95, -0.01, 0.12, 0.09, _lights_mat(Color(0.18, 0.18, 0.24), 24.0))
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(0.6, 0.04, 8)), _seg), glow, Vector3(0, -0.4, 0))
	for k in 3:
		var a := deg_to_rad(90.0 + 120.0 * float(k))
		_add(MeshKit.blob(Vector3(0.2, 0.1, 0.2), 1.0, 1.0, 12, 8), chrome, Vector3(cos(a) * 1.2, -0.27, sin(a) * 1.2))
	_add(MeshKit.blob(Vector3(0.05, 0.3, 0.36), 1.0, 1.0, 12, 10, Vector2(0.6, 0.35), 0.0, Vector2(0.0, 1.2)), hm, Vector3(0, 0.5, 1.15))
	for sx: float in [-1.0, 1.0]:
		_nozzle(Vector3(sx * 0.55, 0.16, 1.45), 0.2, 0.32, chrome, dark, glow)
	d.dome_r = 0.85
	d.dome_y = 0.3
	d.rim_r = 2.0


func _bubble(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 0.05), Vector2(1.0, 0.06), Vector2(1.08, 0.18), Vector2(1.35, 0.2), Vector2(1.56, 0.1), Vector2(1.62, -0.04), Vector2(1.48, -0.2), Vector2(1.0, -0.3), Vector2(0.5, -0.33), Vector2(0, -0.34)]
	var o := {"panels_u": 12.0, "panels_v": 4.0, "under_v": _v_at(pts, 5)}
	o.merge(ho, true)
	var hm := _hull_mat(paint, under, o)
	_add(_lathe(pts, [1, 2, 5]), hm)
	_trim_band(1.6, -0.06, 0.12, 0.08, _lights_mat(Color(0.2, 0.2, 0.26), 20.0))
	for k in 4:
		var a := deg_to_rad(45.0 + 90.0 * float(k))
		_add(MeshKit.blob(Vector3(0.3, 0.22, 0.4), 1.0, 1.0, 14, 10), hm, Vector3(cos(a) * 1.42, -0.16, sin(a) * 1.42), Vector3(0, -rad_to_deg(a) + 90.0, 0))
		_add(MeshKit.blob(Vector3(0.18, 0.04, 0.18), 1.0, 1.0, 10, 6), glow, Vector3(cos(a) * 1.42, -0.37, sin(a) * 1.42))
	for sx: float in [-1.0, 1.0]:
		_nozzle(Vector3(sx * 1.0, -0.14, 1.05), 0.17, 0.28, chrome, dark, glow)
	d.dome_r = 1.12
	d.dome_y = 0.14
	d.rim_r = 1.62


func _rocket(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 2.1), Vector2(0.3, 1.9), Vector2(0.62, 1.45), Vector2(0.88, 0.8), Vector2(1.0, 0.0), Vector2(0.98, -0.9), Vector2(0.85, -1.6), Vector2(0.72, -1.95), Vector2(0, -2.0)]
	var o := {"panels_u": 10.0, "panels_v": 7.0}
	o.merge(ho, true)
	var hm := _hull_mat(paint, under, o)
	var body_scl := Vector3(1.3, 1.0, 0.42)
	_add(_lathe(pts, [7]), hm, Vector3.ZERO, Vector3(-90, 0, 0), body_scl)
	# Nose stripe in the trail colour.
	_add(_lathe([Vector2(0.645, 1.4), Vector2(0.725, 1.2)], []), _glow(trail_color, 1.6), Vector3.ZERO, Vector3(-90, 0, 0), body_scl * Vector3(1.02, 1.0, 1.04))
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.8, 0.05, 0.48), 0.6, 0.6, 14, 8), hm, Vector3(sx * 1.35, -0.06, 1.05), Vector3(0, sx * -28.0, sx * -10.0))
		_add(MeshKit.blob(Vector3(0.06, 0.06, 0.06), 1.0, 1.0, 8, 6), _glow(Color(1.0, 0.15, 0.1) if sx < 0.0 else Color(0.2, 1.0, 0.3), 2.5), Vector3(sx * 2.05, -0.06, 1.42))
		_add(MeshKit.blob(Vector3(0.2, 0.13, 0.42), 1.0, 0.7, 12, 8), dark, Vector3(sx * 0.98, 0.04, -0.2))
		_nozzle(Vector3(sx * 0.45, 0.0, 1.78), 0.3, 0.38, chrome, dark, glow)
	_add(MeshKit.blob(Vector3(0.05, 0.42, 0.45), 1.0, 1.0, 12, 10, Vector2(0.5, 0.4), 0.0, Vector2(0.0, 1.3)), hm, Vector3(0, 0.55, 1.4))
	d.dome_r = 0.72
	d.dome_y = 0.3
	d.dome_z = -0.4
	d.rim_r = 1.5
	d.nav = false


func _ring(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 0.42), Vector2(0.55, 0.4), Vector2(1.0, 0.28), Vector2(1.35, 0.06), Vector2(1.35, -0.06), Vector2(1.0, -0.28), Vector2(0.5, -0.4), Vector2(0, -0.42)]
	var o := {"panels_u": 12.0, "panels_v": 4.0, "under_v": _v_at(pts, 4)}
	o.merge(ho, true)
	_add(_lathe(pts, [3, 4]), _hull_mat(paint, under, o))
	spin_ring = Node3D.new()
	pivot.add_child(spin_ring)
	var rm := MeshKit.Merger.new()
	var lm := _lights_mat(paint.darkened(0.35), 30.0, {"light_v": 0.25, "light_w": 0.08})
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(2.12, 0.17, 12)), _seg), lm, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, rm)
	for k in 3:
		var a := TAU * float(k) / 3.0
		_add(MeshKit.blob(Vector3(0.07, 0.07, 0.42), 1.0, 1.0, 8, 6), chrome, Vector3(sin(a), 0, cos(a)) * 1.72, Vector3(0, rad_to_deg(a), 0), Vector3.ONE, rm)
	_bake(spin_ring, rm)
	for sx: float in [-1.0, 1.0]:
		_nozzle(Vector3(sx * 0.42, 0.0, 1.1), 0.18, 0.3, chrome, dark, glow)
	d.dome_r = 0.8
	d.dome_y = 0.32
	d.rim_r = 1.35
	d.nav = false


func _manta(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var o := {"panels_u": 14.0, "panels_v": 6.0, "under_v": 0.55}
	o.merge(ho, true)
	var hm := _hull_mat(paint, under, o)
	_add(MeshKit.blob(Vector3(2.25, 0.24, 1.6), 0.6, 1.35, maxi(24, _seg), 14), hm, Vector3(0, 0, 0.1))
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.16, 0.07, 0.45), 1.0, 1.0, 10, 8, Vector2(0.6, 0.6)), hm, Vector3(sx * 0.55, -0.04, -1.5), Vector3(-12, sx * 12.0, 0))
		_add(MeshKit.blob(Vector3(0.5, 0.03, 0.12), 1.0, 1.0, 12, 6), glow, Vector3(sx * 1.1, -0.2, 0.15))
		_nozzle(Vector3(sx * 0.5, 0.06, 1.3), 0.18, 0.3, chrome, dark, glow)
	_add(MeshKit.blob(Vector3(0.07, 0.07, 1.1), 1.0, 1.0, 10, 8), dark, Vector3(0, 0.02, 2.4))
	_add(MeshKit.blob(Vector3.ONE * 0.1, 1.0, 1.0, 8, 6), glow, Vector3(0, 0.02, 3.5))
	d.dome_r = 0.7
	d.dome_y = 0.14
	d.rim_r = 2.2


func _mothership(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 0.56), Vector2(0.85, 0.56), Vector2(0.95, 0.46), Vector2(1.35, 0.4), Vector2(1.46, 0.26), Vector2(2.0, 0.1),
		Vector2(2.2, 0.02), Vector2(2.2, -0.08), Vector2(1.9, -0.2), Vector2(1.2, -0.4), Vector2(0.5, -0.5), Vector2(0, -0.52)]
	var o := {"panels_u": 20.0, "panels_v": 7.0, "under_v": _v_at(pts, 7)}
	o.merge(ho, true)
	_add(_lathe(pts, [1, 2, 3, 4, 5, 7]), _hull_mat(paint, under, o))
	_trim_band(1.4, 0.32, 0.12, 0.08, _lights_mat(Color(0.15, 0.15, 0.2), 30.0))
	_trim_band(2.2, -0.03, 0.12, 0.08, _lights_mat(Color(0.18, 0.18, 0.24), 36.0))
	for k in 4:
		var a := deg_to_rad(45.0 + 90.0 * float(k))
		_add(MeshKit.blob(Vector3(0.2, 0.06, 0.2), 1.0, 1.0, 10, 6), glow, Vector3(cos(a) * 1.2, -0.43, sin(a) * 1.2))
	for k in 3:
		var a := deg_to_rad(-30.0 + 120.0 * float(k))
		var p := Vector3(cos(a) * 1.15, 0.6, sin(a) * 1.15)
		_add(MeshKit.blob(Vector3(0.05, 0.22, 0.05), 1.0, 1.0, 8, 6), chrome, p)
		_add(MeshKit.blob(Vector3.ONE * 0.07, 1.0, 1.0, 8, 6), _glow(Color(1.0, 0.3, 0.25), 2.5), p + Vector3(0, 0.24, 0))
	for x: float in [-0.7, 0.0, 0.7]:
		_nozzle(Vector3(x, -0.05, 1.75), 0.2, 0.3, chrome, dark, glow)
	d.dome_r = 0.82
	d.dome_y = 0.56
	d.rim_r = 2.25


func _orb(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := []
	for k in 13:
		var a := deg_to_rad(180.0 * float(k) / 12.0)
		pts.append(Vector2(sin(a), cos(a)) * 1.3)
	var o := {"panels_u": 10.0, "panels_v": 6.0, "under_v": 0.62}
	o.merge(ho, true)
	_add(_lathe(pts, []), _hull_mat(paint, under, o), Vector3(0, -0.1, 0))
	_trim_band(1.3, -0.1, 0.2, 0.07, _lights_mat(Color(0.16, 0.16, 0.22), 22.0))
	_add(MeshKit.blob(Vector3(0.32, 0.32, 0.12), 1.0, 1.0, 16, 10), _glow(trail_color, 2.6), Vector3(0, -0.15, -1.3))
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(0.36, 0.05, 8)), _seg), chrome, Vector3(0, -0.15, -1.3), Vector3(90, 0, 0))
	for k in 4:
		var a := deg_to_rad(90.0 * float(k) + 45.0)
		_add(MeshKit.blob(Vector3(0.15, 0.06, 0.15), 1.0, 1.0, 10, 6), dark, Vector3(cos(a) * 0.75, -1.25, sin(a) * 0.75))
	var lm := _lights_mat(paint.darkened(0.4), 26.0, {"light_v": 0.25, "light_w": 0.1})
	spin_ring = Node3D.new()
	pivot.add_child(spin_ring)
	var r1 := MeshKit.Merger.new()
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(1.85, 0.08, 8)), _seg), lm, Vector3.ZERO, Vector3(0, 0, 70), Vector3.ONE, r1)
	_bake(spin_ring, r1)
	spin_ring2 = Node3D.new()
	pivot.add_child(spin_ring2)
	var r2 := MeshKit.Merger.new()
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(2.05, 0.07, 8)), _seg), lm, Vector3.ZERO, Vector3(70, 0, 0), Vector3.ONE, r2)
	_bake(spin_ring2, r2)
	_nozzle(Vector3(0, -0.45, 1.05), 0.22, 0.3, chrome, dark, glow)
	d.dome_r = 0.65
	d.dome_y = 1.0
	d.rim_r = 1.35
	d.nav = false


func _crystal(paint: Color, _under: Color, chrome: Material, glow: Material, d: Dictionary) -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(paint.r, paint.g, paint.b, 0.72)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.metallic = 0.25
	cm.roughness = 0.04
	cm.rim_enabled = true
	cm.rim = 0.8
	cm.rim_tint = 0.2
	cm.emission_enabled = true
	cm.emission = paint
	cm.emission_energy_multiplier = 0.55
	var gem := MeshKit.faceted(_lathe([Vector2(0, 1.0), Vector2(0.55, 0.45), Vector2(0.62, 0.0), Vector2(0.5, -0.45), Vector2(0, -1.0)], [1, 2, 3], 6))
	var core := MeshKit.blob(Vector3(0.35, 0.25, 0.95), 1.0, 1.0, 14, 8)
	_add(core, _glow(trail_color, 2.4), Vector3(0, 0, 0.1))
	_add(gem, cm, Vector3.ZERO, Vector3(-90, 30, 0), Vector3(1.35, 2.2, 0.6))
	for sx: float in [-1.0, 1.0]:
		_add(gem, cm, Vector3(sx * 1.3, -0.05, 0.55), Vector3(-90, 30, sx * 12.0), Vector3(0.42, 1.1, 0.32))
		_add(gem, cm, Vector3(sx * 0.7, 0.25, 1.2), Vector3(-75, 0, sx * 30.0), Vector3(0.25, 0.6, 0.2))
	spin_ring = Node3D.new()
	pivot.add_child(spin_ring)
	var rm := MeshKit.Merger.new()
	for k in 3:
		var a := TAU * float(k) / 3.0
		_add(gem, cm, Vector3(cos(a), 0.0, sin(a)) * 2.0, Vector3(0, 0, 0), Vector3(0.18, 0.4, 0.18), rm)
	_bake(spin_ring, rm, false)
	_flame(Vector3(0, 0, 2.2), 0.35, 1.1)
	d.dome_r = 0.6
	d.dome_y = 0.3
	d.rim_r = 1.6
	d.nav = false


func _bioship(paint: Color, under: Color, dark: Material, glow: Material, d: Dictionary) -> void:
	var hm := _hull_mat(paint, paint.darkened(0.45), {"pattern": 1, "metal": 0.05, "rough": 0.45, "coat": 0.6})
	_add(MeshKit.blob(Vector3(1.5, 0.7, 1.95), 1.0, 1.0, maxi(24, _seg), 16, Vector2.ONE, 0.12), hm)
	for k in 5:
		var a := deg_to_rad(-60.0 + 30.0 * float(k))
		_add(MeshKit.blob(Vector3.ONE * 0.2, 1.0, 1.0, 10, 6), glow, Vector3(sin(a) * 1.0, 0.5, cos(a) * 1.0 - 0.3))
	var um := _hull_mat(under, under.darkened(0.3), {"pattern": 1, "metal": 0.0, "rough": 0.6})
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.9, 0.04, 0.6), 1.0, 1.0, 14, 8, Vector2.ONE, 0.15), um, Vector3(sx * 1.35, 0.05, 0.4), Vector3(0, sx * 20.0, sx * 22.0))
		_add(MeshKit.blob(Vector3(0.1, 0.1, 0.42), 1.0, 1.0, 10, 8, Vector2(0.4, 0.4)), dark, Vector3(sx * 0.42, -0.15, -1.9), Vector3(0, sx * -20.0, 0))
	for k in 4:
		var tnode := Node3D.new()
		tnode.position = Vector3(-0.9 + 0.6 * float(k), -0.1, 1.55)
		pivot.add_child(tnode)
		var tm := MeshKit.Merger.new()
		for s in 3:
			var rr := 0.16 - 0.04 * float(s)
			_add(MeshKit.blob(Vector3(rr, rr, 0.45), 1.0, 1.0, 10, 8, Vector2(0.8, 0.8)), hm, Vector3(0, -0.04 * float(s), 0.4 + 0.75 * float(s)), Vector3(8.0 * float(s), 0, 0), Vector3.ONE, tm)
		_add(MeshKit.blob(Vector3.ONE * 0.12, 1.0, 1.0, 8, 6), glow, Vector3(0, -0.12, 2.3), Vector3.ZERO, Vector3.ONE, tm)
		_bake(tnode, tm)
		wobble.append(tnode)
	_flame(Vector3(0, 0.0, 1.95), 0.45, 1.0)
	d.dome_r = 0.7
	d.dome_y = 0.5
	d.rim_r = 1.5
	d.nav = false


func _arrow(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var o := {"panels_u": 8.0, "panels_v": 9.0}
	o.merge(ho, true)
	var hm := _hull_mat(paint, under, o)
	_add(MeshKit.blob(Vector3(1.75, 2.5, 0.22), 0.7, 0.45, maxi(24, _seg), 16, Vector2(0.1, 1.0)), hm, Vector3(0, 0, 0.1), Vector3(-90, 0, 0))
	_add(MeshKit.blob(Vector3(0.55, 1.6, 0.14), 0.7, 0.6, 16, 12, Vector2(0.2, 1.0)), _hull_mat(under, under, {"pattern": 3, "metal": 0.7, "rough": 0.3}), Vector3(0, 0.12, 0.3), Vector3(-90, 0, 0))
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.05, 0.38, 0.42), 1.0, 1.0, 12, 10, Vector2(0.6, 0.4), 0.0, Vector2(0.0, 1.3)), hm, Vector3(sx * 0.75, 0.38, 1.7), Vector3(0, 0, sx * -12.0))
		_add(MeshKit.blob(Vector3(0.03, 0.02, 1.3), 1.0, 1.0, 6, 4), glow, Vector3(sx * 0.9, 0.12, 0.9), Vector3(0, sx * -22.0, 0))
		_add(MeshKit.blob(Vector3.ONE * 0.07, 1.0, 1.0, 8, 6), _glow(Color(1.0, 0.15, 0.1) if sx < 0.0 else Color(0.2, 1.0, 0.3), 2.5), Vector3(sx * 1.72, 0.0, 2.3))
		_nozzle(Vector3(sx * 0.55, 0.0, 2.25), 0.15, 0.24, chrome, dark, glow)
	_nozzle(Vector3(0, 0.02, 2.4), 0.3, 0.36, chrome, dark, glow)
	d.dome_r = 0.6
	d.dome_y = 0.24
	d.dome_z = -0.2
	d.rim_r = 1.4
	d.nav = false


func _sail(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var pts := [Vector2(0, 1.9), Vector2(0.35, 1.6), Vector2(0.7, 0.9), Vector2(0.85, 0.0), Vector2(0.8, -0.9), Vector2(0.6, -1.6), Vector2(0, -1.75)]
	var o := {"panels_u": 8.0, "panels_v": 6.0}
	o.merge(ho, true)
	var scl := Vector3(1.0, 1.0, 0.6)
	_add(_lathe(pts, [5]), _hull_mat(paint, under, o), Vector3.ZERO, Vector3(-90, 0, 0), scl)
	var gold := _std(Color(1.0, 0.78, 0.3), 0.9 if _qs.reflect else 0.45, 0.2, 0.0, 1.0)
	_add(_lathe([Vector2(0.86, 0.2), Vector2(0.9, 0.1), Vector2(0.9, -0.1), Vector2(0.86, -0.2)], [1, 2]), gold, Vector3.ZERO, Vector3(-90, 0, 0), scl * Vector3(1.01, 1.0, 1.01))
	var sail := _hull_mat(Color(1.0, 0.82, 0.42), Color(1.0, 0.82, 0.42), {"pattern": 4, "panels_u": 6.0, "panels_v": 6.0, "metal": 0.6, "rough": 0.2})
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.025, 1.15, 1.45), 0.25, 0.25, 16, 12), sail, Vector3(sx * 1.75, 1.0, 0.2), Vector3(0, 0, sx * -35.0))
		_add(MeshKit.blob(Vector3(0.04, 1.35, 0.04), 1.0, 1.0, 6, 6), gold, Vector3(sx * 0.95, 0.65, 0.2), Vector3(0, 0, sx * -35.0))
		_add(MeshKit.blob(Vector3(0.03, 0.03, 1.4), 1.0, 1.0, 6, 4), gold, Vector3(sx * 2.4, 1.92, 0.2), Vector3(0, 0, 0))
	_nozzle(Vector3(0, 0.0, 1.62), 0.25, 0.32, chrome, dark, glow)
	d.dome_r = 0.62
	d.dome_y = 0.42
	d.rim_r = 1.2
	d.nav = false


func _phantom(paint: Color, _chrome: Material, glow: Material, d: Dictionary) -> void:
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(paint.r, paint.g, paint.b, 0.42)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.emission_enabled = true
	gm.emission = paint
	gm.emission_energy_multiplier = 0.9
	gm.rim_enabled = true
	gm.rim = 1.0
	gm.rim_tint = 0.0
	gm.roughness = 0.1
	var pts := [Vector2(0, 0.38), Vector2(0.7, 0.36), Vector2(1.3, 0.24), Vector2(1.85, 0.05), Vector2(1.9, -0.04), Vector2(1.4, -0.18), Vector2(0.6, -0.28), Vector2(0, -0.3)]
	_add(_lathe(pts, [3, 4]), gm)
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(1.35, 0.05, 8)), _seg), _glow(paint.lightened(0.3), 2.2), Vector3(0, 0.02, 0))
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(0.8, 0.04, 8)), _seg), _glow(paint.lightened(0.3), 2.2), Vector3(0, 0.05, 0))
	spin_ring = Node3D.new()
	pivot.add_child(spin_ring)
	var rm := MeshKit.Merger.new()
	var beam := _glow(Color(0.8, 0.7, 1.0), 2.8)
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.12, 1.2, 0.12), 1.0, 1.0, 8, 8, Vector2(0.1, 0.1)), beam, Vector3(sx * 1.3, 0.2, 0), Vector3(0, 0, sx * -80.0), Vector3.ONE, rm)
	_bake(spin_ring, rm, false)
	for k in 3:
		var tnode := Node3D.new()
		tnode.position = Vector3(-0.6 + 0.6 * float(k), -0.05, 1.5)
		pivot.add_child(tnode)
		var tm := MeshKit.Merger.new()
		_add(MeshKit.blob(Vector3(0.22, 0.08, 0.9), 1.0, 1.0, 10, 8, Vector2(0.3, 0.3)), gm, Vector3(0, 0, 0.8), Vector3.ZERO, Vector3.ONE, tm)
		_bake(tnode, tm, false)
		wobble.append(tnode)
	_flame(Vector3(0, 0.0, 1.9), 0.4, 1.0)
	d.dome_r = 0.8
	d.dome_y = 0.3
	d.rim_r = 1.9


func _dragon(paint: Color, under: Color, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var hm := _hull_mat(paint, under, {"pattern": 2, "panels_u": 22.0, "panels_v": 14.0, "metal": 0.35 if _qs.reflect else 0.15, "rough": 0.3})
	var gold := _std(Color(1.0, 0.8, 0.35), 0.9 if _qs.reflect else 0.45, 0.2, 0.0, 1.0)
	var eyes := _glow(Color(1.0, 0.85, 0.2), 3.0)
	# Body and head.
	_add(MeshKit.blob(Vector3(0.95, 0.62, 1.15), 1.0, 1.0, maxi(20, _seg), 14), hm, Vector3(0, 0, 0))
	_add(MeshKit.blob(Vector3(0.62, 0.5, 0.75), 1.0, 1.0, 20, 12), hm, Vector3(0, 0.15, -1.45))
	_add(MeshKit.blob(Vector3(0.42, 0.28, 0.6), 1.0, 1.0, 16, 10, Vector2(0.8, 0.9)), hm, Vector3(0, 0.0, -2.1))
	_add(MeshKit.blob(Vector3(0.38, 0.1, 0.5), 1.0, 1.0, 14, 8), _std(under.darkened(0.2), 0.2, 0.5), Vector3(0, -0.24, -2.0))
	for sx: float in [-1.0, 1.0]:
		_add(MeshKit.blob(Vector3(0.09, 0.42, 0.09), 1.0, 1.0, 8, 8, Vector2(0.15, 0.15), 0.0, Vector2(0.0, 0.9)), gold, Vector3(sx * 0.35, 0.65, -1.25), Vector3(-25, 0, sx * -18.0))
		_add(MeshKit.blob(Vector3(0.13, 0.09, 0.08), 1.0, 1.0, 10, 6), eyes, Vector3(sx * 0.4, 0.3, -1.85), Vector3(0, sx * -25.0, 0))
		_add(MeshKit.blob(Vector3(0.05, 0.04, 0.04), 1.0, 1.0, 6, 4), dark, Vector3(sx * 0.14, 0.1, -2.66))
		for k in 3:
			_add(MeshKit.blob(Vector3(0.035, 0.08, 0.035), 1.0, 1.0, 6, 4, Vector2(0.2, 0.2)), _std(Color(1, 1, 1), 0.0, 0.3), Vector3(sx * (0.12 + 0.1 * float(k)), -0.16, -2.45 + 0.12 * float(k)), Vector3(180, 0, 0))
		# Wings.
		var wing := Node3D.new()
		wing.position = Vector3(sx * 0.75, 0.35, -0.1)
		pivot.add_child(wing)
		var wm := MeshKit.Merger.new()
		_add(MeshKit.blob(Vector3(1.3, 0.04, 0.7), 1.0, 1.4, 16, 8, Vector2.ONE, 0.0), _hull_mat(under, under.darkened(0.3), {"pattern": 1, "metal": 0.0, "rough": 0.6}), Vector3(sx * 1.2, 0.0, 0.2), Vector3(0, sx * 15.0, 0), Vector3.ONE, wm)
		_add(MeshKit.blob(Vector3(1.3, 0.05, 0.05), 1.0, 1.0, 8, 6), gold, Vector3(sx * 1.2, 0.02, -0.4), Vector3(0, sx * 15.0, 0), Vector3.ONE, wm)
		_bake(wing, wm)
		flaps.append(wing)
	# Tail segments.
	var r := 0.72
	for k in 4:
		var seg := Node3D.new()
		seg.position = Vector3(0, 0, 1.0 + float(k) * 0.72)
		pivot.add_child(seg)
		var sm := MeshKit.Merger.new()
		_add(MeshKit.blob(Vector3(r, r * 0.8, r * 0.75), 1.0, 1.0, 16, 10), hm, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, sm)
		_add(MeshKit.blob(Vector3(0.04, r * 0.5, r * 0.4), 1.0, 1.0, 8, 8, Vector2(0.3, 0.3), 0.0, Vector2(0, 1.0)), gold, Vector3(0, r * 0.8, 0), Vector3.ZERO, Vector3.ONE, sm)
		if k == 3:
			_add(MeshKit.blob(Vector3(0.05, 0.5, 0.45), 1.0, 1.0, 10, 8, Vector2(0.5, 0.4), 0.0, Vector2(0.0, 1.2)), gold, Vector3(0, 0.15, 0.4), Vector3.ZERO, Vector3.ONE, sm)
		_bake(seg, sm)
		wobble.append(seg)
		r *= 0.8
	_flame(Vector3(0, -0.1, 3.4), 0.35, 1.0)
	breath = _flame(Vector3(0, -0.05, -2.75), 0.3, 1.6, true)
	breath.visible = false
	d.dome_r = 0.55
	d.dome_y = 0.5
	d.dome_z = -0.05
	d.rim_r = 1.2
	d.nav = false


func _dyson(paint: Color, under: Color, ho: Dictionary, chrome: Material, dark: Material, glow: Material, d: Dictionary) -> void:
	var star := Gfx.hull(Color(1.0, 0.62, 0.2), Color(0.9, 0.25, 0.05), Color(1.0, 0.95, 0.5), {"pattern": 1, "metal": 0.0, "rough": 0.8, "coat": 0.0, "rim_amt": 1.0})
	_hulls.append(star)
	var core := MeshKit.blob(Vector3.ONE * 0.9, 1.0, 1.0, maxi(20, _seg), 14)
	_add(core, star)
	var corona := MeshInstance3D.new()
	var cq := QuadMesh.new()
	cq.size = Vector2(3.6, 3.6)
	corona.mesh = cq
	corona.material_override = Gfx.additive(Color(1.0, 0.65, 0.25, 0.7), null, true)
	corona.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(corona)
	spin_ring = Node3D.new()
	pivot.add_child(spin_ring)
	var rm := MeshKit.Merger.new()
	var o := {"panels_u": 3.0, "panels_v": 3.0}
	o.merge(ho, true)
	var pm := _hull_mat(paint, under, o)
	_add(MeshKit.lathe(PackedVector2Array(_torus_pts(1.72, 0.07, 8)), _seg), _lights_mat(Color(0.2, 0.2, 0.25), 24.0, {"light_v": 0.25, "light_w": 0.1}), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, rm)
	for k in 8:
		var a := TAU * float(k) / 8.0
		_add(MeshKit.blob(Vector3(0.38, 0.46, 0.05), 0.35, 0.35, 12, 8), pm, Vector3(cos(a) * 1.72, 0, sin(a) * 1.72), Vector3(0, -rad_to_deg(a) + 90.0, 0), Vector3.ONE, rm)
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		_add(MeshKit.blob(Vector3(0.04, 0.04, 0.5), 1.0, 1.0, 6, 4), chrome, Vector3(cos(a), 0, sin(a)) * 1.25, Vector3(0, -rad_to_deg(a) + 90.0, 0), Vector3.ONE, rm)
	_bake(spin_ring, rm)
	_add(_lathe([Vector2(0, 0.95), Vector2(0.55, 0.92), Vector2(0.6, 0.84), Vector2(0.38, 0.72), Vector2(0, 0.7)], [1, 2]), chrome)
	for sx: float in [-1.0, 1.0]:
		_nozzle(Vector3(sx * 0.5, -0.55, 1.0), 0.18, 0.28, chrome, dark, glow)
	d.dome_r = 0.5
	d.dome_y = 0.94
	d.rim_r = 1.8
	d.nav = false


func _decal(decal: String, paint: Color, rim_r: float, shape: String) -> void:
	var white := _std(Color(0.95, 0.95, 1.0), 0.3, 0.35, 0.0, 1.0)
	var zs := 1.55 if shape == "rocket" else (0.72 if shape == "manta" else 1.0)
	var y0 := 0.36 if shape in ["classic", "mothership"] else 0.3
	match decal:
		"stripes":
			for sx: float in [-0.35, 0.35]:
				_add(MeshKit.blob(Vector3(0.1, 0.025, rim_r * 0.8 * zs), 0.4, 0.4, 8, 6), white, Vector3(sx, y0, 0))
		"checker":
			var c := _checker_mat(paint)
			_add(MeshKit.lathe(PackedVector2Array(_torus_pts(rim_r * 0.88, 0.06, 6)), _seg), c, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 0.5, zs))
		"flames":
			var f := _glow(Color(1.0, 0.45, 0.1), 1.8)
			for k in 5:
				var a := deg_to_rad(-50.0 + 25.0 * float(k))
				_add(MeshKit.blob(Vector3(0.09, 0.03, 0.55), 1.0, 1.0, 8, 6, Vector2(0.3, 0.3)), f, Vector3(sin(a) * rim_r * 0.6, y0 - 0.04, cos(a) * rim_r * 0.6 * zs), Vector3(0, rad_to_deg(a), 0))
		"stars":
			var s := _glow(Color(1.0, 0.95, 0.5), 2.0)
			for k in 7:
				var a := TAU * float(k) / 7.0
				_add(MeshKit.star(0.13, 0.06, 0.04), s, Vector3(cos(a) * rim_r * 0.7, y0 - 0.06, sin(a) * rim_r * 0.7 * zs), Vector3(-90, 0, 0))
		"zigzag":
			var z := _glow(Color(0.3, 1.0, 0.9), 1.8)
			for k in 10:
				var a := TAU * float(k) / 10.0
				_add(MeshKit.blob(Vector3(0.05, 0.025, 0.35), 0.6, 0.6, 6, 4), z, Vector3(cos(a) * rim_r * 0.78, 0.2, sin(a) * rim_r * 0.78 * zs), Vector3(0, rad_to_deg(-a) + (35.0 if k % 2 == 0 else -35.0), 0))


func _checker_mat(paint: Color) -> StandardMaterial3D:
	var img := Image.create(16, 2, false, Image.FORMAT_RGB8)
	for x in 16:
		for y in 2:
			img.set_pixel(x, y, Color.WHITE if (x + y) % 2 == 0 else paint.darkened(0.7))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(4, 1, 1)
	return m


func _particles(pos: Vector3, c: Color, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, amount)
	p.lifetime = life
	p.local_coords = false
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3(0, 0, 1)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(c.r, c.g, c.b, 0.85)
	mat.albedo_texture = Gfx.soft_dot()
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	qm.material = mat
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.mesh = qm
	pivot.add_child(p)
	return p


## Put the pilot on its own render layer so a cockpit camera can leave its
## own pilot out (other cameras still see them).
func set_pilot_layer(mask: int) -> void:
	if pilot_model:
		_set_layers(pilot_model, mask)
	# With a 3D interior, the whole outside of the craft goes on the
	# player's own layer too: from the seat the hull would only get in the
	# way (the camera sits inside it), and the interior replaces it.
	if cockpit and pivot:
		_set_layers(pivot, mask, cockpit)


static func _set_layers(n: Node, mask: int, skip: Node = null) -> void:
	if n == skip:
		return
	if n is VisualInstance3D and not n is Light3D:
		(n as VisualInstance3D).layers = mask
	for c in n.get_children():
		_set_layers(c, mask, skip)


## Show a hit: rockets and mines throw the craft up, a comet squashes it,
## a laser jolts it sideways, an EMP makes its lights flicker, a tractor beam
## pulses it green, a blocked hit flashes the shield colour.
func react(kind: String) -> void:
	var d: Array = REACT.get(kind, REACT.hazard)
	_react = kind if REACT.has(kind) else "hazard"
	_react_len = float(d[1])
	_react_t = _react_len
	flash = 1.0
	_last_flash = 1.0
	for m in _hulls:
		m.set_shader_parameter("flash_color", d[0])


func _react_tick(dt: float) -> void:
	if _react_t <= 0.0 or pivot == null:
		return
	_react_t = maxf(0.0, _react_t - dt)
	var k := 1.0 - _react_t / _react_len
	match _react:
		"rocket", "mine":
			pivot.position.y += sin(PI * clampf(k * 1.5, 0.0, 1.0)) * 1.5
			pivot.rotation.x += sin(PI * clampf(k * 1.5, 0.0, 1.0)) * 0.5
		"comet":
			var s := (1.0 - k) * (1.0 - k)
			pivot.scale = Vector3(1.0 + 0.4 * s, 1.0 - 0.5 * s, 1.0 + 0.4 * s)
		"laser":
			pivot.position.x = sin(k * 34.0) * 0.35 * (1.0 - k)
		"emp":
			flash = 0.7 if int(k * 24.0) % 2 == 0 else 0.0
		"tractor":
			flash = 0.3 + 0.25 * sin(k * 26.0)
	if _react_t <= 0.0:
		pivot.scale = Vector3.ONE
		pivot.position.x = 0.0
		flash = 0.0


## Per-frame visual state from the racer.
static func _hd_wing_mesh() -> Mesh:
	if not _wing_mesh_tried:
		_wing_mesh_tried = true
		if ResourceLoader.exists(WING_SCENE):
			var sc: PackedScene = load(WING_SCENE)
			var n := sc.instantiate()
			var mis := n.find_children("*", "MeshInstance3D", true, false)
			if not mis.is_empty():
				_wing_mesh = (mis[0] as MeshInstance3D).mesh
			n.free()
	return _wing_mesh


## Glide wings either side of the hull, folded away until the craft glides.
## Realistic sailplane wings with navigation lights when the model is in the
## game (assets/parts/wing); otherwise the translucent energy wings.
## Built after `build` so they use the hull radius.
func build_wings() -> void:
	wings = Node3D.new()
	wings.name = "Wings"
	wings.visible = false
	pivot.add_child(wings)
	_wing_mats.clear()
	_wing_edges.clear()
	_hd_wings.clear()
	_strobes.clear()
	var c := trail_color
	var hd := _hd_wing_mesh()
	for sx: float in [-1.0, 1.0]:
		if hd:
			var hw := MeshInstance3D.new()
			hw.name = "WingL" if sx < 0.0 else "WingR"
			hw.mesh = hd
			hw.position = Vector3(sx * rim_r * 0.72, 0.06, 0.2)
			hw.rotation_degrees = Vector3(0.0, sx * -28.0, sx * 8.0)
			hw.scale = Vector3(sx, 1.0, 1.0) * WING_SPAN
			wings.add_child(hw)
			_hd_wings.append(hw)
			# Navigation lights like a real aircraft: red on the left (port)
			# wingtip, green on the right (starboard), and a white strobe.
			var nav := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.016
			sm.height = 0.032
			sm.radial_segments = 8
			sm.rings = 4
			nav.mesh = sm
			nav.material_override = _glow(Color(1.0, 0.12, 0.1) if sx < 0.0 else Color(0.15, 1.0, 0.3), 4.0)
			nav.position = Vector3(0.99, 0.0, -0.05)
			nav.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hw.add_child(nav)
			var strobe := MeshInstance3D.new()
			strobe.mesh = sm
			strobe.material_override = _glow(Color(1.0, 1.0, 1.0), 6.0)
			strobe.position = Vector3(0.98, 0.0, 0.08)
			strobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hw.add_child(strobe)
			_strobes.append(strobe)
			continue
		var w := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(3.2, 1.4)
		qm.center_offset = Vector3(sx * 1.6, 0.0, 0.0)   # root at the hull, tip outward
		w.mesh = qm
		# Translucent (not additive) so the wings read against bright lava and
		# ice worlds too; the emission keeps them glowing in the dark.
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(c.r * 0.6 + 0.4, c.g * 0.6 + 0.4, c.b * 0.6 + 0.4, 0.6)
		m.disable_receive_shadows = true
		w.material_override = m
		_wing_mats.append(m)
		w.position = Vector3(sx * rim_r * 0.72, 0.08, 0.25)
		# Lay flat, sweep back, lift the tips a little.
		w.rotation_degrees = Vector3(-90.0 + sx * -8.0, sx * -28.0, sx * 10.0)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wings.add_child(w)
		# Bright leading edge.
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(3.2, 0.07, 0.08)
		edge.mesh = em
		edge.material_override = _glow(c.lerp(Color.WHITE, 0.5), 3.0)
		edge.position = Vector3(sx * 1.6, 0.0, -0.68)
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(edge)
		_wing_edges.append(edge)


## Unfold / fold the wings over about a fifth of a second.
func set_glide(on: bool, dt: float) -> void:
	if wings == null:
		return
	_glide_k = move_toward(_glide_k, 1.0 if on else 0.0, dt * 5.0)
	wings.visible = _glide_k > 0.01
	if not wings.visible:
		return
	var k := _glide_k
	if not _hd_wings.is_empty():
		# Swing out from tucked back along the hull and extend to full span.
		var kk := 1.0 - pow(1.0 - k, 3.0)
		for idx in _hd_wings.size():
			var sx := -1.0 if idx == 0 else 1.0
			var w := _hd_wings[idx]
			w.rotation_degrees.y = sx * lerpf(-85.0, -28.0, kk)
			w.scale = Vector3(sx, 1.0, 1.0) * WING_SPAN * lerpf(0.45, 1.0, kk)
		var flash := fmod(_t, 1.1) < 0.06
		for st in _strobes:
			st.visible = flash
		return
	wings.scale = Vector3(k, 1.0, 0.3 + 0.7 * k)
	var shimmer := 0.55 + 0.2 * sin(_t * 9.0)
	for m in _wing_mats:
		m.albedo_color.a = shimmer * k
	for e in _wing_edges:
		e.scale = Vector3(1.0, 1.0 + 0.5 * sin(_t * 14.0), 1.0)


func animate(dt: float, throttle: float, boosting: bool, drift_tier: int, drifting: bool, speed_ratio: float) -> void:
	_t += dt
	if spin_ring:
		spin_ring.rotate_y(dt * (3.0 + speed_ratio * 12.0))
	if spin_ring2:
		spin_ring2.rotate_y(-dt * (2.0 + speed_ratio * 8.0))
	for k in wobble.size():
		wobble[k].rotation.y = sin(_t * 5.0 + float(k) * 0.8) * (0.14 + 0.05 * float(k)) - steer * 0.12 * float(k + 1) * 0.3
	for k in flaps.size():
		var sx := -1.0 if k == 0 else 1.0
		flaps[k].rotation.z = sx * (sin(_t * (5.0 + speed_ratio * 4.0)) * 0.35 + 0.1)
	_boost_k = move_toward(_boost_k, 1.0 if boosting else (0.45 if _glide_k > 0.5 else 0.0), dt * 4.0)
	var power := 0.35 + throttle * 0.55 + _boost_k * 0.9
	var flick := 0.88 + 0.12 * sin(_t * 47.0) + 0.06 * sin(_t * 23.0)
	var wide := 1.0 + 0.3 * _boost_k
	for k in thrusters.size():
		var r := _flame_r[k]
		thrusters[k].scale = Vector3(r * wide, _flame_len[k] * power * flick * 0.5, r * wide)
	if absf(_boost_k - _last_boost) > 0.01:
		_last_boost = _boost_k
		for m in _flame_mats:
			m.set_shader_parameter("power", 0.6 + 0.6 * _boost_k)
		for m in _hulls:
			m.set_shader_parameter("chase", _boost_k)
	if breath:
		breath.visible = _boost_k > 0.05
		if breath.visible:
			var br: float = breath.get_meta("r")
			var bl: float = breath.get_meta("len")
			breath.scale = Vector3(br, bl * _boost_k * flick, br)
	if underglow:
		var pulse := 0.92 + 0.08 * sin(_t * 6.0)
		underglow.scale = Vector3.ONE * pulse * (1.0 + 0.25 * _boost_k)
	if shadow:
		shadow.visible = grounded
	# Trails and sparks only for craft near the camera; far ones cost CPU
	# particles for nothing visible.
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var fx_near := cam == null or cam.global_position.distance_squared_to(global_position) < _fx_dist * _fx_dist
	trail.emitting = speed_ratio > 0.15 and fx_near
	var on := drifting and drift_tier > 0 and fx_near
	for k in sparks.size():
		sparks[k].emitting = on
		_spark_glow[k].visible = on
		if on:
			var sc: Color = SPARK_COLORS[clampi(drift_tier - 1, 0, 2)]
			_spark_mats[k].albedo_color = sc * 1.8
			(_spark_glow[k].material_override as StandardMaterial3D).albedo_color = Color(sc.r, sc.g, sc.b, 0.5 + 0.2 * sin(_t * 30.0 + float(k)))
			_spark_glow[k].scale = Vector3.ONE * (0.6 + 0.25 * float(drift_tier))
	_react_tick(dt)
	if tech_parts:
		tech_parts.tick(dt, speed_ratio, _boost_k)
	if flash > 0.0 or _last_flash > 0.0:
		if _react_t <= 0.0 or not (_react in ["emp", "tractor"]):
			flash = maxf(0.0, flash - dt * 3.0)
		_last_flash = flash
		for m in _hulls:
			m.set_shader_parameter("flash", flash)
	if pilot_model:
		# Faces are only animated when close enough to be seen.
		var near := cam == null or cam.global_position.distance_squared_to(global_position) < _pilot_lod * _pilot_lod * 1.44
		if near or mood != pilot_model.mood:
			# Breathing, lean and brows only show up close (own pilot, rivals alongside).
			pilot_model.fine = cam == null or cam.global_position.distance_squared_to(global_position) < _pilot_lod * _pilot_lod * 0.2
			pilot_model.drift = clampf(steer * (0.6 + 0.2 * float(drift_tier)), -1.0, 1.0) if drifting else 0.0
			pilot_model.animate(dt, mood, steer, speed_ratio)

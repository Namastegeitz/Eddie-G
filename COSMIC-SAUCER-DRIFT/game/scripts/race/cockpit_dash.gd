class_name CockpitDash
extends Node3D
## The first-person dashboard: real 3D geometry round the pilot's seat, with
## emissive screens, moving controls and gloved hands, themed per craft
## (content/cockpits.json). Built inside SaucerModel's shrunk cockpit
## interior, so every size here is in "inner" units: the eye at the origin,
## -Z ahead, about one unit to the dash.
##
## Screens (one shared atlas drawn by DashScreen; the portrait has its own
## little world, PilotPortrait):
##   MAIN      speedometer, thrust ring, artificial horizon, shield and hull,
##             energy cells, drift meter, the craft's own instrument, warnings
##   TOP       lap, time, position, best lap
##   MAP       radar mini map (heading-up, or north-up in Settings)
##   PORTRAIT  the pilot's live face (a still on Low graphics)
##   COMMS     radio messages
## Controls: yoke and throttle follow the input, switches flip, backlit
## buttons and warning lamps light up (alert tone on a new warning), the
## dash lights flare on boost and the screens flicker on hits. Hull is shown
## only (it doesn't change the race): it drops on hits and scrapes and
## slowly recovers.

const THEMES_PATH := "res://content/cockpits.json"
static var _themes := {}
static var _tex_cache := {}

var theme: Dictionary
var race: Node
var racer: Racer
var qs: Dictionary
var screen_c := Color(0.3, 0.9, 1.0)
var dim_c := Color(0.62, 0.66, 0.78)
var accent := Color(0.3, 0.9, 1.0)
var glow_c := Color(0.3, 0.9, 1.0)
var north_up := false
var map_span := 110.0

# What the screens show.
var t := 0.0
var hull := 100.0
var combo := 1
var chain := 0.0
var drift_angle := 0.0
var roll := 0.0
var pitch := 0.0
var shield_max := 1.0
var warn := {"energy": false, "hull": false, "heat": false}
var comms := ""
var comms_color := Color.WHITE
var comms_t := 0.0
var comms_age := 0.0
var next_cp_pos := Vector2.ZERO
var flicker := 0.0
var alerts := 0                 # alert tones played (tests)

var _mask := 0
var _meshes: Array[GeometryInstance3D] = []
var _parts := 0                  # parts built (before baking them together)
var _atlas: SubViewport
var _screen: DashScreen
var _portrait: PilotPortrait
var _screen_mats: Array[ShaderMaterial] = []
var _holders := {}              # screen name -> Node3D
var _sizes := {}                # screen name -> Vector2
var _yoke: Node3D
var _yoke_z := 0.0
var _throttle: Node3D
var _switches: Array[Node3D] = []
var _buttons: Array[StandardMaterial3D] = []
var _lamps: Array[StandardMaterial3D] = []
var _strips: Array[StandardMaterial3D] = []
var _needles: Array[Node3D] = []
var _collectors: Array[StandardMaterial3D] = []
var _glass: ShaderMaterial
var _light: OmniLight3D
var _strip_e := 2.2
var _hz := 30.0
var _acc := 0.0
var _flare := 0.0
var _since_hit := 99.0
var _idle_t := 0.0
var _cp := -1
var _rival_cd := 0.0
var _rival_prev := INF
var _lap_seen := 1
var _tall := false
var _flicker_shown := -1.0


# ---------------------------------------------------------------- themes
static func themes() -> Dictionary:
	if _themes.is_empty():
		var f := FileAccess.open(THEMES_PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_themes = d
	return _themes


## The cockpit theme for a craft: its own, or the standard flight deck.
static func theme_for(saucer_id: String) -> Dictionary:
	var all := themes()
	var th: Variant = all.get(saucer_id, all.get("standard", {}))
	return th if th is Dictionary else {}


static func has_own_theme(saucer_id: String) -> bool:
	return themes().has(saucer_id) and saucer_id != "standard"


# ---------------------------------------------------------------- setup
func setup(p_race: Node, p_racer: Racer, p_theme: Dictionary, mask: int) -> void:
	name = "CockpitDash"
	race = p_race
	racer = p_racer
	theme = p_theme
	_mask = mask
	qs = Gfx.q()
	_hz = float(qs.get("dash_hz", 30.0))
	accent = Color(String(theme.get("accent", "#4fd8ff")))
	glow_c = Color(String(theme.get("glow", "#4fd8ff")))
	screen_c = Color(String(theme.get("screen", "#4fd8ff")))
	dim_c = screen_c.lerp(Color(0.7, 0.7, 0.8), 0.55)
	north_up = bool(Save.setting("map_north_up"))
	_build_atlas()
	_build_body()
	_build_screens()
	_build_controls()
	_build_hands()
	_bake_static(self)
	if bool(qs.get("canopy", true)):
		_build_glass()
	_light = OmniLight3D.new()
	_light.position = Vector3(0, -0.3, -0.7)
	_light.omni_range = 1.4
	_light.light_color = glow_c
	_light.light_energy = 0.5
	_light.light_cull_mask = _mask
	_light.shadow_enabled = false
	add_child(_light)
	set_layer(mask)
	_layout()
	racer.event.connect(_on_event)
	_say("%s online. Systems green." % String(theme.get("name", "Flight deck")), UiKit.GREEN)


## Show the dash to one camera's cockpit layer (0 hides it).
func set_layer(mask: int) -> void:
	_mask = mask
	for g in _meshes:
		g.layers = mask
	if _light:
		_light.light_cull_mask = mask
		_light.visible = mask != 0


# ---------------------------------------------------------------- materials
func _col(key: String, fallback: String) -> Color:
	return Color(String(theme.get(key, fallback)))


static func _mat(c: Color, rough := 0.5, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _panel_mat() -> StandardMaterial3D:
	var m := _mat(_col("panel", "#1a1d26"), float(theme.get("roughness", 0.55)), float(theme.get("metallic", 0.4)))
	var kind := String(theme.get("pattern", "plain"))
	if kind in ["scales", "hex", "stealth"]:
		var tx := pattern_textures(kind, int(qs.get("tex", 128)))
		m.albedo_texture = tx[0]
		m.normal_enabled = true
		m.normal_texture = tx[1]
		m.normal_scale = 1.0
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE * (5.0 if kind != "stealth" else 1.6)
	return m


## Panel detail made in code, cached for the session: [albedo, normal map].
## scales: overlapping dragon scales; hex: industrial hex plates; stealth:
## angular panel seams.
static func pattern_textures(kind: String, px: int) -> Array:
	var key := "%s|%d" % [kind, px]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w := px
	var h := px if kind != "hex" else int(round(px * 0.8660254))
	var hgt := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var alb := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for y in h:
		for x in w:
			var v := 1.0
			var a := 1.0
			match kind:
				"scales":
					var s := float(px) / 8.0
					var best := -1.0
					var j0 := int(floor(float(y) / (s * 0.5)))
					for j in range(j0 - 2, j0 + 1):
						var cy := float(j) * s * 0.5
						var off := s * 0.5 if posmod(j, 2) == 1 else 0.0
						var i := roundf((float(x) - off) / s)
						var cx := i * s + off
						var dx := wrapf(float(x) - cx, -w * 0.5, w * 0.5)
						var dy := wrapf(float(y) - cy, -h * 0.5, h * 0.5)
						var d := Vector2(dx, dy * 1.15).length() / (s * 0.62)
						if d < 1.0 and dy >= -s * 0.1:
							best = d
					if best < 0.0:
						best = 0.95
					v = 1.0 - best * best
					a = 0.55 + 0.45 * v
					if best > 0.86:
						a *= 0.55
				"hex":
					var unit := float(px) / 4.0
					var p := Vector2(x, y) / unit
					var r := Vector2(1.0, 1.7320508)
					var ga := Vector2(fposmod(p.x, r.x), fposmod(p.y, r.y)) - r * 0.5
					var pb := p - r * 0.5
					var gb := Vector2(fposmod(pb.x, r.x), fposmod(pb.y, r.y)) - r * 0.5
					var g := ga if ga.length_squared() < gb.length_squared() else gb
					var ag := g.abs()
					var hd := maxf(ag.dot(Vector2(1.0, 1.7320508).normalized()), ag.x)
					var edge := 0.5 - hd
					v = clampf(edge * 14.0, 0.0, 1.0)
					var cell := p - g
					var tone := 0.82 + 0.12 * fposmod(sin(cell.x * 12.9898 + cell.y * 78.233) * 43758.5453, 1.0)
					a = tone * (0.35 if edge < 0.025 else 1.0)
					# a bolt in each plate
					if g.length() < 0.07:
						v = 1.0 - g.length() / 0.07 * 0.3
						a = 0.6
				"stealth":
					var u := float(x) / w
					var q := float(y) / h
					var s1 := absf(fposmod(u * 2.0 + q * 1.0, 1.0) - 0.5)
					var s2 := absf(fposmod(q * 3.0, 1.0) - 0.5)
					var seam := minf(0.5 - s1, 0.5 - s2)
					v = clampf(seam * 40.0, 0.0, 1.0)
					a = (0.9 + 0.1 * rng.randf()) * (0.45 if seam < 0.012 else 1.0)
			hgt.set_pixel(x, y, Color(v, v, v))
			alb.set_pixel(x, y, Color(a, a, a))
	var nrm := hgt.duplicate() as Image
	nrm.bump_map_to_normal_map(4.0 if kind != "stealth" else 2.0)
	alb.generate_mipmaps()
	nrm.generate_mipmaps()
	var out := [ImageTexture.create_from_image(alb), ImageTexture.create_from_image(nrm)]
	_tex_cache[key] = out
	return out


# ---------------------------------------------------------------- geometry helpers
func _mi(mesh: Mesh, mat: Material, xf: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = _mask
	(parent if parent else self).add_child(mi)
	_meshes.append(mi)
	_parts += 1
	return mi


## Bakes the parts that never move relative to one another into one mesh
## per node, one surface per distinct material: far fewer draw calls (phones).
## Animated materials (strips, buttons, lamps, collectors) keep their own
## surface; moving parts (yoke, hands, throttle, switches, needles) are baked
## under their own node, so they still move.
func _bake_static(n: Node3D) -> void:
	for c in n.get_children():
		if c is Node3D and not c is GeometryInstance3D and not _holders.values().has(c):
			_bake_static(c)
	var parts: Array[MeshInstance3D] = []
	for c in n.get_children():
		if c is MeshInstance3D and c.name != "Canopy" and (c as MeshInstance3D).material_override != null:
			parts.append(c)
	if parts.size() < 2:
		return
	var live := {}
	for arr: Array in [_strips, _buttons, _lamps, _collectors]:
		for m in arr:
			live[m] = true
	var same := {}
	var merger := MeshKit.Merger.new()
	for mi in parts:
		var m: Material = mi.material_override
		if not live.has(m) and m is StandardMaterial3D:
			var k := _mat_key(m as StandardMaterial3D)
			if same.has(k):
				m = same[k]
			else:
				same[k] = m
		merger.add(mi.mesh, m, mi.transform)
		_meshes.erase(mi)
		n.remove_child(mi)
		mi.free()
	var baked := MeshInstance3D.new()
	baked.name = "Baked"
	baked.mesh = merger.commit()
	baked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	baked.layers = _mask
	n.add_child(baked)
	_meshes.append(baked)


static func _mat_key(m: StandardMaterial3D) -> String:
	return "%s|%f|%f|%s|%s|%f|%s|%s|%s|%s" % [m.albedo_color, m.roughness, m.metallic, m.emission_enabled, m.emission,
		m.emission_energy_multiplier, m.albedo_texture, m.normal_texture, m.uv1_triplanar, m.uv1_scale]


func _box(at: Vector3, sz: Vector3, mat: Material, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	return _mi(b, mat, Transform3D(Basis.from_euler(rot * (PI / 180.0)), at), parent)


func _bar(a: Vector3, b: Vector3, thick: float, mat: Material, parent: Node3D = null, round_bar := false) -> MeshInstance3D:
	var len := a.distance_to(b)
	var mesh: Mesh
	if round_bar:
		var cm := CylinderMesh.new()
		cm.top_radius = thick * 0.5
		cm.bottom_radius = thick * 0.5
		cm.height = len
		cm.radial_segments = 10
		cm.rings = 1
		mesh = cm
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(thick, thick, len)
		mesh = bm
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var basis := Basis.looking_at(dir, up)
	if round_bar:
		basis = basis * Basis.from_euler(Vector3(PI * 0.5, 0, 0))
	return _mi(mesh, mat, Transform3D(basis, (a + b) * 0.5), parent)


func _blob(at: Vector3, sz: Vector3, mat: Material, parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	return _mi(MeshKit.blob(sz, 1.0, 1.0, 12, 8), mat, Transform3D(Basis.from_euler(rot * (PI / 180.0)), at), parent)


# ---------------------------------------------------------------- screens
func _build_atlas() -> void:
	var px := int(qs.get("dash_px", 768))
	_atlas = SubViewport.new()
	_atlas.name = "DashAtlas"
	_atlas.size = Vector2i(px, px >> 1)
	_atlas.transparent_bg = false
	_atlas.disable_3d = true
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_atlas)
	_screen = DashScreen.new()
	_screen.size = Vector2(_atlas.size)
	_screen.setup(self)
	_atlas.add_child(_screen)
	_build_portrait()


func _build_portrait() -> void:
	_portrait = PilotPortrait.new()
	_portrait.name = "PortraitView"
	add_child(_portrait)
	_portrait.setup(racer, int(qs.get("portrait_px", 128)), bool(qs.get("portrait_live", true)), minf(_hz, 30.0))


func _build_screens() -> void:
	var dark := _mat(Color(0.03, 0.035, 0.045), 0.35, 0.6)
	var trim := _mat(_col("metal", "#3a3f4c"), 0.3, 0.8)
	var specs := {
		"main": [Vector2(0.5, 0.25), DashScreen.R_MAIN],
		"top": [Vector2(0.4, 0.08), DashScreen.R_TOP],
		"map": [Vector2(0.27, 0.27), DashScreen.R_MAP],
		"comms": [Vector2(0.3, 0.1), DashScreen.R_COMMS],
		"portrait": [Vector2(0.2, 0.2), Rect2()],
	}
	for key: String in specs:
		var sz: Vector2 = specs[key][0]
		var holder := Node3D.new()
		holder.name = "Screen_" + key
		add_child(holder)
		_holders[key] = holder
		_sizes[key] = sz
		# bezel: a dark frame with a thin metal rim
		_box(Vector3(0, 0, -0.018), Vector3(sz.x + 0.03, sz.y + 0.03, 0.03), dark, Vector3.ZERO, holder)
		_box(Vector3(0, -sz.y * 0.5 - 0.016, -0.004), Vector3(sz.x + 0.034, 0.006, 0.012), trim, Vector3.ZERO, holder)
		var q := QuadMesh.new()
		q.size = sz
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/dash_screen.gdshader")
		m.set_shader_parameter("tint", screen_c)
		if key == "portrait":
			m.set_shader_parameter("screen_tex", _portrait.get_texture())
			m.set_shader_parameter("holo", 1.0)
			m.set_shader_parameter("energy", 1.15)
		else:
			var r: Rect2 = specs[key][1]
			m.set_shader_parameter("screen_tex", _atlas.get_texture())
			m.set_shader_parameter("uv_rect", Vector4(r.position.x / DashScreen.DESIGN.x, r.position.y / DashScreen.DESIGN.y,
				r.size.x / DashScreen.DESIGN.x, r.size.y / DashScreen.DESIGN.y))
		var mi := _mi(q, m, Transform3D.IDENTITY, holder)
		mi.name = "Glass"
		_screen_mats.append(m)
	# The pilot's name under the portrait.
	var lbl := Label3D.new()
	lbl.text = racer.display_name.to_upper()
	lbl.font = UiKit.bold()
	lbl.font_size = 48
	lbl.pixel_size = 0.0006
	lbl.modulate = screen_c.lightened(0.3)
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.no_depth_test = false
	lbl.position = Vector3(0, -0.118, 0.002)
	lbl.layers = _mask
	_holders.portrait.add_child(lbl)
	_meshes.append(lbl)


## Place the screens facing the eye. Tall screens (phones held upright) see
## less to the sides: the side screens move in and the dash tilts up a little.
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size if get_viewport() else Vector2(16, 9)
	_tall = vs.y > vs.x
	# Side screens stay inside the canopy sills (narrower over the console).
	var sx := 0.43 if bool(theme.get("console", false)) else 0.52
	var sk := 0.9 if bool(theme.get("console", false)) else 1.0
	var spots := {
		"main": [Vector3(0, -0.47, -0.86), 1.0],
		"top": [Vector3(0, -0.30, -1.0), 1.0],
		"map": [Vector3(-sx, -0.45, -0.82), sk],
		"portrait": [Vector3(sx - 0.02, -0.4, -0.84), sk],
		"comms": [Vector3(sx, -0.555 - (1.0 - sk) * 0.2, -0.8), sk * 0.95],
	}
	if _tall:
		spots.map = [Vector3(-0.37, -0.43, -0.84), 0.66]
		spots.portrait = [Vector3(0.37, -0.40, -0.86), 0.62]
		spots.comms = [Vector3(0.37, -0.5, -0.83), 0.6]
		rotation.x = deg_to_rad(7.0)
	else:
		rotation.x = 0.0
	for key: String in _holders:
		var p: Vector3 = spots[key][0]
		var k: float = spots[key][1]
		var h: Node3D = _holders[key]
		h.transform = Transform3D(Basis.looking_at(p.normalized(), Vector3.UP).scaled(Vector3.ONE * k), p)


# ---------------------------------------------------------------- body
func _build_body() -> void:
	var panel := _panel_mat()
	var metal := _mat(_col("metal", "#3a3f4c"), 0.35, 0.8)
	var trim := _mat(accent, 0.3, 0.7)
	var strip := _mat(glow_c, 0.4, 0.0, _strip_e)
	_strips.append(strip)
	var kind := String(theme.get("pattern", "plain"))
	if not bool(theme.get("console", false)):
		# Main dash: a wide cowl under the windscreen, lit along its lip.
		# (Its front face sits behind the screens, which lean back toward the eye.)
		_box(Vector3(0, -0.6, -1.22), Vector3(2.4, 0.36, 0.5), panel)
		_box(Vector3(0, -0.425, -0.975), Vector3(2.1, 0.03, 0.045), trim)
		_box(Vector3(-0.66, -0.45, -0.955), Vector3(0.75, 0.012, 0.012), strip)
		_box(Vector3(0.66, -0.45, -0.955), Vector3(0.75, 0.012, 0.012), strip)
		# Knee consoles left and right (throttle and switch panel on top).
		for sx: float in [-1.0, 1.0]:
			_box(Vector3(sx * 0.8, -0.74, -0.7), Vector3(0.56, 0.32, 0.6), panel)
			_box(Vector3(sx * 0.8, -0.578, -0.7), Vector3(0.5, 0.012, 0.52), metal)
	else:
		# Over the shared Meshy console: an instrument binnacle for the screens.
		_box(Vector3(0, -0.56, -0.98), Vector3(0.66, 0.2, 0.2), panel)
		_box(Vector3(0, -0.455, -0.9), Vector3(0.6, 0.012, 0.012), strip)
	# Top strip stand.
	_box(Vector3(0, -0.345, -1.02), Vector3(0.46, 0.04, 0.1), metal)
	match kind:
		"ribs":
			# Solar sail: gold ribs fanning across a white dash, like sail battens.
			var gold := _mat(Color(1.0, 0.82, 0.38), 0.22, 1.0)
			for k in 9:
				var x := (float(k) - 4.0) / 4.0
				_bar(Vector3(x * 0.32, -0.396, -0.9), Vector3(x * 1.05, -0.396, -1.34), 0.014, gold)
			_box(Vector3(0, -0.398, -1.36), Vector3(2.2, 0.012, 0.02), gold)
			# two real tension gauges with needles
			for sx: float in [-1.0, 1.0]:
				var g := Node3D.new()
				var at := Vector3(sx * 0.33, -0.37, -0.95)
				g.transform = Transform3D(Basis.looking_at(at.normalized(), Vector3.UP), at)
				add_child(g)
				var cm := CylinderMesh.new()
				cm.top_radius = 0.045
				cm.bottom_radius = 0.05
				cm.height = 0.02
				cm.radial_segments = 20
				_mi(cm, gold, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3(0, 0, -0.01)), g)
				var face := CylinderMesh.new()
				face.top_radius = 0.039
				face.bottom_radius = 0.039
				face.height = 0.004
				face.radial_segments = 20
				_mi(face, _mat(Color(0.98, 0.95, 0.86), 0.5, 0.0, 0.4), Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3(0, 0, 0.001)), g)
				var needle := Node3D.new()
				needle.position = Vector3(0, 0, 0.005)
				g.add_child(needle)
				_box(Vector3(0, 0.016, 0), Vector3(0.004, 0.034, 0.002), _mat(Color(0.8, 0.1, 0.05), 0.4), Vector3.ZERO, needle)
				_needles.append(needle)
		"stealth":
			# Phantom: angular dark plates and pulsing blue seams.
			var plate := _mat(Color(0.05, 0.06, 0.09), 0.75, 0.3)
			for sx: float in [-1.0, 1.0]:
				_box(Vector3(sx * 0.62, -0.385, -1.05), Vector3(0.5, 0.02, 0.36), plate, Vector3(0, sx * -18.0, sx * 4.0))
				_bar(Vector3(sx * 0.32, -0.372, -0.9), Vector3(sx * 0.95, -0.372, -1.25), 0.01, strip)
				_bar(Vector3(sx * 0.95, -0.38, -0.9), Vector3(sx * 0.6, -0.38, -1.3), 0.008, strip)
		"scales":
			# Dragon: ridged horns along the dash lip and glowing seams.
			var horn := _mat(Color(0.18, 0.04, 0.03), 0.35, 0.5)
			for k in 7:
				var x := (float(k) - 3.0) * 0.3
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.035
				cm.height = 0.12
				cm.radial_segments = 8
				_mi(cm, horn, Transform3D(Basis.from_euler(Vector3(-0.9, 0, 0)), Vector3(x, -0.37, -1.1)))
			_box(Vector3(0, -0.4, -1.3), Vector3(2.2, 0.01, 0.012), strip)
		"hex":
			# Dyson: bolted industrial plates and a row of collector lamps.
			var bolt := _mat(Color(0.55, 0.52, 0.48), 0.3, 1.0)
			for k in 10:
				var x := (float(k) - 4.5) * 0.22
				var cm := CylinderMesh.new()
				cm.top_radius = 0.012
				cm.bottom_radius = 0.012
				cm.height = 0.012
				cm.radial_segments = 6
				_mi(cm, bolt, Transform3D(Basis.IDENTITY, Vector3(x, -0.396, -0.92)))
			# collector lamps left of the top strip (warning lamps are on the right)
			for k in 6:
				var lamp := _mat(Color(1.0, 0.55, 0.12), 0.4, 0.0, 0.3)
				_collectors.append(lamp)
				_box(Vector3(-0.27 - float(k) * 0.045, -0.31, -1.0), Vector3(0.032, 0.024, 0.012), lamp)
			_box(Vector3(0, -0.4, -1.3), Vector3(2.2, 0.014, 0.014), strip)


# ---------------------------------------------------------------- controls
func _build_controls() -> void:
	var metal := _mat(_col("metal", "#3a3f4c"), 0.35, 0.85)
	var dark := _mat(Color(0.05, 0.05, 0.06), 0.6, 0.3)
	var grip_c := _col("warm", "#ffd24a") if String(theme.get("pattern", "")) == "ribs" else Color(0.08, 0.08, 0.09)
	var grip := _mat(grip_c, 0.75, 0.0)
	var trim := _mat(accent, 0.3, 0.7)
	var kind := String(theme.get("pattern", "plain"))
	# Yoke.
	_yoke = Node3D.new()
	_yoke.name = "Yoke"
	_yoke_z = -0.74
	_yoke.position = Vector3(0, -0.62, _yoke_z)
	add_child(_yoke)
	_bar(Vector3(0, -0.02, 0.0), Vector3(0, -0.2, -0.32), 0.05, dark, _yoke, true)
	_box(Vector3(0, 0.0, 0.0), Vector3(0.13, 0.07, 0.07), metal, Vector3.ZERO, _yoke)
	_box(Vector3(0, 0.0, 0.037), Vector3(0.05, 0.03, 0.004), _mat(accent, 0.3, 0.0, 2.0), Vector3.ZERO, _yoke)
	var ends: Array[Vector3] = []
	match kind:
		"stealth":
			for sx: float in [-1.0, 1.0]:
				_bar(Vector3(sx * 0.06, 0.0, 0), Vector3(sx * 0.18, 0.05, 0), 0.03, metal, _yoke)
				_bar(Vector3(sx * 0.18, 0.05, 0), Vector3(sx * 0.3, 0.0, 0), 0.03, metal, _yoke)
				_bar(Vector3(sx * 0.07, 0.016, 0.017), Vector3(sx * 0.28, 0.016, 0.017), 0.006, _strips[0], _yoke)
				ends.append(Vector3(sx * 0.3, 0.0, 0))
		"scales":
			for sx: float in [-1.0, 1.0]:
				_bar(Vector3(sx * 0.06, 0.0, 0), Vector3(sx * 0.29, 0.02, 0), 0.035, metal, _yoke)
				# horn tips curling out past the grips
				_bar(Vector3(sx * 0.29, 0.13, 0), Vector3(sx * 0.37, 0.2, 0.02), 0.02, trim, _yoke)
				ends.append(Vector3(sx * 0.29, 0.02, 0))
		"hex":
			for sx: float in [-1.0, 1.0]:
				_bar(Vector3(sx * 0.06, 0.0, 0), Vector3(sx * 0.3, 0.0, 0), 0.055, metal, _yoke)
				_box(Vector3(sx * 0.2, 0.0, 0.03), Vector3(0.06, 0.04, 0.006), _mat(Color(1.0, 0.6, 0.1), 0.4, 0.0, 1.2), Vector3.ZERO, _yoke)
				ends.append(Vector3(sx * 0.3, 0.0, 0))
		_:
			for sx: float in [-1.0, 1.0]:
				_bar(Vector3(sx * 0.06, 0.0, 0), Vector3(sx * 0.3, 0.02, 0), 0.03, trim if kind == "ribs" else metal, _yoke)
				ends.append(Vector3(sx * 0.3, 0.02, 0))
	for e in ends:
		var sx := signf(e.x)
		var thick := 0.06 if kind == "hex" else 0.045
		_bar(e, e + Vector3(sx * 0.02, 0.12, 0.015), thick, grip, _yoke, true)
		# thumb button on top of each grip, backlit
		var b := _mat(accent, 0.3, 0.0, 1.6)
		_buttons.append(b)
		_box(e + Vector3(sx * 0.022, 0.135, 0.016), Vector3(0.022, 0.01, 0.022), b, Vector3.ZERO, _yoke)
	_yoke.set_meta("grips", ends)
	# Throttle lever on the right knee console.
	var base := Vector3(0.6, -0.6, -0.74)
	_box(base, Vector3(0.12, 0.04, 0.2), dark)
	_box(base + Vector3(0.0, 0.021, 0.0), Vector3(0.02, 0.004, 0.17), _mat(accent, 0.4, 0.0, 1.0))
	_throttle = Node3D.new()
	_throttle.name = "Throttle"
	_throttle.position = base + Vector3(0, 0.02, 0)
	add_child(_throttle)
	_bar(Vector3.ZERO, Vector3(0, 0.15, 0), 0.022, metal, _throttle, true)
	_blob(Vector3(0, 0.165, 0), Vector3(0.035, 0.028, 0.045), grip, _throttle)
	_box(Vector3(0, 0.19, -0.01), Vector3(0.02, 0.008, 0.02), _mat(UiKit.PINK, 0.3, 0.0, 1.8), Vector3.ZERO, _throttle)
	# Toggle switches and backlit buttons on the left knee console.
	var sw_base := Vector3(-0.66, -0.575, -0.78)
	for k in 5:
		var at := sw_base + Vector3(float(k) * 0.06, 0, 0)
		_box(at, Vector3(0.04, 0.012, 0.05), dark)
		var sw := Node3D.new()
		sw.position = at + Vector3(0, 0.006, 0)
		add_child(sw)
		_bar(Vector3.ZERO, Vector3(0, 0.04, 0), 0.008, metal, sw, true)
		_blob(Vector3(0, 0.042, 0), Vector3.ONE * 0.008, metal, sw)
		sw.rotation.x = -0.45
		_switches.append(sw)
	for k in 6:
		var b := _mat(accent if k % 2 == 0 else _col("warm", "#ffd24a"), 0.3, 0.0, 0.6)
		_buttons.append(b)
		_box(Vector3(-0.67 + float(k % 3) * 0.075, -0.57, -0.62 + floorf(float(k) / 3.0) * 0.06), Vector3(0.05, 0.016, 0.04), b)
	# Warning lamps beside the top strip: energy, hull, heat.
	for k in 3:
		var lamp := _mat(Color(0.35, 0.05, 0.03), 0.3, 0.0, 0.2)
		_lamps.append(lamp)
		_box(Vector3(0.27 + float(k) * 0.045, -0.31, -1.0), Vector3(0.032, 0.024, 0.012), lamp)
	# A row of backlit buttons on the dash lip between the screens.
	for k in 6:
		var b := _mat(accent, 0.3, 0.0, 0.5)
		_buttons.append(b)
		_box(Vector3(-0.15 + float(k) * 0.06, -0.373, -0.965), Vector3(0.04, 0.012, 0.022), b)


## Gloved hands on the yoke grips (they move with it) in the pilot's suit.
func _build_hands() -> void:
	var look: Dictionary = racer.pilot.get("look", PilotModel.LOOKS.get(String(racer.pilot.get("id", "")), {}))
	var suit_c: Color = look.get("suit", Color(0.3, 0.35, 0.5))
	var trim_c: Color = look.get("trim", accent)
	var robot := bool(look.get("robot", false))
	var glove := _mat(Color(0.93, 0.93, 0.96) if not robot else Color(0.55, 0.58, 0.65), 0.6 if not robot else 0.3, 0.0 if not robot else 0.85)
	var sleeve := _mat(suit_c, 0.65)
	var cuff := _mat(trim_c, 0.4, 0.2, 0.3)
	var ends: Array = _yoke.get_meta("grips", [])
	for e: Vector3 in ends:
		var sx := signf(e.x)
		var g := e + Vector3(sx * 0.01, 0.06, 0.008)
		var hand := Node3D.new()
		hand.position = g
		_yoke.add_child(hand)
		# fingers wrapped round the front of the grip, palm behind, thumb on top
		_blob(Vector3(0, 0, -0.022), Vector3(0.042, 0.06, 0.028), glove, hand)
		_blob(Vector3(sx * 0.012, 0.0, 0.02), Vector3(0.045, 0.058, 0.035), glove, hand)
		_blob(Vector3(-sx * 0.03, 0.05, 0.0), Vector3(0.016, 0.03, 0.016), glove, hand, Vector3(0, 0, sx * 30.0))
		for k in 4:
			_box(Vector3(0, 0.04 - float(k) * 0.026, -0.044), Vector3(0.036, 0.004, 0.006), _mat(Color(0.7, 0.7, 0.74), 0.7), Vector3.ZERO, hand)
		_bar(Vector3(0, -0.02, 0.04), Vector3(0, -0.02, 0.07), 0.07, cuff, hand, true)
		# sleeve back toward the pilot's shoulder
		_bar(Vector3(0, -0.03, 0.06), Vector3(sx * 0.1, -0.3, 0.5), 0.085, sleeve, hand, true)


func _build_glass() -> void:
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://shaders/canopy_glass.gdshader")
	_glass.set_shader_parameter("dash_tint", glow_c)
	var q := QuadMesh.new()
	q.size = Vector2(4.8, 3.4)
	var mi := _mi(q, _glass, Transform3D(Basis.IDENTITY, Vector3(0, 0.15, -1.5)))
	mi.name = "Canopy"
	mi.sorting_offset = -1.0


# ---------------------------------------------------------------- live
func _say(text: String, col: Color) -> void:
	comms = text
	comms_color = col
	comms_t = 3.6
	comms_age = 0.0


func _alert(text: String) -> void:
	alerts += 1
	Audio.play("alarm", -15.0, 1.35)
	_say(text, UiKit.RED)


func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"hit":
			hull = maxf(0.0, hull - 18.0)
			_since_hit = 0.0
			flicker = 1.0
			_break_chain()
			_say("Hull breach! Hold her steady", UiKit.RED)
		"wall":
			var into := float(d.get("impact", 8.0))
			hull = maxf(0.0, hull - clampf((into - 6.0) * 0.5, 1.0, 14.0))
			_since_hit = 0.0
			flicker = maxf(flicker, clampf((into - 6.0) / 20.0, 0.25, 0.8))
			_break_chain()
		"blocked":
			flicker = maxf(flicker, 0.4)
			_say("Shield held", Color(0.4, 0.85, 1.0))
		"drift_boost":
			combo = mini(combo + 1, 9)
			_flare = 1.0
			if int(d.get("tier", 1)) >= 3:
				_say("Purple boost! Combo x%d" % combo, Color(0.85, 0.6, 1.0))
		"start_boost":
			_flare = 1.0
			_say("Rocket start! Clean launch", UiKit.GOLD)
		"emergency":
			_say("Core empty - find an energy pod", UiKit.RED)
		"recharged":
			_say("Core recharged", UiKit.GREEN)
		"rocket_lock":
			_say("Missile lock on us!", UiKit.RED)
		"near_miss":
			_say("Close one! +energy", Color(0.4, 0.95, 1.0))
		"slipstream":
			_say("In the slipstream", Color(0.4, 0.95, 1.0))
		"wonder":
			_flare = 1.0
			if racer.wonder:
				_say(String(racer.wonder.def.get("name", "Wonder")) + " engaged", racer.wonder.color.lightened(0.2))
		"respawn":
			_say("Rescue beam - back on the road", dim_c)


func _break_chain() -> void:
	if chain > 200.0:
		_say("Chain broken at %s" % UiKit.num(int(chain)), UiKit.GOLD)
	combo = 1
	chain = 0.0


func _shown() -> bool:
	return race != null and race.has_method("cockpit_on") and race.cockpit_on(racer) and _mask != 0 and not racer.finished


func _process(dt: float) -> void:
	if racer == null or not is_instance_valid(racer):
		return
	t += dt
	_state(dt)
	if not _shown():
		return
	_animate(dt)
	_acc += dt
	if _acc >= 1.0 / _hz:
		_acc = 0.0
		_screen.queue_redraw()
		_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	_portrait.tick(dt)
	var vs := get_viewport().get_visible_rect().size
	if (vs.y > vs.x) != _tall:
		_layout()


## Numbers for the screens (kept up to date even out of the cockpit, so the
## dash is right the moment you switch to it).
func _state(dt: float) -> void:
	var m := racer.model
	var yaw := wrapf(m.pivot.rotation.y, -PI, PI) if m and m.pivot else 0.0
	drift_angle = lerpf(drift_angle, rad_to_deg(yaw) * (1.0 if racer.drift_dir != 0 else 0.4), 1.0 - exp(-10.0 * dt))
	roll = lerpf(roll, -(racer.in_steer * 0.07 + float(racer.drift_dir) * 0.05) * 3.0 + (wrapf(m.pivot.rotation.z, -PI, PI) if m and m.pivot else 0.0), 1.0 - exp(-6.0 * dt))
	pitch = lerpf(pitch, asin(clampf(racer.heading.y, -1.0, 1.0)), 1.0 - exp(-6.0 * dt))
	if racer.shield_time > shield_max or racer.shield_time <= 0.0:
		shield_max = maxf(racer.shield_time, 1.0)
	# Hull recovers slowly once out of trouble.
	_since_hit += dt
	if _since_hit > 4.0:
		hull = minf(100.0, hull + 3.0 * dt)
	# Drift chain: score grows while sliding, multiplied by the combo.
	if racer.drift_dir != 0 and racer.grounded:
		_idle_t = 0.0
		chain += maxf(racer.fwd_speed, 0.0) * dt * float(combo) * 0.5
	else:
		_idle_t += dt
		if _idle_t > 2.5 and (combo > 1 or chain > 0.0):
			if chain > 500.0:
				_say("Chain banked: %s" % UiKit.num(int(chain)), UiKit.GOLD)
			combo = 1
			chain = 0.0
	# Warnings, with an alert tone when one comes on.
	var emax := float(racer.T.energy_max)
	var w_energy := racer.emergency or racer.energy < emax * 0.2
	var w_hull := hull < 30.0
	var w_heat := racer.wonder != null and (racer.wonder.heat > 75.0 or racer.wonder.burnout > 0.0)
	if racer.race and bool(racer.race.get("racing")):
		if w_energy and not warn.energy:
			_alert("Warning: core energy low")
		if w_hull and not warn.hull:
			_alert("Warning: hull integrity low")
		if w_heat and not warn.heat:
			_alert("Warning: overheating")
	warn = {"energy": w_energy, "hull": w_hull, "heat": w_heat}
	# Checkpoints: four per lap (the last is the line).
	var L: float = race.td.main.length
	var along := fposmod(racer.race_dist, L)
	var cp := int(floor(along / (L * 0.25)))
	if _cp >= 0 and cp != _cp and racer.race_dist > 0.0 and cp != 0:
		_say("Checkpoint %d cleared" % cp, UiKit.GREEN)
	_cp = cp
	var nxt: Vector3 = race.td.main.point_at(fposmod(float(cp + 1) * L * 0.25, L))
	next_cp_pos = Vector2(nxt.x, nxt.z)
	# Laps.
	if racer.lap != _lap_seen:
		_lap_seen = racer.lap
		var laps: int = race.td.laps
		if racer.lap == laps:
			_say("Final lap - bring it home", UiKit.GOLD)
		elif racer.lap > laps:
			_say("Race complete: %s" % UiKit.ordinal(racer.place), UiKit.GOLD)
		else:
			_say("Lap %d" % racer.lap, screen_c)
	# Rival closing: the racer one place behind, inside 30 m and gaining.
	_rival_cd = maxf(0.0, _rival_cd - dt)
	var behind: Racer = null
	for o: Racer in race.racers:
		if o.place == racer.place + 1:
			behind = o
	if behind and not racer.finished:
		var gap := racer.race_dist - behind.race_dist
		if gap < 30.0 and gap > 0.0 and gap < _rival_prev - 0.5 and _rival_cd <= 0.0:
			_rival_cd = 12.0
			_say("Rival closing: %s" % behind.display_name, UiKit.PINK)
		_rival_prev = lerpf(_rival_prev, gap, 1.0 - exp(-1.0 * dt)) if _rival_prev < INF else gap
	if comms_t > 0.0:
		comms_t -= dt
		comms_age += dt
	flicker = maxf(0.0, flicker - dt * 2.2)
	_flare = maxf(0.0, _flare - dt * 1.5)


## Controls, lights and screens.
func _animate(dt: float) -> void:
	var steer := racer.in_steer
	var thr := racer.in_throttle
	var brk := racer.in_brake
	if _yoke:
		_yoke.rotation.z = lerpf(_yoke.rotation.z, -steer * 0.5, 1.0 - exp(-14.0 * dt))
		_yoke.rotation.x = lerpf(_yoke.rotation.x, (brk * 0.12 - thr * 0.05), 1.0 - exp(-8.0 * dt))
		_yoke.position.z = lerpf(_yoke.position.z, _yoke_z + brk * 0.03 - thr * 0.015, 1.0 - exp(-8.0 * dt))
	if _throttle:
		var want := lerpf(0.55, -0.45, clampf(thr, 0.0, 1.0)) + brk * 0.3
		_throttle.rotation.x = lerpf(_throttle.rotation.x, want, 1.0 - exp(-10.0 * dt))
	var boosting := racer.boost_time > 0.0
	var states := [boosting, racer.shield_time > 0.0, racer.item != "", racer.gliding, racer.drift_dir != 0]
	for k in _switches.size():
		var on: bool = states[k % states.size()]
		_switches[k].rotation.x = lerpf(_switches[k].rotation.x, 0.45 if on else -0.45, 1.0 - exp(-20.0 * dt))
	if boosting:
		_flare = maxf(_flare, 0.7)
	# Backlit buttons: a slow chase, brighter on boost and while drifting.
	for k in _buttons.size():
		var phase := 0.5 + 0.5 * sin(t * 3.0 - float(k) * 0.7)
		_buttons[k].emission_energy_multiplier = 0.35 + phase * 0.5 + _flare * 1.5 + (0.6 if racer.drift_tier > 0 else 0.0)
	# Warning lamps blink red.
	var blink := int(t * 3.0) % 2 == 0
	var keys := ["energy", "hull", "heat"]
	for k in _lamps.size():
		var on: bool = warn[keys[k]]
		_lamps[k].emission = Color(1.0, 0.18, 0.08) if on else Color(0.35, 0.05, 0.03)
		_lamps[k].emission_energy_multiplier = (3.0 if blink else 0.6) if on else 0.15
	# Accent strips: flare on boost; the Phantom's pulse like a pulsar.
	var pulse := 1.0
	if bool(theme.get("pulse", false)):
		pulse = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(t * TAU * 1.1), 3.0)
	for s in _strips:
		s.emission_energy_multiplier = _strip_e * pulse * (1.0 + _flare * 1.6)
	if _light:
		_light.light_energy = 0.45 + _flare * 1.8
	if not _needles.is_empty():
		var ratio := clampf(racer.fwd_speed / maxf(racer.max_speed, 1.0), 0.0, 1.3)
		for k in _needles.size():
			var side := -1.0 if k == 0 else 1.0
			var ten := clampf(ratio * (0.62 + side * steer * 0.35), 0.0, 1.0)
			_needles[k].rotation.z = lerpf(_needles[k].rotation.z, lerpf(2.2, -2.2, ten), 1.0 - exp(-8.0 * dt))
	if not _collectors.is_empty():
		var ch := (racer.wonder.charge / 100.0) if racer.wonder else 0.0
		for k in _collectors.size():
			var fill := clampf(ch * 6.0 - float(k), 0.0, 1.0)
			_collectors[k].emission_energy_multiplier = 0.2 + fill * 2.6 + _flare
	if _glass:
		_glass.set_shader_parameter("boost", _flare)
	var f := snappedf(flicker, 0.02)
	if f != _flicker_shown:
		_flicker_shown = f
		for m in _screen_mats:
			m.set_shader_parameter("flicker", f)


# ---------------------------------------------------------------- tests
## Snapshot for tests and the cockpit screenshot tool.
func info() -> Dictionary:
	return {"theme": String(theme.get("name", "")), "screens": _holders.size(), "meshes": _meshes.size(), "parts": _parts,
		"atlas": _atlas.size if _atlas else Vector2i.ZERO, "portrait_live": _portrait.live if _portrait else false,
		"yoke_roll": _yoke.rotation.z if _yoke else 0.0, "throttle": _throttle.rotation.x if _throttle else 0.0,
		"glass": _glass != null, "north_up": north_up, "map_span": map_span}

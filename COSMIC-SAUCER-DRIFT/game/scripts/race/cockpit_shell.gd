class_name CockpitShell
extends Node3D
## The realistic cockpit's body (Settings > Cockpit detail): the modelled deck,
## screen frames, yoke, throttle and switches from assets/cockpit/deck.glb
## (made by tools/blender/make_cockpit.py), dressed in a craft's colours.
## Stands on its own (the arcade landing shows it dark); in a race RealDeck
## lights the screens and works the controls.

const SCENE := "res://assets/cockpit/deck.glb"
## Low graphics: fewer triangles (tools/make_lite_meshes.gd) and lighter shaders.
const SCENE_LITE := "res://assets/cockpit/deck_lite.scn"
## Solid materials, in the order the vertex colours number them.
const SLOTS := ["panel", "dark", "metal", "leather", "trim", "rubber", "carbon", "key", "red", "glass"]
## Screen sizes: SCREENS in make_cockpit.py.
const SCREENS := {
	"main": Vector2(0.76, 0.36), "map": Vector2(0.30, 0.30), "portrait": Vector2(0.30, 0.30),
	"top": Vector2(0.60, 0.075), "nav": Vector2(0.34, 0.075), "comms": Vector2(0.34, 0.075)}
## The frames' own axes: their glass faces +Y with its top towards -Z. This
## turns them to Godot's way (faces +Z, top +Y).
const POD_TURN := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const STRIP_E := 2.2

static var _grain: Texture2DArray

var theme: Dictionary
var nodes := {}                       # name -> Node3D from the model
var meshes: Array[GeometryInstance3D] = []
var _alarm := 0.0
var _lite := false
var glass := {}                       # screen name -> MeshInstance3D
var solid: ShaderMaterial
var strip: StandardMaterial3D
var ink: StandardMaterial3D           # the lit lettering on the keys
var label: StandardMaterial3D
## Materials that want the cabin's sun (deck, hands, sleeves...).
var sunlit: Array[ShaderMaterial] = []
var sun: DirectionalLight3D
var lamp: OmniLight3D                 # over the console (RealDeck)
var dome: OmniLight3D                 # behind the head (SaucerModel)
var accent := Color(0.3, 0.9, 1.0)


static func lite() -> bool:
	return Game.quality() == "low" and ResourceLoader.exists(SCENE_LITE)


## Give a material the full or the lighter version of a surface ("deck",
## "glass", "skin", "suit"). Both read the same settings, so a race that
## lowers its graphics live can swap them.
static func surface(m: ShaderMaterial, kind: String) -> void:
	m.set_meta("kind", kind)
	var low := lite()
	match kind:
		"deck":
			m.shader = preload("res://shaders/deck_lite.gdshader") if low else preload("res://shaders/deck.gdshader")
		"glass":
			m.shader = preload("res://shaders/screen_glass_lite.gdshader") if low else preload("res://shaders/screen_glass.gdshader")
		"skin":
			m.shader = preload("res://shaders/driver_lite.gdshader") if low else preload("res://shaders/driver_skin.gdshader")
		"suit":
			m.shader = preload("res://shaders/driver_lite.gdshader") if low else preload("res://shaders/driver_suit.gdshader")
			m.set_shader_parameter("suit", 1.0)


## Medium keeps the full surfaces but shares the coarser meshes.
static func coarse() -> bool:
	return Game.quality() in ["low", "medium"] and ResourceLoader.exists(SCENE_LITE)


## How many of the window posts throw shadows (cabin_sun.gdshaderinc).
static func sun_detail() -> float:
	return {"low": 0.0, "medium": 0.6}.get(Game.quality(), 1.0)


static func available() -> bool:
	return String(Save.setting("cockpit_detail")) == "real" and bool(Save.setting("dash3d")) and ResourceLoader.exists(SCENE)


func setup(p_theme: Dictionary) -> void:
	name = "CockpitShell"
	_lite = lite()
	theme = p_theme
	accent = Color(String(theme.get("accent", "#4fd8ff")))
	_materials()
	var root: Node3D = (load(SCENE_LITE if coarse() else SCENE) as PackedScene).instantiate()
	for c: Node in root.get_children():
		if not c is MeshInstance3D:
			continue
		root.remove_child(c)
		c.owner = null
		add_child(c)
		nodes[String(c.name)] = c
		_dress(c)
	root.free()
	for key: String in SCREENS:
		_pane(key)
	# Worn by the driver: CockpitDriver puts them on.
	for key: String in ["Cuff", "Pad"]:
		if nodes.has(key):
			(nodes[key] as Node3D).visible = false


## Give a mesh from the model the game's materials.
func _dress(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var key := String(m.resource_name) if m else "solid"
		mi.set_surface_override_material(i, {"strip": strip, "label": label, "ink": ink}.get(key, solid))
	meshes.append(mi)


func _col(key: String, fallback: String) -> Color:
	return Color(String(theme.get(key, fallback)))


## Leather, brushed metal, paint and carbon as one texture array.
static func grain() -> Texture2DArray:
	if _grain == null:
		var imgs: Array[Image] = []
		for n in ["leather", "metal", "paint", "carbon"]:
			var img: Image = (load("res://assets/cockpit/%s.png" % n) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.generate_mipmaps()
			imgs.append(img)
		_grain = Texture2DArray.new()
		_grain.create_from_images(imgs)
	return _grain


func _materials() -> void:
	var qs := Gfx.q()
	var kind := String(theme.get("pattern", "plain"))
	solid = ShaderMaterial.new()
	surface(solid, "deck")
	solid.set_shader_parameter("light_map", load("res://assets/cockpit/deck_light.png"))
	solid.set_shader_parameter("grain", grain())
	var panel := _col("panel", "#1a1d26")
	var metal := _col("metal", "#3a3f4c")
	if kind == "plain":
		panel = panel.lightened(0.09)
	# Pale hulls (the solar sail) would burn out in full sun.
	if panel.get_luminance() > 0.45:
		panel = panel * (0.45 / panel.get_luminance())
		panel.a = 1.0
	# colour, roughness, metal, grain (0 leather 1 metal 2 paint 3 carbon), grain size, bump, coat, pattern
	var look := {
		"panel": [panel, float(theme.get("roughness", 0.5)), float(theme.get("metallic", 0.4)) * 0.4, 2, 3.0, 0.5, 0.1, kind in ["scales", "hex", "stealth"]],
		"dark": [Color(0.075, 0.078, 0.09), 0.48, 0.0, 2, 5.0, 0.35, 0.0, false],
		"metal": [metal.lerp(Color(0.62, 0.64, 0.68), 0.55), 0.34, 1.0, 1, 4.0, 0.5, 0.0, false],
		"leather": [_col("leather", "#1d1b1e"), 0.55, 0.0, 0, 8.0, 0.7, 0.0, kind == "scales"],
		"trim": [accent.lerp(Color(0.6, 0.6, 0.62), 0.12), 0.35, 0.75, 1, 6.0, 0.4, 0.3, false],
		"rubber": [Color(0.035, 0.035, 0.04), 0.82, 0.0, 0, 9.0, 0.5, 0.0, false],
		"carbon": [Color(0.075, 0.078, 0.088) if kind != "ribs" else Color(0.55, 0.52, 0.45), 0.34, 0.1, 3, 9.0, 0.9, 0.6, kind == "stealth"],
		"key": [Color(0.085, 0.09, 0.105), 0.42, 0.0, 2, 7.0, 0.3, 0.1, false],
		"red": [Color(0.62, 0.05, 0.035), 0.36, 0.0, 2, 6.0, 0.3, 0.5, false],
		"glass": [Color(0.01, 0.012, 0.016), 0.08, 0.0, 2, 2.0, 0.0, 1.0, false],
	}
	var base := PackedColorArray()
	var fin: Array[Vector4] = []
	var ext: Array[Vector4] = []
	for s: String in SLOTS:
		var l: Array = look[s]
		base.append(l[0])
		fin.append(Vector4(l[1], l[2], l[3], l[4]))
		ext.append(Vector4(l[5], l[6], 0.0, 1.0 if l[7] else 0.0))
	solid.set_shader_parameter("base", base)
	solid.set_shader_parameter("finish", fin)
	solid.set_shader_parameter("extra", ext)
	if kind in ["scales", "hex", "stealth"]:
		var tx := CockpitDash.pattern_textures(kind, int(qs.get("tex", 128)))
		solid.set_shader_parameter("pat_shade", tx[0])
		solid.set_shader_parameter("pat_normal", tx[1])
		solid.set_shader_parameter("pat_size", 5.0 if kind != "stealth" else 1.8)
	var glow := _col("glow", "#4fd8ff")
	solid.set_shader_parameter("strip_c", glow)
	solid.set_shader_parameter("screen_c", _col("screen", "#4fd8ff"))
	solid.set_shader_parameter("sun_detail", sun_detail())
	solid.set_shader_parameter("sun_in", Vector3(0, -1, 0))
	sunlit = [solid]
	strip = CockpitDash._mat(glow, 0.4, 0.0, STRIP_E)
	label = _lettering(Color(0.72, 0.78, 0.84), 0.0)
	ink = _lettering(glow.lerp(Color.WHITE, 0.35), 1.2)


## White or lit lettering from the label sheet.
func _lettering(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/cockpit/labels.png")
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	else:
		m.roughness = 0.7
	return m


## The dark glass of a screen (RealDeck puts the live picture on it).
func _pane(key: String) -> void:
	var pod: Node3D = nodes.get("Pod_" + key)
	if pod == null:
		return
	var q := QuadMesh.new()
	q.size = SCREENS[key]
	var mi := MeshInstance3D.new()
	mi.name = "Glass"
	mi.mesh = q
	mi.transform = Transform3D(POD_TURN, Vector3.ZERO)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.008, 0.01, 0.014)
	m.roughness = 0.08
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	pod.add_child(mi)
	glass[key] = mi
	meshes.append(mi)


func set_layer(mask: int) -> void:
	for g in meshes:
		g.layers = mask


## The light strips turn red (0..1): something is badly wrong.
func set_alarm(k: float) -> void:
	k = snappedf(k, 0.02)
	if k == _alarm:
		return
	_alarm = k
	var c := _col("glow", "#4fd8ff").lerp(Color(1.0, 0.07, 0.03), k)
	strip.albedo_color = c
	strip.emission = c
	solid.set_shader_parameter("strip_c", c)


## Glow of the light strips and screens (1 = resting).
func set_glow(strips: float, screens: float) -> void:
	strip.emission_energy_multiplier = STRIP_E * strips
	solid.set_shader_parameter("strip_e", strips)
	solid.set_shader_parameter("screen_e", screens)


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_track_sun)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_track_sun)


## Right before each picture is drawn, once everything has moved: a frame's
## delay is a metre or more at racing speed, and the shadows would be off.
func _track_sun() -> void:
	if not is_visible_in_tree() or meshes.is_empty() or meshes[0].layers == 0:
		return
	var inv := get_global_transform_interpolated().affine_inverse()
	var s := Vector3(0, -1, 0)
	if sun and is_instance_valid(sun) and sun.visible:
		s = (inv.basis * sun.global_basis.z).normalized()
	for m in sunlit:
		m.set_shader_parameter("to_cabin", inv)
		m.set_shader_parameter("sun_in", s)
	if lite() != _lite:
		_lite = not _lite
		for m in sunlit:
			surface(m, String(m.get_meta("kind")))
	if _lite:
		_lite_light()


## The lighter shaders add the light up themselves: tell them how much there is.
func _lite_light() -> void:
	var rgb := Vector3.ZERO
	if sun and is_instance_valid(sun) and sun.visible:
		var c := sun.light_color.srgb_to_linear() * sun.light_energy
		rgb = Vector3(c.r, c.g, c.b)
	var air := Vector3.ONE * 0.1
	var env := get_world_3d().environment
	if env:
		var a := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
		air = Vector3(a.r, a.g, a.b)
	var size := maxf(global_basis.get_scale().x, 0.001)
	var l := _lamp(lamp, size)
	var d := _lamp(dome, size)
	for m in sunlit:
		m.set_shader_parameter("sun_rgb", rgb)
		m.set_shader_parameter("air_rgb", air)
		m.set_shader_parameter("cabin_scale", size)
		m.set_shader_parameter("lamp_rgb", l[0])
		m.set_shader_parameter("lamp_pos", l[1])
		m.set_shader_parameter("dome_rgb", d[0])
		m.set_shader_parameter("dome_pos", d[1])


## A lamp's strength (linear), and its place and reach in cabin units.
func _lamp(o: OmniLight3D, size: float) -> Array:
	if o == null or not is_instance_valid(o) or not o.is_visible_in_tree():
		return [Vector3.ZERO, Vector4(0, 0, 0, 1)]
	var c := o.light_color.srgb_to_linear() * o.light_energy
	var p := to_local(o.global_position)
	return [Vector3(c.r, c.g, c.b), Vector4(p.x, p.y, p.z, o.omni_range / size)]

class_name MenuStage
extends Node3D
## 3D backdrop for the menus: space sky, a planet with a glowing atmosphere,
## three layers of stars that drift at different speeds (parallax), slow
## asteroids, and the player's saucer turning on a spinning hangar pad. Also
## the live preview in the Garage. On the front screen (title_mode) it shows
## off the player's craft one after another, engines lit, every 8 seconds.

var turntable: Node3D
var model: SaucerModel
var cam: Camera3D
var _look := {}
var _t := 0.0
var _pilot_focus := false      # Racers page: turn the craft to face us, zoom onto the pilot
var _cam_pos := Vector3(0, 3.0, 12.5)
var _cam_aim := Vector3(0, -0.2, 0)
var title_mode := false
const CYCLE := 8.0                # seconds per craft on the front screen
var _cycle_t := 0.0
var _cycle_i := 0
var cycles := 0                   # craft swaps so far (tests)
var _star_layers: Array[Node3D] = []
var _rocks: Array = []            # [node, velocity, spin axis, spin speed]
var _pad_spin: Node3D
var words: RisingWords = null     # the ground and the letters that rise from it (front screen)
const WORDS_CAM := Vector3(-2.6, 2.4, 11.5)
const WORDS_CAM_TALL := Vector3(0, 2.4, 15.0)
var words_floor := 100.0          # px from the bottom of the screen to the ground under the words


func _ready() -> void:
	var theme := Themes.get_theme("saturn")
	var qs := Gfx.q()
	Gfx.apply_viewport(get_viewport(), qs)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/space_sky.gdshader")
	Themes.apply_sky(sm, theme)
	sm.set_shader_parameter("sun1_size", 0.0)
	sky.sky_material = sm
	sm.set_shader_parameter("detail", float(qs.sky_detail))
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.4, 0.6)
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if bool(qs.reflect) else Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = bool(qs.glow)
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	Gfx.apply_sun(sun, qs)
	if sun.shadow_enabled:
		sun.directional_shadow_max_distance = 30.0
	# Studio rim lights: cyan from behind-left, magenta from behind-right.
	for l in [[Vector3(-6, 3, -5), Color(0.3, 0.85, 1.0), 2.2], [Vector3(6, 2, -4), Color(1.0, 0.35, 0.85), 1.6]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 14.0
		add_child(o)
	var planet := MeshInstance3D.new()
	var ps := SphereMesh.new()
	ps.radius = 60.0
	ps.height = 120.0
	ps.radial_segments = 48
	ps.rings = 24
	planet.mesh = ps
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/planet.gdshader")
	pm.set_shader_parameter("color_a", theme.planets[0].a)
	pm.set_shader_parameter("color_b", theme.planets[0].b)
	pm.set_shader_parameter("rim_color", theme.planets[0].rim)
	pm.set_shader_parameter("detail", 1.0 if int(qs.detail) > 1 else 0.0)   # full-cost surface only on High/Ultra
	pm.set_shader_parameter("bands", 12.0)
	pm.set_shader_parameter("sun_dir", Vector3(0.6, 0.5, 0.4))
	planet.material_override = pm
	planet.position = Vector3(-90, 18, -160)
	add_child(planet)
	var ring := MeshInstance3D.new()
	var rp := PlaneMesh.new()
	rp.size = Vector2(280, 280)
	ring.mesh = rp
	var rm := ShaderMaterial.new()
	rm.shader = preload("res://shaders/ring.gdshader")
	ring.material_override = rm
	ring.position = planet.position
	ring.rotation_degrees = Vector3(14, 0, -10)
	add_child(ring)
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.4
	cyl.bottom_radius = 3.8
	cyl.height = 0.4
	cyl.radial_segments = 40
	pad.mesh = cyl
	pad.material_override = TrackBuilder.flat(Color(0.12, 0.1, 0.22), 0.0, 0.8, 0.3)
	pad.position = Vector3(0, -1.4, 0)
	add_child(pad)
	var glow_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.45
	tm.outer_radius = 3.65
	tm.rings = 48
	glow_ring.mesh = tm
	glow_ring.material_override = TrackBuilder.glow(UiKit.CYAN, 2.2)
	glow_ring.position = Vector3(0, -1.2, 0)
	add_child(glow_ring)
	var atmo := MeshInstance3D.new()
	var asp := SphereMesh.new()
	asp.radius = 67.0
	asp.height = 134.0
	asp.radial_segments = 48
	asp.rings = 24
	atmo.mesh = asp
	var am := ShaderMaterial.new()
	am.shader = preload("res://shaders/atmo.gdshader")
	am.set_shader_parameter("color", Vector3(1.0, 0.82, 0.55))
	am.set_shader_parameter("sun_dir", Vector3(0.6, 0.5, 0.4))
	am.set_shader_parameter("inner", 60.0 / 67.0)
	atmo.material_override = am
	atmo.position = planet.position
	atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(atmo)
	_build_cosmos(qs)
	_build_pad_lights()
	turntable = Node3D.new()
	add_child(turntable)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 1000.0
	add_child(cam)
	cam.position = Vector3(0, 3.0, 12.5)
	cam.look_at(Vector3(0, -0.2, 0))
	cam.current = true
	# Compile the race's shaders now, behind the menu, so the first race
	# doesn't stutter on each material's first draw.
	ShaderWarmup.run(cam)
	show_look(Save.player_look())


func show_look(look: Dictionary) -> void:
	if look == _look:
		return
	_look = look.duplicate()
	if model:
		model.queue_free()
	model = SaucerModel.new()
	turntable.add_child(model)
	model.build(look)


## Three star layers (near, mid, far) that turn at different speeds so they
## slide past each other like parallax, and a few asteroids drifting across.
## Star counts follow the graphics tier.
func _build_cosmos(qs: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var dot := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 32
	dot.height = 32
	var layers := [[240, 70.0, 0.22, 1.0], [170, 140.0, 0.4, 0.8], [110, 280.0, 0.75, 0.6]]
	for li in layers.size():
		var spec: Array = layers[li]
		var n := int(float(spec[0]) * float(qs.particles))
		if n <= 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * float(spec[2])
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = dot
		m.disable_fog = true
		qm.material = m
		mm.mesh = qm
		mm.instance_count = n
		for i in n:
			# mostly in front of and around the camera (it looks down -Z)
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.9), rng.randf_range(-1.0, 0.15)).normalized()
			var r := float(spec[1]) * rng.randf_range(0.85, 1.15)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, dir * r))
			var tint: Color = [Color(1, 1, 1), Color(0.75, 0.85, 1.0), Color(1.0, 0.9, 0.75), Color(0.9, 0.8, 1.0)][rng.randi() % 4]
			mm.set_instance_color(i, tint * (float(spec[3]) * rng.randf_range(0.6, 1.0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "Stars%d" % li
		add_child(mmi)
		_star_layers.append(mmi)
	var rock := TrackDecor.rock_mesh()
	var rmat := TrackDecor.rock_mat(Color(0.33, 0.29, 0.3), 0.6)
	var n_rocks := 4 if Game.quality() == "low" else 9
	for i in n_rocks:
		var r := MeshInstance3D.new()
		r.mesh = rock
		r.material_override = rmat
		r.position = Vector3(rng.randf_range(-55, 55), rng.randf_range(-6, 18), rng.randf_range(-85, -28))
		r.scale = Vector3.ONE * rng.randf_range(0.6, 2.6)
		r.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		var v := Vector3((1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.6, 1.8), rng.randf_range(-0.15, 0.15), 0.0)
		_rocks.append([r, v, Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.1, 0.5)])


## Light strips on the hangar pad that turn slowly, and an inner ring.
func _build_pad_lights() -> void:
	_pad_spin = Node3D.new()
	_pad_spin.name = "PadLights"
	_pad_spin.position = Vector3(0, -1.19, 0)
	add_child(_pad_spin)
	var strip := TrackBuilder.glow(UiKit.CYAN, 1.8)
	for k in 12:
		var a := float(k) / 12.0 * TAU
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.02, 0.9)
		b.mesh = bm
		b.material_override = strip
		b.position = Vector3(sin(a), 0.0, cos(a)) * 2.65
		b.rotation.y = a
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pad_spin.add_child(b)
	var inner := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.55
	tm.outer_radius = 1.63
	tm.rings = 40
	inner.mesh = tm
	inner.material_override = TrackBuilder.glow(UiKit.PINK, 1.6)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad_spin.add_child(inner)


## Front screen: show off the player's craft one after another.
func set_title_mode(on: bool) -> void:
	_title_words(on, title_mode)
	title_mode = on
	_cycle_t = 0.0
	_cycle_i = 0


func words_on() -> bool:
	return title_mode and words != null and words.visible


func _wide() -> bool:
	var vs := get_viewport().get_visible_rect().size
	return vs.x > vs.y * 1.2


## How far the camera tips down (radians) so the ground under the words shows
## just above the text bar (words_floor), and what one unit there measures.
func _words_view() -> Dictionary:
	var vs := get_viewport().get_visible_rect().size
	if vs.y < 10.0:            # no window (headless tests)
		vs = Vector2(1280, 720)
	var wide := vs.x > vs.y * 1.2
	var at := WORDS_CAM if wide else WORDS_CAM_TALL
	var facing := atan2(at.x, at.z)
	var focal := vs.y * 0.5 / tan(deg_to_rad(20.0))
	var deep := at.z - cos(facing) * RisingWords.ARC_R
	var drop := at.y - RisingWords.GROUND_Y
	var pitch := atan2(drop, deep) - atan2(vs.y * 0.5 - words_floor, focal)
	return {"size": vs, "wide": wide, "cam": at, "facing": facing, "focal": focal, "pitch": pitch,
		"unit": focal / (deep * cos(pitch) + drop * sin(pitch))}


## The words' place: straight between the camera and the craft, as wide as the
## room beside the menu (landscape) or the screen (portrait).
func words_place() -> Dictionary:
	var v := _words_view()
	var vs: Vector2 = v.size
	if v.wide:
		var cx: float = vs.x * 0.5 - v.cam.x / v.cam.z * float(v.focal)   # the craft's place on the screen
		var half: float = minf(cx - 410.0, vs.x - 24.0 - cx)
		return {"span": maxf(2.0, half * 2.0 / float(v.unit)), "tall": 1.5, "facing": v.facing}
	return {"span": maxf(1.2, (vs.x - 110.0) / float(v.unit)), "tall": 1.7, "facing": v.facing}


## Where the ground under the words should show: this far above the screen's
## bottom edge (the text bar's top).
func set_words_floor(px: float) -> void:
	words_floor = px
	if words_on():
		words.refit(words_place())


## Screen x of the craft, which the text bar sits under.
func craft_x() -> float:
	var vs := get_viewport().get_visible_rect().size
	return vs.x * 0.5 - (WORDS_CAM.x / WORDS_CAM.z * vs.y * 0.5 / tan(deg_to_rad(20.0)) if _wide() else 0.0)


## Front screen: raise the player's words (or a question) as it opens. When it
## is only laid out again (the phone was turned) they just move.
func _title_words(on: bool, was: bool) -> void:
	if not on or not bool(Save.setting("title_words_on")):
		if words:
			words.visible = false
		return
	if words == null:
		words = RisingWords.new()
		add_child(words)
		get_viewport().size_changed.connect(func() -> void:
			if words_on():
				words.refit(words_place()))
	var again := was and words.visible and words.words != ""
	words.visible = true
	if again:
		words.refit(words_place())
	else:
		words.clear()
		words.raise(title_text(), String(Save.setting("title_words_style")), words_place(), 0.7)


func title_text() -> String:
	var mine := RisingWords.clean(String(Save.setting("title_words")))
	return mine if mine != "" else RisingWords.question(words.words if words else "")


## New words from the text bar ("" brings a question back).
func write_words(text: String) -> void:
	Save.set_setting("title_words", RisingWords.clean(text))
	if words_on():
		words.raise(title_text(), String(Save.setting("title_words_style")), words_place())


func _owned_craft() -> Array:
	var out: Array = []
	var mine := String(Save.player_look().saucer)
	out.append(mine)
	for c in Catalog.SAUCERS:
		if c.id != mine and Save.has_saucer(c.id):
			out.append(c.id)
	return out


func _next_craft() -> void:
	var ids := _owned_craft()
	if ids.size() < 2 or model == null:
		return
	_cycle_i = (_cycle_i + 1) % ids.size()
	var pilot := String(Save.player_look().pilot)
	var look := Save.look_for(String(ids[_cycle_i]), pilot)
	cycles += 1
	var tw := create_tween()
	tw.tween_property(turntable, "scale", Vector3.ONE * 0.02, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: show_look(look))
	tw.tween_property(turntable, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Close-up on the pilot in the cockpit (Racers page) or back to the craft.
func focus_pilot(on: bool) -> void:
	_pilot_focus = on


## Shift the saucer sideways so it sits beside the menu panel.
func frame(offset_x: float) -> void:
	var tw := create_tween()
	tw.tween_property(turntable, "position:x", offset_x, 0.35).set_trans(Tween.TRANS_SINE)


func _process(dt: float) -> void:
	_t += dt
	var want_pos := Vector3(0, 3.0, 12.5)
	var want_aim := Vector3(0, -0.2, 0)
	if _pilot_focus and model and model.pilot_model:
		# Face the camera with a slow sway, and frame the pilot to the right
		# of the menu panel.
		turntable.rotation.y = lerp_angle(turntable.rotation.y, PI + sin(_t * 0.7) * 0.35, 1.0 - exp(-3.0 * dt))
		var head := model.pilot_model.global_position
		want_pos = head + Vector3(-0.9, 0.7, 4.2)
		want_aim = head + Vector3(-1.6, -0.1, 0)
	else:
		turntable.rotation.y += dt * 0.6
	if title_mode and not _pilot_focus:
		# Landscape: the menu is on the left, so the craft sits right of centre.
		var vs := get_viewport().get_visible_rect().size
		var sx := -2.6 if vs.x > vs.y * 1.2 else 0.0
		want_pos = Vector3(sx, 2.4, 11.5)
		want_aim = Vector3(sx, -0.1, 0)
		if words_on():     # a little higher up the screen: the words stand in front
			var wv := _words_view()
			want_pos = wv.cam
			want_aim = want_pos + Vector3(0, -tan(float(wv.pitch)) * want_pos.z, -want_pos.z)
		_cycle_t += dt
		if _cycle_t >= CYCLE:
			_cycle_t = 0.0
			_next_craft()
	# parallax: near stars turn fastest, far ones slowest
	for li in _star_layers.size():
		_star_layers[li].rotation.y = sin(_t * 0.05) * 0.04 * (3.0 - float(li)) + _t * 0.004 * (3.0 - float(li))
		_star_layers[li].rotation.x = cos(_t * 0.04) * 0.02 * (3.0 - float(li))
	for rk: Array in _rocks:
		var node: Node3D = rk[0]
		node.position += (rk[1] as Vector3) * dt
		node.rotate(rk[2], float(rk[3]) * dt)
		if absf(node.position.x) > 70.0:
			node.position.x = -signf(node.position.x) * 68.0
	if _pad_spin:
		_pad_spin.rotate_y(dt * 0.35)
	var k := 1.0 - exp(-5.0 * dt)
	_cam_pos = _cam_pos.lerp(want_pos, k)
	_cam_aim = _cam_aim.lerp(want_aim, k)
	if cam.position.distance_squared_to(_cam_pos) > 1e-6 or _pilot_focus:
		cam.position = _cam_pos
		cam.look_at(_cam_aim)
	if model and model.pivot:
		model.pivot.position.y = sin(_t * 2.0) * 0.15
		model.pivot.rotation.z = sin(_t * 1.3) * 0.06
		# engines lit on the front screen, with a boost flare as each craft arrives
		var boosting := title_mode and _cycle_t < 1.2
		model.animate(dt, 0.9 if title_mode else 0.4, boosting, 0, false, 0.6 if title_mode else 0.3)

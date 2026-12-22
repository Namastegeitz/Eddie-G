class_name ArcadeHall
extends Node3D
## The walk-in arcade (Eddie, 22 Dec 2026).
##
## Your saucer lands on a pad outside the Stardust Arcade, you see it from
## the HD cockpit, then your pilot climbs out and the view becomes your
## pilot's eyes. Walk with the floating joystick and drag to look (touch),
## WASD and the mouse (computer) or the sticks (gamepad). The doors slide
## open; inside, rows of cabinets play their attract loops. Walk up to one
## and tap or press to play it full screen. Pausing parks the game, frozen,
## on its cabinet; quitting ends it. Walk back to the saucer (or press Home)
## to fly home.
##
## Layout (metres): the building's front wall is at z = 0, the hall runs to
## z = -HALL_D; the pad is outside at +z.

signal state_changed(s: String)

const EYE := 1.5
const SPEED := 3.3
const PAD := Vector3(0, 0, 15.0)
const HALL_HW := 8.0
const HALL_D := 25.0
const HALL_H := 4.2
const DOOR_HW := 1.5
const DOOR_H := 2.8
const LOOK_MOUSE := 0.0025
const LOOK_TOUCH := 0.0055
const LOOK_PAD := 2.4
const REACH := 1.8
const LIVE_SCREENS := 3
const CK_MASK := 1 << 12
# Intro timings (seconds).
const T_LAND := 3.2
const T_COCKPIT := 5.6
const T_CLIMB := 8.6
const T_EYES := 9.6

var state := "intro"                 # intro | walk | play | leave
var player: CharacterBody3D
var cam: Camera3D
var yaw := 0.0
var pitch := -0.06
var cabinets: Array[ArcadeCabinet] = []
var focus_cab: ArcadeCabinet = null
var at_saucer := false
var screen: ArcadeScreen = null
var playing_cab: ArcadeCabinet = null
var saucer: SaucerModel
var pilot: PilotModel
var walk_start := Vector3.ZERO
var debug_move := Vector2.ZERO       # tests: x = strafe right, y = forward (-1..1)
var debug_look := Vector2.ZERO       # tests: yaw/pitch rate
var walked := 0.0                    # metres walked (tests)
var intro_t := 0.0
var door_open := 0.0
var _ui: CanvasLayer
var _hud: Control
var _touch_layer: Control
var _prompt: Button
var _home_btn: Button
var _hint: Label
var _toast_l: Label
var _hint_t := 9.0
var _door_l: Node3D
var _door_r: Node3D
var _door_col: CollisionShape3D
var _door_sound := false
var _move_id := -1
var _move_base := Vector2.ZERO
var _move_knob := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _look_travel := 0.0
var _look_start_ms := 0
var _step_acc := 0.0
var _s := 1.6                        # saucer scale (so the pilot stands at eye height)
var _h := 0.3                        # pilot head size (pilot units)
var _hover := 1.0
var _canopy_rest := Transform3D()
var _pilot_seat := Transform3D()     # the pilot's global transform in the seat
var _cam_from := Transform3D()
var _out_cam := Transform3D()
var _legs: Node3D = null
var _left_pad := false


func _ready() -> void:
	var qs := Gfx.q()
	Gfx.apply_viewport(get_viewport(), qs)
	_environment(qs)
	_outside()
	var kit := ArcadeMesh.new()
	_building(kit)
	_place_cabinets(kit)
	kit.bake(self)
	_make_player()
	_make_saucer()
	_make_ui()
	Audio.music("menu")
	set_intro(0.0)


# ---------------------------------------------------------------- the world
func _environment(qs: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/space_sky.gdshader")
	Themes.apply_sky(sm, Themes.get_theme("saturn"))
	sm.set_shader_parameter("sun1_size", 0.0)
	sm.set_shader_parameter("detail", float(qs.sky_detail))
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.45, 0.68)
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = bool(qs.glow)
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_energy = 0.9
	moon.light_color = Color(0.8, 0.85, 1.0)
	moon.rotation_degrees = Vector3(-42, 35, 0)
	add_child(moon)
	# A ringed planet low in the sky, behind the building.
	var planet := MeshInstance3D.new()
	var ps := SphereMesh.new()
	ps.radius = 40.0
	ps.height = 80.0
	planet.mesh = ps
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.85, 0.55, 0.9)
	pm.emission_enabled = true
	pm.emission = Color(0.25, 0.1, 0.3)
	pm.rim_enabled = true
	pm.rim = 0.6
	planet.material_override = pm
	planet.position = Vector3(-70, 55, -210)
	add_child(planet)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 52.0
	tm.outer_radius = 66.0
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.95, 0.8, 0.6, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.position = planet.position
	ring.rotation_degrees = Vector3(72, 0, 18)
	ring.scale = Vector3(1, 0.05, 1)
	add_child(ring)


func _outside() -> void:
	# Moon ground.
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	fn.frequency = 0.05
	fn.fractal_octaves = 3
	nt.noise = fn
	gm.albedo_texture = nt
	gm.albedo_color = Color(0.36, 0.33, 0.42)
	gm.uv1_scale = Vector3(14, 14, 1)
	gm.roughness = 0.95
	g.material_override = gm
	g.position = Vector3(0, -0.01, 0)
	add_child(g)
	# The landing pad: a raised disc with a ring of lights and a lit path to the doors.
	var pad := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 6.0
	cy.bottom_radius = 6.3
	cy.height = 0.16
	cy.radial_segments = 48
	pad.mesh = cy
	var padm := StandardMaterial3D.new()
	padm.albedo_color = Color(0.16, 0.16, 0.22)
	padm.metallic = 0.6
	padm.roughness = 0.4
	pad.material_override = padm
	pad.position = PAD + Vector3(0, 0.07, 0)
	add_child(pad)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 5.55
	tor.outer_radius = 5.75
	tor.rings = 48
	ring.mesh = tor
	ring.position = PAD + Vector3(0, 0.16, 0)
	add_child(ring)
	var ringc := StandardMaterial3D.new()
	ringc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ringc.albedo_color = Color(0.4, 1.0, 1.0) * 1.6
	ring.material_override = ringc
	var mark := Label3D.new()
	mark.text = "PAD 7"
	mark.font = ArcadeGame.font()
	mark.font_size = 96
	mark.pixel_size = 0.012
	mark.modulate = Color(1.0, 0.84, 0.3, 0.8)
	mark.rotation_degrees = Vector3(-90, 0, 0)
	mark.position = PAD + Vector3(0, 0.17, 4.3)
	mark.shaded = false
	add_child(mark)


## Walls, doors, signs, floor and ceiling. Static boxes go into kit.
func _building(kit: ArcadeMesh) -> void:
	var wall_out := Color(0.13, 0.1, 0.2)
	var wall_in := Color(0.06, 0.045, 0.1)
	var t := HALL_D
	var th := 0.4
	var I := Basis()
	# Outer shell (the front wall has the door gap).
	var side_w := HALL_HW - DOOR_HW
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(I, Vector3(sx * (DOOR_HW + side_w * 0.5), HALL_H * 0.5, th * 0.5)), Vector3(side_w, HALL_H, th), wall_out)
		kit.box(Transform3D(I, Vector3(sx * (HALL_HW + th * 0.5), HALL_H * 0.5, -t * 0.5)), Vector3(th, HALL_H, t + th * 2.0), wall_out)
		_wall_body(Vector3(sx * (DOOR_HW + side_w * 0.5), HALL_H * 0.5, th * 0.5), Vector3(side_w, HALL_H, th))
		_wall_body(Vector3(sx * (HALL_HW + th * 0.5), HALL_H * 0.5, -t * 0.5), Vector3(th, HALL_H, t + th * 2.0))
	kit.box(Transform3D(I, Vector3(0, (HALL_H + DOOR_H) * 0.5, th * 0.5)), Vector3(DOOR_HW * 2.0, HALL_H - DOOR_H, th), wall_out)
	kit.box(Transform3D(I, Vector3(0, HALL_H * 0.5, -t - th * 0.5)), Vector3(HALL_HW * 2.0 + th * 2.0, HALL_H, th), wall_out)
	_wall_body(Vector3(0, HALL_H * 0.5, -t - th * 0.5), Vector3(HALL_HW * 2.0 + th * 2.0, HALL_H, th))
	kit.box(Transform3D(I, Vector3(0, HALL_H + 0.1, -t * 0.5)), Vector3(HALL_HW * 2.0 + 1.0, 0.2, t + 1.2), Color(0.08, 0.07, 0.12))
	# Inside faces (darker) and a neon dado line round the room.
	for sx: float in [-1.0, 1.0]:
		kit.quad(Transform3D(Basis(Vector3.UP, -sx * PI * 0.5), Vector3(sx * (HALL_HW - 0.001), HALL_H * 0.5, -t * 0.5)), Vector2(t, HALL_H), wall_in)
		kit.box(Transform3D(I, Vector3(sx * (HALL_HW - 0.02), 1.0, -t * 0.5)), Vector3(0.03, 0.04, t), Color(0.3, 0.9, 1.0) if sx < 0 else Color(1.0, 0.35, 0.8), true)
		kit.box(Transform3D(I, Vector3(sx * (HALL_HW - 0.02), 3.3, -t * 0.5)), Vector3(0.03, 0.03, t), Color(0.6, 0.45, 1.0), true)
		kit.quad(Transform3D(Basis(), Vector3(sx * (DOOR_HW + side_w * 0.5), HALL_H * 0.5, -0.001)).rotated_local(Vector3.UP, PI), Vector2(side_w, HALL_H), wall_in)
	kit.quad(Transform3D(Basis(), Vector3(0, HALL_H * 0.5, -t + 0.001)), Vector2(HALL_HW * 2.0, HALL_H), wall_in)
	kit.box(Transform3D(I, Vector3(0, 1.0, -t + 0.02)), Vector3(HALL_HW * 2.0, 0.04, 0.03), Color(1.0, 0.84, 0.3), true)
	# Pilasters with neon tubes down both side walls, and lit poster frames between them.
	for sx: float in [-1.0, 1.0]:
		var zz := -3.0
		while zz > -t + 1.0:
			kit.box(Transform3D(I, Vector3(sx * (HALL_HW - 0.12), HALL_H * 0.5, zz)), Vector3(0.24, HALL_H, 0.3), Color(0.1, 0.08, 0.16))
			kit.box(Transform3D(I, Vector3(sx * (HALL_HW - 0.245), HALL_H * 0.5 + 0.4, zz)), Vector3(0.02, HALL_H - 1.4, 0.05), Color(0.6, 0.45, 1.0), true)
			zz -= 4.0
		var pz := -5.0
		var pk := 0
		while pz > -t + 2.0:
			var pc: Color = [Color(0.3, 0.9, 1.0), Color(1.0, 0.4, 0.8), Color(1.0, 0.84, 0.3)][(pk + int(sx > 0.0)) % 3]
			var px := sx * (HALL_HW - 0.03)
			var rot := Basis(Vector3.UP, -sx * PI * 0.5)
			kit.quad(Transform3D(rot, Vector3(px, 2.75, pz)), Vector2(1.2, 0.8), pc.darkened(0.78), true)
			kit.box(Transform3D(I, Vector3(px, 3.17, pz)), Vector3(0.03, 0.03, 1.24), pc, true)
			kit.box(Transform3D(I, Vector3(px, 2.33, pz)), Vector3(0.03, 0.03, 1.24), pc, true)
			# a little saucer outline on each poster
			kit.box(Transform3D(I, Vector3(px - sx * 0.005, 2.72, pz)), Vector3(0.02, 0.06, 0.6), pc.lightened(0.2), true)
			kit.box(Transform3D(I, Vector3(px - sx * 0.005, 2.82, pz)), Vector3(0.02, 0.14, 0.22), pc.lightened(0.2), true)
			pz -= 4.0
			pk += 1
	# Ceiling inside, with neon strips over the aisles.
	kit.quad(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, HALL_H - 0.001, -t * 0.5)), Vector2(HALL_HW * 2.0, t), Color(0.03, 0.025, 0.05))
	for x: float in [-4.2, 4.2]:
		kit.box(Transform3D(I, Vector3(x, HALL_H - 0.06, -t * 0.5 - 0.5)), Vector3(0.12, 0.05, t - 3.0), Color(0.35, 0.9, 1.0) if x < 0 else Color(1.0, 0.4, 0.85), true)
	for k in 5:
		kit.box(Transform3D(I, Vector3(0, HALL_H - 0.06, -3.0 - k * 5.0)), Vector3(HALL_HW * 1.6, 0.05, 0.08), Color(0.6, 0.45, 1.0), true)
	# Facade: neon outline, the door frame and a big sign.
	var fz := th + 0.02
	for y: float in [0.05, HALL_H - 0.05]:
		kit.box(Transform3D(I, Vector3(0, y, fz)), Vector3(HALL_HW * 2.0 + th * 2.0, 0.06, 0.04), Color(1.0, 0.35, 0.8), true)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(I, Vector3(sx * (HALL_HW + th), HALL_H * 0.5, fz)), Vector3(0.06, HALL_H, 0.04), Color(1.0, 0.35, 0.8), true)
		kit.box(Transform3D(I, Vector3(sx * (DOOR_HW + 0.05), DOOR_H * 0.5, fz)), Vector3(0.1, DOOR_H, 0.06), Color(0.3, 0.95, 1.0), true)
	kit.box(Transform3D(I, Vector3(0, DOOR_H + 0.05, fz)), Vector3(DOOR_HW * 2.0 + 0.2, 0.1, 0.06), Color(0.3, 0.95, 1.0), true)
	_sign("STARDUST ARCADE", Vector3(0, DOOR_H + 0.75, fz + 0.03), 0.011, Color(1.0, 0.84, 0.3), Color(1.0, 0.3, 0.6))
	# Lit windows either side of the door, and neon pillars.
	for sx: float in [-1.0, 1.0]:
		for w in 2:
			var wx := sx * (DOOR_HW + 1.6 + 2.4 * w)
			kit.quad(Transform3D(I, Vector3(wx, 1.6, fz + 0.005)), Vector2(1.8, 1.5), Color(0.28, 0.12, 0.4), true)
			kit.box(Transform3D(I, Vector3(wx, 0.82, fz + 0.01)), Vector3(1.9, 0.05, 0.05), Color(0.3, 0.95, 1.0), true)
			kit.box(Transform3D(I, Vector3(wx, 2.38, fz + 0.01)), Vector3(1.9, 0.05, 0.05), Color(0.3, 0.95, 1.0), true)
			# silhouettes of cabinets behind the glass
			for c in 3:
				kit.quad(Transform3D(I, Vector3(wx - 0.55 + 0.55 * c, 1.45, fz + 0.008)), Vector2(0.34, 1.2), Color(0.05, 0.03, 0.08), false)
				kit.quad(Transform3D(I, Vector3(wx - 0.55 + 0.55 * c, 1.62, fz + 0.01)), Vector2(0.24, 0.18), [Color(0.3, 0.95, 1.0), Color(1.0, 0.4, 0.8), Color(1.0, 0.84, 0.3)][(c + w) % 3], true)
		kit.box(Transform3D(I, Vector3(sx * (DOOR_HW + 0.45), HALL_H * 0.5, fz + 0.05)), Vector3(0.12, HALL_H - 0.2, 0.12), Color(1.0, 0.84, 0.3), true)
	_sign("30 GAMES  ·  OPEN ALL CYCLE", Vector3(0, DOOR_H + 0.3, fz + 0.03), 0.004, Color(0.4, 1.0, 1.0), Color(0.1, 0.3, 0.5))
	# The doors: two glass panels that slide apart, and the block they make while shut.
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.45, 0.8, 1.0, 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.metallic = 0.5
	gm.roughness = 0.05
	for sx: float in [-1.0, 1.0]:
		var d := Node3D.new()
		d.position = Vector3(sx * DOOR_HW * 0.5, 0, th * 0.5)
		add_child(d)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(DOOR_HW, DOOR_H, 0.05)
		mi.mesh = bm
		mi.material_override = gm
		mi.position = Vector3(0, DOOR_H * 0.5, 0)
		d.add_child(mi)
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.05, DOOR_H, 0.07)
		edge.mesh = em
		var ec := StandardMaterial3D.new()
		ec.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ec.albedo_color = Color(0.8, 0.95, 1.0)
		edge.material_override = ec
		edge.position = Vector3(-sx * DOOR_HW * 0.5, DOOR_H * 0.5, 0)
		d.add_child(edge)
		if sx < 0:
			_door_l = d
		else:
			_door_r = d
	var db := StaticBody3D.new()
	_door_col = CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(DOOR_HW * 2.0, DOOR_H, 0.3)
	_door_col.shape = dbs
	_door_col.position = Vector3(0, DOOR_H * 0.5, th * 0.5)
	db.add_child(_door_col)
	add_child(db)
	# Carpet.
	var floor_mi := MeshInstance3D.new()
	var fp := PlaneMesh.new()
	fp.size = Vector2(HALL_HW * 2.0, t)
	floor_mi.mesh = fp
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://shaders/arcade_carpet.gdshader")
	floor_mi.material_override = cm
	floor_mi.position = Vector3(0, 0.005, -t * 0.5)
	add_child(floor_mi)
	# Lights: a few coloured fills inside (cheap on phones: no shadows).
	for l: Array in [[Vector3(-4, 3.4, -6), Color(0.4, 0.9, 1.0), 1.6], [Vector3(4, 3.4, -12), Color(1.0, 0.45, 0.85), 1.6], [Vector3(0, 3.4, -20), Color(0.7, 0.55, 1.0), 1.8]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 11.0
		o.omni_attenuation = 1.2
		add_child(o)
	var porch := OmniLight3D.new()
	porch.position = Vector3(0, 3.5, 3.0)
	porch.light_color = Color(1.0, 0.7, 0.9)
	porch.light_energy = 2.0
	porch.omni_range = 9.0
	add_child(porch)
	# The high-score board on the back wall, above the pinball tables.
	_scoreboard(Vector3.ZERO)


func _wall_body(at: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = at
	sb.add_child(cs)
	add_child(sb)


func _sign(text_s: String, at: Vector3, px: float, c: Color, outline: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text_s
	l.font = ArcadeGame.font()
	l.font_size = 96
	l.pixel_size = px
	l.modulate = c * 1.3
	l.outline_size = 16
	l.outline_modulate = outline
	l.shaded = false
	l.position = at
	add_child(l)
	return l


var _boards: Array[Label3D] = []


func _scoreboard(_at: Vector3) -> void:
	var title := _sign("★ YOUR BEST SCORES ★", Vector3(0, 3.62, -HALL_D + 0.06), 0.0042, Color(1.0, 0.84, 0.3), Color(0.35, 0.05, 0.3))
	title.name = "BoardTitle"
	for k in 3:
		var b := Label3D.new()
		b.font = ArcadeGame.font()
		b.font_size = 48
		b.pixel_size = 0.0026
		b.modulate = Color(0.85, 0.95, 1.0)
		b.outline_size = 6
		b.outline_modulate = Color(0.05, 0.05, 0.2)
		b.shaded = false
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		b.width = 1500.0
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.position = Vector3(-4.6 + 4.6 * k, 3.38, -HALL_D + 0.06)
		add_child(b)
		_boards.append(b)
	update_scoreboard()


func update_scoreboard() -> void:
	var cols: Array = [[], [], []]
	var i := 0
	for d: Dictionary in ArcadeCatalog.all():
		cols[mini(i / 10, 2)].append("%s   %s" % [String(d.name), UiKit.num(ArcadeScores.best(String(d.id)))])
		i += 1
	for k in 3:
		_boards[k].text = "\n".join(cols[k])


## Cabinet places, nearest the door first: down the left wall, both sides of
## the middle island and the right wall; pinball tables along the back.
static func slots() -> Array:
	var out: Array = []
	for r in 8:
		var z := -4.6 - float(r) * 1.32
		out.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-HALL_HW + 0.55, 0, z)))
		out.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.45, 0, z)))
		out.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.45, 0, z)))
		out.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(HALL_HW - 0.55, 0, z)))
	return out


static func table_slots() -> Array:
	var out: Array = []
	for x: float in [0.0, -3.6, 3.6, -6.0, 6.0]:
		out.append(Transform3D(Basis(), Vector3(x, 0, -HALL_D + 1.3)))
	return out


func _place_cabinets(kit: ArcadeMesh) -> void:
	var up := slots()
	var tab := table_slots()
	var ui := 0
	var ti := 0
	for d: Dictionary in ArcadeCatalog.all():
		var cab := ArcadeCabinet.new()
		if String(d.get("kind", "upright")) == "table":
			cab.transform = tab[ti]
			ti += 1
		else:
			cab.transform = up[ui]
			ui += 1
		add_child(cab)
		cab.build(d, kit)
		cabinets.append(cab)
	# Covered cabinets where the rest of the 30 games will go.
	while ui < ArcadeCatalog.PLANNED_UPRIGHT and ui < up.size():
		ArcadeCabinet.covered(kit, up[ui], ui)
		_cover_body(up[ui], Vector3(0.82, 2.0, 0.82), Vector3(0, 1.0, 0))
		ui += 1
	while ti < ArcadeCatalog.PLANNED_TABLES and ti < tab.size():
		ArcadeCabinet.covered(kit, tab[ti], 100 + ti, true)
		_cover_body(tab[ti], Vector3(0.8, 1.2, 1.5), Vector3(0, 0.6, 0))
		ti += 1
	if ui < ArcadeCatalog.PLANNED_UPRIGHT or ArcadeCatalog.all().size() < ArcadeCatalog.PLANNED_UPRIGHT + ArcadeCatalog.PLANNED_TABLES:
		_sign("MORE GAMES COMING SOON", Vector3(0, 2.35, -4.12), 0.0018, Color(1.0, 0.84, 0.3), Color(0.3, 0.1, 0.3))


func _cover_body(xf: Transform3D, sz: Vector3, at: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = at
	sb.add_child(cs)
	sb.transform = xf
	add_child(sb)


# ---------------------------------------------------------------- the player and the saucer
func _make_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	cs.shape = cap
	cs.position = Vector3(0, 0.8, 0)
	player.add_child(cs)
	add_child(player)
	cam = Camera3D.new()
	cam.name = "Eyes"
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 600.0
	add_child(cam)
	cam.current = true


func _make_saucer() -> void:
	var look := Save.player_look()
	saucer = SaucerModel.new()
	saucer.name = "Saucer"
	add_child(saucer)
	saucer.build(look)
	pilot = saucer.pilot_model
	_h = float(pilot.get("_h")) if pilot.get("_h") != null else 0.3
	# Scale the craft so its pilot, standing, sees from eye height.
	_s = clampf(EYE / (3.16 * _h), 1.2, 3.2)
	saucer.scale = Vector3.ONE * _s
	_hover = 0.55 * _s
	saucer.position = PAD + Vector3(0, _hover, 0)
	if saucer.canopy:
		_canopy_rest = saucer.canopy.transform
	# Collide with the craft (walk round it, not through it).
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = saucer.rim_r * _s * 0.85
	cyl.height = 2.0
	cs.shape = cyl
	sb.add_child(cs)
	sb.position = PAD + Vector3(0, 1.0, 0)
	add_child(sb)
	walk_start = PAD + Vector3(0, 0, -(saucer.rim_r * _s + 1.4))
	_out_cam = Transform3D(Basis(), PAD + Vector3(7.5, 3.4, 10.0)).looking_at(PAD + Vector3(0, 1.5, -2.0))


## Legs and boots for the seated cockpit pilot, so they can stand and walk
## (the race never shows below the waist).
func _add_legs() -> void:
	if _legs:
		return
	_legs = Node3D.new()
	_legs.name = "Legs"
	var pid := String(Save.player_look().get("pilot", "zib"))
	var lk: Dictionary = PilotModel.LOOKS.get(pid, PilotModel.LOOKS.zib)
	var suit := StandardMaterial3D.new()
	suit.albedo_color = lk.get("suit", Color(0.8, 0.8, 0.9))
	suit.roughness = 0.6
	var boot := StandardMaterial3D.new()
	boot.albedo_color = Color(lk.get("trim", Color(0.3, 0.3, 0.35))).darkened(0.35)
	boot.metallic = 0.4
	boot.roughness = 0.35
	var h := _h
	var hip := MeshInstance3D.new()
	var hc := CapsuleMesh.new()
	hc.radius = 0.25 * h
	hc.height = 0.95 * h
	hip.mesh = hc
	hip.material_override = suit
	hip.position = Vector3(0, -1.62 * h, 0.02 * h)
	hip.rotation_degrees = Vector3(0, 0, 90)
	_legs.add_child(hip)
	for sx: float in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var lc := CapsuleMesh.new()
		lc.radius = 0.16 * h
		lc.height = 1.25 * h
		leg.mesh = lc
		leg.material_override = suit
		leg.position = Vector3(sx * 0.27 * h, -2.25 * h, 0.02 * h)
		_legs.add_child(leg)
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3 * h, 0.2 * h, 0.5 * h)
		b.mesh = bm
		b.material_override = boot
		b.position = Vector3(sx * 0.27 * h, -2.86 * h, -0.08 * h)
		_legs.add_child(b)
	pilot.add_child(_legs)
	# Arms down by the sides instead of on the yoke.
	var arms: Variant = pilot.get("_arms")
	if arms is Array:
		for a: Node3D in arms:
			a.rotation = Vector3(deg_to_rad(-78.0), 0, 0)


# ---------------------------------------------------------------- the landing and climb-out
## Place everything for intro time t (0 .. T_EYES); t >= T_EYES hands over control.
func set_intro(t: float) -> void:
	intro_t = t
	if t < T_LAND:
		var k := t / T_LAND
		var e := 1.0 - pow(1.0 - k, 3.0)
		saucer.position = PAD + Vector3(0, _hover + 16.0 * (1.0 - e), 9.0 * (1.0 - e))
		saucer.rotation = Vector3(0.25 * (1.0 - e), 0.9 * (1.0 - e), 0)
		_set_cockpit(false)
		pilot.visible = true
		cam.global_transform = _out_cam.looking_at(saucer.global_position + Vector3(0, 0.6, 0))
		return
	saucer.position = PAD + Vector3(0, _hover, 0)
	saucer.rotation = Vector3.ZERO
	if t < T_COCKPIT:
		# From the cockpit: the arcade through the canopy.
		var eye := saucer.pivot.to_global(saucer.eye)
		var look_k := (t - T_LAND) / (T_COCKPIT - T_LAND)
		var xf := Transform3D(Basis.from_euler(Vector3(-0.08 + 0.03 * sin(look_k * 3.0), 0.12 * sin(look_k * 2.2), 0)), eye)
		cam.global_transform = xf
		cam.near = 0.02
		pilot.visible = false
		_set_cockpit(true)
		_open_canopy(clampf((t - (T_COCKPIT - 1.2)) / 1.2, 0.0, 1.0))
		return
	_set_cockpit(false)
	cam.near = 0.05
	_open_canopy(1.0)
	if t < T_CLIMB:
		_climb((t - T_COCKPIT) / (T_CLIMB - T_COCKPIT))
		var side := Transform3D(Basis(), PAD + Vector3(5.2, 2.7, 1.5))
		cam.global_transform = side.looking_at(pilot.global_position + Vector3(0, -0.4, 0) if pilot.get_parent() == self else PAD + Vector3(0, 1.8, -1.0))
		return
	_climb(1.0)
	if t < T_EYES:
		var k2 := smoothstep(0.0, 1.0, (t - T_CLIMB) / (T_EYES - T_CLIMB))
		var to := Transform3D(Basis(), walk_start + Vector3(0, EYE, 0))
		var from := Transform3D(Basis(), PAD + Vector3(5.2, 2.7, 1.5)).looking_at(pilot.global_position + Vector3(0, -0.4, 0))
		cam.global_transform = from.interpolate_with(to, k2)
		pilot.visible = k2 < 0.85
		return
	# Hand over: you are the pilot now.
	pilot.visible = false
	player.global_position = walk_start
	yaw = 0.0
	pitch = -0.06
	_place_cam()
	_set_state("walk")


func _set_cockpit(on: bool) -> void:
	if on and saucer.cockpit == null:
		saucer.set_cockpit_layer(CK_MASK)
	if saucer.cockpit:
		saucer.cockpit.visible = on
		if on:
			saucer.cockpit.global_transform = cam.global_transform


func _open_canopy(k: float) -> void:
	if saucer.canopy == null:
		return
	var e := smoothstep(0.0, 1.0, k)
	var xf := _canopy_rest
	xf.origin += Vector3(0, 0.9 * e, 0.55 * e)
	xf.basis = Basis(Vector3.RIGHT, -0.9 * e) * _canopy_rest.basis
	saucer.canopy.transform = xf


## k 0..1: stand up in the seat, step onto the rim, hop down to the pad.
func _climb(k: float) -> void:
	if pilot.get_parent() != self:
		_pilot_seat = pilot.global_transform
		var keep := pilot.global_transform
		pilot.get_parent().remove_child(pilot)
		add_child(pilot)
		pilot.global_transform = keep
		_add_legs()
	pilot.visible = true
	var seat := _pilot_seat.origin
	var stand_y := 2.96 * _h * _s
	var ground := walk_start + Vector3(0, stand_y, 0)
	var up := seat + Vector3(0, 1.25 * _h * _s, 0)
	var rim := Vector3(0, seat.y + 0.9 * _h * _s, PAD.z - saucer.rim_r * _s * 0.75)
	var p: Vector3
	if k < 0.35:
		p = seat.lerp(up, smoothstep(0.0, 1.0, k / 0.35))
	elif k < 0.6:
		p = up.lerp(rim, smoothstep(0.0, 1.0, (k - 0.35) / 0.25))
	else:
		var j := (k - 0.6) / 0.4
		p = rim.lerp(ground, j)
		p.y += sin(j * PI) * 0.8 * _h * _s
	pilot.global_position = p
	pilot.global_basis = Basis.from_scale(Vector3.ONE * _s)


func skip_intro() -> void:
	if state == "intro":
		set_intro(T_EYES)


# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	if state == "intro":
		set_intro(intro_t + dt)
	elif state == "walk":
		_look(dt)
		_place_cam()
		_update_focus()
	_doors(dt)
	_screens(dt)
	if _hint_t > 0.0 and state == "walk":
		_hint_t -= dt
		_hint.modulate.a = clampf(_hint_t, 0.0, 1.0)
	if _hud:
		_hud.visible = state == "walk"
		_touch_layer.queue_redraw()


func _physics_process(dt: float) -> void:
	if state != "walk":
		return
	var mv := _move_input()
	var basis_y := Basis(Vector3.UP, yaw)
	var wish := basis_y * Vector3(mv.x, 0, -mv.y)
	player.velocity = wish * SPEED
	var before := player.global_position
	player.move_and_slide()
	player.global_position.y = 0.0
	var d := player.global_position.distance_to(before)
	walked += d
	_step_acc += d
	if _step_acc > 0.75:
		_step_acc = 0.0
		Audio.play("arc_step", -14.0, 0.9 + randf() * 0.2)


## Walk input from keys, pad, the touch joystick or a test (x strafe, y forward).
func _move_input() -> Vector2:
	var v := debug_move
	var k := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	v += Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_W, KEY_UP) - k.call(KEY_S, KEY_DOWN))
	for dev in InputRouter.pads():
		var s := Vector2(InputRouter.pad_axis(dev, JOY_AXIS_LEFT_X), -InputRouter.pad_axis(dev, JOY_AXIS_LEFT_Y))
		if s.length() > InputRouter.DEAD:
			v += s
		v += Vector2(float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)))
	if _move_id >= 0:
		var t := (_move_knob - _move_base) / 70.0
		v += Vector2(t.x, -t.y)
	return v.limit_length(1.0)


func _look(dt: float) -> void:
	var r := debug_look
	# J / L turn too (E plays, so it doesn't turn).
	r.x += (float(Input.is_physical_key_pressed(KEY_L)) - float(Input.is_physical_key_pressed(KEY_J))) * 1.8
	for dev in InputRouter.pads():
		var s := Vector2(InputRouter.pad_axis(dev, JOY_AXIS_RIGHT_X), InputRouter.pad_axis(dev, JOY_AXIS_RIGHT_Y))
		if s.length() > InputRouter.DEAD:
			r += s * LOOK_PAD
	yaw -= r.x * dt
	pitch = clampf(pitch - r.y * dt, -1.1, 1.0)


func _place_cam() -> void:
	player.rotation = Vector3(0, yaw, 0)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), player.global_position + Vector3(0, EYE, 0))


func _update_focus() -> void:
	var p := player.global_position
	var fwd := -cam.global_basis.z
	var best: ArcadeCabinet = null
	var best_d := REACH
	for c in cabinets:
		var sp := c.stand_point()
		var dd := Vector2(sp.x - p.x, sp.z - p.z).length()
		if dd > best_d:
			continue
		var to := (c.screen_center() - cam.global_position).normalized()
		if fwd.dot(to) < 0.35:
			continue
		best = c
		best_d = dd
	if best != focus_cab:
		if focus_cab:
			focus_cab.set_focused(false)
		focus_cab = best
		if focus_cab:
			focus_cab.set_focused(true)
	# Offer the flight home once you've been away and walked back to the craft.
	if Vector2(p.x - PAD.x, p.z - PAD.z).length() > saucer.rim_r * _s + 3.5:
		_left_pad = true
	at_saucer = focus_cab == null and _left_pad and Vector2(p.x - PAD.x, p.z - PAD.z).length() < saucer.rim_r * _s + 2.4
	if focus_cab:
		_prompt.text = ("▶ Resume  " if focus_cab.held else "▶ Play  ") + String(focus_cab.def.name)
		_prompt.visible = true
	elif at_saucer:
		_prompt.text = "▲ Fly home"
		_prompt.visible = true
	else:
		_prompt.visible = false


func _doors(dt: float) -> void:
	var p := player.global_position if state != "intro" else cam.global_position
	var near := Vector2(p.x, p.z - 0.2).length() < 4.0 and absf(p.x) < 3.5
	var want := 1.0 if near else 0.0
	if want > door_open and not _door_sound and state == "walk":
		_door_sound = true
		Audio.play("arc_door", -8.0)
	if want == 0.0:
		_door_sound = false
	door_open = move_toward(door_open, want, dt * 1.8)
	var e := smoothstep(0.0, 1.0, door_open)
	_door_l.position.x = -DOOR_HW * 0.5 - DOOR_HW * 0.92 * e
	_door_r.position.x = DOOR_HW * 0.5 + DOOR_HW * 0.92 * e
	_door_col.disabled = door_open > 0.6


## Only the nearest few screens in view play live; the rest keep their picture.
func _screens(dt: float) -> void:
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var ranked: Array = []
	for c in cabinets:
		var to := c.screen_center() - from
		var d := to.length()
		var in_view := fwd.dot(to / maxf(d, 0.01)) > 0.2
		ranked.append([d if in_view else d + 100.0, c])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for k in ranked.size():
		var c: ArcadeCabinet = ranked[k][1]
		c.live = state != "play" and k < LIVE_SCREENS and float(ranked[k][0]) < 14.0
		c.tick(dt)


# ---------------------------------------------------------------- playing a cabinet
func interact() -> void:
	if state != "walk":
		return
	if focus_cab:
		play_cabinet(focus_cab)
	elif at_saucer:
		fly_home()


func play_cabinet(cab: ArcadeCabinet) -> void:
	if state == "play" or cab == null:
		return
	InputRouter.release_mouse()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_release_touch()
	# Stand square in front of it, so pausing brings you back facing it.
	player.global_position = Vector3(cab.stand_point().x, 0, cab.stand_point().z)
	var to := cab.screen_center() - (player.global_position + Vector3(0, EYE, 0))
	yaw = atan2(-to.x, -to.z)
	pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.4)
	_place_cam()
	var resume := cab.held != null
	var g: ArcadeGame
	if resume:
		g = cab.release()
	else:
		g = ArcadeCatalog.make(cab.id)
		g.setup(randi(), false)
	playing_cab = cab
	screen = ArcadeScreen.new()
	screen.name = "ArcadeScreen"
	_ui.add_child(screen)
	screen.open(cab.def, g, resume)
	screen.paused.connect(_on_paused)
	screen.closed.connect(_on_closed)
	Audio.play("arc_coin", -6.0)
	_set_state("play")


func _on_paused(g: ArcadeGame) -> void:
	if playing_cab:
		playing_cab.hold(g)
	_close_screen()
	_toast("Paused on the cabinet: press Play to resume")


func _on_closed(_score: int) -> void:
	_close_screen()
	update_scoreboard()
	if playing_cab:
		playing_cab.redraw()


func _close_screen() -> void:
	if screen:
		screen.queue_free()
		screen = null
	_set_state("walk")


func fly_home() -> void:
	if state == "leave":
		return
	_set_state("leave")
	# A game left paused on a cabinet still counts its score.
	for c in cabinets:
		if c.held:
			ArcadeScores.record(c.id, c.held.score)
	InputRouter.release_mouse()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play("arc_warp", -6.0)
	Game.go_menu()


func _set_state(s: String) -> void:
	if state == s:
		return
	state = s
	state_changed.emit(s)


# ---------------------------------------------------------------- UI and input
func _make_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.theme = UiKit.theme()
	_ui.add_child(_hud)
	_touch_layer = Control.new()
	_touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.add_to_group("touch_scroll_ignore")
	_touch_layer.draw.connect(_draw_touch)
	_hud.add_child(_touch_layer)
	_home_btn = UiKit.button("⌂ Home", func() -> void: fly_home(), 24, 150)
	_hud.add_child(_home_btn)
	UiKit.place(_home_btn, Vector2.ZERO, Vector2(20, 16), Vector2(150, 58))
	_prompt = UiKit.button("▶ Play", func() -> void: interact(), 30, 360)
	_prompt.visible = false
	_hud.add_child(_prompt)
	UiKit.place(_prompt, Vector2(0.5, 1.0), Vector2(-200, -150), Vector2(400, 70))
	var touchy := InputRouter.touch_seen or Game.handheld()
	var hint := "Left thumb: walk   ·   Right thumb: look   ·   Tap a cabinet to play" if touchy else \
		"WASD: walk   ·   Mouse: look (click first)   ·   E or Enter: play   ·   Pad: sticks + A"
	_hint = UiKit.label(hint, 20, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_hud.add_child(_hint)
	UiKit.place(_hint, Vector2(0.5, 1.0), Vector2(-500, -60), Vector2(1000, 40))
	_toast_l = UiKit.label("", 24, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_l.modulate.a = 0.0
	_ui.add_child(_toast_l)
	UiKit.place(_toast_l, Vector2(0.5, 0.0), Vector2(-450, 90), Vector2(900, 40))
	var skip := UiKit.label("Tap or press any key to skip", 18, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	skip.name = "SkipHint"
	_ui.add_child(skip)
	UiKit.place(skip, Vector2(0.5, 1.0), Vector2(-300, -50), Vector2(600, 30))
	state_changed.connect(func(s: String) -> void:
		if is_instance_valid(skip):
			skip.visible = s == "intro")


func _toast(s: String) -> void:
	_toast_l.text = s
	_toast_l.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(_toast_l, "modulate:a", 0.0, 0.6)


func _draw_touch() -> void:
	if _move_id >= 0:
		_touch_layer.draw_circle(_move_base, 70.0, Color(1, 1, 1, 0.08))
		_touch_layer.draw_arc(_move_base, 70.0, 0.0, TAU, 40, Color(UiKit.CYAN, 0.5), 2.0)
		_touch_layer.draw_circle(_move_knob, 30.0, Color(UiKit.CYAN, 0.35))


func _release_touch() -> void:
	_move_id = -1
	_look_id = -1
	debug_move = Vector2.ZERO


func _unhandled_input(e: InputEvent) -> void:
	if state == "intro":
		if (e is InputEventKey and e.pressed) or (e is InputEventScreenTouch and e.pressed) \
				or (e is InputEventMouseButton and e.pressed) or (e is InputEventJoypadButton and e.pressed):
			skip_intro()
			get_viewport().set_input_as_handled()
		return
	if state != "walk":
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).physical_keycode
		if kc in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
			interact()
		elif kc == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				_toast("Walk back to your saucer, or press Home, to leave")
		elif kc == KEY_H:
			fly_home()
	elif e is InputEventJoypadButton and e.pressed:
		var jb := (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_A:
			interact()
		elif jb == JOY_BUTTON_BACK or jb == JOY_BUTTON_Y:
			fly_home()
	elif e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if not InputRouter.touch_seen and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and focus_cab:
			interact()
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var r := (e as InputEventMouseMotion).relative
		yaw -= r.x * LOOK_MOUSE
		pitch = clampf(pitch - r.y * LOOK_MOUSE, -1.1, 1.0)
	elif e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		var vs := get_viewport().get_visible_rect().size
		if st.pressed:
			if st.position.x < vs.x * 0.45 and _move_id < 0:
				_move_id = st.index
				_move_base = st.position
				_move_knob = st.position
			elif _look_id < 0:
				_look_id = st.index
				_look_last = st.position
				_look_travel = 0.0
				_look_start_ms = Time.get_ticks_msec()
		else:
			if st.index == _move_id:
				_move_id = -1
			elif st.index == _look_id:
				_look_id = -1
				if _look_travel < 14.0 and Time.get_ticks_msec() - _look_start_ms < 400:
					_tap(st.position)
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		if sd.index == _move_id:
			_move_knob = _move_base + (sd.position - _move_base).limit_length(70.0)
		elif sd.index == _look_id:
			var d := sd.position - _look_last
			_look_last = sd.position
			_look_travel += d.length()
			yaw -= d.x * LOOK_TOUCH
			pitch = clampf(pitch - d.y * LOOK_TOUCH, -1.1, 1.0)


## A tap on the 3D view: play the cabinet whose screen (or body) was tapped,
## if it's close enough; tap the saucer to fly home.
func _tap(p: Vector2) -> void:
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 6.0)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var n: Node = hit.collider
	while n and not (n is ArcadeCabinet) and n != self:
		n = n.get_parent()
	if n is ArcadeCabinet:
		var c := n as ArcadeCabinet
		if c.stand_point().distance_to(player.global_position) < 3.2:
			play_cabinet(c)
		else:
			_toast("Walk closer to play " + String(c.def.name))
	elif at_saucer:
		fly_home()

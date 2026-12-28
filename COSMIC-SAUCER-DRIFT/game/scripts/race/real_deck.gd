class_name RealDeck
extends CockpitDash
## The realistic cockpit's live side: screens, controls, warnings and the
## driver, on the modelled deck (CockpitShell). Same instruments, numbers and
## events as CockpitDash, which stays as "Cockpit detail: Classic".

var shell: CockpitShell
var driver: CockpitDriver
var _rest := {}                       # screen frame -> its place on the deck
var _yoke_at := Vector3.ZERO
var _slider: Node3D
var _slider_at: Transform3D
var _dials: Array[Node3D] = []
var _dial_at: Array[Transform3D] = []
var _boot := 0.0                      # seconds since the screens were switched on
var _booted := false
var _g := Vector3.ZERO                # push on everything in the cabin, about 1 at full throttle
var _speed_was := 0.0
var _vy_was := 0.0
var _jolt := 0.0
var _item_t := 0.0                    # the thumb is on the item button
var _had := ""


func setup(p_race: Node, p_racer: Racer, p_theme: Dictionary, mask: int) -> void:
	shell = get_parent().get_node_or_null("CockpitShell")
	if p_race:
		shell.sun = p_race.get("_sun")
	super(p_race, p_racer, p_theme, mask)
	name = "CockpitDash"


func set_layer(mask: int) -> void:
	super(mask)
	if shell:
		shell.set_layer(mask)


## The cowl's edge at x: (up, ahead), as make_cockpit.py shapes it.
static func lip(x: float) -> Vector2:
	var a := absf(x)
	return Vector2(-0.150 - 0.012 * cos(minf(a / 0.42, 1.0) * PI) - 0.03 * maxf(0.0, a - 0.6), 0.985 - 0.40 * x * x)


## A spot on top of the cowl: x across, `back` metres on from its edge.
static func on_cowl(x: float, back: float, lift := 0.0) -> Vector3:
	var l := lip(x)
	return Vector3(x, l.x + 0.024 - maxf(0.0, back - 0.16) * 0.09 + lift, -(l.y + back))


## Each premium craft keeps its own character on the new deck.
func _build_body() -> void:
	_strips.append(shell.strip)
	match String(theme.get("pattern", "plain")):
		"ribs":
			# Solar sail: gold battens fanning over the cowl, two real tension gauges.
			var gold := _mat(Color(1.0, 0.82, 0.38), 0.22, 1.0)
			for k in 13:
				var x := (float(k) - 6.0) / 6.0 * 0.86
				_bar(on_cowl(x, 0.165, 0.002), on_cowl(x * 1.12, 0.46, 0.004), 0.011, gold)
			for sx: float in [-1.0, 1.0]:
				_tension_gauge(on_cowl(sx * 0.335, 0.05, 0.045), gold)
		"stealth":
			# Phantom: pulsing seams across faceted plates.
			var plate := _mat(Color(0.05, 0.06, 0.09), 0.6, 0.4)
			for sx: float in [-1.0, 1.0]:
				_bar(on_cowl(sx * 0.12, 0.17, 0.003), on_cowl(sx * 0.62, 0.42, 0.004), 0.006, shell.strip)
				_bar(on_cowl(sx * 0.86, 0.17, 0.003), on_cowl(sx * 0.40, 0.44, 0.004), 0.006, shell.strip)
				_box(on_cowl(sx * 0.46, 0.27, 0.0), Vector3(0.34, 0.02, 0.17), plate, Vector3(2.0, sx * -16.0, sx * 3.0))
		"scales":
			# Dragon: ridged horns along the cowl.
			var horn := _mat(Color(0.2, 0.07, 0.05), 0.32, 0.2)
			for k in 11:
				var x := (float(k) - 5.0) * 0.17
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.02
				cm.height = 0.075 - absf(x) * 0.02
				cm.radial_segments = 10
				_mi(cm, horn, Transform3D(Basis.from_euler(Vector3(-0.95, 0, 0)), on_cowl(x, 0.19, 0.012)))
			_bar(on_cowl(-0.5, 0.36, 0.0), on_cowl(0.5, 0.36, 0.0), 0.008, shell.strip)
		"hex":
			# Dyson: bolts along the cowl and a row of collector lamps.
			var bolt := _mat(Color(0.55, 0.52, 0.48), 0.3, 1.0)
			for k in 14:
				var cm := CylinderMesh.new()
				cm.top_radius = 0.009
				cm.bottom_radius = 0.009
				cm.height = 0.01
				cm.radial_segments = 6
				_mi(cm, bolt, Transform3D(Basis.IDENTITY, on_cowl((float(k) - 6.5) * 0.13, 0.185, 0.0)))
			for k in 6:
				var lamp := _mat(Color(1.0, 0.55, 0.12), 0.4, 0.0, 0.3)
				_collectors.append(lamp)
				_box(on_cowl((float(k) - 2.5) * 0.05, 0.125, 0.01), Vector3(0.036, 0.016, 0.02), lamp)


func _tension_gauge(at: Vector3, gold: Material) -> void:
	var g := Node3D.new()
	g.transform = Transform3D(Basis.looking_at(at.normalized(), Vector3.UP), at)
	add_child(g)
	var turn := Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3(0, 0, -0.01))
	var cm := CylinderMesh.new()
	cm.top_radius = 0.040
	cm.bottom_radius = 0.045
	cm.height = 0.024
	cm.radial_segments = 28
	_mi(cm, gold, turn, g)
	var face := CylinderMesh.new()
	face.top_radius = 0.035
	face.bottom_radius = 0.035
	face.height = 0.004
	face.radial_segments = 24
	turn.origin.z = 0.002
	_mi(face, _mat(Color(0.98, 0.95, 0.86), 0.5, 0.0, 0.25), turn, g)
	var needle := Node3D.new()
	needle.position = Vector3(0, 0, 0.006)
	g.add_child(needle)
	_box(Vector3(0, 0.013, 0), Vector3(0.0035, 0.032, 0.002), _mat(Color(0.8, 0.1, 0.05), 0.4), Vector3.ZERO, needle)
	_needles.append(needle)


## The instruments' picture is as sharp as the window can show, up to what
## the graphics setting allows (a 4K screen gets a 2K-wide picture on Ultra).
func _build_atlas() -> void:
	super()
	var win := Vector2(DisplayServer.window_get_size()) if DisplayServer.get_name() != "headless" else Vector2(1280, 720)
	var wide := maxf(win.x, win.y * 0.9)
	var cap: int = {"low": 768, "medium": 1024, "high": 1536, "ultra": 2048}.get(Game.quality(), 1024)
	var px := clampi(int(ceil(wide * 0.6 / 64.0)) * 64, 640, cap)
	_atlas.size = Vector2i(px, px >> 1)
	_screen.queue_free()
	_screen = DashScreenHD.new()
	_screen.size = Vector2(_atlas.size)
	_screen.setup(self)
	_atlas.add_child(_screen)


## The realistic alien on the pilot camera. Low graphics gets a smaller,
## slower picture (a few new ones a second), but still a living face.
func _build_portrait() -> void:
	if not AlienHead.has(String(racer.pilot.get("id", ""))):
		super()
		return
	var face := AlienPortrait.new()
	_portrait = face
	_portrait.name = "PortraitView"
	add_child(_portrait)
	var px: int = {"low": 192, "medium": 256, "high": 384, "ultra": 512}.get(Game.quality(), 256)
	face.glow = screen_c
	face.setup(racer, px, true, {"low": 8.0, "medium": 15.0}.get(Game.quality(), 30.0))


func _build_screens() -> void:
	for key: String in ["main", "top", "map", "comms", "nav", "portrait"]:
		var pod: Node3D = shell.nodes["Pod_" + key]
		_holders[key] = pod
		_rest[key] = pod.transform
		_sizes[key] = CockpitShell.SCREENS[key]
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/screen_glass.gdshader")
		m.set_shader_parameter("tint", screen_c)
		m.set_shader_parameter("marks", load("res://assets/cockpit/marks.png"))
		m.set_shader_parameter("aspect", _sizes[key])
		m.set_shader_parameter("sun_detail", 0.0 if Game.quality() == "low" else 1.0)
		m.set_shader_parameter("sun_in", Vector3(0, -1, 0))
		shell.sunlit.append(m)
		if key == "portrait":
			m.set_shader_parameter("screen_tex", _portrait.get_texture())
			m.set_shader_parameter("feed", 1.0)
		else:
			var r: Rect2 = DashScreenHD.REGION[key]
			m.set_shader_parameter("screen_tex", _atlas.get_texture())
			m.set_shader_parameter("uv_rect", Vector4(r.position.x / DashScreen.DESIGN.x, r.position.y / DashScreen.DESIGN.y,
				r.size.x / DashScreen.DESIGN.x, r.size.y / DashScreen.DESIGN.y))
		(shell.glass[key] as MeshInstance3D).material_override = m
		_screen_mats.append(m)
	_parts += shell.meshes.size()


## Screens keep their places on the deck; on tall screens (a phone held
## upright) the side ones move in so they stay in view.
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size if get_viewport() else Vector2(16, 9)
	_tall = vs.y > vs.x
	var tall := {
		"main": [Vector3(0, -0.42, -0.88), 0.86], "top": [Vector3(0, -0.215, -0.92), 0.72],
		"map": [Vector3(-0.475, -0.40, -0.80), 0.70], "portrait": [Vector3(0.475, -0.40, -0.80), 0.70],
		"nav": [Vector3(-0.42, -0.215, -0.87), 0.60], "comms": [Vector3(0.42, -0.215, -0.87), 0.60]}
	for key: String in _holders:
		var h: Node3D = _holders[key]
		if _tall and tall.has(key):
			var p: Vector3 = tall[key][0]
			var k: float = tall[key][1]
			h.transform = Transform3D((Basis.looking_at(p.normalized(), Vector3.UP) * CockpitShell.POD_TURN.inverse()).scaled(Vector3.ONE * k), p)
		else:
			h.transform = _rest[key]
	# There's room below on a tall screen: the hands go under the screens.
	_yoke.position = _yoke_at + (Vector3(0, -0.13, 0.05) if _tall else Vector3.ZERO)
	_yoke_z = _yoke.position.z
	if driver:
		driver.plant(Transform3D(Basis.IDENTITY, _yoke.position))


func _build_controls() -> void:
	_yoke = shell.nodes["Yoke"]
	_yoke_at = _yoke.position
	_yoke_z = _yoke.position.z
	# The throttle slides in its slot; the base class turns this hidden lever
	# and _animate() reads it.
	_throttle = Node3D.new()
	add_child(_throttle)
	_slider = shell.nodes["Throttle"]
	_slider_at = _slider.transform
	# Five toggle levers that flip with what's going on.
	var lever: MeshInstance3D = shell.nodes["Lever"]
	var at := lever.transform
	for k in 5:
		var seat := Node3D.new()
		seat.transform = at.translated_local(Vector3(0.047 * float(k), 0, 0)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		shell.add_child(seat)
		var l: MeshInstance3D = lever if k == 0 else lever.duplicate()
		if k == 0:
			shell.remove_child(lever)
		else:
			shell.meshes.append(l)
		l.transform = Transform3D.IDENTITY
		seat.add_child(l)
		l.rotation.x = -0.45
		_switches.append(l)
	# Needles of the two round gauges.
	var needle: MeshInstance3D = shell.nodes["Needle"]
	for k in 2:
		var n: MeshInstance3D = needle if k == 0 else needle.duplicate()
		if k == 1:
			shell.add_child(n)
			shell.meshes.append(n)
			n.transform = needle.transform.translated_local(Vector3(0.124, 0, 0))
		_dials.append(n)
		_dial_at.append(n.transform)


func _build_hands() -> void:
	driver = CockpitDriver.new()
	driver.name = "Driver"
	driver.setup(racer.pilot)
	driver.hold(_yoke, shell)
	shell.meshes.append_array(driver.meshes)
	_parts += driver.meshes.size()
	# The heartbeat on the wrist computer.
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/screen_glass.gdshader")
	var r: Rect2 = DashScreenHD.REGION.wrist
	m.set_shader_parameter("tint", screen_c)
	m.set_shader_parameter("marks", load("res://assets/cockpit/marks.png"))
	m.set_shader_parameter("aspect", CockpitDriver.WRIST_SCREEN)
	m.set_shader_parameter("sun_detail", 0.0)
	m.set_shader_parameter("screen_tex", _atlas.get_texture())
	m.set_shader_parameter("uv_rect", Vector4(r.position.x / DashScreen.DESIGN.x, r.position.y / DashScreen.DESIGN.y,
		r.size.x / DashScreen.DESIGN.x, r.size.y / DashScreen.DESIGN.y))
	driver.wrist_glass.material_override = m
	shell.sunlit.append(m)
	_screen_mats.append(m)


func _animate(dt: float) -> void:
	super(dt)
	var thr := clampf(inverse_lerp(0.55, -0.45, _throttle.rotation.x), -0.2, 1.0)
	_slider.transform = _slider_at.translated_local(Vector3(0, 0, lerpf(0.062, -0.055, thr)))
	# Gauges: cabin air breathes slowly; pressure follows speed.
	var ratio := clampf(racer.fwd_speed / maxf(racer.max_speed, 1.0), 0.0, 1.35)
	var want := [0.62 + 0.03 * sin(t * 0.9), 0.15 + ratio * 0.55]
	for k in _dials.size():
		var a := lerpf(-135.0, 135.0, clampf(want[k], 0.0, 1.0)) + sin(t * 31.0 + float(k)) * ratio * 0.6
		_dials[k].transform = _dial_at[k] * Transform3D(Basis(Vector3.UP, -deg_to_rad(a)), Vector3.ZERO)
	var on := _switch_on(dt)
	# A boost lights the cabin up, but you must still read the screens.
	if _light:
		_light.light_energy = 0.40 + _flare * 0.55
	var strips := 1.0 + (shell.strip.emission_energy_multiplier / CockpitShell.STRIP_E - 1.0) * 0.45
	shell.set_glow(strips * lerpf(0.25, 1.0, on), (1.0 - flicker * 0.6) * on)
	var bad: bool = warn.hull or warn.energy or warn.heat
	shell.set_alarm(move_toward(shell._alarm, (0.55 + 0.35 * sin(t * 5.0)) if bad else 0.0, dt * 3.0))
	_feel(dt, ratio)


## The screens wake one after the other the first time the cockpit is shown
## in a race. Returns how far on everything is (0..1).
func _switch_on(dt: float) -> float:
	if _booted:
		return 1.0
	_boot += dt
	if bool(Save.setting("reduce_motion")):
		_boot = 9.0
	for k in _screen_mats.size():
		_screen_mats[k].set_shader_parameter("power", clampf((_boot - 0.12 - 0.13 * float(k)) / 0.42, 0.0, 1.0))
	_booted = _boot > 1.6
	return clampf(_boot / 0.9, 0.0, 1.0)


## The craft's push and shaking reach the deck, the arms and the face; the
## fingers work the controls you are really using.
func _feel(dt: float, ratio: float) -> void:
	var calm := bool(Save.setting("reduce_motion"))
	var h := maxf(dt, 0.001)
	var ahead := clampf((racer.fwd_speed - _speed_was) / h / 30.0, -2.0, 2.0)
	var vy := clampf((racer.velocity.y - _vy_was) / h / 40.0, -2.0, 2.0)
	_speed_was = racer.fwd_speed
	_vy_was = racer.velocity.y
	_g = _g.lerp(Vector3(-racer.in_steer * minf(ratio, 1.0), vy, ahead), 1.0 - exp(-7.0 * dt))
	if flicker > 0.6 and _jolt < flicker:
		_jolt = flicker
	_jolt = maxf(0.0, _jolt - dt * 2.4)
	var buzz := 0.0 if calm else ratio * ratio * 0.00055 + _flare * 0.0008 + _jolt * _jolt * 0.010
	var off := Vector3(sin(t * 83.0), sin(t * 97.0 + 1.0), sin(t * 61.0 + 2.0)) * buzz
	if not calm:
		off += Vector3(_g.x * 0.0025, -_g.y * 0.004, _g.z * 0.004)
	shell.position = off
	position = off
	# Thumb on the item button as the item leaves; the other on boost.
	if (_had != "" and racer.item == "") or racer.in_item:
		_item_t = 0.22
	_had = racer.item
	_item_t = maxf(0.0, _item_t - dt)
	var right := Vector4(1.0 if racer.boost_time > 0.0 or racer.in_wonder else 0.0, clampf(racer.in_throttle, 0.0, 1.0), 0.0, 0.0)
	var left := Vector4(1.0 if _item_t > 0.0 else 0.0, 1.0 if racer.in_drift or racer.in_glide else clampf(racer.in_brake, 0.0, 1.0), 0.0, 0.0)
	var sway := Vector3.ZERO if calm else Vector3(_g.x * 0.010, -_g.y * 0.016 + sin(t * 1.4) * 0.002, _g.z * 0.012)
	driver.animate(dt, right, left, sway, clampf(_jolt + (0.5 if racer.drift_dir != 0 else 0.0), 0.0, 1.0))
	if _portrait is AlienPortrait:
		(_portrait as AlienPortrait).push = _g
		(_portrait as AlienPortrait).talking = comms_t > 0.0 and comms_age * 40.0 < float(comms.length())

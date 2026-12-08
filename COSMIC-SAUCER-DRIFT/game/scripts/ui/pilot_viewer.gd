class_name PilotViewer
extends SubViewportContainer
## Pilots screen: the chosen pilot in 3D, in a little studio of its own.
## Drag (mouse or one finger) to turn them round, mouse wheel / pinch (two
## fingers or a trackpad) to zoom; a tap runs through their expressions,
## ending in the victory pose. Turns slowly by itself when left alone.
## TouchScroll leaves gestures over the viewer alone (group "touch_scroll_ignore").

const ZOOM_MIN := 1.5
const ZOOM_MAX := 4.2
const MOODS := [PilotModel.Mood.NEUTRAL, PilotModel.Mood.GRIN, PilotModel.Mood.FOCUS, PilotModel.Mood.CHEER, PilotModel.Mood.GRIMACE]

var pilot_id := ""
var yaw := 0.35
var pitch := 0.08
var zoom := 3.0
var mood_i := 0
var _vp: SubViewport
var _cam: Camera3D
var _turn: Node3D
var _pm: PilotModel
var _idle := 0.0
var _t := 0.0
var _touches := {}
var _pinch := 0.0
var _press_at := Vector2.ZERO
var _moved := 0.0


func _init() -> void:
	name = "PilotViewer"
	stretch = true
	custom_minimum_size = Vector2(240, 280)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	add_to_group("touch_scroll_ignore")
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_2X if int(Gfx.q().msaa) > 0 else Viewport.MSAA_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.7)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = bool(Gfx.q().glow)
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 150, 0)
	key.light_energy = 1.4
	_vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -40, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.7, 0.8, 1.0)
	_vp.add_child(fill)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.1, 1.6)
	rim.light_color = Color(0.4, 0.85, 1.0)
	rim.light_energy = 2.4
	rim.omni_range = 5.0
	_vp.add_child(rim)
	# A glowing plinth under the bust.
	var plinth := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.68
	plinth.mesh = tm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = UiKit.CYAN
	plinth.material_override = pm
	plinth.position = Vector3(0, -1.0, 0)
	_vp.add_child(plinth)
	_turn = Node3D.new()
	_vp.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_vp.add_child(_cam)
	_cam.current = true


func show_pilot(pid: String) -> void:
	if pid == pilot_id and _pm:
		return
	pilot_id = pid
	if _pm:
		_pm.queue_free()
	_pm = PilotModel.new()
	_pm.close_up = true
	_turn.add_child(_pm)
	_pm.build(Catalog.pilot(pid), 0.5, true, 1000.0)
	mood_i = 0
	for i in 4:
		_pm.animate(0.15, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
	_place_cam()


func _place_cam() -> void:
	var at := Vector3(0, -0.18, 0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var pos := at + dir * zoom
	# Works before the viewer is in the tree (show_pilot can come first).
	_cam.transform = Transform3D(Basis.looking_at(at + Vector3(0, 0.05, 0) - pos), pos)


func _process(dt: float) -> void:
	if _pm == null or not is_visible_in_tree():
		return
	_t += dt
	_idle += dt
	if _idle > 3.0:
		yaw += dt * 0.35
		_place_cam()
	# Idle life: looks around a little; the chosen expression holds.
	var steer := sin(_t * 0.6) * 0.35 if MOODS[mood_i] == PilotModel.Mood.NEUTRAL else 0.0
	_pm.animate(dt, MOODS[mood_i], steer, 0.25)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_by(0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_by(1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_at = mb.position
				_moved = 0.0
			elif _moved < 8.0 and _touches.size() <= 1:
				next_mood()
		accept_event()
	elif e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) and _touches.size() <= 1:
		_rotate_by((e as InputEventMouseMotion).relative)
		accept_event()
	elif e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		_pinch = _spread()
		accept_event()
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			var s := _spread()
			if _pinch > 1.0 and s > 1.0:
				_zoom_by(_pinch / s)
			_pinch = s
		accept_event()
	elif e is InputEventMagnifyGesture:
		_zoom_by(1.0 / maxf((e as InputEventMagnifyGesture).factor, 0.01))
		accept_event()
	elif e is InputEventPanGesture:
		_rotate_by((e as InputEventPanGesture).delta * 12.0)
		accept_event()


func _spread() -> float:
	if _touches.size() < 2:
		return 0.0
	var ps: Array = _touches.values()
	return (ps[0] as Vector2).distance_to(ps[1])


func _rotate_by(rel: Vector2) -> void:
	_moved += rel.length()
	_idle = 0.0
	yaw -= rel.x * 0.012
	pitch = clampf(pitch + rel.y * 0.006, -0.35, 0.6)
	_place_cam()


func _zoom_by(k: float) -> void:
	_idle = 0.0
	zoom = clampf(zoom * k, ZOOM_MIN, ZOOM_MAX)
	_place_cam()


## Tap: the next expression (grin, focus, victory pose, grimace, back).
func next_mood() -> void:
	mood_i = (mood_i + 1) % MOODS.size()

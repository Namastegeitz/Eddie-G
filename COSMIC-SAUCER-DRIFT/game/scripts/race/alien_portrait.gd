class_name AlienPortrait
extends PilotPortrait
## The pilot camera of the realistic cockpit: the driver filmed by a small
## camera on the dash, lit by the same sun as the race and by the screens.

var alien: AlienHead
var glow := Color(0.3, 0.9, 1.0)       # the light of the craft's screens
var sun: DirectionalLight3D
var push := Vector3.ZERO
var talking := false
var _fill: OmniLight3D
var _rim: OmniLight3D
var _env: Environment


func setup(p_racer: Racer, px: int, p_live: bool, hz: float) -> void:
	racer = p_racer
	live = p_live
	_hz = hz
	size = Vector2i(px, px)
	make_stage(racer.pilot, glow)


## The little film set: camera, lights, blurred cabin behind.
func make_stage(pilot: Dictionary, light: Color) -> void:
	own_world_3d = true
	transparent_bg = false
	msaa_3d = Viewport.MSAA_2X if Game.quality() in ["high", "ultra"] else Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.012, 0.015, 0.022)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.62, 0.80)
	_env.ambient_light_energy = 0.34
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 142, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.93, 0.84)
	sun.shadow_enabled = false
	add_child(sun)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(0.5, -1.7, -2.4)
	_fill.light_color = light
	_fill.light_energy = 1.5
	_fill.omni_range = 5.0
	add_child(_fill)
	_rim = OmniLight3D.new()
	_rim.position = Vector3(1.9, 1.3, 1.2)
	_rim.light_color = light.lerp(Color(0.6, 0.8, 1.0), 0.4)
	_rim.light_energy = 3.2
	_rim.omni_range = 5.0
	add_child(_rim)
	alien = AlienHead.new()
	add_child(alien)
	alien.build(pilot)
	var back := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(9, 9)
	back.mesh = q
	back.position = Vector3(0, 0, 3.4)
	back.rotation.y = PI
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/portrait_back.gdshader")
	bm.set_shader_parameter("glow", light)
	back.material_override = bm
	add_child(back)
	for i in 6:
		alien.animate(0.12, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.position = Vector3(0.55, -0.22, -5.6)
	add_child(_cam)
	_cam.look_at(Vector3(0.02, -0.10, 0))
	_cam.current = true


func tick(dt: float) -> void:
	if racer == null or alien == null:
		return
	if not live:
		if _painted < 2:
			_painted += 1
			render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var mood := racer.model.mood if racer.model else 0
	if racer.model and racer.model.pilot_model:
		alien.drift = racer.model.pilot_model.drift
	alien.push = push
	alien.talk = lerpf(alien.talk, 1.0 if talking else 0.0, 1.0 - exp(-14.0 * dt))
	_acc += dt
	if _acc < 1.0 / _hz:
		return
	alien.animate(_acc, mood, racer.in_steer, clampf(racer.fwd_speed / maxf(racer.max_speed, 1.0), 0.0, 1.5))
	_acc = 0.0
	render_target_update_mode = SubViewport.UPDATE_ONCE

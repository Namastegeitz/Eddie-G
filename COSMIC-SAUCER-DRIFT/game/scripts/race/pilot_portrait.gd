class_name PilotPortrait
extends SubViewport
## The pilot's face on a cockpit screen: a copy of the player's pilot in a
## tiny world of its own (one key light, one rim light, no shadows), filmed
## by its own camera into this viewport. It copies the real pilot's mood and
## steering, so it blinks, looks into turns, grins on big drift combos,
## grimaces on hits and goes focused on the final lap.
## live = false (Low graphics): painted once, then left as a still.

var racer: Racer
var live := true
var pilot_model: PilotModel
var _cam: Camera3D
var _hz := 30.0
var _acc := 0.0
var _painted := 0


func setup(p_racer: Racer, px: int, p_live: bool, hz: float) -> void:
	racer = p_racer
	live = p_live
	_hz = hz
	size = Vector2i(px, px)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.75)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, 165, 0)
	key.light_energy = 1.3
	key.shadow_enabled = false
	add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.1, 0.9, 1.3)
	rim.light_color = Color(0.45, 0.85, 1.0)
	rim.light_energy = 2.2
	rim.omni_range = 5.0
	add_child(rim)
	pilot_model = PilotModel.new()
	pilot_model.close_up = true
	add_child(pilot_model)
	pilot_model.build(racer.pilot, 0.5, true, 1000.0)
	for i in 4:
		pilot_model.animate(0.15, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
	_cam = Camera3D.new()
	_cam.fov = 26.0
	_cam.position = Vector3(0.18, 0.1, -2.35)
	add_child(_cam)
	_cam.look_at(Vector3(0, -0.02, 0))
	_cam.current = true


## Called by the dash every frame it is shown.
func tick(dt: float) -> void:
	if racer == null or pilot_model == null:
		return
	if not live:
		# A still: paint a couple of times (lids settle open), then stop.
		if _painted < 2:
			_painted += 1
			render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var mood := racer.model.mood if racer.model else 0
	if racer.model and racer.model.pilot_model:
		pilot_model.drift = racer.model.pilot_model.drift
	pilot_model.animate(dt, mood, racer.in_steer, clampf(racer.fwd_speed / maxf(racer.max_speed, 1.0), 0.0, 1.5))
	_acc += dt
	if _acc >= 1.0 / _hz:
		_acc = 0.0
		render_target_update_mode = SubViewport.UPDATE_ONCE

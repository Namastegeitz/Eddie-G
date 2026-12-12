extends Node
## Close-up contact sheet of the pilots, for checking faces, suits and gear.
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/pilot_shots.tscn -- <out.png> [ids=zib,nova] [mood=grin] [yaw=0.4] [drift=1]
## Every pilot by default, one 256x320 cell each, four to a row; [big] doubles the cells.

var CELL := Vector2i(256, 320)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://pilots.png"
	var ids: Array[String] = []
	var mood := PilotModel.Mood.NEUTRAL
	var yaw := 0.4
	var drift := 0.0
	for a in args:
		if a.begins_with("ids="):
			for id in a.substr(4).split(",", false):
				ids.append(id)
		elif a.begins_with("mood="):
			mood = PilotModel.Mood.get(a.substr(5).to_upper(), PilotModel.Mood.NEUTRAL)
		elif a.begins_with("yaw="):
			yaw = float(a.substr(4))
		elif a.begins_with("drift="):
			drift = float(a.substr(6))
		elif a == "big":
			CELL = Vector2i(512, 640)
	if ids.is_empty():
		for p in Catalog.PILOTS:
			ids.append(String(p.id))
	var cols := mini(4, ids.size())
	var rows := ceili(float(ids.size()) / float(cols))
	var sheet := Image.create(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.02, 0.03, 0.06))
	for i in ids.size():
		var vp := _studio(ids[i], mood, yaw, drift)
		add_child(vp)
		for f in 12:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
		vp.queue_free()
	sheet.save_png(out)
	print("PILOT SHOTS ", out, " ", ids.size())
	get_tree().quit()


func _studio(id: String, mood: int, yaw: float, drift: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = CELL
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.7)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 150, 0)
	key.light_energy = 1.4
	vp.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.1, 1.6)
	rim.light_color = Color(0.4, 0.85, 1.0)
	rim.light_energy = 2.4
	rim.omni_range = 5.0
	vp.add_child(rim)
	var pm := PilotModel.new()
	pm.close_up = true
	vp.add_child(pm)
	pm.build(Catalog.pilot(id), 0.5, true, 1000.0)
	pm.drift = drift
	for k in 40:
		pm.animate(0.05, mood, 0.0, 0.3)
	var cam := Camera3D.new()
	cam.fov = 30.0
	var at := Vector3(0, -0.25, 0)
	vp.add_child(cam)
	cam.look_at_from_position(at + Vector3(sin(yaw), 0.1, -cos(yaw)) * 2.7, at + Vector3(0, 0.05, 0))
	cam.current = true
	return vp

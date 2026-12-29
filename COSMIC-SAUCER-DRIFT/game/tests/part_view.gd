extends Node3D
## Pictures of one sculpted part from several sides, for judging it.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1200x800 res://tests/part_view.tscn -- <out.png> hand [pilot=zib]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var what := args[1] if args.size() > 1 else "hand"
	var pilot := "zib"
	for a in args:
		if a.begins_with("pilot="):
			pilot = a.substr(6)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.5
	add_child(sun)
	var part := Node3D.new()
	add_child(part)
	var views := []
	if what == "hand":
		var d := CockpitDriver.new()
		part.add_child(d)
		d.setup_view(pilot)
		var c := Vector3(0.02, 0.0, 0.03)
		views = [[Vector3(-0.379, 0.65, 0.66) * 0.42, c], [Vector3(0.38, 0.12, 0.1), c], [Vector3(-0.30, 0.02, -0.16), c], [Vector3(0.05, 0.12, -0.40), c], [Vector3(0.0, 0.38, 0.06), c], [Vector3(-0.35, 0.65, 0.75) * 0.9, Vector3(0.05, -0.1, 0.2)]]
	var n := views.size()
	var cell := Vector2i(400, 400)
	var img := Image.create(cell.x * 3, cell.y * int(ceil(n / 3.0)), false, Image.FORMAT_RGBA8)
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 34
	add_child(cam)
	get_window().size = cell
	for k in n:
		cam.look_at_from_position(views[k][0], views[k][1], Vector3.UP if absf((views[k][0] - views[k][1]).normalized().y) < 0.95 else Vector3.FORWARD)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		img.blit_rect(shot, Rect2i(Vector2i.ZERO, cell), Vector2i((k % 3) * cell.x, (k / 3) * cell.y))
	img.save_png(out)
	print("saved ", out)
	get_tree().quit()

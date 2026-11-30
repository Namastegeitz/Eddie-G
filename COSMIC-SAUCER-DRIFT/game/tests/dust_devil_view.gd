extends Node3D
## Art check: the dust devil alone on a plain ground under a sun.
## xvfb-run godot --path . --rendering-driver opengl3 res://tests/dust_devil_view.tscn -- <out.png> [low]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/dust_devil.png"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.78, 0.55, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.7, 0.55)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -40, 0)
	sun.light_color = Color(1.0, 0.85, 0.7)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.3, 0.18)
	ground.material_override = gm
	add_child(ground)
	var dd := DustDevil.new(args.size() > 1 and args[1] == "low")
	dd.scale = Vector3.ONE * 3.5
	add_child(dd)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 4, 26)
	add_child(cam)
	cam.look_at(Vector3(0, 8, 0))
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()

extends Node
## Contact sheet of your animals' limbs through one hop (PlayerLimbs): rows
## are animals, columns are moments of the hop (the last column a quick turn
## on the spot), seen from the side or from behind.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/limb_sheet.tscn -- --no-boot --out=/tmp/limbs.png [--only=jaguar,toco_toucan] [--yaw=90] [--frames=6] [--cell=170x170]

func _ready() -> void:
	var out := "user://limbs.png"
	var only: Array = []
	var frames := 6
	var cell := Vector2i(170, 170)
	var yaw := 90.0
	var pitch := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--yaw="):
			yaw = float(a.substr(6))
		elif a.begins_with("--pitch="):
			pitch = float(a.substr(8))
		elif a.begins_with("--cell="):
			var wh := a.substr(7).split("x")
			cell = Vector2i(int(wh[0]), int(wh[1]))
	if only.is_empty():
		only = Array(Content.animal_order)
	var cols := frames + 1
	var vp := SubViewport.new()
	vp.size = Vector2i(cell.x * cols, cell.y * only.size())
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfe8d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(only.size()) * 1.0
	cam.position = Vector3(float(cols) * 0.5, 0.5 - float(only.size()) * 0.5 + 0.45, 10)
	root.add_child(cam)
	var sims: Array = []
	for r in only.size():
		var a := Content.animal(String(only[r]))
		for c in cols:
			var p := Player3D.new()
			root.add_child(p)
			p.setup(a)
			var sim := RunSim.new()
			if c < frames:
				sim.hopping = true
				sim.hop_t = (float(c) + 0.5) / float(frames)
			sim.face = Vector2i(0, -1)
			sims.append([p, sim, c == frames, Vector3(float(c) + 0.5, -float(r) * 1.0, 0)])
		var lab := Label3D.new()
		lab.text = String(only[r]) + "  " + (PlayerLimbs.style_for(String(only[r]), a.get("look", {})) if PlayerLimbs.on() else "")
		lab.font_size = 30
		lab.pixel_size = 0.004
		lab.modulate = Color.BLACK
		lab.position = Vector3(0.05, -float(r) + 0.9, 0.5)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		root.add_child(lab)
	# settle the springs, then hold each moment
	for i in 12:
		for e in sims:
			var p: Player3D = e[0]
			var sim: RunSim = e[1]
			if e[2]:
				# a quick turn on the spot (the feet shuffle)
				p._yaw_v = 9.0
			p.follow(sim, Vector2.ZERO, 0.0, 1.0 / 60.0)
			p.position = e[3]
			p.rotation_degrees.x = pitch
			p.rig.rotation.y = deg_to_rad(yaw)
		await get_tree().process_frame
	for f in 4:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()

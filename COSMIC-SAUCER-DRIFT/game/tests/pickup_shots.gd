extends Node
## Close-up of the pickups (item crate, Energy Pod, Star Shard, a collected
## shard) under a track's sky, for checking the art.
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/pickup_shots.tscn -- <out.png> [theme=io] [t=1.5] [dist=7] [lite] [far]
## t: seconds of spin before the shot; dist: camera distance in metres.

const SIZE := Vector2i(1280, 480)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "user://pickups.png"
	var theme_id := "io"
	var t := 1.5
	var dist := 7.0
	var lite := false
	var far := false
	for a in args:
		if a.begins_with("theme="):
			theme_id = a.substr(6)
		elif a.begins_with("t="):
			t = float(a.substr(2))
		elif a.begins_with("dist="):
			dist = float(a.substr(5))
		elif a == "lite":
			lite = true
		elif a == "far":
			far = true
	var theme := Themes.get_theme(theme_id)
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/space_sky.gdshader")
	Themes.apply_sky(sm, theme)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var mats := PickupArt.materials(theme)
	for m: ShaderMaterial in mats.values():
		# Freeze the spin at t so shots are repeatable.
		m.set_shader_parameter("spin", 0.0)
		m.set_shader_parameter("tumble", 0.0)
		m.set_shader_parameter("bob", 0.0)
	var row := [
		[PickupArt.crate_far_mesh(mats.solid, mats.glass) if far else PickupArt.crate_mesh(mats.solid, mats.glass, lite), Vector3(-4.2, 0, 0), Vector3(0.35, t * 1.3, 0.25)],
		[PickupArt.pod_far_mesh(mats.pod) if far else PickupArt.pod_mesh(mats.pod, lite), Vector3(-1.4, 0, 0), Vector3(0, t * 2.0, 0)],
		[PickupArt.shard_mesh(mats.gold), Vector3(1.4, 0.2, 0), Vector3(0, t * 0.8 + 2.8, 0)],
		[PickupArt.shard_mesh(mats.gold_dim), Vector3(4.2, 0.2, 0), Vector3(0, t * 0.8 + 2.5, 0)],
	]
	for item: Array in row:
		var mi := MeshInstance3D.new()
		mi.mesh = item[0]
		mi.position = item[1]
		mi.rotation = item[2]
		vp.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 50.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.6, dist), Vector3(0, 0.1, 0))
	cam.current = true
	for f in 20:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(out)
	print("PICKUP SHOTS ", out)
	get_tree().quit()

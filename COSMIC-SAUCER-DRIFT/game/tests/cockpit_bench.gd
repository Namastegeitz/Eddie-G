extends Node
## Frame time of the cockpit view, the race standing still (repeats well).
## Compare "Cockpit detail" Realistic and Classic by alternating runs:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/cockpit_bench.tscn -- detail=classic quality=low [craft=aurora] [secs=8] [chase] [off=deck,paint,detail,hands,portrait,screens,glass]

func _ready() -> void:
	Save.disabled = true
	var o := {"detail": "real", "quality": "low", "craft": "aurora", "secs": "8", "off": ""}
	var chase := false
	for a in OS.get_cmdline_user_args():
		if a == "chase":
			chase = true
		elif a.contains("="):
			o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Save.data.settings.quality = o.quality
	Save.data.settings.cockpit_detail = o.detail
	Save.data.settings.cockpit = true
	Save.unlock_saucer(o.craft)
	Save.data.garage.saucer = o.craft
	var req := Game.quick_request("io", 0, 2)
	req.autopilot = true
	req.fast = true
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	while not race.racing:
		await get_tree().process_frame
	race._set_cockpit(race.cams[0].target, not chase)
	await get_tree().create_timer(2.5).timeout
	race.set_physics_process(false)
	_switch_off(race.cams[0].target.model.dash as RealDeck, String(o.off).split(",", false))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for k in 10:
		await get_tree().process_frame
	var ms := PackedFloat32Array()
	var until := Time.get_ticks_msec() + int(float(o.secs) * 1000.0)
	var was := Time.get_ticks_usec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append(float(now - was) / 1000.0)
		was = now
	ms.sort()
	print("COCKPIT BENCH %s %s %s%s: median %.1f ms, mean %.1f, %d frames, triangles %d, draw calls %d, video memory %.1f MB" % [o.craft, o.quality, o.detail, (" chase" if chase else "") + (" without " + String(o.off) if o.off != "" else ""),
		ms[ms.size() / 2], Array(ms).reduce(func(a: float, b: float) -> float: return a + b, 0.0) / ms.size(), ms.size(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


## Leave parts out, to see what each one costs (realistic cockpit only).
func _switch_off(d: RealDeck, parts: PackedStringArray) -> void:
	if d == null:
		return
	for part in parts:
		match part:
			"deck":
				for m in d.shell.meshes:
					if m.name != "Glass" and m.get_parent() == d.shell:
						m.transparency = 0.0
						m.layers = 0
			"paint":   # the deck's shape with the cheapest material: what the triangles cost
				var flat := StandardMaterial3D.new()
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				flat.albedo_color = Color(0.1, 0.11, 0.13)
				for m in d.shell.meshes:
					if m is MeshInstance3D and m.mesh is ArrayMesh:
						for i in m.mesh.get_surface_count():
							if m.get_surface_override_material(i) == d.shell.solid:
								m.set_surface_override_material(i, flat)
			"detail":   # coarser automatic versions of every mesh
				for m in d.shell.meshes:
					m.lod_bias = 0.15
			"glass":
				for k: String in d.shell.glass:
					(d.shell.glass[k] as MeshInstance3D).visible = false
			"hands":
				d.driver.visible = false
			"portrait":
				d._portrait.process_mode = Node.PROCESS_MODE_DISABLED
			"screens":
				d._hz = 0.001

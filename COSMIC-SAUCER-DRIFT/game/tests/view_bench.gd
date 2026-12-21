extends Node
## Steady render timing: builds a race, freezes it and times the frames drawn
## from fixed camera spots along the track (no racing, so runs repeat well).
## Compare two versions of the scenery or shaders with it:
## xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/view_bench.tscn -- --track=mars --quality=medium [--frames=90] [--spots=8]
## Prints "VIEWBENCH ... avg_ms=<mean over all spots>" and the time per spot.
## --shots=<dir> also saves what each spot sees (spot_<n>.png).

func _ready() -> void:
	Save.disabled = true
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Save.data.settings.quality = String(args.get("quality", "medium"))
	var track := String(args.get("track", "mars"))
	var frames := int(args.get("frames", "90"))
	var spots := int(args.get("spots", "8"))
	var req := Game.quick_request(track, 0, 2)
	req.autopilot = true
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	while not race.racing:
		await get_tree().process_frame
	get_tree().paused = true
	for c in race.get_tree().get_nodes_in_group("hud"):
		(c as CanvasItem).visible = false
	var path := race.td.main
	var cam: Camera3D = race.cams[0]
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	var total := 0.0
	var draws := 0
	var prims := 0
	var per: PackedStringArray = []
	for k in spots:
		var i := path.wi(int(float(path.n) * (float(k) + 0.1) / float(spots)))
		var j := path.wi(i + 10)
		cam.global_position = path.pts[i] + path.upv[i] * 3.2 - path.tan[i] * 6.0
		cam.look_at(path.pts[j] + path.upv[j] * 1.5, path.upv[i])
		for f in 10:   # settle (first draws compile and upload)
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for f in frames:
			await get_tree().process_frame
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if args.has("shots"):
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(String(args.shots))
			get_viewport().get_texture().get_image().save_png(String(args.shots).path_join("spot_%d.png" % k))
		total += ms
		per.append("%.1f" % ms)
	print("VIEWBENCH track=%s quality=%s avg_ms=%.2f draws=%d prims=%d spots=%s" % [track, Save.data.settings.quality, total / float(spots), draws / spots, prims / spots, ",".join(per)])
	get_tree().quit()

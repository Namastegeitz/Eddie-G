extends Node
## Screenshots of the first-person cockpit for each craft (3D dashboard,
## screens, mini map, live pilot portrait), for checking the look.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##   res://tests/cockpit_shots.tscn -- <out_dir> sail,phantom,dragon,dyson,classic [quality=high] [size=1280x720] [secs=2.5] [detail=classic] [pilot=imp] [boost] [hit]

func _ready() -> void:
	Save.disabled = true
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://cockpit_shots"
	var crafts := (args[1] if args.size() > 1 else "sail,phantom,dragon,dyson,classic").split(",")
	var quality := "high"
	var win := Vector2i(1280, 720)
	var secs := 2.5
	var tag := ""
	var pilot := ""
	var moment := ""
	for a in args.slice(2):
		if a.begins_with("quality="):
			quality = a.substr(8)
		elif a.begins_with("size="):
			var wh := a.substr(5).split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
		elif a.begins_with("secs="):
			secs = float(a.substr(5))
		elif a.begins_with("tag="):
			tag = "_" + a.substr(4)
		elif a == "northup":
			Save.data.settings.map_north_up = true
		elif a == "classic":
			Save.data.settings.dash3d = false
		elif a.begins_with("detail="):
			Save.data.settings.cockpit_detail = a.substr(7)
		elif a.begins_with("pilot="):
			pilot = a.substr(6)
		elif a in ["boost", "hit"]:
			moment = a
	DirAccess.make_dir_recursive_absolute(out)
	Save.data.settings.quality = quality
	Save.data.settings.cockpit = true
	DisplayServer.window_set_size(win)
	await get_tree().process_frame
	Game.fit_orientation()
	for craft in crafts:
		Save.unlock_saucer(craft)
		Save.data.garage.saucer = craft
		if pilot != "":
			Save.data.garage.pilot = pilot
		var req := Game.quick_request("io", 0, 2)
		req.autopilot = true
		req.laps = 3
		Game.request = req
		var race: Race = load("res://scenes/race.tscn").instantiate()
		add_child(race)
		while not race.racing:
			await get_tree().process_frame
		var me: Racer = race.cams[0].target
		race._set_cockpit(me, true)
		await get_tree().create_timer(secs).timeout
		# A moment worth a look: just into a boost, or just hit.
		if moment == "boost":
			me.give_boost(2.0, "nitro")
			await get_tree().create_timer(0.3).timeout
		elif moment == "hit":
			me.event.emit("hit", {})
			await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		var path := "%s/cockpit_%s%s.png" % [out, craft, tag]
		get_viewport().get_texture().get_image().save_png(path)
		var d: CockpitDash = me.model.dash if me.model else null
		print("saved ", path, "  dash=", d.info() if d else "none")
		race.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()

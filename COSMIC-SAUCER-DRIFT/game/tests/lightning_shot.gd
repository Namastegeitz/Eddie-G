extends Node
## Art check for lightning (needs a display: xvfb-run + opengl3): starts a race
## on a lightning world, waits a few seconds after GO, sets off a strike and
## saves the main flash and a re-strike.
## godot --path . --rendering-driver opengl3 res://tests/lightning_shot.tscn -- --track=io --out=/tmp/x [--quality=high] [--wait=4]

func _ready() -> void:
	Save.disabled = true
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Save.data.settings.quality = args.get("quality", "high")
	var out: String = args.get("out", "docs/screenshots")
	DirAccess.make_dir_recursive_absolute(out)
	var track := String(args.get("track", "io"))
	var req := Game.quick_request(track, 0, 2)
	req.autopilot = true
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	while not race.racing:
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(float(args.get("wait", "4")) * 1000.0):
		await get_tree().process_frame
	if race.lightning == null:
		print("no lightning on ", track)
		get_tree().quit()
		return
	race.lightning.strike()
	for shot in [["flash", 0.02], ["restrike", 0.14]]:
		while race.lightning._age < float(shot[1]):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var p := out.path_join("%s_lightning_%s.png" % [track, shot[0]])
		get_viewport().get_texture().get_image().save_png(p)
		print("saved ", p, " age=", race.lightning._age)
	get_tree().quit()

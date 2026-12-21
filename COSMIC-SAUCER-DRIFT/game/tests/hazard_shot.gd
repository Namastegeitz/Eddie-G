extends Node
## Close-up screenshots for art checks (needs a display: xvfb-run + opengl3).
## Puts the player a set distance before a hazard and shoots from the chase
## camera, or opens the glide wings:
## godot --path . --rendering-driver opengl3 res://tests/hazard_shot.tscn -- --track=mars --style=devil --back=30 --out=/tmp/x
##   --nth=1 picks the second hazard of that style; --lat=-3 moves sideways;
##   --wings opens the glide wings; --craft=<id> flies that craft; --quality=low|medium|high|ultra;
##   --shots=3 takes that many shots 12 frames apart.
##   --at=<metres> stands at that distance along the lap (with --back=0);
##   --cave=0 stands before the first asteroid cave of the neon raceway.

func _ready() -> void:
	Save.disabled = true
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Save.data.settings.quality = args.get("quality", "high")
	if args.has("craft"):
		Save.unlock_saucer(String(args.craft))
		Save.data.garage.saucer = String(args.craft)
	var out: String = args.get("out", "docs/screenshots")
	DirAccess.make_dir_recursive_absolute(out)
	var req := Game.quick_request(String(args.get("track", "mars")), int(args.get("variant", "0")), 2)
	req.autopilot = true
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	while not race.racing:
		await get_tree().process_frame
	var path := race.td.main
	var me: Racer = race.racers[0]
	var s0 := 300.0
	var found: Dictionary = {}
	var style := String(args.get("style", ""))
	if style != "":
		var nth := int(args.get("nth", "0"))
		for h in race.hazards.list:
			if String(h.get("style", h.get("t", ""))) == style:
				if nth == 0:
					s0 = float(h.i) * path.step
					found = h
					print("hazard ", style, " at s=", s0, " node=", h.get("node").global_position if h.get("node") else "none")
					break
				nth -= 1
	if args.has("at"):
		s0 = float(args.at)
	if args.has("cave"):
		var caves := NeonRaceway.cave_ranges(race.td)
		var ci := int(args.cave)
		if ci < caves.size():
			s0 = float(caves[ci].x) * path.step
			print("cave ", ci, " at s=", s0, " length ", float(caves[ci].y) * path.step)
		else:
			print("no cave ", ci, " (", caves.size(), " caves)")
	var s := s0 - float(args.get("back", "30"))
	var i := path.index_at(s)
	me.global_position = path.pts[i] + path.rgt[i] * float(args.get("lat", "0")) + path.upv[i] * (float(args.get("up", "0.9")))
	me.heading = path.tan[i]
	me.up = path.upv[i]
	me.track_idx = i
	me.prev_s = path.along(i, me.global_position)
	me.race_dist = s
	me.velocity = Vector3.ZERO
	me.reset_physics_interpolation()
	var wings := args.has("wings")
	for c in race.cams:
		c.snap()
	# a few frames for the camera to settle behind the player, then freeze
	# the race (shaders keep animating) so the shot is framed as placed
	for f in 20:
		if wings:
			me.model.set_glide(true, 1.0 / 30.0)
		await get_tree().process_frame
	get_tree().paused = true
	# --center: stand the hazard in the middle of the road where it belongs
	# (it sways from side to side, so a still could miss it)
	if args.has("center") and found.get("node"):
		var hi: int = found.i
		var hn: Node3D = found.node
		hn.global_position = path.pts[hi] + path.upv[hi] * (0.05 if found.get("ground", false) else float(found.get("size", 4.0)) * 1.8)
	if args.has("center") and found.get("node"):
		# park the camera on the road behind it, looking at it
		var hi2: int = found.i
		var ib := path.index_at(float(hi2) * path.step - float(args.get("back", "30")))
		var cam: Camera3D = race.cams[0]
		cam.process_mode = Node.PROCESS_MODE_DISABLED
		cam.global_position = path.pts[ib] + path.upv[ib] * 3.5
		cam.look_at((found.node as Node3D).global_position + path.upv[hi2] * 6.0, path.upv[ib])
	if found.get("node"):
		print("player ", me.global_position, " hazard ", (found.node as Node3D).global_position, " dist ", me.global_position.distance_to((found.node as Node3D).global_position))
	for c in race.cams:
		c.process_mode = Node.PROCESS_MODE_ALWAYS
	for f in 10:
		if wings:
			me.model.set_glide(true, 1.0 / 30.0)
		await get_tree().process_frame
	var n := int(args.get("shots", "1"))
	for k in n:
		for f in 12:
			if wings:
				me.model.set_glide(true, 1.0 / 60.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var tag := style if style != "" else ("cave%s" % args.cave if args.has("cave") else "s%d" % int(s0))
		var name := "%s_%s%s_%d.png" % [args.get("track", "mars"), tag, "_wings" if wings else "", k]
		get_viewport().get_texture().get_image().save_png(out.path_join(name))
		print("saved ", out.path_join(name))
	get_tree().quit()

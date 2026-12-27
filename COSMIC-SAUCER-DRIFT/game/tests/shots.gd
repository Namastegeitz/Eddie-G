extends Node
## Renders screenshots of races (needs a display: xvfb-run + opengl3).
## godot --path . res://tests/shots.tscn --rendering-driver opengl3 -- --tracks=a,b --frames=420,900 --out=docs/screenshots
## --wonder=sail|phantom|dragon|dyson flies that premium craft with a
## Transcendent Wonder (--oc=0..3 overclock) and fires it 25 frames before
## each shot. --biome=eerie|divine|off forces the scenery. --craft=<id>
## flies that craft (e.g. an HD one); --cockpit shoots from the seat.
## --size=WxH renders at an exact store size; --notch fakes a phone notch.
## --player=light|full: the player's craft goes through PlayerDriver (a clumsy
## keyboard bot at the wheel) with that much driving assist, so the lamps show.
## --pause also saves the pause menu.
## --tech=0..5 [--set=helios]: Hangar upgrades and a mod set on the flown craft.

func _ready() -> void:
	Save.disabled = true
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var tracks: PackedStringArray = args.get("tracks", ",".join(Catalog.TRACK_IDS)).split(",")
	var frames: PackedStringArray = args.get("frames", "420").split(",")
	var out: String = args.get("out", "docs/screenshots")
	var variant := int(args.get("variant", "0"))
	if args.has("quality"):
		Save.data.settings.quality = args.quality
	if args.has("biome"):
		Save.data.settings.biome = String(args.biome)
	if args.has("wonder"):
		var craft := String(args.wonder)
		Save.unlock_saucer(craft)
		Save.data.garage.saucer = craft
		Upgrades.st().tiers[craft] = 3
		Upgrades.set_overclock(craft, int(args.get("oc", "1")))
	if args.has("notch"):   # pretend phone notch on the left and home bar at the bottom
		UiKit.debug_insets = Vector4(110, 0, 40, 40)
	if args.has("tech"):   # --tech=0..5: every Hangar upgrade at that level, plus --set's three mods fitted
		var tc := String(Save.data.garage.saucer)
		Save.unlock_saucer(tc)
		for stat: String in Catalog.STAT_KEYS:
			Save.set_upgrade(tc, stat, int(args.tech))
		for m: Dictionary in Content.mods:
			if String(m.get("set", "")) == String(args.get("set", "helios")):
				Upgrades.st().mods.append(String(m.id))
				Upgrades.fit(tc, String(m.slot), String(m.id))
	if args.has("craft"):   # fly any craft, e.g. an HD one (--craft=aurora)
		Save.unlock_saucer(String(args.craft))
		Save.data.garage.saucer = String(args.craft)
	var win := Vector2i(720, 1280) if args.has("portrait") else Vector2i(1280, 720)
	if args.has("size"):   # exact store sizes, e.g. --size=2868x1320 (run xvfb with a big enough screen)
		var wh := String(args.size).split("x")
		win = Vector2i(int(wh[0]), int(wh[1]))
	if not args.has("size"):   # with --size, start Godot with --resolution WxH as well
		DisplayServer.window_set_size(win)
	await get_tree().process_frame
	Game.fit_orientation()
	for t in tracks:
		var req := Game.quick_request(t, variant, 2)
		req.autopilot = true
		if args.get("mode", "") == "versus":
			req = Game.versus_request(t, variant, 2)
			req.bot_humans = true
			InputRouter.two_player = true
		req.laps = 1 if args.has("results") else 3   # --results: one lap, then a shot of the results screen
		Game.request = req
		var race: Race = load("res://scenes/race.tscn").instantiate()
		add_child(race)
		# The race builds in stages: wait for its racers and views.
		while not race.loaded:
			await get_tree().process_frame
		if args.has("slow"):   # --slow=0.7: the player's craft is slower, so it races at the back
			race.racers[0].speed_mult = float(args.slow)
		if args.has("player"):
			Save.data.settings.assists = String(args.player)
			race.racers[0].controller = load("res://tests/handling_bench.gd").Clumsy.new(0)
		if args.has("cockpit"):
			race._set_cockpit(race.racers[0], true)
		if args.has("hints"):
			InputRouter.touch_seen = false
			var dh := DesktopHints.new()
			dh.racer = race.racers[0]
			race.ui_layer.add_child(dh)
			if args.has("mouse"):
				InputRouter.mouse_active = true
				InputRouter.mouse_stick = Vector2(0.6, 0.7)
		if args.has("touch"):
			InputRouter.touch_seen = true
			var tc := TouchControls.new()
			tc.racer = race.racers[0]
			race.ui_layer.add_child(tc)
			race.touch = tc
			race.huds[0].add_pause(race._pause_button())
		var f := 0
		for target in frames:
			while f < int(target):
				await get_tree().process_frame
				f += 1
				if args.has("wonder") and f == int(target) - 25 and not race.racers.is_empty() and race.racers[0].wonder:
					race.racers[0].wonder.charge = 100.0
					race.racers[0].wonder.activate()
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := "%s/%s%s%s_v%d_f%s%s%s%s%s%s.png" % [out, (String(args.size) + "_") if args.has("size") else "", t, ("_" + str(args.wonder)) if args.has("wonder") else (("_" + str(args.craft)) if args.has("craft") else ""), variant, target, ("_" + str(args.quality)) if args.has("quality") else "", "_ck" if args.has("cockpit") else "", "_portrait" if args.has("portrait") else "", "_touch" if args.has("touch") else "", ("_mouse" if args.has("mouse") else "_keys") if args.has("hints") else ""]
			img.save_png(ProjectSettings.globalize_path("res://" + path) if not path.begins_with("/") else path)
			print("saved ", path)
		if args.has("pause"):
			race.ui_layer.add_child(PauseMenu.make(race))
			for i in 5:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_pause.png" % [out, t])
		if args.has("results"):
			Engine.time_scale = 4.0
			var guard := 0
			while not race.done and guard < 20000:
				await get_tree().process_frame
				guard += 1
			Engine.time_scale = 1.0
			for i in 120:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var rimg := get_viewport().get_texture().get_image()
			var rpath := "%s/%s_results.png" % [out, t]
			rimg.save_png(rpath if rpath.begins_with("/") else ProjectSettings.globalize_path("res://" + rpath))
			print("saved ", rpath, " (finished: ", race.done, ")")
		race.queue_free()
		await get_tree().process_frame
	get_tree().quit()

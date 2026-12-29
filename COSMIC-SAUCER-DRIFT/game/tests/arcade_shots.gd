extends Node
## Pictures of the walk-in arcade (xvfb-run + opengl3):
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/arcade_shots.tscn -- \
##     --out=<dir> [--game=comet_tail] [--what=intro,outside,inside,cabinet,howto,screen,win] [--steps=900]
##     [--size=1280x720] [--handheld] [--attract=0]
## intro: four moments of the landing and climb-out. outside / inside: the
## building and the hall. cabinet: standing at the game's cabinet. screen: the
## game full screen (its bot playing for --steps steps).

var out := "/tmp"
var game_id := "comet_tail"
var steps := 900
var attract_steps := 0            # run the cabinet's attract game this far before its picture


func _ready() -> void:
	Save.disabled = true
	Save.data = Save.defaults()
	Save.data.tutorial_done = true
	var what := PackedStringArray(["intro", "outside", "inside", "cabinet", "screen"])
	var win := Vector2i(1280, 720)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--game="):
			game_id = a.substr(7)
		elif a.begins_with("--what="):
			what = a.substr(7).split(",", false)
		elif a.begins_with("--steps="):
			steps = int(a.substr(8))
		elif a.begins_with("--attract="):
			attract_steps = int(a.substr(10))
		elif a.begins_with("--size="):
			var wh := a.substr(7).split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
		elif a.begins_with("--quality="):
			Save.data.settings.quality = a.substr(10)
		elif a == "--handheld":
			Game.force_handheld = 1
			InputRouter.touch_seen = true
	DirAccess.make_dir_recursive_absolute(out)
	if win != DisplayServer.window_get_size():
		DisplayServer.window_set_size(win)
	await get_tree().process_frame
	# Some best scores so the screens and the board have numbers on them.
	for d: Dictionary in ArcadeCatalog.all():
		ArcadeScores.record(String(d.id), 1200 + (hash(String(d.id)) & 0xFFF))
	var hall: ArcadeHall = load("res://scenes/arcade.tscn").instantiate()
	add_child(hall)
	await _frames(3)
	if "intro" in what:
		for t: float in [1.6, 4.2, 6.6, 7.8]:
			hall.state = "intro"
			hall.set_intro(t)
			await _frames(6)
			await _save("intro_%02d" % int(t * 10.0))
		hall.skip_intro()
	hall.skip_intro()
	await _frames(2)
	if "outside" in what:
		hall.player.global_position = hall.walk_start
		hall.yaw = 0.0
		hall.pitch = 0.04
		hall._place_cam()
		await _frames(8)
		await _save("outside")
	if "inside" in what:
		hall.player.global_position = Vector3(0.0, 0, -2.0)
		hall.yaw = 0.0
		hall.pitch = -0.08
		hall._place_cam()
		await _wait(hall, 1.5)
		await _save("inside")
	var cab: ArcadeCabinet = null
	for c in hall.cabinets:
		if c.id == game_id:
			cab = c
	if cab and "cabinet" in what:
		var sp := cab.stand_point()
		# A step back from an upright to see it whole; at a table, stand at its end and look down on it.
		var back := 0.5 if String(cab.def.get("kind", "upright")) != "table" else 0.05
		hall.player.global_position = Vector3(sp.x, 0, sp.z) + (sp - cab.global_position).normalized() * back
		var to := cab.screen_center() - (hall.player.global_position + Vector3(0, ArcadeHall.EYE, 0))
		hall.yaw = atan2(-to.x, -to.z)
		hall.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		hall._place_cam()
		for k in attract_steps:
			cab._attract.step(ArcadeInput.new())
		await _wait(hall, 3.5)
		await _save("cabinet_" + game_id)
	if cab and ("screen" in what or "howto" in what):
		hall.play_cabinet(cab)
		await _frames(2)
		var sc := hall.screen
		if "howto" in what:
			await _frames(3)
			await _save("howto_" + game_id)
		sc._close_card()
		sc.autoplay = true
		# Run the bot quickly (fixed steps), then draw.
		for k in steps:
			if sc.game.over:
				break
			_bot_step(sc.game)
		sc.autoplay = false
		sc.game.queue_redraw()
		await _frames(4)
		await _save("screen_" + game_id)
	if cab and "win" in what and hall.screen and hall.screen.game and "won" in hall.screen.game:
		# Pinball: play on until the 20,000 win, then catch the celebration.
		var g := hall.screen.game
		var n := 0
		while not bool(g.get("won")) and not g.over and n < 60 * 60 * 20:
			_bot_step(g)
			n += 1
		for k in 50:
			_bot_step(g)
		g.queue_redraw()
		await _frames(4)
		await _save("win_" + game_id)
	if "bench" in what:
		# Draw calls and frame time at three spots (a guide for phones: fewer is better).
		hall.skip_intro()
		for spot: Array in [["outside", hall.walk_start, 0.0], ["entrance", Vector3(0, 0, -2.0), 0.0], ["aisle", Vector3(-3.5, 0, -8.0), 0.6], ["back", Vector3(0, 0, -16.0), 0.0]]:
			hall.player.global_position = spot[1]
			hall.yaw = float(spot[2])
			hall.pitch = -0.05
			hall._place_cam()
			await _frames(20)
			var t0 := Time.get_ticks_usec()
			for k in 30:
				await RenderingServer.frame_post_draw
			var ms := float(Time.get_ticks_usec() - t0) / 30000.0
			print("BENCH %s draws %d prims %d frame %.1f ms" % [spot[0],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms])
	print("ARCADE SHOTS done ", out)
	get_tree().quit()


func _bot_step(g: ArcadeGame) -> void:
	var inp := ArcadeInput.new()
	g.bot(inp)
	g.step(inp)


func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


## Let the hall run (screens animate) for about secs of game time.
func _wait(hall: ArcadeHall, secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	while n < 8 or (Time.get_ticks_msec() - t0 < int(secs * 1000.0) and n < 90):
		await get_tree().process_frame
		n += 1
	for c in hall.cabinets:
		c.redraw()
	await _frames(3)


func _save(name_s: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name_s])
	print("  saved ", name_s)

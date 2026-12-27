extends Node
## Screenshots of every menu screen (xvfb-run + opengl3).

func _ready() -> void:
	Save.disabled = true
	Save.data.credits = 4200
	Save.data.tutorial_done = true
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "docs/screenshots"
	var screens: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray(["garage", "quick", "howto", "cups"])
	var portrait := args.size() > 2 and args[2] == "portrait"
	if "demo" in args:
		# Some Super Upgrades progress so the screens have something to show.
		for c in ["sail", "phantom", "dragon", "dyson"]:
			Save.unlock_saucer(c)
		Upgrades.add_stardust(2600)
		Upgrades.st().tiers["sail"] = 3
		Upgrades.st().perks.append("solar_wind")
		Upgrades.st().tiers["phantom"] = 2
		Upgrades.st().tiers["dragon"] = 1
		for m in ["fusion_heart", "corona_veil", "helio_thrusters", "null_reactor", "ion_sails"]:
			Upgrades.st().mods.append(m)
		Upgrades.fit("sail", "core", "fusion_heart")
		Upgrades.fit("sail", "field", "corona_veil")
		Upgrades.fit("sail", "drive", "helio_thrusters")
		Upgrades.fit("dragon", "core", "null_reactor")
		Upgrades.set_overclock("dragon", 2)
		Save.data.garage.saucer = "sail"
	# Extra options: size=WxH (window size), ui=1.3 (Interface size),
	# cb=deuteranopia (colour-blind filter), tag=x (added to file names).
	var win := Vector2i(720, 1280) if portrait else Vector2i(1280, 720)
	var tag := ""
	for a in args:
		if a.begins_with("size="):
			var wh := a.substr(5).split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
		elif a.begins_with("ui="):
			Save.data.settings.ui_scale = float(a.substr(3))
		elif a.begins_with("cb="):
			Save.data.settings.colorblind = a.substr(3)
		elif a.begins_with("tag="):
			tag = "_" + a.substr(4)
		elif a.begins_with("words="):
			Save.data.settings.title_words = a.substr(6)
		elif a.begins_with("style="):
			Save.data.settings.title_words_style = a.substr(6)
		elif a.begins_with("quality="):
			Save.data.settings.quality = a.substr(8)
		elif a == "nowords":
			Save.data.settings.title_words_on = false
		elif a == "handheld":   # phone/tablet menus (short briefing, Game Guide)
			Game.force_handheld = 1
			InputRouter.touch_seen = true
		elif a == "fresh":      # first launch: briefing not finished yet
			Save.data.tutorial_done = false
		elif a == "testmode":   # Settings > Test mode on (the practice save; nothing is written)
			Save.disabled = true
			Save.set_test_mode(true)
	if win != DisplayServer.window_get_size():
		DisplayServer.window_set_size(win)
	await get_tree().process_frame
	Game.fit_orientation()
	Game.apply_accessibility()
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	for s in screens:
		if s == "garage":
			menu._sel["garage_saucer"] = "dragon"
			if "demo" in args:
				menu._sel["garage_saucer"] = "sail"
				menu._sel["garage_tab"] = "mods"
			for a in args:
				if a.begins_with("craft="):   # e.g. craft=aurora (an HD craft)
					menu._sel["garage_saucer"] = a.substr(6)
				elif a.begins_with("tab="):   # e.g. tab=upgrades
					menu._sel["garage_tab"] = a.substr(4)
				elif a.begins_with("tech="):  # every Hangar upgrade of the shown craft at this level
					var gc := String(menu._sel["garage_saucer"])
					Save.unlock_saucer(gc)
					for stat: String in Catalog.STAT_KEYS:
						Save.set_upgrade(gc, stat, int(a.substr(5)))
		menu.show_screen(s)
		for a in args:
			if a.begins_with("open="):   # e.g. open=controls,every_item: open Game Guide topics
				for id in a.substr(5).split(","):
					var b := menu.content.find_child("Topic_" + id, true, false) as Button
					if b:
						b.pressed.emit()
		for a in args:
			if a.begins_with("type=") and s == "title":   # for a movie (--write-movie x.avi --fixed-fps 30): the question, then these words typed in
				var wd: RisingWords = menu.stage.words
				while not wd.standing():
					await get_tree().process_frame
				await get_tree().create_timer(1.6).timeout
				var bar: WordsBar = menu.words_bar
				bar.edit.grab_focus()
				bar.edit.edit()
				for ch in a.substr(5):
					bar.edit.insert_text_at_caret(ch)
					await get_tree().create_timer(0.07).timeout
				await get_tree().create_timer(0.3).timeout
				bar.edit.text_submitted.emit(bar.edit.text)
				await get_tree().create_timer(0.6).timeout
				while not wd.standing():
					await get_tree().process_frame
				await get_tree().create_timer(2.6).timeout
			elif a == "bench":   # frame time of the front screen, words standing (compare with "nowords")
				if menu.stage.words_on():
					menu.stage.words.finish()
				await get_tree().create_timer(1.0).timeout
				var t0 := Time.get_ticks_usec()
				for i in 120:
					await get_tree().process_frame
				print("TITLE BENCH %s words=%s  %.1f ms a frame  draw calls %d" % [Game.quality(), menu.stage.words_on(), (Time.get_ticks_usec() - t0) / 120000.0,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if s == "title" and menu.stage.words_on():   # words=..., style=block, rise=1.2 (mid-show), keys (the keyboard)
			var rise_at := -1.0
			for a in args:
				if a.begins_with("rise="):
					rise_at = float(a.substr(5))
			await get_tree().create_timer(0.8).timeout   # the camera eases to its place
			if rise_at >= 0.0:
				menu.stage.words.clear()
				menu.stage.words.raise(menu.stage.title_text(), String(Save.setting("title_words_style")), menu.stage.words_place())
				while menu.stage.words._state != "rise" or menu.stage.words._t < rise_at:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/menu_%s%s%s.png" % [out, s, "_portrait" if portrait else "", tag])
				continue
			menu.stage.words.finish()
			if "keys" in args:
				menu.words_bar.open_keys()
		if "noui" in args:   # key art: only the 3D backdrop (store capsules)
			for c in menu.get_children():
				if c is CanvasItem and not (c is SubViewportContainer):
					(c as CanvasItem).visible = false
		# let the screen's fade-in (0.22 s) finish, however fast frames come
		await get_tree().create_timer(0.4).timeout
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu_%s%s%s.png" % [out, s, "_portrait" if portrait else "", tag])
		print("saved ", s)
	get_tree().quit()

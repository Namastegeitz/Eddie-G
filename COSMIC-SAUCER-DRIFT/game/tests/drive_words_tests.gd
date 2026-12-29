extends RefCounted
## Smoke groups "drive" (stiff handling, driving assists, lamps, skyway bridge
## walls) and "words" (the front screen's rising letters, text bar, keyboard).
## Run alone: CSD_SMOKE=drive,words godot --headless --path . res://tests/smoke.tscn --fixed-fps 60

var t: Node   # the smoke test (check(), get_tree())


func _init(smoke: Node) -> void:
	t = smoke


func check(what: String, ok: bool, detail := "") -> void:
	t.check(what, ok, detail)


# ---------------------------------------------------------------- driving
func drive() -> void:
	Save.data = Save.defaults()
	check("handling: stiff by default, classic is one setting away", String(Save.setting("handling")) == "stiff")
	check("assists: light by default", String(Save.setting("assists")) == "light")
	var req := Game.tt_request("mars", 0)
	req.autopilot = true
	req.fast = true
	Game.start(req)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var race: Race = t.get_tree().current_scene as Race
	check("drive test race loaded", race != null)
	if race == null:
		return
	while not race.racing:
		await t.get_tree().physics_frame
	var r: Racer = race.racers[0]
	check("AI and autopilot racers keep the classic handling", not r.stiff and r.assist == null)
	race.set_physics_process(false)
	var d := PlayerDriver.new(0)
	var c := InputRouter.Controls.new()
	c.throttle = 1.0
	# Classic with the assists off is exactly the old driver: the eased key
	# goes straight through.
	Save.data.settings.handling = "classic"
	Save.data.settings.assists = "off"
	var flat := _straight(race)
	_place(race, r, flat, 0.0, 0.0)
	var old := 0.0
	var same := true
	for k in 30:
		c.steer = [1.0, 0.0, -1.0, 0.4][(k / 8) % 4]
		var want := c.steer
		if want == 0.0 or absf(want) == 1.0:
			var rate := 7.5 if (absf(want) > absf(old) and signf(want) == signf(old)) or old == 0.0 else 12.0
			old = move_toward(old, want, rate / 60.0)
		else:
			old = lerpf(old, want, 1.0 - exp(-22.0 / 60.0))
		d.steer_with(r, c, 1.0 / 60.0)
		same = same and is_equal_approx(r.in_steer, old) and r.in_throttle == 1.0 and not r.stiff
	check("classic handling with assists off steers exactly as before", same)
	# The same turn, classic and stiff.
	var turned := {}
	for mode: String in ["classic", "stiff"]:
		Save.data.settings.handling = mode
		turned[mode] = _turn(race, r, flat)
	check("stiff handling turns in quicker", float(turned.stiff.angle) > float(turned.classic.angle) * 1.1, str(turned))
	check("stiff handling skates less for how far it turns", float(turned.stiff.slip) / float(turned.stiff.angle) < float(turned.classic.slip) / float(turned.classic.angle), str(turned))
	# Edge guard: drifting towards the right-hand wall with the hands off.
	Save.data.settings.handling = "stiff"
	for level: String in ["off", "light", "full"]:
		Save.data.settings.assists = level
		_place(race, r, flat, race.td.main.wid[flat] * 0.5 - 2.6, 9.0)
		d = PlayerDriver.new(0)
		c.steer = 0.0
		for k in 6:
			d.steer_with(r, c, 1.0 / 60.0)
		if level == "off":
			check("assists off: no help at the wall", r.in_steer == 0.0 and float(d.assist.lamps.edge) == 0.0, str(r.in_steer))
		else:
			# (Full's line hold may turn it away before the edge guard has to.)
			check("%s assists: eased away from the wall, a lamp on" % level, r.in_steer < -0.1 and maxf(d.assist.lamps.edge, d.assist.lamps.line) > 0.3, "%.2f %s" % [r.in_steer, d.assist.lamps])
	# ...and your own steering still wins in the open.
	Save.data.settings.assists = "light"
	_place(race, r, flat, 0.0, 0.0)
	d = PlayerDriver.new(0)
	c.steer = -1.0
	for k in 12:
		d.steer_with(r, c, 1.0 / 60.0)
	check("light assists: full lock stays full lock", r.in_steer < -0.95, str(r.in_steer))
	# Shortcut openings: the guard leaves you alone so you can take them.
	var td := race.td
	for i in td.main.n:
		if td.open_r[i] == 1 and td.open_r[td.main.wi(i + 12)] == 1 and td.gap[i] == 0:
			_place(race, r, i, td.main.wid[i] * 0.5 - 2.6, 9.0)
			d = PlayerDriver.new(0)
			c.steer = 1.0
			for k in 12:
				d.steer_with(r, c, 1.0 / 60.0)
			check("edge guard is off at a shortcut opening", r.in_steer > 0.8 and float(d.assist.lamps.edge) < 0.1, "%.2f" % r.in_steer)
			break
	# Lamps.
	check("lamps: none off, 3 light, 4 full", AssistLamps.names_for("off").is_empty() and AssistLamps.names_for("light").size() == 3 and AssistLamps.names_for("full").size() == 4)
	var hud: Hud = race.huds[0] if not race.huds.is_empty() else null
	check("HUD has the assist lamps", hud != null and hud.assist_lamps != null)
	if hud and hud.assist_lamps:
		d.assist.level = "light"
		hud.assist_lamps._process(0.016)
		check("lamps show with the assists on", hud.assist_lamps.visible)
		d.assist.level = "off"
		hud.assist_lamps._process(0.016)
		check("lamps hide with the assists off", not hud.assist_lamps.visible)
	# Pause menu switches.
	var pm := PauseMenu.make(race)
	race.ui_layer.add_child(pm)
	for key: String in ["handling", "assists"]:
		var b := pm.find_child("Opt_" + key, true, false) as Button
		var was := String(Save.setting(key))
		if b:
			b.pressed.emit()
		check("pause menu changes " + key, b != null and String(Save.setting(key)) != was)
	pm.queue_free()
	# Skyway bridges end over the road: their side walls mustn't hang down
	# into it (they used to catch craft driving below).
	await _bridge(race)
	for tid: String in ["io", "kepler16b"]:
		var rq := Game.tt_request(tid, 0)
		rq.autopilot = true
		rq.fast = true
		Game.start(rq)
		await t.get_tree().process_frame
		await t.get_tree().process_frame
		var other: Race = t.get_tree().current_scene as Race
		while other and not other.loaded:
			await t.get_tree().process_frame
		await _bridge(other)
	Save.data = Save.defaults()


func _bridge(race: Race) -> void:
	await t.get_tree().physics_frame
	var td := race.td
	var hits := 0
	var body := race.find_child("ShortcutWalls", true, false) as StaticBody3D
	if body == null or not td.short_glide:
		check("skyway %s has bridge walls" % td.id, false)
		return
	var space := race.get_world_3d().direct_space_state
	var b := float(td.short_b)
	for s in range(-70, 20, 2):
		for lat: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
			var q := PhysicsRayQueryParameters3D.create(td.main.point_at(b + s, lat, 0.9), td.main.point_at(b + s + 2.0, lat, 0.9), body.collision_layer)
			q.hit_back_faces = true
			var h := space.intersect_ray(q)
			if not h.is_empty() and h.collider == body:
				hits += 1
	check("%s: nothing solid hangs from the skyway bridge into the road" % td.id, hits == 0, "%d hits" % hits)


func _straight(race: Race) -> int:
	var path := race.td.main
	var best := 0
	var flat := INF
	for i in range(0, path.n, 4):
		var worst := 0.0
		for k in range(0, 24, 2):
			var j := path.wi(i + k)
			worst = maxf(worst, absf(path.curv[j]) + absf(path.tan[j].y) * 0.05 + (1.0 if race.td.gap[j] == 1 or race.td.open_l[j] == 1 or race.td.open_r[j] == 1 else 0.0))
		if worst < flat:
			flat = worst
			best = i
	return best


## At top speed, lat metres right of the middle, nose turned right by yaw degrees.
func _place(race: Race, r: Racer, i: int, lat: float, yaw: float) -> void:
	var p := race.td.main
	r.place_at(Transform3D(Basis(p.rgt[i], p.upv[i], -p.tan[i]), p.pts[i] + p.upv[i] * 0.9 + p.rgt[i] * lat))
	r.track_idx = i
	r.lateral = lat
	r.heading = p.tan[i].rotated(p.upv[i], -deg_to_rad(yaw)).normalized()
	r.velocity = r.heading * r.max_speed
	r.fwd_speed = r.max_speed
	r.grounded = true
	r.on_shortcut = false
	r.drift_dir = 0


func _turn(race: Race, r: Racer, i: int) -> Dictionary:
	_place(race, r, i, -5.0, 0.0)
	var keep := r.controller
	var d := Hands.new(0)
	r.controller = d
	d.c.throttle = 1.0
	for k in 10:
		r.tick(1.0 / 60.0)
	var h0 := r.heading
	var slip := 0.0
	d.c.steer = 1.0
	for k in 24:
		r.tick(1.0 / 60.0)
		slip = maxf(slip, absf(r.velocity.normalized().signed_angle_to(r.heading, r.up)))
	r.controller = keep
	return {"angle": rad_to_deg(h0.angle_to(r.heading)), "slip": rad_to_deg(slip)}


class Hands extends PlayerDriver:
	var c := InputRouter.Controls.new()

	func drive(r: Racer, dt: float) -> void:
		steer_with(r, c, dt)


# ---------------------------------------------------------------- rising words
func words() -> void:
	Save.data = Save.defaults()
	Save.data.tutorial_done = true
	check("words: on by default, a question until you write your own", bool(Save.setting("title_words_on")) and String(Save.setting("title_words")) == "")
	check("clean: spaces tidied", RisingWords.clean("  hello \n  world  ") == "hello world", RisingWords.clean("  hello \n  world  "))
	check("clean: characters the fonts lack are dropped", RisingWords.clean("go 🚀 fast") == "go fast", RisingWords.clean("go 🚀 fast"))
	check("clean: at most %d characters" % RisingWords.MAX_CHARS, RisingWords.clean("x".repeat(200)).length() == RisingWords.MAX_CHARS)
	for q: String in RisingWords.QUESTIONS:
		check("question fits: " + q, RisingWords.clean(q) == q and q.ends_with("?"))
	for text: String in ["Hi", "Eddie owns the road!", "The fastest saucer in the whole galaxy", "x".repeat(40)]:
		for n in [1, 2, 3]:
			check("split keeps every letter (%s, %d)" % [text.left(12), n], "".join(RisingWords.split(text, n)).replace(" ", "") == text.replace(" ", ""), str(RisingWords.split(text, n)))
	# Every character on the game's keyboard (and the rest of ASCII) has a
	# front face in both letterings.
	for st: String in ["hand", "block"]:
		var bad := ""
		for u in range(33, 127):
			if _front(st, String.chr(u)) < 0.004:
				bad += String.chr(u)
		check("3D letters are whole (%s)" % st, bad == "", bad)
	Game.go_menu()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var menu: Control = t.get_tree().current_scene
	menu.show_screen("home")
	menu.show_screen("title")
	await t.get_tree().process_frame
	var w: RisingWords = menu.stage.words
	check("front screen has the ground and the words", w != null and menu.stage.words_on() and w.get_node_or_null("Ground") != null)
	check("a question comes up first", w.words in RisingWords.QUESTIONS, w.words)
	check("letters start under the ground", not w.letters.is_empty() and w.letters.all(func(l: Dictionary) -> bool: return not (l.node as Node3D).visible))
	await _until(func() -> bool: return w._state == "rise" and w._t > 0.5)
	var up := w.letters.filter(func(l: Dictionary) -> bool: return bool(l.up)).size()
	check("letters come up one after another", (w.letters[0].node as Node3D).visible and up < w.letters.size(), "%d of %d up" % [up, w.letters.size()])
	check("stones fly while they break through", w._stone.any(func(s: Dictionary) -> bool: return float(s.life) > 0.0))
	await _until(func() -> bool: return w.standing())
	check("the question stands", w.standing() and w.spelled() == w.words.replace(" ", ""), w.spelled())
	check("every letter reached its place", w.letters.all(func(l: Dictionary) -> bool: return ((l.node as Node3D).position as Vector3).distance_to(l.at) < 0.01))
	# Type your own.
	var bar: WordsBar = menu.words_bar
	check("text bar is there and Play keeps the focus", bar != null and t.get_viewport().gui_get_focus_owner() != null and t.get_viewport().gui_get_focus_owner().name == "TitlePlay")
	bar.edit.text = " Eddie   was here "
	bar.edit.text_submitted.emit(bar.edit.text)
	check("typed words are saved", String(Save.setting("title_words")) == "Eddie was here", String(Save.setting("title_words")))
	check("the old words sink first", w._state == "sink")
	await _until(func() -> bool: return w.standing())
	check("the letters spell the typed words", w.words == "Eddie was here" and w.spelled() == "Eddiewashere", w.spelled())
	bar.style.pressed.emit()
	await _until(func() -> bool: return w.standing())
	check("Aa switches to block letters", String(Save.setting("title_words_style")) == "block" and w.style == "block" and w.spelled() == "Eddiewashere")
	menu.show_screen("home")
	check("words are put away off the front screen", not w.visible)
	menu.show_screen("title")
	await t.get_tree().process_frame
	check("your words come up again next time", w.words == "Eddie was here" and menu.words_bar.edit.text == "Eddie was here")
	# The phone is turned: the same words, no second show.
	await _until(func() -> bool: return w.standing())
	w.refit({"span": 3.0, "tall": 1.7, "facing": 0.0})
	check("turning the phone moves the words at once", w.standing() and w.spelled() == "Eddiewashere" and w._span == 3.0)
	# The game's own keyboard (phones, pads).
	bar = menu.words_bar
	bar.edit.text = ""
	bar.open_keys()
	await t.get_tree().process_frame
	var k: WordKeys = bar.keys
	check("the game's keyboard opens", bar.keys_open() and k.is_inside_tree())
	for ch: String in ["G", "O"]:
		(k.find_child("Key_%d" % ch.unicode_at(0), true, false) as Button).pressed.emit()
	(k.find_child("KeySpace", true, false) as Button).pressed.emit()
	(k.find_child("KeySpace", true, false) as Button).pressed.emit()
	(k.find_child("Key_66", true, false) as Button).pressed.emit()
	(k.find_child("KeyBack", true, false) as Button).pressed.emit()
	(k.find_child("Key_33", true, false) as Button).pressed.emit()
	check("keys type, one space at a time, and the first letter is a capital", k.text == "Go !", k.text)
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_Z
	ev.unicode = "z".unicode_at(0)
	k._input(ev)
	check("a real keyboard types into it too", k.text == "Go !z", k.text)
	menu._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await t.get_tree().process_frame
	check("the phone's Back closes the keyboard, not the game", not bar.keys_open() and menu._screen == "title" and String(Save.setting("title_words")) == "Eddie was here")
	bar.edit.text = "Go"
	bar.open_keys(true)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	check("opened from a pad, a key has the focus", t.get_viewport().gui_get_focus_owner() != null and bar.keys.is_ancestor_of(t.get_viewport().gui_get_focus_owner()))
	(bar.keys.find_child("KeyRise", true, false) as Button).pressed.emit()
	await t.get_tree().process_frame
	check("RISE saves the words and closes the keyboard", String(Save.setting("title_words")) == "Go" and not bar.keys_open() and bar.edit.text == "Go")
	bar.submit("")
	check("an empty bar brings a question back", String(Save.setting("title_words")) == "" and String(w._next.text) in RisingWords.QUESTIONS)
	# Reduce motion: calm letters, no stones.
	Save.data.settings.reduce_motion = true
	menu.show_screen("home")
	menu.show_screen("title")
	await _until(func() -> bool: return w.standing())
	check("Reduce motion: no flying stones", w.standing() and not w._stone.any(func(s: Dictionary) -> bool: return float(s.life) > 0.0))
	Save.data.settings.reduce_motion = false
	# Off: the front screen as it was.
	Save.data.settings.title_words_on = false
	menu.show_screen("home")
	menu.show_screen("title")
	await t.get_tree().process_frame
	check("off: no bar, no ground, no words", menu.words_bar == null and not w.visible and not menu.stage.words_on() and menu.content.find_child("WordsBar", true, false) == null)
	for i in 150:
		await t.get_tree().process_frame
	check("off: the camera is where it was", menu.stage.cam.position.distance_to(Vector3(menu.stage.cam.position.x, 2.4, 11.5)) < 0.05, str(menu.stage.cam.position))
	Save.data = Save.defaults()


func _until(cond: Callable, most := 900) -> void:
	for i in most:
		if cond.call():
			return
		await t.get_tree().process_frame


func _front(style: String, ch: String) -> float:
	var tm := TextMesh.new()
	tm.text = ch
	tm.font = RisingWords.font(style)
	tm.font_size = 64
	tm.pixel_size = 1.0 / 64.0
	tm.depth = RisingWords.DEPTH
	tm.curve_step = 2.0
	var a := 0.0
	for s in tm.get_surface_count():
		var arr := tm.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			if n[ix[i]].z > 0.7:
				a += (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).length() * 0.5
	return a

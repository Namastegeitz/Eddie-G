extends RefCounted
## Smoke group "arcade": the walk-in arcade (framework, the walk-in path)
## and every cabinet game (rules, scoring, a scripted play-through).
## Run alone: CSD_SMOKE=arcade godot --headless --path . res://tests/smoke.tscn --fixed-fps 60

var t: Node   # the smoke test (check(), get_tree())


func _init(smoke: Node) -> void:
	t = smoke


func check(what: String, ok: bool, detail := "") -> void:
	t.check("arcade: " + what, ok, detail)


func run() -> void:
	_framework()
	_save_keys()
	for d: Dictionary in ArcadeCatalog.all():
		var fn := "game_" + String(d.id)
		check("game %s has its own tests" % d.id, has_method(fn))
		if has_method(fn):
			await call(fn)
	await _screen_tests()
	await _menu_buttons()
	await _walk_in_path()


# ---------------------------------------------------------------- framework
func _framework() -> void:
	var ids := {}
	for d: Dictionary in ArcadeCatalog.all():
		var id := String(d.id)
		check("id unique " + id, not ids.has(id))
		ids[id] = true
		check("script exists " + id, ResourceLoader.exists(String(d.script)))
		check("how-to text " + id, (d.get("how", []) as Array).size() >= 2)
		for k in ["touch", "keys", "pad", "name", "style"]:
			check("%s has %s" % [id, k], String(d.get(k, "")) != "")
		check("layout known " + id, String(d.get("layout", "")) in ["dpad", "stick", "paddle", "flippers", "aim", "twin"])
		var g := ArcadeCatalog.make(id)
		check("makes " + id, g != null)
		if g == null:
			continue
		var vs := g.view_size()
		check("view size 4:3 or 3:4 " + id, is_equal_approx(vs.x / vs.y, 4.0 / 3.0) or is_equal_approx(vs.x / vs.y, 3.0 / 4.0), str(vs))
		# Same seed, same game (the bot plays both).
		var a := _bot_run(id, 77, 3000)
		var b := _bot_run(id, 77, 3000)
		check("deterministic " + id, a == b, "%s vs %s" % [a, b])
		g.free()
	check("catalog within the plan", ArcadeCatalog.all().size() <= ArcadeCatalog.PLANNED_UPRIGHT + ArcadeCatalog.PLANNED_TABLES)
	check("hall has room for the plan", ArcadeHall.slots().size() >= ArcadeCatalog.PLANNED_UPRIGHT and ArcadeHall.table_slots().size() >= ArcadeCatalog.PLANNED_TABLES)
	check("arcade sounds made", ResourceLoader.exists("res://assets/audio/arc_eat.wav") and ResourceLoader.exists("res://assets/audio/arc_win.wav"))
	# ArcadeInput helpers.
	check("four-way: right", ArcadeInput.four(Vector2(0.9, 0.2)) == Vector2i(1, 0))
	check("four-way: up", ArcadeInput.four(Vector2(0.1, -0.8)) == Vector2i(0, -1))
	check("four-way: dead zone", ArcadeInput.four(Vector2(0.1, 0.1)) == Vector2i.ZERO)


## [score, steps] after the bot plays seed s for up to n steps.
func _bot_run(id: String, s: int, n: int) -> Array:
	var g := ArcadeCatalog.make(id)
	g.setup(s, false)
	var inp := ArcadeInput.new()
	var k := 0
	while k < n and not g.over:
		inp.clear()
		g.bot(inp)
		g.step(inp)
		k += 1
	var out := [g.score, g.steps, g.over]
	g.free()
	return out


func _save_keys() -> void:
	check("save default has arcade", Save.defaults().has("arcade") and Save.defaults().arcade is Dictionary)
	var old := Save.defaults()
	old.erase("arcade")
	var merged: Dictionary = Save.defaults()
	Save._merge(merged, old)
	check("old save gains the arcade key", merged.has("arcade") and merged.arcade is Dictionary)
	Save.data["arcade"] = {}
	check("no best yet", ArcadeScores.best("comet_tail") == 0)
	check("first score is a best", ArcadeScores.record("comet_tail", 120))
	check("lower score isn't", not ArcadeScores.record("comet_tail", 80))
	check("best kept", ArcadeScores.best("comet_tail") == 120)
	check("plays counted", ArcadeScores.plays("comet_tail") == 2)
	Save.data["arcade"] = {}


# ---------------------------------------------------------------- Comet's Tail (snake)
func game_comet_tail() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("comet_tail")
	g.setup(5, false)
	check("comet: starts 4 long", g.body.size() == 4)
	check("comet: heads right", g.heading == Vector2i(1, 0))
	check("comet: one life", g.lives == 1)
	g.turn_to(Vector2i(-1, 0))
	check("comet: can't reverse into the tail", g.queue.is_empty())
	g.turn_to(Vector2i(0, -1))
	g.turn_to(Vector2i(-1, 0))
	g.turn_to(Vector2i(0, 1))
	check("comet: two turns wait at most", g.queue.size() == 2)
	g.queue.clear()
	# Eating: a biscuit right ahead.
	var head: Vector2i = g.body[0]
	g.food = head + Vector2i(1, 0)
	g.advance()
	check("comet: ate", g.eaten == 1 and g.score == 10, "eaten %d score %d" % [g.eaten, g.score])
	g.food = Vector2i(0, 0)
	g.advance()
	g.advance()
	check("comet: grew by 2", g.body.size() == 6, str(g.body.size()))
	# Faster every 5 biscuits; tier scoring.
	for k in 4:
		g.food = g.body[0] + g.heading
		g.advance()
	check("comet: 5 biscuits make it faster", is_equal_approx(g.rate, 7.6), str(g.rate))
	check("comet: 5th biscuit worth 20", g.score == 10 * 4 + 20, str(g.score))
	# Gold biscuit: worth more when fresh.
	var before := g.score
	g.gold = g.body[0] + g.heading
	g.gold_t = g.GOLD_SECS
	g.advance()
	check("comet: fresh gold worth 150", g.score - before == 150, str(g.score - before))
	# New sector after 15 biscuits: drifting rocks appear.
	g.setup(6, false)
	for k in 15:
		g.food = g.body[0] + g.heading
		if g.body[0].x >= g.W - 2:
			g.heading = Vector2i(0, 1) if g.body[0].y < g.H - 2 else Vector2i(0, -1)
			g.food = g.body[0] + g.heading
		g.advance()
	check("comet: sector 2 after 15", g.level == 2, str(g.level))
	check("comet: rocks in sector 2", g.rocks.size() == 3)
	# Crashing into the edge ends the run (after the death flash).
	g.setup(7, false)
	var ended := [false]
	g.finished.connect(func(_s: int) -> void: ended[0] = true)
	var inp := ArcadeInput.new()
	var n := 0
	while not g.over and n < 2000:
		g.step(inp)
		n += 1
	check("comet: the edge ends the run", g.over and ended[0], "steps %d" % n)
	check("comet: crash took a few seconds", n > 60 and n < 400, str(n))
	# Own tail: a loop.
	g.setup(8, false)
	g.body = [Vector2i(10, 10), Vector2i(11, 10), Vector2i(11, 11), Vector2i(10, 11), Vector2i(9, 11)] as Array[Vector2i]
	g._occupied = {}
	for c in g.body:
		g._occupied[c] = true
	g.heading = Vector2i(0, 1)
	g.grow = 1
	g.advance()
	check("comet: biting your tail ends it", g.dying > 0.0)
	# Scripted play-through: the bot plays a whole game.
	var r := _bot_run("comet_tail", 42, 40000)
	check("comet: bot scores well", int(r[0]) >= 300, str(r))
	check("comet: game reaches an end", bool(r[2]) or int(r[1]) >= 40000, str(r))
	g.free()


# ---------------------------------------------------------------- the full-screen player
func _screen_tests() -> void:
	var id := "comet_tail"
	var d := ArcadeCatalog.get_def(id)
	Save.data["arcade"] = {}
	# A phone-sized landscape screen (headless runs have no window).
	var host := Control.new()
	host.size = Vector2(1280, 720)
	t.get_tree().root.add_child(host)
	var sc := ArcadeScreen.new()
	host.add_child(sc)
	var g := ArcadeCatalog.make(id)
	g.setup(3, false)
	sc.open(d, g)
	await t.get_tree().process_frame
	check("screen: how-to card on first play", sc.state == "howto" and sc._card != null)
	sc._close_card()
	ArcadeScores.set_flag(id, "howto_seen")
	check("screen: playing after the card", sc.state == "play")
	# Keys: Up turns the comet.
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_UP
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.get_tree().process_frame
	sc._gather()
	check("screen: Up key turns up", sc._inp.turn == Vector2i(0, -1), str(sc._inp.turn))
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await t.get_tree().process_frame
	# Touch: a swipe left turns left.
	sc.touch_mode = true
	sc._touch_down(3, Vector2(900, 400))
	sc._touch_move(3, Vector2(860, 402))
	sc._gather()
	check("screen: swipe turns", sc._inp.turn == Vector2i(-1, 0), str(sc._inp.turn))
	sc._touch_up(3)
	# Touch joystick on the left.
	sc._touch_down(4, Vector2(150, 500))
	sc._touch_move(4, Vector2(150, 430))
	sc._gather()
	check("screen: joystick up", sc._inp.dir4 == Vector2i(0, -1), str(sc._inp.dir))
	sc._touch_up(4)
	# Pause hands the game back.
	var got := [null]
	sc.paused.connect(func(pg: ArcadeGame) -> void: got[0] = pg)
	sc.pause_game()
	check("screen: pause hands the game back", got[0] == g)
	sc.queue_free()
	g.queue_free()
	# Quit needs two taps, then records the score once.
	var sc2 := ArcadeScreen.new()
	host.add_child(sc2)
	var g2 := ArcadeCatalog.make(id)
	g2.setup(4, false)
	sc2.open(d, g2)
	var closed := [false]
	sc2.closed.connect(func(_s: int) -> void: closed[0] = true)
	g2.score = 55
	sc2._quit_pressed()
	check("screen: first quit tap asks again", not closed[0] and sc2._quit_armed > 0.0)
	sc2._quit_pressed()
	check("screen: second tap quits", closed[0])
	check("screen: quitting records the score", ArcadeScores.best(id) == 55 and ArcadeScores.plays(id) == 1)
	# Autoplay to game over: the game-over card, then play again.
	var sc3 := ArcadeScreen.new()
	host.add_child(sc3)
	var g3 := ArcadeCatalog.make(id)
	g3.setup(9, false)
	sc3.open(d, g3)
	sc3.autoplay = true
	var f := 0
	while not g3.over and f < 6000:
		var inp := ArcadeInput.new()
		g3.bot(inp)
		g3.step(inp)
		f += 1
	if not g3.over:
		g3.game_over()
	await t.get_tree().process_frame
	check("screen: game over state", sc3.state == "over")
	for k in 70:
		await t.get_tree().process_frame
	check("screen: game-over card", sc3._card != null)
	check("screen: score recorded once", ArcadeScores.plays(id) == 2, str(ArcadeScores.plays(id)))
	sc3.play_again()
	check("screen: play again", sc3.state == "play" and not g3.over and g3.score == 0)
	host.queue_free()
	await t.get_tree().process_frame
	Save.data["arcade"] = {}


func _menu_buttons() -> void:
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	t.get_tree().root.add_child(menu)
	await t.get_tree().process_frame
	menu.show_screen("home")
	await t.get_tree().process_frame
	check("home has Visit the Arcade", menu.find_child("VisitArcade", true, false) != null)
	menu.queue_free()
	await t.get_tree().process_frame


# ---------------------------------------------------------------- the walk-in path
func _walk_in_path() -> void:
	Save.data["arcade"] = {}
	ArcadeScores.set_flag("comet_tail", "howto_seen")
	Game.go_arcade()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var hall := t.get_tree().current_scene as ArcadeHall
	check("walk: the arcade scene loads", hall != null)
	if hall == null:
		return
	check("walk: starts with the landing", hall.state == "intro")
	check("walk: pilot in the craft", hall.pilot.get_parent() != hall)
	# Let the landing, cockpit view and climb-out play through.
	var saw_cockpit := false
	var f := 0
	while hall.state == "intro" and f < 900:
		await t.get_tree().process_frame
		if hall.saucer.cockpit and hall.saucer.cockpit.visible:
			saw_cockpit = true
		f += 1
	check("walk: intro hands over", hall.state == "walk", "frames %d" % f)
	check("walk: saw the HD cockpit", saw_cockpit)
	check("walk: pilot climbed out on legs", hall.pilot.get_parent() == hall and hall._legs != null)
	check("walk: canopy opened", hall.saucer.canopy == null or hall.saucer.canopy.transform.origin.y > hall._canopy_rest.origin.y + 0.5)
	check("walk: first person (pilot hidden)", not hall.pilot.visible)
	check("walk: standing by the craft", hall.player.global_position.distance_to(hall.walk_start) < 0.1)
	var cab: ArcadeCabinet = hall.cabinets[0]
	# Walk in: to the doors, through them, along the aisle, to the cabinet.
	var sp := cab.stand_point()
	var ok := await _walk(hall, [Vector3(0, 0, 3.0), Vector3(0, 0, -2.5), Vector3(sp.x * 0.5, 0, sp.z), sp])
	check("walk: reached the cabinet", ok, str(hall.player.global_position))
	check("walk: doors opened on the way", hall.walked > 10.0)
	# Face it and play.
	var to := cab.screen_center() - (hall.player.global_position + Vector3(0, ArcadeHall.EYE, 0))
	hall.yaw = atan2(-to.x, -to.z)
	hall.pitch = 0.0
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	check("walk: cabinet in focus", hall.focus_cab == cab)
	check("walk: prompt shows Play", hall._prompt.visible and hall._prompt.text.contains("Play"))
	hall.interact()
	await t.get_tree().process_frame
	check("walk: playing", hall.state == "play" and hall.screen != null)
	var g := hall.screen.game
	hall.screen.autoplay = true
	for k in 120:
		await t.get_tree().process_frame
	check("walk: the game runs", g.steps > 60, str(g.steps))
	# Pause: back in front of the cabinet, the game parked on its screen.
	hall.screen.pause_game()
	await t.get_tree().process_frame
	check("walk: pause returns to the cabinet", hall.state == "walk" and cab.held == g)
	check("walk: still facing it", hall.focus_cab == cab or (await _refocus(hall)) == cab)
	check("walk: prompt shows Resume", hall._prompt.text.contains("Resume"))
	var frozen := g.steps
	for k in 30:
		await t.get_tree().process_frame
	check("walk: paused game stays frozen", g.steps == frozen)
	hall.interact()
	await t.get_tree().process_frame
	check("walk: resume continues the same game", hall.state == "play" and hall.screen.game == g and cab.held == null)
	# Quit: the score counts, back in the hall.
	hall.screen.quit_game()
	await t.get_tree().process_frame
	check("walk: quit returns to the hall", hall.state == "walk" and hall.screen == null)
	check("walk: the game counted", ArcadeScores.plays("comet_tail") == 1)
	# Walk back out to the saucer and fly home.
	ok = await _walk(hall, [Vector3(sp.x * 0.5, 0, sp.z), Vector3(0, 0, -2.5), Vector3(0, 0, 3.0), hall.walk_start])
	check("walk: back at the saucer", ok, str(hall.player.global_position))
	hall.yaw = 0.0
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	check("walk: saucer offers Fly home", hall.at_saucer and hall._prompt.text.contains("Fly home"))
	hall.interact()
	for k in 4:
		await t.get_tree().process_frame
	check("walk: home screen after flying home", t.get_tree().current_scene != null and t.get_tree().current_scene.scene_file_path == "res://scenes/main.tscn")
	Save.data["arcade"] = {}


func _refocus(hall: ArcadeHall) -> ArcadeCabinet:
	await t.get_tree().process_frame
	return hall.focus_cab


## Steer the walker through the waypoints (as a player would: face, walk).
func _walk(hall: ArcadeHall, points: Array) -> bool:
	for p: Vector3 in points:
		var f := 0
		while f < 900:
			var here := hall.player.global_position
			var d := Vector2(p.x - here.x, p.z - here.z)
			if d.length() < 0.25:
				break
			hall.yaw = atan2(-d.x, -d.y)
			hall.debug_move = Vector2(0, clampf(d.length() / 0.6, 0.3, 1.0))
			await t.get_tree().physics_frame
			f += 1
		hall.debug_move = Vector2.ZERO
		if f >= 900:
			return false
	return true

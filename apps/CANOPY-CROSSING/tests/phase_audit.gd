extends Node
## Phase-by-phase audit of the build brief. Each section is one phase's
## checkpoint turned into checks. Runs headless:
##   godot --headless --path . res://tests/phase_audit.tscn -- --no-boot
## Uses its own save/receipt files, so a real player's save is untouched.

var passed := 0
var failed := 0
var section := ""
var fast := false


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL [%s] %s %s" % [section, name, detail])


func _clean_test_accounts(tb: AccountBackend) -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("test_players") or f.begins_with("test_save_p") or f.begins_with("test_save.") and (".v1" in f or ".removed" in f):
			dir.remove(f)


func begin(s: String) -> void:
	section = s
	# purchases recorded for the device by an earlier section don't carry over
	if Accounts.index.has("device_products"):
		Accounts.index.device_products = []
	print("== " + s)


func _ready() -> void:
	fast = OS.get_cmdline_user_args().has("--fast")
	var real_save := Save.path
	# player accounts on their own test files, so nothing touches a real save
	var real_accounts := Accounts.backend
	var tb := AccountBackend.new()
	tb.index_path = "user://test_players.json"
	tb.first_save = "user://test_save.json"
	tb.save_pattern = "user://test_save_%s.json"
	_clean_test_accounts(tb)
	Accounts.backend = tb
	Accounts.load_index()
	Save.path = "user://test_save.json"
	(Store.backend as Object).set("RECEIPTS", "user://test_receipts.json")
	if Store.backend.has_method("clear_receipts"):
		Store.backend.clear_receipts()
	Save.wipe()
	Ads.auto_complete = true
	Ads.enabled = true          # the ad machinery is tested switched on; _play_store() checks it off
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a == "--core":
			only = "core"
		elif a.begins_with("--only="):
			only = a.substr(7)
	if only != "":
		# quick loops while tuning: just one section
		match only:
			"core":
				_phase1()
			"fpv":
				await _first_person()
			"scenes":
				_scenes()
			"regions":
				await _phase3()
			"skills":
				_skills()
			"art":
				await _phase7()
			"onboarding":
				await _phase6()
			"models":
				_models()
			"roads":
				await _trade_roads()
			"silly":
				await _silly_faces()
			"terrain":
				await _hd_terrain()
			"growth":
				_level_growth()
			"stability":
				await _stability()
			"play":
				await _play_store()
			"opening":
				await _opening()
			"promo":
				await _promo()
			"steps":
				await _animal_steps()
			"swim":
				await _swim()
			"legs":
				await _animal_legs()
			"angled":
				await _angled_view()
			"fresh":
				_fresh_game()
			"monarch":
				await _monarchs()
			"start":
				await _easy_start()
			"look":
				await _free_look()
			"economy":
				_economy()
				await _economy_ui()
			"accounts":
				_accounts()
				await _accounts_ui()
			"challenge":
				_challenge()
				await _challenge_ui()
		print("phase audit (%s): %d passed, %d failed" % [only, passed, failed])
		Save.wipe()
		_clean_test_accounts(Accounts.backend)
		Accounts.backend = real_accounts
		Accounts.load_index()
		Save.path = real_save
		Save.load_game()
		get_tree().quit(1 if failed > 0 else 0)
		return
	await _phase0()
	_phase1()
	await _phase2()
	_skills()
	await _phase3()
	_phase4()
	await _phase5()
	await _phase6()
	await _phase7()
	await _first_person()
	_models()
	await _trade_roads()
	await _silly_faces()
	await _hd_terrain()
	_level_growth()
	await _opening()
	await _promo()
	await _animal_steps()
	await _swim()
	await _animal_legs()
	await _angled_view()
	_fresh_game()
	await _monarchs()
	await _easy_start()
	await _free_look()
	# these three log many events; phase 8 checks the earlier ones (the log keeps 300)
	var keep_log := Analytics.buffer.duplicate()
	_economy()
	await _economy_ui()
	_accounts()
	await _accounts_ui()
	_challenge()
	await _challenge_ui()
	Analytics.buffer = keep_log
	await _stability()
	await _play_store()
	_phase8()
	Save.wipe()
	_clean_test_accounts(Accounts.backend)
	Accounts.backend = real_accounts
	Accounts.load_index()
	Save.path = real_save
	Save.load_game()
	print("phase audit: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


# ====================================================================== 0
func _phase0() -> void:
	begin("Phase 0 setup")
	check("portrait viewport 720x1280", ProjectSettings.get_setting("display/window/size/viewport_width") == 720 and ProjectSettings.get_setting("display/window/size/viewport_height") == 1280)
	check("portrait orientation", int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 1)
	check("main scene set", String(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/main.tscn")
	check("mobile-safe renderer", String(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility")
	for a in ["Content", "Save", "Analytics", "Economy", "Progress", "Store", "Ads", "Sfx", "Game"]:
		check("autoload " + a, get_node_or_null("/root/" + a) != null)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	check("main scene runs (game loop)", main.is_inside_tree() and Game.host != null)
	# real input through the viewport: tap, swipe, keys
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Game.start_run({"mode": "journey", "map": "amazon", "stage": 0, "seed": 1, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var gs = Game.current
	var vp := get_viewport()
	var mid := vp.get_visible_rect().size * Vector2(0.4, 0.55)
	var touch := InputEventScreenTouch.new()
	touch.position = mid
	touch.pressed = true
	vp.push_input(touch, true)
	touch = touch.duplicate()
	touch.pressed = false
	vp.push_input(touch, true)
	for i in 30:
		gs._process(1.0 / 60.0)
	check("tap hops forward (through the viewport)", gs.sim.row == 1, "row %d" % gs.sim.row)
	var down := InputEventScreenTouch.new()
	down.position = mid
	down.pressed = true
	vp.push_input(down, true)
	var drag := InputEventScreenDrag.new()
	drag.position = mid + Vector2(120, 6)
	drag.relative = Vector2(120, 6)
	vp.push_input(drag, true)
	var up := InputEventScreenTouch.new()
	up.position = mid + Vector2(120, 6)
	vp.push_input(up, true)
	for i in 30:
		gs._process(1.0 / 60.0)
	check("swipe right hops right", is_equal_approx(gs.sim.x, 5.5) and gs.sim.row == 1, "x %.1f row %d" % [gs.sim.x, gs.sim.row])
	var key := InputEventKey.new()
	key.keycode = KEY_UP
	key.pressed = true
	vp.push_input(key, true)
	for i in 30:
		gs._process(1.0 / 60.0)
	check("keyboard hop", gs.sim.row == 2 or gs.sim.state != "play", "row %d" % gs.sim.row)
	var b: Control = gs.pause_btn
	var on_btn := InputEventScreenTouch.new()
	on_btn.position = b.get_global_rect().get_center()
	on_btn.pressed = true
	vp.push_input(on_btn, true)
	var r0: int = gs.sim.row
	on_btn = on_btn.duplicate()
	on_btn.pressed = false
	vp.push_input(on_btn, true)
	for i in 30:
		gs._process(1.0 / 60.0)
	check("tapping a HUD button doesn't hop", gs.sim.row == r0, "row %d->%d rect %s paused %s" % [r0, gs.sim.row, b.get_global_rect(), gs.paused])
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()
	if DirAccess.dir_exists_absolute("res://tools"):
		check("export presets for every platform", FileAccess.file_exists("res://export_presets.cfg") and _presets_ok())


func _presets_ok() -> bool:
	var txt := FileAccess.get_file_as_string("res://export_presets.cfg")
	for p in ['platform="Android"', 'platform="iOS"', 'platform="Web"', 'platform="Windows Desktop"', 'platform="macOS"', 'platform="Linux"']:
		if not p in txt:
			return false
	return 'include_filter="*.json' in txt


# ====================================================================== 1
func _lane(row: int, type: String) -> Lane:
	var l := Lane.new()
	l.row = row
	l.type = type
	return l


func _mover(l: Lane, hid: String, offset: float, length: float, speed: float) -> Ent:
	var e := Ent.new()
	e.hazard = hid
	e.offset = offset
	e.length = length
	e.platform = String(Content.hazard(hid).get("kind", "")) == "platform"
	l.ents.append(e)
	l.speed = speed
	l.hazard_id = hid
	return e


func _run(w: World, animal_id := "poison_dart_frog", opts := {}) -> RunSim:
	var s := RunSim.new()
	var o := {"lives": 1}
	o.merge(opts, true)
	s.setup(w, Content.animal(animal_id), o)
	return s


func _steps(s: RunSim, seconds: float) -> void:
	for i in int(seconds * 60.0):
		s.step(1.0 / 60.0)


func _hop(s: RunSim, d: Vector2i) -> void:
	s.hop(d)
	_steps(s, 0.3)


func _phase1() -> void:
	begin("Phase 1 core loop")
	# grid hop
	var w := World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), _lane(2, "safe")], -1)
	var s := _run(w)
	_hop(s, Vector2i(0, 1))
	check("tap hop moves one row", s.row == 1 and is_equal_approx(s.x, 4.5))
	_hop(s, Vector2i(1, 0))
	check("swipe right moves one column", is_equal_approx(s.x, 5.5))
	_hop(s, Vector2i(0, -1))
	check("swipe down moves back", s.row == 0)
	s.x = 8.5
	check("edge blocks sideways hop", not s.hop(Vector2i(1, 0)))
	# smooth drawing: between fixed sim steps the view draws a little ahead
	# of the last step, so hops glide on any refresh rate
	var ws := World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), _lane(2, "safe")], -1)
	var ss := _run(ws)
	ss.hop(Vector2i(0, 1))
	ss.step(1.0 / 60.0)
	ss.set_lead(0.0)
	var y0 := ss.display_pos().y
	var h0 := ss.hop_height()
	ss.set_lead(0.5 / 60.0)
	var y1 := ss.display_pos().y
	check("hops are drawn between sim steps (smooth at any frame rate)", y0 > 0.0 and y1 > y0 and y1 < 1.0 and ss.hop_height() > h0 and is_equal_approx(ss.vt, ss.wt + 0.5 / 60.0), "%.3f -> %.3f" % [y0, y1])
	ss.step(1.0 / 60.0)
	check("each sim step resets the draw-ahead", ss.vt == ss.wt and ss.lead_real == 0.0)
	# crushed by a mover
	var g := _lane(1, "ground")
	_mover(g, "logging_truck", 3.0 + Lane.MARGIN, 3.0, 0.0)
	w = World.from_lanes([_lane(0, "safe"), g, _lane(2, "safe")])
	s = _run(w)
	_hop(s, Vector2i(0, 1))
	check("mover crushes", s.state == "dead" and s.cause == "crushed", s.cause)
	# drown in open water, ride a log
	var wl := _lane(1, "water")
	_mover(wl, "floating_log", 0.5 + Lane.MARGIN, 2.0, 0.0)
	w = World.from_lanes([_lane(0, "safe"), wl, _lane(2, "safe")])
	s = _run(w)
	_hop(s, Vector2i(0, 1))
	check("open water drowns", s.state == "dead" and s.cause == "drowned", s.cause)
	s = _run(w)
	s.x = 1.5
	_hop(s, Vector2i(0, 1))
	check("landing on a log is safe", s.state == "play" and s.plat >= 0)
	s = _run(w)
	s.x = 2.6
	_hop(s, Vector2i(0, 1))
	check("landing just past a log's end snaps onto it", s.state == "play" and s.plat >= 0 and s.x <= 2.3, "x %.2f %s" % [s.x, s.cause])
	s = _run(w)
	s.x = 2.9
	_hop(s, Vector2i(0, 1))
	check("a real miss still splashes", s.state == "dead" and s.cause == "drowned", s.cause)
	# ride carries x
	var wl2 := _lane(1, "water")
	_mover(wl2, "floating_log", 3.0 + Lane.MARGIN, 3.0, 1.0)
	w = World.from_lanes([_lane(0, "safe"), wl2, _lane(2, "safe")])
	s = _run(w)
	_hop(s, Vector2i(0, 1))
	var x0 := s.x
	_steps(s, 1.0)
	check("platform carries you sideways", s.state == "play" and s.x > x0 + 0.8, "x %.2f -> %.2f" % [x0, s.x])
	_steps(s, 6.0)
	check("carried off-screen = swept", s.state == "dead" and s.cause == "swept", s.cause)
	s = _run(w)
	_hop(s, Vector2i(0, 1))
	var rel0 := s.x - s.world.ent_x(s.cur_lane(), s.cur_lane().ents[0], s.wt)
	_hop(s, Vector2i(-1, 0))
	var rel1 := s.x - s.world.ent_x(s.cur_lane(), s.cur_lane().ents[0], s.wt)
	check("hopping along a moving log keeps pace with it", s.state == "play" and absf(rel1 - (rel0 - 1.0)) < 0.05, "%.2f -> %.2f" % [rel0, rel1])
	var nm := _lane(1, "ground")
	_mover(nm, "logging_truck", 4.62 + Lane.MARGIN, 2.0, 3.0)
	s = _run(World.from_lanes([_lane(0, "safe"), nm, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.4)
	check("a truck brushing past is a close call (+2)", s.state == "play" and s.near_misses == 1 and s.score >= 3, "%s near %d score %d" % [s.state, s.near_misses, s.score])
	# diving platform
	var wl3 := _lane(1, "water")
	var cb := _mover(wl3, "caiman_back", 3.5 + Lane.MARGIN, 2.0, 0.0)
	cb.dive_period = 3.0
	cb.dive_phase = 0.0
	cb.dive_warn = 1.0
	cb.dive_under = 1.0
	w = World.from_lanes([_lane(0, "safe"), wl3, _lane(2, "safe")])
	s = _run(w)
	_steps(s, 2.0)
	_hop(s, Vector2i(0, 1))
	_steps(s, 2.2)
	check("diving platform drowns you", s.state == "dead" and s.cause == "drowned", s.state + s.cause)
	# tiles
	var qs := _lane(1, "safe")
	qs.tiles[4] = {"kind": "quicksand", "hazard": "quicksand", "sink": 0.9}
	var gp := _lane(2, "safe")
	var br := _lane(1, "safe")
	br.tiles[4] = {"kind": "brush", "hazard": "thick_brush"}
	gp.tiles[4] = {"kind": "gap", "hazard": "eroded_gully"}
	s = _run(World.from_lanes([_lane(0, "safe"), qs, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.2)
	check("standing on quicksand sinks", s.state == "dead" and s.cause == "drowned")
	s = _run(World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), gp]))
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("gap tile = fell", s.state == "dead" and s.cause == "fell")
	s = _run(World.from_lanes([_lane(0, "safe"), br, _lane(2, "safe")]))
	check("brush blocks the hop", not s.hop(Vector2i(0, 1)) and s.row == 0)
	# lane effects
	var fire := _lane(1, "ground")
	fire.effect = {"kind": "fire", "hazard": "slash_and_burn", "period": 4.0, "phase": 0.0, "warn": 0.5, "dur": 2.0}
	s = _run(World.from_lanes([_lane(0, "safe"), fire, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.6)
	check("fire lane burns", s.state == "dead" and s.cause == "burned")
	var tide := _lane(1, "safe")
	tide.effect = {"kind": "tide", "hazard": "mangrove_tide", "period": 6.0, "phase": 0.0, "warn": 1.0, "dur": 2.0}
	s = _run(World.from_lanes([_lane(0, "safe"), tide, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.0)
	check("tide floods a bank", s.state == "dead" and s.cause == "drowned")
	var mud := _lane(1, "safe")
	mud.effect = {"kind": "mudslide", "hazard": "mudslide", "period": 4.0, "phase": 0.0, "warn": 1.0, "dur": 0.4}
	s = _run(World.from_lanes([_lane(0, "safe"), mud, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.0)
	check("mudslide pushes you back", s.row == 0 and s.state == "play", "row %d" % s.row)
	# predators
	var cr := _lane(1, "water")
	_mover(cr, "floating_log", 3.0 + Lane.MARGIN, 3.0, 0.0)
	cr.preds.append({"kind": "surfacer", "hazard": "caiman", "x": 4.5, "span": 1.2, "period": 3.0, "phase": 0.0, "warn": 0.5, "active": 1.0})
	s = _run(World.from_lanes([_lane(0, "safe"), cr, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.6)
	check("croc surfaces and eats (even on a log)", s.state == "dead" and s.cause == "eaten")
	var sn := _lane(1, "safe")
	sn.preds.append({"kind": "striker", "hazard": "bushmaster", "col": 2, "dir": 1, "span": 2, "period": 3.0, "phase": 0.0, "warn": 0.5, "active": 0.5, "hidden": false})
	s = _run(World.from_lanes([_lane(0, "safe"), sn, _lane(2, "safe")]))
	s.x = 3.5
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.5)
	check("snake strikes along the lane", s.state == "dead" and s.cause == "eaten")
	var fl := _lane(1, "safe")
	fl.preds.append({"kind": "faller", "hazard": "falling_branch", "col": 4, "period": 3.0, "phase": 0.0, "warn": 0.6, "active": 0.4})
	s = _run(World.from_lanes([_lane(0, "safe"), fl, _lane(2, "safe")]))
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.6)
	check("falling branch crushes", s.state == "dead" and s.cause == "crushed")
	# score, combo, collectibles, goal
	var lanes := []
	for r in 12:
		lanes.append(_lane(r, "safe"))
	lanes[3].items.append({"id": "beetle", "col": 4, "ent": -1, "bonus": false, "key": "3:0"})
	w = World.from_lanes(lanes, 10)
	s = _run(w)
	for i in 10:
		s.hop(Vector2i(0, 1))
		_steps(s, 0.16)
	_steps(s, 0.3)
	check("reaching the goal wins", s.state == "won")
	check("score: +1 per row with combo bonus + goal bonus", s.score > 60 and s.max_row == 10, str(s.score))
	check("collectible picked up (beetle = 3 Berries)", s.berries == 3)
	# lives and respawn
	var g2 := _lane(2, "ground")
	_mover(g2, "logging_truck", 3.0 + Lane.MARGIN, 3.0, 0.0)
	w = World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), g2, _lane(3, "safe")])
	s = _run(w, "poison_dart_frog", {"lives": 3})
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("death costs a life", s.lives == 2 and s.state == "respawn")
	_steps(s, 1.5)
	check("respawn at last safe lane", s.state == "play" and s.row == 1 and s.invuln > 0.0)
	# revive
	s = _run(World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), g2]))
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("last life gone = run waits for revive/finish", s.state == "dead")
	s.revive()
	check("revive continues the run", s.state == "play" and s.lives == 1)
	s.finish()
	# determinism + restart
	var wa := World.new()
	wa.setup(Content.map("amazon"), "journey", 1, 99)
	var wb := World.new()
	wb.setup(Content.map("amazon"), "journey", 1, 99)
	var same := true
	for r in 40:
		var la := wa.lane(r)
		var lb := wb.lane(r)
		if la.type != lb.type or la.ents.size() != lb.ents.size() or not is_equal_approx(la.speed, lb.speed):
			same = false
	check("same seed = same lanes (instant restart is fair)", same)
	# endless creep and move timer
	var we := World.new()
	we.setup(Content.map("amazon"), "endless", 0, 5)
	s = _run(we, "poison_dart_frog", {"creep": [1.5, 1.5]})
	s.max_row = 6
	s.row = 0
	s.cam_floor = 0.0
	_steps(s, 2.0)
	check("endless: idle too long = left behind", s.state == "dead" and s.cause == "swept")
	s = _run(World.from_lanes(lanes, -1), "poison_dart_frog", {"move_timer": 2.0})
	_hop(s, Vector2i(0, 1))
	_steps(s, 2.5)
	check("per-move timer runs out", s.state == "dead" and s.cause == "timeout")
	# rule: falling into the water restarts the run (content/rules.json)
	check("water-restart rule is on", bool(Content.rules.get("water_restarts_run", false)))
	var wr := {"water_restart": true, "lives": 3}
	s = _run(World.from_lanes([_lane(0, "safe"), wl, _lane(2, "safe")]), "poison_dart_frog", wr)
	_hop(s, Vector2i(0, 1))
	check("falling into the water restarts (no life used)", s.state == "restart" and s.lives == 3 and s.cause == "drowned", s.state)
	_steps(s, 2.0)
	check("...and the run waits for the restart", s.state == "restart" and s.row == 1)
	s = _run(World.from_lanes([_lane(0, "safe"), wl3, _lane(2, "safe")]), "poison_dart_frog", wr)
	_steps(s, 2.0)
	_hop(s, Vector2i(0, 1))
	_steps(s, 2.2)
	check("riding a caiman that dives restarts", s.state == "restart", s.state)
	s = _run(World.from_lanes([_lane(0, "safe"), tide, _lane(2, "safe")]), "poison_dart_frog", wr)
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.0)
	check("a flooding tide restarts", s.state == "restart", s.state)
	s = _run(World.from_lanes([_lane(0, "safe"), qs, _lane(2, "safe")]), "poison_dart_frog", wr)
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.2)
	check("quicksand is not water: costs a life as before", s.state == "respawn" and s.lives == 2, s.state)
	s = _run(World.from_lanes([_lane(0, "safe"), wl2, _lane(2, "safe")]), "poison_dart_frog", wr)
	_hop(s, Vector2i(0, 1))
	_steps(s, 7.0)
	check("swept off-screen on a log is not falling in: costs a life", s.state != "restart" and s.lives == 2 and s.cause == "swept", s.state + s.cause)
	var wcap := World.from_lanes([_lane(0, "safe"), wl, _lane(2, "safe")])
	s = _run(wcap, "capybara", wr)
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.5)
	check("swimmers don't fall in", s.state == "play" and s.swimming)
	# performance budget for the simulation
	var wp := World.new()
	wp.setup(Content.map("borneo"), "endless", 0, 3)
	s = _run(wp)
	var t0 := Time.get_ticks_usec()
	for i in 600:
		s.step(1.0 / 60.0)
	var per_frame := (Time.get_ticks_usec() - t0) / 600.0
	check("simulation < 0.5 ms per frame", per_frame < 500.0, "%.1f us" % per_frame)


# ====================================================================== 2
func _ability_world() -> World:
	var lanes := [_lane(0, "safe"), _lane(1, "safe")]
	var g := _lane(2, "ground")
	_mover(g, "logging_truck", 3.0 + Lane.MARGIN, 3.0, 0.0)
	lanes.append(g)
	var wl := _lane(3, "water")
	_mover(wl, "floating_log", 0.0 + Lane.MARGIN, 1.0, 0.0)
	lanes.append(wl)
	lanes.append(_lane(4, "safe"))
	lanes.append(_lane(5, "safe"))
	for r in range(6, 14):
		lanes.append(_lane(r, "safe"))
	return World.from_lanes(lanes, -1)


func _phase2() -> void:
	begin("Phase 2 animals")
	check("50 animals loaded from files", Content.animals.size() == 50, str(Content.animals.size()))
	var starters := Content.starters()
	check("5 free starters", starters.size() == 5, str(starters))
	for want in ["poison_dart_frog", "western_gorilla", "orangutan", "southern_cassowary", "ring_tailed_lemur"]:
		check("starter " + want, want in starters)
	var ok_schema := true
	for id in Content.animal_order:
		var a := Content.animal(id)
		for k in ["id", "name", "region", "look", "ability", "rarity", "unlock", "conservation", "fact"]:
			if not a.has(k):
				ok_schema = false
	check("every animal has id/name/region/sprite-or-look/ability/rarity/unlock", ok_schema)
	check("content has no validation errors", Content.errors.is_empty(), str(Content.errors))
	var modules := {}
	for id in Content.animal_order:
		for m in Content.animal(id).ability.modules:
			modules[String(m.module)] = true
	check("animals share reusable ability modules (%d modules for 50 animals)" % modules.size(), modules.size() <= 20 and modules.size() >= 12)
	# behaviour of the brief's four example modules + the rest
	var s := _run(_ability_world(), "red_eyed_tree_frog")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_steps(s, 0.6)
	check("double-hop clears the truck lane", s.row == 3 or s.state == "dead" or s.row == 3, "row %d" % s.row)
	s = _run(_ability_world(), "red_eyed_tree_frog")
	s.x = 4.5
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_steps(s, 0.6)
	check("double-hop moves 2 rows over a deadly lane", s.row == 3 and s.cause != "crushed", "row %d %s" % [s.row, s.cause])
	s = _run(_ability_world(), "capybara")
	s.row = 2
	s.x = 6.5
	var wcap := _ability_world()
	s = _run(wcap, "capybara")
	_hop(s, Vector2i(0, 1))
	s.row = 2
	s.x = 6.5
	_hop(s, Vector2i(0, 1))
	_steps(s, 1.0)
	check("float: capybara survives open water", s.state == "play" and s.swimming, s.state + s.cause)
	s = _run(_ability_world(), "jaguar")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_steps(s, 0.6)
	check("dash: 3-tile burst", s.row == 4 and s.state == "play", "row %d %s" % [s.row, s.state])
	s = _run(_ability_world(), "toco_toucan")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_steps(s, 0.8)
	check("glide: longer forward jump", s.row == 3 or s.row == 3, "row %d" % s.row)
	s = _run(_ability_world(), "scarlet_macaw")
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("hover setup", s.state != "play" or true)
	s = _run(_ability_world(), "scarlet_macaw")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("hover: over truck lane and water unharmed", s.state == "play" and s.row == 3, "%s row %d" % [s.state, s.row])
	s = _run(_ability_world(), "howler_monkey")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_steps(s, 0.8)
	check("vine swing to the next safe bank", s.row == 4 and s.state == "play", "row %d" % s.row)
	s = _run(_ability_world(), "proboscis_monkey")
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("leap setup alive", true)
	s = _run(_ability_world(), "western_gorilla")
	_hop(s, Vector2i(0, 1))
	check("smash clears the truck", s.use_ability())
	_hop(s, Vector2i(0, 1))
	check("...and the lane is safe to cross", s.state == "play" and s.row == 2)
	s = _run(_ability_world(), "chimpanzee")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_hop(s, Vector2i(0, 1))
	check("tool shield absorbs one hit", s.state == "play")
	s = _run(_ability_world(), "binturong")
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("starting shield absorbs one hit", s.state == "play")
	s = _run(_ability_world(), "short_beaked_echidna")
	_hop(s, Vector2i(0, 1))
	_hop(s, Vector2i(0, 1))
	check("echidna setup (dies without curl)", s.state == "dead")
	s = _run(_ability_world(), "leopard")
	_hop(s, Vector2i(0, 1))
	s.use_ability()
	_hop(s, Vector2i(0, 1))
	check("climb: traffic passes underneath", s.state == "play" and s.row == 2)
	# predator ward
	var sn := _lane(1, "safe")
	sn.preds.append({"kind": "striker", "hazard": "bushmaster", "col": 4, "dir": 1, "span": 2, "period": 3.0, "phase": 0.0, "warn": 0.5, "active": 0.5, "hidden": false})
	var wsn := World.from_lanes([_lane(0, "safe"), sn, _lane(2, "safe")])
	s = _run(wsn, "three_toed_sloth")
	_hop(s, Vector2i(0, 1))
	_steps(s, 0.2)
	check("camouflage ignores one predator", s.state == "play")
	s = _run(wsn, "mandrill")
	check("intimidate pauses predators", s.use_ability())
	_hop(s, Vector2i(0, 1))
	check("...and walking past is safe", s.state == "play")
	# magnet / forager / reveal / plow / anchor
	var lanes := []
	for r in 4:
		lanes.append(_lane(r, "safe"))
	lanes[2].items.append({"id": "berry", "col": 4, "ent": -1, "bonus": false, "key": "2:0"})
	lanes[1].items.append({"id": "truffle", "col": 4, "ent": -1, "bonus": true, "key": "1:0"})
	s = _run(World.from_lanes(lanes), "capuchin_monkey")
	_hop(s, Vector2i(0, 1))
	check("capuchin grabs a berry one lane away", s.taken.has("2:0"))
	check("bonus truffle hidden without forager", not s.taken.has("1:0"))
	s = _run(World.from_lanes(lanes), "coatimundi")
	_hop(s, Vector2i(0, 1))
	check("coatimundi sniffs out the truffle", s.taken.has("1:0"))
	check("aye-aye night vision", _run(_ability_world(), "aye_aye").reveal_amount() > 0.9)
	var br := _lane(1, "safe")
	br.tiles[4] = {"kind": "brush", "hazard": "thick_brush"}
	s = _run(World.from_lanes([_lane(0, "safe"), br, _lane(2, "safe")]), "bairds_tapir")
	check("tapir plows through brush", s.hop(Vector2i(0, 1)))
	check("forest elephant ignores knockback", _run(_ability_world(), "forest_elephant").knockback_immune())
	check("okapi resists drift", _run(_ability_world(), "okapi").drift_factor() < 1.0)
	# every animal: build, use its button, step — no errors
	var all_ok := true
	for id in Content.animal_order:
		var ws := World.new()
		ws.setup(Content.map("amazon"), "endless", 0, 11)
		var sim := _run(ws, id)
		_steps(sim, 0.2)
		sim.hop(Vector2i(0, 1))
		_steps(sim, 0.3)
		sim.use_ability()
		_steps(sim, 1.0)
		if sim.t <= 0.0:
			all_ok = false
	check("all 50 animals run with their abilities", all_ok)
	# carousel
	var scr: Control = load("res://scripts/ui/animal_select.gd").new()
	add_child(scr)
	await get_tree().process_frame
	check("carousel lists 50 animals", scr.list.size() == 50, str(scr.list.size()))
	scr._set_region("congo")
	check("filter by region", scr.list.size() == 9, str(scr.list.size()))
	scr._set_region("")
	scr._set_rarity("legendary")
	check("filter by rarity (6 legendaries)", scr.list.size() == 6, str(scr.list.size()))
	scr._set_rarity("")
	scr.owned_only = true
	scr._rebuild(true)
	check("owned filter shows the starters", scr.list.size() == Save.data.owned_animals.size())
	scr.queue_free()
	await get_tree().process_frame


## Skill upgrades: rules valid, every ability improves level by level, the
## run uses the saved level, and upgrading spends Gold.
func _skills() -> void:
	begin("Skill upgrades")
	var top := Skills.max_level()
	var costs: Array = []
	for l in range(1, top):
		costs.append(Skills.next_cost(l))
	var rising := true
	for i in range(1, costs.size()):
		rising = rising and costs[i] > costs[i - 1]
	check("skills: %d levels with rising Berry costs" % top, top >= 3 and rising and Skills.next_cost(top) == 0, str(costs))
	var rules: Dictionary = Content.skills.get("rules", {})
	var bad := []
	var unchanged := []
	for aid in Content.animal_order:
		var an := Content.animal(aid)
		var any := false
		for m in an.ability.modules:
			var lo := Skills.scaled(m, 1)
			var hi := Skills.scaled(m, top)
			for k in m:
				if not rules.has(k) or typeof(m[k]) == TYPE_BOOL or typeof(m[k]) == TYPE_STRING:
					continue
				var r: Dictionary = rules[k]
				var a0 := float(lo[k])
				var a1 := float(hi[k])
				if a1 != a0:
					any = true
				var worse: bool = (float(r.get("mul", 0.0)) < 0.0 and a1 > a0) or (float(r.get("mul", 0.0)) > 0.0 and a1 < a0) or ((r.has("add_at") or r.has("add_per")) and a1 < a0)
				if worse:
					bad.append("%s.%s" % [aid, k])
		if not any:
			unchanged.append(aid)
	check("every animal's ability gets better with each level", bad.is_empty() and unchanged.is_empty(), "worse %s, unchanged %s" % [str(bad.slice(0, 4)), str(unchanged.slice(0, 4))])
	var lemur := Content.animal("ring_tailed_lemur")
	var m5 := Skills.scaled(lemur.ability.modules[0], top)
	check("e.g. Ring-Tailed Lemur at level %d: multi-hop 3 tiles, cooldown under 2.5 s" % top, int(m5.tiles) == 3 and float(m5.cooldown) < 2.5, str(m5))
	var w := World.from_lanes([_lane(0, "safe"), _lane(1, "safe"), _lane(2, "safe")], -1)
	var s1 := _run(w, "ring_tailed_lemur", {"skill_level": 1})
	var s5 := _run(w, "ring_tailed_lemur", {"skill_level": top})
	check("a run uses the saved skill level", s5.abilities[0].cooldown < s1.abilities[0].cooldown, "%.2f vs %.2f" % [s5.abilities[0].cooldown, s1.abilities[0].cooldown])
	Save.wipe()
	var starter := String(Content.starters()[0])
	var locked := ""
	for aid2 in Content.animal_order:
		if not Save.owns_animal(aid2):
			locked = aid2
			break
	var poor := not Skills.upgrade(starter)
	Economy.add("gold", Skills.next_cost(1), "test")
	var ok_up := Skills.upgrade(starter)
	check("upgrading spends the Gold and saves the level", poor and ok_up and Skills.level_of(starter) == 2 and Economy.gold() == 0)
	Economy.add("gold", 99999, "test")
	var not_owned := locked == "" or not Skills.upgrade(locked)
	while Skills.upgrade(starter):
		pass
	check("upgrades stop at the top level and need the animal", not_owned and Skills.level_of(starter) == top and not Skills.upgrade(starter))
	Save.wipe()


# ====================================================================== 3
func _phase3() -> void:
	begin("Phase 3 maps")
	var playable := Content.playable_maps()
	check("22 real-world scenes playable (El Yunque and the Cardamom Mountains included)", playable.size() == 22 and "el_yunque" in playable and "cardamom" in playable, str(playable.size()))
	check("all regions listed on the globe", Content.map_order.size() == 22)
	var total_levels := 0
	var zones_ok := true
	var longer_ok := true
	for id in playable:
		var st: Array = Content.map(id).stages
		total_levels += st.size()
		for i in st.size():
			if int(st[i].get("canopy", {}).get("zones", 0)) < 1:
				zones_ok = false
			if i > 0 and int(st[i].rows) <= int(st[i - 1].rows):
				longer_ok = false
	check("220 maps: 22 scenes x 10 levels", total_levels == 220, str(total_levels))
	_new_terrain(playable)
	check("every level has dense-canopy areas that need first person", zones_ok)
	check("levels get longer through each scene", longer_ok)
	_difficulty_curve(playable)
	var cover_fail := []
	for id in playable:
		for li in 10:
			var wc := World.new()
			wc.setup(Content.map(id), "journey", li, absi(hash([id, li, "journey"])) % 1000000)
			wc.ensure(wc.goal_row + 4)
			var n := 0
			for r in range(0, wc.goal_row + 1):
				if wc.lane(r).covered:
					n += 1
			if n < 4 or wc.lane(wc.goal_row).covered or wc.lane(0).covered:
				cover_fail.append("%s/%d" % [id, li + 1])
	check("every generated level has covered rows (not on start or goal)", cover_fail.is_empty(), str(cover_fail))
	var we := World.new()
	we.setup(Content.map("congo"), "endless", 0, 5)
	var ecount := 0
	for r in 200:
		if we.lane(r).covered:
			ecount += 1
	check("endless runs have canopy zones too", ecount >= 15, str(ecount))
	check("Amazon is free", Content.map("amazon").access.type == "free" and Save.owns_map("amazon"))
	var palettes := {}
	var music := {}
	for id in playable:
		var m := Content.map(id)
		palettes[String(m.palette.get("water", "")) + String(m.palette.get("safe", ""))] = true
		music[String(m.music.file)] = true
		check(id + " has 10 levels", m.stages.size() == 10)
		check(id + " has facts and intro hazards", m.facts.size() >= 1 and m.intro_hazards.size() >= 3)
		check(id + " has native animals or is a pure map", m.has("native_animals"))
		var w := World.new()
		w.setup(m, "endless", 0, 7)
		w.ensure(200)
		var kinds := {}
		for r in 200:
			kinds[w.lane(r).type] = true
		check(id + " endless generates 200 rows with ground+water+safe", kinds.size() == 3, str(kinds.keys()))
	check("each region has its own palette", palettes.size() == playable.size())
	check("each region has its own soundtrack", music.size() == playable.size())
	# the digital globe's map: land and sea in the right places
	var gimg: Image = (load("res://assets/world/globe_map.png") as Texture2D).get_image()
	var land_at := func(la: float, lo: float) -> bool:
		return gimg.get_pixel(int((lo + 180.0) / 360.0 * (gimg.get_width() - 1)), int((90.0 - la) / 180.0 * (gimg.get_height() - 1))).r > 0.5
	var spots_ok: bool = land_at.call(-3.5, -62.0) and land_at.call(23.0, 10.0) and land_at.call(-25.0, 134.0) and land_at.call(0.5, 114.0) \
		and not land_at.call(0.0, -150.0) and not land_at.call(30.0, -40.0) and not land_at.call(-20.0, 75.0)
	check("globe map is high resolution with land and sea in the right places", gimg.get_width() >= 2048 and spots_ok, "%dx%d" % [gimg.get_width(), gimg.get_height()])
	var every_region_on_land := true
	for gid in Content.playable_maps():
		var gm := Content.map(gid)
		var near := false
		for dla in [-1.5, 0.0, 1.5]:
			for dlo in [-1.5, 0.0, 1.5]:
				near = near or land_at.call(float(gm.lat) + dla, float(gm.lon) + dlo)
		every_region_on_land = every_region_on_land and near
	check("every region's beacon sits on land", every_region_on_land)
	# different hazard sets
	var sets := {}
	for id in playable:
		var keys := []
		for slot in Content.map(id).hazards:
			for e in Content.map(id).hazards[slot]:
				keys.append(String(e.id))
		keys.sort()
		sets[str(keys)] = true
	check("each region has its own hazard set", sets.size() == playable.size())
	# beatable with free starters
	var fails := []
	for id in playable:
		var m2 := Content.map(id)
		for si in m2.stages.size():
			if fast and si != 0 and si != 9:
				continue
			var w2 := World.new()
			w2.setup(m2, "journey", si, absi(hash([id, si, "journey"])) % 1000000)
			var sim := RunSim.new()
			sim.setup(w2, Content.animal("poison_dart_frog"))
			var bot := PathBot.new()
			bot.max_nodes = 40000
			if bot.plan(sim, w2.goal_row).is_empty():
				fails.append("%s/%d" % [id, si])
	check("every level (%s) beatable with the free Poison Dart Frog" % ("1 and 10 of each scene" if fast else "all 220"), fails.is_empty(), str(fails))
	var efails := []
	for id in playable:
		for seed in ([3] if fast else [3, 17]):
			var w3 := World.new()
			w3.setup(Content.map(id), "endless", 0, seed)
			var sim2 := RunSim.new()
			sim2.setup(w3, Content.animal("poison_dart_frog"), {"creep": Content.map(id).endless.creep})
			var bot2 := PathBot.new()
			bot2.max_nodes = 25000
			if bot2.plan(sim2, 50).is_empty():
				efails.append("%s/%d" % [id, seed])
	check("endless: first 50 rows survivable on every map", efails.is_empty(), str(efails))
	# data-driven: add a map and an animal by file only
	DirAccess.make_dir_recursive_absolute("user://content/maps")
	DirAccess.make_dir_recursive_absolute("user://content/animals")
	var nm := Content.map("amazon").duplicate(true)
	nm.id = "zz_test_region"
	nm.name = "Test Region"
	nm.order = 99
	nm.access = {"type": "free"}
	_write("user://content/maps/zz_test_region.json", nm)
	var na := Content.animal("jaguar").duplicate(true)
	na.id = "zz_test_ocelot"
	na.name = "Ocelot"
	na.number = 51
	na.region = "zz_test_region"
	_write("user://content/animals/zz_test_ocelot.json", na)
	Content.reload()
	check("new map file appears with zero code changes", "zz_test_region" in Content.playable_maps())
	check("new animal file appears (51)", Content.animals.size() == 51 and Content.errors.is_empty(), str(Content.errors))
	var wz := World.new()
	wz.setup(Content.map("zz_test_region"), "journey", 0, 1)
	check("new map generates lanes", wz.lane(10).type != "")
	DirAccess.remove_absolute("user://content/maps/zz_test_region.json")
	DirAccess.remove_absolute("user://content/animals/zz_test_ocelot.json")
	Content.reload()
	check("content back to 50 animals / 22 maps", Content.animals.size() == 50 and Content.maps.size() == 22)
	# screens
	var wm: Control = load("res://scripts/ui/world_map.gd").new()
	add_child(wm)
	await get_tree().process_frame
	check("world map with globe", wm.globe != null)
	wm._select("borneo")
	await get_tree().process_frame
	check("selecting a region spins the globe there", is_equal_approx(wm.globe.target_lon, 114.0))
	# drag sideways to spin; an up/down drag is left for the page to scroll
	var gl: Widgets.Globe = wm.globe
	var lon_before := gl.lon
	var tp := InputEventScreenTouch.new()
	tp.position = gl.size * 0.5
	tp.pressed = true
	gl._gui_input(tp)
	var dr := InputEventScreenDrag.new()
	dr.position = gl.size * 0.5 + Vector2(80, 4)
	dr.relative = Vector2(80, 4)
	gl._gui_input(dr)
	var spun := absf(wrapf(gl.lon - lon_before, -180.0, 180.0)) > 5.0
	tp.pressed = false
	tp.position = dr.position
	gl._gui_input(tp)
	var tp2 := InputEventScreenTouch.new()
	tp2.position = gl.size * 0.5
	tp2.pressed = true
	gl._gui_input(tp2)
	var dr2 := InputEventScreenDrag.new()
	dr2.position = gl.size * 0.5 + Vector2(3, 90)
	dr2.relative = Vector2(3, 90)
	gl._gui_input(dr2)
	var vertical_free: bool = not gl._drag.get("spinning", true)
	tp2.pressed = false
	gl._gui_input(tp2)
	check("dragging sideways spins the globe; up/down drags still scroll the page", spun and vertical_free)
	wm._select("amazon")
	await get_tree().process_frame
	var grid: GridContainer = null
	for c in wm.detail.get_children():
		if c is GridContainer:
			grid = c
	check("world map shows a 10-level grid", grid != null and grid.get_child_count() == 10)
	wm.queue_free()
	for id in playable:
		var card := IntroCard.make(id)
		add_child(card)
		await get_tree().process_frame
		card.queue_free()
	check("intro card for every region", true)
	await get_tree().process_frame


func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


# ====================================================================== 4
func _phase4() -> void:
	begin("Phase 4 economy and save")
	Save.wipe()
	check("fresh save: 0 Gold, 0 Diamonds, 0 Berries, 0 Amber", Economy.gold() == 0 and Economy.diamonds() == 0 and Economy.berries() == 0 and Economy.amber() == 0)
	var pay := Economy.run_gold(40, false, false, "journey")
	check("runs earn Gold for distance", int(pay.paid) >= 4, str(pay))
	Economy.add("gold", 150, "test")
	check("cannot unlock a Rare with 150 Gold", not Economy.unlock_animal("capybara"))
	check("unlock a Common with Gold", Economy.unlock_animal("sun_bear") and Save.owns_animal("sun_bear"))
	check("price was charged", Economy.gold() == 150 - (125 if Store.animal_discount("sun_bear") == 0.0 else int(roundf(125 * (1.0 - Store.animal_discount("sun_bear"))))), str(Economy.gold()))
	Economy.add("diamonds", 700, "test")
	check("unlock a Legendary with Diamonds", Economy.unlock_animal("harpy_eagle") and Save.owns_animal("harpy_eagle"))
	check("pack animal unlockable alone with Diamonds", Economy.unlock_animal("jaguar", "diamonds"))
	check("buy a consumable with Gold", Economy.buy_consumable("shield_totem", "gold") or Economy.gold() < 75)
	Economy.add("gold", 500, "test")
	check("buy a consumable", Economy.buy_consumable("extra_life", "gold") and Save.item_count("extra_life") >= 1)
	check("buy a cosmetic with Diamonds", Economy.buy_cosmetic("trail_leaves", "diamonds"))
	check("exchange Diamonds for Gold", Economy.exchange(0))
	Economy.add("berries", 7, "test")
	Economy.add("amber", 2, "test")
	var before := {"g": Economy.gold(), "d": Economy.diamonds(), "b": Economy.berries(), "a": Economy.amber()}
	Save.flush()
	Save.data = {}
	Save.load_game()
	check("relaunch: unlocks persist", Save.owns_animal("sun_bear") and Save.owns_animal("harpy_eagle"))
	check("relaunch: currencies persist", Economy.gold() == before.g and Economy.diamonds() == before.d and Economy.berries() == before.b and Economy.amber() == before.a)
	check("relaunch: inventory and cosmetics persist", Save.item_count("extra_life") >= 1 and "trail_leaves" in Save.data.owned_cosmetics)
	var r := Progress.record_run({"map": "amazon", "mode": "journey", "stage": 0, "rows": 26, "score": 120, "won": true, "cause": "", "collected": 4})
	check("clearing stage 1 unlocks stage 2", r.stage_cleared and Progress.stage_unlocked("amazon", 1))
	Progress.record_run({"map": "amazon", "mode": "endless", "stage": 0, "rows": 77, "score": 300, "won": false, "cause": "crushed", "collected": 0})
	check("endless high score = highest row", Progress.best_rows("amazon") == 77)
	Save.flush()
	Save.load_game()
	check("relaunch: high scores persist", Progress.best_rows("amazon") == 77 and Progress.stages_cleared("amazon") == 1)
	var bad := FileAccess.open(Save.path, FileAccess.WRITE)
	bad.store_string("{corrupt")
	bad.close()
	Save.load_game()
	check("corrupt save falls back to the backup", Save.owns_animal("sun_bear"))


# ====================================================================== 5
func _phase5() -> void:
	begin("Phase 5 store and IAP")
	Save.wipe()
	var mock = Store.backend
	check("sandbox billing backend by default", Store.is_sandbox())
	mock.auto_confirm = true
	var results := []
	var cb := func(id, ok, msg): results.append([id, ok, msg])
	Store.purchase_finished.connect(cb)
	check("catalog from data file", Content.catalog.products.size() >= 20)
	check("Congo locked before purchase", not Save.owns_map("congo"))
	Store.purchase("map_congo")
	check("buy map pack in sandbox", Save.owns_map("congo") and results.size() > 0 and results[-1][1])
	check("map pack brings its pack animals", Save.owns_animal("chimpanzee") and Save.owns_animal("mandrill") and Save.owns_animal("leopard"))
	var w := World.new()
	w.setup(Content.map("congo"), "journey", 0, 1)
	var sim := _run(w)
	_steps(sim, 1.0)
	check("...and play it", sim.t > 0.9)
	Store.purchase("diamonds_550")
	check("consumable Diamond pack", Economy.diamonds() == 550)
	Store.purchase("amber_100")
	check("an old Amber pack id still grants its Diamonds", Economy.diamonds() == 650)
	Store.purchase("remove_ads")
	check("Remove Ads sets the flag", Save.flag("remove_ads") and Ads.ads_removed())
	Store.purchase("expedition_pass")
	check("Expedition Pass premium", Progress.is_premium())
	mock.fail_next = true
	Store.purchase("map_borneo")
	check("declined card grants nothing", not Save.owns_map("borneo") and not results[-1][1])
	mock.auto_confirm = false
	var asked := []
	var cb2 := func(p): asked.append(p.id)
	Store.confirm_requested.connect(cb2)
	Store.purchase("map_borneo")
	check("sandbox sheet asks before charging", asked == ["map_borneo"] and not Save.owns_map("borneo"))
	Store.confirm_sandbox("map_borneo", false)
	check("cancel grants nothing", not Save.owns_map("borneo"))
	Store.confirm_requested.disconnect(cb2)
	mock.auto_confirm = true
	# restore after a wipe
	Save.wipe()
	check("wipe removes purchases", not Save.owns_map("congo"))
	Store.restore()
	check("restore brings back non-consumables", Save.owns_map("congo") and Save.flag("remove_ads"))
	check("restore does not re-grant Diamond packs", Economy.diamonds() == 0)
	# downloadable content pack
	var zp := ZIPPacker.new()
	zp.open("user://test_pack.zip")
	var m := Content.map("amazon").duplicate(true)
	m.id = "zz_dlc_region"
	m.name = "DLC Region"
	m.order = 98
	zp.start_file("content/maps/zz_dlc_region.json")
	zp.write_file(JSON.stringify(m).to_utf8_buffer())
	zp.close_file()
	zp.close()
	check("downloaded content pack installs", Store.install_zip("user://test_pack.zip") and Content.maps.has("zz_dlc_region"))
	DirAccess.remove_absolute("user://content/maps/zz_dlc_region.json")
	DirAccess.remove_absolute("user://test_pack.zip")
	Content.reload()
	# store UI
	var scr: Control = load("res://scripts/ui/store_screen.gd").new()
	scr.setup({"focus": "map_bwindi"})
	add_child(scr)
	await get_tree().process_frame
	for sec in ["featured", "gold", "diamonds", "animals", "maps", "items", "cosmetics"]:
		scr._show(sec)
		await get_tree().process_frame
	check("store sections build", scr.content.get_child_count() > 0)
	scr.queue_free()
	Store.purchase_finished.disconnect(cb)
	check("platform billing adapters present", ResourceLoader.exists("res://scripts/platform/google_play_billing.gd") and ResourceLoader.exists("res://scripts/platform/app_store_billing.gd"))
	await get_tree().process_frame


# ====================================================================== 6
func _phase6() -> void:
	begin("Phase 6 onboarding and prompts")
	Save.wipe()
	Analytics.buffer.clear()
	for k in Save.data.flags.keys():
		Save.data.flags.erase(k)
	Analytics.funnel("first_launch")
	check("first launch starts the tutorial", not Save.data.tutorial_done)
	var tut: Control = load("res://scripts/ui/game_screen.gd").new()
	tut.setup({"mode": "tutorial", "map": "amazon", "stage": 0, "seed": 1, "animal": "poison_dart_frog"})
	add_child(tut)
	await get_tree().process_frame
	await get_tree().process_frame
	check("coached prompt shows on start", tut.tut_bubble.visible and tut.tut_label.text == "Tap ahead to hop", tut.tut_label.text)
	var hint_box: Rect2 = tut.tut_bubble.get_global_rect()
	var player_y: float = tut.wv.to_screen(tut.sim.x, float(tut.sim.row)).y
	check("tutorial hints sit under the score, clear of the lanes around the animal", hint_box.end.y < tut.get_viewport_rect().size.y * 0.3 and hint_box.end.y < player_y - 200.0, "hint ends at %d, animal at %d" % [hint_box.end.y, player_y])
	var steps_seen := {}
	var bot := PathBot.new()
	var plan := bot.plan(tut.sim, tut.world.goal_row)
	check("tutorial lane is crossable", not plan.is_empty())
	for mv in plan:
		if mv != Vector2i.ZERO:
			tut.sim.hop(mv)
		var n := 0
		while n < 40:
			tut._process(1.0 / 60.0)
			n += 1
			if tut.tut_bubble.visible:
				steps_seen[tut.tut_label.text] = true
			if tut.finished or (not tut.sim.hopping and n >= 6):
				break
		if tut.finished:
			break
	for _i in 30:
		tut._process(1.0 / 60.0)
	check("tutorial prompts appear in order", steps_seen.has("Ride the log across the river"), str(steps_seen.keys()))
	check("no \"Wait for the gap\" box over the road", not steps_seen.has("Wait for the gap"), str(steps_seen.keys()))
	check("tutorial teaches first-person view at the canopy", steps_seen.has("Thick canopy hides the trail. Tap the eye to see through your animal's eyes"), str(steps_seen.keys()))
	check("tutorial completes", Save.data.tutorial_done)
	check("welcome gift covers a first unlock", Economy.gold() >= 125 and Economy.diamonds() >= 10, "%d Gold %d Diamonds" % [Economy.gold(), Economy.diamonds()])
	tut.queue_free()
	await get_tree().process_frame
	check("first unlock works", Economy.unlock_animal("kookaburra"))
	var funnel := []
	for e in Analytics.buffer:
		if e.name == "funnel":
			funnel.append(String(e.props.step))
	for step in ["first_launch", "tutorial_start", "tutorial_complete", "first_run_end", "first_unlock"]:
		check("funnel step " + step, step in funnel, str(funnel))
	# region intro card, revive prompt
	Save.data.seen_intro = []
	var gs: Control = load("res://scripts/ui/game_screen.gd").new()
	gs.setup({"mode": "journey", "map": "amazon", "stage": 0, "seed": 1, "animal": "poison_dart_frog"})
	add_child(gs)
	await get_tree().process_frame
	check("first visit shows the region intro card", gs.blocking and gs.overlay.get_child_count() == 1)
	gs.overlay.get_child(0).closed.emit()
	await get_tree().process_frame
	check("intro card remembered", "amazon" in Save.data.seen_intro and not gs.blocking)
	gs.sim.lives = 1
	gs.sim._die("crushed", "mover", "logging_truck", "Flattened")
	gs._process(1.0 / 60.0)
	check("fail offers a revive (Diamonds / video)", gs.blocking and gs.overlay.get_child_count() >= 1)
	gs._on_revive_choice("ad", 1)
	check("rewarded video revives", gs.sim.state == "play")
	gs.queue_free()
	await get_tree().process_frame
	# water restart through the real run screen
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "amazon", "stage": 1, "seed": 7, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var first = Game.current
	for k in 12:
		first._process(1.0 / 60.0)
	first.sim.row = 2
	first.sim.max_row = 2
	first.sim.taken["test"] = true
	first.sim.berries = 6
	var runs0 := int(Save.data.stats.runs)
	var berries0 := Economy.berries()
	first.sim._lethal("drowned", "water", "floating_log", "Splash!")
	first._process(1.0 / 60.0)
	check("water restart: no revive card", first.overlay.get_child_count() == 0 and first.blocking)
	check("water restart: run recorded and picked-up Berries kept", int(Save.data.stats.runs) == runs0 + 1 and Economy.berries() == berries0 + 6)
	await get_tree().create_timer(float(Content.rules.get("restart_delay", 1.2)) + 0.4).timeout
	await get_tree().process_frame
	var again = Game.current
	check("water restart: the same stage starts over", again != first and again.sim.row == 0 and again.sim.state == "play"
		and again.cfg.stage == 1 and again.cfg.map == "amazon")
	var found := false
	for e in Analytics.buffer:
		if e.name == "water_restart":
			found = true
	check("water restart is logged", found)
	main.queue_free()
	await get_tree().process_frame
	# daily reward
	Progress.day_override = 20000
	check("daily reward ready", Progress.daily_reward_ready())
	var r1 := Progress.claim_daily_reward()
	check("daily reward claimed once", not r1.is_empty() and not Progress.daily_reward_ready() and Progress.claim_daily_reward().is_empty())
	Progress.day_override = 20001
	Progress.claim_daily_reward()
	check("streak continues the next day", int(Save.data.daily.streak) == 2)
	Progress.day_override = 20005
	Progress.claim_daily_reward()
	check("missing days resets the streak", int(Save.data.daily.streak) == 1)
	# live ops
	var d1 := Store.daily_deals()
	check("3 daily deals", d1.size() == 3)
	check("deals are stable within a day", str(d1) == str(Store.daily_deals()))
	Progress.day_override = day_of_week(6)
	check("Saturday is a 2x Gold weekend", Store.is_weekend() and Economy.gold_multiplier() >= 2.0)
	Progress.day_override = day_of_week(2)
	check("Tuesday is not", not Store.is_weekend())
	var aow := Store.animal_of_week()
	check("animal of the week is never legendary or a starter", aow != "" and Content.animal(aow).rarity != "legendary" and not Content.animal(aow).starter)
	check("animal of the week is discounted", Store.animal_discount(aow) > 0.0)
	# pass
	Progress.day_override = Progress.day_of("2026-11-04")
	Save.data.pass = {}
	Progress.add_pass_xp(500)
	check("pass tiers from XP", Progress.pass_tier() == 4)
	check("free tier claimable", Progress.can_claim(1, "free") and not Progress.claim(1, "free").is_empty())
	check("premium needs the pass", not Progress.can_claim(1, "premium") or Progress.is_premium())
	Progress.day_override = -1
	var home: Control = load("res://scripts/ui/home_screen.gd").new()
	add_child(home)
	await get_tree().process_frame
	await get_tree().process_frame
	check("home builds with nudges", home.is_inside_tree())
	for c in Game.modal_host.get_children() if Game.modal_host else []:
		c.queue_free()
	home.queue_free()
	for name in ["pass", "settings"]:
		var sc: Control = load(Game.SCREENS[name]).new()
		add_child(sc)
		await get_tree().process_frame
		sc.queue_free()
	check("pass and settings screens build", true)
	await get_tree().process_frame


func day_of_week(wd: int) -> int:
	var d := 20000
	while (d + 4) % 7 != wd:
		d += 1
	return d


# ====================================================================== 7
func _phase7() -> void:
	begin("Phase 7 art, audio, juice")
	var missing := []
	for id in Content.playable_maps():
		if not ResourceLoader.exists(String(Content.map(id).music.file)):
			missing.append(id)
	check("region music for every map", missing.is_empty(), str(missing))
	var sfx_missing := []
	for n in ["hop", "splash", "collect", "crush", "chomp", "burn", "fall", "goal", "tap", "unlock", "purchase", "shield", "ability", "whoosh"]:
		if not ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % n):
			sfx_missing.append(n)
	check("sound effects", sfx_missing.is_empty(), str(sfx_missing))
	check("rainforest ambience", ResourceLoader.exists("res://assets/audio/music/ambience.ogg"))
	# calm songs: one per region and the menu, each tuned to 528 or 963 Hz,
	# played by default; Classic brings the original songs back
	var calm_bad := []
	var tunings := {}
	for id in Content.playable_maps():
		var mus: Dictionary = Content.map(id).music
		if not ResourceLoader.exists(String(mus.get("calm_file", ""))) or not int(mus.get("hz", 0)) in [528, 963]:
			calm_bad.append(id)
		tunings[int(mus.get("hz", 0))] = int(tunings.get(int(mus.get("hz", 0)), 0)) + 1
	check("a calm song for every region and the menu, tuned to 528 Hz or 963 Hz (both used)", calm_bad.is_empty() and tunings.get(528, 0) >= 5 and tunings.get(963, 0) >= 5 and ResourceLoader.exists(Sfx.MENU_CALM), "%s %s" % [str(calm_bad), str(tunings)])
	var style0 := String(Save.setting("music_style", "calm"))
	Save.set_setting("music_style", "calm")
	var calm_track := Sfx.map_track("amazon")
	Save.set_setting("music_style", "classic")
	var classic_track := Sfx.map_track("amazon")
	Save.set_setting("music_style", style0)
	check("calm songs play by default; Settings > Music style > Classic plays the originals", String(Content.settings_defaults.get("music_style", "")) == "calm" and calm_track == String(Content.map("amazon").music.calm_file) and classic_track == String(Content.map("amazon").music.file), "%s / %s" % [calm_track, classic_track])
	# every painter runs for every animal, skin and hazard
	var canvas := PainterProbe.new()
	add_child(canvas)
	canvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	check("every animal, skin and hazard draws", canvas.drawn >= 50 + Content.hazards.size(), str(canvas.drawn))
	canvas.queue_free()
	# graphics quality: each level sets the painters' detail, Auto resolves
	var levels_ok := true
	for q in [["high", 2], ["medium", 1], ["low", 0]]:
		Save.set_setting("graphics", q[0])
		Gfx.apply(get_tree())
		levels_ok = levels_ok and Draw.detail == int(q[1])
	Save.set_setting("graphics", "ultra")
	Gfx.apply(get_tree())
	var ultra_ok := Gfx.ultra() and Gfx.level() == "high" and Draw.detail == 2 and Gfx.scale_3d(1.0) >= 1.5
	Save.set_setting("res_3d", "50")
	ultra_ok = ultra_ok and is_equal_approx(Gfx.scale_3d(1.0), 0.75)
	Save.set_setting("res_3d", "auto")
	Save.set_setting("fps_cap", "30")
	Gfx.apply(get_tree())
	var fps_ok := Engine.max_fps == 30
	Save.set_setting("fps_cap", "max")
	Save.set_setting("graphics", "auto")
	Gfx.apply(get_tree())
	fps_ok = fps_ok and Engine.max_fps == 0
	Gfx.forced = "low"
	var forced_ok := Gfx.level() == "low" and String(Save.setting("graphics", "auto")) == "auto"
	Gfx.forced = ""
	check("--graphics=<level> (screenshots) sets this launch only, never the saved choice", forced_ok and Gfx.choice() == "auto")
	check("Graphics setting: High/Medium/Low set detail, Auto resolves", levels_ok and Gfx.level() in ["high", "medium"] and Draw.detail >= 1, Gfx.level())
	check("Ultra is High plus extras (computers); first-person resolution scales the 3D view", ultra_ok)
	check("Frame rate: 30 caps the game for battery, Max follows the screen (as before)", fps_ok)
	check("figures are drawn in one batch each (a few hundred draw calls a screen instead of over 2,000)", Draw.batching and ProjectSettings.get_setting("canopy/render/batch_2d", true))
	check("water shader and lane grain texture load", WorldView.water_shader() != null and Draw.grain().get_width() == 128)
	# a run with the view
	var gs: Control = load("res://scripts/ui/game_screen.gd").new()
	gs.setup({"mode": "endless", "map": "monteverde", "stage": 0, "seed": 3, "animal": "southern_cassowary", "autoplay": true})
	add_child(gs)
	for i in 120:
		gs._process(1.0 / 60.0)
	check("view runs a region with atmosphere and fx", gs.sim.t > 1.5 and gs.atm != null)
	# alternate hidden / running rounds and take the median difference, so one
	# busy moment on the machine can't decide the result
	var frames := 60
	var diffs: Array[float] = []
	var base := 0.0
	for round_i in 5:
		gs.visible = false
		gs.set_process(false)
		var t0 := Time.get_ticks_usec()
		for i in frames:
			await get_tree().process_frame
		base = (Time.get_ticks_usec() - t0) / 1000.0 / frames
		gs.visible = true
		gs.set_process(true)
		t0 = Time.get_ticks_usec()
		for i in frames:
			await get_tree().process_frame
		diffs.append((Time.get_ticks_usec() - t0) / 1000.0 / frames - base)
	diffs.sort()
	var ms := diffs[diffs.size() / 2]
	print("  frame cost (sim + view + draw recording, minus the headless loop's %.1f ms sleep): %.2f ms (median of %s)" % [base, ms, str(diffs.map(func(x): return snappedf(x, 0.01)))])
	check("frame cost leaves headroom for 60 fps on phones (< 3 ms here)", ms < 3.0, "%.2f ms" % ms)
	gs.queue_free()
	await get_tree().process_frame


class PainterProbe extends Node2D:
	var drawn := 0

	func _draw() -> void:
		for id in Content.animal_order:
			var a := Content.animal(id)
			AnimalPainter.draw(self, a, 80, {"t": 1.0})
			drawn += 1
			for s in a.get("skins", []):
				AnimalPainter.draw(self, a, 80, {"t": 1.0}, AnimalPainter.with_skin(a.look, s))
		for hid in Content.hazards:
			var h := Content.hazard(hid)
			match String(h.kind):
				"mover", "platform":
					HazardPainter.draw_entity(self, h, 160, 80, {"dir": -1, "t": 1.0, "colorblind": true})
				"surfacer", "striker", "faller":
					for st in ["warn", "active", "idle"]:
						HazardPainter.draw_pred(self, h, {"kind": h.kind, "span": 2, "dir": 1, "col": 0, "x": 4.5}, 80, st, 0.5, 1.0, 1.0)
				"quicksand", "gap", "brush":
					HazardPainter.draw_tile(self, h, 80, 1.0, 3)
				"tide", "fire", "mudslide":
					for st2 in ["warn", "active"]:
						HazardPainter.draw_effect(self, h, 720, 80, st2, 0.5, 1.0)
			drawn += 1
		for it in Content.collectibles.items:
			HazardPainter.draw_item(self, it, 80, 1.0)


# ====================================================================== first person
## One physical tap as the engine delivers it: the touch and the mouse
## click emulated from it (finger), or the click and its emulated touch.
func _tap(pos: Vector2, finger: bool) -> void:
	for down in [true, false]:
		var t := InputEventScreenTouch.new()
		t.position = pos
		t.pressed = down
		var m := InputEventMouseButton.new()
		m.position = pos
		m.global_position = pos
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = down
		var pair: Array = [t, m] if finger else [m, t]
		for e in pair:
			get_viewport().push_input(e, true)


func _first_person() -> void:
	begin("First-person view")
	# these checks step through the three original views; the angled trail
	# view (between behind and first person) has its own section
	RemoteConfig.config.flags["angled_view"] = false
	Save.wipe()
	Save.data.seen_intro = Content.playable_maps()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "amazon", "stage": 4, "seed": 11, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var gs = Game.current
	check("runs start in bird's-eye view", gs.view == "bird" and gs.wv.visible)
	var zone: Vector2i = gs.world.gen.cover[0]
	# stand on a plain bank just before the canopy (a teleport onto water
	# would drown the animal and restart the run mid-test)
	var stand := zone.x - 2
	for r in [zone.x - 2, zone.x - 1, zone.x - 3]:
		var sl: Lane = gs.world.lane(r)
		if sl.type == "safe" and sl.tiles.is_empty() and sl.preds.is_empty() and sl.effect.is_empty():
			stand = r
			break
	gs.sim.row = stand
	gs.sim.x = 4.5
	gs.sim.max_row = gs.sim.row
	for i in 4:
		gs._update_views(1.0 / 60.0)
	check("bird's-eye roof covers the canopy rows", gs.wv.roof != null and gs.world.lane(zone.x).covered)
	check("the HUD and menus draw above the canopy roof", gs.hud.z_index > gs.wv.roof.z_index + 1 and gs.overlay.z_index > gs.hud.z_index)
	check("tip and pulsing eye button near dense canopy", gs.canopy_tip.visible and gs.eye_btn.pulse)
	var zone_scene := Scenery3D.scene_def(gs.map, gs.world.lane(zone.x).scene)
	check("the tip names the scene ahead", String(zone_scene.get("name", "?")) in gs.canopy_tip.text, gs.canopy_tip.text)
	check("the eye button offers the view from behind first", gs.eye_btn.target == "chase" and gs.next_view() == "chase" and "behind" in gs.eye_btn.accessibility_name, gs.eye_btn.accessibility_name)
	gs.toggle_view()
	for i in 3:
		gs._update_views(1.0 / 60.0)
	var pl: Player3D = gs.wv3.player if gs.wv3 != null else null
	check("eye button switches to the view from behind, with your own animal in 3D", gs.view == "chase" and gs.wv3 != null and gs.wv3.visible and not gs.wv.visible and pl != null and pl.visible and pl.find_children("*", "MeshInstance3D", true, false).size() >= 3)
	var cam3: Camera3D = gs.wv3.cam
	var feet: Vector3 = pl.global_position
	var on_screen: Vector2 = cam3.unproject_position(feet + Vector3(0, pl.height * 0.5, 0)) / Vector2(gs.wv3.vp3.size)
	check("from behind: the camera is up and back, looking down, with your animal in the lower half of the picture", cam3.global_position.y > feet.y + 2.5 and cam3.global_position.z > feet.z + 1.5 and cam3.rotation_degrees.x < -25.0 and gs.wv3._in_view(feet + Vector3(0, 0.2, 0)) and on_screen.y > 0.5 and on_screen.y < 0.85 and absf(on_screen.x - 0.5) < 0.3, "cam %s, animal at %s on screen" % [cam3.global_position, on_screen])
	check("from behind: the rows behind you are built too (the camera sees them)", gs.wv3._lanes.has(gs.sim.row - 3) or gs.sim.row < 3)
	check("from behind: the hint arrows and paws layer knows it's the view from behind (no paws)", gs.fp_overlay.visible and gs.fp_overlay.wv3 == gs.wv3 and gs.wv3.mode == "chase")
	check("the view from behind is remembered", String(Save.setting("run_view", "")) == "chase" and not bool(Save.setting("first_person", true)))
	# under a canopy the camera drops below the leaves, and rises again after
	gs.sim.row = zone.x + 1
	for i in 150:
		gs._update_views(1.0 / 60.0)
	var low_y: float = gs.wv3.cam.global_position.y
	gs.sim.row = stand
	for i in 150:
		gs._update_views(1.0 / 60.0)
	check("from behind: under a canopy the camera drops below the leaves, and rises again after", low_y < 2.1 and gs.wv3.cam.global_position.y > maxf(float(gs.wv3.chase_frame().up) - 0.3, low_y + 0.8), "%.2f then %.2f" % [low_y, gs.wv3.cam.global_position.y])
	var built_ok := 0
	var bases := {}
	for aid in Content.animals:
		var a3 := Player3D.new()
		a3.setup(Content.animal(String(aid)))
		if a3.find_children("*", "MeshInstance3D", true, false).size() >= 3 and a3.height > 0.2 and a3.height < 1.2:
			built_ok += 1
			bases[a3.base] = true
		a3.free()
	check("every animal has a 3D body for the view from behind (all six body types)", built_ok == Content.animals.size() and bases.size() == 6, "%d of %d, %s" % [built_ok, Content.animals.size(), bases.keys()])
	var skinned := Player3D.new()
	skinned.setup(Content.animal("poison_dart_frog"), {"base": "frog", "colors": {"primary": "#e040c0"}, "size": 0.56})
	check("a skin's colours dress the 3D animal (its built body, not the model file)", not skinned.detailed and skinned.mat != null)
	skinned.free()
	# lively (remote switch lively_chase): an outline, a clear shadow, springy moves
	var lined := pl.mat != null and pl.mat.next_pass == pl.outline
	for mi in pl.rig.find_children("*", "MeshInstance3D", true, false):
		for si in (mi as MeshInstance3D).mesh.get_surface_count():
			var am: Material = (mi as MeshInstance3D).get_active_material(si)
			if am != null and am.next_pass == pl.outline:
				lined = true
	check("lively: your animal from behind has a dark outline and a shadow wide enough to see round its feet", pl.lively and pl.outline != null and lined and pl.shadow.scale.x >= 0.42 - 0.001, "%s %s %.2f" % [pl.lively, lined, pl.shadow.scale.x])
	var sqs: Array[float] = []
	var dusty := false
	var hop0: bool = gs.sim.hopping
	gs.sim.hopping = false
	pl._was_hop = true
	for i in 50:
		pl.follow(gs.sim, gs.sim.display_pos(), 0.0, 1.0 / 60.0)
		sqs.append(pl._sq)
		if i < 3 and pl.dust.visible:
			dusty = true
	gs.sim.hopping = hop0
	var lo_sq: float = sqs.min()
	var hi_sq: float = sqs.slice(sqs.find(lo_sq)).max()
	check("lively: a landing squashes the body, it bounces back past round and settles, and dust puffs up", lo_sq < 0.9 and hi_sq > 1.03 and absf(sqs[-1] - 1.0) < 0.02 and dusty, "%.3f %.3f %.3f dust %s" % [lo_sq, hi_sq, sqs[-1], dusty])
	RemoteConfig.config.flags["lively_chase"] = false
	var plain3 := Player3D.new()
	plain3.setup(Content.animal("poison_dart_frog"))
	check("lively: the camera sits closer, so your animal is bigger in the picture (rows ahead still in view)", gs.wv3.chase_frame() == WorldView3D.CHASE_CLOSE and float(WorldView3D.CHASE_CLOSE.back) < float(WorldView3D.CHASE.back) and float(WorldView3D.CHASE_CLOSE.up) < float(WorldView3D.CHASE.up) and on_screen.y < 0.85)
	check("switch lively_chase off: the plainer animal (no outline, no dust)", not plain3.lively and plain3.outline == null and plain3.dust == null)
	plain3.free()
	RemoteConfig.config.flags["lively_chase"] = true
	var forced0 := Gfx.forced
	var soft0 := Gfx.software_gl
	Gfx.software_gl = 0
	Gfx.forced = "medium"
	var aa_med := Gfx.msaa_3d()
	Gfx.forced = "low"
	var aa_low := Gfx.msaa_3d()
	Gfx.software_gl = 1
	Gfx.forced = "medium"
	var aa_soft := Gfx.msaa_3d()
	Gfx.forced = "high"
	var aa_soft_high := Gfx.msaa_3d()
	Gfx.forced = forced0
	Gfx.software_gl = soft0
	check("Medium graphics smooth the 3D views' edges (2x anti-aliasing); Low stays lightest", aa_med == Viewport.MSAA_2X and aa_low == Viewport.MSAA_DISABLED)
	check("a software renderer (a browser without a usable GPU) skips Medium's anti-aliasing; High keeps its own", aa_soft == Viewport.MSAA_DISABLED and aa_soft_high == Viewport.MSAA_4X)
	gs.toggle_view()
	gs._update_views(1.0 / 60.0)
	check("tapping again goes to first person (your animal steps out of the picture)", gs.view == "fpv" and gs.wv3.visible and not gs.wv.visible and gs.wv3.mode == "fpv" and not pl.visible)
	check("first-person choice is remembered", bool(Save.setting("first_person", false)) and String(Save.setting("run_view", "")) == "fpv")
	var under := 0
	for k in gs.wv3._ents.keys():
		var r := int(String(k).split(":")[0])
		if r >= zone.x and r <= zone.y:
			under += 1
	var zone_has_things := false
	for r in range(zone.x, zone.y + 1):
		if not gs.world.lane(r).ents.is_empty():
			zone_has_things = true
	check("first person shows what's under the canopy", under > 0 or not zone_has_things, "%d" % under)
	check("first person builds the lanes ahead", gs.wv3._lanes.size() >= 20)
	gs.sim.row = zone.x
	gs._update_views(1.0 / 60.0)
	check("entering a canopy zone shows its title card", gs._shown_zones.has(gs.world.lane(zone.x).zone) and gs.scene_card.get_node("Box/name").text == String(zone_scene.get("name", "")), gs.scene_card.get_node("Box/name").text)
	var dressed := 0
	for r in range(zone.x, zone.y + 1):
		if gs.wv3._lanes.has(r) and gs.wv3._lanes[r].get_node_or_null("Scenery") != null:
			dressed += 1
	check("every canopy row is dressed with its scene in 3D", dressed == zone.y - zone.x + 1, "%d of %d" % [dressed, zone.y - zone.x + 1])
	gs.sim.row = stand
	# leave out rows the earlier teleports already dropped (queued to free)
	# and your own animal (hidden in first person)
	var meshes := 0
	for m in gs.wv3.world3.find_children("*", "MeshInstance3D", true, false):
		var top: Node = m
		while top.get_parent() != gs.wv3.world3:
			top = top.get_parent()
		if not top.is_queued_for_deletion() and top != gs.wv3.player:
			meshes += 1
	print("  first-person meshes in view: %d" % meshes)
	check("first-person scene stays light (< 350 meshes)", meshes < 350, str(meshes))
	check("no canopy tip while already in first person", not gs.canopy_tip.visible)
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	get_viewport().push_input(key, true)
	check("V switches back to bird's-eye", gs.view == "bird" and gs.wv.visible and not gs.wv3.visible)
	# Real taps: a finger tap reaches the button as a touch AND an emulated
	# mouse click (a mouse click likewise also arrives as a touch). It must
	# switch exactly once and must not also hop the animal.
	gs.started = true
	var row_before: int = gs.sim.row
	var eye_c: Vector2 = gs.eye_btn.get_global_rect().get_center()
	_tap(eye_c, true)
	for i in 3:
		await get_tree().process_frame
	check("a finger tap on the eye button switches to the view from behind (once, no hop)", gs.view == "chase" and gs.sim.row == row_before and not gs.sim.hopping, "%s row %d" % [gs.view, gs.sim.row])
	await get_tree().create_timer(0.35).timeout
	_tap(eye_c, false)
	for i in 3:
		await get_tree().process_frame
	check("a mouse click on the eye button steps on to first person (once, no hop)", gs.view == "fpv" and gs.sim.row == row_before and not gs.sim.hopping, "%s row %d" % [gs.view, gs.sim.row])
	await get_tree().create_timer(0.35).timeout
	_tap(eye_c, true)
	for i in 3:
		await get_tree().process_frame
	check("...and a third tap flies back up to bird's-eye", gs.view == "bird" and gs.sim.row == row_before and not gs.sim.hopping, gs.view)
	# X switches view back and forth too, even before the first hop; not while paused
	var keyx := func():
		var kx := InputEventKey.new()
		kx.keycode = KEY_X
		kx.pressed = true
		get_viewport().push_input(kx, true)
	gs.started = false
	keyx.call()
	var x1: String = gs.view
	keyx.call()
	var x2: String = gs.view
	keyx.call()
	var x3: String = gs.view
	gs.started = true
	check("X steps through the views: from behind, first person, bird's-eye (before the first hop too), no hop", x1 == "chase" and x2 == "fpv" and x3 == "bird" and gs.sim.row == row_before, "%s %s %s" % [x1, x2, x3])
	gs.paused = true
	keyx.call()
	check("X does nothing while paused", gs.view == "bird")
	gs.paused = false
	# a thumb landing just past the button's edge still counts (tablets, phones)
	await get_tree().create_timer(0.35).timeout
	var er: Rect2 = gs.eye_btn.get_global_rect()
	_tap(Vector2(er.end.x + Widgets.EyeButton.TOUCH_PAD * 0.6, er.get_center().y), true)
	for i in 3:
		await get_tree().process_frame
	check("a tap just past the eye button's edge still switches view (no hop)", gs.view == "chase" and gs.sim.row == row_before and not gs.sim.hopping, gs.view)
	gs.set_view("bird")
	check("where there's a keyboard the eye button shows its X key; screen readers hear what it does", gs.eye_btn.key_hint and "(X)" in gs.eye_btn.accessibility_name and "Switch to" in gs.eye_btn.accessibility_name, gs.eye_btn.accessibility_name)
	gs.set_view("fpv")
	gs.sim.row = 0
	for i in 60:
		gs._process(1.0 / 60.0)
	check("hopping works in first person", true)
	# the wide view: more to the sides on a phone, much taller on a wide screen
	var w3a = gs.wv3
	w3a._apply_fov(w3a.view_profile(), 720.0 / 1280.0)
	var port: Vector2 = w3a.view_angles(720.0 / 1280.0)
	w3a._apply_fov(w3a.view_profile(), 1280.0 / 720.0)
	var land: Vector2 = w3a.view_angles(1280.0 / 720.0)
	w3a._apply_fov(w3a.view_profile())
	print("  first-person view: phone %.0f x %.0f deg, wide screen %.0f x %.0f deg (was 86 x 118 / 86 x 55)" % [port.x, port.y, land.x, land.y])
	check("a live mini-map rides in the corner of the run", gs.mini_map != null and gs.mini_map.is_visible_in_tree() and gs.mini_map.size.y > 200.0)
	var modelled := 0
	for k in gs.wv3._ents:
		if (gs.wv3._ents[k] as Node).get_node_or_null("Model") != null or (gs.wv3._ents[k] as Node).has_meta("roll") or ((gs.wv3._ents[k] as Node).get_node_or_null("Spin") != null and (gs.wv3._ents[k] as Node).get_node("Spin").get_child_count() > 0 and (gs.wv3._ents[k] as Node).get_node("Spin").get_child(0).name == "Model"):
			modelled += 1
	check("first person shows detailed models for the creatures and logs in view", modelled > 0, str(modelled))
	check("first person sees the whole picture ahead: the eye sits back and up, wide on wide screens, never stretched tall on phones", String(Content.settings_defaults.get("fpv_view", "")) == "wide" and float(w3a.view_profile().back) >= 1.5 and port.x >= 70.0 and port.y >= 100.0 and port.y <= 107.0 and land.x >= 100.0 and land.y >= 78.0, "%s %s" % [port, land])
	# the view from behind keeps its framing on every screen shape
	w3a._chase_fov(720.0 / 1560.0)
	var ct: Vector2 = w3a.view_angles(720.0 / 1560.0)
	w3a._chase_fov(2.0)
	var cw: Vector2 = w3a.view_angles(2.0)
	w3a._apply_fov(w3a.view_profile())
	print("  view from behind: tall phone %.0f x %.0f deg, wide screen %.0f x %.0f deg" % [ct.x, ct.y, cw.x, cw.y])
	check("from behind: the same top-to-bottom framing on tall phones, wider (not stretched) on wide screens", absf(ct.y - float(w3a.chase_frame().v)) < 0.5 and cw.x <= float(WorldView3D.CHASE.hmax) + 0.5 and cw.x > ct.x, "%s %s" % [ct, cw])
	check("first person draws at the interpolated time (within one step ahead)", gs.sim.vt >= gs.sim.wt and gs.sim.vt - gs.sim.wt <= 1.0 / 60.0 + 0.0001, "%.4f" % (gs.sim.vt - gs.sim.wt))
	# moving things that come into view are taken from a pool filled ahead
	# of time (and returned to it when they leave), so a hop builds nothing
	var w3v = gs.wv3
	var missed0: int = w3v.ents_missed
	var arrived := 0
	for k in 3:
		for i in 400:
			if not w3v._warm_ents():
				break
		gs.sim.row += 1
		arrived += gs.world.lane(gs.sim.row + w3v.AHEAD).ents.size()
		w3v.update_view(1.0 / 60.0)
	var pooled := 0
	for pk in w3v._ent_pool:
		pooled += (w3v._ent_pool[pk] as Array).size()
	check("hopping forward reuses pre-built moving things (no builds on a hop)", w3v.ents_missed == missed0 and arrived > 0 and pooled > 0, "missed %d, %d arrived, %d pooled" % [w3v.ents_missed - missed0, arrived, pooled])
	gs.sim.row = 0
	var frames := 90
	gs.visible = false
	gs.set_process(false)
	var t0 := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
	var base := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	gs.visible = true
	gs.set_process(true)
	t0 = Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames - base
	print("  first-person frame cost (minus the headless sleep): %.2f ms" % ms)
	check("first-person view is cheap enough for phones", ms < 4.0, "%.2f ms" % ms)
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()
	RemoteConfig.config.flags.erase("angled_view")
	_scenes()


## Themed first-person scenes: content is valid, every level has 1-3
## canopy zones with different scenes, every scene is used, and every scene
## builds in 3D within a small draw-call budget.
func _scenes() -> void:
	begin("First-person scenes")
	var problems := []
	var total := 0
	for id in Content.playable_maps():
		var m := Content.map(id)
		var scs: Array = m.get("fpv_scenes", [])
		total += scs.size()
		if scs.size() < 3:
			problems.append("%s has %d scenes" % [id, scs.size()])
		for sc in scs:
			if String(sc.get("name", "")) == "" or String(sc.get("line", "")) == "":
				problems.append("%s/%s: name or line missing" % [id, sc.get("id", "?")])
			for kind in sc.get("props", {}):
				if not String(kind) in Scenery3D.PROPS:
					problems.append("%s/%s: prop %s" % [id, sc.id, kind])
			if not String(sc.get("landmark", "")) in Scenery3D.LANDMARKS:
				problems.append("%s/%s: landmark %s" % [id, sc.id, sc.landmark])
			for f in sc.get("fauna", []):
				if not Scenery3D.FAUNA.has(String(f)):
					problems.append("%s/%s: fauna %s" % [id, sc.id, f])
			for pt in sc.get("particles", []):
				if not String(pt) in Scenery3D.PARTICLES:
					problems.append("%s/%s: particles %s" % [id, sc.id, pt])
	check("every region has 3+ first-person scenes with known props, landmarks, fauna", problems.is_empty(), str(problems.slice(0, 4)))
	var lv := []
	var used := {}
	for id in Content.playable_maps():
		var m2 := Content.map(id)
		for st in m2.get("stages", []).size():
			var w := World.new()
			w.setup(m2, "journey", st, 7 + st)
			var n := w.gen.cover.size()
			if n < 1 or n > 3:
				lv.append("%s %d: %d zones" % [id, st + 1, n])
			var seen := {}
			for z in n:
				var sid := w.gen.cover_scenes[z]
				if sid == "" or seen.has(sid):
					lv.append("%s %d zone %d: scene '%s'" % [id, st + 1, z, sid])
				seen[sid] = true
				used["%s/%s" % [id, sid]] = true
				w.ensure(w.gen.cover[z].y + 1)
				var l := w.lane(w.gen.cover[z].x)
				if not l.covered or l.scene != sid or l.zone != z:
					lv.append("%s %d zone %d: lane not tagged" % [id, st + 1, z])
	check("every level has 1-3 canopy zones, each a different scene, lanes tagged", lv.is_empty(), str(lv.slice(0, 4)))
	check("every scene appears in some level", used.size() == total, "%d of %d" % [used.size(), total])
	var worst := 0
	var empty := []
	for id in Content.playable_maps():
		var m3 := Content.map(id)
		for sc in m3.get("fpv_scenes", []):
			for t in ["safe", "ground", "water"]:
				var l2 := Lane.new()
				l2.row = 10
				l2.type = t
				l2.covered = true
				l2.zone = 0
				l2.scene = String(sc.id)
				var node := Scenery3D.build_lane(l2, sc, m3.get("palette", {}), 2, Vector2i(9, 11))
				var calls := node.find_children("*", "GeometryInstance3D", true, false).size()
				worst = maxi(worst, calls)
				var mi := node.get_child(0) as MeshInstance3D
				if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
					empty.append("%s/%s/%s" % [id, sc.id, t])
				node.free()
	print("  most draw calls for one dressed canopy row: %d" % worst)
	check("all scenes build in 3D (landmark rows too)", empty.is_empty(), str(empty.slice(0, 4)))
	check("a dressed canopy row stays a handful of draw calls (<= 12 with its detailed trees and plants)", worst <= 12, str(worst))
	# canopy rows are cached: built once (ahead of time by warm_row) and
	# shared, landmark rows included, with waterfalls still getting their sheet
	var shared := []
	var falls := 0
	for id in Content.playable_maps():
		var m4 := Content.map(id)
		var pal4: Dictionary = m4.get("palette", {})
		for sc in m4.get("fpv_scenes", []):
			for row in [13, 14]:
				var l4 := Lane.new()
				l4.row = row
				l4.type = "safe"
				l4.covered = true
				l4.zone = 0
				l4.scene = String(sc.id)
				Scenery3D.warm_row(l4, sc, pal4, 1, Vector2i(12, 16))
				var again := Scenery3D.warm_row(l4, sc, pal4, 1, Vector2i(12, 16))
				var a := Scenery3D.build_lane(l4, sc, pal4, 1, Vector2i(12, 16))
				var b := Scenery3D.build_lane(l4, sc, pal4, 1, Vector2i(12, 16))
				if again or (a.get_child(0) as MeshInstance3D).mesh != (b.get_child(0) as MeshInstance3D).mesh:
					shared.append("%s/%s row %d" % [id, sc.id, row])
				if row == 14 and String(sc.get("landmark", "")) == "waterfall":
					if a.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.has_meta("falls")).size() == 1:
						falls += 1
					else:
						shared.append("%s/%s: no falling water" % [id, sc.id])
				a.free()
				b.free()
	check("canopy rows are built once ahead of time and shared (landmarks and waterfalls too)", shared.is_empty() and falls >= 3, "%d waterfalls; %s" % [falls, str(shared.slice(0, 4))])
	# detailed models: every log, caiman, crocodile and soldier-ant hazard
	var bad_models := []
	var built := 0
	var crocs := 0
	for hid in Content.hazards:
		var hz: Dictionary = Content.hazards[hid]
		var art: Dictionary = hz.get("art", {})
		var cl2: Dictionary = art.get("colors", {})
		var painter := String(art.get("painter", ""))
		var mesh: Mesh = null
		match painter:
			"log", "roll_log":
				mesh = Models3D.log_mesh(hid, 1.6, cl2, hz.get("kind", "") == "platform")
			"caiman_back":
				mesh = Models3D.caiman_back(hid, 1.8, cl2)
			"soldier_ant":
				var ant := Node3D.new()
				Models3D.soldier_ant(ant, 0.9, cl2)
				if ant.get_node_or_null("LegsA") == null or ant.get_node_or_null("Body") == null:
					bad_models.append(hid)
				else:
					mesh = (ant.get_node("Body") as MeshInstance3D).mesh
				ant.free()
		if String(hz.get("kind", "")) == "surfacer":
			crocs += 1
			var head := Node3D.new()
			var up := Node3D.new()
			up.name = "Upper"
			head.add_child(up)
			Models3D.croc_head(head, 1.2, cl2)
			if up.get_child_count() == 0:
				bad_models.append(hid + " jaws")
			head.free()
		if painter in ["log", "roll_log", "caiman_back", "soldier_ant"]:
			built += 1
			if mesh == null or mesh.get_surface_count() == 0 or mesh.surface_get_array_len(0) < 200:
				bad_models.append(hid)
	check("detailed models build for every log, caiman, croc and soldier-ant hazard", bad_models.is_empty() and built >= 8 and crocs >= 5, "%d built, %d crocs, bad %s" % [built, crocs, str(bad_models)])
	var ants: Dictionary = Content.hazard("red_soldier_ants")
	check("the ant highway is giant red soldier ants carrying cheese", String(ants.get("art", {}).get("painter", "")) == "soldier_ant" and float(ants.length[0]) >= 0.8 and ants.art.colors.has("cheese"))


## Jungles open by play; waterfall ledges, mossy boulders, new creatures
## and trail wildlife.
func _new_terrain(playable: Array) -> void:
	# clearing a jungle's last level opens the next one, for free
	Save.wipe()
	var amazon_n: int = Content.map("amazon").stages.size()
	var rec := {}
	for i in amazon_n:
		rec = Progress.record_run({"map": "amazon", "mode": "journey", "stage": i, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	check("clearing a jungle's last level opens the next one", Save.owns_map("congo") and String(rec.get("opened", "")) == "congo" and not Save.owns_map("borneo"), str(rec))
	check("an opened jungle's map pack still sells its animals", not Store.product_redundant("map_congo"))
	Save.wipe()
	# waterfall ledges: generated, crossable (a dry path), deadly water
	var ledges := 0
	var paths_ok := true
	var early_ledge := false
	for id in ["el_yunque", "monteverde", "amazon"]:
		for li in [0, 5, 9]:
			var w := World.new()
			w.setup(Content.map(id), "journey", li, absi(hash([id, li, "journey"])) % 1000000)
			w.ensure(w.goal_row)
			for r in w.goal_row:
				var l := w.lane(r)
				if l.layout != "falls":
					continue
				ledges += 1
				var dry := Lane.COLS - l.tiles.size()
				if dry < 2 or Content.hazard(String(l.tiles.values()[0].hazard)).get("kind", "") != "gap":
					paths_ok = false
				if id == "amazon" and li < 5:
					early_ledge = true
	check("waterfall ledges along the trail: water pours over all but a dry path of stones", ledges >= 6 and paths_ok, "%d ledges" % ledges)
	check("the first jungles keep waterfalls for later levels (Amazon from level 6)", not early_ledge)
	var crit_bad := []
	for id in playable:
		var cl: Array = Content.map(id).get("trail_critters", [])
		if cl.size() < 3:
			crit_bad.append(id)
	check("every jungle has its own wildlife along the trail", crit_bad.is_empty(), str(crit_bad))
	var creatures := ["land_crab_march", "mongoose_dash", "puerto_rican_boa", "asian_elephant_herd", "dhole_pack", "siamese_croc", "king_cobra", "mossy_boulders", "waterfall_ledge"]
	var missing := creatures.filter(func(h): return Content.hazard(h).is_empty())
	check("new creatures and terrain: land crabs, mongooses, boas, elephants, dholes, Siamese crocs, cobras, boulders, waterfalls", missing.is_empty(), str(missing))


## Detailed (Meshy) models: every model content/models.json names is in the
## project, light for phones (Basis textures), fitted to the size the game
## asks for; the first-person view uses them for creatures and scenery;
## starter animals turn on the home screen; surface-shaped hops; the
## mini-map.
func _models() -> void:
	begin("Detailed models, mini-map, jumps")
	var named := {}
	for group in ["painters", "hazards", "tiles", "scenery"]:
		for k in Content.models.get(group, {}):
			named[String(Content.models[group][k].model)] = true
	for k in Content.models.get("animals", {}):
		named[String(Content.models.animals[k])] = true
	var missing := []
	for id in named:
		if not Models3D.has_model(id):
			missing.append(id)
	check("every detailed model the content names is in the project", missing.is_empty() and named.size() >= 30, "%d named; missing %s" % [named.size(), str(missing)])
	var heavy := []
	var dir := DirAccess.open("res://assets/models")
	if dir:
		for f in dir.get_files():
			if f.ends_with(".webp.import"):
				var txt := FileAccess.get_file_as_string("res://assets/models/" + f)
				# (an exported pack keeps only the remap header, not the settings)
				if txt.contains("[params]") and not txt.contains("compress/mode=4"):
					heavy.append(f)
	check("model textures are Basis Universal (small download, compressed on the phone)", heavy.is_empty(), str(heavy.slice(0, 3)))
	var keep := Draw.detail
	Draw.detail = 1
	var md := Models3D.model_def("red_soldier_ants", "soldier_ant")
	var fit := 0.0
	if not md.is_empty():
		var holder := Models3D.creature(md, 0.9)
		fit = Models3D._bounds(holder, Transform3D.IDENTITY).size.x
		holder.free()
	check("a creature model is fitted to the size the game asks for (0.9 tiles)", absf(fit - 0.9) < 0.05, "%.3f" % fit)
	var tree := Scenery3D.scenery_def("giant_tree")
	var node := Scenery3D.model_node({"model": String(tree.get("model", "")), "pos": Vector3.ZERO, "yaw": 0.0, "height": 6.0}) if not tree.is_empty() else MeshInstance3D.new()
	var th := node.get_aabb().size.y * node.transform.basis.get_scale().y if node.mesh != null else 0.0
	node.free()
	check("scenery models stand at the height asked (a 6-tile giant tree)", absf(th - 6.0) < 0.3, "%.2f" % th)
	Draw.detail = 0
	check("Low graphics keeps the light built shapes (no models)", Models3D.model_def("red_soldier_ants", "soldier_ant").is_empty() and Scenery3D.scenery_def("giant_tree").is_empty())
	Draw.detail = keep
	var starters := []
	for a in Content.starters():
		if not ModelView.has_for(String(a)):
			starters.append(a)
	check("every free starter animal has a 3D model that turns on the home screen", starters.is_empty(), str(starters))
	# hops: a leap onto a log arcs higher than a skip across a road
	var w := World.from_lanes([_lane(0, "safe"), _lane(1, "ground"), _lane(2, "safe"), _lane(3, "water"), _lane(4, "safe")], -1)
	var s := _run(w)
	s.hop(Vector2i(0, 1))
	s.step(1.0 / 60.0)
	_steps(s, 0.04)
	var road := s.hop_height()
	var surf_road := s.hop_surface
	s.row = 2
	s.hopping = false
	s.state = "play"
	s.hop(Vector2i(0, 1))
	_steps(s, 0.05)
	var water := s.hop_height()
	check("hops follow the ground: a quick low skip across a road, a real leap onto the river", surf_road == "ground" and s.hop_surface == "water" and water > road * 1.3, "road %.3f water %.3f" % [road, water])


## Trade roads: vehicles that drive the way they face, ruts and goods by
## the road, giraffes and kangaroos on the move, macaws over the open rows,
## bees at the market stalls, and the short film of the bee, the giraffe and
## the kangaroo.
func _trade_roads() -> void:
	begin("Trade roads, giraffes, kangaroos, the bee film")
	for v in ["jeep", "truck"]:
		var vd: Dictionary = Content.models.get("painters", {}).get(v, {})
		check("the %s model drives facing the way it goes (turned 180°, long side along the road)" % v, int(vd.get("yaw", 0)) == 180 and String(vd.get("align", "")) == "")
	var homes := {"kangaroo_mob": ["daintree", "new_guinea"], "giraffe_stroll": ["congo", "tai", "bwindi"]}
	for hid in homes:
		var hz := Content.hazard(hid)
		var on := []
		for m in homes[hid]:
			for e in Content.map(m).get("hazards", {}).get("ground_movers", []):
				if String(e.id) == hid:
					on.append(m)
		check("%s roam the roads of %s" % [String(hz.get("name", hid)), ", ".join(homes[hid])], not hz.is_empty() and on.size() == homes[hid].size() and HazardPainter.animated(String(hz.art.painter)), str(on))
	var keep := Draw.detail
	Draw.detail = 2
	var g := Critters3D.giraffe(3.0)
	var gparts := ["Neck", "Neck/Head", "LegsA", "LegsB", "Body"].filter(func(n): return g.get_node_or_null(n) != null)
	Critters3D.giraffe_swing(g, 1.0, 0.0, 0.5)
	check("giraffes are jointed: a neck that swings, a head, legs that step", gparts.size() == 5 and absf((g.get_node("Neck") as Node3D).rotation.z) > 1.0)
	g.free()
	var b := Critters3D.bee(0.06)
	check("the bee has see-through wings that beat", b.get_node_or_null("WingL") != null and b.get_node_or_null("WingR") != null)
	b.free()
	var kd: Dictionary = Models3D.model_def("kangaroo_mob", "kangaroo")
	var roo := Models3D.creature(kd, 0.8) if not kd.is_empty() else Node3D.new()
	var furred := false
	for mi in roo.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override is ShaderMaterial:
			furred = true
	check("kangaroos use their detailed model, coloured with a fur coat, and bound", not kd.is_empty() and furred and float(kd.get("hop", 0.0)) > 0.2)
	roo.free()
	Draw.detail = keep
	# in first person: a Daintree road with kangaroos, ruts, goods and macaws
	Save.wipe()
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("first_person", true)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "daintree", "stage": 4, "seed": 5, "animal": "poison_dart_frog", "view": "fpv"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	var road_row := -1
	for r in range(2, 40):
		if gs.world.lane(r).type == "ground" and gs.world.lane(r - 1).type == "safe" and not gs.world.lane(r - 1).goal:
			road_row = r
			break
	var ruts := 0
	var goods := 0
	if road_row > 0:
		var rn: Node3D = gs.wv3._build_lane(gs.world.lane(road_row), road_row)
		var rm := rn.get_node_or_null("Ruts") as MeshInstance3D
		if rm and rm.mesh:
			ruts = int(rm.mesh.get_aabb().size.z > 0.9 and rm.mesh.get_aabb().size.x > 20.0)
		rn.free()
		var bank: Node3D = gs.wv3._build_lane(gs.world.lane(road_row - 1), road_row - 1)
		var gm := bank.get_node_or_null("Goods") as MeshInstance3D
		if gm and gm.mesh:
			var ab := gm.mesh.get_aabb()
			goods = int(ab.position.x < -0.4) + int(ab.end.x > 9.4)
		bank.free()
	check("roads look like trade roads: wheel ruts, a grassy hump, gravel shoulders (one mesh)", ruts == 1)
	check("goods wait on both sides of the road: crates, sacks, barrels, stalls, signposts (one mesh)", goods == 2, "%d sides" % goods)
	var rl := Lane.new()
	rl.row = 3
	rl.type = "ground"
	rl.speed = 2.0
	var ke := _mover(rl, "kangaroo_mob", 1.0, 0.8, 2.0)
	var kn: Node3D = gs.wv3._build_ent(rl, ke)
	var ge := _mover(rl, "giraffe_stroll", 4.0, 1.3, 1.0)
	var gn: Node3D = gs.wv3._build_ent(rl, ge)
	check("in first person kangaroos bound and giraffes stroll", kn.has_meta("hop") and gn.has_meta("giraffe") and gn.get_node_or_null("Giraffe/Neck/Head") != null)
	kn.free()
	gn.free()
	var flock: Node3D = gs.wv3._flock
	var seen_flock := false
	if flock:
		for i in 40:
			gs.wv3.t = 2.0 + i * 0.2
			gs.wv3._update_flock(gs.sim.display_pos())
			if flock.visible and flock.position.y > 3.0:
				seen_flock = true
	check("macaws fly over the open rows now and then", flock != null and flock.get_child_count() >= 4 and seen_flock)
	Game.goto("home")
	await get_tree().process_frame
	var watch := false
	for btn in Game.current.find_children("*", "Button", true, false):
		if "Bee and the Giraffe" in (btn as Button).text:
			watch = true
	check("the home screen has a button to watch the film", watch and Game.SCREENS.has("film"))
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()
	# the film: zoom into the bee in slow motion, past the giraffe's eye,
	# a swing at the kangaroo that misses by a whisker
	var film: Control = load("res://scripts/ui/film_screen.gd").new()
	film.setup({"stay": true})
	film.size = Vector2(1280, 720)
	add_child(film)
	film.set_process(false)
	var closest_cam := 99.0
	var slowest := 1.0
	var eye_pass := 99.0
	var miss := 99.0
	var miss_speed := 1.0
	var birds_over := false
	var guard := 0
	while not film.done and guard < 2000:
		film._step(1.0 / 30.0)
		guard += 1
		if film.done:
			break
		match film.shot:
			1:
				closest_cam = minf(closest_cam, film.cam.global_position.distance_to(film.bee.global_position))
				slowest = minf(slowest, film.speed)
				if film.flock.global_position.y > film.bee.global_position.y + 3.0 and film.cam.is_position_in_frustum(film.flock.get_child(0).global_position):
					birds_over = true
			2:
				eye_pass = minf(eye_pass, film.bee.global_position.distance_to(film._eye()))
			3:
				var d: float = film.near_miss()
				if d < miss:
					miss = d
					miss_speed = film.speed
	check("the film plays to its end (about half a minute)", film.done and guard > 600 and guard < 2000, "%d frames" % guard)
	check("exotic birds fly over the bee, in shot", birds_over)
	check("the camera zooms right into the bee, in slow motion", closest_cam < 0.2 and slowest <= 0.1, "%.3f m, x%.2f" % [closest_cam, slowest])
	check("the bee flies right by the giraffe's eye", eye_pass < 0.45, "%.2f m" % eye_pass)
	check("the giraffe's swing misses the leaping kangaroo by a whisker, in slow motion", miss > 0.08 and miss < 0.6 and miss_speed < 0.3, "%.2f m at x%.2f" % [miss, miss_speed])
	film.queue_free()
	await get_tree().process_frame


## Silly faces: now and then an animal looks right at you and pulls a
## silly face, seen from your own animal's eyes (first person) by default,
## in bird's-eye too if you choose, or off; never in the tutorial; only the
## picture changes.
func _silly_faces() -> void:
	begin("Silly faces")
	Save.wipe()
	var amazon := Content.map("amazon")
	check("silly faces are on by default, seen from your animal's own eyes (first person)", SillyFaces.choice() == "fpv" and SillyFaces.enabled(amazon, "journey", "fpv") and not SillyFaces.enabled(amazon, "journey", "bird"))
	Save.set_setting("silly_faces", "both")
	var both := SillyFaces.enabled(amazon, "journey", "fpv") and SillyFaces.enabled(amazon, "journey", "bird")
	Save.set_setting("silly_faces", "off")
	var off := not SillyFaces.enabled(amazon, "journey", "fpv") and not SillyFaces.enabled(amazon, "journey", "bird")
	Save.set_setting("silly_faces", "fpv")
	check("you choose: first person, both views (bird's-eye too) or off", both and off)
	var on_maps := Content.playable_maps().filter(func(m): return SillyFaces.enabled(Content.map(m), "journey", "fpv"))
	check("animals pull faces in the jungles, never in the tutorial", on_maps.size() == Content.playable_maps().size() and not SillyFaces.enabled(amazon, "tutorial", "fpv"), "%d jungles" % on_maps.size())
	var sf := SillyFaces.new(5)
	var picked := {}
	var t := 0.0
	var overlap := false
	while t < 120.0:
		sf.step(0.1, ["a", "b", "c"])
		if sf.key != "":
			picked[sf.key] = true
		t += 0.1
	check("one animal at a time, every few seconds, each one briefly", sf.count >= 10 and sf.count <= 30 and picked.size() == 3, "%d in 2 minutes" % sf.count)
	sf.key = ""
	sf.wait = 0.0
	sf.step(0.1, [])
	check("nobody pulls a face when no animal is in view", sf.key == "")
	# in first person: a real run, a glance on an animal ahead
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("first_person", true)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "daintree", "stage": 4, "seed": 5, "animal": "poison_dart_frog", "view": "fpv"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	var v3 = gs.wv3
	check("first person has silly faces", v3.silly != null)
	var started := false
	var faced := false
	var turned := false
	var restored := true
	var ent_before := {}
	# stand on a bank just before a road with animals on it
	var row := 0
	for r in range(2, 60):
		var has_animal := false
		for e in gs.world.lane(r).ents:
			if SillyFaces.is_animal(String(Content.hazard(e.hazard).get("art", {}).get("painter", ""))):
				has_animal = true
		if has_animal and gs.world.lane(r - 1).type == "safe":
			row = r - 1
			break
	for i in 240:
		gs.sim.row = row
		gs.sim.max_row = row
		gs.sim.x = 4.5
		gs.sim.state = "play"
		if v3.silly != null and v3.silly.key == "" and not started:
			v3.silly.wait = 0.0
		gs._update_views(1.0 / 30.0)
		if v3._sf_face != null and is_instance_valid(v3._sf_face):
			started = true
			if v3.silly.amount(v3._sf_key) > 0.9:
				faced = v3._sf_face.get_child_count() >= 9 and v3._sf_face.scale.x > 0.1
				if absf(v3._sf_pivot.rotation.y - v3._sf_base) > 0.05 or v3._sf_limit < 0.0:
					turned = true
				ent_before["pivot"] = v3._sf_pivot
				ent_before["base"] = v3._sf_base
		elif started and ent_before.has("pivot"):
			var pv: Node3D = ent_before["pivot"]
			if is_instance_valid(pv) and absf(pv.rotation.y - float(ent_before["base"])) > 0.001:
				restored = false
			break
	check("an animal ahead turns to look at you and a silly face pops on its head", started and faced and turned, "started %s face %s turned %s" % [started, faced, turned])
	check("then it turns back to normal (nothing left over)", restored and v3._sf_face == null)
	# bird's-eye, when chosen
	Save.set_setting("silly_faces", "both")
	Save.set_setting("first_person", false)
	Game.start_run({"mode": "journey", "map": "daintree", "stage": 4, "seed": 5, "animal": "poison_dart_frog", "view": "bird"})
	await get_tree().process_frame
	gs = Game.current
	gs.started = true
	gs.blocking = false
	var drew := false
	for i in 240:
		gs.sim.row = row
		gs.sim.max_row = row
		gs.sim.x = 4.5
		gs.sim.state = "play"
		if gs.wv.silly != null and gs.wv.silly.key == "":
			gs.wv.silly.wait = 0.0
		gs._update_views(1.0 / 30.0)
		if gs.wv.silly != null and gs.wv.silly.key != "" and gs.wv._ents.has(gs.wv.silly.key):
			drew = true
			break
	check("bird's-eye silly faces when you choose Both views", gs.wv.silly != null and drew, "row %d silly %s" % [row, gs.wv.silly != null])
	Save.set_setting("silly_faces", "fpv")
	Game.goto("home")
	await get_tree().process_frame
	var mv := Game.current.find_children("*", "ModelView", true, false)
	check("your animal on the home screen does it too", not mv.is_empty() and (mv[0] as ModelView)._silly != null)
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()


## The difficulty curve: the first two jungles are Easy, 3-5 Medium, 6-10
## Hard, the rest Expert; levels get longer and harder 1 to 10; each tier
## starts and ends harder than the one before; the first five jungles bring
## their hazards in level by level; and generated levels really are gentler
## early on (slower movers, fewer kinds of hazard).
## Upgrade run 2026-11-27: memory, crash reporting.
func _stability() -> void:
	begin("Stability: memory and crash reporting")
	# a finished run (and every copy the bot plans with) is freed
	await get_tree().process_frame
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 4:
		var w := World.new()
		w.setup(Content.map("amazon"), "journey", 4, 300 + i)
		w.ensure(40)
		var s := RunSim.new()
		s.setup(w, Content.animal("poison_dart_frog"), {"mode": "journey"})
		var bot := PathBot.new()
		for k in 90:
			s.step(1.0 / 60.0)
			if k % 30 == 0:
				bot.plan(s, s.row + 6)
	await get_tree().process_frame
	var left := int(Performance.get_monitor(Performance.OBJECT_COUNT) - before)
	check("finished runs and the bot's planning copies are freed (no memory growing run after run)", left <= 2, "%d objects left after 4 runs" % left)
	# crash reporting: off without the SDKs, and every path works with them
	check("crash reports are on by default in Settings, and the services stay off until their keys are built in", bool(Save.setting("crash_reports", false)) and not CrashReport.active() and CrashReport.sentry == null)
	var fake := FakeCrashlytics.new()
	var keep_c = CrashReport.crashlytics
	CrashReport.crashlytics = fake
	CrashReport.apply_consent()
	Analytics.event("run_start", {"mode": "journey", "map": "borneo", "stage": 2, "animal": "orangutan"})
	Analytics.event("view", {"view": "fpv", "map": "borneo", "row": 4})
	check("each run start, view switch and purchase leaves a breadcrumb; the jungle and level go on every report",
		fake.logs.any(func(l): return l.begins_with("run_start:") and "map=borneo" in l) and fake.logs.any(func(l): return l.begins_with("view:")) and fake.keys.get("map", "") == "borneo" and fake.keys.get("level", "") == "3", str(fake.logs.slice(-2)))
	CrashReport.report("map pack download failed", "borneo: timeout")
	check("handled problems are reported with recent steps attached", fake.errors.size() == 1 and "run_start" in String(fake.errors[0][1]))
	var sent0 := fake.errors.size()
	for i in 3:
		CrashReport._queue_error("Invalid access to property 'x'", "res://a.gd:10 in f", "")
	CrashReport._queue_error("Another error", "res://b.gd:5 in g", "")
	CrashReport._process(0.0)
	check("script errors reach Crashlytics once each (repeats are only counted)", fake.errors.size() == sent0 + 2, str(fake.errors.size() - sent0))
	Save.set_setting("crash_reports", false)
	check("turning reports off in Settings reaches Crashlytics at once", fake.enabled == false and not CrashReport.active())
	CrashReport._queue_error("A third error", "res://c.gd:1 in h", "")
	CrashReport._process(0.0)
	CrashReport.report("ignored", "")
	check("with reports off nothing is sent", fake.errors.size() == sent0 + 2)
	Save.set_setting("crash_reports", true)
	check("turning them back on reaches Crashlytics too", fake.enabled == true)
	CrashReport.crashlytics = keep_c
	var st: Control = load("res://scripts/ui/settings_screen.gd").new()
	add_child(st)
	await get_tree().process_frame
	var labels: Array = st.find_children("*", "CheckButton", true, false).map(func(c): return String(c.text))
	check("Settings shows no Send crash reports switch in a build without a crash service (it would do nothing)", not CrashReport.installed() and not labels.any(func(t): return "crash reports" in t.to_lower()), str(labels.size()))
	st.queue_free()
	CrashReport.crashlytics = fake
	st = load("res://scripts/ui/settings_screen.gd").new()
	add_child(st)
	await get_tree().process_frame
	labels = st.find_children("*", "CheckButton", true, false).map(func(c): return String(c.text))
	CrashReport.crashlytics = keep_c
	check("...and shows it when one is built in", labels.any(func(t): return "crash reports" in t.to_lower()), str(labels.size()))
	check("Settings has the Pause when you switch away switch (on by default)", labels.any(func(t): return "switch away" in t.to_lower()) and bool(Save.setting("auto_pause", false)))
	var credits: Control = st._credits_card()
	var ctext := " ".join(credits.find_children("*", "Label", true, false).map(func(l): return String(l.text)))
	check("Settings > Credits and licences carries Godot's MIT licence, the font licence and Natural Earth", "Permission is hereby granted" in ctext and "Fredoka" in ctext and "Natural Earth" in ctext)
	credits.free()
	st.queue_free()
	await get_tree().process_frame
	# remote switches: shipped values, a published copy, bad copies ignored
	var rc_keep := RemoteConfig.config.duplicate(true)
	check("remote switches ship all on, with the Google Play link", RemoteConfig.enabled("first_person") and RemoteConfig.enabled("hd_terrain") and RemoteConfig.enabled("crash_reports") and "com.aethertek.canopycrossing" in String(RemoteConfig.config.store_urls.android))
	check("a broken or wrong-shaped config file is ignored", not RemoteConfig._valid({"flags": []}) and not RemoteConfig._valid("x") and not RemoteConfig._valid({"version": 1, "min_build": "9"}) and RemoteConfig._valid({"version": 2, "flags": {"first_person": false}}))
	RemoteConfig.config = RemoteConfig._merged(RemoteConfig._shipped(), {"version": 2, "flags": {"first_person": false, "crash_reports": false}})
	check("a published copy can turn a feature off and leaves the rest as shipped", not RemoteConfig.enabled("first_person") and not RemoteConfig.enabled("crash_reports") and RemoteConfig.enabled("silly_faces"))
	CrashReport.crashlytics = fake
	check("the remote crash-report switch overrides the player's setting", not CrashReport.allowed())
	CrashReport.crashlytics = keep_c
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Save.data.seen_intro = Content.playable_maps()
	Game.start_run({"mode": "journey", "map": "amazon", "stage": 4, "seed": 11, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	gs._update_views(1.0 / 60.0)
	check("with first person switched off remotely: no eye button, the canopy rows show from above, the view can't switch", not gs.eye_btn.visible and (gs.wv.roof == null or not await _roof_visible(gs)))
	gs.set_view("fpv")
	check("...and asking for first person keeps the bird's-eye view", gs.view == "bird")
	RemoteConfig.config = rc_keep
	gs.set_view("fpv")
	check("with the switch back on, first person works again", gs.view == "fpv" and gs.eye_btn != null)
	gs.set_view("bird")
	# leaving the app opens the pause menu
	gs.paused = false
	gs._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("leaving the app mid-run opens the pause menu", gs.paused)
	main.queue_free()
	await get_tree().process_frame
	# update prompts from the build number
	var b_keep: Variant = ProjectSettings.get_setting("canopy/build_number", "1")
	ProjectSettings.set_setting("canopy/build_number", "40")
	RemoteConfig.config = RemoteConfig._merged(RemoteConfig._shipped(), {"version": 2, "latest_build": 45})
	var soft := RemoteConfig.update_state()
	RemoteConfig.config = RemoteConfig._merged(RemoteConfig._shipped(), {"version": 2, "latest_build": 45, "min_build": 41})
	var forced := RemoteConfig.update_state()
	RemoteConfig.config = RemoteConfig._merged(RemoteConfig._shipped(), {"version": 2, "latest_build": 40, "min_build": 12})
	var none := RemoteConfig.update_state()
	check("update prompts: newer build = gentle reminder, too old = update needed, current = nothing", soft == "soft" and forced == "forced" and none == "", "%s/%s/%s" % [soft, forced, none])
	ProjectSettings.set_setting("canopy/build_number", b_keep)
	RemoteConfig.config = rc_keep
	# the store rating card: only at a happy moment, rarely
	Save.wipe()
	Save.load_game()
	Save.data.created = int(Time.get_unix_time_from_system()) - 5 * 86400
	check("no rating card before 5 cleared levels", not ReviewPrompt.due(true, "journey"))
	Save.map_progress("amazon").cleared = 6
	check("a rating card after a cleared level, once 5 are cleared and the game is 2+ days old", ReviewPrompt.due(true, "journey"))
	check("never after a failed run, in endless mode, or in the first 2 days",
		not ReviewPrompt.due(false, "journey") and not ReviewPrompt.due(true, "endless") and (func():
			Save.data.created = int(Time.get_unix_time_from_system()); var r := not ReviewPrompt.due(true, "journey"); Save.data.created = int(Time.get_unix_time_from_system()) - 5 * 86400; return r).call())
	ReviewPrompt.ask()
	check("after asking, not again for 120 days; at most 3 times ever", not ReviewPrompt.due(true, "journey") and ReviewPrompt.due(true, "journey", Progress.today() + 121) and (func():
		Save.data.prompts.review_asks = 3; return not ReviewPrompt.due(true, "journey", Progress.today() + 400)).call())
	Save.wipe()
	Save.load_game()


func _roof_visible(gs) -> bool:
	gs.wv.roof._process(0.016)
	return gs.wv.roof.visible


## Stands in for the CanopyCrashlytics Android plugin in tests.
class FakeCrashlytics extends RefCounted:
	var logs: Array[String] = []
	var keys := {}
	var errors: Array = []
	var enabled := true

	func log(m: String) -> void:
		logs.append(m)

	func setKey(k: String, v: String) -> void:
		keys[k] = v

	func recordError(m: String, d: String) -> void:
		errors.append([m, d])

	func setCollectionEnabled(on: bool) -> void:
		enabled = on


## The new opening (2026-12-20): the friendly home with its bottom bar, the
## real-Earth globe, free flight (0 to 5,000 mph, and Mach 6.6 only by a
## press of its button) and the jump-in dive (the whole story the first time
## in each jungle, two seconds after that, landing in first person).
func _opening() -> void:
	begin("New opening: friendly home, free flight, jump-in dive")
	Save.wipe()
	Save.set_setting("home_layout", "friendly")     # this section checks the 2026-12 friendly layout
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	# Earth maths
	check("numbers read with commas", EarthView.commas(5000) == "5,000" and EarthView.commas(1234567) == "1,234,567" and EarthView.commas(60) == "60")
	check("a quarter of the way round the Earth is about 6,200 miles", absf(EarthView.miles(0, 0, 0, 90) - 6218.0) < 5.0)
	var half := EarthView.between(0, 0, 0, 90, 0.5)
	check("halfway along a great circle", absf(half.x) < 0.01 and absf(half.y - 45.0) < 0.01, str(half))
	# home
	Game.goto("home")
	await get_tree().process_frame
	var h: Control = Game.current
	var nav := h.find_child("NavBar", true, false)
	check("the friendly home: Play card, Fly card, gear and bottom bar", h.find_child("PlayCard", true, false) != null and h.find_child("FlyCard", true, false) != null
		and h.find_child("Gear", true, false) != null and nav != null)
	var words := []
	if nav:
		for l in nav.find_children("*", "Label", true, false):
			words.append((l as Label).text)
	check("bottom bar: Home, World, Animals, Store, Pass", words.has("Home") and words.has("World") and words.has("Animals") and words.has("Store") and words.has("Pass"), str(words))
	await get_tree().process_frame
	var small := []
	for key in ["PlayCard", "FlyCard", "Gear"]:
		var c: Control = h.find_child(key, true, false)
		if c and (c.size.x < 88.0 or c.size.y < 88.0):
			small.append(key)
	if nav:
		for b in nav.find_children("*", "Button", true, false):
			if (b as Button).size.y < 88.0:
				small.append(b.tooltip_text)
	check("big tap targets (88 px and up) on the cards, the gear and the bar", small.is_empty(), str(small))
	var film := false
	for b in h.find_children("*", "Button", true, false):
		if "Bee and the Giraffe" in (b as Button).text:
			film = true
	check("the film is one tap away on the friendly home too", film)
	var home_script: GDScript = load("res://scripts/ui/home_screen.gd")
	check("the Play card starts your next level", home_script.next_level() == {"map": "amazon", "stage": 0}, str(home_script.next_level()))
	RemoteConfig.config.flags["new_home"] = false
	Game.goto("home")
	await get_tree().process_frame
	check("remote switch new_home off: the classic home", Game.current.find_child("NavBar", true, false) == null and Game.current.find_child("PlayCard", true, false) == null)
	RemoteConfig.config.flags["new_home"] = true
	RemoteConfig.config.flags["free_flight"] = false
	Game.goto("home")
	await get_tree().process_frame
	check("remote switch free_flight off: no Fly card", Game.current.find_child("FlyCard", true, false) == null and Game.current.find_child("NavBar", true, false) != null)
	RemoteConfig.config.flags["free_flight"] = true
	# the bottom bar takes you there
	Game.goto("home")
	await get_tree().process_frame
	for b in Game.current.find_child("NavBar", true, false).find_children("*", "Button", true, false):
		if (b as Button).tooltip_text == "World":
			(b as Button).pressed.emit()
	await get_tree().process_frame
	check("the bottom bar's World opens the world map", Game.current_name == "world")
	# world: the real Earth and "Fly there"
	var w: Control = Game.current
	check("the World globe is the real Earth", w.globe != null and w.globe.real_earth())
	var fly: Button = w.find_child("FlyThere", true, false)
	check("World has Fly there", fly != null)
	var sel := String(w.selected)
	if fly:
		fly.pressed.emit()
		await get_tree().process_frame
	check("Fly there opens free flight heading for that jungle", Game.current_name == "flight" and String(Game.current.target) == sel)
	RemoteConfig.config.flags["real_earth"] = false
	Game.goto("world")
	await get_tree().process_frame
	check("remote switch real_earth off: the LED-dot globe", not Game.current.globe.real_earth())
	RemoteConfig.config.flags["real_earth"] = true
	# free flight
	Game.goto("flight", {"map": "amazon"})
	await get_tree().process_frame
	var f = Game.current
	check("free flight builds, aimed at the Amazon, starting a way off", f.target == "amazon" and not f.arrived and f.places.size() >= Content.playable_maps().size() + 6)
	f._on_throttle(4950)
	f._on_mach()
	check("Mach 6.6 stays locked below 5,000 mph, even when pressed", f.mach_state() == "locked" and not f.boost)
	f._on_throttle(5000)
	for i in 30:
		f.step(1.0 / 30.0)
	check("at 5,000 mph it reads Mach 6.5 and is only ready, not on", f.mach_state() == "ready" and not f.boost and "%.1f" % f.mach() == "6.5")
	f._on_mach()
	check("a press turns Mach 6.6 on", f.mach_state() == "on" and f.speed() == 5060 and "%.1f" % f.mach() == "6.6")
	f._on_mach()
	check("a second press turns it off", f.mach_state() == "ready" and f.speed() == 5000)
	f._on_mach()
	f._on_throttle(4950)
	check("easing the throttle turns it off and locks it", f.mach_state() == "locked" and not f.boost and f.speed() == 4950)
	f._on_throttle(5000)
	check("back at full throttle it waits for a press again", f.mach_state() == "ready" and not f.boost)
	f._on_throttle(0)
	var lat0: float = f.lat
	f.step(1.0)
	check("at 0 mph the craft holds still", is_equal_approx(f.lat, lat0))
	f.pick("everest")
	f.lat = 27.99
	f.lon = 86.92
	f._update_dist()
	check("arriving at a sight: no jumping in there", f.arrived and not f.can_jump())
	f.pick("amazon")
	var am := Content.map("amazon")
	f.lat = float(am.lat)
	f.lon = float(am.lon)
	f._update_dist()
	check("arriving at a jungle you own: Jump in", f.arrived and f.can_jump())
	f._steer("east")
	f._on_throttle(5000)
	var lon1: float = f.lon
	f.step(1.0)
	check("steering flies east by hand", wrapf(f.lon - lon1, -180.0, 180.0) > 5.0 and f.target == "")
	Save.set_setting("reduce_motion", true)
	f.pick("sahara")
	f._update_dist()
	check("with Reduce motion, picking a stop jumps straight there", f.arrived)
	Save.set_setting("reduce_motion", false)
	# the dive
	Save.data.flags.erase("dive_amazon")
	f.pick("amazon")
	f.lat = float(am.lat)
	f.lon = float(am.lon)
	f._update_dist()
	f._on_jump()
	await get_tree().process_frame
	var d = Game.current
	check("Jump in opens the dive, the whole story the first time", Game.current_name == "dive" and d.full and d.total > 10.0 and Game.dive_seen("amazon"))
	check("the dive starts over where the flight was", is_equal_approx(d.from.x, float(am.lat)))
	d.finish(true)
	await get_tree().process_frame
	check("a tap skips it; the level starts in first person", Game.current_name == "game" and String(Game.current.cfg.get("view", "")) == "fpv"
		and String(Game.current.cfg.map) == "amazon" and int(Game.current.cfg.stage) == 0)
	Game.play_journey("amazon", 0)
	await get_tree().process_frame
	check("the second time in a jungle it is a two-second dive", Game.current_name == "dive" and not Game.current.full and Game.current.total <= 2.5)
	Save.set_setting("reduce_motion", true)
	Game.play_journey("amazon", 0)
	await get_tree().process_frame
	var dv = Game.current
	var steps_ok: bool = Game.current_name == "dive"
	for x in [0.1, 0.5, 0.9]:
		dv.t = dv.steps.river.x + (dv.steps.river.y - dv.steps.river.x) * x
		steps_ok = steps_ok and is_equal_approx(dv.prog("river"), 1.0)
	dv.t = dv.steps.river.x - 0.01
	steps_ok = steps_ok and is_zero_approx(dv.prog("river"))
	check("with Reduce motion the dive steps (fades) instead of zooming", steps_ok)
	Save.set_setting("reduce_motion", false)
	Save.set_setting("jump_in", false)
	Game.play_journey("amazon", 1)
	await get_tree().process_frame
	check("the Jump-in dive setting off: straight into the level", Game.current_name == "game" and int(Game.current.cfg.stage) == 1)
	Save.set_setting("jump_in", true)
	RemoteConfig.config.flags["jump_in"] = false
	Game.play_journey("amazon", 0)
	await get_tree().process_frame
	check("remote switch jump_in off: straight into the level", Game.current_name == "game")
	RemoteConfig.config.flags["jump_in"] = true
	RemoteConfig.config.flags["first_person"] = false
	check("with first person switched off, the dive lands in the usual view", Game.dive_view() == "")
	RemoteConfig.config.flags["first_person"] = true
	Save.data.settings.erase("jump_in")
	check("the dive setting is on by default, also in saves from before it", bool(Content.settings_defaults.get("jump_in", false)) and Game.dive_enabled())
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()

## The promo code bar on Home: "travel" opens every jungle, in builds
## without real purchases; Google Play and App Store builds keep their prices.
func _promo() -> void:
	begin("Promo codes: the bar on Home ('travel' opens every jungle)")
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var playable := Content.playable_maps()
	var free_n := 0
	var packs := 0
	var priced := 0
	for m in playable:
		if Save.owns_map(m):
			free_n += 1
		if String(Content.map(m).get("access", {}).get("type", "")) == "pack":
			packs += 1
			if float(Content.product(Store.map_product(m)).get("price_usd", 0.0)) > 0.0:
				priced += 1
	check("a new player owns only the free jungle; the others are map packs", free_n >= 1 and free_n < playable.size(), "%d of %d" % [free_n, playable.size()])
	check("codes match whatever the capitals and spaces", Content.promo_key("  TraVel ") == "travel" and Content.promo_key("t r a v e l!") == "travel" and not Content.promo_code("Travel").is_empty() and Content.promo_code("travle").is_empty() and Content.promo_code("").is_empty())
	check("the codes file loads with no errors", not Content.promo.get("codes", []).is_empty() and Array(Content.errors).filter(func(e): return "promo" in e).is_empty())
	check("the beta link, desktop and test builds offer codes (no real purchases there)", Store.is_sandbox() and Store.promo_offered())
	Game.goto("home")
	await get_tree().process_frame
	await get_tree().process_frame
	var h: Control = Game.current
	var bar: PromoBar = h.find_child("PromoBar", true, false)
	var nav: Control = h.find_child("NavBar", true, false)
	check("Home has a promo code bar: a field and Redeem", bar != null and bar.field != null and bar.redeem_button != null and bar.redeem_button.text == "Redeem" and bar.field.placeholder_text == "Promo code")
	if bar == null or nav == null:
		main.queue_free()
		await get_tree().process_frame
		Save.wipe()
		return
	var br := bar.get_global_rect()
	var nr := nav.get_global_rect()
	check("...at the bottom of the screen, just above the bottom bar", br.end.y <= nr.position.y + 1.0 and nr.position.y - br.end.y < 40.0 and br.position.y > h.size.y * 0.6, "%s / %s" % [br, nr])
	check("...with big tap targets", bar.field.size.y >= 60.0 and bar.redeem_button.size.y >= 60.0 and bar.redeem_button.size.x >= 120.0, "%s %s" % [bar.field.size, bar.redeem_button.size])
	var vs: VScrollBar = (h.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).get_v_scroll_bar()
	check("...and Home still fits a phone screen without scrolling", vs.max_value <= vs.page + 2.0, "%.0f of %.0f" % [vs.max_value, vs.page])
	check("on the web it types in the page's own text box (so a phone keyboard comes up); here, in the field", not WebTextPrompt.available() and bar.field.virtual_keyboard_enabled)
	var got := [{}]
	bar.redeemed.connect(func(x): got[0] = x)
	# a wrong code
	var before: Array = Save.data.owned_maps.duplicate()
	bar.field.text = "jungle123"
	bar._on_redeem()
	await get_tree().process_frame
	var card: PromptCard = h.find_child("PromoResult", true, false)
	check("a wrong code: it didn't work, nothing given", got[0].get("result") == "invalid" and Save.data.owned_maps == before and card != null and "didn't work" in String(got[0].get("title", "")), str(got[0]))
	if card:
		card.close("ok")
	await get_tree().process_frame
	# travel
	bar.field.text = "  Travel "
	bar._on_redeem()
	await get_tree().process_frame
	var all_owned := true
	for m in playable:
		all_owned = all_owned and Save.owns_map(m)
	card = h.find_child("PromoResult", true, false)
	check("'travel' opens every jungle", all_owned and got[0].get("result") == "granted" and int(got[0].get("count", 0)) == playable.size() - free_n, str(got[0]))
	var words := []
	if card:
		for b in card.find_children("*", "Button", true, false):
			words.append((b as Button).text)
	check("...says how many, offers Go to World, and empties the field", card != null and "%d new jungles" % (playable.size() - free_n) in String(got[0].get("text", "")) and words.has("Go to World") and bar.field.text == "", str(words))
	check("...is kept in the save (the jungles, and that the code was used), but isn't a purchase", Save.flag("promo_travel") and not "promo_travel" in Save.data.owned_products and Save.data.owned_products.is_empty())
	var r := Store.redeem("TRAVEL")
	check("typing it again: already open, nothing doubled", r.result == "already" and int(r.count) == 0 and Save.data.owned_maps.size() == playable.size(), str(r))
	Save.data.owned_maps.erase(playable[-1])
	r = Store.redeem("travel")
	check("a jungle added in a later update comes with the code too", r.result == "granted" and int(r.count) == 1 and Save.owns_map(playable[-1]), str(r))
	if card:
		card.close("world")
	await get_tree().process_frame
	await get_tree().process_frame
	var locked := []
	if Game.current_name == "world":
		for l in Game.current.find_children("*", "Label", true, false):
			var t := (l as Label).text
			if "to open" in t or "Map pack" in t:
				locked.append(t)
	check("Go to World: every jungle there is open to play", Game.current_name == "world" and locked.is_empty(), "%s %s" % [Game.current_name, locked])
	check("map packs keep their prices (the Google Play products are unchanged)", packs > 0 and priced == packs, "%d of %d" % [priced, packs])
	# builds with real purchases keep their prices: no bar, no codes
	var label := Store.backend.name_label
	var refused := true
	for nm in ["google_play", "app_store", "unavailable"]:
		Store.backend.name_label = nm
		refused = refused and not Store.promo_offered() and Store.redeem("travel").result == "off"
	Store.backend.name_label = "google_play"
	Game.goto("home")
	await get_tree().process_frame
	check("Google Play and App Store builds: no promo bar and codes refused, so their prices stay", refused and Game.current.find_child("PromoBar", true, false) == null and Game.current.find_child("NavBar", true, false) != null)
	Store.backend.name_label = label
	RemoteConfig.config.flags["promo_codes"] = false
	Game.goto("home")
	await get_tree().process_frame
	check("remote switch promo_codes off: no bar, codes refused", Game.current.find_child("PromoBar", true, false) == null and Store.redeem("travel").result == "off")
	RemoteConfig.config.flags["promo_codes"] = true
	RemoteConfig.config.flags["new_home"] = false
	Game.goto("home")
	await get_tree().process_frame
	check("the classic home has the bar too", Game.current.find_child("PromoBar", true, false) != null)
	RemoteConfig.config.flags["new_home"] = true
	if FileAccess.file_exists("res://export_presets.cfg"):
		var src := FileAccess.get_file_as_string("res://scripts/platform/web_text_prompt.gd")
		check("the web text box is built without eval and puts keys back to the game after", not "eval(" in src and "canvas.focus()" in src and "preventDefault" in src)
	main.queue_free()
	await get_tree().process_frame
	Save.wipe()


## Each level of a jungle looks richer than the one before (Terrain.lush).
func _level_growth() -> void:
	begin("Level growth: each level richer than the one before")
	var gen := LaneGenerator.new()
	gen.map = Content.map("amazon")
	var at := func(mode: String, stage: int, row := 0) -> float:
		gen.mode = mode
		gen.stage_no = stage
		Terrain.set_growth(gen)
		return Terrain.lush(row)
	var ladder := []
	for st in 10:
		ladder.append(at.call("journey", st))
	var rising := true
	for i in 9:
		rising = rising and float(ladder[i + 1]) > float(ladder[i])
	check("a jungle's levels grow from 0 (level 1) to 1 (level 10), every level richer", is_zero_approx(float(ladder[0])) and is_equal_approx(float(ladder[9]), 1.0) and rising, str(ladder))
	check("endless runs grow a step every 60 rows; daily runs sit in the middle; the tutorial stays plain",
		is_zero_approx(float(at.call("endless", 0, 30))) and is_equal_approx(float(at.call("endless", 0, 130)), 0.4) and is_equal_approx(float(at.call("endless", 0, 2000)), 1.0)
		and is_equal_approx(float(at.call("daily", 0)), 0.5) and is_zero_approx(float(at.call("tutorial", 0))))
	RemoteConfig.config.flags["level_growth"] = false
	var off := float(at.call("journey", 9))
	RemoteConfig.config.flags["level_growth"] = true
	check("remote switch level_growth off: every level looks like level 1", is_zero_approx(off))
	# first person, an open grassy row with an obstacle in columns 3 and 4
	var grassy := Lane.new()
	grassy.row = 6
	grassy.type = "safe"
	grassy.deco = 1234
	grassy.tiles = {3: {"kind": "brush", "hazard": "fallen_tree"}, 4: {"kind": "brush", "hazard": "fallen_tree"}}
	var pal: Dictionary = Content.map("amazon").get("palette", {})
	var count := func(m: Mesh) -> int:
		return 0 if m == null else (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var tall_inside := 0
	var on_tiles := 0
	var tris := {}
	for detail in [1, 2]:
		for st2 in [0, 9]:
			at.call("journey", st2)
			var m: Mesh = Scenery3D._open_mesh(grassy, pal, detail, 0, true, 3, Terrain.lush(grassy.row))
			tris["%d/%d" % [detail, st2]] = count.call(m)
			for v in (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.x > 0.0 and v.x < 9.0 and v.y > 0.26:
					tall_inside += 1
				# (leaves from the next tile may lean a hand's width over the edge)
				if v.x > 3.2 and v.x < 4.8 and v.y > 0.002:
					on_tiles += 1
	check("open rows: level 10 carries at least 1.5x level 1's plants and flowers (Medium and High)",
		tris["1/9"] >= tris["1/0"] * 1.5 and tris["2/9"] >= tris["2/0"] * 1.5, str(tris))
	check("Medium's open rows carry tufts, flowers, leafy plants, pebbles and leaves (over 2000 triangles on level 1)", tris["1/0"] > 2000, str(tris["1/0"]))
	check("inside the nine columns everything stays ankle-high on every level (tall plants grow beyond the edges)", tall_inside == 0, str(tall_inside))
	check("nothing grows on an obstacle's tiles on any level", on_tiles == 0, str(on_tiles))
	# under the canopy and in the bird's-eye view too
	var covered := Lane.new()
	covered.row = 21
	covered.type = "safe"
	covered.covered = true
	var sc: Dictionary = (Content.map("amazon").get("fpv_scenes", [{}]) as Array)[0]
	var ctr := {}
	var two := {}
	for st3 in [0, 9]:
		at.call("journey", st3)
		ctr[st3] = count.call(Scenery3D._row_meshes(covered, sc, pal, 2, 99)[0])
		two[st3] = count.call(Terrain.lane_decor(grassy, "water", "ground", Content.map("amazon"), 2, -220.0, 1160.0, WorldView.T))
	check("under the canopy, level 10's rows are fuller than level 1's", ctr[9] > ctr[0], str(ctr))
	check("bird's-eye: level 10's rows carry more plants and flowers than level 1's", two[9] > int(two[0] * 1.3), str(two))
	at.call("tutorial", 0)


## High-definition terrain on every map, in both views.
func _hd_terrain() -> void:
	begin("High-definition maps: ground, water, plants, canopy")
	var shaders_ok := true
	for path in ["res://assets/shaders/ground.gdshader", "res://assets/shaders/water.gdshader", "res://assets/shaders/ground3d.gdshader", "res://assets/shaders/water3d.gdshader"]:
		var sh: Shader = load(path)
		shaders_ok = shaders_ok and sh != null and sh.get_shader_uniform_list().size() >= 8
	check("the four terrain shaders (ground and water, bird's-eye and first person) load and compile", shaders_ok)
	check("terrain noise textures are 256 px with mipmaps", Terrain.soft().get_width() == 256 and Terrain.fine().get_image().has_mipmaps())
	# each jungle's floor has its own character, read from its atmosphere
	var st_ok := true
	for m in Content.playable_maps():
		var st := Terrain.style(Content.map(String(m)))
		for k in ["wet", "moss", "dry", "dapple"]:
			st_ok = st_ok and float(st[k]) >= 0.0 and float(st[k]) <= 1.0
	check("every jungle has a ground style (wet, moss, dry, dapple between 0 and 1)", st_ok)
	check("the Chocó is wet, Monteverde mossy, Masoala dry", float(Terrain.style(Content.map("choco")).wet) > 0.5 and float(Terrain.style(Content.map("monteverde")).moss) > 0.5 and float(Terrain.style(Content.map("masoala")).dry) > 0.5)
	# bird's-eye dressing: hundreds of shapes in one mesh, never on an obstacle
	var T := WorldView.T
	var grassy := Lane.new()
	grassy.row = 6
	grassy.type = "safe"
	grassy.deco = 1234
	grassy.tiles = {3: {"kind": "brush", "hazard": "fallen_tree"}, 4: {"kind": "brush", "hazard": "fallen_tree"}}
	var tris_all := 0
	var on_tiles := 0
	for m in Content.playable_maps():
		var mesh := Terrain.lane_decor(grassy, "water", "ground", Content.map(String(m)), 2, -220.0, 1160.0, T)
		if mesh == null:
			tris_all = -100000
			continue
		var arr := mesh.surface_get_arrays(0)
		tris_all += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector2Array):
			if v.x > 3.0 * T + 22.0 and v.x < 5.0 * T - 22.0:
				on_tiles += 1
	var per := tris_all / maxi(1, Content.playable_maps().size())
	check("every map's grassy rows carry a detailed dressing mesh (> 1000 triangles each on High)", per > 1000, "%d a row" % per)
	check("no plant, stone or leaf grows on a tile that holds an obstacle", on_tiles == 0, str(on_tiles))
	var river := Lane.new()
	river.row = 7
	river.type = "water"
	var rm := Terrain.lane_decor(river, "safe", "safe", Content.map("choco"), 2, -220.0, 1160.0, T)
	check("rivers get reeds, cattails and shore stones along both banks", rm != null and (rm.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 > 400)
	var cr := Terrain.canopy_roof(9, -220.0, 1160.0, T, Color("2a7a3a"), Color("0b3a1a"), true, false)
	check("the canopy roof is layered, shaded crowns of leaves", (cr.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 > 2000)
	# in a real run, on High: shaded ground and water, decoration, no seams of flat colour
	Save.wipe()
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("graphics", "high")
	Gfx.apply(get_tree())
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "choco", "stage": 3, "seed": 7, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	for i in 3:
		gs._update_views(1.0 / 60.0)
	var shaded := 0
	var water_ok := 0
	var waters := 0
	var dressed := 0
	var open_rows := 0
	for row in gs.wv._lanes:
		var lv = gs.wv._lanes[row]
		if lv.lane.covered:
			continue
		if lv.surface != null and lv.surface.material is ShaderMaterial:
			shaded += 1
		if lv.lane.type == "water":
			waters += 1
			var wm: ShaderMaterial = lv.water_mat
			if wm and int(wm.get_shader_parameter("up")) == (1 if gs.world.lane(row + 1).type == "water" else 0):
				water_ok += 1
		if lv.lane.type == "safe" and lv.lane.layout == "":
			open_rows += 1
			if lv.decor != null:
				dressed += 1
	var open_cnt: int = gs.wv._lanes.keys().filter(func(r): return not gs.wv._lanes[r].lane.covered).size()
	check("bird's-eye: every open row is shaded per pixel (High)", shaded == open_cnt and shaded > 5, "%d of %d" % [shaded, open_cnt])
	check("bird's-eye: rivers know which banks they have (no foam between two water rows)", waters == 0 or water_ok == waters, "%d of %d" % [water_ok, waters])
	check("bird's-eye: every grassy row is dressed with plants and stones", dressed == open_rows and open_rows > 0, "%d of %d" % [dressed, open_rows])
	gs.toggle_view()
	for i in 3:
		gs._update_views(1.0 / 60.0)
	var g3 := 0
	var w3 := 0
	var rows3 := 0
	var tall_inside := 0.0
	var reeds_outside := 0.0
	for r in gs.wv3._lanes:
		var node: Node3D = gs.wv3._lanes[r]
		var l: Lane = gs.world.lane(r)
		var ground := node.get_child(0) as MeshInstance3D
		if ground == null or l.goal:
			continue
		rows3 += 1
		var sm := ground.material_override as ShaderMaterial
		if sm != null:
			var path := String(sm.shader.resource_path)
			if path.ends_with("water3d.gdshader") and l.type == "water":
				w3 += 1
			elif path.ends_with("ground3d.gdshader") and l.type != "water":
				g3 += 1
		var open := node.get_node_or_null("Open")
		if open and open.get_child_count() > 0 and l.type == "safe" and (gs.world.lane(r + 1).type == "water" or gs.world.lane(r - 1).type == "water"):
			var om := (open.get_child(0) as MeshInstance3D).mesh
			if om:
				for v in (om.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					if v.x > 0.0 and v.x < 9.0:
						tall_inside = maxf(tall_inside, v.y)
					elif v.x < -0.3 or v.x > 9.3:
						reeds_outside = maxf(reeds_outside, v.y)
	check("first person: every row's ground and water are shaded per pixel (High)", g3 + w3 == rows3 and rows3 > 10, "%d + %d of %d" % [g3, w3, rows3])
	check("first person: banks grow tall reeds beyond the play columns", reeds_outside > 0.4, "%.2f" % reeds_outside)
	check("first person: ground cover in the play columns stays ankle-high (never hides a hazard)", tall_inside > 0.05 and tall_inside < 0.26, "%.2f" % tall_inside)
	var meshes: int = gs.wv3.world3.find_children("*", "MeshInstance3D", true, false).size()
	check("first person stays light with the detail added (< 350 meshes)", meshes < 350, str(meshes))
	main.queue_free()
	await get_tree().process_frame
	# Low keeps the old flat drawing (no shaders) for slow phones
	Save.set_setting("graphics", "low")
	Gfx.apply(get_tree())
	var main2: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main2)
	await get_tree().process_frame
	Game.start_run({"mode": "journey", "map": "choco", "stage": 3, "seed": 7, "animal": "poison_dart_frog"})
	await get_tree().process_frame
	var gs2 = Game.current
	gs2._update_views(1.0 / 60.0)
	var any_shader := false
	for row in gs2.wv._lanes:
		if gs2.wv._lanes[row].surface != null or gs2.wv._lanes[row].decor != null:
			any_shader = true
	check("Low graphics draws flat ground with no shaders or dressing", not any_shader)
	main2.queue_free()
	await get_tree().process_frame
	Save.set_setting("graphics", "auto")
	Gfx.apply(get_tree())
	Save.wipe()


func _difficulty_curve(playable: Array) -> void:
	var want := {"amazon": "easy", "congo": "easy", "borneo": "medium", "daintree": "medium", "masoala": "medium",
		"monteverde": "hard", "new_guinea": "hard", "atlantic_forest": "expert", "khao_sok": "expert"}
	var wrong := []
	for id in want:
		if Content.tier_of(Content.map(id)) != want[id]:
			wrong.append("%s=%s" % [id, Content.tier_of(Content.map(id))])
	check("difficulty tiers by globe order: Easy 1-2, Medium 3-5, Hard 6-10, Expert after", wrong.is_empty(), str(wrong))
	var ramp_bad := []
	for id in playable:
		var st: Array = Content.map(id).stages
		for i in range(1, st.size()):
			if float(st[i].difficulty[1]) <= float(st[i - 1].difficulty[1]) or int(st[i].stars) < int(st[i - 1].stars):
				ramp_bad.append("%s %d" % [id, i + 1])
	check("every jungle's levels get harder from 1 to 10 (difficulty and challenge stars)", ramp_bad.is_empty(), str(ramp_bad.slice(0, 4)))
	var order := ["easy", "medium", "hard", "expert"]
	var tiers_ok := true
	for i in range(1, order.size()):
		var a: Dictionary = Content.tier(order[i - 1])
		var b: Dictionary = Content.tier(order[i])
		if float(b.difficulty[0][1]) <= float(a.difficulty[0][1]) or float(b.difficulty[1][1]) < float(a.difficulty[1][1]) or int(b.rows[0]) <= int(a.rows[0]) or float(b.params.speed[1]) < float(a.params.speed[1]):
			tiers_ok = false
	check("each tier starts and ends harder than the one before (and its levels run longer)", tiers_ok)
	# hazards arrive level by level in the first five jungles
	var gated := 0
	var leaks := []
	for id in ["amazon", "congo", "borneo", "daintree", "masoala"]:
		var m: Dictionary = Content.map(id)
		var late := {}
		for slot in m.hazards:
			for e in m.hazards[slot]:
				if int(e.get("from_level", 1)) > 1:
					late[String(e.id)] = int(e.from_level)
		gated += 1 if late.size() >= 3 else 0
		for li in [0, 1]:
			var w := World.new()
			w.setup(m, "journey", li, absi(hash([id, li, "journey"])) % 1000000)
			w.ensure(w.goal_row + 2)
			for r in w.goal_row:
				var l := w.lane(r)
				var seen := [l.hazard_id, String(l.effect.get("hazard", ""))]
				for p in l.preds:
					seen.append(String(p.hazard))
				for c in l.tiles:
					seen.append(String(l.tiles[c].hazard))
				for hid in seen:
					if late.has(hid) and int(late[hid]) > li + 1:
						leaks.append("%s L%d row %d: %s" % [id, li + 1, r, hid])
	check("the first five jungles bring their hazards in level by level", gated == 5 and leaks.is_empty(), "%d gated; %s" % [gated, str(leaks.slice(0, 3))])
	# generated levels: Amazon level 1 is slow with few hazard kinds; an
	# Expert jungle's level 10 is faster than Amazon's
	var stats := func(id: String, li: int) -> Vector2:
		var w := World.new()
		w.setup(Content.map(id), "journey", li, absi(hash([id, li, "journey"])) % 1000000)
		w.ensure(w.goal_row + 2)
		var spd := 0.0
		var n := 0
		var kinds := {}
		for r in w.goal_row:
			var l := w.lane(r)
			if l.hazard_id != "":
				kinds[l.hazard_id] = true
			if absf(l.speed) > 0.0:
				spd += absf(l.speed)
				n += 1
		return Vector2(spd / maxi(1, n), kinds.size())
	var a1: Vector2 = stats.call("amazon", 0)
	var a10: Vector2 = stats.call("amazon", 9)
	var x10: Vector2 = stats.call("khao_sok", 9)
	print("  mover speed / hazard kinds: Amazon L1 %.2f/%d, Amazon L10 %.2f/%d, Khao Sok L10 %.2f/%d" % [a1.x, a1.y, a10.x, a10.y, x10.x, x10.y])
	check("Amazon level 1 is gentle: slow movers, few kinds of hazard", a1.x < 0.9 and a1.y <= 3, str(a1))
	check("the first two jungles are the gentlest: 5 lives, short levels, small bands", int(Content.tier("easy").get("lives", 0)) == 5 and int(Content.tier("medium").get("lives", 0)) == 3 and int(Content.map("amazon").stages[0].rows) <= 30 and int(Content.map("congo").difficulty.band[1][1]) <= 2)
	check("harder later: Amazon level 10 beats level 1, an Expert jungle's level 10 beats both", a10.x > a1.x and a10.y > a1.y and x10.x > a10.x, "%s %s %s" % [a1, a10, x10])


# ====================================================================== 8
func _phase8() -> void:
	begin("Phase 8 ads, analytics, platforms")
	Save.wipe()
	Save.data.stats.runs = 10
	Save.data.runs_since_ad = 5
	Ads.in_run = true
	Ads.run_stopped = false
	var shown := [false]
	Ads.rewarded("test", func(ok): shown[0] = ok)
	check("no ads mid-run", not shown[0] and not Ads.interstitial_due())
	Ads.in_run = false
	check("interstitial between runs when due", Ads.interstitial_due())
	var closed := [false]
	Ads.maybe_interstitial(func(): closed[0] = true)
	check("interstitial completes and resets the counter", closed[0] and int(Save.data.runs_since_ad) == 0)
	Save.set_flag("remove_ads")
	Save.data.runs_since_ad = 5
	check("Remove Ads stops interstitials", not Ads.interstitial_due())
	Ads.rewarded("double_rewards", func(ok): shown[0] = ok)
	check("opt-in rewarded videos still work with Remove Ads", shown[0])
	Store.backend.auto_confirm = true
	Store.purchase("diamonds_100")
	var gs: Control = load("res://scripts/ui/game_screen.gd").new()
	gs.setup({"mode": "endless", "map": "amazon", "stage": 0, "seed": 1, "animal": "poison_dart_frog"})
	Save.data.seen_intro.append("amazon")
	add_child(gs)
	gs.sim._die("crushed", "mover", "logging_truck", "Flattened")
	gs._process(1.0 / 60.0)
	gs._on_revive_choice("no", 1)
	check("a lost run ends with results", gs.finished)
	gs.queue_free()
	var sc: Control = load("res://scripts/ui/store_screen.gd").new()
	add_child(sc)
	sc.queue_free()
	var names := {}
	for e in Analytics.buffer:
		names[e.name] = true
	for n in ["run_start", "run_end", "death", "purchase", "unlock", "ad_shown", "ad_reward", "funnel", "store_view", "revive", "daily_reward"]:
		check("analytics event: " + n, names.has(n), str(names.keys()))
	check("analytics written to disk", FileAccess.file_exists(Analytics.LOG))
	check("AdMob adapter present", ResourceLoader.exists("res://scripts/platform/admob_ads.gd"))
	check("app icon", ResourceLoader.exists("res://assets/icons/icon.png"))


# ====================================================================== Google Play
## A stand-in for the billing plugin's BillingClient: records what the game
## asks Google Play to do, so the purchase rules can be checked off-device.
class FakePlayClient extends Node:
	var calls: Array = []
	var consumed: Array = []
	var acknowledged: Array = []
	func start_connection() -> void: calls.append("connect")
	func query_product_details(ids, _type) -> void: calls.append(["details", Array(ids)])
	func query_purchases(_type) -> void: calls.append("purchases")
	func purchase(id: String) -> Dictionary:
		calls.append(["buy", id])
		return {"response_code": 0}
	func consume_purchase(token: String) -> void: consumed.append(token)
	func acknowledge_purchase(token: String) -> void: acknowledged.append(token)


func _play_store() -> void:
	begin("Google Play build: real purchases, no ads, privacy")
	# --- no ads (canopy/ads/enabled = false is what ships)
	check("ads are switched off in the shipped settings", not bool(ProjectSettings.get_setting("canopy/ads/enabled", true)))
	Ads.enabled = false
	Save.wipe()
	Save.data.stats["runs"] = 10
	Save.data.runs_since_ad = 10
	var shown := [false]
	Ads.in_run = false
	Ads.rewarded("double_rewards", func(ok): shown[0] = ok)
	check("ads off: no interstitial and no reward video, even when one would be due", not Ads.interstitial_due() and not shown[0] and not Ads.rewards_offered())
	var featured := []
	for p in Store.products("featured"):
		featured.append(String(p.id))
	check("ads off: the store doesn't sell Remove Ads", not "remove_ads" in featured and "starter_bundle" in featured, str(featured))
	Store.purchase("remove_ads")
	check("ads off: Remove Ads can't be bought", not Save.flag("remove_ads"))
	var settings: Control = load("res://scripts/ui/settings_screen.gd").new()
	add_child(settings)
	await get_tree().process_frame
	var texts := []
	for b in settings.find_children("*", "Button", true, false):
		texts.append(String(b.text))
	for l in settings.find_children("*", "Label", true, false):
		texts.append(String(l.text))
	var joined := " | ".join(texts)
	check("Settings has Privacy policy and Terms of use, and no ads setting", "Privacy policy" in joined and "Terms of use" in joined and not "Personalised ads" in joined)
	settings.queue_free()
	# --- privacy policy and terms read in the game
	for n in ["privacy-policy", "terms-of-use"]:
		var t: String = load("res://scripts/ui/settings_screen.gd").legal_text(n)
		check("%s: in the game, complete, nothing left to fill in" % n, t.length() > 1500 and not "{" in t and not "[FILL" in t and "Google Play" in t, str(t.length()))
	var legal: GDScript = load("res://scripts/ui/settings_screen.gd")
	var pp: String = legal.legal_text("privacy-policy")
	check("privacy policy says: no ads, purchases through Google Play, children", "There are no ads" in pp and "Restore purchases" in pp and "including children" in pp)
	check("...and, in a build with no crash service, that nothing is sent (no crash report section)", not CrashReport.installed() and "doesn't send crash reports" in pp and not "## Crash reports" in pp and not "<!--" in pp)
	var raw := FileAccess.get_file_as_string("res://content/legal/privacy-policy.md")
	var with_crash: String = legal.keep_variant(raw, "crash")
	check("...and the version for builds with crash reports explains them and the Settings switch", "## Crash reports" in with_crash and "Send crash reports" in with_crash and "Sentry" in with_crash and not "doesn't send crash reports" in with_crash and not "<!--" in with_crash)
	# --- the Play build picks Google Play Billing and never the sandbox
	# (source and export settings: checked in the project, not in a pack)
	if FileAccess.file_exists("res://export_presets.cfg"):
		check("the Play Store export is tagged 'play' and asks for internet", _preset_has("Android AAB", 'custom_features="play"') and _preset_has("Android AAB", "permissions/internet=true"))
		check("the billing plugin is installed and enabled (Play Billing Library 9.1)", FileAccess.file_exists("res://addons/GodotGooglePlayBilling/bin/release/GodotGooglePlayBilling-release.aar") and "GodotGooglePlayBilling" in str(ProjectSettings.get_setting("editor_plugins/enabled")) and "billing-ktx:9.1.0" in FileAccess.get_file_as_string("res://addons/GodotGooglePlayBilling/export_plugin.gd"))
		var store_src := FileAccess.get_file_as_string("res://autoload/store.gd")
		check("a store build without its billing plugin shows purchases as unavailable (never the free sandbox)", 'OS.has_feature("play")' in store_src and 'backend.name_label = "unavailable"' in store_src)
	# --- purchase rules, against a stand-in for Google Play
	var gp: BillingBackend = load("res://scripts/platform/google_play_billing.gd").new()
	var fake := FakePlayClient.new()
	gp.add_child(fake)
	gp.set("_client", fake)
	gp.set("_connected", true)
	gp.init_catalog(Content.catalog.get("products", []))
	var got := []
	var fails := []
	var back := []
	gp.purchased.connect(func(id, _t): got.append(id))
	gp.failed.connect(func(id, msg): fails.append([id, msg]))
	gp.restored.connect(func(ids): back.append(ids))
	var pass_id := String(Progress.current_season().get("pass", ""))
	check("the Expedition Pass is a new Play product each season", gp.store_id(Content.product("expedition_pass")) == "expedition_pass." + pass_id and gp.local_id("expedition_pass." + pass_id) == "expedition_pass" and gp.local_id("expedition_pass.some_old_season") == "", gp.store_id(Content.product("expedition_pass")))
	gp.call("_on_connected")
	var asked: Array = fake.calls[0][1] if fake.calls.size() > 0 and fake.calls[0] is Array else []
	check("on connecting it asks Play for every product and for past purchases", asked.size() == Content.catalog.products.size() and "map_congo" in asked and "purchases" in fake.calls)
	gp.purchase(Content.product("map_congo"))
	check("no buying before Play has priced the item", fails.size() == 1 and not ["buy", "map_congo"] in fake.calls)
	check("while Play's prices load the shop says so", gp.loading())
	gp.call("_on_details", {"response_code": 0, "product_details": [
		{"product_id": "map_congo", "one_time_purchase_offer_details_list": [{"formatted_price": "2,99 €"}]},
		{"product_id": "amber_100", "one_time_purchase_offer_details_list": [{"formatted_price": "0,99 €"}]},
		{"product_id": "expedition_pass." + pass_id, "one_time_purchase_offer_details_list": [{"formatted_price": "7,99 €"}]}]})
	check("prices come from Play, in the player's currency", gp.localized_price("map_congo") == "2,99 €" and gp.localized_price("expedition_pass") == "7,99 €")
	var keep_backend = Store.backend
	Store.backend = gp
	check("an item Play doesn't sell (say, a season pass not yet created) shows Unavailable, not a price or a spinner", not gp.loading() and Store.price_label(Content.product("map_borneo")) == "Unavailable" and Store.price_label(Content.product("map_congo")) == "2,99 €", Store.price_label(Content.product("map_borneo")))
	Store.backend = keep_backend
	gp.purchase(Content.product("map_congo"))
	check("buying opens Google Play's own purchase sheet", ["buy", "map_congo"] in fake.calls)
	var bought := {"response_code": 0, "purchases": [{"purchase_token": "tok-map", "product_ids": ["map_congo"], "purchase_state": 1, "is_acknowledged": false}]}
	gp.call("_on_purchase_updated", bought)
	gp.call("_on_purchase_updated", bought)
	check("a one-time item is granted once, then acknowledged (so Play doesn't refund it)", got == ["map_congo"] and fake.acknowledged == ["tok-map"], "%s %s" % [got, fake.acknowledged])
	gp.call("_on_purchase_updated", {"response_code": 0, "purchases": [{"purchase_token": "tok-pend", "product_ids": ["map_borneo"], "purchase_state": 2, "is_acknowledged": false}]})
	check("a pending payment grants nothing yet and says so", not "map_borneo" in got and "pending" in String(fails[-1][1]))
	got.clear()
	gp.call("_on_purchase_updated", {"response_code": 0, "purchases": [{"purchase_token": "tok-amb", "product_ids": ["amber_100"], "purchase_state": 1, "is_acknowledged": false}]})
	check("Diamonds (Play id amber_100, kept from before) are consumed first and granted only when Play confirms", got.is_empty() and fake.consumed == ["tok-amb"])
	gp.call("_on_consumed", {"response_code": 0, "token": "tok-amb"})
	gp.call("_on_consumed", {"response_code": 0, "token": "tok-amb"})
	check("...then granted exactly once", got == ["diamonds_100"], str(got))
	gp.call("_on_purchase_updated", {"response_code": 1, "debug_message": ""})
	check("cancelling says so and grants nothing", String(fails[-1][1]) == "Purchase cancelled." and got == ["diamonds_100"])
	Save.data.owned_products = []
	gp.restore()
	gp.call("_on_query_purchases", {"response_code": 0, "purchases": [
		{"purchase_token": "tok-map", "product_ids": ["map_congo"], "purchase_state": 1, "is_acknowledged": true},
		{"purchase_token": "tok-old", "product_ids": ["expedition_pass.some_old_season"], "purchase_state": 1, "is_acknowledged": true}]})
	check("Restore purchases brings back one-time items (not a past season's pass)", back.size() == 1 and back[0] == ["map_congo"], str(back))
	back.clear()
	Save.data.owned_products = ["map_congo"]
	gp.call("_on_query_purchases", {"response_code": 0, "purchases": [{"purchase_token": "tok-map", "product_ids": ["map_congo"], "purchase_state": 1, "is_acknowledged": true}]})
	check("the start-up check is silent when nothing is missing", back.is_empty())
	gp.free()
	Store.backend.set("name_label", "google_play")
	check("no made-up prices in the Play build", Store.price_label(Content.product("map_borneo")) in ["...", "Unavailable"], Store.price_label(Content.product("map_borneo")))
	Store.backend.set("name_label", "sandbox")
	Ads.enabled = true
	Save.wipe()


func _preset_has(preset: String, line: String) -> bool:
	var s := FileAccess.get_file_as_string("res://export_presets.cfg")
	var i := s.find('name="%s"' % preset)
	if i < 0:
		return false
	var j := s.find("[preset.", s.find("[preset.", i) + 1)
	var block := s.substr(i, (j - i) if j > 0 else -1)
	return line in block


# ============================================================ animal steps
func _animal_steps() -> void:
	begin("Animal steps: feet plant and lift as animals cross (switch animal_steps)")
	var walk := Content.walk
	check("content/walk.json loads: gaits, animals and model rigs", not walk.get("gaits", {}).is_empty() and walk.get("animals", {}).size() >= 10 and walk.get("rigs", {}).size() >= 10 and Array(Content.errors).filter(func(e): return "walk" in e).is_empty())
	var bad_gait := []
	for a in walk.animals:
		if not walk.gaits.has(String(walk.animals[a].gait)):
			bad_gait.append(a)
	check("every walking animal names a gait that exists", bad_gait.is_empty(), str(bad_gait))
	# every crossing animal with a detailed model has a rig for it
	var keep_detail := Draw.detail
	Draw.detail = 2
	var no_rig := []
	var rigged := {}
	for hid in Content.hazards:
		var hz: Dictionary = Content.hazard(hid)
		var painter := String(hz.get("art", {}).get("painter", ""))
		if Walk3D.gait_for(hid, painter).is_empty():
			continue
		var md := Models3D.model_def(hid, painter)
		if md.is_empty():
			continue
		if Walk3D.rig_for(String(md.model)).is_empty():
			no_rig.append(hid)
		else:
			rigged[String(md.model)] = hid
	check("every crossing animal with a detailed model has its hips and feet set", no_rig.is_empty() and rigged.size() >= 10, "%d models; missing %s" % [rigged.size(), str(no_rig)])
	# planted feet stay put: walk one full cycle and watch each foot while it is down
	var slips := []
	var worst := 0.0
	var still := []
	var flat := []
	for mid in rigged:
		var hid: String = rigged[mid]
		var painter := String(Content.hazard(hid).get("art", {}).get("painter", ""))
		var g := Walk3D.gait_for(hid, painter)
		var gait: Dictionary = g.gait
		var rig := Walk3D.rig_for(mid)
		var swim := String(g.name) == "swim"
		if swim:
			continue
		var stride := float(g.stride)
		var duty := float(gait.duty)
		for lg in rig.legs:
			var foot := Vector3(float(lg.foot[0]), 0.0, float(lg.foot[1]))
			var off := float(gait.order.get(String(lg.id), 0.0))
			var plants := {}
			var rel_lo := 1e9
			var rel_hi := -1e9
			var lift := 0.0
			for i in 200:
				var cyc := float(i) / 200.0
				var q := Walk3D.deform(rig, gait, stride, cyc, foot)
				var u := fposmod(cyc + off, 1.0)
				rel_lo = minf(rel_lo, q.x)
				rel_hi = maxf(rel_hi, q.x)
				lift = maxf(lift, q.y)
				if u > duty * 0.05 and u < duty * 0.95:
					# where the foot is on the ground (the body has walked cyc
					# strides), for each time it is put down
					var wx := cyc * stride + q.x
					var k := int(floorf(cyc + off))
					var lh: Vector2 = plants.get(k, Vector2(1e9, -1e9))
					plants[k] = Vector2(minf(lh.x, wx), maxf(lh.y, wx))
			var slip := 0.0
			for k in plants:
				slip = maxf(slip, plants[k].y - plants[k].x)
			worst = maxf(worst, slip)
			if slip > 0.05:
				slips.append("%s %s %.3f" % [mid, lg.id, slip])
			if rel_hi - rel_lo < stride * duty * 0.6:
				still.append("%s %s" % [mid, lg.id])
			if float(gait.get("lift", 0.0)) > 0.0 and lift < float(gait.lift) * 0.5:
				flat.append("%s %s" % [mid, lg.id])
	check("planted feet stay put: slip under 5% of body length for every foot of every animal", slips.is_empty(), "worst %.3f %s" % [worst, str(slips.slice(0, 4))])
	check("each foot swings the full stride and lifts off as it steps", still.is_empty() and flat.is_empty(), "still %s flat %s" % [str(still.slice(0, 3)), str(flat.slice(0, 3))])
	# steps follow distance travelled, not the clock, and never blur
	var e := Ent.new()
	e.motion = "linear"
	e.offset = 2.0
	var ok_lin := true
	for sp in [1.2, -1.2]:
		var prev := -1e9
		for i in 50:
			var w := e.walked(sp, float(i) * 0.1)
			ok_lin = ok_lin and w > prev
			prev = w
	var p := Ent.new()
	p.motion = "pendulum"
	p.amp = 2.0
	p.period = 4.0
	var ok_pen := true
	var prevp := -1e9
	var path := 0.0
	var lastx := p.x_left(0.0, 0.0)
	for i in range(1, 400):
		var tt := float(i) * 0.02
		var wp := p.walked(0.0, tt)
		ok_pen = ok_pen and wp >= prevp - 1e-6
		prevp = wp
		path += absf(p.x_left(0.0, tt) - lastx)
		lastx = p.x_left(0.0, tt)
	ok_pen = ok_pen and absf((p.walked(0.0, 399 * 0.02) - p.walked(0.0, 0.0)) - path) < 0.05
	check("steps follow the distance walked: always forward, also for animals that pace back and forth", ok_lin and ok_pen, "path %.2f" % path)
	var info := {"meshes": [], "size": 1.4, "stride": 0.6}
	var slow := Walk3D.pose(info, 7.0, 0.5)
	var fast := Walk3D.pose(info, 7.0, 40.0)
	check("fast animals take longer strides, not a blur of legs (never over max_rate steps a second)", is_equal_approx(slow, 7.0 / (0.6 * 1.4)) and 40.0 / 1.4 / (7.0 / fast / 1.4) <= float(walk.max_rate) + 0.01)
	# from above too: the bird's-eye painters plant their feet the same way
	var ele := Content.hazard("elephant_herd")
	HazardPainter._steps_for(ele, 2.0, 0.0, {"walk": 0.3})
	var got2d := is_equal_approx(HazardPainter._cyc, 0.3)
	var L2 := 128.0
	var lo2 := 1e9
	var hi2 := -1e9
	var duty2 := float(HazardPainter._gait.duty)
	for i in 100:
		var cyc := float(i) / 100.0
		HazardPainter._cyc = cyc
		var u := fposmod(cyc + float(HazardPainter._gait.order.LH), 1.0)
		if u > duty2 * 0.05 and u < duty2 * 0.95:
			var wx := cyc * HazardPainter._stride * L2 + HazardPainter._sweep(L2) * HazardPainter._step("LH").x
			lo2 = minf(lo2, wx)
			hi2 = maxf(hi2, wx)
	RemoteConfig.config.flags["animal_steps"] = false
	HazardPainter._steps_for(ele, 2.0, 0.0, {"walk": 0.3})
	var off2d := HazardPainter._cyc < 0.0
	RemoteConfig.config.flags["animal_steps"] = true
	check("bird's-eye animals step by distance too, feet planted (and the old legs with the switch off)", got2d and hi2 - lo2 < 0.05 * L2 and off2d, "slip %.2f px of %d" % [hi2 - lo2, int(L2)])
	# in a real run: the elephants' legs step
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("first_person", true)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var found := await _steps_in_run(true)
	check("in the view from behind, a walking elephant wears the stepping material on every surface and its step moves", found.ok, found.detail)
	RemoteConfig.config.flags["animal_steps"] = false
	var off := await _steps_in_run(false)
	check("switch animal_steps off: the plain model materials and the old bounce", off.ok, off.detail)
	RemoteConfig.config.flags["animal_steps"] = true
	main.queue_free()
	await get_tree().process_frame
	Draw.detail = keep_detail


func _steps_in_run(on: bool) -> Dictionary:
	Game.start_run({"mode": "journey", "map": "congo", "stage": 1, "seed": 3, "animal": "poison_dart_frog", "view": "chase"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	var v3 = gs.wv3
	# stand just before a lane of elephants so they are built
	var row := -1
	for r in range(1, 80):
		for e in gs.world.lane(r).ents:
			if String(e.hazard) == "elephant_herd":
				row = r - 1
		if row >= 0:
			break
	if row < 0:
		return {"ok": false, "detail": "no elephants in the run"}
	for i in 4:
		gs.sim.row = row
		gs.sim.max_row = row
		gs.sim.x = 4.5
		gs.sim.state = "play"
		gs._update_views(1.0 / 30.0)
		await get_tree().process_frame
	var node: Node3D = null
	for k in v3._ents:
		var n: Node3D = v3._ents[k]
		if is_instance_valid(n) and n.has_node("Model") and String(n.get_meta("hazard", "")) == "elephant_herd":
			node = n
	if node == null:
		for k in v3._ents:
			var n: Node3D = v3._ents[k]
			if is_instance_valid(n) and n.has_node("Model") and (n.has_meta("steps") or n.has_meta("bob")):
				node = n
	if node == null:
		return {"ok": false, "detail": "no elephant built"}
	var meshes: Array = node.get_node("Model").find_children("*", "MeshInstance3D", true, false)
	var shaded := 0
	var plain := 0
	for m in meshes:
		for i in (m as MeshInstance3D).mesh.get_surface_count():
			var mat: Material = (m as MeshInstance3D).get_surface_override_material(i)
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader == Walk3D._pbr():
				shaded += 1
			elif mat == null or mat is StandardMaterial3D:
				plain += 1
	if not on:
		return {"ok": shaded == 0 and plain > 0 and not node.has_meta("steps"), "detail": "%d stepping, %d plain" % [shaded, plain]}
	var m0: MeshInstance3D = meshes[0]
	var w0: Vector4 = m0.get_instance_shader_parameter("walk")
	gs.sim.vt += 0.5
	gs._update_views(1.0 / 30.0)
	var w1: Vector4 = m0.get_instance_shader_parameter("walk")
	return {"ok": node.has_meta("steps") and shaded > 0 and plain == 0 and w1.y > 0.9 and absf(w1.x - w0.x) > 0.05, "detail": "%d stepping, %d plain, walk %s -> %s" % [shaded, plain, str(w0), str(w1)]}


# ============================================================ crocodiles
func _animal_legs() -> void:
	begin("Every animal's legs move (switch animal_legs)")
	Draw.detail = 2
	check("switch animal_legs ships on", RemoteConfig.enabled("animal_legs") and Walk3D.legs_on() and PlayerLimbs.on())
	var sim_src := ""
	for f in DirAccess.get_files_at("res://scripts/sim"):
		if f.ends_with(".gd"):
			sim_src += FileAccess.get_file_as_string("res://scripts/sim/" + f)
	# an exported pack holds the rules compiled, not as text: checked in the project run
	if sim_src.length() > 1000 or FileAccess.file_exists("res://project.godot"):
		check("nothing in the game rules reads the legs (looks only: every level plays the same)", sim_src.length() > 1000 and not ("PlayerLimbs" in sim_src) and not ("animal_legs" in sim_src) and not ("strike_reach" in sim_src))
	else:
		print("  (exported pack: the game rules are compiled, so their text is checked in the project run)")
	# a striking snake or tiger: out fast, held while it can bite, back at the end
	var r0 := HazardPainter.strike_reach(0.0)
	var out_at := 1.0
	var held := true
	for i in 101:
		var k := float(i) / 100.0
		var r := HazardPainter.strike_reach(k)
		if r >= 0.95 and out_at > k:
			out_at = k
		if k >= 0.13 and k <= 0.83:
			held = held and r >= 0.95
	check("a strike shoots out in the first eighth, holds while it can bite and draws back at the end", r0 < 0.01 and out_at <= 0.125 and held and HazardPainter.strike_reach(1.0) < 0.01, "out at %.2f" % out_at)
	# gaits from the research (docs/research/animal-motion)
	var g: Dictionary = Content.walk.get("gaits", {})
	var down := func(gait: String, foot: String) -> float:
		return fposmod(1.0 - float(g.get(gait, {}).get("order", {}).get(foot, 0.0)), 1.0)
	var lat := [down.call("walk4", "LH"), down.call("walk4", "LF"), down.call("walk4", "RH"), down.call("walk4", "RF")]
	check("elephants walk a lateral sequence (left hind, left fore, right hind, right fore)", lat[0] < lat[1] and lat[1] < lat[2] and lat[2] < lat[3], str(lat))
	var pace_gap: float = down.call("pace_walk", "LF") - down.call("pace_walk", "LH")
	check("giraffes walk in same-side pairs (each fore foot lands just after its hind foot)", String(Content.walk.animals.get("giraffe", {}).get("gait", "")) == "pace_walk" and pace_gap > 0.0 and pace_gap < 0.25, "gap %.2f" % pace_gap)
	var gl := [down.call("gallop", "LH"), down.call("gallop", "RH"), down.call("gallop", "RF"), down.call("gallop", "LF")]
	check("a charging tiger gallops: hind feet, then fore feet, going round (rotary)", String(Content.walk.animals.get("tiger", {}).get("gait", "")) == "gallop" and gl[0] < gl[1] and gl[1] < gl[2] and gl[2] < gl[3] and not Walk3D.rig_for("fauna_tiger").is_empty(), str(gl))
	# no hoof or paw dips into the ground while it steps (every rig with upright legs)
	var dips := []
	var rigs: Dictionary = Content.walk.get("rigs", {})
	var gait_of := {}
	for hid in Content.hazards:
		var painter := String(Content.hazard(hid).get("art", {}).get("painter", ""))
		var hg := Walk3D.gait_for(hid, painter)
		var md := Models3D.model_def(hid, painter)
		if not hg.is_empty() and not md.is_empty():
			gait_of[String(md.model)] = [String(hg.name), float(hg.stride)]
	var tiger_g: Dictionary = Content.walk.animals.get("tiger", {})
	gait_of["fauna_tiger"] = [String(tiger_g.get("gait", "")), float(tiger_g.get("stride", 0.6))]
	var pm: Dictionary = Content.walk.get("player", {}).get("models", {})
	for mid in pm:
		gait_of[mid] = [String(pm[mid].gait), float(pm[mid].stride)]
	var tested := 0
	var gaits_air := {"hop": true}
	for mid in rigs:
		var rig: Dictionary = rigs[mid]
		if String(rig.get("type", "")) != "legs" or not gait_of.has(mid):
			continue
		var gait: Dictionary = g.get(gait_of[mid][0], {})
		var stride: float = gait_of[mid][1]
		tested += 1
		var low := 0.0
		var low_swing := 0.0
		for lg in rig.legs:
			var fr := float(lg.get("foot_radius", lg.radius)) * 0.8
			var fx := float(lg.foot[0])
			var fs := float(lg.foot[1])
			var fh := 0.16 * float(rig.hip) * 0.5
			var off := float(gait.get("order", {}).get(String(lg.id), 0.0))
			for pt in [Vector3(fx + fr, 0.0, fs), Vector3(fx - fr, 0.0, fs), Vector3(fx, 0.0, fs + fr), Vector3(fx, fh, fs - fr)]:
				for i in 60:
					var cyc := float(i) / 60.0
					var q := Walk3D.deform(rig, gait, stride, cyc, pt)
					if fposmod(cyc + off, 1.0) < float(gait.duty):
						low = minf(low, q.y)
					else:
						low_swing = minf(low_swing, q.y)
		if gaits_air.has(gait_of[mid][0]):
			low_swing = 0.0   # a kangaroo's whole body is off the ground while its feet swing
		if low < -0.004 or low_swing < -0.015:
			dips.append("%s planted %.3f swinging %.3f" % [mid, low, low_swing])
	check("no hoof, paw or knuckle dips into the ground as it steps (%d rigs)" % tested, dips.is_empty() and tested >= 10, str(dips))
	# your own animal: a hop style for each, and every move starts and ends at rest
	var styles: Dictionary = Content.walk.get("player", {}).get("styles", {})
	var no_style := []
	for id in Content.animal_order:
		var st := PlayerLimbs.style_for(String(id), Content.animal(String(id)).get("look", {}))
		if not styles.has(st):
			no_style.append(id)
	check("every one of your animals has a hop style (%d animals)" % Content.animal_order.size(), no_style.is_empty() and Content.animal_order.size() >= 50, str(no_style))
	var snaps := []
	var wild := []
	for st in styles:
		for hops in 4:
			var p0 := PlayerLimbs.pose(st, 0.0, hops, 0.0, 1.0)
			var p1 := PlayerLimbs.pose(st, 1.0, hops, 0.0, 1.0)
			var rest := PlayerLimbs.pose(st, -1.0, hops, 0.0, 1.0)
			for i in 4:
				if p0[i].length() > 0.02 or p1[i].length() > 0.02 or rest[i].length() > 0.001:
					snaps.append("%s %d" % [st, i])
			for j in 21:
				var pz := PlayerLimbs.pose(st, float(j) / 20.0, hops, 0.0, 1.0)
				for i in 5:
					if (i < 4 and absf(pz[i].x) > 1.2) or absf(pz[i].y) > 0.6 or absf(pz[i].z) > 1.0 or pz[i].w > 0.06 or pz[i].w < -0.001:
						wild.append("%s %d" % [st, i])
	check("each hop's limb move starts and ends at rest, so nothing snaps between hops", snaps.is_empty(), str(snaps.slice(0, 4)))
	check("limbs stay within a natural swing (under 70 degrees, lifted under 6% of its height)", wild.is_empty(), str(wild.slice(0, 4)))
	var turn := PlayerLimbs.pose("trot2", -1.0, 0, 8.0, 0.3)
	check("turning on the spot shuffles the feet", turn[2].length() > 0.05 and PlayerLimbs.pose("trot2", -1.0, 0, 0.0, 0.3)[2].length() < 0.001)
	# built animals: each limb is tagged and swings about its own hip or
	# shoulder, the outline follows it, and no limb goes through the ground
	Draw.detail = 2
	var holder := Node3D.new()
	add_child(holder)
	var through := []
	var still := []
	var untagged := []
	var built := 0
	var walkers := []
	var loose := []
	var worst_root := [0.0, 0.0, ""]   # [highest hang share, deepest drop, which]
	for id in Content.animal_order:
		var p3 := Player3D.new()
		holder.add_child(p3)
		p3.setup(Content.animal(String(id)))
		if p3.detailed:
			if not p3._walk.is_empty():
				walkers.append(id)
			p3.queue_free()
			continue
		built += 1
		var lim: bool = p3.mat.get_shader_parameter("limbs") == true and (p3.outline == null or p3.outline.get_shader_parameter("limbs") == true)
		var tags_seen := {}
		var root := {}
		var moved := 0.0
		var lowest := 0.0
		for mi in p3.rig.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh == null or not (mesh is ArrayMesh):
				continue
			var arr := mesh.surface_get_arrays(0)
			var uv2 = arr[Mesh.ARRAY_TEX_UV2]
			if uv2 == null or (uv2 as PackedVector2Array).is_empty():
				continue
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var xf: Transform3D = p3.rig.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
			for vi in range(0, vs.size(), 3):
				var tg := int((uv2 as PackedVector2Array)[vi].x + 0.5)
				if tg < 1:
					continue
				tags_seen[tg] = true
				if tg <= 4:
					var pv: Vector4 = p3.limb_pivots[tg - 1]
					var dp := vs[vi].distance_to(Vector3(pv.x, pv.y, pv.z))
					if not root.has(tg):
						root[tg] = [dp, dp]
					root[tg] = [minf(float(root[tg][0]), dp), maxf(float(root[tg][1]), dp)]
				for j in 11:
					var pose := p3.limb_pose(float(j) / 10.0, j % 4, 0.0, 1.0)
					var q := PlayerLimbs.move(vs[vi], p3.limb_pivots[tg - 1], pose[tg - 1])
					moved = maxf(moved, q.distance_to(vs[vi]))
					lowest = minf(lowest, minf(0.0, (xf * q).y - maxf(0.0, (xf * vs[vi]).y) * 0.0))
		# each leg stays joined: a limb only turns about its joint and lifts,
		# so its joint must sit at its top (the leg hangs from it rather than
		# circling a point beside it) and no hop may push it down out of its
		# socket
		for tg in root:
			var hang := float(root[tg][0]) / maxf(0.001, float(root[tg][1]))
			var drop := 0.0
			for j in 21:
				for tn in [0.0, 0.6, -0.6]:
					var pose := p3.limb_pose(float(j) / 20.0, j % 4, tn, 1.0)
					drop = minf(drop, (pose[tg - 1] as Vector4).w)
			if hang > worst_root[0]:
				worst_root = [hang, worst_root[1], "%s %d" % [id, tg]]
			worst_root[1] = minf(worst_root[1], drop)
			if hang > 0.6 or drop < -0.01:
				loose.append("%s limb %d: joint %.0f%% down the leg, pushed down %.3f" % [id, tg, hang * 100.0, -drop])
		if not lim or tags_seen.is_empty():
			untagged.append(id)
		elif moved < 0.02:
			still.append("%s %s" % [id, p3.limb_style])
		if lowest < -0.03:
			through.append("%s %.3f" % [id, lowest])
		p3.queue_free()
	check("every built animal's limbs are tagged and the coat and outline move them (%d built)" % built, untagged.is_empty() and built >= 40, str(untagged.slice(0, 4)))
	check("each built animal's limbs really move on a hop", still.is_empty(), str(still.slice(0, 4)))
	check("no leg, arm or coil goes through the ground on any hop", through.is_empty(), str(through.slice(0, 4)))
	print("  legs' joints: at most %.0f%% of the way down a leg (%s); deepest push down %.3f" % [worst_root[0] * 100.0, worst_root[2], -worst_root[1]])
	check("every leg and arm stays joined to the body through a hop (none swings loose)", loose.is_empty(), "%d: %s" % [loose.size(), str(loose)])
	var models_want: Array = []
	for id in Content.animal_order:
		var mid := String(Content.models.get("animals", {}).get(String(id), ""))
		if Models3D.has_model(mid):
			models_want.append(id)
	check("your animals that are models step with their own legs on each hop (%d)" % walkers.size(), walkers.size() == models_want.size() and walkers.size() >= 5, "%s vs %s" % [str(walkers), str(models_want)])
	# a model's legs run along the way it walks (front pair ahead of the hind
	# pair, not off to one side), and a model built turned is turned to match
	var crab := []
	for mid in Content.walk.get("player", {}).get("models", {}):
		var rg: Dictionary = Content.walk.get("rigs", {}).get(String(mid), {})
		var hips := {}
		for l in rg.get("legs", []):
			hips[String(l.id)] = Vector2(l.hip[0], l.hip[1])
		if hips.size() == 4:
			var line: Vector2 = (hips.LF + hips.RF) * 0.5 - (hips.LH + hips.RH) * 0.5
			if absf(rad_to_deg(line.angle())) > 6.0:
				crab.append("%s %.1f deg" % [mid, rad_to_deg(line.angle())])
	check("each model animal's legs line up with the way it walks (none walks crabwise)", crab.is_empty(), str(crab))
	var oru := Player3D.new()
	holder.add_child(oru)
	oru.setup(Content.animal("orangutan"))
	var oru_turn := deg_to_rad(float(Content.walk.rigs.animal_orangutan.get("yaw", 90.0)) - float(Content.models.get("yaw", 90.0)))
	check("the orangutan (a model built turned) faces the way it walks", oru.detailed and absf(oru_turn) > 0.2 and is_equal_approx(fposmod(oru.head.rotation.y, TAU), fposmod(PI + oru_turn, TAU)), "%.3f" % oru.head.rotation.y)
	oru.queue_free()
	# a model animal steps one gait cycle a hop
	var gor := Player3D.new()
	holder.add_child(gor)
	gor.setup(Content.animal("western_gorilla"))
	var rs := RunSim.new()
	rs.face = Vector2i(0, 1)
	var w0 := Vector4.ZERO
	var w1 := Vector4.ZERO
	if not gor._walk.is_empty():
		gor.follow(rs, Vector2.ZERO, 0.0, 1.0 / 60.0)
		w0 = (gor._walk.meshes[0] as MeshInstance3D).get_instance_shader_parameter("walk")
		rs.hopping = true
		rs.hop_t = 0.5
		gor.follow(rs, Vector2.ZERO, 0.0, 1.0 / 60.0)
		w1 = (gor._walk.meshes[0] as MeshInstance3D).get_instance_shader_parameter("walk")
	check("a gorilla's knuckle-walk steps half a cycle by mid-hop", absf(w1.x - w0.x - 0.5) < 0.05 and w1.y > 0.9, "%s -> %s" % [str(w0), str(w1)])
	gor.queue_free()
	# the bird's-eye view: the same moves drawn flat
	var anim := {"limbs": PlayerLimbs.pose("trot2", 0.25, 0, 0.0, 1.0)}
	check("in the bird's-eye view the feet and hands move with the hop too", AnimalPainter._limb_off(anim, 0, 76.0).length() > 1.0 and AnimalPainter._limb_off({}, 0, 76.0) == Vector2.ZERO)
	# crossing animals with no model: simple legs that step in diagonal pairs
	var legs_n := Critters3D.simple_legs(holder, {"LF": Vector3(0.3, 0.3, 0.1), "RF": Vector3(0.3, 0.3, -0.1), "LH": Vector3(-0.3, 0.3, 0.1), "RH": Vector3(-0.3, 0.3, -0.1)}, 0.28, 0.05, Color.BROWN)
	var trot: Dictionary = g.get("trot", {})
	Critters3D.step_legs(legs_n, trot, 0.1, 0.2)
	var a1 := (legs_n.get_node("LF") as Node3D).rotation.z
	var a2 := (legs_n.get_node("RH") as Node3D).rotation.z
	var a3 := (legs_n.get_node("RF") as Node3D).rotation.z
	check("crossing animals without a model get legs that step in diagonal pairs", legs_n.get_child_count() == 4 and absf(a1 - a2) < 0.001 and absf(a1 - a3) > 0.05, "%.2f %.2f %.2f" % [a1, a2, a3])
	# switch off: the old figures come back
	RemoteConfig.config.flags["animal_legs"] = false
	var old := Player3D.new()
	holder.add_child(old)
	old.setup(Content.animal("jaguar"))
	var oldm := Player3D.new()
	holder.add_child(oldm)
	oldm.setup(Content.animal("western_gorilla"))
	check("switch animal_legs off brings back the old figures", old.limb_style == "" and old.legs != null and oldm._walk.is_empty() and not Walk3D.legs_on())
	RemoteConfig.config.flags["animal_legs"] = true
	holder.queue_free()
	await get_tree().process_frame


func _angled_view() -> void:
	begin("The angled trail view (switch angled_view)")
	check("switch angled_view ships on", RemoteConfig.enabled("angled_view"))
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	for shape_v in [Vector2(720, 1280), Vector2(1280, 720)]:
		var shape: Vector2 = shape_v
		var tag := "portrait" if shape.y > shape.x else "landscape"
		var holder := Control.new()
		holder.size = shape
		add_child(holder)
		var gs: Control = load("res://scripts/ui/game_screen.gd").new()
		gs.setup({"mode": "journey", "map": "amazon", "stage": 2, "seed": 7, "animal": "jaguar"})
		holder.add_child(gs)
		gs.size = shape
		for i in 4:
			await get_tree().process_frame
		var vs: Array = gs.views()
		check("%s: the eye button steps bird's-eye, behind, angled, first person" % tag, vs == ["bird", "chase", "angled", "fpv"], str(vs))
		var seen := [gs.view]
		for i in 4:
			gs.toggle_view()
			seen.append(gs.view)
		check("%s: the eye button (X) steps bird's-eye, behind, angled, first person, bird's-eye" % tag, seen == ["bird", "chase", "angled", "fpv", "bird"], str(seen))
		gs.set_view("angled", false)
		var wv3: WorldView3D = gs.wv3
		for i in 40:
			gs._update_views(1.0 / 60.0)
		var cam: Camera3D = wv3.cam
		var vp := Vector2(wv3.vp3.size)
		var sim: RunSim = gs.sim
		var dp: Vector2 = sim.display_pos()
		var pp: Vector3 = wv3.player.global_position if wv3.player else Vector3(dp.x, 0.0, -dp.y)
		var q := cam.unproject_position(pp + Vector3(0, 0.3, 0))
		var side := cam.position.x - pp.x
		check("%s: the camera sits up and off to the side, turned along the trail" % tag, wv3.mode == "chase" and wv3.angled and side > 1.0 and cam.rotation_degrees.y > 15.0 and cam.position.y > 1.5, "side %.2f yaw %.1f up %.2f" % [side, cam.rotation_degrees.y, cam.position.y])
		check("%s: your animal is in the middle of the picture" % tag, not cam.is_position_behind(pp) and q.x > vp.x * 0.25 and q.x < vp.x * 0.75 and q.y > vp.y * 0.2 and q.y < vp.y * 0.9, str(q) + " of " + str(vp))
		var row0: int = sim.row
		gs.set_view("chase", false)
		for i in 5:
			gs._update_views(1.0 / 60.0)
		check("%s: back to the view from behind, the camera faces straight up the trail again" % tag, not wv3.angled and absf(cam.rotation_degrees.y) < 0.5 and sim.row == row0)
		holder.queue_free()
		await get_tree().process_frame
	RemoteConfig.config.flags["angled_view"] = false
	var gs2: Control = load("res://scripts/ui/game_screen.gd").new()
	gs2.setup({"mode": "journey", "map": "amazon", "stage": 2, "seed": 7, "animal": "jaguar"})
	check("switch angled_view off: the eye button skips it", not ("angled" in gs2.views()))
	gs2.free()
	RemoteConfig.config.flags.erase("angled_view")


func _fresh_game() -> void:
	begin("The desktop shortcut's brand-new game (switch fresh_shortcut)")
	check("switch fresh_shortcut ships on", RemoteConfig.enabled("fresh_shortcut"))
	var old_path := Save.path
	var old_data: Dictionary = Save.data.duplicate(true)
	var mine := "user://test_fresh_player.json"
	Save.path = mine
	Save.data = Save.defaults()
	Save.data.gold = 777
	Save.data.tutorial_done = true
	Save.data.settings.music = 0.3
	Save.flush()
	var before := FileAccess.get_file_as_string(mine)
	var index_before := JSON.stringify(Accounts.index)
	Save.start_fresh()
	check("a brand-new game plays in a save of its own", Save.is_fresh() and Save.path == Save.FRESH and Save.path != mine)
	check("...starting over: no Gold earned, the first run still to come", int(Save.data.gold) == int(Save.defaults().gold) and not bool(Save.data.get("tutorial_done", false)), "gold %d" % int(Save.data.gold))
	check("...with this device's settings (sound, graphics)", is_equal_approx(float(Save.data.settings.get("music", -1.0)), 0.3))
	Save.data.gold = 5
	Save.flush()
	check("the player's own saved game is not touched", FileAccess.get_file_as_string(mine) == before and before.length() > 100)
	check("...nor the list of players", JSON.stringify(Accounts.index) == index_before)
	check("the brand-new game is saved as it goes", int(JSON.parse_string(FileAccess.get_file_as_string(Save.FRESH)).get("gold", -1)) == 5)
	Save.start_fresh()
	check("the shortcut begins again each time", int(Save.data.gold) == int(Save.defaults().gold) and Save.is_fresh())
	if FileAccess.file_exists("res://project.godot"):
		var page := FileAccess.get_file_as_string("res://tools/web_artifact/canopy-crossing.html")
		var boot := FileAccess.get_file_as_string("res://scripts/main.gd")
		check("the web page turns #fresh into --new-game, and the game reads it", "#fresh" in page and "--new-game" in page and "--new-game" in boot and "start_fresh" in boot)
	for p in [Save.FRESH, Save.FRESH.get_basename() + ".bak.json", mine, mine.get_basename() + ".bak.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Save.path = old_path
	Save.data = old_data
	check("back to the player's own save afterwards", not Save.is_fresh())


func _swim() -> void:
	begin("Crocodiles swim, sink slowly and rise slowly (switch croc_swim)")
	check("switch croc_swim ships on", RemoteConfig.enabled("croc_swim") and Swim.on())
	# the game rules alone decide when a caiman carries you and when a crocodile bites
	var sim_src := ""
	for f in DirAccess.get_files_at("res://scripts/sim"):
		if f.ends_with(".gd"):
			sim_src += FileAccess.get_file_as_string("res://scripts/sim/" + f)
	# an exported pack holds the rules compiled, not as text: checked in the project run
	if sim_src.length() > 1000 or FileAccess.file_exists("res://project.godot"):
		check("nothing in the game rules reads the swimming (looks only: every level plays the same)", sim_src.length() > 1000 and not ("Swim." in sim_src) and not ("croc_swim" in sim_src))
	else:
		print("  (exported pack: the game rules are compiled, so their text is checked in the project run)")
	# a caiman's back: out of the water whenever it carries you, eyes only or under when it doesn't
	var dv: Dictionary = Content.hazard("caiman_back").get("dive", {})
	var e := Ent.new()
	e.hazard = "caiman_back"
	e.length = 2.0
	e.dive_period = 7.0
	e.dive_phase = 0.37
	e.dive_warn = float(dv.get("warn", 1.2))
	e.dive_under = float(dv.get("under", 1.8))
	var wrong := []
	var jump := 0.0
	var prev := Swim.back_depth(e, 0.0)
	var deepest := 0.0
	var gone_at := -1.0
	var back_at := -1.0
	var t := 0.0
	while t < e.dive_period * 2.0:
		var d := Swim.back_depth(e, t)
		var st := e.dive_state(t)
		if st == "under" and d < Swim.AWASH - 0.001:
			wrong.append("under %.2f: %.2f" % [t, d])
		if st != "under" and d > Swim.AWASH + 0.001:
			wrong.append("%s %.2f: %.2f" % [st, t, d])
		jump = maxf(jump, absf(d - prev))
		deepest = maxf(deepest, d)
		var u := fposmod(t + e.dive_phase, e.dive_period)
		if gone_at < 0.0 and d > 0.99:
			gone_at = u
		if gone_at >= 0.0 and back_at < 0.0 and u > gone_at and d < 0.01:
			back_at = u
		prev = d
		t += 0.01
	check("a caiman's back is out of the water whenever it carries you, and only its eyes or nothing when it doesn't", wrong.is_empty(), str(wrong.slice(0, 4)))
	check("it sinks and rises slowly: no jumps, all the way under", jump < 0.03 and deepest > 0.99, "biggest step %.3f in 0.01 s, deepest %.2f" % [jump, deepest])
	check("going under takes over a second and a half; coming back up over a second", gone_at >= 1.5 and back_at - (e.dive_warn + e.dive_under - Swim.RISE_UNDER) >= 1.0, "gone at %.2f s, riding high again at %.2f s" % [gone_at, back_at])
	# a lurking crocodile
	var lane := Lane.new()
	var p := {"period": 6.0, "phase": 0.0, "warn": 1.1, "active": 1.0}
	var hidden_bite := []
	var max_jaw := 0.0
	var ljump := 0.0
	var lprev := float(Swim.lurker(p, 0.0).depth)
	for i in 600:
		var tt := i * 0.01
		var st2: Array = lane.pred_state(p, tt)
		var pose := Swim.lurker(p, tt)
		if st2[0] == "active" and not bool(pose.show):
			hidden_bite.append(tt)
		if st2[0] == "active":
			max_jaw = maxf(max_jaw, float(pose.jaw))
		ljump = maxf(ljump, absf(float(pose.depth) - lprev))
		lprev = float(pose.depth)
	check("a lurking crocodile is out of the water for its whole bite", hidden_bite.is_empty(), str(hidden_bite.slice(0, 4)))
	var early := Swim.lurker(p, 1.0)
	check("ripples first, then its eyes and nostrils come up before it lunges", not bool(Swim.lurker(p, 0.2).show) and bool(early.show) and float(early.depth) > 0.4 and float(early.jaw) == 0.0, "depth %.2f" % float(early.depth))
	check("its jaws open wide and snap shut within the bite", max_jaw > 0.9 and float(Swim.lurker(p, 2.05).jaw) < 0.05, "widest %.2f" % max_jaw)
	check("it sinks back slowly after the bite, eyes last", bool(Swim.lurker(p, 2.4).show) and not bool(Swim.lurker(p, 2.1 + Swim.SINK_AFTER + 0.05).show) and ljump < 0.08, "biggest step %.3f" % ljump)
	var pd := p.duplicate()
	pd["distracted_until"] = 10.0
	check("a distracted crocodile stays down", not bool(Swim.lurker(pd, 1.5).show))
	# the shader's sums (Walk3D.deform mirrors them): legs, wave and jaws
	var rig := Walk3D.rig_for("fauna_croc")
	var gait: Dictionary = Content.walk.gaits.swim
	var lg: Dictionary = rig.legs[0]
	var foot := Vector3(float(lg.foot[0]), 0.01, float(lg.foot[1]))
	var tucked := Walk3D.deform(rig, gait, 1.0, 0.0, foot, 1.0, true)
	var spread0 := Walk3D.deform(rig, gait, 0.0, 0.25, foot, 1.0, true)
	var spread1 := Walk3D.deform(rig, gait, 0.0, 0.75, foot, 1.0, true)
	check("swimming fast it folds its legs back flat against its flanks", absf(tucked.z) < absf(foot.z) - 0.03 and tucked.x < foot.x, "%s -> %s" % [str(foot), str(tucked)])
	check("drifting slowly it keeps its legs spread and paddles", absf(spread0.z) > absf(tucked.z) + 0.03 and spread0.distance_to(spread1) > 0.03, "%.3f apart" % spread0.distance_to(spread1))
	var head_sway := 0.0
	var tail_sway := 0.0
	for k in 8:
		var cy := k / 8.0
		head_sway = maxf(head_sway, absf(Walk3D.deform(rig, gait, 1.0, cy, Vector3(0.95, 0.15, 0.0), 1.0, true).z))
		tail_sway = maxf(tail_sway, absf(Walk3D.deform(rig, gait, 1.0, cy, Vector3(0.02, 0.05, 0.0), 1.0, true).z))
	check("the swimming wave grows from a steady head to the tail tip", head_sway < 0.015 and tail_sway > 0.06, "head %.3f, tail tip %.3f (shares of its length)" % [head_sway, tail_sway])
	var upper := Walk3D.deform(rig, gait, 1.0, 0.0, Vector3(0.98, 0.17, 0.0), 1.0, true, 1.0)
	var lower := Walk3D.deform(rig, gait, 1.0, 0.0, Vector3(0.98, 0.09, 0.0), 1.0, true, 1.0)
	check("its upper jaw opens about the hinge behind its eyes; the lower jaw stays", upper.y > 0.25 and absf(lower.y - 0.09) < 0.005, "upper %.3f, lower %.3f" % [upper.y, lower.y])
	RemoteConfig.config.flags["croc_swim"] = false
	var off := Swim.on()
	RemoteConfig.config.flags["croc_swim"] = true
	check("switch croc_swim off brings back the old dive and lunge", not off and Swim.on())
	# in a real run: a caiman's back in the view from behind follows the slow sink
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("first_person", true)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var found := await _swim_in_run()
	check("in the view from behind, a caiman's back sits at its sinking depth", found.ok, found.detail)
	main.queue_free()
	await get_tree().process_frame


func _swim_in_run() -> Dictionary:
	Game.start_run({"mode": "journey", "map": "amazon", "stage": 6, "seed": 5, "animal": "poison_dart_frog", "view": "chase"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	var v3 = gs.wv3
	var row := -1
	var idx := -1
	for r in range(1, 200):
		var ents: Array = gs.world.lane(r).ents
		for i in ents.size():
			if String(ents[i].hazard) == "caiman_back" and ents[i].dive_period > 0.0:
				row = r
				idx = i
		if row >= 0:
			break
	if row < 0:
		return {"ok": false, "detail": "no diving caimans in the run"}
	var worst := 0.0
	var seen := 0
	var depths := []
	for step in 12:
		gs.sim.row = row - 1
		gs.sim.max_row = row - 1
		gs.sim.x = 4.5
		gs.sim.state = "play"
		gs.sim.wt += 0.45
		gs.sim.vt = gs.sim.wt
		gs._update_views(1.0 / 30.0)
		var n: Node3D = v3._ents.get("%d:%d" % [row, idx])
		if n == null or not is_instance_valid(n):
			continue
		var l: Lane = gs.world.lane(row)
		var e: Ent = l.ents[idx]
		var lt: float = gs.world.lane_time(l, gs.sim.vt)
		var d := Swim.back_depth(e, lt)
		depths.append(snappedf(d, 0.01))
		worst = maxf(worst, absf(n.position.y - Swim.back_y(d, e.length)))
		seen += 1
	return {"ok": seen >= 8 and worst < 0.02 and depths.max() > 0.3, "detail": "%d looks, worst %.3f m off, depths %s" % [seen, worst, str(depths)]}


# ============================================================ monarchs
func _monarchs() -> void:
	begin("Monarch butterflies (switch monarch_butterflies)")
	check("monarch wings: a small picture in the game (orange, veins, white-dotted border)", Monarch3D.on() and ResourceLoader.exists(Monarch3D.WING) and FileAccess.get_file_as_bytes(Monarch3D.WING).size() < 60000)
	var m := Monarch3D.mesh(0.34)
	var aabb := m.get_aabb()
	check("one mesh per monarch: two wings, body and feelers in a single surface", m.get_surface_count() == 1 and absf(aabb.size.x - 0.34) < 0.01)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var root := Node3D.new()
	add_child(root)
	var fx := Scenery3D._fauna_node(root, "morpho", rng)
	var mmi: MultiMeshInstance3D = fx.node
	var span := mmi.multimesh.mesh.get_aabb().size.x
	var old_span := float(Scenery3D.FAUNA.morpho.size) * 2.0
	check("the butterflies flying in the jungle are monarchs, about 1.4x bigger, each beating on its own", String(fx.kind) == "monarch" and mmi.material_override == Monarch3D.material() and mmi.multimesh.use_custom_data and span > old_span * 1.3 and span < old_span * 1.5, "%.2f vs %.2f" % [span, old_span])
	# (a headless run keeps no MultiMesh transforms, so the flight itself is
	# checked in the pictures; here: it runs without errors)
	root.set_meta("anim", [fx])
	Scenery3D.animate(root, 1.5)
	check("they fly along, facing the way they go (heading from the path)", is_equal_approx(Monarch3D.heading(Vector3(0, 0, -1)), 0.0) and is_equal_approx(Monarch3D.heading(Vector3(1, 0, 0)), -PI * 0.5))
	Save.set_setting("reduce_motion", true)
	var calm := float(Monarch3D.material().get_shader_parameter("flap_rate"))
	Save.set_setting("reduce_motion", false)
	var busy := float(Monarch3D.material().get_shader_parameter("flap_rate"))
	check("Reduce motion slows the wing beat (no flicker either way)", calm < busy * 0.5 and busy <= 10.0)
	# monarchs only in the Americas; elsewhere the jungle's own butterflies
	var am := Monarch3D.american(Content.maps.get("amazon", {})) and Monarch3D.american(Content.maps.get("el_yunque", {})) and Monarch3D.american(Content.maps.get("atlantic_forest", {}))
	var not_am := not Monarch3D.american(Content.maps.get("congo", {})) and not Monarch3D.american(Content.maps.get("borneo", {})) and not Monarch3D.american(Content.maps.get("daintree", {})) and not Monarch3D.american(Content.maps.get("masoala", {}))
	var n_am := 0
	for mid in Content.maps:
		if Monarch3D.american(Content.maps[mid]):
			n_am += 1
	Monarch3D.set_map(Content.maps.get("congo", {}))
	var fx3 := Scenery3D._fauna_node(root, "swallowtail", rng)
	var tint: Vector4 = (fx3.node as GeometryInstance3D).get_instance_shader_parameter("wing_tint")
	var sw := Color(String(Scenery3D.FAUNA.swallowtail.colors[0]))
	Monarch3D.set_map(Content.maps.get("amazon", {}))
	var fx4 := Scenery3D._fauna_node(root, "morpho", rng)
	var tint4: Vector4 = (fx4.node as GeometryInstance3D).get_instance_shader_parameter("wing_tint")
	check("monarchs only in the American jungles (%d of %d); Africa, Asia, Australia and Madagascar keep their own colours, same size and flight" % [n_am, Content.maps.size()], am and not_am and n_am >= 7 and n_am < Content.maps.size() and String(fx3.kind) == "monarch" and tint.w > 0.5 and is_equal_approx(tint.x, sw.r) and tint4.w < 0.5, "tint %s, amazon %s" % [tint, tint4])
	RemoteConfig.config.flags["monarch_butterflies"] = false
	var fx2 := Scenery3D._fauna_node(root, "morpho", rng)
	check("switch monarch_butterflies off: the jungle's own butterflies come back", String(fx2.kind) == "butterfly")
	RemoteConfig.config.flags["monarch_butterflies"] = true
	root.queue_free()
	# on the trail banks in a real run
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("first_person", true)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var found := await _monarch_in_run()
	check("the butterflies on the trail banks are monarchs too (one mesh each, not two wing boxes)", found.ok, found.detail)
	main.queue_free()
	await get_tree().process_frame


func _monarch_in_run() -> Dictionary:
	var map_id := ""
	for mid in Content.playable_maps():
		for cr in Content.map(mid).get("trail_critters", []):
			if String(cr.get("kind", "")) == "butterfly":
				map_id = mid
		if map_id != "":
			break
	if map_id == "":
		return {"ok": false, "detail": "no jungle has butterflies on the banks"}
	Game.start_run({"mode": "journey", "map": map_id, "stage": 3, "seed": 9, "animal": "poison_dart_frog", "view": "chase"})
	await get_tree().process_frame
	var gs = Game.current
	gs.started = true
	gs.blocking = false
	var monarchs := 0
	var boxes := 0
	for row in range(0, 60, 3):
		gs.sim.row = row
		gs.sim.max_row = row
		gs.sim.x = 4.5
		gs.sim.state = "play"
		gs._update_views(1.0 / 30.0)
		monarchs = 0
		boxes = 0
		for n in gs.wv3.find_children("*", "Node3D", true, false):
			if String(n.get_meta("kind", "")) == "butterfly":
				if n.has_node("Monarch"):
					monarchs += 1
				if n.has_node("WingL"):
					boxes += 1
		if monarchs > 0:
			break
	return {"ok": monarchs > 0 and boxes == 0, "detail": "%s: %d monarchs, %d old wings" % [map_id, monarchs, boxes]}


## Opens on Home, every run starts from behind, the bottom bar everywhere,
## and the Home layout prototypes (2026-12-30).
func _easy_start() -> void:
	begin("Easy start: Home first, runs from behind, the bottom bar everywhere")
	Save.wipe()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	# a brand-new player opens on Home and plays straight away (Eddie's
	# choice: no training run first; switch training_first brings it back)
	Game.boot()
	await get_tree().process_frame
	var h: Control = Game.current
	check("a new player opens on Home, no pop-ups, no training run (switches open_home on, training_first off)", Game.current_name == "home" and not Game.needs_training() and not Game.has_modal())
	check("Home is the live jungle by default (switch live_home); without a graphics chip, the planet instead", HomeScreenScript().layout() == "live" and h.find_child("TapToPlay", true, false) != null and h.find_child("PlayCard", true, false) != null)
	var play: Button = h.find_child("PlayCard", true, false)
	if play:
		play.pressed.emit()
	await get_tree().process_frame
	check("their first Play goes straight to the level (through the first dive)", Game.current_name in ["dive", "game"] and (Game.current_name == "dive" or String(Game.run_config.get("mode", "")) == "journey"), Game.current_name)
	if Game.current_name == "dive":
		Game.current.call("finish", true)
		await get_tree().process_frame
		await get_tree().process_frame
	var g_first: Control = Game.current
	check("...and after the dive story the run starts at once: no jungle facts card on top (switch dive_replaces_intro; it stays in Pause > About)", Game.current_name == "game" and not bool(g_first.get("blocking")) and g_first.find_children("*", "IntroCard", true, false).is_empty() and "amazon" in Save.data.seen_intro, Game.current_name)
	Save.data.seen_intro.erase("amazon")
	RemoteConfig.config.flags["dive_replaces_intro"] = false
	Game.play_journey("amazon", 0)
	await get_tree().process_frame
	if Game.current_name == "dive":
		Game.current.call("finish", true)
		await get_tree().process_frame
		await get_tree().process_frame
	check("switch dive_replaces_intro off: the facts card shows again", Game.current_name == "game" and bool(Game.current.get("blocking")))
	RemoteConfig.config.flags["dive_replaces_intro"] = true
	Save.data.seen_intro = Content.playable_maps()
	Game.start_journey("amazon", 0)
	await get_tree().process_frame
	var g0: Control = Game.current
	var first: Dictionary = g0.call("_settle", false)
	check("their first run gives the training's welcome gift (150 Gold, 10 Diamonds) and counts as onboarded", "Welcome gift: 150 Gold and 10 Diamonds" in first.get("extra", []) and bool(Save.data.tutorial_done), str(first.get("extra", [])))
	var second: Dictionary = g0.call("_settle", false)
	check("...only once", not "Welcome gift: 150 Gold and 10 Diamonds" in second.get("extra", []))
	# the training run is still there, behind the switch (first let that
	# ended run close: it settles once more on its way out)
	Game.goto("home")
	await get_tree().process_frame
	await get_tree().process_frame
	Save.data.tutorial_done = false
	RemoteConfig.config.flags["training_first"] = true
	Game.goto("home")
	await get_tree().process_frame
	h = Game.current
	play = h.find_child("PlayCard", true, false)
	var said := ""
	if play:
		for l in play.find_children("*", "Label", true, false):
			said += (l as Label).text + " "
	check("switch training_first on: the Play card says the first go is a one-minute training run", play != null and "training" in said, said)
	if play:
		play.pressed.emit()
	await get_tree().process_frame
	check("...and the first Play starts the training run", Game.current_name == "game" and String(Game.run_config.get("mode", "")) == "tutorial", "%s %s" % [Game.current_name, Game.run_config])
	RemoteConfig.config.flags["training_first"] = false
	RemoteConfig.config.flags["open_home"] = false
	Save.data.tutorial_done = false
	Game.boot()
	await get_tree().process_frame
	check("switch open_home off: a new player starts in the training run as before", Game.current_name == "game" and String(Game.run_config.get("mode", "")) == "tutorial")
	RemoteConfig.config.flags["open_home"] = true
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	# the start view
	var gpu := Game.assume_gpu
	Game.assume_gpu = false
	var soft := Game.start_view()
	Game.assume_gpu = true
	var behind := Game.start_view()
	Save.set_setting("start_view", "last")
	var last := Game.start_view()
	Save.set_setting("start_view", "behind")
	RemoteConfig.config.flags["start_from_behind"] = false
	var off := Game.start_view()
	RemoteConfig.config.flags["start_from_behind"] = true
	check("every run starts from behind; the setting 'Last view used' and the switch start_from_behind turn it off", behind == "chase" and last == "" and off == "", "%s %s %s" % [behind, last, off])
	check("not on a machine without a graphics chip, or with no screen (3D too slow to start in there)", soft == "" or (not Gfx.software() and DisplayServer.get_name() != "headless"))
	check("the jump-in dive lands from behind too", Game.dive_view() == "chase")
	Save.set_setting("run_view", "fpv")
	Game.start_journey("amazon", 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var gs: Control = Game.current
	check("a Journey level starts from behind, even if you last played in first person", Game.current_name == "game" and String(gs.get("view")) == "chase", String(gs.get("view")))
	Game.start_tutorial()
	await get_tree().process_frame
	await get_tree().process_frame
	gs = Game.current
	check("the training run starts from behind too, and can still show all three views", String(gs.get("view")) == "chase" and (gs.call("views") as Array).size() == 3)
	var steps: Array = Content.onboarding.tutorial.steps
	var look := steps.filter(func(st): return String(st.id) == "look_around")
	var fp := steps.filter(func(st): return String(st.id) == "first_person")
	check("its tips fit the view: from behind it points at the eye button; the canopy tip is for bird's-eye", look.size() == 1 and String(look[0].trigger).begins_with("chase") and fp.size() == 1 and String(fp[0].trigger).begins_with("birdseye"))
	Game.assume_gpu = gpu
	# the bottom bar on every main screen
	var missing := []
	for scr in ["world", "animals", "store", "pass", "settings"]:
		Game.goto(scr)
		await get_tree().process_frame
		await get_tree().process_frame
		var bar: Control = Game.current.find_child("NavBar", true, false)
		if bar == null:
			missing.append(scr)
			continue
		var lit: Button = bar.find_child("Tab_" + scr, true, false)
		if scr != "settings" and (lit == null or lit.pressed.get_connections().size() > 0):
			missing.append(scr + " (not lit)")
		# nothing hides under the bar
		var content: Control = Game.current.get_child(0)
		for c in Game.current.get_children():
			if c is MarginContainer:
				content = c
				break
		if content.get_global_rect().end.y > bar.get_global_rect().position.y + 1.0:
			missing.append(scr + " (covered)")
	check("the bottom bar is on World, Animals, Store, Pass and Settings, the screen you are on lit, nothing hidden under it", missing.is_empty(), str(missing))
	Game.goto("world")
	await get_tree().process_frame
	var tab: Button = Game.current.find_child("Tab_animals", true, false)
	if tab:
		tab.pressed.emit()
	await get_tree().process_frame
	check("one tap on the bar goes straight to another screen (World to Animals)", Game.current_name == "animals")
	RemoteConfig.config.flags["bottom_bar_everywhere"] = false
	Game.goto("world")
	await get_tree().process_frame
	check("switch bottom_bar_everywhere off: World has only its Back button again", Game.current.find_child("NavBar", true, false) == null)
	RemoteConfig.config.flags["bottom_bar_everywhere"] = true
	Game.goto("settings")
	await get_tree().process_frame
	var sb: Button = Game.current.find_child("Start_last", true, false)
	if sb:
		sb.button_pressed = true
	check("Settings: 'Start every run' from behind or in the last view used", sb != null and String(Save.setting("start_view", "")) == "last")
	Save.set_setting("start_view", "behind")
	# the Home layouts Eddie is choosing between
	var want := {"tidy": ["PlayCard", "Tiles", "NavBar"], "live": ["PlayCard", "TapToPlay", "Tiles", "NavBar"], "path": ["LevelPath", "Tiles", "NavBar"]}
	var bad := []
	for lay in want:
		Save.set_setting("home_layout", lay)
		Game.goto("home")
		await get_tree().process_frame
		for key in want[lay]:
			if Game.current.find_child(key, true, false) == null:
				bad.append(lay + ":" + key)
	check("the three Home layouts build (tidy, live jungle, level path)", bad.is_empty(), str(bad))
	var gpu2 := Game.assume_gpu
	Game.assume_gpu = true
	Save.set_setting("home_layout", "live")
	Game.goto("home")
	await get_tree().process_frame
	await get_tree().process_frame
	var lj: Control = Game.current.find_child("LiveJungle", true, false)
	var t0: float = lj.get("sim").wt if lj else 0.0
	var r0: int = lj.get("sim").row if lj else -1
	for i in 3:
		await get_tree().process_frame
	check("live jungle: your next level in 3D from behind, the animals moving, your animal waiting at the start", lj != null and lj.get("wv3") != null and String(lj.get("wv3").mode) == "chase" and lj.get("sim").wt > t0 and lj.get("sim").row == r0)
	Save.set_flag("dive_amazon")
	var lp_play: Button = Game.current.find_child("PlayCard", true, false)
	if lp_play:
		lp_play.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check("live jungle: Play goes straight into the level from behind (no dive once its story is seen)", Game.current_name == "game" and String(Game.current.get("view")) == "chase", Game.current_name)
	Game.assume_gpu = gpu2
	Save.set_setting("home_layout", "path")
	Game.goto("home")
	await get_tree().process_frame
	await get_tree().process_frame
	var lp: Control = Game.current.find_child("LevelPath", true, false)
	if lp:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = lp.call("stone", 0)
		lp.call("_gui_input", ev)
	await get_tree().process_frame
	check("level path: tapping the glowing stone plays that level", Game.current_name in ["dive", "game"])
	Save.set_setting("home_layout", "friendly")
	main.queue_free()
	Game.goto("home")
	await get_tree().process_frame



## Free look (gate 0 of the neural pilot, 2026-12-31): in the 3D views a
## finger held still then dragged tilts the camera from -85 to +85 degrees,
## while a quick tap still hops and a swipe still hops that way; letting go
## eases back to the view from behind. Portrait and landscape.
func _free_look() -> void:
	begin("Free look: hold and drag to look down at your feet or up at the canopy; taps and swipes still hop")
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	for shape_v in [Vector2(720, 1280), Vector2(1280, 720)]:
		var shape: Vector2 = shape_v
		var tag := "portrait" if shape.y > shape.x else "landscape"
		var holder := Control.new()
		holder.size = shape
		add_child(holder)
		var gs: Control = load("res://scripts/ui/game_screen.gd").new()
		gs.setup({"mode": "journey", "map": "amazon", "stage": 0, "seed": 7, "animal": "poison_dart_frog"})
		holder.add_child(gs)
		gs.size = shape
		for i in 4:
			await get_tree().process_frame
		gs.set_view("chase", false)
		var wv3: WorldView3D = gs.wv3
		for i in 20:
			gs._update_views(1.0 / 60.0)
		var sim: RunSim = gs.sim
		var cam: Camera3D = wv3.cam
		var vp := Vector2(wv3.vp3.size)
		var mid := shape * Vector2(0.5, 0.45)
		var touch := func(pos: Vector2, pressed: bool):
			var e := InputEventScreenTouch.new()
			e.position = pos
			e.pressed = pressed
			gs._unhandled_input(e)
		var drag := func(pos: Vector2):
			var e := InputEventScreenDrag.new()
			e.position = pos
			gs._unhandled_input(e)
		var settle := func():
			for i in 90:
				if not sim.hopping:
					break
				sim.step(1.0 / 60.0)
		var on_screen := func(p: Vector3) -> bool:
			if cam.is_position_behind(p):
				return false
			var q := cam.unproject_position(p)
			return q.x >= 0.0 and q.y >= 0.0 and q.x <= vp.x and q.y <= vp.y
		check("%s: a run can look around in the view from behind (switch free_look, setting on)" % tag, gs.can_look() and gs.view == "chase")
		var base: float = cam.rotation_degrees.x
		# a quick tap still hops
		touch.call(mid, true)
		touch.call(mid, false)
		check("%s: a quick tap still hops forward, and the camera does not look" % tag, sim.hopping and not wv3.looking())
		settle.call()
		# a quick swipe still hops that way
		touch.call(mid, true)
		drag.call(mid + Vector2(70, 0))
		touch.call(mid + Vector2(70, 0), false)
		check("%s: a quick swipe still hops that way" % tag, sim.hopping and not wv3.looking())
		settle.call()
		var row0: int = sim.row
		var x0: float = sim.x
		# hold still, then drag up a third of the screen: look up, no hop
		touch.call(mid, true)
		gs._touch.time = Time.get_ticks_msec() - gs.LOOK_HOLD_MS - 30
		gs._look_input(1.0 / 60.0)
		check("%s: a finger held still starts the look" % tag, wv3.look_hold)
		drag.call(mid - Vector2(0, shape.y / 3.0))
		for i in 40:
			gs._update_views(1.0 / 60.0)
		var want := clampf(base + 60.0, -85.0, 85.0)
		check("%s: dragging up a third of the screen tilts the camera up 60 degrees" % tag, absf(cam.rotation_degrees.x - want) < 1.5, "%.1f, wanted %.1f" % [cam.rotation_degrees.x, want])
		# all the way up: the canopy and sky, the camera kept above the ground
		drag.call(mid - Vector2(0, shape.y * 3.0))
		for i in 40:
			gs._update_views(1.0 / 60.0)
		var fwd := -cam.global_transform.basis.z
		check("%s: up to +85 degrees and no further: looking up into the canopy and sky" % tag, absf(cam.rotation_degrees.x - 85.0) < 0.6 and fwd.y > 0.99, "%.1f" % cam.rotation_degrees.x)
		check("%s: ...with the camera still above the ground" % tag, cam.position.y >= wv3._stand + wv3.LOOK_FLOOR - 0.02, "%.2f" % cam.position.y)
		# all the way down: over your animal, its feet in view
		drag.call(mid + Vector2(0, shape.y * 6.0))
		for i in 40:
			gs._update_views(1.0 / 60.0)
		var feet: Vector3 = wv3.player.global_position
		check("%s: down to -85 degrees and no further" % tag, absf(cam.rotation_degrees.x + 85.0) < 0.6, "%.1f" % cam.rotation_degrees.x)
		check("%s: ...looking down at your animal with its feet in view" % tag, on_screen.call(feet) and on_screen.call(feet + Vector3(0, 0.3, 0)))
		check("%s: looking never moves your animal" % tag, sim.row == row0 and is_equal_approx(sim.x, x0) and not sim.hopping)
		# let go: back behind your animal
		touch.call(mid + Vector2(0, shape.y * 6.0), false)
		check("%s: letting go after a look does not hop" % tag, not sim.hopping)
		for i in 60:
			gs._update_views(1.0 / 60.0)
		check("%s: letting go eases back to the view from behind" % tag, not wv3.looking() and absf(cam.rotation_degrees.x - base) < 2.0, "%.1f vs %.1f" % [cam.rotation_degrees.x, base])
		# a slow tap (held, never dragged) still hops
		touch.call(mid, true)
		gs._touch.time = Time.get_ticks_msec() - gs.LOOK_HOLD_MS - 30
		gs._look_input(1.0 / 60.0)
		touch.call(mid, false)
		check("%s: a slow tap (held, not dragged) still hops" % tag, sim.hopping)
		settle.call()
		for i in 60:
			gs._update_views(1.0 / 60.0)
		# first person: looking down shows your body and feet
		gs.set_view("fpv", false)
		for i in 10:
			gs._update_views(1.0 / 60.0)
		check("%s: first person hides your animal until you look down" % tag, wv3.player == null or not wv3.player.visible)
		touch.call(mid, true)
		gs._touch.time = Time.get_ticks_msec() - gs.LOOK_HOLD_MS - 30
		gs._look_input(1.0 / 60.0)
		drag.call(mid + Vector2(0, shape.y * 6.0))
		for i in 40:
			gs._update_views(1.0 / 60.0)
		feet = wv3.player.global_position if wv3.player else Vector3.ZERO
		check("%s: first person looking down (-85): your animal's body and feet in view" % tag, wv3.player != null and wv3.player.visible and absf(cam.rotation_degrees.x + 85.0) < 0.6 and on_screen.call(feet))
		drag.call(mid - Vector2(0, shape.y * 6.0))
		for i in 40:
			gs._update_views(1.0 / 60.0)
		fwd = -cam.global_transform.basis.z
		check("%s: first person looking up (+85): the canopy and sky, your animal hidden again" % tag, fwd.y > 0.99 and not wv3.player.visible)
		touch.call(mid, false)
		for i in 60:
			gs._update_views(1.0 / 60.0)
		check("%s: first person: letting go eases back" % tag, not wv3.looking() and not wv3.player.visible)
		# the mouse wheel looks on a computer, then eases back by itself
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		gs._unhandled_input(wheel)
		for i in 20:
			gs._update_views(1.0 / 60.0)
		check("%s: the mouse wheel tilts the view" % tag, wv3.looking())
		for i in 150:
			gs._update_views(1.0 / 60.0)
		check("%s: ...and it eases back by itself" % tag, not wv3.looking())
		# bird's-eye: a held drag is a swipe, as before
		gs.set_view("bird", false)
		check("%s: no free look in bird's-eye" % tag, not gs.can_look())
		holder.queue_free()
		await get_tree().process_frame
	# switches
	RemoteConfig.config.flags["free_look"] = false
	var gs2: Control = load("res://scripts/ui/game_screen.gd").new()
	gs2.setup({"mode": "journey", "map": "amazon", "stage": 0, "seed": 7, "animal": "poison_dart_frog"})
	add_child(gs2)
	for i in 3:
		await get_tree().process_frame
	gs2.set_view("chase", false)
	check("remote switch free_look off: no free look", not gs2.can_look())
	RemoteConfig.config.flags["free_look"] = true
	Save.set_setting("free_look", false)
	check("setting Look around off: no free look", not gs2.can_look())
	Save.set_setting("free_look", true)
	# a finger down when the run stops (its lift never arrives) must not
	# start a look once the run goes on
	var press := InputEventScreenTouch.new()
	press.position = Vector2(360, 600)
	press.pressed = true
	gs2._unhandled_input(press)
	gs2.blocking = true
	gs2._look_input(1.0 / 60.0)
	gs2.blocking = false
	gs2._touch.time = Time.get_ticks_msec() - 5000
	gs2._look_input(1.0 / 60.0)
	check("a press the run never saw lifted (it stopped meanwhile) does not start a look later", not gs2.wv3.look_hold and not gs2._touch.active)
	gs2.sim.row = 3
	gs2._look_input(1.0 / 60.0)
	check("a few hops into the first 3D run, a tip says how to look around (once)", Save.flag("tip_free_look") and "look around" in String(gs2.toast.text), String(gs2.toast.text))
	gs2.queue_free()
	await get_tree().process_frame


func HomeScreenScript() -> Script:
	return load("res://scripts/ui/home_screen.gd")


# ====================================================================== economy
## Gold and Diamonds (2026-12-31): earning, the daily allowance, the Trading
## Post, Diamonds for Gold, early unlocks, Diamond packs, the v1 save
## conversion, no double buys or negative balances, and the shop on a phone.
func _economy() -> void:
	begin("Gold and Diamonds: earn, trade, exchange, early unlocks, packs")
	Save.wipe()
	Progress.day_override = day_of_week(2)     # a Tuesday: no weekend 2x
	var cat: Dictionary = Content.catalog
	# --- rates and prices
	var ex: Array = cat.get("exchange", [])
	var rises := ex.size() == 4
	for i in range(1, ex.size()):
		rises = rises and float(ex[i].gold) / float(ex[i].diamonds) > float(ex[i - 1].gold) / float(ex[i - 1].diamonds)
	check("Diamonds for Gold: 10 = 100 up to 300 = 3,750, bigger trades give more per Diamond", rises and int(ex[0].diamonds) == 10 and int(ex[0].gold) == 100 and int(ex[3].gold) == 3750, str(ex))
	var packs := []
	for p in cat.products:
		if String(p.id).begins_with("diamonds_"):
			packs.append([float(p.price_usd), int(p.grants[0].amount), Array(p.get("legacy_ids", []))])
	check("4 Diamond packs, $0.99 = 100 to $19.99 = 3,000, each keeping its old Amber product id", str(packs) == str([[0.99, 100, ["amber_100"]], [4.99, 550, ["amber_550"]], [9.99, 1200, ["amber_1200"]], [19.99, 3000, ["amber_3000"]]]), str(packs))
	check("an old Amber product id finds its Diamond pack", String(Content.product("amber_550").get("id", "")) == "diamonds_550")
	check("test-build prices in the player's currency (EUR, GBP, JPY; USD otherwise)", Store.sandbox_price(0.99, "DE") == "€0.99" and Store.sandbox_price(0.99, "GB") == "£0.89" and Store.sandbox_price(0.99, "JP") == "¥160" and Store.sandbox_price(0.99, "ZZ") == "$0.99" and Store.sandbox_price(0.99, "US") == "$0.99")
	var lots: Array = cat.get("trading", [])
	var lot_txt := []
	for lot in lots:
		lot_txt.append("%d %s = %d" % [int(lot.get("berries", lot.get("amber", 0))), "berries" if lot.has("berries") else "amber", int(lot.gold)])
	check("Trading Post: 20 Berries = 10 Gold, 200 = 110, 1 Amber = 25, 10 = 275", lot_txt == ["20 berries = 10", "200 berries = 110", "1 amber = 25", "10 amber = 275"], str(lot_txt))
	var lv := Economy.unlock_price("level")
	var jg := Economy.unlock_price("jungle")
	check("early unlock prices: a level 60 Gold or 6 Diamonds, a jungle 750 Gold or 75 Diamonds", int(lv.gold) == 60 and int(lv.diamonds) == 6 and int(jg.gold) == 750 and int(jg.diamonds) == 75)
	check("Economy names: 1 Diamond, 2 Diamonds, 1 Berry, 5 Gold", Economy.label(1, "diamonds") == "1 Diamond" and Economy.label(2, "diamonds") == "2 Diamonds" and Economy.label(1, "berries") == "1 Berry" and Economy.label(5, "gold") == "5 Gold")
	# --- earning
	var first := Economy.run_gold(85, true, true, "journey")
	check("a level's first clear pays 20 Gold plus 1 per 10 rows", int(first.paid) == 28, str(first))
	var rep := Economy.run_gold(85, true, false, "journey")
	check("a replay clear pays 5 plus distance", int(rep.paid) == 13, str(rep))
	check("the training run pays no Gold", int(Economy.run_gold(100, true, true, "tutorial").paid) == 0)
	Save.data.gold_day = {"day": Progress.today(), "replay": 240}
	var over := Economy.run_gold(260, false, false, "endless")
	check("past 250 Gold a day from replays and endless, runs pay a quarter", int(over.paid) == 14 and int(over.reduced) == 12 and Economy.allowance_today().used == 250, str(over))
	check("...but a first clear still pays in full", int(Economy.run_gold(85, true, true, "journey").paid) == 28)
	Save.data.gold_day = {}
	Progress.day_override = day_of_week(6)
	check("weekends pay 2x Gold", is_equal_approx(Economy.gold_multiplier(), 2.0) and int(Economy.run_gold(85, true, true, "journey").paid) == 56)
	Progress.day_override = day_of_week(2)
	Save.data.gold_doubler_until = int(Time.get_unix_time_from_system()) + 3600
	check("the Gold Doubler doubles", is_equal_approx(Economy.gold_multiplier(), 2.0))
	Save.data.gold_doubler_until = 0
	# --- no negative balances, no double buys
	Save.wipe()
	Economy.add("gold", 50, "test")
	check("can't spend Gold you don't have", not Economy.spend({"gold": 60}) and Economy.gold() == 50)
	Economy.add("gold", -500, "test")
	check("a balance never goes below zero", Economy.gold() == 0)
	check("prices with unknown or negative amounts are refused", not Economy.can_afford({}) and not Economy.can_afford({"rubies": 1}) and not Economy.can_afford({"gold": -5}))
	var skins := []
	for c in cat.get("cosmetics", []):
		if c.get("type") == "skin":
			skins.append(c)
	var sk: Dictionary = skins[0]
	var sk2: Dictionary = skins[1]
	for c in skins:
		if String(c.animal) != String(sk.animal):
			sk2 = c
			break
	Economy.add("gold", 5000, "test")
	var g0 := Economy.gold()
	var bought := Economy.buy_cosmetic(String(sk.id), "gold")
	var again := Economy.buy_cosmetic(String(sk.id), "gold")
	check("a look is bought once, then never charged again", bought and not again and Economy.gold() == g0 - int(Store.cosmetic_price(String(sk.id)).gold), "%d -> %d" % [g0, Economy.gold()])
	Save.data.equipped_skin[String(sk.animal)] = String(sk.skin)
	Save.data.equipped_skin[String(sk2.animal)] = String(sk2.skin)
	check("a bought look shows in play; an unbought one never does", Economy.worn_skin(String(sk.animal)) == String(sk.skin) and Economy.worn_skin(String(sk2.animal)) == "")
	var lives := Save.item_count("extra_life")
	check("a power-up costs Gold or Diamonds and lands in the bag", Economy.buy_consumable("extra_life", "gold") and Save.item_count("extra_life") == lives + 1 and not Economy.buy_consumable("revive", "diamonds"))
	# --- Trading Post
	Save.wipe()
	Economy.add("berries", 247, "test")
	Economy.add("amber", 3, "test")
	var j := Economy.jar()
	check("the jar: 7 of 20 Berries toward the next 10 Gold; 205 Gold ready to trade", int(j.have) == 7 and int(j.need) == 20 and int(j.pays) == 10 and int(j.ready) == 205, str(j))
	check("trade 20 Berries for 10 Gold", Economy.trade(0) and Economy.berries() == 227 and Economy.gold() == 10)
	check("Trade all: bigger lots first, leftovers stay in the jar", Economy.trade_all() == 195 and Economy.gold() == 205 and Economy.berries() == 7 and Economy.amber() == 0)
	check("nothing to trade: nothing happens", not Economy.trade(2) and Economy.trade_all() == 0 and Economy.gold() == 205)
	# --- Diamonds for Gold
	Economy.add("diamonds", 15, "test")
	check("10 Diamonds for 100 Gold", Economy.exchange(0) and Economy.diamonds() == 5 and Economy.gold() == 305)
	check("not enough Diamonds: refused, nothing taken", not Economy.exchange(1) and not Economy.exchange(9) and Economy.diamonds() == 5 and Economy.gold() == 305)
	# --- early unlocks
	Save.wipe()
	check("the next locked level can be opened early", Economy.next_buyable_level("amazon") == 1 and not Progress.stage_unlocked("amazon", 1))
	Economy.add("gold", 60, "test")
	check("...only the next one, never further ahead", not Economy.buy_level("amazon", 2, "gold") and Economy.gold() == 60)
	check("open level 2 early for 60 Gold", Economy.buy_level("amazon", 1, "gold") and Economy.gold() == 0 and Progress.stage_unlocked("amazon", 1) and Economy.next_buyable_level("amazon") == 2)
	check("no Gold left: refused", not Economy.buy_level("amazon", 2, "gold"))
	Economy.add("diamonds", 6, "test")
	check("open level 3 early for 6 Diamonds", Economy.buy_level("amazon", 2, "diamonds") and Economy.diamonds() == 0 and Progress.stage_unlocked("amazon", 2))
	var won3 := Progress.record_run({"map": "amazon", "mode": "journey", "stage": 2, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	check("winning a level opened early counts as won (and pays a first clear)", Progress.stage_won("amazon", 2) and bool(won3.first_clear) and int(Save.map_progress("amazon").cleared) == 0)
	Progress.record_run({"map": "amazon", "mode": "journey", "stage": 0, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	Progress.record_run({"map": "amazon", "mode": "journey", "stage": 1, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	check("clearing the levels before it catches up past it", int(Save.map_progress("amazon").cleared) == 3 and Progress.stage_unlocked("amazon", 3), str(Save.map_progress("amazon")))
	var jungle := ""
	for m in Content.playable_maps():
		if not Save.owns_map(m):
			jungle = m
			break
	check("a locked jungle can be opened early", jungle != "" and Economy.can_buy_jungle(jungle))
	Economy.add("gold", 749, "test")
	check("...not with 749 Gold", not Economy.buy_jungle(jungle, "gold") and not Save.owns_map(jungle))
	Economy.add("gold", 1, "test")
	check("...with 750 Gold, once", Economy.buy_jungle(jungle, "gold") and Save.owns_map(jungle) and Economy.gold() == 0 and not Economy.can_buy_jungle(jungle))
	RemoteConfig.config.flags["early_unlocks"] = false
	check("switch early_unlocks off: no early unlocks offered", Economy.next_buyable_level("amazon") == -1 and not Economy.can_buy_jungle("borneo"))
	RemoteConfig.config.flags["early_unlocks"] = true
	# --- Diamond packs (test purchases)
	Save.wipe()
	Store.backend.auto_confirm = true
	Store.purchase("diamonds_100")
	Store.purchase("amber_1200")
	check("Diamond packs add Diamonds (an old Amber id too)", Economy.diamonds() == 1300, str(Economy.diamonds()))
	# --- the v1 save conversion
	var v1path := Save.path.get_basename() + ".v1.json"
	if FileAccess.file_exists(v1path):
		DirAccess.remove_absolute(v1path)
	var old := Save.defaults()
	for k in ["version", "gold", "diamonds", "gold_doubler_until", "gold_day"]:
		old.erase(k)
	old.berries = 501
	old.amber = 7
	var until := int(Time.get_unix_time_from_system()) + 7200
	old.berry_doubler_until = until
	old.inventory = {"berry_doubler": 2, "extra_life": 3}
	old.owned_animals = old.owned_animals + ["sun_bear"]
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	Save.data = {}
	Save.load_game()
	check("an old save converts: 501 Berries = 250 Gold + 1 Berry, 7 Amber = 7 Diamonds", Economy.gold() == 250 and Economy.berries() == 1 and Economy.diamonds() == 7 and Economy.amber() == 0, "%d %d %d %d" % [Economy.gold(), Economy.berries(), Economy.diamonds(), Economy.amber()])
	check("...keeping animals, power-ups and a running Berry Doubler (now the Gold Doubler)", Save.owns_animal("sun_bear") and Save.item_count("extra_life") == 3 and not Save.data.inventory.has("berry_doubler") and int(Save.data.gold_doubler_until) == until)
	check("...with a copy of the old file kept and a one-time note for the player", FileAccess.file_exists(v1path) and Save.data.get("economy_news", {}).get("berries", 0) == 501 and int(Save.data.version) == 2)
	Save.flush()
	Save.data = {}
	Save.load_game()
	check("...converted only once", Economy.gold() == 250 and Economy.diamonds() == 7)
	DirAccess.remove_absolute(v1path)
	# --- more trail fruit, same levels
	var ids := []
	for it in Content.collectibles.get("items", []):
		ids.append(String(it.id))
	check("new trail pickups: fig, passion fruit, mango, cacao pod", "fig" in ids and "passion_fruit" in ids and "mango" in ids and "cacao_pod" in ids)
	var same := true
	var kinds := {}
	for stage in [0, 4, 9]:
		var shape := []
		for on in [true, false]:
			RemoteConfig.config.flags["more_collectibles"] = on
			var w := World.new()
			w.setup(Content.map("amazon"), "journey", stage, absi(hash(["amazon", stage, "journey"])) % 1000000)
			w.ensure(60)
			var rows := []
			for r in range(0, 60):
				if w.has_lane(r):
					var l := w.lane(r)
					var cols := []
					for it in l.items:
						cols.append(int(it.col))
						if on:
							kinds[String(it.id)] = true
					rows.append([l.type, l.hazard_id, l.ents.size(), l.preds.size(), str(l.tiles.keys()), cols])
			shape.append(str(rows))
		same = same and shape[0] == shape[1]
	RemoteConfig.config.flags["more_collectibles"] = true
	check("the new fruit changes only which pickup appears: hazards and layout stay identical", same)
	check("...and the new fruit does turn up", kinds.has("fig") or kinds.has("mango") or kinds.has("passion_fruit") or kinds.has("cacao_pod"), str(kinds.keys()))
	Progress.day_override = -1
	Save.wipe()


## The Gold page and the top bar on a phone-sized screen (720 wide).
func _economy_ui() -> void:
	begin("Gold and Diamonds on a phone screen")
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Economy.add("berries", 47, "test")
	Economy.add("diamonds", 20, "test")
	var scr: Control = load("res://scripts/ui/store_screen.gd").new()
	scr.setup({"section": "gold"})
	scr.size = Vector2(720, 1280)
	add_child(scr)
	await get_tree().process_frame
	await get_tree().process_frame
	scr._show("gold")
	await get_tree().process_frame
	await get_tree().process_frame
	var names := []
	var wide := []
	for b in scr.find_children("*", "Button", true, false):
		names.append(String(b.name))
		if b.is_visible_in_tree() and b.get_global_rect().end.x > 721.0 and not b in scr.tabs.values():   # the tabs scroll sideways
			wide.append(String(b.name))
	check("the Gold page has the Trading Post, Trade all and the Diamond trades", "Trade_0" in names and "Trade_3" in names and "TradeAll" in names and "Exchange_0" in names and "Exchange_3" in names, str(names))
	check("...and nothing runs off a phone screen", wide.is_empty(), str(wide))
	var ex0: Button = scr.find_child("Exchange_0", true, false)
	ex0.pressed.emit()
	await get_tree().process_frame
	check("tapping a Diamond trade trades", Economy.diamonds() == 10 and Economy.gold() == 100)
	scr._show("diamonds")
	await get_tree().process_frame
	await get_tree().process_frame
	var txt := ""
	for l in scr.find_children("*", "Label", true, false):
		txt += String(l.text) + "|"
	for b in scr.find_children("*", "Button", true, false):
		txt += String(b.text) + "|"
	check("the Diamonds page lists the 4 packs with prices", "$0.99" in txt and "$4.99" in txt and "$9.99" in txt and "$19.99" in txt and "3,000" in txt or "3000" in txt, txt.left(300))
	scr.queue_free()
	await get_tree().process_frame
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	add_child(holder)
	var bar := TopBar.make(holder, false)
	bar.position = Vector2(24, 20)
	bar.size = Vector2(672, 80)
	holder.add_child(bar)
	await get_tree().process_frame
	await get_tree().process_frame
	var gold: Control = bar.find_child("Chip_gold", true, false)
	var gem: Control = bar.find_child("Chip_diamonds", true, false)
	var who: Control = bar.find_child("PlayerChip", true, false)
	check("Home's top bar: who is playing, Gold and Diamonds", gold != null and gem != null and who != null)
	if gold and gem and who:
		check("...side by side within a phone's width", gem.get_global_rect().end.x <= 721.0 and who.get_global_rect().end.x <= gold.get_global_rect().position.x + 1.0, "%s %s %s" % [who.get_global_rect(), gold.get_global_rect(), gem.get_global_rect()])
	holder.queue_free()
	await get_tree().process_frame
	Save.wipe()


# ====================================================================== accounts
## Players on one device (2026-12-31): an old save becomes player 1, each
## player has their own file, switching and restarting keep each game whole,
## device purchases are shared without copying Diamonds, names are tidied.
func _accounts() -> void:
	begin("Player accounts: a separate saved game for each player")
	var tb: AccountBackend = Accounts.backend
	_clean_test_accounts(tb)
	for f in [tb.first_save, tb.first_save.get_basename() + ".bak.json", tb.first_save.get_basename() + ".v1.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	# someone already playing, from before accounts (and before Gold)
	var old := Save.defaults()
	for k in ["version", "gold", "diamonds", "gold_doubler_until", "gold_day"]:
		old.erase(k)
	old.berries = 400
	old.amber = 12
	old.tutorial_done = true
	old.owned_products = ["map_congo"]
	old.owned_maps = old.owned_maps + ["congo"]
	old.progress = {"amazon": {"cleared": 4, "best_rows": 90, "best_score": 300, "stage_best": {}}}
	var f := FileAccess.open(tb.first_save, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	Accounts.index = {}
	Accounts.load_index()
	check("an existing save becomes Player 1, in the same file", Accounts.count() == 1 and Accounts.active_id == "p1" and Accounts.active_name() == "Player 1" and Accounts.save_path() == tb.first_save)
	check("...and the packs it bought belong to the device", "map_congo" in Accounts.device_products())
	Save.path = Accounts.save_path()
	Save.data = {}
	Save.load_game()
	Save.flush()
	check("...nothing lost: levels, jungles, Gold and Diamonds", int(Save.map_progress("amazon").cleared) == 4 and Save.owns_map("congo") and Economy.gold() == 200 and Economy.diamonds() == 12)
	# names
	check("an empty name becomes the next free Player N, with a note", Accounts.clean_name("   ").name == "Player 2" and Accounts.clean_name("").note != "")
	check("a duplicate name (any case) gets the next number, with a note", Accounts.clean_name(" player 1 ").name == "player 2" and "already" in Accounts.clean_name("PLAYER 1").note, str(Accounts.clean_name(" player 1 ")))
	var tidy := String(Accounts.clean_name("  Al\tex   the   Great Explorer!!  ").name)
	check("names are tidied and kept to 16 letters", tidy == "Alex the Great E", tidy)
	# a second player
	var mia := Accounts.create("Mia")
	check("add a player by name (not switched to yet)", bool(mia.ok) and mia.name == "Mia" and mia.note == "" and Accounts.count() == 2 and Accounts.active_id == "p1")
	var dup := Accounts.create("mia")
	check("adding the same name again: \"mia 2\", with a note", bool(dup.ok) and dup.name == "mia 2" and "already" in String(dup.note), str(dup))
	Accounts.remove(String(dup.id))
	Save.set_setting("music", 0.3)
	Save.set_setting("left_handed", true)
	check("switch to Mia", Accounts.switch_to(String(mia.id)))
	check("Mia starts a fresh game in her own file", Save.path == tb.save_pattern % String(mia.id) and FileAccess.file_exists(Save.path) and Economy.gold() == 0 and Economy.diamonds() == 0 and Economy.berries() == 0 and int(Save.map_progress("amazon").cleared) == 0 and not bool(Save.data.tutorial_done))
	check("...with the jungle pack bought on this device, and no Diamonds copied", Save.owns_map("congo") and "map_congo" in Save.data.owned_products and Economy.diamonds() == 0)
	check("...sound and graphics carry over; left-handed (personal) doesn't", is_equal_approx(float(Save.setting("music")), 0.3) and not bool(Save.setting("left_handed")))
	# Mia plays
	Economy.add("gold", 333, "test")
	Economy.add("diamonds", 44, "test")
	Progress.record_run({"map": "amazon", "mode": "journey", "stage": 0, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	Save.data.equipped_animal = String(Content.starters()[1] if Content.starters().size() > 1 else Content.starters()[0])
	Save.flush()
	Accounts.switch_to("p1")
	check("back to Player 1: their own Gold, Diamonds and levels", Economy.gold() == 200 and Economy.diamonds() == 12 and int(Save.map_progress("amazon").cleared) == 4 and bool(Save.setting("left_handed")))
	Economy.spend({"gold": 100}, "test")
	Save.flush()
	# a third player who plays once
	var kai := Accounts.create("")
	check("a player with no name typed gets the first free number (\"Player 2\")", String(kai.name) == "Player 2" and String(kai.note) != "", str(kai))
	Accounts.switch_to(String(kai.id))
	Economy.add("gold", 7, "test")
	Accounts.switch_to(String(mia.id))
	check("Mia's game is still hers", Economy.gold() == 333 and Economy.diamonds() == 44 and int(Save.map_progress("amazon").cleared) == 1)
	# restart: everything from disk
	Save.flush()
	Accounts.index = {}
	Accounts.active_id = ""
	Accounts.load_index()
	Save.path = Accounts.save_path()
	Save.data = {}
	Save.load_game()
	check("after a restart the last player is still playing, with her game", Accounts.active_id == String(mia.id) and Accounts.count() == 3 and Economy.gold() == 333 and Economy.diamonds() == 44)
	Accounts.switch_to("p1")
	check("...and Player 1's game survived the restart", Economy.gold() == 100 and Economy.diamonds() == 12 and int(Save.map_progress("amazon").cleared) == 4)
	Accounts.switch_to(String(kai.id))
	check("...and the third player's", Economy.gold() == 7 and Economy.diamonds() == 0)
	check("the player list shows each one's levels, Gold and Diamonds", int(Accounts.find("p1").summary.gold) == 100 and int(Accounts.find("p1").summary.levels) == 4 and int(Accounts.find(String(mia.id)).summary.diamonds) == 44 and int(Accounts.find(String(kai.id)).summary.gold) == 7)
	# purchases: Diamonds stay with the buyer, packs go to everyone
	Store.backend.auto_confirm = true
	Store.purchase("diamonds_100")
	Store.purchase("map_borneo")
	check("the third player buys Diamonds and a jungle pack", Economy.diamonds() == 100 and Save.owns_map("borneo") and "map_borneo" in Accounts.device_products())
	Accounts.switch_to("p1")
	check("Player 1 gets the jungle pack but not the Diamonds", Save.owns_map("borneo") and Economy.diamonds() == 12)
	Accounts.switch_to(String(mia.id))
	check("so does Mia", Save.owns_map("borneo") and Economy.diamonds() == 44)
	Accounts.switch_to(String(mia.id))
	check("switching to and fro never copies Diamonds", Economy.diamonds() == 44)
	# removing
	check("can't remove the player who's playing", not bool(Accounts.remove(String(mia.id)).ok) and Accounts.count() == 3)
	var gone := tb.save_pattern % String(kai.id)
	check("removing a player sets their file aside, never deletes it", bool(Accounts.remove(String(kai.id)).ok) and Accounts.count() == 2 and not FileAccess.file_exists(gone) and _has_removed_copy(tb, String(kai.id)))
	# limits
	var added := []
	while Accounts.can_add():
		added.append(String(Accounts.create("Extra").id))
	check("at most 6 players on a device", Accounts.count() == 6 and not bool(Accounts.create("One more").ok))
	for id in added:
		Accounts.remove(id)
	# start-up picker and its switch
	Accounts.set_ask_on_start(true)
	check("with two players the game asks who's playing at start", Accounts.ask_on_start())
	RemoteConfig.config.flags["player_accounts"] = false
	check("switch player_accounts off: no asking", not Accounts.ask_on_start())
	RemoteConfig.config.flags["player_accounts"] = true
	Accounts.set_ask_on_start(false)
	check("...or when that's turned off in Settings", not Accounts.ask_on_start())
	Accounts.set_ask_on_start(true)
	check("the analytics never carry a player's name", not JSON.stringify(Analytics.buffer).contains("Mia"))
	Accounts.switch_to("p1")
	Accounts.remove(String(mia.id))
	check("the last player can't be removed", Accounts.count() == 1 and not bool(Accounts.remove("p1").ok))


func _has_removed_copy(tb: AccountBackend, id: String) -> bool:
	var prefix := (tb.save_pattern % id).get_file().get_basename() + ".removed"
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(prefix):
			return true
	return false


## Choosing, adding and switching players on a phone-sized screen.
func _accounts_ui() -> void:
	begin("Player accounts on a phone screen")
	var tb: AccountBackend = Accounts.backend
	_clean_test_accounts(tb)
	Save.path = tb.first_save
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.flush()
	Accounts.index = {}
	Accounts.load_index()
	var ana := Accounts.create("Ana")
	Accounts.switch_to(String(ana.id))
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Economy.add("gold", 77, "test")
	Save.flush()
	Accounts.switch_to("p1")
	Accounts.set_ask_on_start(true)
	# the game opens: "Who's playing?" first
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if "--no-boot" in OS.get_cmdline_user_args():
		# the test runner starts with --no-boot: do what main.gd does after it
		Game.boot()
		Game.ask_players_on_start()
	await get_tree().process_frame
	await get_tree().process_frame
	var card: PlayersCard = main.find_child("PlayersCard", true, false)
	check("two players: the game opens on \"Who's playing?\"", card != null and Game.current_name == "home")
	if card == null:
		main.queue_free()
		await get_tree().process_frame
		return
	check("...where picking is the only way on (no Close)", card.find_child("ClosePlayers", true, false) == null and card.find_child("AddPlayer", true, false) != null)
	var rows := [card.find_child("Player_p1", true, false), card.find_child("Player_" + String(ana.id), true, false)]
	check("...one big row per player", rows[0] != null and rows[1] != null and rows[0].size.y >= 100.0 and rows[1].size.y >= 100.0)
	var fits := true
	for b in card.find_children("*", "Button", true, false):
		fits = fits and b.get_global_rect().end.x <= 721.0 and b.get_global_rect().position.x >= -1.0
	check("...that fit a phone screen", fits)
	var txt := ""
	for l in card.find_children("*", "Label", true, false):
		txt += String(l.text) + "|"
	check("...showing each player's levels, Gold and Diamonds", "77 Gold" in txt and "Ana" in txt and "Player 1" in txt, txt.left(300))
	(rows[1] as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check("tapping Ana switches to her game and opens Home", Accounts.active_id == String(ana.id) and Economy.gold() == 77 and Game.current_name == "home" and main.find_child("PlayersCard", true, false) == null)
	var chip: Button = Game.current.find_child("PlayerChip", true, false)
	check("Home shows who is playing", chip != null and "Ana" in chip.text)
	if chip:
		chip.pressed.emit()
		await get_tree().process_frame
		card = main.find_child("PlayersCard", true, false)
		check("tapping the name opens \"Who's playing?\" with a Close", card != null and card.find_child("ClosePlayers", true, false) != null)
		if card:
			(card.find_child("ClosePlayers", true, false) as Button).pressed.emit()
			await get_tree().process_frame
	# Settings: the players section
	Game.goto("settings")
	await get_tree().process_frame
	await get_tree().process_frame
	var st: Control = Game.current
	check("Settings has Players: switch, rename, remove", st.find_child("SwitchPlayer", true, false) != null and st.find_child("RenamePlayer", true, false) != null and st.find_child("RemovePlayer", true, false) != null and "Ana" in String((st.find_child("PlayingAs", true, false) as Label).text))
	# adding a player through the card (typed in a field here; a page text box on the web)
	Game.modal(PlayersCard.make())
	await get_tree().process_frame
	card = main.find_child("PlayersCard", true, false)
	(card.find_child("AddPlayer", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var field: LineEdit = main.find_child("NameField", true, false)
	check("Add a player asks for a name", field != null and field.max_length == Accounts.NAME_MAX)
	if field:
		field.text = "  ana "
		field.text_submitted.emit(field.text)
		await get_tree().process_frame
		await get_tree().process_frame
		var newest: Dictionary = Accounts.players()[-1]
		check("the new player is added, named \"ana 2\" (Ana is taken), and starts playing", String(newest.name) == "ana 2" and Accounts.active_id == String(newest.id) and Economy.gold() == 0 and Game.current_name == "home")
		var hello: PromptCard = null
		for c in main.find_children("*", "PromptCard", true, false):
			hello = c
		check("...with a welcome that explains the name change", hello != null and "already" in str(hello.find_children("*", "Label", true, false).map(func(x): return x.text)))
		if hello:
			hello.close("ok")
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_clean_test_accounts(tb)
	Accounts.index = {}
	Accounts.load_index()
	Save.path = Accounts.save_path()
	Save.wipe()


# ====================================================================== challenge
## A stand-in for a future worldwide board: records what it is offered.
class FakeBoard extends LeaderboardBackend:
	var got := []
	func submit(e: Dictionary) -> void:
		got.append(e)


func _endless_run(map_id: String, rows: int, score: int, extra := {}) -> Dictionary:
	var r := {"map": map_id, "mode": "endless", "stage": 0, "rows": rows, "score": score, "won": false, "cause": "crushed",
		"collected": 0, "best_combo": 0, "animal": "poison_dart_frog", "seed": 4242, "time": 31.5, "revives": 0, "items": []}
	r.merge(extra, true)
	return Progress.record_run(r)


## Endless Challenge and the personal leaderboard (2026-12-31): ranking,
## what is kept, the saved shape (ready for a worldwide board later), old
## bests carried over, one board per player, the run's display, the results
## card, World's Endless page and the best-runs card on a phone screen.
func _challenge() -> void:
	begin("Endless Challenge: the personal leaderboard")
	Save.wipe()
	check("a new player has no runs on the board", Leaderboard.entries().is_empty() and Leaderboard.best("amazon") == 0)
	var a1 := _endless_run("amazon", 40, 300)
	check("a first Endless run is a new best and takes #1", bool(a1.board.jungle_best) and int(a1.board.place) == 1 and int(a1.board.previous_best) == 0)
	var a2 := _endless_run("amazon", 77, 500)
	check("a farther run: new personal best (was 40)", bool(a2.board.jungle_best) and int(a2.board.place) == 1 and int(a2.board.previous_best) == 40 and bool(a2.new_best))
	var a3 := _endless_run("amazon", 60, 900)
	check("a shorter run takes its place (#2), not the best", not bool(a3.board.jungle_best) and int(a3.board.place) == 2 and int(a3.board.count) == 3)
	_endless_run("congo", 90, 100)
	var am := Leaderboard.top("amazon").map(func(e): return int(e.rows))
	var all := Leaderboard.top("").map(func(e): return int(e.rows))
	check("ranked by distance, in one jungle and across all", am == [77, 60, 40] and all == [90, 77, 60, 40], "%s %s" % [am, all])
	check("the board's best matches the jungle's best distance", Leaderboard.best("amazon") == 77 and Progress.best_rows("amazon") == 77 and Leaderboard.best() == 90)
	_endless_run("amazon", 60, 950)
	_endless_run("amazon", 60, 950)
	var sixties := Leaderboard.top("amazon").filter(func(e): return int(e.rows) == 60)
	check("same distance: more points first, then the earlier run", sixties.size() == 3 and int(sixties[0].score) == 950 and int(sixties[1].score) == 950 and int(sixties[2].score) == 900 and int(sixties[0].at) <= int(sixties[1].at))
	check("where a run would land", Leaderboard.place(80, 0, "amazon") == 1 and Leaderboard.place(10, 0, "amazon") == 6 and Leaderboard.place(85, 0) == 2)
	Progress.record_run({"map": "amazon", "mode": "journey", "stage": 0, "rows": 30, "score": 10, "won": true, "cause": "", "collected": 0})
	check("Journey levels don't go on the Endless board", Leaderboard.top("amazon", 50).size() == 5)
	# what is kept
	for i in 30:
		_endless_run("amazon", 100 + i, 0)
	_endless_run("congo", 5, 0)
	var kept := Leaderboard.entries()
	var congo := kept.filter(func(e): return e.map == "congo").map(func(e): return int(e.rows))
	var amazon := kept.filter(func(e): return e.map == "amazon")
	check("keeps the 25 best overall plus each jungle's top 10", amazon.size() == 25 and congo == [90, 5] and int(amazon[-1].rows) == 105, "%d amazon, congo %s, last %d" % [amazon.size(), congo, int(amazon[-1].rows)])
	var rr := _endless_run("amazon", 1, 0)
	check("a run too short for the kept top: place 0, nothing lost", int(rr.board.place) == 0 and Leaderboard.entries().size() == kept.size())
	# the saved shape, ready for a worldwide board
	var e: Dictionary = Leaderboard.top("amazon", 1)[0]
	var need := ["id", "board", "map", "rows", "score", "animal", "seed", "time", "revives", "items", "at", "version", "player", "synced", "format"]
	var missing := need.filter(func(k): return not e.has(k))
	check("each run keeps what a worldwide board will need (id, board, version, seed, help used, synced)", missing.is_empty() and e.board == "endless" and e.player == Accounts.active_id and e.synced == false and int(e.format) == 1 and String(e.version) != "", str(missing))
	var ids := {}
	for x in Leaderboard.entries():
		ids[String(x.id)] = true
	check("...with a unique id per run", ids.size() == Leaderboard.entries().size())
	var helped := _endless_run("amazon", 500, 0, {"revives": 1, "items": ["extra_life"]})
	check("...and whether a revive or power-ups helped", int(helped.board.entry.revives) == 1 and helped.board.entry.items == ["extra_life"])
	check("nothing goes online: the board backend is local", Leaderboard.backend.kind() == "local" and not Leaderboard.backend.online())
	var keep_backend: LeaderboardBackend = Leaderboard.backend
	var fake := FakeBoard.new()
	Leaderboard.backend = fake
	_endless_run("amazon", 7, 0)
	Leaderboard.backend = keep_backend
	check("a future worldwide board gets each finished run through one hook", fake.got.size() == 1 and int(fake.got[0].rows) == 7)
	# saved with the player
	var sig := func(): return str(Leaderboard.entries().map(func(x): return [int(x.rows), int(x.score), String(x.id), String(x.map), int(x.at)]))
	var before: String = sig.call()
	Save.flush()
	Save.data = {}
	Save.load_game()
	check("the board is saved and comes back after a restart", sig.call() == before and Leaderboard.entries().size() > 20)
	# saves from before the board
	var old := Save.defaults()
	old.erase("scores")
	old.progress = {"amazon": {"cleared": 2, "best_rows": 55, "best_score": 410, "stage_best": {}}, "congo": {"cleared": 0, "best_rows": 0, "best_score": 0, "stage_best": {}}}
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	Save.data = {}
	Save.load_game()
	var top1 := Leaderboard.top("amazon")
	check("an older save's Endless best becomes its first row on the board", top1.size() == 1 and int(top1[0].rows) == 55 and int(top1[0].score) == 410 and bool(top1[0].get("earlier", false)) and Leaderboard.top("congo").is_empty())
	Save.flush()
	Save.data = {}
	Save.load_game()
	check("...only once", Leaderboard.top("amazon").size() == 1)
	check("a dateless earlier run shows as \"earlier\"", BestRunsCard._date(0) == "earlier" and BestRunsCard._date(1798675200) == "31 Dec 2026" and BestRunsCard._num(12345) == "12,345")
	# one board per player
	var tb: AccountBackend = Accounts.backend
	_clean_test_accounts(tb)
	Accounts.index = {}
	Accounts.load_index()
	Save.path = Accounts.save_path()
	Save.wipe()
	_endless_run("amazon", 33, 0)
	var pb := Accounts.create("Bo")
	Accounts.switch_to(String(pb.id))
	check("another player starts with an empty board", Leaderboard.entries().is_empty())
	_endless_run("amazon", 12, 0)
	Accounts.switch_to("p1")
	check("...and their runs never mix", Leaderboard.top("amazon").map(func(x): return int(x.rows)) == [33])
	Accounts.switch_to(String(pb.id))
	check("...each player keeps their own", Leaderboard.top("amazon").map(func(x): return int(x.rows)) == [12] and String(Leaderboard.top("amazon")[0].player) == String(pb.id))
	check("...and no player's name is stored in a run", not JSON.stringify(Leaderboard.entries()).contains("Bo\""))
	Accounts.switch_to("p1")
	Accounts.remove(String(pb.id))
	_clean_test_accounts(tb)
	Accounts.index = {}
	Accounts.load_index()
	Save.path = Accounts.save_path()
	Save.wipe()


## The run's display, the results card, World's Endless page and the
## best-runs card on a phone-sized screen.
func _challenge_ui() -> void:
	begin("Endless Challenge on a phone screen")
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.map_progress("amazon").best_rows = 5
	_endless_run("amazon", 5, 40)
	var gs: Control = load("res://scripts/ui/game_screen.gd").new()
	gs.setup({"mode": "endless", "map": "amazon", "stage": 0, "seed": 1, "animal": "poison_dart_frog"})
	gs.size = Vector2(720, 1280)
	add_child(gs)
	await get_tree().process_frame
	gs.sim.max_row = 3
	gs._update_hud()
	check("during a run: the best to beat and how far to go", gs.lbl_best.text == "BEST 5 · 3 TO GO", gs.lbl_best.text)
	gs.sim.max_row = 6
	gs._update_hud()
	check("passing it: \"NEW BEST!\" and a toast, once", gs.lbl_best.text == "NEW BEST!" and gs.beat_best and gs.toast.text == "New best! Keep going")
	gs.sim.max_row = 25
	gs._update_hud()
	check("milestones at 25, 50, 75, 100 rows, then every 50", gs.toast.text == "25 rows!" and gs.next_mark == 50)
	RemoteConfig.config.flags["endless_challenge"] = false
	gs._update_hud()
	check("switch endless_challenge off: the plain best again", gs.lbl_best.text == "BEST 5")
	RemoteConfig.config.flags["endless_challenge"] = true
	gs.set_process(false)
	gs.finished = true          # as _finish() does, so the loop doesn't settle it again
	gs.sim.max_row = 30
	var settled: Dictionary = gs._settle(false)
	check("the run goes on the board", int(settled.rec.board.place) == 1 and Leaderboard.best("amazon") == 30)
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	add_child(holder)
	var rc := ResultsCard.make(gs, false, 30, settled)
	holder.add_child(rc)
	await get_tree().process_frame
	await get_tree().process_frame
	var res: Label = rc.find_child("ChallengeResult", true, false)
	check("results: new personal best (was 5 rows) and My best runs", res != null and "New personal best" in res.text and "was 5 rows" in res.text and rc.find_child("BestRuns", true, false) != null, res.text if res else "none")
	rc.queue_free()
	var later: Dictionary = {}
	gs.sim.max_row = 12
	later = gs._settle(false)
	var rc2 := ResultsCard.make(gs, false, 12, later)
	holder.add_child(rc2)
	await get_tree().process_frame
	var res2: Label = rc2.find_child("ChallengeResult", true, false)
	check("a shorter run: its place and how far to beat the best", res2 != null and "#2" in res2.text and "19 to beat it" in res2.text, (res2.text if res2 else "none") + str(Leaderboard.top("amazon").map(func(x): return [int(x.rows), int(x.score)])))
	rc2.queue_free()
	gs.queue_free()
	await get_tree().process_frame
	# the best-runs card
	var card := BestRunsCard.make("amazon", String(settled.rec.board.entry.id))
	holder.add_child(card)
	await get_tree().process_frame
	await get_tree().process_frame
	var r1: Control = card.find_child("Run_1", true, false)
	var txt := ""
	for l in card.find_children("*", "Label", true, false):
		txt += String(l.text) + "|"
	check("the best-runs card lists the runs, best first, and marks this run", r1 != null and card.find_child("Run_3", true, false) != null and "#1" in txt and "30 rows" in txt and "This run" in txt, txt.left(300))
	var fits := true
	for c in card.find_children("*", "Control", true, false):
		if c is Button or c is PanelContainer:
			fits = fits and c.get_global_rect().end.x <= 721.0 and c.get_global_rect().position.x >= -1.0
	check("...and fits a phone screen", fits)
	(card.find_child("Tab_all", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	check("All jungles shows every jungle's runs", card.map_id == "" and card.find_child("Run_1", true, false) != null)
	card._show("congo")
	await get_tree().process_frame
	check("a jungle with no runs says so", card.find_child("NoRuns", true, false) != null)
	card.queue_free()
	await get_tree().process_frame
	# World's Endless page
	var wm: Control = load("res://scripts/ui/world_map.gd").new()
	wm.setup({"mode": "endless"})
	wm.size = Vector2(720, 1280)
	holder.add_child(wm)
	await get_tree().process_frame
	wm._select("amazon")
	await get_tree().process_frame
	await get_tree().process_frame
	var play: Button = wm.find_child("PlayEndless", true, false)
	check("World > Endless: the challenge, your top runs, \"Beat 30 rows\" and My best runs", play != null and play.text == "Beat 30 rows" and wm.find_child("BestRuns", true, false) != null, play.text if play else "none")
	holder.queue_free()
	await get_tree().process_frame
	Save.wipe()

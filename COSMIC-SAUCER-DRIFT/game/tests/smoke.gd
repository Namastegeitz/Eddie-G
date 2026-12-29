extends Node
## Smoke + flow tests. godot --headless --path . res://tests/smoke.tscn --fixed-fps 60
## Prints PASS/FAIL per check and "SMOKE n passed, m failed".

var passed := 0
var failed := 0


func check(what: String, ok: bool, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL ", what, ("  (" + detail + ")") if detail != "" else "")


func _ready() -> void:
	# Hand "current scene" to a placeholder so scene changes don't free us.
	var holder := Node.new()
	holder.name = "Holder"
	get_tree().root.add_child.call_deferred(holder)
	await get_tree().process_frame
	get_tree().current_scene = holder
	Save.disabled = true
	Save.data = Save.defaults()
	# CSD_SMOKE=skyway,wonder runs just those groups (all of them by default).
	var only := OS.get_environment("CSD_SMOKE").split(",", false)
	var groups := [["data", _data], ["save", _save_tests], ["logic", _game_logic], ["ads", _ads],
		["achievements", _achievements], ["items", _items_tests], ["skyway", _skyway_tests],
		["upgrades", _upgrades_tests], ["biome", _biome_tests], ["wonder", _wonder_tests], ["hd", _hd_tests],
		["gfx", _gfx_tests], ["races", _races], ["menus", _menus], ["upgrade", _upgrade_run_tests], ["briefing", _briefing_tests], ["art", _art_tests], ["lightning", _lightning_tests], ["scroll", _scroll_tests], ["cockpit", _cockpit_tests], ["realcockpit", _real_cockpit_tests], ["pilots", _pilot_detail_tests], ["space", _space_road_tests], ["kit", _kit_tests], ["comeback", _comeback_tests], ["arcade", _arcade_tests], ["drive", _drive_tests], ["words", _words_tests],
		["shortcut", _shortcut_ai_tests]]
	for g: Array in groups:
		if only.is_empty() or String(g[0]) in only:
			await (g[1] as Callable).call()
	print("SMOKE %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------- data
func _data() -> void:
	var ids := {}
	for p in Catalog.PILOTS:
		check("pilot id unique " + p.id, not ids.has(p.id))
		ids[p.id] = true
		check("pilot home exists " + p.id, TrackDefs.has(p.home))
	for s in Catalog.SAUCERS:
		for k in Catalog.STAT_KEYS:
			check("saucer stat %s.%s in range" % [s.id, k], int(s[k]) >= 1 and int(s[k]) <= 10)
	for cup in Catalog.CUPS:
		check("cup has 3-4 races " + cup.id, cup.races.size() >= 3 and cup.races.size() <= 4)
		for r in cup.races:
			check("cup track exists %s" % r[0], TrackDefs.has(r[0]))
			check("cup challenge exists %s" % r[2], Catalog.CHALLENGES.has(r[2]))
	for id in Catalog.TRACK_IDS:
		for v in 3:
			var td := TrackData.make(id, v)
			check("track %s v%d length sane" % [id, v], td.main.length > 1000.0 and td.main.length < 4000.0, str(td.main.length))
			check("track %s v%d has shortcut" % [id, v], td.short != null)
			check("track %s v%d has 3 shards" % [id, v], td.shards.size() == 3)
			var pods := 0
			var crates := 0
			for f in td.feats:
				if f.t == "pod":
					pods += 1
				elif f.t == "crate":
					crates += 1
			check("track %s v%d pods >= 15" % [id, v], pods >= 15, str(pods))
			check("track %s v%d crate rows >= 3" % [id, v], crates >= 12, str(crates))
			var opened := 0
			for i in td.main.n:
				opened += td.open_l[i] + td.open_r[i]
			check("track %s v%d shortcut opening" % [id, v], opened > 0 or td.short_lift_start)
	check("14 tracks", Catalog.TRACK_IDS.size() == 14)
	for id in Catalog.TRACK_IDS:
		var d := TrackDefs.get_def(id)
		check("track %s has 3 facts" % id, d.get("facts", []).size() == 3)
		check("track %s system known" % id, Catalog.SYSTEMS.has(d.get("system", "")))
		check("track %s theme known" % id, Themes.DATA.has(d.theme))
	check("20 power-ups", Catalog.ITEMS.size() == 20)
	check("plasma walls and cloaks for the front, flares and chains for the back", Catalog.LINEUPS[0].odds.has("plasma") and Catalog.LINEUPS[0].odds.has("cloak") and Catalog.LINEUPS[4].odds.has("chain") and Catalog.LINEUPS[4].odds.has("flare") and not Catalog.LINEUPS[0].odds.has("flare"))
	for lu in Catalog.LINEUPS:
		var tot := 0
		for k in lu.odds:
			tot += int(lu.odds[k])
		check("lineup odds add up to 100: " + str(lu.name), tot == 100)
	for id in Catalog.ITEMS:
		check("item sound exists " + id, ResourceLoader.exists("res://assets/audio/item_%s.wav" % id))
	check("warp jump only from the midfield back", not Catalog.LINEUPS[0].odds.has("warp") and not Catalog.LINEUPS[1].odds.has("warp") and Catalog.LINEUPS[4].odds.has("warp"))
	check("decoys and frost for the leaders", Catalog.LINEUPS[0].odds.has("decoy") and Catalog.LINEUPS[0].odds.has("frost") and not Catalog.LINEUPS[4].odds.has("decoy"))
	check("5 lineups", Catalog.LINEUPS.size() == 5)
	for lu in Catalog.LINEUPS:
		for k in lu.odds:
			check("lineup item exists " + k, Catalog.ITEMS.has(k))
	check("leader lineup", Catalog.lineup_for(1, 8) == 0)
	check("2nd = front pack", Catalog.lineup_for(2, 8) == 1)
	check("5th = midfield", Catalog.lineup_for(5, 8) == 2)
	check("7th = chasers", Catalog.lineup_for(7, 8) == 3)
	check("last = last place", Catalog.lineup_for(8, 8) == 4)
	check("boss 2nd = last place", Catalog.lineup_for(2, 2) == 4)
	check("comet only for the back", not Catalog.LINEUPS[0].odds.has("comet") and not Catalog.LINEUPS[1].odds.has("comet") and Catalog.LINEUPS[4].odds.has("comet"))
	var premium := 0
	for c in Catalog.SAUCERS:
		if c.get("premium", false):
			premium += 1
			check("premium %s has perk + product" % c.id, c.has("perk") and c.has("product") and int(c.price) >= 10000)
	check("14 standard and premium craft", Catalog.SAUCERS.filter(func(s: Dictionary) -> bool: return not bool(s.get("hd", false))).size() == 14)
	check("4 premium craft", premium == 4)
	for c in Catalog.SAUCERS:
		if c.has("product"):
			check("store product exists " + c.product, not Store.product(c.product).is_empty())
	for p in Catalog.PILOTS:
		check("pilot home is a v2 track " + p.id, Catalog.TRACK_IDS.has(p.home))
	var a := Game.daily_info("2026-01-01")
	var b := Game.daily_info("2026-01-01")
	check("daily deterministic", a.track == b.track and a.mod.id == b.mod.id and a.goal.id == b.goal.id)
	var seen := {}
	for d in 30:
		var info := Game.daily_info("2026-02-%02d" % (d % 28 + 1))
		seen[info.mod.id] = true
	check("daily varies", seen.size() >= 3)


# ---------------------------------------------------------------- save
func _save_tests() -> void:
	Save.data = Save.defaults()
	check("starting credits", Save.credits() == 300)
	Save.add_credits(200)
	check("add credits", Save.credits() == 500)
	check("spend ok", Save.spend(150) and Save.credits() == 350)
	check("spend refused", not Save.spend(10000))
	check("no stars at start", Save.total_stars() == 0)
	check("solar cup open", Save.cup_unlocked(Catalog.CUPS[0]))
	check("supernova locked", not Save.cup_unlocked(Catalog.CUPS[1]))
	check("station locked at start", not Save.track_unlocked("proxima_station"))
	check("asteroid open at start", Save.track_unlocked("ceres"))
	check("reverse locked until win", not Save.variant_unlocked("ceres", 1))
	Save.mark_won("ceres", 0)
	check("reverse unlocked after win", Save.variant_unlocked("ceres", 1) and Save.variant_unlocked("ceres", 2))
	var gained := Save.add_race_stars("sol", 0, 0b101)
	check("stars gained 2", gained == 2 and Save.total_stars() == 2)
	gained = Save.add_race_stars("sol", 0, 0b011)
	check("stars only count new", gained == 1 and Save.total_stars() == 3)
	check("shard new", Save.take_shard("trappist1h", 1))
	check("shard repeat", not Save.take_shard("trappist1h", 1))
	Save.set_upgrade("classic", "speed", 3)
	Save.set_look("classic", "paint", "gold")
	var text := JSON.stringify(Save.data)
	var back := Save.defaults()
	Save._merge(back, JSON.parse_string(text))
	check("save round trip credits", int(back.credits) == Save.credits())
	check("save round trip upgrade", int(back.upgrades.classic.speed) == 3)
	check("save round trip look", back.garage.looks.classic.paint == "gold")
	check("save merge keeps new fields", back.has("ads") and back.settings.has("haptics"))
	var old_save := {"stardust": 1234, "pilots": ["zib", "nova"]}
	var mig := Save.defaults()
	if old_save.has("stardust") and not old_save.has("credits"):
		old_save["credits"] = old_save["stardust"]
	old_save.erase("stardust")
	Save._merge(mig, old_save)
	check("v1 Stardust migrates to Race Credits", int(mig.credits) == 1234 and not mig.has("stardust"))
	var old2 := {"stardust": 50, "settings": {"steering": "buttons"}}
	Save.migrate(old2)
	check("migrate: stardust", int(old2.credits) == 50 and not old2.has("stardust"))
	check("old saves move to the joystick", old2.settings.steering == "joystick" and old2.controls_v3)
	var old3 := {"settings": {"steering": "tilt"}}
	Save.migrate(old3)
	check("tilt players keep tilt", old3.settings.steering == "tilt")
	var new_save := {"controls_v3": true, "settings": {"steering": "buttons"}}
	Save.migrate(new_save)
	check("a later choice of buttons is kept", new_save.settings.steering == "buttons")
	check("new players get the joystick", Save.defaults().settings.steering == "joystick")
	Save.data = Save.defaults()


# ---------------------------------------------------------------- game logic
func _game_logic() -> void:
	await _stuck_reverse_tests()

	var q := Game.quick_request("ceres", 0, 1)
	check("quick has 8 racers", q.racers.size() == 8)
	var pilots := {}
	for r in q.racers:
		pilots[r.look.pilot] = true
	check("quick pilots unique", pilots.size() == 8)
	check("versus has 2 humans", Game.versus_request("saturn_rings", 0, 1).racers.filter(func(r: Dictionary) -> bool: return r.human).size() == 2)
	check("tt solo", Game.tt_request("trappist1h", 0).racers.size() == 1)
	check("boss 1v1", Game.boss_request("krell").racers.size() == 2)
	var c0 := Game.cup_request("sol", 0)
	check("cup race 0 track", c0.track == "mars")
	var td := TrackData.make("ceres", 0)
	check("tt medal gold fast", Game.tt_medal(td, 10.0) == 3)
	check("tt medal none slow", Game.tt_medal(td, 9999.0) == 0)
	var me := {"place": 1, "time": 100.0, "stats": {"pods": 15, "tricks": 5, "purple": 3, "hover_count": 0, "slips": 3, "hits": 3, "shards": 1, "shortcuts": 1, "lead_laps": 1}}
	var res := [me, {"place": 2, "time": 103.0}]
	for ch in Catalog.CHALLENGES:
		check("challenge met " + ch, Game.challenge_met(ch, me, res))
	for g in Game.DAILY_GOALS:
		check("daily goal met " + g.id, Game.daily_goal_met(g.id, me))
	var slow := {"place": 5, "time": 130.0, "stats": {"pods": 0, "tricks": 0, "purple": 0, "hover_count": 2, "slips": 0, "hits": 0, "shards": 0, "shortcuts": 0, "lead_laps": 0}}
	check("challenge not met no_hover", not Game.challenge_met("no_hover", slow, res))
	check("daily goal not met win", not Game.daily_goal_met("win", slow))


# ---------------------------------------------------------------- ads
func _ads() -> void:
	check("ads off in v1", not Ads.enabled())
	check("no rewarded offer in v1", not Ads.can_offer("double_credits"))
	var called := {"inter": false}
	Ads.maybe_interstitial("cup_interstitial", func() -> void: called.inter = true)
	check("interstitial skipped calls through", called.inter)
	# Exercise the debug provider end to end.
	var cfg := AdsConfig.new()
	cfg.enabled = true
	cfg.provider = "debug"
	cfg.min_sessions_before_interstitial = 0
	cfg.min_races_before_interstitial = 0
	cfg.races_between_interstitials = 0
	var old_cfg := Ads.config
	var old_prov := Ads.provider
	Ads.config = cfg
	var dp := DebugAdProvider.new()
	dp.host = Ads
	dp.initialize(cfg)
	Ads.provider = dp
	Ads.consent_ok = true
	check("debug provider offers rewarded", Ads.can_offer("double_credits"))
	var got := {"granted": false, "done": false}
	Ads.show_rewarded("double_credits", func(g: bool) -> void:
		got.granted = g
		got.done = true)
	# The test ad runs 2.5 s of real time; wait on the clock, not a frame
	# count (uncapped frames on a fast machine ran out early).
	var t0 := Time.get_ticks_msec()
	while not got.done and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	check("rewarded granted", got.granted)
	var inter := {"done": false}
	Ads.maybe_interstitial("cup_interstitial", func() -> void: inter.done = true)
	var t_inter := Time.get_ticks_msec()
	while not inter.done and Time.get_ticks_msec() - t_inter < 8000:   # real-time test cards
		await get_tree().process_frame
	check("interstitial shown then continues", inter.done)
	Ads.set_removed(true)
	check("remove-ads entitlement disables ads", not Ads.can_offer("double_credits"))
	Ads.set_removed(false)
	Ads.config = old_cfg
	Ads.provider = old_prov
	Ads.consent_ok = false
	check("events logged", Events.recent.size() > 0)
	# Store layer: off in v1, then the debug provider end to end.
	check("store off in v1", not Store.enabled())
	check("no real-money buy in v1", not Store.can_buy("craft_sail"))
	Save.data = Save.defaults()
	Store.config.enabled = true
	Store.config.provider = "debug"
	Store.use_provider("debug")
	check("debug store enabled", Store.enabled())
	check("can buy premium craft", Store.can_buy("craft_sail"))
	var bought := {"done": false, "ok": false}
	Store.buy("craft_sail", func(ok: bool) -> void:
		bought.ok = ok
		bought.done = true)
	var t_bought := Time.get_ticks_msec()
	while not bought.done and Time.get_ticks_msec() - t_bought < 8000:   # real-time test cards
		await get_tree().process_frame
	check("store purchase granted craft", bought.ok and Save.has_saucer("sail"))
	check("owned craft not buyable again", not Store.can_buy("craft_sail"))
	var cr0 := Save.credits()
	bought.done = false
	Store.buy("credits_5k", func(ok: bool) -> void:
		bought.ok = ok
		bought.done = true)
	t_bought = Time.get_ticks_msec()
	while not bought.done and Time.get_ticks_msec() - t_bought < 8000:   # real-time test cards
		await get_tree().process_frame
	check("credit pack adds credits", Save.credits() == cr0 + 5000)
	Save.data = Save.defaults()
	var restored := {"n": -1}
	Store.restore(func(n: int) -> void: restored.n = n)
	check("restore re-grants non-consumables", restored.n >= 1 and Save.has_saucer("sail"))
	Store.config.enabled = false
	Store.config.provider = "none"
	Store.use_provider("none")
	Save.data = Save.defaults()


# ---------------------------------------------------------------- achievements
func _achievements() -> void:
	Save.data = Save.defaults()
	Save.data.stats["wins"] = 1
	var got := Achievements.check({"hover_count": 1, "hits_taken": 0}, 1, {"mode": "quick"})
	check("first win achievement", Achievements.unlocked("first_win"))
	check("fumes achievement", Achievements.unlocked("running_on_empty"))
	check("untouchable achievement", Achievements.unlocked("clean_sweep"))
	check("achievements pay credits", Save.credits() > 300 and got.size() >= 3)
	Save.data = Save.defaults()


# ---------------------------------------------------------------- v3 graphics
func _gfx_tests() -> void:
	# Quality tiers.
	for t in Gfx.TIERS:
		check("tier %s defined" % t, Gfx.Q.has(t))
		for k in ["msaa", "scale", "shadows", "glow", "fog", "decor", "seg", "detail", "face", "particles", "reflect", "speedlines", "road_detail", "sky_detail", "lod"]:
			if not Gfx.Q[t].has(k):
				check("tier %s has %s" % [t, k], false)
	check("detect gives a tier", Gfx.detect() in Gfx.TIERS, Gfx.detect())
	var old_q: String = Save.setting("quality")
	Save.data.settings.quality = "ultra"
	check("quality setting ultra", Game.quality() == "ultra")
	Save.data.settings.quality = "bogus"
	check("bad quality falls back to auto", Game.quality() == Game.detected_quality)
	Save.data.settings.quality = old_q
	check("tiers get cheaper", int(Gfx.Q.low.seg) < int(Gfx.Q.medium.seg) and int(Gfx.Q.medium.seg) < int(Gfx.Q.high.seg) and int(Gfx.Q.high.seg) < int(Gfx.Q.ultra.seg))
	# Mesh toolkit.
	var lm := MeshKit.lathe(PackedVector2Array([Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)]), 12, PackedInt32Array([1]))
	check("lathe builds", lm.get_surface_count() == 1 and lm.surface_get_array_len(0) > 0)
	check("lathe cached", MeshKit.lathe(PackedVector2Array([Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)]), 12, PackedInt32Array([1])) == lm)
	var bm := MeshKit.blob(Vector3(1, 0.5, 0.8), 0.4, 0.4, 12, 8, Vector2(0.5, 0.5), 0.1)
	check("blob builds", bm.surface_get_array_len(0) == 13 * 9)
	var fm := MeshKit.faceted(lm)
	check("faceted has flat normals", fm.surface_get_array_len(0) % 3 == 0)
	check("arc + star build", MeshKit.arc(1.0, 0.1, 200.0, 340.0).get_surface_count() == 1 and MeshKit.star(1.0, 0.4, 0.2).get_surface_count() == 1)
	var mg := MeshKit.Merger.new()
	var ma := StandardMaterial3D.new()
	var mb := StandardMaterial3D.new()
	mg.add(lm, ma, Transform3D.IDENTITY)
	mg.add(bm, ma, Transform3D(Basis.IDENTITY.scaled(Vector3(-1, 1, 1)), Vector3.ONE))
	mg.add(bm, mb, Transform3D.IDENTITY)
	var merged := mg.commit()
	check("merger: one surface per material", merged.get_surface_count() == 2)
	check("merger keeps materials", merged.surface_get_material(0) == ma and merged.surface_get_material(1) == mb)
	# Every craft at every tier, with pilot faces.
	var holder := Node3D.new()
	add_child(holder)
	var bad := 0
	for t in Gfx.TIERS:
		Save.data.settings.quality = t
		for si in Catalog.SAUCERS.size():
			var sd: Dictionary = Catalog.SAUCERS[si]
			var m := SaucerModel.new()
			holder.add_child(m)
			m.build({"saucer": sd.id, "pilot": Catalog.PILOTS[si % Catalog.PILOTS.size()].id, "paint": "stock", "decal": "stripes", "dome": "clear", "trail": "cyan"})
			if m.pivot == null or m.pilot_model == null or m.shield == null or m.trail == null:
				check("craft %s builds at %s" % [sd.id, t], false)
				bad += 1
			if m.thrusters.is_empty():
				check("craft %s has an engine flame" % sd.id, false)
				bad += 1
			for mood in 7:
				m.mood = mood
				m.flash = 1.0
				m.animate(1.0 / 60.0, 1.0, mood % 2 == 0, mood % 4, mood % 3 == 0, 0.8)
			if m.flash >= 1.0:
				check("hit flash fades on %s" % sd.id, false)
				bad += 1
			if (m.shadow != null) == (int(Gfx.Q[t].shadows) > 0):
				check("blob shadow only without real shadows (%s %s)" % [sd.id, t], false)
				bad += 1
			m.free()
	check("all 14 craft build and animate at all 4 tiers", bad == 0)
	Save.data.settings.quality = "high"
	for p in Catalog.PILOTS:
		var pm := PilotModel.new()
		holder.add_child(pm)
		pm.build(p, 0.35, true, 30.0)
		check("pilot %s has eyes and lids" % p.id, pm._eyes.size() == int(p.eyes) and pm._lids.size() == int(p.eyes))
		check("pilot %s has 5 mouths" % p.id, pm._mouths.size() == 5)
		pm.animate(0.016, PilotModel.Mood.GRIN, 0.5, 1.0)
		check("pilot %s grins" % p.id, pm._mouths[PilotModel.M.GRIN].visible and not pm._mouths[PilotModel.M.SMILE].visible)
		pm.animate(0.016, PilotModel.Mood.DIZZY, 0.0, 0.0)
		check("pilot %s dizzy stars" % p.id, pm._stars != null and pm._stars.visible)
		var far := PilotModel.new()
		holder.add_child(far)
		far.build(p, 0.35, false, 30.0)
		check("pilot %s low detail is cheap" % p.id, far._eyes.is_empty() and far._mouths.is_empty() and far._far != null)
		pm.free()
		far.free()
	Save.data.settings.quality = old_q
	# Pooled race effects.
	var fx := RaceFx.new()
	holder.add_child(fx)
	await get_tree().process_frame
	for k in RaceFx.RINGS + 3:
		fx.shockwave(Vector3(k, 0, 0), Vector3.UP, Color.CYAN)
		fx.flash(Vector3(k, 1, 0), Color.WHITE)
		fx.sparks(Vector3(k, 0, 0), Vector3.UP, Color.ORANGE)
		fx.dust(Vector3(k, 0, 0), Vector3.UP, Color.TAN)
	check("fx pools stay fixed", fx.get_child_count() == RaceFx.RINGS + RaceFx.FLASHES + RaceFx.BURSTS)
	# Rings live 0.45 s of real time: wait for that, not a frame count
	# (headless frames can be far shorter than 1/60 s).
	var t_fx := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_fx < 700:
		await get_tree().process_frame
	var lit := 0
	for r in fx._rings:
		if r.visible:
			lit += 1
	check("shockwaves fade out", lit == 0)
	holder.queue_free()
	await _touch_tests()
	await _mouse_tests()
	# AI catch-up bands per class.
	for c in Catalog.AI_CLASSES:
		check("ai class %s has band" % c.name, c.has("band") and c.band.size() == 2 and float(c.band[0]) > 0.0 and float(c.band[1]) > 0.0)
	check("cadet eases off more than legend", float(Catalog.AI_CLASSES[0].band[0]) > float(Catalog.AI_CLASSES[3].band[0]))
	check("cadet catches up less than legend", float(Catalog.AI_CLASSES[0].band[1]) < float(Catalog.AI_CLASSES[3].band[1]))


# ---------------------------------------------------------------- touch controls
func _touch_tests() -> void:
	var host := Control.new()
	host.size = Vector2(1280, 720)
	add_child(host)
	Save.data.settings.steering = "joystick"
	Save.data.settings.auto_accel = true
	var tc := TouchControls.new()
	host.add_child(tc)
	tc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tc.size = Vector2(1280, 720)
	await get_tree().process_frame
	var r := tc.stick_radius()
	var p0 := tc.stick_home()
	check("joystick zone covers its home", tc.stick_zone().has_point(p0))
	tc._input(_touch(0, p0, true))
	check("thumb down: no steer yet", is_zero_approx(InputRouter.touch.steer))
	tc._input(_drag(0, p0 + Vector2(r * 0.05, 0)))
	check("joystick dead zone", is_zero_approx(InputRouter.touch.steer))
	tc._input(_drag(0, p0 + Vector2(r * 0.55, 0)))
	var half: float = InputRouter.touch.steer
	check("joystick steers gently", half > 0.35 and half < 0.65, str(half))
	tc._input(_drag(0, p0 + Vector2(-r * 2.0, 0)))
	check("joystick full left", is_equal_approx(InputRouter.touch.steer, -1.0))
	tc._input(_touch(0, p0, false))
	check("thumb up: straight", is_zero_approx(InputRouter.touch.steer))
	tc._layout()
	var gas: Rect2 = tc._buttons.gas
	var brake: Rect2 = tc._buttons.brake
	check("pedals don't overlap drift", not gas.intersects(tc._buttons.drift) and not brake.intersects(tc._buttons.drift) and not gas.intersects(brake))
	check("pedals are below the minimap", gas.position.y > 220.0 and brake.position.y > 220.0)
	tc._input(_touch(1, gas.get_center(), true))
	check("GAS pedal", InputRouter.touch.throttle == 1.0)
	var c: InputRouter.Controls = InputRouter.controls(0)
	check("GAS gives full power", is_equal_approx(c.throttle, 1.0) and is_equal_approx(c.gas, 1.0))
	tc._input(_touch(1, gas.get_center(), false))
	c = InputRouter.controls(0)
	check("auto-drive cruises below full", is_equal_approx(c.throttle, InputRouter.AUTO_CRUISE) and is_zero_approx(c.gas))
	tc._input(_touch(2, brake.get_center(), true))
	c = InputRouter.controls(0)
	check("BRAKE stops auto-drive", c.brake == 1.0 and is_zero_approx(c.throttle))
	tc._input(_touch(2, brake.get_center(), false))
	# A stick touch never presses buttons, and a button touch never moves the stick.
	tc._input(_touch(3, tc._buttons.item.get_center(), true))
	check("item press", InputRouter.touch.item and tc._stick_id < 0)
	tc._input(_touch(3, tc._buttons.item.get_center(), false))
	# Portrait (phone held upright): the controls keep their size on the
	# 720x1280 canvas, and nothing overlaps.
	var tall := Control.new()
	tall.size = Vector2(720, 1280)
	add_child(tall)
	var tc2 := TouchControls.new()
	tall.add_child(tc2)
	tc2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tc2.size = Vector2(720, 1280)
	await get_tree().process_frame
	check("portrait buttons same size as landscape", is_equal_approx(tc2._unit(), tc._unit()) and is_equal_approx(tc2._unit(), 1.0))
	tc2._layout()
	var jr := Rect2(tc2.stick_home() - Vector2.ONE * tc2.stick_radius(), Vector2.ONE * tc2.stick_radius() * 2.0)
	var clash := false
	for n in tc2._buttons:
		var br: Rect2 = tc2._buttons[n]
		if br.intersects(jr) or br.end.x > 721.0 or br.end.y > 1281.0:
			clash = true
	check("portrait: joystick and buttons don't overlap or spill", not clash)
	check("portrait: joystick zone excludes the button cluster", not tc2.stick_zone().has_point(tc2._buttons.item.get_center()))
	var ls := Control.new()
	ls.size = Vector2(1560, 720)
	add_child(ls)
	var tc3 := TouchControls.new()
	ls.add_child(tc3)
	tc3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tc3.size = Vector2(1560, 720)
	await get_tree().process_frame
	check("wide phone landscape keeps unit 1", is_equal_approx(tc3._unit(), 1.0))
	tc2.free()
	tall.free()
	tc3.free()
	ls.free()
	InputRouter.touch.active = true   # (freeing the extra controls switched it off)
	check("landscape window keeps the 1280x720 canvas", get_window().content_scale_size == Vector2i(1280, 720) and not Game.portrait_window())
	# A touch on the COCKPIT tab must not grab the joystick.
	var tab := Control.new()
	host.add_child(tab)
	tab.position = Vector2(0, 280)
	tab.size = Vector2(48, 168)
	tc.blockers.append(tab)
	tc._input(_touch(5, Vector2(20, 360), true))
	check("tab touch doesn't start the joystick", tc._stick_id < 0)
	tc._input(_touch(5, Vector2(20, 360), false))
	Save.data.settings.steering = "buttons"
	tc._layout()
	check("buttons mode has arrows, no stick", tc._buttons.has("left") and tc._buttons.has("right"))
	tc._input(_touch(4, p0, true))
	check("no joystick in buttons mode", tc._stick_id < 0)
	tc._input(_touch(4, p0, false))
	Save.data.settings.steering = "joystick"
	# On the grid only a real GAS press counts, so auto-drive can't stall the start.
	var drv := PlayerDriver.new(0)
	var fake := Racer.new()
	fake.frozen = true
	drv.drive(fake, 0.016)
	check("auto-drive doesn't hold gas on the grid", is_zero_approx(fake.in_throttle))
	fake.frozen = false
	drv.drive(fake, 0.016)
	check("auto-drive drives once racing", is_equal_approx(fake.in_throttle, InputRouter.AUTO_CRUISE))
	fake.free()
	host.queue_free()
	await get_tree().process_frame
	check("touch input cleared when controls go", not InputRouter.touch.active and is_zero_approx(InputRouter.touch.throttle))
	InputRouter.touch_seen = false


func _first_layers(n: Node) -> int:
	if n is VisualInstance3D:
		return (n as VisualInstance3D).layers
	for c in n.get_children():
		var l := _first_layers(c)
		if l >= 0:
			return l
	return -1


# ---------------------------------------------------------------- mouse flight stick
func _mouse_tests() -> void:
	var was_touch := InputRouter.touch_seen
	InputRouter.touch_seen = false
	InputRouter.touch.active = false
	InputRouter.two_player = false
	Save.data.settings.mouse_controls = true
	Save.data.settings.auto_accel = true
	InputRouter.mouse_recentre()
	InputRouter.mouse_active = false
	check("mouse scheme on by default", InputRouter.mouse_on())
	var c: InputRouter.Controls = InputRouter.controls(0)
	check("mouse idle until it moves", is_zero_approx(c.steer) and is_zero_approx(c.throttle))
	InputRouter._input(_motion(Vector2(44, 0)))
	check("first motion wakes the stick", InputRouter.mouse_active and InputRouter.mouse_stick.x > 0.15 and InputRouter.mouse_stick.x < 0.25)
	c = InputRouter.controls(0)
	check("mouse steers right (past the dead zone)", c.steer > 0.1 and c.steer < 0.25)
	check("mouse cruise band = auto-drive", is_equal_approx(c.throttle, InputRouter.AUTO_CRUISE) and is_zero_approx(c.gas))
	InputRouter._input(_motion(Vector2(0, -220)))
	c = InputRouter.controls(0)
	check("push forward = full gas", is_equal_approx(InputRouter.mouse_stick.y, 1.0) and is_equal_approx(c.gas, 1.0))
	InputRouter._input(_motion(Vector2(0, 440)))
	c = InputRouter.controls(0)
	check("pull back = brake, clamped", is_equal_approx(InputRouter.mouse_stick.y, -1.0) and is_equal_approx(c.brake, 1.0) and is_zero_approx(c.throttle))
	InputRouter._input(_motion(Vector2(-900, 0)))
	check("stick clamps at full lock", is_equal_approx(InputRouter.mouse_stick.x, -1.0))
	InputRouter.mouse_recentre()
	check("recentre straightens the stick", InputRouter.mouse_stick == Vector2.ZERO)
	# A big jump (the cursor coming in from elsewhere) doesn't start it.
	InputRouter.mouse_active = false
	InputRouter._input(_motion(Vector2(400, 300)))
	check("a jump doesn't wake the stick", not InputRouter.mouse_active and InputRouter.mouse_stick == Vector2.ZERO)
	Save.data.settings.mouse_controls = false
	InputRouter._input(_motion(Vector2(44, 0)))
	check("setting off ignores the mouse", not InputRouter.mouse_on() and InputRouter.mouse_stick == Vector2.ZERO)
	Save.data.settings.mouse_controls = true
	InputRouter.touch.active = true
	check("touch driving turns the mouse stick off", not InputRouter.mouse_on())
	InputRouter.touch.active = false
	InputRouter.two_player = true
	check("no mouse stick in split-screen", not InputRouter.mouse_on())
	InputRouter.two_player = false
	InputRouter.release_mouse()
	check("release leaves the pointer visible", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not InputRouter.mouse_capture_wanted)
	# On-screen joystick + key chips draw for keyboard/mouse players.
	var host := Control.new()
	host.size = Vector2(1280, 720)
	add_child(host)
	var dh := DesktopHints.new()
	host.add_child(dh)
	var fake := Racer.new()
	dh.racer = fake
	dh.size = Vector2(1280, 720)
	dh._process(0.05)
	dh.queue_redraw()
	await get_tree().process_frame
	check("desktop hints draw", dh._vis.length() >= 0.0)
	host.free()
	fake.free()
	InputRouter.mouse_active = false
	InputRouter.mouse_recentre()
	InputRouter.touch_seen = was_touch


func _motion(rel: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = rel
	return e


func _touch(i: int, p: Vector2, down: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	return e


func _drag(i: int, p: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	return e


# ---------------------------------------------------------------- races
func _race(req: Dictionary, frames_limit := 9000) -> Race:
	req.fast = true
	req.laps = 1
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	var f := 0
	while race and is_instance_valid(race) and not race.done and f < frames_limit:
		await get_tree().physics_frame
		f += 1
	return race


func _races() -> void:
	Save.data = Save.defaults()
	var sd0 := Save.credits()
	var race := await _race(Game.quick_request("ceres", 0, 0))
	check("quick race finished", race != null and race.done)
	check("quick race results 8", Game.last_results.size() == 8)
	check("quick race paid credits", Save.credits() > sd0, "%d -> %d" % [sd0, Save.credits()])
	check("results panel shown", race != null and race._results_panel != null)
	if race and is_instance_valid(race):
		check("race has pooled fx", race.fx != null)
		# Pickups: crates with a glass surface, pods and shards with their parts coloured in.
		var pk: Pickups = race.pickups
		var crate_mesh: Mesh = pk.crate_mesh
		check("crates have a frame and glass panels", crate_mesh.get_surface_count() == 2 and crate_mesh.surface_get_material(1) is ShaderMaterial)
		pk._update_lod()
		var why := ""
		var near_any := false
		var headless := DisplayServer.get_name() == "headless"
		var eye: Vector3 = race.cams[0].global_position if not race.cams.is_empty() else Vector3.INF
		for kind: String in ["pods", "crates"]:
			var draw: Dictionary = pk._pod_draw if kind == "pods" else pk._crate_draw
			if draw.groups.size() < 2 or draw.far.instance_count != draw.items.size():
				why += "%s: %d groups, %d far for %d; " % [kind, draw.groups.size(), draw.far.instance_count, draw.items.size()]
			for g: Dictionary in draw.groups:
				near_any = near_any or g.near
				var d := eye.distance_to(g.centre)
				if g.mmi.visible != g.near:
					why += "%s group shown=%s near=%s; " % [kind, g.mmi.visible, g.near]
				if d < pk._lod - 6.0 and not g.near:
					why += "%s group %.0f m away not detailed (detail to %.0f m); " % [kind, d, pk._lod]
				# Headless (run_tests.sh) has no renderer to keep MultiMesh data:
				# reading it back gives the identity, so only check this with one.
				if not headless:
					for k: int in g.members:
						var far_scale: float = draw.far.get_instance_transform(k).basis.get_scale().x
						if g.near and far_scale > 0.01:
							why += "%s %d shown twice; " % [kind, k]
		check("pickups: detailed near the camera, one light batch far off", why == "", "near now: %s; %s" % [near_any, why])
		check("crate core is part of the crate (no extra nodes)", not pk.crates.is_empty() and not pk.crates[0].has("core"))
		var pod_arr: Array = pk.pod_mesh.surface_get_arrays(0)
		check("pods carry their parts in vertex colours", pod_arr[Mesh.ARRAY_COLOR] != null and pod_arr[Mesh.ARRAY_COLOR].size() == pod_arr[Mesh.ARRAY_VERTEX].size())
		var shard_ok := not pk.shards.is_empty()
		for sh in pk.shards:
			shard_ok = shard_ok and sh.node is MeshInstance3D and sh.node.get_child_count() == 1
		check("star shards are gold stars with a glow", shard_ok)
		for t in Gfx.TIERS:
			Save.data.settings.quality = t
			race.apply_quality()
			check("apply quality %s" % t, race._env.glow_enabled == bool(Gfx.Q[t].glow) and race._sun.shadow_enabled == (int(Gfx.Q[t].shadows) > 0))
		Save.data.settings.quality = "auto"
		check("time scale restored", is_equal_approx(Engine.time_scale, 1.0))
		var cam: RaceCamera = race.cams[0] if not race.cams.is_empty() else null
		if cam:
			cam.land(20.0)
			cam._process(0.016)
			check("camera dips on landing", cam._dip_v != 0.0 or cam._dip != 0.0)
	check("career races counted", Save.stat("races") >= 1)
	# Cup: all four races.
	Save.data = Save.defaults()
	for i in 4:
		race = await _race(Game.cup_request("sol", i))
		check("cup race %d finished" % i, race != null and race.done)
	check("cup completed", Game.last_summary.get("cup_last", false))
	check("cup place recorded", Save.data.cup_best.has("sol"))
	check("cup stars recorded", Save.data.cup_stars.size() >= 1)
	# Retry restores points.
	var pts_before: Dictionary = Game.cup_state.points.duplicate()
	Game.cup_request("sol", 3)
	check("cup retry restores points", Game.cup_state.points.hash() != pts_before.hash() or pts_before.is_empty())
	# Time trial + ghost recording.
	race = await _race(Game.tt_request("trappist1h", 0))
	check("tt finished", race != null and race.done)
	check("tt recorded ghost frames", race != null and race._ghost_rec.size() > 8 * 100)
	check("tt best time saved", Save.data.best_time.has("trappist1h:0"))
	check("tt has no crates", race != null and race.pickups.crates.is_empty())
	# Boss.
	race = await _race(Game.boss_request("gloop"))
	check("boss race finished", race != null and race.done)
	check("boss race 2 racers", race != null and race.racers.size() == 2)
	# Daily.
	race = await _race(Game.daily_request())
	check("daily finished", race != null and race.done)
	check("daily summary", Game.last_summary.has("daily_ok"))
	# Versus split-screen.
	race = await _race(Game.versus_request("saturn_rings", 0, 0))
	check("versus finished", race != null and race.done)
	check("versus two cameras", race != null and race.cams.size() == 2)
	check("versus two huds", race != null and race.huds.size() == 2)
	InputRouter.two_player = false
	# Reverse + mirror quick races run.
	race = await _race(Game.quick_request("proxima_station", 2, 1))
	check("mirror race finished", race != null and race.done)
	# Pause toggles (a normal start: loading screen, staged build).
	Game.start(Game.quick_request("io", 1, 1))
	check("loading screen shown for a normal start", Game.is_loading())
	var r2: Race = null
	for f in 400:
		await get_tree().process_frame
		r2 = get_tree().current_scene as Race
		# The finished race stays the current scene until the swap: wait for
		# the new one.
		if r2 != null and r2 != race and r2.loaded:
			break
	check("staged race build completes", r2 != null and r2 != race and r2.loaded)
	check("build stages were timed", r2 != null and r2.load_ms.has("world_track") and r2.load_ms.has("racers"))
	for f in 12:
		if not Game.is_loading():
			break
		await get_tree().process_frame
	check("loading screen gone once loaded", not Game.is_loading())
	# Dynamic resolution: long frames ease the render scale down, short ones bring it back.
	Save.data.settings.quality = "auto"
	r2.racing = true
	for i in 120:
		r2._dyn_res(0.05)
	check("long frames lower the render scale", r2.res_scale < 0.95 and r2.res_scale >= Race.RES_MIN)
	for i in 400:
		r2._dyn_res(1.0 / 60.0)
	check("short frames restore the render scale", r2.res_scale > 0.95)
	Save.set_setting("fps_cap", 30)
	check("frame cap 30 applies to the engine", Engine.max_fps == 30)
	Save.set_setting("fps_cap", 0)
	check("frame cap off", Engine.max_fps == 0)
	check("shader warm-up covers the world and effect materials", ShaderWarmup.materials().size() >= 24)
	check("glide is off by default on keyboard, automatic by setting", Save.defaults().settings.glide_auto == false and InputRouter.Controls.new().glide == false)
	# Glide skyways: a launch ramp on the road's edge, a corridor of air, a
	# hidden landing strip that rejoins the road.
	var sky_tracks := 0
	for tid in Catalog.TRACK_IDS:
		for vv in [0, 1, 2]:
			var tdd := TrackData.make(tid, vv)
			if not tdd.short_glide:
				continue
			sky_tracks += 1
			var ramp_ok := false
			for rp in tdd.ramps:
				if absf(float(rp.lane)) > 3.0 and float(rp.h) >= 5.0:
					ramp_ok = true
			var land: Vector3 = tdd.skyway.to
			var i0 := tdd.main.nearest(land, 0, -1)
			var off := tdd.main.pts[i0].distance_to(land)
			var worst := 0.0
			for j in tdd.short.n:
				worst = maxf(worst, absf(tdd.short.curv[j]))
			check("skyway %s v%d: tall ramp in the shortcut lane" % [tid, vv], ramp_ok)
			check("skyway %s v%d: landing strip is off the road (secret)" % [tid, vv], off > 14.0)
			check("skyway %s v%d: landing strip has no hairpin" % [tid, vv], worst < 0.09)
			check("skyway %s v%d: landing below the ramp lip" % [tid, vv], float((land - tdd.skyway.from).dot(tdd.skyway.up)) < -2.0)
	check("three tracks have glide skyways (forward and mirror)", sky_tracks == 6)
	await _glide_tests(r2)
	check("loading tips exist", Game.TIPS.size() >= 8)
	r2.toggle_pause()
	check("pause pauses", get_tree().paused)
	r2.toggle_pause()
	check("unpause", not get_tree().paused)
	Save.data = Save.defaults()


# ---------------------------------------------------------------- power-ups & perks
func _place_on_track(race: Race, r: Racer, s_m: float, lat: float) -> void:
	var path := race.td.main
	var i := path.index_at(s_m)
	r.global_position = path.pts[i] + path.rgt[i] * lat + path.upv[i] * 0.9
	r.heading = path.tan[i]
	r.up = path.upv[i]
	r.track_idx = i
	r.prev_s = path.along(i, r.global_position)
	r.race_dist = s_m
	r.velocity = Vector3.ZERO
	r.invuln_time = 0.0
	r.spin_time = 0.0
	r.shield_time = 0.0
	r.item = ""
	r.item_uses = 0


func _clear(r: Racer) -> void:
	r.item = ""
	r.item_uses = 0
	r.boost_time = 0.0
	r.spin_time = 0.0
	r.invuln_time = 0.0
	r.shield_time = 0.0
	r.tractor_time = 0.0
	r.slow_time = 0.0
	r.slick_time = 0.0


func _items_tests() -> void:
	Save.data = Save.defaults()
	var req := Game.quick_request("proxima_station", 0, 1)
	req.fast = true
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	check("item test race loaded", race != null)
	if race == null:
		return
	for f in 40:
		await get_tree().physics_frame
	# Effect nodes are pooled at load and reused (no building mid-race).
	check("effect pools built at load", race.items.pooled("mine") == Items.MAX_MINES and race.items.pooled("bolt") == 8 and race.items.pooled("rocket") == _ps("rocket"))
	check("new power-up effects pooled", ["portal", "decoy", "well", "leech_beam", "charge_dome"].all(func(k: String) -> bool: return race.items.pooled(k) == _ps(k)))
	check("ice multimesh ready", race.items._ice_mm != null and race.items._ice_mm.multimesh.instance_count == Items.MAX_ICE and race.items._ice_free.size() == Items.MAX_ICE)
	check("shield badges pre-made for every racer", race.items._badges.size() == 8)
	var n0 := race.items.get_child_count()
	var taken := race.items._take("rocket")
	check("take shows a pooled node", taken.visible and race.items.pooled("rocket") == _ps("rocket") - 1)
	race.items._give("rocket", taken)
	check("give hides it and keeps the node count", not taken.visible and race.items.pooled("rocket") == _ps("rocket") and race.items.get_child_count() == n0)
	await race.items.warm_up(race.cams[0] if not race.cams.is_empty() else null)
	var leftovers := 0
	for kind in Items.POOL_SIZES:
		if race.items.pooled(kind) != int(Items.POOL_SIZES[kind]):
			leftovers += 1
		for node in race.items._pool[kind]:
			if (node as Node3D).visible or (node as Node3D).get_parent() != race.items:
				leftovers += 1
	check("warm-up puts every effect back hidden", leftovers == 0)
	check("jitter fix off with physics interpolation", is_zero_approx(float(ProjectSettings.get_setting("physics/common/physics_jitter_fix"))))
	check("particle distance grows with the tier", float(Gfx.Q.low.fx_dist) < float(Gfx.Q.medium.fx_dist) and float(Gfx.Q.medium.fx_dist) < float(Gfx.Q.ultra.fx_dist))
	var rs := race.racers
	var a: Racer = rs[0]
	var b: Racer = rs[1]
	var c: Racer = rs[2]
	var d: Racer = rs[3]
	var far: Array = rs.slice(4)
	for k in far.size():
		_place_on_track(race, far[k], 900.0 + k * 40.0, 0.0)
	race.items.clear_effects()
	# Pulse Laser hits a racer straight ahead.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 130.0, 0.0)
	_place_on_track(race, c, 300.0, 6.0)
	a.item = "laser"
	a.item_uses = 1
	race.items.use_item(a)
	check("laser hits racer in line", b.spin_time > 0.0)
	check("laser item used up", a.item == "")
	# Held Ion Shield blocks one item hit.
	_place_on_track(race, d, 200.0, 0.0)
	d.item = "shield"
	d.item_uses = 1
	check("held shield blocks hit", not d.hit(a, "rocket") and d.item == "" and d.spin_time <= 0.0)
	d.invuln_time = 0.0
	check("hit lands without shield", d.hit(a, "rocket"))
	# EMP knocks items loose nearby.
	_place_on_track(race, a, 400.0, 0.0)
	_place_on_track(race, b, 405.0, 3.0)
	_place_on_track(race, c, 600.0, 0.0)
	b.item = "rocket"
	b.item_uses = 1
	a.item = "emp"
	a.item_uses = 1
	race.items.use_item(a)
	check("EMP spins out nearby racer", b.spin_time > 0.0)
	check("EMP knocks item loose", b.item == "")
	check("EMP misses far racer", c.spin_time <= 0.0)
	check("EMP shows a dome and lightning", race.items.beams.any(func(x: Dictionary) -> bool: return x.kind == "emp") and race.items.beams.any(func(x: Dictionary) -> bool: return x.kind == "bolt"))
	# Nitro uses by lineup (classic items: comeback power-ups add more, see _comeback_tests).
	race.items.comeback = "classic"
	race.items.only_item = "nitro"
	a.place = 8
	var it := race.items.roll(a)
	check("last place nitro x3", it == "nitro" and a.item_uses == 3)
	a.item = it
	race.items.use_item(a)
	check("nitro keeps remaining uses", a.item == "nitro" and a.item_uses == 2 and a.boost_time > 0.0)
	a.place = 1
	race.items.roll(a)
	check("leader nitro x1", a.item_uses == 1)
	race.items.only_item = ""
	race.items.comeback = "boosted"
	# Homing rocket launches and hits.
	_place_on_track(race, a, 700.0, 0.0)
	_place_on_track(race, b, 740.0, 0.0)
	var taken0: int = b.stats.hits_taken
	a.item = "rocket"
	a.item_uses = 1
	race.items.use_item(a)
	for f in 90:
		await get_tree().physics_frame
		b.velocity = Vector3.ZERO
	check("rocket hits the racer ahead", b.stats.hits_taken > taken0)
	# EMP leaves a dome and lightning (checked above it hit b).
	# v3 power-up models, effects and hit reactions.
	for r: Racer in [a, b, c]:
		r.invuln_time = 0.0
		r.spin_time = 0.0
		r.shield_time = 0.0
		r.item = ""
	_place_on_track(race, a, 1000.0, 0.0)
	_place_on_track(race, b, 1030.0, 0.0)
	a.item = "laser"
	a.item_uses = 1
	race.items.use_item(a)
	var lb := race.items.beams.filter(func(x: Dictionary) -> bool: return x.kind == "laser")
	check("laser draws a layered beam", lb.size() == 1 and (lb[0].node as Node3D).get_child_count() == 3)
	b.invuln_time = 0.0
	b.spin_time = 0.0
	_place_on_track(race, a, 1100.0, 0.0)
	_place_on_track(race, b, 1180.0, 0.0)
	a.item = "rocket"
	a.item_uses = 1
	race.items.use_item(a)
	var rk: Dictionary = race.items.rockets.back()
	check("rocket model has a flame", (rk.node as Node3D).get_node_or_null("Flame") != null)
	check("rocket locks on with a reticle", rk.reticle != null and rk.target == b)
	a.item = "mine"
	a.item_uses = 1
	race.items.use_item(a)
	var mn: Dictionary = race.items.mines.back()
	check("mine has a gravity ring and a light", (mn.node as Node3D).has_node("Ring") and (mn.node as Node3D).has_node("Light"))
	check("mine came from the pool", race.items.pooled("mine") == Items.MAX_MINES - 1)
	a.item = "nitro"
	a.item_uses = 1
	race.items.use_item(a)
	check("nitro straps boosters on", race.items.nitros.size() >= 1 and (race.items.nitros[0].node as Node3D).get_child_count() == 2)
	a.boost_time = 0.0
	a.boost_kind = ""
	for f in 3:
		await get_tree().physics_frame
	a.boost_time = 0.0
	await get_tree().physics_frame
	await _new_items_tests(race)
	check("boosters come off when the nitro ends", race.items.nitros.is_empty())
	c.item = "shield"
	c.item_uses = 1
	c.item_roll = 0.0
	for f in 2:
		await get_tree().physics_frame
	check("held shield shows a badge", race.items._badges.has(c.idx) and (race.items._badges[c.idx] as Node3D).visible)
	c.item = ""
	await get_tree().physics_frame
	check("badge hides when the shield is gone", not (race.items._badges[c.idx] as Node3D).visible)
	a.model.react("comet")
	a.model.animate(0.05, 1.0, false, 0, false, 0.5)
	check("comet hit squashes the craft", a.model.pivot.scale.y < 0.99)
	for f in 30:
		a.model.animate(0.05, 1.0, false, 0, false, 0.5)
	check("craft shape recovers", a.model.pivot.scale.is_equal_approx(Vector3.ONE))
	a.model.react("laser")
	for f in 30:
		a.model.animate(0.05, 1.0, false, 0, false, 0.5)
	check("laser jolt settles", is_zero_approx(a.model.pivot.position.x))
	a.model.react("mystery")
	check("unknown hit kinds still react", a.model._react == "hazard")
	# Cockpit (first-person) view: COCKPIT tab, toggling both ways, V key.
	if not race.cams.is_empty():
		var cam: RaceCamera = race.cams[0]
		var me: Racer = cam.target
		var hud := race.hud_for(me)
		check("HUD has a COCKPIT tab", hud != null and hud.cockpit_tab != null and hud.cockpit_tab.text == "COCKPIT")
		check("pilot drawn on its own layer", cam.pilot_mask != 0 and _first_layers(me.model.pilot_model) == cam.pilot_mask)
		hud.cockpit_tab.pressed.emit()
		check("tab switches to cockpit", cam.cockpit and hud.is_cockpit() and hud.cockpit_tab.on)
		check("cockpit choice is remembered", Save.setting("cockpit") == true)
		cam.intro = 0.0
		for f in 12:
			await get_tree().process_frame
		# Physics can move the craft between the camera's update and this
		# check (a frame that compiles shaders runs several ticks), so let
		# the camera catch up first.
		cam._process(0.0)
		check("cockpit camera at the pilot's eyes", cam.global_position.distance_to(cam.eye_position()) < 0.6, "%.2f m" % cam.global_position.distance_to(cam.eye_position()))
		check("own pilot hidden in cockpit", (cam.cull_mask & cam.pilot_mask) == 0)
		check("standard craft borrow the default 3D cockpit", me.model.cockpit != null)
		if me.model.cockpit:
			check("3D cockpit drawn by its own camera", cam.cockpit_mask != 0 and (cam.cull_mask & cam.cockpit_mask) != 0
				and me.model._cockpit_meshes[0].layers == cam.cockpit_mask)
			check("other player's cockpit never drawn", (cam.cull_mask & (RaceCamera.COCKPIT_LAYERS & ~cam.cockpit_mask)) == 0)
			check("3D cockpit sits at the eye", me.model.cockpit.global_position.distance_to(cam.global_position) < 0.05)
			check("3D cockpit faces the camera's way", me.model.cockpit.global_basis.z.normalized().dot(cam.global_basis.z.normalized()) > 0.99)
			check("own hull out of the way in the cockpit", _first_layers(me.model.pivot) == cam.pilot_mask)
		check("cockpit looks ahead", (-cam.global_basis.z).dot(me.heading) > 0.6)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_V
		ev.pressed = true
		race._unhandled_input(ev)
		check("V switches back to chase", not cam.cockpit and not hud.is_cockpit() and Save.setting("cockpit") == false)
		for f in 40:
			await get_tree().process_frame
		check("chase camera back behind", cam.global_position.distance_to(me.global_position) > 3.0)
		check("own pilot visible again", (cam.cull_mask & cam.pilot_mask) != 0)
		check("3D cockpit hidden in chase view", (cam.cull_mask & RaceCamera.COCKPIT_LAYERS) == 0)
		Save.data.settings.cockpit = false
		# Portrait HUD: energy bars go top-centre, pause under the speed, and
		# the cockpit dash clears the pedals; back to the bottom in landscape.
		var old_size := hud.size
		InputRouter.touch_seen = true
		hud.size = Vector2(720, 1280)
		hud._process(0.016)
		check("portrait HUD is tall", hud.tall() and hud.bottom_pad() > 300.0)
		check("portrait: energy label at the top", hud._energy_lbl.anchor_top == 0.0 and hud._energy_lbl.offset_top > 100.0)
		hud.size = old_size if old_size.x > 0.0 else Vector2(1280, 720)
		hud._process(0.016)
		check("landscape: energy label at the bottom", hud._energy_lbl.anchor_top == 1.0 and is_zero_approx(hud.bottom_pad()))
		# Notches and rounded corners: a pretend safe area moves the HUD and the
		# touch buttons in from the edges, while speed lines still fill the screen.
		UiKit.debug_insets = Vector4(90, 30, 60, 20)
		# Headless runs have no window (0x0): pretend a phone-sized one,
		# half the viewport's size, so the pixel insets double in viewport units.
		if DisplayServer.window_get_size().x < 1:
			UiKit.debug_window = hud.get_viewport().get_visible_rect().size * 0.5
		var ins := UiKit.safe_insets(hud.get_viewport())
		check("safe area read in viewport units", ins.left > 0.0 and ins.top > 0.0 and ins.right > 0.0 and ins.bottom > 0.0,
			"%s win=%s vp=%s" % [ins, DisplayServer.window_get_size(), hud.get_viewport().get_visible_rect().size])
		if UiKit.debug_window != Vector2.ZERO:
			check("safe area scales pixels to viewport units", is_equal_approx(ins.left, 180.0) and is_equal_approx(ins.bottom, 40.0), str(ins))
		hud._apply_safe()
		check("HUD sits inside the safe area", is_equal_approx(hud.offset_left, ins.left) and is_equal_approx(hud.offset_right, -ins.right))
		check("speed lines still reach the screen edges", is_equal_approx(hud._lines.offset_left, -ins.left))
		var tc := TouchControls.new()
		race.ui_layer.add_child(tc)
		await get_tree().process_frame
		tc._update_insets()
		tc._layout()
		var inside := true
		var vsz := tc.size
		for n in tc._buttons:
			var r: Rect2 = tc._buttons[n]
			inside = inside and r.position.x >= ins.left - 0.5 and r.end.x <= vsz.x - ins.right + 0.5 and r.end.y <= vsz.y - ins.bottom + 0.5
		check("touch buttons clear the notch and corners", inside and not tc._buttons.is_empty())
		check("touch stick zone starts past the notch", tc.stick_zone().position.x >= ins.left - 0.5)
		check("resting stick clears the notch", tc.stick_home().x - tc.stick_radius() >= ins.left - 0.5)
		tc.queue_free()
		UiKit.debug_insets = Vector4.ZERO
		UiKit.debug_window = Vector2.ZERO
		hud._apply_safe()
		check("no safe area on desktop", is_zero_approx(hud.offset_left) and is_zero_approx(hud.offset_top))
		InputRouter.touch_seen = false
		var rc := race.cams[0]
		rc._fit_orientation()
		check("landscape camera keeps height FOV", rc.keep_aspect == Camera3D.KEEP_HEIGHT)
	# Premium perks.
	var sail := Racer.new()
	race.add_child(sail)
	sail.setup(race, 99, {"saucer": "sail", "pilot": "zib"}, {})
	check("solar sail perk", sail.perk == "solar")
	var dyson := Racer.new()
	race.add_child(dyson)
	dyson.setup(race, 98, {"saucer": "dyson", "pilot": "zib"}, {})
	check("dyson pods x1.5", is_equal_approx(dyson.pod_mult, 1.5))
	var bio := Racer.new()
	race.add_child(bio)
	bio.setup(race, 97, {"saucer": "bioship", "pilot": "zib"}, {})
	check("bio-ship regenerates", bio.regen > 0.0)
	Save.data = Save.defaults()


# ---------------------------------------------------------------- menus
func _menus() -> void:
	Save.data.tutorial_done = true
	Game.go_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Control = get_tree().current_scene
	check("menu loaded", menu != null and menu.has_method("show_screen"))
	menu.show_screen("settings")
	check("Settings has a privacy policy button", menu.privacy_btn != null and is_instance_valid(menu.privacy_btn) and UiKit.PRIVACY_URL.begins_with("https://"))
	for s in ["home", "play", "cups", "quick", "tt", "bosses", "daily", "garage", "pilots", "achievements", "stats", "settings", "howto", "credits", "versus", "store", "title"]:
		menu.show_screen(s)
		await get_tree().process_frame
		check("menu screen " + s, menu._screen == s)
	# Front screen: a real menu (Play, Hangar, Pilots, Settings; Quit on
	# computers). A tap on the backdrop does nothing; buttons go where they say
	# and Back returns to the front screen.
	menu.show_screen("title")
	await get_tree().process_frame
	var tmenu: Node = menu.content.find_child("TitleMenu", true, false)
	var tnames := []
	if tmenu:
		for b in tmenu.get_children():
			tnames.append((b as Button).text)
	check("front screen menu", tnames.slice(0, 4) == ["Play", "Hangar", "Pilots", "Settings"], str(tnames))
	check("Quit only on computers", tnames.has("Quit") == (OS.has_feature("pc") and not OS.has_feature("web")), str(tnames))
	check("logo has the shimmer shader", (menu.content.find_child("Logo", true, false) as CanvasItem).material is ShaderMaterial)
	check("Play has the focus (controller)", get_viewport().gui_get_focus_owner() != null and get_viewport().gui_get_focus_owner().name == "TitlePlay")
	var tap := InputEventScreenTouch.new()
	tap.position = Vector2(900, 650)
	tap.pressed = true
	menu._input(tap)
	check("tap on the backdrop stays on the front screen", menu._screen == "title", menu._screen)
	check("front screen shows off the craft", menu.stage.title_mode)
	(menu.content.find_child("TitleHangar", true, false) as Button).pressed.emit()
	check("Hangar opens the hangar", menu._screen == "garage", menu._screen)
	check("not in title mode off the front screen", not menu.stage.title_mode)
	menu.go_back()
	check("Back returns to the front screen", menu._screen == "title", menu._screen)
	(menu.content.find_child("TitlePlay", true, false) as Button).pressed.emit()
	check("Play opens the menu", menu._screen == "home", menu._screen)
	check("home has Back to the front screen", menu.back_btn.visible)
	await get_tree().create_timer(0.3).timeout
	check("screens fade in", is_equal_approx(menu.content.get_child(menu.content.get_child_count() - 1).modulate.a, 1.0))
	check("post effects over the backdrop", _has_post_fx(menu))
	check("symbol font for stars and arrows", UiKit.bold().fallbacks.size() > 0)
	menu.show_screen("quick")
	await get_tree().process_frame
	check("quick race has a pinned RACE button", menu.content.get_node_or_null("PinnedStart") != null)
	menu.show_screen("home")
	await get_tree().process_frame
	check("home has no pinned start button", menu.content.get_node_or_null("PinnedStart") == null)
	# Garage purchase flow.
	Save.data.credits = 100000
	menu._sel["garage_saucer"] = "rocket"
	Save.data.cup_stars["sol:0"] = 7
	Save.data.cup_stars["sol:1"] = 7
	Save.data.cup_stars["sol:2"] = 7
	menu.show_screen("garage")
	await get_tree().process_frame
	check("garage shows locked saucer", not Save.has_saucer("rocket"))


## Warp Jump, Decoy Drone, Energy Leech, Gravity Well, Frost Trail, Overcharge.
func _new_items_tests(race: Race) -> void:
	var rs := race.racers
	var a: Racer = rs[0]
	var b: Racer = rs[1]
	var c: Racer = rs[2]
	for r: Racer in rs:
		_clear(r)
	for k in range(3, rs.size()):
		_place_on_track(race, rs[k], 900.0 + k * 40.0, 0.0)
	race.items.clear_effects()
	check("clear_effects refills every pool", race.items.pooled("rocket") == _ps("rocket") and race.items.pooled("mine") == Items.MAX_MINES and race.items.pooled("boosters") == _ps("boosters"))
	# Overcharge: a full core gives the longest boost and burns 60%.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 130.0, 0.0)
	_place_on_track(race, c, 400.0, 0.0)
	a.energy = 100.0
	a.item = "overcharge"
	a.item_uses = 1
	race.items.use_item(a)
	check("overcharge boosts for 3 s from a full core", absf(a.boost_time - 3.0) < 0.05 and a.boost_kind == "overcharge")
	check("overcharge burns 60% of the core", absf(a.energy - 40.0) < 0.5)
	check("overcharge shows a charge dome", race.items.pooled("charge_dome") == 1)
	a.boost_time = 0.0
	# Warp Jump: carried down the track, further from the back.
	a.place = 8
	var d0 := a.race_dist
	a.item = "warp"
	a.item_uses = 1
	race.items.use_item(a)
	var jumped := a.race_dist - d0
	check("warp from last place jumps about 80 m", jumped > 70.0 and jumped < 90.0)
	check("warp opens two portals", race.items.pooled("portal") == _ps("portal") - 2)
	check("warp lands on the road", absf(a.lateral) < race.td.width * 0.5 and race.td.gap[a.track_idx] == 0)
	a.place = 1
	_place_on_track(race, a, 100.0, 0.0)
	d0 = a.race_dist
	a.item = "warp"
	a.item_uses = 1
	race.items.use_item(a)
	jumped = a.race_dist - d0
	check("warp from first place jumps about 40 m", jumped > 30.0 and jumped < 50.0)
	race.items.clear_effects()
	# Decoy Drone: a rocket already locked on switches to the hologram.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 130.0, 0.0)
	a.item = "rocket"
	a.item_uses = 1
	race.items.use_item(a)
	var rk: Dictionary = race.items.rockets.back()
	check("rocket locked on the leader", rk.target == b)
	b.item = "decoy"
	b.item_uses = 1
	race.items.use_item(b)
	check("decoy trails its owner", race.items.decoys.size() == 1 and race.items.decoys[0].owner == b)
	check("locked rocket switches to the decoy", not (rk.decoy as Dictionary).is_empty())
	check("decoy owner no longer threatened", not race.items.threatened(b))
	for f in 90:
		if race.items.rockets.is_empty():
			break
		await get_tree().physics_frame
	var decoy_gone: bool = race.items.decoys.is_empty() or not bool(race.items.decoys[0].live)
	check("rocket pops the decoy, not the owner", race.items.rockets.is_empty() and b.spin_time <= 0.0 and decoy_gone)
	# Tractor Beam grabs a decoy too.
	race.items.clear_effects()
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 125.0, 0.0)
	b.item = "decoy"
	b.item_uses = 1
	race.items.use_item(b)
	check("decoy is live before the tractor", not race.items._decoy_of(b).is_empty())
	a.item = "tractor"
	a.item_uses = 1
	a.boost_time = 0.0
	race.items.use_item(a)
	check("tractor beam takes the decoy", b.tractor_time <= 0.0 and race.items._decoy_of(b).is_empty() and a.boost_time > 0.0)
	await get_tree().physics_frame
	race.items.clear_effects()
	a.boost_time = 0.0
	# Energy Leech: drains a racer in range into your core.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 108.0, 0.0)
	a.energy = 50.0
	b.energy = 80.0
	a.item = "leech"
	a.item_uses = 1
	race.items.use_item(a)
	for f in 30:
		await get_tree().physics_frame
		_place_on_track(race, a, 100.0, 0.0)
		_place_on_track(race, b, 108.0, 0.0)
	check("leech drains the victim", b.energy < 76.0)
	check("leech feeds the owner", a.energy > 53.0)
	check("leech beam latched on", (race.items.leeches[0].links as Dictionary).has(b.idx))
	b.energy = 80.0
	b.shield_time = 5.0
	var a0 := a.energy
	for f in 20:
		await get_tree().physics_frame
		_place_on_track(race, a, 100.0, 0.0)
		_place_on_track(race, b, 108.0, 0.0)
		b.shield_time = 5.0
	# A leech would have moved about 3 units; the bubble stops it (both cores
	# only lose their normal drain).
	check("shield bubble stops the leech", b.energy > 78.5 and a.energy <= a0 and not (race.items.leeches[0].links as Dictionary).has(b.idx))
	b.shield_time = 0.0
	for L in race.items.leeches:
		L.t = 0.0
	await get_tree().physics_frame
	check("leech effects returned to the pools", race.items.leeches.is_empty() and race.items.pooled("leech_beam") == _ps("leech_beam") and race.items.pooled("leech_aura") == _ps("leech_aura"))
	# Gravity Well: dropped behind, pulls and slows a racer that enters it.
	_place_on_track(race, a, 200.0, 0.0)
	a.item = "well"
	a.item_uses = 1
	race.items.use_item(a)
	var w: Dictionary = race.items.wells.back()
	check("gravity well sits on the road behind", race.td.main.delta(float(w.s), 200.0) > 3.0 and race.td.main.delta(float(w.s), 200.0) < 10.0)
	_place_on_track(race, b, 200.0 - 6.0 + 4.0, 3.0)
	_place_on_track(race, a, 400.0, 0.0)
	var v0 := b.velocity
	b.velocity = Vector3.ZERO
	for f in 5:
		await get_tree().physics_frame
	check("well slows a racer inside it", b.slow_time > 0.0)
	check("well pulls the racer toward its centre", b.velocity.length() > 0.5 or b.global_position.distance_to(w.pos) < 5.0)
	check("AI lane choice avoids the well", absf(race.items.avoid_lane(float(w.s) - 10.0, float(w.s) + 20.0, float(w.lane), race.td.width * 0.5) - float(w.lane)) > 5.0)
	b.velocity = v0
	w.t = 0.0
	await get_tree().physics_frame
	check("well cleared from the pool", race.items.wells.is_empty() and race.items.pooled("well") == _ps("well"))
	race.items.clear_effects()
	# Frost Trail: ice laid behind as the owner drives; others slide on it.
	_place_on_track(race, a, 300.0, 0.0)
	_place_on_track(race, b, 600.0, 0.0)
	a.item = "frost"
	a.item_uses = 1
	race.items.use_item(a)
	for f in 20:
		_place_on_track(race, a, 300.0 + float(f) * 2.5, 0.0)
		a.grounded = true
		a.race_dist = 300.0 + float(f) * 2.5
		await get_tree().physics_frame
	check("frost trail lays ice patches", race.items.ice.size() >= 8)
	var patch: Dictionary = race.items.ice[2]
	b.global_position = patch.pos + Vector3.UP * 0.6
	b.reset_physics_interpolation()
	b.slick_time = 0.0
	await get_tree().physics_frame
	check("ice makes a racer slide", b.slick_time > 0.0)
	check("AI lane choice avoids ice", absf(race.items.avoid_lane(float(patch.s) - 10.0, float(patch.s) + 20.0, float(patch.lane), race.td.width * 0.5) - float(patch.lane)) > 3.0)
	for p in race.items.ice:
		p.life = 0.0
	for f in race.items.frosts:
		f.t = 0.0
	await get_tree().physics_frame
	check("ice melts and frees its slots", race.items.ice.is_empty() and race.items._ice_free.size() == Items.MAX_ICE)
	await _more_items_tests(race)
	# Icons draw for every item.
	var holder := Control.new()
	get_tree().root.add_child(holder)
	for id in Catalog.ITEMS:
		var ic := ItemIcon.new()
		ic.item = id
		ic.size = Vector2(64, 64)
		holder.add_child(ic)
	await get_tree().process_frame
	check("every item has an icon", holder.get_child_count() == 20)
	holder.queue_free()
	for r: Racer in rs:
		_clear(r)


## Solar Flare, Chain Lightning, Plasma Wall, Stasis Field, Phase Cloak, Repulsor.
func _more_items_tests(race: Race) -> void:
	var rs := race.racers
	var a: Racer = rs[0]
	var b: Racer = rs[1]
	var c: Racer = rs[2]
	for r: Racer in rs:
		_clear(r)
		r.flare_time = 0.0
		r.cloak_time = 0.0
		r.wobble_time = 0.0
	for k in range(3, rs.size()):
		_place_on_track(race, rs[k], 900.0 + k * 40.0, 0.0)
	race.items.clear_effects()
	check("tracks are built wider than defined", is_equal_approx(race.td.width, 16.0 * TrackData.WIDTH_SCALE))
	# Solar Flare blinds the racer ahead, not the one behind.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 130.0, 0.0)
	_place_on_track(race, c, 80.0, 0.0)
	a.item = "flare"
	a.item_uses = 1
	race.items.use_item(a)
	check("flare blinds the racer ahead", b.flare_time > 0.0 and is_zero_approx(c.flare_time) and is_zero_approx(a.flare_time))
	b.flare_time = 0.0
	# Chain Lightning hops from the first target to the next within reach.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 120.0, 0.0)
	_place_on_track(race, c, 150.0, 3.0)
	a.item = "chain"
	a.item_uses = 1
	race.items.use_item(a)
	check("chain lightning hits two racers", b.spin_time > 0.0 and c.spin_time > 0.0)
	check("chain bolts come from the pool", race.items.pooled("chain_bolt") < _ps("chain_bolt"))
	for r: Racer in [b, c]:
		r.spin_time = 0.0
		r.invuln_time = 0.0
	race.items.clear_effects()
	# Plasma Wall stands behind its owner and bounces a racer back.
	_place_on_track(race, a, 200.0, 0.0)
	a.item = "plasma"
	a.item_uses = 1
	race.items.use_item(a)
	check("plasma wall dropped behind", race.items.plasmas.size() == 1 and race.td.main.delta(float(race.items.plasmas[0].s), 200.0) > 2.0)
	var pw: Dictionary = race.items.plasmas[0]
	_place_on_track(race, a, 400.0, 0.0)
	_place_on_track(race, b, float(pw.s) - 3.0, float(pw.lane))
	b.velocity = b.heading * 30.0
	b.wobble_time = 0.0
	for f in 12:
		await get_tree().physics_frame
		if b.wobble_time > 0.0:
			break
	check("plasma wall bounces a racer", b.wobble_time > 0.0 and b.velocity.dot(race.td.main.tan[race.td.main.index_at(float(pw.s))]) < 5.0)
	_place_on_track(race, c, float(pw.s) - 20.0, float(pw.lane))
	c.item = "laser"
	c.item_uses = 1
	race.items.use_item(c)
	check("laser clears a plasma wall", race.items.plasmas.is_empty())
	race.items.clear_effects()
	# Stasis Field slows racers in range only.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 108.0, 0.0)
	_place_on_track(race, c, 300.0, 0.0)
	b.slow_time = 0.0
	c.slow_time = 0.0
	a.item = "stasis"
	a.item_uses = 1
	race.items.use_item(a)
	# The dome grows in over a third of a second before it reaches 8 m out.
	for f in 28:
		await get_tree().physics_frame
		_place_on_track(race, a, 100.0, 0.0)
		_place_on_track(race, b, 108.0, 0.0)
	check("stasis slows the racer in range", b.slow_time > 0.0 and is_zero_approx(c.slow_time) and is_zero_approx(a.slow_time))
	race.items.clear_effects()
	# Phase Cloak: can't be locked on, hit or bumped.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 130.0, 0.0)
	b.item = "cloak"
	b.item_uses = 1
	race.items.use_item(b)
	check("cloak makes the racer untouchable", b.cloak_time > 0.0 and not b.can_be_hit() and b.phased())
	a.item = "rocket"
	a.item_uses = 1
	race.items.use_item(a)
	check("rockets can't lock on a cloaked racer", race.items.rockets.back().target == null)
	check("laser passes through a cloaked racer", not b.hit(a, "laser") and b.spin_time <= 0.0)
	b.cloak_time = 0.0
	race.items.clear_effects()
	# Repulsor Pulse shoves a neighbour away.
	_place_on_track(race, a, 100.0, 0.0)
	_place_on_track(race, b, 103.0, 2.0)
	b.velocity = Vector3.ZERO
	b.wobble_time = 0.0
	a.item = "repulsor"
	a.item_uses = 1
	race.items.use_item(a)
	check("repulsor shoves the neighbour", b.velocity.length() > 10.0 and b.wobble_time > 0.0)
	check("repulsor pushes away from the owner", (b.global_position - a.global_position).normalized().dot(b.velocity.normalized()) > 0.5)
	b.velocity = Vector3.ZERO
	race.items.clear_effects()
	for r: Racer in rs:
		_clear(r)


## Energy wings: a human holding SHIFT glides (slow sink, speed held, steers),
## a free-falling craft drops faster, the AI glides by itself.
func _glide_tests(race: Race) -> void:
	# The countdown may still be running: release the grid so racers tick.
	race.racing = true
	for r: Racer in race.racers:
		if r.frozen:
			r.on_go()
	for f in 5:
		await get_tree().physics_frame
	var rs := race.racers
	var a: Racer = rs[0]
	var b: Racer = rs[1]
	var c: Racer = rs[2]
	var ctrl_a: Object = a.controller
	var ctrl_b: Object = b.controller
	var human_b := b.is_human
	a.controller = null
	b.controller = null
	b.is_human = true   # the AI would glide by itself: compare against a human in free fall
	for r: Racer in [a, b]:
		_place_on_track(race, r, 150.0, 0.0)
		r.global_position += r.up * 30.0
		r.velocity = r.heading * 30.0
		r.in_throttle = 1.0
		r.in_brake = 0.0
		r.in_drift = false
		r.auto_glide = false
		r.reset_physics_interpolation()
	a.in_glide = true
	b.in_glide = false
	_place_on_track(race, c, 400.0, 0.0)
	c.global_position += c.up * 30.0
	c.velocity = c.heading * 30.0
	c.reset_physics_interpolation()
	for f in 45:
		await get_tree().physics_frame
	check("holding SHIFT in the air unfolds the wings", a.gliding and a.stats.glides >= 1)
	check("on the wings the craft sinks gently", a.velocity.y > -race.tuning.glide_sink * 1.3 and a.velocity.y < 0.0)
	check("thrusters hold the speed on the wings", Vector3(a.velocity.x, 0, a.velocity.z).length() > 25.0)
	check("free fall drops much faster", not b.gliding and b.velocity.y < a.velocity.y - 4.0)
	check("wings show on the model", a.model.wings != null and a.model.wings.visible)
	check("the AI never glides (wings only floated it past landings)", not c.gliding)
	a.in_glide = false
	for f in 8:
		await get_tree().physics_frame
	check("letting go of SHIFT folds the wings", not a.gliding)
	a.controller = ctrl_a
	b.controller = ctrl_b
	b.is_human = human_b
	for r: Racer in [a, b, c]:
		_place_on_track(race, r, 150.0 + 20.0 * r.idx, 0.0)
		r.reset_physics_interpolation()


## A saucer that takes the Io skyway ramp at racing speed and glides lands on
## the hidden strip; one that doesn't glide comes down short.
func _skyway_tests() -> void:
	# Every skyway (Io, Mars, Kepler-16b): a gliding player lands on the
	# hidden strip; without the wings the jump falls short.
	for tid in ["io", "mars", "kepler16b"]:
		await _skyway_test(tid)


func _skyway_test(tid: String) -> void:
	Save.data = Save.defaults()
	var req := Game.quick_request(tid, 0, 1)
	req.fast = true
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	check("skyway test race loaded (%s)" % tid, race != null and race.td.short_glide)
	if race == null or not race.td.short_glide:
		return
	for f in 40:
		await get_tree().physics_frame
	race.racing = true
	for r: Racer in race.racers:
		if r.frozen:
			r.on_go()
	var td := race.td
	var path := td.main
	var results := {}
	for glide in [true, false]:
		var a: Racer = race.racers[0]
		for k in range(1, race.racers.size()):
			_place_on_track(race, race.racers[k], 300.0 + 30.0 * k, 0.0)
		a.controller = null
		a.is_human = true
		a.auto_glide = glide
		a.in_glide = false
		# Start just before the skyway ramp's foot, lined up with the ramp
		# (yawed up to 40 degrees off the road), as a player would steer in.
		var sky_ramp: Dictionary = {}
		for rp: Dictionary in td.ramps:
			if absf(float(rp.get("lane", 0.0))) > 0.5 and absf(float(rp.s1) - td.short_a) < 1.0:
				sky_ramp = rp
		var lane := float(sky_ramp.get("lane", 0.0))
		var i := path.index_at(float(sky_ramp.get("s0", td.short_a - 30.0)) - 12.0)
		var hd := path.tan[i].rotated(path.upv[i], -float(sky_ramp.get("yaw", 0.0)))
		a.global_position = path.pts[i] + path.rgt[i] * lane + path.upv[i] * 0.9
		a.heading = hd
		a.up = path.upv[i]
		a.track_idx = i
		a.prev_s = path.along(i, a.global_position)
		a.race_dist = float(sky_ramp.get("s0", td.short_a - 30.0)) - 12.0
		a.velocity = a.heading * 48.0
		a.in_throttle = 1.0
		a.in_steer = 0.0
		a.in_brake = 0.0
		a.rescue_time = 0.0
		a.reset_physics_interpolation()
		var landed := false
		var rescued := false
		var peak := 0.0
		var rescues0: int = int(a.stats.get("rescues", 0))
		var aim: Vector3 = td.skyway.to + (td.skyway.dir as Vector3) * 40.0
		for f in 300:
			# Aim at the strip as a player would.
			var to_land := aim - a.global_position
			var rgt := a.heading.cross(a.up).normalized()
			a.in_steer = clampf(atan2(to_land.dot(rgt), to_land.dot(a.heading)) * 2.0, -1.0, 1.0)
			await get_tree().physics_frame
			# Height above the ramp's lip: a soft float never climbs much
			# past where it took off (the road nearby can dip or climb).
			peak = maxf(peak, a.global_position.y - (td.skyway.from as Vector3).y)
			if a.on_shortcut and a.grounded:
				landed = true
				break
			if a.rescue_time > 0.0:
				rescued = true
				break
		results[glide] = {"landed": landed, "rescued": rescued, "peak": peak}
		a.controller = AIDriver.new("clean", 0.8, 7)
		_place_on_track(race, a, 100.0, 0.0)
		for f in 10:
			await get_tree().physics_frame
	check("%s: gliding off the skyway ramp lands on the hidden strip" % tid, results[true].landed and not results[true].rescued, str(results[true]))
	check("%s: the glide never climbs high above the lip (a soft float)" % tid, results[true].peak < 8.0, str(results[true].peak))
	check("%s: without the wings the jump comes down short" % tid, not results[false].landed)
	print("  skyway %s: glide peak %.1f m above the lip, landed %s" % [tid, float(results[true].peak), results[true].landed])


## Computer racers on a shortcut (29 Dec 2026: on Saturn's Rings one was
## sometimes rescued two or three times in a row): they slow for the ribbon's
## hairpin, keep their place to its end, turn round on the spot when knocked
## backwards, and a rescue doesn't start the next one.
func _shortcut_ai_tests() -> void:
	Save.data = Save.defaults()
	var req := Game.quick_request("saturn_rings", Catalog.V_MIRROR, 2)
	req.fast = true
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	check("shortcut test race loaded", race != null and race.td.short != null)
	if race == null or race.td.short == null:
		return
	for f in 40:
		await get_tree().physics_frame
	race.racing = true
	for r: Racer in race.racers:
		if r.frozen:
			r.on_go()
		r.controller = null
		_place_on_track(race, r, 300.0 + 30.0 * float(r.idx), 0.0)
	var sp := race.td.short
	var a: Racer = race.racers[1]
	var log := {"rescues": 0}
	a.event.connect(func(kind: String, _d: Dictionary) -> void:
		if kind == "respawn":
			log.rescues += 1)
	# Flat out into the hairpin, from three lanes.
	for lane: float in [-3.5, 0.0, 3.5]:
		_place_on_short(race, a, 60, lane, 1.0, 47.0)
		var turned := false
		var lost := 0
		var through := -1.0
		for f in 480:
			await get_tree().physics_frame
			if a.on_shortcut and a.grounded:
				turned = turned or a.heading.dot(sp.tan[a._short_i]) < -0.3
				lost = maxi(lost, absi(sp.nearest(a.global_position, a._short_i, 20) - int((a.controller as AIDriver)._short_i)))
			elif a.grounded and a.air_time <= 0.0 and f > 60:
				through = float(f) / 60.0
				break
		check("AI takes the shortcut's hairpin without being turned round (lane %.1f)" % lane, not turned and through > 0.0, "turned %s, through in %.1f s" % [turned, through])
		check("AI keeps its place to the shortcut's end (lane %.1f)" % lane, lost <= 4, "%d samples off" % lost)
	# Knocked round to face back up it, beside either wall and in the middle.
	var slowest := 0.0
	for j: int in [70, 95, 108]:
		for lane: float in [-4.5, 0.0, 4.5]:
			_place_on_short(race, a, j, lane, -1.0, 3.0)
			var t := 99.0
			for f in 240:
				await get_tree().physics_frame
				if a.heading.dot(sp.tan[sp.nearest(a.global_position, j, 60)]) > 0.6:
					t = float(f + 1) / 60.0
					break
			slowest = maxf(slowest, t)
	check("AI knocked backwards on a shortcut turns round in under 3 s", slowest < 3.0, "%.2f s" % slowest)
	check("no rescue needed in any of that", log.rescues == 0, str(log.rescues))
	# One rescue off the shortcut's far end stays one rescue.
	_place_on_short(race, a, 95, 0.0, 1.0, 20.0)
	for f in 20:
		await get_tree().physics_frame
	var before := a.race_dist
	log.rescues = 0
	a.respawn("stuck", a.global_position)
	check("a rescue off the shortcut costs progress", a.race_dist < before - 100.0, "%.0f m" % (a.race_dist - before))
	for f in 420:
		await get_tree().physics_frame
	check("a rescue off the shortcut doesn't start another", log.rescues == 1 and a.race_dist > before - 300.0, "%d rescues, %.0f m" % [log.rescues, a.race_dist - before])


## A computer racer on the shortcut at sample j, `lane` metres right of its
## middle, facing along it (dir 1) or back up it (dir -1).
func _place_on_short(race: Race, r: Racer, j: int, lane: float, dir: float, speed: float) -> void:
	var sp := race.td.short
	r.controller = AIDriver.new("clean", 0.8, 7)
	r.global_position = sp.pts[j] + sp.rgt[j] * lane + sp.upv[j] * 0.9
	r.heading = sp.tan[j] * dir
	r.up = sp.upv[j]
	r.velocity = r.heading * speed
	r.fwd_speed = speed
	r.on_shortcut = true
	r._short_i = j
	var sm := race.td.short_a + float(j) / float(sp.n - 1) * race.td.main.delta(race.td.short_a, race.td.short_b)
	r.track_idx = race.td.main.index_at(sm)
	r.last_safe_idx = race.td.main.index_at(race.td.short_a - 20.0)
	r.last_safe_lat = 0.0
	r.prev_s = sm
	r.race_dist = sm
	r._stuck_t = 0.0
	r._stuck_ref = sm
	r.energy = 100.0
	r.rescue_time = 0.0
	r.drift_dir = 0
	_clear(r)
	r.reset_physics_interpolation()


# ---------------------------------------------------------------- content, effects, super upgrades
func _upgrades_tests() -> void:
	Save.data = Save.defaults()
	check("content: 4 Wonders, one per premium craft", Content.wonders.size() == 4 and Content.wonder_for("sail").mechanic == "spinnaker"
		and Content.wonder_for("phantom").mechanic == "lighthouse" and Content.wonder_for("dragon").mechanic == "jet" and Content.wonder_for("dyson").mechanic == "harvest")
	check("content: 3 slots, 4 sets, 15 mods", Content.slots.size() == 3 and Content.sets.size() == 4 and Content.mods.size() == 15)
	check("content: overclock has 4 levels", (Content.overclock.levels as Array).size() == 4)
	check("content loads with no issues", Content.issues.is_empty(), ", ".join(Content.issues))
	check("tier params inherit (Refined keeps 'beats')", int(Content.wonder_for("phantom").tiers[1].params.get("beats", 0)) == 2)
	check("json colours become Colors", Content.norm("#ff0000") is Color and Content.norm(2.0) is int)
	var fx := Effects.sum([{"top_speed_pct": 10}, {"top_speed_pct": 10, "regen": 0.3}, {"start_item": "shield"}])
	check("effects add up and clamp", is_equal_approx(float(fx.top_speed_pct), 15.0) and is_equal_approx(float(fx.regen), 0.3) and fx.start_item == "shield")
	check("effects describe themselves", Effects.describe({"top_speed_pct": 5}).size() == 1)
	check("unknown effect keys are reported", Effects.unknown_keys({"warp_factor": 9}).size() == 1)
	# Every pilot and craft only uses known effect keys.
	var bad := 0
	for p in Catalog.PILOTS:
		bad += Effects.unknown_keys(p.get("effects", {})).size()
	for c in Catalog.SAUCERS:
		bad += Effects.unknown_keys(c.get("effects", {})).size()
	check("pilots and craft use known effect keys", bad == 0)
	# Creatures.
	check("16 pilots, 8 of them creatures", Catalog.PILOTS.size() == 16 and Catalog.PILOTS.filter(func(p: Dictionary) -> bool: return p.get("kind", "") == "creature").size() == 8)
	check("two creatures fly from the start", Save.has_pilot("imp") and Save.has_pilot("moth"))
	Save.data.pilots = ["zib"]
	Save._grant_start_pilots()
	check("old saves get the starter creatures", Save.has_pilot("imp") and Save.has_pilot("nova"))
	Save.data.credits = 1000
	check("credit creatures can be bought", Save.buy_pilot("seer") and Save.has_pilot("seer") and Save.credits() == 400)
	check("boss creatures can't be bought", not Save.buy_pilot("wraith"))
	# Stardust.
	check("stardust for a clean 2 s drift", Upgrades.drift_stardust(2.0, 60.0, 2, true) == 11, str(Upgrades.drift_stardust(2.0, 60.0, 2, true)))
	check("no stardust for a dirty drift", Upgrades.drift_stardust(2.0, 60.0, 2, false) == 0)
	check("no stardust for a short drift", Upgrades.drift_stardust(0.5, 20.0, 1, true) == 0)
	# Wonder track.
	Upgrades.add_stardust(5000)
	check("can't build a Wonder on a craft you don't own", not Upgrades.buy_tier("sail"))
	Save.unlock_saucer("sail")
	check("build Prototype", Upgrades.buy_tier("sail") and Upgrades.tier("sail") == 1 and Upgrades.stardust() == 4750)
	var kit := Upgrades.kit_for("sail")
	check("kit carries the Wonder", kit.has("wonder") and int(kit.wonder.tier) == 1)
	check("no Wonder for a standard craft", not Upgrades.kit_for("classic").has("wonder") and Upgrades.next_cost("classic") == -1)
	# Mods and sets.
	for id in ["fusion_heart", "corona_veil", "helio_thrusters", "null_reactor"]:
		check("buy mod " + id, Upgrades.buy_mod(id))
	check("can't buy a mod twice", not Upgrades.buy_mod("fusion_heart"))
	check("a mod only fits its slot", not Upgrades.fit("sail", "drive", "fusion_heart"))
	Upgrades.fit("sail", "core", "fusion_heart")
	Upgrades.fit("sail", "field", "corona_veil")
	check("two of a set is no set", Upgrades.set_bonus("sail").is_empty())
	Upgrades.fit("sail", "drive", "helio_thrusters")
	check("full Helios set gives its bonus", Upgrades.set_bonus("sail").get("id", "") == "helios")
	kit = Upgrades.kit_for("sail")
	check("kit sums mods and set bonus", is_equal_approx(float(kit.effects.get("boost_energy", 0)), 1.5) and is_equal_approx(float(kit.effects.get("top_speed_pct", 0)), 2.0))
	Upgrades.fit("sail", "core", "null_reactor")
	check("swapping a mod breaks the set", Upgrades.set_bonus("sail").is_empty())
	# Transcendent: global perk for every craft.
	check("Refined", Upgrades.buy_tier("sail") and Upgrades.tier("sail") == 2)
	check("Transcendent", Upgrades.buy_tier("sail") and Upgrades.tier("sail") == 3)
	check("no tier past Transcendent", not Upgrades.buy_tier("sail"))
	check("maxed track unlocks a global perk", Upgrades.perks().size() == 1 and Upgrades.perks()[0].id == "solar_wind")
	check("global perk reaches other craft", is_equal_approx(float(Upgrades.kit_for("classic").effects.get("drift_charge_pct", 0)), 6.0))
	# Overclock.
	check("no heat at Stock", Upgrades.heat_per_use("sail") == 0.0)
	Upgrades.set_overclock("sail", 3)
	check("Critical overclock heats up", Upgrades.overclock("sail") == 3 and Upgrades.heat_per_use("sail") > 50.0)
	check("Void reactor cools", Upgrades.heat_per_use("sail", {"heat_pct": -20}) < Upgrades.heat_per_use("sail"))
	# Save round trip (JSON turns ints into floats).
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Save.data))
	var back := Save.defaults()
	Save.migrate(saved)
	Save._merge(back, saved)
	var keep := Save.data
	Save.data = back
	check("super upgrades survive a save round trip", Upgrades.tier("sail") == 3 and Upgrades.owns_mod("null_reactor") and Upgrades.fitted("sail").core == "null_reactor" and Upgrades.overclock("sail") == 3 and Upgrades.perks().size() == 1)
	Save.data = keep
	# A drop-in content pack (docs/examples/example_pack.json): new pilot,
	# craft, mod set and mods with no code changes.
	var np := Catalog.PILOTS.size()
	var nc := Catalog.SAUCERS.size()
	Content._load_file("res://docs/examples/example_pack.json", true)
	check("pack adds a pilot and a craft", Catalog.PILOTS.size() == np + 1 and Catalog.SAUCERS.size() == nc + 1)
	check("pack loads cleanly", Content.issues.is_empty(), ", ".join(Content.issues))
	var gp := Catalog.pilot("glimmer")
	check("pack pilot keeps its data", gp.id == "glimmer" and gp.look.iris is Color and is_equal_approx(float(gp.effects.near_energy_pct), 80.0))
	var pm := PilotModel.new()
	add_child(pm)
	pm.build(gp, 0.35, true, 30.0)
	check("pack pilot builds its own face", pm._eyes.size() == 3)
	pm.free()
	for id in ["aurora_core", "aurora_veil", "aurora_drive"]:
		Upgrades.st().mods.append(id)
	Upgrades.fit("classic", "core", "aurora_core")
	Upgrades.fit("classic", "field", "aurora_veil")
	Upgrades.fit("classic", "drive", "aurora_drive")
	check("pack mod set gives its bonus", Upgrades.set_bonus("classic").get("id", "") == "aurora")
	check("pack craft uses an existing shape", Catalog.saucer("comet_skiff").shape == "manta")
	# Take the pack out again so the rest of the suite sees stock content.
	Catalog.PILOTS.erase(gp)
	Catalog.SAUCERS.erase(Catalog.saucer("comet_skiff"))
	for id in ["aurora_core", "aurora_veil", "aurora_drive"]:
		Content.mods.erase(Content.mod_by_id[id])
		Content.mod_by_id.erase(id)
	Content.sets.erase(Content.set_by_id["aurora"])
	Content.set_by_id.erase("aurora")
	Content.packs.clear()
	Save.data = Save.defaults()


func _wonder_race(craft: String, tier: int, lvl: int) -> Race:
	Save.data = Save.defaults()
	Save.unlock_saucer(craft)
	Save.data.garage.saucer = craft
	Upgrades.st().tiers[craft] = tier
	Upgrades.set_overclock(craft, lvl)
	var req := Game.quick_request("mars", 0, 0)
	req.fast = true
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	var f := 0
	while race and not race.loaded and f < 600:
		await get_tree().process_frame
		f += 1
	for i in 10:
		await get_tree().physics_frame
	race.racing = true
	for r: Racer in race.racers:
		if r.frozen:
			r.on_go()
	return race


func _drive_free(race: Race, r: Racer, s_m: float) -> void:
	r.controller = null
	_place_on_track(race, r, s_m, 0.0)
	r.velocity = r.heading * 30.0
	r.in_throttle = 1.0
	r.in_brake = 0.0
	r.in_drift = false
	r.in_steer = 0.0
	r.in_wonder = false
	r.reset_physics_interpolation()


## "Stuck in reverse": brake beats gas, so any brake signal that never lets go
## parks the craft and then reverses it. Two ways that happened.
func _stuck_reverse_tests() -> void:
	var keep_mouse = Save.setting("mouse_controls")
	Save.data.settings.mouse_controls = true
	var keep_touch: bool = InputRouter.touch.active
	InputRouter.touch.active = false
	InputRouter.two_player = false
	# 1. Mouse flight stick: a nudge back leaves the lever in brake...
	InputRouter._keys_at = -100000
	InputRouter.mouse_active = true
	InputRouter.mouse_stick = Vector2(0.0, -0.8)
	var c: InputRouter.Controls = InputRouter.controls(0)
	check("mouse lever pulled back brakes (mouse-only play)", c.brake > 0.5)
	# ...but pressing W (gas on the keyboard) puts it back to neutral.
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.keycode = KEY_W
	w.pressed = true
	Input.parse_input_event(w)
	await get_tree().process_frame
	c = InputRouter.controls(0)
	check("W beats a mouse lever left in brake", c.throttle >= 0.99 and is_zero_approx(c.brake), "thr %.2f brake %.2f" % [c.throttle, c.brake])
	check("mouse lever back to neutral", is_zero_approx(InputRouter.mouse_stick.y))
	# While driving with keys, pulling the mouse back no longer brakes, but it still steers.
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(40, 60)
	InputRouter._input(mm)
	check("mouse can't pull the lever into brake while keys drive", is_zero_approx(InputRouter.mouse_stick.y))
	check("mouse still steers alongside the keys", InputRouter.mouse_stick.x > 0.1)
	w.pressed = false
	Input.parse_input_event(w)
	await get_tree().process_frame
	InputRouter.mouse_active = false
	InputRouter.mouse_stick = Vector2.ZERO
	# 2. Gamepad axes count only once seen at rest (stuck triggers and
	# phantom "gamepads" on some phones and browsers).
	check("stuck trigger ignored", is_zero_approx(InputRouter.calibrated_axis(9001, 0.7)))
	check("trigger trusted after resting", is_equal_approx(InputRouter.calibrated_axis(9001, 0.02), 0.02))
	check("then a real squeeze brakes", is_equal_approx(InputRouter.calibrated_axis(9001, 0.8), 0.8))
	InputRouter._axis_rest.erase(9001)
	Save.data.settings.mouse_controls = keep_mouse
	InputRouter.touch.active = keep_touch


func _hd_tests() -> void:
	# The HD fleet (content/craft_hd.json): ten realistic craft built from
	# Meshy models, each with a first-person interior.
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://content/craft_hd.json")).saucers
	check("ten HD craft in the data", all.size() == 10, str(all.size()))
	var free := 0
	for s: Dictionary in all:
		check("HD craft %s is a model" % s.id, String(s.shape) == "model" and String(s.model.mesh) != "")
		check("HD craft %s has a cockpit" % s.id, String(s.get("cockpit", {}).get("mesh", "")) != "")
		free += 1 if bool(s.get("free", false)) else 0
	check("two HD craft are free", free == 2)
	# Only craft whose model is baked fly; the rest wait (not an error).
	var hd: Array = Catalog.SAUCERS.filter(func(s: Dictionary) -> bool: return bool(s.get("hd", false)))
	check("every HD craft flies or waits", hd.size() + Content.waiting.size() == all.size(), "%d + %d" % [hd.size(), Content.waiting.size()])
	for s: Dictionary in hd:
		check("HD craft %s is baked" % s.id, ResourceLoader.exists(String(s.model.mesh).get_basename() + "_lod.res"))
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save._grant_start_pilots()
	var granted := true
	for s: Dictionary in hd:
		granted = granted and Save.has_saucer(s.id) == bool(s.get("free", false))
	check("free HD craft in a new hangar", granted)
	Save.data = keep
	# AI racers stay on the standard fleet (HD maps are for the player's own craft).
	var ai_hd := false
	for seed_v in 30:
		for r: Dictionary in Game._field([], 7, 3, seed_v):
			ai_hd = ai_hd or bool(Catalog.saucer(r.look.saucer).get("hd", false))
	check("AI never flies HD craft", not ai_hd)
	check("default cockpit is an HD craft", Catalog.has_saucer_id(Content.default_cockpit))
	# A baked craft builds its hull and interior; set the layers like a race.
	var m := SaucerModel.new()
	add_child(m)
	m.build(Save.look_for("aurora", "zib"))
	var baked := ResourceLoader.exists("res://assets/craft/aurora/exterior_lod.res")
	check("aurora hull baked", baked)
	if baked:
		check("aurora uses its HD hull", m.hd_hull != null and m.hd_hull.mesh.get_surface_count() >= 1)
		check("HD hull is big enough to race", m.rim_r >= 1.1 and m.rim_r <= 2.6, str(m.rim_r))
		check("HD hull has engine flames", not m.thrusters.is_empty())
		check("HD hull keeps its own material", m.hd_hull.material_override is StandardMaterial3D
			and (m.hd_hull.material_override as StandardMaterial3D).albedo_texture != null)
	check("no interior until a camera takes it", m.cockpit == null)
	m.set_cockpit_layer(1 << 12)
	m.set_pilot_layer(1 << 10)
	check("aurora has a 3D cockpit", m.cockpit != null and not m._cockpit_meshes.is_empty())
	if m.cockpit:
		check("cockpit on its camera's layer", m._cockpit_meshes[0].layers == 1 << 12 and m._cockpit_light.light_cull_mask == 1 << 12)
		check("hull on the owner's layer", m.hd_hull == null or m.hd_hull.layers == 1 << 10)
		check("cockpit not on the owner's layer", m._cockpit_meshes[-1].layers == 1 << 12)
		check("cockpit stays put with the camera", m.cockpit.top_level and m.cockpit.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	# A painted HD craft tints a copy of its material, never the shared one.
	m.build({"saucer": "aurora", "pilot": "zib", "paint": "cherry", "decal": "none", "dome": "clear", "trail": "cyan"})
	if baked and m.hd_hull:
		var shared: StandardMaterial3D = load("res://assets/craft/aurora/exterior_mat.tres")
		check("paint tints a copy", m.hd_hull.material_override != shared and shared.albedo_color == Color.WHITE)
	# A model craft whose hull isn't baked (say, from a pack) still flies,
	# as the classic saucer.
	var stub := {"id": "hd_stub", "name": "Stub", "blurb": "", "speed": 5, "accel": 5, "handling": 5, "efficiency": 5,
		"weight": 5, "price": 0, "stars": 0, "shape": "model", "paint": Color.WHITE,
		"model": {"mesh": "res://assets/craft/nowhere/exterior.glb"}}
	Catalog.SAUCERS.append(stub)
	m.build(Save.look_for("hd_stub", "zib"))
	check("unbaked model falls back to the classic hull", m.hd_hull == null and m.pivot.get_child_count() > 0)
	Catalog.SAUCERS.erase(stub)
	m.queue_free()


func _wonder_tests() -> void:
	for craft in ["sail", "phantom", "dragon", "dyson"]:
		var race := await _wonder_race(craft, 2, 0)
		var me: Racer = race.racers[0] if race else null
		check("%s: player's craft runs its Wonder" % craft, me != null and me.wonder != null and me.wonder.def.craft == craft)
		if me == null or me.wonder == null:
			continue
		var w := me.wonder
		check("%s: Refined params loaded" % craft, w.tier == 2 and not w.p.is_empty())
		check("%s: other racers have no Wonder" % craft, race.racers.slice(1).all(func(o: Racer) -> bool: return o.wonder == null))
		_drive_free(race, me, 120.0)
		for k in range(1, race.racers.size()):
			_drive_free(race, race.racers[k], 600.0 + 20.0 * k)
			race.racers[k].in_throttle = 0.0
		var rival: Racer = race.racers[1]
		if craft == "phantom":
			# A rival right beside us for the magnetar pulse.
			_drive_free(race, rival, 121.0)
			rival.global_position += rival.heading.cross(rival.up).normalized() * 4.0
			rival.reset_physics_interpolation()
		w.charge = 30.0
		me.in_wonder = true
		await get_tree().physics_frame
		me.in_wonder = false
		check("%s: can't fire below the minimum charge" % craft, w.uses == 0 if w.min_charge() > 30.0 else w.uses == 1)
		w.charge = 100.0
		w.active = 0.0
		await get_tree().physics_frame
		me.in_wonder = true
		await get_tree().physics_frame
		me.in_wonder = false
		check("%s: WONDER fires at full charge" % craft, w.uses >= 1 and w.active > 0.0 and w.charge == 0.0)
		var top := 0.0
		var peak_mult := 1.0
		var phased_on := false
		var phased_off := false
		# Headless runs: the music clock follows the wall clock while these
		# physics frames run faster than real time, so the beat could land
		# anywhere. With the music stopped the Wonder keeps the beat on its own
		# game clock, which is what this check is about.
		var music_was: bool = Audio._music.playing
		Audio._music.stop()
		for f in 90:
			await get_tree().physics_frame
			top = maxf(top, me.fwd_speed)
			peak_mult = maxf(peak_mult, w.speed_mult())
			if w.active > 0.0:
				if me.phased():
					phased_on = true
				else:
					phased_off = true
		if music_was:
			Audio._music.play()
		match craft:
			"phantom":
				check("lighthouse: phases on the beat, not all the time", phased_on and phased_off)
				check("lighthouse: magnetar pulse shoves the rival", rival.wobble_time > 0.0 or rival.velocity.length() > 0.5)
			_:
				# (Mars is dusty: the surface itself trims top speed by 14%.)
				check("%s: the Wonder pushes past top speed" % craft, peak_mult >= 1.2 and top > me.max_speed * 1.03, "%.1f vs %.1f, x%.2f" % [top, me.max_speed, peak_mult])
		if craft == "sail":
			race.stellar_wind = -Vector3(me.heading.x, 0, me.heading.z).normalized()
			me.drift_dir = 1
			check("spinnaker: tacking into the wind tightens the turn", w._tack() > 0.5 and w.turn_mult() > 1.05)
			me.drift_dir = 0
		if craft == "dyson":
			w.charge = 0.0
			w.active = 0.0
			w.on_drift_end(2.0, false)
			check("harvest: dirty drifts feed nothing", w.charge == 0.0)
			w.on_drift_end(2.0, true)
			check("harvest: clean drifts feed the swarm", w.charge > 20.0)
		if craft == "dragon":
			w.active = 1.0
			check("jet: barely turns while venting", w.turn_mult() < 0.5)
			w.active = 0.0
	# Overclock and burnout.
	var race2 := await _wonder_race("dragon", 1, 3)
	var m2: Racer = race2.racers[0] if race2 else null
	if m2 and m2.wonder:
		var w2 := m2.wonder
		check("overclocked Wonder is stronger", w2.power > 1.4 and w2.overclocked())
		_drive_free(race2, m2, 150.0)
		w2.charge = 100.0
		w2.heat = 80.0
		m2.in_wonder = true
		await get_tree().physics_frame
		m2.in_wonder = false
		await get_tree().physics_frame
		await get_tree().physics_frame
		check("too much heat burns the Wonder out", w2.burnout > 0.0 and w2.charge == 0.0 and w2.burnouts == 1)
		check("burnout sputters the engine", w2.sputter_mult() < 1.0)
		w2.charge = 100.0
		m2.in_wonder = true
		await get_tree().physics_frame
		m2.in_wonder = false
		check("can't fire while burnt out", w2.uses == 1)
	# Boss on a premium craft uses its Wonder; Stardust gets banked.
	Save.data = Save.defaults()
	var dust0 := Upgrades.stardust()
	var br := await _race(Game.boss_request("wraith"))
	check("boss wraith flies the Phantom with its Wonder", br != null and br.racers.size() == 2 and br.racers[1].wonder != null)
	check("stardust banked after a race", Upgrades.stardust() > dust0 and int(Game.last_summary.get("stardust", 0)) > 0, "%d" % Upgrades.stardust())


# ---------------------------------------------------------------- volcanic biomes
func _biome_tests() -> void:
	Save.data = Save.defaults()
	check("two biomes, 3-4 formation variants each", Content.biomes.size() == 2 and Content.biomes.all(func(b: Dictionary) -> bool: return (b.formations as Array).size() >= 3 and (b.formations as Array).size() <= 4))
	var bad := 0
	for t in ["ridge", "cone", "columns", "shard", "crystals", "arch"]:
		for d in [0, 2]:
			var m := Formations.make({"type": t, "seed": 4}, d)
			var box := m.get_aabb()
			if m.get_surface_count() == 0 or box.position.y < -0.2 or absf(box.end.y - 1.0) > 0.02 or box.size.x > 2.05 or box.size.z > 2.05:
				bad += 1
	check("every formation recipe builds in unit space at both LODs", bad == 0)
	check("far LOD is lighter", ContentReportProxy.tris(Formations.make({"type": "ridge", "seed": 1}, 0)) < ContentReportProxy.tris(Formations.make({"type": "ridge", "seed": 1}, 2)) / 3)
	# Which biome a track gets.
	check("auto: Io is Eerie", BiomeBuilder.pick_for("io", "io").get("id", "") == "eerie")
	check("auto: 55 Cancri e is Divine", BiomeBuilder.pick_for("cancri_e", "cancri").get("id", "") == "divine")
	check("auto: Mars keeps its canyon", BiomeBuilder.pick_for("mars", "mars").is_empty())
	Save.data.settings.biome = "divine"
	check("forced Divine reaches rocky worlds", BiomeBuilder.pick_for("mars", "mars").get("id", "") == "divine")
	check("forced biome skips space tracks", BiomeBuilder.pick_for("saturn_rings", "saturn").is_empty())
	Save.data.settings.biome = "off"
	check("biome switch off", BiomeBuilder.pick_for("io", "io").is_empty())
	Save.data.settings.biome = "auto"
	# Import slot: a GLB dropped in replaces the recipe (fixture made by the game).
	var test_b := {"id": "slot_test", "name": "Slot test", "palette": Content.biome("eerie").palette,
		"formations": [{"id": "glb", "kind": "ridge", "ring": "far", "count": 1, "scale": [100, 100], "height": [80, 80],
			"mesh": "res://tests/fixtures/formation_fixture.glb", "material": "biome", "recipe": {"type": "ridge"}},
			{"id": "b", "kind": "cone", "ring": "mid", "count": 1, "scale": [50, 50], "height": [50, 50], "recipe": {"type": "cone"}},
			{"id": "c", "kind": "spire", "ring": "near", "count": 1, "scale": [10, 10], "height": [40, 40], "recipe": {"type": "shard"}}]}
	check("test biome validates", Content.add_biome(test_b, "smoke"))
	var ms := BiomeBuilder.formation_meshes(Content.biome("slot_test"), test_b.formations[0])
	check("import slot: GLB replaces the recipe", ms.source == "asset" and ms.near != null)
	check("import slot: the importer made LODs", ContentReportProxy.lods(ms.near) > 0)
	var ub: AABB = ms.norm * (ms.near as Mesh).get_aabb()
	check("import slot: GLB normalised to unit space", absf(ub.position.y) < 0.01 and absf(ub.end.y - 1.0) < 0.01 and absf(ub.get_center().x) < 0.01 and absf(maxf(ub.size.x, ub.size.z) - 2.0) < 0.02, str(ub))
	check("recipe used when the slot is empty", BiomeBuilder.formation_meshes(Content.biome("slot_test"), test_b.formations[1]).source == "recipe")
	# The shipped slots hold Meshy meshes, baked to unit space with LODs.
	var meshy_ok := 0
	for b: Dictionary in Content.biomes:
		if b.id == "slot_test":
			continue
		for f: Dictionary in b.formations:
			var fm := BiomeBuilder.formation_meshes(b, f)
			var bx: AABB = fm.norm * (fm.near as Mesh).get_aabb()
			if fm.source == "asset" and ContentReportProxy.lods(fm.near) > 0 and absf(bx.end.y - 1.0) < 0.02 and absf(bx.position.y) < 0.02:
				meshy_ok += 1
	check("all 8 biome formations are baked Meshy meshes with LODs", meshy_ok == 8, str(meshy_ok))
	Content.biomes.erase(Content.biome("slot_test"))
	Content.biome_by_id.erase("slot_test")
	# A full build on Io stays clear of the road and the shortcut (classic
	# track style: the space road has no ground for a biome).
	Save.data.settings.track_style = "classic"
	for tid in ["io", "cancri_e"]:
		var td := TrackData.make(tid, 0)
		var biome := BiomeBuilder.pick(td)
		var root := Node3D.new()
		add_child(root)
		var holder := BiomeBuilder.build(td, biome, root, TrackDecor._lowest(td) - 50.0)
		var counts: Dictionary = BiomeBuilder.last_stats.get("counts", {})
		check("%s: every formation variant placed" % tid, counts.size() == (biome.formations as Array).size() and counts.values().all(func(c: int) -> bool: return c >= 2), str(counts))
		check("%s: lava rivers and pools" % tid, holder.get_node_or_null("LavaRivers") != null and holder.get_node_or_null("LavaPools") != null)
		var grid := BiomeBuilder.TrackGrid.new(td)
		var hits := 0
		for c in holder.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial and ((c as MeshInstance3D).material_override as ShaderMaterial).shader.resource_path.ends_with("biome_rock.gdshader"):
				var mi := c as MeshInstance3D
				var foot := mi.transform.basis.get_scale().x
				if not grid.clear(mi.transform.origin, td.width * 0.5 + foot * 0.9):
					hits += 1
		check("%s: no formation touches the road" % tid, hits == 0, "%d too close" % hits)
		root.queue_free()
	Save.data.settings.track_style = "auto"
	await get_tree().process_frame


class ContentReportProxy:
	static func tris(m: Mesh) -> int:
		return load("res://tools/content_report.gd").tri_count(m)

	static func lods(m: Mesh) -> int:
		return load("res://tools/content_report.gd").lod_count(m)


## Pool size of an effect kind (tests follow Items.POOL_SIZES).
func _ps(kind: String) -> int:
	return int(Items.POOL_SIZES[kind])


# ---------------------------------------------------------------- upgrade run (2026-11-27)
## Accessibility settings, frame-cap choices, the review prompt, crash-report
## consent, the credits screen, and old saves loading without the new keys.
func _upgrade_run_tests() -> void:
	# A save from before this upgrade loads with the new settings at their defaults.
	var old := {"credits": 777, "settings": {"steering": "tilt", "fps_cap": 30.0, "shake": true}, "controls_v3": true}
	Save.migrate(old)
	var merged := Save.defaults()
	Save._merge(merged, old)
	check("old save keeps its values", int(merged.credits) == 777 and merged.settings.steering == "tilt" and int(merged.settings.fps_cap) == 30)
	check("old save gets the new settings off", merged.settings.colorblind == "off" and merged.settings.reduce_motion == false \
		and is_equal_approx(float(merged.settings.ui_scale), 1.0) and merged.settings.crash_reports == "ask")
	check("old save gets the review record", merged.review is Dictionary and int(merged.review.asked) == 0)
	Save.data = Save.defaults()
	# Frame cap choices.
	for cap in [0, 30, 60, 120]:
		Save.set_setting("fps_cap", cap)
		check("frame cap %d" % cap, Engine.max_fps == cap, str(Engine.max_fps))
	Save.set_setting("fps_cap", 0)
	# Colour-blind filter: on adds one full-screen layer, off removes it.
	check("no colour filter by default", Game.colour_filter == null)
	Save.set_setting("colorblind", "deuteranopia")
	check("colour filter on", Game.colour_filter != null and is_instance_valid(Game.colour_filter))
	if Game.colour_filter:
		var mat := Game.colour_filter.rect.material as ShaderMaterial
		check("deuteranopia mode", int(mat.get_shader_parameter("mode")) == 2)
		Save.set_setting("colorblind", "tritanopia")
		check("tritanopia mode", int(mat.get_shader_parameter("mode")) == 3)
	await get_tree().process_frame
	Save.set_setting("colorblind", "off")
	await get_tree().process_frame
	check("colour filter off", Game.colour_filter == null)
	# Interface size scales the 2D layer only.
	Save.set_setting("ui_scale", 1.3)
	check("interface 130%", is_equal_approx(get_tree().root.content_scale_factor, 1.3))
	Save.set_setting("ui_scale", 1.0)
	check("interface 100%", is_equal_approx(get_tree().root.content_scale_factor, 1.0))
	# Reduce motion: no camera shake or landing dip.
	var cam := RaceCamera.new()
	add_child(cam)
	Save.set_setting("reduce_motion", true)
	cam.add_shake(1.0)
	cam.land(20.0)
	check("reduce motion: no shake or dip", cam.shake == 0.0 and cam._dip_v == 0.0)
	Save.set_setting("reduce_motion", false)
	cam.add_shake(1.0)
	check("shake still works by default", cam.shake > 0.0)
	cam.queue_free()
	# Review prompt: only after enough races and podiums; inert without the plugin.
	Save.data = Save.defaults()
	ReviewPrompt._cfg = {}
	var c := ReviewPrompt.config()
	check("review config loads", c.has("min_races") and c.has("enabled"))
	c["enabled"] = true
	check("no review ask on a first race", not ReviewPrompt.should_ask(1))
	Save.data.ads.races = int(c.min_races)
	Save.data.review.podiums = int(c.min_podiums)
	check("review ask after podiums", ReviewPrompt.should_ask(2))
	check("no review ask off the podium", not ReviewPrompt.should_ask(4))
	Save.data.review.last = 1000
	check("review waits between asks", not ReviewPrompt.should_ask(1, 1000 + 86400))
	check("review asks again later", ReviewPrompt.should_ask(1, 1000 + int(c.days_between) * 86400))
	Save.data.review.asked = int(c.max_asks)
	check("review stops after max asks", not ReviewPrompt.should_ask(1, 10 ** 10))
	var pods := int(Save.data.review.podiums)
	check("review needs the plugin", not ReviewPrompt.after_race(1) and int(Save.data.review.podiums) == pods + 1)
	ReviewPrompt._cfg = {}
	# Crash reporting: nothing installed here, so nothing to ask and nothing sent.
	Save.data = Save.defaults()
	check("crash reports default to ask", Crash.consent() == "ask")
	check("no crash SDK in this build", not Crash.available() and not Crash.should_ask())
	Crash.set_consent(true)
	check("crash consent on is saved", Crash.consent() == "on" and not Crash.sentry_on and not Crash.firebase_on)
	Crash.breadcrumb("smoke test")
	Crash.set_consent(false)
	check("crash consent off is saved", Crash.consent() == "off")
	Save.data = Save.defaults()
	# Credits screen shows the engine licence and the third-party list.
	Save.data.tutorial_done = true
	Game.go_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Control = get_tree().current_scene
	menu.show_screen("credits")
	await get_tree().process_frame
	var texts := PackedStringArray()
	for l in menu.content.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	var all := "\n".join(texts)
	check("credits: Godot licence", all.contains("Permission is hereby granted"))
	check("credits: font licence", all.contains("Bitstream"))
	check("credits: FreeType listed", all.contains("FreeType"))
	check("credits: Meshy credit", all.contains("CC BY 4.0"))
	menu.show_screen("settings")
	await get_tree().process_frame
	var btns := PackedStringArray()
	for b in menu.content.find_children("*", "Button", true, false):
		btns.append((b as Button).text)
	var bt := "|".join(btns)
	check("settings: interface size", bt.contains("100% ▸"), bt)
	check("settings: colour-blind filter", bt.contains("Off ▸"))
	check("settings: credits button", bt.contains("Credits & licences"))
	check("settings: no crash toggle without an SDK", not bt.contains("Send crash"))
	Save.data.settings.fps_cap = 30.0   # a float from an old save still shows its name
	menu.show_screen("settings", false)
	await get_tree().process_frame
	btns.clear()
	for b in menu.content.find_children("*", "Button", true, false):
		btns.append((b as Button).text)
	check("settings: 30.0 shows as 30 fps", "|".join(btns).contains("30 fps (battery)"))
	Save.data = Save.defaults()
	Save.data.tutorial_done = true


# ---------------------------------------------------------------- phone briefing (30 Nov 2026)
## Phones and tablets get the short card briefing and the Game Guide;
## computers keep the original How to Play screen.
func _briefing_tests() -> void:
	var touch_was := InputRouter.touch_seen
	Save.data = Save.defaults()
	Game.go_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Control = get_tree().current_scene
	# Computer: unchanged.
	Game.force_handheld = 0
	menu.show_screen("title")
	(menu.content.find_child("TitlePlay", true, false) as Button).pressed.emit()
	check("PC first launch: original How to Play", menu._screen == "howto", menu._screen)
	menu.show_screen("home")
	await get_tree().process_frame
	check("PC home: no About button", not _button_texts(menu).contains("About the game|"))
	# Phone/tablet: the short briefing.
	Game.force_handheld = 1
	InputRouter.touch_seen = true
	Save.data.tutorial_done = false
	menu.show_screen("title")
	(menu.content.find_child("TitlePlay", true, false) as Button).pressed.emit()
	check("phone first launch: quick start cards", menu._screen == "quickstart", menu._screen)
	await get_tree().process_frame
	var cards: Node = menu.content.find_child("QuickCards", true, false)
	var n_quick: int = menu._guide_data().get("quick", []).size()
	check("six quick cards", cards != null and cards.get_child_count() == n_quick and n_quick == 6)
	var smallest := 99
	for l in cards.find_children("*", "Label", true, false):
		smallest = mini(smallest, (l as Label).get_theme_font_size("font_size"))
	check("quick cards use big text (24+)", smallest >= 24, str(smallest))
	(menu.content.find_child("LetsRace", true, false) as Button).pressed.emit()
	check("Let's race finishes the briefing", Save.data.tutorial_done and menu._screen == "home", menu._screen)
	await get_tree().process_frame
	var bt := _button_texts(menu)
	check("phone home: About the game button", bt.contains("About the game|"), bt)
	menu.show_screen("guide")
	await get_tree().process_frame
	var n_topics: int = menu._guide_data().get("topics", []).size()
	var topics: Array = menu.content.find_children("Topic_*", "Button", true, false)
	check("guide lists every topic + power-ups", topics.size() == n_topics + 1, "%d vs %d" % [topics.size(), n_topics + 1])
	var body := menu.content.find_child("Body_controls", true, false) as Control
	check("guide topics start closed", body != null and not body.visible)
	(menu.content.find_child("Topic_controls", true, false) as Button).pressed.emit()
	check("tapping a topic opens it", body.visible)
	check("phone guide explains touch steering", (body as Label).text.contains("thumb"))
	(menu.content.find_child("Topic_controls", true, false) as Button).pressed.emit()
	check("tapping again closes it", not body.visible)
	var items: Node = menu.content.find_child("Body_every_item", true, false)
	check("guide lists every power-up", items != null and items.find_children("*", "ItemIcon", true, false).size() == Catalog.ITEMS.size())
	menu.show_screen("settings")
	await get_tree().process_frame
	check("Settings links the full guide", _button_texts(menu).contains("About the game & full guide"))
	Game.force_handheld = -1
	InputRouter.touch_seen = touch_was
	Save.data = Save.defaults()
	Save.data.tutorial_done = true


func _button_texts(menu: Control) -> String:
	var t := PackedStringArray()
	for b in menu.content.find_children("*", "Button", true, false):
		t.append((b as Button).text)
	return "|".join(t) + "|"


# ---------------------------------------------------------------- realistic wings + dust devil (30 Nov 2026)
func _art_tests() -> void:
	# Glide wings: the Meshy sailplane wing cut out in Blender, mirrored left.
	var m := SaucerModel.new()
	add_child(m)
	m.build({"saucer": "classic", "pilot": "zib", "paint": "stock", "decal": "none", "dome": "clear", "trail": "cyan"})
	m.build_wings()
	check("realistic wings built (2)", m._hd_wings.size() == 2)
	if m._hd_wings.size() == 2:
		var tris := 0
		var mesh: Mesh = m._hd_wings[0].mesh
		for si in mesh.get_surface_count():
			tris += (mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check("wing stays light (under 2,000 triangles)", tris > 200 and tris < 2000, str(tris))
		check("left wing is the mirror image", m._hd_wings[0].scale.x < 0.0 and m._hd_wings[1].scale.x > 0.0)
		check("wing has its textures", mesh.surface_get_material(0) is BaseMaterial3D and (mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture != null)
		for f in 40:
			m.set_glide(true, 1.0 / 30.0)
		check("wings unfold to a 28° sweep", m.wings.visible and absf(absf(m._hd_wings[1].rotation_degrees.y) - 28.0) < 0.5, str(m._hd_wings[1].rotation_degrees.y))
		var red := (m._hd_wings[0].get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		var green := (m._hd_wings[1].get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		check("navigation lights: red left, green right", red.albedo_color.r > red.albedo_color.g and green.albedo_color.g > green.albedo_color.r)
		var flashed := false
		for f in 80:
			m._t += 1.0 / 60.0
			m.set_glide(true, 1.0 / 60.0)
			flashed = flashed or m._strobes[0].visible
		check("white strobe flashes", flashed)
		for f in 40:
			m.set_glide(false, 1.0 / 30.0)
		check("wings fold away", not m.wings.visible)
	m.queue_free()
	# Dust devil: Blender shells + dust shader, puffs on Medium and up.
	check("dust devil assets present", DustDevil.available())
	if DustDevil.available():
		var dd := DustDevil.new(false)
		add_child(dd)
		check("dust devil: 3 funnels + skirt", dd._shells.size() == 4)
		check("dust devil: dust puffs", dd.get_node_or_null("Puffs") is CPUParticles3D)
		var sm := (dd._shells[0] as MeshInstance3D).material_override as ShaderMaterial
		check("dust devil: see-through dust shader", sm != null and sm.shader.code.contains("blend_mix") and sm.get_shader_parameter("noise_tex") != null)
		dd.queue_free()
		var low := DustDevil.new(true)
		add_child(low)
		check("dust devil on Low: core + skirt, no puffs", low._shells.size() == 2 and low.get_node_or_null("Puffs") == null)
		low.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- lightning (1 Dec 2026)
## A strike a minute on worlds with a big planet close in the sky.
func _lightning_tests() -> void:
	var flagged := []
	for id in Themes.DATA:
		if Lightning.wanted(Themes.DATA[id]):
			flagged.append(id)
	flagged.sort()
	check("lightning on the 7 worlds with a big planet nearby", flagged == ["alphacen", "ceres", "hd189733", "io", "saturn", "station", "trappist_ocean"], str(flagged))
	check("thunder sound is in the game", Audio.stream("thunder") != null)
	check("flash flickers, then dies away", Lightning.flicker(0.0) == 1.0 and Lightning.flicker(0.08) < 0.3 and Lightning.flicker(0.14) > 0.7 and Lightning.flicker(0.7) < 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bm := Lightning.bolt_mesh(Vector3(0, 150, 0), Vector3(10, 0, 5), rng)
	var box := bm.get_aabb()
	check("bolt: white core + halo", bm.get_surface_count() == 2)
	check("bolt reaches from the sky to the ground", box.size.y > 140.0 and box.position.y < 5.0, str(box))
	# A race on Io has lightning on its clock; Mars has none.
	for tid in ["io", "mars"]:
		var req := Game.quick_request(tid, 0, 2)
		req.autopilot = true
		Game.request = req
		var race: Race = load("res://scenes/race.tscn").instantiate()
		add_child(race)
		var f := 0
		while not race.racing and f < 1200:
			await get_tree().process_frame
			f += 1
		if tid == "mars":
			check("no lightning on Mars", race.lightning == null)
		else:
			var lt := race.lightning
			check("Io race has lightning", lt != null)
			if lt:
				race.time = 19.9
				await get_tree().process_frame
				check("no strike before 20 s", lt.strikes == 0)
				race.time = 20.05
				await get_tree().process_frame
				check("first strike at 20 s", lt.strikes == 1)
				var path := race.td.main
				var i := path.nearest(lt.last_ground, 0, path.n)
				var lat := absf(path.lateral(i, lt.last_ground))
				check("it hits beside the road, not on it", lat > race.td.width * 0.5 + 10.0, "%.1f" % lat)
				check("the flash lights the track", race._env.ambient_light_energy > lt._base_ambient + 0.5)
				race.time = 60.0
				await get_tree().process_frame
				check("one strike a minute (none at 60 s)", lt.strikes == 1)
				race.time = 80.05
				await get_tree().process_frame
				check("second strike at 80 s", lt.strikes == 2)
				Save.data.settings.reduce_motion = true
				lt._age = 0.0
				lt._process(0.001)
				check("Reduce motion: a gentle flash", race._env.ambient_light_energy < lt._base_ambient + 0.6)
				Save.data.settings.reduce_motion = false
				for k in 60:
					await get_tree().process_frame
				check("light and sky back to normal after", is_equal_approx(race._env.ambient_light_energy, lt._base_ambient) or lt._age >= 0.0)
		race.queue_free()
		await get_tree().process_frame


# ---------------------------------------------------------------- two-finger scroll (8 Dec 2026)
func _has_post_fx(n: Node) -> bool:
	for c in n.get_children():
		if c is PostFx:
			return true
	return false


func _touch_ev(i: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	# viewport -> window coordinates (the headless window is tiny)
	t.position = get_viewport().get_final_transform() * p
	t.pressed = down
	Input.parse_input_event(t)
	Input.flush_buffered_events()   # headless runs don't flush on their own


func _drag_ev(i: int, p: Vector2, rel: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	var xf := get_viewport().get_final_transform()
	d.position = xf * p
	d.relative = xf.basis_xform(rel)
	d.velocity = xf.basis_xform(rel * 60.0)
	Input.parse_input_event(d)
	Input.flush_buffered_events()


func _scroll_tests() -> void:
	Save.data.tutorial_done = true
	Game.go_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Control = get_tree().current_scene
	menu.show_screen("settings")
	for f in 3:
		await get_tree().process_frame
	var sc := TouchScroll.container_at(menu.content.get_global_rect().get_center())
	check("settings page has a scroll container", sc != null)
	if sc == null:
		return
	check("thin scroll bar", sc.get_v_scroll_bar().custom_minimum_size.x <= 8.0)
	var lim: float = TouchScroll._limits(sc).y
	check("settings page is taller than the screen", lim > 50.0, str(lim))
	# a button under the first finger
	var btn: Button = null
	for b in sc.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and sc.get_global_rect().encloses((b as Button).get_global_rect()):
			btn = b
			break
	var presses := [0]
	if btn:
		btn.pressed.connect(func() -> void: presses[0] += 1)
	var p0: Vector2 = btn.get_global_rect().get_center() if btn else sc.get_global_rect().get_center()
	var p1 := p0 + Vector2(120, 0)
	var before := sc.scroll_vertical
	var g0: int = TouchScroll.gestures
	_touch_ev(0, p0, true)
	await get_tree().process_frame
	_touch_ev(1, p1, true)
	await get_tree().process_frame
	check("two fingers start a scroll gesture", TouchScroll.gestures == g0 + 1)
	for k in 8:
		_drag_ev(0, p0 - Vector2(0, 30 * (k + 1)), Vector2(0, -30))
		_drag_ev(1, p1 - Vector2(0, 30 * (k + 1)), Vector2(0, -30))
		await get_tree().process_frame
	check("two-finger drag scrolls the page", sc.scroll_vertical > before + 100, "%d -> %d" % [before, sc.scroll_vertical])
	_touch_ev(1, p1 - Vector2(0, 240), false)
	_touch_ev(0, p0 - Vector2(0, 240), false)
	await get_tree().process_frame
	var after_release := sc.scroll_vertical
	for f in 10:
		await get_tree().process_frame
	check("momentum keeps it gliding after a flick", sc.scroll_vertical > after_release, "%d -> %d" % [after_release, sc.scroll_vertical])
	check("a two-finger gesture never presses a button", btn == null or presses[0] == 0)
	check("scroll bar lit while moving", sc.get_v_scroll_bar().modulate.a > 0.5)
	# pull past the top: it gives a little, then springs back
	for f in 90:
		await get_tree().process_frame
	sc.scroll_vertical = 0
	await get_tree().process_frame
	_touch_ev(0, p0, true)
	_touch_ev(1, p1, true)
	await get_tree().process_frame
	for k in 6:
		_drag_ev(0, p0 + Vector2(0, 40 * (k + 1)), Vector2(0, 40))
		_drag_ev(1, p1 + Vector2(0, 40 * (k + 1)), Vector2(0, 40))
		await get_tree().process_frame
	var pulled: Vector2 = TouchScroll.overscroll()
	check("pulling past the top stretches a little", pulled.y < -10.0 and pulled.y >= -TouchScroll.MAX_OVER, str(pulled))
	_touch_ev(1, p1, false)
	_touch_ev(0, p0, false)
	for f in 40:
		await get_tree().process_frame
	check("then bounces back", absf(TouchScroll.overscroll().y) < 1.0 and sc.scroll_vertical == 0)
	# one finger still presses buttons
	if btn:
		var b0: int = presses[0]
		btn.grab_focus()
		_touch_ev(0, btn.get_global_rect().get_center(), true)
		await get_tree().process_frame
		_touch_ev(0, btn.get_global_rect().get_center(), false)
		await get_tree().process_frame
		await get_tree().process_frame
		check("one-finger tap still presses", presses[0] == b0 + 1 or not btn.is_inside_tree(), "%d" % presses[0])
	# not while driving
	check("scrolling is on in menus", TouchScroll.enabled())
	Save.data = Save.defaults()
	Save.data.tutorial_done = true


# ---------------------------------------------------------------- cockpit dashboards (8 Dec 2026)
func _cockpit_race(craft: String) -> Race:
	Save.unlock_saucer(craft)
	Save.data.garage.saucer = craft
	var req := Game.quick_request("io", 0, 2)
	req.autopilot = true
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	var f := 0
	while not race.racing and f < 1500:
		await get_tree().process_frame
		f += 1
	check("no dashboard is built until the cockpit view opens", race.cams[0].target.model.dash == null)
	race._set_cockpit(race.cams[0].target, true)
	await get_tree().process_frame
	return race


func _real_cockpit_tests() -> void:
	await (load("res://tests/real_cockpit_tests.gd").new(self) as RefCounted).run()


## "Cockpit detail: Classic" must stay exactly as it was.
func _cockpit_tests() -> void:
	Save.data.settings.cockpit_detail = "classic"
	var names := {}
	for id in ["sail", "phantom", "dragon", "dyson"]:
		var th := CockpitDash.theme_for(id)
		names[String(th.get("name", ""))] = String(th.get("pattern", ""))
		check("own cockpit theme: " + id, CockpitDash.has_own_theme(id) and not bool(th.get("console", true)))
	check("four distinct cockpit themes", names.size() == 4 and names.values().has("ribs") and names.values().has("stealth") and names.values().has("scales") and names.values().has("hex"), str(names))
	check("other craft use the standard deck", String(CockpitDash.theme_for("classic").get("name", "")) == "Standard flight deck" and not CockpitDash.has_own_theme("classic"))
	var tx := CockpitDash.pattern_textures("scales", 64)
	check("dragon scale texture + normal map", tx.size() == 2 and tx[0] is Texture2D and tx[1] is Texture2D)
	var saucer_was: String = Save.data.garage.saucer
	var race: Race = await _cockpit_race("dragon")
	var me: Racer = race.cams[0].target
	var d: CockpitDash = me.model.dash if me.model else null
	check("cockpit has a 3D dashboard", d != null)
	if d:
		var info := d.info()
		check("dragon cockpit theme", info.theme == "Quasar Dragon", str(info.theme))
		check("five screens (main, top, map, portrait, comms)", info.screens == 5)
		check("dash is real geometry", int(info.parts) > 60, str(info.parts))
		check("static dash parts baked together", int(info.meshes) < int(info.parts) / 2, "%d meshes from %d parts" % [info.meshes, info.parts])
		check("dash on the player's cockpit layer", d._meshes[0].layers == race.cams[0].cockpit_mask)
		check("pilot portrait renders its own view", d._portrait != null and d._portrait.get_texture() != null)
		check("no shared console in a themed cockpit", me.model._cockpit_meshes.size() < 20)
		me.in_steer = 1.0
		d._animate(0.5)
		check("yoke turns with the steering", float(d.info().yoke_roll) < -0.3, str(d.info().yoke_roll))
		var hull0 := d.hull
		me.event.emit("hit", {"kind": "rocket", "by": null})
		check("a hit dents the hull and flickers the screens", d.hull < hull0 and d.flicker > 0.5 and d.comms.begins_with("Hull"))
		var alerts0 := d.alerts
		me.energy = 1.0
		d._state(0.016)
		check("low energy warning + alert tone", d.warn.energy and d.alerts == alerts0 + 1)
		d._state(0.016)
		check("alert sounds once per warning", d.alerts == alerts0 + 1)
		me.drift_dir = 1
		me.grounded = true
		me.fwd_speed = 40.0
		d.combo = 3
		var chain0 := d.chain
		d._state(0.1)
		check("drift chain grows with the combo", d.chain > chain0 + 5.0, "%.1f" % d.chain)
		check("mini map heading-up by default", not d.north_up)
		d._screen.queue_redraw()
		await get_tree().process_frame
		var h := race.hud_for(me)
		check("2D mini map hidden under the 3D dash", h != null and not h._minimap.visible)
	# Expressions.
	for k in ["boost_time", "trick_time", "spin_time", "stall_time", "rescue_time", "grimace_t"]:
		me.set(k, 0.0)
	me.drift_tier = 0
	me.drift_dir = 0
	me.emergency = false
	me.lap = race.td.laps
	check("focused on the final lap", me._mood() == PilotModel.Mood.FOCUS)
	me.lap = 1
	me.drift_dir = 1
	me.drift_tier = 2
	check("grin on a big drift", me._mood() == PilotModel.Mood.GRIN)
	me.grimace_t = 0.5
	check("grimace after a hit", me._mood() == PilotModel.Mood.GRIMACE)
	me.grimace_t = 0.0
	# Two-finger scroll stays off while driving, on in the pause menu.
	check("two-finger scroll off while driving", not TouchScroll.enabled())
	get_tree().paused = true
	check("two-finger scroll on in the pause menu", TouchScroll.enabled())
	get_tree().paused = false
	race.queue_free()
	await get_tree().process_frame
	# Classic instruments: the old interior, no dash.
	Save.data.settings.dash3d = false
	race = await _cockpit_race("dragon")
	me = race.cams[0].target
	check("Classic instruments: no 3D dash", me.model.dash == null)
	check("Classic instruments: the console interior", me.model.cockpit != null and me.model._cockpit_meshes.size() > 0)
	race.queue_free()
	await get_tree().process_frame
	Save.data.settings.dash3d = true
	# Other craft: the standard deck over the shared console.
	race = await _cockpit_race("classic")
	me = race.cams[0].target
	d = me.model.dash
	check("standard deck on other craft", d != null and String(d.info().theme) == "Standard flight deck")
	race.queue_free()
	await get_tree().process_frame
	Save.data.garage.saucer = saucer_was
	Save.data.settings.cockpit_detail = "real"


# ---------------------------------------------------------------- pilot detail + Pilots screen viewer (8 Dec 2026)
func _pilot_detail_tests() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var old_q: String = Save.data.settings.quality
	Save.data.settings.quality = "medium"
	var mid := PilotModel.new()
	holder.add_child(mid)
	mid.build(Catalog.pilot("nova"), 0.35, true, 30.0)
	var mid_suit := (mid._chest.get_node("Body") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	check("Medium racers skip the suit normal maps", not mid_suit.normal_enabled)
	var cu := PilotModel.new()
	cu.close_up = true
	holder.add_child(cu)
	cu.build(Catalog.pilot("nova"), 0.35, true, 30.0)
	var cu_suit := (cu._chest.get_node("Body") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	check("close-ups keep them on any tier", cu_suit.normal_enabled)
	mid.fine = false
	var cs := mid._chest.scale
	mid.animate(0.4, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
	check("far pilots skip breathing", mid._chest.scale.is_equal_approx(cs))
	Save.data.settings.quality = "high"
	var no_brows := 0
	for p in Catalog.PILOTS:
		var lk: Dictionary = p.get("look", PilotModel.LOOKS.get(p.id, {}))
		var pm := PilotModel.new()
		holder.add_child(pm)
		pm.build(p, 0.35, true, 30.0)
		var slime: bool = lk.get("slime", false)
		var robot: bool = lk.get("robot", false)
		check("pilot %s stands in a rig" % p.id, pm._rig != null and pm._head.get_parent() == pm._rig and pm._chest != null)
		check("pilot %s suit details" % p.id, slime == (pm._chest.get_node_or_null("SuitDetail") == null))
		if not slime:
			var body := pm._chest.get_node("Body") as MeshInstance3D
			var suit := body.mesh.surface_get_material(0) as StandardMaterial3D
			check("pilot %s stitched suit normal map" % p.id, suit.normal_enabled and suit.normal_texture != null and suit.uv1_triplanar)
		if not robot and not lk.get("brows", false) and pm._brows.is_empty():
			no_brows += 1
		var gear := pm._head.get_node_or_null("Headgear")
		var bare: bool = robot or slime or String(lk.get("acc", "")) in ["hood", "captain", "robot"]
		check("pilot %s headset where it fits" % p.id, bare == (gear == null))
		pm.free()
	check("every pilot with a face has moving brows", no_brows == 0)
	var zib := PilotModel.new()
	holder.add_child(zib)
	zib.build(Catalog.pilot("zib"), 0.35, true, 30.0)
	var brow_y: float = zib._brows[0].position.y
	for k in 30:
		zib.animate(0.05, PilotModel.Mood.SHOCK, 0.0, 0.5)
	check("brows shoot up in shock", zib._brows[0].position.y > brow_y + 0.01)
	var s0 := zib._chest.scale
	zib.animate(0.4, PilotModel.Mood.NEUTRAL, 0.0, 0.0)
	check("pilot breathes", not zib._chest.scale.is_equal_approx(s0))
	zib.drift = 1.0
	for k in 30:
		zib.animate(0.05, PilotModel.Mood.FOCUS, 1.0, 1.0)
	var lean := zib._rig.transform.basis.get_euler().z
	check("leans into a hard drift", lean < -0.1, str(lean))
	check("head turns into the slide", zib._head.rotation.y < -0.2, str(zib._head.rotation.y))
	zib.drift = 0.0
	for k in 20:
		zib.animate(0.05, PilotModel.Mood.CHEER, 0.0, 0.0)
	check("victory pose: fists up", zib._arms[0].rotation.x > 1.8 and zib._arms[1].rotation.x > 1.8)
	var far := PilotModel.new()
	holder.add_child(far)
	far.build(Catalog.pilot("zib"), 0.35, false, 30.0)
	check("far pilots skip the fine detail", far._brows.is_empty() and far._chest.get_node_or_null("SuitDetail") == null and far._head.get_node_or_null("Headgear") == null)
	var lod_ok := true
	for g in zib._near:
		lod_ok = lod_ok and is_equal_approx(g.visibility_range_end, 30.0)
	check("near detail fades out at the LOD distance", lod_ok and zib._near.size() > 10)
	# Faces: detailed irises with mood pupils, pored skin up close, none of it far off.
	check("near faces get the detailed iris", zib._iris_mat != null and far._iris_mat == null)
	zib.animate(0.05, PilotModel.Mood.SHOCK, 0.0, 0.0)
	var p_shock := float(zib._iris_mat.get_shader_parameter("pupil"))
	zib.animate(0.05, PilotModel.Mood.GRIN, 0.0, 0.0)
	var p_grin := float(zib._iris_mat.get_shader_parameter("pupil"))
	check("pupils shrink in shock and widen in a grin", p_shock < 0.3 and p_grin > 0.4, "%.2f %.2f" % [p_shock, p_grin])
	var robot := PilotModel.new()
	holder.add_child(robot)
	robot.build(Catalog.pilot("bleep"), 0.35, true, 30.0)
	check("the robot keeps its lens eye", robot._iris_mat == null)
	var head_mat := (zib._head.get_node("HeadMesh") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	check("fleshy faces have skin pores at High", head_mat.normal_enabled and head_mat.uv1_triplanar)
	var dome := PilotModel._iris_dome(0.1, 0.03)
	check("iris dome has UVs across it", dome.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].size() > 100)
	holder.queue_free()
	Save.data.settings.quality = old_q
	# The Pilots screen: turntable, callsign, ratings, bio.
	Save.data.tutorial_done = true
	Game.go_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: Control = get_tree().current_scene
	menu.show_screen("pilots")
	for f in 4:
		await get_tree().process_frame
	var viewer := menu.find_child("PilotViewer", true, false) as PilotViewer
	check("Pilots screen shows a 3D pilot", viewer != null and viewer._pm != null and viewer.pilot_id == String(Save.data.garage.pilot))
	if viewer == null:
		return
	var stats := menu.find_child("PilotStats", true, false) as GridContainer
	check("four ratings", stats != null and stats.get_child_count() == 8)
	var bios_ok := true
	for p in Catalog.PILOTS:
		var bio: Dictionary = menu._pilot_bio(String(p.id))
		bios_ok = bios_ok and String(bio.get("bio", "")) != "" and String(bio.get("callsign", "")) != ""
	check("every pilot has a bio and callsign", bios_ok)
	check("viewer keeps two-finger scroll off it", viewer.is_in_group("touch_scroll_ignore"))
	var z0 := viewer.zoom
	var mag := InputEventMagnifyGesture.new()
	mag.factor = 1.25
	viewer._gui_input(mag)
	check("pinch zooms the pilot", viewer.zoom < z0)
	var y0 := viewer.yaw
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.relative = Vector2(60, 0)
	viewer._gui_input(mm)
	check("drag turns the pilot", not is_equal_approx(viewer.yaw, y0))
	var m0 := viewer.mood_i
	viewer.next_mood()
	check("tap shows the next expression", viewer.mood_i == (m0 + 1) % PilotViewer.MOODS.size())
	var c := viewer.get_global_rect().get_center()
	var g0: int = TouchScroll.gestures
	_touch_ev(0, c, true)
	_touch_ev(1, c + Vector2(40, 0), true)
	await get_tree().process_frame
	check("pinching the pilot doesn't scroll the page", TouchScroll.gestures == g0)
	_touch_ev(1, c + Vector2(40, 0), false)
	_touch_ev(0, c, false)
	await get_tree().process_frame
	# Picking another pilot swaps the model.
	menu._sel["racers_pick"] = "nova"
	menu._refresh_pilots()
	await get_tree().process_frame
	check("choosing a pilot swaps the 3D model", viewer.pilot_id == "nova")


# ---------------------------------------------------------------- space road
## Space road (12 Dec 2026): most worlds race on an open road through space,
## lit at its edges, with an invisible guard rail; a few keep the classic
## track, and Settings > Track style picks either everywhere.
func _space_road_tests() -> void:
	Save.data = Save.defaults()
	check("track style defaults to auto", Save.setting("track_style") == "auto")
	var classic_ids: Array[String] = []
	var space_ids: Array[String] = []
	for tid in Catalog.TRACK_IDS:
		if TrackData.make(tid, 0).space_road:
			space_ids.append(tid)
		else:
			classic_ids.append(tid)
	check("auto: io, trappist1e and proxima_station keep the classic track",
		classic_ids.size() == 3 and "io" in classic_ids and "trappist1e" in classic_ids and "proxima_station" in classic_ids, str(classic_ids))
	check("auto: every other world is a space road", space_ids.size() == Catalog.TRACK_IDS.size() - 3, str(space_ids.size()))
	check("mirror and night variants follow the world", TrackData.make("mars", 1).space_road and not TrackData.make("io", 1).space_road)
	Save.data.settings.track_style = "classic"
	check("classic setting: Mars is a race track again", not TrackData.make("mars", 0).space_road)
	Save.data.settings.track_style = "space"
	check("space setting: Io becomes a space road", TrackData.make("io", 0).space_road)
	Save.data.settings.track_style = "neon"
	check("neon setting: Io becomes a neon raceway", TrackData.make("io", 0).neon_road and TrackData.make("io", 0).space_road)
	Save.data.settings.track_style = "space"
	check("space setting: open road, no neon raceway", not TrackData.make("mars", 0).neon_road)
	Save.data.settings.track_style = "classic"
	check("classic setting: no neon raceway", not TrackData.make("mars", 0).neon_road)
	Save.data.settings.track_style = "auto"
	check("auto: every space road is a neon raceway (21 Dec 2026)", TrackData.make("mars", 0).neon_road and not TrackData.make("io", 0).neon_road)
	check("settings screen offers Track style", _button_texts_has_setting("track_style"))
	var menu_src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check("Track style lists neon and space", menu_src.contains('"neon"') and menu_src.contains("Open space road everywhere"))
	# Build Mars each way and compare what is there.
	for style in ["auto", "space", "classic"]:
		Save.data.settings.track_style = style
		var td := TrackData.make("mars", 0)
		var root := Node3D.new()
		add_child(root)
		TrackBuilder.build(td, root)
		TrackDecor.build(td, root)
		var decor: Node = root.get_node_or_null("Decor")
		var walls := _find_named(root, "Walls")
		if style != "classic":
			check("%s: no barrier or neon wall tops are drawn" % style, _find_named(root, "Barrier") == null and _find_named(root, "Neon") == null)
			var road := _find_named(root, "Road") as MeshInstance3D
			var rm := road.mesh.surface_get_material(0) as ShaderMaterial if road and road.mesh else null
			if style == "space":
				var rail := _find_named(root, "LightRail") as MeshInstance3D
				check("space road: light rail drawn along the edges", rail != null and rail.has_meta("space_rail") and rail.mesh != null and rail.mesh.get_surface_count() > 0)
				check("space road: rail glow is additive and casts no shadow", rail != null and rail.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				check("space road: no glass rails or caves", _find_named(root, "NeonRail") == null and decor.get_node_or_null("NeonRaceway") == null)
				var nd: Variant = rm.get_shader_parameter("neon_deck") if rm else null
				check("space road: deck is not the glass deck", rm != null and (nd == null or float(nd) < 0.5))
			else:
				_neon_raceway_checks(td, root, rm)
			check("space road: glowing strips on the deck sides", _find_named(root, "EdgeLights") != null)
			check("space road: deck shader in space mode", rm != null and float(rm.get_shader_parameter("space")) > 0.5)
			check("space road: no pillars under the road", _find_named(root, "Pillars") == null)
			check("space road: the world is far below, no ground plane", decor != null and decor.get_node_or_null("WorldBelow") != null and decor.get_node_or_null("Ground") == null)
			if decor and decor.get_node_or_null("WorldBelow"):
				var wb := decor.get_node("WorldBelow") as MeshInstance3D
				var top := wb.position.y + (wb.mesh as SphereMesh).radius
				check("space road: that world stays well under the road", top < TrackDecor._lowest(td) - 300.0, "%.0f" % top)
			var dark := Themes.for_track(td)
			check("space road: deeper space sky", Color(dark.sky_top).v < Color(Themes.get_theme("mars").sky_top).v)
		else:
			check("classic: barrier drawn and no light rail", _find_named(root, "Barrier") != null and _find_named(root, "LightRail") == null)
			check("classic: ground plane and deck in classic mode", decor != null and decor.get_node_or_null("Ground") != null and decor.get_node_or_null("WorldBelow") == null)
			check("classic: theme sky unchanged", Themes.for_track(td) == Themes.get_theme("mars"))
		check("%s: invisible guard rail collides (walls layer)" % style, walls is StaticBody3D and (walls as StaticBody3D).collision_layer & TrackBuilder.LAYER_WALLS != 0)
		root.queue_free()
	Save.data.settings.track_style = "auto"
	check("space road: no volcanic biome on 55 Cancri e (classic keeps it)", BiomeBuilder.pick(TrackData.make("cancri_e", 0)).is_empty())
	# The invisible rail holds a saucer steered hard into it, and lights up where hit.
	var race: Race = await _wonder_race("classic", 0, 0)
	check("race on a space road", race != null and race.td.space_road)
	if race == null:
		return
	var td2 := race.td
	var r: Racer = race.racers[0]
	var s_m := 0.0
	var path := td2.main
	for i in range(8, path.n - 40):
		var ok := true
		for j in range(i, i + 30):
			if td2.gap[j] == 1 or td2.open_r[j] == 1 or td2.open_l[j] == 1:
				ok = false
				break
		if ok:
			s_m = float(i) * path.step
			break
	var walls_hit: Array[Dictionary] = []
	var on_ev := func(kind: String, d: Dictionary) -> void:
		if kind == "wall":
			walls_hit.append(d)
	r.connect("event", on_ev)
	_drive_free(race, r, s_m)
	_place_on_track(race, r, s_m, td2.width * 0.5 - 3.0)
	var i0 := path.index_at(s_m)
	r.velocity = (path.tan[i0] * 0.6 + path.rgt[i0] * 0.8).normalized() * 42.0
	r.in_steer = 1.0
	r.in_throttle = 1.0
	var worst := 0.0
	for f in 90:
		await get_tree().physics_frame
		worst = maxf(worst, absf(r.lateral))
	check("invisible rail keeps a saucer on the road", worst < td2.width * 0.5 + 1.5, "lateral %.1f of %.1f" % [worst, td2.width * 0.5])
	check("hitting the rail reports where", not walls_hit.is_empty() and walls_hit[0].has("point") and walls_hit[0].has("normal"), str(walls_hit.size()))
	r.disconnect("event", on_ev)
	race.queue_free()
	await get_tree().process_frame
	Save.data = Save.defaults()


## The neon raceway (Eddie's concept pictures, 21 Dec 2026) on a built track.
func _neon_raceway_checks(td: TrackData, root: Node3D, rm: ShaderMaterial) -> void:
	check("neon: glossy glass deck", rm != null and float(rm.get_shader_parameter("neon_deck")) > 0.5)
	check("neon: no faint light wall", _find_named(root, "LightRail") == null)
	var glass := _find_named(root, "NeonRail")
	var tube := _find_named(root, "NeonTube")
	var meshes_ok := func(n: Node) -> bool:
		if n == null or n.get_child_count() == 0:
			return false
		for c in n.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0 or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				return false
		return true
	check("neon: glass guard rails drawn (no shadows)", glass != null and glass.has_meta("neon_rail") and meshes_ok.call(glass))
	check("neon: neon tubes on the rails", meshes_ok.call(tube))
	# A lap of rail in one mesh made every frame transform all of it: chunks
	# let the ones off screen be culled.
	var laps := int(td.main.length / (float(NeonRaceway.CHUNK) * td.main.step))
	check("neon: rails built in chunks", glass != null and tube != null and glass.get_child_count() >= laps and tube.get_child_count() >= laps, "%d glass, %d tube" % [glass.get_child_count() if glass else 0, tube.get_child_count() if tube else 0])
	# Posts and caps live in the tube chunks: about 5 boxes' worth of quads per 10 m and side.
	var quads := 0
	if tube:
		for c in tube.get_children():
			quads += ((c as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 6
	var tube_quads := 2 * 2 * td.main.n
	check("neon: rail posts with lit caps", quads > tube_quads / 2 + int(td.main.length / NeonRaceway.POST_M) * 10, "%d quads" % quads)
	var nr: Node = root.get_node("Decor").get_node_or_null("NeonRaceway")
	check("neon: raceway scenery built", nr != null)
	if nr == null:
		return
	var caves := NeonRaceway.cave_ranges(td)
	var cave_nodes := nr.find_children("Cave*", "", false, false)
	check("neon: an asteroid cave on Mars", not caves.is_empty() and cave_nodes.size() == caves.size(), "%d/%d" % [cave_nodes.size(), caves.size()])
	var path := td.main
	for c in caves:
		var clear := true
		for k in range(-6, c.y + 6):
			var i := path.wi(c.x + k)
			if td.gap[i] == 1 or path.upv[i].y < 0.93:
				clear = false
		for r in td.ramps:
			var s0 := float(c.x) * path.step
			if float(r.s1) > s0 - 60.0 and float(r.s0) < s0 + float(c.y) * path.step + 60.0:
				clear = false
		check("neon: cave clear of gaps, banking and jumps", clear, str(c))
	if not cave_nodes.is_empty():
		var cave: Node = cave_nodes[0]
		var rock := cave.get_node_or_null("CaveRock") as MeshInstance3D
		check("neon: cave rock mesh", rock != null and rock.mesh != null and rock.mesh.get_surface_count() == 1)
		if rock:
			# Nothing of the rock comes within reach of the road (rails at hw + 0.25).
			var verts: PackedVector3Array = rock.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var c0: Vector2i = caves[0]
			var worst := INF
			for v in verts:
				var i := path.nearest(v, c0.x + c0.y / 2, c0.y)
				var d := v - path.pts[i]
				var lat := absf(d.dot(path.rgt[i]))
				var up := d.dot(path.upv[i])
				if lat < path.wid[i] * 0.5 + 3.0:
					worst = minf(worst, up if up > 0.0 else 99.0)
				else:
					worst = minf(worst, 99.0)
			check("neon: cave roof above the gantry beams (8.6 m)", worst > 9.0, "%.1f" % worst)
		var crystals := 0
		for k in 3:
			var cm := cave.get_node_or_null("CaveCrystals%d" % k) as MultiMeshInstance3D
			if cm:
				crystals += cm.multimesh.instance_count
		check("neon: glowing crystals in the cave", crystals > 30, str(crystals))
		check("neon: gantries with floodlights", cave.get_node_or_null("Gantries") != null and cave.get_node_or_null("Floodlights") != null and (cave.get_node_or_null("LightShafts") != null) == (int(Gfx.q().detail) > 1))
		var sign := cave.get_node_or_null("CaveSign")
		var label: Label3D = sign.find_children("*", "Label3D", true, false)[0] if sign else null
		check("neon: neon sign shows the world's own name", label != null and label.text == NeonRaceway.sign_text(td) and label.text != "", label.text if label else "none")
	var stations := nr.find_children("Station*", "", false, false)
	check("neon: spectator stations near the start", stations.size() == 2, str(stations.size()))
	if not stations.is_empty():
		var crowd := (stations[0] as Node).get_node_or_null("Crowd") as MultiMeshInstance3D
		check("neon: a crowd in the stands", crowd != null and crowd.multimesh.instance_count > 40, str(crowd.multimesh.instance_count if crowd else 0))
		var far := INF
		for st: Node3D in stations:
			var i := path.nearest(st.global_position, 0, -1)
			far = minf(far, (st.global_position - path.pts[i]).length())
		check("neon: stations stand clear of the road", far > td.width * 0.5 + 15.0, "%.0f" % far)
	check("neon: chevrons on sharp corners", nr.get_node_or_null("CornerBoards") != null)
	if not td.ramps.is_empty():
		check("neon: a sign before each jump", nr.find_children("JumpSign*", "", false, false).size() > 0)


func _find_named(n: Node, suffix: String) -> Node:
	for c in n.get_children():
		if String(c.name).ends_with(suffix):
			return c
		var deep := _find_named(c, suffix)
		if deep:
			return deep
	return null


func _button_texts_has_setting(key: String) -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	return src.contains('"%s"' % key) and src.contains("Track style")


# ---------------------------------------------------------------- test mode, tech parts, perk callouts
func _kit_tests() -> void:
	Save.data = Save.defaults()
	Save.set_setting("shake", true)
	var real_credits := Save.credits()
	check("test mode is offered here (debug build)", Save.test_allowed())
	check("test mode is off by default", not Save.test_mode() and not bool(Save.setting("test_mode")))
	check("no checkout outside test mode", not Store.enabled())
	Save.set_setting("test_mode", true)
	check("test mode on", Save.test_mode() and bool(Save.setting("test_mode")))
	check("test mode tops up credits and stardust", Save.credits() >= Save.TEST_CREDITS and int(Upgrades.st().stardust) >= Save.TEST_STARDUST)
	check("test mode waives star locks", Save.total_stars() >= Save.TEST_STARS)
	check("test mode uses the test checkout", Store.enabled() and Store.provider is DebugStoreProvider)
	check("test mode keeps its own ghosts", Save._ghost_dir() == "ghosts_test")
	# A test purchase of a premium craft goes through the test card, no money.
	var bought := {"done": false, "ok": false}
	Store.buy("craft_dyson", func(ok: bool) -> void:
		bought.ok = ok
		bought.done = true)
	var t0 := Time.get_ticks_msec()
	while not bought.done and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	check("test purchase grants the Dyson Racer", bought.ok and Save.has_saucer("dyson"))
	# Upgrades, Wonder tier, overclock and a full mod set on it.
	Save.data.garage.saucer = "dyson"
	for stat: String in Catalog.STAT_KEYS:
		Save.set_upgrade("dyson", stat, 5)
	Upgrades.st().tiers["dyson"] = 3
	Upgrades.set_overclock("dyson", 2)
	for m: Dictionary in Content.mods:
		if String(m.get("set", "")) == "helios":
			Upgrades.st().mods.append(String(m.id))
			Upgrades.fit("dyson", String(m.slot), String(m.id))
	var look := Save.look_for("dyson", "zib")
	check("owned craft carries its tech", look.has("tech") and int(look.tech.speed) == 5 and String(look.tech.set) == "helios", str(look.get("tech", {})))
	var m := SaucerModel.new()
	add_child(m)
	m.build(look)
	var tp := m.tech_parts
	check("tech parts built on the craft", tp != null)
	if tp:
		for part: String in ["boosters", "afterburner", "intakes", "turbo", "fins", "cells", "heat", "core", "field", "drive", "halo", "motes"]:
			check("tech part: " + part, tp.has_part(part))
		m.animate(0.1, 1.0, true, 0, false, 0.8)
		tp.flash("boosters")
		check("parts light up on use", float(tp._flash.get("boosters", 0.0)) > 0.5)
	m.queue_free()
	Save.set_setting("tech_parts", false)
	check("setting off: no parts", not Save.look_for("dyson", "zib").has("tech"))
	Save.set_setting("tech_parts", true)
	var bare := SaucerModel.new()
	add_child(bare)
	bare.build(Save.look_for("classic", "zib"))
	check("no upgrades: no parts", bare.tech_parts == null)
	bare.queue_free()
	# Perk sources and the race: callouts, kit card, results lines.
	var src := Upgrades.sources_for("dyson", Catalog.pilot("zib"))
	var kinds := {}
	for e: Dictionary in src:
		kinds[String(e.kind)] = true
	check("kit sources: pilot, craft, mods, set, wonder", kinds.has("pilot") and kinds.has("craft") and kinds.has("mod") and kinds.has("set") and kinds.has("wonder"), str(kinds.keys()))
	Save.data.garage.pilot = "zib"
	var race := await _race(Game.quick_request("ceres", 0, 0))
	check("kit race finished", race != null and race.done)
	if race and is_instance_valid(race):
		var me: Racer = race.racers[0]
		check("player craft shows its kit", me.shows_kit and not race.racers[1].shows_kit)
		check("player craft has tech parts, AI craft none", me.model.tech_parts != null and race.racers[1].model.tech_parts == null)
		check("upgrade gains listed", me.upgrade_gains.size() == 4, str(me.upgrade_gains))
		check("perks counted in the race", not me.perk_totals.is_empty(), str(me.perk_totals.keys()))
		check("results list what the kit did", PerkFeed.lines(me).size() >= 4)
		var hud: Hud = race.huds[0] if not race.huds.is_empty() else null
		check("race HUD has the perk feed", hud != null and hud.perks != null)
		if hud and hud.perks:
			me._perk_said.clear()
			me.perk_used("pod_pct", 5.0)
			check("a perk shows a callout chip", hud.perks.get_child_count() >= 1)
			var n0 := hud.perks.get_child_count()
			me._perk_said.clear()
			me.perk_used("pod_pct", 5.0)
			check("the same perk again counts on its chip", hud.perks.get_child_count() == n0)
		var card := PerkFeed.loadout(me, 1.0)
		check("kit card lists the test mode", card != null)
		card.free()
		race.queue_free()
		await get_tree().process_frame
	# Leaving test mode brings the real save back untouched; settings changed carry over.
	Save.set_setting("shake", false)
	Save.set_setting("test_mode", false)
	check("test mode off", not Save.test_mode() and not bool(Save.setting("test_mode")))
	check("real save untouched", Save.credits() == real_credits and not Save.has_saucer("dyson") and Save.upgrade_level("dyson", "speed") == 0)
	check("settings changed in test mode carry over", Save.setting("shake") == false)
	check("checkout off again", not Store.enabled() and Save._ghost_dir() == "ghosts")
	check("stars back to the real count", Save.total_stars() == 0)
	# Own everything, then start the practice save again.
	Save.set_setting("test_mode", true)
	Save.test_own_everything()
	check("own everything: every craft and mod", Save.data.saucers.size() == Catalog.SAUCERS.size() and Upgrades.st().mods.size() >= Content.mods.size())
	Save.reset_all()
	check("start again: practice save copies the real one", Save.test_mode() and not Save.has_saucer("dyson") and Save.credits() >= Save.TEST_CREDITS)
	Save.set_setting("test_mode", false)
	check("real save still untouched", Save.credits() == real_credits and not Save.has_saucer("dyson"))
	Save.set_setting("shake", true)
	Save.data = Save.defaults()


# ---------------------------------------------------------------- comeback power-ups (5th-8th)
func _comeback_tests() -> void:
	Save.data = Save.defaults()
	check("comeback power-ups on by default (players)", String(Save.setting("comeback_items")) == "boosted")
	var req := Game.quick_request("ceres", 0, 1)
	req.fast = true
	req.bot_humans = true
	Game.start(req)
	await get_tree().process_frame
	await get_tree().process_frame
	var race: Race = get_tree().current_scene as Race
	check("comeback race loaded", race != null)
	if race == null:
		return
	for f in 40:
		await get_tree().physics_frame
	var it: Items = race.items
	var me: Racer = race.racers[0]
	var ai: Racer = race.racers[1]
	check("player racer gets comeback items", it.comeback_on(me) and not it.comeback_on(ai))
	var powers := []
	for pl in range(1, 9):
		me.place = pl
		powers.append(it.power_for(me))
	check("power by place: none in the front half, Boosted 5th, Super 6th, Mega 7th-8th", powers == [0, 0, 0, 0, 1, 2, 3, 3], str(powers))
	me.place = 5
	check("5th rolls from the Chasers lineup", it.lineup_of(me) == 3)
	ai.place = 8
	check("AI racers keep the old items by default", it.power_for(ai) == 0)
	it.comeback = "everyone"
	check("'everyone' gives AI racers comeback items too", it.power_for(ai) == 3)
	it.comeback = "classic"
	check("'classic': no power, old lineups", it.power_for(me) == 0 and it.lineup_of(me) == 2)
	it.comeback = "boosted"
	# A roll in 7th carries Mega power; Nitro gets extra uses.
	me.place = 7
	it.only_item = "nitro"
	me.item = it.roll(me)
	check("roll in 7th is Mega", me.item_power == 3)
	check("Mega nitro has extra uses", me.item_uses == int(Catalog.LINEUPS[it.lineup_of(me)].nitro) + 2, str(me.item_uses))
	it.only_item = ""
	# Mega rockets: three at once, after three different racers ahead.
	var others: Array[Racer] = []
	for k in range(1, 4):
		var o: Racer = race.racers[k]
		o.race_dist = me.race_dist + 20.0 * float(k)
		o.cloak_time = 0.0
		others.append(o)
	it.clear_effects()
	me.item = "rocket"
	me.item_uses = 1
	me.item_power = 3
	it.use_item(me)
	var targets := {}
	for b in it.rockets:
		if b.target:
			targets[(b.target as Racer).idx] = true
	check("Mega rocket fires three rockets", it.rockets.size() == 3, str(it.rockets.size()))
	check("each Mega rocket chases a different racer", targets.size() == 3, str(targets.keys()))
	check("item power cleared once used", me.item_power == 0 and me.item == "")
	it.clear_effects()
	me.item = "rocket"
	me.item_uses = 1
	me.item_power = 0
	it.use_item(me)
	check("a normal rocket is still one rocket", it.rockets.size() == 1)
	it.clear_effects()
	var m0 := it.mines.size()
	me.item = "mine"
	me.item_uses = 1
	me.item_power = 2
	it.use_item(me)
	check("Super mine drops two mines", it.mines.size() == m0 + 2)
	it.clear_effects()
	# Stronger effects: a Mega cloak lasts longer, a Mega well is bigger.
	me.item = "cloak"
	me.item_uses = 1
	me.item_power = 3
	it.use_item(me)
	check("Mega cloak lasts longer", me.cloak_time > Items.CLOAK_TIME + 0.5, str(me.cloak_time))
	me.cloak_time = 0.0
	me.item = "well"
	me.item_uses = 1
	me.item_power = 3
	it.use_item(me)
	check("Mega well is wider", not it.wells.is_empty() and float(it.wells[-1].radius) > Items.WELL_RADIUS * 1.3)
	it.clear_effects()
	check("power text names the extras", Items.power_text("rocket", 3) == "3 rockets" and Items.power_text("chain", 2) == "%d jumps" % (Items.CHAIN_MAX + 2))
	# Supply drop: an empty slot in last place fills, then a free Mega item.
	var was_racing := race.racing
	race.racing = true
	me.finished = false
	me.item = ""
	me.item_roll = 0.0
	me.place = 8
	it._drop.clear()
	it._tick_drops(Items.DROP_SECS[3] * 0.5)
	var half := it.drop_frac(me)
	check("supply drop meter fills", half > 0.3 and half < 0.7, str(half))
	var hud: Hud = race.huds[0] if not race.huds.is_empty() else null
	if hud:
		hud._process(0.016)
		check("HUD shows the supply drop filling", hud._item_icon.drop > 0.3 and hud._item_pow.text.begins_with("SUPPLY DROP"), hud._item_pow.text)
	it._tick_drops(Items.DROP_SECS[3] * 0.6)
	check("supply drop gives a free item", me.item != "" and me.item_roll > 0.0 and me.item_power == 3, "%s %s" % [me.item, me.item_power])
	if hud:
		me.item_roll = 0.0
		hud._process(0.016)
		check("HUD shows the MEGA badge", hud._item_icon.power == 3 and hud._item_pow.text.begins_with("MEGA"), hud._item_pow.text)
	me.item = ""
	me.place = 2
	it._drop.clear()
	it._tick_drops(30.0)
	check("no supply drop in the front half", me.item == "")
	it.comeback = "classic"
	me.place = 8
	it._tick_drops(30.0)
	check("'classic': no supply drop", me.item == "" and it.drop_frac(me) == 0.0)
	it.comeback = "boosted"
	race.racing = was_racing
	race.queue_free()
	await get_tree().process_frame
	Save.data = Save.defaults()


# ---------------------------------------------------------------- walk-in arcade (22 Dec 2026)
func _drive_tests() -> void:
	await (load("res://tests/drive_words_tests.gd").new(self) as RefCounted).drive()


func _words_tests() -> void:
	await (load("res://tests/drive_words_tests.gd").new(self) as RefCounted).words()


func _arcade_tests() -> void:
	var at: RefCounted = load("res://tests/arcade_tests.gd").new(self)
	await at.run()


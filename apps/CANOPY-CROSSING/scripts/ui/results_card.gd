class_name ResultsCard
extends Control
## End of a run: what happened, what you earned, and where to go next.


## `settled` is GameScreen._settle's result: {"earned" (Gold), "pay"
## (Economy.run_gold breakdown), "berries", "amber" (picked up), "rec", "extra"}.
static func make(screen, won: bool, rows: int, settled: Dictionary) -> ResultsCard:
	var c := ResultsCard.new()
	c._build(screen, won, rows, settled)
	return c


func _build(screen, won: bool, rows: int, settled: Dictionary) -> void:
	var gold := int(settled.get("earned", 0))
	var berries := int(settled.get("berries", 0))
	var amber := int(settled.get("amber", 0))
	var pay: Dictionary = settled.get("pay", {})
	var rec: Dictionary = settled.get("rec", {})
	var extra: Array = settled.get("extra", [])
	var cfg: Dictionary = screen.cfg
	var map: Dictionary = screen.map
	var sim: RunSim = screen.sim
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(UI.PANEL, 34, 30)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var box := UI.vbox(14)
	panel.add_child(box)
	var title := "Run over"
	match String(cfg.mode):
		"tutorial":
			title = "You made it!"
		"journey":
			title = "Level cleared!" if won else "So close!"
		"daily":
			title = "Daily challenge"
	box.add_child(UI.label(title, 48, UI.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER))
	if not won and sim.cause_text != "":
		box.add_child(UI.label(sim.cause_text, 26, Color("ffc8b8"), false, HORIZONTAL_ALIGNMENT_CENTER))
	var p := Widgets.Portrait.new(screen.animal, Vector2(170, 170))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(p)
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 30)
	stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var add_row := func(k: String, v: String, col := UI.TEXT):
		stats.add_child(UI.label(k, 28, UI.MUTED))
		stats.add_child(UI.label(v, 30, col, true))
	add_row.call("Distance", "%d rows" % rows)
	add_row.call("Score", str(sim.score))
	if cfg.mode == "endless":
		add_row.call("Best", "%d rows" % Progress.best_rows(String(map.id)))
	var mult := float(pay.get("mult", 1.0))
	add_row.call("Gold", "+%d%s" % [gold, ("  (x%s)" % str(mult)) if mult > 1.0 else ""], Color("ffd86a"))
	add_row.call("Berries", "+%d" % berries, Color("ff9a9a"))
	if amber > 0:
		add_row.call("Amber", "+%d" % amber, UI.AMBER)
	if int(rec.get("xp", 0)) > 0:
		add_row.call("Pass XP", "+%d" % int(rec.xp), Color("9ad8ff"))
	box.add_child(stats)
	if cfg.mode != "tutorial" and not pay.is_empty():
		var parts := []
		if int(pay.get("clear", 0)) > 0:
			parts.append("%s %d" % ["first clear" if pay.get("first", false) else "level clear", int(pay.clear)])
		parts.append("distance %d" % int(pay.get("distance", 0)))
		var why := "Gold: " + " + ".join(parts)
		if int(pay.get("reduced", 0)) > 0:
			why += ". Today's replay Gold is used up, so this run paid a quarter. First clears still pay in full."
		box.add_child(UI.wrap_label(why, 21, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		var jar := Widgets.JarMeter.new(Vector2(520, 64))
		jar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(jar)
		var tv := Economy.trade_value()
		if int(tv.gold) > 0 and RemoteConfig.enabled("trading_post"):
			var tb := UI.button("Trade %s%s for %s" % [Economy.label(int(tv.berries), "berries") if int(tv.berries) > 0 else "", (" + " if int(tv.berries) > 0 and int(tv.amber) > 0 else "") + (Economy.label(int(tv.amber), "amber") if int(tv.amber) > 0 else ""), Economy.label(int(tv.gold), "gold")], func(): pass, UI.GOLD, 24, 72)
			tb.name = "TradeNow"
			tb.pressed.connect(func():
				var got := Economy.trade_all()
				tb.disabled = true
				tb.text = "Traded! +%d Gold" % got if got > 0 else "Nothing to trade"
				if got > 0:
					Sfx.play("purchase"))
			box.add_child(tb)
	for e in extra:
		box.add_child(UI.label(String(e), 26, Color("9cf06a"), true, HORIZONTAL_ALIGNMENT_CENTER))
	var challenge: bool = cfg.mode == "endless" and rec.has("board") and RemoteConfig.enabled("endless_challenge")
	if challenge:
		_challenge(box, rec.board, map, rows)
	elif rec.get("new_best", false) and cfg.mode != "tutorial":
		box.add_child(UI.label("New best!", 34, Color("9cf06a"), true, HORIZONTAL_ALIGNMENT_CENTER))
	if gold > 0 and cfg.mode != "tutorial" and Ads.rewards_offered():
		var dbl := UI.button("Watch a video: double to %d Gold" % (gold * 2), func(): pass, UI.BLUE, 26, 80)
		dbl.pressed.connect(func():
			dbl.disabled = true
			screen.double_gold(gold, func(ok):
				dbl.text = "Doubled! +%d Gold" % gold if ok else "No reward this time"))
		box.add_child(dbl)
	var row := UI.hbox(12)
	match String(cfg.mode):
		"tutorial":
			box.add_child(UI.wrap_label("Spend your Gold on a new animal, then pick a region to explore.", 26, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
			var go := UI.button("Meet the animals", func(): screen.leave("animals"), UI.ACCENT, 32, 96)
			box.add_child(go)
			return
		"journey":
			var stages: Array = map.get("stages", [])
			var opened := String(rec.get("opened", ""))
			if opened != "":
				var om := Content.map(opened)
				var nb := UI.panel(Color(0.04, 0.2, 0.1, 0.9), 20, 14)
				var nv := UI.vbox(6)
				var nh := UI.hbox(12)
				nh.alignment = BoxContainer.ALIGNMENT_CENTER
				nh.add_child(Widgets.Flag.new(opened, Vector2(56, 40)))
				nh.add_child(UI.label("NEW JUNGLE OPEN", 26, UI.ACCENT, true))
				nv.add_child(nh)
				nv.add_child(UI.label(String(om.get("name", opened)), 36, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
				nv.add_child(UI.wrap_label("%s · new terrain, creatures and scenes to explore" % String(om.get("location", "")), 22, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
				nb.add_child(nv)
				box.add_child(nb)
				box.add_child(UI.button("Explore %s" % String(om.get("name", opened)), func(): screen.leave("open:" + opened), UI.ACCENT, 30, 92))
			if won and int(cfg.get("stage", 0)) + 1 < stages.size():
				box.add_child(UI.button("Next level: %s" % String(stages[int(cfg.stage) + 1].name), func(): screen.leave("next"), UI.ACCENT, 30, 92))
			box.add_child(UI.button("Retry" if not won else "Play again", func(): screen.leave("retry"), UI.PANEL_3 if won else UI.ACCENT, 30, 88))
		_:
			box.add_child(UI.button("Run again", func(): screen.leave("retry"), UI.ACCENT, 30, 92))
	var b1 := UI.button("Animals", func(): screen.leave("animals"))
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	var b2 := UI.button("World", func(): screen.leave("world"))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b2)
	var b3 := UI.button("Home", func(): screen.leave("home"))
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b3)
	box.add_child(row)
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.3)
	Sfx.play("results" if won else "fail_jingle")


## Endless Challenge: where this run lands on the player's own board, and a
## button to see it.
func _challenge(box: VBoxContainer, bd: Dictionary, map: Dictionary, rows: int) -> void:
	var where := String(map.get("name", ""))
	var prev := int(bd.get("previous_best", 0))
	var msg := ""
	var col := Color("9cf06a")
	if bool(bd.get("jungle_best", false)) and prev > 0:
		msg = "New personal best in %s! (was %d rows)" % [where, prev]
	elif bool(bd.get("jungle_best", false)):
		msg = "Your first Endless run in %s. Now beat it!" % where
	elif int(bd.get("place", 0)) > 0:
		msg = "Your #%d best run in %s. Best: %d rows (%d to beat it)." % [int(bd.place), where, prev, prev - rows + 1]
		col = UI.TEXT
	else:
		msg = "Best in %s: %d rows. %d more to beat it." % [where, prev, prev - rows + 1]
		col = UI.TEXT
	var l := UI.wrap_label(msg, 28 if col != UI.TEXT else 24, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.name = "ChallengeResult"
	box.add_child(l)
	var b := UI.button("My best runs", func(): Game.modal(BestRunsCard.make(String(map.get("id", "")), String(bd.get("entry", {}).get("id", "")))), UI.GOLD, 26, 76)
	b.name = "BestRuns"
	box.add_child(b)

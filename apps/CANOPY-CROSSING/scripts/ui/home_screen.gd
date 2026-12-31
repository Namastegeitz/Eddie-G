extends Control
## Home: the equipped animal, the ways to play, currencies, and soft nudges
## (daily reward, daily challenge, animal of the week, pass progress). Two
## layouts: the friendly one with a bottom bar (remote switch "new_home",
## on) and the classic one.

var _nudge_shown := false
var _hook_t := 0.0


func _ready() -> void:
	Sfx.menu_music()
	set_process(OS.has_feature("web"))
	if RemoteConfig.enabled("new_home"):
		match layout():
			"tidy":
				_tidy()
			"live":
				_live()
			"path":
				_path()
			_:
				_friendly()
	else:
		_classic()
	call_deferred("_nudges")


## Web build: tell the page which Home this is and where Play sits, so
## tools/web_artifact/smoke.js can tap it on a phone as a new player does.
func _process(dt: float) -> void:
	_hook_t -= dt
	if _hook_t > 0.0:
		return
	_hook_t = 0.25
	var w = JavaScriptBridge.get_interface("window")
	if w == null or w.__canopy == null:
		return
	var play: Control = find_child("PlayCard", true, false)
	var vp := get_viewport_rect().size
	var c := play.get_global_rect().get_center() if play else Vector2(-1, -1)
	w.__canopy.home = JSON.stringify({"layout": layout(), "live": find_child("LiveJungle", true, false) != null,
		"play": [c.x / vp.x, c.y / vp.y]})


## Which friendly layout: "live" (the jungle from behind, the default since
## 2026-12-30, switch "live_home"), "friendly" (2026-12), or the other
## prototypes "tidy" and "path" (the level path). Setting "home_layout"
## (Settings > Home layout); for captures, --home=<name>.
static func layout() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--home="):
			return a.substr(7)
	# Eddie chose the live jungle (2026-12-30); remote switch "live_home"
	return String(Save.setting("home_layout", "live" if RemoteConfig.enabled("live_home") else "friendly"))


## The home screen before the 2026-12 friendly redesign (remote switch
## "new_home" off).
func _classic() -> void:
	var bg := HomeBackdrop.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := UI.vbox(16)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UI.margin(root, 28, int(UI.safe_top(self)) + 20, 28, 28))
	# after add_child: set offsets too, or the box keeps its minimum size and
	# sits left of centre on tall phone screens
	root.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(TopBar.make(self, false))
	var title := UI.label("Canopy Crossing", 68, UI.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color("0a2012"))
	root.add_child(title)
	var a := Content.animal(String(Save.data.equipped_animal))
	var skin := Economy.worn_skin(String(a.id))
	if skin == "" and ModelView.has_for(String(a.id)):
		# the detailed 3D model, turning and breathing
		var mv := ModelView.make(String(a.id), Vector2(360, 340))
		mv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		root.add_child(mv)
	else:
		var hero := Widgets.Portrait.new(a, Vector2(320, 320))
		for s in a.get("skins", []):
			if s.id == skin:
				hero.look = AnimalPainter.with_skin(a.look, s)
		hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		root.add_child(hero)
	var who := UI.label("%s · %s Lv %d" % [String(a.name), String(a.ability.name), Skills.level_of(String(a.id))], 28, UI.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	root.add_child(who)
	root.add_child(UI.spacer())
	var sel := String(Save.data.get("selected_map", "amazon"))
	var journey := UI.button("Journey: %s" % String(Content.map(sel).get("name", "")), func(): Game.goto("world"), UI.ACCENT, 38, 120)
	root.add_child(journey)
	var row := UI.hbox(14)
	var endless := UI.button("Endless", func(): Game.goto("world", {"mode": "endless"}), UI.PANEL_3, 32, 104)
	endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(endless)
	var dc := Progress.daily_challenge()
	var daily := UI.button("Daily: %s" % String(Content.map(String(dc.get("map", ""))).get("name", "")), func(): Game.start_daily(), Color("2a6a8a"), 28, 104)
	daily.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(daily)
	root.add_child(row)
	var row2 := UI.hbox(14)
	for item in [["Animals", "animals", Color("6a4a8a")], ["Store", "store", Color("8a5a2a")], ["Pass", "pass", Color("2a5a8a")], ["Settings", "settings", UI.PANEL_2]]:
		var target: String = item[1]
		var b := UI.button(String(item[0]), func(): Game.goto(target), item[2], 26, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if target == "pass" and Progress.claimable_count() > 0:
			b.text = "Pass (%d)" % Progress.claimable_count()
		row2.add_child(b)
	root.add_child(row2)
	var film := UI.button("▶  Watch: The Bee and the Giraffe", func(): Game.goto("film"), Color("3a6a2a"), 24, 72)
	root.add_child(film)
	var info := UI.label(_status_line(), 22, UI.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(info)
	if Store.promo_offered():
		root.add_child(PromoBar.make(self))


## The friendly home (remote switch "new_home"): one big Play card that
## already knows your next level (it goes through the jump-in dive), a "Fly
## to the planet" card for free flight, Endless and Daily, a strip of what is
## on, and a bottom bar like most phone games: Home, World, Animals, Store,
## Pass. Settings sits on the gear. The hero shows the real Earth rising over
## the jungle, and your animal on a leaf.
func _friendly() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := UI.vbox(0)
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(outer)
	# everything above the bottom bar scrolls if a screen is ever too short
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var root := UI.vbox(16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rm := UI.margin(root, 24, int(UI.safe_top(self)) + 10, 24, 12)
	rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rm.size_flags_vertical = Control.SIZE_EXPAND_FILL     # tall phones: the hero takes the spare height
	scroll.add_child(rm)
	# currencies and the gear
	var top := TopBar.make(self, false)
	var gear := Icon.button("gear", func(): Game.goto("settings"), Color(0.02, 0.08, 0.05, 0.55), 88.0, UI.TEXT, "Settings")
	gear.name = "Gear"
	top.add_child(gear)
	root.add_child(top)
	var hero := Hero.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Store.promo_offered():
		hero.custom_minimum_size.y -= 92     # room for the promo bar, so a phone screen still fits without scrolling
	root.add_child(hero)
	root.add_child(_play_card(196))
	# free flight
	if RemoteConfig.enabled("free_flight"):
		var fly := _card(Color("12304f"), 112, func(): Game.goto("flight", {"from": "home"}), Color("3a8fd8"))
		fly.name = "FlyCard"
		var fh := UI.hbox(18)
		var fic := PanelContainer.new()
		fic.add_theme_stylebox_override("panel", UI.box(Color("1f4a7a"), 16, 0, Color.TRANSPARENT, 0))
		fic.custom_minimum_size = Vector2(68, 68)
		var ric := Icon.new("rocket", Color("9fd8ff"), Vector2(40, 40))
		ric.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ric.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fic.add_child(ric)
		fic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fh.add_child(fic)
		var ft := UI.vbox(0)
		ft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ft.alignment = BoxContainer.ALIGNMENT_CENTER
		ft.add_child(UI.label("Fly to the planet", 32, UI.TEXT, true))
		ft.add_child(UI.label("Free flight up to Mach %.1f" % (float(Content.flight.get("max_mph", 5000)) / float(Content.flight.get("mach_mph", 767))), 24, Color("9fd8ff")))
		fh.add_child(ft)
		var chev := Icon.new("right", Color("9fd8ff"), Vector2(34, 34))
		chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fh.add_child(chev)
		_fill(fly, fh, 20)
		root.add_child(fly)
	# Endless and Daily
	var row := UI.hbox(14)
	var dc := Progress.daily_challenge()
	for it in [["infinity", "Endless", "How far can you go?" if RemoteConfig.enabled("endless_challenge") else "No finish line", Color("245c3a"), func(): Game.goto("world", {"mode": "endless"})],
			["calendar", "Daily", "Today: %s" % String(Content.map(String(dc.get("map", ""))).get("name", "")), Color("1e5670"), func(): Game.start_daily()]]:
		var b := _card(it[3], 110, it[4])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bh := UI.hbox(14)
		var ic := Icon.new(String(it[0]), UI.TEXT, Vector2(42, 42))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(ic)
		var bt := UI.vbox(0)
		bt.alignment = BoxContainer.ALIGNMENT_CENTER
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.add_child(UI.label(String(it[1]), 30, UI.TEXT, true))
		var bs := UI.label(String(it[2]), 22, Color("d4e2d0"))
		bs.clip_text = true
		bs.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bt.add_child(bs)
		bh.add_child(bt)
		_fill(b, bh, 18)
		row.add_child(b)
	root.add_child(row)
	# what is on: weekend, animal of the week, the season; and the film
	var strip_sc := ScrollContainer.new()
	strip_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip_sc.custom_minimum_size.y = 66
	var strip := UI.hbox(10)
	for part in _status_line().split("  ·  ", false):
		var chip := UI.panel(Color("3a2a10"), 30, 16)
		chip.add_child(UI.label(part, 22, Color("ffd98a"), true))
		strip.add_child(chip)
	var film := UI.button("▶  Film: The Bee and the Giraffe", func(): Game.goto("film"), Color("1d3f2b"), 22, 60)
	strip.add_child(film)
	strip_sc.add_child(strip)
	root.add_child(strip_sc)
	# promo codes, just above the bottom bar (not in Google Play / App Store builds)
	if Store.promo_offered():
		outer.add_child(UI.margin(PromoBar.make(self), 24, 6, 24, 10))
	outer.add_child(_nav_bar())


## The big yellow Play card: your next level (through the jump-in dive), its
## jungle and the level stones. A new player's first Play runs the training.
func _play_card(min_h: int, straight := false) -> Button:
	var next := next_level()
	var mp := Content.map(String(next.map))
	var stages: Array = mp.get("stages", [])
	var lvl := int(next.stage)
	# Play: your next level, through the jump-in dive
	var play := _card(UI.ACCENT, min_h, func(): Game.play_journey(String(next.map), lvl, {"straight": straight}))
	play.name = "PlayCard"
	var pv := UI.vbox(14)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	var ph := UI.hbox(20)
	var disc := PanelContainer.new()
	disc.add_theme_stylebox_override("panel", UI.box(UI.BG, 48, 0, Color.TRANSPARENT, 0))
	disc.custom_minimum_size = Vector2(96, 96)
	var pic := Icon.new("play", UI.ACCENT, Vector2(44, 44))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(pic)
	ph.add_child(disc)
	var pt := UI.vbox(0)
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pt.alignment = BoxContainer.ALIGNMENT_CENTER
	pt.add_child(UI.label("Play", 54, Color("0c2618"), true))
	var sub_text := "%s · Level %d: %s" % [String(mp.get("name", "")), lvl + 1, String(stages[lvl].get("name", "")) if lvl < stages.size() else ""]
	if Game.needs_training():
		sub_text = "First time? A one-minute training run"
	var sub := UI.label(sub_text, 26, Color("0c2618"), true)
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pt.add_child(sub)
	ph.add_child(pt)
	pv.add_child(ph)
	pv.add_child(Stones.new(stages.size(), Progress.stages_cleared(String(next.map)), lvl))
	_fill(play, pv, 26)
	return play


# ------------------------------------------------------------ prototypes

## Prototype A, "Tidy": the friendly home with less on it. The title, your
## animal and the planet; one line of what's on; Play; three tiles.
func _tidy() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := UI.vbox(0)
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var root := UI.vbox(18)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rm := UI.margin(root, 24, int(UI.safe_top(self)) + 10, 24, 12)
	rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(rm)
	root.add_child(_top_row())
	var hero := Hero.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(hero)
	var on := _status_line().split("  ·  ", false)
	if not on.is_empty():
		var line := UI.label("★  " + String(on[0]), 22, Color("ffd98a"), true, HORIZONTAL_ALIGNMENT_CENTER)
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		root.add_child(line)
	root.add_child(_play_card(196))
	root.add_child(_tiles(150))
	_bottom(outer)


## Prototype B, "Live jungle": the home is the jungle itself, seen from
## behind, your animal waiting at the start of your next level while the
## animals cross ahead. Play starts it from the same spot. A machine without
## a graphics chip (or Low graphics) shows the planet instead.
func _live() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var next := next_level()
	if not Game.has_gpu() or Gfx.level() == "low":
		var hero := Hero.new()
		hero.set_anchors_preset(Control.PRESET_TOP_WIDE)
		hero.offset_top = UI.safe_top(self) + 100
		hero.offset_left = 24
		hero.offset_right = -24
		add_child(hero)
	else:
		var live := LiveJungle.new(String(next.map), int(next.stage))
		live.name = "LiveJungle"
		live.set_anchors_preset(Control.PRESET_FULL_RECT)
		# end the 3D picture above the buttons, so your animal stands just
		# over the Play card instead of behind it
		live.offset_bottom = -420
		add_child(live)
	# shade at the top and bottom so the words and buttons stay easy to read
	for top in [true, false]:
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.07, 0.04, 0.85))
		g.set_color(1, Color(0.02, 0.07, 0.04, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0.5, 0.0 if top else 1.0)
		gt.fill_to = Vector2(0.5, 1.0 if top else 0.0)
		var shade := TextureRect.new()
		shade.texture = gt
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			shade.offset_bottom = 300
		else:
			shade.offset_top = -560
		add_child(shade)
	var outer := UI.vbox(0)
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(outer)
	var head := UI.vbox(2)
	outer.add_child(UI.margin(head, 24, int(UI.safe_top(self)) + 10, 24, 0))
	head.add_child(_top_row())
	var title := UI.label("Canopy Crossing", 64, UI.ACCENT, true)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color("0a2012"))
	head.add_child(title)
	var a := Content.animal(String(Save.data.equipped_animal))
	head.add_child(UI.label("%s at %s" % [String(a.get("name", "")), String(Content.map(String(next.map)).get("name", ""))], 26, UI.TEXT, true))
	# what's on and the film, in one small row that slides sideways
	var chips_sc := ScrollContainer.new()
	chips_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chips_sc.custom_minimum_size.y = 62
	var chips := UI.hbox(10)
	var film := UI.button("▶  Film: The Bee and the Giraffe", func(): Game.goto("film"), Color(0.05, 0.16, 0.09, 0.85), 20, 54)
	chips.add_child(film)
	for part in _status_line().split("  ·  ", false):
		var chip := UI.panel(Color(0.23, 0.16, 0.06, 0.85), 26, 12)
		chip.add_child(UI.label(part, 20, Color("ffd98a"), true))
		chips.add_child(chip)
	chips_sc.add_child(chips)
	head.add_child(chips_sc)
	# the open jungle: a tap there plays too
	var open := Button.new()
	open.name = "TapToPlay"
	open.flat = true
	open.focus_mode = Control.FOCUS_NONE
	open.size_flags_vertical = Control.SIZE_EXPAND_FILL
	open.tooltip_text = "Play"
	open.pressed.connect(func():
		Sfx.play("tap")
		_play_next())
	outer.add_child(open)
	var foot := UI.vbox(14)
	outer.add_child(UI.margin(foot, 24, 0, 24, 10))
	foot.add_child(_play_card(176, true))
	foot.add_child(_tiles(118, true))
	_bottom(outer)


## Prototype C, "Level path": your jungle's levels as stepping stones up a
## winding trail, your animal on the next one. Tap a stone you have reached
## to play it; the arrows change jungle.
func _path() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0d2a19")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := UI.vbox(0)
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(outer)
	var root := UI.vbox(12)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rm := UI.margin(root, 24, int(UI.safe_top(self)) + 10, 24, 10)
	rm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(rm)
	root.add_child(_top_row())
	var next := next_level()
	var mid := String(next.map)
	var mp := Content.map(mid)
	# the jungle switcher
	var sw := UI.hbox(10)
	var maps := Content.playable_maps()
	var at := maps.find(mid)
	var step := func(d: int):
		var nm := String(maps[wrapi(at + d, 0, maps.size())])
		Save.data.selected_map = nm
		Save.mark()
		Game.goto("home", {}, false)
	var prev := UI.button("‹", func(): step.call(-1), Color(0.02, 0.08, 0.05, 0.6), 40, 84)
	prev.custom_minimum_size.x = 84
	sw.add_child(prev)
	var nv := UI.vbox(0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_child(UI.label(String(mp.get("name", "")), 38, UI.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER))
	var tier := String(Content.tier(Content.tier_of(mp)).get("name", "")) if Content.has_method("tier") else ""
	nv.add_child(UI.label("%s%s · %d of %d levels" % [tier + " · " if tier != "" else "", String(mp.get("location", "")), Progress.stages_cleared(mid), mp.get("stages", []).size()], 22, Color("cfe3c8"), false, HORIZONTAL_ALIGNMENT_CENTER))
	sw.add_child(nv)
	var nxt := UI.button("›", func(): step.call(1), Color(0.02, 0.08, 0.05, 0.6), 40, 84)
	nxt.custom_minimum_size.x = 84
	sw.add_child(nxt)
	root.add_child(sw)
	var hint := UI.label("Tap the glowing stone to play", 22, Color("ffd98a"), true, HORIZONTAL_ALIGNMENT_CENTER)
	root.add_child(hint)
	var path := LevelPath.new(mid, int(next.stage))
	path.name = "LevelPath"
	path.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(path)
	root.add_child(_tiles(104, true))
	_bottom(outer)


## Currencies on the left, the gear on the right.
func _top_row() -> Control:
	var top := TopBar.make(self, false)
	var gear := Icon.button("gear", func(): Game.goto("settings"), Color(0.02, 0.08, 0.05, 0.55), 88.0, UI.TEXT, "Settings")
	gear.name = "Gear"
	top.add_child(gear)
	return top


## Fly, Endless and Daily as three tiles side by side.
func _tiles(h: int, glass := false) -> Control:
	var row := UI.hbox(12)
	row.name = "Tiles"
	var dc := Progress.daily_challenge()
	var items := []
	if RemoteConfig.enabled("free_flight"):
		items.append(["rocket", "Fly", "to the planet", Color("12304f"), func(): Game.goto("flight", {"from": "home"})])
	items.append(["infinity", "Endless", "how far can you go?" if RemoteConfig.enabled("endless_challenge") else "no finish line", Color("245c3a"), func(): Game.goto("world", {"mode": "endless"})])
	items.append(["calendar", "Daily", String(Content.map(String(dc.get("map", ""))).get("name", "")), Color("1e5670"), func(): Game.start_daily()])
	for it in items:
		var col: Color = it[3]
		if glass:
			col = Color(col, 0.82)
		var b := _card(col, h, it[4])
		b.name = "Tile" + String(it[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UI.vbox(2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := Icon.new(String(it[0]), UI.TEXT, Vector2(40, 40) if h < 130 else Vector2(48, 48))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		v.add_child(UI.label(String(it[1]), 28, UI.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER))
		if h >= 130:
			var sl := UI.label(String(it[2]), 20, Color("d4e2d0"), false, HORIZONTAL_ALIGNMENT_CENTER)
			sl.clip_text = true
			sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(sl)
		_fill(b, v, 8)
		row.add_child(b)
	return row


## The promo bar (where offered) and the bottom bar.
func _bottom(outer: Control) -> void:
	if Store.promo_offered():
		outer.add_child(UI.margin(PromoBar.make(self), 24, 6, 24, 10))
	outer.add_child(_nav_bar())


## Play your next level straight from the live jungle (the training first
## only with the switch "training_first").
func _play_next() -> void:
	var next := next_level()
	Game.play_journey(String(next.map), int(next.stage), {"straight": true})


## The jungle and level the Play card starts: your selected jungle if you
## own it (else the first you own), at its first level not yet cleared.
static func next_level() -> Dictionary:
	var id := String(Save.data.get("selected_map", "amazon"))
	if not Save.owns_map(id) or Content.map(id).get("status", "available") != "available":
		for m in Content.playable_maps():
			if Save.owns_map(m):
				id = m
				break
	var n: int = Content.map(id).get("stages", []).size()
	return {"map": id, "stage": clampi(Progress.stages_cleared(id), 0, maxi(0, n - 1))}


## A big tappable card: a Button with its own colours, content laid over it.
func _card(color: Color, min_h: int, cb: Callable, border := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, min_h)
	var bw := 3 if border != Color.TRANSPARENT else 0
	b.add_theme_stylebox_override("normal", UI.box(color, 30, bw, border, 0))
	b.add_theme_stylebox_override("hover", UI.box(color.lightened(0.08), 30, bw, border, 0))
	b.add_theme_stylebox_override("pressed", UI.box(color.darkened(0.15), 30, bw, border, 0))
	b.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, 30, 4, UI.TEXT, 0))
	b.pressed.connect(func():
		Sfx.play("tap")
		cb.call())
	return b


func _fill(b: Button, content: Control, pad: int) -> void:
	var m := UI.margin(content, pad + 6, pad, pad + 6, pad)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore(content)
	b.add_child(m)


static func _ignore(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in c.get_children():
		if ch is Control:
			_ignore(ch)


## The bottom bar (NavBar), Home lit.
func _nav_bar() -> Control:
	return NavBar.make("home")


## Prototype B's backdrop: your next level in 3D, seen from behind, the
## animals crossing ahead while your animal waits at the start (the level's
## clock runs; nobody moves the player, so nothing can hurt it).
class LiveJungle extends Control:
	var sim: RunSim
	var wv3: WorldView3D
	var map_id := ""
	var stage := 0

	func _init(m: String, st: int) -> void:
		map_id = m
		stage = st
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var world := World.new()
		world.setup(Content.map(map_id), "journey", stage, absi(hash([map_id, stage, "journey"])) % 1000000)
		var a := Content.animal(String(Save.data.equipped_animal))
		sim = RunSim.new()
		sim.setup(world, a, {"lives": 3})
		wv3 = WorldView3D.new()
		wv3.setup(sim, a)
		add_child(wv3)
		wv3.set_mode("chase")
		wv3.visible = true
		wv3.update_view(0.016)

	func _process(dt: float) -> void:
		if sim == null:
			return
		sim.wt += dt
		sim.vt = sim.wt
		wv3.update_view(dt)


## Prototype C's trail: the jungle's levels as stones from the bottom up,
## cleared ones gold, the next one glowing with your animal on it, the rest
## waiting. Tap a stone you have reached to play it.
class LevelPath extends Control:
	var map_id := ""
	var n := 10
	var cleared := 0
	var cur := 0
	var owned := true
	var t := 0.0
	var who: Control

	func _init(m: String, current: int) -> void:
		map_id = m
		n = Content.map(m).get("stages", []).size()
		cleared = Progress.stages_cleared(m)
		cur = current
		owned = Save.owns_map(m)
		custom_minimum_size = Vector2(0, 360)

	func _ready() -> void:
		var a := Content.animal(String(Save.data.equipped_animal))
		var pr := Widgets.Portrait.new(a, Vector2(96, 96))
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		who = pr
		add_child(pr)
		resized.connect(queue_redraw)

	func stone(i: int) -> Vector2:
		var top := 56.0
		var bottom := size.y - 52.0
		var y := bottom - (bottom - top) * float(i) / float(maxi(1, n - 1))
		# a snake up the screen: middle, right, middle, left, ...
		var x := size.x * 0.5 + sin(float(i) * PI * 0.5) * size.x * 0.28
		return Vector2(x, y)

	func _process(dt: float) -> void:
		t += dt
		if who:
			var p := stone(cur)
			var bob := 0.0 if bool(Save.setting("reduce_motion", false)) else sin(t * 3.0) * 4.0
			who.position = p - Vector2(48, 112 + bob)
		queue_redraw()

	func _draw() -> void:
		# leaves along the sides of the trail
		for k in 12:
			var lx := (0.03 if k % 2 == 0 else 0.97) * size.x
			var ly := size.y * (float(k) + 0.5) / 12.0
			var dir := Vector2(1.0 if k % 2 == 0 else -1.0, -0.45 + 0.25 * sin(float(k) * 1.7))
			Draw.leaf(self, Vector2(lx, ly), dir.normalized(), 70.0, 26.0, Color("1d4a2c"))
		# the trail between the stones
		for i in n - 1:
			var p0 := stone(i)
			var p1 := stone(i + 1)
			var done := i < cleared
			for d in 7:
				var q := p0.lerp(p1, (float(d) + 0.5) / 7.0)
				Draw.ellipse(self, q, 6, 6, Color("ffd34d", 0.8) if done else Color("2f5e3e"))
		var font := UI.font(true)
		for i in n:
			var c := stone(i)
			var r := 34.0
			var fill := Color("2a4a36")
			var ink := Color("8fb39a")
			if i < cleared:
				fill = Color("f2c230")
				ink = Color("0c2618")
			if i == cur and owned:
				var pulse := 0.0 if bool(Save.setting("reduce_motion", false)) else (sin(t * 2.5) * 0.5 + 0.5)
				Draw.ellipse(self, c, r + 10 + pulse * 6, r + 10 + pulse * 6, Color(UI.ACCENT, 0.25))
				fill = UI.ACCENT
				ink = Color("0c2618")
				r = 40.0
			Draw.ellipse(self, c + Vector2(0, 5), r, r * 0.9, Color(0, 0, 0, 0.3))
			Draw.ellipse(self, c, r, r, fill)
			var txt := str(i + 1)
			var fs := 30 if r < 40 else 34
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, c + Vector2(-tw * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		if not owned:
			var msg := "Beat the jungle before this one to open it"
			var mw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			draw_string(font, Vector2(size.x * 0.5 - mw * 0.5, size.y * 0.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.TEXT)

	func _gui_input(e: InputEvent) -> void:
		if not owned:
			return
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			for i in n:
				if i <= maxi(cur, cleared) and e.position.distance_to(stone(i)) < 52.0:
					Sfx.play("tap")
					Game.play_journey(map_id, i)
					accept_event()
					return


## The top of the friendly home: the title, the real Earth rising over the
## jungle hills, and your animal on a leaf.
class Hero extends Control:
	var earth: EarthView

	func _init() -> void:
		custom_minimum_size = Vector2(0, 444)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		earth = EarthView.new()
		earth.radius_frac = 0.46
		earth.glow = 0.8
		var sel := String(Save.data.get("selected_map", "amazon"))
		earth.look_at_map(sel)
		earth.lat = clampf(earth.lat * 0.6, -25.0, 25.0)
		earth.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		earth.offset_left = -330
		earth.offset_right = 50
		earth.offset_top = 0
		add_child(earth)
		# room below the globe for its glow to fade out, inside the hero
		var fit := func():
			earth.offset_bottom = clampf(size.y, 380.0, 460.0)
			earth.centre = Vector2(0.5, 185.0 / earth.offset_bottom)
		fit.call()
		resized.connect(fit)
		var hills := Hills.new()
		hills.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(hills)
		var title := UI.label("Canopy\nCrossing", 76, UI.ACCENT, true)
		title.add_theme_constant_override("outline_size", 12)
		title.add_theme_color_override("font_outline_color", Color("0a2012"))
		title.add_theme_constant_override("line_spacing", -14)
		title.position = Vector2(0, 14)
		add_child(title)
		var sub := UI.label("Hop across the world's\nrainforests", 28, UI.TEXT)
		sub.position = Vector2(4, 196)
		add_child(sub)
		var a := Content.animal(String(Save.data.equipped_animal))
		var chip := UI.panel(Color(0.02, 0.08, 0.05, 0.75), 24, 14)
		chip.add_child(UI.label("%s · level %d" % [String(a.get("name", "")), Skills.level_of(String(a.get("id", "")))], 22, UI.TEXT, true))
		chip.position = Vector2(0, 288)
		add_child(chip)
		var skin := Economy.worn_skin(String(a.get("id", "")))
		var who: Control
		if skin == "" and ModelView.has_for(String(a.get("id", ""))):
			who = ModelView.make(String(a.id), Vector2(260, 240))
		else:
			var pr := Widgets.Portrait.new(a, Vector2(220, 220))
			for s in a.get("skins", []):
				if s.id == skin:
					pr.look = AnimalPainter.with_skin(a.look, s)
			who = pr
		who.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		who.offset_left = -who.custom_minimum_size.x * 0.5 + 40
		who.offset_right = who.custom_minimum_size.x * 0.5 + 40
		who.offset_top = -who.custom_minimum_size.y - 26
		who.offset_bottom = -26
		add_child(who)

	func _process(dt: float) -> void:
		if earth and not bool(Save.setting("reduce_motion", false)):
			earth.lon = wrapf(earth.lon + dt * 3.0, -180.0, 180.0)


## Jungle hills in front of the planet, and the leaf your animal stands on.
class Hills extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x + 48.0
		var h := size.y
		var o := Vector2(-24, 0)
		var layers := [[0.62, 54.0, Color("1a4d30")], [0.74, 40.0, Color("163f28")], [0.86, 30.0, Color("11331f")]]
		for li in layers.size():
			var L: Array = layers[li]
			var pts := PackedVector2Array()
			var base: float = h * float(L[0])
			for i in 25:
				var x := w * i / 24.0
				pts.append(o + Vector2(x, base - absf(sin(i * 0.9 + li * 1.7)) * float(L[1])))
			pts.append(o + Vector2(w, h))
			pts.append(o + Vector2(0, h))
			Draw.poly(self, pts, L[2])
		# the leaf
		var c := Vector2(size.x * 0.5 + 40, h - 30)
		var leaf := PackedVector2Array()
		for i in 21:
			var f := float(i) / 20.0
			leaf.append(c + Vector2(lerpf(-190, 190, f), -sin(f * PI) * 40.0))
		for i in range(20, -1, -1):
			var f := float(i) / 20.0
			leaf.append(c + Vector2(lerpf(-190, 190, f), sin(f * PI) * 14.0))
		Draw.poly(self, leaf, Color("3f9a4f"))
		Draw.line(self, c + Vector2(-180, 0), c + Vector2(180, -6), Color("2c7a3c"), 4.0)


## Ten stones for a jungle's levels: cleared ones dark, the next one big.
class Stones extends Control:
	var n := 10
	var cleared := 0
	var cur := 0

	func _init(count := 10, cleared_n := 0, current := 0) -> void:
		n = count
		cleared = cleared_n
		cur = current
		custom_minimum_size = Vector2(0, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var dark := Color("0c2618")
		var x := 18.0
		for i in n:
			var c := Vector2(x, size.y * 0.5)
			if i == cur:
				Draw.ellipse(self, c, 16, 16, dark)
				Draw.ellipse_line(self, c, 21, 21, Color(dark, 0.35), 4.0)
				x += 46.0
			elif i < cleared:
				Draw.ellipse(self, c, 12, 12, dark)
				x += 34.0
			else:
				Draw.ellipse_line(self, c, 11, 11, Color(dark, 0.5), 3.0)
				x += 34.0
		var font := UI.font(true)
		var text := "%d of %d" % [cur + 1, n]
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(font, Vector2(size.x - tw, size.y * 0.5 + 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, dark)


func _status_line() -> String:
	var parts := []
	if Store.is_weekend():
		parts.append(String(Content.live_ops.get("weekend", {}).get("label", "Weekend: 2x Gold")))
	if int(Save.data.get("gold_doubler_until", 0)) > int(Time.get_unix_time_from_system()):
		parts.append("Gold Doubler active")
	var aow := Store.animal_of_week()
	if aow != "":
		parts.append("Animal of the week: %s" % String(Content.animal(aow).name))
	var s := Progress.current_season()
	if not s.is_empty():
		parts.append("%s · tier %d/30 · %d days left" % [String(s.name), Progress.pass_tier(), Progress.season_days_left()])
	return "  ·  ".join(parts)


func _nudges() -> void:
	if Game.has_modal() or _nudge_shown or OS.get_cmdline_user_args().has("--no-nudges"):
		return
	_nudge_shown = true
	if _update_prompt():
		return
	if _economy_news():
		return
	if Progress.daily_reward_ready() and bool(Save.data.get("tutorial_done", false)):
		var entry := Progress.daily_reward()
		var nd: Dictionary = Content.onboarding.get("nudges", {}).get("daily_reward", {})
		var card := PromptCard.make(String(nd.get("title", "Daily reward")),
			String(nd.get("text", "")).format({"day": int(entry.get("day", 1))}) + "\n\n" + _reward_text(entry.get("reward", {})),
			[{"id": "claim", "text": "Claim", "color": UI.ACCENT}, {"id": "later", "text": "Later"}], Widgets.CurrencyIcon.new(_reward_icon(entry.get("reward", {})), 90))
		card.closed.connect(func(c):
			if c == "claim":
				Progress.claim_daily_reward()
				Sfx.play("unlock")
				Game.goto("home", {}, false))
		Game.modal(card)
		return
	# First unlock guide: right after the tutorial, point at the animals.
	if bool(Save.data.get("tutorial_done", false)) and Save.data.owned_animals.size() <= Content.starters().size() \
			and Economy.gold() >= int(Content.rarities.get("common", {}).get("gold", 125)) and not Save.flag("guide_first_unlock"):
		Save.set_flag("guide_first_unlock")
		var card2 := PromptCard.make("Unlock a new animal", "You have %d Gold, enough for a Common animal. Each one crosses differently." % Economy.gold(),
			[{"id": "go", "text": "Choose an animal", "color": UI.ACCENT}, {"id": "later", "text": "Later"}], Widgets.CurrencyIcon.new("gold", 90))
		card2.closed.connect(func(c):
			if c == "go":
				Game.goto("animals", {"filter_affordable": true}))
		Game.modal(card2)


## Remote config says this build is too old ("forced": play waits for the
## update) or a newer one is out ("soft": once per new build). True if shown.
func _update_prompt() -> bool:
	var state := RemoteConfig.update_state()
	if state == "":
		return false
	var latest := int(RemoteConfig.config.get("latest_build", 0))
	if state == "soft" and int(Save.data.prompts.get("update_seen", 0)) >= latest:
		return false
	var url := RemoteConfig.store_url()
	if state == "forced" and url == "":
		state = "soft"      # no store link to send them to: never lock the game
	var msg := String(RemoteConfig.config.get("update_message", ""))
	if msg == "":
		msg = "This version needs an update to keep playing." if state == "forced" else "A new version of Canopy Crossing is ready, with fixes and improvements."
	var buttons: Array = []
	if url != "":
		buttons.append({"id": "update", "text": "Update", "color": UI.ACCENT})
	if state == "soft":
		buttons.append({"id": "later", "text": "Later"})
	var card := PromptCard.make("Update available" if state == "soft" else "Update needed", msg, buttons)
	card.closed.connect(func(c):
		if c == "update" and url != "":
			OS.shell_open(url)
		if state == "forced":
			# keep asking: play waits for the update
			_nudge_shown = false
			call_deferred("_nudges"))
	if state == "soft":
		Save.data.prompts["update_seen"] = latest
		Save.mark()
	Analytics.event("update_prompt", {"state": state, "build": RemoteConfig.build_number(), "latest": latest})
	Game.modal(card)
	return true


## Once, after the update that brought Gold and Diamonds (Save version 2):
## what the old balances became. True if shown.
func _economy_news() -> bool:
	var n: Dictionary = Save.data.get("economy_news", {})
	if n.is_empty() or Save.flag("seen_economy_news"):
		return false
	Save.set_flag("seen_economy_news")
	var lines := ["Canopy Crossing now has Gold and Diamonds. Nothing you had is lost:"]
	if int(n.get("berries", 0)) > 1:
		lines.append("• Your %d Berries became %d Gold (2 Berries = 1 Gold, and every old price was halved too)." % [int(n.berries), int(n.gold)])
	if int(n.get("amber", 0)) > 0:
		lines.append("• Your %d Amber became %d Diamonds." % [int(n.amber), int(n.diamonds)])
	lines.append("From now on, Berries and Amber are what you pick up on the trail. Trade them for Gold in the store.")
	Game.modal(PromptCard.make("Gold and Diamonds", "\n".join(lines), [{"id": "ok", "text": "Great", "color": UI.ACCENT}], Widgets.CurrencyIcon.new("gold", 90)))
	return true


static func _reward_icon(r: Dictionary) -> String:
	for cur in ["gold", "diamonds", "berries", "amber"]:
		if r.has(cur):
			return cur
	return "heart" if String(r.get("item", "")) == "extra_life" else "gold"


static func _reward_text(r: Dictionary) -> String:
	for cur in Economy.CURRENCIES:
		if r.has(cur):
			return "+" + Economy.label(int(r[cur]), cur)
	if r.has("item"):
		return "+%d %s" % [int(r.get("count", 1)), String(Content.consumable(String(r.item)).get("name", r.item))]
	if r.has("animal"):
		return "New animal: %s" % String(Content.animal(String(r.animal)).get("name", ""))
	if r.has("cosmetic"):
		return String(Content.cosmetic(String(r.cosmetic)).get("name", ""))
	return ""


class HomeBackdrop extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		t += dt
		queue_redraw()

	func _draw() -> void:
		var s := size
		draw_rect(Rect2(Vector2.ZERO, s), Color("0e3a22"))
		for i in 6:
			var y := s.y * (0.55 + i * 0.09)
			var col := Color("1a5a32").lerp(Color("2a7a3a"), i / 6.0)
			draw_rect(Rect2(0, y, s.x, s.y * 0.09 + 1), col if i % 2 == 0 else col.darkened(0.08))
		var water := Rect2(0, s.y * 0.73, s.x, s.y * 0.09)
		draw_rect(water, Color("3a6a8a"))
		for i in 8:
			var x := fposmod(i * 140.0 + t * 30.0, s.x + 200) - 100
			Draw.rrect(self, Rect2(x, water.position.y + 12, 120, water.size.y - 24), 20, Color("7a5232"))
		for side in [0.0, 1.0]:
			for i in 9:
				var base := Vector2(side * s.x, i * s.y / 8.0)
				for j in 3:
					var d := Vector2((1.0 - side * 2.0) * (0.6 + j * 0.2), sin(t * 0.8 + i + j) * 0.2 - 0.3)
					Draw.leaf(self, base, d, 140 + j * 30, 46, Color("164a28").lerp(Color("2a7a3a"), j / 3.0))
		for k in int(s.x / 80.0) + 2:
			Draw.leaf(self, Vector2(k * 80.0, 0), Vector2(sin(k * 1.7) * 0.4, 1), 90 + 30 * sin(k * 2.3), 30, Color("123e22"))

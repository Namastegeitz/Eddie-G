extends Control
## Home: the equipped animal, the ways to play, currencies, and soft nudges
## (daily reward, daily challenge, animal of the week, pass progress). Two
## layouts: the friendly one with a bottom bar (remote switch "new_home",
## on) and the classic one.

var _nudge_shown := false


func _ready() -> void:
	Sfx.menu_music()
	if RemoteConfig.enabled("new_home"):
		_friendly()
	else:
		_classic()
	call_deferred("_nudges")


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
	var skin := String(Save.data.equipped_skin.get(String(a.id), ""))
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
	var next := next_level()
	var mp := Content.map(String(next.map))
	var stages: Array = mp.get("stages", [])
	var lvl := int(next.stage)
	# Play: your next level, through the jump-in dive
	var play := _card(UI.ACCENT, 196, func(): Game.play_journey(String(next.map), lvl))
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
	var sub := UI.label("%s · Level %d: %s" % [String(mp.get("name", "")), lvl + 1, String(stages[lvl].get("name", "")) if lvl < stages.size() else ""], 26, Color("0c2618"), true)
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pt.add_child(sub)
	ph.add_child(pt)
	pv.add_child(ph)
	pv.add_child(Stones.new(stages.size(), Progress.stages_cleared(String(next.map)), lvl))
	_fill(play, pv, 26)
	root.add_child(play)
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
	for it in [["infinity", "Endless", "No finish line", Color("245c3a"), func(): Game.goto("world", {"mode": "endless"})],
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


## Home, World, Animals, Store, Pass (with a badge when rewards wait).
func _nav_bar() -> Control:
	var bar := PanelContainer.new()
	var sb := UI.box(Color("08190f"), 0, 0, Color.TRANSPARENT, 0)
	sb.border_width_top = 2
	sb.border_color = Color("1d3f2b")
	bar.add_theme_stylebox_override("panel", sb)
	bar.name = "NavBar"
	var h := UI.hbox(4)
	bar.add_child(UI.margin(h, 10, 10, 10, 22))
	var claim := Progress.claimable_count()
	for it in [["home", "Home", ""], ["globe", "World", "world"], ["paw", "Animals", "animals"], ["bag", "Store", "store"], ["pass", "Pass", "pass"]]:
		var target := String(it[2])
		var here := target == ""
		var col := UI.ACCENT if here else Color("cfdccb")
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(0, 104)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = String(it[1])
		b.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, 18, 3, UI.TEXT, 0))
		var v := UI.vbox(4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := Icon.new(String(it[0]), col, Vector2(44, 44))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		v.add_child(UI.label(String(it[1]), 22, col, true, HORIZONTAL_ALIGNMENT_CENTER))
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ignore(v)
		b.add_child(v)
		if target == "pass" and claim > 0:
			var badge := UI.panel(UI.DANGER, 16, 6)
			badge.add_child(UI.label(str(claim), 18, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER))
			badge.position = Vector2(76, 2)
			_ignore(badge)
			b.add_child(badge)
		if not here:
			b.pressed.connect(func():
				Sfx.play("tap")
				Game.goto(target))
		h.add_child(b)
	return bar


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
		var skin := String(Save.data.equipped_skin.get(String(a.get("id", "")), ""))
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
		parts.append(String(Content.live_ops.get("weekend", {}).get("label", "Weekend: 2x Berries")))
	if int(Save.data.berry_doubler_until) > int(Time.get_unix_time_from_system()):
		parts.append("Berry Doubler active")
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
	if Progress.daily_reward_ready() and bool(Save.data.get("tutorial_done", false)):
		var entry := Progress.daily_reward()
		var nd: Dictionary = Content.onboarding.get("nudges", {}).get("daily_reward", {})
		var card := PromptCard.make(String(nd.get("title", "Daily reward")),
			String(nd.get("text", "")).format({"day": int(entry.get("day", 1))}) + "\n\n" + _reward_text(entry.get("reward", {})),
			[{"id": "claim", "text": "Claim", "color": UI.ACCENT}, {"id": "later", "text": "Later"}], Widgets.CurrencyIcon.new("berries", 90))
		card.closed.connect(func(c):
			if c == "claim":
				Progress.claim_daily_reward()
				Sfx.play("unlock")
				Game.goto("home", {}, false))
		Game.modal(card)
		return
	# First unlock guide: right after the tutorial, point at the animals.
	if bool(Save.data.get("tutorial_done", false)) and Save.data.owned_animals.size() <= Content.starters().size() \
			and Economy.berries() >= 250 and not Save.flag("guide_first_unlock"):
		Save.set_flag("guide_first_unlock")
		var card2 := PromptCard.make("Unlock a new animal", "You have %d Berries — enough for a Common animal. Each one crosses differently." % Economy.berries(),
			[{"id": "go", "text": "Choose an animal", "color": UI.ACCENT}, {"id": "later", "text": "Later"}], Widgets.CurrencyIcon.new("berries", 90))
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


static func _reward_text(r: Dictionary) -> String:
	if r.has("berries"):
		return "+%d Berries" % int(r.berries)
	if r.has("amber"):
		return "+%d Amber" % int(r.amber)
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

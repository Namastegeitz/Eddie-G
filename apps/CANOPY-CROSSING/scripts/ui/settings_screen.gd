extends Control
## Settings: audio, haptics, handedness, colour-blind hazard markers,
## reduced motion, the per-move timer, ad personalisation, restore
## purchases, replay the tutorial, reset progress, credits.


func _ready() -> void:
	var root := UI.vbox(12)
	var m := UI.margin(root, 24, int(UI.safe_top(self)) + 16, 24, 24)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	NavBar.attach(self, m, "")     # the bottom bar (switch bottom_bar_everywhere)
	root.add_child(TopBar.make(self, true, "Settings"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var box := UI.vbox(14)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	if RemoteConfig.enabled("player_accounts"):
		_players(box)
	box.add_child(_slider("Music", "music"))
	box.add_child(_slider("Sound effects", "sfx"))
	box.add_child(_music_style())
	box.add_child(_quality())
	if RemoteConfig.enabled("home_layout_picker") and RemoteConfig.enabled("new_home"):
		box.add_child(_home_layout())
	if RemoteConfig.enabled("start_from_behind") and RemoteConfig.enabled("chase_view") and RemoteConfig.enabled("first_person"):
		box.add_child(_start_view())
	box.add_child(_fpv_view())
	box.add_child(_toggle("Haptics", "haptics", "Light vibration on hops and hits."))
	box.add_child(_toggle("Left-handed controls", "left_handed", "Ability button on the left."))
	box.add_child(_toggle("Colour-blind hazard markers", "colorblind", "Warning triangles on deadly things, outlines on safe rides."))
	box.add_child(_toggle("Reduce motion", "reduce_motion", "No screen shake. The jump-in dive fades from step to step instead of zooming."))
	if RemoteConfig.enabled("jump_in"):
		box.add_child(_toggle("Jump-in dive", "jump_in", "The dive from space before a level: the whole story the first time in each jungle, then two seconds. Tap to skip it."))
	if RemoteConfig.enabled("free_look") and RemoteConfig.enabled("first_person"):
		box.add_child(_toggle("Look around", "free_look", "In the 3D views: hold your finger still, then drag up or down to look at your animal's feet or up into the canopy. Let go and the camera goes back behind. On a computer: the mouse wheel or a right-drag.", true))
	box.add_child(_toggle("Pause when you switch away", "auto_pause", "A call, a notification or another app pauses the run."))
	box.add_child(_toggle("Per-move timer on harder maps", "move_timer", "Some regions (like Bwindi) time each forward move."))
	if Ads.enabled:
		box.add_child(_toggle("Personalised ads", "ads_personalised", "Off by default. Only affects optional ads."))
	if CrashReport.installed():   # no switch in builds without a crash service (they send nothing)
		box.add_child(_toggle("Send crash reports", "crash_reports", "Helps us fix crashes and bugs. Reports say what went wrong and on which device, never who you are."))
	box.add_child(_silly_faces())
	box.add_child(_toggle("Mini-map", "mini_map", "A live map of the rows around you, and where you are in the level. Tap it to resize."))
	box.add_child(_toggle("Show FPS counter", "show_fps", "For checking smoothness on your device."))
	box.add_child(UI.label("Controls", 30, UI.ACCENT, true))
	box.add_child(UI.wrap_label("Tap anywhere to hop forward. Swipe up, down, left or right to hop that way. The round button uses your animal's ability; the eye button (tap or click) steps through bird's-eye, the view from behind and first person. Keyboard: arrows/WASD, Space for the ability, X to switch view, Q/E for power-ups, R to restart, Esc to pause. Gamepad: Y switches view.", 24, UI.TEXT))
	box.add_child(UI.button("Replay the tutorial", func(): Game.start_tutorial(), UI.PANEL_3, 26, 80))
	box.add_child(UI.button("Restore purchases", func():
		Store.restore()
		Game.modal(PromptCard.make("Restore purchases", "Asked the store for your purchases. Anything found is restored.", [{"id": "ok", "text": "OK"}])), UI.PANEL_3, 26, 80))
	box.add_child(UI.button("Reset all progress", func():
		var card := PromptCard.make("Reset everything?", "This player's levels, animals, Gold, Diamonds, Berries, Amber and best runs will be wiped. Other players on this device keep theirs. Jungle and animal packs bought with money stay.",
			[{"id": "reset", "text": "Reset", "color": UI.DANGER}, {"id": "cancel", "text": "Cancel"}])
		card.closed.connect(func(c):
			if c == "reset":
				Save.wipe()
				Store.share_device_products()     # packs bought on this device stay open
				Save.flush()
				Game.boot())
		Game.modal(card), Color("5a2a22"), 26, 80))
	box.add_child(UI.button("Credits and licences", func(): Game.modal(_credits_card()), UI.PANEL_3, 26, 80))
	box.add_child(UI.button("Privacy policy", func(): Game.modal(legal_card("privacy-policy")), UI.PANEL_3, 26, 80))
	box.add_child(UI.button("Terms of use", func(): Game.modal(legal_card("terms-of-use")), UI.PANEL_3, 26, 80))
	box.add_child(UI.label("About", 30, UI.ACCENT, true))
	box.add_child(UI.wrap_label("Canopy Crossing %s. Animals and places are real; facts are simplified for play. Conservation statuses follow the IUCN Red List where available.\nFont: Fredoka (SIL Open Font License). Globe outline: Natural Earth (public domain). Earth pictures: NASA Blue Marble (public domain, via NASA GIBS)." % String(ProjectSettings.get_setting("application/config/version")), 22, UI.MUTED))
	var dbg := UI.label("Analytics events this session: %d · billing: %s · ads: %s" % [Analytics.buffer.size(), Store.backend.name_label, Ads.backend], 20, UI.MUTED)
	dbg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(dbg)


## Players on this device: who is playing, switch, add, rename, remove.
func _players(box: VBoxContainer) -> void:
	box.add_child(UI.label("Players", 30, UI.ACCENT, true))
	var who := UI.label("Playing as %s · %d player%s on this device" % [Accounts.active_name(), Accounts.count(), "" if Accounts.count() == 1 else "s"], 26, UI.TEXT, true)
	who.name = "PlayingAs"
	box.add_child(who)
	box.add_child(UI.wrap_label("Each player has their own saved game. Jungle and animal packs bought with money are shared by everyone on this device; Diamonds stay with the player who bought them. Names stay on this device.", 21, UI.MUTED))
	var row := UI.hbox(10)
	var sw := UI.button("Switch player", func(): Game.modal(PlayersCard.make()), UI.ACCENT, 24, 76)
	sw.name = "SwitchPlayer"
	sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sw)
	var rn := UI.button("Rename", func():
		PlayersCard.ask_name("Rename %s" % Accounts.active_name(), Accounts.active_name(), func(t: String, cancelled: bool):
			if cancelled:
				return
			var r := Accounts.rename(Accounts.active_id, t)
			Game.goto("settings", {}, false)
			if String(r.get("note", "")) != "":
				Game.modal(PromptCard.make("Renamed", String(r.note), [{"id": "ok", "text": "OK"}]))), UI.PANEL_3, 24, 76)
	rn.name = "RenamePlayer"
	rn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rn)
	box.add_child(row)
	if Accounts.count() > 1:
		var rm := UI.button("Remove a player", func(): Game.modal(_remove_card()), Color("5a2a22"), 24, 72)
		rm.name = "RemovePlayer"
		box.add_child(rm)
		var ask := CheckButton.new()
		ask.text = "Ask who's playing when the game opens"
		ask.button_pressed = bool(Accounts.index.get("ask_on_start", true))
		ask.add_theme_font_size_override("font_size", 24)
		ask.toggled.connect(func(on): Accounts.set_ask_on_start(on))
		box.add_child(ask)


func _remove_card() -> PromptCard:
	var btns := []
	for p in Accounts.players():
		if String(p.id) != Accounts.active_id:
			btns.append({"id": String(p.id), "text": "Remove %s" % String(p.name), "color": Color("7a3a2a")})
	btns.append({"id": "cancel", "text": "Cancel"})
	var card := PromptCard.make("Remove a player", "Pick a player to remove (you can't remove the one playing now).", btns)
	card.closed.connect(func(id):
		if id == "cancel":
			return
		var p := Accounts.find(id)
		var sure := PromptCard.make("Remove %s?" % String(p.get("name", "")), "Their levels, Gold, Diamonds, animals and settings leave this device. Purchases made with money stay on the device for everyone.",
			[{"id": "yes", "text": "Remove", "color": UI.DANGER}, {"id": "no", "text": "Keep"}])
		sure.closed.connect(func(c):
			if c == "yes":
				Accounts.remove(id)
				Game.goto("settings", {}, false))
		Game.modal(sure))
	return card


func _slider(label: String, key: String) -> Control:
	var row := UI.hbox(12)
	var l := UI.label(label, 28)
	l.custom_minimum_size.x = 250
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Save.setting(key, 0.7))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 60
	s.value_changed.connect(func(v):
		Save.set_setting(key, v)
		if key == "sfx":
			Sfx.play("tap"))
	row.add_child(s)
	return row


## Music style: the calm songs (each tuned to 528 Hz or 963 Hz) or the
## original, livelier ones.
func _music_style() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("Music style", 28))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	var hint := UI.label("", 20, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hints := {"calm": "Slow, soothing songs. Each is tuned to 528 Hz or 963 Hz: every note is a pure ratio of that tone, with the tone itself humming softly underneath.",
		"classic": "The original livelier songs with drums."}
	var names := {"calm": "Calm · 528 / 963 Hz", "classic": "Classic"}
	for st in ["calm", "classic"]:
		var b := Button.new()
		b.text = String(names[st])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = (st == "calm") == Sfx.calm()
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("music_style", st)
				Sfx.refresh_style()
				Analytics.event("settings_music", {"style": st})
				hint.text = String(hints[st]))
		row.add_child(b)
	v.add_child(row)
	v.add_child(hint)
	hint.text = String(hints["calm" if Sfx.calm() else "classic"])
	return v


## First-person view: how much you see to the sides, above and ahead.
## Home layout (preview, switch home_layout_picker): today's home or one of
## the three prototypes Eddie is choosing between.
func _home_layout() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("Home layout (preview)", 28))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	var cur := String(Save.setting("home_layout", "friendly"))
	for st in [["friendly", "Today's home"], ["tidy", "A: Tidy"], ["live", "B: Live jungle"], ["path", "C: Level path"]]:
		var b := Button.new()
		b.name = "Home_" + String(st[0])
		b.text = String(st[1])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = String(st[0]) == cur
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("home_layout", String(st[0]))
				Analytics.event("settings_home_layout", {"layout": String(st[0])}))
		grid.add_child(b)
	v.add_child(grid)
	var hint := UI.label("Try each one: tap Home on the bottom bar to see it.", 20, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	return v


## Start runs: from behind (the default) or in the view you last used.
func _start_view() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("Start every run", 28))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	var cur := String(Save.setting("start_view", "behind"))
	for st in [["behind", "From behind"], ["last", "Last view used"]]:
		var b := Button.new()
		b.name = "Start_" + String(st[0])
		b.text = String(st[1])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = String(st[0]) == cur
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("start_view", String(st[0]))
				Analytics.event("settings_start_view", {"view": String(st[0])}))
		row.add_child(b)
	v.add_child(row)
	var hint := UI.label("The eye button still switches views during a run.", 20, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	return v


func _fpv_view() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("First-person view", 28))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	var hint := UI.label("", 20, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var names := {"wide": "Wide", "extra": "Extra wide", "classic": "Classic"}
	var hints := {"wide": "The eye sits a little behind and above the head, so the whole way ahead is in view.",
		"extra": "Further back and wider still: the most to the sides (edges stretch a little).",
		"classic": "The original, closer view."}
	var cur := String(Save.setting("fpv_view", "wide"))
	for st in ["wide", "extra", "classic"]:
		var b := Button.new()
		b.text = String(names[st])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = st == cur
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("fpv_view", st)
				Analytics.event("settings_fpv_view", {"view": st})
				hint.text = String(hints[st]))
		row.add_child(b)
	v.add_child(row)
	v.add_child(hint)
	hint.text = String(hints.get(cur, hints.wide))
	return v


## Graphics: Auto / High / Medium / Low as four big tap targets.
func _quality() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("Graphics", 28))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	var hint := UI.label("", 20, UI.MUTED)
	var names := {"auto": "Auto", "ultra": "Ultra", "high": "High", "medium": "Medium", "low": "Low"}
	var hints := {"auto": "Picks for your device (now: %s).", "ultra": "For strong computers: High plus soft contact shadows, softer sun shadows and extra-sharp 3D.",
		"high": "Sharpest: fur and feather detail, full-resolution anti-aliased 3D with shadows.",
		"medium": "Outlines and shading, lighter 3D. Best for most phones.", "low": "Flat shapes for older phones and the longest battery life."}
	var show := func(q: String):
		hint.text = String(hints[q]) % Gfx.level().capitalize() if q == "auto" else String(hints[q])
	for q in Gfx.LEVELS:
		var b := Button.new()
		b.text = String(names[q])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = Gfx.choice() == q
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true          # five choices share a phone-width row
		b.add_theme_font_size_override("font_size", 22)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("graphics", q)
				Gfx.apply(get_tree())
				Analytics.event("settings_graphics", {"quality": q, "resolved": Gfx.level()})
				show.call(q))
		row.add_child(b)
	v.add_child(row)
	v.add_child(hint)
	show.call(Gfx.choice())
	v.add_child(_choice_row("Frame rate", "fps_cap", [["max", "Max"], ["60", "60"], ["30", "30 (battery)"]],
		"Max follows your screen (up to 120 on some phones). 30 saves battery."))
	v.add_child(_choice_row("First-person resolution", "res_3d", [["auto", "Auto"], ["100", "100%"], ["75", "75%"], ["50", "50%"]],
		"Lower is smoother and cooler on older phones."))
	return v


## A row of buttons for one setting (frame rate, 3D resolution).
func _choice_row(title: String, key: String, options: Array, hint_text: String) -> Control:
	var v := UI.vbox(4)
	v.add_child(UI.label(title, 24))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	for o in options:
		var b := Button.new()
		b.text = String(o[1])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = String(Save.setting(key, options[0][0])) == String(o[0])
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 22)
		b.accessibility_name = "%s: %s" % [title, String(o[1])]
		b.toggled.connect(func(on):
			if on:
				Save.set_setting(key, String(o[0]))
				Gfx.apply(get_tree())
				Analytics.event("settings_" + key, {"value": String(o[0])}))
		row.add_child(b)
	v.add_child(row)
	var h := UI.label(hint_text, 20, UI.MUTED)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(h)
	return v


## Silly faces: seen from your own animal's eyes (first person), in both
## views, or off.
func _silly_faces() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.label("Silly faces", 28))
	var row := UI.hbox(8)
	var group := ButtonGroup.new()
	var hint := UI.label("", 20, UI.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hints := {"fpv": "Now and then an animal looks right at you through your animal's own eyes (first person) and pulls a silly face. Just for fun: it never changes where they go.",
		"both": "Silly faces in first person, and in bird's-eye too (a face pops over the animal, looking up at you).",
		"off": "No silly faces."}
	var names := {"fpv": "First person", "both": "Both views", "off": "Off"}
	for st in ["fpv", "both", "off"]:
		var b := Button.new()
		b.text = String(names[st])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = st == SillyFaces.choice()
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.toggled.connect(func(on):
			if on:
				Save.set_setting("silly_faces", st)
				hint.text = String(hints[st]))
		row.add_child(b)
	v.add_child(row)
	hint.text = String(hints[SillyFaces.choice()])
	v.add_child(hint)
	return v


func _toggle(label: String, key: String, hint: String, on_by_default := false) -> Control:
	var v := UI.vbox(2)
	var c := CheckButton.new()
	c.text = label
	c.button_pressed = bool(Save.setting(key, on_by_default))
	c.custom_minimum_size.y = 64
	c.toggled.connect(func(on): Save.set_setting(key, on))
	v.add_child(c)
	# hints wrap, so a long one can't make the page wider than the screen
	var h := UI.label(hint, 20, UI.MUTED)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(h)
	return v


## Credits and licences: who made what, and the licence texts the game must
## carry (Godot's MIT licence and its third-party notices come from the engine).
## The privacy policy or terms of use (content/legal/<name>.md), the same
## text as the web pages made from it by tools/legal_pages.py.
static func legal_text(legal_name: String) -> String:
	var f := FileAccess.open("res://content/legal/%s.md" % legal_name, FileAccess.READ)
	if f == null:
		return ""
	var dev := String(ProjectSettings.get_setting("canopy/legal/developer", ""))
	var email := String(ProjectSettings.get_setting("canopy/legal/email", ""))
	return keep_variant(f.get_as_text(), "crash" if CrashReport.installed() else "nocrash").format({
		"developer": dev if dev != "" else "the developer named on its Google Play page",
		"email": email if email != "" else "the contact email on the game's Google Play page"})


## Keeps the lines between <!-- variant --> and <!-- /variant --> for the
## chosen variant and drops other marked blocks (the policy describes crash
## reports only in builds that can send them; tools/legal_pages.py does the same).
static func keep_variant(text: String, variant: String) -> String:
	var out: Array[String] = []
	var block := ""
	for line in text.split("\n"):
		var t := line.strip_edges()
		if t.begins_with("<!-- /") and t.ends_with("-->"):
			block = ""
			continue
		if t.begins_with("<!-- ") and t.ends_with("-->"):
			block = t.trim_prefix("<!-- ").trim_suffix("-->").strip_edges()
			continue
		if block == "" or block == variant:
			out.append(line)
	return "\n".join(out)


static func legal_card(legal_name: String) -> Control:
	var title := ""
	var out: Array[String] = []
	for line in legal_text(legal_name).split("\n"):
		if line.begins_with("# "):
			title = line.substr(2)
		elif line.begins_with("## "):
			out.append("\n" + line.substr(3).to_upper())
		elif line.begins_with("- "):
			out.append("•  " + line.substr(2))
		else:
			out.append(line)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lab := UI.label("\n".join(out).strip_edges(), 20, UI.TEXT)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = 520
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lab)
	return PromptCard.make(title.trim_prefix("Canopy Crossing "), "", [{"id": "ok", "text": "Close", "color": UI.ACCENT}], scroll)


func _credits_card() -> Control:
	var lines: Array[String] = [
		"Canopy Crossing %s" % String(ProjectSettings.get_setting("application/config/version")),
		"Game, code, music and sound: Canopy Crossing (Aethertek).",
		"Made with Godot Engine (godotengine.org), MIT licence.",
		"Font: Fredoka, SIL Open Font License 1.1.",
		"Globe outline: Natural Earth (public domain).",
		"Earth pictures: NASA Blue Marble (public domain, via NASA GIBS).",
		"3D models: made with Meshy (meshy.ai).",
		"Conservation statuses: IUCN Red List.",
	]
	if Engine.has_singleton("SentrySDK"):
		lines.append("Crash reports: Sentry SDK for Godot, MIT licence.")
	if Engine.has_singleton("CanopyCrashlytics"):
		lines.append("Crash reports: Firebase Crashlytics (Google).")
	if Engine.has_singleton("InappReviewPlugin"):
		lines.append("Rating card: Godot In-app Review plugin, MIT licence.")
	if Engine.has_singleton("GodotGooglePlayBilling"):
		lines.append("Purchases: Godot Google Play Billing plugin, MIT licence.")
	var text := "\n".join(lines) + "\n\n--- Godot Engine licence ---\n" + Engine.get_license_text()
	text += "\n--- Third-party licences in Godot ---\n"
	for part in Engine.get_copyright_info():
		text += "\n" + String(part.get("name", ""))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lab := UI.label(text, 18, UI.TEXT)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = 520
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lab)
	return PromptCard.make("Credits and licences", "", [{"id": "ok", "text": "Close", "color": UI.ACCENT}], scroll)


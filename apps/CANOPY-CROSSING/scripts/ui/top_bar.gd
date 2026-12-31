class_name TopBar
extends RefCounted
## Back button (optional), title, and live Gold / Diamonds chips. Tapping
## Gold opens the store's Gold page (Trading Post and Diamond trades), tapping
## Diamonds opens the Diamond packs.


static func make(owner: Control, back := true, title := "") -> HBoxContainer:
	var bar := UI.hbox(12)
	if back:
		var b := UI.button("‹ Back", func(): Game.back(), UI.PANEL_2, 28, 72)
		b.custom_minimum_size.x = 150
		bar.add_child(b)
	if title != "":
		var t := UI.label(title, 40, UI.ACCENT, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(t)
	elif not back and RemoteConfig.enabled("player_accounts"):
		# Home: who is playing; tap to switch or add a player
		bar.add_child(_player_chip())
	else:
		bar.add_child(UI.spacer(0, 1))
		bar.get_child(bar.get_child_count() - 1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gold := _chip(bar, "gold", "gold")
	var dia := _chip(bar, "diamonds", "diamonds")
	var refresh := func():
		if is_instance_valid(gold):
			(gold.get_node("Value") as Label).text = str(Economy.gold())
			(dia.get_node("Value") as Label).text = str(Economy.diamonds())
	Economy.currency_changed.connect(refresh)
	owner.tree_exiting.connect(func(): Economy.currency_changed.disconnect(refresh))
	return bar


## The player's name with a small badge, on Home. Opens "Who's playing?".
static func _player_chip() -> Control:
	var wrap := HBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := Button.new()
	b.name = "PlayerChip"
	b.tooltip_text = "Switch player"
	b.clip_text = true
	b.custom_minimum_size = Vector2(150, 64)
	b.add_theme_stylebox_override("normal", UI.box(Color(0.02, 0.08, 0.05, 0.55), 32, 2, Color("2f6a44"), 12))
	b.add_theme_stylebox_override("hover", UI.box(Color(0.05, 0.14, 0.09, 0.7), 32, 2, UI.ACCENT, 12))
	b.add_theme_stylebox_override("pressed", UI.box(Color(0.05, 0.14, 0.09, 0.8), 32, 2, UI.ACCENT, 12))
	b.add_theme_font_override("font", UI.font(true))
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", UI.TEXT)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var ic := Icon.new("person", UI.ACCENT, Vector2(30, 30))
	ic.position = Vector2(10, 17)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	b.text = "        " + Accounts.active_name()
	b.pressed.connect(func(): Game.modal(PlayersCard.make()))
	wrap.add_child(b)
	return wrap


static func _chip(bar: HBoxContainer, kind: String, section: String) -> HBoxContainer:
	var chip := Widgets.currency_chip(kind, str(Economy.balance(kind)), 28)
	var btn := Button.new()
	btn.flat = true
	btn.name = "Chip_" + kind
	btn.tooltip_text = Economy.NAMES.get(kind, kind)
	btn.custom_minimum_size = Vector2(120, 60)
	btn.add_child(chip)
	chip.set_anchors_preset(Control.PRESET_FULL_RECT)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.pressed.connect(func(): Game.goto("store", {"section": section}))
	bar.add_child(btn)
	return chip

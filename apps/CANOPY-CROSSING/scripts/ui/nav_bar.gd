class_name NavBar
extends RefCounted
## The bottom bar: Home, World, Animals, Store, Pass (with a badge when
## rewards wait). On Home with the friendly layout, and on every main screen
## (World, Animals, Store, Pass, Settings) with the remote switch
## "bottom_bar_everywhere", so any part of the game is one tap away.

const TABS := [["home", "Home", "home"], ["globe", "World", "world"], ["paw", "Animals", "animals"], ["bag", "Store", "store"], ["pass", "Pass", "pass"]]
## the bar's height before it is laid out (buttons, margins, border)
const HEIGHT := 138.0


## Bars on screens other than Home.
static func everywhere() -> bool:
	return RemoteConfig.enabled("bottom_bar_everywhere") and RemoteConfig.enabled("new_home")


## The bar; `current` is the screen it sits on ("home", "world", ... or ""
## for none, like Settings).
static func make(current: String) -> PanelContainer:
	var bar := PanelContainer.new()
	var sb := UI.box(Color("08190f"), 0, 0, Color.TRANSPARENT, 0)
	sb.border_width_top = 2
	sb.border_color = Color("1d3f2b")
	bar.add_theme_stylebox_override("panel", sb)
	bar.name = "NavBar"
	var h := UI.hbox(4)
	bar.add_child(UI.margin(h, 10, 10, 10, 22))
	var claim := Progress.claimable_count()
	for it in TABS:
		var target := String(it[2])
		var here := target == current
		var col := UI.ACCENT if here else Color("cfdccb")
		var b := Button.new()
		b.name = "Tab_" + target
		b.flat = true
		b.custom_minimum_size = Vector2(0, 104)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = String(it[1])
		b.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, 18, 3, UI.TEXT, 0))
		if here:
			# the screen you are on: a soft pill behind its icon
			b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.06), 18, 0, Color.TRANSPARENT, 0))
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


## Puts the bar along the bottom of `screen` and lifts `content` (a
## full-screen control) above it. Nothing happens with the switch off.
static func attach(screen: Control, content: Control, current: String) -> void:
	if not everywhere():
		return
	var bar := make(current)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	screen.add_child(bar)
	content.offset_bottom = -HEIGHT
	bar.resized.connect(func():
		if is_instance_valid(content):
			content.offset_bottom = -bar.size.y)


static func _ignore(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in c.get_children():
		if ch is Control:
			_ignore(ch)

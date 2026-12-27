class_name WordKeys
extends Control
## An on-screen keyboard for the front screen's text bar: big keys for thumbs,
## a gamepad can walk over them, and a real keyboard types into it too.

signal done(text: String)
signal cancelled

const ROWS := ["1234567890", "QWERTYUIOP", "ASDFGHJKL'", "ZXCVBNM,.!?"]

var text := ""
var shift := true
var _line: Label
var _count: Label
var _letters: Array[Button] = []
var _t := 0.0


static func make(start: String, from_pad := false) -> WordKeys:
	var k := WordKeys.new()
	k.name = "WordKeys"
	k.text = start
	k.shift = start == ""
	k.set_meta("pad", from_pad)
	return k


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_scroll_ignore")
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.0, 0.06, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var w := size.x if size.x > 10.0 else get_viewport_rect().size.x
	var kw := clampf((w - 24.0) / 11.0 - 6.0, 44.0, 88.0)
	var kh := clampf(kw * 1.02, 56.0, 64.0)
	var panel := PanelContainer.new()
	panel.name = "Keys"
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.07, 0.04, 0.17, 0.97), 22, UiKit.CYAN.darkened(0.2), 2))
	add_child(panel)
	var v := UiKit.vbox(6)
	panel.add_child(v)
	var top := UiKit.hbox(10)
	v.add_child(top)
	_line = UiKit.label("", 28)
	_line.name = "Typed"
	_line.add_theme_font_override("font", RisingWords.font("hand"))
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_line.clip_text = true
	_line.custom_minimum_size = Vector2(0, 40)
	top.add_child(_line)
	_count = UiKit.label("", 18, UiKit.DIM)
	top.add_child(_count)
	var first: Button = null
	for r: String in ROWS:
		var row := UiKit.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		for i in r.length():
			var ch := r[i]
			var b := _key(ch, Vector2(kw, kh), func() -> void: type(ch))
			row.add_child(b)
			if ch.to_lower() != ch:
				_letters.append(b)
			if ch == "Q":
				first = b
	var last := UiKit.hbox(6)
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(last)
	last.add_child(_key("Close", Vector2(kw * 1.7, kh), func() -> void: cancelled.emit(), "KeyClose"))
	last.add_child(_key("⇧", Vector2(kw * 1.2, kh), func() -> void:
		shift = not shift
		_show(), "KeyShift"))
	last.add_child(_key("space", Vector2(kw * 3.1, kh), func() -> void: type(" "), "KeySpace"))
	last.add_child(_key("⌫", Vector2(kw * 1.4, kh), backspace, "KeyBack"))
	var go := _key("RISE ▲", Vector2(kw * 2.3, kh), func() -> void: done.emit(text), "KeyRise")
	go.add_theme_color_override("font_color", UiKit.GOLD)
	last.add_child(go)
	var need := panel.get_combined_minimum_size()
	UiKit.place(panel, Vector2(0.5, 1.0), Vector2(-need.x * 0.5, -need.y - 10.0 - UiKit.safe_insets(get_viewport()).bottom), need)
	_show()
	if bool(get_meta("pad", false)):
		UiKit.focus_later(first)
	else:
		var f := get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()


func _key(label: String, sz: Vector2, cb: Callable, p_name := "") -> Button:
	var b := UiKit.button(label, func() -> void: pass, 24)
	b.name = p_name if p_name != "" else "Key_%d" % label.unicode_at(0)
	b.custom_minimum_size = sz
	var looks := {"normal": [Color(0.16, 0.11, 0.33), UiKit.CYAN.darkened(0.45), 2], "hover": [Color(0.22, 0.16, 0.42), UiKit.CYAN, 2],
		"focus": [Color(0.3, 0.2, 0.5), UiKit.GOLD, 3], "pressed": [Color(0.4, 0.3, 0.62), Color.WHITE, 3], "hover_pressed": [Color(0.4, 0.3, 0.62), Color.WHITE, 3]}
	for st: String in looks:
		var sb := UiKit.box(looks[st][0], 12, looks[st][1], looks[st][2])
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	return b


func type(ch: String) -> void:
	if text.length() >= RisingWords.MAX_CHARS or (ch == " " and (text == "" or text.ends_with(" "))):
		return
	text += ch.to_upper() if shift else ch.to_lower()
	if ch.to_lower() != ch.to_upper():
		shift = false
	_show()


func backspace() -> void:
	text = text.left(-1)
	if text == "":
		shift = true
	_show()


func _show() -> void:
	for b in _letters:
		b.text = b.text.to_upper() if shift else b.text.to_lower()
	_count.text = "%d/%d" % [text.length(), RisingWords.MAX_CHARS]
	_line.text = text + ("_" if fmod(_t, 1.0) < 0.55 else " ")
	# keep the end of a long line in sight
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _line.get_theme_font("font").get_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x > _line.size.x and _line.size.x > 1.0 else HORIZONTAL_ALIGNMENT_LEFT


func _process(dt: float) -> void:
	_t += dt
	_show()


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		if not e.pressed:
			return
		match e.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				done.emit(text)
			KEY_ESCAPE:
				cancelled.emit()
			KEY_BACKSPACE:
				backspace()
			_:
				if e.unicode < 32 or e.ctrl_pressed or e.meta_pressed:
					return      # arrows, Tab: walk over the keys
				var c := String.chr(e.unicode)
				if text.length() < RisingWords.MAX_CHARS and not (c == " " and (text == "" or text.ends_with(" "))):
					text += c
					shift = false
					_show()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		if e.is_action_pressed("ui_cancel"):
			cancelled.emit()
		elif e.button_index == JOY_BUTTON_X:
			backspace()
		elif e.button_index == JOY_BUTTON_START:
			done.emit(text)
		else:
			return
		get_viewport().set_input_as_handled()


## A tap outside the keys closes the keyboard; the text bar keeps its words.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		cancelled.emit()

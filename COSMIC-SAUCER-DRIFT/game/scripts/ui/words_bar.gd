class_name WordsBar
extends HBoxContainer
## The front screen's text bar: write your own words, press RISE, and they
## come up out of the ground in 3D letters (RisingWords). An empty bar brings
## the built-in question back. Phones, tablets and gamepads get the game's own
## keyboard (WordKeys), because a web page can't open the phone's.

signal keys_opened(keys: WordKeys)

var stage: MenuStage
var edit: LineEdit
var rise: Button
var style: Button
var keys: WordKeys = null
var _by_touch := false


static func make(p_stage: MenuStage) -> WordsBar:
	var b := WordsBar.new()
	b.stage = p_stage
	b._build()
	return b


func _build() -> void:
	name = "WordsBar"
	add_theme_constant_override("separation", 8)
	edit = LineEdit.new()
	edit.name = "WordsEdit"
	edit.placeholder_text = "Write your own words…"
	edit.max_length = RisingWords.MAX_CHARS
	edit.text = String(Save.setting("title_words"))
	edit.virtual_keyboard_enabled = false
	edit.context_menu_enabled = false
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size = Vector2(0, 58)
	edit.add_theme_font_override("font", RisingWords.font("hand"))
	edit.add_theme_font_size_override("font_size", 24)
	edit.add_theme_color_override("font_color", Color.WHITE)
	edit.add_theme_color_override("font_placeholder_color", Color(0.75, 0.7, 0.9, 0.75))
	edit.add_theme_color_override("caret_color", UiKit.GOLD)
	edit.add_theme_stylebox_override("normal", UiKit.box(Color(0.05, 0.03, 0.14, 0.86), 16, UiKit.CYAN.darkened(0.2), 2))
	edit.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 16, UiKit.GOLD, 3))
	edit.text_submitted.connect(func(t: String) -> void: submit(t))
	edit.gui_input.connect(_edit_input)
	add_child(edit)
	style = UiKit.button("Aa", _next_style, 22, 64)
	style.name = "WordsStyle"
	style.custom_minimum_size.y = 58
	style.tooltip_text = "Handwritten or block letters"
	add_child(style)
	_show_style()
	rise = UiKit.button("RISE ▲", func() -> void: submit(edit.text), 24, 130)
	rise.name = "WordsRise"
	rise.custom_minimum_size.y = 58
	add_child(rise)


func _show_style() -> void:
	style.add_theme_font_override("font", RisingWords.font(String(Save.setting("title_words_style"))))


func _next_style() -> void:
	Save.set_setting("title_words_style", "block" if String(Save.setting("title_words_style")) == "hand" else "hand")
	_show_style()
	if stage and stage.words_on():
		stage.words.raise(stage.words.words, String(Save.setting("title_words_style")), stage.words_place())


func submit(text: String) -> void:
	var t := RisingWords.clean(text)
	edit.text = t
	edit.caret_column = t.length()
	if stage:
		stage.write_words(t)


## A tap (or A on a pad) opens the game's keyboard; a mouse click just types.
func _edit_input(e: InputEvent) -> void:
	var tap: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and (e.device == InputEvent.DEVICE_ID_EMULATION or Game.handheld())
	var pad: bool = e is InputEventJoypadButton and e.is_action_pressed("ui_accept")
	if tap or pad or (e is InputEventScreenTouch and e.pressed):
		edit.accept_event()
		open_keys(pad)


func open_keys(from_pad := false) -> void:
	if keys_open():
		return
	keys = WordKeys.make(edit.text, from_pad)
	keys.done.connect(func(t: String) -> void:
		submit(t)
		close_keys())
	keys.cancelled.connect(close_keys)
	keys_opened.emit(keys)


func keys_open() -> bool:
	return keys != null and is_instance_valid(keys) and not keys.is_queued_for_deletion()


func close_keys() -> void:
	if keys_open():
		keys.queue_free()
	keys = null
	if is_inside_tree():
		rise.grab_focus()

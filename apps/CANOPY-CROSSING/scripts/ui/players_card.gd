class_name PlayersCard
extends Control
## "Who's playing?": every player on this device with their animal, name,
## levels, Gold and Diamonds. Tap one to switch (their own saved game
## loads), or add a new player with a fresh game. Shown from Home's player
## chip, from Settings, and when the game opens with two or more players.

signal done(id: String)

var mode := "switch"      # "start": the game just opened, picking is the only way on
var _list: VBoxContainer


static func make(m := "switch") -> PlayersCard:
	var c := PlayersCard.new()
	c.mode = m
	c.name = "PlayersCard"
	return c


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(UI.PANEL, 30, 28)
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 30, 4, UI.ACCENT.darkened(0.1), 28))
	center.add_child(panel)
	var box := UI.vbox(14)
	panel.add_child(box)
	box.add_child(UI.label("Who's playing?", 42, UI.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.wrap_label("Each player has their own saved game: levels, Gold, Diamonds, animals and settings.", 22, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_list = UI.vbox(10)
	box.add_child(_list)
	_fill()
	if Accounts.can_add():
		var add := UI.button("+ Add a player", func(): ask_name("New player", "", _on_new_name), UI.PANEL_3, 28, 84)
		add.name = "AddPlayer"
		box.add_child(add)
	if mode != "start":
		var close := UI.button("Close", func(): _close(""), UI.PANEL_2, 26, 76)
		close.name = "ClosePlayers"
		box.add_child(close)


func _fill() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	for p in Accounts.players():
		_list.add_child(_row(p))


func _row(p: Dictionary) -> Control:
	var id := String(p.id)
	var on := id == Accounts.active_id
	var sm: Dictionary = p.get("summary", {})
	var b := Button.new()
	b.name = "Player_" + id
	b.custom_minimum_size = Vector2(0, 112)
	b.add_theme_stylebox_override("normal", UI.box(Color("1d4a2e") if on else UI.PANEL_2, 22, 3 if on else 0, UI.ACCENT, 10))
	b.add_theme_stylebox_override("hover", UI.box((Color("1d4a2e") if on else UI.PANEL_2).lightened(0.08), 22, 3 if on else 0, UI.ACCENT, 10))
	b.add_theme_stylebox_override("pressed", UI.box(UI.PANEL_3, 22, 3, UI.ACCENT, 10))
	b.pressed.connect(func(): _pick(id))
	var h := UI.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	var a := Content.animal(String(sm.get("animal", "")))
	if a.is_empty():
		a = Content.animal(Content.starters()[0] if not Content.starters().is_empty() else "")
	var pt := Widgets.Portrait.new(a, Vector2(92, 92))
	pt.animate = false
	pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pt)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UI.label(String(p.name), 32, UI.TEXT, true)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var info := "New game" if sm.is_empty() else "%d level%s · %d Gold · %d Diamonds" % [int(sm.get("levels", 0)), "" if int(sm.get("levels", 0)) == 1 else "s", int(sm.get("gold", 0)), int(sm.get("diamonds", 0))]
	var il := UI.label(info, 22, UI.MUTED)
	il.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(il)
	h.add_child(v)
	if on:
		var badge := UI.label("Playing", 22, UI.ACCENT, true)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(badge)
	b.add_child(h)
	return b


func _pick(id: String) -> void:
	if id != Accounts.active_id:
		Accounts.switch_to(id)
		Sfx.play("equip")
	_close(id)
	Game.goto("home", {}, false)


func _on_new_name(typed: String, cancelled: bool) -> void:
	if cancelled:
		return
	var r := Accounts.create(typed)
	if not bool(r.ok):
		Game.modal(PromptCard.make("Can't add a player", String(r.note), [{"id": "ok", "text": "OK"}]))
		return
	Accounts.switch_to(String(r.id))
	Sfx.play("unlock")
	_close(String(r.id))
	Game.goto("home", {}, false)
	var text := "A fresh game starts in the Amazon. Clear levels to earn Gold, and pick up Berries on the trail to trade for more."
	if String(r.note) != "":
		text = String(r.note) + "\n\n" + text
	Game.modal(PromptCard.make("Welcome, %s!" % String(r.name), text, [{"id": "ok", "text": "Let's go", "color": UI.ACCENT}]))


func _close(id: String) -> void:
	done.emit(id)
	queue_free()


func _gui_input(event: InputEvent) -> void:
	accept_event()


## Ask for a player's name. On the web the page's own text box opens (phone
## browsers only raise the keyboard for one); elsewhere a field in a card.
## `done` gets (text, cancelled).
static func ask_name(title: String, current: String, done_cb: Callable) -> void:
	if WebTextPrompt.available():
		WebTextPrompt.open(title, "Name", "OK", Accounts.NAME_MAX, func(t: String):
			# the page box reports Cancel as empty text: nothing typed means cancel
			done_cb.call(t, t.strip_edges() == ""))
		return
	var card := PromptCard.make(title, "", [{"id": "ok", "text": "OK", "color": UI.ACCENT}, {"id": "cancel", "text": "Cancel"}])
	var field := LineEdit.new()
	field.name = "NameField"
	field.text = current
	field.placeholder_text = "Name (up to %d letters)" % Accounts.NAME_MAX
	field.max_length = Accounts.NAME_MAX
	field.custom_minimum_size = Vector2(520, 72)
	field.add_theme_font_override("font", UI.font(true))
	field.add_theme_font_size_override("font_size", 30)
	field.add_theme_color_override("font_color", UI.TEXT)
	field.add_theme_color_override("font_placeholder_color", Color("8aa894"))
	field.add_theme_stylebox_override("normal", UI.box(Color("0b2416"), 16, 2, Color("2f6a44"), 14))
	field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_extra(field)
	# the field goes under the title, above the buttons
	field.get_parent().move_child(field, 1)
	field.text_submitted.connect(func(_t): card.close("ok"))
	card.closed.connect(func(c): done_cb.call(field.text, c != "ok"))
	Game.modal(card)
	field.call_deferred("grab_focus")

class_name PromoBar
extends PanelContainer
## The promo code bar at the bottom of Home: type a code, tap Redeem
## ("travel" opens every jungle). Codes live in content/store/promo_codes.json.
## Shown only where Store.promo_offered(): not in Google Play or App Store
## builds, whose prices stay. On the web the field opens a real text box from
## the page (WebTextPrompt), so a phone's keyboard comes up.

signal redeemed(result: Dictionary)

var field: LineEdit
var redeem_button: Button
var host: Control            # where the result card goes
var _last := ""              # the last result, for the web build's smoke test
var _hook_t := 0.0


static func make(host_control: Control) -> PromoBar:
	var b := PromoBar.new()
	b.host = host_control
	b._build()
	return b


func _build() -> void:
	name = "PromoBar"
	add_theme_stylebox_override("panel", UI.box(Color("0f2a1b"), 24, 2, Color("2f6a44"), 8))
	var h := UI.hbox(12)
	add_child(h)
	var ic := Icon.new("ticket", Color("ffd98a"), Vector2(44, 44))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(UI.margin(ic, 8, 0, 0, 0))
	field = LineEdit.new()
	field.name = "PromoField"
	field.placeholder_text = "Promo code"
	field.max_length = int(Content.promo.get("max_length", 24))
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size = Vector2(0, 64)
	field.add_theme_font_override("font", UI.font(true))
	field.add_theme_font_size_override("font_size", 28)
	field.add_theme_color_override("font_color", UI.TEXT)
	field.add_theme_color_override("font_placeholder_color", Color("8aa894"))
	field.add_theme_color_override("caret_color", UI.ACCENT)
	field.add_theme_stylebox_override("normal", UI.box(Color("0b2416"), 16, 2, Color("2f6a44"), 14))
	var fs := UI.box(Color.TRANSPARENT, 16, 3, UI.ACCENT, 14)
	fs.draw_center = false
	field.add_theme_stylebox_override("focus", fs)
	field.tooltip_text = "Promo code"
	field.text_submitted.connect(func(t: String): submit(t))
	if WebTextPrompt.available():
		field.virtual_keyboard_enabled = false
		field.gui_input.connect(_on_field_input)
	h.add_child(field)
	redeem_button = UI.button("Redeem", _on_redeem, UI.ACCENT, 26, 64)
	redeem_button.name = "PromoRedeem"
	redeem_button.custom_minimum_size.x = 160
	h.add_child(redeem_button)
	set_process(WebTextPrompt.available())


## Web build: tell the page where the field is and how many jungles you own,
## so tools/web_artifact/smoke.js can tap it on a phone and type a code.
func _process(dt: float) -> void:
	_hook_t -= dt
	if _hook_t > 0.0:
		return
	_hook_t = 0.25
	var w = JavaScriptBridge.get_interface("window")
	if w == null or w.__canopy == null:
		return
	var vp := get_viewport_rect().size
	var c := field.get_global_rect().get_center()
	w.__canopy.promo = JSON.stringify({"field": [c.x / vp.x, c.y / vp.y], "maps": Save.data.owned_maps.size(),
		"playable": Content.playable_maps().size(), "open": WebTextPrompt.is_open(), "result": _last})


## On the web a tap on the field opens the page's text box instead.
func _on_field_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		field.accept_event()
		_ask()


func _on_redeem() -> void:
	if Content.promo_key(field.text) == "":
		if WebTextPrompt.available():
			_ask()
		else:
			field.grab_focus()
		return
	submit(field.text)


func _ask() -> void:
	field.release_focus()
	WebTextPrompt.open("Enter a promo code", "Promo code", "Redeem", field.max_length, func(t: String):
		if Content.promo_key(t) != "":
			field.text = t
			submit(t))


func submit(typed: String) -> Dictionary:
	if Content.promo_key(typed) == "":
		return {}
	field.release_focus()
	var r := Store.redeem(typed)
	_last = String(r.result)
	var ok := String(r.result) in ["granted", "already"]
	if ok:
		field.text = ""
		Sfx.play("unlock" if r.result == "granted" else "tap")
	else:
		Sfx.play("bump")
	var buttons := [{"id": "world", "text": "Go to World", "color": UI.ACCENT}, {"id": "ok", "text": "OK"}] if ok else [{"id": "ok", "text": "Try again"}]
	var card := PromptCard.make(String(r.title), String(r.text), buttons, Icon.new("globe" if ok else "ticket", UI.ACCENT if ok else Color("ffd98a"), Vector2(96, 96)), UI.ACCENT if ok else Color("ffd98a"))
	card.name = "PromoResult"
	card.closed.connect(func(c: String):
		if c == "world":
			Game.goto("world")
		elif not ok and not WebTextPrompt.available():
			field.grab_focus())
	if host != null and host.is_inside_tree():
		host.add_child(card)
	else:
		card.free()
	redeemed.emit(r)
	return r

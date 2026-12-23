class_name ArcadeScreen
extends Control
## A cabinet game filling the screen. Scales the game to fit, reads keys, a
## gamepad and touch into an ArcadeInput, steps the game at a fixed 60 Hz and
## shows the how-to-play card, the game-over card and the top bar.
##
## Pause (⏸, Esc/P, Start, phone Back, or leaving the app) hands the game back
## frozen: `paused`. Quit (✕, tapped twice) or "Back to arcade" after a game
## ends it: `closed`. The host (the arcade hall, or a test) decides where
## either goes.

signal paused(game: ArcadeGame)
signal closed(final_score: int)

const TOP_BAR := 64.0
const STICK_R := 70.0
const BTN_R := 58.0
const SWIPE := 22.0
const SHAKY := ["die", "boom", "hit", "drain"]

var def: Dictionary = {}
var game: ArcadeGame
var state := "play"               # howto | play | over
var touch_mode := false           # touch controls drawn and read
var autoplay := false             # tests and screenshots: the game's own bot plays (with sound)
var _stage: Control
var _clip: Control                # holds the game when it asks for clip_view
var _overlay: Control             # touch controls are drawn here
var _bar: HBoxContainer
var _title: Label
var _quit_btn: Button
var _quit_armed := 0.0
var _card: Control = null
var _inp := ArcadeInput.new()
var _acc := 0.0
var _over_t := -1.0
var _recorded := false
var _new_best := false
var _game_rect := Rect2()
var _scale := 1.0
var _last_size := Vector2.ZERO
var _resumed := false
# Held state from keys, pad and touch (merged each frame).
var _prev := {}                   # button name -> held last frame
var _prev_pad_dir := Vector2i.ZERO
var _prev_key_dir := Vector2i.ZERO
var _touches := {}                # index -> {pos, start, role}
var _stick_id := -1
var _stick_base := Vector2.ZERO
var _stick_knob := Vector2.ZERO
var _aim_id := -1
var _aim_base := Vector2.ZERO
var _aim_knob := Vector2.ZERO
var _swipe_turn := Vector2i.ZERO
var _btn_held := {"a": false, "b": false, "left": false, "right": false}
var _ptr_id := -1
var _ptr_pos := Vector2(-1, -1)
var _ptr_just := false
var _tap := false                 # a swipe-zone touch lifted without swiping
var _ptr_up := false
var _mouse_ptr := false


## Show `g` (already set up) for catalog entry `d`. resume = coming back from
## pause (no how-to card).
func open(d: Dictionary, g: ArcadeGame, resume := false) -> void:
	def = d
	game = g
	_resumed = resume
	state = "play"
	_build()
	if not resume and not ArcadeScores.flag(String(d.id), "howto_seen"):
		show_howto()
	elif resume:
		_toast("Resumed")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiKit.theme()
	touch_mode = InputRouter.touch_seen or Game.handheld()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	add_child(_stage)
	if game.get_parent():
		game.get_parent().remove_child(game)
	_clip = null
	if game.clip_view:
		_clip = Control.new()
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip.clip_contents = true
		_stage.add_child(_clip)
		_clip.add_child(game)
	else:
		_stage.add_child(game)
	if not game.sound.is_connected(_on_sound):
		game.sound.connect(_on_sound)
	if not game.finished.is_connected(_on_finished):
		game.finished.connect(_on_finished)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_touch)
	add_child(_overlay)
	_bar = UiKit.hbox(10)
	add_child(_bar)
	_title = UiKit.label(String(def.get("name", "")), 26, UiKit.CYAN)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(_title)
	var how := UiKit.button("?", func() -> void: show_howto(), 26, 58)
	how.tooltip_text = "How to play"
	_bar.add_child(how)
	var pause := UiKit.button("⏸", func() -> void: pause_game(), 26, 58)
	pause.tooltip_text = "Pause (back to the cabinet)"
	_bar.add_child(pause)
	_quit_btn = UiKit.button("✕ Quit", func() -> void: _quit_pressed(), 22, 110)
	_bar.add_child(_quit_btn)
	_layout()


func _layout() -> void:
	var vs := size if size.x > 1.0 else Vector2(1280, 720)
	_last_size = vs
	var ins := UiKit.safe_insets(get_viewport())
	var l := float(ins.get("left", 0.0))
	var r := float(ins.get("right", 0.0))
	var tp := float(ins.get("top", 0.0))
	var bt := float(ins.get("bottom", 0.0))
	UiKit.place(_bar, Vector2.ZERO, Vector2(l + 16.0, tp + 4.0), Vector2(vs.x - l - r - 32.0, TOP_BAR - 8.0))
	var gv := game.view_size()
	var area := Rect2(l + 8.0, tp + TOP_BAR, vs.x - l - r - 16.0, vs.y - tp - bt - TOP_BAR - 8.0)
	# Room at the sides for thumbs when touch controls sit there.
	if touch_mode and _side_controls() and vs.x > vs.y:
		var side := clampf(vs.x * 0.2, 150.0, 300.0)
		area = Rect2(area.position.x + side, area.position.y, area.size.x - side * 2.0, area.size.y)
	elif touch_mode and _side_controls():
		area.size.y -= 220.0    # tall screen: controls go underneath
	_scale = minf(area.size.x / gv.x, area.size.y / gv.y)
	var used := gv * _scale
	_game_rect = Rect2(area.position + (area.size - used) * 0.5, used)
	if _clip:
		_clip.position = _game_rect.position
		_clip.size = _game_rect.size
		game.position = Vector2.ZERO
	else:
		game.position = _game_rect.position
	game.scale = Vector2.ONE * _scale
	if _overlay:
		_overlay.queue_redraw()


func _side_controls() -> bool:
	return String(def.get("layout", "dpad")) in ["dpad", "stick", "twin", "aim"] or not (def.get("buttons", []) as Array).is_empty()


# ---------------------------------------------------------------- the loop
func _process(dt: float) -> void:
	if game == null or not is_instance_valid(game):
		return
	if size != _last_size and size.x > 1.0:
		_layout()
	if (touch_mode or _side_panels()) and _overlay:
		_overlay.queue_redraw()
	if _quit_armed > 0.0:
		_quit_armed -= dt
		if _quit_armed <= 0.0 and is_instance_valid(_quit_btn):
			_quit_btn.text = "✕ Quit"
	if state == "over":
		_over_t += dt
		if _over_t >= 0.9 and _card == null:
			_show_over()
		_poll_menu_keys()
		return
	if state == "howto":
		_poll_menu_keys()
		return
	if autoplay:
		_inp.clear()
	else:
		_gather()
	_acc = minf(_acc + dt, ArcadeGame.STEP * 4.0)
	var first := true
	while _acc >= ArcadeGame.STEP and not game.over:
		_acc -= ArcadeGame.STEP
		if not first:
			_inp.turn = Vector2i.ZERO
			_inp.a_just = false
			_inp.b_just = false
			_inp.left_just = false
			_inp.right_just = false
			_inp.pointer_just = false
			_inp.pointer_up = false
			_inp.tap = false
		if autoplay:
			_inp.clear()
			game.bot(_inp)
		game.step(_inp)
		first = false
	if not first:
		_swipe_turn = Vector2i.ZERO
		_ptr_just = false
		_ptr_up = false
		_tap = false


## Keys, gamepads and touch, merged into _inp.
func _gather() -> void:
	var dir := Vector2.ZERO
	var k := func(k1: Key, k2: Key) -> bool: return Input.is_physical_key_pressed(k1) or Input.is_physical_key_pressed(k2)
	var layout := String(def.get("layout", "dpad"))
	var flip := layout == "flippers"
	if k.call(KEY_LEFT, KEY_A) and not flip:
		dir.x -= 1.0
	if k.call(KEY_RIGHT, KEY_D) and not flip:
		dir.x += 1.0
	if k.call(KEY_UP, KEY_W):
		dir.y -= 1.0
	if k.call(KEY_DOWN, KEY_S):
		dir.y += 1.0
	var key_dir := ArcadeInput.four(dir, 0.5)
	var a: bool = k.call(KEY_SPACE, KEY_ENTER) or (Input.is_physical_key_pressed(KEY_Z) and not flip) or Input.is_physical_key_pressed(KEY_KP_ENTER)
	var b: bool = k.call(KEY_X, KEY_C) or (Input.is_physical_key_pressed(KEY_SHIFT) and not flip)
	var left: bool = flip and (k.call(KEY_Z, KEY_LEFT) or k.call(KEY_A, KEY_SHIFT))
	var right: bool = flip and (k.call(KEY_SLASH, KEY_RIGHT) or k.call(KEY_L, KEY_M))
	var aim := Vector2.ZERO
	if layout == "twin":
		# Keys aim with I J K L (and fire while held).
		aim = Vector2(float(Input.is_physical_key_pressed(KEY_L)) - float(Input.is_physical_key_pressed(KEY_J)),
			float(Input.is_physical_key_pressed(KEY_K)) - float(Input.is_physical_key_pressed(KEY_I)))
	var pad_dir := Vector2i.ZERO
	var analog := false
	for dev in InputRouter.pads():
		var stick := Vector2(InputRouter.pad_axis(dev, JOY_AXIS_LEFT_X), InputRouter.pad_axis(dev, JOY_AXIS_LEFT_Y))
		if stick.length() < InputRouter.DEAD:
			stick = Vector2.ZERO
		var dp := Vector2(float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
		var v := stick + dp
		if v.length() > dir.length():
			dir = v.limit_length(1.0)
			analog = dp == Vector2.ZERO
		var pd := ArcadeInput.four(v, 0.5)
		if pd != Vector2i.ZERO:
			pad_dir = pd
		a = a or Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
		b = b or Input.is_joy_button_pressed(dev, JOY_BUTTON_B) or Input.is_joy_button_pressed(dev, JOY_BUTTON_X)
		left = left or Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.4
		right = right or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.4
		if flip:
			left = left or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT) or stick.x < -0.5
			right = right or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT) or Input.is_joy_button_pressed(dev, JOY_BUTTON_B)
		var rs := Vector2(InputRouter.pad_axis(dev, JOY_AXIS_RIGHT_X), InputRouter.pad_axis(dev, JOY_AXIS_RIGHT_Y))
		if rs.length() > 0.3:
			aim = rs
	# Touch.
	if _stick_id >= 0:
		var sv := (_stick_knob - _stick_base) / STICK_R
		if sv.length() > dir.length():
			dir = sv.limit_length(1.0)
			analog = true
	if _aim_id >= 0:
		var av := (_aim_knob - _aim_base) / STICK_R
		if av.length() > 0.25:
			aim = av.limit_length(1.0)
	a = a or bool(_btn_held.a)
	b = b or bool(_btn_held.b)
	left = left or bool(_btn_held.left)
	right = right or bool(_btn_held.right)
	# Turns: a newly pressed direction from any source, or a swipe.
	var turn := Vector2i.ZERO
	if key_dir != Vector2i.ZERO and key_dir != _prev_key_dir:
		turn = key_dir
	if pad_dir != Vector2i.ZERO and pad_dir != _prev_pad_dir:
		turn = pad_dir
	var stick4 := ArcadeInput.four(dir, 0.5)
	if _stick_id >= 0 and stick4 != Vector2i.ZERO and stick4 != ArcadeInput.four(_prev.get("stick", Vector2.ZERO), 0.5):
		turn = stick4
	if _swipe_turn != Vector2i.ZERO:
		turn = _swipe_turn
	_prev_key_dir = key_dir
	_prev_pad_dir = pad_dir
	_prev["stick"] = dir if _stick_id >= 0 else Vector2.ZERO
	_inp.dir = dir
	_inp.analog = analog
	_inp.dir4 = ArcadeInput.four(dir, 0.5)
	_inp.turn = turn
	_inp.a_just = a and not bool(_prev.get("a", false))
	_inp.b_just = b and not bool(_prev.get("b", false))
	_inp.left_just = left and not bool(_prev.get("left", false))
	_inp.right_just = right and not bool(_prev.get("right", false))
	_inp.a = a
	_inp.b = b
	_inp.left = left
	_inp.right = right
	_inp.aim = aim
	_prev["a"] = a
	_prev["b"] = b
	_prev["left"] = left
	_prev["right"] = right
	# Pointer (touch on the game, or the mouse on computers) in game units.
	if _ptr_id >= 0 or _mouse_ptr:
		_inp.pointer = to_game(_ptr_pos)
		_inp.pointer_down = true
	else:
		_inp.pointer_down = false
		if _ptr_up:
			_inp.pointer = to_game(_ptr_pos)
	_inp.pointer_just = _ptr_just
	_inp.pointer_up = _ptr_up
	_inp.tap = _tap
	if layout == "paddle" and not touch_mode:
		var mp := get_local_mouse_position()
		if _game_rect.grow(40.0).has_point(mp):
			_inp.pointer = to_game(mp)


func to_game(p: Vector2) -> Vector2:
	return (p - _game_rect.position) / maxf(_scale, 0.001)


# ---------------------------------------------------------------- touch
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		touch_mode = true
	if state != "play" or game == null:
		return
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			if st.position.y < TOP_BAR + float(UiKit.safe_insets(get_viewport()).get("top", 0.0)):
				return   # the top bar's buttons
			_touch_down(st.index, st.position)
		else:
			_touch_up(st.index)
		_overlay.queue_redraw()
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		_touch_move(sd.index, sd.position)
		_overlay.queue_redraw()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and not touch_mode and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if (String(def.get("layout", "")) in ["paddle", "aim", "twin"] or bool(def.get("click", false))) and _game_rect.has_point(mb.position):
			_mouse_ptr = mb.pressed
			_ptr_pos = mb.position
			if mb.pressed:
				_ptr_just = true
			else:
				_ptr_up = true
	elif e is InputEventMouseMotion and _mouse_ptr:
		_ptr_pos = (e as InputEventMouseMotion).position


func _touch_down(idx: int, p: Vector2) -> void:
	var layout := String(def.get("layout", "dpad"))
	var role := ""
	var btn := _button_at(p)
	if btn != "":
		role = btn
		_btn_held[btn] = true
		InputRouter.rumble(0, 0.15, 0.03)
	elif layout == "flippers":
		role = "left" if p.x < size.x * 0.5 else "right"
		_btn_held[role] = true
	elif layout == "twin" and p.x > size.x * 0.5 and _aim_id < 0:
		role = "aim"
		_aim_id = idx
		_aim_base = p
		_aim_knob = p
	elif layout in ["dpad", "stick", "twin"] and _in_stick_zone(p) and _stick_id < 0:
		role = "stick"
		_stick_id = idx
		_stick_base = p
		_stick_knob = p
	elif layout in ["paddle", "aim"] or (layout != "dpad" and _game_rect.has_point(p)):
		if _ptr_id < 0:
			role = "ptr"
			_ptr_id = idx
			_ptr_pos = p
			_ptr_just = true
	else:
		role = "swipe"
	_touches[idx] = {"pos": p, "start": p, "role": role}


func _touch_move(idx: int, p: Vector2) -> void:
	if not _touches.has(idx):
		return
	var tch: Dictionary = _touches[idx]
	tch.pos = p
	match String(tch.role):
		"stick":
			_stick_knob = _stick_base + (p - _stick_base).limit_length(STICK_R)
		"aim":
			_aim_knob = _aim_base + (p - _aim_base).limit_length(STICK_R)
		"ptr":
			_ptr_pos = p
		"swipe":
			var d: Vector2 = p - tch.start
			if d.length() >= SWIPE:
				_swipe_turn = ArcadeInput.four(d, 0.1)
				tch.start = p
				tch["swiped"] = true


func _touch_up(idx: int) -> void:
	if not _touches.has(idx):
		return
	var tch: Dictionary = _touches[idx]
	match String(tch.role):
		"stick":
			_stick_id = -1
		"aim":
			_aim_id = -1
		"ptr":
			_ptr_id = -1
			_ptr_up = true
		"swipe":
			if not tch.get("swiped", false):
				_tap = true
		"a", "b", "left", "right":
			_btn_held[String(tch.role)] = false
	_touches.erase(idx)


func _in_stick_zone(p: Vector2) -> bool:
	var sz := _sz()
	if sz.x > sz.y:
		return p.x < sz.x * 0.4
	return p.y > _game_rect.end.y and p.x < sz.x * 0.5


## The screen size (a stand-in when the window has none, as in headless tests).
func _sz() -> Vector2:
	return size if size.x > 1.0 and size.y > 1.0 else Vector2(1280, 720)


## Touch buttons: centres and labels (A at the lower right, B above-left of it;
## pinball: LAUNCH in the middle at the bottom).
func _buttons() -> Dictionary:
	var out := {}
	var labels: Array = def.get("buttons", [])
	if labels.is_empty():
		return out
	var ins := UiKit.safe_insets(get_viewport())
	var right := size.x - float(ins.get("right", 0.0)) - BTN_R - 26.0
	var bottom := size.y - float(ins.get("bottom", 0.0)) - BTN_R - 30.0
	if String(def.get("layout", "")) == "flippers":
		# Beside the plunger when there's room to the right of the table, else bottom centre.
		var room := size.x - _game_rect.end.x
		var at := Vector2(size.x * 0.5, bottom)
		if room > BTN_R * 2.6:
			at = Vector2(_game_rect.end.x + room * 0.5, bottom - 60.0)
		out["a"] = {"at": at, "text": String(labels[0])}
		return out
	out["a"] = {"at": Vector2(right, bottom), "text": String(labels[0])}
	if labels.size() > 1:
		out["b"] = {"at": Vector2(right - BTN_R * 1.9, bottom - BTN_R * 1.2), "text": String(labels[1])}
	return out


func _button_at(p: Vector2) -> String:
	var bs := _buttons()
	for k: String in bs:
		if p.distance_to(bs[k].at) <= BTN_R * 1.15:
			return k
	return ""


## Wide margins beside a tall game (and no touch controls there): show the
## game's numbers big in them.
func _side_panels() -> bool:
	return _game_rect.position.x > 230.0 and not (touch_mode and _side_controls())


func _draw_side_panels() -> void:
	var f := ArcadeGame.font()
	var lx := _game_rect.position.x * 0.5
	var rx := _game_rect.end.x + (size.x - _game_rect.end.x) * 0.5
	var y := _game_rect.position.y + 60.0
	var c: Color = def.get("color", UiKit.CYAN)
	_ctext(f, "SCORE", Vector2(lx, y), 22, UiKit.DIM)
	_ctext(f, UiKit.num(game.score), Vector2(lx, y + 44), 40, Color.WHITE)
	_ctext(f, "BEST", Vector2(lx, y + 110), 22, UiKit.DIM)
	_ctext(f, UiKit.num(maxi(game.score, ArcadeScores.best(String(def.id)))), Vector2(lx, y + 152), 34, UiKit.GOLD)
	var k := 0
	for line: String in game.hud_lines():
		_ctext(f, line, Vector2(rx, y + 30.0 + 56.0 * k), 28, c.lightened(0.2))
		k += 1


func _ctext(f: Font, s: String, at: Vector2, sz: int, c: Color) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_overlay.draw_string(f, Vector2(at.x - w * 0.5, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _draw_touch() -> void:
	if state == "play" and game and is_instance_valid(game) and _side_panels():
		_draw_side_panels()
	if not touch_mode or state != "play":
		return
	var f := ArcadeGame.font()
	var layout := String(def.get("layout", "dpad"))
	if layout in ["dpad", "stick", "twin"]:
		var base := _stick_base if _stick_id >= 0 else Vector2(size.x * 0.11, size.y * 0.72) if size.x > size.y else Vector2(size.x * 0.25, size.y - 120.0)
		var knob := _stick_knob if _stick_id >= 0 else base
		_overlay.draw_circle(base, STICK_R, Color(1, 1, 1, 0.07))
		_overlay.draw_arc(base, STICK_R, 0.0, TAU, 40, Color(UiKit.CYAN, 0.45), 2.0)
		_overlay.draw_circle(knob, 30.0, Color(UiKit.CYAN, 0.35 if _stick_id >= 0 else 0.18))
		if layout == "dpad" and _stick_id < 0:
			_overlay.draw_string(f, base + Vector2(-80, STICK_R + 30), "swipe or stick", HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(1, 1, 1, 0.35))
	if layout == "twin":
		var ab := _aim_base if _aim_id >= 0 else Vector2(size.x * 0.89, size.y * 0.72)
		var ak := _aim_knob if _aim_id >= 0 else ab
		_overlay.draw_circle(ab, STICK_R, Color(1, 1, 1, 0.07))
		_overlay.draw_arc(ab, STICK_R, 0.0, TAU, 40, Color(UiKit.PINK, 0.45), 2.0)
		_overlay.draw_circle(ak, 30.0, Color(UiKit.PINK, 0.35 if _aim_id >= 0 else 0.18))
	if layout == "flippers":
		var y := size.y - 40.0
		_overlay.draw_string(f, Vector2(20, y), "◀ LEFT FLIPPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.4 if not _btn_held.left else 0.9))
		_overlay.draw_string(f, Vector2(size.x - 220, y), "RIGHT FLIPPER ▶", HORIZONTAL_ALIGNMENT_RIGHT, 200, 18, Color(1, 1, 1, 0.4 if not _btn_held.right else 0.9))
	var bs := _buttons()
	for k: String in bs:
		var at: Vector2 = bs[k].at
		var held := bool(_btn_held.get(k, false))
		var c := UiKit.GOLD if k == "a" else UiKit.PINK
		_overlay.draw_circle(at, BTN_R, Color(c, 0.4 if held else 0.16))
		_overlay.draw_arc(at, BTN_R, 0.0, TAU, 40, Color(c, 0.8), 3.0)
		var txt := String(bs[k].text)
		var fs := 22 if txt.length() <= 5 else 16
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_overlay.draw_string(f, at + Vector2(-w * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))


# ---------------------------------------------------------------- keys in menus, pause, quit
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).physical_keycode
		if kc == KEY_ESCAPE or kc == KEY_P:
			get_viewport().set_input_as_handled()
			if state == "play":
				pause_game()
			elif state == "howto":
				_close_card()
			elif state == "over":
				close_screen()
	elif e is InputEventJoypadButton and e.pressed:
		var jb := (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_START and state == "play":
			get_viewport().set_input_as_handled()
			pause_game()
		elif jb == JOY_BUTTON_B and state == "howto":
			get_viewport().set_input_as_handled()
			_close_card()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if state == "play":
			pause_game()
		elif state == "over":
			close_screen()
		elif state == "howto":
			_close_card()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and is_inside_tree() and not Engine.is_editor_hint():
		if DisplayServer.get_name() != "headless":
			pause_game()


## Menus (how-to and game-over cards) answer to Enter/Space/A through the
## focused button; nothing else to poll.
func _poll_menu_keys() -> void:
	pass


func pause_game() -> void:
	if state != "play" or game == null or game.over:
		return
	_release_all()
	if game.get_parent() == _stage or (_clip != null and game.get_parent() == _clip):
		game.get_parent().remove_child(game)
	paused.emit(game)


func _quit_pressed() -> void:
	if state == "over":
		close_screen()
		return
	if _quit_armed > 0.0:
		quit_game()
		return
	_quit_armed = 2.5
	_quit_btn.text = "Tap again to quit"


## End the game now (the score so far still counts) and leave.
func quit_game() -> void:
	if game and not game.over:
		_record()
	close_screen()


func close_screen() -> void:
	_release_all()
	if not _recorded and game and game.over:
		_record()
	closed.emit(game.score if game else 0)


func _release_all() -> void:
	_touches.clear()
	_stick_id = -1
	_aim_id = -1
	_ptr_id = -1
	_mouse_ptr = false
	for k: String in _btn_held:
		_btn_held[k] = false
	_inp.clear()
	_prev.clear()


func _record() -> void:
	if _recorded or game == null:
		return
	_recorded = true
	_new_best = ArcadeScores.record(String(def.id), game.score) and game.score > 0


func _on_finished(_final: int) -> void:
	_record()
	state = "over"
	_over_t = 0.0
	_release_all()
	_overlay.queue_redraw()


func _on_sound(sound_name: String, pitch: float, vol_db: float) -> void:
	Audio.play("arc_" + sound_name, vol_db - 3.0, pitch)
	if sound_name in SHAKY:
		InputRouter.rumble(0, 0.5, 0.18)


# ---------------------------------------------------------------- cards
func _card_panel(w := 640.0) -> VBoxContainer:
	_close_card()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_card = dim
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var v := UiKit.vbox(12)
	var p := UiKit.panel(v)
	p.custom_minimum_size = Vector2(minf(w, size.x - 40.0), 0)
	cc.add_child(p)
	return v


func _close_card() -> void:
	if _card and is_instance_valid(_card):
		_card.queue_free()
	_card = null
	if state == "howto":
		state = "play"
		_acc = 0.0


## The how-to-play card (also between games from the ? button).
func show_howto() -> void:
	var was := state
	var v := _card_panel(700.0)
	state = "howto" if was != "over" else "over"
	v.add_child(UiKit.label(String(def.name), 40, UiKit.CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("A %s game" % String(def.style).to_lower(), 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	for line: String in def.get("how", []):
		v.add_child(_wrap("•  " + line, 20, Color.WHITE))
	var ctl := UiKit.vbox(4)
	ctl.add_child(_wrap("Touch: " + String(def.get("touch", "")), 18, UiKit.GOLD))
	ctl.add_child(_wrap("Keys: " + String(def.get("keys", "")) + "  Esc pauses.", 18, UiKit.GOLD))
	ctl.add_child(_wrap("Gamepad: " + String(def.get("pad", "")) + "  Start pauses.", 18, UiKit.GOLD))
	v.add_child(ctl)
	v.add_child(UiKit.label("Best: %s" % UiKit.num(ArcadeScores.best(String(def.id))), 20, UiKit.GREEN, HORIZONTAL_ALIGNMENT_CENTER))
	var go := UiKit.button("Play ▶" if was != "over" else "OK", func() -> void:
		ArcadeScores.set_flag(String(def.id), "howto_seen")
		if was == "over":
			_show_over()
		else:
			_close_card(), 28, 260)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(go)
	UiKit.focus_later(go)


func _show_over() -> void:
	var v := _card_panel(560.0)
	v.add_child(UiKit.label("GAME OVER", 44, UiKit.PINK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("Score  %s" % UiKit.num(game.score), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	if _new_best:
		v.add_child(UiKit.label("★ NEW BEST! ★", 30, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		v.add_child(UiKit.label("Best  %s" % UiKit.num(ArcadeScores.best(String(def.id))), 24, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var extra: String = game.call("over_line") if game.has_method("over_line") else ""
	if extra != "":
		v.add_child(_wrap(extra, 20, UiKit.CYAN))
	var again := UiKit.button("Play again", func() -> void: play_again(), 28, 300)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(again)
	var back := UiKit.button("Back to the arcade", func() -> void: close_screen(), 24, 300)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	UiKit.focus_later(again)


func play_again() -> void:
	_close_card()
	_recorded = false
	_new_best = false
	game.setup(randi(), false)
	state = "play"
	_acc = 0.0
	_release_all()


func _toast(s: String) -> void:
	var l := UiKit.label(s, 26, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(l)
	UiKit.place(l, Vector2(0.5, 0.0), Vector2(-200, TOP_BAR + 10.0), Vector2(400, 40))
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _wrap(s: String, sz: int, c: Color) -> Label:
	var l := UiKit.label(s, sz, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	return l

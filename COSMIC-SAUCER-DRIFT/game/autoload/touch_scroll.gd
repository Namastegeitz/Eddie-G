extends Node
## Two-finger scrolling for every page that scrolls (autoload "TouchScroll").
##
## - Two fingers dragged on a touch screen scroll the ScrollContainer under
##   them, with momentum after you let go and a soft bounce at the ends.
## - Laptop trackpads (two-finger swipe: InputEventPanGesture, or wheel events
##   in browsers and on Windows) and the mouse wheel scroll natively; the
##   controller's right stick scrolls the page too.
## - The moment a second finger lands, the first finger's button press is
##   cancelled, so a two-finger gesture never presses a button. One-finger
##   taps work as before.
## - Every scroll bar is thin and fades in while the page moves.
## - Off while driving (a race that isn't paused); on in the pause menu.

const FRICTION := 4.0          # momentum decay per second
const SNAP := 14.0             # how fast an overscroll springs back
const RUBBER := 0.4            # share of a drag past the end that still moves the page
const MAX_OVER := 110.0        # furthest the page can be pulled past an end (viewport units)
const STICK_SPEED := 1100.0    # right stick: units per second at full tilt
const BAR_IDLE := 0.12
const BAR_ON := 0.9
const BAR_HOLD := 0.8          # seconds the bar stays bright after the last move

var _touches := {}             # finger index -> position
var _suppress := false         # from a two-finger gesture until every finger is up
var _target: ScrollContainer = null
var _pos := Vector2.ZERO       # unclamped scroll position of _target
var _vel := Vector2.ZERO
var _dragging := false
var _moved := Vector2.ZERO      # drag distance this frame (for the flick speed)
var _injecting := false
var _bars := {}                # ScrollContainer -> seconds since it last moved
var gestures := 0              # two-finger gestures started (tests)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


## Off while a race is being driven; on in menus and in the pause menu.
func enabled() -> bool:
	if get_tree().paused:
		return true
	for r in get_tree().get_nodes_in_group("race"):
		if r.is_inside_tree() and not r.is_queued_for_deletion():
			return false
	return true


func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		_style.call_deferred(n)


## Thin bars that fade in while the page moves.
func _style(sc: ScrollContainer) -> void:
	if not is_instance_valid(sc):
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.06)
	track.set_corner_radius_all(3)
	track.content_margin_left = 0
	track.content_margin_right = 0
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.3, 0.92, 1.0, 0.95)
	grab.set_corner_radius_all(3)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(1.0, 0.84, 0.3)
	for bar: ScrollBar in [sc.get_v_scroll_bar(), sc.get_h_scroll_bar()]:
		bar.add_theme_stylebox_override("scroll", track)
		bar.add_theme_stylebox_override("scroll_focus", track)
		bar.add_theme_stylebox_override("grabber", grab)
		bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
		bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
		bar.modulate.a = BAR_IDLE
		if not bar.value_changed.is_connected(_on_bar_moved):
			bar.value_changed.connect(_on_bar_moved.bind(sc))
	sc.get_v_scroll_bar().custom_minimum_size.x = 6.0
	sc.get_h_scroll_bar().custom_minimum_size.y = 6.0
	_bars[sc] = BAR_HOLD + 1.0


func _on_bar_moved(_v: float, sc: ScrollContainer) -> void:
	_bars[sc] = 0.0


## The ScrollContainer under a point (the smallest one, for nested pages).
func container_at(p: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	var best_area := INF
	for sc: ScrollContainer in get_tree().root.find_children("*", "ScrollContainer", true, false):
		if not sc.is_visible_in_tree():
			continue
		var r := sc.get_global_rect()
		if r.has_point(p) and r.get_area() < best_area:
			best = sc
			best_area = r.get_area()
	return best


## Controls with their own two-finger gestures (the Pilots screen's 3D
## preview pinches to zoom) join the group "touch_scroll_ignore".
func ignored_at(p: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("touch_scroll_ignore"):
		if n is Control and (n as Control).is_visible_in_tree() and (n as Control).get_global_rect().has_point(p):
			return true
	return false


func _limits(sc: ScrollContainer) -> Vector2:
	var vb := sc.get_v_scroll_bar()
	var hb := sc.get_h_scroll_bar()
	return Vector2(maxf(0.0, hb.max_value - hb.page), maxf(0.0, vb.max_value - vb.page))


func _input(e: InputEvent) -> void:
	if _injecting:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
		else:
			_touches.erase(e.index)
		if e.pressed and _touches.size() == 2 and enabled() and not ignored_at(_mid()):
			_begin(_mid())
		if not e.pressed and _dragging and _touches.size() < 2:
			_dragging = false
		if _touches.is_empty():
			_suppress = false
		if _suppress:
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _dragging and _target and is_instance_valid(_target):
			# Each finger reports its own move: share the scroll between them.
			var d: Vector2 = -e.relative / float(maxi(_touches.size(), 1))
			_drag_by(d)
			_moved += d
		if _suppress:
			get_viewport().set_input_as_handled()
	elif _suppress and (e is InputEventMouseMotion or e is InputEventMouseButton):
		# The first finger's emulated mouse: keep it from dragging the page
		# a second time or pressing anything.
		get_viewport().set_input_as_handled()
	elif e is InputEventPanGesture or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]):
		# Trackpad swipes and the wheel scroll natively; just light the bar.
		if enabled():
			var sc := container_at(e.position)
			if sc:
				_bars[sc] = 0.0


func _mid() -> Vector2:
	var sum := Vector2.ZERO
	for k in _touches:
		sum += _touches[k]
	return sum / float(maxi(1, _touches.size()))


func _begin(at: Vector2) -> void:
	_suppress = true
	_cancel_press()
	var sc := container_at(at)
	if sc == null:
		return
	gestures += 1
	_target = sc
	_pos = Vector2(sc.scroll_horizontal, sc.scroll_vertical)
	_vel = Vector2.ZERO
	_moved = Vector2.ZERO
	_dragging = true


## Cancel the first finger's pending button press: move the emulated mouse
## far off every control, then let go there, so no button fires.
func _cancel_press() -> void:
	var vp := get_viewport()
	var far := Vector2(-100000, -100000)
	_injecting = true
	var mm := InputEventMouseMotion.new()
	mm.position = far
	mm.global_position = far
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(mm, true)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = false
	mb.position = far
	mb.global_position = far
	vp.push_input(mb, true)
	_injecting = false


func _drag_by(d: Vector2) -> void:
	var lim := _limits(_target)
	var clamped := Vector2(clampf(_pos.x, 0.0, lim.x), clampf(_pos.y, 0.0, lim.y))
	# Past an end only part of the move counts (rubber band).
	var k := Vector2(RUBBER if _pos.x != clamped.x else 1.0, RUBBER if _pos.y != clamped.y else 1.0)
	_pos += d * k
	_apply()


## Show _pos: the clamped part as the scroll position, the rest as a pull
## of the page past its end.
func _apply() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var lim := _limits(_target)
	_pos.x = clampf(_pos.x, -MAX_OVER, lim.x + MAX_OVER)
	_pos.y = clampf(_pos.y, -MAX_OVER, lim.y + MAX_OVER)
	var c := Vector2(clampf(_pos.x, 0.0, lim.x), clampf(_pos.y, 0.0, lim.y))
	_target.scroll_horizontal = int(round(c.x))
	_target.scroll_vertical = int(round(c.y))
	var over := _pos - c
	var content := _content(_target)
	if content:
		content.position = Vector2(-c.x, -c.y) - over
	_bars[_target] = 0.0


func _content(sc: ScrollContainer) -> Control:
	for ch in sc.get_children():
		if ch is Control:
			return ch
	return null


func overscroll() -> Vector2:
	if _target == null or not is_instance_valid(_target):
		return Vector2.ZERO
	var lim := _limits(_target)
	return _pos - Vector2(clampf(_pos.x, 0.0, lim.x), clampf(_pos.y, 0.0, lim.y))


func _process(dt: float) -> void:
	# Flick speed from how far the fingers moved each frame (the events'
	# own velocity isn't reported on every platform).
	if _dragging and dt > 0.0:
		_vel = _vel.lerp(_moved / dt, 0.5)
		_moved = Vector2.ZERO
	# Momentum and the bounce back after a two-finger flick.
	if _target and is_instance_valid(_target) and not _dragging:
		var over := overscroll()
		if over != Vector2.ZERO:
			# spring back, eating any momentum pushing further out
			_vel *= exp(-30.0 * dt)
			_pos -= over * (1.0 - exp(-SNAP * dt))
			if over.length() < 0.5:
				_pos -= overscroll()
				_vel = Vector2.ZERO
			_pos += _vel * dt
			_apply()
		elif _vel.length() > 5.0:
			_pos += _vel * dt
			_vel *= exp(-FRICTION * dt)
			_apply()
		else:
			_vel = Vector2.ZERO
			_target = null
	elif _target and not is_instance_valid(_target):
		_target = null
	# Right stick scrolls the page that has the focus (or the one in view).
	if enabled():
		var ry := 0.0
		for dev in Input.get_connected_joypads():
			var v := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
			if absf(v) > absf(ry):
				ry = v
		if absf(ry) > 0.25:
			var sc := _focused_container()
			if sc:
				sc.scroll_vertical += int(ry * STICK_SPEED * dt)
				_bars[sc] = 0.0
	# Bars: bright while moving, faint at rest.
	for sc in _bars.keys():
		if not is_instance_valid(sc):
			_bars.erase(sc)
			continue
		_bars[sc] = float(_bars[sc]) + dt
		var want := BAR_ON if float(_bars[sc]) < BAR_HOLD else BAR_IDLE
		for bar: ScrollBar in [sc.get_v_scroll_bar(), sc.get_h_scroll_bar()]:
			bar.modulate.a = move_toward(bar.modulate.a, want, dt * (6.0 if want > bar.modulate.a else 2.0))


func _focused_container() -> ScrollContainer:
	var f := get_viewport().gui_get_focus_owner()
	var n: Node = f
	while n:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	var best: ScrollContainer = null
	for sc: ScrollContainer in get_tree().root.find_children("*", "ScrollContainer", true, false):
		if sc.is_visible_in_tree() and (best == null or sc.get_global_rect().get_area() > best.get_global_rect().get_area()):
			best = sc
	return best

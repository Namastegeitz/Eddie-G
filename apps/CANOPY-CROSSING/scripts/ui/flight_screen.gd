extends Control
## Free flight: fly a hypersonic craft around the real Earth (NASA Blue
## Marble) and sightsee. Never needed to play; opened from the home screen's
## "Fly to the planet" card or the World screen's "Fly there".
##
## The throttle runs 0 to 5,000 mph (Mach 6.5; Mach = mph / 767). The MACH
## 6.6 button stays locked until full throttle, then lights up; it turns on
## only when the player presses it, and pressing it again or easing off the
## throttle turns it off. Tap a stop to fly there on autopilot (every jungle,
## plus sightseeing places from content/flight.json, each with a fact), or
## steer by hand. Over a jungle you own, Jump in starts its next level through
## the jump-in dive (Game.play_journey).

var args: Dictionary = {}
var cfg: Dictionary = {}
var places: Array = []          # {id, name, lat, lon, kind: jungle | sight, fact}
var by_id := {}
var lat := 12.0
var lon := -16.0
var mph := 1200
var boost := false
var target := ""
var heading := ""               # west | east | north | south when steering by hand
var arrived := false
var dist := 0.0
var dir := Vector2(-1, 0)       # screen direction of travel, for the star streaks

var earth: EarthView
var sky: StarSky
var over: Control
var name_lbl: Label
var status_lbl: Label
var fact_box: PanelContainer
var fact_lbl: Label
var chip_row: HBoxContainer
var speed_lbl: Label
var mach_chip: PanelContainer
var mach_lbl: Label
var slider: HSlider
var mach_btn: Button
var jump_btn: Button
var hint_lbl: Label
var _t := 0.0
var _ui_t := 0.0
var _mach_shown := ""


func setup(a: Dictionary) -> void:
	args = a


func _ready() -> void:
	Sfx.menu_music()
	cfg = Content.flight
	mph = int(cfg.get("start_mph", 1200))
	_places()
	var start := String(args.get("map", Save.data.get("selected_map", "amazon")))
	if by_id.has(start):
		target = start
		# begin a little way off, so the first thing you see is the flight in
		var p: Dictionary = by_id[start]
		lat = clampf(float(p.lat) + 14.0, -60.0, 60.0)
		lon = wrapf(float(p.lon) + 42.0, -180.0, 180.0)
	var bg := ColorRect.new()
	bg.color = Color("05080f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := UI.vbox(0)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(_top_bar())
	var view := Control.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.clip_contents = true
	root.add_child(view)
	sky = StarSky.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.add_child(sky)
	earth = EarthView.new()
	earth.set_anchors_preset(Control.PRESET_FULL_RECT)
	earth.radius_frac = 0.4
	view.add_child(earth)
	over = Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	view.add_child(over)
	fact_box = UI.panel(Color(0.02, 0.03, 0.06, 0.86), 22, 18)
	fact_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fact_box.offset_left = 20
	fact_box.offset_right = -20
	fact_box.offset_top = -120
	fact_box.offset_bottom = -16
	fact_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fact_lbl = UI.wrap_label("", 26, UI.TEXT)
	fact_box.add_child(fact_lbl)
	fact_box.visible = false
	view.add_child(fact_box)
	var credit := UI.label("Earth: NASA Blue Marble", 20, Color(1, 1, 1, 0.7))
	credit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	credit.offset_left = -300
	credit.offset_right = -84
	credit.offset_top = 10
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	view.add_child(credit)
	root.add_child(_dash())
	_refresh_chips()
	_refresh()
	Analytics.event("flight", {"action": "open", "from": String(args.get("from", ""))})


func _places() -> void:
	places.clear()
	by_id.clear()
	var sel := String(Save.data.get("selected_map", "amazon"))
	var jungles: Array = []
	for id in Content.map_order:
		var m := Content.map(id)
		if m.is_empty() or not m.has("lat"):
			continue
		var facts: Array = m.get("facts", [])
		jungles.append({"id": String(id), "name": String(m.name), "lat": float(m.lat), "lon": float(m.lon), "kind": "jungle",
			"fact": String(facts[0]) if not facts.is_empty() else String(m.get("location", ""))})
	# your jungle first, then the sightseeing stops, then the other jungles
	for j in jungles:
		if j.id == sel:
			places.append(j)
	for s in cfg.get("sights", []):
		places.append({"id": String(s.id), "name": String(s.name), "lat": float(s.lat), "lon": float(s.lon), "kind": "sight", "fact": String(s.get("fact", ""))})
	for j in jungles:
		if j.id != sel:
			places.append(j)
	for p in places:
		by_id[p.id] = p


# ------------------------------------------------------------------ layout

func _top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(Color("0d131b"), 0, 0, Color.TRANSPARENT, 0))
	var h := UI.hbox(12)
	var m := UI.margin(h, 16, int(UI.safe_top(self)) + 10, 16, 10)
	bar.add_child(m)
	var back := UI.button("‹ Back", func(): Game.back(), Color("1d2a38"), 26, 72)
	back.custom_minimum_size.x = 150
	h.add_child(back)
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl = UI.label("", 30, UI.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	name_lbl.clip_text = true
	status_lbl = UI.label("", 22, Color("9fd8ff"), false, HORIZONTAL_ALIGNMENT_CENTER)
	mid.add_child(name_lbl)
	mid.add_child(status_lbl)
	h.add_child(mid)
	var alt := UI.label("Altitude\n%s" % String(cfg.get("altitude", "62 mi")), 20, Color("9fd8ff"), false, HORIZONTAL_ALIGNMENT_RIGHT)
	alt.custom_minimum_size.x = 110
	h.add_child(alt)
	return bar


func _dash() -> Control:
	var panel := PanelContainer.new()
	var sb := UI.box(Color("111821"), 0, 0, Color.TRANSPARENT, 0)
	sb.border_width_top = 3
	sb.border_color = Color("3a8fd8")
	panel.add_theme_stylebox_override("panel", sb)
	var v := UI.vbox(14)
	panel.add_child(UI.margin(v, 24, 18, 24, 26))
	var cs := ScrollContainer.new()
	cs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cs.custom_minimum_size.y = 80
	chip_row = UI.hbox(10)
	cs.add_child(chip_row)
	v.add_child(cs)
	var sr := UI.hbox(10)
	speed_lbl = UI.label("", 72, UI.TEXT, true)
	sr.add_child(speed_lbl)
	var unit := UI.label("mph", 32, UI.MUTED)
	unit.size_flags_vertical = Control.SIZE_SHRINK_END
	unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(unit)
	mach_chip = UI.panel(Color("1d2a38"), 20, 14)
	mach_lbl = UI.label("", 34, UI.TEXT, true)
	mach_chip.add_child(mach_lbl)
	mach_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr.add_child(mach_chip)
	v.add_child(sr)
	var tl := UI.hbox(8)
	var tlab := UI.label("Throttle", 24, UI.TEXT, true)
	tlab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_child(tlab)
	tl.add_child(UI.label("0 to %s mph" % EarthView.commas(int(cfg.get("max_mph", 5000))), 22, UI.MUTED))
	v.add_child(tl)
	slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = int(cfg.get("max_mph", 5000))
	slider.step = 50
	slider.value = mph
	slider.custom_minimum_size.y = 64
	slider.value_changed.connect(_on_throttle)
	v.add_child(slider)
	mach_btn = UI.button("", _on_mach, Color("161e28"), 30, 104)
	v.add_child(mach_btn)
	var row := UI.hbox(10)
	for d in [["left", "west"], ["up", "north"], ["down", "south"], ["right", "east"]]:
		var hd: String = d[1]
		var b := Icon.button(String(d[0]), func(): _steer(hd), Color("1d2a38"), 92.0, UI.TEXT, "Steer " + hd)
		row.add_child(b)
	jump_btn = UI.button("Jump in", _on_jump, UI.ACCENT, 30, 92)
	jump_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(jump_btn)
	v.add_child(row)
	hint_lbl = UI.wrap_label("", 23, UI.MUTED)
	hint_lbl.custom_minimum_size.y = 62
	v.add_child(hint_lbl)
	return panel


func _refresh_chips() -> void:
	for c in chip_row.get_children():
		c.queue_free()
	for p in places:
		var on: bool = p.id == target
		var col := UI.ACCENT if on else Color("1d2a38")
		var pid := String(p.id)
		var b := UI.button(String(p.name), func(): pick(pid), col, 24, 72)
		var dot := Color("0c2618") if on else (UI.ACCENT if p.kind == "jungle" else Color.WHITE)
		b.icon = _dot_icon(dot)
		chip_row.add_child(b)


static var _dots := {}
static func _dot_icon(c: Color) -> Texture2D:
	var key := c.to_html()
	if not _dots.has(key):
		var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		for y in 18:
			for x in 18:
				var d := Vector2(x + 0.5 - 9, y + 0.5 - 9).length()
				img.set_pixel(x, y, Color(c, clampf(8.0 - d, 0.0, 1.0)))
		_dots[key] = ImageTexture.create_from_image(img)
	return _dots[key]


# ------------------------------------------------------------------ controls

func speed() -> int:
	return int(cfg.get("boost_mph", 5060)) if boost else mph


func mach() -> float:
	return float(speed()) / float(cfg.get("mach_mph", 767))


func full_throttle() -> bool:
	return mph >= int(cfg.get("max_mph", 5000))


## "locked" below full throttle, "ready" at full throttle, "on" once pressed.
func mach_state() -> String:
	if not full_throttle():
		return "locked"
	return "on" if boost else "ready"


func _on_throttle(v: float) -> void:
	mph = int(v)
	if not full_throttle():
		boost = false
	_refresh()


## The MACH 6.6 button: only a press turns it on (and a second press off).
func _on_mach() -> void:
	if not full_throttle():
		return
	boost = not boost
	if boost:
		Sfx.play("unlock")
		Analytics.event("flight", {"action": "mach_6_6"})
	_refresh()


func pick(id: String) -> void:
	if not by_id.has(id):
		return
	target = id
	heading = ""
	arrived = false
	if _reduce():
		var p: Dictionary = by_id[id]
		lat = float(p.lat)
		lon = float(p.lon)
	_update_dist()
	_refresh_chips()
	_refresh()


func _steer(h: String) -> void:
	target = ""
	heading = h
	arrived = false
	if _reduce():
		var m := _head(h)
		lat = clampf(lat + m.y * 20.0, -70.0, 70.0)
		lon = wrapf(lon + m.x * 20.0, -180.0, 180.0)
	_refresh_chips()
	_refresh()


func _on_jump() -> void:
	if not can_jump():
		return
	var p: Dictionary = by_id[target]
	var id := String(p.id)
	var n: int = Content.map(id).get("stages", []).size()
	var stage := mini(Progress.stages_cleared(id), maxi(0, n - 1))
	Analytics.event("flight", {"action": "jump", "map": id})
	Game.play_journey(id, stage, {"from_lat": lat, "from_lon": lon})


func can_jump() -> bool:
	if not arrived or not by_id.has(target):
		return false
	var p: Dictionary = by_id[target]
	if p.kind != "jungle":
		return false
	var m := Content.map(String(p.id))
	return m.get("status", "available") == "available" and Save.owns_map(String(p.id))


static func _head(h: String) -> Vector2:
	match h:
		"west":
			return Vector2(-1, 0)
		"east":
			return Vector2(1, 0)
		"north":
			return Vector2(0, 1)
		"south":
			return Vector2(0, -1)
	return Vector2.ZERO


func _reduce() -> bool:
	return bool(Save.setting("reduce_motion", false))


# ------------------------------------------------------------------ flying

func _process(dt: float) -> void:
	_t += dt
	step(dt)
	earth.lat = lat
	earth.lon = lon
	sky.speed = float(speed()) / float(cfg.get("max_mph", 5000)) * (1.7 if boost else 1.0)
	sky.dir = dir
	sky.boost = boost
	sky.still = _reduce()
	sky.globe_c = earth.size * earth.centre
	sky.globe_r = earth.radius()
	over.queue_redraw()
	_ui_t += dt
	if _ui_t > 0.15:
		_ui_t = 0.0
		_update_dist()
		_refresh()


## Moves the craft: towards the target on autopilot, or along the heading.
func step(dt: float) -> void:
	var move := float(speed()) / float(cfg.get("max_mph", 5000)) * float(cfg.get("deg_per_s_at_max", 12.0)) * dt
	if boost:
		move *= float(cfg.get("boost_factor", 1.35))
	if target != "" and by_id.has(target):
		var p: Dictionary = by_id[target]
		var d := EarthView.arc_deg(lat, lon, float(p.lat), float(p.lon))
		if d > 0.0005 and move > 0.0:
			var nxt := EarthView.between(lat, lon, float(p.lat), float(p.lon), minf(1.0, move / d))
			lat = nxt.x
			lon = nxt.y
		if d > 0.3 and earth != null and earth.size.x > 0:
			var q := earth.project(float(p.lat), float(p.lon))
			var v := Vector2(q.x, q.y) - earth.size * earth.centre
			if v.length() > 1.0:
				dir = v.normalized()
	elif heading != "":
		var h := _head(heading)
		lat = clampf(lat + h.y * move, -70.0, 70.0)
		lon = wrapf(lon + h.x * move / maxf(0.35, cos(deg_to_rad(lat))), -180.0, 180.0)
		dir = Vector2(h.x, -h.y)


func _update_dist() -> void:
	if target == "" or not by_id.has(target):
		arrived = false
		return
	var p: Dictionary = by_id[target]
	dist = EarthView.miles(lat, lon, float(p.lat), float(p.lon))
	arrived = dist < float(cfg.get("arrive_miles", 40))


func _refresh() -> void:
	if speed_lbl == null:
		return
	var p: Dictionary = by_id.get(target, {})
	var sp := speed()
	name_lbl.text = String(p.get("name", "Free flight"))
	if p.is_empty():
		status_lbl.text = ("Heading %s" % heading) if sp > 0 else "Stopped"
	elif arrived:
		status_lbl.text = "You are here"
	else:
		status_lbl.text = "%s mi away%s" % [EarthView.commas(int(round(dist))), "" if sp > 0 else ", throttle up"]
	speed_lbl.text = EarthView.commas(sp)
	mach_lbl.text = "Mach %.1f" % mach()
	# the MACH 6.6 button: locked, ready, or on (restyled only when that changes)
	var state := mach_state()
	if state != _mach_shown:
		_mach_shown = state
		var ring := Color("7fe0ff") if state == "on" else (UI.ACCENT if state == "ready" else Color("2f4256"))
		mach_chip.add_theme_stylebox_override("panel", UI.box(Color("1d2a38"), 20, 3, ring, 14))
		mach_lbl.add_theme_color_override("font_color", UI.TEXT if state == "locked" else ring)
		match state:
			"locked":
				mach_btn.text = "MACH 6.6  ·  locked until Mach 6.5"
				UI.paint(mach_btn, Color("161e28"))
			"on":
				mach_btn.text = "MACH 6.6 ON  ·  press to ease back"
				UI.paint(mach_btn, Color("7fe0ff"))
			_:
				mach_btn.text = "MACH 6.6  ·  ready: press to boost"
				UI.paint(mach_btn, UI.ACCENT)
		mach_btn.disabled = state == "locked"
	mach_btn.modulate = Color(1, 1, 1, 0.82 + 0.18 * sin(_t * 5.0)) if state == "ready" and not _reduce() else Color.WHITE
	var ok := can_jump()
	jump_btn.disabled = not ok
	jump_btn.text = "Jump in"
	fact_box.visible = arrived and not p.is_empty()
	fact_lbl.text = String(p.get("fact", ""))
	if ok:
		hint_lbl.text = "Over the jungle. Press Jump in to dive down to level %d." % (mini(Progress.stages_cleared(target), Content.map(target).get("stages", []).size() - 1) + 1)
	elif arrived and String(p.get("kind", "")) == "jungle":
		hint_lbl.text = "This jungle is still locked. Open it in World, then come back and jump in."
	elif arrived:
		hint_lbl.text = "Sightseeing stop. Pick a jungle to jump in, or fly on."
	elif boost:
		hint_lbl.text = "Mach 6.6 is on. It stays on until you press it again or ease off the throttle."
	elif full_throttle():
		hint_lbl.text = "Full throttle: Mach 6.5. The MACH 6.6 button is ready, and only your press turns it on."
	elif target == "":
		hint_lbl.text = "Steering by hand. Tap a stop above to fly there on autopilot."
	else:
		hint_lbl.text = "Pick a stop to fly to. Push the throttle to 5,000 mph to unlock Mach 6.6."


## Pins for every jungle and sightseeing stop on the near side, the target
## ringed and named, and the cockpit's window struts.
func _draw_over() -> void:
	if earth == null:
		return
	var font := UI.font(true)
	for p in places:
		var q := earth.project(float(p.lat), float(p.lon))
		if q.z < 0.08:
			continue
		var pos := Vector2(q.x, q.y)
		var on: bool = p.id == target
		var jungle: bool = p.kind == "jungle"
		var owned := jungle and Save.owns_map(String(p.id))
		var col := (UI.ACCENT if owned else Color(0.45, 0.9, 1.0)) if jungle else Color.WHITE
		var r := 11.0 if on else (7.0 if jungle else 6.0)
		Draw.ellipse(over, pos, r + 2.5, r + 2.5, Color("0b1a10"))
		Draw.ellipse(over, pos, r, r, col)
		if on:
			Draw.ellipse_line(over, pos, r + 12.0, r + 12.0, Color(UI.ACCENT, 0.95), 3.0)
			var text := String(p.name)
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			var tp := pos + Vector2(-tw * 0.5, -32)
			tp.x = clampf(tp.x, 8.0, over.size.x - tw - 8.0)
			over.draw_string_outline(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0.02, 0.03, 0.06, 0.9))
			over.draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	var s := over.size
	var strut := Color("0d131b")
	Draw.poly(over, PackedVector2Array([Vector2(0, 0), Vector2(90, 0), Vector2(0, 190)]), strut)
	Draw.poly(over, PackedVector2Array([Vector2(s.x, 0), Vector2(s.x - 90, 0), Vector2(s.x, 190)]), strut)
	Draw.line(over, Vector2(90, 0), Vector2(0, 190), Color(0.23, 0.56, 0.85, 0.6), 3.0)
	Draw.line(over, Vector2(s.x - 90, 0), Vector2(s.x, 190), Color(0.23, 0.56, 0.85, 0.6), 3.0)
	if boost:
		for i in 6:
			var a := 0.1 - i * 0.016
			Draw.rect(over, Rect2(Vector2(i * 6, i * 6), s - Vector2(i * 12, i * 12)), Color(0.5, 0.88, 1.0, a), false, 6.0)


## Space behind the globe: stars that streak with your speed, and the
## atmosphere's glow.
class StarSky extends Control:
	var speed := 0.0
	var dir := Vector2(-1, 0)
	var boost := false
	var still := false
	var globe_c := Vector2.ZERO
	var globe_r := 0.0
	var stars: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 120:
			stars.append(Vector3(rng.randf(), rng.randf(), 0.3 + rng.randf() * 0.7))

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		if not still and size.x > 0:
			var mv := -dir * speed * 620.0 * dt
			for i in stars.size():
				var st: Vector3 = stars[i]
				st.x = fposmod(st.x + mv.x * st.z / size.x, 1.0)
				st.y = fposmod(st.y + mv.y * st.z / size.y, 1.0)
				stars[i] = st
		queue_redraw()

	func _draw() -> void:
		Draw.rect(self, Rect2(Vector2.ZERO, size), Color("04070d"))
		var len := 2.0 + (0.0 if still else speed * 60.0)
		var col := Color(0.67, 0.88, 1.0) if boost else Color.WHITE
		for st in stars:
			var p := Vector2(st.x * size.x, st.y * size.y)
			var a: float = st.z
			Draw.line(self, p, p + dir * len * a, Color(col, a), 1.2 + a * 1.4)

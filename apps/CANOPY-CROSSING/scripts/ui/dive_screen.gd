extends Control
## The jump-in dive before a Journey level ("honey, I shrunk the kids"):
## from orbit the real Earth zooms in on the jungle (NASA's close-up fading
## in), down through the clouds, onto the river map where the jungle's ten
## levels are stepping stones, onto a leaf as big as a bed at the top of the
## tallest tree, then your animal shrinks until the grass is taller than
## trees: 3, 2, 1, HOP! and the level starts in first person.
##
## The whole story (about 12 s, with a caption per step) plays the first
## time in each jungle; after that it is a two-second dive. A tap skips it.
## With Reduce motion on, each step is shown still and the steps fade.
## Opened by Game.play_journey(); args: map, stage, full, from_lat, from_lon.

const FlightScreen := preload("res://scripts/ui/flight_screen.gd")

var args: Dictionary = {}
var map_id := "amazon"
var stage := 0
var full := true
var mp: Dictionary = {}
var t := 0.0
var total := 2.0
var done := false
var reduce := false
var from := Vector2.ZERO        # lat, lon the camera starts over
var steps := {}                 # name -> Vector2(start, end) in seconds
var captions: Array = []        # [time, text]
var count_marks: Array = []     # [time, text]

var sky: Control
var earth: EarthView
var clouds: Clouds
var river: RiverMap
var leaf: LeafScene
var caption_box: PanelContainer
var caption: Label
var big: Label
var skip_lbl: Label
var _caption_i := -1
var _count_i := -1


func setup(a: Dictionary) -> void:
	args = a
	map_id = String(a.get("map", "amazon"))
	stage = int(a.get("stage", 0))
	full = bool(a.get("full", true))


func _ready() -> void:
	mp = Content.map(map_id)
	reduce = bool(Save.setting("reduce_motion", false))
	var la := float(mp.get("lat", 0.0))
	var lo := float(mp.get("lon", 0.0))
	from = Vector2(float(args.get("from_lat", la + 18.0)), float(args.get("from_lon", lo + 50.0)))
	if full:
		Save.set_flag("dive_" + map_id)
	_plan()
	mouse_filter = Control.MOUSE_FILTER_STOP
	sky = FlightScreen.StarSky.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	(sky as FlightScreen.StarSky).still = true
	add_child(sky)
	earth = EarthView.new()
	earth.set_anchors_preset(Control.PRESET_FULL_RECT)
	earth.radius_frac = 0.42
	earth.set_detail(map_id)
	add_child(earth)
	clouds = Clouds.new()
	clouds.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(clouds)
	river = RiverMap.new()
	river.set_anchors_preset(Control.PRESET_FULL_RECT)
	river.setup(mp, stage, Progress.stages_cleared(map_id))
	add_child(river)
	leaf = LeafScene.new()
	leaf.set_anchors_preset(Control.PRESET_FULL_RECT)
	leaf.setup(Content.animal(Game.equipped_animal()))
	add_child(leaf)
	caption_box = UI.panel(Color(0.02, 0.06, 0.04, 0.82), 24, 22)
	caption_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	caption_box.offset_left = 28
	caption_box.offset_right = -28
	caption_box.offset_top = UI.safe_top(self) + 28
	caption = UI.wrap_label("", 30, UI.TEXT)
	caption_box.add_child(caption)
	caption_box.visible = false
	caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption_box)
	big = UI.label("", 150, UI.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	big.add_theme_constant_override("outline_size", 24)
	big.add_theme_color_override("font_outline_color", Color("0a2012"))
	big.set_anchors_preset(Control.PRESET_CENTER)
	big.offset_left = -360
	big.offset_right = 360
	big.offset_top = -340
	big.offset_bottom = -140
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big.pivot_offset = Vector2(360, 100)
	big.visible = false
	add_child(big)
	skip_lbl = UI.label(String(Content.flight.get("dive", {}).get("skip", "Tap to skip")), 24, Color(1, 1, 1, 0.75), false, HORIZONTAL_ALIGNMENT_CENTER)
	skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	skip_lbl.offset_top = -90
	skip_lbl.offset_bottom = -40
	add_child(skip_lbl)
	for c in [sky, earth, clouds, river, leaf, caption, big, skip_lbl]:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.play("whoosh")
	Analytics.event("dive", {"map": map_id, "stage": stage, "full": full})
	_apply()


## The timeline: the whole story or the quick dive.
func _plan() -> void:
	var d: Dictionary = Content.flight.get("dive", {})
	var fill := func(key: String) -> String:
		return String(d.get(key, "")).format({"name": String(mp.get("name", "")), "short": _short(), "location": String(mp.get("location", ""))})
	if full:
		steps = {"orbit": Vector2(0.0, 2.8), "clouds": Vector2(2.6, 4.5), "river": Vector2(4.2, 7.0),
			"leaf": Vector2(6.8, 9.2), "shrink": Vector2(9.2, 11.4)}
		captions = [[0.0, fill.call("orbit")], [2.7, fill.call("clouds")], [4.4, fill.call("river")],
			[7.0, fill.call("leaf")], [9.3, fill.call("shrink")]]
		count_marks = [[10.2, "3"], [10.6, "2"], [11.0, "1"], [11.4, "HOP!"]]
		total = 11.9
	else:
		steps = {"orbit": Vector2(0.0, 0.8), "clouds": Vector2(0.45, 0.95), "river": Vector2(0.7, 1.4),
			"leaf": Vector2(1.25, 2.1), "shrink": Vector2(1.3, 2.0)}
		captions = []
		count_marks = [[1.6, "HOP!"]]
		total = 2.05


func _short() -> String:
	return String(mp.get("name", "")).replace(" Highlands", "").replace(" Basin", " basin")


## 0 before a step, 1 after it, eased in between (still frames with Reduce motion).
func prog(step: String) -> float:
	var s: Vector2 = steps.get(step, Vector2(0, 1))
	var x := clampf((t - s.x) / maxf(0.001, s.y - s.x), 0.0, 1.0)
	if reduce:
		return 1.0 if t >= s.x else 0.0
	return x


## How much of a layer shows: fades in at its step's start, out as the next one covers it.
func _fade(start: float, fin: float, fade := 0.4) -> float:
	return clampf((t - start) / fade, 0.0, 1.0) * clampf((fin - t) / fade, 0.0, 1.0)


func _process(dt: float) -> void:
	if done:
		return
	t += dt
	_apply()
	if t >= total:
		finish(false)


func _apply() -> void:
	var la := float(mp.get("lat", 0.0))
	var lo := float(mp.get("lon", 0.0))
	# orbit: turn to the jungle while zooming in; clouds: keep zooming
	var po := prog("orbit")
	var e := po * po * (3.0 - 2.0 * po)
	var here := EarthView.between(from.x, from.y, la, lo, e) if full else Vector2(la, lo)
	earth.lat = here.x
	earth.lon = here.y
	var pc := prog("clouds")
	var z0 := 1.0 if full else 2.5
	earth.zoom = z0 * pow(7.0 / z0, po) * pow(2.4, pc)
	earth.detail_amount = clampf((earth.zoom - 2.5) / 3.0, 0.0, 1.0)
	earth.visible = t < steps.river.x + 0.6
	sky.visible = earth.visible
	clouds.amount = pc
	clouds.alpha = clampf((t - steps.clouds.x) / 0.3, 0.0, 1.0) * clampf((steps.clouds.y + 0.1 - t) / 0.4, 0.0, 1.0)
	clouds.visible = clouds.alpha > 0.0
	# the river map, the leaf, the shrink
	river.modulate.a = _fade(steps.river.x, steps.leaf.x + 0.4)
	river.visible = river.modulate.a > 0.0
	river.zoom = 1.0 + 0.5 * prog("river")
	leaf.modulate.a = clampf((t - steps.leaf.x) / 0.4, 0.0, 1.0)
	leaf.visible = leaf.modulate.a > 0.0
	leaf.drop = prog("leaf") if full else 1.0
	leaf.shrink = prog("shrink")
	leaf.reduce = reduce
	# captions and the countdown
	var ci := -1
	for i in captions.size():
		if t >= float(captions[i][0]):
			ci = i
	if ci != _caption_i:
		_caption_i = ci
		caption_box.visible = ci >= 0 and String(captions[ci][1]) != ""
		if caption_box.visible:
			caption.text = String(captions[ci][1])
			if ci > 0:
				Sfx.play("whoosh" if ci < 3 else "wind", 1.0, -6.0)
	var ki := -1
	for i in count_marks.size():
		if t >= float(count_marks[i][0]):
			ki = i
	if ki != _count_i:
		_count_i = ki
		big.visible = ki >= 0
		if ki >= 0:
			big.text = String(count_marks[ki][1])
			Sfx.play("hop" if big.text == "HOP!" else "tap", 1.0 + 0.1 * ki)
	if big.visible and not reduce:
		var since := t - float(count_marks[ki][0])
		var k := 1.0 + 0.35 * exp(-since * 9.0)
		big.scale = Vector2(k, k)
	if ki >= 0 and ki == count_marks.size() - 1:
		caption_box.visible = false


func _gui_input(event: InputEvent) -> void:
	if t < 0.25:
		return      # the tap that opened the dive
	if Widgets.tap(self, event):
		accept_event()
		finish(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		finish(true)


## Into the level (first person when it is on).
func finish(skipped: bool) -> void:
	if done:
		return
	done = true
	if skipped:
		Analytics.event("dive_skip", {"map": map_id, "at": snappedf(t, 0.1), "full": full})
	var extra := {}
	var v := Game.dive_view()
	if v != "":
		extra["view"] = v
	if full:
		extra["dived"] = true      # the jungle's story just played (GameScreen skips its intro card)
	Game.start_journey(map_id, stage, extra)


# ====================================================================== layers

## Puffs of cloud that grow and part as you drop through them.
class Clouds extends Control:
	var amount := 0.0
	var alpha := 0.0
	var puffs: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 22:
			var a := rng.randf() * TAU
			puffs.append({"dir": Vector2(cos(a), sin(a)), "d": 0.05 + rng.randf() * 0.35, "r": 0.18 + rng.randf() * 0.2, "k": rng.randf()})

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s := maxf(size.x, size.y)
		Draw.begin_batch(self)
		# each cloud is a cluster of three round puffs (a cumulus), each puff
		# a soft edge, a body and a bright core, with a blue-grey belly
		for p in puffs:
			var dist: float = (float(p.d) + amount * 0.9) * s
			var pos: Vector2 = c + p.dir * dist
			var r: float = float(p.r) * s * (1.0 + amount * 1.6)
			var a := alpha * (0.5 + 0.35 * float(p.k)) * (1.0 - amount * 0.6)
			var across: Vector2 = Vector2(1, 0).rotated(float(p.k) * 0.6 - 0.3)
			for j in 3:
				var sub := pos + across * (j - 1) * r * 0.62 + Vector2(0, -r * 0.2 if j == 1 else 0.0)
				var sr := r * (0.74 if j == 1 else 0.56)
				Draw.ellipse(self, sub + Vector2(0, sr * 0.16), sr * 1.02, sr * 0.8, Color(0.72, 0.8, 0.88, a * 0.55), 0.0, 40)
				Draw.ellipse(self, sub, sr * 1.06, sr * 0.86, Color(1, 1, 1, a * 0.35), 0.0, 40)
				Draw.ellipse(self, sub, sr * 0.9, sr * 0.72, Color(1, 1, 1, a * 0.6), 0.0, 40)
				Draw.ellipse(self, sub - Vector2(sr * 0.12, sr * 0.14), sr * 0.62, sr * 0.48, Color(1, 1, 1, a * 0.45), 0.0, 32)
		Draw.end_batch(self)


## The jungle from treetop height: a sea of crowns, the river, and the ten
## levels as stepping stones (cleared ones gold, the one you are about to
## play ringed and named, the rest dark).
class RiverMap extends Control:
	var zoom := 1.0
	var names: Array = []
	var cur := 0
	var cleared := 0
	var crowns: Array = []
	var stones: Array = []
	var path: PackedVector2Array
	var _built_for := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(mp: Dictionary, stage: int, cleared_n: int) -> void:
		names.clear()
		for s in mp.get("stages", []):
			names.append(String(s.get("name", "")))
		cur = stage
		cleared = cleared_n

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _build() -> void:
		_built_for = size
		var w := size.x
		var h := size.y
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		crowns.clear()
		var greens := [Color("2e7d3c"), Color("246b33"), Color("348a42"), Color("1f5e2d"), Color("3c9a4a"), Color("2a7436")]
		for i in int(w * h / 2600.0):
			crowns.append([Vector2(rng.randf() * w, rng.randf() * h), 22.0 + rng.randf() * 26.0, greens[rng.randi() % greens.size()]])
		# the river zig-zags from the bottom of the screen to the top
		var pts := [Vector2(w * 0.5, h + 40), Vector2(w * 0.25, h * 0.85), Vector2(w * 0.72, h * 0.68), Vector2(w * 0.28, h * 0.5),
			Vector2(w * 0.72, h * 0.32), Vector2(w * 0.32, h * 0.15), Vector2(w * 0.55, -40)]
		var curve := Curve2D.new()
		for i in pts.size():
			var tin := Vector2.ZERO
			var tout := Vector2.ZERO
			if i > 0 and i < pts.size() - 1:
				var tang: Vector2 = (pts[i + 1] - pts[i - 1]) * 0.25
				tin = -tang
				tout = tang
			curve.add_point(pts[i], tin, tout)
		path = curve.tessellate(5, 3.0)
		stones.clear()
		var n := maxi(1, names.size())
		var length := curve.get_baked_length()
		for i in n:
			var f := 0.13 + 0.8 * float(i) / maxf(1.0, n - 1.0)
			var p := curve.sample_baked(f * length)
			var ahead := curve.sample_baked(minf(length, f * length + 4.0))
			var side := (ahead - p).normalized().orthogonal() * (42.0 if i % 2 == 0 else -42.0)
			stones.append(p + side)

	func _draw() -> void:
		if size != _built_for:
			_build()
		var focus: Vector2 = stones[clampi(cur, 0, stones.size() - 1)] if not stones.is_empty() else size * 0.5
		var k := zoom
		var origin := focus * (1.0 - k)      # zoom in about the stone you are about to play
		Draw.rect(self, Rect2(Vector2.ZERO, size), Color("1f5e2d"))
		Draw.set_transform(self, origin, 0.0, Vector2(k, k))
		Draw.begin_batch(self)
		for c in crowns:
			var p: Vector2 = c[0]
			var r: float = c[1]
			Draw.ellipse(self, p, r, r, c[2], 0.0, 12)
			Draw.ellipse(self, p - Vector2(r, r) * 0.3, r * 0.45, r * 0.45, Color(0.37, 0.68, 0.35, 0.45), 0.0, 10)
		Draw.end_batch(self)
		Draw.polyline(self, path, Color(0.85, 0.78, 0.6, 0.55), size.x * 0.16)
		Draw.polyline(self, path, Color("4a8a80"), size.x * 0.12)
		Draw.polyline(self, path, Color(0.5, 0.74, 0.71, 0.7), size.x * 0.03)
		var font := UI.font(true)
		for i in stones.size():
			var p: Vector2 = stones[i]
			var fill := UI.ACCENT if i < cleared else (Color.WHITE if i == cur else Color("1f4a2c"))
			Draw.ellipse(self, p + Vector2(0, 5), 30, 30, Color(0, 0, 0, 0.35))
			Draw.ellipse(self, p, 30, 30, fill)
			if i == cur:
				Draw.ellipse_line(self, p, 40, 40, UI.ACCENT, 5.0)
			var num := str(i + 1)
			var col := Color("0c2618") if i <= cur or i < cleared else Color("e8efe4")
			var tw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			draw_string(font, p + Vector2(-tw * 0.5, 11), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, col)
		Draw.set_transform(self, Vector2.ZERO)
		# the level you are about to play, named in screen space
		if cur < stones.size() and cur < names.size():
			var sp: Vector2 = origin + stones[cur] * k
			var text := "Level %d: %s" % [cur + 1, String(names[cur])]
			var tw2 := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			# beside the stone, on the side with more room, so it never
			# covers the next stone up the river
			var bw := tw2 + 40.0
			var right := sp.x < size.x * 0.5
			var bx := sp.x + 52.0 * k if right else sp.x - 52.0 * k - bw
			var box := Rect2(Vector2(bx, sp.y - 29.0), Vector2(bw, 58))
			box.position.x = clampf(box.position.x, 12.0, size.x - box.size.x - 12.0)
			box.position.y = clampf(box.position.y, 200.0, size.y - 170.0)
			Draw.rrect(self, box, 16, UI.TEXT)
			draw_string(font, box.position + Vector2(20, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("0c2618"))


## A leaf as big as a bed at the top of the tallest tree, your animal on it.
## drop: the animal lands (0..1). shrink: it shrinks to a few centimetres,
## then the camera follows it down until a raindrop is the size of a house
## and grass blades stand taller than trees.
class LeafScene extends Control:
	var drop := 0.0
	var shrink := 0.0
	var reduce := false
	var portrait: Widgets.Portrait
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(animal: Dictionary) -> void:
		portrait = Widgets.Portrait.new(animal, Vector2(300, 300))
		portrait.size = Vector2(300, 300)
		portrait.pivot_offset = Vector2(150, 262)
		add_child(portrait)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		t += dt
		if portrait:
			# drops onto the leaf, then shrinks while the camera follows it down
			var land := 1.0 - pow(1.0 - clampf(drop, 0.0, 1.0), 3.0)
			var k := _small() * _cam()
			portrait.scale = Vector2(k, k)
			portrait.position = _feet() - portrait.pivot_offset + Vector2(0, lerpf(-size.y * 0.7, 0.0, land))
		queue_redraw()

	## The world zooms in on the animal's feet in the second half of the shrink.
	func _cam() -> float:
		var b := clampf((shrink - 0.35) / 0.65, 0.0, 1.0)
		b = b * b * (3.0 - 2.0 * b)
		return lerpf(1.0, 4.2, b)

	func _small() -> float:
		var a := clampf(shrink / 0.4, 0.0, 1.0)
		return lerpf(1.0, 0.22, a * a * (3.0 - 2.0 * a))

	func _feet() -> Vector2:
		return Vector2(size.x * 0.5, size.y * 0.58)

	func _draw() -> void:
		var z := _cam()
		var c := _feet()
		# sky and the canopy far below
		Draw.rect(self, Rect2(Vector2.ZERO, size), Color("8fd0f0"))
		Draw.rect(self, Rect2(Vector2(0, size.y * 0.42), Vector2(size.x, size.y * 0.58)), Color("2a7a3a"))
		Draw.set_transform(self, c - c * z, 0.0, Vector2(z, z))
		Draw.begin_batch(self)
		for i in 9:
			var x := size.x * (i / 8.0)
			Draw.ellipse(self, Vector2(x, size.y * 0.44), size.x * 0.12, size.y * 0.05, Color("3c9a4a"), 0.0, 16)
		# the leaf: two curved halves, a midrib and veins
		var tip := c + Vector2(size.x * 0.42, -size.y * 0.05)
		var stem := c + Vector2(-size.x * 0.46, size.y * 0.06)
		var pts := PackedVector2Array()
		for i in 25:
			var f := float(i) / 24.0
			var p := stem.lerp(tip, f)
			var wv := sin(f * PI) * size.y * 0.16 * (1.0 - 0.25 * f)
			pts.append(p + Vector2(0, -wv))
		for i in range(24, -1, -1):
			var f := float(i) / 24.0
			var p := stem.lerp(tip, f)
			var wv := sin(f * PI) * size.y * 0.15 * (1.0 - 0.25 * f)
			pts.append(p + Vector2(0, wv))
		Draw.poly(self, pts, Color("3f9a4f"))
		Draw.end_batch(self)
		Draw.line(self, stem, tip, Color("2c7a3c"), 6.0)
		for i in range(1, 8):
			var f := float(i) / 8.0
			var p := stem.lerp(tip, f)
			var wv := sin(f * PI) * size.y * 0.13
			Draw.line(self, p, p + Vector2(size.x * 0.06, -wv), Color("2c7a3c"), 3.0)
			Draw.line(self, p, p + Vector2(size.x * 0.06, wv), Color("2c7a3c"), 3.0)
		# a raindrop the size of a house, once you are small
		if shrink > 0.45:
			var fall := clampf((shrink - 0.45) / 0.4, 0.0, 1.0)
			var dp := c + Vector2(-46, lerpf(-size.y * 0.5, -22, fall))
			Draw.ellipse(self, dp, 20, 22, Color(0.75, 0.9, 1.0, 0.6))
			Draw.poly(self, PackedVector2Array([dp + Vector2(-17, -8), dp + Vector2(0, -44), dp + Vector2(17, -8)]), Color(0.75, 0.9, 1.0, 0.6))
			Draw.ellipse(self, dp + Vector2(-6, -6), 5, 7, Color(1, 1, 1, 0.8))
		Draw.set_transform(self, Vector2.ZERO)
		# grass taller than trees rising at the very end
		if shrink > 0.7:
			var g := clampf((shrink - 0.7) / 0.3, 0.0, 1.0)
			Draw.begin_batch(self)
			for i in 14:
				var x := size.x * (i + 0.5) / 14.0
				var hgt := size.y * (0.35 + 0.25 * fposmod(i * 0.37, 1.0)) * g
				var sway := sin(t * 2.0 + i) * 18.0 * (0.0 if reduce else 1.0)
				Draw.poly(self, PackedVector2Array([Vector2(x - 26, size.y), Vector2(x + sway, size.y - hgt), Vector2(x + 26, size.y)]), Color("2f8a3c").lerp(Color("4caf50"), fposmod(i * 0.53, 1.0)))
			Draw.end_batch(self)

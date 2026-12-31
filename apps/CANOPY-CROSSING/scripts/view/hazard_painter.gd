class_name HazardPainter
extends RefCounted
## Draws every hazard, tile, lane effect and collectible from its content
## file's "art" block: {"painter": id, "colors": {...}}. Painters are shared,
## so a new hazard file can reuse one with new colours, or name a "sprite".
##
## Entities: origin at the entity's left edge, lane centre at y = 0.

const ANIMATED := ["roll_log", "boulder", "ants", "soldier_ant", "herd", "runner", "vine", "caiman_back", "lilypad", "boat", "bridge", "lizard", "crab", "kangaroo", "giraffe", "cart"]

static var _sprites := {}
# real steps (content/walk.json, switch animal_steps) for the animal being
# painted: whole step cycles walked (-1 = the older clock-driven legs), its
# gait and stride (body lengths a cycle)
static var _cyc := -1.0
static var _gait := {}
static var _stride := 0.6


static func c(colors: Dictionary, key: String, fallback := "#888888") -> Color:
	return Color(String(colors.get(key, fallback)))


static func animated(painter: String) -> bool:
	return painter in ANIMATED


## Picks up the step cycle for this animal: the one the view worked out from
## the distance walked ("walk"), or, for previews, from the clock and speed.
static func _steps_for(hz: Dictionary, len_tiles: float, t: float, o: Dictionary) -> void:
	_cyc = -1.0
	if not Walk3D.on():
		return
	var g := Walk3D.gait_for(String(hz.get("id", "")), String(hz.get("art", {}).get("painter", "")))
	if g.is_empty():
		return
	_gait = g.gait
	_stride = float(g.stride)
	if o.has("walk"):
		_cyc = float(o.walk)
	else:
		var sp := absf(float(o.get("speed", 1.0)))
		_cyc = Walk3D.cycles(String(hz.get("id", "")), String(hz.get("art", {}).get("painter", "")), t * sp, sp, len_tiles)


## A foot's step: x from +1 (reaching forward) to -1 (pushed back) while it
## is down, then swinging forward again; y how high it is lifted (0..1).
static func _step(leg: String) -> Vector2:
	return Walk3D.step_of(fposmod(_cyc + float(_gait.get("order", {}).get(leg, 0.0)), 1.0), float(_gait.get("duty", 0.5)), 1.0)


## How far a foot sweeps each side of its middle (pixels): half the ground
## the body covers while the foot is down, so it stays planted.
static func _sweep(L: float) -> float:
	return float(_gait.get("duty", 0.5)) * _stride * L * 0.5


## Which leg: front or hind, and the animal's left or right (seen from
## above, an animal heading right has its left side up the screen).
static func _leg(front: bool, ly: float, dir: int) -> String:
	return ("L" if (ly < 0.0) == (dir > 0) else "R") + ("F" if front else "H")


static func draw_entity(ci: CanvasItem, hz: Dictionary, len_px: float, T: float, o: Dictionary) -> void:
	var art: Dictionary = hz.get("art", {})
	var cl: Dictionary = art.get("colors", {})
	var dir := int(o.get("dir", 1))
	var t := float(o.get("t", 0.0))
	var sprite := String(hz.get("sprite", ""))
	if sprite != "" and ResourceLoader.exists(sprite):
		if not _sprites.has(sprite):
			_sprites[sprite] = load(sprite)
		var tex: Texture2D = _sprites[sprite]
		Draw.texture_rect(ci, tex, Rect2(0, -T * 0.45, len_px, T * 0.9), false)
		return
	if Draw.detail > 0 and Draw.outline == 0.0:
		Draw.begin_outline(maxf(1.2, T * 0.028))
		draw_entity(ci, hz, len_px, T, o)
		Draw.end_outline()
	var L := len_px
	_steps_for(hz, len_px / T, t, o)
	if String(hz.get("kind", "")) == "platform" and Draw.outline == 0.0:
		_ripple(ci, L, T, t)
	match String(art.get("painter", "")):
		"truck":
			_truck(ci, cl, L, T, dir)
		"jeep":
			_jeep(ci, cl, L, T, dir)
		"tractor":
			_tractor(ci, cl, L, T, dir)
		"cart":
			_cart(ci, cl, L, T, dir)
		"scooter":
			_scooter(ci, cl, L, T, dir)
		"herd":
			_beast(ci, cl, L, T, dir, t)
		"ants":
			_ant(ci, cl, L, T, dir, t)
		"crab":
			_crab(ci, cl, L, T, dir, t)
		"soldier_ant":
			_soldier_ant(ci, cl, L, T, dir, t)
		"roll_log":
			_roll_log(ci, cl, L, T, t * float(o.get("speed", 1.0)))
		"elephant":
			_elephant(ci, cl, L, T, dir, t)
		"runner":
			_runner(ci, cl, L, T, dir, t)
		"kangaroo":
			_kangaroo(ci, cl, L, T, dir, t)
		"giraffe":
			_giraffe(ci, cl, L, T, dir, t)
		"vine":
			_vine(ci, cl, L, T, t)
		"boulder":
			_boulder(ci, cl, L, T, t * float(o.get("speed", 1.0)))
		"lizard":
			_lizard(ci, cl, L, T, dir, t)
		"log":
			_log(ci, cl, L, T)
		"lilypad":
			_lilypad(ci, cl, L, T, t)
		"caiman_back":
			_caiman_back(ci, cl, L, T, dir, t, o)
		"branch":
			_branch(ci, cl, L, T)
		"boat":
			_boat(ci, cl, L, T, dir, t)
		"bridge":
			_bridge(ci, cl, L, T, t)
		"stones":
			_stone(ci, cl, L, T)
		_:
			Draw.slab(ci, Rect2(0, -T * 0.3, L, T * 0.6), T * 0.15, c(cl, "body"))
	if o.get("colorblind", false) and Draw.outline == 0.0:
		if hz.get("kind", "") == "platform":
			var pts := Draw.rrect_points(Rect2(2, -T * 0.36, L - 4, T * 0.72), T * 0.2)
			pts.append(pts[0])
			Draw.polyline(ci, pts, Color.WHITE, 3.0, true)
		else:
			_hazard_marker(ci, Vector2(L * 0.5, -T * 0.05), T * 0.16)


## Soft rings in the water around anything floating.
static func _ripple(ci: CanvasItem, L: float, T: float, t: float) -> void:
	if Draw.detail < 1:
		return
	var k := fposmod(t * 0.6 + L * 0.01, 1.0)
	Draw.ellipse_line(ci, Vector2(L * 0.5, T * 0.04), L * 0.5 + T * (0.06 + k * 0.14), T * (0.36 + k * 0.1), Color(1, 1, 1, 0.22 * (1.0 - k)), 2.0)
	Draw.ellipse_line(ci, Vector2(L * 0.5, T * 0.06), L * 0.5 + T * 0.04, T * 0.36, Color(1, 1, 1, 0.16), 3.0)


static func _headlights(ci: CanvasItem, L: float, T: float, dir: int, spread := 0.2) -> void:
	var fx := L - T * 0.05 if dir > 0 else T * 0.05
	for sy in [-1.0, 1.0]:
		Draw.ellipse(ci, Vector2(fx, sy * T * spread), T * 0.05, T * 0.07, Color("fff3b0"))
		if Draw.outline == 0.0 and Draw.detail > 1:
			Draw.ellipse(ci, Vector2(fx + dir * T * 0.12, sy * T * spread), T * 0.14, T * 0.09, Color(1, 0.95, 0.6, 0.12))


static func _glare(ci: CanvasItem, r: Rect2) -> void:
	if Draw.outline > 0.0 or Draw.detail < 2:
		return
	Draw.line(ci, r.position + Vector2(r.size.x * 0.25, r.size.y * 0.8), r.position + Vector2(r.size.x * 0.7, r.size.y * 0.15), Color(1, 1, 1, 0.45), maxf(2.0, r.size.x * 0.12), true)


static func _dot_eye(ci: CanvasItem, p: Vector2, r: float) -> void:
	Draw.ellipse(ci, p, r, r, Color("140d08"))
	if Draw.outline == 0.0:
		Draw.ellipse(ci, p + Vector2(-r * 0.3, -r * 0.35), r * 0.38, r * 0.38, Color(1, 1, 1, 0.9))


static func _hazard_marker(ci: CanvasItem, p: Vector2, r: float) -> void:
	var tri := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.95, r * 0.7), p + Vector2(-r * 0.95, r * 0.7)])
	Draw.poly(ci, tri, Color.BLACK)
	var inner := PackedVector2Array([p + Vector2(0, -r * 0.62), p + Vector2(r * 0.6, r * 0.48), p + Vector2(-r * 0.6, r * 0.48)])
	Draw.poly(ci, inner, Color("ffd400"))
	Draw.line(ci, p + Vector2(0, -r * 0.3), p + Vector2(0, r * 0.1), Color.BLACK, r * 0.18)
	Draw.ellipse(ci, p + Vector2(0, r * 0.3), r * 0.1, r * 0.1, Color.BLACK)


# ------------------------------------------------------------------ movers

static func _front(L: float, dir: int, w: float) -> Rect2:
	return Rect2(L - w if dir > 0 else 0.0, 0, w, 0)


static func _truck(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int) -> void:
	var cab_w := minf(T * 0.7, L * 0.28)
	var bed := Rect2(0 if dir > 0 else cab_w + 4, -T * 0.34, L - cab_w - 4, T * 0.62)
	var cab := Rect2(L - cab_w if dir > 0 else 0, -T * 0.3, cab_w, T * 0.56)
	Draw.slab(ci, bed, 8, c(cl, "body"), 9)
	var cargo := c(cl, "cargo")
	var n := maxi(2, int(bed.size.x / (T * 0.3)))
	for i in 3:
		var y := bed.position.y + T * 0.1 + i * T * 0.15
		Draw.rrect(ci, Rect2(bed.position.x + 6, y - 2, bed.size.x - 12, T * 0.15), 6, cargo.darkened(0.05 * i))
		Draw.ellipse(ci, Vector2(bed.position.x + (bed.size.x - 8 if dir > 0 else 8), y + T * 0.06), T * 0.06, T * 0.06, cargo.lightened(0.35))
	Draw.slab(ci, cab, 10, c(cl, "cab"), 11)
	var ws := Rect2(cab.position.x + (cab.size.x * 0.55 if dir > 0 else cab.size.x * 0.1), cab.position.y + 6, cab.size.x * 0.32, cab.size.y - 12)
	Draw.rrect(ci, ws, 5, Color("9fd0e8"))
	_glare(ci, ws)
	_headlights(ci, L, T, dir)
	for wx in [bed.position.x + T * 0.3, bed.position.x + bed.size.x - T * 0.3]:
		for wy in [-T * 0.38, T * 0.3]:
			Draw.rrect(ci, Rect2(wx - T * 0.12, wy, T * 0.24, T * 0.1), 4, Color("1e1e1e"))
	var _n := n


static func _jeep(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int) -> void:
	Draw.slab(ci, Rect2(0, -T * 0.32, L, T * 0.6), 14, c(cl, "body"), 9)
	Draw.rrect(ci, Rect2(L * 0.22, -T * 0.26, L * 0.5, T * 0.48), 10, c(cl, "roof"))
	var wx := L * 0.74 if dir > 0 else L * 0.08
	Draw.rrect(ci, Rect2(wx, -T * 0.24, L * 0.16, T * 0.44), 6, Color("9fd0e8"))
	_glare(ci, Rect2(wx, -T * 0.24, L * 0.16, T * 0.44))
	for k in 3:
		var rx := L * (0.3 + k * 0.14)
		Draw.line(ci, Vector2(rx, -T * 0.22), Vector2(rx, T * 0.18), c(cl, "roof").darkened(0.2), 2.0)
	_headlights(ci, L, T, dir, 0.24)
	var sp := L * 0.04 if dir > 0 else L * 0.86
	Draw.ellipse(ci, Vector2(sp + L * 0.05, 0), T * 0.12, T * 0.16, Color("222222"))
	for x in [L * 0.2, L * 0.8]:
		for y in [-T * 0.38, T * 0.28]:
			Draw.rrect(ci, Rect2(x - T * 0.11, y, T * 0.22, T * 0.1), 4, Color("1e1e1e"))


static func _tractor(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int) -> void:
	var cab_w := L * 0.38
	var trailer := Rect2(0 if dir > 0 else cab_w + 6, -T * 0.32, L - cab_w - 6, T * 0.6)
	Draw.slab(ci, trailer, 8, c(cl, "cargo").darkened(0.35), 8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 18:
		Draw.ellipse(ci, trailer.position + Vector2(rng.randf_range(8, trailer.size.x - 8), rng.randf_range(8, trailer.size.y - 10)), T * 0.07, T * 0.07, c(cl, "cargo").lerp(Color("c83a1a"), rng.randf() * 0.5))
	var cx := L - cab_w if dir > 0 else 0.0
	for wy in [-T * 0.42, T * 0.26]:
		Draw.rrect(ci, Rect2(cx + cab_w * 0.1, wy, cab_w * 0.45, T * 0.18), 6, Color("1a1a1a"))
	Draw.slab(ci, Rect2(cx, -T * 0.26, cab_w, T * 0.5), 10, c(cl, "body"), 9)
	Draw.rrect(ci, Rect2(cx + cab_w * 0.15, -T * 0.18, cab_w * 0.4, T * 0.34), 6, c(cl, "cab"))
	_glare(ci, Rect2(cx + cab_w * 0.15, -T * 0.18, cab_w * 0.4, T * 0.34))
	Draw.ellipse(ci, Vector2(cx + cab_w * (0.75 if dir > 0 else 0.25), -T * 0.12), T * 0.05, T * 0.05, Color("2a2a2a"))


static func _cart(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int) -> void:
	var cart := Rect2(0 if dir > 0 else L * 0.45, -T * 0.3, L * 0.55, T * 0.56)
	Draw.slab(ci, cart, 6, c(cl, "body"), 7)
	for i in 4:
		Draw.line(ci, cart.position + Vector2(0, 6 + i * cart.size.y / 4.0), cart.position + Vector2(cart.size.x, 6 + i * cart.size.y / 4.0), c(cl, "body").darkened(0.25), 2)
	for wy in [-T * 0.4, T * 0.28]:
		Draw.ellipse(ci, Vector2(cart.get_center().x, wy + T * 0.05), T * 0.16, T * 0.05, Color("3a2a1a"))
	var bx := L * 0.78 if dir > 0 else L * 0.22
	var a := c(cl, "animal")
	Draw.shadow(ci, Vector2(bx + 4, 6), T * 0.36, T * 0.24, 0.2)
	if _cyc >= 0.0 and Walk3D.legs_on():
		# the zebu's hooves: each put down and left while it pulls, then swung ahead
		for lx in [-0.22, 0.22]:
			for ly in [-1.0, 1.0]:
				var st := _step(_leg(lx > 0.0, ly, dir))
				Draw.ellipse(ci, Vector2(bx + dir * (lx * T + T * 0.12 * st.x), ly * T * (0.17 + 0.03 * st.y)), T * 0.05 * (1.0 + 0.3 * st.y), T * 0.04 * (1.0 + 0.3 * st.y), a.darkened(0.35 - 0.12 * st.y))
	Draw.ellipse(ci, Vector2(bx, 0), T * 0.34, T * 0.22, a)
	Draw.ellipse(ci, Vector2(bx - dir * T * 0.05, -T * 0.02), T * 0.12, T * 0.1, a.darkened(0.08))
	Draw.ellipse(ci, Vector2(bx + dir * T * 0.36, 0), T * 0.13, T * 0.11, a.darkened(0.05))
	for sy in [-1.0, 1.0]:
		Draw.line(ci, Vector2(bx + dir * T * 0.38, sy * T * 0.08), Vector2(bx + dir * T * 0.44, sy * T * 0.18), Color("e8e0c0"), 4, true)
	Draw.line(ci, Vector2(cart.get_center().x + dir * cart.size.x * 0.5, 0), Vector2(bx - dir * T * 0.3, 0), Color("5a3a1a"), 4)


static func _scooter(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int) -> void:
	Draw.slab(ci, Rect2(L * 0.05, -T * 0.13, L * 0.9, T * 0.26), 10, c(cl, "body"), 6)
	var hx := L * 0.82 if dir > 0 else L * 0.18
	Draw.line(ci, Vector2(hx, -T * 0.22), Vector2(hx, T * 0.22), Color("333333"), 5, true)
	Draw.ellipse(ci, Vector2(L * 0.45, 0), T * 0.17, T * 0.17, c(cl, "rider"))
	Draw.ellipse(ci, Vector2(L * 0.45 + dir * T * 0.03, 0), T * 0.1, T * 0.1, c(cl, "rider").darkened(0.25))
	Draw.ellipse(ci, Vector2(L * 0.45 + dir * T * 0.1, 0), T * 0.04, T * 0.08, Color("1c2a36"))
	_headlights(ci, L, T, dir, 0.0)


static func _beast(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var a := c(cl, "accent")
	var cx := L * 0.5
	var step := sin(t * 14.0) * T * 0.04
	Draw.shadow(ci, Vector2(cx + 4, 8), L * 0.48, T * 0.24, 0.22)
	for lx in [-0.25, 0.25]:
		for ly in [-1.0, 1.0]:
			if _cyc >= 0.0:
				# each hoof stays where it was put down, then swings ahead, lifted
				var st := _step(_leg(lx * dir > 0.0, ly, dir))
				Draw.ellipse(ci, Vector2(cx + lx * L + dir * _sweep(L) * st.x, ly * T * (0.2 + 0.03 * st.y)), T * 0.06 * (1.0 + 0.3 * st.y), T * 0.05 * (1.0 + 0.3 * st.y), b.darkened(0.3 - 0.12 * st.y))
			else:
				Draw.ellipse(ci, Vector2(cx + lx * L + step * ly, ly * T * 0.2), T * 0.06, T * 0.05, b.darkened(0.3))
	Draw.shaded(ci, Vector2(cx, 0), L * 0.42, T * 0.22, b)
	Draw.line(ci, Vector2(cx - L * 0.3, -T * 0.02), Vector2(cx + L * 0.25, -T * 0.02), b.darkened(0.25), 3, true)
	var hx := cx + dir * L * 0.42
	Draw.ellipse(ci, Vector2(hx, 0), T * 0.15, T * 0.13, b.darkened(0.08))
	Draw.ellipse(ci, Vector2(hx + dir * T * 0.13, 0), T * 0.07, T * 0.06, b.lightened(0.2))
	for sy in [-1.0, 1.0]:
		Draw.ellipse(ci, Vector2(hx - dir * T * 0.05, sy * T * 0.1), T * 0.05, T * 0.035, a)
		_dot_eye(ci, Vector2(hx + dir * T * 0.03, sy * T * 0.075), T * 0.028)
	Draw.ellipse(ci, Vector2(cx - dir * L * 0.44, 0), T * 0.05, T * 0.03, b.darkened(0.3))


static func _ant(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var cx := L * 0.5
	var wig := sin(t * 20.0 + L) * 2.0
	for i in 3:
		var lx := cx + (i - 1) * L * 0.18
		if _cyc >= 0.0:
			# tripod: front and back on one side step with the middle on the other
			var id: String = ["H", "M", "F"][i if dir > 0 else 2 - i]
			var up := _step(("L" if dir > 0 else "R") + id).x * _sweep(L) * dir
			var dn := _step(("R" if dir > 0 else "L") + id).x * _sweep(L) * dir
			Draw.line(ci, Vector2(lx, 0), Vector2(lx + up, -T * 0.13), b.darkened(0.3), 2, true)
			Draw.line(ci, Vector2(lx, 0), Vector2(lx + dn, T * 0.13), b.darkened(0.3), 2, true)
		else:
			Draw.line(ci, Vector2(lx, 0), Vector2(lx + wig, -T * 0.13), b.darkened(0.3), 2, true)
			Draw.line(ci, Vector2(lx, 0), Vector2(lx - wig, T * 0.13), b.darkened(0.3), 2, true)
	Draw.ellipse(ci, Vector2(cx - dir * L * 0.25, 0), L * 0.2, T * 0.07, b)
	Draw.ellipse(ci, Vector2(cx, 0), L * 0.12, T * 0.05, b.darkened(0.1))
	Draw.ellipse(ci, Vector2(cx + dir * L * 0.25, 0), L * 0.14, T * 0.065, b)
	if Draw.outline == 0.0 and Draw.detail > 1:
		Draw.ellipse(ci, Vector2(cx - dir * L * 0.28, -T * 0.025), L * 0.07, T * 0.022, Color(1, 1, 1, 0.35))
	var leaf := c(cl, "leaf")
	Draw.leaf(ci, Vector2(cx + dir * L * 0.2, -T * 0.06), Vector2(dir * 0.3, -1), T * 0.24, T * 0.09, leaf)


## A giant red soldier ant seen from above, hauling a wedge of cheese:
## glossy segmented body, big head with curved mandibles, elbowed antennae,
## six legs walking in a tripod gait.
static func _soldier_ant(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var red := c(cl, "body", "#c8281e")
	var dark := red.darkened(0.5)
	var cheese := c(cl, "cheese", "#f6c83a")
	var rind := c(cl, "rind", "#d88a2a")
	var cx := L * 0.5
	var d := float(dir)
	var step := t * 14.0 + L
	Draw.shadow(ci, Vector2(cx + 4, T * 0.12), L * 0.5, T * 0.2, 0.22)
	# legs, from the thorax: middle pair swings opposite the front and back
	for i in 3:
		for sy in [-1.0, 1.0]:
			var ph := step + (PI if (i + (1 if sy > 0.0 else 0)) % 2 == 1 else 0.0)
			var sw := sin(ph) * T * 0.07
			if _cyc >= 0.0:
				# tripod gait by distance: a foot that is down stays put
				sw = _step(("L" if (sy < 0.0) == (d > 0.0) else "R") + ["H", "M", "F"][i]).x * _sweep(L)
			var hip := Vector2(cx + d * (0.02 + (i - 1) * 0.06) * L, sy * T * 0.05)
			var knee := Vector2(hip.x + d * ((i - 1) * 0.13 * L + sw), sy * T * 0.25)
			var foot := Vector2(knee.x + d * ((i - 1) * 0.1 * L + sw * 0.6), sy * T * 0.37)
			Draw.polyline(ci, PackedVector2Array([hip, knee, foot]), dark, maxf(2.5, T * 0.035), true)
			Draw.ellipse(ci, knee, T * 0.022, T * 0.022, dark)
	# gaster with dark bands, two petiole nodes, thorax
	var g := Vector2(cx - d * L * 0.27, 0)
	Draw.shaded(ci, g, L * 0.21, T * 0.17, red)
	if Draw.outline == 0.0:
		for b in 3:
			var bx := g.x + d * (L * 0.05 - b * L * 0.06)
			var hh := T * 0.15 * sqrt(maxf(0.0, 1.0 - pow((bx - g.x) / (L * 0.21), 2.0)))
			Draw.line(ci, Vector2(bx, -hh), Vector2(bx - d * T * 0.02, hh), Color(dark, 0.7), maxf(1.5, T * 0.025), true)
	Draw.ellipse(ci, Vector2(cx - d * L * 0.08, 0), L * 0.045, T * 0.05, red.darkened(0.12))
	Draw.ellipse(ci, Vector2(cx - d * L * 0.02, 0), L * 0.04, T * 0.045, red.darkened(0.12))
	Draw.shaded(ci, Vector2(cx + d * L * 0.08, 0), L * 0.12, T * 0.085, red.darkened(0.05))
	# head: big and square-ish, eyes, curved mandibles, antennae
	var h := Vector2(cx + d * L * 0.27, 0)
	var wave := sin(t * 5.0 + L) * T * 0.03
	for sy2 in [-1.0, 1.0]:
		var ab := h + Vector2(d * L * 0.06, sy2 * T * 0.06)
		Draw.polyline(ci, PackedVector2Array([ab, ab + Vector2(d * L * 0.05, sy2 * T * 0.14), ab + Vector2(d * L * 0.18, sy2 * T * 0.2 + wave * sy2)]), dark, maxf(1.5, T * 0.022), true)
		var mb := h + Vector2(d * L * 0.1, sy2 * T * 0.075)
		Draw.polyline(ci, PackedVector2Array([mb, mb + Vector2(d * L * 0.08, sy2 * T * 0.02), mb + Vector2(d * L * 0.14, -sy2 * T * 0.05)]), dark.darkened(0.2), maxf(2.5, T * 0.045), true)
	Draw.shaded(ci, h, L * 0.13, T * 0.15, red.darkened(0.08))
	for sy3 in [-1.0, 1.0]:
		Draw.ellipse(ci, h + Vector2(d * L * 0.03, sy3 * T * 0.115), T * 0.03, T * 0.025, Color("140a08"))
		if Draw.outline == 0.0:
			Draw.ellipse(ci, h + Vector2(d * L * 0.02, sy3 * T * 0.11), T * 0.01, T * 0.01, Color(1, 1, 1, 0.8))
	# the cheese, held up over the thorax: rind along the back, holes on top
	var bob := sin(step * 2.0) * T * 0.01
	var tip := Vector2(cx + d * L * 0.17, bob)
	var bl := Vector2(cx - d * L * 0.15, -T * 0.2 + bob)
	var br := Vector2(cx - d * L * 0.15, T * 0.2 + bob)
	if Draw.outline == 0.0:
		Draw.poly(ci, PackedVector2Array([tip + Vector2(5, 7), bl + Vector2(5, 7), br + Vector2(5, 7)]), Color(0, 0, 0, 0.22))
	Draw.poly(ci, PackedVector2Array([tip, bl, br]), cheese)
	Draw.line(ci, bl, br, rind, maxf(4.0, T * 0.06), true)
	if Draw.outline == 0.0:
		Draw.poly(ci, PackedVector2Array([tip, bl.lerp(tip, 0.1) + Vector2(0, T * 0.02), bl.lerp(br, 0.35)]), Color(1, 1, 1, 0.16))
		var holes := [Vector2(0.45, -0.25), Vector2(0.25, 0.3), Vector2(0.62, 0.12), Vector2(0.2, -0.05)]
		for hp in holes:
			var p := bl.lerp(br, 0.5).lerp(tip, hp.x) + Vector2(0, hp.y * T * 0.2 * (1.0 - hp.x))
			Draw.ellipse(ci, p, T * 0.032, T * 0.026, cheese.darkened(0.3))


static func _roll_log(ci: CanvasItem, cl: Dictionary, L: float, T: float, roll: float) -> void:
	var b := c(cl, "body")
	Draw.shadow(ci, Vector2(L * 0.5 + 4, T * 0.3), L * 0.5, T * 0.14, 0.25)
	Draw.rrect(ci, Rect2(0, -T * 0.32, L, T * 0.64), T * 0.3, b)
	Draw.rrect(ci, Rect2(0, -T * 0.32, L, T * 0.18), T * 0.12, b.lightened(0.12))
	var off := fposmod(roll * T * 0.6, T * 0.32)
	var x := off
	while x < L - 4:
		Draw.line(ci, Vector2(x, -T * 0.3), Vector2(x - T * 0.08, T * 0.3), b.darkened(0.25), 3, true)
		x += T * 0.32
	for ex in [T * 0.08, L - T * 0.08]:
		Draw.ellipse(ci, Vector2(ex, 0), T * 0.08, T * 0.3, c(cl, "ring"))
		Draw.ellipse_line(ci, Vector2(ex, 0), T * 0.05, T * 0.19, b.darkened(0.2), 2)
		if Draw.detail > 1:
			Draw.ellipse_line(ci, Vector2(ex, 0), T * 0.025, T * 0.09, b.darkened(0.2), 1.5)


static func _elephant(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var cx := L * 0.45 if dir > 0 else L * 0.55
	var step := sin(t * 6.0) * T * 0.04
	Draw.shadow(ci, Vector2(cx + 6, 10), L * 0.45, T * 0.42, 0.25)
	for lx in [-0.25, 0.22]:
		for ly in [-1.0, 1.0]:
			if _cyc >= 0.0:
				# one foot at a time: hind, front on the same side, then the other side
				var st := _step(_leg(lx > 0.0, ly, dir))
				Draw.ellipse(ci, Vector2(cx + lx * L * dir + dir * _sweep(L) * st.x, ly * T * (0.36 + 0.03 * st.y)), T * 0.1 * (1.0 + 0.25 * st.y), T * 0.08 * (1.0 + 0.25 * st.y), b.darkened(0.3 - 0.1 * st.y))
			else:
				Draw.ellipse(ci, Vector2(cx + lx * L + step * ly, ly * T * 0.36), T * 0.1, T * 0.08, b.darkened(0.3))
	Draw.shaded(ci, Vector2(cx, 0), L * 0.38, T * 0.4, b)
	Draw.ellipse(ci, Vector2(cx - dir * L * 0.05, -T * 0.06), L * 0.26, T * 0.24, b.lightened(0.07))
	var hx := cx + dir * L * 0.36
	for sy in [-1.0, 1.0]:
		Draw.ellipse(ci, Vector2(hx - dir * T * 0.05, sy * T * 0.26), T * 0.22, T * 0.2, c(cl, "ear"), sy * 0.3)
	Draw.ellipse(ci, Vector2(hx, 0), T * 0.24, T * 0.22, b.darkened(0.05))
	var trunk := PackedVector2Array()
	for i in 6:
		var k := i / 5.0
		trunk.append(Vector2(hx + dir * (T * 0.18 + k * T * 0.32), sin(t * 3.0 + k * 2.0) * T * 0.06))
	Draw.polyline(ci, trunk, b.darkened(0.1), T * 0.11, true)
	for sy in [-1.0, 1.0]:
		_dot_eye(ci, Vector2(hx + dir * T * 0.06, sy * T * 0.12), T * 0.035)
	for sy in [-1.0, 1.0]:
		Draw.line(ci, Vector2(hx + dir * T * 0.15, sy * T * 0.08), Vector2(hx + dir * T * 0.32, sy * T * 0.12), Color("f2ece0"), 4, true)


static func _runner(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var cx := L * 0.45 if dir > 0 else L * 0.55
	var step := sin(t * 16.0) * T * 0.08
	Draw.shadow(ci, Vector2(cx + 4, 8), L * 0.42, T * 0.26, 0.22)
	for ly in [-1.0, 1.0]:
		if _cyc >= 0.0:
			# two feet, one down while the other swings through, lifted
			var st := _step("L" if (ly < 0.0) == (dir > 0) else "R")
			var foot := Vector2(cx + dir * _sweep(L) * st.x, ly * T * (0.26 - 0.04 * st.y))
			Draw.line(ci, Vector2(cx, ly * T * 0.08), foot, Color("5a5a4a"), 4, true)
			Draw.ellipse(ci, foot, T * 0.04 * (1.0 + 0.4 * st.y), T * 0.03 * (1.0 + 0.4 * st.y), Color("4a4a3a"))
		else:
			Draw.line(ci, Vector2(cx, ly * T * 0.08), Vector2(cx + step * ly, ly * T * 0.26), Color("5a5a4a"), 4, true)
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(Vector2(cx, 0) + Vector2(cos(a) * L * 0.38, sin(a) * T * 0.26) * (1.0 + 0.1 * (i % 2)))
	Draw.poly(ci, pts, b)
	var nx := cx + dir * L * 0.32
	Draw.line(ci, Vector2(nx, 0), Vector2(nx + dir * T * 0.3, 0), c(cl, "neck"), T * 0.1, true)
	Draw.ellipse(ci, Vector2(nx + dir * T * 0.08, T * 0.06), T * 0.04, T * 0.06, c(cl, "wattle"))
	Draw.ellipse(ci, Vector2(nx + dir * T * 0.34, 0), T * 0.1, T * 0.08, c(cl, "neck"))
	Draw.ellipse(ci, Vector2(nx + dir * T * 0.3, 0), T * 0.07, T * 0.05, Color("8a6a3a"))
	_dot_eye(ci, Vector2(nx + dir * T * 0.36, -T * 0.035), T * 0.025)


## A kangaroo bounding along: it rises off its shadow on each hop, big
## hind feet trailing, thick tail out behind for balance.
static func _kangaroo(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var pale := c(cl, "belly", "#ead3ad")
	var dk := c(cl, "dark", "#5a2e1a")
	var cx := L * 0.5
	var ph := fposmod(t * 2.1 + L * 0.37, 1.0)
	var lift := sin(ph * PI)
	var push := 0.0
	if _cyc >= 0.0:
		# by distance: feet down and pushing for the first part of each bound,
		# then up and flying until it lands a stride further on
		var duty := float(_gait.get("duty", 0.25))
		var u := fposmod(_cyc, 1.0)
		lift = 0.0 if u < duty else sin((u - duty) / (1.0 - duty) * PI)
		push = _step("B").x if u < duty else 0.0
	Draw.shadow(ci, Vector2(cx + 4, 8), L * 0.36 * (1.0 - lift * 0.25), T * 0.2 * (1.0 - lift * 0.25), 0.24 - lift * 0.1)
	var up := Vector2(0, -lift * T * 0.16)
	var sc := 1.0 + lift * 0.12
	# tail, then the big hind feet (tucked when landing, stretched mid-air)
	var tail0 := Vector2(cx - dir * L * 0.18, 0) + up
	var tail1 := Vector2(cx - dir * L * 0.5, T * 0.02) + up * 0.6
	Draw.line(ci, tail0, tail1, b.darkened(0.12), T * 0.11 * sc, true)
	Draw.line(ci, tail1.lerp(tail0, 0.25), tail1, b.darkened(0.25), T * 0.06 * sc, true)
	for sy in [-1.0, 1.0]:
		var fx := cx - dir * L * (0.12 + lift * 0.14) + dir * _sweep(L) * push * (1.0 if _cyc >= 0.0 else 0.0)
		Draw.ellipse(ci, Vector2(fx, sy * T * 0.13) + up, T * 0.16 * sc, T * 0.05 * sc, dk)
	Draw.shaded(ci, Vector2(cx, 0) + up, L * 0.26 * sc, T * 0.19 * sc, b)
	Draw.ellipse(ci, Vector2(cx + dir * L * 0.06, 0) + up, L * 0.12 * sc, T * 0.1 * sc, pale)
	var hx := cx + dir * L * 0.3
	for sy2 in [-1.0, 1.0]:
		Draw.ellipse(ci, Vector2(hx - dir * T * 0.1, sy2 * T * 0.07) + up, T * 0.08 * sc, T * 0.035 * sc, b.darkened(0.15), sy2 * dir * 0.5)
	Draw.ellipse(ci, Vector2(hx, 0) + up, T * 0.12 * sc, T * 0.09 * sc, b.darkened(0.04))
	Draw.ellipse(ci, Vector2(hx + dir * T * 0.1, 0) + up, T * 0.05 * sc, T * 0.045 * sc, dk)
	for sy3 in [-1.0, 1.0]:
		_dot_eye(ci, Vector2(hx + dir * T * 0.02, sy3 * T * 0.05) + up, T * 0.022)


## A giraffe ambling along: patched body, legs stepping, and the long neck
## swinging from side to side with the head at its tip.
static func _giraffe(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var patch := c(cl, "patch", "#7a4a22")
	var cx := L * 0.42 if dir > 0 else L * 0.58
	var step := sin(t * 4.0) * T * 0.06
	Draw.shadow(ci, Vector2(cx + 8, 12), L * 0.42, T * 0.34, 0.26)
	for lx in [-0.16, 0.16]:
		for ly in [-1.0, 1.0]:
			if _cyc >= 0.0:
				var st := _step(_leg(lx > 0.0, ly, dir))
				Draw.ellipse(ci, Vector2(cx + lx * L * dir + dir * _sweep(L) * st.x, ly * T * 0.2), T * 0.06 * (1.0 + 0.3 * st.y), T * 0.05 * (1.0 + 0.3 * st.y), Color("3a2412"))
			else:
				Draw.ellipse(ci, Vector2(cx + lx * L + step * ly * (1.0 if lx > 0.0 else -1.0), ly * T * 0.2), T * 0.06, T * 0.05, Color("3a2412"))
	Draw.line(ci, Vector2(cx - dir * L * 0.22, 0), Vector2(cx - dir * L * 0.36, sin(t * 3.0) * T * 0.06), b.darkened(0.2), 3, true)
	Draw.ellipse(ci, Vector2(cx - dir * L * 0.36, sin(t * 3.0) * T * 0.06), T * 0.04, T * 0.04, Color("2a1a10"))
	Draw.shaded(ci, Vector2(cx, 0), L * 0.24, T * 0.24, b)
	for i in 7:
		var a := i * 2.4
		Draw.ellipse(ci, Vector2(cx + cos(a) * L * 0.13, sin(a) * T * 0.13), T * 0.07, T * 0.055, patch, a)
	# the neck swings; the head rides at its tip
	var swing := sin(t * 1.4 + L) * 0.55
	var base := Vector2(cx + dir * L * 0.18, 0)
	var tip := base + Vector2(dir * cos(swing), sin(swing)) * L * 0.42
	Draw.line(ci, base, tip, b.darkened(0.05), T * 0.13, true)
	for k in 3:
		Draw.ellipse(ci, base.lerp(tip, 0.25 + k * 0.25), T * 0.04, T * 0.03, patch)
	Draw.line(ci, base, tip, Color(0.35, 0.2, 0.1, 0.5), T * 0.03, true)
	var hd := Vector2(dir * cos(swing), sin(swing))
	Draw.ellipse(ci, tip + hd * T * 0.08, T * 0.13, T * 0.08, b.darkened(0.08), hd.angle())
	for sy in [-1.0, 1.0]:
		var side: Vector2 = Vector2(-hd.y, hd.x) * float(sy)
		Draw.ellipse(ci, tip + side * T * 0.05, T * 0.03, T * 0.03, Color("2a1a10"))
		_dot_eye(ci, tip + hd * T * 0.1 + side * T * 0.05, T * 0.022)


static func _vine(ci: CanvasItem, cl: Dictionary, L: float, T: float, t: float) -> void:
	var cx := L * 0.5
	Draw.line(ci, Vector2(cx, -T * 0.5), Vector2(cx, 0), c(cl, "body"), 5, true)
	Draw.shadow(ci, Vector2(cx + 6, T * 0.18), T * 0.3, T * 0.12, 0.25)
	for i in 7:
		var a := TAU * i / 7.0 + t * 0.5
		Draw.leaf(ci, Vector2(cx, 0), Vector2(cos(a), sin(a)), T * 0.32, T * 0.11, c(cl, "leaf").darkened(0.08 * (i % 3)))
	Draw.ellipse(ci, Vector2(cx, 0), T * 0.1, T * 0.1, c(cl, "body"))


static func _boulder(ci: CanvasItem, cl: Dictionary, L: float, T: float, roll: float) -> void:
	var cx := L * 0.5
	var r := minf(L, T) * 0.45
	Draw.shadow(ci, Vector2(cx + 5, r * 0.6), r, r * 0.4, 0.28)
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 + roll
		var rr := r * (0.88 + 0.12 * sin(i * 2.7))
		pts.append(Vector2(cx, 0) + Vector2(cos(a), sin(a)) * rr)
	Draw.poly(ci, pts, c(cl, "body"))
	Draw.ellipse(ci, Vector2(cx - r * 0.25, -r * 0.3), r * 0.35, r * 0.22, c(cl, "body").lightened(0.2), roll)
	Draw.line(ci, Vector2(cx, 0) + Vector2(cos(roll), sin(roll)) * r * 0.2, Vector2(cx, 0) + Vector2(cos(roll + 0.6), sin(roll + 0.6)) * r * 0.8, c(cl, "shade"), 3, true)
	if Draw.detail > 1 and Draw.outline == 0.0:
		Draw.line(ci, Vector2(cx, 0) + Vector2(cos(roll + 2.4), sin(roll + 2.4)) * r * 0.3, Vector2(cx, 0) + Vector2(cos(roll + 2.0), sin(roll + 2.0)) * r * 0.75, c(cl, "shade"), 2, true)
		for i in 4:
			var a2 := roll + i * 1.7
			Draw.ellipse(ci, Vector2(cx, 0) + Vector2(cos(a2), sin(a2)) * r * 0.55, r * 0.06, r * 0.05, c(cl, "body").darkened(0.18))


static func _lizard(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var cx := L * 0.5
	var sway := sin(t * 8.0) * T * 0.05
	if _cyc >= 0.0:
		# the body bends with each stride and the tail swings after it
		sway = sin(TAU * _cyc) * T * 0.05
	Draw.shadow(ci, Vector2(cx + 4, 6), L * 0.45, T * 0.16, 0.2)
	Draw.polyline(ci, PackedVector2Array([Vector2(cx - dir * L * 0.15, 0), Vector2(cx - dir * L * 0.32, sway), Vector2(cx - dir * L * 0.5, -sway)]), b.darkened(0.1), T * 0.08, true)
	for lx in [-0.12, 0.12]:
		for ly in [-1.0, 1.0]:
			if _cyc >= 0.0:
				var st := _step(_leg(lx * dir > 0.0, ly, dir))
				Draw.line(ci, Vector2(cx + lx * L, 0), Vector2(cx + lx * L + dir * (T * 0.08 + _sweep(L) * st.x), ly * T * (0.2 - 0.03 * st.y)), b.darkened(0.2), 4, true)
			else:
				Draw.line(ci, Vector2(cx + lx * L, 0), Vector2(cx + lx * L + dir * T * 0.08, ly * T * 0.2 + sway * ly), b.darkened(0.2), 4, true)
	Draw.ellipse(ci, Vector2(cx, 0), L * 0.24, T * 0.13, b)
	_spot_row(ci, Vector2(cx, 0), L * 0.2, T * 0.08, c(cl, "spots"))
	Draw.ellipse(ci, Vector2(cx + dir * L * 0.3, 0), T * 0.13, T * 0.09, b.darkened(0.05))
	Draw.line(ci, Vector2(cx + dir * L * 0.4, 0), Vector2(cx + dir * L * 0.47, 0), Color("d8242a"), 2, true)
	for sy in [-1.0, 1.0]:
		_dot_eye(ci, Vector2(cx + dir * L * 0.33, sy * T * 0.05), T * 0.022)


static func _spot_row(ci: CanvasItem, c0: Vector2, rx: float, ry: float, color: Color) -> void:
	for i in 5:
		var k := (i / 4.0) * 2.0 - 1.0
		Draw.ellipse(ci, c0 + Vector2(k * rx * 0.8, (i % 2 - 0.5) * ry), ry * 0.35, ry * 0.3, color)


# ------------------------------------------------------------------ platforms

static func _log(ci: CanvasItem, cl: Dictionary, L: float, T: float) -> void:
	var b := c(cl, "body")
	Draw.shadow(ci, Vector2(L * 0.5 + 4, T * 0.22), L * 0.5, T * 0.16, 0.25)
	Draw.rrect(ci, Rect2(0, -T * 0.34, L, T * 0.66), T * 0.3, b)
	Draw.rrect(ci, Rect2(T * 0.1, -T * 0.32, L - T * 0.2, T * 0.2), T * 0.1, b.lightened(0.14))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(L * 13.0)
	var x := T * 0.3
	while x < L - T * 0.3:
		var w := rng.randf_range(T * 0.25, T * 0.6)
		Draw.line(ci, Vector2(x, rng.randf_range(-T * 0.2, T * 0.15)), Vector2(minf(L - T * 0.2, x + w), rng.randf_range(-T * 0.2, T * 0.15)), b.darkened(0.22), 3, true)
		x += w + rng.randf_range(T * 0.1, T * 0.3)
	# knots and a broken branch stub
	for i in maxi(1, int(L / T)):
		var kp := Vector2(rng.randf_range(T * 0.5, L - T * 0.5), rng.randf_range(-T * 0.15, T * 0.15))
		Draw.ellipse(ci, kp, T * 0.07, T * 0.05, b.darkened(0.4))
		if Draw.outline == 0.0:
			Draw.ellipse(ci, kp, T * 0.035, T * 0.025, c(cl, "ring").darkened(0.15))
	var sx := rng.randf_range(T * 0.6, L - T * 0.6)
	Draw.line(ci, Vector2(sx, -T * 0.28), Vector2(sx + T * 0.08, -T * 0.44), b.darkened(0.1), T * 0.1, true)
	Draw.ellipse(ci, Vector2(sx + T * 0.08, -T * 0.44), T * 0.05, T * 0.04, c(cl, "ring"))
	for i in int(L / T):
		Draw.ellipse(ci, Vector2(rng.randf_range(T * 0.4, L - T * 0.4), rng.randf_range(-T * 0.22, T * 0.1)), T * 0.12, T * 0.07, c(cl, "moss"))
	Draw.ellipse(ci, Vector2(L - T * 0.12, 0), T * 0.12, T * 0.32, c(cl, "ring"))
	Draw.ellipse_line(ci, Vector2(L - T * 0.12, 0), T * 0.07, T * 0.2, b.darkened(0.15), 2)
	if Draw.detail > 1:
		Draw.ellipse_line(ci, Vector2(L - T * 0.12, 0), T * 0.035, T * 0.1, b.darkened(0.15), 1.5)
	Draw.ellipse(ci, Vector2(T * 0.12, 0), T * 0.12, T * 0.32, c(cl, "ring").darkened(0.1))


static func _lilypad(ci: CanvasItem, cl: Dictionary, L: float, T: float, t: float) -> void:
	var r := minf(L, T) * 0.46
	var cx := L * 0.5
	var bob := sin(t * 2.0 + L) * 1.5
	Draw.ellipse(ci, Vector2(cx + 3, 5), r, r * 0.9, Color(0, 0, 0, 0.18))
	var pts := PackedVector2Array([Vector2(cx, bob)])
	for i in 21:
		var a := 0.35 + (TAU - 0.7) * i / 20.0
		pts.append(Vector2(cx, bob) + Vector2(cos(a), sin(a)) * r)
	Draw.poly(ci, pts, c(cl, "body"))
	for i in 5:
		var a2 := 0.6 + i * 1.1
		Draw.line(ci, Vector2(cx, bob), Vector2(cx, bob) + Vector2(cos(a2), sin(a2)) * r * 0.85, c(cl, "vein"), 2, true)
	if int(L * 10) % 3 == 0:
		Draw.star(ci, Vector2(cx - r * 0.3, bob - r * 0.3), r * 0.35, c(cl, "flower"), 6, 0.45)
		Draw.ellipse(ci, Vector2(cx - r * 0.3, bob - r * 0.3), r * 0.1, r * 0.1, Color("f6e05a"))


## A caiman floating low: tapering tail, armoured back (rows of keeled
## scutes, a double crest down the tail), splayed legs, a long snout with
## raised eyes (slit pupils) and nostrils at the tip. Swimming (Swim, "swim"
## in o): a wave runs from its neck to its tail tip, growing as it goes, its
## legs fold back against its flanks, and "depth" (0..1) sinks it slowly:
## the back goes under first, the eyes and nostrils last.
static func _caiman_back(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float, o := {}) -> void:
	var b := c(cl, "body")
	var ridge := c(cl, "ridge", "#3a4a26")
	var eye := c(cl, "eye", "#e8c83a")
	var d := float(dir)
	var x0 := 0.0 if dir > 0 else L
	var ax := func(f: float) -> float: return x0 + d * f * L
	var swim := bool(o.get("swim", false))
	# drifting under half a body length a second it paddles on spread legs;
	# faster it folds them back and swims with its tail (Walk3D.swim_speed)
	var sp01 := Walk3D.swim_speed(absf(float(o.get("speed", 0.0))) / maxf(0.1, L / T))
	var wave := _swim_wave(L, t, sp01) if swim else {}
	var wy := func(f: float) -> float: return _wave_at(wave, f)
	var depth := clampf(float(o.get("depth", 0.0)), 0.0, 1.0)
	var change := float(o.get("change", 0.0))
	# how far under: the back by "awash", then the head
	var sub_back := smoothstep(0.0, Swim.AWASH, depth)
	var sub_head := smoothstep(Swim.AWASH, 0.92, depth)
	var water := Color("1d4a4f")
	var under := func(col: Color, a: float) -> Color:
		var k := col.lerp(water, sub_back * 0.5)
		k.a = col.a * a
		return k
	var body_a := lerpf(1.0, 0.3, sub_back) * lerpf(1.0, 0.58, sub_head)
	var back_a := (1.0 - sub_back * 0.75) * (1.0 - sub_head)
	var feat_a := 1.0 - sub_head
	# outline from tail tip round the snout and back: half-widths along the length
	var prof := [[0.0, 0.01], [0.12, 0.05], [0.3, 0.12], [0.45, 0.24], [0.6, 0.27], [0.7, 0.24], [0.76, 0.17], [0.82, 0.15], [0.92, 0.11], [0.99, 0.07], [1.0, 0.0]]
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for pr in prof:
		var x: float = ax.call(float(pr[0]))
		var yc: float = wy.call(float(pr[0]))
		top.append(Vector2(x, yc - float(pr[1]) * T))
		bot.append(Vector2(x, yc + float(pr[1]) * T))
	var outline := top.duplicate()
	for i in range(bot.size() - 2, 0, -1):
		outline.append(bot[i])
	if sub_back < 0.99:
		Draw.shadow(ci, Vector2(L * 0.5 + 4, T * 0.12), L * 0.5, T * 0.2, 0.2 * (1.0 - sub_back))
	if swim and Draw.outline == 0.0:
		_caiman_water(ci, L, T, t, depth, change, ax, wy, feat_a)
	if swim:
		# spread legs paddle in diagonal pairs (the hind feet most); fast, they
		# fold back flat against the flanks and sway with the body
		var tuck := float(wave.get("tuck", 0.85)) * sp01
		var order: Dictionary = Content.walk.get("gaits", {}).get("swim", {}).get("order", {})
		for f in [0.42, 0.66]:
			for sy in [-1.0, 1.0]:
				var hip := Vector2(ax.call(f), wy.call(f) + sy * T * 0.2)
				var ph := float(order.get(_leg(f > 0.6, sy, dir), 0.0))
				var pa: float = 0.35 * (0.45 if f > 0.6 else 1.0) * sin(TAU * (float(wave.cyc) + ph)) * (1.0 - tuck) * sy * d
				var knee := hip + Vector2(-d * T * 0.05, sy * T * 0.14).lerp(Vector2(-d * T * 0.1, sy * T * 0.07), tuck).rotated(pa)
				var foot := hip + Vector2(d * T * 0.04, sy * T * 0.2).lerp(Vector2(-d * T * 0.22, sy * T * 0.07), tuck).rotated(pa)
				foot.y += (wy.call(f - 0.08) - wy.call(f)) * tuck
				Draw.polyline(ci, PackedVector2Array([hip, knee, foot]), under.call(b.darkened(0.15), body_a), maxf(3.0, T * 0.05), true)
	else:
		# legs, splayed just under the surface
		for f in [0.42, 0.66]:
			for sy in [-1.0, 1.0]:
				var hip := Vector2(ax.call(f), sy * T * 0.2)
				var sw := sin(t * 3.0 + f * 9.0) * T * 0.03
				Draw.polyline(ci, PackedVector2Array([hip, hip + Vector2(-d * T * 0.05 + sw, sy * T * 0.14), hip + Vector2(d * T * 0.04 + sw, sy * T * 0.2)]), b.darkened(0.15), maxf(3.0, T * 0.05), true)
	Draw.poly(ci, outline, under.call(b, body_a))
	if Draw.outline > 0.0:
		return
	# lighter flanks, darker spine
	var spine := PackedVector2Array()
	for k in 6:
		var fs := lerpf(0.05, 0.7, k / 5.0)
		spine.append(Vector2(ax.call(fs), wy.call(fs)))
	Draw.polyline(ci, spine, under.call(b.darkened(0.15), body_a), T * 0.14, true)
	# scutes: four rows on the body, a double crest down the tail
	if back_a > 0.02:
		for row in [-0.15, -0.055, 0.055, 0.15]:
			var n := 7
			for i in n:
				var f2 := lerpf(0.42, 0.7, float(i) / (n - 1))
				var w := T * 0.036
				var p := Vector2(ax.call(f2), wy.call(f2) + float(row) * T * (0.85 if absf(row) > 0.1 else 1.0))
				Draw.rrect(ci, Rect2(p.x - w, p.y - w * 0.7, w * 2.0, w * 1.4), w * 0.4, under.call(ridge.darkened(0.08 * (i % 2)), back_a))
				Draw.line(ci, p - Vector2(w * 0.6, 0), p + Vector2(w * 0.6, 0), under.call(ridge.darkened(0.35), back_a), 1.5, true)
		for i in 9:
			var f3 := lerpf(0.06, 0.4, i / 8.0)
			var off := lerpf(0.012, 0.05, i / 8.0) * T
			for sy2 in [-1.0, 1.0]:
				Draw.ellipse(ci, Vector2(ax.call(f3), wy.call(f3) + sy2 * off), T * 0.03, T * 0.018, under.call(ridge.darkened(0.15), back_a))
	# head: eye bumps, eyes with slit pupils, nostrils: the last to go under
	if feat_a > 0.02:
		var hy: float = wy.call(0.85)
		# the third eyelid slides across just before it goes under
		var blink := 1.0
		if change > 0.0:
			blink = 1.0 - smoothstep(Swim.AWASH - 0.08, Swim.AWASH, depth) * (1.0 - smoothstep(Swim.AWASH + 0.06, Swim.AWASH + 0.16, depth)) * 0.85
		for sy3 in [-1.0, 1.0]:
			var ep := Vector2(ax.call(0.8), hy + sy3 * T * 0.09)
			Draw.ellipse(ci, ep, T * 0.06, T * 0.05, _fade(b.darkened(0.1), feat_a))
			Draw.ellipse(ci, ep + Vector2(d * T * 0.01, 0), T * 0.04, T * 0.034 * blink, _fade(eye, feat_a))
			Draw.ellipse(ci, ep + Vector2(d * T * 0.015, 0), T * 0.008, T * 0.028 * blink, _fade(Color("111111"), feat_a))
			if blink > 0.6:
				Draw.ellipse(ci, ep + Vector2(0, -T * 0.012), T * 0.012, T * 0.01, Color(1, 1, 1, 0.7 * feat_a))
			Draw.ellipse(ci, Vector2(ax.call(0.97), hy + sy3 * T * 0.025), T * 0.016, T * 0.013, _fade(b.darkened(0.35), feat_a))
		Draw.ellipse(ci, Vector2(ax.call(0.97), hy), T * 0.05, T * 0.04, _fade(b.darkened(0.08), feat_a))


static func _fade(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, col.a * a)


## The swimming wave for this frame: cycles (from the distance swum, or a
## slow idle beat), and the head and tail-tip sway in pixels.
static func _swim_wave(L: float, t: float, sp01 := 1.0) -> Dictionary:
	var g: Dictionary = Content.walk.get("gaits", {}).get("swim", {})
	var cyc := _cyc if _cyc >= 0.0 else Swim.idle_cycles(t)
	# the tail beats wider when the tail alone drives it (as the shader)
	return {"cyc": cyc, "head": float(g.get("head", 0.008)) * L, "tail": float(g.get("tail", 0.09)) * L * lerpf(0.55, 1.0, sp01),
		"waves": float(g.get("waves", 0.85)), "tuck": float(g.get("tuck", 0.85))}


## Sideways offset of the body at f (0 tail tip .. 1 snout): it grows from
## the steady head to the tail tip and travels backwards along the body.
static func _wave_at(w: Dictionary, f: float) -> float:
	if w.is_empty():
		return 0.0
	var k := 1.0 - clampf(f, 0.0, 1.0)
	return (float(w.head) + (float(w.tail) - float(w.head)) * k * k) * sin(TAU * float(w.cyc) - k * float(w.waves) * TAU)


## The water round a swimming caiman: a soft V from its snout, rings while
## it sinks or rises (round its eyes, and along its back as it settles),
## and a few bubbles as it slides under.
static func _caiman_water(ci: CanvasItem, L: float, T: float, t: float, depth: float, change: float, ax: Callable, wy: Callable, feat_a: float) -> void:
	var tip := Vector2(ax.call(1.0), wy.call(1.0))
	if feat_a > 0.05:
		# a Kelvin wake: each arm 19.5 degrees off its path, whatever its speed
		for sy in [-1.0, 1.0]:
			Draw.line(ci, tip, Vector2(ax.call(0.5), wy.call(0.5) + sy * L * 0.5 * 0.354), Color(1, 1, 1, 0.22 * feat_a), 2, true)
	if absf(change) < 0.05 or depth <= 0.01 or depth >= 0.99:
		return
	var strength := clampf(absf(change), 0.35, 1.0)
	for i in 2:
		var rk := fposmod(t * 1.1 + i * 0.5, 1.0)
		var ra := 0.5 * (1.0 - rk) * strength
		Draw.ellipse_line(ci, Vector2(ax.call(0.86), wy.call(0.86)), T * (0.12 + rk * 0.3), T * (0.09 + rk * 0.22), Color(1, 1, 1, ra), 2)
		if depth < Swim.AWASH + 0.12:
			Draw.ellipse_line(ci, Vector2(ax.call(0.5), wy.call(0.5)), L * (0.26 + rk * 0.1), T * (0.22 + rk * 0.14), Color(1, 1, 1, ra * 0.7), 2)
	# bubbles from its nostrils as it breathes out, just before it sinks
	if change > 0.0 and (depth > Swim.AWASH or depth < 0.14):
		for j in 3:
			var bk := fposmod(t * 0.8 + j * 0.33, 1.0)
			Draw.ellipse(ci, Vector2(ax.call(0.93 - j * 0.05), wy.call(0.9) + sin(j * 2.1 + t) * T * 0.06), T * (0.02 + bk * 0.02), T * (0.02 + bk * 0.02), Color(1, 1, 1, 0.55 * (1.0 - bk)))


static func _branch(ci: CanvasItem, cl: Dictionary, L: float, T: float) -> void:
	var b := c(cl, "body")
	Draw.shadow(ci, Vector2(L * 0.5 + 4, T * 0.2), L * 0.5, T * 0.15, 0.2)
	Draw.rrect(ci, Rect2(0, -T * 0.16, L, T * 0.32), T * 0.15, b)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(L * 31.0)
	for i in int(L / (T * 0.4)) + 1:
		var x := rng.randf_range(T * 0.2, L - T * 0.2)
		var sy := -1.0 if i % 2 == 0 else 1.0
		var tip := Vector2(x + rng.randf_range(-T * 0.2, T * 0.2), sy * T * 0.38)
		Draw.line(ci, Vector2(x, 0), tip, b.darkened(0.1), 4, true)
		Draw.leaf(ci, tip, Vector2(rng.randf_range(-1, 1), sy), T * 0.2, T * 0.08, c(cl, "leaf"))
	Draw.rrect(ci, Rect2(T * 0.1, -T * 0.14, L - T * 0.2, T * 0.08), T * 0.04, b.lightened(0.15))


static func _boat(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body")
	var hull := PackedVector2Array([Vector2(0, 0), Vector2(T * 0.4, -T * 0.34), Vector2(L - T * 0.4, -T * 0.34), Vector2(L, 0), Vector2(L - T * 0.4, T * 0.34), Vector2(T * 0.4, T * 0.34)])
	var wake := Vector2(0 if dir > 0 else L, 0)
	for i in 3:
		Draw.ellipse_line(ci, wake - Vector2(dir * (8 + i * 10), 0), T * 0.1 + i * 4, T * 0.25 + i * 3, Color(1, 1, 1, 0.25 - i * 0.07), 2)
	var sh := hull.duplicate()
	for i in sh.size():
		sh[i] += Vector2(4, 8)
	Draw.poly(ci, sh, Color(0, 0, 0, 0.22))
	Draw.poly(ci, hull, b.darkened(0.2))
	var inner := PackedVector2Array()
	for p in hull:
		inner.append(Vector2(L * 0.5, 0) + (p - Vector2(L * 0.5, 0)) * Vector2(0.92, 0.78))
	Draw.poly(ci, inner, b)
	for i in int(L / (T * 0.35)):
		var x := T * 0.4 + i * T * 0.35
		Draw.line(ci, Vector2(x, -T * 0.25), Vector2(x, T * 0.25), b.darkened(0.15), 2)
	var trim := hull.duplicate()
	trim.append(hull[0])
	Draw.polyline(ci, trim, c(cl, "trim"), 4, true)
	Draw.rrect(ci, Rect2(L * 0.35, -T * 0.22, L * 0.3, T * 0.44), 8, c(cl, "canopy"))
	var _tt := t


static func _bridge(ci: CanvasItem, cl: Dictionary, L: float, T: float, t: float) -> void:
	var plank := c(cl, "plank")
	Draw.shadow(ci, Vector2(L * 0.5, T * 0.38), L * 0.5, T * 0.1, 0.25)
	var n := maxi(1, int(L / (T * 0.22)))
	for i in n:
		var x := i * L / n
		var sag := sin(float(i) / n * PI) * 2.0
		Draw.rrect(ci, Rect2(x + 1, -T * 0.32 + sag, L / n - 3, T * 0.64), 3, plank.lightened(0.06 * (i % 3)))
	for sy in [-1.0, 1.0]:
		Draw.line(ci, Vector2(0, sy * T * 0.34), Vector2(L, sy * T * 0.34), c(cl, "rope"), 4, true)
		for i in range(0, n + 1, 3):
			Draw.ellipse(ci, Vector2(i * L / n, sy * T * 0.34), 4, 4, c(cl, "body"))
	var _tt := t


static func _stone(ci: CanvasItem, cl: Dictionary, L: float, T: float) -> void:
	var cx := L * 0.5
	var r := minf(L, T) * 0.42
	Draw.shadow(ci, Vector2(cx + 4, r * 0.5), r, r * 0.45, 0.25)
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector2(cx, 0) + Vector2(cos(a) * r * (0.95 + 0.08 * sin(i * 1.7)), sin(a) * r * 0.85))
	Draw.poly(ci, pts, c(cl, "body"))
	Draw.ellipse(ci, Vector2(cx - r * 0.2, -r * 0.25), r * 0.5, r * 0.3, c(cl, "body").lightened(0.15))
	Draw.ellipse(ci, Vector2(cx + r * 0.25, -r * 0.1), r * 0.35, r * 0.22, c(cl, "moss"))


# ------------------------------------------------------------------ predators

static func draw_pred(ci: CanvasItem, hz: Dictionary, p: Dictionary, T: float, state: String, prog: float, t: float, reveal: float) -> void:
	if Draw.detail > 0 and Draw.outline == 0.0:
		Draw.begin_outline(maxf(1.2, T * 0.028))
		draw_pred(ci, hz, p, T, state, prog, t, reveal)
		Draw.end_outline()
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	match String(p.kind):
		"surfacer":
			if Swim.on():
				_croc_swim(ci, cl, p, float(p.span) * T, T, state, prog, t)
			else:
				_croc(ci, cl, float(p.span) * T, T, state, prog, t)
		"striker":
			if String(hz.get("art", {}).get("painter", "")) == "tiger":
				_tiger(ci, cl, p, T, state, prog, t, reveal)
			else:
				_snake(ci, cl, p, T, state, prog, t)
		"faller":
			_faller(ci, hz, cl, T, state, prog, t)


static func _croc(ci: CanvasItem, cl: Dictionary, span: float, T: float, state: String, prog: float, t: float) -> void:
	match state:
		"warn":
			for i in 3:
				var k := fposmod(prog + i / 3.0, 1.0)
				Draw.ellipse_line(ci, Vector2.ZERO, span * 0.25 + k * span * 0.35, T * 0.12 + k * T * 0.2, Color(1, 1, 1, 0.55 * (1.0 - k)), 3)
			Draw.ellipse(ci, Vector2(-span * 0.15, 0), 5, 4, Color(1, 1, 1, 0.5))
			Draw.ellipse(ci, Vector2(span * 0.12, -4), 4, 3, Color(1, 1, 1, 0.5))
		"active":
			var open := sin(minf(1.0, prog * 2.5) * PI) * 0.5 + 0.2
			_croc_jaws(ci, cl, span, T, open, 1.0)
		_:
			var b2 := sin(t * 3.0) * 0.5 + 0.5
			Draw.ellipse(ci, Vector2(0, 0), 4 + b2 * 2, 3, Color(1, 1, 1, 0.18))


## The crocodile's head seen from above with its jaws `open` (0.2 .. 0.7 of
## the old bite) and see-through by `a` (it fades as it sinks).
static func _croc_jaws(ci: CanvasItem, cl: Dictionary, span: float, T: float, open: float, a: float) -> void:
	var b := _fade(c(cl, "body"), a)
	Draw.ellipse(ci, Vector2(0, 0), span * 0.55, T * 0.32, _fade(Color(1, 1, 1, 0.25), a))
	var jaw := T * 0.08 + open * T * 0.22
	Draw.poly(ci, PackedVector2Array([Vector2(-span * 0.5, -jaw), Vector2(span * 0.45, -T * 0.06), Vector2(span * 0.45, T * 0.06), Vector2(-span * 0.5, jaw)]), _fade(Color("8a2a2a"), a))
	Draw.poly(ci, PackedVector2Array([Vector2(-span * 0.5, -jaw - T * 0.08), Vector2(span * 0.5, -T * 0.12), Vector2(span * 0.5, -T * 0.02), Vector2(-span * 0.5, -jaw)]), b)
	Draw.poly(ci, PackedVector2Array([Vector2(-span * 0.5, jaw), Vector2(span * 0.5, T * 0.02), Vector2(span * 0.5, T * 0.12), Vector2(-span * 0.5, jaw + T * 0.08)]), b.darkened(0.1))
	# pink mouth, teeth on both jaws
	Draw.poly(ci, PackedVector2Array([Vector2(-span * 0.42, -jaw * 0.7), Vector2(span * 0.38, -T * 0.04), Vector2(span * 0.38, T * 0.04), Vector2(-span * 0.42, jaw * 0.7)]), _fade(Color("c86a6a"), a))
	for i in 7:
		var x := -span * 0.42 + i * span * 0.13
		var f := float(i) / 6.0
		var ty := lerpf(jaw, T * 0.07, f)
		Draw.poly(ci, PackedVector2Array([Vector2(x, -ty), Vector2(x + 6, -ty), Vector2(x + 3, -ty + 9)]), _fade(Color("f2ecd8"), a))
		Draw.poly(ci, PackedVector2Array([Vector2(x + 4, ty), Vector2(x + 10, ty), Vector2(x + 7, ty - 9)]), _fade(Color("f2ecd8"), a))
	# scutes on the head, raised eyes with slit pupils, nostrils at the tip
	if Draw.outline == 0.0:
		for i in 4:
			Draw.rrect(ci, Rect2(-span * 0.45 + i * span * 0.07, -jaw - T * 0.075, span * 0.05, T * 0.035), 3, b.darkened(0.25))
	for ey in [-1.0, 1.0]:
		var ep := Vector2(-span * 0.25, -jaw - T * 0.06 + ey * T * 0.02)
		Draw.ellipse(ci, ep, 9, 8, b.darkened(0.15))
		Draw.ellipse(ci, ep, 6.5, 6, _fade(c(cl, "eye"), a))
		Draw.ellipse(ci, ep, 1.8, 5, _fade(Color.BLACK, a))
	Draw.ellipse(ci, Vector2(span * 0.47, -T * 0.09), 4, 3, b.darkened(0.35))
	Draw.ellipse(ci, Vector2(span * 0.47, -T * 0.05), 4, 3, b.darkened(0.35))


## A lurking crocodile (Swim): ripples, then its eyes and nostrils slide up
## out of the water, it lunges with its jaws wide and snaps them shut, then
## sinks slowly back, eyes last. Its bite is still exactly the "active" window.
static func _croc_swim(ci: CanvasItem, cl: Dictionary, p: Dictionary, span: float, T: float, state: String, prog: float, t: float) -> void:
	var pose := Swim.lurker(p, t)
	var depth := float(pose.depth)
	var b := c(cl, "body")
	if state == "warn":
		for i in 3:
			var k := fposmod(prog + i / 3.0, 1.0)
			Draw.ellipse_line(ci, Vector2.ZERO, span * 0.25 + k * span * 0.35, T * 0.12 + k * T * 0.2, Color(1, 1, 1, 0.55 * (1.0 - k)), 3)
	if not bool(pose.show):
		if state != "warn":
			var b2 := sin(t * 3.0) * 0.5 + 0.5
			Draw.ellipse(ci, Vector2(0, 0), 4 + b2 * 2, 3, Color(1, 1, 1, 0.18))
		return
	if state == "active":
		# out of the water: bigger as it rears up toward you
		var up := clampf(-depth, 0.0, 0.25) / 0.25
		var sc := 1.0 + 0.12 * up
		Draw.ellipse(ci, Vector2(-span * 0.55, 0), span * 0.45, T * 0.3, _fade(b.darkened(0.25), 0.45))
		_croc_jaws(ci, cl, span * sc, T * sc, 0.2 + 0.55 * float(pose.jaw), 1.0)
		return
	# rising or sinking: a dark shape under the water, then eyes and nostrils
	var shape_a := (1.0 - smoothstep(0.3, 1.0, depth)) * 0.55
	var feat_a := 1.0 - smoothstep(Swim.LURK_AWASH + 0.1, 0.97, depth)
	if shape_a > 0.02:
		Draw.ellipse(ci, Vector2(-span * 0.3, 0), span * 0.75, T * 0.22, _fade(b.lerp(Color("1d4a4f"), 0.5), shape_a))
		Draw.poly(ci, PackedVector2Array([Vector2(-span * 0.2, -T * 0.12), Vector2(span * 0.5, -T * 0.05), Vector2(span * 0.5, T * 0.05), Vector2(-span * 0.2, T * 0.12)]), _fade(b.lerp(Color("1d4a4f"), 0.4), shape_a))
	for ey in [-1.0, 1.0]:
		var ep := Vector2(-span * 0.2, ey * T * 0.07)
		Draw.ellipse(ci, ep, 8, 7, _fade(b.darkened(0.15), feat_a))
		Draw.ellipse(ci, ep, 5.5, 5, _fade(c(cl, "eye"), feat_a))
		Draw.ellipse(ci, ep, 1.6, 4.5, _fade(Color.BLACK, feat_a))
		Draw.ellipse(ci, Vector2(span * 0.46, ey * T * 0.025), 3.5, 3, _fade(b.darkened(0.35), feat_a))
	var rk := fposmod(t * 1.1, 1.0)
	Draw.ellipse_line(ci, Vector2(-span * 0.05, 0), span * (0.35 + rk * 0.2), T * (0.14 + rk * 0.12), Color(1, 1, 1, 0.4 * (1.0 - rk) * maxf(feat_a, 0.3)), 2)


## How far out a striking snake or tiger is (0..1 of its reach) at `k`
## through its strike: out in the first eighth (a real strike lands in under
## a tenth of a second), held while it can hit, back in the last sixth.
## The game counts the whole reach for the whole strike, so this shows it.
static func strike_reach(k: float) -> float:
	return Swim.soft(k / 0.12) * (1.0 - Swim.soft((k - 0.84) / 0.16))


static func _snake(ci: CanvasItem, cl: Dictionary, p: Dictionary, T: float, state: String, prog: float, t: float) -> void:
	var b := c(cl, "body")
	var pat := c(cl, "pattern")
	var dir := int(p.dir)
	var center := Vector2(T * 0.5, 0)
	Draw.shadow(ci, center + Vector2(4, 8), T * 0.36, T * 0.16, 0.2)
	for i in 2:
		var pts := Draw.ellipse_points(center + Vector2(0, -i * 6), T * (0.3 - i * 0.08), T * (0.16 - i * 0.04), 0.0, 20)
		pts.append(pts[0])
		Draw.polyline(ci, pts, b.darkened(0.1), T * 0.1, true)
		Draw.polyline(ci, pts, b, T * 0.075, true)
	var head := center + Vector2(dir * T * 0.18, -T * 0.16)
	if state == "warn":
		head += Vector2(sin(t * 40.0) * 3.0, -prog * T * 0.12)
	elif state == "active":
		var legs := Walk3D.legs_on()
		var reach := strike_reach(prog) if legs else sin(minf(1.0, prog) * PI)
		var ext := reach * float(p.span) * T
		# the S of its neck straightens as it shoots out and comes back coiled
		var s_amp := T * 0.08 * (1.0 - 0.75 * reach) if legs else T * 0.08
		var neck := PackedVector2Array()
		for i in 10:
			var k := i / 9.0
			neck.append(center + Vector2(dir * (T * 0.1 + k * ext), sin(k * 9.0) * s_amp * (1.0 - k) - T * 0.05))
		Draw.polyline(ci, neck, b, T * 0.11, true)
		for i in range(1, 9, 2):
			Draw.ellipse(ci, neck[i], T * 0.035, T * 0.03, pat)
		head = neck[-1]
	Draw.ellipse(ci, head, T * 0.13, T * 0.1, b.darkened(0.05))
	Draw.ellipse(ci, head + Vector2(dir * T * 0.04, -T * 0.04), 3.5, 3.5, c(cl, "eye"))
	if state == "active":
		Draw.line(ci, head + Vector2(dir * T * 0.12, 0), head + Vector2(dir * T * 0.22, 0), Color("d8242a"), 2, true)
	if state == "warn":
		_hazard_marker(ci, center + Vector2(0, -T * 0.42), T * 0.13)


static func _tiger(ci: CanvasItem, cl: Dictionary, p: Dictionary, T: float, state: String, prog: float, t: float, reveal: float) -> void:
	var dir := int(p.dir)
	var center := Vector2(T * 0.5, 0)
	var rustle := 0.0
	if state == "warn":
		rustle = sin(t * 30.0) * 4.0 * prog
	for i in 7:
		var bx := center.x + (i - 3) * T * 0.11
		Draw.leaf(ci, Vector2(bx, T * 0.3), Vector2(sin(i * 1.3) * 0.4 + rustle * 0.05, -1), T * (0.6 + 0.12 * (i % 2)), T * 0.07, Color("8a9a4a").darkened(0.1 * (i % 3)))
	if reveal > 0.0 or state == "warn":
		var a := clampf(reveal + (prog if state == "warn" else 0.0), 0.0, 1.0)
		for sx in [-1.0, 1.0]:
			Draw.ellipse(ci, center + Vector2(sx * T * 0.08, -T * 0.05), 4, 3, Color(1.0, 0.85, 0.2, a))
	if state == "active":
		var ext := sin(minf(1.0, prog) * PI) * float(p.span) * T
		var tc := center + Vector2(dir * ext, 0)
		Draw.ellipse(ci, tc - Vector2(dir * T * 0.3, 0), T * 0.45, T * 0.24, c(cl, "body"))
		for i in 4:
			Draw.line(ci, tc + Vector2(-dir * T * (0.6 - i * 0.14), -T * 0.2), tc + Vector2(-dir * T * (0.55 - i * 0.14), T * 0.2), c(cl, "stripe"), 4, true)
		Draw.ellipse(ci, tc + Vector2(dir * T * 0.1, 0), T * 0.2, T * 0.19, c(cl, "body"))
		Draw.ellipse(ci, tc + Vector2(dir * T * 0.22, T * 0.02), T * 0.09, T * 0.08, Color("fbf2e2"))


static func _faller(ci: CanvasItem, hz: Dictionary, cl: Dictionary, T: float, state: String, prog: float, t: float) -> void:
	var center := Vector2(T * 0.5, 0)
	var fruit := String(hz.get("art", {}).get("painter", "")) == "fruit_fall"
	match state:
		"warn":
			Draw.ellipse(ci, center, T * (0.15 + prog * 0.3), T * (0.08 + prog * 0.16), Color(0, 0, 0, 0.15 + prog * 0.3))
			for i in 2:
				var y := -T * 0.5 + fposmod(t * 90.0 + i * 37.0, T * 0.6)
				Draw.leaf(ci, center + Vector2((i - 0.5) * T * 0.3, y), Vector2(sin(t * 4.0 + i), 1), T * 0.12, T * 0.05, c(cl, "leaf", "#4a9a3a"))
		"active":
			var drop := (1.0 - minf(1.0, prog * 3.0)) * T * 0.6
			if fruit:
				Draw.ellipse(ci, center - Vector2(0, drop), T * 0.22, T * 0.22, c(cl, "body"))
				for i in 8:
					var a := TAU * i / 8.0
					Draw.line(ci, center - Vector2(0, drop) + Vector2(cos(a), sin(a)) * T * 0.18, center - Vector2(0, drop) + Vector2(cos(a), sin(a)) * T * 0.28, c(cl, "spike"), 3)
			else:
				Draw.line(ci, center - Vector2(T * 0.42, drop + 6), center + Vector2(T * 0.42, -drop + 4), c(cl, "body"), T * 0.13, true)
				Draw.leaf(ci, center + Vector2(T * 0.3, -drop), Vector2(1, -1), T * 0.25, T * 0.1, c(cl, "leaf"))
				Draw.leaf(ci, center + Vector2(-T * 0.25, -drop), Vector2(-1, -0.5), T * 0.22, T * 0.09, c(cl, "leaf"))
			if prog > 0.3:
				Draw.ellipse_line(ci, center + Vector2(0, T * 0.1), T * 0.3 * prog, T * 0.12 * prog, Color(0.9, 0.8, 0.6, 1.0 - prog), 3)
		"idle":
			if prog < 0.25:
				var a2 := 1.0 - prog * 4.0
				Draw.line(ci, center - Vector2(T * 0.35, -6), center + Vector2(T * 0.35, 10), Color(c(cl, "body"), a2), T * 0.1, true)


# ------------------------------------------------------------------ tiles

static func draw_tile(ci: CanvasItem, hz: Dictionary, T: float, t: float, salt: int) -> void:
	if String(hz.get("art", {}).get("painter", "")) == "falls":
		_falls(ci, hz.get("art", {}).get("colors", {}), T, t, salt)
		return
	if Draw.detail > 0 and Draw.outline == 0.0:
		Draw.begin_outline(maxf(1.0, T * 0.022))
		draw_tile(ci, hz, T, t, salt)
		Draw.end_outline()
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	var center := Vector2(T * 0.5, 0)
	match String(hz.get("art", {}).get("painter", "")):
		"quicksand":
			Draw.ellipse(ci, center, T * 0.44, T * 0.38, c(cl, "body"))
			var pts := PackedVector2Array()
			for i in 30:
				var k := i / 29.0
				var a := k * 9.0 + t * 1.5
				pts.append(center + Vector2(cos(a), sin(a) * 0.85) * T * 0.36 * (1.0 - k))
			Draw.polyline(ci, pts, c(cl, "swirl"), 3, true)
		"gully":
			var rng := RandomNumberGenerator.new()
			rng.seed = salt
			var poly := PackedVector2Array()
			for i in 10:
				var a2 := TAU * i / 10.0
				poly.append(center + Vector2(cos(a2) * T * rng.randf_range(0.42, 0.52), sin(a2) * T * rng.randf_range(0.38, 0.5)))
			Draw.poly(ci, poly, c(cl, "edge"))
			var inner := PackedVector2Array()
			for p in poly:
				inner.append(center + (p - center) * 0.82)
			Draw.poly(ci, inner, c(cl, "body"))
			Draw.ellipse(ci, center + Vector2(0, T * 0.06), T * 0.25, T * 0.18, c(cl, "body").darkened(0.4))
		"boulders":
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = salt * 7 + 3
			Draw.shadow(ci, center + Vector2(4, T * 0.16), T * 0.46, T * 0.22, 0.28)
			for i in 3:
				var bp := center + Vector2((i - 1) * T * 0.24 + rng2.randf_range(-3, 3), (1 - i % 2) * T * 0.1 - T * 0.04)
				var r := T * (0.24 if i == 1 else 0.19) * rng2.randf_range(0.9, 1.1)
				Draw.shaded(ci, bp, r, r * 0.82, c(cl, "body"))
				Draw.ellipse(ci, bp + Vector2(-r * 0.15, -r * 0.42), r * 0.62, r * 0.3, c(cl, "moss"))
				if Draw.detail > 1:
					Draw.line(ci, bp + Vector2(r * 0.2, -r * 0.1), bp + Vector2(r * 0.5, r * 0.3), c(cl, "dark"), 1.5, true)
		"roots":
			for i in 5:
				var a3 := i * 1.3 + salt
				var pts2 := PackedVector2Array()
				for k in 6:
					pts2.append(center + Vector2(cos(a3) * T * 0.4 * (k / 5.0 - 0.5) * 2.0, sin(k * 1.4 + a3) * T * 0.25))
				Draw.polyline(ci, pts2, c(cl, "body").darkened(0.08 * (i % 3)), 7, true)
			for i in 3:
				Draw.leaf(ci, center + Vector2((i - 1) * T * 0.25, -T * 0.15), Vector2(i - 1, -1), T * 0.22, T * 0.08, c(cl, "leaf"))
		"bush":
			Draw.shadow(ci, center + Vector2(4, 10), T * 0.45, T * 0.25, 0.25)
			for i in 6:
				var a4 := TAU * i / 6.0 + salt
				Draw.ellipse(ci, center + Vector2(cos(a4) * T * 0.2, sin(a4) * T * 0.15 - T * 0.05), T * 0.22, T * 0.2, c(cl, "body").lightened(0.05 * (i % 3)))
			Draw.ellipse(ci, center + Vector2(0, -T * 0.1), T * 0.2, T * 0.18, c(cl, "leaf"))


# ------------------------------------------------------------------ lane effects

## A tile of a waterfall ledge: the river pouring over the lip (streaks
## running down), foam and spray where it lands, the pool below.
static func _falls(ci: CanvasItem, cl: Dictionary, T: float, t: float, salt: int) -> void:
	var water := c(cl, "water", "#cdeeff")
	var pool := c(cl, "pool", "#2a6a8a")
	Draw.rect(ci, Rect2(0, -T * 0.5, T, T), pool.lightened(0.18))
	Draw.rect(ci, Rect2(0, -T * 0.5, T, T * 0.55), water.darkened(0.12))
	Draw.rect(ci, Rect2(0, -T * 0.5, T, T * 0.1), water.lightened(0.3))
	var n := 6 if Draw.detail > 0 else 3
	for i in n:
		var x := (i + 0.5) * T / n + sin(float(i * 7 + salt)) * T * 0.04
		var y := fposmod(t * T * 1.4 + float(i * 37 + salt * 13) * 0.61, T * 0.8) - T * 0.45
		Draw.line(ci, Vector2(x, y), Vector2(x, minf(y + T * 0.28, T * 0.32)), Color(1, 1, 1, 0.75), 3.0 if Draw.detail > 0 else 2.0, true)
	for i in 4:
		var fx := (i + 0.5) * T / 4.0
		Draw.ellipse(ci, Vector2(fx, T * 0.32 + sin(t * 5.0 + i + salt) * 2.0), T * 0.15, T * 0.07, Color(c(cl, "foam", "#ffffff"), 0.9))
	Draw.ellipse(ci, Vector2(T * 0.5, T * 0.22), T * 0.55, T * 0.16, Color(1, 1, 1, 0.14 + 0.06 * sin(t * 2.0 + salt)))


## A land crab scuttling sideways: wide shell, two raised claws, eight legs.
static func _crab(ci: CanvasItem, cl: Dictionary, L: float, T: float, dir: int, t: float) -> void:
	var b := c(cl, "body", "#c8402a")
	var claw := c(cl, "claw", "#e86a3a")
	var leg := c(cl, "legs", "#8a2a1a")
	var cx := L * 0.5
	var sc := sin(t * 18.0 + L * 3.0)
	Draw.shadow(ci, Vector2(cx + 3, 6), L * 0.42, T * 0.2, 0.22)
	for side in [-1.0, 1.0]:
		for k in 4:
			var lx := cx + (k - 1.5) * L * 0.16
			var lift := sc * (1 if k % 2 == 0 else -1) * 2.0
			if _cyc >= 0.0:
				# two sets of four take turns; the legs nearest the front are "1"
				var n := (4 - k) if dir > 0 else (k + 1)
				lift = _step(("L" if (side < 0.0) == (dir > 0) else "R") + str(n)).x * _sweep(L)
			var knee := Vector2(lx + side * 0.0, side * T * 0.2)
			Draw.line(ci, Vector2(lx, side * T * 0.08), knee + Vector2(lift, 0), leg, 3, true)
			Draw.line(ci, knee + Vector2(lift, 0), knee + Vector2(lift + (k - 1.5) * 3.0, side * T * 0.08), leg, 2.5, true)
	Draw.shaded(ci, Vector2(cx, 0), L * 0.36, T * 0.17, b)
	if Draw.detail > 0:
		Draw.ellipse(ci, Vector2(cx - L * 0.06, -T * 0.05), L * 0.18, T * 0.05, b.lightened(0.25))
	var front := cx + dir * L * 0.32
	for side in [-1.0, 1.0]:
		var cp := Vector2(front + dir * T * 0.08, side * T * 0.12)
		Draw.line(ci, Vector2(front, side * T * 0.06), cp, claw.darkened(0.2), 3.5, true)
		Draw.ellipse(ci, cp + Vector2(dir * T * 0.06, 0), T * 0.09, T * 0.06, claw)
		Draw.line(ci, cp + Vector2(dir * T * 0.1, -side * 1.0), cp + Vector2(dir * T * 0.16, side * (2.0 + sc * 2.0)), claw.darkened(0.3), 2, true)
		_dot_eye(ci, Vector2(front - dir * T * 0.02, side * T * 0.05), T * 0.025)


## Harmless wildlife on the banks: coquí frogs, hermit crabs, butterflies,
## perched birds, lizards and beetles. Purely for looks; kind/colour come
## from the map's "trail_critters".
## A butterfly from above (switch monarch_butterflies): a monarch (orange
## wings with a black, white-dotted edge and black veins) in the Americas, or
## the jungle's own colours elsewhere, opening and closing.
static func _monarch(ci: CanvasItem, c0: Vector2, T: float, flap: float, o := Color("f5821f"), blk := Color("1a120c"), dots := true) -> void:
	var open := 0.3 + flap * 0.7
	for s in [-1.0, 1.0]:
		var fw := c0 + Vector2(s * T * 0.05 * open, -T * 0.012)
		var hw := c0 + Vector2(s * T * 0.036 * open, T * 0.032)
		Draw.ellipse(ci, fw, T * 0.055 * open + 1.5, T * 0.047 + 1.5, blk)
		Draw.ellipse(ci, hw, T * 0.036 * open + 1.5, T * 0.033 + 1.5, blk)
		Draw.ellipse(ci, fw, T * 0.048 * open, T * 0.04, o)
		Draw.ellipse(ci, hw, T * 0.03 * open, T * 0.028, o.darkened(0.06))
		if Draw.detail > 0 and open > 0.5:
			Draw.line(ci, c0 + Vector2(s * T * 0.01, -T * 0.01), fw + Vector2(s * T * 0.035 * open, -T * 0.012), blk, 1.2, true)
			Draw.line(ci, c0 + Vector2(s * T * 0.01, T * 0.01), hw + Vector2(s * T * 0.022 * open, T * 0.018), blk, 1.2, true)
			if dots:
				Draw.ellipse(ci, fw + Vector2(s * T * 0.05 * open, -T * 0.02), 1.3, 1.3, Color.WHITE)
				Draw.ellipse(ci, hw + Vector2(s * T * 0.03 * open, T * 0.024), 1.2, 1.2, Color.WHITE)
	Draw.line(ci, c0 + Vector2(0, -T * 0.045), c0 + Vector2(0, T * 0.05), blk, 2.5, true)


static func draw_critter(ci: CanvasItem, kind: String, col: Color, T: float, t: float, salt: int) -> void:
	var ph := float(salt % 97) * 0.37
	match kind:
		"frog":
			var hop := maxf(0.0, sin(t * 1.3 + ph)) ** 6
			var p := Vector2(sin(t * 0.21 + ph) * T * 0.08, -hop * T * 0.12)
			Draw.shadow(ci, Vector2(0, T * 0.05), T * 0.08, T * 0.03, 0.2)
			for s in [-1.0, 1.0]:
				Draw.ellipse(ci, p + Vector2(s * T * 0.06, T * 0.03), T * 0.04, T * 0.025, col.darkened(0.2))
			Draw.ellipse(ci, p, T * 0.075, T * 0.06, col)
			for s in [-1.0, 1.0]:
				Draw.ellipse(ci, p + Vector2(s * T * 0.035, -T * 0.05), T * 0.022, T * 0.022, Color(0.1, 0.08, 0.05))
		"crab":
			var sx := sin(t * 0.9 + ph) * T * 0.18
			var p2 := Vector2(sx, 0)
			for s in [-1.0, 1.0]:
				for k in 3:
					Draw.line(ci, p2 + Vector2((k - 1) * 3.0, 0), p2 + Vector2((k - 1) * 5.0, s * T * 0.07), col.darkened(0.3), 1.5, true)
			Draw.ellipse(ci, p2, T * 0.07, T * 0.05, col)
			Draw.ellipse(ci, p2 + Vector2(-T * 0.06, -T * 0.06), T * 0.03, T * 0.025, col.lightened(0.15))
			Draw.ellipse(ci, p2 + Vector2(T * 0.06, -T * 0.06), T * 0.03, T * 0.025, col.lightened(0.15))
			if col.r < 0.7:
				Draw.ellipse(ci, p2 + Vector2(0, -T * 0.02), T * 0.055, T * 0.05, Color("d8c8a0"))   # a hermit crab's shell
		"butterfly":
			var c0 := Vector2(sin(t * 0.7 + ph) * T * 0.3, cos(t * 0.9 + ph * 1.3) * T * 0.18 - T * 0.15)
			var flap := absf(sin(t * 12.0 + ph))
			if Monarch3D.monarchs_here():
				_monarch(ci, c0, T * 1.4, flap)
				return
			if Monarch3D.on():
				# the jungle's own butterfly, in the same bigger style
				_monarch(ci, c0, T * 1.4, flap, col, col.darkened(0.75), false)
				return
			for s in [-1.0, 1.0]:
				Draw.ellipse(ci, c0 + Vector2(s * T * 0.05 * (0.3 + flap), -T * 0.01), T * 0.05 * (0.3 + flap), T * 0.045, col)
				Draw.ellipse(ci, c0 + Vector2(s * T * 0.035 * (0.3 + flap), T * 0.035), T * 0.03 * (0.3 + flap), T * 0.03, col.darkened(0.25))
			Draw.line(ci, c0 + Vector2(0, -T * 0.04), c0 + Vector2(0, T * 0.05), Color(0.1, 0.08, 0.06), 2, true)
		"bird":
			var bob := sin(t * 3.0 + ph) * 1.5
			var flap2 := sin(t * 0.5 + ph) > 0.92
			Draw.shadow(ci, Vector2(0, T * 0.08), T * 0.08, T * 0.03, 0.2)
			if flap2:
				for s in [-1.0, 1.0]:
					Draw.ellipse(ci, Vector2(s * T * 0.1, -T * 0.03), T * 0.09, T * 0.03, col.darkened(0.15), s * 0.3)
			Draw.ellipse(ci, Vector2(0, bob), T * 0.06, T * 0.09, col)
			Draw.ellipse(ci, Vector2(0, -T * 0.08 + bob), T * 0.045, T * 0.045, col.lightened(0.1))
			Draw.ellipse(ci, Vector2(T * 0.04, -T * 0.08 + bob), T * 0.025, T * 0.015, Color("f0c040"))
			Draw.ellipse(ci, Vector2(0, T * 0.1 + bob), T * 0.03, T * 0.05, col.darkened(0.3))
		"lizard":
			var dart := fposmod(t * 0.4 + ph, 1.0)
			var lx := (T * 0.2 if dart > 0.5 else -T * 0.2) * smoothstep(0.0, 0.08, absf(dart - 0.5) - 0.0)
			var p3 := Vector2(lx, 0)
			Draw.line(ci, p3 + Vector2(-T * 0.08, 0), p3 + Vector2(-T * 0.2, sin(t * 4.0 + ph) * 3.0), col.darkened(0.2), 2.5, true)
			Draw.ellipse(ci, p3, T * 0.09, T * 0.03, col)
			Draw.ellipse(ci, p3 + Vector2(T * 0.09, 0), T * 0.035, T * 0.025, col.lightened(0.1))
			for s in [-1.0, 1.0]:
				Draw.line(ci, p3 + Vector2(T * 0.03, 0), p3 + Vector2(T * 0.05, s * T * 0.05), col.darkened(0.3), 1.5, true)
				Draw.line(ci, p3 + Vector2(-T * 0.04, 0), p3 + Vector2(-T * 0.06, s * T * 0.05), col.darkened(0.3), 1.5, true)
		_:
			var p4 := Vector2(fposmod(t * T * 0.05 + ph * 10.0, T * 0.6) - T * 0.3, 0)
			Draw.ellipse(ci, p4, T * 0.04, T * 0.03, col)
			Draw.ellipse(ci, p4 + Vector2(-T * 0.01, -T * 0.01), T * 0.015, T * 0.01, col.lightened(0.5))


static func draw_effect(ci: CanvasItem, hz: Dictionary, width: float, T: float, state: String, prog: float, t: float) -> void:
	var cl: Dictionary = hz.get("art", {}).get("colors", {})
	match String(hz.get("art", {}).get("painter", "")):
		"fire":
			if state == "warn":
				Draw.rect(ci, Rect2(0, -T * 0.5, width, T), Color(0.9, 0.3, 0.05, 0.12 + prog * 0.2))
				for i in int(width / (T * 0.7)):
					var x := i * T * 0.7 + T * 0.35
					Draw.ellipse(ci, Vector2(x, -prog * T * 0.4 - fposmod(t * 30.0 + i * 13.0, 20.0)), T * 0.18, T * 0.14, Color(c(cl, "smoke"), 0.35 * prog))
			elif state == "active":
				Draw.rect(ci, Rect2(0, -T * 0.5, width, T), Color(0.25, 0.08, 0.02, 0.45))
				for i in int(width / (T * 0.33)):
					var x2 := i * T * 0.33 + T * 0.16
					var h := T * (0.45 + 0.2 * sin(t * 18.0 + i * 1.7))
					Draw.poly(ci, PackedVector2Array([Vector2(x2 - T * 0.16, T * 0.3), Vector2(x2, T * 0.3 - h), Vector2(x2 + T * 0.16, T * 0.3)]), c(cl, "body"))
					Draw.poly(ci, PackedVector2Array([Vector2(x2 - T * 0.08, T * 0.3), Vector2(x2, T * 0.3 - h * 0.55), Vector2(x2 + T * 0.08, T * 0.3)]), c(cl, "core"))
		"tide":
			var water := c(cl, "body")
			if state == "warn":
				var w2 := width * 0.5 * prog
				Draw.rect(ci, Rect2(0, -T * 0.5, w2, T), Color(water, 0.75))
				Draw.rect(ci, Rect2(width - w2, -T * 0.5, w2, T), Color(water, 0.75))
			elif state == "active":
				Draw.rect(ci, Rect2(0, -T * 0.5, width, T), Color(water, 0.88))
				for i in int(width / (T * 0.8)):
					var x3 := fposmod(i * T * 0.8 + t * 30.0, width)
					Draw.line(ci, Vector2(x3, -T * 0.15 + (i % 3) * 10), Vector2(x3 + T * 0.3, -T * 0.15 + (i % 3) * 10), Color(1, 1, 1, 0.35), 3, true)
		"mud":
			if state == "warn":
				for i in int(width / (T * 0.6)):
					var x4 := i * T * 0.6 + sin(t * 25.0 + i) * 3.0
					Draw.line(ci, Vector2(x4, -T * 0.3), Vector2(x4 + T * 0.2, T * 0.1), Color(c(cl, "body"), 0.5 * prog), 4, true)
			elif state == "active":
				Draw.rect(ci, Rect2(0, -T * 0.5, width, T), Color(c(cl, "body"), 0.55))
				for i in int(width / (T * 0.4)):
					var x5 := i * T * 0.4
					var y := -T * 0.5 + prog * T
					Draw.line(ci, Vector2(x5, y - T * 0.4), Vector2(x5 + 4, y), c(cl, "body").darkened(0.2), 6, true)


# ------------------------------------------------------------------ items

static func draw_item(ci: CanvasItem, def: Dictionary, T: float, t: float, ghost := false) -> void:
	if Draw.detail > 0 and Draw.outline == 0.0 and not ghost:
		Draw.begin_outline(maxf(1.2, T * 0.025))
		draw_item(ci, def, T, t, ghost)
		Draw.end_outline()
	var cl: Dictionary = def.get("art", {}).get("colors", {})
	var bob := sin(t * 3.0) * 4.0
	var p := Vector2(0, -T * 0.12 + bob)
	Draw.shadow(ci, Vector2(0, T * 0.12), T * 0.16, T * 0.06, 0.25)
	var a := 0.55 if ghost else 1.0
	match String(def.get("art", {}).get("painter", "")):
		"berry":
			Draw.set_transform(ci, p, 0, Vector2.ONE * 0.9)
			Draw.berry_icon(ci, Vector2.ZERO, T * 0.2)
			Draw.set_transform(ci, Vector2.ZERO)
		"beetle":
			Draw.ellipse(ci, p, T * 0.16, T * 0.2, Color(c(cl, "body"), a))
			Draw.line(ci, p + Vector2(0, -T * 0.18), p + Vector2(0, T * 0.18), Color(0, 0, 0, 0.4 * a), 2)
			Draw.ellipse(ci, p + Vector2(-T * 0.05, -T * 0.07), T * 0.05, T * 0.07, Color(c(cl, "shine"), 0.8 * a))
			Draw.ellipse(ci, p + Vector2(0, -T * 0.22), T * 0.07, T * 0.05, Color(0.1, 0.1, 0.1, a))
		"fruit":
			# golden fruit by default; figs, mangoes, passion fruit and cacao
			# pods set their own size, blush, spots or ribs
			var art: Dictionary = def.get("art", {})
			var sz: Array = art.get("size", [0.2, 0.22])
			var rx := T * float(sz[0])
			var ry := T * float(sz[1])
			Draw.ellipse(ci, p, rx, ry, Color(c(cl, "body"), a))
			if cl.has("blush"):
				Draw.ellipse(ci, p + Vector2(rx * 0.3, -ry * 0.25), rx * 0.55, ry * 0.45, Color(c(cl, "blush"), 0.55 * a))
			if cl.has("spots"):
				for k in 5:
					var ang := k * 2.4
					Draw.ellipse(ci, p + Vector2(cos(ang), sin(ang)) * rx * 0.55, T * 0.018, T * 0.018, Color(c(cl, "spots"), 0.8 * a))
			if bool(art.get("ribs", false)):
				for k in 3:
					var dx := (k - 1) * rx * 0.45
					Draw.line(ci, p + Vector2(dx, -ry * 0.8), p + Vector2(dx, ry * 0.8), Color(0, 0, 0, 0.22 * a), 2)
			Draw.ellipse(ci, p + Vector2(-rx * 0.3, -ry * 0.36), rx * 0.3, ry * 0.22, Color(1, 1, 1, 0.6 * a))
			Draw.leaf(ci, p + Vector2(0, -ry * 0.9), Vector2(1, -1), T * 0.15, T * 0.06, c(cl, "leaf"))
			if bool(art.get("sparkle", not art.has("size"))):
				Draw.star(ci, p + Vector2(T * 0.18, -T * 0.2), T * 0.06 + sin(t * 6.0) * 2.0, Color(1, 1, 0.8, 0.9 * a), 4, 0.35)
		"amber":
			Draw.amber_icon(ci, p, T * 0.2)
			Draw.star(ci, p + Vector2(T * 0.16, -T * 0.18), T * 0.06 + sin(t * 6.0) * 2.0, Color(1, 1, 0.8, 0.9), 4, 0.35)
		"truffle":
			Draw.ellipse(ci, p, T * 0.17, T * 0.14, Color(c(cl, "body"), a))
			_spot_row(ci, p, T * 0.12, T * 0.08, Color(c(cl, "shine"), 0.6 * a))
			Draw.star(ci, p + Vector2(T * 0.16, -T * 0.16), T * 0.07, Color(1, 0.95, 0.6, a), 4, 0.35)


# ------------------------------------------------------------------ silly faces

## Where an animal's head is in the bird's-eye drawing (entity origin at its
## left edge, lane centre at y = 0): x, y and the head's radius.
static func head_pos(painter: String, L: float, T: float, dir: int, t: float) -> Vector3:
	match painter:
		"herd":
			return Vector3(L * 0.5 + dir * L * 0.42, 0, T * 0.15)
		"runner":
			var cx := L * 0.45 if dir > 0 else L * 0.55
			return Vector3(cx + dir * L * 0.32 + dir * T * 0.34, 0, T * 0.11)
		"elephant":
			var cx2 := L * 0.45 if dir > 0 else L * 0.55
			return Vector3(cx2 + dir * L * 0.36, 0, T * 0.22)
		"kangaroo":
			var lift := sin(fposmod(t * 2.1 + L * 0.37, 1.0) * PI)
			return Vector3(L * 0.5 + dir * L * 0.3, -lift * T * 0.16, T * 0.12)
		"giraffe":
			var cx3 := L * 0.42 if dir > 0 else L * 0.58
			var swing := sin(t * 1.4 + L) * 0.55
			var hd := Vector2(dir * cos(swing), sin(swing))
			var tip := Vector2(cx3 + dir * L * 0.18, 0) + hd * L * 0.42 + hd * T * 0.08
			return Vector3(tip.x, tip.y, T * 0.12)
		"lizard":
			return Vector3(L * 0.5 + dir * L * 0.3, 0, T * 0.1)
		"crab":
			return Vector3(L * 0.5, 0, T * 0.14)
	return Vector3(L * 0.5 + dir * L * 0.38, 0, T * 0.13)


## A cartoon silly face looking up at you, over an animal's head: big
## googly eyes, rosy cheeks, a tongue. `a` 0..1 how far in (it pops).
static func draw_silly(ci: CanvasItem, at: Vector2, r: float, kind: String, a: float, t: float) -> void:
	if a <= 0.0:
		return
	var s := r * 1.5 * SillyFaces.pop(a)
	var ink := Color("1a1010")
	var cheek := Color(1.0, 0.55, 0.65, 0.9)
	var puff := kind == "puff"
	# cheeks first (behind the eyes)
	for side in [-1.0, 1.0]:
		var cr := s * (0.42 * (1.5 + 0.12 * sin(t * 9.0)) if puff else 0.3)
		Draw.ellipse(ci, at + Vector2(side * s * 0.82, s * 0.38), cr, cr, cheek)
	for side in [-1.0, 1.0]:
		var c := at + Vector2(side * s * 0.5, -s * 0.2)
		if kind == "wink" and side < 0.0:
			Draw.arc(ci, c + Vector2(0, s * 0.05), s * 0.32, PI * 0.15, PI * 0.85, 8, ink, maxf(2.0, s * 0.12))
			continue
		Draw.ellipse(ci, c, s * 0.42, s * 0.46, Color("fbfaf2"))
		Draw.ellipse_line(ci, c, s * 0.42, s * 0.46, ink, maxf(1.5, s * 0.07))
		var po := Vector2.ZERO
		match kind:
			"crossed":
				po = Vector2(-side * s * 0.18, s * 0.06)
			"puff":
				po = Vector2(0, -s * 0.2)
			"googly":
				po = Vector2(cos(t * 13.0 + side), sin(t * 13.0 + side)) * s * 0.2
		Draw.ellipse(ci, c + po, s * 0.19, s * 0.2, ink)
		Draw.ellipse(ci, c + po + Vector2(-s * 0.06, -s * 0.07), s * 0.06, s * 0.06, Color(1, 1, 1, 0.9))
	# brows
	for side in [-1.0, 1.0]:
		var by := -s * 0.78 - (s * 0.12 if kind == "wink" and side > 0.0 else 0.0) - (absf(sin(t * 16.0)) * s * 0.08 if kind == "googly" else 0.0)
		Draw.line(ci, at + Vector2(side * s * 0.25, by + side * s * 0.04), at + Vector2(side * s * 0.72, by - s * 0.06), ink, maxf(2.0, s * 0.12), true)
	if puff:
		Draw.ellipse(ci, at + Vector2(0, s * 0.45), s * 0.12, s * 0.12, ink)
		return
	# the tongue, wagging
	var wag := sin(t * 16.0) * s * 0.12 + (s * 0.18 if kind == "wink" else 0.0)
	var tp := at + Vector2(wag, s * 0.62)
	Draw.ellipse(ci, tp, s * 0.2, s * 0.3, Color("ff5f86"))
	Draw.line(ci, tp + Vector2(0, -s * 0.18), tp + Vector2(0, s * 0.12), Color("d23a62"), maxf(1.5, s * 0.05), true)
	Draw.arc(ci, at + Vector2(0, s * 0.42), s * 0.36, PI * 0.1, PI * 0.9, 10, ink, maxf(1.5, s * 0.08))

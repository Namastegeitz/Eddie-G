class_name FirstPersonOverlay
extends Control
## Screen-space touches for the 3D views: in first person your own paws (or
## beak) at the bottom of the screen, bobbing as you hop, and a few leaves at
## the top corners under a canopy; in both 3D views, red arrows at the
## screen edges for traffic coming at you from outside the field of view.

var sim: RunSim
var animal: Dictionary = {}
var wv3: WorldView3D             # the 3D view this sits on (its camera says what's in view)
var t := 0.0
var font: Font
var frame := 0.0                 # 0 open sky .. 1 inside a canopy zone: leaves close in at the edges


func setup(run: RunSim, animal_def: Dictionary) -> void:
	sim = run
	animal = animal_def
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = UI.font(true)


func _process(dt: float) -> void:
	if is_visible_in_tree():
		t += dt
		var inside := sim.world.lane(sim.row).covered or sim.world.lane(sim.row + 1).covered
		frame = move_toward(frame, 1.0 if inside else 0.0, dt * 1.2)
		queue_redraw()


## A few leaves in the top corners while you're under the canopy, in the
## scene's own leaf colour, swaying a little (kept small and see-through so
## the way ahead stays in full view).
func _leaf_frame(s: Vector2) -> void:
	if frame <= 0.01 or Draw.detail < 1:
		return
	var pal: Dictionary = sim.world.map.get("palette", {})
	var lane := sim.world.lane(sim.row) if sim.world.lane(sim.row).covered else sim.world.lane(sim.row + 1)
	var sc := Scenery3D.scene_def(sim.world.map, lane.scene)
	var leaf := Scenery3D.col(sc, pal, "leaf", String(pal.get("canopy", "#1e5a2a")))
	var a := frame * 0.6
	var spots := [[0.0, 0.06, 0.7], [0.0, 0.2, 0.35], [1.0, 0.08, 0.6], [1.0, 0.24, 0.3], [0.14, 0.0, 1.2], [0.86, 0.0, 1.3]]
	for i in spots.size():
		var sp: Array = spots[i]
		var side := -1.0 if float(sp[0]) < 0.5 else 1.0
		var top := float(sp[1]) == 0.0
		var base := Vector2(s.x * float(sp[0]) + (0.0 if top else side * 20.0), s.y * float(sp[1]) - (30.0 if top else 0.0))
		var sway := sin(t * 0.9 + i * 1.7) * 0.06
		var dir := Vector2(-side, float(sp[2])).normalized().rotated(sway) if not top else Vector2((0.5 - float(sp[0])) * 0.8, 1.0).normalized().rotated(sway)
		var length := (100.0 + (i % 3) * 24.0) * frame
		var c := leaf.darkened(0.35 + (i % 3) * 0.12)
		Draw.leaf(self, base, dir, length, 44.0 + (i % 2) * 12.0, Color(c, a))
		Draw.line(self, base, base + dir * length * 0.85, Color(c.darkened(0.3), a), 3.0, true)


## Movers in the next lanes that are outside the view and heading for you:
## [[side (-1/+1), lane offset, closeness 0..1], ...]
func incoming() -> Array:
	var out := []
	for k in 3:
		var l := sim.world.lane(sim.row + k)
		if l.type == "water":
			continue
		var half := 0.93 * (k + 0.8)
		for e in l.ents:
			if e.platform or not e.active(sim.vt):
				continue
			var cx := sim.world.ent_x(l, e, sim.vt) + e.length * 0.5
			var dx := cx - sim.x
			var gap := absf(dx) - e.length * 0.5
			var v := e.velocity(l.speed, sim.vt)
			var approaching := signf(v) != signf(dx) and v != 0.0
			# out of view: off the camera's picture (or, without one, beyond
			# about how wide first person sees at that row)
			var hidden := absf(dx) > half
			if wv3 != null and wv3.cam != null and wv3.is_visible_in_tree():
				hidden = not wv3._in_view(Vector3(cx - signf(dx) * e.length * 0.5, 0.3, -float(sim.row + k)))
			if approaching and hidden and gap < 4.5:
				out.append([1 if dx > 0 else -1, k, clampf(1.0 - gap / 4.5, 0.0, 1.0)])
	return out


func _draw() -> void:
	if sim == null:
		return
	var s := size
	var look: Dictionary = animal.get("look", {})
	var cols: Dictionary = look.get("colors", {})
	var prim := Color(String(cols.get("primary", "#888888")))
	var dark := prim.darkened(0.35)
	var chase := wv3 != null and wv3.mode == "chase"
	if not chase:
		_leaf_frame(s)
	var hop := sim.hop_t if sim.hopping else 0.0
	var bob := sin(hop * PI) * 22.0 + sin(t * 2.2) * 3.0
	match "chase" if chase else String(look.get("base", "mammal")):
		"chase":
			pass
		"bird":
			var bc := Color(String(cols.get("accent", "#e8a020")))
			var y := s.y + 26.0 - bob
			draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5 - 54, y), Vector2(s.x * 0.5 + 54, y), Vector2(s.x * 0.5, y - 92)]), bc)
			draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5 - 54, y), Vector2(s.x * 0.5 + 54, y), Vector2(s.x * 0.5, y - 30)]), bc.darkened(0.2))
		"snake":
			var tip := Vector2(s.x * 0.5, s.y - 60 - bob)
			if int(t * 1.5) % 2 == 0:
				draw_line(Vector2(s.x * 0.5, s.y), tip, Color("d8242a"), 8, true)
				draw_line(tip, tip + Vector2(-14, -20), Color("d8242a"), 6, true)
				draw_line(tip, tip + Vector2(14, -20), Color("d8242a"), 6, true)
		_:
			# smaller paws, lower down: a reminder of whose eyes these are
			# without covering the ground just ahead
			for side in [-1.0, 1.0]:
				var swing := (bob if side < 0 else sin(hop * PI + 0.5) * 22.0 + sin(t * 2.2 + 1.0) * 3.0)
				var c := Vector2(s.x * (0.5 + side * 0.27), s.y + 48.0 - swing)
				Draw.ellipse(self, c, 52, 68, dark)
				Draw.ellipse(self, c + Vector2(0, 4), 47, 63, prim)
				for k in 3:
					Draw.ellipse(self, c + Vector2((k - 1) * 21.0, -55), 13, 12, prim.lightened(0.08))
					Draw.ellipse(self, c + Vector2((k - 1) * 21.0, -60), 5.5, 5, dark)
	for w in incoming():
		var side2: int = w[0]
		var k2: int = w[1]
		var a: float = 0.35 + 0.65 * float(w[2])
		var y2 := s.y * (0.66 - k2 * 0.09)
		if wv3 != null and wv3.cam != null:
			# level with that row on screen
			var sp := wv3.screen_point(Vector3(sim.x, 0.3, -float(sim.row + k2))) - global_position
			if sp.y > 0.0:
				y2 = clampf(sp.y, s.y * 0.2, s.y * 0.85)
		var x := 18.0 if side2 < 0 else s.x - 18.0
		var dirx := float(-side2)
		var pts := PackedVector2Array([Vector2(x, y2), Vector2(x + dirx * 46.0, y2 - 34.0), Vector2(x + dirx * 46.0, y2 + 34.0)])
		draw_colored_polygon(pts, Color(0.95, 0.25, 0.2, a))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(1, 1, 1, a), 3.0, true)

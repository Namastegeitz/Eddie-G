class_name NeonRaceway
extends RefCounted
## Neon raceway (21 Dec 2026): the space road dressed as a neon race circuit,
## after Eddie's concept pictures: glass guard rails with neon tubes in
## changing colours, posts with lit caps, hollow-asteroid caves with crystals,
## floodlights and scaffolding, a neon sign at each cave mouth, spectator
## stations by the start, and arrow signs before sharp corners and jumps.
## The glossy deck and checkered kerbs are in road.gdshader (neon_deck).
## Everything here is looks only: collision is the track's own.

const GLASS_H := 1.1          # glass pane height over the deck
const TUBE := 0.2             # neon tube thickness on top of the glass
const SEG_M := 30.0           # metres per colour stretch of the rails
const POST_M := 10.0          # metres between rail posts
const CHUNK := 40              # path samples per rail mesh chunk (80 m)
const POST_COL := Color(0.031, 0.034, 0.047)   # posts, before the tube material's 3.2x
const ORANGE := Color(1.0, 0.42, 0.08)
const VIOLET := Color(0.72, 0.3, 1.0)


static func palette(neon: Color) -> Array[Color]:
	return [neon, ORANGE, VIOLET]


## Rail colour at sample i of a path (each side starts on its own colour).
static func rail_color(path: TrackPath, i: int, side: int, neon: Color) -> Color:
	var pal := palette(neon)
	var k := int(float(i) * path.step / SEG_M) + (0 if side > 0 else 1)
	return pal[k % pal.size()]


# ---------------------------------------------------------------- rails
## Glass panes, neon tubes and posts over every stretch that has a guard rail
## (the collision walls at the road edge, which stay as they are).
static func rails(td: TrackData, path: TrackPath, root: Node3D, prefix: String, seg_gap: Callable,
		open_side: Callable, short_ends: Callable, hw: Callable) -> void:
	var neon: Color = Themes.get_theme(td.theme).neon
	var gh := GLASS_H
	var th := GLASS_H + TUBE
	var o0 := 0.25 - TUBE * 0.5
	var o1 := 0.25 + TUBE * 0.5
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/glass_rail.gdshader")
	gm.set_shader_parameter("tint", Color(0.55, 0.85, 1.0).lerp(neon, 0.25))
	var tm := tube_material()
	# Built in chunks (CHUNK samples each) so the ones off screen are culled;
	# one mesh round the whole lap made every phone frame transform all of it.
	var glass_root := Node3D.new()
	glass_root.name = prefix + "NeonRail"
	glass_root.set_meta("neon_rail", true)
	root.add_child(glass_root)
	var tube_root := Node3D.new()
	tube_root.name = prefix + "NeonTube"
	root.add_child(tube_root)
	var segs := path.n if path.closed else path.n - 1
	var sides := {}
	for side: int in [1, -1]:
		var sx := float(side)
		# The tube: the face toward the road and the top (unshaded and seen
		# from both sides, so the back and bottom faces add nothing).
		var tube_edges: Array = [
			[Vector2(sx, gh), Vector2(sx, th), 0.0, 1.0, Vector2(o0, o0)],
			[Vector2(sx, th), Vector2(sx, th), 0.0, 1.0, Vector2(o0, o1)],
		]
		var col := func(i: int) -> Color: return rail_color(path, i, side, neon)
		var inc := func(i: int, _e: int) -> bool:
			if seg_gap.call(i) or short_ends.call(i):
				return false
			return not open_side.call(i, side)
		sides[side] = {"col": col, "inc": inc, "tube": tube_edges,
			"glass": [[Vector2(sx, 0.0), Vector2(sx, gh), 0.0, 1.0, Vector2(0.25, 0.25)]]}
	var every := maxi(1, int(POST_M / path.step))
	for c0 in range(0, segs, CHUNK):
		var c1 := mini(c0 + CHUNK, segs)
		var glass := TrackBuilder.MeshBuf.new()
		var tube := TrackBuilder.MeshBuf.new()
		for side: int in [1, -1]:
			var sd: Dictionary = sides[side]
			TrackBuilder.sweep(glass, path, sd.glass, sd.inc, sd.col, 0.25, hw, true, c0, c1)
			TrackBuilder.sweep(tube, path, sd.tube, sd.inc, sd.col, 0.25, hw, true, c0, c1)
		# Posts with lit caps every POST_M metres, in the tube's mesh.
		for i in range(c0 + posmod(-c0, every), c1, every):
			if seg_gap.call(i) or short_ends.call(i):
				continue
			for side: int in [1, -1]:
				if open_side.call(i, side):
					continue
				var base := path.pts[i] + path.rgt[i] * (float(side) * (path.wid[i] * 0.5 + 0.25))
				var bx := path.rgt[i]
				var by := path.upv[i]
				var bz := path.tan[i]
				_box_quads(tube, base + by * (GLASS_H + 0.3) * 0.5, bx * 0.1, by * (GLASS_H + 0.3) * 0.5, bz * 0.1, POST_COL)
				var cap := rail_color(path, i, side, neon).lerp(Color.WHITE, 0.35) * 0.75
				_box_quads(tube, base + by * (GLASS_H + 0.36), bx * 0.15, by * 0.06, bz * 0.15, cap)
		if not glass.empty():
			var g := TrackBuilder.mesh_node(glass_root, glass.commit(gm), "Glass%d" % c0)
			g.visibility_range_end = 300.0   # faint panes: not worth drawing far off (the tubes still show)
		if not tube.empty():
			var tmi := TrackBuilder.mesh_node(tube_root, tube.commit(tm), "Tube%d" % c0)
			tmi.visibility_range_end = 450.0   # under a pixel wide by then


## A box (5 faces, no bottom) for unshaded meshes: centre p, half-axes x, y, z.
static func _box_quads(buf: TrackBuilder.MeshBuf, p: Vector3, x: Vector3, y: Vector3, z: Vector3, c: Color) -> void:
	var n := y.normalized()
	var uv := Vector2.ZERO
	buf.quad(p + y - x - z, p + y + x - z, p + y - x + z, p + y + x + z, n, n, uv, uv, uv, uv, c, c)
	for sx: float in [-1.0, 1.0]:
		buf.quad(p + x * sx - y - z, p + x * sx + y - z, p + x * sx - y + z, p + x * sx + y + z, n, n, uv, uv, uv, uv, c, c)
		buf.quad(p + z * sx - x - y, p + z * sx - x + y, p + z * sx + x - y, p + z * sx + x + y, n, n, uv, uv, uv, uv, c, c)


## Unshaded glow that takes its colour from the vertices (bright enough to bloom).
static func tube_material(energy := 3.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(energy, energy, energy)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- scenery
const CAVE_LEN := 92.0        # metres of road inside a hollow asteroid
const CAVE_SEG := 18          # points round each ring of the cave
const GOLD := Color(1.0, 0.76, 0.25)
const SIGN_Y := 17.2          # height of a cave sign's middle over the road
## Point hazards that throw racers up or drop things from above: no cave there.
const CAVE_AVOID := ["geyser", "dropper", "flare", "laser", "eruption", "roller", "wind"]


## Everything beside and over the road: caves, stations, signs.
static func scenery(td: TrackData, parent: Node3D, theme: Dictionary) -> void:
	var neon: Color = theme.neon
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(td.id + "_neon") + td.variant
	var root := Node3D.new()
	root.name = "NeonRaceway"
	parent.add_child(root)
	var caves := cave_ranges(td)
	for r in caves:
		_cave(td, root, rng, r.x, r.y, neon)
	_stations(td, root, rng, neon, caves)
	_corner_signs(td, root, neon)
	_jump_signs(td, root, neon)


## Stretches of the main road (first sample, sample count) roofed by a hollow
## asteroid: gentle and level, clear of jumps, gaps, tunnels, shortcut
## junctions, the skyway, launch and falling hazards, the start, and of any
## other part of the track passing close by. One cave, two on long tracks.
static func cave_ranges(td: TrackData) -> Array[Vector2i]:
	if not td.has_meta("neon_caves"):
		td.set_meta("neon_caves", _find_caves(td))
	var out: Array[Vector2i] = []
	out.assign(td.get_meta("neon_caves"))
	return out


## True when main-path sample i is inside a cave (or within margin samples of one).
static func in_cave(td: TrackData, i: int, margin := 8) -> bool:
	if not td.neon_road:
		return false
	return _in_caves(td.main, i, cave_ranges(td), margin)


static func _find_caves(td: TrackData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var path := td.main
	var n := path.n
	var cnt := int(CAVE_LEN / path.step)
	var pad := 10
	if n < cnt * 4:
		return out
	var bad: Array[bool] = []
	bad.resize(n)
	bad.fill(false)
	_mark(bad, path, path.length - 70.0, path.length + 100.0)
	for i in n:
		if td.gap[i] == 1:
			_mark(bad, path, float(i) * path.step - 40.0, float(i) * path.step + 40.0)
		if absf(path.curv[i]) > 1.0 / 70.0 or path.upv[i].y < 0.93:
			bad[i] = true
	for r in td.ramps:
		_mark(bad, path, float(r.s0) - 70.0, float(r.s1) + 70.0)
	for t in td.tubes:
		_mark(bad, path, t.x - 25.0, t.y + 25.0)
	for f in td.feats:
		if String(f.get("t", "")) in CAVE_AVOID:
			_mark(bad, path, float(f.s) - 40.0, float(f.get("s1", f.s)) + 40.0)
	if td.short:
		_mark(bad, path, td.short_a - 60.0, td.short_a + 60.0)
		_mark(bad, path, td.short_b - 60.0, td.short_b + 60.0)
	if not td.skyway.is_empty():
		for key in ["from", "to"]:
			var j := path.nearest(td.skyway[key], 0, -1)
			_mark(bad, path, float(j) * path.step - 80.0, float(j) * path.step + 80.0)
	_mark_crowded(bad, td, cnt + pad * 2)
	# The straightest free window wins; a second one on long tracks, well apart.
	var best := -1
	var best_c := INF
	var second := -1
	var second_c := INF
	for i0 in n:
		var worst := 0.0
		var ok := true
		for k in range(-pad, cnt + pad):
			var i := path.wi(i0 + k)
			if bad[i]:
				ok = false
				break
			worst = maxf(worst, absf(path.curv[i]))
		if not ok:
			continue
		if worst < best_c:
			if best >= 0 and _apart(path, best, i0, 350.0):
				second = best
				second_c = best_c
			best = i0
			best_c = worst
		elif worst < second_c and best >= 0 and _apart(path, best, i0, 350.0):
			second = i0
			second_c = worst
	if best >= 0:
		out.append(Vector2i(best, cnt))
	if second >= 0 and path.length > 2200.0:
		out.append(Vector2i(second, cnt))
	return out


static func _mark(bad: Array[bool], path: TrackPath, s0: float, s1: float) -> void:
	var a := floori(s0 / path.step)
	var b := ceili(s1 / path.step)
	for k in range(a, b + 1):
		bad[path.wi(k)] = true


static func _apart(path: TrackPath, a: int, b: int, metres: float) -> bool:
	var d := absi(a - b)
	d = mini(d, path.n - d)
	return float(d) * path.step >= metres


## No cave where another part of the track (or the shortcut) passes within
## reach of the asteroid's rock.
static func _mark_crowded(bad: Array[bool], td: TrackData, near: int) -> void:
	var path := td.main
	var cell := 60.0
	var grid := {}
	for j in path.n:
		var key := Vector2i(floori(path.pts[j].x / cell), floori(path.pts[j].z / cell))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(j)
	var others: Array[Vector3] = []
	if td.short:
		for j in td.short.n:
			others.append(td.short.pts[j])
	for i in path.n:
		if bad[i]:
			continue
		var p := path.pts[i]
		var c := Vector2i(floori(p.x / cell), floori(p.z / cell))
		var crowded := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for j: int in grid.get(c + Vector2i(dx, dz), []):
					var d := absi(i - j)
					d = mini(d, path.n - d)
					if d > near and p.distance_to(path.pts[j]) < 58.0:
						crowded = true
						break
				if crowded:
					break
			if crowded:
				break
		if not crowded:
			for q in others:
				if p.distance_to(q) < path.wid[i] * 0.5 + 45.0:
					crowded = true
					break
		if crowded:
			bad[i] = true


## A hollow asteroid over the road: lumpy rock inside and out, glowing
## crystals on its walls, gantries with floodlights, walkways with hazard
## strips, and a neon sign with arrows and chequered flags at the way in.
static func _cave(td: TrackData, root: Node3D, rng: RandomNumberGenerator, i0: int, cnt: int, neon: Color) -> void:
	var path := td.main
	var cave := Node3D.new()
	cave.name = "Cave%d" % root.get_child_count()
	cave.set_meta("from", i0)
	cave.set_meta("count", cnt)
	root.add_child(cave)
	var noise := FastNoiseLite.new()
	noise.seed = 11 + i0
	noise.frequency = 0.07
	var seg := CAVE_SEG
	var inner: Array[PackedVector3Array] = []
	var outer: Array[PackedVector3Array] = []
	var shade: Array[PackedFloat32Array] = []
	for k in cnt + 1:
		var i := path.wi(i0 + k)
		var t := float(k) / float(cnt)
		var hw := path.wid[i] * 0.5
		var c := path.pts[i] + path.upv[i] * 2.0
		var mouth := 1.0 + 0.14 * pow(absf(t * 2.0 - 1.0), 6.0)
		var ri := PackedVector3Array()
		var ro := PackedVector3Array()
		var sh := PackedFloat32Array()
		for e in seg:
			var th := TAU * float(e) / float(seg)
			var dx := cos(th)
			var dy := sin(th)
			var rx := (hw + 8.5) * mouth
			var ry := (12.0 if dy > 0.0 else 7.0) * mouth
			var dir := path.rgt[i] * dx * rx + path.upv[i] * dy * ry
			var pn := c + dir
			var unit := dir.normalized()
			var d := noise.get_noise_3dv(pn) * 3.6 + noise.get_noise_3dv(pn * 3.1) * 0.9
			ri.append(pn + unit * maxf(d, -1.0))
			var bulge := 16.0 + 14.0 * sin(PI * t)
			ro.append(pn + unit * (bulge + noise.get_noise_3dv(pn * 0.5 + Vector3(40, 0, 0)) * 8.0))
			sh.append(clampf(0.42 + 0.3 * d / 3.6 - 0.12 * maxf(-dy, 0.0), 0.2, 0.75))
		inner.append(ri)
		outer.append(ro)
		shade.append(sh)
	# Crystal clusters on the walls and roof (never under the road), chosen
	# first so the rock round them can glow in their colour.
	var pal: Array[Color] = [VIOLET, neon, GOLD]
	var clusters: Array[Vector3i] = []   # x = ring, y = edge, z = colour
	for c in 34:
		var k := rng.randi_range(3, cnt - 3)
		var e := rng.randi_range(0, seg - 1)
		if sin(TAU * float(e) / float(seg)) < -0.3:
			continue
		clusters.append(Vector3i(k, e, rng.randi_range(0, 2)))
	# The inside is out of the sun: its light is baked into the vertex colour
	# (halved; rock.gdshader doubles it) and shown as emission: warm pools
	# under each gantry's floodlights, crystal glow round every cluster.
	var every := int(20.0 / path.step)
	var light: Array[PackedColorArray] = []
	for k in cnt + 1:
		var row := PackedColorArray()
		var dk := posmod(k - every / 2, every)
		dk = mini(dk, every - dk)
		var pool := exp(-pow(float(dk) * path.step / 7.0, 2.0))
		for e in seg:
			var dy := sin(TAU * float(e) / float(seg))
			var l := Color(1.0, 0.8, 0.62) * (0.3 + 0.42 * pool) * (shade[k][e] / 0.45)
			if dy < -0.2:
				l *= 0.55
			for cl in clusters:
				var d := inner[k][e].distance_to(inner[cl.x][cl.y])
				if d < 9.0:
					l += pal[cl.z] * 1.5 * exp(-pow(d / 4.8, 2.0))
			row.append(Color(minf(l.r * 0.5, 1.0), minf(l.g * 0.5, 1.0), minf(l.b * 0.5, 1.0), 1.0))
		light.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in cnt + 1:
		for e in seg:
			st.set_color(light[k][e])
			st.add_vertex(inner[k][e])
	for k in cnt + 1:
		for e in seg:
			st.set_color(Color(1, 1, 1, 0))
			st.add_vertex(outer[k][e])
	var base_out := (cnt + 1) * seg
	for k in cnt:
		for e in seg:
			var e1 := (e + 1) % seg
			# Inner walls face in, outer rock faces out (see MeshBuf.quad's winding).
			_quad(st, k * seg + e, k * seg + e1, (k + 1) * seg + e, (k + 1) * seg + e1)
			_quad(st, base_out + k * seg + e1, base_out + k * seg + e, base_out + (k + 1) * seg + e1, base_out + (k + 1) * seg + e)
	for e in seg:
		var e1 := (e + 1) % seg
		# The asteroid's faces round the way in (toward the racers) and out.
		_quad(st, e1, e, base_out + e1, base_out + e)
		_quad(st, cnt * seg + e, cnt * seg + e1, base_out + cnt * seg + e, base_out + cnt * seg + e1)
	st.generate_normals()
	var rock := MeshInstance3D.new()
	rock.name = "CaveRock"
	rock.mesh = st.commit()
	var rm := TrackDecor.rock_mat(Color(0.42, 0.34, 0.29), 0.45)
	rm.set_shader_parameter("use_vcol", 1.0)
	# The baked light carries the cave's look; the rock's fine strata only on High and up
	# (the inside of a cave fills the whole screen).
	if int(Gfx.q().detail) < 2:
		rm.set_shader_parameter("detail", 0.0)
	rock.material_override = rm
	cave.add_child(rock)
	var tfs: Array = [[], [], []]
	for cl in clusters:
		var k := cl.x
		var i := path.wi(i0 + k)
		var base: Vector3 = inner[k][cl.y]
		var centre := path.pts[i] + path.upv[i] * 2.0
		var nrm := (centre - base).normalized()
		var kind := cl.z
		for m in rng.randi_range(3, 5):
			var axis := nrm.cross(Vector3.UP)
			if axis.length() < 0.1:
				axis = nrm.cross(Vector3.RIGHT)
			var tilt := Basis(axis.normalized(), rng.randf_range(-0.6, 0.6))
			var dir := (tilt * nrm).rotated(nrm, rng.randf() * TAU).normalized()
			var ln := rng.randf_range(1.6, 4.2)
			var w := rng.randf_range(0.5, 1.15)
			var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
			var z := x.cross(dir).normalized()
			var foot := base + (x * rng.randf_range(-0.9, 0.9) + z * rng.randf_range(-0.9, 0.9)) - nrm * 0.3
			(tfs[kind] as Array).append(Transform3D(Basis(x * w, dir * ln, z * w), foot + dir * ln * 0.5))
	var prism := CylinderMesh.new()
	prism.top_radius = 0.0
	prism.bottom_radius = 0.5
	prism.height = 1.0
	prism.radial_segments = 6
	prism.rings = 1
	for kind in 3:
		var arr: Array[Transform3D] = []
		arr.assign(tfs[kind])
		var cm := StandardMaterial3D.new()
		cm.albedo_color = pal[kind].lerp(Color.WHITE, 0.25)
		cm.metallic = 0.2
		cm.roughness = 0.08
		cm.emission_enabled = true
		cm.emission = pal[kind]
		cm.emission_energy_multiplier = 1.8
		TrackDecor._multimesh(cave, prism, arr, cm, "CaveCrystals%d" % kind)
	_stalactites(td, cave, rng, i0, cnt, inner, light, rm)
	_gantries(td, cave, i0, cnt)
	_cave_sign(td, cave, i0, inner[0], neon)


## Rock spikes hanging from the roof, lit like the rock round them.
static func _stalactites(td: TrackData, cave: Node3D, rng: RandomNumberGenerator, i0: int, cnt: int,
		inner: Array[PackedVector3Array], light: Array[PackedColorArray], mat: Material) -> void:
	var path := td.main
	var seg := CAVE_SEG
	var tfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	for n in 34:
		var k := rng.randi_range(2, cnt - 2)
		var e := rng.randi_range(0, seg - 1)
		if sin(TAU * float(e) / float(seg)) < 0.45:
			continue
		var i := path.wi(i0 + k)
		var base: Vector3 = inner[k][e]
		var centre := path.pts[i] + path.upv[i] * 2.0
		var dir := (centre - base).normalized().lerp(-path.upv[i], 0.6).normalized()
		var ln := rng.randf_range(1.6, 4.2)
		var w := rng.randf_range(0.5, 1.3)
		var x := dir.cross(path.tan[i]).normalized()
		var z := x.cross(dir).normalized()
		tfs.append(Transform3D(Basis(x * w, -dir * ln, z * w), base + dir * (ln * 0.5 - 0.4)))
		cols.append(light[k][e])
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 7
	cone.rings = 2
	TrackDecor._multimesh(cave, cone, tfs, mat, "Stalactites", cols)


static func _quad(st: SurfaceTool, a0: int, b0: int, a1: int, b1: int) -> void:
	st.add_index(a0)
	st.add_index(a1)
	st.add_index(b0)
	st.add_index(b0)
	st.add_index(a1)
	st.add_index(b1)


## Steel gantries across the road every 20 m inside a cave: posts on both
## sides, a beam overhead with two floodlights and their light shafts, and a
## walkway along each wall with a yellow hazard strip.
static func _gantries(td: TrackData, cave: Node3D, i0: int, cnt: int) -> void:
	var path := td.main
	var steel: Array[Transform3D] = []
	var hazard: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var shafts: Array[Transform3D] = []
	var every := int(20.0 / path.step)
	var beam_y := 8.6
	for k in range(every / 2, cnt, every):
		var i := path.wi(i0 + k)
		var hw := path.wid[i] * 0.5
		var b := Basis(path.rgt[i], path.upv[i], -path.tan[i])
		var p := path.pts[i]
		var u := path.upv[i]
		var r := path.rgt[i]
		for sx: float in [-1.0, 1.0]:
			var x := sx * (hw + 3.6)
			steel.append(Transform3D(TrackBuilder.sb(b, Vector3(0.4, 15.0, 0.4)), p + r * x + u * 1.0))
			# Walkway to the next gantry along this wall.
			var j := path.wi(i + every)
			if k + every < cnt:
				var a := p + r * (sx * (hw + 4.3)) + u * 7.0
				var c := path.pts[j] + path.rgt[j] * (sx * (path.wid[j] * 0.5 + 4.3)) + path.upv[j] * 7.0
				var fwd := c - a
				var wb := Basis(r, u, fwd.normalized())
				steel.append(Transform3D(TrackBuilder.sb(wb, Vector3(1.6, 0.18, fwd.length())), (a + c) * 0.5))
				hazard.append(Transform3D(TrackBuilder.sb(wb, Vector3(0.12, 0.2, fwd.length())), (a + c) * 0.5 - r * sx * 0.8 + u * 0.05))
		steel.append(Transform3D(TrackBuilder.sb(b, Vector3(hw * 2.0 + 7.6, 0.5, 0.5)), p + u * beam_y))
		for lx: float in [-0.45, 0.45]:
			var lp := p + r * (lx * hw * 2.0) + u * (beam_y - 0.45)
			lamps.append(Transform3D(TrackBuilder.sb(b, Vector3(1.1, 0.3, 0.7)), lp))
			shafts.append(Transform3D(b, lp - u * 3.9))
	var box := BoxMesh.new()
	TrackDecor._multimesh(cave, box, steel, TrackBuilder.flat(Color(0.46, 0.25, 0.15), 0.3, 0.6, 0.45), "Gantries")
	TrackDecor._multimesh(cave, box, hazard, TrackBuilder.glow(Color(1.0, 0.78, 0.1), 1.6), "HazardStrips")
	TrackDecor._multimesh(cave, box, lamps, TrackBuilder.glow(Color(1.0, 0.93, 0.78), 3.0), "Floodlights")
	var cone := CylinderMesh.new()
	cone.top_radius = 0.4
	cone.bottom_radius = 2.8
	cone.height = 7.6
	cone.radial_segments = 12
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/beam.gdshader")
	sm.set_shader_parameter("color", Color(1.0, 0.9, 0.7))
	sm.set_shader_parameter("power", 0.16)
	sm.set_shader_parameter("flow", 0.0)
	sm.set_shader_parameter("bands", 0.0)
	sm.set_shader_parameter("fade", 1.0)
	if int(Gfx.q().detail) > 1:   # see-through cones over the whole view: High and up
		TrackDecor._multimesh(cave, cone, shafts, sm, "LightShafts")


## The neon sign over a cave's way in: the world's name in neon on a dark
## board with a double neon frame, arrows on both sides pointing in, and
## chequered flags on top. (Our own sign: no other game's name or logo.)
static func _cave_sign(td: TrackData, cave: Node3D, i0: int, mouth: PackedVector3Array, neon: Color) -> void:
	var path := td.main
	var i := path.wi(i0)
	var hw := path.wid[i] * 0.5
	var sign := Node3D.new()
	sign.name = "CaveSign"
	sign.transform = Transform3D(Basis(path.rgt[i], path.upv[i], -path.tan[i]), path.pts[i] - path.tan[i] * 2.5)
	cave.add_child(sign)
	var label := Label3D.new()
	label.text = sign_text(td)
	label.font_size = 80          # smaller glyph texture; pixel_size keeps the size
	label.pixel_size = 0.0275
	label.outline_size = 13
	label.modulate = Color(ORANGE.r * 2.2, ORANGE.g * 2.2, ORANGE.b * 2.2)
	label.outline_modulate = Color(0.9, 0.15, 0.6)
	label.position = Vector3(0, SIGN_Y, 0.35)
	label.no_depth_test = false
	sign.add_child(label)
	var width := clampf(float(label.text.length()) * 1.45 + 4.0, 10.0, hw * 2.0 + 12.0)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 3.6, 0.4)
	board.mesh = bm
	board.material_override = TrackBuilder.flat(Color(0.04, 0.03, 0.09), 0.0, 0.6, 0.4)
	board.position = Vector3(0, SIGN_Y, 0)
	sign.add_child(board)
	var frames: Array[Transform3D] = []
	var frames2: Array[Transform3D] = []
	for f in 2:
		var pad := 0.0 if f == 0 else 0.45
		var wf := width - pad * 2.0
		var hf := 3.6 - pad * 2.0
		var arr := frames if f == 0 else frames2
		arr.append(Transform3D(Basis().scaled(Vector3(wf, 0.16, 0.16)), Vector3(0, SIGN_Y + hf * 0.5, 0.25)))
		arr.append(Transform3D(Basis().scaled(Vector3(wf, 0.16, 0.16)), Vector3(0, SIGN_Y - hf * 0.5, 0.25)))
		arr.append(Transform3D(Basis().scaled(Vector3(0.16, hf, 0.16)), Vector3(-wf * 0.5, SIGN_Y, 0.25)))
		arr.append(Transform3D(Basis().scaled(Vector3(0.16, hf, 0.16)), Vector3(wf * 0.5, SIGN_Y, 0.25)))
	var box := BoxMesh.new()
	TrackDecor._multimesh(sign, box, frames, TrackBuilder.glow(neon, 3.0), "SignFrame")
	TrackDecor._multimesh(sign, box, frames2, TrackBuilder.glow(VIOLET, 2.6), "SignFrameInner")
	# Arrows on the asteroid's face, pointing in from both sides.
	var arrows := arrow_material(ORANGE)
	var arrows2 := arrow_material(neon)
	for sx: float in [-1.0, 1.0]:
		for a in 3:
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(4.6, 1.5)
			q.mesh = qm
			q.material_override = arrows if a % 2 == 0 else arrows2
			# The texture points right; the right-hand arrows are mirrored.
			var tilt := Basis(Vector3(0, 0, 1), deg_to_rad(-22.0))
			q.basis = tilt.scaled(Vector3(-sx, 1, 1)) if sx > 0.0 else tilt
			q.position = Vector3(sx * (hw + 11.0 + float(a) * 1.4), 2.5 + float(a) * 3.2, 0.6)
			sign.add_child(q)
	# Chequered flags at the board's top corners, leaning out.
	var flag_mat := checker_material()
	for sx: float in [-1.0, 1.0]:
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.07
		pm.bottom_radius = 0.07
		pm.height = 4.0
		pole.mesh = pm
		pole.material_override = TrackBuilder.flat(Color(0.75, 0.78, 0.85), 0.0, 0.9, 0.2)
		var lean := Basis(Vector3(0, 0, 1), -sx * 0.35)
		pole.basis = lean
		pole.position = Vector3(sx * (width * 0.5 - 0.3), SIGN_Y + 3.7, 0.1)
		sign.add_child(pole)
		var flag := MeshInstance3D.new()
		var fm := QuadMesh.new()
		fm.size = Vector2(2.4, 1.6)
		flag.mesh = fm
		flag.material_override = flag_mat
		flag.basis = lean
		flag.position = pole.position + lean * Vector3(sx * 1.25, 1.1, 0.0)
		sign.add_child(flag)


## The words on a cave's sign: the track's own name (after the world's name).
static func sign_text(td: TrackData) -> String:
	var nm := td.name
	var colon := nm.find(":")
	if colon >= 0:
		nm = nm.substr(colon + 1).strip_edges()
	return nm.to_upper()


static var _arrow_tex: ImageTexture = null
static var _checker_tex: ImageTexture = null


## Three bright chevrons pointing right on a dark board (tinted by the material).
static func arrow_texture() -> ImageTexture:
	if _arrow_tex:
		return _arrow_tex
	var w := 192
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var fy := absf(float(y) - h * 0.5) / (h * 0.5)
			var on := false
			for c in 3:
				var cx := float(x) - (28.0 + float(c) * 56.0)
				var d := cx + fy * 26.0
				if d > 0.0 and d < 18.0 and fy < 0.86:
					on = true
			var edge := x < 3 or y < 3 or x >= w - 3 or y >= h - 3
			if on:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif edge:
				img.set_pixel(x, y, Color(0.8, 0.8, 0.8, 1))
			else:
				img.set_pixel(x, y, Color(0.06, 0.05, 0.1, 0.92))
	img.generate_mipmaps()
	_arrow_tex = ImageTexture.create_from_image(img)
	return _arrow_tex


static func arrow_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = arrow_texture()
	m.albedo_color = Color(c.r * 2.4, c.g * 2.4, c.b * 2.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func checker_material() -> StandardMaterial3D:
	if not _checker_tex:
		var img := Image.create(8, 6, false, Image.FORMAT_RGB8)
		for y in 6:
			for x in 8:
				img.set_pixel(x, y, Color(0.95, 0.95, 0.97) if (x + y) % 2 == 0 else Color(0.04, 0.04, 0.06))
		_checker_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _checker_tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission_texture = _checker_tex
	m.emission_energy_multiplier = 0.35
	return m


## Two spectator stations near the start: saucer-shaped decks on tall
## stalks, tiered stands packed with a cheering crowd facing the road, a
## control tower with a lit window band, glowing rims.
static func _stations(td: TrackData, root: Node3D, rng: RandomNumberGenerator, neon: Color, caves: Array[Vector2i]) -> void:
	var path := td.main
	var L := path.length
	var spots := [[55.0, 1.0], [L - 65.0, -1.0], [130.0, -1.0], [L - 150.0, 1.0], [210.0, 1.0],
		[L - 230.0, -1.0], [300.0, -1.0], [L - 320.0, 1.0], [400.0, 1.0], [L - 420.0, -1.0]]
	var placed: Array[Vector3] = []
	for sp in spots:
		if placed.size() >= 2:
			break
		var i := path.index_at(float(sp[0]))
		if _in_caves(path, i, caves, 45):
			continue
		var hw := path.wid[i] * 0.5
		var done := false
		for side: float in [float(sp[1]), -float(sp[1])]:
			for lat: float in [30.0, 42.0]:
				var pos := path.pts[i] + path.rgt[i] * side * (hw + lat) + Vector3.UP * 2.0
				if not TrackDecor._clear(td, pos, hw + 18.0):
					continue
				if not placed.is_empty() and placed[0].distance_to(pos) < 80.0:
					continue
				var face := path.pts[i] - pos
				face.y = 0.0
				_station(root, pos, face.normalized(), rng, neon)
				placed.append(pos)
				done = true
				break
			if done:
				break


static func _in_caves(path: TrackPath, i: int, caves: Array[Vector2i], margin: int) -> bool:
	for c in caves:
		var d := posmod(i - c.x + margin, path.n)
		if d <= c.y + margin * 2:
			return true
	return false


static func _station(root: Node3D, pos: Vector3, face: Vector3, rng: RandomNumberGenerator, neon: Color) -> void:
	var st := Node3D.new()
	st.name = "Station%d" % root.get_child_count()
	var z := -face
	var x := Vector3.UP.cross(z).normalized()
	st.transform = Transform3D(Basis(x, Vector3.UP, z), pos)
	root.add_child(st)
	var metal := TrackBuilder.flat(Color(0.17, 0.18, 0.23), 0.0, 0.85, 0.3)
	var light := TrackBuilder.flat(Color(0.62, 0.65, 0.72), 0.0, 0.8, 0.25)
	_part(st, _cyl(12.0, 12.0, 1.0, 40), metal, Vector3.ZERO)
	_part(st, _cyl(12.0, 2.5, 6.0, 40), metal, Vector3(0, -3.5, 0))
	_part(st, _cyl(1.0, 1.4, 50.0, 10), metal, Vector3(0, -31.0, 0))
	_part(st, _torus(11.8, 12.4), TrackBuilder.glow(neon, 2.6), Vector3(0, 0.45, 0))
	_part(st, _torus(8.6, 9.0), TrackBuilder.glow(ORANGE, 2.4), Vector3(0, -2.4, 0))
	_part(st, _torus(11.35, 11.5), light, Vector3(0, 1.35, 0))
	# Control tower and dome at the back, away from the road.
	_part(st, _cyl(2.6, 3.0, 9.0, 20), light, Vector3(0, 5.0, 7.0))
	_part(st, _cyl(2.66, 2.66, 0.7, 20), TrackBuilder.glow(neon.lerp(Color.WHITE, 0.4), 2.0), Vector3(0, 7.4, 7.0))
	_part(st, _cyl(0.08, 0.08, 4.0, 6), light, Vector3(0, 11.5, 7.0))
	var tip := SphereMesh.new()
	tip.radius = 0.25
	tip.height = 0.5
	_part(st, tip, TrackBuilder.glow(Color(1.0, 0.25, 0.3), 3.0), Vector3(0, 13.5, 7.0))
	var dome := SphereMesh.new()
	dome.radius = 4.2
	dome.height = 4.2
	dome.is_hemisphere = true
	_part(st, dome, Gfx.glass(Color(0.5, 0.8, 1.0)), Vector3(0, 0.5, 7.0))
	# Tiered stands and the crowd, facing the road (local -Z).
	var steps: Array[Transform3D] = []
	var bodies: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var body_c: Array[Color] = []
	var head_c: Array[Color] = []
	var thin := float(Gfx.q().decor) < 1.0
	var shirts := [Color(1.0, 0.35, 0.3), Color(0.3, 0.75, 1.0), Color(1.0, 0.8, 0.2), Color(0.6, 0.4, 1.0),
		Color(0.3, 0.95, 0.5), Color(1.0, 0.45, 0.85), Color(0.95, 0.95, 0.98), Color(1.0, 0.55, 0.15)]
	var skins := [Color(0.45, 0.85, 0.45), Color(0.65, 0.5, 0.95), Color(0.95, 0.75, 0.6), Color(0.55, 0.85, 0.95), Color(0.75, 0.55, 0.4)]
	for row in 3:
		var rad := 10.4 - float(row) * 1.5
		var y := 0.5 + float(row) * 0.55
		var arc := deg_to_rad(68.0)
		var count := int(rad * arc * 2.0 / 0.75)
		for k in count:
			var a := -arc + 2.0 * arc * (float(k) + 0.5) / float(count)
			var dir := Vector3(sin(a), 0.0, -cos(a))
			var p := dir * rad
			if k % 2 == 0:
				var b := Basis(Vector3.UP, -a)
				steps.append(Transform3D(TrackBuilder.sb(b, Vector3(1.6, 0.55, 1.4)), p + Vector3(0, y - 0.3, 0)))
			if rng.randf() < 0.12:
				continue   # a few empty seats
			if thin and k % 2 == 1:
				continue   # Low halves scenery, the crowd included
			var hop := rng.randf_range(0.0, 0.25)
			bodies.append(Transform3D(Basis().scaled(Vector3(1, rng.randf_range(0.85, 1.1), 1)), p + Vector3(0, y + 0.55 + hop, 0)))
			heads.append(Transform3D(Basis(), p + Vector3(0, y + 1.32 + hop, 0)))
			body_c.append(shirts[rng.randi_range(0, shirts.size() - 1)])
			head_c.append(skins[rng.randi_range(0, skins.size() - 1)])
	var box := BoxMesh.new()
	TrackDecor._multimesh(st, box, steps, metal, "Stands")
	var cap := CapsuleMesh.new()
	cap.radius = 0.26
	cap.height = 1.0
	cap.radial_segments = 6
	cap.rings = 1
	var hm := SphereMesh.new()
	hm.radius = 0.24
	hm.height = 0.44
	hm.radial_segments = 8
	hm.rings = 4
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.roughness = 0.7
	TrackDecor._multimesh(st, cap, bodies, cm, "Crowd", body_c)
	TrackDecor._multimesh(st, hm, heads, cm, "CrowdHeads", head_c)
	# Not drawn from far away: the crowd and stands are specks past ~260 m,
	# the whole station past ~520 m.
	for g in st.get_children():
		if g is GeometryInstance3D:
			var far := 260.0 if String(g.name) in ["Crowd", "CrowdHeads", "Stands"] else 520.0
			(g as GeometryInstance3D).visibility_range_end = far
			(g as GeometryInstance3D).visibility_range_end_margin = 20.0


static func _cyl(top: float, bottom: float, h: float, segs: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


static func _torus(r0: float, r1: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r0
	m.outer_radius = r1
	m.rings = 48
	m.ring_segments = 6
	return m


static func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Chevron boards on the guard rail at the outside of every sharp corner,
## facing the racers and pointing the way round (orange and the track's neon
## in turn).
static func _corner_signs(td: TrackData, root: Node3D, neon: Color) -> void:
	var path := td.main
	var thr := 1.0 / 50.0
	var boards: Array = [[], []]
	var backs: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var in_turn := false
	var last := -100000
	var n_signs := 0
	for i in path.n:
		var c := path.curv[i]
		if absf(c) < thr * 0.6:
			in_turn = false
			continue
		if absf(c) <= thr or in_turn:
			continue
		in_turn = true
		var j := path.wi(i + 4)
		if (i - last) * path.step < 70.0 or td.gap[j] == 1 or td.gap[i] == 1:
			continue
		var side := -1 if c > 0.0 else 1   # outside of the turn
		var open := td.open_r if side > 0 else td.open_l
		if open[j] == 1:
			continue
		last = i
		var hw := path.wid[j] * 0.5
		var a := path.wi(i - 8)
		var fwd := path.tan[a]
		var up := path.upv[j]
		var rgt := fwd.cross(up).normalized()
		var b := Basis(rgt, up, -fwd)
		var at := path.pts[j] + path.rgt[j] * float(side) * (hw + 0.55)
		# The chevrons point the way the road turns (texture points right).
		var mirror := 1.0 if c > 0.0 else -1.0
		var mid := at + up * (GLASS_H + 1.35)
		(boards[n_signs % 2] as Array).append(Transform3D(TrackBuilder.sb(b, Vector3(5.2 * mirror, 1.5, 1.0)), mid + fwd * -0.02))
		backs.append(Transform3D(TrackBuilder.sb(b, Vector3(5.4, 1.7, 0.12)), mid + fwd * 0.1))
		for px: float in [-2.0, 2.0]:
			posts.append(Transform3D(TrackBuilder.sb(b, Vector3(0.14, GLASS_H + 0.6, 0.14)), at + rgt * px + up * (GLASS_H + 0.6) * 0.5 + fwd * 0.12))
		n_signs += 1
	var quad := QuadMesh.new()
	var mats := [arrow_material(ORANGE), arrow_material(neon)]
	for k in 2:
		var arr: Array[Transform3D] = []
		arr.assign(boards[k])
		TrackDecor._multimesh(root, quad, arr, mats[k], "CornerArrows%d" % k)
	var box := BoxMesh.new()
	TrackDecor._multimesh(root, box, backs, TrackBuilder.flat(Color(0.05, 0.05, 0.08), 0.0, 0.5, 0.5), "CornerBoards")
	TrackDecor._multimesh(root, box, posts, TrackBuilder.flat(Color(0.2, 0.21, 0.25), 0.0, 0.85, 0.35), "CornerPosts")


## A "JUMP AHEAD" board on the rail before every jump.
static func _jump_signs(td: TrackData, root: Node3D, neon: Color) -> void:
	var path := td.main
	for r in td.ramps:
		var i := path.index_at(float(r.s0) - 45.0)
		var side := 1
		if td.open_r[i] == 1 or td.gap[i] == 1:
			side = -1
			if td.open_l[i] == 1 or td.gap[i] == 1:
				continue
		var hw := path.wid[i] * 0.5
		var sign := Node3D.new()
		sign.name = "JumpSign%d" % root.get_child_count()
		sign.transform = Transform3D(Basis(path.rgt[i], path.upv[i], -path.tan[i]),
			path.pts[i] + path.rgt[i] * float(side) * (hw + 0.55) + path.upv[i] * (GLASS_H + 1.5))
		root.add_child(sign)
		_part(sign, _box(Vector3(5.6, 1.9, 0.14)), TrackBuilder.flat(Color(0.05, 0.04, 0.09), 0.0, 0.5, 0.5), Vector3(0, 0, -0.1))
		var frame: Array[Transform3D] = [
			Transform3D(Basis().scaled(Vector3(5.6, 0.12, 0.12)), Vector3(0, 0.95, 0)),
			Transform3D(Basis().scaled(Vector3(5.6, 0.12, 0.12)), Vector3(0, -0.95, 0)),
			Transform3D(Basis().scaled(Vector3(0.12, 1.9, 0.12)), Vector3(-2.8, 0, 0)),
			Transform3D(Basis().scaled(Vector3(0.12, 1.9, 0.12)), Vector3(2.8, 0, 0)),
		]
		TrackDecor._multimesh(sign, BoxMesh.new(), frame, TrackBuilder.glow(neon, 2.8), "Frame")
		for px: float in [-2.2, 2.2]:
			_part(sign, _box(Vector3(0.14, GLASS_H + 0.6, 0.14)), TrackBuilder.flat(Color(0.2, 0.21, 0.25), 0.0, 0.85, 0.35), Vector3(px, -(GLASS_H + 0.6) * 0.5 - 0.6, -0.15))
		var label := Label3D.new()
		label.text = "JUMP AHEAD"
		label.font_size = 72
		label.pixel_size = 0.016
		label.outline_size = 10
		label.modulate = Color(GOLD.r * 2.0, GOLD.g * 2.0, GOLD.b * 2.0)
		label.outline_modulate = Color(0.6, 0.15, 0.05)
		label.position = Vector3(0, 0, 0.05)
		sign.add_child(label)


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

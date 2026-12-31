class_name CritterBodies
## Run 4 phase 4: the room animals' bodies (critter-motion skill). Each is
## ONE skinned mesh with ONE material: colour lives in the vertex colours,
## the material's grain sits on UVs baked from the rest pose (wrapped round
## the body, box-projected on small parts), so nothing swims as it bends.
## Control pivots are built under a temporary Frame, turned into bones by
## CreatureMesh, then freed; the skeleton keeps a name -> bone map in its
## "bones" metadata for the plan scripts.
##
## Coordinates: forward is -Z, up is +Y (the surface's normal), 1 unit is
## about 2.5 cm. Eyes, toes and markings are drawn 10-20% over life size so
## they read on a phone.

const MAT := "res://assets/materials/"


static func build(v: Node3D, id: String) -> MeshInstance3D:
	match id:
		"kettle_gecko":
			return _gecko(v)
		"crumbwhip":
			return _crumbwhip(v)
		"lampmoth":
			return _lampmoth(v)
		"tasselfish":
			return _tasselfish(v)
		"mossback_toad":
			return _toad(v)
		"teacup_wren":
			return _wren(v)
	return null


# --- Shared helpers ----------------------------------------------------------

static func _frame_of(v: Node3D) -> Node3D:
	var f := Node3D.new()
	f.name = "Frame"
	v.add_child(f)
	return f


## A control pivot under `parent`, placed at `at` in the Visual's space.
static func _pv(v: Node3D, parent: Node3D, n: String, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	parent.add_child(p)
	p.position = BugBodies._vx(parent, v).affine_inverse() * at
	return p


static func _pivots(frame: Node3D) -> Array:
	var out: Array = []
	for n in frame.find_children("*", "Node3D", true, false):
		out.append(n)
	return out


## Finishes the mesh: bounds that cover the widest pose, the bone map, and
## the temporary pivots freed.
static func _finish(cm: CreatureMesh, v: Node3D, frame: Node3D, aabb: AABB, extra: Dictionary = {}) -> MeshInstance3D:
	var body := cm.finish("Body", aabb)
	body.set_meta(&"vertices", cm.vertex_count)
	var sk := body.get_parent() as Skeleton3D
	sk.remove_meta(&"pivots")
	var map := {}
	for p: Node3D in cm.pivots:
		if p != v:
			map[String(p.name)] = cm.bone(p)
	sk.set_meta(&"bones", map)
	for k: String in extra.keys():
		sk.set_meta(StringName(k), extra[k])
	v.remove_child(frame)
	frame.free()
	return body


## Rows [z, half-width, half-height, centre height] -> the section at `z`.
static func _prof(tab: Array, z: float) -> Vector3:
	for i in tab.size() - 1:
		var a: Array = tab[i]
		var b: Array = tab[i + 1]
		if z <= float(b[0]):
			var t := clampf((z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			return Vector3(lerpf(float(a[1]), float(b[1]), t), lerpf(float(a[2]), float(b[2]), t), lerpf(float(a[3]), float(b[3]), t))
	var l: Array = tab[tab.size() - 1]
	return Vector3(float(l[1]), float(l[2]), float(l[3]))


## A body tube along Z from a profile table: [points, radii].
static func _sweep_z(tab: Array, z0: float, z1: float, step: float, x_of: Callable = Callable()) -> Array:
	var pts: Array = []
	var rads: Array = []
	var n := maxi(int(ceil((z1 - z0) / step)), 2)
	for i in n + 1:
		var z := lerpf(z0, z1, float(i) / n)
		var pr := _prof(tab, z)
		var x := float(x_of.call(z)) if x_of.is_valid() else 0.0
		pts.append(Vector3(x, pr.z, z))
		rads.append(Vector2(pr.x, pr.y))
	return [pts, rads]


## Where `p` falls along a -> b (0 at a, 1 at b).
static func _seg_t(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	return (p - a).dot(ab) / maxf(ab.length_squared(), 0.000001)


static func _blend(a: int, b: int, wb: float) -> Array:
	return [PackedInt32Array([a, b, 0, 0]), PackedFloat32Array([1.0 - wb, wb, 0.0, 0.0])]


## A smooth limb from `a` to `b` (Visual space) whose far end blends into
## bone `b_bone` (and near end out of `a_bone`), so joints bend without a gap.
static func _limb(cm: CreatureMesh, s: int, pivot: Node3D, a: Vector3, b: Vector3, ra: float, rb: float,
		a_bone: int, b_bone: int, t0: float, t1: float, col: Variant, seg: int = 8) -> void:
	var opts := {"uv": "box", "shade": 0.2, "weights_fn": func(p: Vector3) -> Array:
		return _blend(a_bone, b_bone, smoothstep(t0, t1, _seg_t(p, a, b)))}
	if col is Callable:
		opts["color_fn"] = col
	cm.part_v(s, SmoothMesh.limb(ra, rb, a.distance_to(b), seg, 2), pivot, SmoothMesh.between(a, b),
		col if col is Color else Color.WHITE, opts)


## An eye at `at` looking along `axis`: dark edge, iris, a pupil shaped
## "v" (slit), "h" (bar) or "o" (round). The clear coat gives the highlight.
static func _eye(cm: CreatureMesh, s: int, pivot: Node3D, at: Vector3, r: float, axis: Vector3, iris: Color,
		edge: Color, pupil: Color, shape: String, seg: int = 14, rings: int = 10) -> void:
	var ax := axis.normalized()
	var hz := ax.cross(Vector3.UP)
	if hz.length() < 0.1:
		hz = ax.cross(Vector3.RIGHT)
	hz = hz.normalized()
	var vt := hz.cross(ax).normalized()
	cm.part_v(s, BugBodies.ellipsoid(r, r, r, seg, rings), pivot, Transform3D(Basis.IDENTITY, at), iris,
		{"shade": 0.04, "uv": "box", "color_fn": func(_p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var f := n.dot(ax)
			if f < 0.25:
				return edge
			var q := n - ax * f
			var dx := absf(q.dot(hz))
			var dy := absf(q.dot(vt))
			var hit := q.length() < 0.36
			if shape == "v":
				hit = dx < 0.08 and dy < 0.62
			elif shape == "h":
				hit = dy < 0.1 and dx < 0.6
			if hit and f > 0.45:
				return pupil
			return edge.lerp(iris, smoothstep(0.25, 0.7, f))})


static func _hash01(a: int, b: int) -> float:
	return float(absi(hash(Vector2i(a, b))) % 1000) / 1000.0


# --- KETTLE GECKO (kitchen) -------------------------------------------------

## Glazed-tile scales in kettle teal and cobalt with cream grout, a copper
## crest, gold eyes with slit pupils, sticky toe pads, and a tail that fades
## into wisps of steam. Its gnat is part of the same mesh (one draw).
static func _gecko(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var pelvis := _pv(v, frame, "Pelvis", Vector3(0, 0.21, 0.45))
	var spine := _pv(v, pelvis, "Spine", Vector3(0, 0.22, 0.0))
	var chest := _pv(v, spine, "Chest", Vector3(0, 0.23, -0.5))
	var neck := _pv(v, chest, "Neck", Vector3(0, 0.23, -0.85))
	var head := _pv(v, neck, "Head", Vector3(0, 0.24, -1.05))
	var jaw := _pv(v, head, "Jaw", Vector3(0, 0.18, -1.08))
	var tongue := _pv(v, jaw, "Tongue", Vector3(0, 0.19, -1.3))
	var tails: Array[Node3D] = []
	var tp := pelvis
	for i in 6:
		tp = _pv(v, tp, "T%d" % (i + 1), Vector3(0, 0.2 - 0.012 * i, 0.75 + 0.42 * i))
		tails.append(tp)
	var legs := {}
	for ln: String in ["FL", "FR", "HL", "HR"]:
		var sd := -1.0 if ln.ends_with("L") else 1.0
		var front := ln.begins_with("F")
		var hip := Vector3(0.2 * sd, 0.2, -0.52) if front else Vector3(0.18 * sd, 0.19, 0.5)
		var knee := Vector3(0.5 * sd, 0.25, -0.44) if front else Vector3(0.55 * sd, 0.25, 0.42)
		var ankle := Vector3(0.6 * sd, 0.035, -0.62) if front else Vector3(0.66 * sd, 0.035, 0.6)
		var toe := Vector3(0.63 * sd, 0.03, -0.68) if front else Vector3(0.71 * sd, 0.03, 0.62)
		var up := _pv(v, chest if front else pelvis, ln + "_Up", hip)
		var lo := _pv(v, up, ln + "_Lo", knee)
		var ft := _pv(v, lo, ln + "_Ft", ankle)
		var to := _pv(v, ft, ln + "_Toe", toe)
		legs[ln] = [up, lo, ft, to, hip, knee, ankle, toe, sd]
	var gnat := _pv(v, frame, "Gnat", Vector3(0, 0.6, -2.4))

	var cm := CreatureMesh.new(v, _pivots(frame))
	var s := cm.surface(load(MAT + "critter_kettle_gecko.tres"), 0.7, 1.0)
	var teal := Color(0.13, 0.47, 0.5)
	var teal_d := Color(0.06, 0.28, 0.33)
	var cobalt := Color(0.13, 0.24, 0.56)
	var grout := Color(0.9, 0.86, 0.74)
	var cream := Color(0.93, 0.89, 0.78)
	var copper := Color(0.8, 0.45, 0.2)
	var steam := Color(0.9, 0.93, 0.96)
	var tab := [[-1.8, 0.03, 0.025, 0.2], [-1.62, 0.13, 0.085, 0.21], [-1.32, 0.235, 0.135, 0.23],
		[-1.12, 0.26, 0.15, 0.24], [-0.95, 0.17, 0.12, 0.23], [-0.72, 0.22, 0.14, 0.23], [-0.4, 0.28, 0.15, 0.23],
		[0.0, 0.3, 0.15, 0.22], [0.45, 0.24, 0.14, 0.21], [0.78, 0.18, 0.12, 0.2], [1.2, 0.15, 0.1, 0.19],
		[2.0, 0.09, 0.07, 0.17], [2.8, 0.05, 0.04, 0.15], [3.3, 0.015, 0.015, 0.14]]
	# The grout is the tile map on the baked UVs (crisp, and smaller toward
	# the tail); the glaze varies in patches of teal and cobalt.
	var tiles := func(p: Vector3, n: Vector3, c: float, tail_fade: bool) -> Color:
		var hv := 0.5 + 0.5 * sin(p.z * 7.1 / c * 0.17 + p.x * 11.0) * sin(p.z * 3.3 + p.y * 9.0)
		var col := teal.lerp(teal_d, hv * 0.7)
		var patch := sin(p.z * 4.2 + 1.3) * sin(p.x * 13.0 + p.z * 2.0)
		if patch > 0.55:
			col = col.lerp(cobalt, smoothstep(0.55, 0.8, patch))
		if absf(p.x) < 0.07 and n.y > 0.7 and p.z > -0.9 and p.z < 1.6:
			col = col.lerp(grout, 0.55)
		if n.y < -0.3:
			col = cream.lerp(col, 0.12)
		if p.z < -0.95 and n.y > 0.55 and absf(p.x) < 0.045:
			col = copper
		if tail_fade:
			var st := smoothstep(1.4, 3.1, p.z)
			col = col.lerp(steam.lerp(Color(0.72, 0.78, 0.82), 0.5 + 0.5 * sin(p.z * 9.0)), st)
		return col
	var sw := _sweep_z(tab, -1.8, 3.3, 0.06)
	var pts: Array = sw[0]
	var rads: Array = sw[1]
	var chain := [cm.bone(head), cm.bone(neck), cm.bone(chest), cm.bone(spine), cm.bone(pelvis)]
	for t: Node3D in tails:
		chain.append(cm.bone(t))
	var joints := [0.75, 0.95, 1.3, 1.8, 2.55, 2.97, 3.39, 3.81, 4.23, 4.65]
	var bw := [0.08, 0.1, 0.15, 0.18, 0.15, 0.15, 0.15, 0.15, 0.15, 0.15]
	var jaw_b := cm.bone(jaw)
	cm.part_v(s, PetBody._sweep(pts, rads, 14, Vector3.RIGHT, true, true), pelvis, Transform3D.IDENTITY, Color.WHITE,
		{"uv": "wrap", "wrap_len": PetBody._poly_len(pts), "wrap_circ": PetBody._max_circ(rads), "shade": 0.3,
		"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var col: Color = tiles.call(p, n, 0.17, true)
			var mouth := _prof(tab, p.z).z - 0.035
			if p.z < -1.12 and absf(p.y - mouth) < 0.013 and n.y < 0.4:
				col = Color(0.12, 0.08, 0.08)
			return col,
		"weights_fn": func(p: Vector3) -> Array:
			if p.z < -1.12 and p.y < _prof(tab, p.z).z - 0.035:
				return [PackedInt32Array([jaw_b, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
			return PetBody._chain_w(chain, joints, bw, PetBody._poly_s(pts, p))})
	# Eyes: big, gold, slit pupils, set high on the head.
	for sd: float in [-1.0, 1.0]:
		_eye(cm, s, head, Vector3(0.19 * sd, 0.31, -1.2), 0.11, Vector3(0.85 * sd, 0.35, -0.35),
			Color(0.95, 0.72, 0.2), copper.darkened(0.3), Color(0.04, 0.03, 0.02), "v")
	# The tongue waits inside the mouth.
	cm.part_v(s, SmoothMesh.limb(0.032, 0.026, 0.3, 6, 2), tongue, SmoothMesh.between(Vector3(0, 0.19, -1.25), Vector3(0, 0.19, -1.55)),
		Color(0.86, 0.36, 0.42), {"uv": "box"})
	# Sprawling legs, flat sticky feet, five splayed toes with round pads.
	for ln: String in legs.keys():
		var L: Array = legs[ln]
		var up: Node3D = L[0]
		var lo: Node3D = L[1]
		var ft: Node3D = L[2]
		var to: Node3D = L[3]
		var hip: Vector3 = L[4]
		var knee: Vector3 = L[5]
		var ankle: Vector3 = L[6]
		var toe: Vector3 = L[7]
		var leg_col := func(p: Vector3, n: Vector3, _v: Vector3) -> Color: return tiles.call(p, n, 0.11, false)
		_limb(cm, s, up, hip - (knee - hip).normalized() * 0.06, knee, 0.105, 0.082, cm.bone(up), cm.bone(lo), 0.75, 1.05, leg_col)
		_limb(cm, s, lo, knee, ankle, 0.082, 0.06, cm.bone(up), cm.bone(lo), -0.12, 0.15, leg_col)
		cm.part_v(s, BugBodies.ellipsoid(0.085, 0.045, 0.095, 10, 5), ft, Transform3D(Basis.IDENTITY, ankle), teal_d, {"uv": "box"})
		var d0 := Vector3(toe.x - ankle.x, 0.0, toe.z - ankle.z).normalized()
		for j in 5:
			var dir := d0.rotated(Vector3.UP, deg_to_rad(-64.0 + 32.0 * j))
			var tip := toe + dir * 0.17 + Vector3(0, -0.01, 0)
			cm.part_v(s, SmoothMesh.limb(0.032, 0.024, 0.17, 5, 1), to, SmoothMesh.between(toe, tip), teal_d)
			cm.part_v(s, BugBodies.ellipsoid(0.056, 0.026, 0.056, 7, 3), to, Transform3D(Basis.IDENTITY, tip), cream)
	# The gnat: a dark speck on two pale wings.
	var gc := Vector3(0, 0.6, -2.4)
	cm.part_v(s, BugBodies.ellipsoid(0.04, 0.035, 0.07, 8, 5), gnat, Transform3D(Basis.IDENTITY, gc), Color(0.08, 0.07, 0.06), {"uv": "box"})
	for sd: float in [-1.0, 1.0]:
		cm.part_v(s, BugBodies.ellipsoid(0.07, 0.004, 0.035, 8, 3), gnat,
			Transform3D(Basis(Vector3.BACK, 0.35 * sd), gc + Vector3(0.06 * sd, 0.03, 0.01)), Color(0.78, 0.8, 0.82), {"uv": "box"})
	return _finish(cm, v, frame, AABB(Vector3(-9, -1, -10), Vector3(18, 5, 20)))


## A pleated fan in the XZ plane (a moth's wing, folded like a lampshade):
## rays from `root` out along `side` X, between angles a0 (forward, -Z) and
## a1 (back); alternate rays ride up and down by `amp` toward the rim. Flat
## shaded, so every pleat catches the light on one side.
static func _fan(root: Vector3, side: float, a0: float, a1: float, radius: Callable, rays: int, rings: int, amp: float,
		ts: PackedFloat32Array = PackedFloat32Array()) -> ArrayMesh:
	# `ts` (optional) places the rings: two close together make a crisp
	# colour edge (a trim band) instead of a zigzag across the triangles.
	if not ts.is_empty():
		rings = ts.size() - 1
	var grid: Array = []
	for j in rays + 1:
		var a := lerpf(a0, a1, float(j) / rays)
		var dir := Vector3(side * cos(a), 0.0, sin(a))
		var r := float(radius.call(a))
		var pl := 1.0 if j % 2 == 0 else -1.0
		var col: Array[Vector3] = []
		for i in rings + 1:
			var t := ts[i] if not ts.is_empty() else float(i) / rings
			col.append(root + dir * r * t + Vector3.UP * pl * amp * t)
		grid.append(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rays:
		for i in rings:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j + 1][i]
			var c: Vector3 = grid[j + 1][i + 1]
			var d: Vector3 = grid[j][i + 1]
			var quad := [a, c, b, a, d, c] if side > 0.0 else [a, b, c, a, c, d]
			for q: Vector3 in quad:
				st.set_uv(Vector2(q.x, q.z))
				st.add_vertex(q)
	st.generate_normals()
	return st.commit()


# --- CRUMBWHIP (kitchen) -----------------------------------------------------

## A carrot-shaped silverfish in crinkled foil (the normals jittered so every
## facet flashes), plates darker at their seams, beaded antennae and three
## long whip tails. Body 1.3 long, tails 0.9.
static func _crumbwhip(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var segs: Array[Node3D] = []
	var par := frame
	for i in 6:
		par = _pv(v, par, "S%d" % i, Vector3(0, 0.08, 0.22 * i))
		segs.append(par)
	var ants := {}
	for sd: float in [-1.0, 1.0]:
		var nm := "AL" if sd < 0.0 else "AR"
		var a0 := Vector3(0.06 * sd, 0.1, -0.13)
		var a1 := a0 + Vector3(0.16 * sd, 0.04, -0.34)
		ants[nm] = [_pv(v, segs[0], nm + "1", a0), null, a0, a1, a1 + Vector3(0.14 * sd, 0.02, -0.42)]
		ants[nm][1] = _pv(v, ants[nm][0], nm + "2", a1)
	var tails := {}
	for t: Array in [["TL", -0.4], ["TM", 0.0], ["TR", 0.4]]:
		var nm: String = t[0]
		var dir := Vector3(sin(float(t[1])), 0.06, cos(float(t[1]))).normalized()
		var base := Vector3(0, 0.07, 1.15)
		var b1 := _pv(v, segs[5], nm + "1", base)
		var b2 := _pv(v, b1, nm + "2", base + dir * 0.3)
		var b3 := _pv(v, b2, nm + "3", base + dir * 0.6)
		tails[nm] = [b1, b2, b3, base, dir]
	var cm := CreatureMesh.new(v, _pivots(frame))
	var s := cm.surface(load(MAT + "critter_crumbwhip.tres"), 0.5, 1.0)
	var silver := Color(0.8, 0.82, 0.86)
	var seam := Color(0.42, 0.44, 0.5)
	var tab := [[-0.17, 0.03, 0.02, 0.07], [-0.1, 0.12, 0.05, 0.072], [0.02, 0.17, 0.065, 0.075], [0.25, 0.165, 0.065, 0.075],
		[0.55, 0.13, 0.055, 0.073], [0.85, 0.09, 0.042, 0.07], [1.1, 0.05, 0.028, 0.068], [1.2, 0.02, 0.018, 0.066]]
	var sw := _sweep_z(tab, -0.17, 1.2, 0.03)
	var pts: Array = sw[0]
	var rads: Array = sw[1]
	var chain := []
	for sg: Node3D in segs:
		chain.append(cm.bone(sg))
	cm.part_v(s, PetBody._sweep(pts, rads, 12, Vector3.RIGHT, true, true), segs[0], Transform3D.IDENTITY, Color.WHITE,
		{"uv": "wrap", "wrap_len": PetBody._poly_len(pts), "wrap_circ": PetBody._max_circ(rads), "shade": 0.3, "jitter": 0.16,
		"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var plate := absf(fposmod(p.z / 0.11, 1.0) - 0.5)
			var col := silver.lerp(seam, smoothstep(0.36, 0.5, plate) * 0.7)
			col = col.lerp(Color(0.86, 0.78, 0.92), maxf(n.x, 0.0) * 0.25).lerp(Color(0.7, 0.86, 0.9), maxf(-n.x, 0.0) * 0.25)
			if n.y < -0.4:
				col = col.lerp(Color(0.9, 0.88, 0.82), 0.5)
			return col,
		"weights_fn": func(p: Vector3) -> Array:
			return PetBody._chain_w(chain, [0.17, 0.39, 0.61, 0.83, 1.05], [0.07, 0.07, 0.07, 0.07, 0.07], PetBody._poly_s(pts, p))})
	for sd: float in [-1.0, 1.0]:
		cm.part_v(s, BugBodies.ellipsoid(0.022, 0.018, 0.022, 6, 4), segs[0], Transform3D(Basis.IDENTITY, Vector3(0.085 * sd, 0.095, -0.08)),
			Color(0.05, 0.05, 0.06))
		for j in 3:
			var z := 0.04 + 0.2 * j
			var a := Vector3(0.13 * sd, 0.055, z)
			var b := a + Vector3(0.11 * sd, 0.02, 0.03)
			var c := b + Vector3(0.08 * sd, -0.075, 0.06)
			cm.part_v(s, SmoothMesh.limb(0.018, 0.013, a.distance_to(b), 4, 1), segs[mini(j + 1, 5)], SmoothMesh.between(a, b), Color(0.55, 0.56, 0.6))
			cm.part_v(s, SmoothMesh.limb(0.013, 0.007, b.distance_to(c), 4, 1), segs[mini(j + 1, 5)], SmoothMesh.between(b, c), Color(0.62, 0.63, 0.66))
		var A: Array = ants["AL" if sd < 0.0 else "AR"]
		var band := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return Color(0.7, 0.72, 0.76) if fposmod(p.length() * 14.0, 1.0) < 0.6 else Color(0.35, 0.36, 0.4)
		_limb(cm, s, A[0], A[2], A[3], 0.012, 0.008, cm.bone(A[0]), cm.bone(A[1]), 0.85, 1.05, band, 5)
		_limb(cm, s, A[1], A[3], A[4], 0.008, 0.004, cm.bone(A[0]), cm.bone(A[1]), -0.1, 0.1, band, 4)
	for nm: String in tails.keys():
		var T: Array = tails[nm]
		var base: Vector3 = T[3]
		var dir: Vector3 = T[4]
		var band2 := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return silver if fposmod(p.z * 11.0, 1.0) < 0.55 else Color(0.32, 0.33, 0.38)
		for j in 3:
			var a := base + dir * 0.3 * j
			var b := base + dir * 0.3 * (j + 1)
			var ra := lerpf(0.018, 0.005, float(j) / 3.0)
			var rb := lerpf(0.018, 0.005, float(j + 1) / 3.0)
			var nxt: Node3D = T[mini(j + 1, 2)]
			_limb(cm, s, T[j], a, b, ra, rb, cm.bone(T[j]), cm.bone(nxt), 0.85 if j < 2 else 2.0, 1.1 if j < 2 else 3.0, band2, 4)
	return _finish(cm, v, frame, AABB(Vector3(-1.6, -0.5, -1.6), Vector3(3.2, 1.5, 5.0)))


# --- LAMPMOTH (living room) --------------------------------------------------

## Parchment forewings pleated like a lampshade, trimmed in deep red with
## gold scallops, warm glowing "bulb" spots, a furry banded body and broad
## feathered antennae. Wingspan 3.6.
static func _lampmoth(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var thorax := _pv(v, frame, "Thorax", Vector3(0, 0, 0))
	var head := _pv(v, thorax, "Head", Vector3(0, 0.02, -0.3))
	var abd1 := _pv(v, thorax, "Abd1", Vector3(0, -0.02, 0.22))
	var abd2 := _pv(v, abd1, "Abd2", Vector3(0, -0.04, 0.58))
	var ants := {}
	for sd: float in [-1.0, 1.0]:
		var nm := "AntL" if sd < 0.0 else "AntR"
		ants[nm] = _pv(v, head, nm, Vector3(0.06 * sd, 0.09, -0.4))
	var wings := {}
	for sd: float in [-1.0, 1.0]:
		var l := "L" if sd < 0.0 else "R"
		var wf := _pv(v, thorax, "WF" + l, Vector3(0.13 * sd, 0.07, -0.07))
		var wf2 := _pv(v, wf, "WF" + l + "2", Vector3(0.95 * sd, 0.07, -0.02))
		var wh := _pv(v, thorax, "WH" + l, Vector3(0.12 * sd, 0.05, 0.12))
		wings[l] = [wf, wf2, wh, sd]
	var cm := CreatureMesh.new(v, _pivots(frame))
	var s := cm.surface(load(MAT + "critter_lampmoth.tres"), 0.35, 1.0)
	var fuzz := Color(0.5, 0.34, 0.2)
	var cream := Color(0.92, 0.82, 0.62)
	var parch := Color(0.93, 0.85, 0.66)
	var trim := Color(0.46, 0.15, 0.11)
	var gold := Color(0.88, 0.66, 0.26)
	var bulb := Color(1.0, 0.86, 0.45)
	cm.part_v(s, BugBodies.ellipsoid(0.2, 0.18, 0.27, 12, 8), thorax, Transform3D.IDENTITY, fuzz,
		{"uv": "box", "jitter": 0.25, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return cream if p.z < -0.17 else fuzz.lerp(cream, 0.25 * (0.5 + 0.5 * sin(p.x * 30.0)))})
	cm.part_v(s, BugBodies.ellipsoid(0.14, 0.13, 0.12, 10, 6), head, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -0.33)), fuzz, {"uv": "box", "jitter": 0.2})
	for sd: float in [-1.0, 1.0]:
		_eye(cm, s, head, Vector3(0.1 * sd, 0.04, -0.38), 0.075, Vector3(sd, 0.2, -0.6), Color(0.12, 0.08, 0.05),
			Color(0.55, 0.38, 0.15), Color(0.02, 0.02, 0.02), "o", 10, 7)
	var atab := [[0.12, 0.05, 0.05, -0.02], [0.3, 0.15, 0.14, -0.03], [0.6, 0.13, 0.12, -0.05], [0.9, 0.08, 0.07, -0.07], [1.02, 0.03, 0.03, -0.08]]
	var sw := _sweep_z(atab, 0.12, 1.02, 0.05)
	var apts: Array = sw[0]
	var arads: Array = sw[1]
	var ach := [cm.bone(thorax), cm.bone(abd1), cm.bone(abd2)]
	cm.part_v(s, PetBody._sweep(apts, arads, 10, Vector3.RIGHT, true, true), abd1, Transform3D.IDENTITY, fuzz,
		{"uv": "wrap", "wrap_len": PetBody._poly_len(apts), "wrap_circ": PetBody._max_circ(arads), "jitter": 0.2,
		"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return cream if fposmod(p.z * 7.0, 1.0) < 0.35 else fuzz,
		"weights_fn": func(p: Vector3) -> Array:
			return PetBody._chain_w(ach, [0.1, 0.46], [0.06, 0.1], PetBody._poly_s(apts, p))})
	# Feathered antennae: broad combs that sweep out and back.
	for nm: String in ants.keys():
		var sd := -1.0 if nm == "AntL" else 1.0
		var a := Vector3(0.06 * sd, 0.09, -0.4)
		var b := a + Vector3(0.32 * sd, 0.12, -0.32)
		var comb := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return cream if fposmod(p.length() * 22.0, 1.0) < 0.5 else fuzz.darkened(0.2)
		cm.part_v(s, BugBodies.ellipsoid(0.085, 0.012, 0.25, 10, 4), ants[nm],
			Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) * 0.5), cream, {"uv": "box", "color_fn": comb})
	# Pleated wings: the shade's own pleats, a red trim, gold scallops.
	for l: String in wings.keys():
		var W: Array = wings[l]
		var sd: float = W[3]
		var root := Vector3(0.13 * sd, 0.07, -0.07)
		var fr := func(a: float) -> float:
			return 1.75 * (0.62 + 0.38 * pow(cos((a + 0.25) * 1.15), 0.6)) if absf(a + 0.25) < 1.3 else 0.6
		var wf_b := cm.bone(W[0])
		var wf2_b := cm.bone(W[1])
		var wcol := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var q := p - root
			var a := atan2(q.z, q.x * sd)
			var t := Vector2(q.x, q.z).length() / float(fr.call(a))
			var col := parch.lerp(Color(0.82, 0.7, 0.5), 0.3 * t)
			var spot := Vector2(t - 0.5, (a - 0.05) * 1.3).length()
			col = col.lerp(bulb, smoothstep(0.17, 0.05, spot) * 0.8)
			if t > 0.8:
				col = trim
			if t > 0.97:
				col = gold
			return col
		var fts := PackedFloat32Array([0.0, 0.2, 0.38, 0.55, 0.7, 0.795, 0.805, 0.9, 0.965, 0.975, 1.0])
		cm.part_v(s, _fan(root, sd, -0.85, 0.72, fr, 18, 0, 0.045, fts), W[0], Transform3D.IDENTITY, parch,
			{"shade": 0.05, "color_fn": wcol, "weights_fn": func(p: Vector3) -> Array:
				return _blend(wf_b, wf2_b, smoothstep(0.62, 0.92, absf(p.x) - 0.13))})
		var root_h := Vector3(0.12 * sd, 0.05, 0.12)
		var hr := func(a: float) -> float:
			return 1.15 * (0.55 + 0.45 * cos((a - 0.75) * 1.1))
		var hcol := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var q := p - root_h
			var a := atan2(q.z, q.x * sd)
			var t := Vector2(q.x, q.z).length() / float(hr.call(a))
			var col := cream.lerp(Color(0.96, 0.8, 0.62), smoothstep(0.3, 0.75, t))
			if t > 0.83:
				col = trim
			return col
		cm.part_v(s, _fan(root_h, sd, 0.1, 1.35, hr, 12, 0, 0.03, PackedFloat32Array([0.0, 0.25, 0.5, 0.7, 0.825, 0.835, 1.0])), W[2], Transform3D(Basis.IDENTITY, Vector3(0, -0.085, 0)), cream,
			{"shade": 0.05, "color_fn": hcol})
	return _finish(cm, v, frame, AABB(Vector3(-2.5, -1.8, -2.5), Vector3(5.0, 3.6, 5.0)))


# --- TASSELFISH (living room) ------------------------------------------------

## Three deep-bodied fish in curtain colours (burgundy and gold, teal and
## cream, mustard and rust), each with a brocade lattice on its flanks, big
## gold-rimmed eyes, and tassels for fins: a knot and a flared fringe for a
## tail, small tassels at the chest and one on a cord from the back.
static func _tasselfish(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var cm_piv: Array = []
	var fish: Array = []
	# Bright enough to read through the tank's blue water.
	var cols := [[Color(0.78, 0.12, 0.2), Color(1.0, 0.8, 0.3)], [Color(0.1, 0.7, 0.72), Color(1.0, 0.86, 0.56)],
		[Color(1.0, 0.76, 0.16), Color(0.9, 0.3, 0.12)]]
	for i in 3:
		var x := (i - 1) * 4.5
		var f := _pv(v, frame, "F%d" % i, Vector3(x, 0, 0))
		var t1 := _pv(v, f, "F%d_T1" % i, Vector3(x, 0, 0.35))
		var t2 := _pv(v, t1, "F%d_T2" % i, Vector3(x, 0, 0.7))
		var tail := _pv(v, t2, "F%d_Tail" % i, Vector3(x, 0, 0.98))
		var pl := _pv(v, f, "F%d_PL" % i, Vector3(x - 0.24, -0.14, -0.22))
		var pr := _pv(v, f, "F%d_PR" % i, Vector3(x + 0.24, -0.14, -0.22))
		var dor := _pv(v, f, "F%d_D" % i, Vector3(x, 0.4, 0.0))
		fish.append([f, t1, t2, tail, pl, pr, dor, x])
	for n in _pivots(frame):
		cm_piv.append(n)
	var cm := CreatureMesh.new(v, cm_piv)
	var s := cm.surface(load(MAT + "critter_tasselfish.tres"), 0.5, 1.0)
	var tab := [[-0.86, 0.03, 0.03, 0.0], [-0.76, 0.12, 0.16, 0.0], [-0.5, 0.23, 0.37, 0.02], [-0.15, 0.26, 0.45, 0.03],
		[0.3, 0.2, 0.34, 0.02], [0.65, 0.09, 0.15, 0.0], [0.88, 0.05, 0.08, 0.0], [0.97, 0.03, 0.04, 0.0]]
	for i in 3:
		var F: Array = fish[i]
		var x: float = F[7]
		var body: Color = cols[i][0]
		var fringe: Color = cols[i][1]
		var sw := _sweep_z(tab, -0.86, 0.99, 0.045, func(_z: float) -> float: return x)
		var pts: Array = sw[0]
		var rads: Array = sw[1]
		var ch := [cm.bone(F[0]), cm.bone(F[1]), cm.bone(F[2]), cm.bone(F[3])]
		cm.part_v(s, PetBody._sweep(pts, rads, 14, Vector3.RIGHT, true, true), F[0], Transform3D.IDENTITY, body,
			{"uv": "wrap", "wrap_len": PetBody._poly_len(pts), "wrap_circ": PetBody._max_circ(rads), "shade": 0.35,
			"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
				var col := body.lerp(body.lightened(0.45), smoothstep(0.1, -0.6, n.y))
				var lat := absf(sin((p.z + p.y) * 13.0)) < 0.12 or absf(sin((p.z - p.y) * 13.0)) < 0.12
				if lat and absf(n.x) > 0.5:
					col = col.lerp(fringe, 0.45)
				if p.z > 0.82:
					col = fringe.darkened(0.2)
				return col,
			"weights_fn": func(p: Vector3) -> Array:
				return PetBody._chain_w(ch, [1.21, 1.56, 1.84], [0.12, 0.1, 0.06], PetBody._poly_s(pts, p))})
		for sd: float in [-1.0, 1.0]:
			_eye(cm, s, F[0], Vector3(x + 0.19 * sd, 0.08, -0.52), 0.1, Vector3(sd, 0.1, -0.25), Color(0.05, 0.04, 0.03),
				Color(0.9, 0.7, 0.25), Color(0.02, 0.02, 0.02), "o", 10, 7)
		# The tail tassel: a knot, a wrapped cord band, a flared fringe.
		var knot := Vector3(x, 0, 1.04)
		cm.part_v(s, BugBodies.ellipsoid(0.13, 0.13, 0.11, 10, 6), F[3], Transform3D(Basis.IDENTITY, knot), fringe.darkened(0.15), {"uv": "box"})
		cm.part_v(s, SmoothMesh.limb(0.1, 0.13, 0.12, 8, 1), F[3], SmoothMesh.between(knot + Vector3(0, 0, 0.06), knot + Vector3(0, 0, 0.18)),
			body.lerp(fringe, 0.3), {"uv": "box"})
		for j in 18:
			var a := TAU * j / 18.0
			var ring := 0.11 if j % 2 == 0 else 0.07
			var root2 := knot + Vector3(cos(a) * ring, sin(a) * ring, 0.17)
			var dir := Vector3(cos(a) * 0.22, sin(a) * 0.22 - 0.1, 1.0).normalized()
			var tip := root2 + dir * (0.72 + 0.1 * sin(j * 2.3))
			cm.part_v(s, SmoothMesh.limb(0.035, 0.018, root2.distance_to(tip), 4, 1), F[3], SmoothMesh.between(root2, tip),
				fringe if j % 4 != 0 else fringe.lerp(body, 0.35))
		# Chest tassels and the back's cord tassel.
		for e in 2:
			var piv: Node3D = F[4 + e]
			var sd := -1.0 if e == 0 else 1.0
			var at := Vector3(x + 0.24 * sd, -0.14, -0.22)
			for j in 7:
				var tip := at + Vector3(sd * (0.1 + 0.025 * j), -0.08 - 0.02 * j, 0.26 + 0.02 * (j % 2))
				cm.part_v(s, SmoothMesh.limb(0.026, 0.012, at.distance_to(tip), 4, 1), piv, SmoothMesh.between(at, tip), fringe)
		var c0 := Vector3(x, 0.4, -0.02)
		var c1 := Vector3(x, 0.5, 0.1)
		cm.part_v(s, SmoothMesh.limb(0.02, 0.016, c0.distance_to(c1), 4, 1), F[6], SmoothMesh.between(c0, c1), fringe.darkened(0.3))
		cm.part_v(s, BugBodies.ellipsoid(0.06, 0.06, 0.06, 6, 4), F[6], Transform3D(Basis.IDENTITY, c1), fringe.darkened(0.15))
		for j in 8:
			var tip := c1 + Vector3((j - 3.5) * 0.035, -0.12 - 0.02 * (j % 2), 0.3)
			cm.part_v(s, SmoothMesh.limb(0.024, 0.01, c1.distance_to(tip), 4, 1), F[6], SmoothMesh.between(c1, tip), fringe)
	return _finish(cm, v, frame, AABB(Vector3(-15, -8, -7), Vector3(30, 16, 14)))


# --- MOSSBACK TOAD (backyard) --------------------------------------------------

## A broad, warty toad, mossy green on the back with lichen flecks, olive
## flanks, a cream belly and throat, copper eyes with bar pupils, and a little
## garden on its back: a clover, a red toadstool, a pink bud, a grass tuft.
## The inner thighs are orange (the flash you see as it leaps). 2.8 long.
static func _toad(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var body := _pv(v, frame, "Body", Vector3(0, 0.62, 0.35))
	var chest := _pv(v, body, "Chest", Vector3(0, 0.68, -0.35))
	var head := _pv(v, chest, "Head", Vector3(0, 0.78, -0.75))
	var jaw := _pv(v, head, "Jaw", Vector3(0, 0.6, -0.8))
	var tongue := _pv(v, jaw, "Tongue", Vector3(0, 0.6, -1.0))
	var tip := _pv(v, tongue, "TongueTip", Vector3(0, 0.6, -1.28))
	var throat := _pv(v, chest, "Throat", Vector3(0, 0.38, -0.95))
	var eyes := {}
	for sd: float in [-1.0, 1.0]:
		var nm := "EyeL" if sd < 0.0 else "EyeR"
		eyes[nm] = _pv(v, head, nm, Vector3(0.36 * sd, 0.98, -0.98))
	var sprout_at := [[body, Vector3(0.28, 1.06, 0.15)], [body, Vector3(-0.32, 1.04, 0.5)], [chest, Vector3(0.05, 1.1, -0.3)],
		[body, Vector3(-0.12, 1.0, 0.7)]]
	var sprouts: Array[Node3D] = []
	for i in 4:
		sprouts.append(_pv(v, sprout_at[i][0], "Sp%d" % (i + 1), sprout_at[i][1]))
	var legs := {}
	for ln: String in ["FL", "FR", "HL", "HR"]:
		var sd := -1.0 if ln.ends_with("L") else 1.0
		var front := ln.begins_with("F")
		var hip := Vector3(0.48 * sd, 0.48, -0.55) if front else Vector3(0.5 * sd, 0.5, 0.75)
		var knee := Vector3(0.72 * sd, 0.3, -0.48) if front else Vector3(1.08 * sd, 0.34, 0.22)
		var ankle := Vector3(0.74 * sd, 0.06, -0.78) if front else Vector3(0.86 * sd, 0.1, 0.98)
		var up := _pv(v, chest if front else body, ln + "_Up", hip)
		var lo := _pv(v, up, ln + "_Lo", knee)
		var ft := _pv(v, lo, ln + "_Ft", ankle)
		legs[ln] = [up, lo, ft, hip, knee, ankle, sd, front]
	var midge := _pv(v, frame, "Midge", Vector3(0, 1.4, -3.0))

	var cm := CreatureMesh.new(v, _pivots(frame))
	var s := cm.surface(load(MAT + "critter_mossback_toad.tres"), 0.6, 1.0)
	var moss := Color(0.3, 0.44, 0.17)
	var moss_d := Color(0.17, 0.27, 0.1)
	var lichen := Color(0.66, 0.7, 0.42)
	var olive := Color(0.44, 0.38, 0.22)
	var cream := Color(0.88, 0.82, 0.62)
	var flash := Color(0.92, 0.46, 0.12)
	var tab := [[-1.62, 0.05, 0.04, 0.62], [-1.5, 0.3, 0.15, 0.64], [-1.2, 0.55, 0.28, 0.68], [-0.85, 0.66, 0.37, 0.7],
		[-0.5, 0.75, 0.42, 0.69], [0.0, 0.85, 0.47, 0.67], [0.45, 0.8, 0.45, 0.63], [0.78, 0.6, 0.37, 0.58], [0.97, 0.33, 0.21, 0.53],
		[1.04, 0.05, 0.05, 0.51]]
	var sw := _sweep_z(tab, -1.62, 1.04, 0.07)
	var pts: Array = sw[0]
	var rads: Array = sw[1]
	var b_body := cm.bone(body)
	var b_chest := cm.bone(chest)
	var b_head := cm.bone(head)
	var b_jaw := cm.bone(jaw)
	var b_throat := cm.bone(throat)
	cm.part_v(s, PetBody._sweep(pts, rads, 18, Vector3.RIGHT, true, true), body, Transform3D.IDENTITY, moss,
		{"uv": "wrap", "wrap_len": PetBody._poly_len(pts), "wrap_circ": PetBody._max_circ(rads), "shade": 0.3, "jitter": 0.1,
		"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var m := sin(p.x * 7.0 + p.z * 3.0) * sin(p.z * 6.0 - p.x * 2.0) + 0.4 * sin(p.x * 23.0) * sin(p.z * 19.0)
			var col := moss.lerp(moss_d, smoothstep(-0.2, 0.6, m))
			if _hash01(int(p.x * 18.0 + 40.0), int(p.z * 18.0 + 40.0)) > 0.86 and n.y > 0.3:
				col = lichen
			col = col.lerp(olive, smoothstep(0.35, -0.2, n.y))
			if n.y < -0.35:
				col = cream.lerp(Color(0.7, 0.62, 0.45), 0.3 * _hash01(int(p.x * 30.0 + 50.0), int(p.z * 30.0 + 50.0)))
			if p.z < -0.75 and absf(p.y - 0.6) < 0.025 and n.y > -0.5 and n.y < 0.5:
				col = Color(0.2, 0.16, 0.1)
			return col,
		"weights_fn": func(p: Vector3) -> Array:
			if p.z < -0.8 and p.y < 0.6:
				var tw := smoothstep(-1.25, -0.95, p.z) * smoothstep(0.55, 0.4, p.y)
				return _blend(b_jaw, b_throat, tw)
			if p.y < 0.5 and p.z < -0.55:
				return _blend(b_chest, b_throat, smoothstep(-0.55, -0.8, p.z))
			if p.z < -0.6:
				return _blend(b_chest, b_head, smoothstep(-0.6, -0.85, p.z))
			return _blend(b_body, b_chest, smoothstep(0.25, -0.15, p.z))})
	# Parotoid lumps behind the eyes, and the eyes themselves.
	for sd: float in [-1.0, 1.0]:
		cm.part_v(s, BugBodies.ellipsoid(0.17, 0.11, 0.28, 10, 6), head, Transform3D(Basis(Vector3.UP, 0.25 * sd), Vector3(0.42 * sd, 0.96, -0.62)),
			moss_d, {"uv": "box", "jitter": 0.3})
		var eye: Node3D = eyes["EyeL" if sd < 0.0 else "EyeR"]
		cm.part_v(s, BugBodies.ellipsoid(0.16, 0.09, 0.18, 10, 6), eye, Transform3D(Basis.IDENTITY, Vector3(0.36 * sd, 0.93, -0.97)), moss_d,
			{"uv": "box"})
		_eye(cm, s, eye, Vector3(0.38 * sd, 0.99, -1.03), 0.12, Vector3(sd * 0.85, 0.3, -0.75), Color(0.95, 0.68, 0.2), Color(0.3, 0.16, 0.05),
			Color(0.03, 0.02, 0.02), "h", 12, 8)
	# The tongue (rests in the mouth) with its sticky tip.
	cm.part_v(s, SmoothMesh.limb(0.065, 0.05, 0.28, 6, 1), tongue, SmoothMesh.between(Vector3(0, 0.6, -1.0), Vector3(0, 0.6, -1.28)),
		Color(0.85, 0.45, 0.45), {"uv": "box"})
	cm.part_v(s, BugBodies.ellipsoid(0.07, 0.05, 0.06, 8, 5), tip, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -1.3)), Color(0.9, 0.5, 0.5))
	# Legs: warty olive with dark bands; orange inner thighs; webbed feet.
	for ln: String in legs.keys():
		var L: Array = legs[ln]
		var sd: float = L[6]
		var front: bool = L[7]
		var hip: Vector3 = L[3]
		var knee: Vector3 = L[4]
		var ankle: Vector3 = L[5]
		var b_up := cm.bone(L[0])
		var b_lo := cm.bone(L[1])
		var b_ft := cm.bone(L[2])
		var band := func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var col := olive.lerp(moss_d, 0.5 + 0.5 * sin(p.length() * 14.0))
			if not front and n.x * sd < -0.3:
				col = flash
			if n.y < -0.5:
				col = cream
			return col
		if front:
			_limb(cm, s, L[0], hip, knee, 0.13, 0.1, b_up, b_lo, 0.8, 1.05, band, 8)
			_limb(cm, s, L[1], knee, ankle, 0.1, 0.075, b_lo, b_ft, 0.85, 1.05, band, 8)
			for j in 4:
				var a := -0.9 + 0.55 * j
				var t2 := ankle + Vector3(sin(a) * 0.24 * -sd * -1.0, -0.03, -cos(a) * 0.24)
				cm.part_v(s, SmoothMesh.limb(0.035, 0.025, ankle.distance_to(t2), 5, 1), L[2], SmoothMesh.between(ankle, t2), olive)
				cm.part_v(s, BugBodies.ellipsoid(0.04, 0.025, 0.04, 6, 4), L[2], Transform3D(Basis.IDENTITY, t2), cream)
		else:
			_limb(cm, s, L[0], hip, knee, 0.22, 0.15, b_up, b_lo, 0.75, 1.05, band, 8)
			_limb(cm, s, L[1], knee, ankle, 0.15, 0.08, b_lo, b_ft, 0.85, 1.05, band, 8)
			var toe_root := ankle + Vector3(0.1 * sd, -0.05, -0.25)
			cm.part_v(s, SmoothMesh.limb(0.08, 0.06, ankle.distance_to(toe_root), 6, 1), L[2], SmoothMesh.between(ankle, toe_root), olive,
				{"uv": "box"})
			for j in 5:
				var a := -0.5 + 0.28 * j
				var t2 := toe_root + Vector3(sin(a) * sd * 0.42, -0.02, -cos(a) * 0.42)
				cm.part_v(s, SmoothMesh.limb(0.04, 0.025, toe_root.distance_to(t2), 5, 1), L[2], SmoothMesh.between(toe_root, t2), olive)
				cm.part_v(s, BugBodies.ellipsoid(0.04, 0.025, 0.04, 6, 4), L[2], Transform3D(Basis.IDENTITY, t2), cream)
			cm.part_v(s, BugBodies.ellipsoid(0.22, 0.012, 0.2, 10, 3), L[2],
				Transform3D(Basis(Vector3.UP, 0.25 * sd), toe_root + Vector3(0.1 * sd, -0.015, -0.2)), olive.lerp(cream, 0.3))
	# The garden on its back.
	var leaf := Color(0.3, 0.6, 0.2)
	var sp0: Vector3 = sprout_at[0][1]
	cm.part_v(s, SmoothMesh.limb(0.018, 0.014, 0.28, 4, 1), sprouts[0], SmoothMesh.between(sp0 - Vector3(0, 0.08, 0), sp0 + Vector3(0, 0.2, 0)), leaf)
	for j in 3:
		var a := TAU * j / 3.0
		cm.part_v(s, BugBodies.ellipsoid(0.08, 0.012, 0.08, 8, 3), sprouts[0], Transform3D(Basis.IDENTITY,
			sp0 + Vector3(cos(a) * 0.08, 0.2, sin(a) * 0.08)), leaf.lightened(0.1 * j))
	var sp1: Vector3 = sprout_at[1][1]
	cm.part_v(s, SmoothMesh.limb(0.035, 0.03, 0.22, 6, 1), sprouts[1], SmoothMesh.between(sp1 - Vector3(0, 0.06, 0), sp1 + Vector3(0, 0.16, 0)),
		Color(0.92, 0.88, 0.78))
	cm.part_v(s, BugBodies.ellipsoid(0.12, 0.07, 0.12, 10, 5), sprouts[1], Transform3D(Basis.IDENTITY, sp1 + Vector3(0, 0.18, 0)),
		Color(0.8, 0.16, 0.1), {"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			return Color(0.95, 0.93, 0.86) if n.y > 0.2 and _hash01(int(p.x * 60.0 + 99.0), int(p.z * 60.0 + 99.0)) > 0.8 else Color(0.8, 0.16, 0.1)})
	var sp2: Vector3 = sprout_at[2][1]
	cm.part_v(s, SmoothMesh.limb(0.016, 0.012, 0.34, 4, 1), sprouts[2], SmoothMesh.between(sp2 - Vector3(0, 0.08, 0), sp2 + Vector3(0, 0.26, 0)), leaf)
	cm.part_v(s, BugBodies.ellipsoid(0.06, 0.08, 0.06, 8, 5), sprouts[2], Transform3D(Basis.IDENTITY, sp2 + Vector3(0, 0.3, 0)), Color(0.95, 0.55, 0.7))
	for sd: float in [-1.0, 1.0]:
		cm.part_v(s, BugBodies.ellipsoid(0.07, 0.01, 0.035, 6, 3), sprouts[2], Transform3D(Basis(Vector3.BACK, 0.5 * sd), sp2 + Vector3(0.06 * sd, 0.12, 0)), leaf)
	var sp3: Vector3 = sprout_at[3][1]
	for j in 5:
		var a := -0.6 + 0.3 * j
		var t2 := sp3 + Vector3(sin(a) * 0.12, 0.26 + 0.05 * (j % 2), cos(a * 2.0) * 0.05)
		cm.part_v(s, SmoothMesh.limb(0.014, 0.004, sp3.distance_to(t2) + 0.05, 3, 1), sprouts[3], SmoothMesh.between(sp3 - Vector3(0, 0.05, 0), t2),
			Color(0.45, 0.62, 0.2).lerp(lichen, 0.2 * j))
	# A midge for it to hunt.
	var mp := Vector3(0, 1.4, -3.0)
	cm.part_v(s, BugBodies.ellipsoid(0.04, 0.035, 0.07, 6, 4), midge, Transform3D(Basis.IDENTITY, mp), Color(0.15, 0.14, 0.13))
	for sd: float in [-1.0, 1.0]:
		cm.part_v(s, BugBodies.ellipsoid(0.07, 0.006, 0.035, 6, 3), midge, Transform3D(Basis(Vector3.UP, 0.4 * sd), mp + Vector3(0.06 * sd, 0.03, 0.02)),
			Color(0.82, 0.85, 0.88))
	return _finish(cm, v, frame, AABB(Vector3(-7, -1, -7), Vector3(14, 6, 14)))


# --- TEACUP WREN (backyard) -----------------------------------------------------

## A plump wren glazed like a blue-and-white teacup: white crackle glaze with
## cobalt brushwork scallops on the back and wings, a cobalt eye stripe under
## a white brow, fine blue barring on the cocked tail (curved like a cup
## handle) and a thin gilt line round the wing edges. 2.3 long.
static func _wren(v: Node3D) -> MeshInstance3D:
	var frame := _frame_of(v)
	var body := _pv(v, frame, "Body", Vector3(0, 1.05, 0.0))
	var neck := _pv(v, body, "Neck", Vector3(0, 1.35, -0.4))
	var head := _pv(v, neck, "Head", Vector3(0, 1.6, -0.6))
	var beak_lo := _pv(v, head, "BeakLo", Vector3(0, 1.585, -0.86))
	var tail := _pv(v, body, "Tail", Vector3(0, 1.2, 0.6))
	var tail2 := _pv(v, tail, "Tail2", Vector3(0, 1.62, 0.92))
	var wings := {}
	for sd: float in [-1.0, 1.0]:
		var l := "L" if sd < 0.0 else "R"
		var w1 := _pv(v, body, "W" + l, Vector3(0.33 * sd, 1.3, -0.25))
		var w2 := _pv(v, w1, "W" + l + "2", Vector3(0.37 * sd, 1.26, 0.3))
		wings[l] = [w1, w2, sd]
	var legs := {}
	for ln: String in ["L", "R"]:
		var sd := -1.0 if ln == "L" else 1.0
		var hip := Vector3(0.17 * sd, 0.85, 0.02)
		var knee := Vector3(0.19 * sd, 0.42, 0.2)
		var ankle := Vector3(0.19 * sd, 0.04, 0.04)
		var up := _pv(v, body, ln + "_Up", hip)
		var lo := _pv(v, up, ln + "_Lo", knee)
		var ft := _pv(v, lo, ln + "_Ft", ankle)
		legs[ln] = [up, lo, ft, hip, knee, ankle, sd]

	var cm := CreatureMesh.new(v, _pivots(frame))
	var s := cm.surface(load(MAT + "critter_teacup_wren.tres"), 0.5, 1.0)
	var glaze := Color(0.94, 0.95, 0.97)
	var cobalt := Color(0.12, 0.24, 0.62)
	var wash := Color(0.55, 0.65, 0.86)
	var gilt := Color(0.82, 0.64, 0.3)
	var tab := [[-0.9, 0.05, 0.05, 1.6], [-0.85, 0.16, 0.16, 1.61], [-0.72, 0.25, 0.25, 1.62], [-0.56, 0.26, 0.26, 1.58],
		[-0.42, 0.23, 0.24, 1.46], [-0.3, 0.33, 0.36, 1.3], [-0.05, 0.42, 0.45, 1.16], [0.25, 0.4, 0.42, 1.13], [0.5, 0.28, 0.28, 1.16],
		[0.68, 0.12, 0.1, 1.22], [0.74, 0.04, 0.04, 1.25]]
	var sw := _sweep_z(tab, -0.9, 0.74, 0.045)
	var pts: Array = sw[0]
	var rads: Array = sw[1]
	var b_body := cm.bone(body)
	var b_neck := cm.bone(neck)
	var b_head := cm.bone(head)
	cm.part_v(s, PetBody._sweep(pts, rads, 18, Vector3.RIGHT, true, true), body, Transform3D.IDENTITY, glaze,
		{"uv": "wrap", "wrap_len": PetBody._poly_len(pts), "wrap_circ": PetBody._max_circ(rads), "shade": 0.25,
		"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var col := glaze
			# Brushwork scallops on the back, finer toward the head.
			if n.y > 0.15 and p.z > -0.45:
				var row := fposmod(p.z * 6.0, 1.0)
				var cx := fposmod(p.x * 6.0 + (0.5 if int(floor(p.z * 6.0)) % 2 == 0 else 0.0), 1.0) - 0.5
				var arc := absf(Vector2(cx, row - 0.15).length() - 0.42)
				col = col.lerp(cobalt, smoothstep(0.08, 0.02, arc) * smoothstep(0.1, 0.4, n.y))
				col = col.lerp(wash, 0.25 * smoothstep(0.3, 0.9, n.y))
			if p.z < -0.45:
				# The cap, a cobalt eye stripe, a white brow.
				var dy := p.y - 1.66
				if n.y > 0.55:
					col = wash.lerp(cobalt, 0.4)
				if absf(n.x) > 0.45 and absf(dy) < 0.03 and p.z < -0.6:
					col = cobalt
				elif absf(n.x) > 0.4 and dy > 0.03 and dy < 0.08 and p.z < -0.55:
					col = glaze
			if n.y < -0.3:
				col = glaze.lerp(Color(0.98, 0.95, 0.9), 0.5)
				if _hash01(int(p.x * 40.0 + 70.0), int(p.z * 40.0 + 70.0)) > 0.9:
					col = cobalt.lerp(glaze, 0.3)
			return col,
		"weights_fn": func(p: Vector3) -> Array:
			if p.z < -0.44:
				return _blend(b_neck, b_head, smoothstep(-0.44, -0.56, p.z))
			return _blend(b_body, b_neck, smoothstep(-0.18, -0.32, p.z))})
	# Beak and eyes.
	cm.part_v(s, SmoothMesh.limb(0.055, 0.008, 0.26, 6, 1), head, SmoothMesh.between(Vector3(0, 1.625, -0.85), Vector3(0, 1.6, -1.1)),
		Color(0.22, 0.2, 0.22), {"uv": "box"})
	cm.part_v(s, SmoothMesh.limb(0.04, 0.006, 0.22, 6, 1), beak_lo, SmoothMesh.between(Vector3(0, 1.58, -0.85), Vector3(0, 1.575, -1.06)),
		Color(0.5, 0.42, 0.36), {"uv": "box"})
	for sd: float in [-1.0, 1.0]:
		_eye(cm, s, head, Vector3(0.21 * sd, 1.665, -0.72), 0.065, Vector3(sd, 0.1, -0.35), Color(0.12, 0.07, 0.04), Color(0.02, 0.02, 0.03),
			Color(0.01, 0.01, 0.01), "o", 10, 7)
	# Wings: folded along the sides at rest (the rig opens them, root
	# first); scalloped coverts, cobalt-banded flight feathers, a gilt edge.
	for l: String in wings.keys():
		var W: Array = wings[l]
		var sd: float = W[2]
		var root := Vector3(0.33 * sd, 1.3, -0.25)
		var wr := func(a: float) -> float:
			return 1.05 - 0.4 * pow(clampf((a - 1.3) / 0.45, -1.0, 1.0), 2.0)
		var b1 := cm.bone(W[0])
		var b2 := cm.bone(W[1])
		var wcol := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var a := atan2(p.z, p.x * sd)
			var t := Vector2(p.x, p.z).length() / float(wr.call(a))
			var col := glaze
			if t < 0.45:
				col = col.lerp(cobalt, smoothstep(0.72, 0.9, fposmod(t * 7.0, 1.0)) * 0.9)
			else:
				col = wash.lerp(cobalt, 0.5 + 0.5 * sin(t * 20.0))
			if t > 0.97:
				col = gilt
			return col
		cm.part_v(s, _fan(Vector3.ZERO, sd, 1.15, 1.75, wr, 12, 0, 0.018, PackedFloat32Array([0.0, 0.2, 0.45, 0.65, 0.85, 0.965, 0.975, 1.0])), W[0], Transform3D(Basis(Vector3.BACK, -sd * 0.62), root), glaze,
			{"shade": 0.05, "color_fn": wcol, "weights_fn": func(p: Vector3) -> Array:
				return _blend(b1, b2, smoothstep(0.42, 0.62, (p - root).length()))})
	# The cocked tail, curved like a cup handle.
	var b_t1 := cm.bone(tail)
	var b_t2 := cm.bone(tail2)
	var troot := Vector3(0, 1.2, 0.58)
	var trad := func(a: float) -> float:
		return 0.78 + 0.06 * cos((a - PI * 0.5) * 6.0)
	var tcol := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
		var r := Vector2(p.x, p.z).length()
		return cobalt if fposmod(r * 9.0, 1.0) < 0.3 else glaze.lerp(wash, 0.3)
	# One fan of feathers cocked up at about 45 degrees; the rig curls the
	# outer half (Tail2) back down like a cup handle.
	var tfan := _fan(Vector3.ZERO, 1.0, PI * 0.5 - 0.32, PI * 0.5 + 0.32, trad, 10, 5, 0.02)
	var txf := Transform3D(Basis(Vector3.RIGHT, -0.8), troot)
	cm.part_v(s, tfan, tail, txf, glaze, {"shade": 0.1, "color_fn": tcol, "weights_fn": func(p: Vector3) -> Array:
		return _blend(b_t1, b_t2, smoothstep(0.3, 0.5, (p - troot).length()))})
	# Legs and feet: three toes forward, one back.
	var shank := Color(0.6, 0.48, 0.44)
	for ln: String in legs.keys():
		var L: Array = legs[ln]
		var sd: float = L[6]
		var hip: Vector3 = L[3]
		var knee: Vector3 = L[4]
		var ankle: Vector3 = L[5]
		_limb(cm, s, L[0], hip, knee, 0.07, 0.04, cm.bone(L[0]), cm.bone(L[1]), 0.8, 1.05, glaze.lerp(wash, 0.4), 6)
		_limb(cm, s, L[1], knee, ankle, 0.035, 0.03, cm.bone(L[1]), cm.bone(L[2]), 0.85, 1.05, shank, 6)
		for j in 4:
			var a := -0.45 + 0.45 * j if j < 3 else PI
			var t2 := ankle + Vector3(sin(a) * 0.28 * sd * (1.0 if j < 3 else 0.0), -0.02, -cos(a) * (0.28 if j < 3 else 0.2))
			cm.part_v(s, SmoothMesh.limb(0.022, 0.012, ankle.distance_to(t2), 4, 1), L[2], SmoothMesh.between(ankle, t2), shank)
	return _finish(cm, v, frame, AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 3.5, 5)))

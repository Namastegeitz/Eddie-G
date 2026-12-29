class_name BugBodies
## Run 4 bodies (critter-motion skill): each bug drawn as one skinned mesh
## over its control pivots (see CreatureMesh), with the extra joints the motor
## layer in BugRig moves (thorax, head, palps, plates, tarsi, cerci, wing
## covers). The run-3 body stays in the scene for Low; BugRig shows one or
## the other. Motor cards: docs/creatures/.

## Colours are baked into the vertex colours (the materials are white).
const ROACH_BASE := Color(0.42, 0.24, 0.10)
const ROACH_SHADOW := Color(0.17, 0.09, 0.04)
const ROACH_ACCENT := Color(0.80, 0.62, 0.38)
const ROACH_FLASH := Color(0.88, 0.76, 0.56)
const ROACH_EYE := Color(0.06, 0.04, 0.05)


static func _vx(n: Node, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## A control pivot under `parent`, placed at `at` in the Visual's space.
static func _pivot(root: Node3D, parent: Node3D, pivot_name: String, at: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	# A run-3 part of the same name (a merged mesh left on its own, such as
	# the cricket's thorax) steps aside: the pivot takes the name code reads.
	var old := parent.get_node_or_null(NodePath(pivot_name))
	if old is MeshInstance3D:
		old.name = pivot_name + "Part"
	var n := Node3D.new()
	n.name = pivot_name
	parent.add_child(n)
	n.position = _vx(parent, root).affine_inverse() * at
	n.rotation = rot
	return n


static func ellipsoid(rx: float, ry: float, rz: float, seg: int = 14, rings: int = 8) -> ArrayMesh:
	var r: Array = []
	for k in rings + 1:
		var phi := -PI * 0.5 + PI * k / rings
		r.append([ry * sin(phi), rx * cos(phi), rz * cos(phi)])
	return SmoothMesh.lathe(r, seg)


## A tube along +Y from 0 to `length` with rounded ends and a ring every
## `step` (for banded segments: alternate rings get `band` tone).
static func tube(ra: float, rb: float, length: float, seg: int = 6, step: float = 0.05, band: float = 1.0) -> ArrayMesh:
	var r: Array = []
	for k in 3:
		var phi := -PI * 0.5 + PI * 0.5 * k / 2.0
		r.append([ra * sin(phi) * 0.8, ra * cos(phi), ra * cos(phi)])
	var n := maxi(int(length / step), 1)
	for k in n + 1:
		var t := float(k) / n
		var rr := lerpf(ra, rb, t)
		r.append([length * t, rr, rr, 0.0, 0.0, band if k % 2 == 1 else 1.0])
	for k in range(1, 3):
		var phi := PI * 0.5 * k / 2.0
		r.append([length + rb * sin(phi) * 0.8, rb * cos(phi), rb * cos(phi)])
	return SmoothMesh.lathe(r, seg)


static func cone(r: float, length: float, seg: int = 4) -> ArrayMesh:
	return SmoothMesh.lathe([[0.0, r, r], [length, 0.0, 0.0]], seg)


## Places a +Y-built part with its base at `a`, pointing at `b`.
static func axis_xf(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(SmoothMesh.between(a, b).basis, a)


## A copy of `m` with every vertex moved by `f` (a bend that keeps
## handedness), its normals rebuilt from the faces. Vertices at the same spot
## (a lathe's seam column) share one normal, so no seam shows; the facing
## follows the old normals carried through the bend.
static func _bent(m: ArrayMesh, f: Callable) -> ArrayMesh:
	var arrays := m.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ref := PackedVector3Array()
	ref.resize(v.size())
	for i in v.size():
		var p: Vector3 = f.call(v[i])
		ref[i] = (Vector3(f.call(v[i] + old_n[i] * 0.002)) - p).normalized()
		v[i] = p
	var acc := {}
	for t in range(0, idx.size(), 3):
		var fn := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		for k in 3:
			var key := Vector3i((v[idx[t + k]] * 20000.0).round())
			acc[key] = acc.get(key, Vector3.ZERO) + fn
	var n := PackedVector3Array()
	n.resize(v.size())
	var agree := 0
	for i in v.size():
		var a: Vector3 = acc.get(Vector3i((v[i] * 20000.0).round()), Vector3.ZERO)
		n[i] = a.normalized() if a.length_squared() > 0.0 else ref[i]
		agree += 1 if n[i].dot(ref[i]) >= 0.0 else -1
	if agree < 0:
		for i in v.size():
			n[i] = -n[i]
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _band(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func _mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


# --- Cockroach ---------------------------------------------------------------------------

## Half-width of the abdomen along the body (Visual z).
static func _roach_w(z: float) -> float:
	var pts := [[0.04, 0.26], [0.2, 0.31], [0.36, 0.31], [0.52, 0.27], [0.66, 0.2], [0.8, 0.11], [0.9, 0.035]]
	if z <= pts[0][0]:
		return pts[0][1]
	for i in pts.size() - 1:
		if z <= pts[i + 1][0]:
			var t := (z - float(pts[i][0])) / (float(pts[i + 1][0]) - float(pts[i][0]))
			return lerpf(pts[i][1], pts[i + 1][1], t * t * (3.0 - 2.0 * t))
	return pts[pts.size() - 1][1]


## The cockroach's control rig and skinned body. `rv` is the Visual with the
## run-3 parts and leg/antenna pivots already built; `tibias` the tibia
## length of each leg row.
static func cockroach(rv: Node3D, tibias: Array) -> MeshInstance3D:
	# --- Control pivots (one bone each) --------------------------------------------
	var thorax := _pivot(rv, rv, "Thorax", Vector3(0, -0.02, -0.05))
	var pron := _pivot(rv, thorax, "Pronotum", Vector3(0, 0.07, -0.42), Vector3(-0.12, 0, 0))
	var head := _pivot(rv, thorax, "Head", Vector3(0, -0.03, -0.6))
	var palps: Array[Node3D] = []
	var palp_tips: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var pp := _pivot(rv, head, "Palp" + ("L" if x < 0.0 else "R"), Vector3(x * 0.055, -0.13, -0.77))
		pp.set_meta(&"side", x)
		palps.append(pp)
		palp_tips.append(_pivot(rv, pp, "Tip", Vector3(x * 0.09, -0.2, -0.87)))
	var wings: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var w := _pivot(rv, thorax, "WingCover" + ("L" if x < 0.0 else "R"), Vector3(x * 0.045, 0.13 + (0.012 if x < 0.0 else 0.0), -0.34))
		w.set_meta(&"side", x)
		wings.append(w)
	var belly := _pivot(rv, thorax, "Belly", Vector3(0, -0.07, 0.1))
	var plate_z := [0.14, 0.29, 0.44, 0.59, 0.72]
	var plates: Array[Node3D] = []
	var prev: Node3D = belly
	for i in plate_z.size():
		var pl := _pivot(rv, prev, "Plate%d" % (i + 1), Vector3(0, -0.06, plate_z[i]))
		plates.append(pl)
		prev = pl
	var cerci: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var c := _pivot(rv, plates[4], "Cercus" + ("L" if x < 0.0 else "R"), Vector3(x * 0.07, -0.04, 0.84), Vector3(-0.22, x * 0.4, 0))
		c.set_meta(&"side", x)
		cerci.append(c)
	var legs: Array[Node3D] = []
	var ankles: Array[Node3D] = []
	for c in rv.get_children():
		if c.has_meta(&"group"):
			legs.append(c)
	for leg in legs:
		var side := float(leg.get_meta(&"side"))
		var row := int(String(leg.name).right(1)) - 1
		var knee := leg.get_node("Knee") as Node3D
		var femur := knee.position.length()
		var tibia := float(tibias[row])
		var ankle := Node3D.new()
		ankle.name = "Ankle"
		knee.add_child(ankle)
		ankle.position = Vector3(side * tibia, 0, 0)
		ankle.rotation = Vector3(0, 0, side * 0.6)
		ankles.append(ankle)
		leg.set_meta(&"femur_len", femur)
		leg.set_meta(&"tibia_len", tibia)
		leg.set_meta(&"tarsus_len", tibia * 0.42)
	var antennae: Array[Node3D] = []
	for c in rv.get_children():
		if c.has_meta(&"base") and String(c.name).begins_with("Antenna"):
			antennae.append(c)
			var tip := c.get_node("Tip") as Node3D
			var tip2 := Node3D.new()
			tip2.name = "Tip2"
			tip.add_child(tip2)
			tip2.position = Vector3(0, 0, -0.6)
			tip2.rotation = Vector3(-0.1, float(c.get_meta(&"side")) * 0.12, 0)
	var plist: Array = [thorax, pron, head, belly]
	plist.append_array(palps)
	plist.append_array(palp_tips)
	plist.append_array(wings)
	plist.append_array(plates)
	plist.append_array(cerci)
	for leg in legs:
		plist.append(leg)
		plist.append(leg.get_node("Knee"))
		plist.append(leg.get_node("Knee/Ankle"))
	for a in antennae:
		plist.append(a)
		plist.append(a.get_node("Tip"))
		plist.append(a.get_node("Tip/Tip2"))
	var cm := CreatureMesh.new(rv, plist)
	var skin := cm.surface(ActorBuilder.mat("roach_skin"), 1.2, 1.8)
	var shell := cm.surface(ActorBuilder.mat("roach_shell"), 1.2, 2.0)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Pronotum: a flat shield, pale rim, a dark butterfly mark ----------------------
	var shield := SmoothMesh.lathe([[-0.036, 0.0, 0.0], [-0.03, 0.30, 0.245], [-0.008, 0.37, 0.30],
		[0.02, 0.335, 0.272], [0.045, 0.25, 0.2], [0.06, 0.13, 0.105], [0.066, 0.0, 0.0]], 26)
	shield = _bent(shield, func(p: Vector3) -> Vector3:
		var front := maxf(-p.z / 0.3, 0.0)
		return Vector3(p.x, p.y - 0.07 * front * front, p.z))
	cm.part(shell, shield, pron, Transform3D.IDENTITY, ROACH_BASE, {"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
		var r := sqrt(pow(p.x / 0.37, 2.0) + pow(p.z / 0.30, 2.0))
		var c := Color(0.55, 0.36, 0.18)
		for sx: float in [-1.0, 1.0]:
			var d := pow((p.x - sx * 0.088) / 0.1, 2.0) + pow((p.z - 0.03) / 0.14, 2.0)
			c = _mix(c, ROACH_SHADOW, smoothstep(1.1, 0.75, d))
		c = _mix(c, Color(0.3, 0.17, 0.07), smoothstep(0.045, 0.02, absf(p.x)) * smoothstep(0.18, 0.08, absf(p.z)))
		if n.y > -0.3:
			c = _mix(c, ROACH_ACCENT, smoothstep(0.7, 0.8, r))
		return c})

	# --- Head, mouthparts, faceted eyes, antenna sockets -------------------------------------
	cm.part_v(skin, ellipsoid(0.19, 0.155, 0.17, 16, 9), head, Transform3D(Basis(), Vector3(0, -0.05, -0.69)), ROACH_BASE,
		{"color_fn": func(_p: Vector3, _n: Vector3, v: Vector3) -> Color:
			return _mix(Color(0.3, 0.17, 0.075), Color(0.47, 0.29, 0.14), smoothstep(-0.76, -0.84, v.z) * smoothstep(0.0, -0.1, v.y))})
	cm.part_v(skin, ellipsoid(0.075, 0.03, 0.05, 10, 5), head, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, -0.16, -0.81)), Color(0.5, 0.3, 0.15))
	for x: float in [-1.0, 1.0]:
		var m0 := Vector3(x * 0.055, -0.17, -0.79)
		var m1 := Vector3(x * 0.005, -0.215, -0.855)
		cm.part_v(skin, SmoothMesh.limb(0.026, 0.01, m0.distance_to(m1), 7, 2), head, SmoothMesh.between(m0, m1), ROACH_SHADOW)
		var axis := Vector3(x * 0.8, 0.2, -0.55).normalized()
		cm.part_v(shell, ellipsoid(0.069, 0.115, 0.086, 12, 8), head,
			Transform3D(Basis.from_euler(Vector3(0, x * 0.3, x * 0.25)), Vector3(x * 0.13, 0.0, -0.72)), ROACH_EYE,
			{"jitter": 0.22, "uv2_fixed": clean, "shade": 0.1, "color_fn": func(_p: Vector3, n: Vector3, _v: Vector3) -> Color:
				return _mix(Color(0.24, 0.17, 0.12), ROACH_EYE, smoothstep(-0.25, 0.1, n.dot(axis)))})
		cm.part_v(skin, ellipsoid(0.038, 0.026, 0.038, 8, 4), head, Transform3D(Basis(), Vector3(x * 0.08, 0.02, -0.78)), Color(0.62, 0.47, 0.3))

	# --- Palps: two segments each, paler ---------------------------------------------------
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var a0 := Vector3(x * 0.055, -0.13, -0.77)
		var a1 := Vector3(x * 0.09, -0.2, -0.87)
		var a2 := Vector3(x * 0.115, -0.275, -0.935)
		cm.part_v(skin, SmoothMesh.limb(0.022, 0.018, a0.distance_to(a1), 6, 2), palps[i], SmoothMesh.between(a0, a1), Color(0.55, 0.36, 0.18))
		cm.part_v(skin, SmoothMesh.limb(0.018, 0.011, a1.distance_to(a2), 6, 2), palp_tips[i], SmoothMesh.between(a1, a2), Color(0.6, 0.42, 0.22))

	# --- Antennae: scape bulb, then a beaded whip in three bones -------------------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var down := Basis(Vector3.RIGHT, -PI * 0.5)
		var col := Color(0.4, 0.23, 0.1)
		cm.part(skin, ellipsoid(0.034, 0.05, 0.034, 6, 4), a, Transform3D(down, Vector3(0, 0, -0.03)), Color(0.5, 0.32, 0.16))
		cm.part(skin, tube(0.024, 0.016, 0.49, 5, 0.055, 0.8), a, Transform3D(down, Vector3(0, 0, -0.06)), col)
		cm.part(skin, tube(0.016, 0.01, 0.6, 5, 0.06, 0.8), tip, Transform3D(down, Vector3.ZERO), col)
		cm.part(skin, tube(0.01, 0.003, 0.58, 5, 0.08, 0.8), tip2, Transform3D(down, Vector3.ZERO), col)

	# --- Wing covers: long veined leaves, left over right -------------------------------------
	for w in wings:
		var x := float(w.get_meta(&"side"))
		var length := 1.08
		var width := 0.205
		var cx := x * 0.095
		var x0 := w.position.x
		var rings: Array = []
		for k in 13:
			var t := float(k) / 12.0
			var hw := width * sqrt(maxf(sin(PI * (0.05 + 0.95 * t)), 0.0)) * (1.0 - 0.25 * t)
			if k == 12:
				hw = 0.0
			rings.append([length * t, hw, 0.022 * hw / width + 0.003, cx, 0.0])
		var leaf := SmoothMesh.lathe(rings, 18)
		leaf = _bent(leaf, func(p: Vector3) -> Vector3:
			# Built along +Y: turn it to lie along +Z (backward), the ring's z
			# becoming height, arched along its length and drooping toward the
			# outer edge.
			var t := p.y / length
			var vx := p.x + x0
			return Vector3(p.x, -p.z + 0.035 * sin(PI * t) - 0.9 * vx * vx * smoothstep(0.0, 0.15, t), p.y))
		cm.part(shell, leaf, w, Transform3D.IDENTITY, ROACH_BASE, {"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var t := clampf(p.z / length, 0.0, 1.0)
			var hw := maxf(width * sqrt(maxf(sin(PI * (0.05 + 0.95 * t)), 0.0)) * (1.0 - 0.25 * t), 0.01)
			var u := (p.x - cx) / hw * x
			var c := Color(0.47, 0.26, 0.11)
			for f: float in [-0.35, 0.05, 0.42]:
				c = _band(c, lerpf(1.0, 0.78, smoothstep(0.07, 0.02, absf(u - f)) * smoothstep(0.08, 0.2, t)))
			c = _mix(c, Color(0.62, 0.4, 0.2), smoothstep(0.8, 0.95, u))
			return c})

	# --- Thorax core and neck (pale skin that shows when the head dips) -------------------------
	cm.part_v(skin, ellipsoid(0.23, 0.125, 0.4, 14, 7), thorax, Transform3D(Basis(), Vector3(0, -0.095, -0.13)), Color(0.24, 0.13, 0.06))
	cm.part_v(skin, ellipsoid(0.12, 0.085, 0.08, 10, 5), thorax, Transform3D(Basis(), Vector3(0, -0.07, -0.57)), ROACH_FLASH)

	# --- Abdomen: five overlapping plates over pale skin ------------------------------------------
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	for i in plates.size():
		var z0 := float(plate_z[i])
		var r: Array = []
		var last := i == plates.size() - 1
		var stops := ([-0.07 if i == 0 else -0.025, 0.0, 0.08, 0.135, 0.152]) if not last else [-0.025, 0.0, 0.07, 0.12, 0.15, 0.17]
		for k in stops.size():
			var s := float(stops[k])
			var w := _roach_w(z0 + s)
			if k == 0:
				w *= 0.93
			elif not last and k == 3:
				w *= 1.04
			elif not last and k == 4:
				w *= 0.97
			if last and k == stops.size() - 1:
				w = 0.0
			r.append([s, w, w * 0.52])
		cm.part_v(shell, SmoothMesh.lathe(r, 16), plates[i], Transform3D(along, Vector3(0, -0.06, z0)), ROACH_BASE,
			{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
				var c := ROACH_BASE
				c = _mix(c, Color(0.53, 0.34, 0.17), smoothstep(-0.3, -0.7, n.y))
				c = _mix(c, ROACH_SHADOW, smoothstep(0.1, 0.14, p.y) if not last else 0.0)
				c = _mix(c, ROACH_SHADOW, smoothstep(0.0, -0.02, p.y))
				return c})
	# The skin between the plates stretches with them: each vertex is shared
	# between the two nearest plates.
	var centers: Array[float] = []
	var bones: Array[int] = []
	for i in plates.size():
		centers.append(float(plate_z[i]) + 0.065)
		bones.append(cm.bone(plates[i]))
	var mem: Array = []
	for k in 12:
		var z := lerpf(0.13, 0.87, float(k) / 11.0)
		var w := _roach_w(z) * 0.9 if k < 11 else 0.0
		mem.append([z - 0.06, w, w * 0.5])
	cm.part_v(skin, SmoothMesh.lathe(mem, 14), belly, Transform3D(along, Vector3(0, -0.065, 0.06)), ROACH_FLASH,
		{"shade": 0.15, "weights_fn": func(p: Vector3) -> Array:
			var z := p.z
			if z <= centers[0]:
				return [PackedInt32Array([bones[0], 0, 0, 0]), PackedFloat32Array([1.0, 0, 0, 0])]
			for i in centers.size() - 1:
				if z <= centers[i + 1]:
					var t := (z - centers[i]) / (centers[i + 1] - centers[i])
					return [PackedInt32Array([bones[i], bones[i + 1], 0, 0]), PackedFloat32Array([1.0 - t, t, 0, 0])]
			return [PackedInt32Array([bones[bones.size() - 1], 0, 0, 0]), PackedFloat32Array([1.0, 0, 0, 0])]})

	# --- Cerci: segmented feelers at the tail ------------------------------------------------------
	for c in cerci:
		cm.part(skin, tube(0.021, 0.003, 0.3, 6, 0.035, 0.75), c, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), Color(0.5, 0.32, 0.16))

	# --- Legs: coxa, femur, tibia with tapered spines, five-bead tarsus, claws ----------------------
	for li in legs.size():
		var leg := legs[li]
		var side := float(leg.get_meta(&"side"))
		var knee := leg.get_node("Knee") as Node3D
		var ankle := ankles[li]
		var femur := float(leg.get_meta(&"femur_len"))
		var tibia := float(leg.get_meta(&"tibia_len"))
		var tl := float(leg.get_meta(&"tarsus_len"))
		var X := Vector3(side, 0, 0)
		var c0 := Vector3(side * -0.01, 0, 0)
		var c1 := Vector3(side * 0.085, -0.025, 0)
		cm.part(skin, SmoothMesh.limb(0.062, 0.045, c0.distance_to(c1), 7, 2, 1.0, 0.72), leg, SmoothMesh.between(c0, c1), Color(0.33, 0.19, 0.08))
		var f0 := X * 0.06
		var f1 := X * femur
		var flen := f0.distance_to(f1)
		cm.part(skin, SmoothMesh.limb(0.04, 0.029, flen, 8, 2, 1.0, 0.78), leg, SmoothMesh.between(f0, f1), ROACH_BASE,
			{"uv": "wrap", "wrap_len": flen + 0.07, "wrap_circ": 0.21, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
				return _mix(ROACH_BASE, ROACH_SHADOW, smoothstep(flen * 0.5 - 0.035, flen * 0.5 + 0.005, p.y))})
		for fr: float in [0.55, 0.85]:
			var b := Vector3(side * femur * fr, -0.018, -0.026)
			cm.part(skin, cone(0.007, 0.05), leg, axis_xf(b, b + Vector3(side * 0.6, -0.45, -0.65).normalized()), ROACH_SHADOW)
		var tlen := tibia
		cm.part(skin, SmoothMesh.limb(0.029, 0.02, tlen, 8, 2, 1.0, 0.85), knee, SmoothMesh.between(Vector3.ZERO, X * tibia), Color(0.4, 0.23, 0.1),
			{"uv": "wrap", "wrap_len": tlen + 0.05, "wrap_circ": 0.15, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
				return _mix(Color(0.4, 0.23, 0.1), ROACH_SHADOW, smoothstep(-tlen * 0.5 + 0.03, -tlen * 0.5 - 0.01, p.y))})
		var spine_col := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return _mix(ROACH_SHADOW, ROACH_ACCENT, smoothstep(0.03, 0.09, p.y))
		for k in 3:
			var fr := 0.25 + 0.24 * k
			for zs: float in [-1.0, 1.0]:
				var b := Vector3(side * tibia * fr, -0.012, zs * 0.016)
				var d := Vector3(side * 0.75, -0.38, zs * 0.55).normalized()
				cm.part(skin, cone(0.0095, 0.085 + 0.012 * k), knee, axis_xf(b, b + d), ROACH_SHADOW, {"color_fn": spine_col})
		for zs: float in [-1.0, 1.0]:
			var b := Vector3(side * tibia * 0.97, -0.01, zs * 0.014)
			cm.part(skin, cone(0.009, 0.1), knee, axis_xf(b, b + Vector3(side * 0.85, -0.45, zs * 0.3).normalized()), ROACH_SHADOW, {"color_fn": spine_col})
		# Tarsus: five beads, darker at each joint.
		var segs := [0.3, 0.18, 0.16, 0.14, 0.22]
		var r: Array = [[-0.012, 0.0, 0.0], [-0.008, 0.012, 0.012], [0.0, 0.017, 0.017]]
		var t := 0.0
		for k in segs.size():
			var sl := float(segs[k]) * tl
			var rr := lerpf(0.019, 0.011, float(k) / 4.0)
			r.append([t + sl * 0.12, rr * 0.7, rr * 0.7, 0.0, 0.0, 0.55])
			r.append([t + sl * 0.5, rr, rr])
			r.append([t + sl * 0.92, rr * 0.88, rr * 0.88])
			t += sl
		r.append([tl + 0.006, 0.007, 0.007])
		r.append([tl + 0.01, 0.0, 0.0])
		var toward := Basis(Vector3.BACK, -side * PI * 0.5)
		cm.part(skin, SmoothMesh.lathe(r, 6), ankle, Transform3D(toward, Vector3.ZERO), Color(0.5, 0.32, 0.16),
			{"uv": "wrap", "wrap_len": tl, "wrap_circ": 0.1})
		var tip := X * tl
		for zs: float in [-1.0, 1.0]:
			cm.part(skin, cone(0.0068, 0.036, 4), ankle, axis_xf(tip, tip + Vector3(side * 0.75, -0.6, zs * 0.35).normalized()), ROACH_SHADOW)
		cm.part(skin, ellipsoid(0.012, 0.007, 0.011, 6, 3), ankle, Transform3D(Basis(), tip + Vector3(side * 0.004, -0.009, 0)), Color(0.66, 0.5, 0.34))

	var body := cm.finish("Body", AABB(Vector3(-1.5, -0.9, -2.8), Vector3(3.0, 1.9, 4.1)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	# Motor settings BugRig reads (docs/creatures/cockroach.md): rears up on
	# its back legs between these speeds; how far the Squeeze drops the body.
	body.get_parent().set_meta(&"motor", {"rear": Vector2(12.5, 14.5), "squeeze_drop": 0.4})
	return body


# --- Shared kit (phase 2: the other seven bugs) --------------------------------------------

## The legs under `v` (pivots carrying a gait group), front row first.
static func legs_of(v: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in v.get_children():
		if c.has_meta(&"group"):
			out.append(c)
	return out


## Adds an Ankle under each leg's Knee (the tarsus joint the rig rolls) and
## the lengths the rig solves with. `tibias`: tibia length per row (as the
## run-3 leg was built); `tarsus`: tarsus length per row (or one for all).
static func rig_legs(v: Node3D, tibias: Array, tarsus: Variant, ankle_rot: float = 0.6) -> Array[Node3D]:
	var legs := legs_of(v)
	for leg in legs:
		var side := float(leg.get_meta(&"side"))
		var row := int(String(leg.name).right(1)) - 1
		var knee := leg.get_node("Knee") as Node3D
		var tibia := float(tibias[row])
		var ankle := Node3D.new()
		ankle.name = "Ankle"
		knee.add_child(ankle)
		ankle.position = Vector3(side * tibia, 0, 0)
		ankle.rotation = Vector3(0, 0, side * ankle_rot)
		leg.set_meta(&"femur_len", knee.position.length())
		leg.set_meta(&"tibia_len", tibia)
		leg.set_meta(&"tarsus_len", float(tarsus[row]) if tarsus is Array else float(tarsus))
	return legs


## A third antenna joint, placed in the Tip's own space.
static func add_tip2(a: Node3D, at: Vector3, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var tip := a.get_node("Tip") as Node3D
	var t2 := Node3D.new()
	t2.name = "Tip2"
	tip.add_child(t2)
	t2.position = at
	t2.rotation = rot
	return t2


## The antennae under `v`.
static func antennae_of(v: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in v.get_children():
		if c.has_meta(&"base") and String(c.name).begins_with("Antenna"):
			out.append(c)
	return out


## Every control pivot a bug's skeleton needs: `extra`, then each leg's hip,
## knee and ankle, then each antenna's base, tip and (if present) Tip2.
static func pivot_list(v: Node3D, extra: Array) -> Array:
	var out: Array = extra.duplicate()
	for leg in legs_of(v):
		out.append(leg)
		out.append(leg.get_node("Knee"))
		out.append(leg.get_node("Knee/Ankle"))
	for a in antennae_of(v):
		out.append(a)
		out.append(a.get_node("Tip"))
		if a.has_node("Tip/Tip2"):
			out.append(a.get_node("Tip/Tip2"))
	return out


## A banded tube from `a` to `b` in `pivot`'s space (ring every `step`).
static func tube_between(cm: CreatureMesh, surf: int, pivot: Node3D, a: Vector3, b: Vector3, ra: float, rb: float,
		col: Color, step: float = 0.05, band: float = 0.8, seg: int = 5, opts: Dictionary = {}) -> void:
	cm.part(surf, tube(ra, rb, a.distance_to(b), seg, step, band), pivot, axis_xf(a, b), col, opts)


## A smooth limb from `a` to `b` in `pivot`'s space.
static func limb_between(cm: CreatureMesh, surf: int, pivot: Node3D, a: Vector3, b: Vector3, ra: float, rb: float,
		col: Color, seg: int = 7, opts: Dictionary = {}) -> void:
	cm.part(surf, SmoothMesh.limb(ra, rb, a.distance_to(b), seg, 2), pivot, SmoothMesh.between(a, b), col, opts)


## A faceted compound eye in the Visual's space: dark core facing `axis`,
## a paler rim, normals jittered so each facet catches its own highlight;
## its UV2 sits on a clean spot of the mud map, so mud never covers it.
static func eye(cm: CreatureMesh, surf: int, pivot: Node3D, at: Vector3, r: Vector3, rot: Vector3, core: Color, rim: Color,
		axis: Vector3, clean: Vector2, seg: int = 12, rings: int = 8, jitter: float = 0.22) -> void:
	var ax := axis.normalized()
	cm.part_v(surf, ellipsoid(r.x, r.y, r.z, seg, rings), pivot, Transform3D(Basis.from_euler(rot), at), core,
		{"jitter": jitter, "uv2_fixed": clean, "shade": 0.1, "color_fn": func(_p: Vector3, n: Vector3, _v: Vector3) -> Color:
			return _mix(rim, core, smoothstep(-0.25, 0.15, n.dot(ax)))})


## Bristles: thin three-sided cones along the segment `a`->`b` (in `pivot`'s
## space), leaning toward `lean`, every one a little different.
static func bristles(cm: CreatureMesh, surf: int, pivot: Node3D, a: Vector3, b: Vector3, count: int, length: float,
		r: float, col: Color, lean: Vector3, spread: float = 0.6, seed_n: int = 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var dir := (b - a).normalized()
	var ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := dir.cross(ref).normalized()
	var w := dir.cross(u)
	for i in count:
		var t := (i + 0.5) / count + rng.randf_range(-0.2, 0.2) / count
		var ang := rng.randf_range(0.0, TAU)
		var out := (u * cos(ang) + w * sin(ang))
		var root := a.lerp(b, t) + out * r
		var d := (out * spread + lean.normalized() + dir * rng.randf_range(-0.2, 0.4)).normalized()
		cm.part(surf, cone(0.0045 * length / 0.06, length * rng.randf_range(0.75, 1.2), 3), pivot, axis_xf(root, root + d), col)


## A jointed leg drawn on its pivots: coxa and femur on the hip, tibia on
## the knee, a beaded tarsus with claws on the ankle (all from the lengths
## rig_legs stored). Style keys (all optional):
##   coxa: [ra, rb, length]   femur: [ra, rb]   tibia: [ra, rb]   tarsus_r: [ra, rb]
##   col, shadow, accent, pad (Color, or null for none), femur_col, tibia_col
##   spines: pairs on the tibia; spine_len; femur_spines; spurs (apical pair)
##   hairs: bristles per segment; hair_len
##   beads: tarsus segments; bands (Color): pale rings at the joints (spiders)
##   claws (default true); pulvilli: twin pads (flies)
##   squash: femur flattening (0..1, for a cricket's hind femur)
static func leg_parts(cm: CreatureMesh, surf: int, leg: Node3D, s: Dictionary) -> void:
	var side := float(leg.get_meta(&"side"))
	var knee := leg.get_node("Knee") as Node3D
	var ankle := knee.get_node("Ankle") as Node3D
	var femur := float(leg.get_meta(&"femur_len"))
	var tibia := float(leg.get_meta(&"tibia_len"))
	var tl := float(leg.get_meta(&"tarsus_len"))
	var col: Color = s.get("col", Color(0.4, 0.25, 0.12))
	var shadow: Color = s.get("shadow", _band(col, 0.45))
	var accent: Color = s.get("accent", col.lightened(0.35))
	var femur_col: Color = s.get("femur_col", col)
	var tibia_col: Color = s.get("tibia_col", col)
	var bands = s.get("bands", null)
	var X := Vector3(side, 0, 0)
	var cx: Array = s.get("coxa", [0.06, 0.044, 0.095])
	var c0 := X * -0.01
	var c1 := Vector3(side * float(cx[2]), -0.025, 0)
	cm.part(surf, SmoothMesh.limb(cx[0], cx[1], c0.distance_to(c1), 7, 2, 1.0, 0.72), leg, SmoothMesh.between(c0, c1), _band(femur_col, 0.8))
	var fr: Array = s.get("femur", [0.04, 0.029])
	var squash := float(s.get("squash", 0.0))
	var f0 := X * float(cx[2]) * 0.7
	var f1 := X * femur
	var flen := f0.distance_to(f1)
	var fsx := 1.0 + squash * 0.7
	cm.part(surf, SmoothMesh.limb(fr[0], fr[1], flen, 8, 2, fsx, 1.0 - squash * 0.45), leg, SmoothMesh.between(f0, f1), femur_col,
		{"uv": "wrap", "wrap_len": flen + 0.07, "wrap_circ": 0.21, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var c := _mix(femur_col, shadow, smoothstep(flen * 0.5 - 0.035, flen * 0.5 + 0.005, p.y))
			if bands != null:
				c = _mix(c, bands, smoothstep(flen * 0.5 - 0.09, flen * 0.5 - 0.05, p.y) * smoothstep(flen * 0.5 + 0.02, flen * 0.5 - 0.01, p.y))
			return c})
	for k in int(s.get("femur_spines", 0)):
		var b := Vector3(side * femur * (0.55 + 0.3 * k), -0.018, -0.026)
		cm.part(surf, cone(0.007, float(s.get("spine_len", 0.08)) * 0.6), leg, axis_xf(b, b + Vector3(side * 0.6, -0.45, -0.65).normalized()), shadow)
	var tbr: Array = s.get("tibia", [0.029, 0.02])
	cm.part(surf, SmoothMesh.limb(tbr[0], tbr[1], tibia, 8, 2, 1.0, 0.85), knee, SmoothMesh.between(Vector3.ZERO, X * tibia), tibia_col,
		{"uv": "wrap", "wrap_len": tibia + 0.05, "wrap_circ": 0.15, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var c := _mix(tibia_col, shadow, smoothstep(-tibia * 0.5 + 0.03, -tibia * 0.5 - 0.01, p.y))
			if bands != null:
				c = _mix(c, bands, smoothstep(tibia * 0.5 - 0.07, tibia * 0.5 - 0.035, p.y))
			return c})
	var spine_col := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
		return _mix(shadow, accent, smoothstep(0.03, 0.09, p.y))
	var sl := float(s.get("spine_len", 0.085))
	var pairs := int(s.get("spines", 0))
	for k in pairs:
		var fr2 := 0.25 + 0.7 * k / maxf(pairs, 1.0)
		for zs: float in [-1.0, 1.0]:
			var b := Vector3(side * tibia * fr2, -0.012, zs * 0.016)
			cm.part(surf, cone(0.0095 * sl / 0.085, sl + 0.012 * k), knee, axis_xf(b, b + Vector3(side * 0.75, -0.38, zs * 0.55).normalized()), shadow, {"color_fn": spine_col})
	if bool(s.get("spurs", pairs > 0)):
		for zs: float in [-1.0, 1.0]:
			var b := Vector3(side * tibia * 0.97, -0.01, zs * 0.014)
			cm.part(surf, cone(0.009 * sl / 0.085, sl * 1.15), knee, axis_xf(b, b + Vector3(side * 0.85, -0.45, zs * 0.3).normalized()), shadow, {"color_fn": spine_col})
	var hairs := int(s.get("hairs", 0))
	if hairs > 0:
		var hl := float(s.get("hair_len", 0.05))
		var hc: Color = s.get("hair_col", shadow)
		bristles(cm, surf, leg, f0, f1, hairs, hl, float(fr[0]) * 0.8, hc, Vector3(side, -0.3, 0.2), 0.7, 11 + int(side * 3.0) + leg.get_index())
		bristles(cm, surf, knee, Vector3.ZERO, X * tibia, hairs, hl, float(tbr[0]) * 0.8, hc, Vector3(side, -0.4, 0.2), 0.7, 23 + int(side * 3.0) + leg.get_index())
	# Tarsus: beads, darker at each joint.
	var beads := int(s.get("beads", 5))
	var tr2: Array = s.get("tarsus_r", [0.019, 0.011])
	var segs: Array = []
	for k in beads:
		segs.append(1.0 / beads * (1.4 if k == 0 else (1.2 if k == beads - 1 else 0.85)))
	var tot := 0.0
	for q: float in segs:
		tot += q
	var r: Array = [[-0.012, 0.0, 0.0], [-0.008, float(tr2[0]) * 0.63, float(tr2[0]) * 0.63], [0.0, float(tr2[0]) * 0.9, float(tr2[0]) * 0.9]]
	var t := 0.0
	for k in beads:
		var seg_l := float(segs[k]) / tot * tl
		var rr := lerpf(tr2[0], tr2[1], float(k) / maxf(beads - 1, 1))
		r.append([t + seg_l * 0.12, rr * 0.7, rr * 0.7, 0.0, 0.0, 0.55])
		r.append([t + seg_l * 0.5, rr, rr])
		r.append([t + seg_l * 0.92, rr * 0.88, rr * 0.88])
		t += seg_l
	r.append([tl + 0.006, float(tr2[1]) * 0.6, float(tr2[1]) * 0.6])
	r.append([tl + 0.01, 0.0, 0.0])
	var tcol: Color = s.get("tarsus_col", col.lightened(0.12))
	cm.part(surf, SmoothMesh.lathe(r, 6), ankle, Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), Vector3.ZERO), tcol,
		{"uv": "wrap", "wrap_len": tl, "wrap_circ": 0.1})
	var tip := X * tl
	if bool(s.get("claws", true)):
		for zs: float in [-1.0, 1.0]:
			cm.part(surf, cone(0.0068, 0.036, 4), ankle, axis_xf(tip, tip + Vector3(side * 0.75, -0.6, zs * 0.35).normalized()), shadow)
	if bool(s.get("pulvilli", false)):
		for zs: float in [-1.0, 1.0]:
			cm.part(surf, ellipsoid(0.014, 0.006, 0.012, 6, 3), ankle, Transform3D(Basis(), tip + Vector3(side * 0.006, -0.01, zs * 0.012)), Color(0.75, 0.68, 0.5))
	var pad = s.get("pad", Color(0.66, 0.5, 0.34))
	if pad != null:
		cm.part(surf, ellipsoid(0.012, 0.007, 0.011, 6, 3), ankle, Transform3D(Basis(), tip + Vector3(side * 0.004, -0.009, 0)), pad)


## A segmented abdomen: overlapping plates (one bone each, chained from
## `belly`) over a pale membrane shared between the two nearest plates, so
## the skin stretches and shows when they part. Plates are lathed along +Z
## at height `y`; `width_fn(z) -> half-width`, `h` the height/width ratio;
## `end_z` where the last plate closes. `col_fn(p, n, i, last) -> Color`.
## `surfs`: a surface per plate where they differ (a firefly's lantern).
static func plated_abdomen(cm: CreatureMesh, shell: int, skin: int, belly: Node3D, plates: Array, plate_z: Array,
		end_z: float, y: float, width_fn: Callable, h: float, col_fn: Callable, membrane: Color, seg: int = 16, surfs: Array = []) -> void:
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	for i in plates.size():
		var z0 := float(plate_z[i])
		var last := i == plates.size() - 1
		var L := (float(plate_z[i + 1]) if not last else end_z) - z0
		var stops := [-0.17 * L if i > 0 else -0.45 * L, 0.0, 0.25 * L, 0.53 * L, 0.9 * L, 1.01 * L] if not last else [-0.17 * L, 0.0, 0.25 * L, 0.47 * L, 0.8 * L, L, 1.13 * L]
		var r: Array = []
		for k in stops.size():
			var sz := float(stops[k])
			var w := float(width_fn.call(z0 + sz))
			if k == 0:
				w *= 0.93
			elif not last and k == 4:
				w *= 1.04
			elif not last and k == 5:
				w *= 0.97
			if last and k == stops.size() - 1:
				w = 0.0
			r.append([sz, w, w * h])
		var idx := i
		var ps := int(surfs[i]) if i < surfs.size() else shell
		cm.part_v(ps, SmoothMesh.lathe(r, seg), plates[i], Transform3D(along, Vector3(0, y, z0)), membrane,
			{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color: return col_fn.call(p, n, idx, last)})
	var centers: Array[float] = []
	var bones: Array[int] = []
	for i in plates.size():
		var L2 := (float(plate_z[i + 1]) if i < plates.size() - 1 else end_z) - float(plate_z[i])
		centers.append(float(plate_z[i]) + 0.45 * L2)
		bones.append(cm.bone(plates[i]))
	var mem: Array = []
	var z_a := float(plate_z[0]) - 0.01
	for k in 12:
		var z := lerpf(z_a, end_z, float(k) / 11.0)
		var w := float(width_fn.call(z)) * 0.84 if k < 11 else 0.0
		mem.append([z - z_a, w, w * h * 0.95])
	cm.part_v(skin, SmoothMesh.lathe(mem, maxi(seg - 2, 8)), belly, Transform3D(along, Vector3(0, y - 0.005, z_a)), membrane,
		{"shade": 0.15, "weights_fn": func(p: Vector3) -> Array:
			var z := p.z
			if z <= centers[0]:
				return [PackedInt32Array([bones[0], 0, 0, 0]), PackedFloat32Array([1.0, 0, 0, 0])]
			for i in centers.size() - 1:
				if z <= centers[i + 1]:
					var tt := (z - centers[i]) / (centers[i + 1] - centers[i])
					return [PackedInt32Array([bones[i], bones[i + 1], 0, 0]), PackedFloat32Array([1.0 - tt, tt, 0, 0])]
			return [PackedInt32Array([bones[bones.size() - 1], 0, 0, 0]), PackedFloat32Array([1.0, 0, 0, 0])]})


## Linear interpolation through [z, value] points (smoothstep between).
static func profile(pts: Array, z: float) -> float:
	if z <= float(pts[0][0]):
		return float(pts[0][1])
	for i in pts.size() - 1:
		if z <= float(pts[i + 1][0]):
			var t := (z - float(pts[i][0])) / (float(pts[i + 1][0]) - float(pts[i][0]))
			return lerpf(pts[i][1], pts[i + 1][1], t * t * (3.0 - 2.0 * t))
	return float(pts[pts.size() - 1][1])


## A see-through veined wing on `pivot`, built in the pivot's own space
## from `root` out along `dir` (in the pivot's xz plane), `length` long and
## `width` wide (widest at `widest` along it). Veins run root to tip; the
## leading edge is darker; the membrane's alpha lives in the vertex colour.
static func wing(cm: CreatureMesh, surf: int, pivot: Node3D, root: Vector3, dir: Vector3, length: float, width: float,
		membrane: Color, vein: Color, s: Dictionary = {}) -> void:
	var widest := float(s.get("widest", 0.55))
	var veins: Array = s.get("veins", [-0.55, -0.15, 0.2, 0.5])
	var thick := float(s.get("thick", 0.004))
	var rings: Array = []
	for k in 15:
		var t := float(k) / 14.0
		var hw := width * pow(sin(PI * clampf(t * 0.5 / widest if t < widest else 0.5 + (t - widest) * 0.5 / (1.0 - widest), 0.0, 1.0)), 0.7)
		hw = maxf(hw, 0.012 * (1.0 - t)) if k < 14 else 0.0
		rings.append([length * t, hw, thick + 0.002 * (1.0 - t)])
	var leaf := SmoothMesh.lathe(rings, 14)
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	var bx := d.cross(Vector3.UP).normalized()
	# The leading (front) edge is the darker one, on either side.
	var fs := 1.0 if bx.z >= 0.0 else -1.0
	# Built along +Y with its width on X: turn it so +Y runs along `dir`, X
	# across it in the plane and Z up.
	var xf := Transform3D(Basis(bx, d, Vector3.UP), root)
	cm.part(surf, leaf, pivot, xf, membrane, {"shade": 0.0, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
		var t := clampf(p.y / length, 0.0, 1.0)
		var hw := maxf(width * pow(sin(PI * clampf(t * 0.5 / widest if t < widest else 0.5 + (t - widest) * 0.5 / (1.0 - widest), 0.0, 1.0)), 0.7), 0.01)
		var u := p.x / hw * fs
		var c := membrane
		var on := 0.0
		for f: float in veins:
			on = maxf(on, smoothstep(0.07, 0.025, absf(u - f * (1.0 - 0.3 * t))))
		on = maxf(on, smoothstep(0.82, 0.95, -u) * 0.9)
		on = maxf(on, smoothstep(0.08, 0.03, absf(t - 0.42)) * smoothstep(0.6, 0.3, absf(u)) * 0.8)
		c = c.lerp(vein, on)
		c.a = lerpf(membrane.a, vein.a, on) + 0.12 * smoothstep(0.85, 1.0, absf(u))
		return c})


## limb_between with the ends given in the Visual's space.
static func limb_v(cm: CreatureMesh, surf: int, pivot: Node3D, a: Vector3, b: Vector3, ra: float, rb: float,
		col: Color, seg: int = 7, opts: Dictionary = {}) -> void:
	var inv := cm.rest_global(pivot).affine_inverse()
	limb_between(cm, surf, pivot, inv * a, inv * b, ra, rb, col, seg, opts)


## tube_between with the ends given in the Visual's space.
static func tube_v(cm: CreatureMesh, surf: int, pivot: Node3D, a: Vector3, b: Vector3, ra: float, rb: float,
		col: Color, step: float = 0.05, band: float = 0.8, seg: int = 5, opts: Dictionary = {}) -> void:
	var inv := cm.rest_global(pivot).affine_inverse()
	tube_between(cm, surf, pivot, inv * a, inv * b, ra, rb, col, step, band, seg, opts)


## A wing-beat blur: a faint see-through fan over the stroke (+-`sweep` about
## the body's long axis), `length` long along `dir`, in `pivot`'s space. The
## rig shows it only while the wings beat (and never in reduced motion).
static func wing_blur(cm: CreatureMesh, surf: int, pivot: Node3D, root: Vector3, dir: Vector3, length: float, sweep: float, tint: Color) -> void:
	var d := dir.normalized()
	var na := 12
	var nr := 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nr + 1:
		var r := length * (0.08 + 0.92 * float(j) / nr)
		for i in na + 1:
			st.add_vertex(root + Basis(Vector3.BACK, lerpf(-sweep, sweep, float(i) / na)) * d * r)
	for j in nr:
		for i in na:
			var a := j * (na + 1) + i
			var b := a + na + 1
			for q: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(q)
	st.generate_normals()
	cm.part(surf, st.commit(), pivot, Transform3D.IDENTITY, tint, {"shade": 0.0, "color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
		var k := (p - root).length() / length
		return Color(tint.r, tint.g, tint.b, 0.03 + tint.a * k * k)})


## A shaped plate: its outline in plan runs from `x_lo(z)` to `x_hi(z)` for z
## in z0..z1 (in the space it is placed in), its top at `y_fn(x, z)`, `thick`
## deep (thinner toward the rims), with closed rims. For shields, wing cases
## and pronota whose outline matters more than a lathe can give.
static func slab(x_lo: Callable, x_hi: Callable, z0: float, z1: float, y_fn: Callable, thick: float, nu: int = 12, nv: int = 18) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := nu + 1
	for layer in 2:
		for j in nv + 1:
			var z := lerpf(z0, z1, float(j) / nv)
			var a := float(x_lo.call(z))
			var b := float(x_hi.call(z))
			for i in w:
				var u := float(i) / nu
				var x := lerpf(a, b, u)
				var y := float(y_fn.call(x, z))
				if layer == 1:
					y -= thick * (0.35 + 0.65 * sin(PI * u))
				st.add_vertex(Vector3(x, y, z))
	var bot := (nv + 1) * w
	for j in nv:
		for i in nu:
			var a := j * w + i
			var b := a + w
			# Top faces up, bottom down (front faces wind clockwise).
			for q: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(q)
			for q: int in [bot + a, bot + b, bot + a + 1, bot + a + 1, bot + b, bot + b + 1]:
				st.add_index(q)
	# Rims: the two long sides, then the two ends.
	for j in nv:
		for side in 2:
			var i := 0 if side == 0 else nu
			var t0 := j * w + i
			var t1 := t0 + w
			if side == 0:
				for q: int in [t0, t1, bot + t0, bot + t0, t1, bot + t1]:
					st.add_index(q)
			else:
				for q: int in [t0, bot + t0, t1, bot + t0, bot + t1, t1]:
					st.add_index(q)
	for i in nu:
		for end in 2:
			var t0 := i if end == 0 else nv * w + i
			if end == 0:
				for q: int in [t0, bot + t0, t0 + 1, bot + t0, bot + t0 + 1, t0 + 1]:
					st.add_index(q)
			else:
				for q: int in [t0, t0 + 1, bot + t0, bot + t0, t0 + 1, bot + t0 + 1]:
					st.add_index(q)
	st.generate_normals()
	return st.commit()

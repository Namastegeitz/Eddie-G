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
	var pivot_list: Array = [thorax, pron, head, belly]
	pivot_list.append_array(palps)
	pivot_list.append_array(palp_tips)
	pivot_list.append_array(wings)
	pivot_list.append_array(plates)
	pivot_list.append_array(cerci)
	for leg in legs:
		pivot_list.append(leg)
		pivot_list.append(leg.get_node("Knee"))
		pivot_list.append(leg.get_node("Knee/Ankle"))
	for a in antennae:
		pivot_list.append(a)
		pivot_list.append(a.get_node("Tip"))
		pivot_list.append(a.get_node("Tip/Tip2"))
	var cm := CreatureMesh.new(rv, pivot_list)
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

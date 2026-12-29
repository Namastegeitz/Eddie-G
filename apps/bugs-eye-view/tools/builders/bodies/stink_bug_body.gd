class_name StinkBugBody
## Run 4, phase 2: the stink bug's skinned body (motor card
## docs/creatures/stink_bug.md). A marbled shield bug: pointed shoulders on a
## wide pronotum, a big scutellum triangle, leathery wing halves with dark
## veined membrane tips, banded abdomen edges, five-part antennae with cream
## bands, a beak folded under the body, red-brown eyes and two ocelli.

const BASE := Color(0.43, 0.36, 0.27)
const SHADOW := Color(0.17, 0.13, 0.09)
const CREAM := Color(0.86, 0.8, 0.64)
const FLASH := Color(0.33, 0.5, 0.47)
const EYE := Color(0.3, 0.07, 0.05)
const UNDER := Color(0.7, 0.64, 0.5)


## A cheap repeatable noise in 0..1 from a position (marbling, pits).
static func _hash(p: Vector3) -> float:
	var h := sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453
	return h - floorf(h)


static func _marble(c: Color, p: Vector3) -> Color:
	var n := _hash((p * 14.0).floor()) * 0.6 + _hash((p * 32.0).floor()) * 0.4
	c = c.lerp(SHADOW, smoothstep(0.66, 0.94, n) * 0.28)
	c = c.lerp(c.lightened(0.14), smoothstep(0.3, 0.06, n) * 0.3)
	# Fine dark punctures all over, a few coppery-teal ones that catch the light.
	c = c.lerp(SHADOW, smoothstep(0.86, 0.96, _hash((p * 61.0).floor())) * 0.35)
	return c.lerp(FLASH, smoothstep(0.94, 0.99, _hash((p * 41.0).floor())) * 0.6)


## The scutellum's half-width along the body.
static func _scut_w(z: float) -> float:
	if z < -0.05:
		return 0.21
	if z < 0.28:
		return lerpf(0.21, 0.055, (z + 0.05) / 0.33)
	return 0.055 * sqrt(maxf(1.0 - (z - 0.28) / 0.06, 0.0))


## The pronotum's half-width: a narrow neck, pointed shoulders.
static func _pro_w(z: float) -> float:
	if z < -0.48:
		return lerpf(0.13, 0.2, (z + 0.53) / 0.05)
	if z < -0.2:
		return lerpf(0.2, 0.57, (z + 0.48) / 0.28)
	return lerpf(0.57, 0.44, (z + 0.2) / 0.07)


static func _abd_w(z: float) -> float:
	return BugBodies.profile([[-0.12, 0.42], [0.05, 0.5], [0.32, 0.5], [0.5, 0.42], [0.64, 0.27], [0.74, 0.08]], z)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.02, -0.25))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.06, -0.5))
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, 0.0, -0.1))
	var plate_z := [-0.08, 0.1, 0.26, 0.42, 0.56]
	var plates: Array[Node3D] = []
	var prev: Node3D = belly
	for i in plate_z.size():
		var pl := BugBodies._pivot(v, prev, "Plate%d" % (i + 1), Vector3(0, -0.01, plate_z[i]))
		plates.append(pl)
		prev = pl
	var covers: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var w := BugBodies._pivot(v, thorax, "WingCover" + ("L" if x < 0.0 else "R"), Vector3(x * 0.03, 0.115 + (0.008 if x < 0.0 else 0.0), -0.12))
		w.set_meta(&"side", x)
		covers.append(w)
	BugBodies.rig_legs(v, [0.32, 0.32, 0.32], 0.13)
	var antennae := BugBodies.antennae_of(v)
	for a in antennae:
		BugBodies.add_tip2(a, Vector3(0, 0, -0.2))
	var extra: Array = [thorax, head, belly]
	extra.append_array(plates)
	extra.append_array(covers)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var shell := cm.surface(ActorBuilder.mat("bug_matte"), 1.2, 1.8)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Pronotum: a flat shield with pointed shoulders, a pale band along the front ----------
	var pro := BugBodies.slab(func(z: float) -> float: return -_pro_w(z), func(z: float) -> float: return _pro_w(z), -0.53, -0.13,
		func(x: float, z: float) -> float:
			return 0.06 + 0.1 * pow(maxf(1.0 - pow(x / 0.6, 2.0), 0.0), 0.6) * (0.55 + 0.45 * smoothstep(-0.53, -0.22, z)), 0.05, 16, 12)
	cm.part_v(shell, pro, thorax, Transform3D.IDENTITY, BASE,
		{"color_fn": func(p: Vector3, n: Vector3, pv: Vector3) -> Color:
			var c := _marble(BASE, pv)
			c = c.lerp(CREAM, smoothstep(-0.47, -0.51, p.z) * 0.45)
			# Dark shoulder tips and a fine dark rim.
			c = c.lerp(SHADOW, smoothstep(0.45, 0.56, absf(p.x)) * 0.5)
			if n.y < -0.3:
				c = UNDER.lerp(SHADOW, 0.2)
			return c})
	# Underside of the thorax (pale) and the neck.
	cm.part_v(skin, BugBodies.ellipsoid(0.3, 0.1, 0.24, 14, 6), thorax, Transform3D(Basis(), Vector3(0, -0.04, -0.28)), UNDER)
	cm.part_v(skin, BugBodies.ellipsoid(0.1, 0.06, 0.08, 8, 5), thorax, Transform3D(Basis(), Vector3(0, 0.03, -0.49)), Color(0.6, 0.53, 0.4))

	# --- Head: small, pointed, eyes bulging at the sides, two ocelli, a long beak ----------------
	var hm := BugBodies.ellipsoid(0.115, 0.06, 0.14, 14, 7)
	hm = BugBodies._bent(hm, func(p: Vector3) -> Vector3:
		var front := smoothstep(0.0, -0.14, p.z)
		return Vector3(p.x * (1.0 - 0.45 * front), p.y, p.z))
	cm.part_v(shell, hm, head, Transform3D(Basis(), Vector3(0, 0.06, -0.62)), BASE,
		{"color_fn": func(p: Vector3, _n: Vector3, pv: Vector3) -> Color:
			var c := _marble(BASE, pv)
			# The pale centre lobe (tylus) between the two side lobes.
			return c.lerp(CREAM, smoothstep(0.02, 0.008, absf(p.x)) * smoothstep(0.0, -0.08, p.z) * 0.4)})
	for x: float in [-1.0, 1.0]:
		BugBodies.eye(cm, shell, head, Vector3(x * 0.112, 0.085, -0.56), Vector3(0.048, 0.05, 0.052), Vector3.ZERO,
			EYE, Color(0.5, 0.25, 0.15), Vector3(x, 0.3, -0.2), clean, 10, 6, 0.18)
		cm.part_v(shell, BugBodies.ellipsoid(0.016, 0.012, 0.016, 6, 3), head, Transform3D(Basis(), Vector3(x * 0.045, 0.115, -0.53)), Color(0.75, 0.18, 0.12),
			{"uv2_fixed": clean})
		cm.part_v(skin, BugBodies.ellipsoid(0.025, 0.02, 0.025, 6, 3), head, Transform3D(Basis(), Vector3(x * 0.07, 0.05, -0.7)), Color(0.5, 0.42, 0.3))
	BugBodies.tube_v(cm, skin, head, Vector3(0, -0.01, -0.7), Vector3(0, -0.09, -0.48), 0.018, 0.015, Color(0.35, 0.28, 0.2), 0.06, 0.8, 5)
	BugBodies.tube_v(cm, skin, head, Vector3(0, -0.09, -0.48), Vector3(0, -0.1, -0.22), 0.015, 0.011, Color(0.3, 0.24, 0.17), 0.06, 0.8, 5)

	# --- Antennae: five segments, cream bands at the base of the last two -----------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var col := Color(0.38, 0.3, 0.21)
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.01), Vector3(0, 0, -0.09), 0.026, 0.024, Color(0.45, 0.37, 0.27), 0.08, 1.0, 6)
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.09), Vector3(0, 0, -0.3), 0.019, 0.022, col, 0.2, 0.8, 6)
		BugBodies.tube_between(cm, skin, tip, Vector3.ZERO, Vector3(0, 0, -0.2), 0.02, 0.021, col, 0.2, 0.8, 6)
		for k in 2:
			var z0 := -0.16 * k
			var band := func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
				return CREAM.lerp(Color(0.24, 0.19, 0.13), smoothstep(0.035, 0.06, p.y))
			cm.part(skin, BugBodies.tube(0.02, 0.016, 0.16, 6, 0.04, 1.0), tip2, BugBodies.axis_xf(Vector3(0, 0, z0), Vector3(0, 0, z0 - 0.16)), col, {"color_fn": band})

	# --- Scutellum: the big triangle down the back, two pale spots at its base -----------------
	var scu := BugBodies.slab(func(z: float) -> float: return -_scut_w(z), func(z: float) -> float: return _scut_w(z), -0.16, 0.34,
		func(x: float, z: float) -> float:
			return 0.15 + 0.035 * (1.0 - pow(x / 0.22, 2.0)) - 0.03 * smoothstep(0.0, 0.34, z), 0.04, 14, 20)
	cm.part_v(shell, scu, belly, Transform3D.IDENTITY, BASE,
		{"color_fn": func(p: Vector3, _n: Vector3, pv: Vector3) -> Color:
			var c := _marble(BASE.lerp(Color(0.5, 0.4, 0.28), 0.5), pv)
			for sx: float in [-1.0, 1.0]:
				c = c.lerp(CREAM, smoothstep(0.05, 0.03, Vector2(p.x - sx * 0.12, p.z + 0.1).length()) * 0.9)
			c = c.lerp(CREAM, smoothstep(0.25, 0.31, p.z) * 0.7)
			# A dark rim round the triangle.
			return c.lerp(SHADOW, smoothstep(0.75, 0.97, absf(p.x) / maxf(_scut_w(p.z), 0.01)) * 0.7)})

	# --- Hemelytra: leathery halves along the scutellum, dark veined membranes overlapping ------
	for w in covers:
		var x := float(w.get_meta(&"side"))
		var inner := func(z: float) -> float:
			var e := _scut_w(minf(z, 0.3)) - 0.012
			return lerpf(e, -0.05, smoothstep(0.3, 0.42, z))
		var outer := func(z: float) -> float:
			return maxf(_abd_w(z) - 0.06, 0.02)
		var lo := func(z: float) -> float: return float(inner.call(z)) if x > 0.0 else -float(outer.call(z))
		var hi := func(z: float) -> float: return float(outer.call(z)) if x > 0.0 else -float(inner.call(z))
		var lift := 0.0 if x > 0.0 else 0.005
		var hem := BugBodies.slab(lo, hi, -0.13, 0.74, func(px: float, z: float) -> float:
			return 0.157 + lift - 0.22 * px * px - 0.035 * smoothstep(0.3, 0.74, z), 0.014, 10, 22)
		cm.part_v(shell, hem, w, Transform3D.IDENTITY, BASE, {"color_fn": func(p: Vector3, n: Vector3, pv: Vector3) -> Color:
			if n.y < -0.3:
				return UNDER.lerp(SHADOW, 0.4)
			var c := _marble(Color(0.46, 0.35, 0.25), pv)
			# The membrane: past a diagonal line, smoky dark with pale veins.
			var mem := smoothstep(0.36, 0.42, p.z - 0.18 * absf(p.x))
			var vein := smoothstep(0.014, 0.004, absf(fposmod(p.x * 14.0 + p.z * 3.0, 1.0) - 0.5) / 14.0)
			c = c.lerp(Color(0.11, 0.085, 0.06).lerp(Color(0.5, 0.41, 0.29), vein * 0.75), mem)
			# A dark line where corium meets membrane.
			return c.lerp(SHADOW, smoothstep(0.02, 0.0, absf(p.z - 0.18 * absf(p.x) - 0.38)) * 0.6)})

	# --- Abdomen: five wide plates, the edges banded cream and dark (connexivum) ---------------
	BugBodies.plated_abdomen(cm, shell, skin, belly, plates, plate_z, 0.76, -0.01, func(z: float) -> float: return _abd_w(z), 0.26,
		func(p: Vector3, n: Vector3, _i: int, last: bool) -> Color:
			var c := UNDER
			if n.y > -0.2:
				var edge := smoothstep(0.72, 0.9, absf(p.x) / maxf(_abd_w(p.y), 0.05))
				var L := 0.17
				var dark := 1.0 if fposmod(p.y, L) < L * 0.5 else 0.0
				c = BASE.lerp(SHADOW if dark > 0.5 else CREAM, edge * 0.85)
			if last:
				c = c.lerp(SHADOW, 0.15)
			return c, Color(0.78, 0.72, 0.56), 18)

	# --- Legs: banded femora, three-part tarsi -------------------------------------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.05, 0.04, 0.08], "femur": [0.038, 0.03], "tibia": [0.027, 0.02],
			"tarsus_r": [0.017, 0.012], "col": Color(0.46, 0.38, 0.28), "shadow": SHADOW, "accent": CREAM, "spines": 0,
			"spurs": false, "hairs": 4, "hair_len": 0.03, "hair_col": Color(0.3, 0.24, 0.17), "beads": 3, "bands": CREAM,
			"pad": Color(0.55, 0.47, 0.34)})

	var body := cm.finish("Body", AABB(Vector3(-1.4, -0.9, -2.0), Vector3(2.8, 1.9, 3.4)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "stink", "antenna_spread": 1.2, "habit": "tremor", "habit_len": 1.8})
	return body

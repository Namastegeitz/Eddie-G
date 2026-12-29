class_name FireflyBody
## Run 4, phase 2: the firefly's skinned body (motor card
## docs/creatures/firefly.md). A lantern beetle: a rose-orange pronotum hood
## with a dark centre spot hiding most of the head, big dark eyes, saw-toothed
## antennae, soft dark wing cases with a pale yellow rim, smoky hind wings
## folded away beneath them, and a two-segment lantern at the tail that
## breathes light while it flies.

const BASE := Color(0.13, 0.1, 0.08)
const SHADOW := Color(0.04, 0.03, 0.03)
const ORANGE := Color(0.93, 0.47, 0.28)
const RIM := Color(0.88, 0.8, 0.46)
const LANTERN := Color(0.92, 0.95, 0.62)
const EYE := Color(0.05, 0.04, 0.04)
const WING := Color(0.55, 0.48, 0.4, 0.3)
const VEIN := Color(0.2, 0.15, 0.1, 0.85)


static func _abd_w(z: float) -> float:
	return BugBodies.profile([[0.0, 0.17], [0.15, 0.2], [0.45, 0.2], [0.7, 0.17], [0.88, 0.12], [0.98, 0.03]], z)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.05, -0.15))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.04, -0.44))
	var covers: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var w := BugBodies._pivot(v, thorax, "WingCover" + ("L" if x < 0.0 else "R"), Vector3(x * 0.02, 0.2 + (0.006 if x < 0.0 else 0.0), -0.22))
		w.set_meta(&"side", x)
		covers.append(w)
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, 0.0, 0.0))
	var plate_z := [0.02, 0.2, 0.38, 0.56, 0.74]
	var plates: Array[Node3D] = []
	var prev: Node3D = belly
	for i in plate_z.size():
		var pl := BugBodies._pivot(v, prev, "Plate%d" % (i + 1), Vector3(0, 0.0, plate_z[i]))
		plates.append(pl)
		prev = pl
	var wings: Array[Node3D] = [v.get_node("WingL") as Node3D, v.get_node("WingR") as Node3D]
	var blurs: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		blurs.append(BugBodies._pivot(v, thorax, "Blur" + ("L" if x < 0.0 else "R"), Vector3(x * 0.15, 0.19, 0.0)))
	BugBodies.rig_legs(v, [0.3, 0.3, 0.3], 0.13)
	var antennae := BugBodies.antennae_of(v)
	for a in antennae:
		BugBodies.add_tip2(a, Vector3(0, 0, -0.17))
	var extra: Array = [thorax, head, belly]
	extra.append_array(covers)
	extra.append_array(plates)
	extra.append_array(wings)
	extra.append_array(blurs)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var matte := cm.surface(ActorBuilder.mat("bug_matte"), 1.2, 1.8)
	var wing := cm.surface(ActorBuilder.mat("bug_wing"), 1.0, 1.0)
	var glow := cm.surface(ActorBuilder.mat("bug_glow"), 1.0, 1.0)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Pronotum: a rose-orange hood over the head, a dark centre spot, a clear front rim ----
	var pm := BugBodies.ellipsoid(0.22, 0.09, 0.2, 18, 9)
	pm = BugBodies._bent(pm, func(p: Vector3) -> Vector3:
		# The hood's front edge curls down over the head.
		var front := smoothstep(-0.05, -0.2, p.z)
		return Vector3(p.x, p.y - 0.05 * front * smoothstep(0.0, 0.09, p.y + 0.05), p.z - 0.03 * front))
	cm.part_v(matte, pm, thorax, Transform3D(Basis(), Vector3(0, 0.15, -0.37)), ORANGE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := ORANGE.lerp(Color(0.98, 0.62, 0.5), smoothstep(0.1, 0.2, Vector2(p.x, p.z).length()) * 0.4)
			c = c.lerp(SHADOW, smoothstep(0.075, 0.05, Vector2(p.x * 1.2, p.z + 0.02).length()) * smoothstep(-0.3, 0.3, n.y))
			# The clear window at the front, where the eyes look through.
			c = c.lerp(Color(0.6, 0.45, 0.35), smoothstep(-0.12, -0.19, p.z) * 0.5)
			return c.lerp(SHADOW, smoothstep(-0.3, -0.8, n.y) * 0.6)})
	cm.part_v(skin, BugBodies.ellipsoid(0.15, 0.11, 0.24, 12, 6), thorax, Transform3D(Basis(), Vector3(0, 0.03, -0.2)), BASE)
	# The sternum underneath, where the legs join.
	cm.part_v(skin, BugBodies.ellipsoid(0.14, 0.08, 0.22, 12, 6), thorax, Transform3D(Basis(), Vector3(0, -0.11, -0.16)), SHADOW.lerp(BASE, 0.6))

	# --- Head: small and dark, big eyes, tucked under the hood ---------------------------------
	cm.part_v(matte, BugBodies.ellipsoid(0.1, 0.09, 0.1, 12, 6), head, Transform3D(Basis(), Vector3(0, 0.05, -0.53)), BASE)
	for x: float in [-1.0, 1.0]:
		BugBodies.eye(cm, matte, head, Vector3(x * 0.085, 0.06, -0.57), Vector3(0.06, 0.07, 0.065), Vector3.ZERO,
			EYE, Color(0.4, 0.36, 0.3), Vector3(x, 0.15, -0.45), clean, 12, 7, 0.22)
		cm.part_v(skin, BugBodies.ellipsoid(0.02, 0.015, 0.025, 6, 3), head, Transform3D(Basis(), Vector3(x * 0.03, -0.02, -0.62)), Color(0.4, 0.3, 0.22))

	# --- Antennae: saw-toothed, eleven segments ----------------------------------------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var side := float(a.get_meta(&"side", 1.0))
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.005), Vector3(0, 0, -0.3), 0.016, 0.013, BASE, 0.06, 0.8, 5)
		BugBodies.tube_between(cm, skin, tip, Vector3.ZERO, Vector3(0, 0, -0.17), 0.013, 0.011, BASE, 0.06, 0.8, 5)
		BugBodies.tube_between(cm, skin, tip2, Vector3.ZERO, Vector3(0, 0, -0.18), 0.011, 0.007, BASE, 0.06, 0.8, 5)
		var pieces := [[a, 0.06, 0.3], [tip, 0.03, 0.17], [tip2, 0.03, 0.17]]
		for pc: Array in pieces:
			var node: Node3D = pc[0]
			var z := float(pc[1])
			while z < float(pc[2]):
				# Each tooth sticks out to the inner side, flat.
				cm.part(skin, BugBodies.ellipsoid(0.026, 0.008, 0.02, 6, 3), node, Transform3D(Basis(Vector3.UP, -side * 0.5), Vector3(-side * 0.014, 0, -z)), Color(0.18, 0.14, 0.1))
				z += 0.06

	# --- Wing cases: soft, dark, a pale yellow rim, fine lengthwise ribs ------------------------
	for w in covers:
		var x := float(w.get_meta(&"side"))
		var length := 0.86
		var width := 0.2
		var cx := x * 0.1
		var x0 := w.position.x
		var rings: Array = []
		for k in 13:
			var t := float(k) / 12.0
			var hw := width * sqrt(maxf(sin(PI * (0.1 + 0.9 * t)), 0.0)) * (1.0 - 0.1 * t)
			if k == 12:
				hw = 0.0
			rings.append([length * t, hw, 0.01, cx, 0.0])
		var leaf := BugBodies._bent(SmoothMesh.lathe(rings, 16), func(p: Vector3) -> Vector3:
			var vx := absf(p.x + x0)
			return Vector3(p.x, -p.z + 0.03 * sin(PI * p.y / length) - 0.9 * maxf(vx - 0.1, 0.0) * maxf(vx - 0.1, 0.0) * 6.0, p.y))
		cm.part(matte, leaf, w, Transform3D.IDENTITY, BASE, {"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var u := absf(p.x + x0)
			var t := clampf(p.z / length, 0.0, 1.0)
			var hw := width * sqrt(maxf(sin(PI * (0.1 + 0.9 * t)), 0.0)) * (1.0 - 0.1 * t)
			var c := BASE.lerp(Color(0.2, 0.16, 0.12), smoothstep(0.012, 0.004, absf(fposmod(u * 30.0, 1.0) - 0.5) / 30.0) * 0.5)
			# The pale rim on the outer edge and along the seam.
			c = c.lerp(RIM, smoothstep(hw * 0.75, hw * 0.92, absf(p.x - cx)) * float(u > 0.1))
			return c.lerp(RIM, smoothstep(0.014, 0.006, u) * 0.5)})

	# --- Abdomen: three dark plates, then the two lantern plates ---------------------------------
	BugBodies.plated_abdomen(cm, matte, skin, belly, plates, plate_z, 0.98, 0.0, func(z: float) -> float: return _abd_w(z), 0.8,
		func(_p: Vector3, n: Vector3, i: int, _last: bool) -> Color:
			if i >= 3:
				return LANTERN.lerp(Color(0.75, 0.8, 0.45), smoothstep(0.3, 0.9, n.y) * 0.3)
			return BASE.lerp(Color(0.3, 0.22, 0.16), smoothstep(-0.2, -0.8, n.y) * 0.6), Color(0.4, 0.32, 0.22), 16,
		[matte, matte, matte, glow, glow])

	# --- Hind wings: smoky, folded away under the cases until it flies ---------------------------
	for w in wings:
		var s := -1.0 if String(w.name).ends_with("L") else 1.0
		BugBodies.wing(cm, wing, w, Vector3(0, -0.05, 0), Vector3(s, 0, 0.2), 0.8, 0.24, WING, VEIN, {"widest": 0.5, "thick": 0.003})

	for bl in blurs:
		var s := -1.0 if String(bl.name).ends_with("L") else 1.0
		BugBodies.wing_blur(cm, wing, bl, Vector3.ZERO, Vector3(s, 0, 0.2), 0.8, 0.9, Color(0.85, 0.86, 0.9, 0.12))

	# --- Legs: slender, dark, pale knees -------------------------------------------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.04, 0.032, 0.06], "femur": [0.032, 0.024], "tibia": [0.022, 0.017],
			"tarsus_r": [0.016, 0.011], "col": BASE, "shadow": SHADOW, "accent": RIM, "bands": Color(0.45, 0.35, 0.22),
			"spines": 0, "spurs": false, "hairs": 3, "hair_len": 0.03, "hair_col": Color(0.4, 0.33, 0.25), "beads": 4,
			"pad": Color(0.6, 0.5, 0.32)})

	var body := cm.finish("Body", AABB(Vector3(-1.6, -1.0, -1.8), Vector3(3.2, 2.2, 3.4)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "firefly", "wings": ["WingL", "WingR"], "wing_fold": PI * 0.5, "wing_hide": true,
		"glow_surface": glow, "habit": "polish", "habit_len": 2.2})
	return body

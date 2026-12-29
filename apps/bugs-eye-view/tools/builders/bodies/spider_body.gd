class_name SpiderBody
## Run 4, phase 2: the spider's skinned body (motor card
## docs/creatures/spider.md). A banded house hunter: a carapace with a raised
## eye mound, radial grooves and a pale centre band; eight glossy eyes (the
## front pair big, with a crisp highlight); metallic blue-green chelicerae
## with folding fangs; clubbed palps; a leaf-patterned abdomen with chevrons,
## a pale heart mark and spinnerets; long hairy legs banded at every joint.

const BASE := Color(0.34, 0.25, 0.17)
const SHADOW := Color(0.1, 0.07, 0.05)
const MARK := Color(0.84, 0.74, 0.56)
const FLASH := Color(0.2, 0.46, 0.43)
const EYE := Color(0.02, 0.02, 0.025)
const HAIR := Color(0.62, 0.52, 0.4)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.02, -0.15))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.02, -0.38))
	var jaws: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var j := BugBodies._pivot(v, head, "Jaw" + ("L" if x < 0.0 else "R"), Vector3(x * 0.065, -0.12, -0.47))
		j.set_meta(&"side", x)
		jaws.append(j)
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, 0.05, 0.1))
	var palps: Array[Node3D] = [v.get_node("PalpL") as Node3D, v.get_node("PalpR") as Node3D]
	var palp_tips: Array[Node3D] = []
	for pp in palps:
		var x := -1.0 if String(pp.name).ends_with("L") else 1.0
		pp.set_meta(&"side", x)
		palp_tips.append(BugBodies._pivot(v, pp, "Tip", Vector3(x * 0.15, -0.07, -0.59)))
	BugBodies.rig_legs(v, [0.95, 0.95, 0.95, 0.95], [0.4, 0.34, 0.34, 0.4])
	var extra: Array = [thorax, head, belly]
	extra.append_array(jaws)
	extra.append_array(palps)
	extra.append_array(palp_tips)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var shell := cm.surface(ActorBuilder.mat("bug_shell"), 1.2, 1.8)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Carapace: eye mound at the front, radial grooves, pale centre band ------------------
	var cp := BugBodies.ellipsoid(0.27, 0.16, 0.31, 20, 10)
	cp = BugBodies._bent(cp, func(p: Vector3) -> Vector3:
		# The head region rises toward the eyes; the rim flares a little.
		var mound := smoothstep(0.0, -0.25, p.z) * smoothstep(0.17, 0.0, absf(p.x))
		return Vector3(p.x, p.y + 0.06 * mound * maxf(p.y / 0.16, 0.0), p.z))
	cm.part_v(shell, cp, thorax, Transform3D(Basis(), Vector3(0, 0.03, -0.15)), BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := BASE
			var ang := atan2(p.x, p.z - 0.05)
			# Radial grooves from the dimple (fovea) behind the middle.
			c = c.lerp(SHADOW, smoothstep(0.08, 0.02, absf(fposmod(ang * 5.0 / PI, 1.0) - 0.5)) * smoothstep(0.04, 0.12, Vector2(p.x, p.z - 0.05).length()) * 0.55)
			c = c.lerp(MARK, smoothstep(0.05, 0.03, absf(p.x)) * smoothstep(-0.6, 0.4, n.y) * 0.7)
			c = c.lerp(SHADOW, smoothstep(0.03, 0.0, Vector2(p.x, p.z - 0.05).length()))
			# A dark rim.
			return c.lerp(SHADOW, smoothstep(-0.1, -0.5, n.y) * 0.7)})
	# Sternum (underside) and the leg bases' ring.
	cm.part_v(skin, BugBodies.ellipsoid(0.17, 0.06, 0.22, 12, 6), thorax, Transform3D(Basis(), Vector3(0, -0.06, -0.15)), Color(0.42, 0.33, 0.22))

	# --- Eight eyes: big front pair with a crisp highlight, the rest in two rows -------------
	var eyes := [[0.055, 0.135, -0.43, 0.06, Vector3(0, 0.1, -1)], [0.13, 0.125, -0.39, 0.042, Vector3(0.7, 0.2, -0.7)],
		[0.065, 0.195, -0.35, 0.034, Vector3(0.2, 0.9, -0.3)], [0.14, 0.18, -0.31, 0.036, Vector3(0.8, 0.5, 0.1)]]
	for e: Array in eyes:
		for x: float in [-1.0, 1.0]:
			var ax: Vector3 = e[4]
			var r := float(e[3])
			BugBodies.eye(cm, shell, thorax, Vector3(x * float(e[0]), float(e[1]), float(e[2])), Vector3(r, r, r), Vector3.ZERO,
				EYE, Color(0.55, 0.42, 0.25), Vector3(x * ax.x, ax.y, ax.z), clean, 10, 6, 0.06)
			# A dark ring of hairs round each eye.
			cm.part_v(skin, BugBodies.ellipsoid(r * 1.25, r * 1.25, r * 0.6, 8, 3), thorax,
				Transform3D(Basis.looking_at(Vector3(x * ax.x, ax.y, ax.z).normalized(), Vector3.UP if absf(ax.y) < 0.8 else Vector3.BACK),
				Vector3(x * float(e[0]), float(e[1]), float(e[2])) - Vector3(x * ax.x, ax.y, ax.z).normalized() * r * 0.45), SHADOW)

	# --- Chelicerae: metallic blue-green; fangs that unfold -----------------------------------
	for x: float in [-1.0, 1.0]:
		cm.part_v(shell, BugBodies.ellipsoid(0.058, 0.095, 0.06, 10, 6), head, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(x * 0.06, -0.05, -0.45)), BASE,
			{"color_fn": func(_p: Vector3, n: Vector3, _v: Vector3) -> Color:
				return SHADOW.lerp(FLASH, smoothstep(-0.2, 0.6, n.dot(Vector3(x * 0.4, 0.3, -0.85).normalized())) * 0.8)})
		# (bristles take the pivot's own space; these points are the Visual's)
		var to_head := BugBodies._vx(head, v).affine_inverse()
		BugBodies.bristles(cm, skin, head, to_head * Vector3(x * 0.06, 0.02, -0.48), to_head * Vector3(x * 0.06, -0.1, -0.5), 4, 0.04, 0.03, HAIR,
			to_head.basis * Vector3(x * 0.3, 0.2, -1.0), 0.6, 31 + int(x))
	for j in jaws:
		var x := float(j.get_meta(&"side"))
		var fang := BugBodies._bent(BugBodies.cone(0.018, 0.1, 6), func(p: Vector3) -> Vector3:
			# Curved inward toward the midline.
			var t := p.y / 0.1
			return Vector3(p.x - x * 0.03 * t * t, p.y, p.z))
		cm.part_v(shell, fang, j, Transform3D(Basis(Vector3.RIGHT, PI * 0.92), Vector3(x * 0.065, -0.12, -0.47)), Color(0.08, 0.05, 0.03),
			{"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
				return Color(0.08, 0.05, 0.03).lerp(Color(0.55, 0.3, 0.12), smoothstep(0.05, 0.1, p.y))})

	# --- Palps: a stalk and a hairy club on each -----------------------------------------------
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var a0 := Vector3(x * 0.11, -0.02, -0.4)
		var a1 := Vector3(x * 0.15, -0.07, -0.59)
		BugBodies.limb_v(cm, skin, palps[i], a0, a1, 0.03, 0.024, BASE, 7)
		cm.part_v(skin, BugBodies.ellipsoid(0.036, 0.034, 0.05, 8, 4), palp_tips[i], Transform3D(Basis(), a1 + Vector3(0, -0.015, -0.03)), SHADOW,
			{"color_fn": func(_p: Vector3, n: Vector3, _v: Vector3) -> Color:
				return SHADOW.lerp(BASE, smoothstep(-0.2, 0.6, n.y) * 0.6)})
		var to_palp := BugBodies._vx(palps[i], v).affine_inverse()
		BugBodies.bristles(cm, skin, palps[i], to_palp * a0, to_palp * a1, 4, 0.035, 0.025, HAIR, to_palp.basis * Vector3(x, 0.3, -0.4), 0.7, 41 + i)

	# --- Pedicel and abdomen: leaf pattern, chevrons, pale heart mark, spinnerets -------------
	BugBodies.limb_v(cm, skin, belly, Vector3(0, 0.02, 0.1), Vector3(0, 0.06, 0.2), 0.05, 0.055, SHADOW, 7)
	var am := BugBodies.ellipsoid(0.38, 0.33, 0.47, 22, 12)
	cm.part_v(skin, am, belly, Transform3D(Basis(Vector3.RIGHT, -0.08), Vector3(0, 0.12, 0.52)), BASE,
		{"shade": 0.35, "color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := Color(0.4, 0.31, 0.21)
			var t := (p.z + 0.47) / 0.94
			var top := smoothstep(-0.1, 0.5, n.y)
			# The folium: a dark leaf shape down the back, its edge wavy.
			var lw := 0.25 * sin(PI * clampf(t * 1.05, 0.0, 1.0)) * (1.0 + 0.15 * sin(t * 28.0))
			c = c.lerp(SHADOW, smoothstep(lw + 0.02, lw - 0.02, absf(p.x)) * top * 0.75)
			# The heart mark (front) and chevrons (back).
			c = c.lerp(MARK, smoothstep(0.035, 0.02, absf(p.x)) * smoothstep(0.42, 0.38, t) * smoothstep(0.08, 0.14, t) * top)
			var chev := fposmod((t - 0.48) * 9.0 - absf(p.x) * 6.0, 1.0)
			c = c.lerp(MARK, smoothstep(0.82, 0.92, chev) * float(t > 0.48 and t < 0.9) * smoothstep(0.18, 0.02, absf(p.x)) * top * 0.8)
			# Pale flanks speckled darker; a pale belly.
			c = c.lerp(Color(0.6, 0.5, 0.36), smoothstep(-0.2, -0.7, n.y) * 0.6)
			return c})
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 22:
		var a := rng.randf_range(-1.4, 1.4)
		var t := rng.randf_range(0.15, 0.95)
		var z := lerpf(-0.42, 0.42, t)
		var e := sqrt(maxf(1.0 - pow(z / 0.47, 2.0), 0.0))
		var root := Vector3(sin(a) * 0.38 * e, 0.12 + cos(a) * 0.33 * e, 0.52 + z)
		var d := (Vector3(sin(a), cos(a), 0) + Vector3(0, 0.2, 0.9)).normalized()
		cm.part_v(skin, BugBodies.cone(0.005, rng.randf_range(0.04, 0.07), 3), belly, BugBodies.axis_xf(root, root + d), HAIR)
	for x: float in [-1.0, 1.0]:
		BugBodies.limb_v(cm, skin, belly, Vector3(x * 0.035, 0.05, 0.94), Vector3(x * 0.05, 0.03, 1.02), 0.03, 0.02, Color(0.45, 0.36, 0.24), 6)
	BugBodies.limb_v(cm, skin, belly, Vector3(0, 0.03, 0.94), Vector3(0, 0.01, 1.0), 0.022, 0.016, Color(0.5, 0.4, 0.27), 6)

	# --- Legs: long, banded at every joint, hairy, long spines; scopula pads -------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.07, 0.055, 0.1], "femur": [0.05, 0.036], "tibia": [0.036, 0.024],
			"tarsus_r": [0.024, 0.014], "col": BASE, "shadow": SHADOW, "accent": MARK, "bands": MARK, "spines": 3, "spine_len": 0.075,
			"spurs": false, "femur_spines": 2, "hairs": 7, "hair_len": 0.05, "hair_col": HAIR, "beads": 2,
			"tarsus_col": Color(0.3, 0.22, 0.15), "pad": Color(0.18, 0.13, 0.09)})

	var body := cm.finish("Body", AABB(Vector3(-2.2, -1.4, -2.4), Vector3(4.4, 3.0, 4.6)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "spider", "ride": ["PalpL", "PalpR"], "habit": "drum", "habit_len": 1.6,
		"fp_front_out": 1.45})
	return body

class_name FlyBody
## Run 4, phase 2: the fly's skinned body (motor card docs/creatures/fly.md).
## A house fly: huge faceted red-brown eyes that almost meet on top, a
## silvery-gold face stripe, short antennae with a feathered bristle, a
## sponge-tipped proboscis that folds under the head, a grey thorax with four
## dark stripes and stiff black bristles, halteres, a checkered abdomen that
## shimmers silver, clear veined wings and legs ending in pale sticky pads.

const BASE := Color(0.32, 0.31, 0.29)
const SHADOW := Color(0.06, 0.06, 0.06)
const STRIPE := Color(0.09, 0.09, 0.09)
const CHECK := Color(0.62, 0.56, 0.42)
const FLASH := Color(0.86, 0.74, 0.42)
const EYE := Color(0.5, 0.1, 0.06)
const WING := Color(0.82, 0.84, 0.88, 0.2)
const VEIN := Color(0.28, 0.22, 0.16, 0.9)


static func _abd_w(z: float) -> float:
	return BugBodies.profile([[0.02, 0.18], [0.14, 0.28], [0.34, 0.3], [0.52, 0.26], [0.66, 0.16], [0.74, 0.04]], z)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.05, -0.1))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.04, -0.36))
	var prob := BugBodies._pivot(v, head, "Proboscis", Vector3(0, -0.12, -0.5), Vector3(0.0, 0, 0))
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, 0.0, 0.08))
	var plate_z := [0.08, 0.24, 0.4, 0.55]
	var plates: Array[Node3D] = []
	var prev: Node3D = belly
	for i in plate_z.size():
		var pl := BugBodies._pivot(v, prev, "Plate%d" % (i + 1), Vector3(0, 0.0, plate_z[i]))
		plates.append(pl)
		prev = pl
	var wings: Array[Node3D] = [v.get_node("WingL") as Node3D, v.get_node("WingR") as Node3D]
	var blurs: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		blurs.append(BugBodies._pivot(v, thorax, "Blur" + ("L" if x < 0.0 else "R"), Vector3(x * 0.2, 0.3, 0.05)))
	BugBodies.rig_legs(v, [0.32, 0.32, 0.32], 0.16)
	var extra: Array = [thorax, head, prob, belly]
	extra.append_array(plates)
	extra.append_array(wings)
	extra.append_array(blurs)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var matte := cm.surface(ActorBuilder.mat("bug_matte"), 1.2, 1.8)
	var wing := cm.surface(ActorBuilder.mat("bug_wing"), 1.0, 1.0)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Head: two huge eyes almost meeting on top, a silvery-gold face -----------------------
	cm.part_v(matte, BugBodies.ellipsoid(0.15, 0.17, 0.12, 14, 8), head, Transform3D(Basis(), Vector3(0, 0.02, -0.48)), BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			# The face stripe between the eyes, gold to silver with the light.
			var face := smoothstep(0.06, 0.03, absf(p.x)) * smoothstep(0.0, -0.6, n.z)
			return BASE.lerp(FLASH, face * 0.8).lerp(SHADOW, smoothstep(0.4, 0.9, n.z) * 0.6)})
	for x: float in [-1.0, 1.0]:
		BugBodies.eye(cm, matte, head, Vector3(x * 0.15, 0.06, -0.5), Vector3(0.15, 0.19, 0.17), Vector3(0, x * 0.15, 0),
			EYE, Color(0.85, 0.42, 0.22), Vector3(x * 0.9, 0.3, -0.3), clean, 16, 10, 0.3)
		# Antennae: a short three-part stub with a feathered bristle.
		var a0 := Vector3(x * 0.035, 0.07, -0.6)
		var a1 := Vector3(x * 0.05, 0.02, -0.66)
		BugBodies.limb_v(cm, skin, head, a0, a1, 0.018, 0.022, Color(0.35, 0.3, 0.25), 6)
		cm.part_v(skin, BugBodies.ellipsoid(0.022, 0.035, 0.018, 6, 4), head, Transform3D(Basis(), a1 + Vector3(0, -0.02, -0.005)), Color(0.45, 0.38, 0.3))
		var ar0 := a1 + Vector3(x * 0.015, 0.0, -0.01)
		var ar1 := ar0 + Vector3(x * 0.05, 0.04, -0.06)
		BugBodies.tube_v(cm, skin, head, ar0, ar1, 0.006, 0.003, SHADOW, 0.03, 0.8, 4)
		# (bristles take the pivot's own space; these points are the Visual's)
		var to_head := BugBodies._vx(head, v).affine_inverse()
		BugBodies.bristles(cm, skin, head, to_head * ar0, to_head * ar1, 5, 0.02, 0.004, SHADOW, to_head.basis * Vector3(0, 1, -0.2), 0.8, 5 + int(x))
	# Ocelli triangle on the vertex and the vertex bristles.
	for o: Vector3 in [Vector3(0, 0.2, -0.44), Vector3(-0.025, 0.19, -0.41), Vector3(0.025, 0.19, -0.41)]:
		cm.part_v(matte, BugBodies.ellipsoid(0.012, 0.008, 0.012, 5, 3), head, Transform3D(Basis(), o), Color(0.75, 0.55, 0.3), {"uv2_fixed": clean})
	var to_h := BugBodies._vx(head, v).affine_inverse()
	BugBodies.bristles(cm, skin, head, to_h * Vector3(-0.04, 0.19, -0.42), to_h * Vector3(0.04, 0.19, -0.42), 4, 0.07, 0.006, SHADOW, to_h.basis * Vector3(0, 0.6, 0.8), 0.5, 9)

	# --- Proboscis: folds up under the head; the sponge pad dabs the floor ------------------
	var p0 := Vector3(0, -0.12, -0.5)
	var p1 := Vector3(0, -0.2, -0.58)
	var p2 := Vector3(0, -0.28, -0.6)
	BugBodies.limb_v(cm, skin, prob, p0, p1, 0.04, 0.032, Color(0.28, 0.25, 0.21), 7)
	BugBodies.limb_v(cm, skin, prob, p1, p2, 0.03, 0.026, Color(0.36, 0.32, 0.26), 7)
	cm.part_v(skin, BugBodies.ellipsoid(0.065, 0.025, 0.05, 10, 5), prob, Transform3D(Basis(), p2 + Vector3(0, -0.02, -0.01)), Color(0.55, 0.47, 0.36),
		{"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			# The pad's fine grooves.
			return Color(0.55, 0.47, 0.36).lerp(Color(0.3, 0.25, 0.2), smoothstep(0.6, 0.9, absf(sin(p.x * 140.0))) * 0.5)})
	# Neck.
	cm.part_v(skin, BugBodies.ellipsoid(0.07, 0.07, 0.06, 8, 5), head, Transform3D(Basis(), Vector3(0, 0.03, -0.36)), SHADOW)

	# --- Thorax: grey with four dark stripes, stiff black bristles, halteres ----------------
	var tm := BugBodies.ellipsoid(0.27, 0.27, 0.32, 18, 10)
	cm.part_v(matte, tm, thorax, Transform3D(Basis(), Vector3(0, 0.07, -0.1)), BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := BASE
			for sx: float in [-0.12, -0.04, 0.04, 0.12]:
				c = c.lerp(STRIPE, smoothstep(0.022, 0.012, absf(p.x - sx)) * smoothstep(-0.2, 0.4, n.y) * smoothstep(0.24, 0.1, p.z))
			return c.lerp(SHADOW, smoothstep(-0.2, -0.8, n.y) * 0.6)})
	# The scutellum: a rounded lip at the back.
	cm.part_v(matte, BugBodies.ellipsoid(0.13, 0.06, 0.08, 10, 5), thorax, Transform3D(Basis(), Vector3(0, 0.26, 0.17)), BASE.lerp(SHADOW, 0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for k in 16:
		var ax := rng.randf_range(-0.22, 0.22)
		var az := rng.randf_range(-0.3, 0.15)
		var e := sqrt(maxf(1.0 - pow(ax / 0.27, 2.0) - pow((az + 0.0) / 0.32, 2.0), 0.02))
		var root := Vector3(ax, 0.07 + 0.27 * e, -0.1 + az)
		var d := (Vector3(ax * 1.5, 1.0, 0.9)).normalized()
		cm.part_v(skin, BugBodies.cone(0.008, rng.randf_range(0.07, 0.11), 3), thorax, BugBodies.axis_xf(root, root + d), SHADOW)
	for x: float in [-1.0, 1.0]:
		BugBodies.limb_v(cm, skin, thorax, Vector3(x * 0.15, 0.15, 0.17), Vector3(x * 0.19, 0.12, 0.25), 0.012, 0.01, Color(0.5, 0.45, 0.35), 5)
		cm.part_v(skin, BugBodies.ellipsoid(0.03, 0.03, 0.035, 6, 4), thorax, Transform3D(Basis(), Vector3(x * 0.2, 0.115, 0.27)), Color(0.75, 0.66, 0.45))

	# --- Abdomen: four plates, checkered and shimmering, bristles at the back ------------------
	BugBodies.plated_abdomen(cm, matte, skin, belly, plates, plate_z, 0.74, 0.0, func(z: float) -> float: return _abd_w(z), 0.78,
		func(p: Vector3, n: Vector3, i: int, last: bool) -> Color:
			var top := smoothstep(-0.2, 0.4, n.y)
			# Alternate light and dark squares that swap with the angle.
			var sq := float(int(floorf((p.x + 0.5) / 0.1)) % 2 == i % 2)
			var c := CHECK.lerp(STRIPE, sq * 0.7 * top)
			c = c.lerp(STRIPE, smoothstep(0.02, 0.0, absf(p.x)) * top * 0.7)
			if last:
				c = c.lerp(STRIPE, 0.3)
			return c.lerp(Color(0.4, 0.37, 0.3), smoothstep(-0.2, -0.8, n.y)), Color(0.5, 0.46, 0.36), 16)
	for i in plates.size():
		var z := float(plate_z[i]) + 0.12
		var w := _abd_w(z)
		for k in 4:
			var a := lerpf(-1.1, 1.1, float(k) / 3.0)
			var root := Vector3(sin(a) * w, cos(a) * w * 0.78, z)
			cm.part(skin, BugBodies.cone(0.006, 0.07, 3), plates[i],
				cm.rest_global(plates[i]).affine_inverse() * BugBodies.axis_xf(root, root + (Vector3(sin(a), cos(a), 0) + Vector3(0, 0.3, 1.1)).normalized()), SHADOW)

	# --- Wings: clear, smoky at the base, brown veins; folded back in a V at rest ----------
	for w in wings:
		var s := -1.0 if String(w.name).ends_with("L") else 1.0
		BugBodies.wing(cm, wing, w, Vector3.ZERO, Vector3(s, 0, 0.18), 0.86, 0.26, WING, VEIN,
			{"widest": 0.55, "veins": [-0.6, -0.25, 0.05, 0.35, 0.62], "thick": 0.004})

	for bl in blurs:
		var s := -1.0 if String(bl.name).ends_with("L") else 1.0
		BugBodies.wing_blur(cm, wing, bl, Vector3.ZERO, Vector3(s, 0, 0.18), 0.86, 0.9, Color(0.85, 0.86, 0.9, 0.12))

	# --- Legs: dark, bristly, pale sticky pads ------------------------------------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.05, 0.04, 0.07], "femur": [0.038, 0.028], "tibia": [0.026, 0.02],
			"tarsus_r": [0.018, 0.012], "col": Color(0.12, 0.11, 0.1), "shadow": SHADOW, "accent": Color(0.3, 0.28, 0.24),
			"spines": 0, "spurs": false, "hairs": 6, "hair_len": 0.045, "hair_col": SHADOW, "beads": 5, "pulvilli": true,
			"pad": null})

	var body := cm.finish("Body", AABB(Vector3(-1.6, -1.0, -1.6), Vector3(3.2, 2.2, 3.2)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "fly", "wings": ["WingL", "WingR"], "wing_fold": PI * 0.5 - 0.5,
		"habit": "rub", "habit_len": 2.8})
	return body

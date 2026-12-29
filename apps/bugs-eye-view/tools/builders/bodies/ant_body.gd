class_name AntBody
## Run 4, phase 2: the ant's skinned body (motor card docs/creatures/ant.md).
## A rust-red worker: heart-shaped head with toothed mandibles, elbowed
## antennae ending in a club, a humped mesosoma, one petiole node and a
## glossy four-plate gaster with fine golden hairs.

const BASE := Color(0.46, 0.15, 0.06)
const SHADOW := Color(0.16, 0.05, 0.025)
const GASTER := Color(0.25, 0.075, 0.04)
const ACCENT := Color(0.86, 0.6, 0.32)
const FLASH := Color(0.88, 0.66, 0.42)
const EYE := Color(0.04, 0.03, 0.03)
const HAIR := Color(0.85, 0.68, 0.4)


static func _gaster_w(z: float) -> float:
	return BugBodies.profile([[0.15, 0.1], [0.24, 0.215], [0.38, 0.27], [0.54, 0.262], [0.68, 0.2], [0.8, 0.08], [0.85, 0.02]], z)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.0, -0.14))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.02, -0.37))
	var jaws: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var j := BugBodies._pivot(v, head, "Jaw" + ("L" if x < 0.0 else "R"), Vector3(x * 0.075, -0.06, -0.6))
		j.set_meta(&"side", x)
		jaws.append(j)
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, -0.01, 0.05))
	var gaster := BugBodies._pivot(v, belly, "Gaster", Vector3(0, 0.0, 0.16))
	var plate_z := [0.17, 0.33, 0.48, 0.62]
	var plates: Array[Node3D] = []
	var prev: Node3D = gaster
	for i in plate_z.size():
		var pl := BugBodies._pivot(v, prev, "Plate%d" % (i + 1), Vector3(0, 0.02, plate_z[i]))
		plates.append(pl)
		prev = pl
	BugBodies.rig_legs(v, [0.36, 0.36, 0.36], [0.2, 0.22, 0.25])
	var antennae := BugBodies.antennae_of(v)
	# Elbowed: the funiculus bends down and forward from the end of the long
	# scape; Tip2 sits halfway along it, before the club.
	var fun_end := Vector3(0, -0.24, -0.21)
	for a in antennae:
		BugBodies.add_tip2(a, fun_end * 0.5)
	var extra: Array = [thorax, head, belly, gaster]
	extra.append_array(jaws)
	extra.append_array(plates)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var shell := cm.surface(ActorBuilder.mat("bug_shell"), 1.0, 1.8)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")
	var along := Basis(Vector3.RIGHT, PI * 0.5)

	# --- Head: heart-shaped from above, flat, with a clypeus and toothed jaws ---------------
	var hm := BugBodies.ellipsoid(0.18, 0.125, 0.165, 18, 10)
	hm = BugBodies._bent(hm, func(p: Vector3) -> Vector3:
		# A notch at the back of the head (heart shape) and a flatter face.
		var back := smoothstep(0.05, 0.165, p.z) * smoothstep(0.07, 0.0, absf(p.x))
		return Vector3(p.x * (1.0 + 0.12 * smoothstep(0.0, 0.16, p.z)), p.y, p.z - 0.05 * back))
	cm.part_v(shell, hm, head, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.03, -0.47)), BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := _mix(BASE, Color(0.36, 0.11, 0.05), smoothstep(0.0, 0.16, p.z))
			c = _mix(c, SHADOW, smoothstep(0.02, 0.0, absf(p.x)) * smoothstep(0.0, 0.1, p.z) * 0.6)
			return _mix(c, SHADOW, smoothstep(-0.2, -0.7, n.y) * 0.5)})
	cm.part_v(shell, BugBodies.ellipsoid(0.085, 0.03, 0.05, 10, 5), head, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, -0.02, -0.62)), Color(0.52, 0.18, 0.07))
	for x: float in [-1.0, 1.0]:
		BugBodies.eye(cm, shell, head, Vector3(x * 0.155, 0.07, -0.49), Vector3(0.05, 0.068, 0.06), Vector3(0, x * 0.25, x * 0.2),
			EYE, Color(0.3, 0.2, 0.14), Vector3(x * 0.85, 0.25, -0.4), clean, 10, 7)
		# Antenna socket rim.
		cm.part_v(skin, BugBodies.ellipsoid(0.03, 0.018, 0.03, 8, 4), head, Transform3D(Basis(), Vector3(x * 0.065, 0.085, -0.58)), Color(0.6, 0.28, 0.12))
	for j in jaws:
		var x := float(j.get_meta(&"side"))
		var jm := SmoothMesh.lathe([[0.0, 0.0, 0.0], [0.02, 0.032, 0.02], [0.08, 0.034, 0.018], [0.14, 0.026, 0.014], [0.19, 0.012, 0.008], [0.21, 0.0, 0.0]], 8)
		jm = BugBodies._bent(jm, func(p: Vector3) -> Vector3:
			# Built along +Y: curve it in toward the midline as it goes.
			var t := p.y / 0.21
			return Vector3(p.x - x * 0.05 * t * t, p.z, -p.y))
		var jb := Basis(Vector3.UP, x * 0.1)
		cm.part_v(skin, jm, j, Transform3D(jb, Vector3(x * 0.075, -0.06, -0.6)), BASE,
			{"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
				return _mix(Color(0.5, 0.17, 0.07), SHADOW, smoothstep(-0.08, -0.17, p.z))})
		for k in 3:
			var d := 0.09 + 0.04 * k
			var t := d / 0.21
			var tb := Vector3(x * 0.075, -0.06, -0.6) + jb * Vector3(-x * (0.05 * t * t + 0.02), 0.0, -d)
			cm.part_v(skin, BugBodies.cone(0.008, 0.028, 4), j, BugBodies.axis_xf(tb, tb + jb * Vector3(-x, 0, -0.35).normalized()), SHADOW)

	# --- Antennae: long scape, elbow, beaded funiculus thickening to a club -------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var col := Color(0.42, 0.14, 0.06)
		cm.part(skin, BugBodies.ellipsoid(0.028, 0.034, 0.028, 6, 4), a, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -0.012)), Color(0.55, 0.22, 0.09))
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.02), Vector3(0, 0, -0.3), 0.018, 0.024, col, 0.3, 1.0, 6)
		cm.part(skin, BugBodies.ellipsoid(0.03, 0.03, 0.03, 7, 4), tip, Transform3D(Basis(), Vector3.ZERO), Color(0.36, 0.11, 0.05))
		BugBodies.tube_between(cm, skin, tip, Vector3.ZERO, fun_end * 0.5, 0.017, 0.017, col, 0.028, 0.72, 6)
		var rest := fun_end * 0.5
		BugBodies.tube_between(cm, skin, tip2, Vector3.ZERO, rest * 0.45, 0.017, 0.021, col, 0.028, 0.72, 6)
		# The club: three fat beads.
		for k in 3:
			var c := rest * (0.45 + 0.19 * k + 0.08)
			cm.part(skin, BugBodies.ellipsoid(0.026 + 0.003 * k, 0.026 + 0.003 * k, 0.04, 7, 4), tip2,
				Transform3D(Basis.looking_at(rest.normalized(), Vector3.UP), c), Color(0.5, 0.2, 0.08) if k < 2 else Color(0.6, 0.27, 0.11))

	# --- Mesosoma: round pronotum, mesonotum, sloping propodeum; neck ------------------------
	var meso: Array = [[-0.26, 0.0, 0.0, 0, 0.0], [-0.24, 0.07, 0.06, 0, 0.0], [-0.19, 0.12, 0.115, 0, -0.03], [-0.12, 0.125, 0.125, 0, -0.045],
		[-0.06, 0.1, 0.1, 0, -0.03], [0.0, 0.085, 0.085, 0, -0.03], [0.05, 0.095, 0.1, 0, -0.04], [0.11, 0.085, 0.085, 0, -0.02],
		[0.17, 0.06, 0.05, 0, 0.0], [0.19, 0.0, 0.0, 0, 0.0]]
	cm.part_v(shell, SmoothMesh.lathe(meso, 16), thorax, Transform3D(along, Vector3(0, 0.0, -0.13)), BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := _mix(BASE, SHADOW, smoothstep(-0.25, -0.75, n.y) * 0.55)
			# Darker sutures between the three humps.
			for zz: float in [-0.08, 0.03]:
				c = _mix(c, SHADOW, smoothstep(0.022, 0.006, absf(p.y - zz)) * 0.7)
			return c})
	cm.part_v(skin, BugBodies.ellipsoid(0.06, 0.05, 0.06, 8, 5), thorax, Transform3D(Basis(), Vector3(0, 0.0, -0.37)), FLASH)
	# Propodeal spines (small, paired) and fine hairs on the back.
	for x: float in [-1.0, 1.0]:
		var sb := Vector3(x * 0.04, 0.09, 0.0)
		cm.part_v(shell, BugBodies.cone(0.012, 0.05, 4), thorax, BugBodies.axis_xf(sb, sb + Vector3(x * 0.3, 0.7, 0.65).normalized()), Color(0.4, 0.13, 0.05))

	# --- Petiole: a peduncle and one upright scale-like node ---------------------------------
	BugBodies.limb_v(cm, skin, belly, Vector3(0, -0.02, 0.03), Vector3(0, 0.0, 0.17), 0.035, 0.03, Color(0.34, 0.1, 0.05))
	cm.part_v(shell, BugBodies.ellipsoid(0.06, 0.085, 0.04, 12, 6), belly, Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.035, 0.1)), BASE,
		{"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return _mix(BASE, ACCENT, smoothstep(0.05, 0.085, p.y) * 0.5)})

	# --- Gaster: four glossy plates over pale skin, fine golden hairs -------------------------
	BugBodies.plated_abdomen(cm, shell, skin, gaster, plates, plate_z, 0.84, 0.03, func(z: float) -> float: return _gaster_w(z), 0.86,
		func(p: Vector3, n: Vector3, _i: int, last: bool) -> Color:
			var c := GASTER
			c = _mix(c, Color(0.38, 0.12, 0.06), smoothstep(0.3, 0.9, n.y) * 0.35)
			c = _mix(c, SHADOW, smoothstep(-0.3, -0.8, n.y) * 0.5)
			if not last:
				c = _mix(c, ACCENT, smoothstep(0.09, 0.13, p.y) * 0.45)
			return c, FLASH, 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in plates.size():
		var pl := plates[i]
		var z0 := float(plate_z[i])
		for k in 5:
			var ang := rng.randf_range(-1.3, 1.3)
			var z := z0 + rng.randf_range(0.04, 0.11)
			var w := _gaster_w(z)
			var root := Vector3(sin(ang) * w, 0.03 + cos(ang) * w * 0.86, z)
			var d := (Vector3(sin(ang), cos(ang), 0) + Vector3(0, 0.3, 0.9)).normalized()
			cm.part(skin, BugBodies.cone(0.004, rng.randf_range(0.04, 0.06), 3), pl,
				cm.rest_global(pl).affine_inverse() * BugBodies.axis_xf(root, root + d), HAIR)
	cm.part_v(skin, BugBodies.cone(0.02, 0.04, 6), plates[3], BugBodies.axis_xf(Vector3(0, 0.03, 0.83), Vector3(0, 0.02, 0.9)), ACCENT)

	# --- Legs: slender, a comb spur on each tibia, long five-part tarsi -----------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.045, 0.035, 0.07], "femur": [0.03, 0.022], "tibia": [0.022, 0.016],
			"tarsus_r": [0.014, 0.008], "col": BASE, "shadow": SHADOW, "accent": ACCENT, "spines": 0, "spurs": true,
			"spine_len": 0.05, "hairs": 3, "hair_len": 0.035, "hair_col": HAIR, "beads": 5, "pad": Color(0.6, 0.3, 0.15)})

	var body := cm.finish("Body", AABB(Vector3(-1.4, -0.9, -2.0), Vector3(2.8, 1.9, 3.4)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "ant", "antenna_spread": 1.4, "antenna_lift": 0.35})
	return body


static func _mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))

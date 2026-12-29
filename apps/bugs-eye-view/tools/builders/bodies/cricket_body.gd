class_name CricketBody
## Run 4, phase 2: the cricket's skinned body (motor card
## docs/creatures/cricket.md). A black field cricket: a big round glossy
## head with a tawny band and three ocelli, long hanging palps, antennae
## longer than its body, a saddle-shaped pronotum, wing covers lying flat
## with the sides folded down (the song file and harp veins on top, a golden
## base), long cerci, ears on its front knees and huge striped drumstick
## hind legs with spined shins.

const BASE := Color(0.14, 0.095, 0.065)
const SHADOW := Color(0.05, 0.035, 0.025)
const TAWNY := Color(0.6, 0.4, 0.18)
const FLASH := Color(0.92, 0.76, 0.42)
const EYE := Color(0.08, 0.05, 0.03)


static func _abd_w(z: float) -> float:
	return BugBodies.profile([[-0.06, 0.2], [0.06, 0.24], [0.36, 0.255], [0.6, 0.23], [0.8, 0.15], [0.92, 0.04]], z)


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.1, -0.25))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.12, -0.47))
	var palps: Array[Node3D] = []
	var palp_tips: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var pp := BugBodies._pivot(v, head, "Palp" + ("L" if x < 0.0 else "R"), Vector3(x * 0.07, 0.0, -0.8))
		pp.set_meta(&"side", x)
		palps.append(pp)
		palp_tips.append(BugBodies._pivot(v, pp, "Tip", Vector3(x * 0.1, -0.11, -0.86)))
	var covers: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		# The right cover lies over the left (as a singing male's do).
		var w := BugBodies._pivot(v, thorax, "WingCover" + ("L" if x < 0.0 else "R"), Vector3(x * 0.02, 0.3 + (0.012 if x > 0.0 else 0.0), -0.06))
		w.set_meta(&"side", x)
		covers.append(w)
	var belly := BugBodies._pivot(v, thorax, "Belly", Vector3(0, 0.05, -0.02))
	var plate_z := [0.0, 0.18, 0.36, 0.53, 0.68]
	var plates: Array[Node3D] = []
	var prev: Node3D = belly
	for i in plate_z.size():
		var pl := BugBodies._pivot(v, prev, "Plate%d" % (i + 1), Vector3(0, 0.05, plate_z[i]))
		plates.append(pl)
		prev = pl
	var cerci: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var c := BugBodies._pivot(v, plates[4], "Cercus" + ("L" if x < 0.0 else "R"), Vector3(x * 0.07, 0.08, 0.87), Vector3(-0.12, x * 0.28, 0))
		c.set_meta(&"side", x)
		cerci.append(c)
	BugBodies.rig_legs(v, [0.38, 0.38, 0.66], [0.15, 0.15, 0.22])
	for leg in BugBodies.legs_of(v):
		if String(leg.name).ends_with("3"):
			# The hind foot stands back by the tail with its tarsus nearly flat,
			# so the drumstick femur angles up about 35 degrees with the knee
			# just above the back (run 3's rest pose folds it nearly upright;
			# Low keeps that).
			leg.set_meta(&"foot_home", leg.position + Vector3(float(leg.get_meta(&"side")) * 0.3, -0.35, 0.85))
			leg.set_meta(&"tarsus_el", -0.35)
	var antennae := BugBodies.antennae_of(v)
	for a in antennae:
		BugBodies.add_tip2(a, Vector3(0, 0, -0.45))
	var extra: Array = [thorax, head, belly]
	extra.append_array(palps)
	extra.append_array(palp_tips)
	extra.append_array(covers)
	extra.append_array(plates)
	extra.append_array(cerci)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var shell := cm.surface(ActorBuilder.mat("bug_shell"), 1.2, 1.8)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")
	var along := Basis(Vector3.RIGHT, PI * 0.5)

	# --- Head: big, round, glossy; a tawny band between the eyes, three ocelli ------------------
	var hm := BugBodies.ellipsoid(0.2, 0.22, 0.2, 18, 10)
	cm.part_v(shell, hm, head, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.12, -0.64)), BASE,
		{"axis": "z", "color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := BASE
			# The band runs across the top front, just above the antenna bases.
			c = c.lerp(TAWNY, smoothstep(0.02, 0.0, absf(p.y - 0.1 - 0.15 * p.z)) * smoothstep(0.05, -0.15, p.z) * 0.75)
			return c.lerp(SHADOW, smoothstep(-0.2, -0.7, n.y) * 0.5)})
	# Face plates and small mandibles.
	cm.part_v(skin, BugBodies.ellipsoid(0.1, 0.06, 0.04, 10, 5), head, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, -0.02, -0.8)), Color(0.32, 0.22, 0.13))
	for x: float in [-1.0, 1.0]:
		cm.part_v(skin, BugBodies.ellipsoid(0.04, 0.035, 0.03, 6, 4), head, Transform3D(Basis(), Vector3(x * 0.045, -0.08, -0.8)), SHADOW)
		BugBodies.eye(cm, shell, head, Vector3(x * 0.168, 0.21, -0.66), Vector3(0.055, 0.075, 0.07), Vector3(0, 0, x * 0.25),
			EYE, Color(0.48, 0.32, 0.16), Vector3(x, 0.25, -0.35), clean, 10, 7, 0.2)
		cm.part_v(shell, BugBodies.ellipsoid(0.014, 0.01, 0.01, 5, 3), head, Transform3D(Basis(), Vector3(x * 0.075, 0.25, -0.795)), FLASH, {"uv2_fixed": clean})
		# Antenna socket.
		cm.part_v(skin, BugBodies.ellipsoid(0.035, 0.035, 0.025, 8, 4), head, Transform3D(Basis(), Vector3(x * 0.08, 0.2, -0.78)), Color(0.3, 0.2, 0.12))
	cm.part_v(shell, BugBodies.ellipsoid(0.012, 0.01, 0.01, 5, 3), head, Transform3D(Basis(), Vector3(0, 0.29, -0.78)), FLASH, {"uv2_fixed": clean})

	# --- Palps: long, pale, hanging down, always tasting ------------------------------------------
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var a0 := Vector3(x * 0.07, 0.0, -0.8)
		var a1 := Vector3(x * 0.1, -0.11, -0.86)
		var a2 := Vector3(x * 0.12, -0.22, -0.9)
		BugBodies.limb_v(cm, skin, palps[i], a0, a1, 0.018, 0.015, Color(0.5, 0.36, 0.2), 6)
		BugBodies.limb_v(cm, skin, palp_tips[i], a1, a2, 0.015, 0.012, Color(0.62, 0.46, 0.26), 6)

	# --- Antennae: longer than the body, finely ringed --------------------------------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var col := Color(0.3, 0.2, 0.12)
		cm.part(skin, BugBodies.ellipsoid(0.03, 0.03, 0.035, 7, 4), a, Transform3D(Basis(), Vector3(0, 0, -0.02)), Color(0.36, 0.25, 0.14))
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.04), Vector3(0, 0, -0.75), 0.016, 0.011, col, 0.035, 0.8, 5)
		BugBodies.tube_between(cm, skin, tip, Vector3.ZERO, Vector3(0, 0, -0.45), 0.011, 0.008, col.lightened(0.08), 0.035, 0.8, 4)
		BugBodies.tube_between(cm, skin, tip2, Vector3.ZERO, Vector3(0, 0, -0.42), 0.008, 0.004, col.lightened(0.15), 0.035, 0.8, 4)

	# --- Pronotum: a saddle, flat on top, lobes down the sides, two pale marks -------------------
	var pro := BugBodies.slab(func(z: float) -> float: return -lerpf(0.21, 0.245, smoothstep(-0.5, -0.1, z)),
		func(z: float) -> float: return lerpf(0.21, 0.245, smoothstep(-0.5, -0.1, z)), -0.5, -0.04,
		func(x: float, z: float) -> float:
			return 0.34 + 0.015 * smoothstep(-0.5, -0.04, z) - 14.0 * pow(maxf(absf(x) - 0.12, 0.0), 2.0), 0.045, 16, 10)
	cm.part_v(shell, pro, thorax, Transform3D.IDENTITY, BASE,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var c := BASE.lerp(SHADOW, smoothstep(-0.2, -0.7, n.y) * 0.5)
			for sx: float in [-1.0, 1.0]:
				c = c.lerp(TAWNY, smoothstep(0.045, 0.02, Vector2(p.x - sx * 0.08, p.z + 0.3).length()) * smoothstep(0.2, 0.6, n.y) * 0.6)
			# A fine pale rim along the front and the bottom of the side lobes.
			c = c.lerp(TAWNY, smoothstep(0.2, 0.16, p.y) * 0.45)
			return c.lerp(TAWNY, smoothstep(-0.47, -0.5, p.z) * 0.3)})
	cm.part_v(skin, BugBodies.ellipsoid(0.2, 0.15, 0.25, 12, 6), thorax, Transform3D(Basis(), Vector3(0, 0.15, -0.26)), Color(0.24, 0.16, 0.1))
	cm.part_v(skin, BugBodies.ellipsoid(0.17, 0.12, 0.26, 12, 6), thorax, Transform3D(Basis(), Vector3(0, 0.03, -0.24)), Color(0.24, 0.16, 0.1))
	cm.part_v(skin, BugBodies.ellipsoid(0.1, 0.09, 0.07, 8, 5), thorax, Transform3D(Basis(), Vector3(0, 0.13, -0.5)), Color(0.35, 0.24, 0.14))

	# --- Wing covers: flat on top, the sides folded down; veins, the harp, a golden base ---------
	for w in covers:
		var x := float(w.get_meta(&"side"))
		var length := 0.74
		var width := 0.155
		var cx := x * 0.135
		var x0 := w.position.x
		var rings: Array = []
		for k in 13:
			var t := float(k) / 12.0
			var hw := width * sqrt(maxf(sin(PI * (0.1 + 0.9 * t)), 0.0))
			if k == 12:
				hw = 0.0
			rings.append([length * t, hw, 0.008, cx, 0.0])
		var leaf := BugBodies._bent(SmoothMesh.lathe(rings, 18), func(p: Vector3) -> Vector3:
			var vx := absf(p.x + x0)
			# The side fold fades out at the front, so the cover starts flat.
			var drop := maxf(vx - 0.19, 0.0) * 2.4 * smoothstep(0.0, 0.22, p.y / length)
			return Vector3(p.x, -p.z - drop + 0.01 * sin(PI * p.y / length), p.y))
		cm.part(shell, leaf, w, Transform3D.IDENTITY, BASE, {"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			var t := clampf(p.z / length, 0.0, 1.0)
			var u := absf(p.x + x0)
			var c := Color(0.2, 0.14, 0.09)
			# Golden base, tawny veins: long ones down the sides, the harp's
			# curved ones across the top (the song file is the thick one).
			c = c.lerp(FLASH, smoothstep(0.12, 0.03, t) * 0.7)
			var vein := smoothstep(0.012, 0.004, absf(fposmod(u * 22.0 + 0.0, 1.0) - 0.5) / 22.0) * float(u > 0.19)
			var harp := smoothstep(0.014, 0.004, absf(fposmod((t + u * u * 4.0) * 9.0, 1.0) - 0.5) / 9.0) * float(u <= 0.19 and t > 0.15)
			var file := smoothstep(0.02, 0.006, absf(t - 0.18 - u * 0.4)) * float(u <= 0.19)
			return c.lerp(TAWNY, maxf(maxf(vein, harp) * 0.7, file * 0.9))})

	# --- Abdomen: five plates, dark, finely haired, pale skin between ------------------------------
	BugBodies.plated_abdomen(cm, shell, skin, belly, plates, plate_z, 0.92, 0.05, func(z: float) -> float: return _abd_w(z), 0.85,
		func(_p: Vector3, n: Vector3, _i: int, _last: bool) -> Color:
			return Color(0.17, 0.11, 0.07).lerp(Color(0.32, 0.22, 0.13), smoothstep(-0.3, -0.8, n.y) * 0.6), Color(0.66, 0.5, 0.3), 16)

	# --- Cerci: long, flexible, hairy -----------------------------------------------------------
	for c in cerci:
		cm.part(skin, BugBodies.tube(0.022, 0.004, 0.42, 6, 0.04, 0.85), c, Transform3D(along, Vector3.ZERO), Color(0.36, 0.25, 0.15))
		BugBodies.bristles(cm, skin, c, Vector3(0, 0, 0.05), Vector3(0, 0, 0.38), 8, 0.05, 0.012, Color(0.55, 0.42, 0.26), Vector3(float(c.get_meta(&"side")), 0.3, 0.6), 0.9, 7)

	# --- Legs: front and middle slender; ears on the front knees; drumstick hind legs -----------
	for leg in BugBodies.legs_of(v):
		var row := int(String(leg.name).right(1)) - 1
		var side := float(leg.get_meta(&"side"))
		if row < 2:
			BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.05, 0.04, 0.08], "femur": [0.04, 0.03], "tibia": [0.028, 0.021],
				"tarsus_r": [0.018, 0.012], "col": BASE.lightened(0.05), "shadow": SHADOW, "accent": TAWNY, "spines": 2, "spine_len": 0.045,
				"hairs": 4, "hair_len": 0.035, "hair_col": Color(0.45, 0.33, 0.2), "beads": 3, "pad": Color(0.5, 0.36, 0.2)})
			if row == 0:
				# The ear: a pale oval drum just below the knee.
				var knee := leg.get_node("Knee") as Node3D
				cm.part(skin, BugBodies.ellipsoid(0.036, 0.016, 0.022, 8, 4), knee, Transform3D(Basis(), Vector3(side * 0.08, 0.004, -0.018)), FLASH,
					{"uv2_fixed": clean})
			continue
		var femur := float(leg.get_meta(&"femur_len"))
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.07, 0.05, 0.09], "femur": [0.03, 0.026], "tibia": [0.03, 0.022],
			"tarsus_r": [0.02, 0.013], "col": BASE, "shadow": SHADOW, "accent": TAWNY, "spines": 5, "spine_len": 0.06,
			"hairs": 0, "beads": 3, "pad": Color(0.5, 0.36, 0.2)})
		# The drumstick: thick near the hip, striped like a herringbone.
		var f0 := Vector3(side * 0.06, 0, 0)
		var f1 := Vector3(side * femur, 0, 0)
		var flen := f0.distance_to(f1)
		var dr: Array = [[0.0, 0.0, 0.0], [0.01, 0.045, 0.04]]
		for k in range(1, 11):
			var t := float(k) / 10.0
			var r := lerpf(0.045, 0.028, t) + 0.045 * sin(PI * clampf(t / 0.8, 0.0, 1.0)) * (1.0 - t * 0.6)
			dr.append([flen * t, r, r * 0.78])
		dr.append([flen + 0.012, 0.0, 0.0])
		cm.part(skin, SmoothMesh.lathe(dr, 12), leg, Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), f0), BASE,
			{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
				var ang := absf(atan2(p.z, p.x)) / PI
				var chev := fposmod(p.y * 18.0 + absf(ang - 0.5) * 2.2, 1.0)
				var c := BASE.lerp(TAWNY, smoothstep(0.62, 0.8, chev) * 0.55)
				# The inner face hides a pale golden stripe.
				c = c.lerp(FLASH, smoothstep(0.3, 0.75, -n.y) * 0.35)
				return c.lerp(SHADOW, smoothstep(flen - 0.05, flen, p.y) * 0.6)})

	var body := cm.finish("Body", AABB(Vector3(-1.6, -1.0, -2.6), Vector3(3.2, 2.4, 4.4)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "cricket", "antenna_spread": 1.15, "habit": "sweep", "habit_len": 2.2})
	return body

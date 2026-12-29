class_name LadybugBody
## Run 4, phase 2: the ladybug's skinned body (motor card
## docs/creatures/ladybug.md). A seven-spot: glossy red wing cases with three
## spots each and one shared at the front, a black pronotum with cream
## corners, a small black head with two cream spots, short clubbed antennae,
## hatchet palps, black legs tucked under the dome, and smoky amber hind
## wings folded underneath that unfold to fly.

const RED := Color(0.8, 0.09, 0.04)
const RED_DEEP := Color(0.5, 0.04, 0.02)
const BLACK := Color(0.05, 0.04, 0.04)
const CREAM := Color(0.93, 0.9, 0.8)
const FLASH := Color(0.85, 0.62, 0.3)
const WING := Color(0.78, 0.62, 0.42, 0.32)
const VEIN := Color(0.3, 0.17, 0.08, 0.85)

## The case: half-width and height at the widest, front and back ends (z).
const CASE_W := 0.43
const CASE_H := 0.29
const CASE_Z0 := -0.36
const CASE_Z1 := 0.58
## Spots on the left case (mirrored), in the Visual's space: x, z, radius.
const SPOTS := [[-0.25, -0.08, 0.09], [-0.31, 0.2, 0.105], [-0.15, 0.38, 0.085]]


## One wing case: a half dome from the seam (x = 0, top) round to the edge,
## closed underneath, built in the Visual's space for side `s`.
static func _case(s: float) -> ArrayMesh:
	var nu := 14
	var nv := 24
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var a_max := PI * 0.5 + 0.4
	var zc := (CASE_Z0 + CASE_Z1) * 0.5
	var L := (CASE_Z1 - CASE_Z0) * 0.5
	var rows: Array = []
	for j in nv + 1:
		var v := float(j) / nv
		# Bunch rows at the rounded ends.
		var z := zc + L * -cos(PI * v)
		var e := sqrt(maxf(1.0 - pow((z - zc) / L, 2.0), 0.0))
		# A touch fuller toward the back, like the real dome.
		var w := CASE_W * pow(e, 0.55) * (1.0 + 0.05 * (z - zc))
		var h := CASE_H * pow(e, 0.6)
		var row: Array = []
		# Top: seam round to the rim.
		for i in nu + 1:
			var a := a_max * float(i) / nu
			row.append(Vector3(s * (0.006 + w * sin(a)), 0.12 + h * cos(a) * (1.0 if a < PI * 0.5 else 0.5), z))
		# Underneath: the rim back to the seam, a shallow hollow.
		for i in range(1, 5):
			var t := float(i) / 4.0
			var rim: Vector3 = row[nu]
			row.append(Vector3(s * (0.006 + (absf(rim.x) - 0.006) * (1.0 - t)), lerpf(rim.y, 0.14 + 0.08 * e, t), z))
		rows.append(row)
	var per := (rows[0] as Array).size()
	for j in rows.size():
		var row: Array = rows[j]
		for i in row.size():
			verts.append(row[i])
			# UVs follow the dome (round it, along it), so mud lies evenly.
			uvs.append(Vector2(float(i) / float(per - 1), float(j) / nv))
	for j in nv:
		for i in per - 1:
			var a := j * per + i
			var b := a + per
			# Front faces wind clockwise seen from outside.
			if s > 0.0:
				idx.append_array([a, a + 1, b, a + 1, b + 1, b])
			else:
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	return st.commit()


static func _spot_k(x: float, z: float) -> float:
	var k := 0.0
	var ax := -absf(x)
	for sp: Array in SPOTS:
		var d := Vector2(ax - float(sp[0]), (z - float(sp[1])) * 0.92).length()
		k = maxf(k, smoothstep(float(sp[2]) + 0.012, float(sp[2]) - 0.006, d))
	# The shared spot at the front, split by the seam.
	k = maxf(k, smoothstep(0.1, 0.082, Vector2(x, z + 0.28).length()))
	return k


static func build(v: Node3D) -> MeshInstance3D:
	var thorax := BugBodies._pivot(v, v, "Thorax", Vector3(0, 0.02, -0.3))
	var head := BugBodies._pivot(v, thorax, "Head", Vector3(0, 0.02, -0.48))
	var shells: Array[Node3D] = [v.get_node("ShellL") as Node3D, v.get_node("ShellR") as Node3D]
	var hind: Array[Node3D] = []
	var blurs: Array[Node3D] = []
	for x: float in [-1.0, 1.0]:
		var hw := BugBodies._pivot(v, thorax, "HindWing" + ("L" if x < 0.0 else "R"), Vector3(x * 0.07, 0.16, -0.2))
		hind.append(hw)
		var bl := BugBodies._pivot(v, thorax, "Blur" + ("L" if x < 0.0 else "R"), Vector3(x * 0.07, 0.16, -0.2))
		blurs.append(bl)
	BugBodies.rig_legs(v, [0.25, 0.25, 0.25], 0.1)
	var antennae := BugBodies.antennae_of(v)
	for a in antennae:
		BugBodies.add_tip2(a, Vector3(0, 0, -0.07))
	var extra: Array = [thorax, head]
	extra.append_array(shells)
	extra.append_array(hind)
	extra.append_array(blurs)
	var cm := CreatureMesh.new(v, BugBodies.pivot_list(v, extra))
	var skin := cm.surface(ActorBuilder.mat("bug_skin"), 1.0, 1.6)
	var gloss := cm.surface(ActorBuilder.mat("bug_gloss"), 1.4, 0.6)
	var wing := cm.surface(ActorBuilder.mat("bug_wing"), 1.0, 1.0)
	var clean := CreatureMesh.clean_spot("res://assets/textures/mud_light.png")

	# --- Wing cases: glossy red, seven spots, a darker rim and underside ---------------------
	for sh in shells:
		var s := -1.0 if String(sh.name).ends_with("L") else 1.0
		cm.part_v(gloss, _case(s), sh, Transform3D.IDENTITY, RED, {"shade": 0.3, "uv": "wrap", "wrap_circ": 1.2, "wrap_len": 0.94,
			"color_fn": func(_p: Vector3, n: Vector3, pv: Vector3) -> Color:
				if pv.y < 0.13 or (n.y < -0.3 and absf(pv.x) < CASE_W * 0.9):
					return RED_DEEP.lerp(BLACK, 0.5)
				var c := RED.lerp(RED_DEEP, smoothstep(0.1, -0.4, n.y) * 0.6)
				# A thin darker seam line and rim (the case edges).
				c = c.lerp(RED_DEEP, smoothstep(0.016, 0.006, absf(pv.x)) * 0.8)
				c = c.lerp(RED_DEEP, smoothstep(0.17, 0.14, pv.y) * 0.5)
				return c.lerp(BLACK, _spot_k(pv.x, pv.z))})

	# --- Pronotum: black, cream corners; the scutellum's black point behind it ---------------
	var pm := BugBodies.ellipsoid(0.31, 0.12, 0.17, 20, 9)
	pm = BugBodies._bent(pm, func(p: Vector3) -> Vector3:
		# The front edge curves in around the head.
		var front := smoothstep(0.0, -0.17, p.z) * smoothstep(0.16, 0.0, absf(p.x))
		return Vector3(p.x, p.y, p.z + 0.07 * front))
	cm.part_v(gloss, pm, thorax, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.1, -0.37)), BLACK,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var corner := smoothstep(0.1, 0.06, Vector2(absf(p.x) - 0.22, (p.z + 0.04) * 0.8).length())
			# A small cream notch at the front middle too.
			corner = maxf(corner, smoothstep(0.035, 0.02, Vector2(p.x, p.z + 0.13).length()) * 0.8)
			return BLACK.lerp(CREAM, corner * smoothstep(-0.4, 0.1, n.y))})
	cm.part_v(gloss, BugBodies.cone(0.05, 0.06, 4), thorax, BugBodies.axis_xf(Vector3(0, 0.16, -0.25), Vector3(0, 0.165, -0.19)), BLACK)
	# Underside: black, the abdomen's plates as faint rings.
	var um := BugBodies.ellipsoid(0.36, 0.12, 0.43, 18, 8)
	cm.part_v(skin, um, thorax, Transform3D(Basis(), Vector3(0, -0.02, 0.08)), BLACK,
		{"color_fn": func(p: Vector3, _n: Vector3, _v: Vector3) -> Color:
			return BLACK.lerp(Color(0.16, 0.12, 0.1), smoothstep(0.01, 0.0, absf(fposmod(p.z + 0.44, 0.11) - 0.055) - 0.045) * 0.6)})
	cm.part_v(skin, BugBodies.ellipsoid(0.18, 0.08, 0.14, 12, 6), thorax, Transform3D(Basis(), Vector3(0, 0.03, -0.32)), BLACK)

	# --- Head: small, black, two cream spots, eyes, hatchet palps ----------------------------
	cm.part_v(gloss, BugBodies.ellipsoid(0.14, 0.09, 0.11, 14, 7), head, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.03, -0.54)), BLACK,
		{"color_fn": func(p: Vector3, n: Vector3, _v: Vector3) -> Color:
			var spot := 0.0
			for sx: float in [-1.0, 1.0]:
				spot = maxf(spot, smoothstep(0.032, 0.018, Vector2(p.x - sx * 0.05, p.y - 0.035).length()))
			return BLACK.lerp(CREAM, spot * smoothstep(0.0, -0.5, n.z))})
	for x: float in [-1.0, 1.0]:
		BugBodies.eye(cm, gloss, head, Vector3(x * 0.105, 0.04, -0.57), Vector3(0.042, 0.05, 0.05), Vector3.ZERO,
			Color(0.03, 0.02, 0.02), Color(0.35, 0.3, 0.26), Vector3(x, 0.2, -0.4), clean, 10, 6, 0.2)
		# Maxillary palps: a stalk and a hatchet-shaped last segment.
		var pa := Vector3(x * 0.04, -0.03, -0.62)
		var pb := Vector3(x * 0.06, -0.06, -0.67)
		BugBodies.limb_v(cm, skin, head, pa, pb, 0.012, 0.01, Color(0.3, 0.2, 0.12), 5)
		cm.part_v(skin, BugBodies.ellipsoid(0.022, 0.014, 0.008, 6, 3), head, Transform3D(Basis(Vector3.UP, x * 0.5), pb + Vector3(x * 0.012, -0.01, -0.01)), Color(0.42, 0.28, 0.15))

	# --- Antennae: short, a three-bead club -----------------------------------------------------
	for a in antennae:
		var tip := a.get_node("Tip") as Node3D
		var tip2 := tip.get_node("Tip2") as Node3D
		var col := Color(0.32, 0.2, 0.12)
		BugBodies.tube_between(cm, skin, a, Vector3(0, 0, -0.005), Vector3(0, 0, -0.17), 0.016, 0.012, col, 0.03, 0.75, 5)
		BugBodies.tube_between(cm, skin, tip, Vector3.ZERO, Vector3(0, 0, -0.07), 0.012, 0.013, col, 0.024, 0.75, 5)
		for k in 3:
			cm.part(skin, BugBodies.ellipsoid(0.018 + 0.003 * k, 0.018 + 0.003 * k, 0.022, 6, 4), tip2,
				Transform3D(Basis(), Vector3(0, 0, -0.02 - 0.035 * k)), BLACK.lerp(col, 0.5 - 0.15 * k))

	# --- Hind wings: smoky amber, dark veins; folded under the cases until it flies ------------
	for hw in hind:
		var s := -1.0 if String(hw.name).ends_with("L") else 1.0
		BugBodies.wing(cm, wing, hw, Vector3.ZERO, Vector3(s, 0, 0.35), 0.74, 0.25, WING, VEIN, {"widest": 0.5, "thick": 0.003})
	# Wing blur: a faint fan over the stroke, only while they beat.
	for bl in blurs:
		var s := -1.0 if String(bl.name).ends_with("L") else 1.0
		BugBodies.wing_blur(cm, wing, bl, Vector3.ZERO, Vector3(s, 0, 0.35), 0.74, 0.9, Color(0.88, 0.78, 0.62, 0.13))

	# --- Legs: black, short, three-part tarsi with pale pads -----------------------------------
	for leg in BugBodies.legs_of(v):
		BugBodies.leg_parts(cm, skin, leg, {"coxa": [0.04, 0.032, 0.06], "femur": [0.032, 0.025], "tibia": [0.024, 0.018],
			"tarsus_r": [0.016, 0.011], "col": BLACK, "shadow": BLACK, "accent": Color(0.22, 0.15, 0.1), "spines": 0,
			"spurs": false, "hairs": 3, "hair_len": 0.025, "hair_col": Color(0.35, 0.3, 0.25), "beads": 3,
			"tarsus_col": Color(0.12, 0.09, 0.07), "pad": Color(0.55, 0.42, 0.25)})

	var body := cm.finish("Body", AABB(Vector3(-1.4, -0.9, -1.6), Vector3(2.8, 2.0, 3.0)))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	body.get_parent().set_meta(&"motor", {"kind": "lady", "antenna_spread": 1.0, "shells": ["ShellL", "ShellR"],
		"habit": "tidy", "habit_len": 1.4})
	return body


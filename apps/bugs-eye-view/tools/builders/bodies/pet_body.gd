class_name PetBody
extends RefCounted
## Run 4, phase 3 (critter-motion skill): the cat, the dog and the puppy each
## drawn as ONE skinned mesh with three surfaces (`pet_fur`, `pet_skin`,
## `pet_eye`; colour in the vertex colours, fur on UVs baked from the rest
## pose). The run-3 body and its pivots stay for Low and for every line of
## code that reads them (Head, Tail/Tip, Head/EarL/R, Head/Tongue, Head/Lids,
## LegFL..BR/Knee); PetRig (scripts/threats/pet_rig.gd) poses the skeleton
## from those pivots' intent plus its own gait.
##
## The skeleton is built from temporary pivots (CreatureMesh), then the
## pivots are removed: the rig poses bones directly. Bones:
##   Spine -> Chest -> ScapL/R (shoulder blades) -> F?_Upper -> _Lower -> _Meta -> _Paw
##                  -> Neck -> Head -> Jaw -> Tongue, EarL/R (-> EarL2/R2), LidL/R, WhiskerL/R
##         -> Hips  -> H?_Upper -> _Lower -> _Meta -> _Paw, Tail1..Tail5
## Motor cards: docs/creatures/cat.md, dog.md, puppy.md.

const MAT := "res://assets/materials/"
## An open lid is rolled this far up off the eye (radians); the rig rolls it
## back down to close it.
const LID_OPEN := 2.3


## Proportions in the pet's own units (multiplied by its size k). Forward is
## -Z, up +Y, the ground at y = 0; leg points are for the right side (+X).
static func _spec(kind: String) -> Dictionary:
	var dog := {
		"torso": [
			# z, half-width, half-height above / below, centre height
			[6.35, 0.0, 0.0, 0.0, 6.0], [6.1, 1.05, 1.15, 1.15, 6.0], [5.5, 1.72, 1.8, 1.8, 5.85],
			[4.5, 2.02, 2.0, 2.1, 5.65], [3.3, 1.98, 1.85, 1.95, 5.8], [2.0, 1.78, 1.6, 1.45, 6.05],
			[0.8, 1.84, 1.75, 1.7, 5.95], [-0.6, 2.04, 2.0, 2.15, 5.8], [-2.0, 2.18, 2.2, 2.35, 5.75],
			[-3.3, 2.14, 2.3, 2.25, 5.8], [-4.4, 1.88, 2.05, 2.0, 5.85], [-5.2, 1.42, 1.6, 1.6, 5.95],
			[-5.7, 0.78, 0.9, 0.9, 6.05], [-5.95, 0.0, 0.0, 0.0, 6.1]],
		"spine": Vector3(0, 6.0, 0.6), "chest": Vector3(0, 6.0, -3.0), "hips": Vector3(0, 6.1, 3.6),
		"scap": Vector3(1.3, 6.9, -3.35),
		"front": [Vector3(1.4, 5.3, -4.2), Vector3(1.42, 3.45, -3.55), Vector3(1.38, 1.05, -3.75), Vector3(1.38, 0.42, -4.1)],
		"front_r": [Vector2(0.88, 1.0), Vector2(0.6, 0.66), Vector2(0.4, 0.43), Vector2(0.4, 0.33)],
		"hind": [Vector3(1.2, 5.75, 3.7), Vector3(1.42, 3.7, 2.75), Vector3(1.32, 1.55, 4.35), Vector3(1.3, 0.42, 4.0)],
		"hind_r": [Vector2(1.05, 1.32), Vector2(0.66, 0.72), Vector2(0.34, 0.38), Vector2(0.4, 0.33)],
		"paw": 1.0, "claws": true,
		"neck": [Vector3(0, 6.2, -3.6), Vector3(0, 7.25, -5.0), Vector3(0, 8.15, -6.15), Vector3(0, 8.65, -6.8)],
		"neck_r": [Vector2(1.72, 1.85), Vector2(1.42, 1.55), Vector2(1.2, 1.28), Vector2(1.08, 1.12)],
		"neck_root": Vector3(0, 6.7, -4.3), "head": Vector3(0, 8.25, -6.3),
		"skull": Vector3(0, 8.8, -7.0), "skull_r": Vector3(1.48, 1.42, 1.62),
		"muzzle": [Vector3(0, 8.6, -7.5), Vector3(0, 8.42, -8.7), Vector3(0, 8.32, -9.75)],
		"muzzle_r": [Vector2(1.02, 0.98), Vector2(0.8, 0.74), Vector2(0.58, 0.52)],
		"nose": Vector3(0, 8.48, -10.05), "nose_r": Vector3(0.44, 0.31, 0.3),
		"jaw": Vector3(0, 7.95, -7.35), "jaw_pts": [Vector3(0, 7.88, -7.55), Vector3(0, 7.72, -8.6), Vector3(0, 7.72, -9.45)],
		"jaw_r": [Vector2(0.78, 0.42), Vector2(0.62, 0.32), Vector2(0.42, 0.24)],
		"tongue": Vector3(0, 7.86, -8.2),
		"eye": Vector3(0.72, 9.08, -8.0), "eye_r": 0.36, "eye_out": 0.42,
		"ear": "floppy", "ear_at": Vector3(1.2, 9.65, -6.75), "ear_len": 2.6, "ear_w": 0.72,
		"tail": Vector3(0, 6.95, 5.65), "tail_len": 4.6, "tail_r": Vector2(0.46, 0.17),
		"jowls": true, "collar": true, "fur_unit": 2.6,
	}
	match kind:
		"cat":
			return {
				"torso": [
					[6.2, 0.0, 0.0, 0.0, 6.2], [5.95, 0.85, 1.0, 1.0, 6.2], [5.35, 1.42, 1.62, 1.62, 6.05],
					[4.4, 1.66, 1.78, 1.85, 5.9], [3.2, 1.6, 1.62, 1.6, 6.05], [1.9, 1.42, 1.38, 1.22, 6.25],
					[0.7, 1.48, 1.5, 1.42, 6.1], [-0.7, 1.64, 1.72, 1.8, 5.92], [-2.0, 1.74, 1.85, 1.95, 5.85],
					[-3.3, 1.7, 1.88, 1.85, 5.9], [-4.35, 1.5, 1.68, 1.62, 5.95], [-5.1, 1.1, 1.3, 1.25, 6.05],
					[-5.6, 0.6, 0.72, 0.72, 6.15], [-5.85, 0.0, 0.0, 0.0, 6.2]],
				"spine": Vector3(0, 6.1, 0.6), "chest": Vector3(0, 6.0, -3.0), "hips": Vector3(0, 6.2, 3.5),
				"scap": Vector3(1.0, 7.05, -3.3),
				"front": [Vector3(1.15, 5.35, -4.1), Vector3(1.15, 3.5, -3.5), Vector3(1.1, 0.95, -3.7), Vector3(1.1, 0.34, -4.0)],
				"front_r": [Vector2(0.7, 0.84), Vector2(0.46, 0.5), Vector2(0.3, 0.32), Vector2(0.32, 0.27)],
				"hind": [Vector3(0.98, 6.0, 3.55), Vector3(1.18, 3.85, 2.4), Vector3(1.08, 1.75, 4.5), Vector3(1.05, 0.34, 4.05)],
				"hind_r": [Vector2(0.85, 1.08), Vector2(0.52, 0.58), Vector2(0.26, 0.3), Vector2(0.32, 0.27)],
				"paw": 0.82, "claws": false,
				"neck": [Vector3(0, 6.3, -3.6), Vector3(0, 7.0, -4.55), Vector3(0, 7.55, -5.3), Vector3(0, 7.95, -5.8)],
				"neck_r": [Vector2(1.42, 1.55), Vector2(1.22, 1.32), Vector2(1.06, 1.12), Vector2(0.98, 1.02)],
				"neck_root": Vector3(0, 6.75, -4.2), "head": Vector3(0, 7.7, -5.45),
				"skull": Vector3(0, 8.1, -6.15), "skull_r": Vector3(1.46, 1.36, 1.42),
				"muzzle": [Vector3(0, 7.8, -6.85), Vector3(0, 7.67, -7.45), Vector3(0, 7.65, -7.8)],
				"muzzle_r": [Vector2(0.88, 0.7), Vector2(0.66, 0.5), Vector2(0.4, 0.32)],
				"nose": Vector3(0, 7.77, -7.92), "nose_r": Vector3(0.2, 0.13, 0.12),
				"jaw": Vector3(0, 7.45, -6.5), "jaw_pts": [Vector3(0, 7.41, -6.65), Vector3(0, 7.3, -7.35), Vector3(0, 7.33, -7.65)],
				"jaw_r": [Vector2(0.6, 0.32), Vector2(0.44, 0.24), Vector2(0.26, 0.16)],
				"tongue": Vector3(0, 7.41, -7.05),
				"eye": Vector3(0.6, 8.3, -7.12), "eye_r": 0.36, "eye_out": 0.3, "brows": true,
				"ear": "point", "ear_at": Vector3(0.88, 9.15, -5.95), "ear_len": 1.2, "ear_w": 1.25,
				"head_shift": Vector3(0, -0.25, 0.5),
				"tail": Vector3(0, 6.9, 5.55), "tail_len": 7.0, "tail_r": Vector2(0.4, 0.24),
				"whiskers": true, "fur_unit": 2.0,
			}
		"puppy":
			var p := dog.duplicate(true)
			# A big head, big paws, short legs, a round belly and a stubby tail.
			p["torso"] = [
				[5.9, 0.0, 0.0, 0.0, 5.3], [5.65, 1.1, 1.2, 1.2, 5.3], [5.0, 1.82, 1.85, 1.9, 5.15],
				[4.0, 2.12, 2.05, 2.25, 5.0], [2.8, 2.12, 1.95, 2.3, 5.05], [1.6, 2.06, 1.85, 2.3, 5.15],
				[0.4, 2.08, 1.9, 2.3, 5.12], [-0.9, 2.12, 2.0, 2.25, 5.08], [-2.2, 2.12, 2.1, 2.2, 5.08],
				[-3.3, 2.0, 2.1, 2.0, 5.12], [-4.25, 1.72, 1.85, 1.75, 5.2], [-4.95, 1.25, 1.4, 1.35, 5.28],
				[-5.4, 0.7, 0.8, 0.8, 5.35], [-5.62, 0.0, 0.0, 0.0, 5.4]]
			p["spine"] = Vector3(0, 5.2, 0.4)
			p["chest"] = Vector3(0, 5.15, -2.8)
			p["hips"] = Vector3(0, 5.2, 3.3)
			p["scap"] = Vector3(1.25, 6.0, -3.2)
			p["front"] = [Vector3(1.38, 4.55, -3.95), Vector3(1.42, 2.95, -3.45), Vector3(1.42, 0.95, -3.6), Vector3(1.42, 0.42, -3.95)]
			p["front_r"] = [Vector2(0.95, 1.02), Vector2(0.66, 0.7), Vector2(0.5, 0.52), Vector2(0.48, 0.4)]
			p["hind"] = [Vector3(1.22, 4.9, 3.4), Vector3(1.45, 3.1, 2.6), Vector3(1.4, 1.35, 3.95), Vector3(1.38, 0.42, 3.7)]
			p["hind_r"] = [Vector2(1.05, 1.25), Vector2(0.74, 0.78), Vector2(0.46, 0.5), Vector2(0.48, 0.4)]
			p["paw"] = 1.32
			p["neck"] = [Vector3(0, 5.4, -3.4), Vector3(0, 6.35, -4.6), Vector3(0, 7.2, -5.55), Vector3(0, 7.7, -6.1)]
			p["neck_r"] = [Vector2(1.62, 1.72), Vector2(1.42, 1.5), Vector2(1.3, 1.36), Vector2(1.25, 1.3)]
			p["neck_root"] = Vector3(0, 5.9, -4.0)
			p["head"] = Vector3(0, 7.35, -5.7)
			p["skull"] = Vector3(0, 8.1, -6.55)
			p["skull_r"] = Vector3(1.92, 1.82, 1.95)
			p["muzzle"] = [Vector3(0, 7.65, -7.6), Vector3(0, 7.5, -8.35), Vector3(0, 7.45, -8.95)]
			p["muzzle_r"] = [Vector2(1.15, 1.0), Vector2(0.92, 0.8), Vector2(0.7, 0.6)]
			p["nose"] = Vector3(0, 7.62, -9.22)
			p["nose_r"] = Vector3(0.48, 0.34, 0.32)
			p["jaw"] = Vector3(0, 7.0, -7.2)
			p["jaw_pts"] = [Vector3(0, 6.95, -7.45), Vector3(0, 6.85, -8.25), Vector3(0, 6.88, -8.75)]
			p["jaw_r"] = [Vector2(0.86, 0.44), Vector2(0.7, 0.34), Vector2(0.5, 0.26)]
			p["tongue"] = Vector3(0, 6.95, -7.9)
			p["eye"] = Vector3(0.88, 8.35, -7.95)
			p["eye_r"] = 0.46
			p["eye_out"] = 0.38
			p["ear_at"] = Vector3(1.55, 9.35, -6.45)
			p["ear_len"] = 3.0
			p["ear_w"] = 1.0
			p["tail"] = Vector3(0, 6.05, 5.25)
			p["tail_len"] = 2.6
			p["tail_r"] = Vector2(0.48, 0.24)
			p["collar"] = false
			p["fur_unit"] = 2.2
			# Shorter in the body: the rear half pulled in.
			var zk := 0.8
			var tor: Array = []
			for r: Array in p["torso"]:
				var r2 := r.duplicate()
				if float(r2[0]) > 0.0:
					r2[0] = float(r2[0]) * zk
				tor.append(r2)
			p["torso"] = tor
			for key: String in ["spine", "hips", "tail"]:
				var v3: Vector3 = p[key]
				p[key] = Vector3(v3.x, v3.y, v3.z * zk)
			var hind: Array = []
			for v3: Vector3 in p["hind"]:
				hind.append(Vector3(v3.x, v3.y, v3.z * zk))
			p["hind"] = hind
			return p
	return dog


## Builds the skinned body under `v` (the pet's Visual): a Skeleton3D with
## one MeshInstance3D "Body" (hidden: PetRig shows it from Medium up).
static func build(v: Node3D, kind: String, k: float) -> MeshInstance3D:
	var s := _spec(kind)
	# A fuller haunch: the torso, not the thigh tube, makes the rump's shape
	# (the thigh's top stays inside it however the leg swings).
	var hz := ((s["hind"] as Array)[0] as Vector3).z
	var haunch: Array = []
	for r: Array in s["torso"]:
		var r2 := r.duplicate()
		var near := clampf(1.0 - absf(float(r2[0]) - hz) / 1.6, 0.0, 1.0)
		if float(r2[1]) > 0.0:
			r2[1] = float(r2[1]) * (1.0 + 0.07 * near)
			r2[3] = float(r2[3]) + 0.3 * near
		haunch.append(r2)
	s["torso"] = haunch
	var frame := Node3D.new()
	frame.name = "Frame"
	v.add_child(frame)
	var spine := _pv(v, frame, "Spine", s["spine"], k)
	var chest := _pv(v, spine, "Chest", s["chest"], k)
	var hips := _pv(v, spine, "Hips", s["hips"], k)
	var neck := _pv(v, chest, "Neck", s["neck_root"], k)
	var head := _pv(v, neck, "Head", s["head"], k)
	var jaw := _pv(v, head, "Jaw", s["jaw"], k)
	var tongue := _pv(v, jaw, "Tongue", s["tongue"], k)
	var legs := {}
	for ln: String in ["FL", "FR", "HL", "HR"]:
		var side := -1.0 if ln.ends_with("L") else 1.0
		var front := ln.begins_with("F")
		var pts: Array = s["front"] if front else s["hind"]
		var parent := hips
		if front:
			parent = _pv(v, chest, "Scap" + ln.right(1), _mx(s["scap"], side), k)
		var up := _pv(v, parent, ln + "_Upper", _mx(pts[0], side), k)
		var lo := _pv(v, up, ln + "_Lower", _mx(pts[1], side), k)
		var me := _pv(v, lo, ln + "_Meta", _mx(pts[2], side), k)
		var pa := _pv(v, me, ln + "_Paw", _mx(pts[3], side), k)
		legs[ln] = [parent, up, lo, me, pa]
	var ears := {}
	var floppy := String(s["ear"]) == "floppy"
	for e: String in ["L", "R"]:
		var side := -1.0 if e == "L" else 1.0
		var at := _mx(s["ear_at"], side)
		var ear := _pv(v, head, "Ear" + e, at, k)
		var ear2: Node3D = null
		if floppy:
			ear2 = _pv(v, ear, "Ear" + e + "2", at + Vector3(side * 0.42, -0.3, 0.0), k)
		ears[e] = [ear, ear2]
	var lids := {}
	for e: String in ["L", "R"]:
		lids[e] = _pv(v, head, "Lid" + e, _mx(s["eye"], -1.0 if e == "L" else 1.0), k)
	var whiskers := {}
	if s.get("whiskers", false):
		for e: String in ["L", "R"]:
			var side := -1.0 if e == "L" else 1.0
			whiskers[e] = _pv(v, head, "Whisker" + e, (s["muzzle"][1] as Vector3) + Vector3(side * 0.46, -0.04, -0.1), k)
	var tails: Array[Node3D] = []
	var tail_seg := float(s["tail_len"]) / 5.0
	var tp: Node3D = hips
	for i in 5:
		tp = _pv(v, tp, "Tail%d" % (i + 1), (s["tail"] as Vector3) + Vector3(0, 0, tail_seg * i), k)
		tails.append(tp)

	var pivots: Array = []
	for n in frame.find_children("*", "Node3D", true, false):
		pivots.append(n)
	var cm := CreatureMesh.new(v, pivots)
	for i in range(1, cm.pivots.size()):
		cm.skeleton.set_bone_name(i, cm.pivots[i].name)
	var fur := cm.surface(load(MAT + "pet_fur.tres"), float(s["fur_unit"]), 1.0)
	var skin := cm.surface(load(MAT + "pet_skin.tres"), 1.0, 1.0)
	var eyes := cm.surface(load(MAT + "pet_eye.tres"), 1.0, 1.0)
	var coat := func(region: String) -> Callable:
		return func(_pp: Vector3, n: Vector3, p: Vector3) -> Color: return _coat(kind, region, p / k, n, s)

	# --- Torso: one smooth barrel, rump to chest, weighted along the spine ------------
	var scap_l: Node3D = legs["FL"][0]
	var scap_r: Node3D = legs["FR"][0]
	var spine_bones := [cm.bone(hips), cm.bone(spine), cm.bone(chest), cm.bone(neck)]
	var leg_bones := {}
	for ln: String in legs.keys():
		leg_bones[ln] = cm.bone(legs[ln][1])
	var zs := [(s["hips"] as Vector3).z * k, (s["spine"] as Vector3).z * k, (s["chest"] as Vector3).z * k]
	var scap_c := [(s["scap"] as Vector3) * k]
	var torso_w := func(p: Vector3) -> Array:
		var w := {}
		var z := p.z
		# Rump -> loin -> ribs -> shoulders, blended over the space between.
		var th := smoothstep(zs[1], zs[0], z)
		var tc := smoothstep(zs[1], zs[2], z)
		w[spine_bones[0]] = th
		w[spine_bones[2]] = tc
		w[spine_bones[1]] = 1.0 - th - tc
		# The front of the chest rises into the neck.
		var nk := smoothstep((s["neck_root"] as Vector3).z * k + 0.8 * k, (s["neck_root"] as Vector3).z * k - 1.2 * k, z) \
			* smoothstep(5.2 * k, 6.8 * k, p.y)
		if nk > 0.0:
			w[spine_bones[3]] = nk * 0.7
		# Shoulder blades slide under the skin of the withers.
		var sc: Vector3 = scap_c[0]
		var ds := Vector2(absf(p.x) - absf(sc.x) * 0.7, p.z - sc.z).length() / k
		var up_k := smoothstep(sc.y - 0.9 * k, sc.y + 0.6 * k, p.y)
		var ws := 0.75 * exp(-ds * ds / 1.3) * up_k
		if ws > 0.01:
			w[cm.bone(scap_l if p.x < 0.0 else scap_r)] = ws
		# Thigh and upper-arm muscle move with the leg near its joint.
		for ln: String in ["FL", "FR", "HL", "HR"]:
			var side := -1.0 if ln.ends_with("L") else 1.0
			if side * p.x <= 0.0:
				continue
			var j: Vector3 = _mx((s["front"] if ln.begins_with("F") else s["hind"])[0], side) * k
			var dj := (p - j).length() / k
			var wl := (0.32 if ln.begins_with("H") else 0.26) * exp(-dj * dj / 0.7)
			if wl > 0.02:
				w[leg_bones[ln]] = wl
		return _top4(w)
	# Fur wraps round the body, neck and muzzle (a side-on projection smears
	# into stripes on the back, the belly and the face).
	var t_rings: Array = s["torso"]
	var t_circ := 0.0
	for r: Array in t_rings:
		t_circ = maxf(t_circ, PI * (float(r[1]) + (float(r[2]) + float(r[3])) * 0.5) * k)
	cm.part_v(fur, _torso(s["torso"], k, 22), spine, Transform3D.IDENTITY, Color.WHITE,
		{"color_fn": coat.call("torso"), "weights_fn": torso_w, "uv": "wrap", "shade": 0.3,
		"wrap_len": absf(float(t_rings[0][0]) - float(t_rings[t_rings.size() - 1][0])) * k, "wrap_circ": t_circ})

	# --- Neck (and a dog's collar) --------------------------------------------------------
	var neck_pts := _scaled(s["neck"], k)
	var neck_chain := [cm.bone(chest), cm.bone(neck), cm.bone(head)]
	var neck_j := [_poly_s(neck_pts, (s["neck_root"] as Vector3) * k), _poly_s(neck_pts, (s["head"] as Vector3) * k)]
	var neck_w := func(p: Vector3) -> Array:
		return _chain_w(neck_chain, neck_j, [0.9 * k, 0.6 * k], _poly_s(neck_pts, p))
	cm.part_v(fur, _sweep(neck_pts, _scaled2(s["neck_r"], k), 16, Vector3.RIGHT, false, false), neck, Transform3D.IDENTITY, Color.WHITE,
		{"color_fn": coat.call("neck"), "weights_fn": neck_w, "uv": "wrap", "shade": 0.3,
		"wrap_len": _poly_len(neck_pts), "wrap_circ": _max_circ(_scaled2(s["neck_r"], k))})
	if s.get("collar", false):
		var ca: Vector3 = neck_pts[0].lerp(neck_pts[1], 0.75)
		var cb: Vector3 = neck_pts[1]
		var tor := TorusMesh.new()
		tor.inner_radius = 1.45 * k
		tor.outer_radius = 1.72 * k
		tor.rings = 18
		tor.ring_segments = 6
		var cxf := Transform3D(SmoothMesh.between(ca, cb).basis, ca.lerp(cb, 0.4))
		var collar_w := func(p: Vector3) -> Array: return _chain_w(neck_chain, neck_j, [0.9 * k, 0.6 * k], _poly_s(neck_pts, p))
		cm.part_v(skin, tor, neck, cxf, Color(0.66, 0.1, 0.09), {"weights_fn": collar_w, "shade": 0.35})
		var tag := CylinderMesh.new()
		tag.top_radius = 0.42 * k
		tag.bottom_radius = 0.42 * k
		tag.height = 0.1 * k
		tag.radial_segments = 10
		tag.rings = 1
		# The tag hangs at the throat, flat against it.
		var ax := (cb - ca).normalized()
		var down := (Vector3.DOWN - ax * ax.dot(Vector3.DOWN)).normalized()
		var tag_at := cxf.origin + down * 1.85 * k
		cm.part_v(skin, tag, neck, Transform3D(SmoothMesh.between(tag_at, tag_at + down).basis, tag_at),
			Color(0.88, 0.7, 0.28), {"weights_fn": collar_w, "shade": 0.2})

	# --- Head ---------------------------------------------------------------------------
	var hb := cm.bone(head)
	var head_only := func(_p: Vector3) -> Array: return [PackedInt32Array([hb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
	var sk: Vector3 = (s["skull"] as Vector3) * k
	var skr: Vector3 = (s["skull_r"] as Vector3) * k
	cm.part_v(fur, BugBodies.ellipsoid(skr.x, skr.y, skr.z, 18, 10), head, Transform3D(Basis.IDENTITY, sk), Color.WHITE,
		{"color_fn": coat.call("head"), "weights_fn": head_only, "uv": "box", "shade": 0.25})
	var mz := _scaled(s["muzzle"], k)
	cm.part_v(fur, _sweep(mz, _scaled2(s["muzzle_r"], k), 14, Vector3.RIGHT, false, true), head, Transform3D.IDENTITY, Color.WHITE,
		{"color_fn": coat.call("muzzle"), "weights_fn": head_only, "uv": "wrap", "shade": 0.3,
		"wrap_len": _poly_len(mz), "wrap_circ": _max_circ(_scaled2(s["muzzle_r"], k))})
	# Cheeks (a cat's whisker pads, a dog's flews) and brows.
	for side: float in [-1.0, 1.0]:
		if kind == "cat":
			var m1c: Vector3 = (s["muzzle"][1] as Vector3)
			cm.part_v(fur, BugBodies.ellipsoid(0.34 * k, 0.3 * k, 0.34 * k, 10, 6), head,
				Transform3D(Basis.IDENTITY, (m1c + Vector3(side * 0.34, -0.04, -0.05)) * k), Color.WHITE,
				{"color_fn": coat.call("muzzle"), "weights_fn": head_only, "shade": 0.2})
			cm.part_v(fur, BugBodies.ellipsoid(0.62 * k, 0.55 * k, 0.6 * k, 10, 6), head,
				Transform3D(Basis.IDENTITY, ((s["skull"] as Vector3) + Vector3(side * 1.05, -0.3, -0.2)) * k), Color.WHITE,
				{"color_fn": coat.call("head"), "weights_fn": head_only, "shade": 0.25})
			var eye_c: Vector3 = _mx(s["eye"], side) * k
			cm.part_v(fur, BugBodies.ellipsoid(0.4 * k, 0.16 * k, 0.3 * k, 8, 5), head,
				Transform3D(Basis.from_euler(Vector3(0, 0, side * 0.25)), eye_c + Vector3(side * 0.02, 0.36, 0.1) * k), Color.WHITE,
				{"color_fn": coat.call("head"), "weights_fn": head_only, "shade": 0.2})
		else:
			var m1: Vector3 = mz[1]
			cm.part_v(fur, BugBodies.ellipsoid(0.3 * k, 0.42 * k, 0.72 * k, 10, 6), head,
				Transform3D(Basis.IDENTITY, m1 + Vector3(side * 0.5, -0.38, -0.2) * k), Color.WHITE,
				{"color_fn": coat.call("muzzle"), "weights_fn": head_only, "shade": 0.3})
			var eye_p: Vector3 = _mx(s["eye"], side) * k
			cm.part_v(fur, BugBodies.ellipsoid(0.42 * k, 0.22 * k, 0.34 * k, 8, 5), head,
				Transform3D(Basis.IDENTITY, eye_p + Vector3(side * -0.05, 0.38, 0.12) * k), Color.WHITE,
				{"color_fn": coat.call("head"), "weights_fn": head_only, "shade": 0.2})
	var nose_c: Vector3 = (s["nose"] as Vector3) * k
	var nr: Vector3 = (s["nose_r"] as Vector3) * k
	var nose_col := Color(0.86, 0.48, 0.5) if kind == "cat" else Color(0.07, 0.055, 0.05)
	cm.part_v(skin, BugBodies.ellipsoid(nr.x, nr.y, nr.z, 12, 6), head, Transform3D(Basis.IDENTITY, nose_c), nose_col,
		{"weights_fn": head_only, "shade": 0.3, "color_fn": func(pp: Vector3, _n: Vector3, _p: Vector3) -> Color:
			# Nostrils: two dark commas low on the front.
			var q := Vector2(absf(pp.x) / nr.x - 0.45, pp.y / nr.y + 0.15)
			return nose_col.darkened(0.6) if q.length() < 0.25 and pp.z < 0.0 else nose_col})
	# Lower jaw (opens to pant, hiss, bark and yawn) and the tongue.
	var jb := cm.bone(jaw)
	var jaw_only := func(_p: Vector3) -> Array: return [PackedInt32Array([jb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
	cm.part_v(fur, _sweep(_scaled(s["jaw_pts"], k), _scaled2(s["jaw_r"], k), 12, Vector3.RIGHT, true, true), jaw, Transform3D.IDENTITY, Color.WHITE,
		{"color_fn": coat.call("jaw"), "weights_fn": jaw_only, "shade": 0.35})
	var mouth_in: Vector3 = (s["jaw_pts"][1] as Vector3) * k + Vector3(0, 0.1 * k, 0)
	var jaw_len := ((s["jaw_pts"][0] as Vector3).distance_to(s["jaw_pts"][2] as Vector3)) * k
	cm.part_v(skin, BugBodies.ellipsoid((s["jaw_r"][1] as Vector2).x * 0.75 * k, 0.1 * k, jaw_len * 0.42, 10, 5), jaw,
		Transform3D(Basis.IDENTITY, mouth_in), Color(0.42, 0.12, 0.14), {"weights_fn": jaw_only, "shade": 0.1})
	var tb := cm.bone(tongue)
	var tongue_only := func(_p: Vector3) -> Array: return [PackedInt32Array([tb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
	var tl := 1.5 * k if kind != "cat" else 0.8 * k
	var t0: Vector3 = (s["tongue"] as Vector3) * k
	cm.part_v(skin, BugBodies.ellipsoid(0.36 * k * (0.7 if kind == "cat" else 1.0), 0.09 * k, tl * 0.5, 10, 5), tongue,
		Transform3D(Basis.IDENTITY, t0 + Vector3(0, 0, -tl * 0.45)), Color(0.88, 0.42, 0.48),
		{"weights_fn": tongue_only, "shade": 0.15, "color_fn": func(pp: Vector3, _n: Vector3, _p: Vector3) -> Color:
			# A darker groove down the middle.
			return Color(0.72, 0.3, 0.36) if absf(pp.x) < 0.05 * k and pp.y > 0.0 else Color(0.88, 0.42, 0.48)})
	# Teeth: a cat's fangs, a dog's canines.
	var mr: Vector2 = (s["muzzle_r"][2] as Vector2) * k
	var fang_at: Vector3 = ((s["muzzle"][1] as Vector3).lerp(s["muzzle"][2] as Vector3, 0.65)) * k
	for side: float in [-1.0, 1.0]:
		var fz := fang_at + Vector3(side * 0.55 * mr.x, -0.45 * mr.y, 0)
		cm.part_v(skin, BugBodies.cone(0.12 * mr.y, 0.5 * mr.y, 5), head, BugBodies.axis_xf(fz, fz - Vector3(0, 0.5 * mr.y, 0)),
			Color(0.95, 0.93, 0.85), {"weights_fn": head_only, "shade": 0.05})

	# --- Eyes: dark core, bright rim, one crisp highlight; lids blink ---------------------
	for e: String in ["L", "R"]:
		var side := -1.0 if e == "L" else 1.0
		var ec: Vector3 = _mx(s["eye"], side) * k
		var er := float(s["eye_r"]) * k
		var gaze := Vector3(side * float(s["eye_out"]), 0.05, -1.0).normalized()
		var exf := _aim(ec, gaze)
		cm.part_v(eyes, BugBodies.ellipsoid(er, er, er, 14, 8), head, exf, Color.WHITE,
			{"weights_fn": head_only, "shade": 0.0, "color_fn": func(pp: Vector3, _n: Vector3, _p: Vector3) -> Color:
				return _eye_col(kind, pp / er)})
		var hl := ec + gaze * er * 0.93 + Vector3(-side * 0.25, 0.4, 0).normalized() * er * 0.36
		cm.part_v(eyes, BugBodies.ellipsoid(er * 0.16, er * 0.16, er * 0.1, 6, 3), head, Transform3D(Basis.IDENTITY, hl),
			Color(1.0, 1.0, 0.98), {"weights_fn": head_only, "shade": 0.0})
		# The lid: a dome over the eye; built open (rolled up into the brow),
		# the rig rolls it down to blink and sleep.
		var lb := cm.bone(lids[e])
		var lid_only := func(_p: Vector3) -> Array: return [PackedInt32Array([lb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
		var side_ax := Vector3.UP.cross(gaze).normalized()
		var lid_axis := gaze.rotated(side_ax, -LID_OPEN)
		cm.part_v(fur, _dome(er * 1.13, 12, 4), lids[e], BugBodies.axis_xf(ec, ec + lid_axis), Color.WHITE,
			{"color_fn": coat.call("lid"), "weights_fn": lid_only, "shade": 0.15})

	# --- Ears -----------------------------------------------------------------------------
	for e: String in ["L", "R"]:
		var side := -1.0 if e == "L" else 1.0
		var at: Vector3 = _mx(s["ear_at"], side) * k
		var eb := cm.bone(ears[e][0])
		var elen := float(s["ear_len"]) * k
		var ew := float(s["ear_w"]) * k
		if floppy:
			# A long soft flap: up out of the skull, folded over, hanging down.
			var eb2 := cm.bone(ears[e][1])
			var fold: Vector3 = at + Vector3(side * 0.42, -0.3, 0.0) * k
			var pts := [at + Vector3(-side * 0.25, -0.35, 0) * k, at + Vector3(side * 0.12, 0.08, 0) * k, fold,
				fold + Vector3(side * 0.18, -elen * 0.35, 0.05 * k), fold + Vector3(side * 0.2, -elen * 0.75, 0.1 * k),
				fold + Vector3(side * 0.12, -elen, 0.12 * k)]
			var rads := [Vector2(0.22, 0.45), Vector2(0.18, 0.55), Vector2(0.14, 0.62), Vector2(0.12, 0.72), Vector2(0.11, 0.62), Vector2(0.09, 0.34)]
			for i in rads.size():
				rads[i] = Vector2((rads[i] as Vector2).x * k, (rads[i] as Vector2).y * ew / 0.72)
			var ej := [_poly_s(pts, fold)]
			var ear_w := func(p: Vector3) -> Array: return _chain_w([eb, eb2], ej, [0.35 * k], _poly_s(pts, p))
			cm.part_v(fur, _sweep(pts, rads, 10, Vector3(side, 0, 0), true, true), ears[e][0], Transform3D.IDENTITY, Color.WHITE,
				{"color_fn": coat.call("ear"), "weights_fn": ear_w, "uv": "wrap", "wrap_len": elen, "wrap_circ": ew * 2.0, "shade": 0.3})
		else:
			# Upright triangles with a pink inside and a dark tip.
			var tip := at + Vector3(side * 0.22, elen, 0.05 * k)
			var pts2 := [at + Vector3(0, -0.4, 0.05) * k, at, at.lerp(tip, 0.5), tip]
			var rads2 := [Vector2(ew * 0.55, 0.32 * k), Vector2(ew * 0.5, 0.26 * k), Vector2(ew * 0.32, 0.17 * k), Vector2(0.05 * k, 0.04 * k)]
			var ear_only := func(_p: Vector3) -> Array: return [PackedInt32Array([eb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
			cm.part_v(fur, _sweep(pts2, rads2, 10, Vector3(1, 0, 0), true, false), ears[e][0], Transform3D.IDENTITY, Color.WHITE,
				{"color_fn": coat.call("ear"), "weights_fn": ear_only, "shade": 0.25})
			var inner := at.lerp(tip, 0.38) + Vector3(0, 0, -0.17 * k)
			cm.part_v(skin, BugBodies.ellipsoid(ew * 0.3, elen * 0.36, 0.06 * k, 8, 5), ears[e][0],
				Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -side * 0.15)), inner), Color(0.9, 0.58, 0.58),
				{"weights_fn": ear_only, "shade": 0.1})
	if s.get("whiskers", false):
		for e: String in ["L", "R"]:
			var side := -1.0 if e == "L" else 1.0
			var wb := cm.bone(whiskers[e])
			var wonly := func(_p: Vector3) -> Array: return [PackedInt32Array([wb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
			for i in 4:
				var root := ((s["muzzle"][1] as Vector3) + Vector3(side * 0.5, -0.02 - i * 0.08, -0.1 + i * 0.04)) * k
				var tipw := root + Vector3(side * 2.3, 0.35 - i * 0.3, 0.55 + i * 0.12) * k
				cm.part_v(skin, BugBodies.cone(0.028 * k, root.distance_to(tipw), 3), whiskers[e], BugBodies.axis_xf(root, tipw),
					Color(0.96, 0.94, 0.88), {"weights_fn": wonly, "shade": 0.0})

	# --- Legs: one smooth limb each, from inside the body down to the paw ---------------
	for ln: String in ["FL", "FR", "HL", "HR"]:
		var side := -1.0 if ln.ends_with("L") else 1.0
		var front := ln.begins_with("F")
		var raw: Array = s["front"] if front else s["hind"]
		var rr: Array = s["front_r"] if front else s["hind_r"]
		var j0: Vector3 = _mx(raw[0], side) * k
		var j1: Vector3 = _mx(raw[1], side) * k
		var j2: Vector3 = _mx(raw[2], side) * k
		var j3: Vector3 = _mx(raw[3], side) * k
		var r0: Vector2 = (rr[0] as Vector2) * k
		# The joint itself stays under the skin of the body.
		var ring := _ring_at(s["torso"], (raw[0] as Vector3).z)
		var room := (float(ring[0]) - absf((raw[0] as Vector3).x) - 0.15) * k
		if r0.x > room:
			r0 *= maxf(room, 0.35 * k) / r0.x
		var r1: Vector2 = (rr[1] as Vector2) * k
		var r2: Vector2 = (rr[2] as Vector2) * k
		var r3: Vector2 = (rr[3] as Vector2) * k
		var top := j0 + Vector3(-side * 0.35 * k, 0.9 * k, 0.15 * k * (1.0 if front else -1.0))
		var pts := [top, j0, j0.lerp(j1, 0.5), j1, j1.lerp(j2, 0.5), j2, j2.lerp(j3, 0.5), j3]
		var mid := (r0 + r1) * 0.5 * (1.08 if not front else 1.02)
		if not front:
			# The thigh is widest where it leaves the haunch.
			mid = mid.max((rr[0] as Vector2) * k * 0.78)
		var rads := [r0 * 0.9, r0, mid, r1, (r1 + r2) * 0.5, r2, (r2 + r3) * 0.5, r3]
		var chain := []
		for n: Node3D in legs[ln]:
			chain.append(cm.bone(n))
		# The bend starts below the joint, so the top of the limb moves with
		# the body and the thigh or upper arm flexes rather than folds.
		var js := [_poly_s(pts, j0) + 0.55 * k, _poly_s(pts, j1), _poly_s(pts, j2), _poly_s(pts, j3)]
		var bws := [0.8 * k, 0.32 * k, 0.24 * k, 0.15 * k]
		var leg_w := func(p: Vector3) -> Array: return _chain_w(chain, js, bws, _poly_s(pts, p))
		var region := "leg_f" if front else "leg_h"
		cm.part_v(fur, _sweep(pts, rads, 12, Vector3.RIGHT, false, false), legs[ln][1], Transform3D.IDENTITY, Color.WHITE,
			{"color_fn": coat.call(region), "weights_fn": leg_w, "uv": "wrap", "wrap_len": j0.distance_to(j3) + 1.0 * k,
			"wrap_circ": TAU * r1.x, "shade": 0.3})
		_paw(cm, fur, skin, legs[ln][4], j3, k * float(s["paw"]), bool(s["claws"]), coat.call("toe"), kind)

	# --- Tail: five joints, thick at the root, a tip of its own colour -----------------
	var tail_pts: Array = [(s["tail"] as Vector3) * k + Vector3(0, -0.2 * k, -0.6 * k)]
	var tail_rad: Array = [Vector2(1.0, 1.0) * float((s["tail_r"] as Vector2).x) * k * 1.25]
	var tail_chain := [cm.bone(hips)]
	var tail_j := []
	for i in 6:
		var p := (s["tail"] as Vector3) * k + Vector3(0, 0, tail_seg * k * i)
		tail_pts.append(p)
		var r := lerpf((s["tail_r"] as Vector2).x, (s["tail_r"] as Vector2).y, i / 5.0) * k
		tail_rad.append(Vector2(r, r * 1.05))
		if i < 5:
			tail_chain.append(cm.bone(tails[i]))
	for i in 5:
		tail_j.append(_poly_s(tail_pts, tail_pts[i + 1]))
	var tail_bw := [0.35 * k, 0.45 * tail_seg * k, 0.45 * tail_seg * k, 0.45 * tail_seg * k, 0.45 * tail_seg * k]
	var tail_w := func(p: Vector3) -> Array: return _chain_w(tail_chain, tail_j, tail_bw, _poly_s(tail_pts, p))
	cm.part_v(fur, _sweep(tail_pts, tail_rad, 10, Vector3.RIGHT, false, true), tails[0], Transform3D.IDENTITY, Color.WHITE,
		{"color_fn": coat.call("tail"), "weights_fn": tail_w, "uv": "wrap", "wrap_len": float(s["tail_len"]) * k,
		"wrap_circ": TAU * float((s["tail_r"] as Vector2).x) * k, "shade": 0.25})

	# The skin bends past its rest bounds (tail up, head stretched, legs out).
	var body := cm.finish("Body", AABB(Vector3(-6.0, -1.5, -12.5) * k, Vector3(12.0, 14.5, 26.0) * k))
	body.visible = false
	body.set_meta(&"vertices", cm.vertex_count)
	var sk_node := body.get_parent() as Skeleton3D
	sk_node.remove_meta(&"pivots")
	sk_node.set_meta(&"pet_motor", {"kind": kind, "k": k, "floppy": floppy, "whiskers": s.get("whiskers", false),
		"ball_h": ((s["front"] as Array)[3] as Vector3).y * k, "eye_out": float(s["eye_out"]), "lid_open": LID_OPEN})
	v.remove_child(frame)
	frame.free()
	return body


## A paw: a soft pad of fur, four toes that spread under load, leather pads
## beneath and (dogs) four blunt claws. Rigid to the paw bone.
static func _paw(cm: CreatureMesh, fur: int, skin: int, pivot: Node3D, ball: Vector3, k: float, claws: bool, coat: Callable, kind: String) -> void:
	var pb := cm.bone(pivot)
	var only := func(_p: Vector3) -> Array: return [PackedInt32Array([pb, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
	var g := Vector3(ball.x, 0.0, ball.z)
	cm.part_v(fur, BugBodies.ellipsoid(0.5 * k, 0.3 * k, 0.62 * k, 12, 6), pivot, Transform3D(Basis.IDENTITY, g + Vector3(0, 0.3 * k, -0.08 * k)), Color.WHITE,
		{"color_fn": coat, "weights_fn": only, "shade": 0.35})
	var pad := Color(0.2, 0.14, 0.13) if kind != "cat" else Color(0.62, 0.38, 0.38)
	var toes := [Vector3(-0.38, 0, -0.5), Vector3(-0.13, 0, -0.66), Vector3(0.13, 0, -0.66), Vector3(0.38, 0, -0.5)]
	for t: Vector3 in toes:
		var c := g + Vector3(t.x * k, 0.2 * k, t.z * k)
		cm.part_v(fur, BugBodies.ellipsoid(0.18 * k, 0.18 * k, 0.22 * k, 8, 5), pivot, Transform3D(Basis.IDENTITY, c), Color.WHITE,
			{"color_fn": coat, "weights_fn": only, "shade": 0.35})
		cm.part_v(skin, BugBodies.ellipsoid(0.12 * k, 0.05 * k, 0.13 * k, 6, 3), pivot, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.16 * k, 0.02 * k)),
			pad, {"weights_fn": only, "shade": 0.0})
		if claws:
			var cr := c + Vector3(0, -0.02 * k, -0.18 * k)
			cm.part_v(skin, BugBodies.cone(0.05 * k, 0.17 * k, 4), pivot, BugBodies.axis_xf(cr, cr + Vector3(0, -0.07, -0.16).normalized() * 0.17 * k),
				Color(0.14, 0.12, 0.1), {"weights_fn": only, "shade": 0.0})
	cm.part_v(skin, BugBodies.ellipsoid(0.3 * k, 0.06 * k, 0.24 * k, 8, 4), pivot, Transform3D(Basis.IDENTITY, g + Vector3(0, 0.05 * k, -0.04 * k)),
		pad, {"weights_fn": only, "shade": 0.0})


## A part's frame at `c` with +Y along `dir` and +X level (an eye: its
## pupil slit stays upright).
static func _aim(c: Vector3, dir: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := Vector3.UP.cross(y).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), c)


static func _pv(v: Node3D, parent: Node3D, n: String, at: Vector3, k: float) -> Node3D:
	return BugBodies._pivot(v, parent, n, at * k)


static func _mx(p: Vector3, side: float) -> Vector3:
	return Vector3(p.x * side, p.y, p.z)


static func _scaled(a: Array, k: float) -> Array:
	var out := []
	for p: Vector3 in a:
		out.append(p * k)
	return out


static func _scaled2(a: Array, k: float) -> Array:
	var out := []
	for p: Vector2 in a:
		out.append(p * k)
	return out


## The four heaviest bones, normalised.
static func _top4(w: Dictionary) -> Array:
	var items := []
	for b: int in w.keys():
		var x := float(w[b])
		if x > 0.0001:
			items.append([b, x])
	items.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var bones := PackedInt32Array([0, 0, 0, 0])
	var ws := PackedFloat32Array([0, 0, 0, 0])
	var total := 0.0
	for i in mini(items.size(), 4):
		total += float(items[i][1])
	if total <= 0.0:
		return [bones, PackedFloat32Array([1, 0, 0, 0])]
	for i in mini(items.size(), 4):
		bones[i] = int(items[i][0])
		ws[i] = float(items[i][1]) / total
	return [bones, ws]


## Weights along a chain of bones, blended over `bw` either side of each joint
## (joint j sits between chain[j] and chain[j + 1]; `s` is arc length).
## The torso's cross-section [half-width, half-height above, below, centre
## height] at `z`, between its rings.
static func _ring_at(rings: Array, z: float) -> Array:
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		if (float(a[0]) - z) * (float(b[0]) - z) <= 0.0:
			var t := (z - float(a[0])) / (float(b[0]) - float(a[0])) if float(b[0]) != float(a[0]) else 0.0
			return [lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t), lerpf(a[4], b[4], t)]
	return [1.0, 1.0, 1.0, 6.0]


static func _chain_w(chain: Array, joints: Array, bw: Array, s: float) -> Array:
	var w := {}
	var prev := 1.0
	for j in joints.size():
		var t := smoothstep(float(joints[j]) - float(bw[j]), float(joints[j]) + float(bw[j]), s)
		w[int(chain[j])] = float(w.get(int(chain[j]), 0.0)) + prev - t
		prev = t
	w[int(chain[joints.size()])] = float(w.get(int(chain[joints.size()]), 0.0)) + prev
	return _top4(w)


## Arc length along polyline `pts` of the point nearest `p`.
static func _poly_s(pts: Array, p: Vector3) -> float:
	var best := INF
	var best_s := 0.0
	var acc := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ab := b - a
		var l := ab.length()
		var t := clampf((p - a).dot(ab) / maxf(l * l, 0.000001), 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			best_s = acc + l * t
		acc += l
	return best_s


## The barrel: superelliptic rings (a flat back, a rounder belly), rump to chest.
static func _poly_len(pts: Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += (pts[i] as Vector3).distance_to(pts[i - 1])
	return l


## The largest circumference of a swept tube (radii as half-width, half-height).
static func _max_circ(rads: Array) -> float:
	var c := 0.0
	for r: Vector2 in rads:
		c = maxf(c, PI * (r.x + r.y))
	return c


static func _torso(rings: Array, k: float, seg: int) -> ArrayMesh:
	var out: Array = []
	for r: Array in rings:
		var ring := PackedVector3Array()
		var z := float(r[0]) * k
		var hw := float(r[1]) * k
		for j in seg + 1:
			var a := TAU * j / seg
			var c := cos(a)
			var sn := sin(a)
			var e := 2.5 if sn > 0.0 else 2.1
			var h := float(r[2]) * k if sn > 0.0 else float(r[3]) * k
			var x := hw * signf(c) * pow(absf(c), 2.0 / e)
			var y := float(r[4]) * k + h * signf(sn) * pow(absf(sn), 2.0 / e)
			ring.append(Vector3(x, y, z))
		out.append(ring)
	return _grid(out, Vector3(0, 0, 1), Vector3(0, 0, -1))


## A tube along polyline `pts` with an elliptical section per point (x across
## `side`, y in the plane of the bend). Ends are closed with a rounded cap.
static func _sweep(pts: Array, rads: Array, seg: int, side: Vector3, cap_a: bool, cap_b: bool) -> ArrayMesh:
	var n := pts.size()
	var rings: Array = []
	var tans: Array[Vector3] = []
	for i in n:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, n - 1)]
		tans.append((b - a).normalized())
	for i in n:
		var t := tans[i]
		var x := (side - t * side.dot(t))
		if x.length() < 0.001:
			x = Vector3.FORWARD - t * Vector3.FORWARD.dot(t)
		x = x.normalized()
		var y := t.cross(x).normalized()
		var r: Vector2 = rads[i]
		var ring := PackedVector3Array()
		for j in seg + 1:
			var ang := TAU * j / seg
			ring.append((pts[i] as Vector3) + x * r.x * cos(ang) + y * r.y * sin(ang))
		rings.append(ring)
	if cap_a:
		var c0 := PackedVector3Array()
		var r0: Vector2 = rads[0]
		var p0: Vector3 = (pts[0] as Vector3) - tans[0] * minf(r0.x, r0.y) * 0.7
		for j in seg + 1:
			c0.append(p0)
		rings.push_front(c0)
	if cap_b:
		var c1 := PackedVector3Array()
		var r1: Vector2 = rads[n - 1]
		var p1: Vector3 = (pts[n - 1] as Vector3) + tans[n - 1] * minf(r1.x, r1.y) * 0.7
		for j in seg + 1:
			c1.append(p1)
		rings.append(c1)
	return _grid(rings, -tans[0], tans[n - 1])


## A half dome along +Y (an eyelid).
static func _dome(r: float, seg: int, rings: int) -> ArrayMesh:
	var lr: Array = []
	for i in rings + 1:
		var phi := PI * 0.5 * i / rings
		lr.append([r * sin(phi), r * cos(phi), r * cos(phi)])
	return SmoothMesh.lathe(lr, seg)


## Rings of points (each closed: last == first) into a smooth mesh; normals
## from the grid, facing out; `fa` / `fb` face the closed ends.
static func _grid(rings: Array, fa: Vector3, fb: Vector3) -> ArrayMesh:
	var nr := rings.size()
	var ns := (rings[0] as PackedVector3Array).size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var lens := PackedFloat32Array([0.0])
	for i in range(1, nr):
		var ca := Vector3.ZERO
		var cb := Vector3.ZERO
		for j in ns - 1:
			ca += (rings[i - 1] as PackedVector3Array)[j]
			cb += (rings[i] as PackedVector3Array)[j]
		lens.append(lens[i - 1] + ca.distance_to(cb) / float(ns - 1))
	var total := maxf(lens[nr - 1], 0.0001)
	for i in nr:
		var r: PackedVector3Array = rings[i]
		var ra: PackedVector3Array = rings[maxi(i - 1, 0)]
		var rb: PackedVector3Array = rings[mini(i + 1, nr - 1)]
		var centre := Vector3.ZERO
		for j in ns - 1:
			centre += r[j]
		centre /= float(ns - 1)
		for j in ns:
			var jp := (j + 1) % (ns - 1)
			var jm := (j - 1 + ns - 1) % (ns - 1)
			var around := r[jp] - r[jm]
			var along := rb[j] - ra[j]
			var nrm := around.cross(along)
			if around.length() < 0.00001 or nrm.length() < 0.0000001:
				nrm = fa if i < nr * 0.5 else fb
			nrm = nrm.normalized()
			if nrm.dot(r[j] - centre) < 0.0:
				nrm = -nrm
			verts.append(r[j])
			norms.append(nrm)
			uvs.append(Vector2(float(j) / float(ns - 1), lens[i] / total))
			cols.append(Color.WHITE)
	for i in nr - 1:
		for j in ns - 1:
			var a0 := i * ns + j
			var b0 := a0 + 1
			var a1 := a0 + ns
			var b1 := a1 + 1
			# Clockwise seen from outside (Godot's front faces).
			var nq := norms[a0] + norms[b0] + norms[a1] + norms[b1]
			var g := (verts[b0] - verts[a0]).cross(verts[a1] - verts[a0])
			if g.length() < 0.0000001:
				g = (verts[b1] - verts[a1]).cross(verts[a0] - verts[a1])
			if g.dot(nq) < 0.0:
				idx.append_array([a0, b0, a1, b0, b1, a1])
			else:
				idx.append_array([a0, a1, b0, b0, a1, b1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# --- Colour -------------------------------------------------------------------------------

## Soft value noise for natural edges between coat colours.
static func _nz(p: Vector3) -> float:
	return (sin(p.x * 2.3 + p.z * 1.1) * 0.5 + sin(p.y * 3.1 - p.x * 1.7 + 1.3) * 0.3 + sin(p.z * 4.7 + p.y * 2.9) * 0.2)


static func _lerp(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


## Coat colour at `p` (pet units, before the size), by body region.
static func _coat(kind: String, region: String, p: Vector3, n: Vector3, s: Dictionary) -> Color:
	if region in ["head", "lid", "muzzle", "jaw", "ear"]:
		p -= s.get("head_shift", Vector3.ZERO) as Vector3
	match kind:
		"cat":
			return _cat_coat(region, p, n, s)
		"puppy":
			return _puppy_coat(region, p, n, s)
	return _dog_coat(region, p, n, s)


## Beagle tri-colour: tan, a black saddle, white chest, legs, muzzle, blaze
## and tail tip.
static func _dog_coat(region: String, p: Vector3, n: Vector3, s: Dictionary) -> Color:
	var tan_c := Color(0.72, 0.46, 0.22)
	var deep := Color(0.58, 0.35, 0.15)
	var white := Color(0.95, 0.93, 0.88)
	var black := Color(0.1, 0.085, 0.075)
	var nz := _nz(p)
	match region:
		"torso", "neck":
			var c := _lerp(tan_c, deep, smoothstep(6.5, 8.0, p.y) * 0.6)
			var saddle := smoothstep(6.75, 7.05, p.y + nz * 0.25) * smoothstep(-2.6, -1.6, p.z + nz * 0.3) * smoothstep(4.8, 3.9, p.z + nz * 0.3)
			if region == "neck":
				saddle = 0.0
			c = _lerp(c, black, saddle)
			var belly := smoothstep(4.9, 4.3, p.y + nz * 0.2) * smoothstep(3.2, 2.2, p.z)
			var bib := smoothstep(-3.6, -4.6, p.z + nz * 0.25) * smoothstep(6.9, 6.2, p.y)
			if region == "neck":
				bib = smoothstep(0.1, -0.5, n.y) * smoothstep(8.2, 7.0, p.y)
			return _lerp(c, white, maxf(belly, bib))
		"leg_f":
			return _lerp(tan_c, white, smoothstep(3.6, 2.9, p.y + nz * 0.2))
		"leg_h":
			return _lerp(_lerp(tan_c, deep, smoothstep(4.5, 5.5, p.y) * 0.5), white, smoothstep(2.4, 1.7, p.y + nz * 0.2))
		"toe":
			return white
		"head", "lid":
			var c2 := _lerp(tan_c, deep, smoothstep(9.3, 10.1, p.y) * 0.5)
			var blaze := smoothstep(0.32, 0.18, absf(p.x)) * smoothstep(9.15, 9.35, p.y) * smoothstep(-6.2, -7.0, p.z)
			return _lerp(c2, white, blaze)
		"muzzle", "jaw":
			var c3 := _lerp(white, tan_c, smoothstep(-7.9, -7.3, p.z) * smoothstep(8.4, 8.9, p.y))
			if region == "jaw":
				c3 = white.darkened(0.05)
			return c3
		"ear":
			return _lerp(deep.darkened(0.15), tan_c, smoothstep(9.0, 9.6, p.y) * 0.4)
		"tail":
			var t := (p.z - (s["tail"] as Vector3).z) / float(s["tail_len"])
			var c4 := _lerp(tan_c, black, smoothstep(0.1, 0.25, t) * smoothstep(0.75, 0.6, t) * smoothstep(-0.3, 0.3, n.y + 0.2))
			return _lerp(c4, white, smoothstep(0.66, 0.74, t))
	return tan_c


## Orange tabby: bands that follow the body, an "M" on the brow, cheek lines,
## a cream belly, muzzle, chin and toes, a ringed tail with a dark tip.
static func _cat_coat(region: String, p: Vector3, n: Vector3, s: Dictionary) -> Color:
	var base := Color(0.94, 0.58, 0.22)
	var stripe := Color(0.55, 0.24, 0.06)
	var cream := Color(0.98, 0.88, 0.72)
	var nz := _nz(p)
	match region:
		"torso", "neck":
			var dorsal := smoothstep(0.35, 0.0, absf(p.x)) * smoothstep(7.2, 7.8, p.y)
			var band := smoothstep(0.05, 0.4, sin(p.z * 2.1 + nz * 1.4 + absf(p.x) * 0.5))
			band *= smoothstep(5.0, 6.2, p.y + nz * 0.3)
			var c := _lerp(base, stripe, maxf(band * 0.95, dorsal))
			var belly := smoothstep(4.9, 4.3, p.y + nz * 0.2) * smoothstep(3.5, 2.0, p.z)
			var chest_c := smoothstep(-3.8, -4.8, p.z + nz * 0.3) * smoothstep(6.6, 5.8, p.y)
			if region == "neck":
				chest_c = smoothstep(0.0, -0.6, n.y) * smoothstep(7.6, 6.6, p.y)
			return _lerp(c, cream, maxf(belly, chest_c))
		"leg_f", "leg_h":
			var outer := smoothstep(-0.2, 0.4, signf(p.x) * n.x)
			var band2 := smoothstep(0.15, 0.5, sin(p.y * 2.7 + nz)) * outer * smoothstep(0.9, 1.6, p.y)
			var c2 := _lerp(base, stripe, band2 * 0.9)
			return _lerp(c2, cream, smoothstep(1.4, 0.7, p.y) + smoothstep(0.2, -0.6, signf(p.x) * n.x) * 0.5)
		"toe":
			return cream
		"head", "lid":
			var top := smoothstep(8.7, 9.1, p.y)
			var m := smoothstep(0.55, 0.85, sin(p.x * 9.0)) * top * smoothstep(0.9, 0.5, absf(p.x)) * smoothstep(-5.9, -6.8, p.z)
			var cheek := smoothstep(0.7, 1.0, absf(p.x)) * smoothstep(0.5, 0.8, sin(p.y * 7.0 + p.z * 1.5)) * smoothstep(8.6, 8.1, p.y)
			var c3 := _lerp(base, stripe, maxf(m, cheek) * 0.85)
			return _lerp(c3, cream, smoothstep(8.05, 7.7, p.y) * smoothstep(-7.0, -7.6, p.z))
		"muzzle", "jaw":
			return _lerp(cream, base, smoothstep(-7.5, -7.1, p.z) * smoothstep(8.1, 8.4, p.y) * 0.8)
		"ear":
			return _lerp(base, stripe.darkened(0.3), smoothstep(10.3, 10.8, p.y))
		"tail":
			var t := (p.z - (s["tail"] as Vector3).z) / float(s["tail_len"])
			var ring := smoothstep(0.2, 0.6, sin(t * 26.0))
			return _lerp(_lerp(base, stripe, ring * 0.9), stripe.darkened(0.35), smoothstep(0.86, 0.95, t))
	return base


## A cream-white puppy: brown ears, a brown patch round its left eye, a small
## black saddle and a pink belly.
static func _puppy_coat(region: String, p: Vector3, n: Vector3, s: Dictionary) -> Color:
	var white := Color(0.96, 0.93, 0.87)
	var brown := Color(0.55, 0.34, 0.16)
	var black := Color(0.12, 0.1, 0.09)
	var pink := Color(0.97, 0.8, 0.76)
	var nz := _nz(p)
	match region:
		"torso":
			var saddle := smoothstep(0.75, 0.45, Vector2(p.x * 0.8, p.z - 1.4).length() / 2.2 + nz * 0.12) * smoothstep(6.3, 6.8, p.y)
			var c := _lerp(white, black, saddle)
			var belly := smoothstep(3.6, 3.0, p.y) * smoothstep(3.0, 1.0, p.z)
			return _lerp(c, pink, belly * 0.7)
		"ear":
			return brown
		"head", "lid":
			var eye_l: Vector3 = _mx(s["eye"], -1.0)
			var patch := smoothstep(1.05, 0.8, (p - eye_l).length() + nz * 0.12)
			return _lerp(white, brown, patch)
		"tail":
			var t := (p.z - (s["tail"] as Vector3).z) / float(s["tail_len"])
			return _lerp(white, brown, smoothstep(0.1, 0.3, t) * smoothstep(0.75, 0.55, t) * smoothstep(-0.2, 0.4, n.y))
	return white


## Eyes: `q` on the unit sphere, +Y the gaze. A dark pupil (a cat's a slit),
## a bright iris with a darker rim, a little white at the edges.
static func _eye_col(kind: String, q: Vector3) -> Color:
	var iris := Color(0.36, 0.2, 0.07) if kind != "cat" else Color(0.62, 0.74, 0.2)
	var rim := iris.darkened(0.5)
	var pupil := Color(0.02, 0.015, 0.015)
	var c := iris.lerp(rim, smoothstep(0.55, 0.32, q.y))
	if kind == "cat":
		c = c.lerp(Color(0.85, 0.72, 0.25), smoothstep(0.75, 0.95, q.y) * 0.35)
		if q.y > 0.6 and absf(q.x) < 0.12 * (1.0 - smoothstep(0.2, 0.5, absf(q.z))):
			return pupil
	elif q.y > 0.82:
		return pupil
	if q.y < 0.2:
		return Color(0.82, 0.78, 0.72) if kind != "cat" else rim
	return c

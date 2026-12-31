class_name Player3D
extends Node3D
## Your own animal in 3D, for the view from behind (WorldView3D, "chase"):
## a chunky figure in the same style as its 2D painting, built from the
## same look file (body by base: mammal, bird, frog, snake, lizard, glider;
## head, ears, snout, tail, markings and extras, in the skin's colours), or
## the detailed model where the animal has one. It faces -Z (up the rows).
## Driven from the run every frame (follow): hops with squash and stretch,
## turns to face the way it goes, breathes, wags, twitches its ears, swims,
## rides logs, wears its shield, and plays each kind of death.
## Lively (remote switch "lively_chase", on): a thin dark outline and a soft
## rim of light so it stands out from the jungle, a clear contact shadow,
## and springier moves: a crouch and stretch on take-off, a waddle from hop
## to hop, a squash that bounces back past round and settles, a nod and a
## tail and ear flop on landing, a puff of dust, a snappy turn that
## overshoots a touch, and between hops it shifts its weight, looks around
## and balances on whatever it rides.

const PART_NAMES := ["Rig", "Rig/Body", "Rig/Head", "Rig/Tail"]

var look: Dictionary = {}
var base := "mammal"
var detailed := false            # a model file (no coat shader: it has its own textures)
var rig: Node3D                  # pivot at the feet: squash, stretch, lean
var head: Node3D
var tail: Node3D
var legs: Node3D                 # back legs (frogs kick them out on a hop) or feet
var wings: Array[Node3D] = []    # birds' wings, gliders' membranes
var ears: Array[Node3D] = []
var _walk := {}                  # Walk3D's info when your animal is a model whose legs step
var _walk_per_hop := 1.0
var _shuffle := 0.0
var limb_style := ""             # PlayerLimbs hop style ("" when the limbs don't move)
var limb_pivots: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var limb_contacts: Array = []    # each limb's lowest points at rest (PlayerLimbs.grounded)
var tongue: Node3D
var shadow: MeshInstance3D
var bubble: MeshInstance3D
var ripple: MeshInstance3D       # rings spreading on the water while swimming
var height := 0.7                # world units, feet to the top of the head
var scale_k := 0.7
var mat: ShaderMaterial
var t := 0.0
var _yaw := 0.0
var _land := 1.0
var _was_hop := false
var _death := 0.0
var _base_y := 0.0
var _twitch := 2.0
var _twitch_ear := 0
var lively := true
var outline: ShaderMaterial      # the dark edge drawn after the body (lively)
var dust: MeshInstance3D         # a puff kicked up on landing (lively)
var _dust_t := 9.0
var _sq := 1.0                   # landing squash spring (1 = round), and its speed
var _sq_v := 0.0
var _wob := 0.0                  # side-to-side roll spring
var _wob_v := 0.0
var _nod := 0.0                  # forward nod spring (negative: tips forward)
var _nod_v := 0.0
var _yaw_v := 0.0
var _hops := 0
var _look := 0.0                 # looking around between hops
var _look_want := 0.0
var _look_t := 2.5

static var _shader: Shader
static var _shadow_mat: StandardMaterial3D
static var _bubble_mat: StandardMaterial3D
static var _ripple_mat: StandardMaterial3D
static var _dust_mat: StandardMaterial3D
static var _outline_shader: Shader
static var _walk_outline_shader: Shader


## Builds the figure for an animal. `look_override` is the equipped skin's
## look (or empty for the animal's own colours).
func setup(animal: Dictionary, look_override: Dictionary = {}) -> void:
	name = "Player"
	look = look_override if not look_override.is_empty() else animal.get("look", {})
	base = String(look.get("base", "mammal"))
	var size := float(look.get("size", 0.75))
	lively = RemoteConfig.enabled("lively_chase")
	if lively:
		outline = ShaderMaterial.new()
		outline.shader = _outline()
	_make_shadow()
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	var model_id := String(Content.models.get("animals", {}).get(String(animal.get("id", "")), ""))
	if look_override.is_empty() and Draw.detail > 0 and Models3D.has_model(model_id):
		_detailed(model_id, size)
	else:
		if PlayerLimbs.on() and Draw.detail > 0:
			limb_style = PlayerLimbs.style_for(String(animal.get("id", "")), look)
		_built(size)
		if limb_style != "":
			_find_contacts()
			for m in [mat, outline]:
				if m:
					m.set_shader_parameter("limbs", true)
					m.set_shader_parameter("limb_pivot", limb_pivots)
	if lively and mat:
		mat.next_pass = outline
	_make_bubble()
	if lively:
		_make_dust()


## The model file version (a few animals have one): fitted to the same
## height as the built figure would be, turned to face up the rows.
func _detailed(model_id: String, size: float) -> void:
	detailed = true
	var m := Models3D.creature({"model": model_id, "yaw": 0.0}, 1.0)
	var h := float(m.get_meta("height", 1.0))
	var want := (0.34 if lively else 0.3) if base == "frog" else (0.95 * size if base == "bird" else 0.82 * size)
	m.scale = Vector3.ONE * (want / maxf(0.01, h))
	m.rotation.y = PI
	rig.add_child(m)
	height = want
	head = m
	if PlayerLimbs.on():
		# its legs step on each hop (content/walk.json "player" "models")
		var pw: Dictionary = Content.walk.get("player", {}).get("models", {}).get(model_id, {})
		if not pw.is_empty():
			_walk = Walk3D.setup_gait(m, model_id, String(pw.get("gait", "")), float(pw.get("stride", 0.6)), lively)
			_walk_per_hop = float(pw.get("per_hop", 1.0))
			var rd: Dictionary = Content.walk.get("rigs", {}).get(model_id, {})
			if not _walk.is_empty() and rd.has("yaw"):
				# a model built turned (the orangutan): its rig runs along its
				# body, so turn it by as much to face, and step, the way it goes
				m.rotation.y = PI + deg_to_rad(float(rd.yaw) - float(Content.models.get("yaw", 90.0)))
			if not _walk.is_empty() and lively:
				# the outline follows the legs too
				outline = ShaderMaterial.new()
				outline.shader = _walk_outline()
				Walk3D._set_rig(outline, _walk.rig, {"gait": _walk.gait, "name": _walk.name})
	if lively:
		_define(m)


## Its own copies of the model's materials, with a soft rim of light (it
## reads against the dark jungle), sharp textures at a slant, and the outline.
func _define(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m0 := mi.get_active_material(i)
			if m0 == null:
				continue
			var m1: Material = m0.duplicate()
			if m1 is BaseMaterial3D:
				var bm := m1 as BaseMaterial3D
				bm.rim_enabled = true
				bm.rim = 0.6
				bm.rim_tint = 0.35
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m1.next_pass = outline
			if mi.material_override != null:
				mi.material_override = m1
				break
			mi.set_surface_override_material(i, m1)
	for ch in n.get_children():
		_define(ch)


func _built(size: float) -> void:
	mat = ShaderMaterial.new()
	mat.shader = _coat_shader()
	var marks := _marks()
	for k in marks:
		mat.set_shader_parameter(k, marks[k])
	var unit := 1.0
	match base:
		"bird":
			_bird()
			scale_k = 0.86 * size
			unit = 0.98
		"frog":
			_frog()
			scale_k = 1.2 * size
			unit = 0.56
		"snake":
			_snake()
			scale_k = 0.95 * size
			unit = 0.74
		"lizard":
			_lizard()
			scale_k = 1.05 * size
			unit = 0.62
		"glider":
			_glider()
			scale_k = 0.86 * size
			unit = 0.92
		_:
			_mammal()
			scale_k = 0.8 * size
			unit = 1.02
	rig.scale = Vector3.ONE * scale_k
	height = unit * scale_k


# ====================================================================== colours

func c(key: String, fallback := "#888888") -> Color:
	return Color(String(look.get("colors", {}).get(key, fallback)))


## A colour with coat: alpha 1 shows the markings on it, 0 keeps it plain.
static func coat(col: Color, k := 1.0) -> Color:
	return Color(col.r, col.g, col.b, k)


static func plain(col: Color) -> Color:
	return Color(col.r, col.g, col.b, 0.0)


## Shader settings for this animal's markings.
func _marks() -> Dictionary:
	var sec := c("secondary", "#222222")
	var d := {"kind": 0, "mark": sec, "mark2": c("primary").darkened(0.2), "cell": 0.12, "axis": Vector3.UP}
	match String(look.get("pattern", "")):
		"stripes":
			d.kind = 1
			d.cell = 0.075
		"bands":
			d.kind = 1
			d.cell = 0.09
			d.axis = Vector3.BACK
		"leg_stripes":
			d.kind = 1
			d.cell = 0.05
		"side_bars":
			d.kind = 2
			d.cell = 0.08
			d.axis = Vector3.BACK
		"spots":
			d.kind = 3
			d.cell = 0.11 if base in ["frog", "snake"] else 0.09
		"rosettes", "rosettes_small":
			d.kind = 4
			d.cell = 0.1 if look.pattern == "rosettes" else 0.075
			d.mark2 = c("primary").darkened(0.12)
		"clouds":
			d.kind = 5
			d.cell = 0.16
			d.mark2 = c("primary").darkened(0.25)
		"scales", "scallops":
			d.kind = 6
			d.cell = 0.07 if look.pattern == "scales" else 0.05
			d.mark = c("primary").darkened(0.35)
		"mottled":
			d.kind = 7
			d.cell = 0.12
		"dots":
			d.kind = 8
			d.cell = 0.06
		"dorsal_stripe":
			d.kind = 9
			d.cell = 0.035
	return d


# ====================================================================== parts

func _seg() -> int:
	return 16 if Draw.detail > 1 else (12 if Draw.detail == 1 else 8)


func _node(parent: Node3D, node_name: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _mesh(parent: Node3D, k: Scenery3D.Kit, node_name := "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = k.mesh()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func xf(pos: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0, s := 1.0) -> Transform3D:
	return Scenery3D.xf(pos, yaw, pitch, roll, s)


## Each limb's pose this frame (PlayerLimbs.pose), lifted so no foot or
## hand goes through the ground.
func limb_pose(k: float, hops: int, turn: float, clock: float) -> Array[Vector4]:
	return PlayerLimbs.grounded(PlayerLimbs.pose(limb_style, k, hops, turn, clock), limb_pivots, limb_contacts)


## The lowest points of each tagged limb at rest: its front, back, sides and
## bottom, near the ground.
func _find_contacts() -> void:
	var by_tag := {}
	for mi in rig.find_children("*", "MeshInstance3D", false, false):
		var mesh := (mi as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		var arr := mesh.surface_get_arrays(0)
		var uv2 = arr[Mesh.ARRAY_TEX_UV2]
		if uv2 == null or (uv2 as PackedVector2Array).is_empty():
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for vi in vs.size():
			var tg := int((uv2 as PackedVector2Array)[vi].x + 0.5) - 1
			if tg >= 0 and tg < 4:
				if not by_tag.has(tg):
					by_tag[tg] = PackedVector3Array()
				by_tag[tg].append((mi as MeshInstance3D).transform * vs[vi])
	limb_contacts = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for tg in by_tag:
		var pts: PackedVector3Array = by_tag[tg]
		var low := INF
		for v in pts:
			low = minf(low, v.y)
		var ext := [null, null, null, null, null]   # lowest, most forward, back, left, right
		for v in pts:
			if v.y > low + 0.03:
				continue
			if ext[0] == null or v.y < ext[0].y:
				ext[0] = v
			if ext[1] == null or v.z < ext[1].z:
				ext[1] = v
			if ext[2] == null or v.z > ext[2].z:
				ext[2] = v
			if ext[3] == null or v.x < ext[3].x:
				ext[3] = v
			if ext[4] == null or v.x > ext[4].x:
				ext[4] = v
		for v in ext:
			if v != null:
				limb_contacts[tg].append(v)


## Starts a limb in a kit (when this animal's limbs move): the vertices
## added next belong to slot `i` (PlayerLimbs.SLOTS), swinging about `pivot`.
## Set k.tag = 0 after the limb.
func _limb(k: Scenery3D.Kit, i: int, pivot: Vector3, wave := false) -> void:
	if limb_style == "":
		return
	k.tag = i + 1
	limb_pivots[i] = Vector4(pivot.x, pivot.y, pivot.z, 1.0 if wave else 0.0)


## A tube made of alternating colour bands (ringed tails).
static func banded(k: Scenery3D.Kit, pts: PackedVector3Array, r0: float, r1: float, a: Color, b: Color, bands: int, seg: int) -> void:
	var curve := Curve3D.new()
	for p in pts:
		curve.add_point(p)
	var total := curve.get_baked_length()
	for i in bands:
		var k0 := float(i) / bands
		var k1 := float(i + 1) / bands
		var piece := PackedVector3Array()
		for j in 4:
			piece.append(curve.sample_baked(total * lerpf(k0, k1, j / 3.0)))
		var col := a if i % 2 == 0 else b
		k.tube(piece, lerpf(r0, r1, k0), lerpf(r0, r1, k1), col, col, seg)


## Two eyes on the front of a head (head-local), each with a coloured iris,
## a pupil and a catch-light.
func _eyes(k: Scenery3D.Kit, at: Vector3, gap: float, r: float, side_on := false) -> void:
	var iris := c("eye", "#3a2a1a")
	for sx in [-1.0, 1.0]:
		var p := at + Vector3(sx * gap, 0, 0)
		var out := Vector3(0, 0, -1) if not side_on else Vector3(sx, 0, -0.35).normalized()
		k.blob(xf(p), Vector3(r, r * 1.08, r), plain(Color("f6f2e8") if iris.get_luminance() < 0.25 else iris), 8, 0.0, 0.1)
		k.blob(xf(p + out * r * 0.55), Vector3(r, r * 1.05, r) * 0.62, plain(Color("140c08")), 8, 0.0, 0.0)
		k.blob(xf(p + out * r * 0.9 + Vector3(r * 0.25, r * 0.3, 0)), Vector3.ONE * r * 0.2, plain(Color.WHITE), 6, 0.0, 0.0)


# ====================================================================== mammals

func _mammal() -> void:
	var seg := _seg()
	var p := c("primary")
	var b := c("belly", "#f0e6d0")
	var sec := c("secondary", "#2a2018")
	var acc := c("accent", "#f0e6d0")
	var extras: Array = look.get("extras", [])
	var head_k := String(look.get("head", "round"))
	var wide := 1.15 if head_k in ["elephant", "ape", "blocky", "bear"] else 1.0
	var shaggy := 0.16 if "shaggy" in extras else 0.0
	var stripes_on_legs := String(look.get("pattern", "")) == "leg_stripes"
	var body_coat := 0.0 if stripes_on_legs or String(look.get("pattern", "")) in ["chest_crescent", "throat_patch", "cap", "eye_mask", "eye_rings", "eye_patches", "face_marks"] else 1.0
	var bk := Scenery3D.Kit.new()
	# sitting body, a little pear-shaped, with a paler belly in front
	bk.blob(xf(Vector3(0, 0.34, 0.03)), Vector3(0.27 * wide, 0.27, 0.25), coat(p, body_coat), seg, shaggy)
	bk.blob(xf(Vector3(0, 0.3, -0.09)), Vector3(0.18 * wide, 0.2, 0.17), plain(b), seg)
	match String(look.get("pattern", "")):
		"chest_crescent":
			bk.blob(xf(Vector3(0, 0.44, -0.15), 0.0, 0.25), Vector3(0.15, 0.05, 0.08), plain(acc), seg)
		"throat_patch":
			bk.blob(xf(Vector3(0, 0.46, -0.13)), Vector3(0.12, 0.09, 0.1), plain(acc), seg)
		"spines":
			for i in 22:
				var a := (i % 11) / 10.0 * PI * 0.9 - PI * 0.45
				var row := i / 11
				var sp := Vector3(sin(a) * 0.25 * wide, 0.28 + row * 0.16 + cos(a) * 0.05, 0.16 + cos(a) * 0.1)
				bk.cylinder(xf(sp, 0.0, 0.9 - row * 0.35, -sin(a) * 0.9), 0.035, 0.0, 0.16, plain(sec.lerp(b, 0.5)), plain(b), 5)
	# rump and back legs (okapi: striped legs and rump)
	for sx in [-1.0, 1.0]:
		bk.blob(xf(Vector3(sx * 0.17 * wide, 0.16, 0.08)), Vector3(0.12, 0.12, 0.14), coat(p.darkened(0.05), 1.0 if stripes_on_legs else body_coat), seg)
	# arms (long ones reach the ground)
	var long_arms := "long_arms" in extras
	for sx2 in [-1.0, 1.0]:
		var sh := Vector3(sx2 * 0.25 * wide, 0.48, -0.04)
		var hand := Vector3(sx2 * 0.3 * wide, 0.1 if long_arms else 0.24, -0.12)
		_limb(bk, 0 if sx2 < 0.0 else 1, sh)
		bk.tube(PackedVector3Array([sh, sh.lerp(hand, 0.5) + Vector3(sx2 * 0.03, 0, 0), hand]), 0.07, 0.055, coat(p.darkened(0.08), body_coat), coat(p.darkened(0.12), body_coat), 7)
		bk.blob(xf(hand), Vector3(0.065, 0.055, 0.07), plain(sec if "dark_hands" in extras else p.darkened(0.2)), seg)
		bk.tag = 0
	# feet poking out in front, each swinging from its hip (one pivot for both
	# when the limbs don't move: they tuck up on a hop)
	var fk := Scenery3D.Kit.new()
	if limb_style != "":
		fk = bk
	else:
		legs = _node(rig, "Feet", Vector3(0, 0.18, 0))
	for sx3 in [-1.0, 1.0]:
		var hip := Vector3(sx3 * 0.15 * wide, 0.18, 0.0)
		_limb(fk, 2 if sx3 < 0.0 else 3, hip)
		fk.blob(xf(Vector3(sx3 * 0.15 * wide, -0.125, -0.13) + (Vector3(0, 0.18, 0) if fk == bk else Vector3.ZERO)), Vector3(0.085, 0.06, 0.12), coat(p.darkened(0.2), 1.0 if stripes_on_legs else 0.0), seg)
		fk.tag = 0
	_mesh(rig, bk, "Body")
	if legs:
		_mesh(legs, fk)
	_tail_mammal(seg)
	# the head, on a pivot at its centre
	head = _node(rig, "Head", Vector3(0, 0.74, -0.02))
	var hk := Scenery3D.Kit.new()
	var hr := Vector3(0.29 * wide * (1.05 if head_k == "elephant" else 1.0), 0.275, 0.27)
	match head_k:
		"long", "fox", "pointy":
			hr = Vector3(0.26, 0.27, 0.28)
		"blocky":
			hr = Vector3(0.31, 0.25, 0.29)
		"otter", "civet":
			hr = Vector3(0.29, 0.25, 0.26)
		"cat":
			hr = Vector3(0.3, 0.265, 0.27)
	var head_coat := 0.0 if String(look.get("pattern", "")) in ["spines", "leg_stripes", "dorsal_stripe"] else 1.0
	hk.blob(xf(Vector3.ZERO), hr, coat(p, head_coat), seg, shaggy * 0.8)
	_face_marks(hk, hr, seg)
	_snout(hk, hr, seg)
	_eyes(hk, Vector3(0, 0.03, -hr.z * 0.86), hr.x * 0.38, 0.048)
	_head_extras(hk, hr, seg, extras)
	_mesh(head, hk)
	_ears(hr, seg)


func _face_marks(k: Scenery3D.Kit, hr: Vector3, seg: int) -> void:
	var sec := c("secondary", "#2a2018")
	var acc := c("accent", "#f0e6d0")
	match String(look.get("pattern", "")):
		"cap":
			k.blob(xf(Vector3(0, hr.y * 0.55, hr.z * 0.1)), Vector3(hr.x * 0.8, hr.y * 0.5, hr.z * 0.85), plain(sec), seg)
		"eye_mask":
			k.blob(xf(Vector3(0, 0.03, -hr.z * 0.62)), Vector3(hr.x * 0.86, 0.06, hr.z * 0.45), plain(acc), seg)
		"eye_rings":
			for sx in [-1.0, 1.0]:
				k.blob(xf(Vector3(sx * hr.x * 0.38, 0.03, -hr.z * 0.8)), Vector3(0.085, 0.09, 0.05), plain(sec), seg)
			k.blob(xf(Vector3(0, hr.y * 0.4, -hr.z * 0.7)), Vector3(0.025, 0.12, 0.08), plain(sec), 6)
		"eye_patches":
			k.blob(xf(Vector3(0, -0.02, -hr.z * 0.55)), Vector3(hr.x * 0.82, hr.y * 0.7, hr.z * 0.5), plain(c("face", "#f2f0ec")), seg)
			for sx2 in [-1.0, 1.0]:
				k.blob(xf(Vector3(sx2 * hr.x * 0.38, 0.03, -hr.z * 0.82), 0.0, 0.0, sx2 * 0.5), Vector3(0.075, 0.09, 0.05), plain(sec), seg)
		"face_marks":
			for sx3 in [-1.0, 1.0]:
				k.blob(xf(Vector3(sx3 * hr.x * 0.4, -0.06, -hr.z * 0.85)), Vector3(0.06, 0.04, 0.03), plain(acc), 8)


func _snout(k: Scenery3D.Kit, hr: Vector3, seg: int) -> void:
	var p := c("primary")
	var b := c("belly", "#f0e6d0")
	var sec := c("secondary", "#2a2018")
	var acc := c("accent", "#f0e6d0")
	var nose := Color("2a1a14")
	var z := -hr.z * 0.85
	match String(look.get("snout", "short")):
		"cat":
			for sx in [-1.0, 1.0]:
				k.blob(xf(Vector3(sx * 0.05, -0.08, z - 0.02)), Vector3(0.065, 0.055, 0.055), plain(b), seg)
			k.blob(xf(Vector3(0, -0.04, z - 0.06)), Vector3(0.035, 0.025, 0.025), plain(Color("d87a7a").darkened(0.2)), 8)
		"ape", "mandrill":
			k.blob(xf(Vector3(0, -0.08, z + 0.02)), Vector3(0.15, 0.11, 0.08), plain(b if look.snout == "ape" else sec), seg)
			if look.snout == "mandrill":
				k.blob(xf(Vector3(0, -0.04, z - 0.07)), Vector3(0.04, 0.09, 0.05), plain(acc), seg)
			k.blob(xf(Vector3(0, -0.06, z - 0.07)), Vector3(0.04, 0.025, 0.02), plain(nose), 8)
		"long":
			k.blob(xf(Vector3(0, -0.06, z - 0.05)), Vector3(0.09, 0.08, 0.14), plain(p.lightened(0.08)), seg)
			k.blob(xf(Vector3(0, -0.04, z - 0.18)), Vector3(0.045, 0.035, 0.03), plain(nose), 8)
		"fox", "coati", "beak_long":
			var tip := Vector3(0, -0.1, z - 0.26)
			if look.snout == "coati":
				tip = Vector3(0, -0.03, z - 0.3)
			var r0 := 0.09 if look.snout != "beak_long" else 0.045
			k.tube(PackedVector3Array([Vector3(0, -0.04, z + 0.06), Vector3(0, -0.07, z - 0.1), tip]), r0, 0.025, plain(p if look.snout != "beak_long" else sec), plain((b if look.snout == "fox" else p).darkened(0.05) if look.snout != "beak_long" else sec), 8)
			k.blob(xf(tip), Vector3(0.03, 0.028, 0.03), plain(nose), 8)
		"bear", "broad", "otter":
			var w := 0.15 if look.snout != "bear" else 0.12
			k.blob(xf(Vector3(0, -0.08, z - 0.02)), Vector3(w, 0.085, 0.1), plain(b), seg)
			k.blob(xf(Vector3(0, -0.03, z - 0.1)), Vector3(0.05, 0.035, 0.03), plain(nose), 8)
		"trunk", "tapir":
			var long: bool = look.snout == "trunk"
			var pts := PackedVector3Array([Vector3(0, -0.02, z), Vector3(0, -0.14, z - 0.12), Vector3(0, -0.34 if long else -0.2, z - 0.12), Vector3(0, -0.5 if long else -0.24, z - 0.18)])
			k.tube(pts, 0.085 if long else 0.07, 0.045, plain(p), plain(p.darkened(0.1)), 8)
			if long:
				for sx2 in [-1.0, 1.0]:
					k.tube(PackedVector3Array([Vector3(sx2 * 0.08, -0.12, z + 0.02), Vector3(sx2 * 0.1, -0.2, z - 0.06), Vector3(sx2 * 0.09, -0.2, z - 0.16)]), 0.025, 0.01, plain(Color("f4ecd8")), plain(Color("fffaf0")), 6)
		"proboscis":
			k.blob(xf(Vector3(0, -0.12, z - 0.04)), Vector3(0.08, 0.11, 0.07), plain(acc.lerp(Color("e8a070"), 0.5)), seg)
		"bill":
			k.blob(xf(Vector3(0, -0.07, z - 0.12)), Vector3(0.13, 0.035, 0.16), plain(sec), seg)
		_:
			k.blob(xf(Vector3(0, -0.07, z)), Vector3(0.11, 0.08, 0.07), plain(b), seg)
			k.blob(xf(Vector3(0, -0.04, z - 0.06)), Vector3(0.04, 0.03, 0.025), plain(nose), 8)


func _head_extras(k: Scenery3D.Kit, hr: Vector3, seg: int, extras: Array) -> void:
	var p := c("primary")
	var b := c("belly", "#f0e6d0")
	var sec := c("secondary", "#2a2018")
	for e in extras:
		match String(e):
			"cheek_ruff":
				for sx in [-1.0, 1.0]:
					k.blob(xf(Vector3(sx * hr.x * 0.88, -0.09, -0.04)), Vector3(0.1, 0.1, 0.1), plain(b), seg, 0.2)
			"whiskers":
				for sx2 in [-1.0, 1.0]:
					for j in 3:
						var a := Vector3(sx2 * 0.06, -0.07 + j * 0.02, -hr.z * 0.95)
						k.tube(PackedVector3Array([a, a + Vector3(sx2 * 0.12, (j - 1) * 0.03, 0.02), a + Vector3(sx2 * 0.22, (j - 1) * 0.05, 0.06)]), 0.006, 0.003, plain(Color("e8e0d0")), plain(Color("f8f4ea")), 3)
			"beard":
				k.blob(xf(Vector3(0, -hr.y * 0.85, -hr.z * 0.45)), Vector3(hr.x * 0.55, 0.12, 0.11), plain(sec.lerp(p, 0.4)), seg, 0.2)
			"cheek_pads":
				for sx3 in [-1.0, 1.0]:
					k.blob(xf(Vector3(sx3 * hr.x * 1.0, -0.02, -0.05)), Vector3(0.07, 0.22, 0.17), plain(p.darkened(0.25)), seg)
			"brow":
				k.blob(xf(Vector3(0, hr.y * 0.32, -hr.z * 0.78)), Vector3(hr.x * 0.75, 0.06, 0.08), plain(p.darkened(0.15)), seg)


## Ears on their own pivots (they twitch now and then; an elephant's flap).
func _ears(hr: Vector3, seg: int) -> void:
	var kind := String(look.get("ears", "small"))
	if kind == "none":
		return
	var p := c("primary")
	var inner := c("belly", "#f0d0c0").lerp(Color("e8a8a0"), 0.25)
	var sec := c("secondary", "#2a2018")
	for sx in [-1.0, 1.0]:
		var at := Vector3(sx * hr.x * 0.68, hr.y * 0.72, 0.02)
		match kind:
			"big":
				at = Vector3(sx * hr.x * 1.0, 0.02, 0.0)
			"tall":
				at = Vector3(sx * hr.x * 0.52, hr.y * 0.9, 0.03)
			"huge":
				at = Vector3(sx * hr.x * 0.8, hr.y * 0.78, 0.03)
			"elephant":
				at = Vector3(sx * hr.x * 0.95, 0.02, 0.06)
		var pv := _node(head, "EarL" if sx < 0.0 else "EarR", at)
		pv.set_meta("side", sx)
		var k := Scenery3D.Kit.new()
		match kind:
			"small", "round", "round_big", "round_tipped":
				var r := 0.075 if kind == "small" else (0.12 if kind == "round_big" else 0.095)
				k.blob(xf(Vector3(0, r * 0.7, 0)), Vector3(r, r, r * 0.45), plain(p.darkened(0.05)), seg)
				k.blob(xf(Vector3(0, r * 0.65, -r * 0.3)), Vector3(r, r, r * 0.3) * 0.65, plain(inner), seg)
				if kind == "round_tipped":
					k.blob(xf(Vector3(0, r * 1.45, 0)), Vector3(r * 0.55, r * 0.3, r * 0.4), plain(sec), 8)
			"big":
				k.blob(xf(Vector3(sx * 0.03, 0, 0)), Vector3(0.04, 0.1, 0.085), plain(p.lightened(0.05)), seg)
				k.blob(xf(Vector3(sx * 0.045, 0, -0.01)), Vector3(0.02, 0.07, 0.06), plain(inner), 8)
			"tall":
				k.blob(xf(Vector3(sx * 0.05, 0.14, 0), 0.0, 0.0, -sx * 0.4), Vector3(0.065, 0.15, 0.035), plain(p), seg)
				k.blob(xf(Vector3(sx * 0.05, 0.14, -0.02), 0.0, 0.0, -sx * 0.4), Vector3(0.04, 0.11, 0.02), plain(inner), 8)
			"pointed", "tufted":
				k.cylinder(xf(Vector3.ZERO, 0.0, 0.0, -sx * 0.35), 0.085, 0.0, 0.22, plain(p), plain(p.darkened(0.15)), 8)
				if kind == "tufted":
					k.blob(xf(Vector3(sx * 0.075, 0.21, 0)), Vector3(0.035, 0.06, 0.035), plain(sec), 6, 0.3)
			"huge":
				k.blob(xf(Vector3(sx * 0.06, 0.16, 0), 0.0, 0.0, -sx * 0.45), Vector3(0.17, 0.2, 0.04), plain(p.darkened(0.08)), seg)
				k.blob(xf(Vector3(sx * 0.06, 0.16, -0.025), 0.0, 0.0, -sx * 0.45), Vector3(0.12, 0.15, 0.02), plain(inner), seg)
			"elephant":
				k.blob(xf(Vector3(sx * 0.04, -0.02, 0.06), 0.0, 0.0, 0.0), Vector3(0.04, 0.25, 0.21), plain(p.darkened(0.06)), seg)
			_:
				k.blob(xf(Vector3(0, 0.06, 0)), Vector3(0.08, 0.08, 0.035), plain(p), seg)
		_mesh(pv, k)
		ears.append(pv)


func _tail_mammal(seg: int) -> void:
	var kind := String(look.get("tail", "none"))
	if kind == "none":
		return
	var p := c("primary")
	var sec := c("secondary", "#2a2018")
	var b := c("belly", "#f0e6d0")
	tail = _node(rig, "Tail", Vector3(0, 0.14, 0.24))
	var k := Scenery3D.Kit.new()
	match kind:
		"long", "thin", "long_banded":
			var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.0, -0.04, 0.18), Vector3(0.05, 0.04, 0.34), Vector3(0.1, 0.22, 0.42), Vector3(0.12, 0.4, 0.4)])
			var r0 := 0.055 if kind != "thin" else 0.035
			if kind == "long_banded":
				banded(k, pts, r0, 0.035, plain(p), plain(sec), 9, 7)
			else:
				k.tube(pts, r0, 0.028, plain(p), plain(p.darkened(0.1)), 7)
				k.blob(xf(pts[4]), Vector3(0.045, 0.06, 0.045), plain(sec if kind == "thin" else p.darkened(0.15)), 7, 0.25 if kind == "thin" else 0.0)
		"long_curl":
			# back and up, then rolled into a curl at the tip
			var pts2 := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0.03, 0.16), Vector3(0, 0.1, 0.3)])
			var cc := Vector3(0, 0.1 + 0.15, 0.3)
			for i in range(1, 15):
				var u := i / 14.0
				var a := u * 4.6
				var r := 0.15 * (1.0 - u * 0.55)
				pts2.append(cc + Vector3(0, -cos(a) * r, sin(a) * r))
			k.tube(pts2, 0.05, 0.022, plain(p), plain(p.darkened(0.12)), 7)
		"ringed", "ringed_brown":
			var pts3 := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0.02, 0.2), Vector3(0, 0.22, 0.36), Vector3(0, 0.52, 0.36), Vector3(0, 0.78, 0.24), Vector3(0, 0.9, 0.08)])
			var a2 := sec if kind == "ringed" else p.darkened(0.3)
			var b2 := b if kind == "ringed" else p.lightened(0.15)
			banded(k, pts3, 0.075, 0.045, plain(b2), plain(a2), 13, 8)
		"bushy":
			var path := [Vector3(0, 0, 0.06), Vector3(0, 0.05, 0.2), Vector3(0, 0.18, 0.32), Vector3(0, 0.36, 0.36), Vector3(0, 0.52, 0.3)]
			for i2 in path.size():
				var rr := 0.09 + i2 * 0.012
				k.blob(xf(path[i2]), Vector3(rr, rr * 1.1, rr), plain(p.darkened(0.06 * (i2 % 2))), seg, 0.25)
		"flat":
			k.blob(xf(Vector3(0, -0.06, 0.24), 0.0, 0.25), Vector3(0.11, 0.035, 0.22), plain(p.darkened(0.15)), seg)
		"stub":
			k.blob(xf(Vector3(0, 0.04, 0.03)), Vector3(0.06, 0.06, 0.06), plain(p.darkened(0.05)), 8)
		"scaly":
			k.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, -0.06, 0.2), Vector3(0, -0.11, 0.42), Vector3(0.02, -0.12, 0.62)]), 0.13, 0.04, coat(p), coat(p.darkened(0.08)), 9)
	_mesh(tail, k)


# ====================================================================== birds

func _bird() -> void:
	var seg := _seg()
	var p := c("primary")
	var sec := c("secondary", "#2a5ad8")
	var b := c("belly", "#f0e6d0")
	var acc := c("accent", "#e8a020")
	var extras: Array = look.get("extras", [])
	var fl := bool(look.get("flightless", false))
	var by := 0.44 if fl else 0.4
	var bk := Scenery3D.Kit.new()
	bk.blob(xf(Vector3(0, by, 0.02)), Vector3(0.28 if fl else 0.25, 0.3, 0.26), coat(p), seg, 0.2 if fl else 0.0)
	bk.blob(xf(Vector3(0, by - 0.04, -0.12)), Vector3(0.17, 0.22, 0.15), plain(b), seg)
	if "chest_band" in extras:
		bk.blob(xf(Vector3(0, by + 0.12, -0.13)), Vector3(0.2, 0.05, 0.14), plain(sec), seg)
	if fl:
		# a cassowary's long blue neck and red wattles
		bk.tube(PackedVector3Array([Vector3(0, by + 0.2, -0.04), Vector3(0, by + 0.34, -0.07), Vector3(0, 0.84, -0.06)]), 0.085, 0.07, plain(acc), plain(acc.lightened(0.1)), 8)
		for sx in [-1.0, 1.0]:
			bk.blob(xf(Vector3(sx * 0.04, by + 0.28, -0.14)), Vector3(0.03, 0.07, 0.03), plain(c("wattle", "#e0242c")), 7)
	# feet (long scaly legs for the flightless)
	for sx2 in [-1.0, 1.0]:
		_limb(bk, 2 if sx2 < 0.0 else 3, Vector3(sx2 * 0.1, by - 0.2 if fl else 0.13, 0.0))
		if fl:
			bk.tube(PackedVector3Array([Vector3(sx2 * 0.1, by - 0.2, 0.0), Vector3(sx2 * 0.11, 0.12, -0.02), Vector3(sx2 * 0.12, 0.02, -0.04)]), 0.05, 0.04, plain(Color("6a6a5a")), plain(Color("5a5a4a")), 7)
		elif limb_style != "":
			# a short shank, so a lifted foot stays joined to the body
			bk.tube(PackedVector3Array([Vector3(sx2 * 0.1, 0.15, 0.0), Vector3(sx2 * 0.1, 0.02, -0.02)]), 0.025, 0.02, plain(Color("4a3a2a")), plain(Color("3a2a1a")), 5)
		for toe in 3:
			var ta := (toe - 1) * 0.45
			bk.tube(PackedVector3Array([Vector3(sx2 * 0.1, 0.025, -0.03), Vector3(sx2 * 0.1 + sin(ta) * 0.09, 0.015, -0.03 - cos(ta) * 0.09)]), 0.022, 0.014, plain(Color("4a3a2a") if not fl else Color("5a5a4a")), plain(Color("3a2a1a")), 5)
		bk.tag = 0
	_mesh(rig, bk, "Body")
	# wings folded at the sides (they flap on a hop)
	for sx3 in [-1.0, 1.0]:
		var w := _node(rig, "WingL" if sx3 < 0.0 else "WingR", Vector3(sx3 * 0.22, by + 0.14, 0.02))
		w.set_meta("side", sx3)
		var wk := Scenery3D.Kit.new()
		var wc := sec if not fl else p.darkened(0.12)
		wk.blob(xf(Vector3(sx3 * 0.03, -0.14, 0.05), 0.0, 0.25, sx3 * 0.12), Vector3(0.07, 0.22, 0.17), plain(wc), seg)
		if look.get("colors", {}).has("wing2"):
			wk.blob(xf(Vector3(sx3 * 0.045, -0.26, 0.1), 0.0, 0.35, sx3 * 0.12), Vector3(0.055, 0.12, 0.12), plain(c("wing2")), seg)
		for f in 3:
			wk.blade(xf(Vector3(sx3 * 0.05, -0.2 - f * 0.03, 0.12), 0.0, 1.0 + f * 0.12, 0.0), 0.22, 0.07, plain(wc.darkened(0.12)), plain(wc.darkened(0.25)), 0.1, 2)
		_mesh(w, wk)
		wings.append(w)
	# tail feathers, towards you
	tail = _node(rig, "Tail", Vector3(0, by - 0.18, 0.2))
	var tk := Scenery3D.Kit.new()
	match String(look.get("tail", "short")):
		"long":
			for i in 3:
				var yaw := (i - 1) * 0.12
				tk.blade(xf(Vector3((i - 1) * 0.03, 0.0, 0.0), yaw, 0.55), 0.62, 0.1, plain(p), plain(c("wing2", "#2a6fe0")), 0.15, 4)
		"streamers":
			for sx4 in [-1.0, 1.0]:
				tk.blade(xf(Vector3(sx4 * 0.03, 0.02, 0.0), sx4 * 0.18, 0.75), 0.95, 0.07, plain(sec), plain(sec.lightened(0.1)), 0.12, 6)
			tk.blade(xf(Vector3(0, 0.03, 0.0), 0.0, 0.7), 0.25, 0.12, plain(b), plain(b), 0.1, 2)
		"plumes":
			for i2 in 7:
				var yaw2 := (i2 - 3) * 0.2
				tk.blade(xf(Vector3(0, 0.05, 0.0), yaw2, 0.35), 0.55, 0.1, plain(Color("f6d43a")), plain(Color("f2a03a").lerp(Color("f6d43a"), i2 / 7.0)), 0.35, 4)
		"shaggy":
			for i3 in 7:
				var a := (i3 - 3) * 0.2
				tk.tube(PackedVector3Array([Vector3(sin(a) * 0.04, 0.05, 0.0), Vector3(sin(a) * 0.12, -0.02, 0.12), Vector3(sin(a) * 0.16, -0.12, 0.18)]), 0.03, 0.008, plain(p), plain(p.darkened(0.2)), 4)
		_:
			var tc := acc if look.get("tail") == "red" else p.darkened(0.1)
			for i4 in 5:
				var yaw3 := (i4 - 2) * 0.22
				tk.blade(xf(Vector3(0, 0.0, 0.0), yaw3, 0.7), 0.26, 0.09, plain(tc), plain(Color("f5f5f0") if look.get("tail") == "banded" else tc.darkened(0.1)), 0.15, 2)
	if "plumes" in extras:
		for sx5 in [-1.0, 1.0]:
			for i5 in 5:
				tk.blade(xf(Vector3(sx5 * 0.12, 0.18, -0.05), sx5 * (0.6 + i5 * 0.18), 0.2 + i5 * 0.1), 0.42, 0.06, plain(acc), plain(acc.lerp(Color("f2a03a"), i5 / 5.0)), 0.3, 3)
	_mesh(tail, tk)
	# head
	var hy := 0.86 if fl else 0.76
	var hr := 0.17 if fl else 0.2
	head = _node(rig, "Head", Vector3(0, hy, -0.04))
	var hk := Scenery3D.Kit.new()
	var head_col := p
	if look.get("colors", {}).has("throat"):
		head_col = acc
	if "blue_neck" in extras:
		head_col = acc
	hk.blob(xf(Vector3.ZERO), Vector3(hr, hr * 1.02, hr * 1.05), coat(head_col, 0.5), seg)
	if look.get("colors", {}).has("throat"):
		hk.blob(xf(Vector3(0, -hr * 0.45, -hr * 0.45)), Vector3(hr * 0.75, hr * 0.5, hr * 0.5), plain(c("throat")), seg)
	if look.get("beak", "") == "huge":
		hk.blob(xf(Vector3(0, 0.0, -hr * 0.5)), Vector3(hr * 0.8, hr * 0.8, hr * 0.5), plain(b), seg)
	if String(look.get("pattern", "")) == "eye_stripe":
		hk.blob(xf(Vector3(0, 0.01, 0)), Vector3(hr * 1.03, hr * 0.22, hr * 1.03), plain(acc), seg)
	_beak(hk, hr, seg)
	for sx6 in [-1.0, 1.0]:
		var ep := Vector3(sx6 * hr * 0.72, hr * 0.12, -hr * 0.55)
		hk.blob(xf(ep), Vector3.ONE * hr * 0.24, plain(c("eye", "#1a1410").darkened(0.1)), 8, 0.0, 0.0)
		hk.blob(xf(ep + Vector3(sx6 * 0.015, 0.012, -0.02)), Vector3.ONE * hr * 0.08, plain(Color.WHITE), 6, 0.0, 0.0)
	if "casque" in extras and look.get("beak") != "huge_curved":
		hk.blob(xf(Vector3(0, hr * 0.95, -hr * 0.1), 0.0, -0.2), Vector3(hr * 0.35, hr * 0.55, hr * 0.5), plain(c("casque", "#8a6a3a")), seg)
	if "crest" in extras:
		for i6 in 5:
			hk.blade(xf(Vector3((i6 - 2) * 0.025, hr * 0.8, -hr * 0.2), (i6 - 2) * 0.25, -0.9), 0.24, 0.06, plain(sec), plain(sec.lightened(0.15)), -0.15, 2)
	_mesh(head, hk)


func _beak(k: Scenery3D.Kit, hr: float, seg: int) -> void:
	var acc := c("accent", "#e8a020")
	var z := -hr * 0.85
	match String(look.get("beak", "short")):
		"huge":
			k.blob(xf(Vector3(0, -0.02, z - 0.2)), Vector3(0.085, 0.1, 0.25), plain(acc), seg)
			k.blob(xf(Vector3(0, -0.04, z - 0.42)), Vector3(0.045, 0.05, 0.05), plain(c("beak_tip", "#111111")), 8)
		"huge_curved":
			k.tube(PackedVector3Array([Vector3(0, -0.02, z + 0.04), Vector3(0, -0.04, z - 0.16), Vector3(0, -0.12, z - 0.3), Vector3(0, -0.2, z - 0.34)]), 0.08, 0.015, plain(acc), plain(acc.lightened(0.15)), 8)
			k.blob(xf(Vector3(0, 0.07, z - 0.08), 0.0, -0.3), Vector3(0.05, 0.07, 0.16), plain(c("casque", "#f05a1e")), seg)
		"hooked":
			var bt := c("beak_tip", "#1a1a1a")
			k.tube(PackedVector3Array([Vector3(0, 0.0, z + 0.04), Vector3(0, -0.01, z - 0.07), Vector3(0, -0.07, z - 0.11), Vector3(0, -0.12, z - 0.07)]), 0.065, 0.012, plain(bt), plain(bt.darkened(0.2)), 8)
			k.blob(xf(Vector3(0, -0.06, z - 0.01)), Vector3(0.04, 0.03, 0.05), plain(bt.lightened(0.1)), 7)
		"dagger":
			k.cylinder(xf(Vector3(0, -0.03, z + 0.03), 0.0, -PI * 0.5 - 0.05), 0.045, 0.0, 0.32, plain(Color("3a3a32")), plain(Color("2a2a24")), 8)
		_:
			k.cylinder(xf(Vector3(0, -0.03, z + 0.03), 0.0, -PI * 0.5 - 0.2), 0.05, 0.0, 0.14, plain(c("beak_tip", "#d8c060")), plain(c("beak_tip", "#d8c060").darkened(0.15)), 8)


# ====================================================================== frogs, snakes, lizards, gliders

func _frog() -> void:
	var seg := _seg()
	var p := c("primary")
	var b := c("belly", "#f0e6d0")
	var sec := c("secondary", "#222222")
	var acc := c("accent", "#f0a020")
	var extras: Array = look.get("extras", [])
	var k := 1.12 if "puffy" in extras else 1.0
	var bk := Scenery3D.Kit.new()
	bk.blob(xf(Vector3(0, 0.22 * k, 0.05)), Vector3(0.32, 0.22, 0.3) * k, coat(p), seg)
	bk.blob(xf(Vector3(0, 0.15, -0.1)), Vector3(0.24, 0.13, 0.2) * k, plain(b), seg)
	for sx in [-1.0, 1.0]:
		_limb(bk, 0 if sx < 0.0 else 1, Vector3(sx * 0.16, 0.16, -0.2))
		bk.tube(PackedVector3Array([Vector3(sx * 0.16, 0.16, -0.2), Vector3(sx * 0.2, 0.08, -0.26), Vector3(sx * 0.21, 0.02, -0.3)]), 0.045, 0.035, coat(p.darkened(0.1)), plain(p.darkened(0.15)), 7)
		bk.blob(xf(Vector3(sx * 0.22, 0.015, -0.33)), Vector3(0.06, 0.02, 0.05), plain(acc if look.get("pattern") == "side_bars" else p.darkened(0.25)), 8)
		bk.tag = 0
	_mesh(rig, bk, "Body")
	# back legs folded at the hips; they kick out behind on a hop
	legs = _node(rig, "Legs", Vector3(0, 0.14, 0.16))
	var lk := Scenery3D.Kit.new()
	for sx2 in [-1.0, 1.0]:
		lk.blob(xf(Vector3(sx2 * 0.27 * k, 0.0, -0.04), 0.0, 0.3), Vector3(0.12, 0.1, 0.19), coat(p.darkened(0.08)), seg)
		lk.blob(xf(Vector3(sx2 * 0.33 * k, -0.1, -0.12)), Vector3(0.06, 0.04, 0.14), plain(p.darkened(0.2)), seg)
		var foot := Vector3(sx2 * 0.36 * k, -0.13, -0.24)
		if "webbed_feet" in extras:
			for i in 4:
				lk.blade(xf(foot, PI + sx2 * (0.2 + i * 0.22) * -1.0, 0.0), 0.16, 0.07, plain(sec if i % 2 == 0 else acc), plain((sec if i % 2 == 0 else acc).lightened(0.1)), 0.0, 2)
		else:
			lk.blob(xf(foot), Vector3(0.07, 0.025, 0.06), plain(p.darkened(0.25)), 8)
	_mesh(legs, lk)
	head = _node(rig, "Head", Vector3(0, 0.3 * k, -0.18))
	var hk := Scenery3D.Kit.new()
	hk.blob(xf(Vector3.ZERO), Vector3(0.27 * k, 0.15, 0.19), coat(p), seg)
	var eye := c("eye", "#1a1410")
	for sx3 in [-1.0, 1.0]:
		hk.blob(xf(Vector3(sx3 * 0.16, 0.12, -0.04)), Vector3(0.1, 0.1, 0.1), coat(p), seg)
		hk.blob(xf(Vector3(sx3 * 0.18, 0.14, -0.08)), Vector3(0.075, 0.075, 0.075), plain(eye), 10, 0.0, 0.05)
		hk.blob(xf(Vector3(sx3 * 0.19, 0.145, -0.135)), Vector3(0.018, 0.04, 0.02), plain(Color("0c0808")), 6, 0.0, 0.0)
		hk.blob(xf(Vector3(sx3 * 0.2, 0.17, -0.14)), Vector3.ONE * 0.014, plain(Color.WHITE), 5, 0.0, 0.0)
	hk.tube(PackedVector3Array([Vector3(-0.17, -0.02, -0.13), Vector3(0, -0.04, -0.19), Vector3(0.17, -0.02, -0.13)]), 0.008, 0.008, plain(p.darkened(0.45)), plain(p.darkened(0.45)), 4)
	_mesh(head, hk)


func _snake() -> void:
	var seg := _seg()
	var p := c("primary")
	var bk := Scenery3D.Kit.new()
	# three coils, rising and narrowing, then the neck up to the head
	var pts := PackedVector3Array()
	var n := 40
	for i in n + 1:
		var u := float(i) / n
		var a := u * TAU * 2.6 + PI * 0.5
		var r := lerpf(0.36, 0.17, u)
		pts.append(Vector3(cos(a) * r, 0.08 + u * 0.24, sin(a) * r + 0.06))
	pts.append(Vector3(0.0, 0.42, -0.08))
	pts.append(Vector3(0.0, 0.54, -0.14))
	_limb(bk, 4, Vector3(0.0, 0.06, 0.0), true)
	bk.tube(pts, 0.035, 0.085, coat(p), coat(p), seg)
	bk.tag = 0
	_mesh(rig, bk, "Body")
	head = _node(rig, "Head", Vector3(0, 0.6, -0.2))
	var hk := Scenery3D.Kit.new()
	hk.blob(xf(Vector3(0, 0, -0.03)), Vector3(0.13, 0.085, 0.17), coat(p), seg)
	hk.blob(xf(Vector3(0, -0.03, -0.08)), Vector3(0.1, 0.05, 0.12), plain(p.lightened(0.12)), seg)
	for sx in [-1.0, 1.0]:
		hk.blob(xf(Vector3(sx * 0.1, 0.04, -0.1)), Vector3(0.035, 0.04, 0.035), plain(c("eye", "#d8a020")), 8, 0.0, 0.0)
		hk.blob(xf(Vector3(sx * 0.125, 0.045, -0.11)), Vector3(0.01, 0.03, 0.012), plain(Color("0c0808")), 5, 0.0, 0.0)
	_mesh(head, hk)
	tongue = _node(head, "Tongue", Vector3(0, -0.03, -0.19))
	var tk := Scenery3D.Kit.new()
	tk.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -0.08)]), 0.008, 0.008, plain(Color("d8242a")), plain(Color("d8242a")), 4)
	for sx2 in [-1.0, 1.0]:
		tk.tube(PackedVector3Array([Vector3(0, 0, -0.08), Vector3(sx2 * 0.025, 0, -0.12)]), 0.006, 0.004, plain(Color("d8242a")), plain(Color("d8242a")), 4)
	_mesh(tongue, tk)


func _lizard() -> void:
	var seg := _seg()
	var p := c("primary")
	var acc := c("accent", "#e8c030")
	var bk := Scenery3D.Kit.new()
	bk.blob(xf(Vector3(0, 0.3, 0.0)), Vector3(0.17, 0.2, 0.3), coat(p), seg)
	bk.blob(xf(Vector3(0, 0.22, -0.02)), Vector3(0.12, 0.1, 0.24), plain(acc), seg)
	for i in 6:
		bk.blob(xf(Vector3(0, 0.49 - absf(i - 2.5) * 0.015, -0.2 + i * 0.08)), Vector3(0.02, 0.035, 0.03), plain(p.darkened(0.15)), 6)
	for sx in [-1.0, 1.0]:
		for fz in [-0.18, 0.16]:
			var hip := Vector3(sx * 0.14, 0.26, fz)
			_limb(bk, (0 if fz < 0.0 else 2) + (0 if sx < 0.0 else 1), hip)
			bk.tube(PackedVector3Array([hip, hip + Vector3(sx * 0.1, 0.02, 0.0), Vector3(sx * 0.2, 0.0, fz)]), 0.035, 0.025, plain(p.darkened(0.1)), plain(p.darkened(0.2)), 6)
			bk.blob(xf(Vector3(sx * 0.2, 0.015, fz)), Vector3(0.04, 0.02, 0.04), plain(p.darkened(0.25)), 6)
			bk.tag = 0
	_mesh(rig, bk, "Body")
	tail = _node(rig, "Tail", Vector3(0, 0.28, 0.26))
	var tk := Scenery3D.Kit.new()
	# out behind, then curled down into a tight spiral
	var pts := PackedVector3Array([Vector3.ZERO])
	for i2 in 18:
		var u := i2 / 17.0
		var a := u * 5.2
		var r := 0.13 * (1.0 - u * 0.65)
		pts.append(Vector3(0, -0.1 + cos(a) * r, 0.2 + sin(a) * r))
	tk.tube(pts, 0.06, 0.015, coat(p), coat(p.darkened(0.1)), 7)
	_mesh(tail, tk)
	head = _node(rig, "Head", Vector3(0, 0.38, -0.32))
	var hk := Scenery3D.Kit.new()
	hk.blob(xf(Vector3(0, 0, -0.04)), Vector3(0.13, 0.12, 0.16), coat(p), seg)
	hk.cylinder(xf(Vector3(0, 0.06, 0.02), 0.0, 0.5), 0.1, 0.0, 0.18, coat(p), plain(p.darkened(0.15)), 8)
	for sx2 in [-1.0, 1.0]:
		hk.blob(xf(Vector3(sx2 * 0.11, 0.03, -0.06)), Vector3(0.06, 0.06, 0.06), plain(acc), 8)
		hk.blob(xf(Vector3(sx2 * 0.155, 0.035, -0.07)), Vector3(0.02, 0.022, 0.022), plain(Color("111111")), 6, 0.0, 0.0)
	_mesh(head, hk)


func _glider() -> void:
	var seg := _seg()
	var p := c("primary")
	var b := c("belly", "#f0e6d0")
	var bk := Scenery3D.Kit.new()
	bk.blob(xf(Vector3(0, 0.36, 0.03)), Vector3(0.2, 0.28, 0.2), coat(p), seg)
	bk.blob(xf(Vector3(0, 0.32, -0.08)), Vector3(0.12, 0.2, 0.12), plain(b), seg)
	for sx in [-1.0, 1.0]:
		_limb(bk, 2 if sx < 0.0 else 3, Vector3(sx * 0.12, 0.2, -0.02))
		bk.blob(xf(Vector3(sx * 0.12, 0.05, -0.08)), Vector3(0.06, 0.045, 0.09), plain(p.darkened(0.25)), 8)
		bk.tag = 0
	_mesh(rig, bk, "Body")
	# the gliding membranes, folded like a cape (they spread on a hop)
	for sx2 in [-1.0, 1.0]:
		var w := _node(rig, "WingL" if sx2 < 0.0 else "WingR", Vector3(sx2 * 0.16, 0.5, 0.06))
		w.set_meta("side", sx2)
		var wk := Scenery3D.Kit.new()
		wk.blob(xf(Vector3(sx2 * 0.1, -0.16, 0.0), 0.0, 0.0, sx2 * 0.2), Vector3(0.15, 0.27, 0.035), coat(p.darkened(0.12)), seg)
		wk.blob(xf(Vector3(sx2 * 0.22, 0.0, -0.02)), Vector3(0.04, 0.04, 0.04), plain(p.darkened(0.3)), 6)
		_mesh(w, wk)
		wings.append(w)
	head = _node(rig, "Head", Vector3(0, 0.72, -0.02))
	var hk := Scenery3D.Kit.new()
	hk.blob(xf(Vector3.ZERO), Vector3(0.21, 0.19, 0.19), coat(p), seg)
	hk.blob(xf(Vector3(0, -0.06, -0.15)), Vector3(0.09, 0.07, 0.06), plain(b), seg)
	hk.blob(xf(Vector3(0, -0.03, -0.2)), Vector3(0.025, 0.018, 0.015), plain(Color("2a1a14")), 6)
	_eyes(hk, Vector3(0, 0.03, -0.15), 0.085, 0.05)
	_mesh(head, hk)
	for sx3 in [-1.0, 1.0]:
		var pv := _node(head, "EarL" if sx3 < 0.0 else "EarR", Vector3(sx3 * 0.13, 0.14, 0.02))
		pv.set_meta("side", sx3)
		var ek := Scenery3D.Kit.new()
		ek.blob(xf(Vector3(0, 0.04, 0)), Vector3(0.06, 0.07, 0.03), plain(p.darkened(0.05)), 8)
		_mesh(pv, ek)
		ears.append(pv)


# ====================================================================== shadow, shield

func _make_shadow() -> void:
	if _shadow_mat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = tex
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow = MeshInstance3D.new()
	shadow.name = "Shadow"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	shadow.mesh = q
	shadow.material_override = _shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)


func _make_bubble() -> void:
	if _bubble_mat == null:
		_bubble_mat = StandardMaterial3D.new()
		_bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble_mat.albedo_color = Color(0.55, 0.88, 1.0, 0.2)
		_bubble_mat.rim_enabled = false
		_bubble_mat.cull_mode = BaseMaterial3D.CULL_BACK
	bubble = MeshInstance3D.new()
	bubble.name = "Shield"
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 20
	s.rings = 10
	bubble.mesh = s
	bubble.material_override = _bubble_mat
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	add_child(bubble)
	if _ripple_mat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 0.8, 0.92, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_ripple_mat = StandardMaterial3D.new()
		_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ripple_mat.albedo_texture = tex
		_ripple_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ripple = MeshInstance3D.new()
	ripple.name = "Ripple"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	ripple.mesh = q
	ripple.material_override = _ripple_mat
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ripple.visible = false
	add_child(ripple)


## A few soft puffs of dust, kicked out round the feet for a moment where it
## lands (one mesh, one draw call).
func _make_dust() -> void:
	if _dust_mat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.albedo_texture = tex
		_dust_mat.albedo_color = Color(0.78, 0.71, 0.56)   # earthy, not a glow
		_dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.4
		var c := Vector3(cos(a), 0.0, sin(a)) * (0.3 + 0.06 * float(i % 2))
		var r := 0.13 + 0.04 * float((i + 1) % 3)
		var corners := [Vector3(-r, 0, -r), Vector3(r, 0, -r), Vector3(r, 0, r), Vector3(-r, 0, r)]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[k])
			st.add_vertex(c + corners[k] + Vector3(0, 0.02 * float(i % 3), 0))
	dust = MeshInstance3D.new()
	dust.name = "Dust"
	dust.mesh = st.commit()
	dust.material_override = _dust_mat
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.visible = false
	add_child(dust)
	dust.top_level = true            # it stays where it was kicked up


# ====================================================================== every frame

## Places and animates the animal for this frame. `ground` is the height
## of what it stands on (0 the bank, a log's back, under water swimming).
func follow(sim: RunSim, dp: Vector2, ground: float, dt: float) -> void:
	t += dt
	var dead := sim.state in ["respawn", "dead", "restart", "over"] and sim.cause != ""
	var lift := sim.hop_height()
	var extra := 0.0
	var cloak := false
	var glow := false
	for a in sim.all_abilities():
		if a.is_active():
			match a.id:
				"hover":
					extra = 0.4 + sin(t * 8.0) * 0.03
				"climb":
					extra = 0.25
				"invincible":
					cloak = a.style == "cloak"
					glow = a.style != "cloak"
	_base_y = lerpf(_base_y, ground, minf(1.0, dt * 12.0))
	position = Vector3(dp.x, _base_y, -dp.y)
	# turn to face the way it's going
	var want := 0.0
	if sim.face.y < 0:
		want = PI
	elif sim.face.x > 0:
		want = -PI * 0.5
	elif sim.face.x < 0:
		want = PI * 0.5
	if lively:
		# a quick turn that swings a touch past and settles
		var sdt := minf(dt, 1.0 / 30.0)
		_yaw_v += (wrapf(want - _yaw, -PI, PI) * 420.0 - _yaw_v * 22.0) * sdt
		_yaw = wrapf(_yaw + _yaw_v * sdt, -PI, PI)
	else:
		_yaw = lerp_angle(_yaw, want, minf(1.0, dt * 14.0))
	rig.rotation.y = _yaw
	# squash and stretch: long on the way up, squat on landing, then a spring
	var landed := _was_hop and not sim.hopping
	if landed:
		_land = 0.0
	if sim.hopping and not _was_hop:
		_hops += 1
	_was_hop = sim.hopping
	_land += dt
	var sy := 1.0 + sin(t * 2.4) * 0.015
	var lean := 0.0
	var roll := 0.0
	var side := 1.0 if _hops % 2 == 0 else -1.0
	if lively:
		_lively_moves(sim, dt, landed, side, dead)
		sy = _sq + sin(t * 2.4) * 0.015
		lean = _nod
		roll = _wob
		if sim.hopping:
			# crouch, spring up long and leaning in, tuck, reach for the ground
			var k := sim.hop_t
			sy = 1.0 + 0.22 * sin(k * PI) - 0.16 * maxf(0.0, 1.0 - k * 4.0)
			lean = -0.32 * cos(k * PI)
			roll = side * 0.12 * sin(k * PI)
	elif sim.hopping:
		var k := sim.hop_t
		sy = 1.0 + 0.16 * sin(k * PI) - 0.1 * maxf(0.0, 1.0 - k * 5.0)
		lean = -0.25 * cos(k * PI)
	elif _land < 0.4:
		var kl := _land / 0.4
		sy -= sin(kl * PI) * exp(-kl * 2.5) * 0.24
	if sim.swimming:
		sy = 1.0 + sin(t * 3.0) * 0.03
		if lively:
			roll += sin(t * 5.0) * 0.07
	var sxz := 1.0 / sqrt(maxf(0.3, sy))
	rig.scale = Vector3(sxz, sy, sxz) * scale_k if not detailed else Vector3(sxz, sy, sxz)
	rig.position = Vector3(0, lift + extra + (sin(t * 3.0) * 0.02 - 0.06 if sim.swimming else 0.0), 0)
	rig.rotation.x = lean
	rig.rotation.z = roll
	if detailed and lively:
		# a model has no separate head: the whole body glances about
		rig.rotation.y = _yaw + _look * 0.45
	_animate_parts(sim, dt)
	# shadow: on whatever's underneath, smaller and fainter the higher it is
	var h := lift + extra
	var sr := height * (0.9 if base != "snake" else 1.1) * clampf(1.0 - h * 0.9, 0.45, 1.0)
	if lively:
		# wide and dark enough to see round the feet from up behind
		sr = maxf(height * (1.2 if base != "snake" else 1.3), 0.42) * clampf(1.0 - h * 0.7, 0.5, 1.0)
		shadow.transparency = clampf(h * 0.9, 0.0, 0.6)
	shadow.position = Vector3(0, 0.015 - (_base_y - ground), 0)
	shadow.scale = Vector3(sr, 1.0, sr * 0.85)
	shadow.visible = not sim.swimming
	if dust:
		if _dust_t == 0.0:
			dust.global_position = global_position + Vector3(0, 0.02 - (_base_y - ground), 0)
		_dust_t += dt
		dust.visible = _dust_t < 0.32 and not sim.swimming and not dead and is_visible_in_tree()
		if dust.visible:
			var dk := _dust_t / 0.32
			# the puffs spread out and fade
			var sp := 1.0 - pow(1.0 - dk, 2.0)
			dust.scale = Vector3.ONE * maxf(height, 0.3) * lerpf(0.8, 1.7, sp)
			dust.transparency = lerpf(0.05, 1.0, dk * dk)
	# swimming: rings spread out on the water around it
	ripple.visible = sim.swimming and not dead
	if ripple.visible:
		var rk := fposmod(t * 0.8, 1.0)
		ripple.position = Vector3(0, -0.12 - _base_y + 0.01, 0)
		ripple.scale = Vector3.ONE * height * lerpf(0.9, 2.2, rk)
		ripple.transparency = rk
	var shield := sim.shields > 0
	for a2 in sim.abilities:
		if a2.id == "shield" and a2.charges > 0:
			shield = true
	bubble.visible = (shield or glow) and not dead
	if bubble.visible:
		var br := height * 0.62 * (1.0 + sin(t * 5.0) * 0.03)
		bubble.position = Vector3(0, lift + extra + height * 0.48, 0)
		bubble.scale = Vector3.ONE * br * 2.0
	var fade := 1.0
	if cloak:
		fade = 0.4 + 0.1 * sin(t * 10.0)
	if sim.invuln > 0.0 and not dead and sim.invuln < 1.9 and int(t * 14.0) % 2 == 0:
		fade = 0.45
	if dead:
		_death += dt
		fade = _die(sim)
	else:
		_death = 0.0
		if mat:
			mat.set_shader_parameter("burn", 0.0)
	if mat:
		mat.set_shader_parameter("fade", fade)
	if outline:
		outline.set_shader_parameter("fade", fade if mat else 1.0)
	if not mat and fade < 0.99 and not dead:
		rig.visible = int(t * 14.0) % 2 == 0
	else:
		rig.visible = true


func _animate_parts(sim: RunSim, dt: float) -> void:
	var hop := sim.hop_t if sim.hopping else 0.0
	var arc := sin(hop * PI)
	# follow-through (lively): the head lags the body's nod, the tail and
	# ears flop as the body squashes
	var flop := maxf(0.0, 1.0 - _sq) * 3.0 if lively else 0.0
	if head and not detailed:
		var look_y := _look if lively else 0.0
		head.rotation = Vector3(-arc * 0.2 + sin(t * 1.7) * 0.03 - (_nod * 0.7 if lively else 0.0), sin(t * 0.6) * 0.12 + look_y, 0.0)
	if tail:
		tail.rotation = Vector3(arc * 0.5 + flop * 0.5, sin(t * (2.2 if base == "mammal" else 1.4)) * 0.3 - _wob * 1.5, 0.0)
	if not _walk.is_empty():
		# one cycle of its gait a hop (from the hop's start), a little more
		# when it turns on the spot
		_shuffle += absf(_yaw_v) * dt * 0.12 if lively else 0.0
		var done := float(_hops) - (1.0 - hop if sim.hopping else 0.0)
		Walk3D.set_cycles(_walk, done * _walk_per_hop + _shuffle, 1.0, 0.0, float(_walk.stride))
	if limb_style != "":
		var pose := limb_pose(sim.hop_t if sim.hopping else -1.0, _hops, _yaw_v if lively else 0.0, t)
		for m in [mat, outline]:
			if m:
				m.set_shader_parameter("limb_pose", pose)
	if legs:
		if base == "frog":
			legs.rotation.x = -arc * 1.1
			legs.position.z = 0.16 + arc * 0.08
		else:
			legs.rotation.x = arc * 0.5
	for w in wings:
		var side := float(w.get_meta("side"))
		if base == "glider":
			w.rotation.z = side * (arc * 1.1 + sin(t * 2.0) * 0.03)
		else:
			# lively: a flutter that dies away after landing, to balance
			var settle := exp(-_land * 6.0) * 0.35 * sin(t * 24.0) if lively and not sim.hopping else 0.0
			w.rotation.z = side * (arc * (0.6 + 0.6 * sin(t * 30.0)) + sin(t * 3.0) * 0.04 + settle)
	# an ear flicks now and then; an elephant's fan slowly
	_twitch -= dt
	if _twitch <= 0.0:
		_twitch = randf_range(1.5, 4.0)
		_twitch_ear = randi() % maxi(1, ears.size())
	for i in ears.size():
		var e := ears[i]
		var side2 := float(e.get_meta("side"))
		if String(look.get("ears", "")) == "elephant":
			e.rotation.y = side2 * (0.25 + sin(t * 1.6 + side2) * 0.25)
		else:
			var tw := maxf(0.0, sin((1.0 - clampf(_twitch / 0.25, 0.0, 1.0)) * PI)) if i == _twitch_ear and _twitch < 0.25 else 0.0
			e.rotation.z = -side2 * (tw * 0.5 + flop * 0.35)
	if tongue:
		tongue.visible = int(t * 1.3) % 3 == 0


## The springs behind the lively moves: a landing squashes the body (it
## bounces back past round and settles), tips it forward into a nod and
## rolls it to one side, then the other next hop (a waddle); dust puffs up.
## Between hops it shifts its weight, glances about now and then, and
## sways to keep its balance on a log, a turtle or a pad.
func _lively_moves(sim: RunSim, dt: float, landed: bool, side: float, dead: bool) -> void:
	var sdt := minf(dt, 1.0 / 30.0)
	if landed and not dead:
		var big := clampf(sim.hop_dur / 0.14, 0.8, 1.4)
		_sq = 1.0
		_sq_v = -4.5 * big
		_nod_v = -3.2 * big
		_wob_v = -side * 1.8
		_dust_t = 0.0 if not sim.swimming else 9.0
	var idle := not sim.hopping and _land > 0.7
	var on_ride := sim.plat >= 0 and not sim.hopping and not sim.swimming
	var sway := 0.0
	if on_ride:
		sway = sin(t * 2.6) * 0.06
	elif idle:
		sway = sin(t * 1.3) * 0.025
	_sq_v += (-(_sq - 1.0) * 330.0 - _sq_v * 10.0) * sdt
	_sq += _sq_v * sdt
	_sq = clampf(_sq, 0.6, 1.35)
	_nod_v += (-_nod * 240.0 - _nod_v * 11.0) * sdt
	_nod += _nod_v * sdt
	_wob_v += ((sway - _wob) * 200.0 - _wob_v * 11.0) * sdt
	_wob += _wob_v * sdt
	# now and then, while still, a glance to one side and back
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = randf_range(1.8, 4.2)
		_look_want = 0.0 if absf(_look_want) > 0.01 or not idle else (0.38 if randf() < 0.5 else -0.38)
	if not idle:
		_look_want = 0.0
	_look = lerpf(_look, _look_want, minf(1.0, dt * 5.0))


## The outline: the figure drawn again a hair bigger, inside out and dark,
## so only its edge shows. Grown in screen space, so the line is as thin
## near or far (about 1.6 game pixels); `fade` dissolves it with the body.
static func _outline() -> Shader:
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 line : source_color = vec4(0.055, 0.045, 0.035, 1.0);
uniform float width = 1.6;
uniform float fade = 1.0;
""" + PlayerLimbs.SHADER + """
void vertex() {
	vec3 P = VERTEX;
	vec3 N = NORMAL;
	limb_move(P, N, UV2.x);
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(P, 1.0));
	vec3 vn = mat3(MODELVIEW_MATRIX) * N;
	vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy * VIEWPORT_SIZE;
	float l = length(d);
	if (l > 0.0001) { d /= l; }
	clip.xy += d * (width * VIEWPORT_SIZE.y / 1280.0) * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}
void fragment() {
	if (fade < 0.999) {
		float dz = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (dz > fade) { discard; }
	}
	ALBEDO = line.rgb;
}
"""
	return _outline_shader


## The outline for a model whose legs step: the same edge, moved by the
## walk (Walk3D's rig and the model's own "walk" step).
static func _walk_outline() -> Shader:
	if _walk_outline_shader == null:
		_walk_outline_shader = Shader.new()
		_walk_outline_shader.code = _outline().code.replace("void vertex() {", Walk3D._RIG + "\nvoid vertex() {").replace("	limb_move(P, N, UV2.x);", "	float g = 0.0;\n	walk_vertex(P, N, g);")
	return _walk_outline_shader


## Each kind of death: squashed flat, sinks, scorched, tumbles away, or
## fades. Returns how solid it still is.
func _die(sim: RunSim) -> float:
	var k := clampf(_death / 0.6, 0.0, 1.0)
	var s := scale_k if not detailed else 1.0
	match sim.cause:
		"crushed":
			rig.scale = Vector3(1.0 + k * 0.4, maxf(0.12, 1.0 - k * 0.88), 1.0 + k * 0.4) * s
			return 1.0
		"drowned":
			rig.position.y = -k * height * 0.9
			return 1.0 - k * 0.6
		"burned":
			if mat:
				mat.set_shader_parameter("burn", k)
			return 1.0
		"fell":
			rig.rotation.x = _death * 6.0
			rig.scale = Vector3.ONE * maxf(0.05, 1.0 - k) * s
			rig.position.y = -k * 1.2
			return 1.0
	rig.rotation.z = k * PI * 0.5
	return 1.0 - k * 0.8


# ====================================================================== coat shader

## Colour from the vertex colour; markings worked out per pixel from the
## surface position, so they stay crisp from any distance. Vertex alpha
## says how much marking a part carries. A soft rim of light keeps the
## figure clear against the dark jungle; `fade` dissolves it (cloak, blink,
## death) without sorting problems, `burn` chars it.
static func _coat_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform int kind = 0;
uniform vec4 mark : source_color = vec4(0.1, 0.08, 0.06, 1.0);
uniform vec4 mark2 : source_color = vec4(0.5, 0.35, 0.2, 1.0);
uniform float cell = 0.12;
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
uniform float fade = 1.0;
uniform float burn = 0.0;
varying vec3 lp;
varying vec3 ln;
""" + PlayerLimbs.SHADER + """
void vertex() { lp = VERTEX; ln = NORMAL; limb_move(VERTEX, NORMAL, UV2.x); }
vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i).x; float n100 = hash3(i + vec3(1,0,0)).x;
	float n010 = hash3(i + vec3(0,1,0)).x; float n110 = hash3(i + vec3(1,1,0)).x;
	float n001 = hash3(i + vec3(0,0,1)).x; float n101 = hash3(i + vec3(1,0,1)).x;
	float n011 = hash3(i + vec3(0,1,1)).x; float n111 = hash3(i + vec3(1,1,1)).x;
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y), mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}
// distance to the nearest and second-nearest cell centres, and its id
vec3 cells(vec3 p, out vec3 id) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	id = ip;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 r = g + 0.15 + hash3(ip + g) * 0.7 - fp;
				float d = dot(r, r);
				if (d < d1) { d2 = d1; d1 = d; id = ip + g; } else if (d < d2) { d2 = d; }
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), 0.0);
}
void fragment() {
	if (fade < 0.999) {
		float dz = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (dz > fade) { discard; }
	}
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float m = 0.0;
	vec3 mc = mark.rgb;
	float back = smoothstep(-0.55, 0.0, ln.z);       // markings fade out on the belly side (front)
	if (kind == 1 || kind == 2) {
		float u = dot(lp, axis) / cell;
		float w = sin(u * 3.14159 + sin(dot(lp, vec3(7.0, 5.0, 3.0))) * 1.1 + vnoise(lp * 9.0) * 1.5);
		float thin = 0.45 + 0.35 * abs(ln.x) + vnoise(lp * 4.0) * 0.25;
		m = smoothstep(thin, thin + 0.12, w);
		if (kind == 2) { m *= smoothstep(0.35, 0.6, abs(ln.x)); } else { m *= back; }
	} else if (kind == 3 || kind == 8) {
		vec3 id;
		vec3 d = cells(lp / cell, id);
		float r = (kind == 3 ? 0.22 : 0.16) + hash3(id).y * 0.12;
		m = (1.0 - smoothstep(r, r + 0.06, d.x)) * step(0.25, hash3(id).z);
	} else if (kind == 4) {
		vec3 id;
		vec3 d = cells(lp / cell, id);
		float ring = smoothstep(0.2, 0.25, d.x) * (1.0 - smoothstep(0.36, 0.42, d.x));
		float gap = step(0.3, fract(atan(d.y, d.x) * 2.0 + hash3(id).x));
		m = ring * mix(1.0, gap, 0.6) * back;
		base = mix(base, mark2.rgb, (1.0 - smoothstep(0.18, 0.24, d.x)) * 0.7 * back);
	} else if (kind == 5) {
		vec3 id;
		vec3 d = cells(lp / cell, id);
		float edge = d.y - d.x;
		m = (1.0 - smoothstep(0.06, 0.16, edge)) * back;
		base = mix(base, mark2.rgb, smoothstep(0.1, 0.3, edge) * 0.8 * back);
	} else if (kind == 6) {
		vec3 id;
		vec3 d = cells(lp / cell, id);
		m = 1.0 - smoothstep(0.02, 0.07, d.y - d.x);
		base *= 0.85 + 0.3 * hash3(id).x;
	} else if (kind == 7) {
		m = smoothstep(0.55, 0.68, vnoise(lp / cell)) * 0.8;
	} else if (kind == 9) {
		m = (1.0 - smoothstep(cell, cell + 0.02, abs(lp.x))) * smoothstep(0.1, 0.5, ln.z + ln.y * 0.5);
	}
	vec3 col = mix(base, mc, m * COLOR.a);
	// near-black coats lifted a touch, so a black animal still shows its shape
	col = max(col, vec3(0.022));
	// soft tonal variation so it reads as fur, feathers or skin rather than plastic
	col *= 0.9 + 0.2 * vnoise(lp * 18.0);
	col = mix(col, vec3(0.05, 0.04, 0.04), burn * 0.85);
	ALBEDO = col;
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = col * rim * 0.5 + vec3(1.0, 0.95, 0.82) * rim * 0.14;
}
"""
	return _shader

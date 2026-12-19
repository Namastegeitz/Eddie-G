class_name FirstPersonAntennae
extends Node3D
## The bug's own antennae as you see them through its eyes (realism pass,
## Dec 2026; Medium and up). Built per species from BugStats.fp_antenna,
## attached to the first-person camera and placed so they frame the top
## outer corners of the view and never block the centre; they sweep inward
## while the bug is sensing. Drawn with viewmodel.gdshader (never clip into
## walls). The full-size antennae on the body hide meanwhile.

## Where the tips rest, as a fraction of the half-screen (x out, y up):
## out toward the sides just above the horizon, so the antennae sweep from
## the top of the view outward and frame it without covering the centre.
const REST := Vector2(0.84, 0.26)

var style := "beaded"
var color := Color(0.4, 0.22, 0.1)
var arms: Array[Node3D] = []
var bug: BugBase
var _t := 0.0
var _mat: ShaderMaterial
var _tx := 1.4
var _ty := 0.93


func setup(b: BugBase, cam: Camera3D) -> void:
	bug = b
	name = "FPAntennae"
	style = b.stats.fp_antenna if b.stats else "beaded"
	color = b.stats.fp_antenna_color if b.stats else color
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/viewmodel.gdshader")
	_mat.set_shader_parameter("base_color", Color(1, 1, 1))
	_update_mud()
	frame(cam)


## Mud flecks (vertex alpha marks where): on from Medium up, like the mud on
## the bugs' shells (GameManager.bug_mud_enabled).
func _update_mud() -> void:
	var on := GameManager.bug_mud_enabled and GameManager.quality_at_least("medium")
	_mat.set_shader_parameter("mud", 1.0 if on else 0.0)


## (Re)build for the camera's field of view and aspect: each tip rests at
## REST of the half-screen, the base just above the top edge.
func frame(cam: Camera3D) -> void:
	for c in arms:
		c.queue_free()
	arms.clear()
	if cam == null or style == "none":
		return
	var vp := cam.get_viewport().get_visible_rect().size if cam.get_viewport() else Vector2(16, 9)
	var aspect := vp.x / maxf(vp.y, 1.0)
	var half := tan(deg_to_rad(cam.fov) * 0.5)
	# The FOV is vertical in landscape (KEEP_HEIGHT), horizontal in portrait.
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		_tx = half
		_ty = half / aspect
	else:
		_ty = half
		_tx = half * aspect
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "AntennaFP" + ("L" if side < 0.0 else "R")
		arm.set_meta(&"side", side)
		add_child(arm)
		var mi := MeshInstance3D.new()
		mi.mesh = _build(side)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(mi)
		arms.append(arm)


func _process(delta: float) -> void:
	_t += delta
	if Engine.get_process_frames() % 30 == 0:
		_update_mud()
	var sensing := bug != null and is_instance_valid(bug) and bug.sense_active
	var still := not bool(SaveSystem.get_setting("screen_shake", true))
	for arm in arms:
		var side := float(arm.get_meta(&"side"))
		var yaw := 0.0
		var pitch := 0.0
		if sensing:
			# Sweep inward and down, tasting the air (slow, < 2 Hz).
			yaw += side * (0.15 + 0.08 * sin(_t * 5.0 + side))
			pitch -= 0.12
		elif not still:
			yaw += sin(_t * 1.3 + side) * 0.03
			pitch += cos(_t * 1.1 + side * 2.0) * 0.025
		arm.rotation = arm.rotation.lerp(Vector3(pitch, yaw, 0), clampf(6.0 * delta, 0.0, 1.0))


# --- Mesh ----------------------------------------------------------------------------

## A tapered tube along a curve from just in front of the eye out toward the
## top outer corner, with per-species shape: beads, an elbow, a club, bands,
## feathery side fins or short bristles. Vertex colours carry the darker tip.
func _build(side: float) -> ArrayMesh:
	var p := _profile()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var n := int(p["segments"])
	for i in n + 1:
		var t := float(i) / n
		pts.append(_curve(t, side, p))
	var rings: Array = []
	for i in pts.size():
		var t := float(i) / n
		var fwd := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var up := right.cross(fwd).normalized()
		# r0/r1 are angular (radians of view): scaled by distance from the
		# eye so the antenna reads as an even, slim line from base to tip.
		var r := lerpf(float(p["r0"]), float(p["r1"]), t) * maxf(pts[i].length(), 0.05)
		if p["beads"]:
			r *= 0.8 + 0.35 * absf(sin(t * n * PI))
		if p["club"] and t > 0.8:
			r *= 1.0 + (t - 0.8) * 9.0
		var col := color.lerp(color.darkened(0.55), smoothstep(0.55, 1.0, t))
		if p["bands"] and int(t * 5.0) % 2 == 1:
			col = col.lightened(0.45)
		# Clumps of dried mud along the shaft, thickest underneath (where it
		# dragged through the dirt). Stored as 1 - alpha: 0 = clean.
		var clump := smoothstep(0.35, 0.75, (sin(t * 23.0 + side * 3.0) * sin(t * 7.3 + 1.1 + side)) * 0.5 + 0.5)
		var ring: Array = []
		for k in 6:
			var a := TAU * k / 6.0
			var off := (right * cos(a) + up * sin(a)) * r
			var under := clampf(-sin(a), 0.0, 1.0) * (0.55 - t * 0.3)
			var mud := clampf(clump * 0.85 + under, 0.0, 1.0)
			ring.append([pts[i] + off, off.normalized(), Color(col, 1.0 - mud)])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 6:
			var k2 := (k + 1) % 6
			for v in [rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k], rings[i + 1][k2], rings[i][k2]]:
				st.set_color(v[2])
				st.set_normal(v[1])
				st.add_vertex(v[0])
	if p["fins"] or p["bristles"]:
		# Feathery side fins (firefly) or a few short bristles (fly).
		var count := 14 if p["fins"] else 6
		for j in count:
			var t := 0.25 + 0.7 * float(j) / count
			var i := int(t * n)
			var fwd := (pts[mini(i + 1, n)] - pts[i]).normalized()
			var right := fwd.cross(Vector3.UP).normalized()
			var lenf := float(p["r0"]) * pts[i].length() * (6.0 if p["fins"] else 4.0) * (1.0 - t * 0.5)
			for s: float in [-1.0, 1.0]:
				var a := pts[i]
				var b := a + (right * s + fwd * 0.6).normalized() * lenf
				var w := Vector3.UP * float(p["r1"]) * pts[i].length() * 1.5
				var col2 := Color(color.darkened(0.3), 1.0)
				for v in [a - w, b, a + w]:
					st.set_color(col2)
					st.set_normal(Vector3.BACK)
					st.add_vertex(v)
	return st.commit()


func _curve(t: float, side: float, p: Dictionary) -> Vector3:
	# View space: the base sits just above the top edge of the view (off
	# screen), the tip at REST of the half-screen, `length` away. Depth is
	# pulled in by the viewmodel shader, so these are only directions.
	var length := float(p["length"])
	# The base projects just above the top edge, a little off centre.
	var base := Vector3(side * _tx * 0.2, _ty * 1.08, -1.0) * 0.1
	var tip := Vector3(side * _tx * REST.x, _ty * REST.y * float(p["lift"]), -1.0).normalized() * length
	var pt := base.lerp(tip, t)
	# A gentle arc: out and up first, then settling toward the tip.
	pt += Vector3(side * 0.05, 0.05, 0) * length * sin(t * PI) * float(p["arc"])
	if p["elbow"] and t > 0.38:
		# Ant: a long straight scape, then the funicle bends down and forward.
		var k := (t - 0.38) / 0.62
		pt += Vector3(-side * 0.08, -0.3, -0.2) * length * k * k
	return pt


func _profile() -> Dictionary:
	var p := {"segments": 40, "length": 1.6, "r0": 0.018, "r1": 0.006, "beads": false, "elbow": false,
		"club": false, "bands": false, "fins": false, "bristles": false, "arc": 1.0, "lift": 1.0}
	match style:
		"beaded":
			p.merge({"segments": 40, "length": 1.9, "beads": true}, true)
		"elbowed":
			p.merge({"segments": 24, "length": 1.2, "r0": 0.022, "r1": 0.012, "elbow": true}, true)
		"hair":
			p.merge({"segments": 36, "length": 2.6, "r0": 0.01, "r1": 0.003, "arc": 1.6}, true)
		"bristle":
			p.merge({"segments": 6, "length": 0.3, "r0": 0.03, "r1": 0.02, "bristles": true, "arc": 0.3, "lift": 3.0}, true)
		"feather":
			p.merge({"segments": 18, "length": 0.9, "r0": 0.016, "r1": 0.01, "fins": true, "lift": 1.6}, true)
		"club":
			p.merge({"segments": 10, "length": 0.45, "r0": 0.016, "r1": 0.012, "club": true, "arc": 0.4, "lift": 2.6}, true)
		"banded":
			p.merge({"segments": 20, "length": 1.1, "r0": 0.02, "r1": 0.012, "bands": true}, true)
	return p

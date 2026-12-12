class_name PickupArt
extends RefCounted
## Models and materials for the pickups on the track:
## - item crate: gunmetal frame with chrome corner caps and glowing edges,
##   glass panels with a "?" on every face, a white-hot core and a gyro ring
##   turning inside;
## - Energy Pod: a cut cyan crystal held by a chrome waist band and tip caps,
##   inside two gyro rings with lights, each ring turning its own way;
## - Star Shard: a bevelled gold star in a glowing halo with five lights.
## One mesh per kind (the crate has a second, glass surface), drawn with
## MultiMeshes; spin, bob and the ring turns run on the GPU. The part each
## vertex belongs to is in its colour (see pickup.gdshader).

const CHROME := 0.0
const ACCENT := 0.1
const CORE := 0.2
const CRYSTAL := 0.3
const GOLD := 0.4
const GUN := 0.5
const HOT := 0.6

const CRATE_HALF := 0.85


## Collects parts into one surface, marking each with its part and turn.
class Parts:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	## own_turn: -1..1, the part's own turn about the pickup's axis.
	func add(mesh: Mesh, xf: Transform3D, part: float, own_turn := 0.0) -> void:
		var c := Color(part, 0.5 + own_turn * 0.5, 0.0, 1.0)
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var suv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var si: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base := v.size()
			for k in sv.size():
				v.append(xf * sv[k])
				n.append((nb * sn[k]).normalized())
				col.append(c)
				uv.append(suv[k] if k < suv.size() else Vector2.ZERO)
			var count := si.size() if not si.is_empty() else sv.size()
			for k in range(0, count, 3):
				var a := si[k] if not si.is_empty() else k
				var b := si[k + 1] if not si.is_empty() else k + 1
				var d := si[k + 2] if not si.is_empty() else k + 2
				if flip:
					idx.append_array([base + a, base + d, base + b])
				else:
					idx.append_array([base + a, base + b, base + d])

	## A flat quad facing `normal`, UV (0,0) at its top left seen from outside.
	func quad(center: Vector3, right: Vector3, up: Vector3, half: float, part: float) -> void:
		rect(center, right, up, half, half, part)

	## A rectangle facing right x up, `half_r` by `half_u` from its centre.
	func rect(center: Vector3, right: Vector3, up: Vector3, half_r: float, half_u: float, part: float) -> void:
		var normal := right.cross(up).normalized()
		var base := v.size()
		var corners := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
		for k in 4:
			var q: Vector2 = corners[k]
			v.append(center + right * q.x * half_r + up * q.y * half_u)
			n.append(normal)
			col.append(Color(part, 0.5, 0.0, 1.0))
			uv.append(Vector2(0.5 + 0.5 * q.x, 0.5 - 0.5 * q.y))
		# Clockwise seen from outside (Godot's front faces).
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	func commit_to(mesh: ArrayMesh, mat: Material) -> void:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


static func _torus(r: float, thick: float, rings := 32, sides := 6) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = rings
	t.ring_segments = sides
	return t


static func _ball(r: float, seg := 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(seg / 2, 3)
	return s


## Materials for one track: reflections take its sky and sun.
static func materials(theme: Dictionary) -> Dictionary:
	var solid := ShaderMaterial.new()
	solid.shader = preload("res://shaders/pickup.gdshader")
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/pickup_glass.gdshader")
	var pod := ShaderMaterial.new()
	pod.shader = solid.shader
	var gold := ShaderMaterial.new()
	gold.shader = solid.shader
	var gold_dim := ShaderMaterial.new()
	gold_dim.shader = solid.shader
	var crate_accent := Color(0.85, 0.45, 1.0)
	for m: ShaderMaterial in [solid, glass]:
		m.set_shader_parameter("accent", crate_accent)
		m.set_shader_parameter("spin", 1.3)
		m.set_shader_parameter("tumble", 0.7)
		m.set_shader_parameter("bob", 0.0)
	solid.set_shader_parameter("energy", 1.6)
	glass.set_shader_parameter("energy", 1.6)
	pod.set_shader_parameter("color", Color(0.25, 1.0, 0.95))
	pod.set_shader_parameter("accent", Color(0.3, 0.85, 1.0))
	pod.set_shader_parameter("energy", 2.0)
	for m: ShaderMaterial in [gold, gold_dim]:
		m.set_shader_parameter("accent", Color(1.0, 0.8, 0.35))
		m.set_shader_parameter("spin", 0.0)
		m.set_shader_parameter("bob", 0.0)
		m.set_shader_parameter("part_spin", 0.0)
		m.set_shader_parameter("energy", 1.5)
	gold_dim.set_shader_parameter("dim", 1.0)
	gold_dim.set_shader_parameter("accent", Color(0.55, 0.58, 0.7))
	gold_dim.set_shader_parameter("energy", 0.7)
	var all := [solid, glass, pod, gold, gold_dim]
	if not theme.is_empty():
		var top: Color = theme.get("sky_top", Color(0.05, 0.05, 0.12))
		var bottom: Color = theme.get("sky_bottom", Color(0.3, 0.2, 0.35))
		var amb: Color = theme.get("ambient", Color(0.4, 0.4, 0.5))
		var sun_dir := Vector3(0.4, 0.75, 0.5)
		var sun_col := Color(1.0, 0.95, 0.85)
		var suns: Array = theme.get("suns", [])
		if not suns.is_empty():
			sun_dir = Vector3(suns[0].get("dir", sun_dir)).normalized()
			sun_col = suns[0].get("color", sun_col)
		for m: ShaderMaterial in all:
			m.set_shader_parameter("env_top", top.lerp(bottom, 0.3) + Color(0.06, 0.06, 0.1))
			m.set_shader_parameter("env_horizon", bottom * 1.3 + Color(0.15, 0.14, 0.16))
			m.set_shader_parameter("env_ground", amb * 0.18)
			m.set_shader_parameter("sun_dir", sun_dir)
			m.set_shader_parameter("sun_col", sun_col)
	return {"solid": solid, "glass": glass, "pod": pod, "gold": gold, "gold_dim": gold_dim}


## Item crate, 1.7 m across: surface 0 solid parts, surface 1 glass.
static func crate_mesh(solid: Material, glass: Material, lite := false) -> ArrayMesh:
	var h := CRATE_HALF
	var t := 0.13
	var e := h - t * 0.5
	var p := Parts.new()
	var cap_seg := 6 if lite else 8
	# Frame: twelve gunmetal beams, a glowing line along each outer edge.
	for a in 3:
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var beam := BoxMesh.new()
				var strip := BoxMesh.new()
				var pos := Vector3.ZERO
				var out := Vector3.ZERO
				match a:
					0:
						beam.size = Vector3(2.0 * h, t, t)
						strip.size = Vector3(2.0 * h * 0.78, 0.04, 0.04)
						pos = Vector3(0, s1 * e, s2 * e)
						out = Vector3(0, s1, s2)
					1:
						beam.size = Vector3(t, 2.0 * h, t)
						strip.size = Vector3(0.04, 2.0 * h * 0.78, 0.04)
						pos = Vector3(s1 * e, 0, s2 * e)
						out = Vector3(s1, 0, s2)
					_:
						beam.size = Vector3(t, t, 2.0 * h)
						strip.size = Vector3(0.04, 0.04, 2.0 * h * 0.78)
						pos = Vector3(s1 * e, s2 * e, 0)
						out = Vector3(s1, s2, 0)
				p.add(beam, Transform3D(Basis(), pos), GUN)
				p.add(strip, Transform3D(Basis(), pos + out * t * 0.5), ACCENT)
	# Rounded chrome corner caps.
	var cap := MeshKit.blob(Vector3.ONE * 0.15, 0.35, 0.35, cap_seg, 6)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				p.add(cap, Transform3D(Basis(), Vector3(sx, sy, sz) * (h - 0.05)), CHROME)
	# Energy core and a gyro ring turning against the crate.
	var core := MeshKit.faceted(_ball(0.34, 8))
	p.add(core, Transform3D.IDENTITY, CORE, -0.6)
	p.add(_torus(0.5, 0.025, 24 if lite else 32, 4), Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(28.0)), Vector3.ZERO), HOT, 1.0)
	var mesh := ArrayMesh.new()
	p.commit_to(mesh, solid)
	# Glass panels just inside the frame, a "?" on each.
	var g := Parts.new()
	var gd := h - 0.03
	var gh := h - t
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for f: Array in faces:
		g.quad(f[0] * gd, f[1], f[2], gh, CHROME)
	g.commit_to(mesh, glass)
	return mesh


## Energy Pod, 1.7 m tall.
static func pod_mesh(mat: Material, lite := false) -> ArrayMesh:
	var p := Parts.new()
	var crystal := MeshKit.faceted(MeshKit.lathe(PackedVector2Array([
		Vector2(0, 0.85), Vector2(0.3, 0.45), Vector2(0.42, 0.16), Vector2(0.42, -0.16), Vector2(0.3, -0.45), Vector2(0, -0.85)]),
		8, PackedInt32Array([1, 2, 3, 4])))
	p.add(crystal, Transform3D.IDENTITY, CRYSTAL)
	# Chrome waist band and tip caps.
	p.add(_torus(0.445, 0.035, 20, 4), Transform3D.IDENTITY, CHROME)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.025
	tip.bottom_radius = 0.12
	tip.height = 0.2
	tip.radial_segments = 8
	tip.rings = 1
	p.add(tip, Transform3D(Basis(), Vector3(0, 0.72, 0)), CHROME)
	p.add(tip, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.72, 0)), CHROME)
	# Two gyro rings with three lights each, turning opposite ways.
	var ring := _torus(0.68, 0.04, 24 if lite else 30, 5)
	var light := _ball(0.085, 6)
	for k in 2:
		var tilt := Basis(Vector3(0, 0, 1), deg_to_rad(24.0 if k == 0 else -24.0)) * Basis(Vector3(1, 0, 0), deg_to_rad(18.0 if k == 0 else -12.0))
		var turn := 1.0 if k == 0 else -0.8
		p.add(ring, Transform3D(tilt, Vector3.ZERO), ACCENT, turn)
		for j in 3:
			var a := TAU * float(j) / 3.0 + float(k) * 0.6
			p.add(light, Transform3D(Basis(), tilt * (Vector3(cos(a), 0, sin(a)) * 0.68)), CHROME, turn)
	var mesh := ArrayMesh.new()
	p.commit_to(mesh, mat)
	return mesh


## Far versions (past the detail distance): the same look in a few hundred
## triangles. Crate: beams, glowing edges, glass and core. Pod: the crystal
## in one glowing ring.
static func crate_far_mesh(solid: Material, glass: Material) -> ArrayMesh:
	var h := CRATE_HALF
	var t := 0.13
	var e := h - t * 0.5
	var p := Parts.new()
	# The frame's 12 beams, only their two outward faces (seen from afar).
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var side1 := [Vector3.UP, Vector3.RIGHT, Vector3.RIGHT]
	var side2 := [Vector3.BACK, Vector3.BACK, Vector3.UP]
	for a in 3:
		var ax: Vector3 = axes[a]
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var o1: Vector3 = side1[a] * s1
				var o2: Vector3 = side2[a] * s2
				var c := (o1 + o2) * e
				for nrm: Vector3 in [o1, o2]:
					p.rect(c + nrm * t * 0.5, ax, nrm.cross(ax), h, t * 0.5, ACCENT)
	p.add(MeshKit.faceted(_ball(0.34, 6)), Transform3D.IDENTITY, CORE, -0.6)
	var mesh := ArrayMesh.new()
	p.commit_to(mesh, solid)
	var g := Parts.new()
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for f: Array in faces:
		g.quad(f[0] * (h - 0.03), f[1], f[2], h - t, CHROME)
	g.commit_to(mesh, glass)
	return mesh


static func pod_far_mesh(mat: Material) -> ArrayMesh:
	var p := Parts.new()
	p.add(MeshKit.faceted(MeshKit.lathe(PackedVector2Array([
		Vector2(0, 0.85), Vector2(0.42, 0.0), Vector2(0, -0.85)]), 6, PackedInt32Array([1]))), Transform3D.IDENTITY, CRYSTAL)
	p.add(_torus(0.68, 0.05, 10, 3), Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(24.0)), Vector3.ZERO), ACCENT, 1.0)
	var mesh := ArrayMesh.new()
	p.commit_to(mesh, mat)
	return mesh


## Star Shard, about 2.2 m across, facing +Z (the shard node turns it).
static func shard_mesh(mat: Material) -> ArrayMesh:
	var p := Parts.new()
	p.add(MeshKit.star(1.0, 0.43, 0.36), Transform3D.IDENTITY, GOLD)
	var halo_basis := Basis(Vector3.RIGHT, PI * 0.5)
	p.add(_torus(1.22, 0.035, 40, 5), Transform3D(halo_basis, Vector3(0, 0, 0.05)), ACCENT)
	var light := _ball(0.075, 6)
	for k in 5:
		var a := PI * 0.5 + TAU * (float(k) + 0.5) / 5.0
		p.add(light, Transform3D(Basis(), Vector3(cos(a), sin(a), 0.0) * 1.22 + Vector3(0, 0, 0.05)), HOT)
	var mesh := ArrayMesh.new()
	p.commit_to(mesh, mat)
	return mesh

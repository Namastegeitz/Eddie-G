class_name CreatureMesh
extends RefCounted
## One skinned mesh per creature (run 4, critter-motion skill).
##
## The creature's Node3D pivots stay its control rig (BugRig and the tests
## read them). A Skeleton3D mirrors those pivots bone for bone, and every part
## is weighted to its pivot's bone, so the whole body draws as ONE mesh with
## one surface per material instead of twenty-odd meshes. Colour lives in the
## vertex colours, so one material serves every part of a surface.
##
## UVs are baked from the rest pose (wrapped round limbs, projected flat on
## shells). Triplanar maps would swim on a skin, because they sample the bent
## position; baked UVs keep the chitin and the mud stuck to the moving legs.
## UV1 and UV2 are written in texture space (already divided by the units per
## repeat), so their materials use a UV scale of 1 and no triplanar.

var root: Node3D
var skeleton: Skeleton3D
## Pivot for each bone index; [0] is the root (the Visual itself).
var pivots: Array[Node3D] = []
var _bone_of := {}
var _rest_global: Array[Transform3D] = []
var _surfaces: Array = []
var vertex_count := 0


## `pivot_list`: the control pivots under `visual`, any order (parents are
## put before children).
func _init(visual: Node3D, pivot_list: Array) -> void:
	root = visual
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	var list: Array = pivot_list.duplicate()
	list.sort_custom(func(a: Node, b: Node) -> bool: return _depth(a) < _depth(b))
	skeleton.add_bone("Root")
	pivots.append(visual)
	_bone_of[visual] = 0
	_rest_global.append(Transform3D.IDENTITY)
	var paths := PackedStringArray(["."])
	for p: Node3D in list:
		var parent_idx := 0
		var a := p.get_parent()
		while a != null and a != visual:
			if _bone_of.has(a):
				parent_idx = _bone_of[a]
				break
			a = a.get_parent()
		var path := String(visual.get_path_to(p))
		var idx := skeleton.add_bone(path.replace("/", "_"))
		skeleton.set_bone_parent(idx, parent_idx)
		# The rest pose is the pivot's own transform relative to the parent
		# pivot (any plain nodes in between are folded in).
		var rel := _rest_global[parent_idx].affine_inverse() * _visual_xf(p)
		skeleton.set_bone_rest(idx, rel)
		skeleton.set_bone_pose(idx, rel)
		_bone_of[p] = idx
		pivots.append(p)
		_rest_global.append(_visual_xf(p))
		paths.append(path)
	skeleton.set_meta(&"pivots", paths)
	visual.add_child(skeleton)


func _depth(n: Node) -> int:
	var d := 0
	while n != null and n != root:
		d += 1
		n = n.get_parent()
	return d


## A pivot's transform in the Visual's space (at rest, i.e. as built).
func _visual_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


func bone(p: Node3D) -> int:
	return int(_bone_of.get(p, 0))


func rest_global(p: Node3D) -> Transform3D:
	return _rest_global[bone(p)]


## A surface (one draw) with its material; uv units are world units per
## texture repeat for UV1 and UV2.
func surface(material: Material, uv1_unit: float, uv2_unit: float) -> int:
	var st := SurfaceTool.new()
	st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surfaces.append({"st": st, "mat": material, "u1": uv1_unit, "u2": uv2_unit, "n": 0})
	return _surfaces.size() - 1


## Adds part `m` (built in its own space) to surface `s`, placed by `xf` in
## the space of `pivot`, weighted to that pivot's bone.
## opts:
##   color_fn: Callable(p_part: Vector3, n_visual: Vector3, p_visual: Vector3) -> Color
##   shade:    underside darkening, 0..1 (default 0.25)
##   uv:       "planar" (default; axis "x"|"y"|"z"), "wrap" (needs wrap_len, wrap_circ;
##             the part's own UVs run round it and along it) or "box" (each
##             triangle projected along its own main axis; vertices split where
##             the axis changes, so nothing smears on a round part)
##   uv2_fixed: Vector2 - every vertex samples this point of the UV2 map
##   jitter:   random tilt of each normal (faceted sparkle on eyes)
##   weights_fn: Callable(p_visual: Vector3) -> [PackedInt32Array bones, PackedFloat32Array weights]
func part(s: int, m: Mesh, pivot: Node3D, xf: Transform3D, color: Color, opts: Dictionary = {}) -> void:
	var sd: Dictionary = _surfaces[s]
	var st: SurfaceTool = sd["st"]
	var bidx := bone(pivot)
	var to_visual := _rest_global[bidx] * xf
	var nb := to_visual.basis.inverse().transposed()
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var shade := float(opts.get("shade", 0.25))
	var uv_mode := String(opts.get("uv", "planar"))
	var axis := String(opts.get("axis", "y"))
	var u1 := float(sd["u1"])
	var u2 := float(sd["u2"])
	var color_fn: Callable = opts.get("color_fn", Callable())
	var weights_fn: Callable = opts.get("weights_fn", Callable())
	var jitter := float(opts.get("jitter", 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts.get("seed", 7)) + vertex_count
	# Box projection: split the vertices where neighbouring triangles face
	# along different axes, and remember each vertex's axis.
	var box_axis := PackedByteArray()
	if uv_mode == "box":
		var tri := idx if not idx.is_empty() else PackedInt32Array(range(verts.size()))
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nu := PackedVector2Array()
		var nc := PackedColorArray()
		var ni := PackedInt32Array()
		var seen := {}
		for t in range(0, tri.size(), 3):
			var fsum := Vector3.ZERO
			for c in 3:
				var vi := tri[t + c]
				fsum += (nb * norms[vi]).normalized() if vi < norms.size() else Vector3.UP
			var fa := fsum.abs()
			var ax := 0 if fa.x >= fa.y and fa.x >= fa.z else (1 if fa.y >= fa.z else 2)
			for c in 3:
				var vi := tri[t + c]
				var key := vi * 3 + ax
				if not seen.has(key):
					seen[key] = nv.size()
					nv.append(verts[vi])
					if vi < norms.size():
						nn.append(norms[vi])
					if vi < uvs.size():
						nu.append(uvs[vi])
					if vi < cols.size():
						nc.append(cols[vi])
					box_axis.append(ax)
				ni.append(int(seen[key]))
		verts = nv
		norms = nn
		uvs = nu
		cols = nc
		idx = ni
	var base := int(sd["n"])
	var bones_rigid := PackedInt32Array([bidx, 0, 0, 0])
	var w_rigid := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	for i in verts.size():
		var p := to_visual * verts[i]
		var n := (nb * norms[i]).normalized() if i < norms.size() else Vector3.UP
		if jitter > 0.0:
			n = (n + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter).normalized()
		var c := color_fn.call(verts[i], n, p) as Color if color_fn.is_valid() else color
		var tone := cols[i].r if i < cols.size() else 1.0
		tone *= lerpf(1.0 - shade, 1.0, clampf(n.y * 0.5 + 0.5, 0.0, 1.0))
		st.set_color(Color(c.r * tone, c.g * tone, c.b * tone, c.a))
		st.set_normal(n)
		var a: Vector2
		var b: Vector2
		if uv_mode == "wrap" and i < uvs.size():
			var circ := float(opts.get("wrap_circ", 0.2))
			var length := float(opts.get("wrap_len", 1.0))
			a = Vector2(uvs[i].x * maxf(1.0, roundf(circ / u1)), uvs[i].y * length / u1)
			b = Vector2(uvs[i].x * maxf(1.0, roundf(circ / u2)), uvs[i].y * length / u2)
		else:
			var q := Vector2(p.x, p.z)
			var ax := axis
			if not box_axis.is_empty():
				ax = ["x", "y", "z"][box_axis[i]]
			if ax == "x":
				q = Vector2(p.z, p.y)
			elif ax == "z":
				q = Vector2(p.x, p.y)
			a = q / u1
			b = q / u2
		st.set_uv(a)
		st.set_uv2(opts.get("uv2_fixed", b))
		if weights_fn.is_valid():
			var bw: Array = weights_fn.call(p)
			st.set_bones(bw[0])
			st.set_weights(bw[1])
		else:
			st.set_bones(bones_rigid)
			st.set_weights(w_rigid)
		st.add_vertex(p)
	if idx.is_empty():
		for i in verts.size():
			st.add_index(base + i)
	else:
		# Mirroring parts (a negative scale) flips the winding back.
		var flip := to_visual.basis.determinant() < 0.0
		for t in range(0, idx.size(), 3):
			if flip:
				st.add_index(base + idx[t])
				st.add_index(base + idx[t + 2])
				st.add_index(base + idx[t + 1])
			else:
				st.add_index(base + idx[t])
				st.add_index(base + idx[t + 1])
				st.add_index(base + idx[t + 2])
	sd["n"] = base + verts.size()
	vertex_count += verts.size()


## Like part(), with `xf_visual` placing the part in the Visual's own space.
func part_v(s: int, m: Mesh, pivot: Node3D, xf_visual: Transform3D, color: Color, opts: Dictionary = {}) -> void:
	part(s, m, pivot, rest_global(pivot).affine_inverse() * xf_visual, color, opts)


## Commits the mesh: a MeshInstance3D under the skeleton, skinned to it.
func finish(mesh_name: String, aabb: AABB) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for sd: Dictionary in _surfaces:
		var st: SurfaceTool = sd["st"]
		st.generate_tangents()
		# Not compressed: in the Compatibility renderer, skinning moves the
		# compressed (box-normalised) positions and the parts fly apart.
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, sd["mat"])
	# Vertex bone indices are skeleton bone indices, and a vertex picks its
	# bind by that index: so bind i must be bone i, Root first.
	var skin := Skin.new()
	for i in pivots.size():
		skin.add_named_bind(skeleton.get_bone_name(i), _rest_global[i].affine_inverse())
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.skin = skin
	mi.skeleton = NodePath("..")
	# The skin bends past its rest bounds: cover the widest pose so it never
	# vanishes at the edge of the screen.
	mi.custom_aabb = aabb
	skeleton.add_child(mi)
	return mi


## The UV2 point with the most clean space around it in a mud map (alpha is
## coverage): eyes sample it, so mud never covers them.
static func clean_spot(map_path: String) -> Vector2:
	var tex := load(map_path) as Texture2D
	if tex == null:
		return Vector2(0.5, 0.5)
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var best := Vector2(0.5, 0.5)
	var best_d := -1
	for y in range(4, h, 8):
		for x in range(4, w, 8):
			if img.get_pixel(x, y).a > 0.02:
				continue
			# Distance to the nearest mud, searched on a coarse ring.
			var d := 1
			while d < 48:
				var hit := false
				for k in 16:
					var a := TAU * k / 16.0
					var sx := posmod(x + int(cos(a) * d), w)
					var sy := posmod(y + int(sin(a) * d), h)
					if img.get_pixel(sx, sy).a > 0.02:
						hit = true
						break
				if hit:
					break
				d += 2
			if d > best_d:
				best_d = d
				best = Vector2((x + 0.5) / w, (y + 0.5) / h)
	return best

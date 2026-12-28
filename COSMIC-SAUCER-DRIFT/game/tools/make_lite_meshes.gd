extends SceneTree
## Coarser copies of the realistic cockpit's models for Low graphics: the same
## parts, names, materials and texture places with fewer triangles (Godot's own
## mesh simplifier, which keeps normals and seams).
##   godot --headless --path . -s tools/make_lite_meshes.gd     (after a new deck.glb or hand.glb)
## Writes assets/cockpit/deck_lite.scn and hand_lite.scn.

const JOBS := {"deck": 0.32, "hand": 0.22}


func _init() -> void:
	for id: String in JOBS:
		var root: Node3D = (load("res://assets/cockpit/%s.glb" % id) as PackedScene).instantiate()
		var before := 0
		var after := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var im := ImporterMesh.from_mesh(mi.mesh)
			im.generate_lods(25.0, 60.0, [])
			var out := ArrayMesh.new()
			for s in im.get_surface_count():
				var arr := im.get_surface_arrays(s)
				var full: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var idx := full
				# The coarsest version that still has the wanted share.
				# (Lettering and light strips are thin already: leave them.)
				var solid := mi.mesh.surface_get_material(s) == null or not String(mi.mesh.surface_get_material(s).resource_name) in ["label", "ink", "strip"]
				for l in im.get_surface_lod_count(s) if solid else 0:
					var li := im.get_surface_lod_indices(s, l)
					if li.size() >= int(full.size() * float(JOBS[id])):
						idx = li
				before += full.size() / 3
				after += idx.size() / 3
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only_used(arr, idx), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
				out.surface_set_material(s, mi.mesh.surface_get_material(s))
			mi.mesh = out
		var ps := PackedScene.new()
		ps.pack(root)
		var err := ResourceSaver.save(ps, "res://assets/cockpit/%s_lite.scn" % id, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d -> %d triangles (%s)" % [id, before, after, error_string(err)])
		root.free()
	quit()


## The arrays with only the corners the triangles still use.
func _only_used(arr: Array, idx: PackedInt32Array) -> Array:
	var place := {}
	var keep := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in idx:
		if not place.has(i):
			place[i] = keep.size()
			keep.append(i)
		ni.append(place[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var n := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for a in Mesh.ARRAY_MAX:
		if arr[a] == null or a == Mesh.ARRAY_INDEX:
			continue
		var src: Variant = arr[a]
		var w: int = src.size() / n
		var dst: Variant = src.slice(0, 0)
		for i in keep:
			for k in w:
				dst.append(src[i * w + k])
		out[a] = dst
	out[Mesh.ARRAY_INDEX] = ni
	return out

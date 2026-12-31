extends "res://tools/benchmark.gd"
## Neural-rendering pilot, gate 1 (read-only measurement; touches no game code).
## Runs the project's own benchmark (tools/benchmark.gd, inherited unchanged:
## same scripted run, same draw-call/object/primitive numbers, same JSON) and
## adds per view:
##   texture / buffer / video memory (Performance RENDER_*_MEM_USED), the most
##   seen and the value at the end of the view; CPU-side static memory and
##   object/resource/node counts; render time per frame summed over every
##   viewport (CPU, and GPU where the driver reports it), the frame setup time
##   and physics time.
## After the benchmark it reports the format a few textures have on the GPU
## (after Basis transcoding on this driver) and each model's meshes as the
## renderer holds them (vertices, indices, attribute compression, LOD levels,
## shadow mesh). Everything is written to --neural-out.
##
##   xvfb-run -a -s "-screen 0 800x1400x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 720x1280 --fixed-fps 60 res://tools/neural/bench_mem.tscn -- --no-boot \
##     --graphics=medium --frames=90 --out=OUT/bench.json --neural-out=OUT/neural.json
##
## On a software renderer (llvmpipe) all timings are only relative; memory
## and counts are what this driver was asked to hold.

var neural_out := ""
var extra := {}
var _sampling := false
var _gen := 0                     # one sampler per view: an older one stops when a new view starts
var _acc := {}
var _vps: Array[RID] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--neural-out="):
			neural_out = a.substr(13)
	extra.adapter = RenderingServer.get_video_adapter_name()
	extra.vendor = RenderingServer.get_video_adapter_vendor()
	extra.api = RenderingServer.get_video_adapter_api_version()
	extra.features = {}
	for f in ["s3tc", "bptc", "etc", "etc2", "astc", "rgtc"]:
		extra.features[f] = RenderingServer.has_os_feature(f)
	await super()
	# the benchmark has asked the tree to quit at the end of this frame;
	# what follows runs now, in one go, after everything was measured
	extra.views = {}
	for v in ["bird", "fpv", "chase"]:
		if res.has(v):
			extra.views[v] = res[v]
	extra.startup_ms = res.get("startup_ms")
	extra.textures = _texture_formats()
	extra.meshes = _mesh_scan()
	print("NEURAL " + JSON.stringify({"adapter": extra.adapter, "features": extra.features, "textures": extra.textures}))
	if neural_out != "":
		DirAccess.make_dir_recursive_absolute(neural_out.get_base_dir())
		var f := FileAccess.open(neural_out, FileAccess.WRITE)
		f.store_string(JSON.stringify(extra, "  "))
		f.close()


func _measure() -> Dictionary:
	_vps.clear()
	_vps.append(get_viewport().get_viewport_rid())
	for n in get_tree().root.find_children("*", "SubViewport", true, false):
		_vps.append((n as SubViewport).get_viewport_rid())
	for v in _vps:
		RenderingServer.viewport_set_measure_render_time(v, true)
	_acc = {"n": 0, "render_cpu": 0.0, "render_gpu": 0.0, "setup_cpu": 0.0, "physics": 0.0,
		"tex_max": 0.0, "buf_max": 0.0, "vid_max": 0.0}
	_sampling = true
	_gen += 1
	_sample(_gen)
	var r: Dictionary = await super()
	_sampling = false
	var n := maxf(1.0, float(_acc.n))
	var m := 1048576.0
	r.viewports = _vps.size()
	r.sampled_frames = int(_acc.n)
	r.render_cpu_ms = snappedf(_acc.render_cpu / n, 0.01)
	r.render_gpu_ms = snappedf(_acc.render_gpu / n, 0.01)
	r.frame_setup_cpu_ms = snappedf(_acc.setup_cpu / n, 0.01)
	r.physics_ms = snappedf(_acc.physics / n, 0.01)
	r.texture_mem_mb = snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / m, 0.1)
	r.texture_mem_max_mb = snappedf(_acc.tex_max / m, 0.1)
	r.buffer_mem_mb = snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / m, 0.1)
	r.buffer_mem_max_mb = snappedf(_acc.buf_max / m, 0.1)
	r.video_mem_mb = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / m, 0.1)
	r.video_mem_max_mb = snappedf(_acc.vid_max / m, 0.1)
	r.static_mem_mb = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / m, 0.1)
	r.object_count = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	r.resource_count = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	r.node_count = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	return r


## Runs beside the benchmark's own loop: skips the same 60 warm-up frames,
## then samples every drawn frame until the view is measured.
func _sample(gen: int) -> void:
	for i in 60:
		await get_tree().process_frame
	while _sampling and gen == _gen:
		await RenderingServer.frame_post_draw
		if not _sampling or gen != _gen:
			return
		var rc := 0.0
		var rg := 0.0
		for v in _vps:
			rc += RenderingServer.viewport_get_measured_render_time_cpu(v)
			rg += RenderingServer.viewport_get_measured_render_time_gpu(v)
		_acc.n += 1
		_acc.render_cpu += rc
		_acc.render_gpu += rg
		_acc.setup_cpu += RenderingServer.get_frame_setup_time_cpu()
		_acc.physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_acc.tex_max = maxf(_acc.tex_max, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
		_acc.buf_max = maxf(_acc.buf_max, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED))
		_acc.vid_max = maxf(_acc.vid_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))


const IMAGE_FORMATS := {0: "L8", 1: "LA8", 2: "R8", 3: "RG8", 4: "RGB8", 5: "RGBA8", 6: "RGBA4444", 7: "RGB565",
	17: "DXT1", 18: "DXT3", 19: "DXT5", 20: "RGTC_R", 21: "RGTC_RG", 22: "BPTC_RGBA", 25: "ETC",
	30: "ETC2_RGB8", 31: "ETC2_RGBA8", 32: "ETC2_RGB8A1", 35: "ASTC_4x4", 37: "ASTC_8x8"}


## The format each sample texture has on the GPU here (read back from the
## driver), with its size in bytes there (all mip levels).
func _texture_formats() -> Array:
	var out := []
	for p in ["res://assets/models/animal_poison_dart_frog_0.webp", "res://assets/models/scene_palm_0.webp",
			"res://assets/models/scene_palm_1.webp", "res://assets/world/globe_map.png", "res://assets/world/earth/earth.jpg",
			"res://assets/world/monarch_wing.png"]:
		if not ResourceLoader.exists(p):
			continue
		var t: Texture2D = load(p)
		var img := t.get_image()
		var e := {"path": p, "w": t.get_width(), "h": t.get_height()}
		if img != null:
			e.gpu_format = IMAGE_FORMATS.get(img.get_format(), str(img.get_format()))
			e.mipmaps = img.has_mipmaps()
			e.gpu_bytes = img.get_data_size()
		out.append(e)
	return out


## Each model's meshes as the renderer holds them.
func _mesh_scan() -> Array:
	var out := []
	for f in DirAccess.get_files_at("res://assets/models"):
		if not f.ends_with(".glb"):
			continue
		var ps: PackedScene = load("res://assets/models/" + f)
		if ps == null:
			continue
		var inst := ps.instantiate()
		var e := {"model": f, "surfaces": 0, "vertices": 0, "indices": 0, "triangles": 0, "lods": [], "compressed": true,
			"vertex_bytes": 0, "attribute_bytes": 0, "index_bytes": 0, "lod_index_bytes": 0, "shadow_mesh": false, "textures": []}
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			if mesh == null:
				continue
			if mesh is ArrayMesh and (mesh as ArrayMesh).shadow_mesh != null:
				e.shadow_mesh = true
			for s in mesh.get_surface_count():
				var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), s)
				e.surfaces += 1
				var vc := int(d.get("vertex_count", 0))
				var ic := int(d.get("index_count", 0))
				e.vertices += vc
				e.indices += ic
				e.triangles += ic / 3
				e.vertex_bytes += (d.get("vertex_data", PackedByteArray()) as PackedByteArray).size()
				e.attribute_bytes += (d.get("attribute_data", PackedByteArray()) as PackedByteArray).size()
				var ib: PackedByteArray = d.get("index_data", PackedByteArray())
				e.index_bytes += ib.size()
				var per := float(ib.size()) / maxf(1.0, float(ic))
				if (int(d.get("format", 0)) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) == 0:
					e.compressed = false
				for l in d.get("lods", []):
					var lb: PackedByteArray = l.get("index_data", PackedByteArray())
					e.lod_index_bytes += lb.size()
					e.lods.append(int(lb.size() / maxf(1.0, per) / 3.0))
				var mat := mesh.surface_get_material(s)
				if mat is BaseMaterial3D:
					for slot in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ROUGHNESS, BaseMaterial3D.TEXTURE_METALLIC]:
						var tx: Texture2D = (mat as BaseMaterial3D).get_texture(slot)
						if tx != null:
							e.textures.append("%s %dx%d" % [tx.resource_path.get_file(), tx.get_width(), tx.get_height()])
		inst.free()
		out.append(e)
	return out

extends Node3D
## Contact sheet of the animals' steps (content/walk.json): each walking
## animal side on, at eight moments of one stride, so the gait can be
## checked frame by frame (planted feet should line up down each column of
## ground marks).
##   xvfb-run godot --path . --rendering-driver opengl3 res://tools/walk_sheet.tscn -- --no-boot --out=/tmp/walk.png [--only=elephant_herd,wild_boar] [--frames=8] [--2d]
## --2d draws the bird's-eye painters instead (the same steps, from above);
## --monarch draws monarch butterflies at different moments of a wing beat.

class Paint2D extends Node2D:
	var hz := {}
	var len_px := 100.0
	var tile := 64.0
	var walk := 0.0

	func _draw() -> void:
		Draw.begin_batch(self)
		HazardPainter.draw_entity(self, hz, len_px, tile, {"dir": 1, "t": 0.0, "speed": 1.0, "walk": walk})
		Draw.end_batch(self)


const DEFAULT := ["elephant_herd", "gaur_herd", "peccary_herd", "dhole_pack", "cassowary_charge", "kangaroo_mob",
	"water_monitor", "red_soldier_ants", "land_crab_march", "caiman_back"]


func _ready() -> void:
	var out := "user://walk.png"
	var only: Array = DEFAULT
	var frames := 8
	var cell := Vector2i(180, 150)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--cell="):
			var wh := a.substr(7).split("x")
			cell = Vector2i(int(wh[0]), int(wh[1]))
	Draw.detail = 2
	if OS.get_cmdline_user_args().has("--monarch"):
		await _sheet_monarch(out, frames, cell)
		return
	if OS.get_cmdline_user_args().has("--2d"):
		await _sheet_2d(out, only, frames, cell)
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(cell.x * frames, cell.y * only.size())
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfe8d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 0.85)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 0.95
	root.add_child(sun)
	# one orthographic camera over the whole grid: columns are moments,
	# rows are animals, each animal scaled to fill its cell
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(only.size()) * 1.25
	cam.position = Vector3(float(frames) * 1.5 * 0.5, 1.15 - float(only.size()) * 1.25 * 0.5, 10)
	root.add_child(cam)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color("8a7a5a")
	var mark_mat := StandardMaterial3D.new()
	mark_mat.albedo_color = Color("3a3020")
	for r in only.size():
		var hid := String(only[r])
		var hz := Content.hazard(hid)
		var painter := String(hz.get("art", {}).get("painter", ""))
		var md := Models3D.model_def(hid, painter)
		if md.is_empty():
			push_warning("no model for " + hid)
			continue
		var g := Walk3D.gait_for(hid, painter)
		# as big as fits the cell: 1.3 long, or less for tall animals
		var rig := Walk3D.rig_for(String(md.model))
		var size := minf(1.3, 0.95 / maxf(0.1, float(rig.get("height", 0.7))))
		var stride := float(g.get("stride", 0.6)) * size
		for c in frames:
			var holder := Node3D.new()
			var mdl := Models3D.creature(md, size)
			holder.add_child(mdl)
			var steps := Walk3D.setup(mdl, md, hid, painter, size)
			var x0 := float(c) * 1.5
			var y0 := -float(r) * 1.25
			holder.position = Vector3(x0 + 0.75 - size * 0.5 + 0.0, y0, 0)
			mdl.position.x = size * 0.5
			mdl.position.y = -float(md.get("sink", 0.0))
			# turned a little toward the camera so all four legs show
			holder.rotation_degrees.y = -12.0
			root.add_child(holder)
			if not steps.is_empty():
				# moment c of one stride; the body has walked that far
				Walk3D.pose(steps, stride * float(c) / float(frames), 0.0)
			var gr := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.45, 0.02, 0.6)
			gr.mesh = bm
			gr.material_override = ground_mat
			gr.position = Vector3(x0 + 0.75, y0 - 0.012, 0)
			root.add_child(gr)
		var lab := Label3D.new()
		lab.text = hid + "  (" + String(g.get("name", "no steps")) + ")"
		lab.font_size = 40
		lab.pixel_size = 0.004
		lab.modulate = Color.BLACK
		lab.position = Vector3(0.05, -float(r) * 1.25 + 0.95, 0.5)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		root.add_child(lab)
	for f in 6:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()


func _sheet_2d(out: String, only: Array, frames: int, cell: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(cell.x * frames, cell.y * only.size())
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("6a9a4a")
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var T := cell.y * 0.55
	for r in only.size():
		var hid := String(only[r])
		var hz := Content.hazard(hid)
		var g := Walk3D.gait_for(hid, String(hz.get("art", {}).get("painter", "")))
		var len_t := float(hz.get("length", [1.0, 1.0])[0]) if hz.get("length") is Array else float(hz.get("length", 1.0))
		len_t = clampf(len_t, 0.5, 2.0)
		var len_px := minf(T * len_t, cell.x * 0.8)
		for c in frames:
			var n := Paint2D.new()
			n.hz = hz
			n.len_px = len_px
			n.tile = T
			n.walk = float(c) / float(frames) if not g.is_empty() else -1.0
			# the body moves on by the share of a stride walked, so a planted
			# foot stays at the same spot in every cell
			var adv := float(g.get("stride", 0.0)) * len_px * float(c) / float(frames)
			n.position = Vector2(c * cell.x + (cell.x - len_px) * 0.5 - float(g.get("stride", 0.0)) * len_px * 0.5 + adv, r * cell.y + cell.y * 0.55)
			vp.add_child(n)
			# a ground mark every stride/8 so planted feet can be checked
			var mk := ColorRect.new()
			mk.color = Color(0, 0, 0, 0.25)
			mk.size = Vector2(cell.x, 1)
			mk.position = Vector2(c * cell.x, r * cell.y + cell.y - 2)
			vp.add_child(mk)
		var lab := Label.new()
		lab.text = hid
		lab.position = Vector2(4, r * cell.y + 2)
		lab.add_theme_color_override("font_color", Color.BLACK)
		vp.add_child(lab)
	for f in 4:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()


func _sheet_monarch(out: String, frames: int, cell: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(cell.x * frames, cell.y * 3)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("4a7a3a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.8)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.5
	cam.position = Vector3(float(frames) * 0.5 * 0.5, 0.0, 3.0)
	root.add_child(cam)
	for r in 2:
		for c in frames:
			var m := MeshInstance3D.new()
			m.mesh = Monarch3D.mesh(0.34)
			m.material_override = Monarch3D.material()
			m.set_instance_shader_parameter("flap_seed", TAU * float(c) / float(frames) - 1.2)
			# top row from above and in front, bottom row side on
			m.position = Vector3(c * 0.5 + 0.25, 0.5 - r * 0.5, 0)
			m.rotation = Vector3(deg_to_rad(65) if r == 0 else deg_to_rad(10), deg_to_rad(180) if r == 0 else deg_to_rad(90), 0)
			root.add_child(m)
	# third row: the other jungles' own butterflies in the same style
	var kinds := ["morpho", "swallowtail", "birdwing", "glasswing", "owl_butterfly"]
	Monarch3D._american = false
	for c in mini(frames, kinds.size() + 1):
		var m2 := MeshInstance3D.new()
		m2.mesh = Monarch3D.mesh(0.34)
		m2.material_override = Monarch3D.material()
		m2.set_instance_shader_parameter("flap_seed", 2.0)
		if c < kinds.size():
			var cols: Array = Scenery3D.FAUNA[kinds[c]].colors
			Monarch3D.paint(m2, Color(String(cols[0])), Color(String(cols[1])))
		else:
			# a trail butterfly in its jungle's colour (Congo)
			var cc := Color("#f0c030")
			Monarch3D.paint(m2, cc, cc.darkened(0.75))
		m2.position = Vector3(c * 0.5 + 0.25, -0.5, 0)
		m2.rotation = Vector3(deg_to_rad(65), deg_to_rad(180), 0)
		root.add_child(m2)
	Monarch3D._american = true
	for f in 6:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()

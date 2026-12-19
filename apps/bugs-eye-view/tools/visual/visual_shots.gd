extends TestBase
## Screenshots of the key screens for visual regression tests and
## before/after comparisons (upgrade step 6 and 9). Needs a display (xvfb).
##   xvfb-run -a godot --path . --resolution 1280x720 res://tools/visual/visual_shots.tscn -- --out=DIR
## Args: --out=DIR  --shots=menu,settings_top,settings_privacy,kitchen
##       --quality=medium  --text=1.0 (text size)  --all-bugs  --no-mud (clean bugs)

var out := ""
var shots: PackedStringArray = ["menu", "settings_top", "settings_privacy", "kitchen"]
var quality := "medium"
var text_size := "1.0"
var all_bugs := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--shots="):
			shots = a.substr(8).split(",")
		elif a.begins_with("--quality="):
			quality = a.substr(10)
		elif a.begins_with("--text="):
			text_size = a.substr(7)
		elif a == "--all-bugs":
			all_bugs = true
		elif a == "--no-mud":
			GameManager.bug_mud_enabled = false
	DirAccess.make_dir_recursive_absolute(out)
	GameManager.guides_enabled = false
	GameManager.auto_quality_enabled = false
	SaveSystem.save_path = "user://visual_save.json"
	SaveSystem.data = SaveSystem.default_data()
	SaveSystem.set_setting("quality", quality)
	SaveSystem.set_setting("text_size", text_size)
	SaveSystem.set_setting("crash_reports", "off")
	if all_bugs:
		for id in GameManager.BUG_IDS:
			SaveSystem.unlock_bug(id)
	for s in shots:
		await call("_shot_" + s)
	get_tree().quit()


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out.path_join(shot + ".png"))
	print("VISUAL ", shot, " ", img.get_width(), "x", img.get_height())


func _scene(path: String) -> Node:
	var n := (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(n)
	await frames(20)
	return n


func _shot_menu() -> void:
	var n: Node = await _scene("res://scenes/ui/main_menu.tscn")
	await _save("menu")
	n.queue_free()
	await frames(2)


func _shot_settings_top() -> void:
	var n: Node = await _scene("res://scenes/ui/settings_menu.tscn")
	await _save("settings_top")
	n.queue_free()
	await frames(2)


func _shot_settings_privacy() -> void:
	var n: Node = await _scene("res://scenes/ui/settings_menu.tscn")
	var sc := n.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	sc.scroll_vertical = 100000
	await frames(4)
	await _save("settings_privacy")
	n.queue_free()
	await frames(2)


func _shot_kitchen() -> void:
	var lv := await load_level(&"kitchen", &"cockroach")
	face(lv, 0.4)
	await frames(45)
	lv.player.invuln = 0.0  # (invulnerability makes the bug blink)
	lv.player.visual.visible = true
	await _save("kitchen")
	await unload(lv)


## A room from behind the bug or through its eyes (realism comparisons).
func _room_shot(room: StringName, bug: StringName, fp: bool, yaw: float, shot: String) -> void:
	var lv := await load_level(room, bug)
	if fp and lv.camera:
		lv.camera.set_first_person(true)
	face(lv, yaw)
	await frames(45)
	lv.player.invuln = 0.0
	lv.player.visual.visible = true
	await _save(shot)
	if fp and lv.camera:
		lv.camera.set_first_person(false)
	await unload(lv)


func _shot_kitchen_fp() -> void:
	await _room_shot(&"kitchen", &"cockroach", true, 0.4, "kitchen_fp")


## Every bug's own first-person view (lens and antennae), in the kitchen;
## "fp_sense" adds the cockroach sensing and the stink bug in its cloud.
func _shot_fp_all() -> void:
	for id in GameManager.BUG_IDS:
		await _room_shot(&"kitchen", StringName(id), true, 0.4, "fp_" + id)


func _shot_fp_sense() -> void:
	for id in [&"cockroach", &"stink_bug"]:
		var lv := await load_level(&"kitchen", id)
		lv.camera.set_first_person(true)
		face(lv, 0.4)
		await frames(10)
		if id == &"stink_bug":
			(lv.player as StinkBug).release_stink()
		else:
			lv.player.sense_active = true
		await frames(60)
		lv.player.invuln = 0.0
		await _save("fp_sense_" + id)
		lv.camera.set_first_person(false)
		await unload(lv)


func _shot_living() -> void:
	await _room_shot(&"living_room", &"cockroach", false, 0.9, "living")


func _shot_living_fp() -> void:
	await _room_shot(&"living_room", &"cockroach", true, 0.9, "living_fp")


func _shot_backyard() -> void:
	await _room_shot(&"backyard", &"cockroach", false, 0.3, "backyard")


func _shot_backyard_fp() -> void:
	await _room_shot(&"backyard", &"cockroach", true, 0.3, "backyard_fp")


## A wide view of a room from a fixed spot (lighting, sunbeams, sky).
func _wide(room: StringName, from: Vector3, to: Vector3, shot: String) -> void:
	var lv := await load_level(room, &"cockroach")
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 900.0
	lv.add_child(cam)
	cam.look_at_from_position(from, to, Vector3.UP)
	cam.make_current()
	await frames(45)
	await _save(shot)
	await unload(lv)


func _shot_kitchen_wide() -> void:
	await _wide(&"kitchen", Vector3(70, 30, 60), Vector3(-30, 12, -10), "kitchen_wide")


func _shot_living_wide() -> void:
	await _wide(&"living_room", Vector3(-40, 30, 50), Vector3(80, 15, 0), "living_wide")


func _shot_backyard_wide() -> void:
	await _wide(&"backyard", Vector3(0, 12, 60), Vector3(0, 18, -40), "backyard_wide")


## Every bug close up on the kitchen floor (shell detail, mud): bug_<id>.png.
func _shot_bugs_close() -> void:
	for id in GameManager.BUG_IDS:
		var lv := await load_level(&"kitchen", StringName(id))
		face(lv, 0.4)
		await frames(30)
		lv.player.invuln = 0.0
		lv.player.visual.visible = true
		var b := lv.player.visual.global_basis
		var fwd := -b.z.normalized()
		var right := b.x.normalized()
		var at := lv.player.global_position + Vector3.UP * 0.35
		var cam := Camera3D.new()
		cam.fov = 38.0
		lv.add_child(cam)
		cam.look_at_from_position(at + fwd * 2.6 + right * 2.2 + Vector3.UP * 1.9, at, Vector3.UP)
		cam.make_current()
		await frames(15)
		await _save("bug_" + String(id))
		await unload(lv)


## The gardener lobs trash at the bug across the lawn: caught mid-float,
## seen from the side (trash_lob.png).
func _shot_trash_lob() -> void:
	var lv := await load_level(&"backyard", &"cockroach")
	HouseClock.set_hour(10.0)
	var g: Human = null
	for n in get_tree().get_nodes_in_group(Phys.GROUP_HUMAN):
		if lv.is_ancestor_of(n) and String((n as Node).name).begins_with("Gardener"):
			g = n
	for n in get_tree().get_nodes_in_group(Phys.GROUP_PET):
		if lv.is_ancestor_of(n):
			(n as Node3D).global_position = Vector3(90, 0.5, 90)
			(n as Node).process_mode = Node.PROCESS_MODE_DISABLED
	g.force_present(true)
	g.end_activity()
	var home := Vector3(6, 0, 15)
	var space := g.get_world_3d().direct_space_state
	var dir := Vector3.ZERO
	var spot := Vector3.ZERO
	for k in 24:
		var d := Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0))
		var at := home + d * 45.0
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 20.0, Phys.WORLD))
		if down.is_empty() or (down.position as Vector3).y > 2.0:
			continue
		var eye := home + Vector3.UP * 70.0
		var gp: Vector3 = down.position
		# Clear from their eyes to the bug, and from the bug's height to them
		# (so the camera behind the bug sees them too).
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, gp + Vector3.UP * 0.5, Phys.WORLD)).is_empty() \
				and space.intersect_ray(PhysicsRayQueryParameters3D.create(gp + Vector3.UP * 4.0 - d * 8.0, home + Vector3.UP * 40.0, Phys.WORLD)).is_empty():
			dir = d
			spot = gp
			break
	var yaw := atan2(-dir.x, -dir.z)
	g.route = PackedVector3Array()
	g.global_position = home
	g._body_pos = home
	g.rotation.y = yaw
	g._plant_feet(home, yaw)
	g.reset_physics_interpolation()
	var p := lv.player
	p.invuln = 1000.0
	p.teleport_to(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.2))
	face(lv, atan2(-dir.x, -dir.z))
	await frames(20)
	g._attack_cd = 999.0
	g._throw_cd = 999.0
	g._lob_cd = 0.0
	var lob: ThrownObject = null
	for i in 400:
		await get_tree().physics_frame
		g.alert.force(AlertState.SUSPICIOUS, p.global_position)
		if lob == null:
			for c in lv.get_children():
				if c is ThrownObject and (c as ThrownObject).lob:
					lob = c
		if lob and lob._phase == ThrownObject.FLY and lob._t > lob.lob_time * (ThrownObject.LOB_RISE + 0.08):
			break
	lv.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.visual.visible = true
	# Just the scene (no HUD) for these two.
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 900.0
	lv.add_child(cam)
	var mid := (home + spot) * 0.5
	var side := dir.cross(Vector3.UP).normalized()
	var look := (lob.global_position if lob else mid + Vector3.UP * 26.0).lerp(mid + Vector3.UP * 20.0, 0.4)
	var from := look + side * 90.0 + Vector3.UP * 6.0
	for sgn: float in [1.0, -1.0]:
		var c := look + side * 90.0 * sgn + Vector3.UP * 6.0
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(c, look, Phys.WORLD)).is_empty():
			from = c
			break
	cam.look_at_from_position(from, look, Vector3.UP)
	cam.make_current()
	await _save("trash_lob")
	lv.process_mode = Node.PROCESS_MODE_INHERIT
	await unload(lv)


## Close-ups of the Dec 19 household things (props_*.png), no HUD.
func _shot_props() -> void:
	var views := [
		[&"kitchen", "props_kitchen", Vector3(-12, 32.6, 15.5), Vector3(10, 7, 14)],
		[&"living_room", "props_bowling", Vector3(36, 1.5, -36), Vector3(-14, 8, 16)],
		[&"living_room", "props_coffee_table", Vector3(-14, 17.5, -14), Vector3(4, 8, 15)],
		[&"backyard", "props_cairn", Vector3(24.5, 1.5, -50), Vector3(-10, 6, 13)],
	]
	for v in views:
		var lv := await load_level(v[0], &"cockroach")
		HouseClock.set_hour(10.0)
		lv.player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(200, 2, 200)))
		for t in PerceptionSystem.threats:
			if lv.is_ancestor_of(t):
				t.process_mode = Node.PROCESS_MODE_DISABLED
				t.visible = false
		var cam := Camera3D.new()
		cam.fov = 50.0
		cam.far = 900.0
		lv.add_child(cam)
		var at: Vector3 = v[2]
		cam.look_at_from_position(at + (v[3] as Vector3), at, Vector3.UP)
		cam.make_current()
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		await frames(30)
		await _save(String(v[1]))
		await unload(lv)


func _shot_kitchen_beam() -> void:
	await _wide(&"kitchen", Vector3(30, 22, 45), Vector3(-40, 14, -5), "kitchen_beam")

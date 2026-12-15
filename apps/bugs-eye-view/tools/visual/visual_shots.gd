extends TestBase
## Screenshots of the key screens for visual regression tests and
## before/after comparisons (upgrade step 6 and 9). Needs a display (xvfb).
##   xvfb-run -a godot --path . --resolution 1280x720 res://tools/visual/visual_shots.tscn -- --out=DIR
## Args: --out=DIR  --shots=menu,settings_top,settings_privacy,kitchen
##       --quality=medium  --text=1.0 (text size)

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


func _shot_kitchen_beam() -> void:
	await _wide(&"kitchen", Vector3(30, 22, 45), Vector3(-40, 14, -5), "kitchen_beam")

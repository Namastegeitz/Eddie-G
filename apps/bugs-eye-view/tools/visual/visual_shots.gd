extends TestBase
## Screenshots of the key screens for visual regression tests and
## before/after comparisons (upgrade step 6 and 9). Needs a display (xvfb).
##   xvfb-run -a godot --path . --resolution 1280x720 res://tools/visual/visual_shots.tscn -- --out=DIR
## Args: --out=DIR  --shots=menu,settings_top,settings_privacy,kitchen
##       --quality=medium  --text=1.0 (text size)  --all-bugs  --no-mud (clean bugs)
##       --creatures=off (run-4 creature flags off: the "before" bodies)

var out := ""
var shots: PackedStringArray = ["menu", "settings_top", "settings_privacy", "kitchen"]
var quality := "medium"
var text_size := "1.0"
var all_bugs := false
## Run 4: which bugs the creature shots (gait, signature, creature_close) show.
var creature_bugs: PackedStringArray = ["cockroach"]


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
		elif a.begins_with("--bugs="):
			creature_bugs = a.substr(7).split(",")
		elif a.begins_with("--pets="):
			creature_pets = a.substr(7).split(",")
		elif a == "--all-bugs":
			all_bugs = true
		elif a == "--no-mud":
			GameManager.bug_mud_enabled = false
		elif a == "--creatures=off":
			BugRig.motor_v2 = false
			Pet.motor_v2 = false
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


# --- Run 4: living creatures -------------------------------------------------------

## A camera beside the bug that follows it along (world offset, no swing).
func _side_cam(lv: Level, offset: Vector3, fov: float = 30.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.set_meta(&"offset", offset)
	lv.add_child(cam)
	cam.make_current()
	_follow(cam, lv.player)
	return cam


func _follow(cam: Camera3D, p: BugBase) -> void:
	var at := p.get_global_transform_interpolated().origin + Vector3(0, 0.05, 0)
	cam.look_at_from_position(at + (cam.get_meta(&"offset") as Vector3), at, Vector3.UP)


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Frames side by side in rows of `cols`, each cropped to the middle.
func _save_sheet(imgs: Array[Image], cols: int, crop: Vector2i, shot: String) -> void:
	var rows := ceili(float(imgs.size()) / cols)
	var sheet := Image.create(crop.x * cols, crop.y * rows, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im := imgs[i]
		var src := Rect2i((im.get_width() - crop.x) >> 1, (im.get_height() - crop.y) >> 1, crop.x, crop.y)
		var at := Vector2i((i % cols) * crop.x, floori(float(i) / cols) * crop.y)
		sheet.blit_rect(im, src, at)
		# A thin dark gutter between frames.
		sheet.fill_rect(Rect2i(at.x, at.y, 2, crop.y), Color(0.1, 0.1, 0.1))
	sheet.save_png(out.path_join(shot + ".png"))
	print("VISUAL ", shot, " ", sheet.get_width(), "x", sheet.get_height())


## Open kitchen floor, the bug facing along -X (the camera sees its left side).
func _creature_stage(bug: StringName) -> Level:
	var lv := await load_level(&"kitchen", bug)
	HouseClock.set_hour(13.5)
	lv.player.invuln = 1000.0
	# Nobody hunts it during a portrait.
	for t in get_tree().get_nodes_in_group(Phys.GROUP_THREAT):
		if lv.is_ancestor_of(t):
			t.process_mode = Node.PROCESS_MODE_DISABLED
	lv.player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(40, 0.8, 30)))
	face(lv, PI * 0.5)
	await frames(30)
	lv.player.invuln = 0.0
	lv.player.visual.visible = true
	return lv


## Gait contact sheet: one walking stride in 8 frames (slowed), then the
## run (rear-leg sprint) and the creep wave (gait_cockroach.png).
func _shot_gait() -> void:
	for b in creature_bugs:
		await _gait_of(StringName(b))


func _gait_of(bug: StringName) -> void:
	var lv := await _creature_stage(bug)
	var p := lv.player
	var cam := _side_cam(lv, Vector3(0, 1.0, 5.2), 30.0)
	var imgs: Array[Image] = []
	for mode in ["walk", "run", "creep"]:
		p.teleport_to(Transform3D(Basis.IDENTITY, Vector3(40, 0.8, 30)))
		await frames(10)
		InputRouter.set_touch_move(Vector2(0, 0.3 if mode == "creep" else 1.0))
		InputRouter.set_touch_action(&"dodge", mode == "run")
		for i in (14 if mode == "walk" else (16 if mode == "run" else 40)):
			await get_tree().process_frame
			_follow(cam, p)
		Engine.time_scale = 0.125 if mode != "creep" else 0.5
		var n := 8 if mode == "walk" else 4
		for i in n:
			for k in 2:
				await get_tree().process_frame
				_follow(cam, p)
			imgs.append(await _grab())
		Engine.time_scale = 1.0
		InputRouter.set_touch_move(Vector2.ZERO)
		InputRouter.set_touch_action(&"dodge", false)
	_save_sheet(imgs, 4, Vector2i(640, 330), "gait_" + bug)
	cam.queue_free()
	await unload(lv)


## The signature move, the Squeeze: flat, legs splayed and rippling as it
## slips forward (signature_cockroach.png), 4 frames, plus a startle flinch.
func _shot_signature() -> void:
	for b in creature_bugs:
		if b == "cockroach":
			await _sig_cockroach()
		else:
			await _sig_of(StringName(b))


## Captures `at` frame numbers (counted from now) while `drive` runs each
## frame (frame index in); the camera follows.
func _capture(cam: Camera3D, p: BugBase, at: Array, drive: Callable = Callable()) -> Array[Image]:
	var imgs: Array[Image] = []
	var done := 0
	for f: int in at:
		while done < f:
			if drive.is_valid():
				drive.call(done)
			await get_tree().process_frame
			_follow(cam, p)
			done += 1
		imgs.append(await _grab())
	return imgs


## Each bug's signature move (signature_<bug>.png): 8 frames.
func _sig_of(bug: StringName) -> void:
	var lv := await _creature_stage(bug)
	var p := lv.player
	var rig := p.get_node("Rig") as BugRig
	var cam := _side_cam(lv, Vector3(-2.6, 1.4, 4.0), 30.0)
	var imgs: Array[Image] = []
	await frames(30)
	match bug:
		&"ant":
			# The recruit drum (Decoys): gaster down, antennae drumming.
			InputRouter.set_touch_action(&"secondary", true)
			imgs = await _capture(cam, p, [3, 10, 18, 26, 34, 44, 60, 90], func(i: int) -> void:
				if i == 2:
					InputRouter.set_touch_action(&"secondary", false))
		&"stink_bug":
			# The stink stance (Stink): crouch, stilts, rear up, shudder.
			InputRouter.set_touch_action(&"primary", true)
			imgs = await _capture(cam, p, [2, 7, 12, 18, 26, 40, 62, 100], func(i: int) -> void:
				if i == 2:
					InputRouter.set_touch_action(&"primary", false))
		&"ladybug":
			# Shell up (the full tuck), then a hop and a flutter, then the
			# wing tidy on landing.
			imgs = await _capture(cam, p, [6, 24, 44, 66, 74, 84, 100, 150], func(i: int) -> void:
				InputRouter.set_touch_action(&"primary", i < 40)
				InputRouter.set_touch_action(&"jump", i >= 56 and i < 110))
		&"cricket":
			# Charge (the coil), the kick and the flight, then a chirp.
			imgs = await _capture(cam, p, [10, 40, 63, 68, 76, 92, 170, 182], func(i: int) -> void:
				InputRouter.set_touch_action(&"jump", i < 60)
				InputRouter.set_touch_action(&"primary", i >= 165 and i < 168))
		&"spider":
			# Ripple listen (sense held): low, wide, front legs up, hovering.
			imgs = await _capture(cam, p, [4, 14, 26, 40, 60, 80, 100, 150], func(i: int) -> void:
				InputRouter.set_touch_action(&"sense", i == 1))
		&"fly":
			# The hand-rub (front feet, eyes, then wings), then take-off.
			rig._start_act("rub", 2.8)
			imgs = await _capture(cam, p, [8, 30, 60, 100, 130, 160, 186, 200], func(i: int) -> void:
				InputRouter.set_touch_action(&"jump", i >= 178 and i < 200))
		&"firefly":
			# Take off (the lantern lights), flash (it flares), land (dark).
			imgs = await _capture(cam, p, [4, 20, 40, 52, 58, 70, 100, 190], func(i: int) -> void:
				InputRouter.set_touch_action(&"jump", i < 44)
				InputRouter.set_touch_action(&"sense", i == 50))
	_save_sheet(imgs, 4, Vector2i(640, 330), "signature_" + bug)
	cam.queue_free()
	await unload(lv)
	if rig == null:
		return


func _sig_cockroach() -> void:
	var lv := await _creature_stage(&"cockroach")
	var p := lv.player
	var cam := _side_cam(lv, Vector3(-2.6, 1.4, 4.0), 30.0)
	var imgs: Array[Image] = []
	InputRouter.set_touch_action(&"secondary", true)
	InputRouter.set_touch_move(Vector2(0, 1.0))
	for i in 50:
		await get_tree().process_frame
		_follow(cam, p)
	Engine.time_scale = 0.25
	for i in 4:
		for k in 9:
			await get_tree().process_frame
			_follow(cam, p)
		imgs.append(await _grab())
	Engine.time_scale = 1.0
	InputRouter.set_touch_action(&"secondary", false)
	InputRouter.set_touch_move(Vector2.ZERO)
	for i in 60:
		await get_tree().process_frame
		_follow(cam, p)
	var rig := p.get_node("Rig") as BugRig
	rig.flinch()
	var done := 0
	for at in [2, 5, 9, 16]:
		while done < at:
			await get_tree().process_frame
			done += 1
		imgs.append(await _grab())
	_save_sheet(imgs, 4, Vector2i(640, 330), "signature_cockroach")
	cam.queue_free()
	await unload(lv)


## Close-ups, old body against new: standing (three-quarter, from the front)
## and mid-stride from the side (creature_cockroach_v1/v2.png).
func _shot_creature_close() -> void:
	for b in creature_bugs:
		await _close_of(StringName(b))


func _close_of(bug: StringName) -> void:
	for v2 in [false, true]:
		BugRig.motor_v2 = v2
		var lv := await _creature_stage(bug)
		var p := lv.player
		await frames(40)
		var imgs: Array[Image] = []
		var cam := _side_cam(lv, Vector3(-2.6, 1.6, -2.4), 30.0)
		for k in 3:
			await get_tree().process_frame
		imgs.append(await _grab())
		cam.set_meta(&"offset", Vector3(1.9, 2.4, 0.9))
		_follow(cam, p)
		await get_tree().process_frame
		imgs.append(await _grab())
		# From straight above (head to the left): antennae, legs, silhouette.
		cam.set_meta(&"offset", Vector3(0.0, 4.2, 0.7))
		_follow(cam, p)
		await get_tree().process_frame
		imgs.append(await _grab())
		cam.set_meta(&"offset", Vector3(0, 0.5, 3.4))
		InputRouter.set_touch_move(Vector2(0, 1))
		for i in 30:
			await get_tree().process_frame
			_follow(cam, p)
		Engine.time_scale = 0.1
		for k in 2:
			await get_tree().process_frame
			_follow(cam, p)
		imgs.append(await _grab())
		Engine.time_scale = 1.0
		InputRouter.set_touch_move(Vector2.ZERO)
		_save_sheet(imgs, 4, Vector2i(640, 560), "creature_%s_%s" % [bug, "v2" if v2 else "v1"])
		cam.queue_free()
		await unload(lv)
	BugRig.motor_v2 = true


# --- Run 4, phase 3: the cat, the dog and the puppy --------------------------------

## Which pets the pet shots show (--pets=cat,dog,puppy).
var creature_pets: PackedStringArray = ["cat", "dog", "puppy"]
## Where the pet shots start (outside the room, heading -X).
const PET_LANE := Vector3(-110, 0, 0)
## The pet being walked by hand (AI off): forward speed (u/s), turn (rad/s).
var _walk_pet: Pet = null
var _walk_speed := 0.0
var _walk_turn := 0.0


func _pet_tick() -> void:
	var pet := _walk_pet
	if pet == null or not is_instance_valid(pet):
		return
	var dt := get_physics_process_delta_time()
	pet.rotation.y += _walk_turn * dt
	var v := -pet.global_transform.basis.z * _walk_speed
	pet.velocity = v
	pet.global_position += v * dt


## The pet's room with everything else asleep; the pet walked by hand on
## open floor, posed every frame.
func _pet_stage(kind: String) -> Pet:
	var room: StringName = &"kitchen" if kind == "puppy" else &"living_room"
	var lv := await load_level(room, &"cockroach")
	HouseClock.set_hour(13.5)
	lv.player.invuln = 1000.0
	lv.player.teleport_to(Transform3D(Basis.IDENTITY, Vector3(-120, 0.8, -120)))
	var pet: Pet = null
	for t in get_tree().get_nodes_in_group(Phys.GROUP_THREAT):
		if not lv.is_ancestor_of(t):
			continue
		if t is Pet and (t as Pet).scene_file_path.get_file().get_basename() == kind and pet == null:
			pet = t
		else:
			t.process_mode = Node.PROCESS_MODE_DISABLED
	for c in lv.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	await frames(30)
	pet.set_physics_process(false)
	pet.velocity = Vector3.ZERO
	# A clear lane outside the room's -X wall, on a plain floor of its own,
	# so the camera can stand well back.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.46, 0.42, 0.38)
	gm.roughness = 0.9
	plane.material = gm
	ground.mesh = plane
	ground.position = Vector3(-380, 0.0, 0)
	lv.add_child(ground)
	pet.global_position = PET_LANE
	pet.rotation = Vector3(0, PI * 0.5, 0)
	pet.reset_physics_interpolation()
	pet.mood = Pet.Mood.CALM
	pet.sleeping = false
	pet.idle_act = &""
	if pet._icon:
		pet._icon.visible = false
	if pet._rig:
		pet._rig.lod = false
	_walk_pet = pet
	if not get_tree().physics_frame.is_connected(_pet_tick):
		get_tree().physics_frame.connect(_pet_tick)
	await frames(20)
	return pet


func _pet_cam(pet: Pet, offset: Vector3, fov: float = 30.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 2000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.set_meta(&"offset", offset)
	pet.get_parent().add_child(cam)
	cam.make_current()
	_pet_follow(cam, pet)
	return cam


func _pet_follow(cam: Camera3D, pet: Pet) -> void:
	var size := float({"cat": 1.0, "dog": 1.4, "puppy": 0.8}.get(pet.scene_file_path.get_file().get_basename(), 1.0))
	size *= pet.scale.x
	var at := pet.get_global_transform_interpolated().origin + (cam.get_meta(&"aim", Vector3(0, 4.2, 0)) as Vector3) * size
	cam.look_at_from_position(at + (cam.get_meta(&"offset") as Vector3) * size, at, Vector3.UP)


func _pet_unstage(pet: Pet, cam: Camera3D) -> void:
	_walk_pet = null
	_walk_speed = 0.0
	_walk_turn = 0.0
	if cam:
		cam.queue_free()
	var lv := pet.get_parent()
	while lv != null and not lv is Level:
		lv = lv.get_parent()
	await unload(lv as Level)


## Gait contact sheet (pet_gait_<pet>.png): a four-beat walk, a trot and a
## bound, six frames each spread evenly over one stride, side on.
func _shot_pet_gait() -> void:
	for kind in creature_pets:
		var pet := await _pet_stage(kind)
		var rig := pet._rig
		var cam := _pet_cam(pet, Vector3(0, 0.8, 80.0), 30.0)
		var imgs: Array[Image] = []
		for speed: float in [pet.config.patrol_speed * 0.8, pet.config.search_speed * 1.05, pet.config.chase_speed]:
			pet.global_position = PET_LANE
			pet.reset_physics_interpolation()
			rig._plant_all()
			_walk_speed = speed
			for i in 90:
				await get_tree().process_frame
				_pet_follow(cam, pet)
			var start := ceilf(rig.phase)
			for n in 6:
				while rig.phase < start + n / 6.0:
					await get_tree().process_frame
					_pet_follow(cam, pet)
				imgs.append(await _grab())
		_save_sheet(imgs, 6, Vector2i(420, 300), "pet_gait_" + kind)
		await _pet_unstage(pet, cam)


## Each pet's own move (pet_signature_<pet>.png), 8 frames: the cat stalking,
## wiggling and pouncing; the dog shaking off; the puppy overshooting a turn
## and tripping over its feet.
func _shot_pet_signature() -> void:
	for kind in creature_pets:
		var pet := await _pet_stage(kind)
		var rig := pet._rig
		var cam := _pet_cam(pet, Vector3(-16.0, 7.0, 40.0), 30.0)
		var imgs: Array[Image] = []
		match kind:
			"cat":
				# Stalking low, head level, then the wiggle and the leap.
				pet.mood = Pet.Mood.ALERT
				pet.alert.state = AlertState.SEARCHING
				_walk_speed = 2.0
				for i in 60:
					await get_tree().process_frame
					_pet_follow(cam, pet)
				imgs.append(await _grab())
				_walk_speed = 0.0
				pet._pounce = Pet.Pounce.WINDUP
				pet._pounce_t = 0.0
				var marks := [0.25, 0.4, 0.55, 0.7, 0.78]
				var t := 0.0
				for m: float in marks:
					while t < m:
						await get_tree().process_frame
						var dt := get_process_delta_time()
						t += dt
						pet._pounce_t = t
						pet._visual.scale.y = lerpf(1.0, 0.7, minf(t / pet.config.attack_windup, 1.0))
						_pet_follow(cam, pet)
					imgs.append(await _grab())
				pet._visual.scale.y = 1.0
				pet._pounce = Pet.Pounce.LEAP
				pet._pounce_t = 0.0
				var from := pet.global_position
				var to := from - pet.global_transform.basis.z * 18.0
				Engine.time_scale = 0.25
				for m: float in [0.12, 0.3]:
					while pet._pounce_t < m:
						await get_tree().process_frame
						pet._pounce_t += get_process_delta_time()
						var k2 := minf(pet._pounce_t / pet.leap_time, 1.0)
						pet.global_position = from.lerp(to, k2) + Vector3.UP * sin(k2 * PI) * pet.pounce_height
						pet.reset_physics_interpolation()
						_pet_follow(cam, pet)
					imgs.append(await _grab())
				Engine.time_scale = 1.0
				pet._pounce = Pet.Pounce.NONE
			"dog":
				# From the front quarter, where the roll down the body shows.
				cam.set_meta(&"offset", Vector3(-34.0, 9.0, 24.0))
				_walk_speed = 0.0
				for i in 20:
					await get_tree().process_frame
				pet.start_idle_act(&"shake")
				# Slowed, so the frames land on different parts of a 5 Hz shake.
				Engine.time_scale = 0.15
				var t := 0.0
				for m: float in [0.05, 0.12, 0.2, 0.28, 0.42, 0.6, 0.9, 1.3]:
					while t < m:
						await get_tree().process_frame
						var dt := get_process_delta_time()
						t += dt
						pet._act_left = maxf(pet._act_left - dt, 0.0)
						if pet._act_left <= 0.0:
							pet.idle_act = &""
						_pet_follow(cam, pet)
					imgs.append(await _grab())
				Engine.time_scale = 1.0
			"puppy":
				# A hard turn at a run: the body swings past and comes back;
				# then a trip.
				_walk_speed = pet.config.chase_speed
				for i in 50:
					await get_tree().process_frame
					_pet_follow(cam, pet)
				_walk_turn = 5.0
				for i in 18:
					await get_tree().process_frame
					_pet_follow(cam, pet)
					if i % 6 == 5:
						imgs.append(await _grab())
				_walk_turn = 0.0
				for i in 6:
					await get_tree().process_frame
					_pet_follow(cam, pet)
				imgs.append(await _grab())
				rig.start_trip()
				var f := 0
				for m: int in [4, 12, 22, 34]:
					while f < m:
						await get_tree().process_frame
						_pet_follow(cam, pet)
						f += 1
					imgs.append(await _grab())
		_save_sheet(imgs, 4, Vector2i(640, 440), "pet_signature_" + kind)
		await _pet_unstage(pet, cam)


## Before and after (pet_close_<pet>_v1/v2.png): standing side on, from the
## front quarter, and mid-stride.
func _shot_pet_close() -> void:
	for kind in creature_pets:
		for v2 in [false, true]:
			Pet.motor_v2 = v2
			var pet := await _pet_stage(kind)
			await frames(30)
			if pet._rig:
				pet._rig._yawn = 0.0
			# The whole animal from the front quarter, its head close up, then
			# trotting from the side.
			var cam := _pet_cam(pet, Vector3(-16.0, 4.0, 40.0), 30.0)
			var imgs: Array[Image] = []
			for k in 3:
				await get_tree().process_frame
			imgs.append(await _grab())
			cam.set_meta(&"aim", Vector3(-7.5, 8.3, 0.0))
			cam.set_meta(&"offset", Vector3(-11.0, 1.5, 11.0))
			_pet_follow(cam, pet)
			await get_tree().process_frame
			imgs.append(await _grab())
			cam.set_meta(&"aim", Vector3(0.0, 4.2, 0.0))
			cam.set_meta(&"offset", Vector3(0, 1.5, 44.0))
			_walk_speed = pet.config.search_speed
			for i in 70:
				await get_tree().process_frame
				_pet_follow(cam, pet)
			imgs.append(await _grab())
			_save_sheet(imgs, 3, Vector2i(560, 440), "pet_close_%s_%s" % [kind, "v2" if v2 else "v1"])
			await _pet_unstage(pet, cam)
	Pet.motor_v2 = true


## Habits (pet_habits_<pet>.png): standing, sitting, lying, grooming or
## scratching, stretching, drinking, digging and asleep, from the side.
func _shot_pet_habits() -> void:
	for kind in creature_pets:
		var pet := await _pet_stage(kind)
		var cam := _pet_cam(pet, Vector3(0, 2.0, 46.0), 30.0)
		var imgs: Array[Image] = []
		for act: StringName in [&"", &"sit", &"lie", &"scratch" if pet.barks else &"groom", &"stretch", &"drink", &"dig", &"sleep"]:
			pet.mood = Pet.Mood.SLEEP if act == &"sleep" else Pet.Mood.CALM
			pet.sleeping = act == &"sleep"
			if act == &"sleep" or act == &"":
				pet.idle_act = &""
			else:
				pet.start_idle_act(act)
			for i in 50:
				await get_tree().process_frame
				pet._act_left = 9.0
				_pet_follow(cam, pet)
			imgs.append(await _grab())
		pet.sleeping = false
		pet.mood = Pet.Mood.CALM
		pet.idle_act = &""
		_save_sheet(imgs, 4, Vector2i(560, 380), "pet_habits_" + kind)
		await _pet_unstage(pet, cam)

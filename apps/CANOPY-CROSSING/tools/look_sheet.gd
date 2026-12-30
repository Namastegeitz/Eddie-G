extends Control
## Acceptance pictures for free look (gate 0 of the neural pilot): the real
## renderer draws the view from behind and first person at -85, -45, the
## usual angle, +45 and +85 degrees, in the open and under the canopy, and
## saves one PNG per frame (tools/look_sheet.py makes the labelled sheet).
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 540x960 \
##     res://tools/look_sheet.tscn -- --no-boot --out=/tmp/look_portrait [--place=open|canopy]

const PITCHES := [-85.0, -45.0, 999.0, 45.0, 85.0]     # 999: the usual camera


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var out := "/tmp/look_sheet"
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--place="):
			only = a.substr(8)          # open or canopy
	DirAccess.make_dir_recursive_absolute(out)
	Save.path = "user://look_sheet_save.json"
	Save.wipe()
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	Save.set_setting("mini_map", false)
	var places := [["open", 0, 7, 0], _canopy_place()]
	for place in places:
		if only != "" and String(place[0]) != only:
			continue
		var gs: Control = load("res://scripts/ui/game_screen.gd").new()
		gs.setup({"mode": "journey", "map": "amazon", "stage": int(place[1]), "seed": int(place[2]), "animal": "poison_dart_frog"})
		gs.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(gs)
		gs.set_process(false)
		await get_tree().process_frame
		gs.sim.row = int(place[3])
		gs.sim.max_row = gs.sim.row
		gs.sim.x = 4.5
		for z in 64:
			gs._shown_zones[z] = true      # no zone banner over the pictures
		for mode in ["chase", "fpv"]:
			gs.set_view(mode, false)
			for i in 40:
				gs._update_views(1.0 / 30.0)
			for p in PITCHES:
				var wv3: WorldView3D = gs.wv3
				wv3.look_reset()
				if p < 900.0:
					wv3.look_hold = true
					wv3.look_pitch = p
					wv3._look_cur = p
					wv3.look_w = 1.0
				for i in 12:
					gs._update_views(1.0 / 30.0)
				for i in 2:
					await get_tree().process_frame
					gs._update_views(1.0 / 30.0)
				await RenderingServer.frame_post_draw
				var img := get_viewport().get_texture().get_image()
				var tag := "usual" if p > 900.0 else ("%+d" % int(p))
				img.save_png("%s/%s_%s_%s.png" % [out, place[0], mode, tag])
				print("look sheet: %s %s %s pitch %.1f" % [place[0], mode, tag, wv3.cam.rotation_degrees.x])
		gs.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## A row just before the first canopy in the Amazon's levels: stand there
## and the leaves are overhead.
func _canopy_place() -> Array:
	for stage in 10:
		var w := World.new()
		var seed := absi(hash(["amazon", stage, "journey"])) % 1000000
		w.setup(Content.map("amazon"), "journey", stage, seed)
		for r in range(2, 60):
			if w.lane(r).covered:
				return ["canopy", stage, seed, r]
	return ["canopy", 0, 7, 0]

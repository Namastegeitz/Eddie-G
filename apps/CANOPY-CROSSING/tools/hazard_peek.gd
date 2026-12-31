extends Node
## A picture of one kind of crossing animal in a real run, from the view
## behind (or angled): finds the first lane where it crosses and puts your
## animal just before it.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/hazard_peek.tscn -- --no-boot --map=tai --hazard=pygmy_hippos --out=/tmp/h.png [--angled] [--mode=endless] [--t=0.0,0.25,0.5]

func _ready() -> void:
	var map := "amazon"
	var hazard := ""
	var out := "user://peek.png"
	var view := "chase"
	var mode := "endless"
	var times := [0.0, 0.2, 0.4]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map = a.substr(6)
		elif a.begins_with("--hazard="):
			hazard = a.substr(9)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--angled":
			view = "angled"
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--t="):
			times = Array(a.substr(4).split(",")).map(func(x): return float(x))
	Save.data.tutorial_done = true
	Save.data.seen_intro = Content.playable_maps()
	var holder := Control.new()
	holder.size = Vector2(540, 960)
	add_child(holder)
	var gs: Control = load("res://scripts/ui/game_screen.gd").new()
	gs.setup({"mode": mode, "map": map, "stage": 8, "seed": 11, "animal": "jaguar"})
	holder.add_child(gs)
	gs.size = holder.size
	for i in 4:
		await get_tree().process_frame
	gs.set_view(view, false)
	var sim: RunSim = gs.sim
	var row := -1
	for r in range(1, 400):
		for e in gs.world.lane(r).ents:
			if String(e.hazard) == hazard:
				row = r
		if row >= 0:
			break
	if row < 0:
		print("no ", hazard, " in ", map)
		get_tree().quit()
		return
	sim.row = row - 1
	sim.max_row = row - 1
	var shots: Array[Image] = []
	for tt in times:
		sim.t = float(tt) + 3.0
		for i in 30:
			gs._update_views(1.0 / 60.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		shots.append(gs.wv3.vp3.get_texture().get_image())
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var sheet := Image.create(w * shots.size(), h, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
	sheet.save_png(out)
	print("saved ", out, " row ", row)
	get_tree().quit()

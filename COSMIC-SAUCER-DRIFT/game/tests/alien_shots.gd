extends Node
## All pilots as the cockpit's camera sees them, on one sheet.
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/alien_shots.tscn -- <out.png> [ids=zib,nova] [mood=grin|all] [px=256] [steer=0.6] [cols=4]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = AlienHead.SECOND.keys()
	var moods := ["neutral"]
	var px := 256
	var cols := 4
	var steer := 0.0
	for a in args.slice(1):
		if a.begins_with("ids="):
			ids = Array(a.substr(4).split(","))
		elif a.begins_with("mood="):
			moods = Array(PilotModel.Mood.keys()).map(func(s: String) -> String: return s.to_lower()) if a == "mood=all" else [a.substr(5)]
		elif a.begins_with("px="):
			px = int(a.substr(3))
		elif a.begins_with("cols="):
			cols = int(a.substr(5))
		elif a.begins_with("steer="):
			steer = float(a.substr(6))
	var n := ids.size() * moods.size()
	var img := Image.create(px * cols, px * int(ceil(float(n) / cols)), false, Image.FORMAT_RGBA8)
	var k := 0
	for id: String in ids:
		var p := AlienPortrait.new()
		p.size = Vector2i(px, px)
		add_child(p)
		p.make_stage(Catalog.pilot(id), Color(0.3, 0.9, 1.0))
		for m: String in moods:
			p.alien._glance_t = 99.0
			p.alien._glance = Vector2.ZERO
			p.alien._next_blink = 99.0
			var mood: int = PilotModel.Mood[m.to_upper()]
			p.alien.mood = mood
			for i in 30:
				p.alien.animate(0.05, mood, steer, 0.5)
			p.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var s := p.get_texture().get_image()
			s.convert(Image.FORMAT_RGBA8)
			img.blit_rect(s, Rect2i(0, 0, px, px), Vector2i((k % cols) * px, (k / cols) * px))
			k += 1
		p.queue_free()
	img.save_png(args[0])
	print("saved ", args[0], " ", n)
	get_tree().quit()

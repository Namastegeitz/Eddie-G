extends Node
## The bot plays a cabinet game many times; prints scores and how far it got.
##   godot --headless --path . res://tests/arcade_sim.tscn -- --game=crystal_crusher --seeds=10 --steps=30000

func _ready() -> void:
	Save.disabled = true
	Save.data = Save.defaults()
	var id := "comet_tail"
	var seeds := 5
	var max_steps := 30000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			id = a.substr(7)
		elif a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--steps="):
			max_steps = int(a.substr(8))
	var total := 0
	var t0 := Time.get_ticks_msec()
	for s in seeds:
		var g := ArcadeCatalog.make(id)
		g.setup(1000 + s, false)
		var inp := ArcadeInput.new()
		while g.steps < max_steps and not g.over:
			inp.clear()
			g.bot(inp)
			g.step(inp)
		var extra: String = g.call("over_line") if g.has_method("over_line") else ""
		print("SIM %s seed %d score %d level %d steps %d over %s  %s" % [id, 1000 + s, g.score, g.level, g.steps, g.over, extra])
		total += g.score
		g.free()
	print("SIM DONE %s mean %d  (%.1f s)" % [id, total / maxi(seeds, 1), (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()

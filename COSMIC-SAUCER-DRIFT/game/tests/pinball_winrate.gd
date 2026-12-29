extends Node
## Galaxy Flip win rate: an imperfect bot (flipper timing with random errors)
## plays many games; a game is won on reaching 20,000 points.
##   godot --headless --path . res://tests/pinball_winrate.tscn -- --games=1000 [--from=1] [--detail]
## tools/pinball_winrate.sh runs 1,000 games on every core and checks >= 97 %.

func _ready() -> void:
	Save.disabled = true
	Save.data = Save.defaults()
	var games := 200
	var from := 1
	var detail := false
	var over: Dictionary = {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			games = int(a.substr(8))
		elif a.begins_with("--from="):
			from = int(a.substr(7))
		elif a == "--detail":
			detail = true
		elif a.begins_with("--set="):
			# --set=name:value (try a tuning without editing the table)
			var kv := a.substr(6).split(":")
			over[kv[0]] = float(kv[1])
	var wins := 0
	var t0 := Time.get_ticks_msec()
	var sum_drains: Dictionary = {}
	var scores: Array = []
	var win_secs := 0.0
	for k in games:
		var r := play(from + k, over)
		if bool(r.won):
			wins += 1
			win_secs += float(r.win_t)
		scores.append(int(r.score))
		for d: String in r.drains:
			sum_drains[d] = int(sum_drains.get(d, 0)) + int(r.drains[d])
		if detail:
			print("GAME seed %d won %s score %d balls %d secs %.0f" % [from + k, r.won, r.score, r.balls, r.secs])
	scores.sort()
	print("WINRATE games %d wins %d rate %.2f%%  median %d  p3 %d  mean win time %.0f s  drains %s  (%.1f s)" % [
		games, wins, 100.0 * wins / maxf(games, 1), scores[scores.size() / 2], scores[int(scores.size() * 0.03)],
		win_secs / maxf(wins, 1), str(sum_drains), (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()


## One game; it stops once it's won (or after 40 minutes of play, a loss).
static func play(seed_v: int, over: Dictionary = {}) -> Dictionary:
	var g: ArcadeGame = ArcadeCatalog.make("galaxy_flip")
	for key: String in over:
		g.set(key, over[key] if not (g.get(key) is int) else int(over[key]))
	g.setup(seed_v, false)
	var inp := ArcadeInput.new()
	var win_t := -1.0
	while not g.over and g.steps < 60 * 60 * 40:
		inp.clear()
		g.bot(inp)
		g.step(inp)
		if g.get("won"):
			win_t = g.t
			break
	var out := {"won": win_t >= 0.0, "win_t": win_t, "score": g.score, "secs": g.t, "balls": int(g.get("ball_no")), "drains": (g.get("drains") as Dictionary).duplicate()}
	g.free()
	return out

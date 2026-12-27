extends Node
## How the handling and the driving assists feel, in numbers (27 Dec 2026).
## 1. Step response: on a straight, full right for half a second, then let go:
##    how soon the craft turns, how far it skates, how soon it settles.
## 2. A clumsy keyboard player (looks 4 times a second, only full left/right,
##    late and sometimes wrong) alone on each track: wall hits, time, rescues.
## godot --headless --path . res://tests/handling_bench.tscn --fixed-fps 60 -- --mode=stiff,light --tracks=mars,io --seeds=2

class Clumsy extends PlayerDriver:
	var rng := RandomNumberGenerator.new()
	var c := InputRouter.Controls.new()
	var drifts := false
	var _t := 0.0
	var _key := 0.0
	var _hold := 0.0

	func drive(r: Racer, dt: float) -> void:
		var td: TrackData = r.race.td
		c.throttle = 1.0
		c.gas = 0.0
		c.brake = 0.0
		_t -= dt
		_hold -= dt
		if _t <= 0.0:
			_t = rng.randf_range(0.2, 0.3)
			var road := td.short if r.on_shortcut else td.main
			var at := td.short.nearest(r.global_position, 0, -1) if r.on_shortcut else r.track_idx
			if r.on_shortcut and at > road.n - 8:
				road = td.main
				at = r.track_idx
			var i := road.wi(at + int((8.0 + r.fwd_speed * 0.4) / road.step))
			var goal := road.pts[i] + road.rgt[i] * rng.randfn(0.0, 2.5)
			var v := goal - r.global_position
			var right := r.heading.cross(r.up).normalized()
			var ang := atan2(v.dot(right), v.dot(r.heading)) + rng.randfn(0.0, 0.05)
			_key = 0.0 if absf(ang) < 0.1 else signf(ang)
			if drifts and absf(road.curv[i]) * r.fwd_speed > 0.8 and _key != 0.0 and r.grounded:
				_hold = 0.8
		c.steer = _key
		c.drift = _hold > 0.0
		steer_with(r, c, dt)


func _ready() -> void:
	Save.disabled = true
	Save.data = Save.defaults()
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var mode := String(args.get("mode", "stiff,light")).split(",")
	Save.data.settings.handling = mode[0]
	Save.data.settings.assists = mode[1]
	var tracks := String(args.get("tracks", "mars,io,saturn_rings,trappist1b,cancri_e")).split(",")
	var seeds := int(args.get("seeds", "2"))
	var sum := {"walls": 0, "time": 0.0, "rescues": 0, "runs": 0, "hard": 0}
	for k in tracks.size():
		for s in seeds:
			await _run(tracks[k], s, k == 0 and s == 0, sum)
	print("BENCH %s+%s: %d laps  wall hits %.1f a lap (hard %.1f)  lap %.1f s  rescues %.2f  help %s" % [mode[0], mode[1], sum.runs,
		float(sum.walls) / sum.runs, float(sum.hard) / sum.runs, float(sum.time) / sum.runs, float(sum.rescues) / sum.runs, str(sum.get("used", {}))])
	get_tree().quit()


func _run(track: String, seed_v: int, step_test: bool, sum: Dictionary) -> void:
	var req := Game.tt_request(track, 0)
	req.autopilot = true
	req.fast = true
	req.laps = 1
	Game.request = req
	var race: Race = load("res://scenes/race.tscn").instantiate()
	add_child(race)
	var r: Racer = race.racers[0]
	var d := Clumsy.new(0)
	d.rng.seed = 100 + seed_v
	d.drifts = seed_v % 2 == 1
	r.controller = d
	var n := {"walls": 0, "hard": 0, "rescues": 0, "last": -9.0}
	r.event.connect(func(kind: String, e: Dictionary) -> void:
		if kind == "wall" and race.time - float(n.last) > 0.3:
			n.walls += 1
			n.last = race.time
			if float(e.impact) > 12.0:
				n.hard += 1
			if OS.get_cmdline_user_args().has("--why"):
				var td: TrackData = race.td
				var op := false
				for k in range(-6, 14):
					var q := td.main.wi(r.track_idx + k)
					op = op or td.open_l[q] == 1 or td.open_r[q] == 1
				var mi := td.main.nearest(r.global_position, 0, -1)
				var si := td.short.nearest(r.global_position, 0, -1) if td.short else 0
				print("      true: main %.0f m lat %.1f h %.1f | short %d/%d lat %.1f h %.1f | normal %.2f along road" % [mi * td.main.step, td.main.lateral(mi, r.global_position), td.main.height(mi, r.global_position), si, td.short.n, td.short.lateral(si, r.global_position), td.short.height(si, r.global_position), (e.normal as Vector3).dot(td.main.tan[mi])])
				print("    hit %4.0f m  impact %4.1f  lat %5.1f / %4.1f  drift %d  air %.2f  short %s  opening %s  key %d steer %.2f  bend %.3f  sp %.0f gap %s" % [r.track_idx * td.main.step, e.impact, r.lateral, td.main.wid[r.track_idx] * 0.5, r.drift_dir, r.air_time, r.on_shortcut, op, int(d._key), r.in_steer, td.main.curv[r.track_idx], r.fwd_speed, td.gap[r.track_idx]])
		elif kind == "respawn":
			n.rescues += 1)
	var state := {"done": false}
	race.race_finished.connect(func(_res: Array) -> void: state.done = true)
	while not race.racing:
		await get_tree().physics_frame
	if step_test:
		_step(race, r, d)
		n.walls = 0
		n.hard = 0
	var frames := 0
	while not state.done and frames < 60 * 200:
		await get_tree().physics_frame
		frames += 1
	sum.walls += n.walls
	sum.hard += n.hard
	sum.rescues += n.rescues
	sum.time += r.finish_time if r.finished else 200.0
	sum.runs += 1
	var u: Dictionary = sum.get("used", {})
	for k: String in d.assist.used:
		u[k] = snappedf(float(u.get(k, 0.0)) + float(d.assist.used[k]), 0.1)
	sum["used"] = u
	print("  %-14s seed %d  walls %2d (hard %d)  time %.1f  rescues %d%s" % [track, seed_v, n.walls, n.hard, r.finish_time, n.rescues, "" if r.finished else "  NOT FINISHED"])
	race.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Assists off for this one: the bare craft at top speed on a flat straight.
func _step(race: Race, r: Racer, d: Clumsy) -> void:
	var path := race.td.main
	var best := 0
	var flat := INF
	for i in range(0, path.n, 4):
		var worst := 0.0
		for k in range(0, 40, 2):
			worst = maxf(worst, absf(path.curv[path.wi(i + k)]) + absf(path.tan[path.wi(i + k)].y) * 0.05 + (1.0 if race.td.gap[path.wi(i + k)] == 1 else 0.0))
		if worst < flat:
			flat = worst
			best = i
	var level := String(Save.setting("assists"))
	Save.data.settings.assists = "off"
	var tf := Transform3D(Basis(path.rgt[best], path.upv[best], -path.tan[best]), path.pts[best] + path.upv[best] * 0.9 - path.rgt[best] * 5.0)
	r.place_at(tf)
	r.track_idx = best
	r.velocity = r.heading * r.max_speed
	var c := InputRouter.Controls.new()
	c.throttle = 1.0
	var dt := 1.0 / 60.0
	for k in 12:
		_tick(r, d, c, dt)
	var h0 := r.heading
	var t90 := -1.0
	var slip := 0.0
	var prev := r.heading
	c.steer = 1.0
	var full := DriveAssist.full_lock(r)
	for k in 30:
		_tick(r, d, c, dt)
		var rate := prev.signed_angle_to(r.heading, -r.up) / dt
		prev = r.heading
		if t90 < 0.0 and rate > full * 0.9:
			t90 = float(k + 1) * dt
		slip = maxf(slip, absf(r.velocity.normalized().signed_angle_to(r.heading, r.up)))
	var turned := h0.angle_to(r.heading)
	c.steer = 0.0
	var settle := -1.0
	for k in 60:
		_tick(r, d, c, dt)
		if settle < 0.0 and absf(r.velocity.normalized().signed_angle_to(r.heading, r.up)) < deg_to_rad(1.0):
			settle = float(k + 1) * dt
	print("STEP %s: full turn after %.3f s, turned %.1f deg in 0.5 s, nose leads travel by %.1f deg, settles %.3f s after letting go" % [
		Save.setting("handling"), t90, rad_to_deg(turned), rad_to_deg(slip), settle])
	Save.data.settings.assists = level
	r.place_at(race.td.grid_transform(0))
	r.velocity = Vector3.ZERO


func _tick(r: Racer, d: Clumsy, c: InputRouter.Controls, dt: float) -> void:
	var ctl := r.controller
	r.controller = null
	d.steer_with(r, c, dt)
	r.tick(dt)
	r.controller = ctl

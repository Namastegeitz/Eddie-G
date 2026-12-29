extends RefCounted
## Smoke group "arcade": the walk-in arcade (framework, the walk-in path)
## and every cabinet game (rules, scoring, a scripted play-through).
## Run alone: CSD_SMOKE=arcade godot --headless --path . res://tests/smoke.tscn --fixed-fps 60

var t: Node   # the smoke test (check(), get_tree())


func _init(smoke: Node) -> void:
	t = smoke


func check(what: String, ok: bool, detail := "") -> void:
	t.check("arcade: " + what, ok, detail)


func run() -> void:
	_framework()
	_save_keys()
	for d: Dictionary in ArcadeCatalog.all():
		var fn := "game_" + String(d.id)
		check("game %s has its own tests" % d.id, has_method(fn))
		if has_method(fn):
			await call(fn)
	await _screen_tests()
	await _menu_buttons()
	await _walk_in_path()


# ---------------------------------------------------------------- framework
func _framework() -> void:
	var ids := {}
	for d: Dictionary in ArcadeCatalog.all():
		var id := String(d.id)
		check("id unique " + id, not ids.has(id))
		ids[id] = true
		check("script exists " + id, ResourceLoader.exists(String(d.script)))
		check("how-to text " + id, (d.get("how", []) as Array).size() >= 2)
		for k in ["touch", "keys", "pad", "name", "style"]:
			check("%s has %s" % [id, k], String(d.get(k, "")) != "")
		check("layout known " + id, String(d.get("layout", "")) in ["dpad", "stick", "paddle", "flippers", "aim", "twin"])
		var g := ArcadeCatalog.make(id)
		check("makes " + id, g != null)
		if g == null:
			continue
		var vs := g.view_size()
		if String(d.get("kind", "upright")) == "table":
			check("pinball table is tall " + id, vs.y > vs.x and vs.x / vs.y >= 0.5, str(vs))
		else:
			check("view size 4:3 or 3:4 " + id, is_equal_approx(vs.x / vs.y, 4.0 / 3.0) or is_equal_approx(vs.x / vs.y, 3.0 / 4.0), str(vs))
		# Same seed, same game (the bot plays both).
		var a := _bot_run(id, 77, 3000)
		var b := _bot_run(id, 77, 3000)
		check("deterministic " + id, a == b, "%s vs %s" % [a, b])
		g.free()
	check("catalog within the plan", ArcadeCatalog.all().size() <= ArcadeCatalog.PLANNED_UPRIGHT + ArcadeCatalog.PLANNED_TABLES)
	check("hall has room for the plan", ArcadeHall.slots().size() >= ArcadeCatalog.PLANNED_UPRIGHT and ArcadeHall.table_slots().size() >= ArcadeCatalog.PLANNED_TABLES)
	check("arcade sounds made", ResourceLoader.exists("res://assets/audio/arc_eat.wav") and ResourceLoader.exists("res://assets/audio/arc_win.wav"))
	# ArcadeInput helpers.
	check("four-way: right", ArcadeInput.four(Vector2(0.9, 0.2)) == Vector2i(1, 0))
	check("four-way: up", ArcadeInput.four(Vector2(0.1, -0.8)) == Vector2i(0, -1))
	check("four-way: dead zone", ArcadeInput.four(Vector2(0.1, 0.1)) == Vector2i.ZERO)


## [score, steps] after the bot plays seed s for up to n steps.
func _bot_run(id: String, s: int, n: int) -> Array:
	var g := ArcadeCatalog.make(id)
	g.setup(s, false)
	var inp := ArcadeInput.new()
	var k := 0
	while k < n and not g.over:
		inp.clear()
		g.bot(inp)
		g.step(inp)
		k += 1
	var out := [g.score, g.steps, g.over]
	g.free()
	return out


func _save_keys() -> void:
	check("save default has arcade", Save.defaults().has("arcade") and Save.defaults().arcade is Dictionary)
	var old := Save.defaults()
	old.erase("arcade")
	var merged: Dictionary = Save.defaults()
	Save._merge(merged, old)
	check("old save gains the arcade key", merged.has("arcade") and merged.arcade is Dictionary)
	Save.data["arcade"] = {}
	check("no best yet", ArcadeScores.best("comet_tail") == 0)
	check("first score is a best", ArcadeScores.record("comet_tail", 120))
	check("lower score isn't", not ArcadeScores.record("comet_tail", 80))
	check("best kept", ArcadeScores.best("comet_tail") == 120)
	check("plays counted", ArcadeScores.plays("comet_tail") == 2)
	Save.data["arcade"] = {}


# ---------------------------------------------------------------- Comet's Tail (snake)
func game_comet_tail() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("comet_tail")
	g.setup(5, false)
	check("comet: starts 4 long", g.body.size() == 4)
	check("comet: heads right", g.heading == Vector2i(1, 0))
	check("comet: one life", g.lives == 1)
	g.turn_to(Vector2i(-1, 0))
	check("comet: can't reverse into the tail", g.queue.is_empty())
	g.turn_to(Vector2i(0, -1))
	g.turn_to(Vector2i(-1, 0))
	g.turn_to(Vector2i(0, 1))
	check("comet: two turns wait at most", g.queue.size() == 2)
	g.queue.clear()
	# Eating: a biscuit right ahead.
	var head: Vector2i = g.body[0]
	g.food = head + Vector2i(1, 0)
	g.advance()
	check("comet: ate", g.eaten == 1 and g.score == 10, "eaten %d score %d" % [g.eaten, g.score])
	g.food = Vector2i(0, 0)
	g.advance()
	g.advance()
	check("comet: grew by 2", g.body.size() == 6, str(g.body.size()))
	# Faster every 5 biscuits; tier scoring.
	for k in 4:
		g.food = g.body[0] + g.heading
		g.advance()
	check("comet: 5 biscuits make it faster", is_equal_approx(g.rate, 7.6), str(g.rate))
	check("comet: 5th biscuit worth 20", g.score == 10 * 4 + 20, str(g.score))
	# Gold biscuit: worth more when fresh.
	var before := g.score
	g.gold = g.body[0] + g.heading
	g.gold_t = g.GOLD_SECS
	g.advance()
	check("comet: fresh gold worth 150", g.score - before == 150, str(g.score - before))
	# New sector after 15 biscuits: drifting rocks appear.
	g.setup(6, false)
	for k in 15:
		g.food = g.body[0] + g.heading
		if g.body[0].x >= g.W - 2:
			g.heading = Vector2i(0, 1) if g.body[0].y < g.H - 2 else Vector2i(0, -1)
			g.food = g.body[0] + g.heading
		g.advance()
	check("comet: sector 2 after 15", g.level == 2, str(g.level))
	check("comet: rocks in sector 2", g.rocks.size() == 3)
	# Crashing into the edge ends the run (after the death flash).
	g.setup(7, false)
	var ended := [false]
	g.finished.connect(func(_s: int) -> void: ended[0] = true)
	var inp := ArcadeInput.new()
	var n := 0
	while not g.over and n < 2000:
		g.step(inp)
		n += 1
	check("comet: the edge ends the run", g.over and ended[0], "steps %d" % n)
	check("comet: crash took a few seconds", n > 60 and n < 400, str(n))
	# Own tail: a loop.
	g.setup(8, false)
	g.body = [Vector2i(10, 10), Vector2i(11, 10), Vector2i(11, 11), Vector2i(10, 11), Vector2i(9, 11)] as Array[Vector2i]
	g._occupied = {}
	for c in g.body:
		g._occupied[c] = true
	g.heading = Vector2i(0, 1)
	g.grow = 1
	g.advance()
	check("comet: biting your tail ends it", g.dying > 0.0)
	# Scripted play-through: the bot plays a whole game.
	var r := _bot_run("comet_tail", 42, 40000)
	check("comet: bot scores well", int(r[0]) >= 300, str(r))
	check("comet: game reaches an end", bool(r[2]) or int(r[1]) >= 40000, str(r))
	g.free()


# ---------------------------------------------------------------- Crystal Crusher (brick breaker)
func _cc_step(g: ArcadeGame, n := 1, inp: ArcadeInput = null) -> void:
	var i := inp if inp else ArcadeInput.new()
	for k in n:
		g.step(i)


func game_crystal_crusher() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("crystal_crusher")
	g.setup(3, false)
	check("crusher: 3 saucers", g.lives == 3)
	check("crusher: sector 1 wall", g.bricks.size() == 50, str(g.bricks.size()))
	check("crusher: orb waits on the saucer", g.balls.size() == 1 and g.balls[0].stuck)
	var inp := ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	check("crusher: launch sends the orb up", not g.balls[0].stuck and g.balls[0].v.y < 0.0)
	# Side wall bounce.
	g.balls[0].p = Vector2(5, 200)
	g.balls[0].v = Vector2(-120, -60)
	_cc_step(g, 3)
	check("crusher: bounces off the side wall", g.balls[0].v.x > 0.0)
	# The saucer: hitting its right side sends the orb right.
	g.paddle_x = 120.0
	g.balls[0].p = Vector2(130, g.PAD_Y - 8.0)
	g.balls[0].v = Vector2(0, 150)
	_cc_step(g, 6)
	check("crusher: right of the saucer angles right", g.balls[0].v.x > 20.0 and g.balls[0].v.y < 0.0, str(g.balls[0].v))
	# Crystals: a one-hit crystal breaks and scores by its row.
	var target: Dictionary = {}
	for br in g.bricks:
		if int(br.row) == 5:
			target = br
	var before := g.score
	var n_before: int = g.bricks.size()
	g.balls[0].p = target.r.get_center() + Vector2(0, 9)
	g.balls[0].v = Vector2(0, -150)
	_cc_step(g, 4)
	check("crusher: crystal breaks", g.bricks.size() == n_before - 1)
	check("crusher: row 5 crystal worth 30", g.score - before == 30, str(g.score - before))
	check("crusher: orb bounces back down", g.balls[0].v.y > 0.0)
	# Tough crystals take two hits; steel never breaks.
	var tough: Dictionary = {}
	for br in g.bricks:
		if int(br.max) == 2:
			tough = br
	var ti: int = g.bricks.find(tough)
	g._damage(ti)
	check("crusher: violet crystal survives one hit", g.bricks.has(tough) and int(tough.hp) == 1)
	g._damage(g.bricks.find(tough))
	check("crusher: and breaks on the second", not g.bricks.has(tough))
	g.bricks.append({"r": Rect2(100, 120, 22, 9), "hp": 999, "max": 999, "steel": true, "c": Color.GRAY, "row": 7})
	var steel_i: int = g.bricks.size() - 1
	for k in 5:
		g._damage(steel_i)
	check("crusher: steel never breaks", g.bricks.size() == steel_i + 1)
	g.bricks.remove_at(steel_i)
	# Capsules.
	g._collect("wide", Vector2(100, 290))
	_cc_step(g, 30)
	check("crusher: W widens the saucer", g.paddle_w > g.PAD_W * 1.4, str(g.paddle_w))
	var lives_b := g.lives
	g._collect("life", Vector2(100, 290))
	check("crusher: + gives a saucer", g.lives == lives_b + 1)
	g.balls = [{"p": Vector2(120, 200), "v": Vector2(0, -150), "stuck": false, "off": 0.0}]
	g._collect("triple", Vector2(100, 290))
	check("crusher: T makes three orbs", g.balls.size() == 3)
	g._collect("laser", Vector2(100, 290))
	inp = ArcadeInput.new()
	inp.a = true
	g.step(inp)
	check("crusher: L fires lasers", g.bolts.size() == 2)
	# A capsule falling onto the saucer is caught.
	g.caps = [{"p": Vector2(g.paddle_x, g.PAD_Y - 10.0), "kind": "slow"}]
	_cc_step(g, 20)
	check("crusher: catching a capsule", g.caps.is_empty() and g.power.slow > 0.0)
	# Losing the last orb costs a saucer; a new orb is served.
	g.balls = [{"p": Vector2(20, 330), "v": Vector2(0, 150), "stuck": false, "off": 0.0}]
	lives_b = g.lives
	_cc_step(g, 3)
	check("crusher: a lost orb costs a saucer", g.lives == lives_b - 1)
	_cc_step(g, 100)
	check("crusher: then a new orb waits", g.balls.size() == 1 and g.balls[0].stuck)
	# Clearing the sector.
	var keep: Dictionary = {}
	for br in g.bricks.duplicate():
		if not br.steel:
			keep = br
	g.bricks = [keep]
	keep.hp = 1
	var lv := g.level
	before = g.score
	g._damage(0)
	check("crusher: sector bonus", g.score - before >= 500 * lv)
	_cc_step(g, 130)
	check("crusher: next sector", g.level == lv + 1 and g.bricks.size() > 20, "level %d bricks %d" % [g.level, g.bricks.size()])
	# Game over when the last saucer's orb is lost.
	g.lives = 1
	inp = ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	g.balls = [{"p": Vector2(20, 330), "v": Vector2(0, 150), "stuck": false, "off": 0.0}]
	_cc_step(g, 120)
	check("crusher: game over after the last saucer", g.over)
	g.free()
	# Scripted play-through: the bot clears sectors.
	var r := _bot_run("crystal_crusher", 1000, 20000)
	check("crusher: bot clears sector 1 and scores", int(r[0]) >= 3000, str(r))
	var g2: ArcadeGame = ArcadeCatalog.make("crystal_crusher")
	g2.setup(1000, false)
	var i2 := ArcadeInput.new()
	while g2.steps < 20000 and not g2.over:
		i2.clear()
		g2.bot(i2)
		g2.step(i2)
	check("crusher: bot reached sector 2+", g2.level >= 2, str(g2.level))
	g2.free()


# ---------------------------------------------------------------- Galaxy Flip (pinball)
## One ball in play at `at` moving with v, then n steps (no buttons unless given).
func _gf_ball(g: ArcadeGame, at: Vector2, v: Vector2, n := 1, inp: ArcadeInput = null, keep := false) -> Dictionary:
	var b := {"p": at, "v": v, "s": "play", "t": 0.0, "still": 0.0, "auto": -1.0}
	if keep:
		g.balls.append(b)
	else:
		g.balls = [b]
	var i := inp if inp else ArcadeInput.new()
	for k in n:
		g.step(i)
	return b


func game_galaxy_flip() -> void:
	var d := ArcadeCatalog.get_def("galaxy_flip")
	check("pinball: a table cabinet with flippers and LAUNCH", String(d.get("kind", "")) == "table" and String(d.layout) == "flippers" and Array(d.buttons) == ["LAUNCH"])
	var g: ArcadeGame = ArcadeCatalog.make("galaxy_flip")
	g.setup(5, false)
	check("pinball: 3 balls, ball 1 waits on the plunger", g.lives == 3 and g.ball_no == 1 and g.balls.size() == 1 and String(g.balls[0].s) == "plunger")
	# Plunger: hold to pull back, let go to launch.
	var inp := ArcadeInput.new()
	inp.a = true
	for k in 30:
		g.step(inp)
	check("pinball: holding LAUNCH pulls the plunger", g.plunge > 0.5, str(g.plunge))
	g.step(ArcadeInput.new())
	var b: Dictionary = g.balls[0]
	check("pinball: letting go launches the ball", String(b.s) == "play" and Vector2(b.v).y < -700.0, str(b.v))
	check("pinball: launching starts the ball saver", g.save_t > 20.0)
	for k in 90:
		g.step(ArcadeInput.new())
	check("pinball: the launch reaches the playfield", Vector2(b.p).x < g.LANE_X - 4.0, str(b.p))
	# The gate at the top of the lane is one-way.
	var gb := _gf_ball(g, Vector2(208, 96), Vector2(260, 40), 12)
	check("pinball: the lane gate turns back a ball from the playfield", Vector2(gb.p).x < g.LANE_X, str(gb.p))
	# Flippers.
	var fl := ArcadeInput.new()
	fl.left = true
	for k in 4:
		g.step(fl)
	check("pinball: left flipper swings up", is_equal_approx(float(g.flips[0].a), g.FLIP_UP) and is_equal_approx(float(g.flips[1].a), PI - g.FLIP_REST))
	for k in 12:
		g.step(ArcadeInput.new())
	check("pinball: and falls back", is_equal_approx(float(g.flips[0].a), g.FLIP_REST))
	var fb := _gf_ball(g, Vector2(92, 347), Vector2.ZERO, 6, fl)
	check("pinball: a flip shoots the ball up the table", Vector2(fb.v).y < -250.0, str(fb.v))
	# Bumpers.
	var before := g.score
	var bp: Vector2 = g.BUMPERS[0]
	var bb := _gf_ball(g, bp + Vector2(0, -g.BUMPER_R - g.BALL_R + 1.0), Vector2(0, 80), 1)
	check("pinball: a bumper hit scores 250", g.score - before == 250 and int(g.hits.bumper) == 1, str(g.score - before))
	check("pinball: and kicks the ball away", Vector2(bb.v).y < -250.0, str(bb.v))
	# Slingshot.
	var face := Vector2(44, -24).normalized()
	before = g.score
	_gf_ball(g, Vector2(46, 298) + face * 5.5, -face * 220.0, 2)
	check("pinball: slingshot bumper scores 50", g.score - before == 50 and int(g.hits.sling) == 1, str(g.score - before))
	# STAR drop targets.
	g.lock_lit = false
	before = g.score
	_gf_ball(g, Vector2(g.DROP_X - 8.0, g.DROP_Y0 + 5.0), Vector2(220, 0), 3)
	check("pinball: a STAR target drops for 250", g.drops[0] == false and g.score - before == 250, str(g.score - before))
	for i in range(1, 4):
		_gf_ball(g, Vector2(g.DROP_X - 8.0, g.DROP_Y0 + 14.0 * i + 5.0), Vector2(220, 0), 3)
	check("pinball: the whole bank scores 2,000 more and lights the lock", g.score - before == 3000 and g.lock_lit, str(g.score - before))
	for k in 110:
		g.step(ArcadeInput.new())
	check("pinball: the bank comes back up", not g.drops.has(false))
	# U-F-O targets.
	var bv: int = g.bumper_value
	before = g.score
	for i in 3:
		_gf_ball(g, Vector2(g.UFO_AT[i]) + Vector2(0, 9), Vector2(0, -220), 3)
	check("pinball: U-F-O scores 3 x 300 + 1,500", g.score - before == 2400, str(g.score - before))
	check("pinball: U-F-O raises the bumpers and puts the shield up", g.bumper_value == bv + 50 and g.shield_t > 20.0 and g.kick == [true, true])
	# The shield post blocks the centre drain while it's up.
	var sb := _gf_ball(g, g.CENTER_POST + Vector2(0, -12), Vector2(0, 150), 20)
	check("pinball: the shield post stops a centre drain", Vector2(sb.p).y < g.VH, str(sb.p))
	g.shield_t = 0.0
	# Spinner.
	before = int(g.points_by.spinners)
	_gf_ball(g, Vector2(17, 158), Vector2(0, -420), 60)
	check("pinball: the Comet spinner spins for points", int(g.points_by.spinners) - before >= 30 * 8, str(int(g.points_by.spinners) - before))
	# Warp ramp.
	var r0: int = g.ramps
	before = g.score
	var rb := _gf_ball(g, Vector2(53, 186), Vector2(0, -420), 1)
	check("pinball: a fast shot rides the Warp ramp", String(rb.s) == "ramp" and g.ramps == r0 + 1 and g.score - before >= 1000)
	for k in int(g.RAMP_SECS * 60.0) + 2:
		g.step(ArcadeInput.new())
	check("pinball: the ramp drops the ball in the right inlane", String(rb.s) == "play" and Vector2(rb.p).x > 190.0, str(rb.p))
	var slow := _gf_ball(g, Vector2(53, 186), Vector2(0, -90), 20)
	check("pinball: a slow shot falls back out of the ramp", String(slow.s) == "play" and g.ramps == r0 + 1)
	# Mothership lock and multiball.
	g.lock_lit = true
	g.locks = 0
	var lb := _gf_ball(g, g.SCOOP + Vector2(0, 4), Vector2(0, -40), 1)
	check("pinball: a lit Mothership locks the ball", String(lb.s) == "lock" and g.locks == 1)
	check("pinball: and serves a new ball", g.balls.size() == 2 and String(g.balls[1].s) == "plunger")
	g.lock_lit = true
	g.balls.remove_at(1)
	_gf_ball(g, g.SCOOP + Vector2(0, 4), Vector2(0, -40), 1, null, true)
	check("pinball: the second lock starts multiball", g.mult == 2 and g.locks == 0)
	for k in 150:
		g.step(ArcadeInput.new())
	var live := 0
	for x in g.balls:
		if String(x.s) in ["play", "plunger", "ramp", "scoop"]:
			live += 1
	check("pinball: multiball has three balls", live == 3, str(live))
	before = g.score
	g.balls.append({"p": Vector2(53, 186), "v": Vector2(0, -420), "s": "play", "t": 0.0, "still": 0.0, "auto": -1.0})
	g.step(ArcadeInput.new())
	check("pinball: a multiball ramp is a 5,000 jackpot", g.score - before >= 5000, str(g.score - before))
	g.free()
	# Ball saver, then a real drain.
	g = ArcadeCatalog.make("galaxy_flip")
	g.setup(6, false)
	g.save_t = 10.0
	g.save_armed = false
	_gf_ball(g, Vector2(113, 404), Vector2(0, 200), 3)
	check("pinball: a drain during the ball saver gives the ball back", g.lives == 3 and g.ball_no == 1 and int(g.drains.saved) == 1 and String(g.balls[0].s) == "plunger")
	g.save_t = 0.0
	_gf_ball(g, Vector2(113, 404), Vector2(0, 200), 3)
	check("pinball: a drain without it costs a ball", g.lives == 2 and g.ball_no == 2 and String(g.balls[0].s) == "plunger")
	check("pinball: the next ball gets a fresh saver", g.save_armed)
	# Tractor-beam kickback.
	g.kick = [true, true]
	var kb := _gf_ball(g, Vector2(13, 334), Vector2(0, 250), 2)
	check("pinball: the kickback sends an outlane ball back up", Vector2(kb.v).y < -450.0 and g.kick[0] == false, str(kb.v))
	# Extra ball from points (6,000) and from the ramp.
	var lv: int = g.lives
	g.score = 5900
	_gf_ball(g, Vector2(g.BUMPERS[1]) + Vector2(0, -g.BUMPER_R - g.BALL_R + 1.0), Vector2(0, 80), 1)
	check("pinball: an extra ball at 6,000", g.lives == lv + 1)
	# Winning at 20,000.
	g.score = 19900
	var wb := _gf_ball(g, Vector2(g.BUMPERS[2]) + Vector2(0, -g.BUMPER_R - g.BALL_R + 1.0), Vector2(0, 80), 1)
	check("pinball: 20,000 wins", g.won and g.celebrate > 3.0 and g.score >= 20000)
	var held: Vector2 = wb.p
	for k in 60:
		g.step(ArcadeInput.new())
	check("pinball: the table holds still for the win moment", Vector2(wb.p) == held and not g.over)
	for k in 240:
		g.step(ArcadeInput.new())
	check("pinball: then play goes on for a high score", g.celebrate <= 0.0 and Vector2(wb.p) != held and not g.over)
	check("pinball: hud says you won", "YOU WON!" in g.hud_lines())
	g.free()
	# A whole game by the bot: points only from things hit on the table.
	g = ArcadeCatalog.make("galaxy_flip")
	g.setup(3, false)
	var bi := ArcadeInput.new()
	var won_at := -1
	while not g.over and g.steps < 60 * 60 * 30:
		bi.clear()
		g.bot(bi)
		g.step(bi)
		if g.won and won_at < 0:
			won_at = g.steps
	var sum := 0
	for k: String in g.points_by:
		sum += int(g.points_by[k])
	check("pinball: bot play-through wins and plays on to game over", won_at > 0 and g.over and g.score > 20000, "score %d won at %d" % [g.score, won_at])
	check("pinball: every point came from bumpers, targets, ramps or spinners", sum == g.score and g.points_by.keys() == ["bumpers", "targets", "ramps", "spinners"], "%d vs %d" % [sum, g.score])
	check("pinball: every kind of feature got hit", int(g.points_by.bumpers) > 0 and int(g.points_by.targets) > 0 and int(g.points_by.ramps) > 0 and int(g.points_by.spinners) > 0, str(g.points_by))
	g.free()
	# Attract mode plays silently.
	var heard := [0]
	g = ArcadeCatalog.make("galaxy_flip")
	g.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g.setup(9, true)
	for k in 900:
		g.step(ArcadeInput.new())
	check("pinball: attract mode plays itself, silently", g.score > 0 and heard[0] == 0, "score %d sounds %d" % [g.score, heard[0]])
	g.free()
	# Win rate sample (the full 1,000-game check is tools/pinball_winrate.sh).
	var W: GDScript = load("res://tests/pinball_winrate.gd")
	var wins := 0
	for sd in range(1, 51):
		if bool(W.call("play", sd).won):
			wins += 1
	check("pinball: imperfect bot wins >= 97% (50-game sample)", wins >= 49, "%d of 50" % wins)


# ---------------------------------------------------------------- Gloop's Maze Munch (maze chase)
func _gm_steps(g: ArcadeGame, n: int, dir := Vector2i.ZERO) -> void:
	var inp := ArcadeInput.new()
	inp.dir4 = dir
	for k in n:
		g.step(inp)


## Gloop at p heading d (and wanting d), the wraiths parked far away in the reactor.
func _gm_place(g: ArcadeGame, p: Vector2, d: Vector2i) -> void:
	g.ready_t = 0.0
	g.gloop.p = p
	g.gloop.d = d
	g.gloop.want = d
	for w in g.wraiths:
		w.st = "home"
		w.release = 999.0


func game_gloop_maze() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("gloop_maze")
	g.setup(4, false)
	# Both stations: no dead ends, every speck reachable, one wrap tunnel, the reactor door.
	for m in g.MAZES.size():
		g.level = m + 1
		g._load_maze()
		var open := 0
		var dead := 0
		for y in g.H:
			for x in g.W:
				var c := Vector2i(x, y)
				if not g.gloop_open(c):
					continue
				open += 1
				var n := 0
				for dir: Vector2i in g.DIRS:
					if g.gloop_open(Vector2i(posmod(x + dir.x, g.W), y + dir.y)):
						n += 1
				if n < 2:
					dead += 1
		var seen := {Vector2i(g.START): true}
		var q: Array = [Vector2i(g.START)]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for dir: Vector2i in g.DIRS:
				var nb := Vector2i(posmod(c.x + dir.x, g.W), c.y + dir.y)
				if g.gloop_open(nb) and not seen.has(nb):
					seen[nb] = true
					q.append(nb)
		var cores := 0
		for v in g.dots:
			if v == 2:
				cores += 1
		check("maze %d: %d x %d, no dead ends" % [m + 1, g.W, g.H], g.grid.size() == g.H and String(g.grid[0]).length() == g.W and dead == 0, str(dead))
		check("maze %d: every corridor reachable" % (m + 1), seen.size() == open, "%d of %d" % [seen.size(), open])
		check("maze %d: 4 energy cores, 200+ specks, door and tunnel" % (m + 1), cores == 4 and g.dots_total > 200 and g.tile(g.DOOR) == "-" and g.gloop_open(Vector2i(0, g.TUNNEL_ROW)) and g.gloop_open(Vector2i(g.W - 1, g.TUNNEL_ROW)))
	g.level = 1
	g._load_maze()
	check("maze: 3 lives, Gloop at the start, four wraiths", g.lives == 3 and Vector2(g.gloop.p) == g.START and g.wraiths.size() == 4)
	check("maze: Drift starts out, the rest wait in the reactor", String(g.wraiths[0].st) == "out" and String(g.wraiths[1].st) == "home")
	var p0: Vector2 = g.gloop.p
	_gm_steps(g, 60, Vector2i(-1, 0))
	check("maze: everyone waits for READY", Vector2(g.gloop.p) == p0)
	# Moving and walls.
	_gm_place(g, Vector2(10, 12), Vector2i(-1, 0))
	_gm_steps(g, 30, Vector2i(-1, 0))
	check("maze: Gloop runs along a corridor", absf(float(g.gloop.p.x) - 6.5) < 0.3 and is_equal_approx(float(g.gloop.p.y), 12.0), str(g.gloop.p))
	_gm_place(g, Vector2(10, 12), Vector2i(0, -1))
	_gm_steps(g, 20, Vector2i(0, -1))
	check("maze: walls stop him", Vector2(g.gloop.p) == Vector2(10, 12))
	# A turn pressed early is taken at the next corner.
	_gm_place(g, Vector2(6.3, 12), Vector2i(-1, 0))
	g.gloop.want = Vector2i(0, -1)
	_gm_steps(g, 25)
	check("maze: an early turn is taken at the corner", is_equal_approx(float(g.gloop.p.x), 4.0) and float(g.gloop.p.y) < 11.5, str(g.gloop.p))
	_gm_place(g, Vector2(6.5, 12), Vector2i(-1, 0))
	var inp := ArcadeInput.new()
	inp.turn = Vector2i(1, 0)
	g.step(inp)
	check("maze: he can turn back at once", float(g.gloop.p.x) > 6.5, str(g.gloop.p))
	# The wrap tunnel.
	_gm_place(g, Vector2(2, g.TUNNEL_ROW), Vector2i(-1, 0))
	_gm_steps(g, 30, Vector2i(-1, 0))
	check("maze: the tunnel wraps to the other side", float(g.gloop.p.x) > 15.0, str(g.gloop.p))
	# Stardust and cores.
	g._load_maze()
	_gm_place(g, Vector2(3, 3), Vector2i(0, 1))
	var before := g.score
	var left: int = g.dots_left
	_gm_steps(g, 9, Vector2i(0, 1))
	check("maze: stardust is 10 a speck", g.score - before >= 10 and (g.score - before) % 10 == 0 and g.dots_left < left)
	g.wraiths[0].st = "out"
	g.wraiths[0].p = Vector2(19, 21)
	g.wraiths[0].d = Vector2i(0, 1)
	_gm_place(g, Vector2(1, 2), Vector2i(0, -1))
	g.wraiths[0].st = "out"
	before = g.score
	_gm_steps(g, 10, Vector2i(0, -1))
	check("maze: an energy core is 50 and turns the wraiths pale", g.score - before >= 50 and g.fright_t > 5.0 and g.wraiths[0].fright)
	# Gobbling pale wraiths: 200, then 400.
	var gp: Vector2 = g.gloop.p
	g.wraiths[0].p = gp
	before = g.score
	g.step(ArcadeInput.new())
	check("maze: a pale wraith is 200", g.score - before >= 200 and String(g.wraiths[0].st) == "eaten")
	g.wraiths[1].st = "out"
	g.wraiths[1].fright = true
	g.wraiths[1].p = Vector2(g.gloop.p)
	for k in 30:
		g.step(ArcadeInput.new())
		if String(g.wraiths[1].st) == "eaten":
			break
	check("maze: the next one is 400", g.chain == 2 and String(g.wraiths[1].st) == "eaten")
	var back := false
	for k in 600:
		g.step(ArcadeInput.new())
		if String(g.wraiths[0].st) in ["enter", "leave"]:
			back = true
			break
	check("maze: gobbled eyes fly home to the reactor", back)
	# Caught by a wraith.
	g.fright_t = 0.0
	_gm_place(g, Vector2(10, 12), Vector2i(-1, 0))
	g.wraiths[2].st = "out"
	g.wraiths[2].fright = false
	g.wraiths[2].p = Vector2(10, 12)
	g.step(ArcadeInput.new())
	check("maze: a wraith catches Gloop", g.lives == 2 and g.dying > 0.0)
	_gm_steps(g, 120)
	check("maze: then everyone starts again (the stardust stays eaten)", Vector2(g.gloop.p) == g.START and g.ready_t > 0.0 and g.dots_left < g.dots_total)
	# Each wraith's habit.
	_gm_place(g, Vector2(4, 12), Vector2i(1, 0))
	g.mode = "chase"
	for w in g.wraiths:
		w.st = "out"
		w.p = Vector2(1, 23)
	check("maze: Drift heads straight for Gloop", g._target(g.wraiths[0]) == Vector2i(4, 12))
	check("maze: Snare heads him off", g._target(g.wraiths[1]) == Vector2i(7, 12))
	var lt: Vector2i = g._target(g.wraiths[3])
	check("maze: Lurk guards the core nearest Gloop", g.dot_at(lt) == 2, str(lt))
	g.mode = "scatter"
	check("maze: in scatter they go to their corners", g._target(g.wraiths[0]) == Vector2i(g.wraiths[0].corner))
	# The bonus treat after 70 specks.
	g._load_maze()
	_gm_place(g, Vector2(3, 3), Vector2i(0, 1))
	g.dots_left = g.dots_total - 69
	_gm_steps(g, 9, Vector2i(0, 1))
	check("maze: a treat appears after 70 specks", g.bonus_t > 5.0)
	_gm_place(g, g.START, Vector2i(-1, 0))
	g.dots[int(g.START.y) * g.W + int(g.START.x)] = 0
	before = g.score
	g.step(ArcadeInput.new())
	check("maze: the Comet Cookie is 100", g.score - before == 100, str(g.score - before))
	# Clearing a sector.
	for i in g.dots.size():
		g.dots[i] = 0
	g.dots[3 * g.W + 3] = 1
	g.dots_left = 1
	_gm_place(g, Vector2(3, 2), Vector2i(0, 1))
	_gm_steps(g, 12, Vector2i(0, 1))
	check("maze: the last speck clears the sector", g.clear_t > 0.0)
	var row1: String = g.grid[1]
	_gm_steps(g, 150)
	check("maze: sector 2 is the other station, full of stardust", g.level == 2 and String(g.grid[1]) != row1 and g.dots_left == g.dots_total)
	# Extra Gloop at 10,000; game over after the last.
	g.score = 9995
	var lv: int = g.lives
	_gm_place(g, Vector2(3, 3), Vector2i(0, 1))
	_gm_steps(g, 9, Vector2i(0, 1))
	check("maze: extra Gloop at 10,000", g.lives == lv + 1)
	g.lives = 1
	_gm_place(g, Vector2(10, 12), Vector2i(-1, 0))
	g.wraiths[0].st = "out"
	g.wraiths[0].fright = false
	g.wraiths[0].p = Vector2(10, 12)
	_gm_steps(g, 130)
	check("maze: game over after the last Gloop", g.over)
	g.free()
	# Scripted play-through: the bot clears the first station.
	var g2: ArcadeGame = ArcadeCatalog.make("gloop_maze")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("maze: bot clears sector 1", g2.level >= 2 and g2.score >= 2400, "level %d score %d" % [g2.level, g2.score])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("gloop_maze")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("maze: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Hive Siege (fixed space shooter)
## A quiet moment: no stingers, no queen, no march for a while.
func _hs_calm(g: ArcadeGame) -> void:
	g.ready_t = 0.0
	g.stings.clear()
	g.shots.clear()
	g.sting_t = 999.0
	g.queen = {}
	g.queen_t = 999.0
	g.march_t = -999.0


func _hs_fire_until(g: ArcadeGame, cond: Callable, max_steps := 120) -> void:
	var inp := ArcadeInput.new()
	inp.a = true
	for k in max_steps:
		g.step(inp)
		if cond.call():
			return


func game_hive_siege() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("hive_siege")
	g.setup(3, false)
	check("hive: 45 drones in 5 rows, 4 shields, 3 lives", g.alive_n == 45 and g.shields.size() == 4 and g.lives == 3)
	var cells0: int = g.shield_cells(0)
	check("hive: each shield is a rock with a notch underneath", cells0 > 60 and g.shields[0][(g.SH_H - 1) * g.SH_W + 6] == 0 and g.shields[0][3 * g.SH_W + 6] == 1)
	# Marching.
	g.ready_t = 0.0
	g.sting_t = 999.0
	g.queen_t = 999.0
	var fx0: float = g.fx
	var fy0: float = g.fy
	for k in int(g.march_secs() * 60.0) + 3:
		g.step(ArcadeInput.new())
	check("hive: the swarm marches sideways", g.fx > fx0 and g.fy == fy0, "%.1f -> %.1f" % [fx0, g.fx])
	g.fx = g.VW - g._form_w() - 3.5
	g._march()
	check("hive: at the edge it steps down and turns back", g.fy == fy0 + 8.0 and g.march_dir == -1)
	var full_s: float = g.march_secs()
	# Shooting: column 1 is clear of the shields.
	_hs_calm(g)
	g.px = g.drone_pos(4, 1).x
	var before := g.score
	_hs_fire_until(g, func() -> bool: return g.alive_n < 45)
	check("hive: a beam zaps the lowest drone in the column (grub, 10)", not g.is_alive(4, 1) and g.is_alive(3, 1) and g.score - before == 10, str(g.score - before))
	for r in [3, 2, 1]:
		g.alive[r * g.COLS + 1] = 0
		g.alive_n -= 1
	_hs_calm(g)
	before = g.score
	_hs_fire_until(g, func() -> bool: return not g.is_alive(0, 1))
	check("hive: a royal is 30", g.score - before == 30, str(g.score - before))
	_hs_calm(g)
	g.px = g.SHIELD_X[0]
	_hs_fire_until(g, func() -> bool: return g.shield_cells(0) < cells0, 30)
	check("hive: beams chip the shields", g.shield_cells(0) < cells0 and g.shots.is_empty())
	var n_left: int = g.alive_n
	for i in 30:
		if g.alive[i] == 1:
			g.alive[i] = 0
			g.alive_n -= 1
	check("hive: fewer drones march faster", g.march_secs() < full_s * 0.5, "%.3f vs %.3f" % [g.march_secs(), full_s])
	# Stingers.
	_hs_calm(g)
	g.px = 60.0
	g.stings.append({"p": Vector2(60.0, 200.0), "kind": "dart", "ph": 0.0})
	before = g.score
	_hs_fire_until(g, func() -> bool: return g.stings.is_empty(), 60)
	check("hive: a beam and a stinger cancel out (5)", g.stings.is_empty() and g.score - before == 5 and g.lives == 3)
	var sc1: int = g.shield_cells(1)
	_hs_calm(g)
	g.stings.append({"p": Vector2(g.SHIELD_X[1], 230.0), "kind": "zig", "ph": 0.0})
	for k in 40:
		g.step(ArcadeInput.new())
	check("hive: stingers chip the shields too", g.shield_cells(1) < sc1 and g.stings.is_empty())
	_hs_calm(g)
	g.px = 60.0
	g.stings.append({"p": Vector2(60.0, 280.0), "kind": "dart", "ph": 0.0})
	for k in 20:
		g.step(ArcadeInput.new())
	check("hive: a stinger hits the cannon", g.lives == 2 and g.dying > 0.0 and g.stings.is_empty())
	for k in 100:
		g.step(ArcadeInput.new())
	check("hive: then a new cannon in the middle", g.dying <= 0.0 and is_equal_approx(float(g.px), g.VW * 0.5))
	# The queen and her honey pod.
	_hs_calm(g)
	g.queen = {"x": 60.0, "dir": 1}
	g.shots.append({"p": Vector2(60.0, g.QUEEN_Y + 8.0)})
	before = g.score
	g.step(ArcadeInput.new())
	check("hive: hitting the queen scores 100 to 500 and drops a honey pod", g.score - before in g.QUEEN_PTS and g.queen.is_empty() and not g.pod.is_empty() and g.queens_hit == 1, str(g.score - before))
	g.pod.p = Vector2(g.px, g.PY - 4.0)
	g.step(ArcadeInput.new())
	check("hive: catching it gives the Twin Beam", g.twin_t > 10.0 and g.pod.is_empty())
	_hs_calm(g)
	g.px = 20.0
	var most := 0
	var fire := ArcadeInput.new()
	fire.a = true
	for k in 30:
		g.step(fire)
		most = maxi(most, g.shots.size())
	check("hive: two beams in the air with the Twin Beam", most == 2)
	_hs_calm(g)
	g.queen_t = 0.01
	g.step(ArcadeInput.new())
	check("hive: the queen comes now and then", not g.queen.is_empty())
	# Low drones grind the shields; landing costs a cannon.
	g.fy = g.SHIELD_Y - 4.0 * g.DY
	var all_cells := 0
	for s in 4:
		all_cells += g.shield_cells(s)
	g._march()
	var after_cells := 0
	for s in 4:
		after_cells += g.shield_cells(s)
	check("hive: drones grind through the shields", after_cells < all_cells)
	var lv: int = g.lives
	_hs_calm(g)
	g.fy = g.LAND_Y - 4.0 * g.DY - g.DRONE_H + 1.0
	g.step(ArcadeInput.new())
	check("hive: if the Hive lands you lose a cannon", g.lives == lv - 1 and g.land_t > 0.0)
	for k in 130:
		g.step(ArcadeInput.new())
	check("hive: and the swarm is pushed back up", is_equal_approx(float(g.fy), g._start_y()) and g.land_t <= 0.0)
	# Clearing the wave.
	_hs_calm(g)
	for i in g.alive.size():
		g.alive[i] = 0
	g.alive[4 * g.COLS + 1] = 1
	g.alive_n = 1
	g.px = g.drone_pos(4, 1).x
	_hs_fire_until(g, func() -> bool: return g.clear_t > 0.0, 200)
	check("hive: zapping the last drone clears the wave", g.clear_t > 0.0)
	for k in 130:
		g.step(ArcadeInput.new())
	check("hive: wave 2 starts lower with fresh shields", g.level == 2 and g.alive_n == 45 and g.fy > fy0 and g.shield_cells(0) == cells0)
	# Extra cannon, game over.
	_hs_calm(g)
	g.score = 4995
	lv = g.lives
	g.px = g.drone_pos(4, 1).x
	_hs_fire_until(g, func() -> bool: return g.alive_n < 45)
	check("hive: extra cannon at 5,000", g.lives == lv + 1)
	g.lives = 1
	_hs_calm(g)
	g.stings.append({"p": Vector2(g.px, 285.0), "kind": "dart", "ph": 0.0})
	for k in 140:
		g.step(ArcadeInput.new())
	check("hive: game over after the last cannon", g.over)
	g.free()
	# Scripted play-through: the bot clears the first wave.
	var g2: ArcadeGame = ArcadeCatalog.make("hive_siege")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("hive: bot clears wave 1", g2.level >= 2 and g2.zapped >= 45, "wave %d zapped %d" % [g2.level, g2.zapped])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("hive_siege")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("hive: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Swarm Dive (formation dive shooter)
func _sd_calm(g: ArcadeGame) -> void:
	g.stage_t = 0.0
	g.ready_t = 0.0
	g.bolts.clear()
	g.shots.clear()
	g.dive_t = 999.0


func _sd_first(g: ArcadeGame, kind: String, st := "form") -> Dictionary:
	for e in g.enemies:
		if String(e.kind) == kind and String(e.st) == st:
			return e
	return {}


## Puts a bolt right under this alien and steps once.
func _sd_shoot(g: ArcadeGame, e: Dictionary) -> void:
	g.shots.append({"p": Vector2(e.p) + Vector2(0, 4)})
	g.step(ArcadeInput.new())


func game_swarm_dive() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("swarm_dive")
	g.setup(3, false)
	var kinds := {}
	var slots := {}
	for q in g.queue:
		kinds[String(q.kind)] = int(kinds.get(String(q.kind), 0)) + 1
		slots[q.slot] = true
	check("swarm: stage 1 brings 32 aliens (4 Snatchers, 8 Mantas, 20 Zippers), each to its own slot", g.queue.size() == 32 and slots.size() == 32 and int(kinds.get("snatch", 0)) == 4 and int(kinds.get("manta", 0)) == 8 and not g.bonus, str(kinds))
	g.dive_t = 999.0
	for k in 60 * 14:
		g.step(ArcadeInput.new())
	var formed := 0
	for e in g.enemies:
		if String(e.st) == "form":
			formed += 1
	check("swarm: they swoop in and form up", g.all_formed() and formed == 32 and g.lives == 3, "%d formed" % formed)
	var a: Vector2 = g.slot_pos(Vector2i(3, 0))
	for k in 30:
		g.step(ArcadeInput.new())
	check("swarm: the formation breathes in and out", a.distance_to(g.slot_pos(Vector2i(3, 0))) > 0.3)
	# Scoring.
	_sd_calm(g)
	var before := g.score
	_sd_shoot(g, _sd_first(g, "zip"))
	check("swarm: a Zipper in formation is 50", g.score - before == 50 and g.enemies.size() == 31, str(g.score - before))
	before = g.score
	_sd_shoot(g, _sd_first(g, "manta"))
	check("swarm: a Manta in formation is 80", g.score - before == 80, str(g.score - before))
	var sn: Dictionary = _sd_first(g, "snatch")
	before = g.score
	_sd_shoot(g, sn)
	check("swarm: a Snatcher takes two hits", g.score == before and int(sn.hp) == 1 and g.enemies.has(sn))
	_sd_shoot(g, sn)
	check("swarm: ... and is 150 in formation", g.score - before == 150 and not g.enemies.has(sn), str(g.score - before))
	var z: Dictionary = _sd_first(g, "zip")
	g._send_dive(z, Vector2.ZERO, PackedVector2Array())
	for k in 20:
		g.step(ArcadeInput.new())
	check("swarm: aliens peel off and dive", String(z.st) == "dive" and float(z.p.y) > g.ROW_Y)
	before = g.score
	_sd_shoot(g, z)
	check("swarm: a diving Zipper is 100", g.score - before == 100, str(g.score - before))
	var m: Dictionary = _sd_first(g, "manta")
	g._send_dive(m, Vector2.ZERO, PackedVector2Array())
	g.step(ArcadeInput.new())
	before = g.score
	_sd_shoot(g, m)
	check("swarm: a diving Manta is 160", g.score - before == 160, str(g.score - before))
	g.dive_t = 0.01
	g.step(ArcadeInput.new())
	var divers := 0
	for e in g.enemies:
		if g.diving(e):
			divers += 1
	check("swarm: dives start on their own", divers >= 1)
	for k in 400:
		g.step(ArcadeInput.new())
		if g.ship_st != "ok":
			break
	# Bolts and rams.
	_sd_calm(g)
	g.lives = 3
	g.ship_st = "ok"
	for e in g.enemies:
		if g.diving(e):
			e.st = "to_slot"
	var lv: int = g.lives
	g.bolts.append({"p": Vector2(g.px, g.PY - 12.0), "v": Vector2(0, 150)})
	for k in 10:
		g.step(ArcadeInput.new())
	check("swarm: an alien bolt destroys the fighter", g.lives == lv - 1 and g.ship_st == "dead")
	for k in 200:
		g.step(ArcadeInput.new())
		if g.ship_st == "ok":
			break
	check("swarm: then a new fighter", g.ship_st == "ok" and is_equal_approx(float(g.px), g.VW * 0.5))
	_sd_calm(g)
	z = _sd_first(g, "zip")
	z.st = "dive"
	z.p = Vector2(g.px, g.PY - 4.0)
	z.path = PackedVector2Array([Vector2(g.px, g.PY - 2.0), Vector2(g.px, g.PY + 40.0)])
	z.pi = 0
	var n0: int = g.enemies.size()
	g.step(ArcadeInput.new())
	check("swarm: a diver that rams the fighter goes down with it", g.enemies.size() == n0 - 1 and g.ship_st == "dead")
	for k in 200:
		g.step(ArcadeInput.new())
		if g.ship_st == "ok":
			break
	# Capture and rescue.
	_sd_calm(g)
	g.lives = 3
	sn = _sd_first(g, "snatch")
	g._send_web(sn)
	for k in 300:
		g.step(ArcadeInput.new())
		if g.ship_st == "captured":
			break
	check("swarm: a Snatcher's net catches the fighter", g.ship_st == "captured" and String(sn.st) == "web")
	for k in 120:
		g.step(ArcadeInput.new())
	check("swarm: it carries the fighter off (one fighter lost)", bool(sn.cocoon) and g.lives == 2 and g.ship_st == "gone")
	for k in 400:
		g.step(ArcadeInput.new())
		if g.ship_st == "ok" and String(sn.st) == "form":
			break
	check("swarm: a new fighter comes; the captive waits in the formation", g.ship_st == "ok" and String(sn.st) == "form" and bool(sn.cocoon))
	_sd_calm(g)
	g._send_dive(sn, Vector2.ZERO, PackedVector2Array())
	g.step(ArcadeInput.new())
	sn.hp = 1
	_sd_shoot(g, sn)
	check("swarm: shooting it on a dive frees the fighter", not g.rescue.is_empty())
	for k in 300:
		g.step(ArcadeInput.new())
		if g.twin:
			break
	check("swarm: the freed fighter docks: twin fighters", g.twin and g.rescued == 1 and g.lives == 2)
	_sd_calm(g)
	var fire := ArcadeInput.new()
	fire.a = true
	g.step(fire)
	check("swarm: twin fighters fire two bolts at once", g.shots.size() == 2)
	_sd_calm(g)
	g.bolts.append({"p": Vector2(g.px, g.PY - 12.0), "v": Vector2(0, 150)})
	for k in 10:
		g.step(ArcadeInput.new())
	check("swarm: a hit on a twin costs one fighter, not a life", not g.twin and g.lives == 2 and g.ship_st == "ok")
	# Clearing stages; the Glimmer Run.
	_sd_calm(g)
	g.enemies.clear()
	g.step(ArcadeInput.new())
	check("swarm: no aliens left clears the stage", g.clear_t > 0.0)
	for k in 110:
		g.step(ArcadeInput.new())
	check("swarm: stage 2", g.level == 2 and not g.bonus and g.queue.size() == 32)
	g.queue.clear()
	g.enemies.clear()
	for k in 400:
		g.step(ArcadeInput.new())
		if g.level == 3:
			break
	check("swarm: stage 3 is a Glimmer Run with 40 fly-bys", g.level == 3 and g.bonus and g.queue.size() == 40)
	g.clock = 999.0
	g.step(ArcadeInput.new())
	check("swarm: ... all 40 can be out at once", g.enemies.size() == 40)
	before = g.score
	while not g.enemies.is_empty():
		g._hit(0)
	var hits_pts: int = g.score - before
	for k in 200:
		g.step(ArcadeInput.new())
		if g.clear_t > 0.0:
			break
	check("swarm: 100 a hit, 800 a whole group, 5,000 for all 40", hits_pts == 40 * 100 + 5 * 800 and g.score - before == hits_pts + 5000, "%d %d" % [hits_pts, g.score - before])
	for k in 400:
		g.step(ArcadeInput.new())
		if g.level == 4:
			break
	check("swarm: then stage 4", g.level == 4 and not g.bonus)
	g.level = 6
	g._start_stage()
	var shot_at := false
	var flew := 0
	for k in 60 * 9:
		g.step(ArcadeInput.new())
		flew = maxi(flew, g.enemies.size())
		if not g.bolts.is_empty() or g.ship_st != "ok":
			shot_at = true
	check("swarm: nobody shoots or dives in a Glimmer Run (stage 6)", g.bonus and not shot_at and flew > 0)
	g.level = 4
	g._start_stage()
	# Extra fighters, game over.
	g.clock = 999.0
	g.step(ArcadeInput.new())
	_sd_calm(g)
	lv = g.lives
	g.score = 19990
	_sd_shoot(g, g.enemies[0])
	check("swarm: extra fighter at 20,000", g.lives == lv + 1)
	g.lives = 1
	_sd_calm(g)
	g.bolts.append({"p": Vector2(g.px, g.PY - 12.0), "v": Vector2(0, 150)})
	for k in 200:
		g.step(ArcadeInput.new())
	check("swarm: game over after the last fighter", g.over)
	g.free()
	# Scripted play-through: the bot clears stage 1.
	var g2: ArcadeGame = ArcadeCatalog.make("swarm_dive")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("swarm: bot clears stage 1", g2.level >= 2 and g2.shot_down >= 32, "stage %d down %d" % [g2.level, g2.shot_down])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("swarm_dive")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1200:
		g3.step(ArcadeInput.new())
	check("swarm: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Shard Storm (asteroid field)
func _ss_calm(g: ArcadeGame) -> void:
	g.hunter_t = 999.0
	g.hunters.clear()
	g.hbolts.clear()
	g.shots.clear()
	g.fire_cd = 0.0
	for r in g.rocks:
		r.v = Vector2.ZERO


func _ss_ship(g: ArcadeGame, at := Vector2(160, 120)) -> void:
	g.ship = {"p": at, "v": Vector2.ZERO, "a": 0.0, "alive": true, "inv": 0.0, "thrust": false}
	g.warp_t = 0.0
	g.warp_cool = 0.0


func game_shard_storm() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("shard_storm")
	g.setup(3, false)
	var far := true
	var big := true
	for r in g.rocks:
		far = far and g.wrap_delta(g.ship.p, r.p).length() > 60.0
		big = big and int(r.size) == 3
	check("storm: wave 1 has 4 big shards, away from the ship; 3 ships", g.rocks.size() == 4 and far and big and g.lives == 3)
	check("storm: the full screen clips it to its view (it wraps round the edges)", g.clip_view)
	_ss_calm(g)
	_ss_ship(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	check("storm: Left/Right turn the ship", float(g.ship.a) > 2.0)
	_ss_ship(g)
	inp.dir = Vector2(0, -1)
	for k in 30:
		g.step(inp)
	check("storm: Up thrusts the way it faces", float(g.ship.v.y) < -50.0 and float(g.ship.p.y) < 115.0 and absf(float(g.ship.v.x)) < 1.0)
	var v0: float = Vector2(g.ship.v).length()
	inp.clear()
	for k in 120:
		g.step(inp)
	check("storm: it drifts and slowly loses speed", Vector2(g.ship.v).length() < v0 * 0.5 and Vector2(g.ship.v).length() > 1.0)
	for r in g.rocks:
		r.p = Vector2(160, 200)
	_ss_ship(g, Vector2(318, 100))
	g.ship.v = Vector2(100, 0)
	for k in 5:
		g.step(inp)
	check("storm: the ship wraps round the edges", float(g.ship.p.x) < 10.0)
	_ss_ship(g)
	inp.dir = Vector2(1, 0)
	inp.analog = true
	for k in 60:
		g.step(inp)
	check("storm: a joystick points the ship and, pushed far, thrusts it", absf(wrapf(float(g.ship.a) - PI * 0.5, -PI, PI)) < 0.1 and float(g.ship.v.x) > 20.0)
	_ss_ship(g)
	inp.dir = Vector2(0.4, 0)
	for k in 60:
		g.step(inp)
	check("storm: a gentle push only turns it", Vector2(g.ship.v).length() < 0.01 and float(g.ship.a) > 1.2)
	# Firing.
	_ss_ship(g)
	_ss_calm(g)
	for r in g.rocks:
		r.p = Vector2(5, 5)
	inp.clear()
	inp.a = true
	inp.a_just = true
	g.step(inp)
	var one: int = g.shots.size()
	inp.a_just = false
	var held := 0
	for k in 45:
		g.step(inp)
		held = maxi(held, g.shots.size())
	var most := 0
	for k in 40:
		inp.a = k % 4 == 0
		inp.a_just = inp.a
		g.step(inp)
		most = maxi(most, g.shots.size())
	check("storm: tap fires; holding keeps firing; quick taps reach 5 shots at most", one == 1 and held >= 4 and most == 5, "held %d most %d" % [held, most])
	inp.clear()
	for k in 60:
		g.step(inp)
	check("storm: shots fade after a moment", g.shots.is_empty())
	# Splitting.
	g.rocks.clear()
	_ss_ship(g)
	var rk: Dictionary = g.add_rock(Vector2(160, 60), 3)
	rk.v = Vector2.ZERO
	var before := g.score
	inp.a = true
	inp.a_just = true
	for k in 30:
		g.step(inp)
		inp.a = false
		inp.a_just = false
		if g.rocks.size() != 1:
			break
	var sizes: Array = []
	for r in g.rocks:
		sizes.append(int(r.size))
	check("storm: a big shard is 20 and splits into two", g.score - before == 20 and sizes == [2, 2], str(sizes))
	_ss_calm(g)
	var med: Dictionary = g.rocks[0]
	before = g.score
	g.shots.append({"p": Vector2(med.p), "v": Vector2(0, -300), "life": 0.5})
	g.step(ArcadeInput.new())
	check("storm: a middle one is 50 and splits too", g.score - before == 50 and g.rocks.size() == 3)
	var small: Dictionary = {}
	for r in g.rocks:
		if int(r.size) == 1:
			small = r
	_ss_calm(g)
	small.p = Vector2(260, 60)
	before = g.score
	var n_before: int = g.rocks.size()
	g.shots.append({"p": Vector2(small.p), "v": Vector2(0, -300), "life": 0.5})
	g.step(ArcadeInput.new())
	check("storm: a small one is 100 and turns to dust", g.score - before == 100 and g.rocks.size() == n_before - 1)
	# Crashes, safe respawn.
	_ss_calm(g)
	_ss_ship(g)
	var lv: int = g.lives
	var hit: Dictionary = g.rocks[0]
	hit.p = Vector2(g.ship.p)
	g.step(ArcadeInput.new())
	check("storm: hitting a shard wrecks the ship", g.lives == lv - 1 and not bool(g.ship.alive))
	var blocker: Dictionary = g.add_rock(Vector2(160, 120), 3)
	blocker.v = Vector2.ZERO
	for k in 200:
		g.step(ArcadeInput.new())
	check("storm: the next ship waits for a clear middle", not bool(g.ship.alive))
	g.rocks.erase(blocker)
	for r in g.rocks:
		r.p = Vector2(10, 10)
	g.step(ArcadeInput.new())
	check("storm: ... then appears, shielded for a moment", bool(g.ship.alive) and float(g.ship.inv) > 1.5)
	# Warp.
	_ss_calm(g)
	_ss_ship(g)
	inp.clear()
	inp.b_just = true
	g.step(inp)
	var after_warp: Vector2 = g.ship.p
	check("storm: WARP jumps somewhere else", after_warp != Vector2(160, 120) and g.warps == 1 and g.warp_t > 0.0)
	for k in 40:
		g.step(ArcadeInput.new())
	g.step(inp)
	check("storm: ... and needs a moment to recharge", g.warps == 1)
	# Rustlers.
	_ss_calm(g)
	_ss_ship(g)
	g.hunter_t = 0.01
	g.step(ArcadeInput.new())
	check("storm: Rustler saucers fly in", g.hunters.size() == 1 and String(g.hunters[0].kind) == "big")
	before = g.score
	g.shots.append({"p": Vector2(g.hunters[0].p), "v": Vector2(0, -300), "life": 0.5})
	g.step(ArcadeInput.new())
	check("storm: a big Rustler is 200", g.score - before == 200 and g.hunters.is_empty())
	g.hunters.append({"p": Vector2(100, 30), "v": Vector2(70, 0), "kind": "small", "fire_t": 99.0, "zig_t": 99.0})
	before = g.score
	g.shots.append({"p": Vector2(100, 30), "v": Vector2(0, -300), "life": 0.5})
	g.step(ArcadeInput.new())
	check("storm: a small one is 1,000", g.score - before == 1000)
	_ss_calm(g)
	_ss_ship(g)
	lv = g.lives
	g.hbolts.append({"p": Vector2(160, 110), "v": Vector2(0, 170), "life": 1.0})
	for k in 10:
		g.step(ArcadeInput.new())
	check("storm: Rustler shots wreck the ship", g.lives == lv - 1)
	# Waves, extra ship, game over.
	g.rocks.clear()
	_ss_ship(g)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.level == 2:
			break
	check("storm: no shards left: wave 2, with one more big shard", g.level == 2 and g.rocks.size() == 5)
	_ss_calm(g)
	_ss_ship(g)
	lv = g.lives
	g.score = 9990
	g.shots.append({"p": Vector2(g.rocks[0].p), "v": Vector2(0, -300), "life": 0.5})
	g.step(ArcadeInput.new())
	check("storm: extra ship at 10,000", g.lives == lv + 1)
	g.lives = 1
	_ss_calm(g)
	_ss_ship(g)
	g.rocks[0].p = Vector2(g.ship.p)
	for r in g.rocks.slice(1):
		r.p = Vector2(10, 10)
	for k in 150:
		g.step(ArcadeInput.new())
	check("storm: game over after the last ship", g.over)
	g.free()
	# Scripted play-through: the bot clears wave 1.
	var g2: ArcadeGame = ArcadeCatalog.make("shard_storm")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 60 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("storm: bot clears wave 1", g2.level >= 2, "wave %d smashed %d" % [g2.level, g2.smashed])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("shard_storm")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("storm: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Crystal Crawler (segmented-bug shooter)
func _cc_calm(g: ArcadeGame) -> void:
	g.skitter = {}
	g.seedpod = {}
	g.sparkwing = {}
	g.skitter_t = 999.0
	g.spark_t = 999.0
	g.zone_head_t = 999.0
	g.shot = Vector2(-1, -1)
	g.worm_t = 0.0


## A worm lying along a row, head first, moving dx.
func _cc_worm(g: ArcadeGame, c: int, r: int, n: int, dx: int) -> Array:
	var w: Array = []
	for k in n:
		var cc := c - dx * k
		w.append({"c": cc, "r": r, "pc": cc, "pr": r, "dx": dx, "dy": 1, "dive": false})
	return w


func _cc_fire_at(g: ArcadeGame, p: Vector2) -> void:
	g.shot = p + Vector2(0, 8)
	g.step(ArcadeInput.new())


func game_crystal_crawler() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("crystal_crawler")
	g.setup(5, false)
	var zone := 0
	for k: Vector2i in g.crystals:
		if k.y >= g.ZONE_TOP:
			zone += 1
	check("crawler: a field of 46 crystals, thinner in your patch; a 12-segment worm; 3 Harvesters",
		g.crystals.size() == 46 and zone < 12 and g.worms.size() == 1 and g.worms[0].size() == 12 and g.lives == 3)
	var shown := 0
	for k in 30:
		g._advance(g.worms[0])
	for sg: Dictionary in g.worms[0]:
		if int(sg.r) >= 0:
			shown += 1
	check("crawler: the worm unrolls from the top as it moves", shown >= 10)
	# Steering.
	_cc_calm(g)
	g.crystals.clear()
	var w := _cc_worm(g, 10, 5, 3, 1)
	g.worms = [w]
	g.crystals[Vector2i(11, 5)] = {"hp": 4, "charged": false}
	g._advance(w)
	check("crawler: a crystal in the way turns it down a row and back", int(w[0].r) == 6 and int(w[0].c) == 10 and int(w[0].dx) == -1)
	g._advance(w)
	check("crawler: ... and the body follows the head's path", int(w[1].c) == 10 and int(w[1].r) == 6 and int(w[2].c) == 10 and int(w[2].r) == 5)
	w = _cc_worm(g, g.COLS - 1, 3, 1, 1)
	g.worms = [w]
	g._advance(w)
	check("crawler: the edge turns it too", int(w[0].r) == 4 and int(w[0].dx) == -1)
	w = _cc_worm(g, 0, g.BOTTOM, 1, -1)
	g.worms = [w]
	g._advance(w)
	check("crawler: at the bottom it heads back up", int(w[0].r) == g.BOTTOM - 1 and int(w[0].dy) == -1)
	w[0].r = g.ZONE_TOP
	w[0].c = g.COLS - 1
	w[0].dx = 1
	g._advance(w)
	check("crawler: ... but only to the top of your patch, then down again", int(w[0].r) == g.ZONE_TOP + 1 and int(w[0].dy) == 1)
	g.crystals[Vector2i(6, 8)] = {"hp": 4, "charged": true}
	w = _cc_worm(g, 5, 8, 1, 1)
	g.worms = [w]
	for k in 4:
		g._advance(w)
	check("crawler: a charged crystal makes it dive straight down", int(w[0].r) == 12 and int(w[0].c) == 5)
	# Shooting segments.
	_cc_calm(g)
	g.crystals.clear()
	g.pp = g.cell_pos(Vector2i(2, g.BOTTOM))
	w = _cc_worm(g, 10, 5, 5, 1)
	g.worms = [w]
	var before := g.score
	_cc_fire_at(g, g.cell_pos(Vector2i(8, 5)))
	var ok_split: bool = g.worms.size() == 2 and g.worms[0].size() == 2 and g.worms[1].size() == 2
	check("crawler: a body segment is 10, leaves a crystal and splits the worm", g.score - before == 10 and g.crystals.has(Vector2i(8, 5)) and ok_split)
	before = g.score
	var hd: Dictionary = g.worms[1][0]
	_cc_fire_at(g, g.seg_pos(hd))
	check("crawler: a head is 100", g.score - before == 100 and g.worms.size() == 2 and g.worms[1].size() == 1)
	# Crystals.
	_cc_calm(g)
	g.worms = [_cc_worm(g, 2, 1, 1, 1)]
	g.crystals.clear()
	var ck := Vector2i(12, 10)
	g.crystals[ck] = {"hp": 4, "charged": false}
	before = g.score
	for k in 3:
		_cc_fire_at(g, g.cell_pos(ck))
	var left_hp: int = int(g.crystals[ck].hp) if g.crystals.has(ck) else -1
	_cc_fire_at(g, g.cell_pos(ck))
	check("crawler: a crystal takes four hits, then gives 1", left_hp == 1 and not g.crystals.has(ck) and g.score - before == 1)
	g.crystals[ck] = {"hp": 1, "charged": true}
	before = g.score
	_cc_fire_at(g, g.cell_pos(ck))
	check("crawler: a charged one gives 5", g.score - before == 5)
	# Moving.
	_cc_calm(g)
	g.crystals.clear()
	g.worms = [_cc_worm(g, 2, 1, 1, 1)]
	g.pp = g.cell_pos(Vector2i(12, g.BOTTOM))
	var inp := ArcadeInput.new()
	inp.dir = Vector2(0, -1)
	for k in 120:
		g.step(inp)
		_cc_calm(g)
	check("crawler: the Harvester stays in its patch", g.cell_of(g.pp).y == g.ZONE_TOP)
	g.pp = g.cell_pos(Vector2i(12, g.BOTTOM))
	g.crystals[Vector2i(14, g.BOTTOM)] = {"hp": 4, "charged": false}
	inp.dir = Vector2(1, 0)
	for k in 60:
		g.step(inp)
		_cc_calm(g)
	check("crawler: crystals block it", g.pp.x < g.cell_pos(Vector2i(14, 0)).x - 7.0 and g.pp.x > g.cell_pos(Vector2i(12, 0)).x + 2.0)
	g.crystals.clear()
	inp.clear()
	inp.a = true
	g.step(inp)
	var first: Vector2 = g.shot
	g.step(inp)
	check("crawler: one shot at a time", first.x >= 0.0 and g.shot.y < first.y)
	# Visitors.
	_cc_calm(g)
	g.pp = g.cell_pos(Vector2i(12, g.BOTTOM))
	g.skitter = {"p": g.pp + Vector2(18, -6), "v": Vector2(1, 1), "dir_x": 1.0, "t": 9.0}
	before = g.score
	_cc_fire_at(g, Vector2(g.skitter.p))
	check("crawler: a Skitterbot shot up close is 900", g.score - before == 900)
	g.skitter = {"p": g.pp + Vector2(80, -40), "v": Vector2(1, 1), "dir_x": 1.0, "t": 9.0}
	before = g.score
	_cc_fire_at(g, Vector2(g.skitter.p))
	check("crawler: ... and 300 from afar", g.score - before == 300)
	_cc_calm(g)
	g.seedpod = {"p": Vector2(60, 100), "hits": 0, "speed": 90.0, "last_r": -1}
	before = g.score
	_cc_fire_at(g, Vector2(g.seedpod.p))
	var faster: bool = not g.seedpod.is_empty() and float(g.seedpod.speed) > 150.0
	_cc_fire_at(g, Vector2(g.seedpod.p))
	check("crawler: a Seedpod takes two hits (the first speeds it up) for 200", faster and g.seedpod.is_empty() and g.score - before == 200)
	_cc_calm(g)
	g.crystals.clear()
	g.level = 2
	g.pp = g.cell_pos(Vector2i(0, g.BOTTOM))
	g.seedpod = {"p": Vector2(g.cell_pos(Vector2i(16, 0)).x, g.TOP), "hits": 0, "speed": 90.0, "last_r": -1}
	for k in 300:
		g.step(ArcadeInput.new())
		if g.seedpod.is_empty():
			break
	var sown := 0
	for k: Vector2i in g.crystals:
		if k.x == 16:
			sown += 1
	check("crawler: Seedpods sow crystals as they fall", sown >= 2, "sown %d" % sown)
	g.level = 1
	_cc_calm(g)
	g.crystals.clear()
	g.crystals[Vector2i(10, 6)] = {"hp": 4, "charged": false}
	g.sparkwing = {"p": Vector2(60, g.cell_pos(Vector2i(0, 6)).y), "dx": 1.0}
	for k in 120:
		g.step(ArcadeInput.new())
	check("crawler: a Sparkwing charges the crystals it passes", bool(g.crystals[Vector2i(10, 6)].charged))
	before = g.score
	_cc_fire_at(g, Vector2(g.sparkwing.p))
	check("crawler: a Sparkwing is 1,000", g.score - before == 1000)
	# Heads from the sides while the worm is in your patch.
	_cc_calm(g)
	g.crystals.clear()
	g.worms = [_cc_worm(g, 4, g.ZONE_TOP + 1, 3, 1)]
	g.pp = g.cell_pos(Vector2i(20, g.ZONE_TOP))
	g.zone_head_t = 0.01
	g.step(ArcadeInput.new())
	check("crawler: with the worm in your patch, a fresh head crawls in from a side", g.worms.size() == 2 and g.worms[1].size() == 1)
	# Losing a Harvester.
	_cc_calm(g)
	g.crystals.clear()
	g.crystals[Vector2i(3, 3)] = {"hp": 2, "charged": false}
	g.crystals[Vector2i(5, 3)] = {"hp": 4, "charged": true}
	g.crystals[Vector2i(7, 3)] = {"hp": 4, "charged": false}
	g.pp = g.cell_pos(Vector2i(12, g.BOTTOM))
	var lv: int = g.lives
	g.worms = [_cc_worm(g, 12, g.BOTTOM, 2, 1)]
	g.step(ArcadeInput.new())
	check("crawler: touching the worm costs a Harvester", g.lives == lv - 1 and not g.alive)
	before = g.score
	for k in 200:
		g.step(ArcadeInput.new())
		if g.alive:
			break
	check("crawler: then chipped and charged crystals are mended, 5 each", g.score - before == 10 and int(g.crystals[Vector2i(3, 3)].hp) == 4 and not bool(g.crystals[Vector2i(5, 3)].charged))
	check("crawler: ... and the wave starts again with a whole worm", g.alive and g.worms.size() == 1 and g.worms[0].size() == 12)
	_cc_calm(g)
	lv = g.lives
	g.skitter = {"p": g.pp, "v": Vector2(1, 1), "dir_x": 1.0, "t": 9.0}
	g.step(ArcadeInput.new())
	check("crawler: so does a Skitterbot", g.lives == lv - 1)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.alive:
			break
	# Waves, extra Harvester, game over.
	_cc_calm(g)
	g.worms = []
	var lvl: int = g.level
	for k in 120:
		g.step(ArcadeInput.new())
	check("crawler: no worm left: next wave, one more loose head", g.level == lvl + 1 and g.worms.size() == lvl + 1 and g.worms[0].size() == 12 - lvl)
	_cc_calm(g)
	g.crystals.clear()
	g.worms = [_cc_worm(g, 2, 1, 1, 1)]
	g.crystals[ck] = {"hp": 1, "charged": false}
	g.score = 11999
	lv = g.lives
	_cc_fire_at(g, g.cell_pos(ck))
	check("crawler: extra Harvester at 12,000", g.lives == lv + 1)
	g.lives = 1
	_cc_calm(g)
	g.worms = [_cc_worm(g, g.cell_of(g.pp).x, g.cell_of(g.pp).y, 1, 1)]
	for k in 200:
		g.step(ArcadeInput.new())
	check("crawler: game over after the last Harvester", g.over)
	g.free()
	# Scripted play-through: the bot clears wave 1.
	var g2: ArcadeGame = ArcadeCatalog.make("crystal_crawler")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("crawler: bot clears wave 1", g2.level >= 2, "wave %d segments %d" % [g2.level, g2.segs_hit])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("crystal_crawler")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("crawler: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Krell's Rig (ladder platformer)
func _kr_calm(g: ArcadeGame) -> void:
	g.drums.clear()
	g.sparks.clear()
	g.throw_t = 999.0
	g.lift_t = 0.0
	g.spark_t = 999.0
	g.bonus_t = 999.0


func _kr_place(g: ArcadeGame, gi: int, x: float) -> void:
	g.pg = gi
	g.px = x
	g.py = g.y_at(gi, x)
	g.pst = "walk"
	g.wrench_t = 0.0


func _kr_hold(g: ArcadeGame, inp: ArcadeInput, n: int) -> void:
	for k in n:
		g.step(inp)
		inp.a_just = false


func _kr_drum(g: ArcadeGame, gi: int, x: float, dir: float, blue := false) -> Dictionary:
	var d := {"p": Vector2(x, g.y_at(gi, x) - g.DRUM_R), "mode": "roll", "g": gi, "lad": -1, "dir": dir, "vy": 0.0, "blue": blue, "rot": 0.0, "vx": 0.0}
	g.drums.append(d)
	return d


func game_krells_rig() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("krells_rig")
	g.setup(2, false)
	check("rig: the Fuel Rig first, Krell at the bottom, 3 lives, 5,000 bonus",
		g.stage == "rig" and g.girders.size() == 7 and g.pg == 0 and g.lives == 3 and g.bonus == 5000)
	_kr_calm(g)
	g.items.clear()
	_kr_place(g, 0, 100.0)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_kr_hold(g, inp, 60)
	check("rig: Krell walks, following the slope", g.px > 135.0 and absf(g.py - g.y_at(0, g.px)) < 0.01)
	_kr_place(g, 0, 70.0)
	inp.dir = Vector2(0, -1)
	_kr_hold(g, inp, 60)
	check("rig: broken ladders can't be climbed", g.pst == "walk" and g.pg == 0)
	_kr_place(g, 0, 178.0)
	_kr_hold(g, inp, 120)
	check("rig: a whole ladder takes him up to the next girder", g.pg == 1 and g.pst == "walk" and absf(g.px - 180.0) < 0.1)
	inp.dir = Vector2(0, 1)
	_kr_hold(g, inp, 120)
	check("rig: ... and back down", g.pg == 0)
	inp.clear()
	inp.a_just = true
	g.step(inp)
	var went_up: bool = g.pst == "jump"
	inp.a_just = false
	_kr_hold(g, inp, 60)
	check("rig: JUMP hops and lands him back on his girder", went_up and g.pst == "walk" and g.pg == 0)
	# Drums.
	_kr_calm(g)
	_kr_place(g, 0, 120.0)
	var before := g.score
	_kr_drum(g, 0, 140.0, -1.0)
	inp.clear()
	for k in 60:
		var d: Dictionary = g.drums[0] if not g.drums.is_empty() else {}
		inp.a_just = not d.is_empty() and Vector2(d.p).x - g.px <= 19.0 and Vector2(d.p).x > g.px and g.pst == "walk"
		g.step(inp)
	check("rig: jumping a drum is 100", g.score - before == 100 and g.pst == "walk")
	_kr_calm(g)
	_kr_place(g, 0, 120.0)
	before = g.score
	_kr_drum(g, 0, 132.0, -1.0)
	_kr_drum(g, 0, 145.0, -1.0)
	inp.clear()
	inp.a_just = true
	g.step(inp)
	inp.a_just = false
	_kr_hold(g, inp, 50)
	check("rig: two in one jump is 300", g.score - before == 300, "got %d" % (g.score - before))
	_kr_calm(g)
	var dr := _kr_drum(g, 1, 100.0, 1.0)
	_kr_place(g, 3, 100.0)
	for k in 60:
		g.step(ArcadeInput.new())
	check("rig: drums roll downhill", Vector2(dr.p).x > 140.0)
	for k in 200:
		g.step(ArcadeInput.new())
		if int(dr.g) == 0:
			break
	check("rig: ... fall off the end onto the girder below", int(dr.g) == 0 and String(dr.mode) == "roll")
	_kr_calm(g)
	_kr_place(g, 3, 100.0)
	_kr_drum(g, 0, 40.0, -1.0, true)
	for k in 60:
		g.step(ArcadeInput.new())
	check("rig: a blue drum in the fuel cell lets loose a Sparkling", g.drums.is_empty() and g.sparks.size() == 1 and g.cell_lit)
	_kr_calm(g)
	g.throw_t = 0.01
	for k in 60:
		g.step(ArcadeInput.new())
	check("rig: the Troll rolls drums from the top", g.drums.size() == 1 and int(g.drums[0].g) == g.troll_g)
	# The plasma wrench and items.
	_kr_calm(g)
	g._restart_stage()
	_kr_calm(g)
	var wr: Dictionary = g.items[0]
	_kr_place(g, 1, Vector2(wr.p).x - 10.0)
	inp.clear()
	inp.dir = Vector2(1, 0)
	_kr_hold(g, inp, 30)
	check("rig: walking into the wrench picks it up", g.wrench_t > 8.0 and not g.items.has(wr))
	inp.clear()
	inp.a_just = true
	g.step(inp)
	check("rig: no jumping with the wrench", g.pst == "walk")
	before = g.score
	_kr_drum(g, 1, g.px - 30.0, 1.0)
	inp.clear()
	_kr_hold(g, inp, 60)
	check("rig: the wrench smashes drums (300 or 800)", g.drums.is_empty() and (g.score - before == 300 or g.score - before == 800) and g.pst == "walk")
	g.wrench_t = 0.0
	var scarf: Dictionary = {}
	for it in g.items:
		if String(it.kind) == "scarf":
			scarf = it
	_kr_place(g, 3, Vector2(scarf.p).x)
	before = g.score
	g.step(ArcadeInput.new())
	check("rig: Comet's scarf is 300 on the first rig", g.score - before == 300)
	# Dangers.
	g.lives = 9
	_kr_calm(g)
	_kr_place(g, 0, 120.0)
	var lv: int = g.lives
	_kr_drum(g, 0, 121.0, -1.0)
	g.step(ArcadeInput.new())
	check("rig: a drum costs a life", g.lives == lv - 1 and g.pst == "dead")
	for k in 200:
		g.step(ArcadeInput.new())
		if g.pst == "walk":
			break
	check("rig: ... and the rig starts again from the bottom", g.pst == "walk" and g.pg == 0 and g.drums.is_empty())
	_kr_calm(g)
	_kr_place(g, 1, 215.0)
	lv = g.lives
	inp.clear()
	inp.dir = Vector2(1, 0)
	_kr_hold(g, inp, 120)
	check("rig: walking off a girder is too far to fall", g.lives == lv - 1)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.pst == "walk":
			break
	_kr_calm(g)
	g.bonus = 100
	g.bonus_t = 0.01
	lv = g.lives
	g.step(ArcadeInput.new())
	check("rig: the bonus counts down; at 0 Krell is out of time", g.bonus == 0 and g.lives == lv - 1)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.pst == "walk":
			break
	# The rescue and the Pump Deck.
	_kr_calm(g)
	_kr_place(g, 5, 138.0)
	before = g.score
	var bonus: int = g.bonus
	inp.clear()
	inp.dir = Vector2(0, -1)
	_kr_hold(g, inp, 120)
	check("rig: reaching Comet wins the bonus", g.rescues == 1 and g.score - before == bonus,
		"rescues %d got %d bonus %d pst %s pg %d py %.1f px %.1f lives %d" % [g.rescues, g.score - before, bonus, g.pst, g.pg, g.py, g.px, g.lives])
	for k in 200:
		g.step(ArcadeInput.new())
		if g.level == 2:
			break
	check("rig: next comes the Pump Deck", g.level == 2 and g.stage == "deck" and g.girders.size() == 9 and g.pg == 0)
	_kr_calm(g)
	_kr_place(g, 1, 40.0)
	inp.clear()
	_kr_hold(g, inp, 60)
	check("rig: conveyor belts carry Krell along", g.px > 55.0)
	_kr_place(g, 1, 97.0)
	inp.dir = Vector2(1, 0)
	inp.a_just = true
	g.step(inp)
	inp.a_just = false
	inp.dir = Vector2.ZERO
	_kr_hold(g, inp, 60)
	check("rig: gaps can be jumped", g.pg == 2 and g.pst == "walk")
	_kr_calm(g)
	g.spark_t = 0.01
	g.step(ArcadeInput.new())
	check("rig: the pump lets out Sparklings on the deck", g.sparks.size() == 1)
	_kr_calm(g)
	_kr_place(g, 0, 120.0)
	lv = g.lives
	g.sparks.append({"p": Vector2(121.0, g.py - 5.0), "mode": "walk", "g": 0, "lad": -1, "dir": -1.0, "t": 1.0})
	g.step(ArcadeInput.new())
	check("rig: Sparklings are deadly too", g.lives == lv - 1)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.pst == "walk":
			break
	# Extra life and game over.
	_kr_calm(g)
	lv = g.lives
	g.score = 9900
	g.add_score(100)
	g.step(ArcadeInput.new())
	check("rig: extra life at 10,000", g.lives == lv + 1)
	g.lives = 1
	_kr_calm(g)
	_kr_drum(g, g.pg, g.px, 1.0)
	for k in 200:
		g.step(ArcadeInput.new())
	check("rig: game over after the last life", g.over)
	g.free()
	# Scripted play-through: the bot rescues Comet from the first rig.
	var g2: ArcadeGame = ArcadeCatalog.make("krells_rig")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.rescues < 1:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("rig: bot climbs the Fuel Rig and rescues Comet", g2.rescues >= 1, "level %d lives %d" % [g2.level, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("krells_rig")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1200:
		g3.step(ArcadeInput.new())
	check("rig: attract mode plays itself, silently", g3.pg > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Orbit Hop (road-and-river crossing)
func _oh_place(g: ArcadeGame, r: int, x: float) -> void:
	g.row = r
	g.bx = x
	g.hop_t = 0.0
	g.alive = true
	g.life_t = g.LIFE_SECS


## An x on row r where Bleep-0 would find `what` next step (-1 if none).
func _oh_find(g: ArcadeGame, r: int, what: String, lo := 12.0, hi := 228.0) -> float:
	var x := lo
	while x <= hi:
		if String(g.ground(r, x, g.clock + ArcadeGame.STEP).what) == what and String(g.ground(r, x, g.clock + ArcadeGame.STEP * 12.0).what) == what:
			return x
		x += 2.0
	return -1.0


func _oh_hop(g: ArcadeGame, d: Vector2i) -> void:
	var inp := ArcadeInput.new()
	inp.turn = d
	g.step(inp)
	for k in 12:
		g.step(ArcadeInput.new())
		if g.hop_t <= 0.0:
			break


func game_orbit_hop() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("orbit_hop")
	g.setup(3, false)
	check("hop: Bleep-0 starts on the pad, 3 robots, 30 seconds, five empty bays",
		g.row == g.START and g.lives == 3 and is_equal_approx(g.life_t, 30.0) and not g.filled.has(true))
	g.bug_t = 999.0
	g.snap_t = 999.0
	g.lives = 9
	# Hopping on the safe ledge.
	_oh_place(g, g.MEDIAN, 120.0)
	g.best_row = g.MEDIAN
	var before := g.score
	_oh_place(g, g.START, 120.0)
	g.best_row = g.START
	var lane: Dictionary = g.lane_for(13)
	# Wait for a gap on row 13 above us, then hop.
	for k in 400:
		if String(g.ground(13, 120.0, g.clock + ArcadeGame.STEP * 10.0).what) == "safe" and String(g.ground(13, 120.0, g.clock + ArcadeGame.STEP * 30.0).what) == "safe":
			break
		g.step(ArcadeInput.new())
	_oh_hop(g, Vector2i(0, -1))
	check("hop: a hop moves one row up and scores 10", g.row == 13 and g.alive and g.score - before == 10)
	_oh_place(g, g.MEDIAN, 120.0)
	g.best_row = g.MEDIAN
	before = g.score
	_oh_hop(g, Vector2i(1, 0))
	check("hop: sideways hops move one space (no points)", is_equal_approx(g.bx, 136.0) and g.score == before)
	_oh_place(g, g.MEDIAN, 230.0)
	_oh_hop(g, Vector2i(1, 0))
	check("hop: the edge stops it", g.bx <= g.VW - 8.0 and g.alive)
	_oh_place(g, g.MEDIAN, 120.0)
	var inp := ArcadeInput.new()
	inp.dir4 = Vector2i(-1, 0)
	inp.dir = Vector2(-1, 0)
	for k in 60:
		g.step(inp)
	check("hop: holding a direction keeps hopping", g.bx < 90.0, "x %.1f" % g.bx)
	_oh_place(g, g.START, 120.0)
	g.best_row = g.START
	inp.clear()
	inp.tap = true
	g.step(inp)
	check("hop: a tap hops forward", g.hop_t > 0.0 and g.row == 13)
	for k in 12:
		g.step(ArcadeInput.new())
	# Traffic.
	_oh_place(g, g.START, 120.0)
	var lv: int = g.lives
	var hx := _oh_find(g, 11, "hit")
	_oh_place(g, 11, hx)
	g.step(ArcadeInput.new())
	check("hop: traffic costs a robot", hx > 0.0 and not g.alive and g.lives == lv - 1 and g.dead_why == "hit")
	for k in 120:
		g.step(ArcadeInput.new())
	check("hop: the next robot starts on the pad", g.alive and g.row == g.START)
	# The stream.
	lv = g.lives
	var wx := _oh_find(g, 3, "stream")
	_oh_place(g, 3, wx)
	g.step(ArcadeInput.new())
	check("hop: the stream itself costs a robot", wx > 0.0 and g.lives == lv - 1 and g.dead_why == "stream")
	for k in 120:
		g.step(ArcadeInput.new())
	var rx := _oh_find(g, 4, "ride", 60.0, 180.0)
	_oh_place(g, 4, rx)
	for k in 30:
		g.step(ArcadeInput.new())
	check("hop: comets carry Bleep-0 along", rx > 0.0 and g.alive and g.bx > rx + 10.0)
	lv = g.lives
	var ex := _oh_find(g, 2, "ride", 200.0, 228.0)
	_oh_place(g, 2, ex)
	for k in 120:
		g.step(ArcadeInput.new())
		if not g.alive:
			break
	check("hop: riding off the edge costs a robot", ex > 0.0 and g.lives == lv - 1 and g.dead_why in ["away", "stream"])
	for k in 120:
		g.step(ArcadeInput.new())
	var rock: Dictionary = g.lane_for(1)
	var sunk := false
	var seen := false
	for k in 600:
		var tt: float = float(k) * 0.02
		sunk = sunk or g.phased(rock, 0, tt)
		seen = seen or not g.phased(rock, 0, tt)
	check("hop: gold-rimmed rocks sink now and then", sunk and seen and not g.phased(rock, 1, 4.9))
	# Docking.
	_oh_place(g, 1, g.BAYS[2])
	g.life_t = 20.5
	before = g.score
	inp.clear()
	inp.turn = Vector2i(0, -1)
	g.step(inp)
	for k in 12:
		g.step(ArcadeInput.new())
		if g.row == g.START:
			break
	check("hop: docking fills the bay for 50 + 10 a second left", bool(g.filled[2]) and g.docked == 1 and g.score - before == 250 and g.row == g.START,
		"got %d" % (g.score - before))
	lv = g.lives
	_oh_place(g, 1, g.BAYS[2])
	_oh_hop(g, Vector2i(0, -1))
	check("hop: a filled bay is a wall", g.lives == lv - 1 and g.dead_why == "wall")
	for k in 120:
		g.step(ArcadeInput.new())
	lv = g.lives
	_oh_place(g, 1, 48.0)
	_oh_hop(g, Vector2i(0, -1))
	check("hop: so is the wall between bays", g.lives == lv - 1 and g.dead_why == "wall")
	for k in 120:
		g.step(ArcadeInput.new())
	g.bug_bay = 0
	g.bug_t = 999.0
	_oh_place(g, 1, g.BAYS[0])
	g.life_t = 10.2
	before = g.score
	_oh_hop(g, Vector2i(0, -1))
	check("hop: a glimmer bug adds 200", bool(g.filled[0]) and g.score - before == 50 + 100 + 200)
	g.level = 2
	g.snap_bay = 4
	g.snap_t = 999.0
	lv = g.lives
	_oh_place(g, 1, g.BAYS[4])
	_oh_hop(g, Vector2i(0, -1))
	check("hop: a snapper in a bay costs a robot", g.lives == lv - 1 and g.dead_why == "snapper" and not bool(g.filled[4]))
	for k in 120:
		g.step(ArcadeInput.new())
	g.snap_bay = -1
	g.level = 1
	# The clock.
	lv = g.lives
	_oh_place(g, g.MEDIAN, 120.0)
	g.life_t = 0.01
	g.step(ArcadeInput.new())
	check("hop: running out of time costs a robot", g.lives == lv - 1 and g.dead_why == "time")
	for k in 120:
		g.step(ArcadeInput.new())
	# A full orbit.
	g.lives = 5
	var speed0: float = float(g.lane_for(10).speed)
	before = g.score
	for i in [1, 3, 4]:
		_oh_place(g, 1, g.BAYS[i])
		_oh_hop(g, Vector2i(0, -1))
	check("hop: all five docked: +1,000", g.docked == 5 and g.score - before >= 1000 + 3 * 50)
	for k in 200:
		g.step(ArcadeInput.new())
		if g.level == 2:
			break
	check("hop: ... and the next orbit is faster", g.level == 2 and not g.filled.has(true) and float(g.lane_for(10).speed) > speed0)
	lv = g.lives
	g.score = 19950
	g.bug_bay = -1
	_oh_place(g, 1, g.BAYS[2])
	_oh_hop(g, Vector2i(0, -1))
	check("hop: extra robot at 20,000", g.lives == lv + 1)
	g.lives = 1
	_oh_place(g, 11, _oh_find(g, 11, "hit"))
	for k in 150:
		g.step(ArcadeInput.new())
	check("hop: game over after the last robot", g.over)
	g.free()
	# Scripted play-through: the bot fills all five bays.
	var g2: ArcadeGame = ArcadeCatalog.make("orbit_hop")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("hop: bot docks all five robots on the first orbit", g2.level >= 2, "docked %d lives %d" % [g2.docked, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("orbit_hop")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("hop: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Light Lanes (light cycles)
## Clear the arena (blocks too) and mark the riders still in play.
func _ll_open(g: ArcadeGame) -> void:
	g.grid.fill(0)
	g.state = "play"
	g.state_t = 0.0
	for r in g.riders:
		if bool(r.alive):
			g.grid[g._idx(r.c)] = int(r.id) + 1


func _ll_put(g: ArcadeGame, i: int, c: Vector2i, d: Vector2i) -> void:
	var r: Dictionary = g.riders[i]
	if bool(r.alive) and g.grid[g._idx(r.c)] == i + 1:
		g.grid[g._idx(r.c)] = 0
	r.c = c
	r.d = d
	r.pts = [c]
	r.q = []
	r.acc = 0.0
	r.alive = true
	r.gone = false
	r.boosting = false
	g.grid[g._idx(c)] = i + 1


## Take a rider out of play quietly (no points, its wall gone).
func _ll_park(g: ArcadeGame, i: int) -> void:
	var r: Dictionary = g.riders[i]
	r.alive = false
	g._clear_trail(r)


func _ll_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func _ll_count(g: ArcadeGame, v: int) -> int:
	var n := 0
	for k in g.grid.size():
		if g.grid[k] == v:
			n += 1
	return n


func game_light_lanes() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("light_lanes")
	g.setup(3, false)
	check("lanes: round 1: you and one rival, 3 cycles, the open grid", g.riders.size() == 2 and g.lives == 3 and g.arena == 0 and g.state == "ready")
	var p: Dictionary = g.riders[0]
	var c0: Vector2i = p.c
	_ll_steps(g, 60)
	check("lanes: nobody moves during the countdown", Vector2i(p.c) == c0 and g.state == "ready")
	_ll_steps(g, 60)
	check("lanes: then the riders go", g.state == "play" and Vector2i(p.c) != c0)
	# Riding, by hand, with the rival parked.
	_ll_park(g, 1)
	_ll_open(g)
	_ll_put(g, 0, Vector2i(40, 40), Vector2i(0, -1))
	var before := g.score
	_ll_steps(g, 40)     # 15 spaces a second: 4 steps a space
	check("lanes: a space every 4 steps, 1 point each", Vector2i(p.c) == Vector2i(40, 30) and g.score - before == 10, "at %s +%d" % [str(p.c), g.score - before])
	check("lanes: the cycle leaves a wall", g.grid[g._idx(Vector2i(40, 35))] == 1 and _ll_count(g, 1) == 11)
	var inp := ArcadeInput.new()
	inp.turn = Vector2i(1, 0)
	g.step(inp)
	_ll_steps(g, 3)
	check("lanes: a turn is taken at the next space", Vector2i(p.d) == Vector2i(1, 0) and Vector2i(p.c) == Vector2i(41, 30) and (p.pts as Array).has(Vector2i(40, 30)))
	inp.turn = Vector2i(-1, 0)
	g.step(inp)
	_ll_steps(g, 3)
	check("lanes: you can't turn back on yourself", Vector2i(p.d) == Vector2i(1, 0) and Vector2i(p.c) == Vector2i(42, 30))
	inp.turn = Vector2i(0, -1)
	g.step(inp)
	inp.turn = Vector2i(-1, 0)
	g.step(inp)
	_ll_steps(g, 6)
	check("lanes: two quick turns make a U-turn", Vector2i(p.d) == Vector2i(-1, 0) and Vector2i(p.c) == Vector2i(41, 29) and p.alive, str(p.c))
	inp.clear()
	inp.dir4 = Vector2i(0, -1)
	inp.dir = Vector2(0, -1)
	_ll_steps(g, 4, inp)
	check("lanes: holding a direction turns too", Vector2i(p.d) == Vector2i(0, -1))
	# Boost.
	_ll_open(g)
	_ll_put(g, 0, Vector2i(4, 50), Vector2i(1, 0))
	_ll_steps(g, 60)
	var plain: int = Vector2i(p.c).x - 4
	_ll_put(g, 0, Vector2i(4, 40), Vector2i(1, 0))
	p.boost = 1.0
	inp.clear()
	inp.a = true
	inp.a_just = true
	g.step(inp)
	inp.a_just = false
	_ll_steps(g, 59, inp)
	var fast: int = Vector2i(p.c).x - 4
	check("lanes: BOOST is faster", fast >= plain + 8 and float(p.boost) < 0.5, "plain %d boosted %d" % [plain, fast])
	var low: float = p.boost
	_ll_steps(g, 60)
	check("lanes: ... and the bar refills when you let go", not p.boosting and float(p.boost) > low)
	p.boost = 0.0
	g.step(inp)
	check("lanes: an empty bar won't boost", not p.boosting)
	# Crashes.
	_ll_put(g, 0, Vector2i(40, 1), Vector2i(0, -1))
	var lv := g.lives
	_ll_steps(g, 8)
	check("lanes: the arena's edge costs a cycle", not p.alive and g.lives == lv - 1 and g.state == "crash")
	_ll_steps(g, 125)
	p = g.riders[0]
	check("lanes: then the round starts again, the arena cleared", g.state == "ready" and p.alive and Vector2i(p.c) == c0 and _ll_count(g, 1) == 1 and _ll_count(g, 2) == 1 and g.riders.size() == 2)
	_ll_steps(g, 110)
	_ll_park(g, 1)
	_ll_open(g)
	_ll_put(g, 0, Vector2i(20, 20), Vector2i(1, 0))
	g.grid[g._idx(Vector2i(23, 20))] = 1
	lv = g.lives
	_ll_steps(g, 12)
	check("lanes: so does your own wall", not p.alive and g.lives == lv - 1)
	_ll_steps(g, 125 + 110)
	# Rivals.
	p = g.riders[0]
	var rv: Dictionary = g.riders[1]
	_ll_open(g)
	_ll_put(g, 0, Vector2i(40, 50), Vector2i(1, 0))
	_ll_put(g, 1, Vector2i(0, 10), Vector2i(-1, 0))
	g.grid[g._idx(Vector2i(0, 9))] = g.WALL
	g.grid[g._idx(Vector2i(0, 11))] = g.WALL
	before = g.score
	var out0: int = g.rivals_out
	_ll_steps(g, 4)
	check("lanes: a rival out: 500, and the last one clears the round (+1,000)", not rv.alive and g.state == "clear" and g.score - before >= 500 + 1000 and g.rivals_out == out0 + 1,
		"+%d" % (g.score - before))
	var speed1: float = g.speed
	_ll_steps(g, 160)
	check("lanes: round 2: two rivals, faster, Four Pylons", g.level == 2 and g.riders.size() == 3 and g.speed > speed1 and g.arena == 1 and _ll_count(g, g.WALL) == 100)
	_ll_steps(g, 110)
	p = g.riders[0]
	rv = g.riders[1]
	_ll_open(g)
	_ll_put(g, 0, Vector2i(10, 50), Vector2i(1, 0))
	_ll_put(g, 2, Vector2i(70, 50), Vector2i(1, 0))
	for x in range(30, 50):
		g.grid[g._idx(Vector2i(x, 20))] = 1
	_ll_put(g, 1, Vector2i(40, 19), Vector2i(0, 1))
	g.grid[g._idx(Vector2i(39, 19))] = g.WALL
	g.grid[g._idx(Vector2i(41, 19))] = g.WALL
	before = g.score
	g.step(ArcadeInput.new())
	_ll_steps(g, 4)
	check("lanes: a rival into your wall: CUT OFF, 750", not rv.alive and g.score - before >= 750 and g.state == "play", "+%d" % (g.score - before))
	check("lanes: its wall flickers out, then frees the space", _ll_count(g, 2) > 0 or rv.gone)
	_ll_steps(g, 60)
	check("lanes: ... gone", rv.gone and _ll_count(g, 2) == 0)
	# The riders' minds.
	var r3: Dictionary = g.riders[2]
	_ll_open(g)
	_ll_put(g, 2, Vector2i(1, 30), Vector2i(-1, 0))
	r3.skill = 0.25
	g.step(ArcadeInput.new())
	_ll_steps(g, 16)
	check("lanes: a rival turns away from the edge", r3.alive and Vector2i(r3.d) != Vector2i(-1, 0))
	_ll_open(g)
	_ll_put(g, 2, Vector2i(40, 20), Vector2i(1, 0))
	g.grid[g._idx(Vector2i(41, 20))] = g.WALL
	for cc: Vector2i in [Vector2i(39, 17), Vector2i(39, 18), Vector2i(39, 19), Vector2i(41, 17), Vector2i(41, 18), Vector2i(41, 19), Vector2i(40, 16)]:
		g.grid[g._idx(cc)] = g.WALL
	r3.skill = 0.9
	var down := 0
	for k in 20:
		if g.choose(r3) == Vector2i(0, 1):
			down += 1
	check("lanes: a skilled rival picks the open side over a pocket", down == 20, "%d of 20" % down)
	# EMBER hunts: it heads in front of you when there's room.
	_ll_open(g)
	_ll_put(g, 0, Vector2i(10, 50), Vector2i(1, 0))
	_ll_put(g, 1, Vector2i(70, 5), Vector2i(1, 0))
	_ll_park(g, 2)
	rv.skill = 0.9
	var aim: Vector2i = g._aim_for(rv)
	var d0 := Vector2(Vector2i(rv.c)).distance_to(Vector2(aim))
	for k in 30:
		g._advance(rv)
	var d1 := Vector2(Vector2i(rv.c)).distance_to(Vector2(aim))
	check("lanes: EMBER hunts you", rv.alive and d1 < d0 - 10.0, "%.0f -> %.0f" % [d0, d1])
	# Every arena keeps the start lanes clear and joins up.
	var ok := true
	for ai in g.ARENAS.size():
		g.level = ai + 1
		g._start_round()
		for i in g.riders.size():
			var s: Array = g.STARTS[i]
			if g._run(s[0], s[1], 8) < 8:
				ok = false
		if g.space(Vector2i(36, 49), 5000) < 3800:
			ok = false
	check("lanes: every arena: start lanes clear, all joined up", ok)
	g.level = 3
	g._start_round()
	check("lanes: round 3 has three rivals", g.riders.size() == 4 and g.arena == 2)
	# Extra cycle and game over.
	_ll_steps(g, 110)
	for i in [1, 2, 3]:
		_ll_park(g, i)
	_ll_open(g)
	_ll_put(g, 0, Vector2i(10, 40), Vector2i(1, 0))
	lv = g.lives
	g.score = 14999
	_ll_steps(g, 4)
	check("lanes: extra cycle at 15,000", g.lives == lv + 1)
	g.lives = 1
	_ll_put(g, 0, Vector2i(79, 40), Vector2i(1, 0))
	_ll_steps(g, 200)
	check("lanes: game over after the last cycle", g.over)
	g.free()
	# Scripted play-through: the bot wins rounds.
	var g2: ArcadeGame = ArcadeCatalog.make("light_lanes")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("lanes: bot wins the first two rounds", g2.level >= 3, "round %d lives %d" % [g2.level, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("light_lanes")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("lanes: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Crater Tanks (tank battle)
## Playing, nothing coming in (one enemy kept waiting so the arena isn't cleared).
func _ct_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.queue = ["scout"]
	g.spawn_t = 999.0
	g.foes.clear()
	g.shells.clear()
	g.crates.clear()
	g.me.shield = 0.0
	g.me.alive = true
	g.me.cool = 0.0
	g.me.rapid = 0.0


func _ct_me(g: ArcadeGame, c: Vector2i, a: float) -> void:
	g.me.p = g.center(c)
	g.me.a = a
	g.me.v = Vector2.ZERO


## An enemy placed by hand; a parked one holds still (a long charge) and never fires.
func _ct_foe(g: ArcadeGame, kind: String, c: Vector2i, a := PI * 0.5, parked := false) -> Dictionary:
	var kd: Dictionary = g.KINDS[kind]
	var f := {"kind": kind, "p": g.center(c), "a": a, "hp": int(kd.hp), "cool": 99.0, "warp": 0.0, "hit_t": 0.0,
		"v": Vector2.ZERO, "goal": Vector2i(-1, -1), "wander": PackedInt32Array(), "think": 99.0, "id": 500 + g.foes.size(), "charge": 999.0 if parked else 0.0}
	g.foes.append(f)
	return f


func _ct_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func game_crater_tanks() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("crater_tanks")
	g.setup(3, false)
	check("tanks: arena 1 is the Dust Bowl, 3 tanks, 6 enemies to come", g.arena == 0 and g.lives == 3 and g.queue.size() == 6 and g.state == "intro")
	check("tanks: you start on your pad, facing up, shielded", Vector2(g.me.p) == g.center(g.home) and float(g.me.shield) > 0.0)
	_ct_steps(g, 100)
	_ct_steps(g, 60)
	check("tanks: enemies warp in on their pads", g.state == "play" and g.foes.size() >= 1 and g.pads.has(g.cell_of(g.foes[0].p)))
	# Driving.
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 19), -PI * 0.5)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	inp.dir4 = Vector2i(1, 0)
	var x0: float = g.me.p.x
	_ct_steps(g, 60, inp)
	check("tanks: the tank turns to face the stick, then drives", absf(angle_difference(float(g.me.a), 0.0)) < 0.05 and float(g.me.p.x) > x0 + 30.0, "x +%.0f" % (float(g.me.p.x) - x0))
	inp.dir = Vector2(0.2, 0)
	_ct_me(g, Vector2i(5, 19), -PI * 0.5)
	_ct_steps(g, 30, inp)
	check("tanks: a gentle push mostly turns on the spot", absf(angle_difference(float(g.me.a), 0.0)) < 0.05 and Vector2(g.me.p).distance_to(g.center(Vector2i(5, 19))) < 6.0)
	_ct_me(g, Vector2i(15, 7), -PI * 0.5)
	inp.dir = Vector2(0, -1)
	_ct_steps(g, 60, inp)
	check("tanks: rock stops a tank", float(g.me.p.y) >= g.TOP + 6.0 * g.TILE + g.TANK_R - 0.2, "y %.1f" % float(g.me.p.y))
	_ct_me(g, Vector2i(9, 6), 0.0)
	inp.dir = Vector2(1, 0)
	_ct_steps(g, 60, inp)
	check("tanks: so does a pit", float(g.me.p.x) <= 11.0 * g.TILE - g.TANK_R + 0.2, "x %.1f" % float(g.me.p.x))
	_ct_me(g, Vector2i(15, 7), PI * 0.5)
	inp.dir = Vector2(0, 1)
	_ct_steps(g, 60, inp)
	check("tanks: and rubble", float(g.me.p.y) <= g.TOP + 9.0 * g.TILE - g.TANK_R + 0.2)
	# Firing.
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 20), 0.0)
	inp.clear()
	inp.a = true
	g.step(inp)
	check("tanks: FIRE shoots straight ahead", g.shells.size() == 1 and bool(g.shells[0].mine) and Vector2(g.shells[0].v).x > 140.0)
	_ct_steps(g, 40, inp)
	check("tanks: holding FIRE keeps firing, two shells at most", g._shells_of(-1) == 2)
	_ct_calm(g)
	_ct_me(g, Vector2i(3, 2), PI)
	inp.clear()
	inp.a = true
	g.step(inp)
	_ct_steps(g, 15)
	check("tanks: shells bounce once off rock", g.shells.size() == 1 and Vector2(g.shells[0].v).x > 0.0 and int(g.shells[0].bounces) == 0)
	_ct_steps(g, 180)
	check("tanks: ... and stop at the next wall", g.shells.is_empty())
	_ct_calm(g)
	_ct_me(g, Vector2i(15, 7), PI * 0.5)
	var rk: int = 9 * g.COLS + 15
	var before := g.score
	g.step(inp)
	_ct_steps(g, 30)
	check("tanks: rubble cracks on the first hit", g.tiles[rk] == g.RUBBLE and g.rubble_hp[rk] == 1)
	g.me.cool = 0.0
	g.step(inp)
	_ct_steps(g, 30)
	check("tanks: ... and crumbles on the second (+10)", g.tiles[rk] == g.FLOOR and g.score - before == 10)
	_ct_calm(g)
	_ct_me(g, Vector2i(9, 6), 0.0)
	g.step(inp)
	_ct_steps(g, 15)
	check("tanks: shells fly over pits", g.shells.size() == 1 and float(g.shells[0].p.x) > 13.0 * g.TILE)
	# Hitting enemies.
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 20), 0.0)
	var sc := _ct_foe(g, "scout", Vector2i(12, 20), PI * 0.5, true)
	before = g.score
	var k0: int = g.kills
	g.step(inp)
	_ct_steps(g, 40)
	check("tanks: a Scout takes one hit: 100", not g.foes.has(sc) and g.score - before == 100 and g.kills == k0 + 1)
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 20), 0.0)
	var bw := _ct_foe(g, "bulwark", Vector2i(14, 20), PI * 0.5, true)
	before = g.score
	for k in 3:
		g.me.cool = 0.0
		g.step(inp)
		_ct_steps(g, 40)
		if k < 2:
			check("tanks: a Bulwark shrugs off hit %d" % (k + 1), g.foes.has(bw) and int(bw.hp) == 2 - k)
	check("tanks: ... and goes down on the third: 500", not g.foes.has(bw) and g.score - before == 500)
	# Enemy fire.
	_ct_calm(g)
	_ct_me(g, Vector2i(14, 20), 0.0)
	var br := _ct_foe(g, "brawler", Vector2i(24, 20), PI)
	br.cool = 0.0
	g.step(ArcadeInput.new())
	check("tanks: an enemy's barrel glows before it fires", float(br.charge) > 0.0 and g.shells.is_empty())
	var held: Vector2 = br.p
	_ct_steps(g, int(g.tell() * 60.0) - 3)
	check("tanks: ... while it holds still", g.shells.is_empty() and Vector2(br.p) == held)
	var lv := g.lives
	_ct_steps(g, 60)
	check("tanks: then it fires, and a hit costs a tank", g.lives == lv - 1 and not g.me.alive)
	g.foes.clear()
	g.shells.clear()
	_ct_steps(g, 115)
	check("tanks: the next tank comes out on your pad, shielded", g.me.alive and Vector2(g.me.p) == g.center(g.home) and float(g.me.shield) > 2.0)
	_ct_calm(g)
	g.me.shield = 5.0
	_ct_me(g, Vector2i(14, 20), 0.0)
	lv = g.lives
	g.shells.append({"p": g.center(Vector2i(18, 20)), "v": Vector2(-110, 0), "bounces": 1, "mine": false, "life": 2.0, "owner": 999})
	_ct_steps(g, 30)
	check("tanks: the shield stops shells", g.lives == lv and g.me.alive and g.shells.is_empty())
	_ct_calm(g)
	_ct_me(g, Vector2i(3, 20), 0.0)
	g.shells.append({"p": g.center(Vector2i(20, 20)), "v": Vector2(-110, 0), "bounces": 1, "mine": false, "life": 2.0, "owner": 999})
	g.step(inp)
	_ct_steps(g, 60)
	check("tanks: shells that meet knock each other out", g.shells.is_empty() and g.me.alive)
	# Crates.
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 20), 0.0)
	lv = g.lives
	for kind in ["shield", "rapid", "life"]:
		g.crates.append({"p": g.center(Vector2i(5, 20)), "kind": kind, "t": 10.0})
		g.step(ArcadeInput.new())
	check("tanks: crates: shield, rapid fire, extra tank", float(g.me.shield) > 5.0 and float(g.me.rapid) > 9.0 and g.lives == lv + 1 and g.crates.is_empty())
	g.step(inp)
	_ct_steps(g, 30, inp)
	check("tanks: rapid fire allows three shells", g._shells_of(-1) == 3)
	# Their minds.
	_ct_calm(g)
	_ct_me(g, Vector2i(15, 20), -PI * 0.5)
	var b2 := _ct_foe(g, "brawler", Vector2i(4, 2))
	g.flow_t = 0.0
	g.step(ArcadeInput.new())
	var c2: Vector2i = g.cell_of(b2.p)
	var steps0: int = g.flow[c2.y * g.COLS + c2.x]
	_ct_steps(g, 120)
	c2 = g.cell_of(b2.p)
	check("tanks: a Brawler comes for you (along the way round)", g.flow[c2.y * g.COLS + c2.x] <= steps0 - 4, "%d -> %d" % [steps0, g.flow[c2.y * g.COLS + c2.x]])
	_ct_calm(g)
	_ct_me(g, Vector2i(10, 19), -PI * 0.5)
	var sn := _ct_foe(g, "sniper", Vector2i(10, 15))
	_ct_steps(g, 90)
	check("tanks: a Sniper backs off when you're close", Vector2(sn.p).distance_to(Vector2(g.me.p)) > 40.0 + 6.0)
	_ct_calm(g)
	g._load_arena()      # the rubble back as it was
	_ct_me(g, Vector2i(15, 10), -PI * 0.5)
	var b3 := _ct_foe(g, "brawler", Vector2i(15, 6))
	b3.cool = 0.0
	g.flow_t = 0.0
	g.me.shield = 99.0
	var rubble_before := 0
	for c in range(12, 20):
		rubble_before += g.rubble_hp[9 * g.COLS + c]
	_ct_steps(g, 300)
	var rubble_after := 0
	for c in range(12, 20):
		rubble_after += g.rubble_hp[9 * g.COLS + c]
	check("tanks: enemies blast through rubble to reach you", rubble_after < rubble_before)
	# Clearing the arena.
	_ct_calm(g)
	g.queue.clear()
	before = g.score
	g.step(ArcadeInput.new())
	check("tanks: no enemies left: the arena is clear (+750)", g.state == "clear" and g.score - before == 750)
	_ct_steps(g, 140)
	check("tanks: arena 2: Twin Craters, 8 enemies", g.level == 2 and g.arena == 1 and g.queue.size() == 8 and g.state == "intro")
	var ok := true
	for ai in g.ARENAS.size():
		g.level = ai + 1
		g._start_wave()
		var fl: PackedInt32Array = g._flow_to([g.home], PackedInt32Array())
		for pad: Vector2i in g.pads:
			if fl[pad.y * g.COLS + pad.x] >= 9999:
				ok = false
		if g.pads.size() != 3 or (g.ARENAS[ai].rows as Array).size() != g.ROWS:
			ok = false
	check("tanks: every arena: three enemy pads, all joined to yours", ok)
	check("tanks: more enemies at once in later arenas", g.on_field() > 2 and g.on_field() <= 5)
	# Extra tank and game over.
	_ct_calm(g)
	_ct_me(g, Vector2i(5, 20), 0.0)
	lv = g.lives
	g.score = 9950
	_ct_foe(g, "scout", Vector2i(12, 20), PI * 0.5, true)
	g.step(inp)
	_ct_steps(g, 40)
	check("tanks: extra tank at 10,000", g.lives == lv + 1)
	g.lives = 1
	_ct_calm(g)
	g.shells.append({"p": Vector2(g.me.p) + Vector2(12, 0), "v": Vector2(-110, 0), "bounces": 1, "mine": false, "life": 2.0, "owner": 999})
	_ct_steps(g, 200)
	check("tanks: game over after the last tank", g.over)
	g.free()
	# Scripted play-through: the bot clears the first two arenas.
	var g2: ArcadeGame = ArcadeCatalog.make("crater_tanks")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("tanks: bot clears the first two arenas", g2.level >= 3, "arena %d lives %d" % [g2.level, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("crater_tanks")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 900:
		g3.step(ArcadeInput.new())
	check("tanks: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Dome Defense (missile defense)
## Playing, with nothing falling (one meteor kept back so the wave doesn't end).
func _dd_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.to_come = 1
	g.volley_t = 999.0
	g.saucer_t = 999.0
	g.meteors.clear()
	g.shots.clear()
	g.bursts.clear()
	g.saucers.clear()


## A meteor at p falling straight down onto the ground below it.
func _dd_rock(g: ArcadeGame, p: Vector2, spd := 10.0, kind := "rock") -> Dictionary:
	var m := {"p0": p, "p": p, "v": Vector2(0, spd), "target": Vector2(p.x, g.DOME_Y), "kind": kind, "split_y": -1.0, "id": 900 + g.meteors.size()}
	g.meteors.append(m)
	return m


func _dd_tap(g: ArcadeGame, at: Vector2) -> void:
	var inp := ArcadeInput.new()
	inp.pointer = at
	inp.pointer_just = true
	inp.pointer_down = true
	g.step(inp)


func _dd_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func game_dome_defense() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("dome_defense")
	g.setup(3, false)
	check("domes: wave 1: six domes, three batteries of 10, points x1", g.domes_left() == 6 and g.ammo == [10, 10, 10] and g.mult() == 1 and g.state == "intro")
	_dd_steps(g, 300)
	check("domes: then the meteors start falling", g.state == "play" and not g.meteors.is_empty())
	# Firing.
	_dd_calm(g)
	_dd_tap(g, Vector2(40, 100))
	check("domes: a tap fires from the nearest battery", g.ammo == [9, 10, 10] and g.shots.size() == 1 and is_equal_approx(Vector2(g.shots[0].from).x, 22.0))
	_dd_tap(g, Vector2(170, 100))
	check("domes: the middle battery's interceptors are faster", g.ammo == [9, 9, 10] and is_equal_approx(Vector2(g.shots[1].v).length(), 290.0))
	_dd_steps(g, 60)
	var aimed := false
	for b in g.bursts:
		aimed = aimed or Vector2(b.p).distance_to(Vector2(40, 100)) < 0.5
	check("domes: each bursts where it was aimed", g.shots.is_empty() and g.bursts.size() == 2 and aimed)
	var grew := 0.0
	for k in 10:
		for b in g.bursts:
			grew = maxf(grew, g.burst_r(b))
		g.step(ArcadeInput.new())
	_dd_steps(g, 60)
	check("domes: a burst grows, holds and fades", is_equal_approx(grew, g.BURST_R) and g.bursts.is_empty())
	# Blasting meteors, and chains.
	_dd_calm(g)
	_dd_rock(g, Vector2(114, 80), 4.0)    # inside the burst, near its edge
	_dd_rock(g, Vector2(122, 80), 4.0)    # outside it, but close to the first
	var before := g.score
	var b0: int = g.blasted
	_dd_tap(g, Vector2(100, 80))
	_dd_steps(g, 120)
	check("domes: a meteor in a burst is blasted (25)", g.blasted >= b0 + 1 and g.score - before >= 25)
	check("domes: ... and its own burst can catch the next one", g.blasted == b0 + 2 and g.score - before == 50 and g.meteors.is_empty())
	# Running low.
	_dd_calm(g)
	g.ammo = [0, 4, 3]
	_dd_tap(g, Vector2(30, 100))
	check("domes: an empty battery: the next nearest fires", g.ammo == [0, 3, 3])
	g.ammo = [0, 0, 0]
	g.shots.clear()
	check("domes: no interceptors left: nothing fires", not g.fire_at(Vector2(100, 100)) and g.shots.is_empty())
	g.ammo = [10, 10, 10]
	# Keys and sticks.
	_dd_calm(g)
	g.cross = Vector2(100, 100)
	g._last_ptr = Vector2(-1, -1)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_dd_steps(g, 30, inp)
	check("domes: keys move the crosshair", g.cross.x > 200.0 and is_equal_approx(g.cross.y, 100.0), str(g.cross))
	inp.clear()
	inp.a = true
	inp.a_just = true
	g.step(inp)
	check("domes: FIRE sends one to the crosshair", g.shots.size() == 1 and Vector2(g.shots[0].to).distance_to(g.cross) < 0.5 and g.ammo == [10, 9, 10])
	# Impacts.
	_dd_calm(g)
	_dd_rock(g, Vector2(g.DOME_X[2], 200.0), 40.0)
	_dd_steps(g, 60)
	check("domes: a meteor that lands destroys its dome", not g.domes[2] and g.domes_left() == 5)
	_dd_rock(g, Vector2(g.BATTERY_X[0], 190.0), 40.0).target = Vector2(g.BATTERY_X[0], g.BATTERY_Y)
	_dd_steps(g, 60)
	check("domes: a battery that's hit is out for the wave", g.knocked[0] and int(g.ammo[0]) == 0)
	var mid: int = g.ammo[1]
	_dd_tap(g, Vector2(10, 100))
	check("domes: ... so the next battery fires instead", int(g.ammo[1]) == mid - 1)
	# Splitters and saucers.
	_dd_calm(g)
	var sp := _dd_rock(g, Vector2(160, 50), 30.0, "splitter")
	sp.split_y = 60.0
	_dd_steps(g, 30)
	check("domes: a splitter breaks in three", g.meteors.size() == 3)
	_dd_calm(g)
	g.level = 3
	g.to_come = 5
	g.saucer_t = 0.0
	g.volley_t = 999.0
	g.step(ArcadeInput.new())
	check("domes: from wave 3, saucers cross", g.saucers.size() == 1)
	var dropped := false
	for k in 200:
		g.step(ArcadeInput.new())
		dropped = dropped or not g.meteors.is_empty()
	check("domes: ... dropping meteors", dropped)
	_dd_calm(g)
	g.saucers.append({"p": Vector2(100, 70), "v": Vector2(0, 0), "drops": 0, "drop_t": 99.0})
	before = g.score
	_dd_tap(g, Vector2(100, 70))
	_dd_steps(g, 60)
	check("domes: a saucer is worth 100 (x2 from wave 3)", g.saucers.is_empty() and g.score - before == 200 and g.mult() == 2)
	# The end of a wave.
	g.level = 1
	_dd_calm(g)
	g.to_come = 0
	g.ammo = [3, 0, 4]
	before = g.score
	g.step(ArcadeInput.new())
	check("domes: wave over: 5 a spare interceptor, 100 a dome standing", g.state == "tally" and g.score - before == 7 * 5 + 5 * 100, "+%d" % (g.score - before))
	_dd_steps(g, 170)
	check("domes: next wave: batteries refilled and back in action", g.level == 2 and g.ammo == [10, 10, 10] and not g.knocked.has(true) and g.domes_left() == 5)
	_dd_calm(g)
	g.score = 9990
	_dd_rock(g, Vector2(100, 80), 4.0)
	_dd_tap(g, Vector2(100, 80))
	_dd_steps(g, 60)
	check("domes: 10,000 earns a dome", g.spare_domes == 1)
	_dd_calm(g)
	g.to_come = 0
	_dd_steps(g, 2)
	check("domes: ... rebuilt after the wave", g.domes_left() == 6 and g.spare_domes == 0)
	_dd_steps(g, 300)
	_dd_calm(g)
	g.domes = [false, false, false, false, false, true]
	_dd_rock(g, Vector2(g.DOME_X[5], 200.0), 40.0)
	_dd_steps(g, 200)
	check("domes: the game ends when the last dome falls", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("dome_defense")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.level < 4:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("domes: bot holds out for three waves", g2.level >= 4 and g2.domes_left() >= 5, "wave %d domes %d" % [g2.level, g2.domes_left()])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("dome_defense")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1200:
		g3.step(ArcadeInput.new())
	check("domes: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Soft Landing (lunar landing)
## A known surface: rock at 170, pad A (x2, 100-140) and narrow pad B (x5, 220-234) at 200.
func _sl_ground(g: ArcadeGame) -> void:
	g.ground = PackedVector2Array([Vector2(0, 170), Vector2(90, 170), Vector2(100, 200), Vector2(140, 200), Vector2(150, 170),
		Vector2(200, 170), Vector2(210, 140), Vector2(220, 200), Vector2(234, 200), Vector2(244, 140), Vector2(320, 140)])
	g.pads = [{"x0": 100.0, "x1": 140.0, "y": 200.0, "mult": 2}, {"x0": 220.0, "x1": 234.0, "y": 200.0, "mult": 5}]


## Flying at p with velocity v and tilt a.
func _sl_fly(g: ArcadeGame, p: Vector2, v := Vector2.ZERO, a := 0.0) -> void:
	g.state = "fly"
	g.pos = p
	g.vel = v
	g.ang = a


## Just above the pad (or rock) at x, coming down at v.
func _sl_touch(g: ArcadeGame, x: float, y: float, v: Vector2, a := 0.0) -> void:
	_sl_fly(g, Vector2(x, y - g.FOOT.y - 0.4), v, a)
	for k in 30:
		g.step(ArcadeInput.new())
		if g.state != "fly":
			return


func game_soft_landing() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("soft_landing")
	g.setup(5, false)
	var mults: Array = []
	var flat := true
	var inside := true
	var gap := true
	for k in g.pads.size():
		var pd: Dictionary = g.pads[k]
		mults.append(int(pd.mult))
		flat = flat and is_equal_approx(g.y_at((float(pd.x0) + float(pd.x1)) * 0.5), float(pd.y)) and is_equal_approx(g.y_at(float(pd.x0) + 0.5), float(pd.y))
		inside = inside and float(pd.x0) >= 10.0 and float(pd.x1) <= 310.0 and float(pd.x1) - float(pd.x0) >= 11.0
		if k > 0:
			gap = gap and float(pd.x0) - float(g.pads[k - 1].x1) >= 15.0
	mults.sort()
	check("landing: four flat pads, x1 x2 x3 x5, apart and on the screen", mults == [1, 2, 3, 5] and flat and inside and gap)
	var mono := true
	for k in g.ground.size() - 1:
		mono = mono and g.ground[k + 1].x >= g.ground[k].x
	check("landing: the surface runs left to right across the screen", mono and g.ground[0].x == 0.0 and is_equal_approx(g.ground[g.ground.size() - 1].x, 320.0))
	check("landing: a full tank, waiting to start", is_equal_approx(g.fuel, 1000.0) and g.state == "ready")
	for k in 90:
		g.step(ArcadeInput.new())
	check("landing: then it flies, falling", g.state == "fly" and g.vel.y > 0.0)
	# Gravity, thrust and fuel.
	_sl_ground(g)
	_sl_fly(g, Vector2(160, 60))
	for k in 60:
		g.step(ArcadeInput.new())
	check("landing: gravity pulls the pod down (7 a second on the first world)", absf(g.vel.y - 7.0) < 0.2, "%.2f" % g.vel.y)
	_sl_fly(g, Vector2(160, 60))
	var f0: float = g.fuel
	var inp := ArcadeInput.new()
	inp.a = true
	for k in 60:
		g.step(inp)
	check("landing: THRUST pushes up (24 against 7) and burns fuel", absf(g.vel.y + 17.0) < 0.3 and absf(f0 - g.fuel - 26.0) < 0.6, "vy %.2f fuel %.1f" % [g.vel.y, f0 - g.fuel])
	g.fuel = 0.0
	_sl_fly(g, Vector2(160, 60))
	for k in 30:
		g.step(inp)
	check("landing: no fuel, no thrust", not g.thrusting and g.vel.y > 3.0)
	g.fuel = 500.0
	# Turning.
	_sl_fly(g, Vector2(160, 40))
	inp.clear()
	inp.dir = Vector2(1, 0)
	for k in 15:
		g.step(inp)
	check("landing: Right turns the nose right", g.ang > 0.6 and g.ang < 0.7, "%.2f" % g.ang)
	inp.clear()
	inp.dir = Vector2(0, -1)
	var vy0: float = g.vel.y
	g.step(inp)
	check("landing: Up fires the thruster too", g.thrusting and g.vel.y < vy0)
	_sl_fly(g, Vector2(160, 40))
	inp.clear()
	inp.analog = true
	inp.dir = Vector2(1, -1).normalized()
	for k in 40:
		g.step(inp)
	check("landing: a stick points the nose where it's pushed", absf(g.ang - PI * 0.25) < 0.01, "%.2f" % g.ang)
	inp.dir = Vector2(-1, 0.4)
	for k in 90:
		g.step(inp)
	check("landing: ... but never past the limit", is_equal_approx(g.ang, -g.MAX_TILT))
	inp.clear()
	inp.b = true
	for k in 50:
		g.step(inp)
	check("landing: B levels the pod", is_zero_approx(g.ang))
	# Landings.
	_sl_ground(g)
	var sc0 := g.score
	f0 = g.fuel
	_sl_touch(g, 120, 200, Vector2(0, 3))
	check("landing: slow and level on a x2 pad: smooth, 200 and 60 fuel back", g.state == "landed" and g.result == "SMOOTH LANDING" and g.score - sc0 == 200 and absf(g.fuel - f0 - 60.0) < 0.01 and g.landings == 1 and g.smooth_landings == 1, "%s +%d" % [g.result, g.score - sc0])
	sc0 = g.score
	f0 = g.fuel
	_sl_touch(g, 120, 200, Vector2(0, 8))
	check("landing: a bit faster: landed, 50 x the pad", g.state == "landed" and g.result == "LANDED" and g.score - sc0 == 100 and is_equal_approx(g.fuel, f0))
	sc0 = g.score
	_sl_touch(g, 227, 200, Vector2(0, 3))
	check("landing: the x5 pad scores 500 for a smooth one", g.state == "landed" and g.score - sc0 == 500)
	sc0 = g.score
	f0 = g.fuel
	_sl_touch(g, 120, 200, Vector2(0, 12))
	check("landing: too fast: a crash, 150 fuel lost, no points", g.state == "crashed" and g.result == "CRASHED: TOO FAST" and is_equal_approx(f0 - g.fuel, 150.0) and g.score == sc0 and g.crashes == 1)
	_sl_touch(g, 120, 200, Vector2(0, 3), 0.3)
	check("landing: not level: a crash", g.state == "crashed" and g.result == "CRASHED: NOT LEVEL")
	_sl_touch(g, 120, 200, Vector2(6, 3))
	check("landing: sliding sideways: a crash", g.state == "crashed" and g.result == "CRASHED: SLIDING SIDEWAYS")
	_sl_touch(g, 60, 170, Vector2(0, 2))
	check("landing: on the rock: a crash", g.state == "crashed" and g.result == "CRASHED")
	_sl_touch(g, 222, 200, Vector2(0, 2))
	check("landing: one foot off a narrow pad: a crash", g.state == "crashed" and g.score == sc0)
	# What comes next.
	g.fuel = 800.0
	var old: PackedVector2Array = g.ground.duplicate()
	g.state_t = 0.01
	g.step(ArcadeInput.new())
	check("landing: after a crash: the same world, ready again", g.state == "ready" and g.ground == old and g.level == 1)
	_sl_touch(g, 120, 200, Vector2(0, 3))
	g.state_t = 0.01
	g.step(ArcadeInput.new())
	check("landing: after a landing: on to the next world", g.state == "ready" and g.level == 2 and g.ground != old and g.world().name == "CINDER ROCK")
	_sl_ground(g)
	g.score = 1950
	f0 = g.fuel
	_sl_touch(g, 120, 200, Vector2(0, 2))
	check("landing: every 2,000 points: a fuel drop of 150", absf(g.fuel - f0 - 60.0 - 150.0) < 0.01, "%.1f" % (g.fuel - f0))
	# The camera.
	_sl_ground(g)
	g.state = "ready"
	g.state_t = 999.0
	g.pos = Vector2(120, 200 - g.FOOT.y - 30.0)
	for k in 60:
		g.step(ArcadeInput.new())
	check("landing: the view zooms in near the ground", g.zoom > 2.1 and g.w2s(g.pos).distance_to(Vector2(160, 120)) < 60.0)
	g.pos = Vector2(120, 40)
	for k in 60:
		g.step(ArcadeInput.new())
	check("landing: ... and out again higher up", is_equal_approx(g.zoom, 1.0))
	g.reduced = true
	g.pos = Vector2(120, 200 - g.FOOT.y - 30.0)
	for k in 60:
		g.step(ArcadeInput.new())
	check("landing: Reduce motion: no zooming", is_equal_approx(g.zoom, 1.0))
	g.reduced = false
	# Wind.
	g.level = 3
	g.pos = Vector2(120, 60)
	g.step(ArcadeInput.new())
	var high := absf(g.wind_now)
	g.pos = Vector2(120, 200 - g.FOOT.y - 2.0)
	g.step(ArcadeInput.new())
	check("landing: Gale Moon is windy, calmer near the ground", high >= 0.25 and absf(g.wind_now) <= 2.5 * 0.3 + 0.001 and g.world().name == "GALE MOON", "%.2f / %.2f" % [high, absf(g.wind_now)])
	# The end.
	_sl_ground(g)
	g.level = 1
	g.fuel = 100.0
	_sl_touch(g, 60, 170, Vector2(0, 2))
	for k in 170:
		g.step(ArcadeInput.new())
	check("landing: a crash with the fuel gone ends the game", g.over and g.fuel == 0.0)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("soft_landing")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.landings < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("landing: bot lands three times", g2.landings >= 3 and g2.crashes == 0 and g2.score > 0, "landings %d crashes %d" % [g2.landings, g2.crashes])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("soft_landing")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 2400:
		g3.step(ArcadeInput.new())
	check("landing: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Plasma Paddles (paddle duel)
## In play with the ball at p moving at v (no spin).
func _pp_ball(g: ArcadeGame, p: Vector2, v: Vector2) -> void:
	g.state = "play"
	g.ball = p
	g.bvel = v
	g.spin = 0.0
	g._foe_planned = false


func _pp_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())
		if g.state != "play":
			return


func game_plasma_paddles() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("plasma_paddles")
	g.setup(3, false)
	check("paddles: 0-0, the first rival", g.my_pts == 0 and g.foe_pts == 0 and g.state == "intro" and g.rival_name() == "PIP-9")
	for k in 200:
		g.step(ArcadeInput.new())
	check("paddles: then the ball is served", g.state == "play" and g.bvel.length() > 100.0)
	# Walls.
	_pp_ball(g, Vector2(160, g.TOP + 6.0), Vector2(100, -120))
	_pp_steps(g, 10)
	check("paddles: the ball bounces off the walls", g.bvel.y > 0.0 and g.ball.y > g.TOP)
	# Your paddle.
	g.me_y = 128.0
	_pp_ball(g, Vector2(40, 128), Vector2(-200, 0))
	var sc0 := g.score
	_pp_steps(g, 20)
	check("paddles: off your paddle: back the other way, 8 % faster, 10 points", g.bvel.x > 0.0 and absf(g.bvel.length() - 216.0) < 0.5 and g.score - sc0 == 10 and g.rally == 1)
	check("paddles: ... flat off the middle", absf(g.bvel.y) < 0.05 * g.bvel.x)
	g.me_y = 128.0
	_pp_ball(g, Vector2(40, 128.0 - 16.0), Vector2(-200, 0))
	_pp_steps(g, 20)
	check("paddles: ... steep off the end", g.bvel.x > 0.0 and g.bvel.y < -0.8 * g.bvel.x)
	g.me_y = 128.0
	_pp_ball(g, Vector2(40, 128), Vector2(-350, 0))
	_pp_steps(g, 20)
	check("paddles: the ball's speed tops out", is_equal_approx(g.bvel.length(), g.MAX_SPEED))
	# Spin.
	g.me_y = 100.0
	_pp_ball(g, Vector2(30, 104), Vector2(-200, 0))
	var down := ArcadeInput.new()
	down.dir = Vector2(0, 1)
	for k in 10:
		g.step(down)
		if g.bvel.x > 0.0:
			break
	var vy_hit: float = g.bvel.y
	check("paddles: hit while moving: spin", g.spin > 100.0, "%.1f" % g.spin)
	_pp_steps(g, 20)
	check("paddles: ... and the ball curves", g.bvel.y > vy_hit + 25.0, "%.1f -> %.1f" % [vy_hit, g.bvel.y])
	# Points.
	g.me_y = 200.0
	_pp_ball(g, Vector2(40, 40), Vector2(-250, 0))
	_pp_steps(g, 60)
	check("paddles: miss it and the rival scores", g.foe_pts == 1 and g.state == "point" and g.serve_dir < 0.0)
	g.foe_y = g.BOT - 20.0
	_pp_ball(g, Vector2(g.VW - 30.0, 40), Vector2(300, 0))
	sc0 = g.score
	_pp_steps(g, 60)
	check("paddles: the rival misses: your point, 100", g.my_pts == 1 and g.score - sc0 == 100 and g.serve_dir > 0.0)
	# Moving your paddle.
	g.state = "serve"
	g.state_t = 99.0
	g.me_y = 128.0
	var keys := ArcadeInput.new()
	keys.dir = Vector2(0, -1)
	for k in 12:
		g.step(keys)
	check("paddles: keys move the paddle (250 a second)", absf(g.me_y - (128.0 - 50.0)) < 0.5, "%.1f" % g.me_y)
	for k in 120:
		g.step(keys)
	check("paddles: ... but not out of the court", is_equal_approx(g.me_y, g.TOP + g.PAD_H * 0.5))
	var touch := ArcadeInput.new()
	touch.pointer = Vector2(60, 180)
	touch.pointer_down = true
	touch.pointer_just = true
	g.step(touch)
	touch.pointer_just = false
	for k in 30:
		g.step(touch)
	check("paddles: a finger (or the mouse) pulls the paddle to it", is_equal_approx(g.me_y, 180.0))
	# The rival and the predictor.
	var want: float = g.predict_y(Vector2(100, 60), Vector2(200, -150), 0.0, 290.0)
	var sim := Vector2(100, 60)
	var sv := Vector2(200, -150)
	while sim.x < 290.0:
		sim += sv / 60.0
		if sim.y < g.TOP + g.BALL_R:
			sim.y = 2.0 * (g.TOP + g.BALL_R) - sim.y
			sv.y = absf(sv.y)
	check("paddles: the rival reads bounces off the walls", absf(want - sim.y) < 0.5 and want > 60.0, "%.1f / %.1f" % [want, sim.y])
	g.foe_y = 128.0
	_pp_ball(g, Vector2(200, 128), Vector2(150, 80))
	var gap0 := absf(g.foe_y - g.predict_y(g.ball, g.bvel, 0.0, g.VW - g.PAD_X - g.PAD_W * 0.5 - g.BALL_R))
	_pp_steps(g, 20)
	check("paddles: the rival goes to meet the ball", absf(g.foe_y - g.predict_y(g.ball, g.bvel, 0.0, g.VW - g.PAD_X - g.PAD_W * 0.5 - g.BALL_R)) < gap0 - 10.0)
	# Matches.
	g.my_pts = 6
	g.foe_pts = 0
	g.foe_y = g.BOT - 20.0
	_pp_ball(g, Vector2(g.VW - 30.0, 40), Vector2(300, 0))
	sc0 = g.score
	_pp_steps(g, 60)
	for k in 60:
		g.step(ArcadeInput.new())
	check("paddles: 7 wins the match: 1,000, and 2,000 more for 7-0", g.state == "match" and g.won and g.matches == 1 and g.score - sc0 == 100 + 1000 + 2000, "+%d" % (g.score - sc0))
	for k in 180:
		g.step(ArcadeInput.new())
	check("paddles: next match: a new rival, 0-0", g.level == 2 and g.my_pts == 0 and g.foe_pts == 0 and g.rival_name() == "MAGNA" and g.state == "intro")
	check("paddles: later rivals are quicker and surer", g.foe_speed() > 110.0 and g.foe_miss() < 0.22 and g.foe_h() < g.PAD_H)
	g.level = 6
	check("paddles: the line-up comes round again, stronger", g.rival_name() == "PIP-9 MK 2")
	g.level = 2
	g.state = "play"
	g.foe_pts = 6
	g.me_y = 200.0
	_pp_ball(g, Vector2(40, 40), Vector2(-250, 0))
	_pp_steps(g, 60)
	for k in 250:
		g.step(ArcadeInput.new())
	check("paddles: lose a match and the game is over", g.over and not g.won)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("plasma_paddles")
	g2.setup(5, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.matches < 1:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("paddles: bot wins the first match", g2.matches == 1 and g2.score >= 1000, "matches %d score %d %d-%d" % [g2.matches, g2.score, g2.my_pts, g2.foe_pts])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("plasma_paddles")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("paddles: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Moon Guard (side-scrolling defender)
## Playing, nothing about, the ship at (400, 120) facing right with the view on it.
func _mg_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.foes.clear()
	g.shots.clear()
	g.mines.clear()
	g.lasers.clear()
	g.to_release = 1
	g.release_t = 999.0
	g.wave_t = 0.0
	g.hunter_t = 0.0
	g.invuln = 0.0
	g.fire_cool = 0.0
	g.ship = Vector2(400, 120)
	g.svx = 0.0
	g.face = 1.0
	g.cam = 470.0


func _mg_foe(g: ArcadeGame, kind: String, p: Vector2) -> Dictionary:
	var f: Dictionary = g._spawn(kind, p.x, p.y)
	f.fire_t = 999.0
	return f


func _mg_fire(g: ArcadeGame, steps := 12) -> void:
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	g.step(inp)
	for k in steps:
		g.step(ArcadeInput.new())


## Every colonist but the first out of the way (gone), the first walking at x without moving.
func _mg_one_colonist(g: ArcadeGame, x: float) -> Dictionary:
	for c in g.colonists:
		c.state = "gone"
	var col: Dictionary = g.colonists[0]
	col.state = "walk"
	col.vx = 0.0
	col.p = Vector2(x, g.ground_y(x) - 3.0)
	return col


func game_moon_guard() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("moon_guard")
	g.setup(3, false)
	var on_ground := true
	for c in g.colonists:
		on_ground = on_ground and String(c.state) == "walk" and absf(Vector2(c.p).y - (g.ground_y(Vector2(c.p).x) - 3.0)) < 0.01
	check("guard: 8 colonists on the ground, 3 ships, 3 bombs", g.colonists.size() == 8 and on_ground and g.lives == 3 and g.bombs == 3)
	for k in 300:
		g.step(ArcadeInput.new())
	check("guard: then the Grabbers come", g.state == "play" and not g.foes.is_empty())
	check("guard: the moon wraps round", is_equal_approx(g.wrapd(1270.0, 10.0), 20.0) and is_equal_approx(g.wrapd(10.0, 1270.0), -20.0))
	# Flying.
	_mg_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	check("guard: Right flies right, speeding up", g.face > 0.0 and g.svx > 100.0 and g.ship.x > 400.0)
	inp.dir = Vector2(-1, 0)
	g.step(inp)
	check("guard: the other way turns you round", g.face < 0.0)
	inp.dir = Vector2.ZERO
	var v0: float = absf(g.svx)
	for k in 60:
		g.step(inp)
	check("guard: let go and it slows down", absf(g.svx) < v0 * 0.3)
	_mg_calm(g)
	g.ship.x = 1278.0
	g.svx = 200.0
	g.step(ArcadeInput.new())
	check("guard: ... and round the moon", g.ship.x < 10.0)
	_mg_calm(g)
	inp.dir = Vector2(0, 1)
	for k in 120:
		g.step(inp)
	check("guard: Down dives, but not into the ground", is_equal_approx(g.ship.y, g.ground_y(g.ship.x) - 7.0))
	inp.dir = Vector2(0, -1)
	for k in 200:
		g.step(inp)
	check("guard: ... Up climbs to the top", is_equal_approx(g.ship.y, g.SKY + 5.0))
	# The laser.
	_mg_calm(g)
	_mg_one_colonist(g, 900.0)
	g.colonists[0].state = "gone"
	_mg_foe(g, "grabber", Vector2(480, 120))
	var sc0 := g.score
	_mg_fire(g)
	check("guard: FIRE: the laser downs a Grabber ahead (150)", g.foes.is_empty() and g.score - sc0 == 150 and g.killed == 1)
	_mg_calm(g)
	_mg_foe(g, "grabber", Vector2(330, 120))
	_mg_foe(g, "grabber", Vector2(480, 140))
	_mg_fire(g)
	check("guard: ... not one behind you or off the line", g.foes.size() == 2)
	_mg_calm(g)
	inp.clear()
	inp.a = true
	for k in 30:
		g.step(inp)
		check_quiet_max(g.lasers.size())
	check("guard: at most 4 laser beams at once", _q_max <= 4 and _q_max >= 3)
	# Grabbers.
	_mg_calm(g)
	g.ship = Vector2(100, 100)
	g.cam = 170.0
	var col := _mg_one_colonist(g, 640.0)
	var gr := _mg_foe(g, "grabber", Vector2(640, 90))
	var held := false
	for k in 400:
		g.step(ArcadeInput.new())
		if String(col.state) == "held":
			held = true
			break
	check("guard: a Grabber comes down and takes a colonist", held and int(gr.carry) == 0)
	var lost := false
	for k in 900:
		g.step(ArcadeInput.new())
		if String(col.state) == "gone":
			lost = true
			break
	check("guard: ... up to the sky: the colonist's lost and it turns Mutant", lost and String(gr.kind) == "mutant")
	# Rescue.
	_mg_calm(g)
	col = _mg_one_colonist(g, 480.0)
	gr = _mg_foe(g, "grabber", Vector2(480, 120))
	col.state = "held"
	gr.carry = 0
	sc0 = g.score
	_mg_fire(g, 6)
	check("guard: shoot a Grabber that has someone and they fall", String(col.state) == "fall" and g.score - sc0 == 150)
	g.ship = Vector2(col.p) + Vector2(0, -2)
	g.step(ArcadeInput.new())
	check("guard: catch them: 500", String(col.state) == "ship" and g.score - sc0 == 650)
	g.ship.y = g.ground_y(g.ship.x) - 8.0
	g.step(ArcadeInput.new())
	check("guard: set them down: 500 more", String(col.state) == "walk" and g.score - sc0 == 1150 and g.rescued == 1)
	_mg_calm(g)
	col = _mg_one_colonist(g, 900.0)
	col.state = "fall"
	col.vy = 0.0
	col.p = Vector2(900.0, g.ground_y(900.0) - 22.0)
	sc0 = g.score
	for k in 90:
		g.step(ArcadeInput.new())
	check("guard: dropped low down they land safely: 250", String(col.state) == "walk" and g.score - sc0 == 250)
	col.state = "fall"
	col.vy = 0.0
	col.p = Vector2(900.0, g.ground_y(900.0) - 110.0)
	for k in 200:
		g.step(ArcadeInput.new())
	check("guard: ... from high up they don't make it", String(col.state) == "gone")
	# Smart bomb.
	_mg_calm(g)
	_mg_foe(g, "grabber", Vector2(420, 60))
	_mg_foe(g, "mutant", Vector2(560, 180))
	_mg_foe(g, "grabber", Vector2(900, 100))
	g.shots.append({"p": Vector2(500, 100), "v": Vector2.ZERO, "t": 9.0})
	sc0 = g.score
	inp.clear()
	inp.b = true
	inp.b_just = true
	g.step(inp)
	check("guard: BOMB downs everything on the screen, not beyond", g.foes.size() == 1 and g.score - sc0 == 300 and g.bombs == 2 and g.shots.is_empty())
	g.bombs = 0
	g.step(inp)
	check("guard: ... while bombs last", g.foes.size() == 1)
	g.bombs = 2
	# Getting hit.
	_mg_calm(g)
	g.shots.append({"p": g.ship + Vector2(14, 0), "v": Vector2(-100, 0), "t": 4.0})
	for k in 10:
		g.step(ArcadeInput.new())
	check("guard: a shot downs your ship", g.state == "dead" and g.lives == 2)
	for k in 140:
		g.step(ArcadeInput.new())
	check("guard: ... back after a moment, shielded", g.state == "play" and g.invuln > 0.0)
	_mg_calm(g)
	g.mines.append({"p": g.ship + Vector2(3, 0), "t": 5.0})
	g.step(ArcadeInput.new())
	check("guard: so does a mine", g.state == "dead" and g.lives == 1)
	g.lives = 3
	_mg_calm(g)
	var lay := _mg_foe(g, "layer", Vector2(900, 100))
	for k in 200:
		g.step(ArcadeInput.new())
	check("guard: Mine Layers leave mines", not g.mines.is_empty() and g.foes.has(lay))
	_mg_calm(g)
	g.wave_t = 61.0
	g.hunter_t = 16.0
	g.step(ArcadeInput.new())
	var hunter := false
	for f in g.foes:
		hunter = hunter or String(f.kind) == "hunter"
	check("guard: a wave that drags on brings out a Hunter", hunter)
	# Waves.
	_mg_calm(g)
	g._fill_colonists()
	for c in g.colonists:
		c.state = "walk"
	g.colonists[0].state = "gone"
	g.colonists[1].state = "gone"
	g.to_release = 0
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("guard: wave over: 100 for each colonist left", g.state == "clear" and g.score - sc0 == 600, "+%d" % (g.score - sc0))
	for k in 190:
		g.step(ArcadeInput.new())
	var layers := 0
	for f in g.foes:
		if String(f.kind) == "layer":
			layers += 1
	check("guard: wave 2: Mine Layers join in", g.level == 2 and g.state == "intro" and layers == 1)
	_mg_calm(g)
	for c in g.colonists:
		c.state = "gone"
	g.to_release = 0
	g.step(ArcadeInput.new())
	for k in 190:
		g.step(ArcadeInput.new())
	var alive := 0
	for c in g.colonists:
		if String(c.state) != "gone":
			alive += 1
	check("guard: all colonists gone: a new lot next wave", g.level == 3 and alive == 8)
	_mg_calm(g)
	g.score = 14990
	g.next_extra = 15000
	var l0: int = g.lives
	var b0: int = g.bombs
	_mg_foe(g, "grabber", Vector2(480, 120))
	_mg_fire(g)
	check("guard: 15,000: an extra ship and bomb", g.lives == l0 + 1 and g.bombs == b0 + 1)
	_mg_calm(g)
	g.lives = 1
	g.mines.append({"p": g.ship, "t": 5.0})
	for k in 160:
		g.step(ArcadeInput.new())
	check("guard: the last ship down ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("moon_guard")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("guard: bot clears two waves", g2.level >= 3 and g2.killed >= 20, "wave %d killed %d" % [g2.level, g2.killed])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("moon_guard")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("guard: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


var _q_max := 0


func check_quiet_max(n: int) -> void:
	_q_max = maxi(_q_max, n)


# ---------------------------------------------------------------- Swarm Arena (twin-stick arena)
## A robot that stays put (no wandering, firing or building), already beamed in.
func _sa_bot(g: ArcadeGame, kind: String, p: Vector2) -> Dictionary:
	var b: Dictionary = g._add_bot(kind, p)
	b.think = 999.0
	b.fire_t = 999.0
	b.v = Vector2.ZERO
	b.born = 1.0
	return b


## Playing, you in the middle, nothing about but one still drone in a corner (so the wave isn't over).
func _sa_calm(g: ArcadeGame) -> Dictionary:
	g.state = "play"
	g.wave_intro = false
	g.bots.clear()
	g.pups.clear()
	g.shots.clear()
	g.sparks.clear()
	g.me = g.ARENA.get_center()
	g.fire_cool = 0.0
	g.zapped = 0
	g.walk_dir = Vector2.RIGHT
	return _sa_bot(g, "drone", Vector2(300, 222))


## One shot that way, then time for it to land.
func _sa_shoot(g: ArcadeGame, d: Vector2, wait := 16) -> void:
	var inp := ArcadeInput.new()
	inp.aim = d
	g.step(inp)
	for k in wait:
		g.step(ArcadeInput.new())


func _sa_pup(g: ArcadeGame, p: Vector2) -> Dictionary:
	var q := {"p": p, "v": Vector2.ZERO, "t": 0.0, "think": 999.0}
	g.pups.append(q)
	return q


func game_swarm_arena() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("swarm_arena")
	g.setup(3, false)
	var c: Vector2 = g.ARENA.get_center()
	var kinds := {}
	var far := true
	for b in g.bots:
		kinds[b.kind] = int(kinds.get(b.kind, 0)) + 1
		far = far and Vector2(b.p).distance_to(c) >= g.SAFE_R
	check("arena: wave 1: 14 drones and 6 nodes, none near you; 3 pups; 3 lives", int(kinds.get("drone", 0)) == 14 and int(kinds.get("node", 0)) == 6 and kinds.size() == 2 and far and g.pups.size() == 3 and g.lives == 3 and g.me == c, str(kinds))
	var w2: Dictionary = g.wave_counts(2)
	var w3: Dictionary = g.wave_counts(3)
	check("arena: zappers from wave 2, nests and ironhides from wave 3", int(w2.zapper) == 2 and int(w2.nest) == 0 and int(w3.nest) == 1 and int(w3.ironhide) == 1 and int(w3.drone) == 22)
	var at: Array = []
	for b in g.bots:
		at.append(b.p)
	for k in 60:
		g.step(ArcadeInput.new())
	var still := true
	for i in g.bots.size():
		still = still and Vector2(g.bots[i].p) == Vector2(at[i])
	check("arena: the robots wait while the wave starts", g.state == "intro" and still)
	for k in 90:
		g.step(ArcadeInput.new())
	var moved := false
	for i in g.bots.size():
		moved = moved or Vector2(g.bots[i].p) != Vector2(at[i])
	check("arena: ... then come for you", g.state == "play" and moved)
	# Moving and shooting.
	_sa_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 60:
		g.step(inp)
	check("arena: the stick walks you, 92 a second", absf(g.me.x - (c.x + 92.0)) < 1.5)
	for k in 60:
		g.step(inp)
	check("arena: ... up to the wall", is_equal_approx(g.me.x, g.ARENA.end.x - g.ME_R))
	_sa_calm(g)
	inp.clear()
	inp.aim = Vector2(1, 0)
	g.step(inp)
	check("arena: the aim stick shoots that way", g.shots.size() == 1 and Vector2(g.shots[0].v).x > 300.0)
	var fired := [0]
	g.sound.connect(func(n: String, _p: float, _v: float) -> void: fired[0] += 1 if n == "laser" else 0)
	g.attract = false
	for k in 59:
		g.step(inp)
	check("arena: held, about 10 shots a second", fired[0] >= 9 and fired[0] <= 11, "%d" % fired[0])
	inp.clear()
	inp.pointer_down = true
	inp.pointer = g.me + Vector2(0, -50)
	check("arena: holding the mouse shoots at the cursor", g.shoot_dir(inp).is_equal_approx(Vector2(0, -1)))
	inp.clear()
	g.walk_dir = Vector2(-1, 0)
	inp.a = true
	check("arena: FIRE shoots the way you're moving", g.shoot_dir(inp) == Vector2(-1, 0))
	inp.clear()
	check("arena: nothing held, no shooting", g.shoot_dir(inp) == Vector2.ZERO)
	# Robots.
	_sa_calm(g)
	var d := _sa_bot(g, "drone", g.me + Vector2(40, 0))
	var sc0 := g.score
	_sa_shoot(g, Vector2.RIGHT)
	check("arena: a shot zaps a drone: 100", not g.bots.has(d) and g.score - sc0 == 100 and g.zapped == 1)
	_sa_calm(g)
	var nd := _sa_bot(g, "node", g.me + Vector2(0, 30))
	sc0 = g.score
	check("arena: electro nodes don't count towards the wave", g._left() == 1)
	_sa_shoot(g, Vector2.DOWN)
	check("arena: ... shot: 25", not g.bots.has(nd) and g.score - sc0 == 25 and g.zapped == 0)
	_sa_calm(g)
	_sa_bot(g, "node", g.me + Vector2(3, 0))
	g.step(ArcadeInput.new())
	check("arena: ... and deadly to touch", g.state == "dead")
	_sa_calm(g)
	var ns := _sa_bot(g, "nest", g.me + Vector2(50, 0))
	sc0 = g.score
	for k in 3:
		_sa_shoot(g, Vector2.RIGHT)
	check("arena: a nest takes 4 hits", g.bots.has(ns) and int(ns.hp) == 1 and g.score == sc0)
	_sa_shoot(g, Vector2.RIGHT)
	check("arena: ... 500", not g.bots.has(ns) and g.score - sc0 == 500)
	_sa_calm(g)
	ns = _sa_bot(g, "nest", g.me + Vector2(-80, -60))
	ns.fire_t = 0.01
	var n0: int = g.bots.size()
	for k in 3:
		g.step(ArcadeInput.new())
	check("arena: nests build drones", g.bots.size() == n0 + 1 and int(ns.made) == 1 and String(g.bots[-1].kind) == "drone")
	_sa_calm(g)
	var ih := _sa_bot(g, "ironhide", g.me + Vector2(60, 0))
	sc0 = g.score
	var x0: float = Vector2(ih.p).x
	inp.clear()
	inp.aim = Vector2.RIGHT
	g.step(inp)
	var hit_at := -1.0
	for k in 12:
		var hp0: int = ih.hp
		g.step(ArcadeInput.new())
		if int(ih.hp) < hp0:
			hit_at = Vector2(ih.p).x
			break
	check("arena: an ironhide is knocked back by a hit", int(ih.hp) == 6 and hit_at > x0, "%.1f -> %.1f" % [x0, hit_at])
	for k in 6:
		_sa_shoot(g, Vector2.RIGHT, 20)
	check("arena: ... 7 hits: 300", not g.bots.has(ih) and g.score - sc0 == 300, "+%d" % (g.score - sc0))
	_sa_calm(g)
	var q := _sa_pup(g, Vector2(200, 60))
	ih = _sa_bot(g, "ironhide", Vector2(200, 78))
	sc0 = g.score
	for k in 120:
		g.step(ArcadeInput.new())
	check("arena: ironhides squash pups", not g.pups.has(q) and g.score == sc0)
	_sa_calm(g)
	var z := _sa_bot(g, "zapper", g.me + Vector2(100, 0))
	z.fire_t = 0.01
	for k in 3:
		g.step(ArcadeInput.new())
	check("arena: zappers spit sparks at you", g.sparks.size() == 1 and Vector2(g.sparks[0].v).x < 0.0)
	# Pups.
	_sa_calm(g)
	var gains: Array = []
	for k in 6:
		_sa_pup(g, g.me + Vector2(2, 0))
		sc0 = g.score
		g.step(ArcadeInput.new())
		gains.append(g.score - sc0)
	check("arena: pups: 1,000, 2,000, 3,000, 4,000, 5,000, 5,000", gains == [1000, 2000, 3000, 4000, 5000, 5000] and g.pups.is_empty(), str(gains))
	g._start_wave()
	check("arena: ... and from 1,000 again next wave", g.pup_n == 0)
	# Losing a life.
	_sa_calm(g)
	var l0: int = g.lives
	d = _sa_bot(g, "drone", g.me + Vector2(5, 0))
	d.born = 0.0
	g.step(ArcadeInput.new())
	check("arena: a robot still beaming in can't hurt you", g.state == "play")
	d.born = 1.0
	g.step(ArcadeInput.new())
	check("arena: touching a robot costs a life", g.state == "dead" and g.lives == l0 - 1)
	for k in 112:
		g.step(ArcadeInput.new())
	check("arena: ... back in the middle with the robots pushed away", g.state == "intro" and g.me == c and Vector2(d.p).distance_to(c) >= g.SAFE_R)
	_sa_calm(g)
	g.sparks.append({"p": g.me + Vector2(10, 0), "v": Vector2(-100, 0), "t": 5.0})
	for k in 10:
		g.step(ArcadeInput.new())
	check("arena: so does a spark", g.state == "dead")
	# Waves.
	_sa_calm(g)
	g.bots.clear()
	_sa_bot(g, "node", Vector2(300, 222))
	var lv: int = g.level
	g.step(ArcadeInput.new())
	check("arena: only nodes left: the wave is clear", g.state == "clear")
	for k in 170:
		g.step(ArcadeInput.new())
	kinds = {}
	for b in g.bots:
		kinds[b.kind] = int(kinds.get(b.kind, 0)) + 1
	check("arena: ... next wave", g.level == lv + 1 and g.state == "intro" and int(kinds.get("drone", 0)) == int(g.wave_counts(g.level).drone))
	_sa_calm(g)
	g.score = 39950
	g.next_extra = 40000
	l0 = g.lives
	_sa_bot(g, "drone", g.me + Vector2(40, 0))
	_sa_shoot(g, Vector2.RIGHT)
	check("arena: 40,000: an extra life", g.lives == l0 + 1 and g.next_extra == 80000)
	_sa_calm(g)
	g.lives = 1
	_sa_bot(g, "drone", g.me)
	for k in 120:
		g.step(ArcadeInput.new())
	check("arena: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("swarm_arena")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.level < 4:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("arena: bot clears three waves", g2.level >= 4 and g2.zapped >= 40, "wave %d zapped %d" % [g2.level, g2.zapped])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("swarm_arena")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("arena: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Prism Hop (pyramid hopper)
## Playing on a fresh board, Bip on the top cube, nobody else about and no discs.
func _ph_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.foes.clear()
	g.spawn_t = 999.0
	g.egg_done = true
	g.board_t = 10.0
	g.hero = Vector2i(0, 0)
	g.hero_from = g.hero
	g.hero_u = 1.0
	g.frozen = 0.0
	g._buffer = -1
	g.discs.clear()
	g.tops.fill(0)


func _ph_at(g: ArcadeGame, c: Vector2i) -> void:
	g.hero = c
	g.hero_from = c
	g.hero_u = 1.0


func _ph_go(g: ArcadeGame, d: int) -> void:
	var inp := ArcadeInput.new()
	inp.dir = Vector2.from_angle(deg_to_rad([-135.0, -45.0, 135.0, 45.0][d]))
	g.step(inp)
	for k in 20:
		g.step(ArcadeInput.new())


func _ph_foe(g: ArcadeGame, kind: String, c: Vector2i, wait := 999.0) -> Dictionary:
	var f: Dictionary = g.drop_in(kind, c)
	f.u = 1.0
	f.prev = c
	f.wait = wait
	return f


func _ph_wait(g: ArcadeGame, secs: float) -> void:
	for k in int(secs * 60.0):
		g.step(ArcadeInput.new())


func game_prism_hop() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("prism_hop")
	g.setup(3, false)
	var edge := true
	for dc in g.discs:
		var c: Vector2i = dc
		edge = edge and c.x >= 2 and c.x <= 5 and (c.y == -1 or c.y == c.x + 1)
	check("hop: 28 cubes at the start colour, Bip on top, 2 discs at the edges, 3 lives", g.tops.size() == 28 and g.left_to_turn() == 28 and g.hero == Vector2i(0, 0) and g.discs.size() == 2 and edge and g.lives == 3)
	_ph_wait(g, 2.1)
	check("hop: then play", g.state == "play")
	check("hop: hops between cubes", g._hops(Vector2i(0, 0), Vector2i(6, 0)) == 6 and g._hops(Vector2i(3, 1), Vector2i(3, 2)) == 2 and g._hops(Vector2i(2, 1), Vector2i(4, 2)) == 2)
	check("hop: Up, Right, Down, Left hop up-right, down-right, down-left, up-left", g.dir_hop(Vector2.UP) == 1 and g.dir_hop(Vector2.RIGHT) == 3 and g.dir_hop(Vector2.DOWN) == 2 and g.dir_hop(Vector2.LEFT) == 0)
	check("hop: ... two arrows give the diagonal between them", g.dir_hop(Vector2(-1, -1)) == 0 and g.dir_hop(Vector2(1, -1)) == 1 and g.dir_hop(Vector2(-1, 1)) == 2 and g.dir_hop(Vector2(1, 1)) == 3)
	_ph_calm(g)
	_ph_at(g, Vector2i(3, 1))
	var bp: Vector2 = g.cell_pos(Vector2i(3, 1)) + Vector2(0, -6)
	check("hop: a tap hops towards it", g.point_hop(bp + Vector2(20, -10)) == 1 and g.point_hop(bp + Vector2(-20, -10)) == 0 and g.point_hop(bp + Vector2(5, 30)) == 3 and g.point_hop(bp + Vector2(-5, 30)) == 2)
	# Hopping and turning tops.
	_ph_calm(g)
	var sc0 := g.score
	_ph_go(g, 3)
	check("hop: a hop down-right lands on the next row and turns its top: 25", g.hero == Vector2i(1, 1) and g.tops[g.idx(Vector2i(1, 1))] == 1 and g.score - sc0 == 25)
	g.tops[0] = 1
	_ph_go(g, 0)
	check("hop: ... back up-left; an already turned top scores nothing", g.hero == Vector2i(0, 0) and g.score - sc0 == 25)
	_ph_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2.DOWN
	for k in 60:
		g.step(inp)
	check("hop: holding a direction keeps hopping", g.hero.x >= 3 and g.hero.y == 0)
	_ph_calm(g)
	inp.clear()
	inp.dir = Vector2.RIGHT
	g.step(inp)
	inp.clear()
	for k in 5:
		g.step(inp)
	inp.pointer_down = true
	inp.pointer_just = true
	inp.pointer = g.cell_pos(Vector2i(2, 1)) + Vector2(0, -10)
	g.step(inp)
	inp.clear()
	_ph_wait(g, 0.6)
	check("hop: a tap made mid-hop is kept for the landing", g.hero == Vector2i(2, 1), str(g.hero))
	_ph_calm(g)
	inp.clear()
	inp.pointer_down = true
	inp.pointer = g.cell_pos(Vector2i(4, 1)) + Vector2(0, -6)
	inp.pointer_just = true
	g.step(inp)
	inp.pointer_just = false
	for k in 150:
		g.step(inp)
	check("hop: a held finger walks Bip to it and stops there", g.hero == Vector2i(4, 1) and g.hero_u >= 1.0, str(g.hero))
	# Edges and discs.
	_ph_calm(g)
	var l0: int = g.lives
	_ph_go(g, 0)
	check("hop: off the edge: Bip falls", g.state == "fall")
	_ph_wait(g, 1.2)
	check("hop: ... a life lost, back on top", g.lives == l0 - 1 and g.hero == Vector2i(0, 0) and g.state == "intro")
	_ph_calm(g)
	g.discs = [Vector2i(2, -1)]
	_ph_at(g, Vector2i(3, 0))
	_ph_go(g, 0)
	check("hop: onto a disc: a ride", g.state == "ride" and g.discs.is_empty())
	_ph_wait(g, 1.6)
	check("hop: ... to the top", g.state == "play" and g.hero == Vector2i(0, 0) and g.tops[0] == 1)
	_ph_calm(g)
	g.discs = [Vector2i(2, -1)]
	_ph_at(g, Vector2i(3, 0))
	var sp := _ph_foe(g, "springer", Vector2i(4, 0), 0.0)
	g.tops[0] = 1
	sc0 = g.score
	_ph_go(g, 0)
	_ph_wait(g, 1.6)
	check("hop: the Springer follows Bip off the edge: 500", not g.foes.has(sp) and g.score - sc0 == 500, "+%d" % (g.score - sc0))
	# The others.
	_ph_calm(g)
	_ph_at(g, Vector2i(1, 0))
	l0 = g.lives
	g.drop_in("bouncer", Vector2i(1, 0))
	_ph_wait(g, 0.6)
	check("hop: a Bouncer landing on Bip costs a life", g.state == "caught")
	_ph_wait(g, 1.4)
	check("hop: ... Bip stays where he was", g.lives == l0 - 1 and g.hero == Vector2i(1, 0) and g.foes.is_empty())
	_ph_calm(g)
	var b := _ph_foe(g, "bouncer", Vector2i(2, 1), 0.0)
	var seen := {}
	for k in 300:
		g.step(ArcadeInput.new())
		if g.foes.has(b):
			seen[Vector2i(b.cell).x] = true
	check("hop: Bouncers roll down a row at a time and off the bottom", not g.foes.has(b) and seen.has(3) and seen.has(6))
	_ph_calm(g)
	var egg := _ph_foe(g, "egg", Vector2i(6, 2), 0.0)
	_ph_wait(g, 0.2)
	check("hop: the egg hatches at the bottom into the Springer", String(egg.kind) == "springer" and g.foes.has(egg))
	_ph_calm(g)
	_ph_at(g, Vector2i(2, 1))
	sp = _ph_foe(g, "springer", Vector2i(6, 3), 0.0)
	var d0: int = g._hops(Vector2i(sp.cell), g.hero)
	_ph_wait(g, 0.5)
	check("hop: the Springer comes after Bip", g._hops(Vector2i(sp.cell), g.hero) == d0 - 1)
	_ph_calm(g)
	_ph_at(g, Vector2i(2, 1))
	b = _ph_foe(g, "bouncer", Vector2i(4, 1), 0.0)
	var fr := _ph_foe(g, "frost", Vector2i(2, 1))
	sc0 = g.score
	g.step(ArcadeInput.new())
	var bc: Vector2i = b.cell
	_ph_wait(g, 2.5)
	check("hop: the Frost orb stops everything: 100", not g.foes.has(fr) and g.frozen > 0.0 and Vector2i(b.cell) == bc and g.score - sc0 == 100)
	_ph_wait(g, 1.0)
	check("hop: ... for 3 seconds", g.frozen == 0.0)
	_ph_calm(g)
	g.tops[g.idx(Vector2i(3, 1))] = 1
	g.tops[g.idx(Vector2i(3, 2))] = 1
	var sm := _ph_foe(g, "smudge", Vector2i(2, 1), 0.0)
	_ph_at(g, Vector2i(6, 0))
	_ph_wait(g, 0.5)
	check("hop: a Smudge undoes a top it lands on", Vector2i(sm.cell).x == 3 and g.tops[g.idx(Vector2i(3, 1))] + g.tops[g.idx(Vector2i(3, 2))] == 1)
	_ph_calm(g)
	_ph_at(g, Vector2i(2, 1))
	sm = _ph_foe(g, "smudge", Vector2i(2, 1))
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("hop: ... catch it: 300", not g.foes.has(sm) and g.score - sc0 == 300 and g.state == "play")
	# Boards and rules.
	_ph_calm(g)
	g.discs = [Vector2i(3, -1), Vector2i(4, 5)]
	g.tops.fill(1)
	g.tops[g.idx(Vector2i(1, 1))] = 0
	var lv: int = g.level
	sc0 = g.score
	_ph_go(g, 3)
	check("hop: the last top turned: the board's done, 1,000 + 50 a disc left", g.state == "clear" and g.score - sc0 == 25 + mini(1000 + 250 * (lv - 1), 5000) + 100)
	_ph_wait(g, 2.7)
	check("hop: ... the next board", g.level == lv + 1 and g.left_to_turn() == 28 and g.state == "intro")
	g.level = 4
	_ph_calm(g)
	_ph_go(g, 3)
	var one: int = g.tops[g.idx(Vector2i(1, 1))]
	_ph_go(g, 0)
	_ph_go(g, 3)
	check("hop: boards 4 to 6: two hops a top", g.stages() == 3 and one == 1 and g.tops[g.idx(Vector2i(1, 1))] == 2)
	g.level = 7
	_ph_calm(g)
	_ph_go(g, 3)
	_ph_go(g, 0)
	_ph_go(g, 3)
	check("hop: boards 7 to 9: hop again and it turns back", g.stages() == 2 and g.tops[g.idx(Vector2i(1, 1))] == 0)
	g.level = 10
	_ph_calm(g)
	g.tops[g.idx(Vector2i(1, 1))] = 2
	_ph_go(g, 3)
	check("hop: boards 10 to 12: a finished top slips back", g.stages() == 3 and g.tops[g.idx(Vector2i(1, 1))] == 1)
	g.level = 1
	_ph_calm(g)
	g.score = 11990
	g.next_extra = 12000
	l0 = g.lives
	_ph_go(g, 3)
	check("hop: 12,000: an extra life", g.lives == l0 + 1 and g.next_extra == 24000)
	_ph_calm(g)
	g.lives = 1
	_ph_go(g, 0)
	_ph_wait(g, 1.2)
	check("hop: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("prism_hop")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("hop: bot turns two boards", g2.level >= 3, "board %d" % g2.level)
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("prism_hop")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("hop: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Core Burrow (digger)
## Playing on fresh soil (just the start shaft dug), you at the start, nothing
## about but one stunned grub far away in the bottom corner (so the level isn't over).
func _cb_calm(g: ArcadeGame) -> Dictionary:
	g.state = "play"
	g.grid.fill(g.SOIL)
	for x in g.COLS:
		g.grid[g.gi(Vector2i(x, 0))] = g.AIR
		g.grid[g.gi(Vector2i(x, 1))] = g.AIR
	for y in range(2, g.START.y + 1):
		g.grid[g.gi(Vector2i(g.START.x, y))] = g.DUG
	g.critters.clear()
	g.boulders.clear()
	g._place_me()
	g.crystal_t = 0.0
	g.dropped = 0
	g.pulse_cool = 0.0
	_cb_dig(g, [Vector2i(1, 13)])
	var anchor := _cb_crit(g, "grub", Vector2i(1, 13))
	anchor.stage = 1
	anchor.stun_t = 999.0
	return anchor


func _cb_dig(g: ArcadeGame, cells: Array) -> void:
	for c in cells:
		g.grid[g.gi(Vector2i(c))] = g.DUG


func _cb_crit(g: ArcadeGame, kind: String, at: Vector2i) -> Dictionary:
	var cr: Dictionary = g._add_critter(kind, at)
	cr.face = Vector2i.RIGHT
	return cr


func _cb_steps(g: ArcadeGame, n: int, d := Vector2i.ZERO) -> void:
	var inp := ArcadeInput.new()
	inp.dir4 = d
	inp.dir = Vector2(d)
	for k in n:
		g.step(inp)


func _cb_pulse(g: ArcadeGame) -> void:
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	g.step(inp)
	_cb_steps(g, 18)


func game_core_burrow() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("core_burrow")
	g.setup(3, false)
	var kinds := {}
	var apart := true
	for cr in g.critters:
		kinds[cr.kind] = int(kinds.get(cr.kind, 0)) + 1
		apart = apart and Vector2(cr.pos).distance_to(Vector2(g.START)) >= 2.5
	var shaft := true
	for y in range(2, 8):
		shaft = shaft and g.tile(Vector2i(10, y)) == g.DUG
	check("burrow: depth 1: 3 grubs and a scorcher away from you, 4 boulders, the start shaft dug", int(kinds.get("grub", 0)) == 3 and int(kinds.get("scorcher", 0)) == 1 and apart and g.boulders.size() == 4 and shaft and g.me == Vector2(g.START) and g.lives == 3, str(kinds))
	var at: Array = []
	for cr in g.critters:
		at.append(cr.pos)
	_cb_steps(g, 100)
	var still := true
	for i in g.critters.size():
		still = still and Vector2(g.critters[i].pos) == Vector2(at[i])
	check("burrow: everything waits while the level starts", g.state == "intro" and still)
	_cb_steps(g, 30)
	check("burrow: ... then play", g.state == "play")
	check("burrow: layers score 200, 300, 400, 500 by depth", g.layer_of(2) == 0 and g.layer_of(4) == 0 and g.layer_of(5) == 1 and g.layer_of(8) == 2 and g.layer_of(11) == 3 and g.layer_of(14) == 3)
	# Digging and walking.
	_cb_calm(g)
	var sc0 := g.score
	_cb_steps(g, 30, Vector2i.DOWN)
	check("burrow: walking into soil digs it: 10 a tile", g.me.x == 10.0 and g.me.y > 8.0 and g.tile(Vector2i(10, 8)) == g.DUG and g.score - sc0 >= 10 and (g.score - sc0) % 10 == 0)
	_cb_calm(g)
	_cb_steps(g, 8, Vector2i.DOWN)
	var mid: float = g.me.y
	_cb_steps(g, 40, Vector2i.RIGHT)
	check("burrow: a turn between tiles waits for the next tile", mid > 7.0 and mid < 8.0 and g.me.y == 8.0 and g.me.x > 10.5)
	_cb_calm(g)
	_cb_steps(g, 150, Vector2i.UP)
	check("burrow: up the shaft to the surface, no further", g.me == Vector2(10, 1))
	_cb_calm(g)
	g.boulders.append({"tile": Vector2i(11, 7), "y": 7.0, "state": "rest", "t": 0.0, "crushed": 0})
	_cb_steps(g, 20, Vector2i.RIGHT)
	check("burrow: boulders block the way", g.me == Vector2(g.START) and g.face == Vector2i.RIGHT)
	_cb_calm(g)
	var inp := ArcadeInput.new()
	inp.turn = Vector2i.DOWN
	g.step(inp)
	_cb_steps(g, 30)
	check("burrow: a swipe keeps you going that way", g.me.y > 8.0)
	# The pulse.
	_cb_calm(g)
	_cb_dig(g, [Vector2i(10, 8), Vector2i(10, 9)])
	var gr := _cb_crit(g, "grub", Vector2i(10, 9))
	sc0 = g.score
	_cb_pulse(g)
	check("burrow: PULSE stuns a critter in your tunnel", int(gr.stage) == 1 and Vector2(gr.pos) == Vector2(10, 9))
	_cb_pulse(g)
	_cb_pulse(g)
	check("burrow: ... three pulses pop it: 400 at that depth", not g.critters.has(gr) and g.score - sc0 == 400, "+%d" % (g.score - sc0))
	_cb_calm(g)
	_cb_dig(g, [Vector2i(10, 8), Vector2i(10, 9)])
	gr = _cb_crit(g, "grub", Vector2i(10, 9))
	_cb_pulse(g)
	gr.stun_t = 0.1
	_cb_steps(g, 20)
	check("burrow: ... left alone it recovers", int(gr.stage) == 0)
	_cb_calm(g)
	_cb_dig(g, [Vector2i(10, 8), Vector2i(10, 10)])
	gr = _cb_crit(g, "grub", Vector2i(10, 10))
	gr.stage = 0
	_cb_pulse(g)
	check("burrow: the beam stops at soil", int(gr.stage) == 0 or Vector2(gr.pos) != Vector2(10, 10))
	_cb_calm(g)
	_cb_dig(g, [Vector2i(10, 8), Vector2i(10, 9)])
	var sc := _cb_crit(g, "scorcher", Vector2i(10, 9))
	sc0 = g.score
	for k in 3:
		_cb_pulse(g)
	check("burrow: scorchers score double: 800", not g.critters.has(sc) and g.score - sc0 == 800)
	# Critters.
	_cb_calm(g)
	var l0: int = g.lives
	gr = _cb_crit(g, "grub", g.START)
	gr.stage = 1
	gr.stun_t = 999.0
	g.step(ArcadeInput.new())
	check("burrow: a stunned critter can't hurt you", g.state == "play")
	gr.stage = 0
	g.step(ArcadeInput.new())
	check("burrow: touching a critter costs a life", g.state == "dead" and g.lives == l0 - 1)
	_cb_steps(g, 120)
	check("burrow: ... everyone back where they started", g.state == "intro" and g.me == Vector2(g.START) and Vector2(gr.pos) == Vector2(gr.home))
	_cb_calm(g)
	var cells: Array = []
	for y in range(8, 13):
		cells.append(Vector2i(10, y))
	_cb_dig(g, cells)
	gr = _cb_crit(g, "grub", Vector2i(10, 12))
	_cb_steps(g, 40)
	check("burrow: grubs follow the tunnels to you", Vector2(gr.pos).y < 11.0 and not bool(gr.ghost))
	_cb_calm(g)
	_cb_dig(g, [Vector2i(3, 12)])
	gr = _cb_crit(g, "grub", Vector2i(3, 12))
	gr.bored = 99.0
	_cb_steps(g, 60)
	var gp: Vector2 = gr.pos
	check("burrow: shut in, a grub drifts through the soil as a ghost", bool(gr.ghost) and gp.distance_to(Vector2(g.START)) < Vector2(3, 12).distance_to(Vector2(g.START)) - 0.8)
	var cells2: Array = []
	for y in range(8, 13):
		cells2.append(Vector2i(6, y))
	for x in range(6, 11):
		cells2.append(Vector2i(x, 8))
	_cb_dig(g, cells2)
	_cb_steps(g, 180)
	check("burrow: ... and turns solid again in a tunnel that leads to you", not bool(gr.ghost) and g.state == "play" and Vector2(gr.pos).x >= 5.9)
	_cb_calm(g)
	sc = _cb_crit(g, "scorcher", Vector2i(7, 7))
	sc.charge = 0.02
	sc.face = Vector2i.RIGHT
	_cb_steps(g, 6)
	check("burrow: a scorcher's fire reaches through the soil", g.state == "dead")
	# Boulders.
	_cb_calm(g)
	_cb_dig(g, [Vector2i(12, 6), Vector2i(12, 7), Vector2i(12, 8)])
	var b := {"tile": Vector2i(12, 5), "y": 5.0, "state": "rest", "t": 0.0, "crushed": 0}
	g.boulders.append(b)
	gr = _cb_crit(g, "grub", Vector2i(12, 8))
	gr.stage = 1
	gr.stun_t = 999.0
	sc0 = g.score
	_cb_steps(g, 2)
	check("burrow: dug under, a boulder wobbles", String(b.state) == "wobble")
	_cb_steps(g, 90)
	check("burrow: ... drops and crushes what's below: 1,000", not g.critters.has(gr) and g.score - sc0 == 1000 and g.crushed >= 1, "+%d" % (g.score - sc0))
	_cb_steps(g, 40)
	check("burrow: ... then breaks up", not g.boulders.has(b))
	_cb_calm(g)
	_cb_dig(g, [Vector2i(12, 6)])
	b = {"tile": Vector2i(12, 5), "y": 5.0, "state": "rest", "t": 0.0, "crushed": 0}
	g.boulders.append(b)
	g.me = Vector2(12, 6)
	_cb_steps(g, 30)
	check("burrow: it waits while you're right under it", String(b.state) == "rest")
	_cb_calm(g)
	_cb_dig(g, [Vector2i(12, 6), Vector2i(12, 7), Vector2i(12, 8)])
	g.boulders.append({"tile": Vector2i(12, 5), "y": 5.0, "state": "rest", "t": 0.0, "crushed": 0})
	g.me = Vector2(12, 8)
	_cb_steps(g, 90)
	check("burrow: a falling boulder crushes you too", g.state == "dead")
	_cb_calm(g)
	g.dropped = 1
	_cb_dig(g, [Vector2i(12, 6)])
	g.boulders.append({"tile": Vector2i(12, 5), "y": 5.0, "state": "rest", "t": 0.0, "crushed": 0})
	g.me = Vector2(10, 1)
	_cb_steps(g, 90)
	check("burrow: two boulders down: a moon crystal where you started", g.crystal_t > 0.0)
	g.me = Vector2(g.START)
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("burrow: ... 400", g.crystal_t == 0.0 and g.score - sc0 == 400)
	# The last critter, levels, lives.
	_cb_calm(g)
	g.critters.clear()
	_cb_dig(g, [Vector2i(10, 8), Vector2i(10, 9), Vector2i(4, 10)])
	gr = _cb_crit(g, "grub", Vector2i(10, 9))
	var last := _cb_crit(g, "grub", Vector2i(4, 10))
	for k in 3:
		_cb_pulse(g)
	check("burrow: the last critter runs for the surface", g.critters.size() == 1 and bool(last.flee))
	var lv: int = g.level
	for k in 900:
		g.step(ArcadeInput.new())
		if g.critters.is_empty():
			break
	check("burrow: ... and gets away (no points)", g.critters.is_empty() and g.state == "clear")
	_cb_steps(g, 150)
	check("burrow: next depth: more critters", g.level == lv + 1 and g.critters.size() == mini(3 + g.level, 8) and g.state == "intro")
	_cb_calm(g)
	g.score = 19995
	g.next_extra = 20000
	l0 = g.lives
	_cb_steps(g, 10, Vector2i.DOWN)
	check("burrow: 20,000: an extra life", g.lives == l0 + 1 and g.next_extra == 40000)
	_cb_calm(g)
	g.lives = 1
	gr = _cb_crit(g, "grub", g.START)
	_cb_steps(g, 130)
	check("burrow: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("core_burrow")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("burrow: bot clears two depths", g2.level >= 3 and g2.popped >= 6, "depth %d popped %d" % [g2.level, g2.popped])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("core_burrow")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("burrow: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Moth Riders (flap jouster)
## Playing, nobody about (one rider held back in the queue so the wave isn't
## over), geysers quiet, you standing on the floor pad, ready.
func _mr_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.foes.clear()
	g.pods.clear()
	g.strays.clear()
	g.queue = [0]
	g.spawn_t = 999.0
	g.streak = 0
	for vt in g.vents:
		vt.phase = "idle"
		vt.t = 999.0
	g._new_me(g.PADS[0], 0.0)


func _mr_air(g: ArcadeGame, at: Vector2, v := Vector2.ZERO) -> void:
	g.me.pos = at
	g.me.vel = v
	g.me.ground = false


func _mr_foe(g: ArcadeGame, tier: int, at: Vector2) -> Dictionary:
	var f: Dictionary = g._foe(tier, at)
	f.state = "fly"
	f.ground = false
	f.t = 5.0
	f.think = 99.0
	f.tx = at.x
	f.ty = at.y
	g.foes.append(f)
	return f


func _mr_steps(g: ArcadeGame, n: int, sx := 0.0, flap := false) -> void:
	var inp := ArcadeInput.new()
	inp.dir = Vector2(sx, 0)
	for k in n:
		inp.a = flap
		inp.a_just = flap and k == 0
		g.step(inp)


func game_moth_riders() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("moth_riders")
	g.setup(3, false)
	check("moth: wave 1: three Skimmers to come, you on the floor pad, 3 moths", g.queue == [0, 0, 0] and g.foes.is_empty() and Vector2(g.me.pos) == Vector2(g.PADS[0]) and g.lives == 3)
	check("moth: waves bring Raiders, then Dreads; every fifth wave is a cocoon wave", g.wave_riders(2).has(1) and not g.wave_riders(4).has(2) and g.wave_riders(6).has(2) and g.wave_riders(5) == [1] and g.wave_riders(30).size() <= 8)
	_mr_steps(g, 60)
	check("moth: nothing beams in while the wave starts", g.state == "intro" and g.foes.is_empty())
	_mr_steps(g, 120)
	var pads_ok: bool = not g.foes.is_empty()
	for f in g.foes:
		if String(f.state) == "beam":
			pads_ok = pads_ok and g.PADS.has(Vector2(f.pos)) and g.gap(f.pos, g.me.pos).length() >= 60.0
	check("moth: ... then riders beam in on pads away from you", g.state == "play" and pads_ok)
	# Flying.
	_mr_calm(g)
	_mr_steps(g, 1, 0.0, true)
	check("moth: FLAP lifts you off", Vector2(g.me.vel).y < 0.0 and not bool(g.me.ground))
	_mr_steps(g, 90)
	check("moth: ... and you sink back down and land", bool(g.me.ground) and Vector2(g.me.pos).y == g.FLOOR_Y)
	_mr_calm(g)
	g.me.pos = Vector2(110, g.FLOOR_Y)
	_mr_steps(g, 70, 0.0, true)
	check("moth: holding FLAP keeps flapping (you climb)", Vector2(g.me.pos).y < g.FLOOR_Y - 40.0)
	_mr_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(0, -1)
	g.step(inp)
	check("moth: up flaps too", Vector2(g.me.vel).y < 0.0)
	_mr_calm(g)
	_mr_steps(g, 60, 1.0)
	check("moth: steering runs you along, up to full speed", Vector2(g.me.vel).x == g.MAX_VX and int(g.me.face) == 1)
	_mr_calm(g)
	_mr_air(g, Vector2(64, 90), Vector2(0, 40))
	_mr_steps(g, 40)
	check("moth: you land on a ledge", bool(g.me.ground) and Vector2(g.me.pos).y == 104.0)
	_mr_calm(g)
	_mr_air(g, Vector2(160, 190), Vector2(0, -140))
	var high := 999.0
	for k in 30:
		g.step(ArcadeInput.new())
		high = minf(high, Vector2(g.me.pos).y - g.BODY_H)
	check("moth: a ledge overhead stops you (no flying through)", high >= 166.0 - 0.5)
	_mr_calm(g)
	_mr_air(g, Vector2(318, 120), Vector2(100, -60))
	_mr_steps(g, 5)
	check("moth: off one side, back on the other", Vector2(g.me.pos).x < 10.0)
	_mr_calm(g)
	_mr_air(g, Vector2(160, 45), Vector2(0, -140))
	_mr_steps(g, 10)
	check("moth: the cavern roof stops you", Vector2(g.me.pos).y - g.BODY_H >= g.CEIL)
	# Clashes.
	_mr_calm(g)
	_mr_air(g, Vector2(160, 112))
	var f := _mr_foe(g, 0, Vector2(160, 120))
	var sc0: int = g.score
	g._contacts()
	check("moth: from above you unseat a Skimmer: 500, it drops a cocoon", not g.foes.has(f) and g.score - sc0 == 500 and g.pods.size() == 1 and not bool(g.pods[0].rest) and g.strays.size() == 1)
	g._contacts()
	check("moth: ... which you can't snatch the moment it drops", g.pods.size() == 1)
	_mr_calm(g)
	_mr_air(g, Vector2(160, 112))
	_mr_foe(g, 1, Vector2(170, 120))
	sc0 = g.score
	g._contacts()
	check("moth: a Raider: 750", g.score - sc0 == 750)
	_mr_calm(g)
	_mr_air(g, Vector2(150, 112))
	_mr_foe(g, 2, Vector2(160, 120))
	sc0 = g.score
	g._contacts()
	check("moth: a Dread: 1,500", g.score - sc0 == 1500)
	_mr_calm(g)
	_mr_air(g, Vector2(160, 128))
	f = _mr_foe(g, 0, Vector2(160, 120))
	var l0: int = g.lives
	g._contacts()
	check("moth: its lance higher: you lose a moth", g.state == "dead" and g.lives == l0 - 1 and g.foes.has(f))
	_mr_steps(g, 120)
	check("moth: ... you come back on the pad furthest from the riders, safe for a moment", g.state == "play" and g.PADS.has(Vector2(g.me.pos)) and float(g.me.beam) > 0.0)
	_mr_calm(g)
	_mr_air(g, Vector2(158, 122))
	f = _mr_foe(g, 0, Vector2(164, 120))
	sc0 = g.score
	g._contacts()
	check("moth: level lances bounce apart", g.state == "play" and g.foes.has(f) and g.score == sc0 and Vector2(g.me.vel).x < 0.0 and Vector2(f.vel).x > 0.0)
	_mr_calm(g)
	g.me.beam = 1.0
	_mr_air(g, Vector2(160, 128))
	f = _mr_foe(g, 2, Vector2(160, 120))
	g._contacts()
	check("moth: while you beam back in, nothing can hit you", g.state == "play")
	_mr_calm(g)
	_mr_air(g, Vector2(160, 128))
	f = _mr_foe(g, 2, Vector2(160, 120))
	f.state = "beam"
	f.t = 0.2
	g._contacts()
	check("moth: a rider still beaming in can't clash", g.state == "play")
	# Cocoons.
	_mr_calm(g)
	var got: Array = []
	for k in 5:
		var pd: Dictionary = g._pod(0, Vector2(100, 214), Vector2.ZERO, true)
		g.pods.append(pd)
		sc0 = g.score
		g._collect(pd)
		got.append(g.score - sc0)
	check("moth: cocoons in a row: 250, 500, 750, 1,000, 1,000", got == [250, 500, 750, 1000, 1000], str(got))
	_mr_calm(g)
	var air: Dictionary = g._pod(0, Vector2(100, 150), Vector2.ZERO, false)
	g.pods.append(air)
	sc0 = g.score
	g._collect(air)
	check("moth: caught in the air: +500", g.score - sc0 == 750)
	g.streak = 3
	_mr_air(g, Vector2(160, 128))
	_mr_foe(g, 0, Vector2(160, 120))
	g._contacts()
	check("moth: losing a moth starts the cocoon run again", g.streak == 0)
	_mr_calm(g)
	var pd2: Dictionary = g._pod(0, Vector2(64, 104), Vector2.ZERO, true)
	pd2.hatch = 0.05
	g.pods.append(pd2)
	_mr_steps(g, 5)
	check("moth: left alone, a cocoon hatches", float(pd2.larva) >= 0.0 and g.pods.has(pd2))
	_mr_steps(g, int(g.LARVA_SECS * 60.0) + 4)
	var rider_up := false
	for ff in g.foes:
		rider_up = rider_up or int(ff.tier) == 1
	check("moth: ... and the larva rides off as a tougher rider", not g.pods.has(pd2) and rider_up)
	_mr_calm(g)
	var fall: Dictionary = g._pod(0, Vector2(160, 120), Vector2(0, -60), false)
	g.pods.append(fall)
	_mr_steps(g, 60)
	check("moth: a dropped cocoon falls to the ledge below", bool(fall.rest) and Vector2(fall.pos).y == 160.0)
	# Geysers.
	_mr_calm(g)
	g.level = 1
	g.vents[0].t = 0.01
	_mr_steps(g, 30)
	check("moth: no geysers on wave 1", String(g.vents[0].phase) == "idle")
	g.level = 2
	g.vents[0].t = 0.01
	_mr_steps(g, 2)
	check("moth: from wave 2 a geyser glows first", String(g.vents[0].phase) == "warn")
	_mr_steps(g, 70)
	check("moth: ... then erupts", String(g.vents[0].phase) == "blow")
	var vx: float = g.vents[0].x
	l0 = g.lives
	g.me.pos = Vector2(vx, g.FLOOR_Y)
	g.me.ground = true
	g.step(ArcadeInput.new())
	check("moth: caught in it, you lose a moth", g.state == "dead" and g.lives == l0 - 1)
	_mr_calm(g)
	g.level = 2
	g.vents[1].phase = "blow"
	g.vents[1].t = 0.5
	f = _mr_foe(g, 1, Vector2(float(g.vents[1].x), 200))
	var stone: Dictionary = g._pod(0, Vector2(float(g.vents[0].x), g.FLOOR_Y), Vector2.ZERO, true)
	g.vents[0].phase = "blow"
	g.vents[0].t = 0.5
	g.pods.append(stone)
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("moth: a rider caught in it is thrown (its cocoon drops, no points)", not g.foes.has(f) and g.pods.size() == 2 and g.score == sc0)
	check("moth: a cocoon on a geyser is tossed up", not bool(stone.rest) and Vector2(stone.vel).y < 0.0)
	# Waves, extra moths, the end.
	_mr_calm(g)
	g.level = 3
	g.queue = []
	g.lost_this_wave = false
	_mr_air(g, Vector2(160, 112))
	f = _mr_foe(g, 0, Vector2(160, 120))
	g._contacts()
	check("moth: (the wave isn't clear while its cocoon is about)", g.pods.size() == 1)
	g._collect(g.pods[0])
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("moth: everything cleared with no moth lost: +2,000", g.state == "clear" and g.score - sc0 == 2000 and g.clean_bonus)
	_mr_steps(g, 160)
	check("moth: next wave", g.level == 4 and g.state == "intro" and g.queue == g.wave_riders(4))
	_mr_calm(g)
	g.score = 29800
	g.next_extra = 30000
	l0 = g.lives
	var bonus: Dictionary = g._pod(0, Vector2(100, 214), Vector2.ZERO, true)
	g.pods.append(bonus)
	g._collect(bonus)
	check("moth: 30,000: an extra moth", g.lives == l0 + 1 and g.next_extra == 60000)
	_mr_calm(g)
	g.lives = 1
	_mr_air(g, Vector2(160, 128))
	_mr_foe(g, 2, Vector2(160, 120))
	g._contacts()
	_mr_steps(g, 120)
	check("moth: the last moth lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("moth_riders")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("moth: bot clears two waves", g2.level >= 3 and g2.unseated >= 6, "wave %d unseated %d" % [g2.level, g2.unseated])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("moth_riders")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("moth: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Vortex Rim (tube shooter)
## Playing on tube 1, nothing about (one climber held back so the tube isn't
## clear), you on lane 0 with the zap ready.
func _vr_calm(g: ArcadeGame) -> void:
	g.state = "play"
	g.foes.clear()
	g.sparks.clear()
	g.shots.clear()
	g.queue = ["crawler"]
	g.spawn_t = 999.0
	g.me = 0.0
	g.target = -1.0
	g.fire_t = 0.0
	g.zap_ready = true
	g.lives = 3


func _vr_steps(g: ArcadeGame, n: int, fire := false) -> void:
	var inp := ArcadeInput.new()
	for k in n:
		inp.a = fire
		inp.a_just = fire and k == 0
		g.step(inp)


func game_vortex_rim() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("vortex_rim")
	g.setup(3, false)
	check("vortex: tube 1 is a ring of 16 lanes, ten Crawlers to come, you at the bottom, 3 saucers, zap ready", g.lanes == 16 and g.closed and g.queue == g.tube_kinds(1) and g.queue.size() == 10 and not g.queue.has("hopper") and g.at(g.me, 1.0).y > g.C.y + 80.0 and g.lives == 3 and g.zap_ready)
	check("vortex: Hoppers from tube 2, Splitters from 3, Sparkers from 4; more each tube, up to 36", g.tube_kinds(2).has("hopper") and not g.tube_kinds(2).has("splitter") and g.tube_kinds(3).has("splitter") and not g.tube_kinds(3).has("sparker") and g.tube_kinds(4).has("sparker") and g.tube_kinds(5).size() > g.tube_kinds(4).size() and g.tube_kinds(40).size() == 36)
	var shapes_ok: bool = true
	for lv in range(1, 9):
		g.level = lv
		g._build_tube()
		var want: int = g.lanes if g.closed else g.lanes + 1
		shapes_ok = shapes_ok and g.rim.size() == want and g.inner.size() == want
		for k in g.rim.size():
			shapes_ok = shapes_ok and Rect2(0, 20, 320, 220).has_point(g.rim[k])
	check("vortex: eight tube shapes (three open at the ends), each cut into its lanes, all on screen", shapes_ok)
	g.level = 1
	g._build_tube()
	_vr_steps(g, 60)
	check("vortex: nothing climbs while the tube starts", g.state == "intro" and g.foes.is_empty())
	_vr_steps(g, 100)
	var deep: bool = not g.foes.is_empty()
	for f in g.foes:
		deep = deep and float(f.z) < 0.6
	check("vortex: ... then climbers come up from the far end", g.state == "play" and deep)
	# Moving and shooting.
	_vr_calm(g)
	var x0: float = g.at(g.me, 1.0).x
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 20:
		g.step(inp)
	check("vortex: arrows slide you along the rim the way you press", g.at(g.me, 1.0).x > x0 + 20.0)
	_vr_steps(g, 30)
	check("vortex: ... and you settle on a lane", absf(g.me - roundf(g.me)) < 0.001)
	_vr_calm(g)
	inp = ArcadeInput.new()
	inp.pointer = g.at(4.0, 1.0)
	inp.pointer_down = true
	inp.pointer_just = true
	for k in 40:
		g.step(inp)
		inp.pointer_just = false
	check("vortex: a finger on the game: you slide to the nearest lane and fire", g.me_lane() == 4 and g.shots.size() > 0)
	_vr_calm(g)
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	inp.analog = true
	for k in 60:
		g.step(inp)
	check("vortex: the stick points to a lane", g.me_lane() == g._lane_toward(Vector2(1, 0)) and g.at(g.me, 1.0).x > g.C.x + 80.0)
	g.level = 4
	g._build_tube()
	_vr_calm(g)
	inp = ArcadeInput.new()
	inp.dir = Vector2(-1, 0)
	for k in 30:
		g.step(inp)
	var stuck: bool = g.me == 0.0
	inp = ArcadeInput.new()
	inp.pointer = g.rim[g.lanes] + Vector2(20, 0)
	inp.pointer_down = true
	for k in 120:
		g.step(inp)
	check("vortex: an open tube has ends", not g.closed and stuck and g.me_lane() == g.lanes - 1)
	g.level = 1
	g._build_tube()
	_vr_calm(g)
	_vr_steps(g, 1, true)
	check("vortex: FIRE sends a shot down your lane", g.shots.size() == 1 and int(g.shots[0].lane) == g.me_lane() and float(g.shots[0].z) < 1.0)
	_vr_steps(g, 30, true)
	check("vortex: four shots at most", g.shots.size() <= g.MAX_SHOTS and g.shots.size() >= 2)
	_vr_calm(g)
	var f: Dictionary = g._add_foe("crawler", 0, 0.5)
	var sc0: int = g.score
	_vr_steps(g, 30, true)
	check("vortex: a Crawler shot: 150", not g.foes.has(f) and g.score - sc0 == 150)
	_vr_calm(g)
	f = g._add_foe("hopper", 0, 0.9)
	f.from = 1
	f.flip = 0.0
	g.shots.append({"lane": 0, "z": 0.93, "pz": 0.93})
	g._move_shots(g.STEP)
	check("vortex: a Hopper mid-jump can't be hit", g.foes.has(f))
	_vr_calm(g)
	f = g._add_foe("splitter", 5, 0.6)
	g.shots.append({"lane": 5, "z": 0.65, "pz": 0.65})
	sc0 = g.score
	g._move_shots(g.STEP)
	var lanes_now: Array = []
	for h in g.foes:
		lanes_now.append(int(h.lane))
		check("vortex: ... (a Hopper from the split, at its depth)", String(h.kind) == "hopper" and absf(float(h.z) - 0.6) < 0.001)
	lanes_now.sort()
	check("vortex: a Splitter shot: 100, and it bursts into two Hoppers either side", not g.foes.has(f) and g.score - sc0 == 100 and lanes_now == [4, 6])
	_vr_calm(g)
	f = g._add_foe("sparker", 3, 0.5)
	_vr_steps(g, 150)
	check("vortex: a Sparker stops partway and sends sparks up its lane", not g.sparks.is_empty() and float(f.z) < 0.6 and int(g.sparks[0].lane) == 3)
	_vr_calm(g)
	g.sparks.append({"lane": 0, "z": 0.4})
	g.shots.append({"lane": 0, "z": 0.45, "pz": 0.45})
	sc0 = g.score
	g._move_shots(g.STEP)
	check("vortex: a spark shot: 25", g.sparks.is_empty() and g.score - sc0 == 25)
	_vr_calm(g)
	g.sparks.append({"lane": 3, "z": 0.99})
	g.step(ArcadeInput.new())
	check("vortex: a spark reaching the rim elsewhere fizzles", g.sparks.is_empty() and g.state == "play")
	var l0: int = g.lives
	g.sparks.append({"lane": 0, "z": 0.99})
	g.step(ArcadeInput.new())
	check("vortex: one reaching the rim in your lane costs a saucer", g.state == "dead" and g.lives == l0 - 1)
	# The rim.
	_vr_calm(g)
	f = g._add_foe("crawler", 3, 0.99)
	_vr_steps(g, 40)
	var nearer: bool = bool(f.rim) and absi(g.lane_gap(int(f.lane), 0)) < 3
	l0 = g.lives
	_vr_steps(g, 120)
	check("vortex: a climber on the rim scuttles towards you", nearer)
	check("vortex: ... and grabs you if it stays in your lane", g.state == "dead" and g.lives == l0 - 1)
	_vr_calm(g)
	f = g._add_foe("crawler", 1, 1.0)
	f.rim = true
	f.walk_t = 0.0
	sc0 = g.score
	_vr_steps(g, 60, true)
	check("vortex: shoot it as it arrives: 150", not g.foes.has(f) and g.state == "play" and g.score - sc0 == 150)
	_vr_calm(g)
	var hi: Dictionary = g._add_foe("crawler", 5, 0.8)
	var lo: Dictionary = g._add_foe("crawler", 7, 0.2)
	g.sparks.append({"lane": 2, "z": 0.5})
	g._lose()
	check("vortex: after a lost saucer, climbers near the top go back down", float(hi.z) == 0.0 and float(lo.z) == 0.2 and g.sparks.is_empty())
	_vr_steps(g, 200)
	check("vortex: ... and play goes on", g.state == "play")
	# The zap.
	_vr_calm(g)
	g._add_foe("crawler", 3, 0.3)
	g._add_foe("crawler", 8, 0.7)
	g._add_foe("hopper", 12, 0.5)
	g.sparks.append({"lane": 2, "z": 0.5})
	sc0 = g.score
	inp = ArcadeInput.new()
	inp.b = true
	inp.b_just = true
	g.step(inp)
	check("vortex: ZAP clears every climber and spark (475)", g.foes.is_empty() and g.sparks.is_empty() and not g.zap_ready and g.score - sc0 == 475)
	f = g._add_foe("crawler", 3, 0.3)
	inp.b_just = true
	g.step(inp)
	check("vortex: ... once a tube", g.foes.has(f))
	# Tubes, saucers, the end.
	_vr_calm(g)
	g.queue = []
	sc0 = g.score
	g.step(ArcadeInput.new())
	check("vortex: tube clear: 500 and a warp", g.state == "warp" and g.score - sc0 == 500)
	_vr_steps(g, 130)
	check("vortex: next tube: a new shape, more climbers, the zap back", g.level == 2 and g.state == "intro" and g.queue == g.tube_kinds(2) and g.zap_ready and g.tube_col != Color(0.3, 0.6, 1.0))
	_vr_calm(g)
	g.score = 29900
	g.next_extra = 30000
	l0 = g.lives
	g._kill(g._add_foe("crawler", 4, 0.5), true)
	check("vortex: 30,000: an extra saucer", g.lives == l0 + 1 and g.next_extra == 60000)
	_vr_calm(g)
	g.lives = 1
	g.sparks.append({"lane": 0, "z": 0.99})
	_vr_steps(g, 120)
	check("vortex: the last saucer lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("vortex_rim")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("vortex: bot clears two tubes", g2.level >= 3 and g2.destroyed >= 20, "tube %d destroyed %d" % [g2.level, g2.destroyed])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("vortex_rim")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("vortex: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Nebula Claim (territory claim)
## Playing, a fresh field, you at the bottom middle, the storm parked up at the
## top right, no sparks.
func _nc_calm(g: ArcadeGame) -> void:
	g.level = 1
	g._new_level()
	g.state = "play"
	g.sparks.clear()
	g.spark_t = -999.0
	g.lives = 3
	_nc_storm(g, 0, Vector2(110, 15))


func _nc_storm(g: ArcadeGame, k: int, at: Vector2) -> void:
	g.storms[k].pos = at
	for i in g.storms[k].hist.size():
		g.storms[k].hist[i] = at


func _nc_hold(g: ArcadeGame, d: Vector2i, n: int, slow := false) -> void:
	var inp := ArcadeInput.new()
	inp.dir4 = d
	inp.dir = Vector2(d)
	inp.a = slow
	for k in n:
		g.storms[0].ang = 0.0
		g.step(inp)


func _nc_line(g: ArcadeGame, legs: Array, slow := false) -> void:
	for leg in legs:
		for k in int(leg[1]):
			g._step(leg[0], slow)


func game_nebula_claim() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("nebula_claim")
	g.setup(3, false)
	var B: int = g.H - 1
	var p := Vector2.ZERO
	check("nebula: a dark field in a lit frame, you on the bottom edge, 3 lives, 0 %, one storm, two sparks far off", g.cell(Vector2i(0, 0)) == g.CLAIMED and g.cell(Vector2i(5, 5)) == g.OPEN and g.me == Vector2i(g.W / 2, B) and g.is_edge(g.me) and g.lives == 3 and g.claimed == 0 and g.storms.size() == 1 and g.sparks.size() == 2 and Vector2(g.sparks[0].cell).distance_to(Vector2(g.me)) > 60.0)
	_nc_calm(g)
	_nc_hold(g, Vector2i.LEFT, 30)
	check("nebula: arrows walk you along the edge", g.me.y == B and g.me.x < g.W / 2 - 15 and not g.drawing)
	_nc_hold(g, Vector2i.DOWN, 10)
	check("nebula: ... not off the field", g.me.y == B)
	_nc_calm(g)
	_nc_hold(g, Vector2i.UP, 12)
	check("nebula: heading into the dark draws a line", g.drawing and g.trail.size() >= 4 and g.cell(g.me) == g.TRAIL and g.cell(Vector2i(g.W / 2, B - 1)) == g.TRAIL)
	# Claiming.
	_nc_calm(g)
	var sc0: int = g.score
	_nc_line(g, [[Vector2i.UP, 10], [Vector2i.RIGHT, 10], [Vector2i.DOWN, 10]])
	check("nebula: back on an edge, the fenced-off box is yours (its 110 spots, 1 each)", not g.drawing and g.claimed == 110 and g.score - sc0 == 110 and g.cell(Vector2i(70, 90)) == g.CLAIMED and g.cell(Vector2i(80, 90)) == g.OPEN and g.cell(Vector2i(110, 15)) == g.OPEN)
	check("nebula: the claim meter counts it", absf(g.pct() - 110.0 / float(g.interior())) < 0.0001)
	var at: Vector2i = g.me
	_nc_hold(g, Vector2i.LEFT, 20)
	check("nebula: claimed land isn't walkable: you keep to the edges", g.me == at)
	_nc_hold(g, Vector2i.UP, 6)
	check("nebula: ... up the box's side is", g.me.x == at.x and g.me.y < at.y and not g.drawing)
	_nc_calm(g)
	sc0 = g.score
	_nc_line(g, [[Vector2i.UP, 10], [Vector2i.RIGHT, 10], [Vector2i.DOWN, 10]], true)
	check("nebula: a line drawn all the way on SLOW scores double", g.claimed == 110 and g.score - sc0 == 220)
	_nc_calm(g)
	_nc_hold(g, Vector2i.UP, 20, true)
	var slow_n: int = g.trail.size()
	_nc_calm(g)
	_nc_hold(g, Vector2i.UP, 20)
	check("nebula: SLOW draws at half speed", slow_n * 2 >= g.trail.size() - 1 and slow_n * 2 <= g.trail.size() + 1 and slow_n >= 4)
	_nc_calm(g)
	g.me = Vector2i(20, B)
	_nc_line(g, [[Vector2i.UP, g.H - 1]])
	check("nebula: a line across the field claims the side without the storm", not g.drawing and g.cell(Vector2i(10, 50)) == g.CLAIMED and g.cell(Vector2i(60, 50)) == g.OPEN and g.claimed == (g.H - 2) * 19 + (g.H - 2))
	_nc_calm(g)
	g.storms.append(g._storm(Vector2(10, 50)))
	g.me = Vector2i(20, B)
	_nc_line(g, [[Vector2i.UP, g.H - 1]])
	check("nebula: with a storm on each side, only the line is claimed", g.claimed == g.H - 2 and g.cell(Vector2i(10, 50)) == g.OPEN)
	_nc_calm(g)
	g.me = Vector2i(20, B)
	_nc_line(g, [[Vector2i.UP, 30]])
	_nc_storm(g, 0, Vector2(20, 80))
	_nc_line(g, [[Vector2i.UP, g.H - 31]])
	p = g.storms[0].pos
	check("nebula: a storm sitting on the line takes the bigger area beside it", g.pct() < 0.5 and g.pct() > 0.0 and g.cell(Vector2i(roundi(p.x), roundi(p.y))) == g.OPEN and p.x > 20.0)
	_nc_calm(g)
	_nc_line(g, [[Vector2i.UP, 5], [Vector2i.RIGHT, 3], [Vector2i.DOWN, 3], [Vector2i.LEFT, 2]])
	check("nebula: you can't cross your own line", not g._step(Vector2i.LEFT, false) and g.drawing)
	# The fuse.
	_nc_calm(g)
	_nc_line(g, [[Vector2i.UP, 8]])
	var l0: int = g.lives
	_nc_hold(g, Vector2i.ZERO, 50)
	check("nebula: stop while drawing and a fuse lights", g.fuse > 0.0 and g.state == "play")
	_nc_hold(g, Vector2i.UP, 4)
	check("nebula: ... moving on puts it out", g.fuse < 0.0)
	_nc_hold(g, Vector2i.ZERO, 90)
	check("nebula: ... stay put and it reaches you: a life, and the line is gone", g.state == "dead" and g.why == "fuse" and g.lives == l0 - 1 and not g.drawing and g.me == Vector2i(g.W / 2, B) and g.cell(Vector2i(g.W / 2, B - 3)) == g.OPEN)
	_nc_hold(g, Vector2i.ZERO, 180)
	check("nebula: ... and play goes on from the line's start", g.state == "play" and g.me == Vector2i(g.W / 2, B))
	# The storm.
	_nc_calm(g)
	_nc_line(g, [[Vector2i.UP, 8], [Vector2i.LEFT, 6]])
	_nc_storm(g, 0, Vector2(g.W / 2, B - 4))
	g._hits()
	check("nebula: the storm touching your line costs a life", g.state == "dead" and g.why == "storm line")
	_nc_calm(g)
	_nc_storm(g, 0, Vector2(g.W / 2, B - 1))
	g._hits()
	check("nebula: ... it can't get you on the edge", g.state == "play")
	_nc_calm(g)
	for k in 600:
		g._move_storms(g.STEP)
	p = g.storms[0].pos
	check("nebula: the storm roams the dark only", g.cell(Vector2i(roundi(p.x), roundi(p.y))) == g.OPEN)
	# Sparks.
	_nc_calm(g)
	g.sparks = [{"cell": Vector2i(g.W / 2 + 6, B), "dir": Vector2i.LEFT, "hand": 1, "acc": 0.0, "wait": 0.0}]
	_nc_hold(g, Vector2i.ZERO, 40)
	check("nebula: a spark along the edge catches you there", g.state == "dead" and g.why == "spark")
	_nc_calm(g)
	g.sparks = [{"cell": Vector2i(g.W / 2 + 4, B), "dir": Vector2i.LEFT, "hand": 1, "acc": 0.0, "wait": 0.0}]
	_nc_line(g, [[Vector2i.UP, 1]])
	_nc_hold(g, Vector2i.UP, 40)
	check("nebula: ... but not while you're out drawing", g.state == "play" and g.sparks[0].cell.x < g.W / 2 - 4)
	_nc_calm(g)
	g._reset_sparks()
	var on_edge: bool = true
	for k in 900:
		g._move_sparks(g.STEP)
		for sp in g.sparks:
			on_edge = on_edge and g.is_edge(sp.cell)
	check("nebula: sparks keep to the edges", on_edge)
	_nc_calm(g)
	g.sparks = [{"cell": Vector2i(70, B), "dir": Vector2i.LEFT, "hand": 1, "acc": 0.0, "wait": 0.0}]
	_nc_line(g, [[Vector2i.UP, 10], [Vector2i.RIGHT, 10], [Vector2i.DOWN, 10]])
	var sp0: Dictionary = g.sparks[0]
	check("nebula: a spark fenced in comes back on the far side, after a wait", g.is_edge(sp0.cell) and float(sp0.wait) > 1.0 and Vector2(sp0.cell).distance_to(Vector2(g.me)) > 50.0)
	# Levels, lives, the end.
	_nc_calm(g)
	g.claimed = int(0.78 * float(g.interior())) - 105
	sc0 = g.score
	_nc_line(g, [[Vector2i.UP, 10], [Vector2i.RIGHT, 10], [Vector2i.DOWN, 10]])
	check("nebula: 75 % clears the level, 1,000 for each percent over", g.state == "clear" and g.score - sc0 == 110 + 3000)
	_nc_hold(g, Vector2i.ZERO, 170)
	check("nebula: next level: a fresh field, a new nebula", g.level == 2 and g.claimed == 0 and g.state == "intro" and g.cell(Vector2i(70, 90)) == g.OPEN)
	g.level = 3
	g._new_level()
	check("nebula: more sparks as you go, and two storms from level 3", g.sparks.size() == 3 and g.storms.size() == 2)
	_nc_calm(g)
	g.score = 39950
	l0 = g.lives
	_nc_line(g, [[Vector2i.UP, 10], [Vector2i.RIGHT, 10], [Vector2i.DOWN, 10]])
	check("nebula: 40,000: an extra life", g.lives == l0 + 1 and g.next_extra == 80000)
	_nc_calm(g)
	g.lives = 1
	_nc_line(g, [[Vector2i.UP, 5]])
	_nc_hold(g, Vector2i.ZERO, 200)
	check("nebula: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("nebula_claim")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	var claims := 0
	var last := 0
	while g2.steps < 60 * 120 and not g2.over and g2.level < 2 and g2.pct() < 0.4:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
		if g2.claimed != last:
			claims += 1
			last = g2.claimed
	check("nebula: bot claims 40 % in two minutes", g2.pct() >= 0.4 or g2.level >= 2, "%.2f claims %d" % [g2.pct(), claims])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("nebula_claim")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("nebula: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Gem Fall (falling-block puzzle)
## Falling, an empty well, level 1, the column [1, 2, 3] at the top middle.
func _gf_calm(g: ArcadeGame) -> void:
	g.grid.fill(0)
	g.marked.fill(0)
	g.state = "fall"
	g.level = 1
	g.gems = 0
	g.to_nova = g.NOVA_EVERY
	g.piece = [1, 2, 3]
	g.next_piece = [4, 5, 1]
	g.pcol = g.SPAWN_COL
	g.prow = g.HID - 1
	g.fall_t = 0.0
	g.lock_t = 0.0
	g.lock_moves = 0
	g.chain = 0
	g._hold_dir = 0
	g._hold_t = 0.0


func _gf_set(g: ArcadeGame, c: int, r: int, k: int) -> void:
	g.grid[r * g.COLS + c] = k


func _gf_at(g: ArcadeGame, c: int, r: int) -> int:
	return g.grid[r * g.COLS + c]


func _gf_steps(g: ArcadeGame, n: int) -> void:
	for k in n:
		g.step(ArcadeInput.new())


func game_gem_fall() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("gem_fall")
	g.setup(3, false)
	var BOT: int = g.ROWS - 1
	check("gems: an empty well six wide and 13 deep (3 more hidden on top), a column of three at the top middle, the next one shown", g.COLS == 6 and g.ROWS - g.HID == 13 and g.grid.count(0) == g.grid.size() and g.pcol == 2 and g.prow == g.HID - 1 and g.piece.size() == 3 and g.next_piece.size() == 3 and g.level == 1)
	var p0: int = g.prow
	_gf_steps(g, 60)
	check("gems: nothing falls while READY shows", g.state == "intro" and g.prow == p0)
	_gf_calm(g)
	_gf_steps(g, int(g.fall_secs() * 60.0) + 2)
	check("gems: the column falls a row at a time", g.prow == g.HID)
	# Sliding.
	_gf_calm(g)
	var inp := ArcadeInput.new()
	inp.turn = Vector2i(1, 0)
	inp.dir4 = Vector2i(1, 0)
	g.step(inp)
	check("gems: a press slides one column", g.pcol == 3)
	_gf_calm(g)
	g.pcol = 0
	for k in 30:
		inp.turn = Vector2i(1, 0) if k == 0 else Vector2i.ZERO
		g.step(inp)
	check("gems: held, it keeps sliding, up to the wall", g.pcol == 5)
	_gf_calm(g)
	g.prow = 12
	for r in range(10, 16):
		_gf_set(g, 3, r, 1 + r % 2)
	inp = ArcadeInput.new()
	inp.turn = Vector2i(1, 0)
	g.step(inp)
	check("gems: ... not into a taller stack", g.pcol == 2)
	# Cycling.
	_gf_calm(g)
	inp = ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	var c1: Array = g.piece.duplicate()
	inp = ArcadeInput.new()
	inp.turn = Vector2i(0, -1)
	g.step(inp)
	var c2: Array = g.piece.duplicate()
	inp = ArcadeInput.new()
	inp.tap = true
	g.step(inp)
	check("gems: A, Up or a tap cycles the order (the bottom crystal goes to the top)", c1 == [3, 1, 2] and c2 == [2, 3, 1] and g.piece == [1, 2, 3])
	# Falling faster, dropping.
	_gf_calm(g)
	var sc0: int = g.score
	inp = ArcadeInput.new()
	inp.dir4 = Vector2i(0, 1)
	for k in 15:
		g.step(inp)
	check("gems: Down held falls faster, a point a row", g.prow - (g.HID - 1) >= 4 and g.score - sc0 == g.prow - (g.HID - 1))
	_gf_calm(g)
	sc0 = g.score
	var n0: int = g.pieces
	inp = ArcadeInput.new()
	inp.b_just = true
	g.step(inp)
	check("gems: DROP sets it straight down, 2 points a row", _gf_at(g, 2, BOT) == 3 and _gf_at(g, 2, BOT - 2) == 1 and g.score - sc0 == 2 * (BOT - g.HID + 1) and g.pieces == n0 + 1)
	_gf_calm(g)
	inp = ArcadeInput.new()
	inp.turn = Vector2i(0, 1)
	g.step(inp)
	check("gems: a swipe down drops it too", _gf_at(g, 2, BOT) == 3)
	_gf_calm(g)
	inp = ArcadeInput.new()
	inp.turn = Vector2i(0, 1)
	inp.dir4 = Vector2i(0, 1)
	g.step(inp)
	check("gems: ... but pressing Down only speeds it up", _gf_at(g, 2, BOT) == 0 and g.prow < g.HID + 1)
	_gf_calm(g)
	g.prow = BOT
	n0 = g.pieces
	_gf_steps(g, 20)
	var resting: bool = g.pieces == n0
	inp = ArcadeInput.new()
	inp.turn = Vector2i(-1, 0)
	g.step(inp)
	_gf_steps(g, 20)
	var moved_wait: bool = g.pieces == n0
	_gf_steps(g, 15)
	check("gems: a resting column sets after a moment; a move restarts the wait", resting and moved_wait and g.pieces == n0 + 1 and _gf_at(g, 1, BOT) == 3)
	# Lines.
	var gr := PackedByteArray()
	gr.resize(g.COLS * g.ROWS)
	var mk := PackedByteArray()
	mk.resize(gr.size())
	for c in 4:
		gr[BOT * g.COLS + c] = 2
	check("gems: four alike in a row: all four marked", g.lines(gr, mk) == 4)
	gr[(BOT - 1) * g.COLS] = 2
	gr[(BOT - 2) * g.COLS] = 2
	check("gems: lines that cross share their corner", g.lines(gr, mk) == 6)
	gr.fill(0)
	gr[BOT * g.COLS] = 1
	gr[BOT * g.COLS + 1] = 1
	gr[(BOT - 1) * g.COLS + 2] = 1
	check("gems: two alike and a gap make no line", g.lines(gr, mk) == 0)
	# Shattering and scoring.
	_gf_calm(g)
	_gf_set(g, 0, BOT, 1)
	_gf_set(g, 1, BOT, 1)
	g.piece = [2, 3, 1]
	g.prow = BOT
	sc0 = g.score
	g._lock()
	check("gems: three across shatter: 10 each", g.state == "clear" and g.score - sc0 == 30 and g.chain == 1)
	_gf_steps(g, 40)
	check("gems: ... and what was above falls", _gf_at(g, 0, BOT) == 0 and _gf_at(g, 2, BOT) == 3 and _gf_at(g, 2, BOT - 1) == 2 and g.state == "fall")
	_gf_calm(g)
	g.piece = [4, 4, 4]
	g.prow = BOT
	sc0 = g.score
	g._lock()
	check("gems: three down shatter", g.state == "clear" and g.score - sc0 == 30)
	_gf_calm(g)
	_gf_set(g, 0, BOT, 3)
	_gf_set(g, 1, BOT, 5)
	_gf_set(g, 1, BOT - 1, 3)
	_gf_set(g, 2, BOT, 1)
	_gf_set(g, 2, BOT - 1, 2)
	g.piece = [4, 5, 3]
	g.prow = BOT - 2
	g._lock()
	check("gems: three slanting shatter", g.state == "clear" and g.marked.count(1) == 3)
	_gf_calm(g)
	for c in 4:
		_gf_set(g, c, BOT, [2, 2, 4, 4][c])
	_gf_set(g, 2, BOT - 1, 2)
	g.piece = [5, 3, 4]
	g.pcol = 4
	g.prow = BOT
	sc0 = g.score
	g._lock()
	var first: int = g.score - sc0
	_gf_steps(g, int((g.CLEAR_SECS + g.DROP_SECS) * 60.0) + 5)
	check("gems: a line made by falling crystals is a chain, worth double", first == 30 and g.chain == 2 and g.score - sc0 == 90 and g.best_chain == 2)
	_gf_steps(g, 60)
	check("gems: ... then the next column comes", g.state == "fall" and _gf_at(g, 0, BOT) == 0 and _gf_at(g, 4, BOT) == 3)
	_gf_calm(g)
	g.level = 3
	g.piece = [4, 4, 4]
	g.prow = BOT
	sc0 = g.score
	g._lock()
	check("gems: points times the level", g.score - sc0 == 90)
	# Levels and the Nova.
	_gf_calm(g)
	var slow: float = g.fall_secs()
	g.gems = 38
	g.piece = [4, 4, 4]
	g.prow = BOT
	g._lock()
	check("gems: every 40 crystals a level, and faster falls", g.level == 2 and g.fall_secs() < slow)
	var top_kind := 0
	g.level = 1
	for k in 300:
		for v in g._deal():
			top_kind = maxi(top_kind, int(v))
	g.level = 3
	var top3 := 0
	for k in 300:
		for v in g._deal():
			top3 = maxi(top3, int(v))
	check("gems: five kinds on the first two levels, six after", top_kind == 5 and top3 == 6)
	_gf_calm(g)
	g.to_nova = 3
	g.piece = [4, 4, 4]
	g.prow = BOT
	g._lock()
	_gf_steps(g, 60)
	check("gems: after 50 crystals the next column is a Nova", g.next_piece == [g.NOVA, g.NOVA, g.NOVA] and g.to_nova == g.NOVA_EVERY)
	_gf_calm(g)
	_gf_set(g, 0, BOT, 2)
	_gf_set(g, 1, BOT, 1)
	_gf_set(g, 3, BOT, 2)
	_gf_set(g, 5, BOT, 2)
	g.piece = [g.NOVA, g.NOVA, g.NOVA]
	g.pcol = 0
	g.prow = BOT - 1
	sc0 = g.score
	g._lock()
	check("gems: a Nova shatters every crystal of the kind it lands on, 20 each", g.state == "clear" and g.marked.count(1) == 6 and g.score - sc0 == 60)
	_gf_steps(g, 60)
	check("gems: ... leaving the rest", _gf_at(g, 1, BOT) == 1 and g.grid.count(0) == g.grid.size() - 1)
	_gf_calm(g)
	g.piece = [g.NOVA, g.NOVA, g.NOVA]
	g.prow = BOT
	sc0 = g.score
	g._lock()
	_gf_steps(g, 60)
	check("gems: a Nova on the floor just goes", g.score == sc0 and g.grid.count(0) == g.grid.size())
	# The end.
	_gf_calm(g)
	for r in range(g.HID, g.ROWS):
		_gf_set(g, 2, r, 1 + r % 2)
	g.piece = [3, 4, 5]
	g.prow = g.HID - 1
	g._lock()
	check("gems: crystals left above the well end the game", g.state == "end" and not g.over)
	_gf_steps(g, 120)
	check("gems: ... after a moment", g.over)
	g.free()
	g = ArcadeCatalog.make("gem_fall")
	g.setup(5, false)
	_gf_calm(g)
	_gf_set(g, 2, g.HID - 1, 1)
	g._spawn()
	check("gems: so does a column with no room to come in", g.state == "end")
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("gem_fall")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("gems: bot reaches level 3", g2.level >= 3 and not g2.over, "level %d crystals %d" % [g2.level, g2.gems])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("gem_fall")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("gems: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Bubble Burst (bubble shooter)
## Aiming straight up at an empty board, level 1, colours 1 then 2 to come.
func _bb_calm(g: ArcadeGame) -> void:
	g.level = 1
	g.grid.fill(0)
	g.top = g.CEIL0
	g.shots_left = g.press_every()
	g.state = "aim"
	g.aim = 0.0
	g.cur = 1
	g.nxt = 2
	g.shot = {}
	g.falling.clear()
	g.idle_t = 0.0
	g.lives = 3


func _bb_set(g: ArcadeGame, r: int, c: int, v: int) -> void:
	g.grid[r * g.COLS + c] = v


func _bb_at(g: ArcadeGame, r: int, c: int) -> int:
	return g.grid[r * g.COLS + c]


func _bb_steps(g: ArcadeGame, n: int) -> void:
	for k in n:
		g.step(ArcadeInput.new())


func game_bubble_burst() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("bubble_burst")
	g.setup(3, false)
	var cols_seen := {}
	var hanging: bool = g._count_loose() == 0
	for v in g.grid:
		if v != 0:
			cols_seen[int(v)] = true
	check("bubble: a cluster hangs from the ceiling in four colours, the launcher points up, 3 lives", g.grid.count(0) < g.grid.size() - 20 and cols_seen.size() == 4 and hanging and g.aim == 0.0 and g.lives == 3 and cols_seen.has(g.cur) and cols_seen.has(g.nxt))
	_bb_steps(g, 60)
	check("bubble: nothing fires while the level comes in", g.state == "intro" and g.shot.is_empty())
	# Aiming.
	_bb_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	var turned: float = g.aim
	check("bubble: Left and Right turn the launcher", turned > 0.6 and turned < 0.9)
	for k in 120:
		g.step(inp)
	check("bubble: ... only so far", absf(g.aim - g.MAX_ANGLE) < 0.001)
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0.8)
	for k in 30:
		g.step(inp)
	check("bubble: holding Down as well turns it slowly", g.aim > 0.2 and g.aim < turned * 0.6)
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.pointer = Vector2(60, 200)
	inp.pointer_down = true
	g.step(inp)
	check("bubble: a finger or the mouse points it", absf(g.aim - atan2(-60.0, 94.0)) < 0.01)
	inp.pointer_down = false
	inp.dir = Vector2(1, 0)
	for k in 20:
		g.step(inp)
	check("bubble: ... and a mouse left still doesn't fight the keys", g.aim > atan2(-60.0, 94.0) + 0.3)
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.analog = true
	inp.dir = Vector2(0.7, -0.7)
	g.step(inp)
	check("bubble: the stick points it", absf(g.aim - PI * 0.25) < 0.01)
	# Firing.
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	check("bubble: FIRE sends the bubble up, the next one loads", g.state == "fly" and int(g.shot.c) == 1 and g.cur == 2)
	_bb_steps(g, 60)
	check("bubble: it sticks to the ceiling", g.state == "aim" and (_bb_at(g, 0, 3) == 1 or _bb_at(g, 0, 4) == 1))
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.pointer = Vector2(120, 100)
	inp.pointer_up = true
	g.step(inp)
	var lifted: bool = g.state == "fly"
	_bb_calm(g)
	inp.pointer = Vector2(120, 300)
	g.step(inp)
	check("bubble: lifting the finger fires; lifting it below the launcher doesn't", lifted and g.state == "aim")
	_bb_calm(g)
	g.aim = -1.2
	inp = ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	_bb_steps(g, 20)
	check("bubble: shots bounce off the walls", g.state == "fly" and (g.shot.v as Vector2).x > 0.0)
	var path: Array = []
	g.trace(-1.2, path)
	check("bubble: the aiming guide follows the bounce", path.size() >= 3)
	_bb_calm(g)
	_bb_steps(g, int(g.AUTO_SECS * 60.0) + 70)
	check("bubble: wait too long and it fires by itself", g.grid.count(0) == g.grid.size() - 1)
	_bb_calm(g)
	inp = ArcadeInput.new()
	inp.b_just = true
	g.step(inp)
	check("bubble: SWAP trades the loaded bubble for the next", g.cur == 2 and g.nxt == 1)
	# Popping and dropping.
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	_bb_set(g, 0, 0, 2)
	var sc0: int = g.score
	inp = ArcadeInput.new()
	inp.a_just = true
	g.step(inp)
	_bb_steps(g, 60)
	check("bubble: three of a colour joined pop, 10 each", _bb_at(g, 0, 3) == 0 and _bb_at(g, 0, 4) == 0 and g.score - sc0 == 30 and g.popped == 3)
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 0, 2)
	g.shots_left = 3
	g._stick(g.centre(0, 4), 1)
	check("bubble: two don't, and that shot counts towards the press", _bb_at(g, 0, 3) == 1 and _bb_at(g, 0, 4) == 1 and g.shots_left == 2)
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	_bb_set(g, 1, 3, 2)
	_bb_set(g, 2, 3, 3)
	_bb_set(g, 0, 0, 2)
	sc0 = g.score
	g._stick(g.centre(0, 5), 1)
	check("bubble: what hung from them drops: 20, then 40", _bb_at(g, 1, 3) == 0 and _bb_at(g, 2, 3) == 0 and g.score - sc0 == 30 + 60 and g.falling.size() >= 5)
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	_bb_set(g, 1, 3, g.ROCK)
	_bb_set(g, 1, 4, g.ROCK)
	_bb_set(g, 0, 0, 2)
	g._stick(g.centre(1, 2), g.ROCK)
	var rocks_stay: bool = _bb_at(g, 1, 3) == g.ROCK and _bb_at(g, 1, 2) == g.ROCK
	g._stick(g.centre(0, 5), 1)
	check("bubble: rocks never pop, but they drop", rocks_stay and _bb_at(g, 1, 3) == 0 and _bb_at(g, 1, 2) == 0)
	# The ceiling.
	_bb_calm(g)
	_bb_set(g, 0, 0, 2)
	g.shots_left = 1
	g._stick(g.centre(0, 7), 1)
	check("bubble: shots that pop nothing make the ceiling press down a row", absf(g.top - (g.CEIL0 + g.RH)) < 0.01 and g.shots_left == g.press_every() and g.centre(0, 0).y > g.CEIL0 + g.R + 20.0)
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	_bb_set(g, 0, 0, 2)
	g.shots_left = 1
	g._stick(g.centre(0, 5), 1)
	check("bubble: ... shots that pop don't count", g.shots_left == 1 and g.top == g.CEIL0)
	var p1: int = g.press_every()
	g.level = 9
	var p9: int = g.press_every()
	g.level = 1
	check("bubble: fewer shots between presses later on", p1 == 9 and p9 == 5)
	_bb_calm(g)
	for r in 10:
		_bb_set(g, r, 3, 1 + r % 2)
	var l0: int = g.lives
	g._stick(g.centre(10, 3), 3)
	check("bubble: the cluster crossing the red line costs a life", g.state == "dead" and g.lives == l0 - 1)
	_bb_steps(g, 130)
	check("bubble: ... and the level starts again on a new board", g.state == "intro" and g.level == 1 and g.grid.count(0) < g.grid.size() and g.top == g.CEIL0)
	# Clearing, levels, lives.
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	sc0 = g.score
	g._stick(g.centre(0, 5), 1)
	check("bubble: a clear board: 1,000 times the level", g.state == "clear" and g.score - sc0 == 30 + 1000)
	_bb_steps(g, 150)
	check("bubble: ... then the next level", g.level == 2 and g.state == "intro" and g.grid.count(0) < g.grid.size())
	var ncol: Array = []
	for lv in [1, 3, 5]:
		g.level = lv
		ncol.append(g.colours())
	check("bubble: four colours, five from level 3, six from level 5", ncol == [4, 5, 6])
	g.level = 9
	g._new_board()
	check("bubble: grey rocks from level 4", g.grid.count(g.ROCK) >= 3 and g._count_loose() == 0)
	_bb_calm(g)
	_bb_set(g, 0, 2, 3)
	_bb_set(g, 0, 6, 3)
	var dealt_ok := true
	for k in 30:
		dealt_ok = dealt_ok and g._deal() == 3
	check("bubble: you're only dealt colours still on the board", dealt_ok)
	_bb_calm(g)
	_bb_set(g, 0, 3, 1)
	_bb_set(g, 0, 4, 1)
	_bb_set(g, 0, 0, 2)
	g.score = 49990
	g.next_extra = 50000
	l0 = g.lives
	g._stick(g.centre(0, 5), 1)
	check("bubble: 50,000: an extra life", g.lives == l0 + 1 and g.next_extra == 100000)
	_bb_calm(g)
	g.lives = 1
	for r in 10:
		_bb_set(g, r, 3, 1 + r % 2)
	g._stick(g.centre(10, 3), 3)
	_bb_steps(g, 130)
	check("bubble: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("bubble_burst")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("bubble: bot clears the first board", g2.level >= 2 and g2.lives == 3, "level %d popped %d" % [g2.level, g2.popped])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("bubble_burst")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("bubble: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Station Sweep (maze shooter)
## An empty room (outer walls only) entered from the west, you at (60, 127)
## facing right, no drones, level 1, drones awake.
func _sw_calm(g: ArcadeGame) -> void:
	g.level = 1
	g.entry = "W"
	g.walls = g._outer_walls()
	g._build_nav()
	g.me = Vector2(60, 127)
	g.face = Vector2.RIGHT
	g.drones.clear()
	g.shots.clear()
	g.bolts.clear()
	g.bits.clear()
	g.hunter = {}
	g.room_t = 1.0
	g.room_n = 0
	g.swept = false
	g.state = "play"
	g.fire_t = 0.0
	g.lives = 3


## A drone that stands still and holds its fire until a test says otherwise.
func _sw_drone(g: ArcadeGame, p: Vector2) -> Dictionary:
	var d := {"p": p, "v": Vector2.ZERO, "think": 99.0, "cool": 99.0, "look": Vector2.ZERO}
	g.drones.append(d)
	g.room_n = g.drones.size()
	return d


func _sw_steps(g: ArcadeGame, n: int) -> void:
	for k in n:
		g.step(ArcadeInput.new())


func _sw_fire() -> ArcadeInput:
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	return inp


func game_station_sweep() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("station_sweep")
	g.setup(3, false)
	var drones_ok := true
	for d in g.drones:
		var dp: Vector2 = d.p
		drones_ok = drones_ok and not g.hits_wall(dp, g.BOT_HALF) and dp.distance_to(g.me) > 50.0
	check("station: a room of electrified walls (eight inside), you by the west door, five drones off to the sides", g.walls.size() - 9 == 8 and g.drones.size() == 5 and drones_ok and g.me.x < 30.0 and g.entry == "W" and g.lives == 3)
	var all_ok := true
	for k in 30:
		var side: String = ["W", "E", "N", "S"][k % 4]
		g._new_room(side)
		var sealed_ok: bool = g.walls.has(g.seal) and g.seal.get_center().distance_to(g.door_spot(side, 0.0)) < 3.0
		all_ok = all_ok and g._all_reachable() and sealed_ok
	check("station: every room can be crossed: each part and each open door, with yours sealed", all_ok)
	g._new_room("W")
	var start: Array = []
	for d in g.drones:
		start.append(d.p)
	_sw_steps(g, 50)
	var still := true
	for i in g.drones.size():
		still = still and (g.drones[i].p as Vector2) == start[i]
	check("station: the drones hold still a moment as you come in", still and g.bolts.is_empty())
	# Walking, the walls.
	_sw_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	check("station: you walk", absf(g.me.x - 85.0) < 0.6 and g.face == Vector2.RIGHT and g.state == "play")
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(100, 60), Vector2(100, 200)))
	for k in 60:
		g.step(inp)
	check("station: touch a wall and it zaps you", g.state == "dead" and g.why == "wall" and g.lives == 2)
	_sw_calm(g)
	g.me = Vector2(30, 127)
	inp.dir = Vector2(-1, 0)
	for k in 60:
		g.step(inp)
	check("station: the door you came in by is sealed (and live)", g.state == "dead" and g.why == "wall")
	# Shooting.
	_sw_calm(g)
	inp = _sw_fire()
	g.step(inp)
	var one: bool = g.shots.size() == 1 and (g.shots[0].v as Vector2).x > 0.0
	inp.a_just = false
	for k in 30:
		g.step(inp)
	check("station: FIRE shoots the way you face; held, it keeps firing, two shots at a time", one and g.shots.size() == 2 and g.me == Vector2(60, 127))
	_sw_calm(g)
	inp = ArcadeInput.new()
	inp.a = true
	inp.dir = Vector2(0, -1)
	for k in 10:
		g.step(inp)
	check("station: hold FIRE and push a way to shoot that way without moving", g.me == Vector2(60, 127) and g.face.distance_to(Vector2.UP) < 0.01 and g.shots.size() == 1 and (g.shots[0].v as Vector2).y < 0.0)
	_sw_calm(g)
	inp = ArcadeInput.new()
	inp.pointer = Vector2(60, 60)
	inp.pointer_just = true
	inp.pointer_down = true
	g.step(inp)
	check("station: a tap or click on the room fires towards it", g.shots.size() == 1 and (g.shots[0].v as Vector2).normalized().distance_to(Vector2.UP) < 0.01 and g.me == Vector2(60, 127))
	_sw_calm(g)
	_sw_drone(g, Vector2(150, 127))
	_sw_drone(g, Vector2(250, 60))
	var sc0: int = g.score
	g.step(_sw_fire())
	_sw_steps(g, 40)
	check("station: a shot downs a drone: 50", g.drones.size() == 1 and g.score - sc0 == 50)
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(100, 60), Vector2(100, 200)))
	_sw_drone(g, Vector2(150, 127))
	g.step(_sw_fire())
	_sw_steps(g, 40)
	check("station: walls stop shots", g.drones.size() == 1 and g.shots.is_empty())
	# The drones.
	_sw_calm(g)
	var d1 := _sw_drone(g, Vector2(200, 127))
	d1.think = 0.0
	d1.cool = 0.0
	g.step(ArcadeInput.new())
	var fired: bool = g.bolts.size() == 1 and (g.bolts[0].v as Vector2).x < 0.0
	_sw_steps(g, 150)
	check("station: a drone in line fires; its bolt zaps you", fired and g.state == "dead" and g.why == "bolt")
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(100, 60), Vector2(100, 200)))
	var d2 := _sw_drone(g, Vector2(200, 127))
	d2.think = 0.0
	d2.cool = 0.0
	g.step(ArcadeInput.new())
	var walled: bool = g.bolts.is_empty()
	_sw_calm(g)
	var d3 := _sw_drone(g, Vector2(200, 90))
	d3.think = 0.0
	d3.cool = 0.0
	g.step(ArcadeInput.new())
	check("station: ... never through a wall, nor when you're out of line", walled and g.bolts.is_empty() and (d3.v as Vector2).x < 0.0)
	_sw_calm(g)
	g.bolts.append({"p": Vector2(200, 125), "v": Vector2(-70, 0), "from": {}})
	g.step(_sw_fire())
	_sw_steps(g, 40)
	check("station: your shot knocks a bolt out of the air", g.bolts.is_empty() and g.shots.is_empty() and g.state == "play")
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(150, 60), Vector2(150, 200)))
	var d4 := _sw_drone(g, Vector2(170, 127))
	_sw_drone(g, Vector2(280, 40))
	d4.v = Vector2(-30, 0)
	sc0 = g.score
	_sw_steps(g, 60)
	check("station: a drone that walks into a wall blows up (your points)", g.drones.size() == 1 and g.score - sc0 == 50)
	_sw_calm(g)
	var d5 := _sw_drone(g, Vector2(200, 60))
	var d6 := _sw_drone(g, Vector2(240, 60))
	_sw_drone(g, Vector2(280, 200))
	d5.v = Vector2(20, 0)
	d6.v = Vector2(-20, 0)
	sc0 = g.score
	_sw_steps(g, 60)
	check("station: drones that bump into each other both blow up", g.drones.size() == 1 and g.score - sc0 == 100)
	_sw_calm(g)
	var d7 := _sw_drone(g, Vector2(80, 127))
	d7.v = Vector2(-20, 0)
	_sw_steps(g, 60)
	check("station: a drone walking into you is the end of you (and it)", g.state == "dead" and g.why == "drone" and g.drones.is_empty())
	# Rooms.
	_sw_calm(g)
	_sw_drone(g, Vector2(150, 127))
	var rs0: int = g.rooms_swept
	sc0 = g.score
	g.step(_sw_fire())
	_sw_steps(g, 40)
	check("station: down the last drone: 10 more for each the room had", g.swept and g.score - sc0 == 50 + 10 and g.rooms_swept == rs0 + 1)
	_sw_calm(g)
	g.me = Vector2(300, 127)
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	var leaving: bool = g.state == "exit"
	_sw_steps(g, 60)
	check("station: out through an open door to the next room, which seals that side behind you", leaving and g.level == 2 and g.entry == "W" and g.state == "enter" and g.me.x < 30.0 and g.drones.size() >= 5)
	_sw_calm(g)
	g.me = Vector2(160, 30)
	inp.dir = Vector2(0, -1)
	for k in 30:
		g.step(inp)
	_sw_steps(g, 60)
	check("station: ... any open door (north leads in from the south)", g.level == 2 and g.entry == "S" and g.me.y > 200.0)
	# The Sweeper.
	_sw_calm(g)
	g.room_t = g.hunter_secs() - 0.05
	_sw_steps(g, 5)
	var came: bool = not g.hunter.is_empty() and (g.hunter.p as Vector2).x < 20.0
	g.hunter.p = Vector2(110, 127)
	g.step(_sw_fire())
	_sw_steps(g, 20)
	check("station: stay too long and the Sweeper comes in by your door; shots fizzle on it", came and g.shots.is_empty() and not g.hunter.is_empty() and g.state == "play")
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(35, 60), Vector2(35, 200)))
	g.room_t = g.hunter_secs()
	_sw_steps(g, 200)
	check("station: ... it comes straight through walls until it catches you", g.state == "dead" and g.why == "sweeper")
	g.hunter = {"p": Vector2.ZERO, "since": 0.0}
	var hs0: float = g.hunter_speed()
	g.hunter.since = 10.0
	var hs10: float = g.hunter_speed()
	g.hunter = {}
	g.level = 1
	var a1: Array = [g.max_bolts(), g.hunter_secs(), g.drone_count()]
	g.level = 9
	var a9: Array = [g.max_bolts(), g.hunter_secs(), g.drone_count()]
	g.level = 1
	check("station: the Sweeper speeds up; later rooms have more drones, more bolts in the air and less time", hs10 > hs0 * 1.8 and hs10 < 60.0 and a1 == [1, 16.0, 5] and a9[0] == 5 and float(a9[1]) < 12.0 and a9[2] == 12)
	# Lives.
	_sw_calm(g)
	_sw_drone(g, Vector2(150, 127))
	_sw_drone(g, Vector2(280, 40))
	g.score = 4990
	g.next_extra = 5000
	g.step(_sw_fire())
	_sw_steps(g, 40)
	check("station: 5,000: an extra life", g.lives == 4 and g.next_extra == 10000)
	_sw_calm(g)
	g.walls.append(g.wall(Vector2(70, 60), Vector2(70, 200)))
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	for k in 30:
		g.step(inp)
	_sw_steps(g, 120)
	check("station: after a zap, a fresh room on the same level", g.state == "enter" and g.level == 1 and g.lives == 2 and g.drones.size() >= 4)
	_sw_calm(g)
	g.lives = 1
	g.walls.append(g.wall(Vector2(70, 60), Vector2(70, 200)))
	for k in 30:
		g.step(inp)
	_sw_steps(g, 120)
	check("station: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("station_sweep")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.level < 3:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("station: bot sweeps its way into the third room", g2.level >= 3 and g2.rooms_swept >= 1, "room %d swept %d" % [g2.level, g2.rooms_swept])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("station_sweep")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("station: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Canyon Run (terrain scroller)
## Flat ground, open sky, nothing about, 400 px into the first stretch, the
## fighter at (60, 110) with a full tank.
func _cr_calm(g: ArcadeGame) -> void:
	g.level = 1
	g.stretch = 0
	g.gnd.fill(g.FLAT_Y)
	g.cei.fill(0.0)
	g.things.clear()
	g.rocks.clear()
	g.ebul.clear()
	g.lasers.clear()
	g.bombs.clear()
	g.camx = 400.0
	g.me = Vector2(60, 110)
	g.fuel = g.FUEL_MAX
	g.state = "fly"
	g.laser_t = 0.0
	g.bomb_t = 0.0
	g.lives = 3


## Something on the ground (or, with y, in the air) at world x; pods don't
## lift off unless the test says so.
func _cr_thing(g: ArcadeGame, kind: String, wx: float, y := -1.0) -> Dictionary:
	var th := {"k": kind, "x": wx, "y": g.gy(wx) if y < 0.0 else y, "air": y >= 0.0, "vy": 0.0, "cool": 99.0, "wait": -200.0}
	g.things.append(th)
	return th


func _cr_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func game_canyon_run() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("canyon_run")
	g.setup(3, false)
	check("canyon: five stretches, the first is the Red Ridges, full fuel, 3 lives", g.STRETCHES.size() == 5 and g.stretch == 0 and g.fuel == g.FUEL_MAX and g.lives == 3 and g.camx == 0.0)
	var tanks_ok := true
	var ends_ok := true
	var gap_ok := true
	var core_ok := false
	for i in 5:
		g._start(i)
		var tanks := 0
		for th in g.things:
			if th.k == "tank":
				tanks += 1
			if th.k == "core":
				core_ok = i == 4
		tanks_ok = tanks_ok and tanks >= 6
		ends_ok = ends_ok and absf(g.gy(0.0) - g.FLAT_Y) < 0.01 and absf(g.gy(g.LEN + 100.0) - g.FLAT_Y) < 0.01 and g.cy(0.0) == 0.0 and g.cy(g.LEN + 100.0) == 0.0
		var x := 0.0
		while x < g.LEN:
			var c: float = g.cy(x)
			gap_ok = gap_ok and (c == 0.0 or g.gy(x) - c >= 60.0)
			x += 2.0
	check("canyon: every stretch has fuel tanks, starts and ends flat (so they join up) and leaves room to fly; the last has the Core", tanks_ok and ends_ok and gap_ok and core_ok)
	g._start(0)
	g._start(0)
	var a1: float = g.gy(500.0)
	g._start(1)
	g._start(0)
	check("canyon: a stretch is the same canyon every time you fly it this loop", g.gy(500.0) == a1)
	# Flying.
	_cr_calm(g)
	_cr_steps(g, 60)
	check("canyon: the canyon scrolls by on its own", absf(g.camx - 446.0) < 0.1)
	_cr_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_cr_steps(g, 30, inp)
	var moved: bool = absf(g.me.x - 101.0) < 0.5
	_cr_steps(g, 200, inp)
	check("canyon: you steer, round the left two-thirds of the screen", moved and absf(g.me.x - 210.0) < 0.01)
	_cr_calm(g)
	_cr_steps(g, 60)
	var drained: bool = absf(g.fuel - (g.FUEL_MAX - g.drain())) < 0.05
	g.fuel = 0.0
	var y0: float = g.me.y
	inp = ArcadeInput.new()
	inp.a = true
	inp.dir = Vector2(0, -1)
	_cr_steps(g, 30, inp)
	check("canyon: fuel runs down; run dry and you sink, guns dead", drained and g.me.y > y0 + 15.0 and g.lasers.is_empty())
	# Weapons.
	_cr_calm(g)
	inp = ArcadeInput.new()
	inp.a = true
	g.step(inp)
	var one: bool = g.lasers.size() == 1
	_cr_steps(g, 60, inp)
	check("canyon: FIRE shoots straight ahead; held, it keeps firing, four shots at a time", one and g.lasers.size() == 4)
	_cr_calm(g)
	_cr_thing(g, "pod", g.camx + 160.0, 116.0)
	var sc0: int = g.score
	g.step(inp)
	_cr_steps(g, 40)
	check("canyon: a shot downs a pod in the air: 80", g.things.is_empty() and g.score - sc0 == 80)
	_cr_calm(g)
	for k in g.gnd.size():
		var x: float = float(k) * g.SEG
		if x > g.camx + 140.0 and x < g.camx + 170.0:
			g.gnd[k] = 100.0
	_cr_thing(g, "pod", g.camx + 200.0, 116.0)
	g.step(inp)
	_cr_steps(g, 40)
	check("canyon: shots stop at rock", g.things.size() == 1 and g.lasers.is_empty())
	_cr_calm(g)
	var land: float = g._bomb_lands()
	_cr_thing(g, "tank", land)
	g.fuel = 50.0
	inp = ArcadeInput.new()
	inp.b = true
	inp.b_just = true
	sc0 = g.score
	g.step(inp)
	var falling: bool = g.bombs.size() == 1
	_cr_steps(g, 90)
	check("canyon: BOMB falls forward onto a fuel tank: 150 and fuel", falling and g.things.is_empty() and g.score - sc0 == 150 and g.fuel > 65.0)
	_cr_calm(g)
	land = g._bomb_lands()
	_cr_thing(g, "pod", land)
	sc0 = g.score
	g.step(inp)
	_cr_steps(g, 90)
	check("canyon: a pod bombed on the ground: 50", g.things.is_empty() and g.score - sc0 == 50)
	_cr_calm(g)
	g.step(inp)
	g.bomb_t = 0.0
	g.step(inp)
	g.bomb_t = 0.0
	g.step(inp)
	check("canyon: two bombs at a time", g.bombs.size() == 2)
	# The enemies.
	_cr_calm(g)
	var pod := _cr_thing(g, "pod", g.camx + g.me.x + 150.0)
	pod.wait = 0.0
	_cr_steps(g, 100)
	var waited: bool = not bool(pod.air)
	_cr_steps(g, 60)
	check("canyon: pods lift off as you come near", waited and bool(pod.air) and float(pod.y) < g.FLAT_Y - 15.0)
	_cr_calm(g)
	var tur := _cr_thing(g, "turret", g.camx + 200.0)
	tur.cool = 0.0
	g.step(ArcadeInput.new())
	check("canyon: turrets fire at you", g.ebul.size() == 1 and (g.ebul[0].v as Vector2).x < 0.0 and (g.ebul[0].v as Vector2).y < 0.0)
	g._start(1)
	var wave: Dictionary = {}
	for th in g.things:
		if th.k == "wave":
			wave = th
			break
	g.camx = float(wave.x) - g.VW + 5.0
	g.step(ArcadeInput.new())
	var drones := 0
	for th in g.things:
		if th.k == "drone":
			drones += 1
	check("canyon: in the Drone Gorge, drones come in fours", drones == 4)
	g._start(2)
	g.camx = 400.0
	_cr_steps(g, 120)
	var came: bool = not g.rocks.is_empty()
	g.rocks.clear()
	g.rocks.append({"p": Vector2(g.camx + g.me.x + 60.0, g.me.y), "v": Vector2.ZERO, "r": 6.5, "hp": 2, "size": 2, "spin": 0.0})
	g.meteor_t = 99.0
	sc0 = g.score
	inp = ArcadeInput.new()
	inp.a = true
	_cr_steps(g, 40, inp)
	check("canyon: meteors fall across the Meteor Flats; a big one takes two hits: 60", came and g.rocks.is_empty() and g.score - sc0 == 60)
	# Crashes.
	_cr_calm(g)
	g.me.y = 200.0
	inp = ArcadeInput.new()
	inp.dir = Vector2(0, 1)
	_cr_steps(g, 10, inp)
	var ground: bool = g.state == "dead" and g.why == "ground" and g.lives == 2
	_cr_calm(g)
	g.cei.fill(40.0)
	g.me.y = 48.0
	inp.dir = Vector2(0, -1)
	_cr_steps(g, 10, inp)
	check("canyon: touch the ground or the rock above and you crash", ground and g.state == "dead" and g.why == "rock")
	_cr_calm(g)
	_cr_thing(g, "pod", g.camx + g.me.x + 4.0, g.me.y + 6.0)
	g.step(ArcadeInput.new())
	var hit_pod: bool = g.state == "dead" and g.why == "pod"
	_cr_calm(g)
	g.ebul.append({"p": Vector2(g.camx + g.me.x + 2.0, g.me.y), "v": Vector2.ZERO})
	g.step(ArcadeInput.new())
	var shot: bool = g.state == "dead" and g.why == "shot"
	_cr_calm(g)
	g.rocks.append({"p": Vector2(g.camx + g.me.x + 4.0, g.me.y), "v": Vector2.ZERO, "r": 5.0, "hp": 1, "size": 1, "spin": 0.0})
	g.step(ArcadeInput.new())
	check("canyon: ... or meet anything flying: pods, turret shots, meteors", hit_pod and shot and g.state == "dead" and g.why == "meteor")
	# Stretches, the Core, loops.
	_cr_calm(g)
	g._start(0)
	g.camx = g.LEN - 0.1
	g.fuel = 50.0
	g.step(ArcadeInput.new())
	check("canyon: the end of a stretch leads into the next; the fuel carries over", g.stretch == 1 and g.camx == 0.0 and absf(g.fuel - 50.0) < 0.2)
	g.state = "fly"
	g._start(4)
	var core: Dictionary = {}
	for th in g.things:
		if th.k == "core":
			core = th
	check("canyon: shots can't touch the Core", g._thing_at(g.thing_pos(core), 5.0, false).is_empty())
	g.camx = float(core.x) - g.me.x - 80.0
	for k in 3:
		g.camx += float(core.x) - g._bomb_lands()
	g.things = [core]
	sc0 = g.score
	inp = ArcadeInput.new()
	inp.b = true
	inp.b_just = true
	g.step(inp)
	_cr_steps(g, 100)
	var cleared: bool = g.state == "clear" and g.score - sc0 == 1000 and g.cores == 1
	_cr_steps(g, 200)
	check("canyon: bomb the Core: 1,000 a loop, then round again, faster", cleared and g.level == 2 and g.stretch == 0 and g.state == "fly" and g.speed() > 46.0)
	g.level = 1
	g._start(4)
	g.camx = g.LEN - 0.1
	g.fuel = 30.0
	g.step(ArcadeInput.new())
	var missed: bool = g.state == "missed"
	_cr_steps(g, 120)
	check("canyon: miss it and you fly the last stretch again", missed and g.stretch == 4 and g.state == "fly" and g.camx < 100.0 and g.fuel > 95.0)
	# Lives.
	_cr_calm(g)
	g.score = 9990
	g.next_extra = 10000
	g._destroy(_cr_thing(g, "tank", g.camx + 100.0))
	check("canyon: 10,000: an extra life", g.lives == 4 and g.next_extra == 20000)
	_cr_calm(g)
	g._start(2)
	g.camx = 900.0
	g.fuel = 40.0
	g.me.y = 230.0
	_cr_steps(g, 140)
	check("canyon: after a crash you fly that stretch again from its start, tank full", g.state == "fly" and g.stretch == 2 and g.lives == 2 and g.camx < 60.0 and g.fuel > 95.0)
	_cr_calm(g)
	g.lives = 1
	g.me.y = 230.0
	_cr_steps(g, 140)
	check("canyon: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("canyon_run")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.stretch < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("canyon: bot flies through the first two stretches", g2.stretch >= 2, "stretch %d lives %d" % [g2.stretch, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("canyon_run")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("canyon: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Crater Rover (moon buggy)
## Flat ground and nothing about, 400 px into the first leg, cruising.
func _rv_calm(g: ArcadeGame) -> void:
	g.level = 1
	g.leg = 0
	g.leg_t = 0.0
	g.craters.clear()
	g.obs.clear()
	g.waves.clear()
	g.saucers.clear()
	g.bombs.clear()
	g.shells.clear()
	g.flak.clear()
	g.state = "drive"
	g.hop = 0.0
	g.vy = 0.0
	g.spd = g.CRUISE
	g.me_sx = 82.0
	g.rx = 400.0
	g.camx = g.rx - g.me_sx
	g.fire_t = 0.0
	g.lives = 3


func _rv_rock(g: ArcadeGame, kind: String, x: float) -> Dictionary:
	var o := {"k": kind, "x": x, "hp": 2 if kind == "boulder" else 1, "w": 16.0 if kind == "boulder" else 10.0, "h": 15.0 if kind == "boulder" else 8.0, "spin": 0.0}
	if kind == "roller":
		o.w = 11.0
		o.h = 11.0
	g.obs.append(o)
	return o


func _rv_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func _rv_jump() -> ArcadeInput:
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	return inp


func _rv_fire() -> ArcadeInput:
	var inp := ArcadeInput.new()
	inp.b = true
	return inp


func game_crater_rover() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("crater_rover")
	g.setup(3, false)
	check("rover: five beacons a course, 3 lives, cruising on the ground", g.LEGS == 5 and g.leg == 0 and g.lives == 3 and g.state == "drive" and g.spd == g.CRUISE and g.hop == 0.0)
	# The course.
	var fair := true
	var clear := true
	for lv in [1, 2, 4, 8]:
		g.level = lv
		g._new_course()
		var reach: float = g.CRUISE * 2.0 * g.JUMP_V / g.GRAVITY
		for c in g.craters:
			var w: float = float(c[1]) - float(c[0])
			fair = fair and w - 8.0 < reach - 10.0 and w >= 14.0
			for o in g.obs:
				if String(o.k) != "roller":
					clear = clear and (float(o.x) + float(o.w) * 0.5 < float(c[0]) or float(o.x) - float(o.w) * 0.5 > float(c[1]))
		fair = fair and g.craters.size() >= 10
	check("rover: every course has craters, each one jumpable at cruising speed with room to spare, and no rock sits in one", fair and clear)
	g.level = 1
	g._new_course()
	var c1: Array = g.craters.duplicate(true)
	g._start_leg(2)
	g._start_leg(0)
	check("rover: a course is the same every time you drive it", str(g.craters) == str(c1))
	# Driving.
	_rv_calm(g)
	_rv_steps(g, 60)
	check("rover: the rover rolls on by itself at cruising speed", absf(g.rx - 460.0) < 0.1)
	_rv_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_rv_steps(g, 90, inp)
	var fast: bool = g.spd == g.FAST and g.me_sx > 120.0
	inp.dir = Vector2(-1, 0)
	_rv_steps(g, 180, inp)
	check("rover: push right to speed up (the rover moves up the screen), left to slow down", fast and g.spd == g.SLOW and g.me_sx < 60.0)
	_rv_calm(g)
	g.step(_rv_jump())
	var up: bool = g.hop > 0.0
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_rv_steps(g, 20, inp)
	var held: bool = g.spd == g.CRUISE and g.hop > 20.0
	g.step(_rv_jump())
	var no_double: bool = g.vy < g.JUMP_V - 1.0
	_rv_steps(g, 40)
	check("rover: JUMP leaves the ground for under a second; no second jump and no speed change in the air", up and held and no_double and g.hop == 0.0 and g.vy == 0.0)
	_rv_calm(g)
	inp = ArcadeInput.new()
	inp.turn = Vector2i(0, -1)
	g.step(inp)
	check("rover: pushing up jumps too", g.hop > 0.0)
	# Craters and rocks.
	_rv_calm(g)
	g.craters.append([g.rx + 30.0, g.rx + 52.0])
	_rv_steps(g, 60)
	check("rover: roll into a crater and you lose a rover", g.state == "dead" and g.why == "crater" and g.lives == 2)
	_rv_calm(g)
	g.craters.append([g.rx + 30.0, g.rx + 52.0])
	_rv_steps(g, 20)
	g.step(_rv_jump())
	_rv_steps(g, 80)
	check("rover: jump it and you're over", g.state == "drive" and g.rx > g.craters[0][1] + 30.0)
	_rv_calm(g)
	_rv_rock(g, "rock", g.rx + 60.0)
	_rv_steps(g, 90)
	var hit_rock: bool = g.state == "dead" and g.why == "rock"
	_rv_calm(g)
	_rv_rock(g, "rock", g.rx + 40.0)
	_rv_steps(g, 6)
	g.step(_rv_jump())
	_rv_steps(g, 80)
	check("rover: drive into a rock and you crash; jump it and you're past", hit_rock and g.state == "drive" and g.rx > 460.0)
	_rv_calm(g)
	var r := _rv_rock(g, "roller", g.rx + 250.0)
	var x0: float = r.x
	_rv_steps(g, 30)
	check("rover: rollers roll towards you", float(r.x) < x0 - 10.0)
	# Guns.
	_rv_calm(g)
	_rv_rock(g, "rock", g.rx + 80.0)
	var sc0: int = g.score
	g.step(_rv_fire())
	var both: bool = g.shells.size() == 1 and g.flak.size() == 1
	_rv_steps(g, 20)
	check("rover: FIRE shoots ahead and straight up at once; a rock shot: 50", both and g.obs.is_empty() and g.score - sc0 == 50)
	_rv_calm(g)
	var bo := _rv_rock(g, "boulder", g.rx + 100.0)
	sc0 = g.score
	g.step(_rv_fire())
	_rv_steps(g, 15)
	var cracked: bool = int(bo.hp) == 1 and g.obs.size() == 1
	_rv_steps(g, 20, _rv_fire())
	check("rover: a boulder takes two hits: 100", cracked and g.obs.is_empty() and g.score - sc0 == 100)
	_rv_calm(g)
	_rv_rock(g, "rock", g.rx + 200.0)
	g.step(_rv_fire())
	_rv_steps(g, 30)
	check("rover: the front gun only reaches so far", g.obs.size() == 1 and g.shells.is_empty())
	_rv_calm(g)
	# Caught at the end of its weave (it hardly drifts while the shot climbs).
	g.saucers.append({"p": Vector2(g.me_sx - 4.0, 60.0), "base": 60.0, "ph": 1.745, "drop": 99.0, "hp": 1, "home": g.me_sx - 44.0, "life": 14.0})
	sc0 = g.score
	g.step(_rv_fire())
	_rv_steps(g, 40)
	check("rover: the roof gun downs a saucer overhead: 150", g.saucers.is_empty() and g.score - sc0 == 150)
	# Saucers and bombs.
	_rv_calm(g)
	g.waves = [g.rx + 400.0]
	_rv_steps(g, 200)
	var came: bool = g.saucers.size() >= 2
	for sc in g.saucers:
		sc.p = Vector2(g.me_sx, 60.0)
		sc.home = g.me_sx
		sc.drop = 0.0
	g.step(ArcadeInput.new())
	check("rover: saucers come in waves and bomb you from above", came and not g.bombs.is_empty())
	_rv_calm(g)
	g.bombs.append({"p": Vector2(g.me_sx, 120.0), "v": Vector2(0, 40.0)})
	_rv_steps(g, 120)
	var bombed: bool = g.state == "dead" and g.why == "bomb"
	_rv_calm(g)
	g.bombs.append({"p": Vector2(g.me_sx - 4.0, 60.0), "v": Vector2(0, 30.0)})
	sc0 = g.score
	g.step(_rv_fire())
	_rv_steps(g, 30)
	check("rover: a bomb that lands on you is a crash; shoot it first: 20", bombed and g.bombs.is_empty() and g.score - sc0 == 20 and g.state == "drive")
	_rv_calm(g)
	g.bombs.append({"p": Vector2(g.me_sx, 100.0), "v": Vector2(0, 40.0)})
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_rv_steps(g, 150, inp)
	check("rover: bombs fall straight down the screen, so you can drive out from under", g.state == "drive" and g.bombs.is_empty())
	# Beacons and courses.
	_rv_calm(g)
	g.rx = g.LEG - 1.0
	g.camx = g.rx - g.me_sx
	g.leg_t = 10.0
	sc0 = g.score
	g.step(ArcadeInput.new())
	var bonus: int = 500 + int(g.par_secs() - 10.0) * 20
	check("rover: a beacon: 500 plus 20 a second under the clock", g.leg == 1 and g.beacons == 1 and g.score - sc0 == bonus and g.leg_t == 0.0)
	_rv_calm(g)
	g.leg = 4
	g.rx = g.LEG * 5.0 - 1.0
	g.camx = g.rx - g.me_sx
	g.step(ArcadeInput.new())
	var cleared: bool = g.state == "clear"
	_rv_steps(g, 200)
	check("rover: the fifth beacon clears the course; the next one is harder", cleared and g.level == 2 and g.leg == 0 and g.state == "drive" and g.pressure() == 5.0)
	# Lives.
	_rv_calm(g)
	g.score = 9990
	g.next_extra = 10000
	_rv_rock(g, "rock", g.rx + 80.0)
	g.step(_rv_fire())
	_rv_steps(g, 20)
	check("rover: 10,000: an extra rover", g.lives == 4 and g.next_extra == 20000)
	g.level = 1
	g._new_course()
	g._start_leg(2)
	g.rx += 500.0
	g.camx = g.rx - g.me_sx
	g.craters = [[g.rx + 20.0, g.rx + 40.0]]
	g.lives = 3
	_rv_steps(g, 200)
	check("rover: after a crash you start that leg again from its beacon", g.state == "drive" and g.leg == 2 and g.lives == 2 and g.rx > g.LEG * 2.0 and g.rx < g.LEG * 2.0 + 100.0)
	_rv_calm(g)
	g.lives = 1
	g.craters.append([g.rx + 10.0, g.rx + 40.0])
	_rv_steps(g, 200)
	check("rover: the last rover lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("crater_rover")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.beacons < 5:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("rover: bot drives a whole course", g2.beacons >= 5, "beacons %d lives %d" % [g2.beacons, g2.lives])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("crater_rover")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("rover: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Sky Strafe (vertical scroller)
## The first stage 300 px in, nothing about, the craft low in the middle.
func _sk_calm(g: ArcadeGame) -> void:
	g.level = 1
	g.foes.clear()
	g.ground.clear()
	g.ebul.clear()
	g.items.clear()
	g.events.clear()
	g.shots.clear()
	g.bombs.clear()
	g.blasts.clear()
	g.boss = {}
	g.state = "play"
	g.sy = 300.0
	g.me = Vector2(120, 260)
	g.inv = 0.0
	g.gun = 1
	g.big = false
	g.shield = false
	g.shot_t = 0.0
	g.bomb_t = 0.0
	g.lives = 3


func _sk_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


## A ground target at a screen spot (it scrolls down from there).
func _sk_ground(g: ArcadeGame, kind: String, at: Vector2) -> Dictionary:
	var gt := {"k": kind, "x": at.x, "wy": g.gwy(at.y), "hp": int(g.GROUND[kind][0]), "cool": 99.0, "vx": 0.0}
	g.ground.append(gt)
	return gt


func _sk_foe(g: ArcadeGame, kind: String, at: Vector2) -> Dictionary:
	var f := {"k": kind, "p": at, "hp": int(g.FOES[kind][1]), "a": 0.5, "v": Vector2.ZERO, "fired": true, "cool": 99.0, "turn": 0.0, "ty": 999.0, "x0": at.x, "dir": 0.0, "y0": at.y}
	g.foes.append(f)
	return f


func _sk_bomb() -> ArcadeInput:
	var inp := ArcadeInput.new()
	inp.b = true
	inp.b_just = true
	return inp


func game_sky_strafe() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("sky_strafe")
	g.setup(3, false)
	check("strafe: stage 1 is the Green Reach; 3 lives, a twin gun, low on the screen", g.level == 1 and String(g.STAGES[g.stage()].name) == "GREEN REACH" and g.lives == 3 and g.gun == 1 and g.state == "play" and g.me.y > 250.0)
	var sorted := true
	var kinds_ok := true
	for k in range(1, g.events.size()):
		sorted = sorted and float(g.events[k].d) >= float(g.events[k - 1].d)
	for ev in g.events:
		kinds_ok = kinds_ok and g.FOES.has(String(ev.k))
	var depots := 0
	var radars := 0
	var dry := true
	for gt in g.ground:
		if gt.k == "depot":
			depots += 1
		if gt.k == "radar":
			radars += 1
		dry = dry and absf(float(gt.x) - g.river_x(float(gt.wy))) >= g.river_w(float(gt.wy)) * 0.5
	check("strafe: a stage has waves in order, ground targets (depots, one radar) and none in the river", sorted and kinds_ok and g.events.size() >= 15 and g.ground.size() >= 20 and depots >= 4 and radars == 1 and dry)
	var e1 := str(g.events)
	g._build()
	check("strafe: a stage is the same every time", str(g.events) == e1)
	# Flying.
	_sk_calm(g)
	_sk_steps(g, 60)
	check("strafe: the ground scrolls by on its own", absf(g.sy - 340.0) < 0.1)
	_sk_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_sk_steps(g, 30, inp)
	var moved: bool = absf(g.me.x - 170.0) < 0.5
	inp.dir = Vector2(0, -1)
	_sk_steps(g, 200, inp)
	check("strafe: you fly round the lower part of the screen", moved and g.me.y == 110.0)
	_sk_calm(g)
	inp = ArcadeInput.new()
	inp.pointer = Vector2(100, 200)
	inp.pointer_down = true
	inp.pointer_just = true
	g.step(inp)
	inp = ArcadeInput.new()
	inp.pointer = Vector2(130, 200)
	inp.pointer_down = true
	_sk_steps(g, 30, inp)
	check("strafe: a drag on the game moves the craft with the finger, and fires", absf(g.me.x - 156.0) < 0.5 and not g.shots.is_empty())
	# Guns.
	_sk_calm(g)
	inp = ArcadeInput.new()
	inp.a = true
	g.step(inp)
	var n1: int = g.shots.size()
	_sk_calm(g)
	g.gun = 2
	g.step(inp)
	var n2: int = g.shots.size()
	_sk_calm(g)
	g.gun = 3
	g.step(inp)
	check("strafe: FIRE shoots 2, 4 or 6 at gun levels 1 to 3", n1 == 2 and n2 == 4 and g.shots.size() == 6)
	_sk_calm(g)
	_sk_foe(g, "dart", Vector2(120, 150))
	var sc0: int = g.score
	_sk_steps(g, 30, inp)
	var dart: bool = g.foes.is_empty() and g.score - sc0 == 100
	_sk_calm(g)
	var sp := _sk_foe(g, "spinner", Vector2(116, 150))
	g.shots.append({"p": (sp.p as Vector2) + Vector2(0, 4), "v": Vector2(0, -330)})
	g.shots.append({"p": (sp.p as Vector2) + Vector2(1, 4), "v": Vector2(0, -330)})
	g.step(ArcadeInput.new())
	var two: bool = int(sp.hp) == 0 and g.foes.is_empty() and g.score - sc0 == 220
	check("strafe: shots down a dart (100); a spinner takes two hits (120)", dart and two)
	# Bombs.
	_sk_calm(g)
	var tur := _sk_ground(g, "turret", Vector2(120, 150))
	_sk_steps(g, 40, inp)
	var shots_pass: bool = g.ground.size() == 1
	_sk_calm(g)
	_sk_ground(g, "turret", g.sight())
	sc0 = g.score
	g.step(_sk_bomb())
	var flying: bool = g.bombs.size() == 1
	_sk_steps(g, 30)
	check("strafe: guns fly over ground targets; BOMB hits the spot under the sight: 200", tur.hp == 1 and shots_pass and flying and g.ground.is_empty() and g.score - sc0 == 200)
	_sk_calm(g)
	var rad := _sk_ground(g, "radar", g.sight())
	g.step(_sk_bomb())
	_sk_steps(g, 40)
	var half: bool = int(rad.hp) == 2
	rad.wy = g.gwy(g.sight().y)
	g.step(_sk_bomb())
	_sk_steps(g, 30)
	check("strafe: the radar takes two bombs", half and g.ground.is_empty())
	_sk_calm(g)
	_sk_ground(g, "depot", g.sight())
	g.step(_sk_bomb())
	_sk_steps(g, 30)
	check("strafe: a bombed depot leaves a power-up", g.items.size() == 1)
	# Power-ups.
	_sk_calm(g)
	g.items.append({"k": "P", "p": g.me, "a": 0.0})
	g.step(ArcadeInput.new())
	var gun_up: bool = g.gun == 2
	var r0: float = g.bomb_r()
	g.items.append({"k": "B", "p": g.me, "a": 0.0})
	g.step(ArcadeInput.new())
	var bigger: bool = g.big and g.bomb_r() > r0
	g.items.append({"k": "S", "p": g.me, "a": 0.0})
	g.step(ArcadeInput.new())
	g.ebul.append({"p": g.me + Vector2(0, -8), "v": Vector2(0, 100), "age": 0.0})
	_sk_steps(g, 10)
	check("strafe: P is more guns, B big bombs, S a shield that takes one hit", gun_up and bigger and not g.shield and g.state == "play" and g.lives == 3)
	# Being hit.
	_sk_calm(g)
	g.gun = 2
	g.ebul.append({"p": g.me + Vector2(0, -8), "v": Vector2(0, 100), "age": 0.0})
	_sk_steps(g, 10)
	var shot: bool = g.state == "dead" and g.why == "shot" and g.lives == 2 and g.gun == 1
	g.ebul.append({"p": Vector2(10, 10), "v": Vector2(0, 1), "age": 0.0})
	_sk_steps(g, 110)
	check("strafe: a bullet costs a life and a gun level; you come back blinking, bullets gone", shot and g.state == "play" and g.inv > 0.0 and g.ebul.is_empty() and g.me == Vector2(120, 285))
	_sk_calm(g)
	_sk_foe(g, "dart", g.me + Vector2(0, -3))
	g.step(ArcadeInput.new())
	check("strafe: fly into a foe and you crash", g.state == "dead" and g.why == "crash")
	# Foes.
	_sk_calm(g)
	var tt := _sk_ground(g, "turret", Vector2(120, 100))
	tt.cool = 0.0
	g.step(ArcadeInput.new())
	check("strafe: turrets fire at you", g.ebul.size() == 1 and (g.ebul[0].v as Vector2).y > 0.0)
	_sk_calm(g)
	g.me = Vector2(30, 260)
	g.events = [{"d": g.sy, "k": "riser", "n": 2, "x": 120.0, "side": 1.0}]
	g.step(ArcadeInput.new())
	var below: bool = g.foes.size() == 2 and (g.foes[0].p as Vector2).y > g.VH
	_sk_steps(g, 90)
	check("strafe: risers come up from behind (after a warning)", below and not g.foes.is_empty() and (g.foes[0].p as Vector2).y < g.VH - 20.0)
	# The Warden.
	_sk_calm(g)
	g.sy = g.LEN - 0.1
	g.step(ArcadeInput.new())
	var came: bool = g.state == "boss" and not g.boss.is_empty()
	g.boss.p = Vector2(120, 72)
	g.boss.a = 3.0
	g.boss.l = 1
	g.boss.r = 1
	g.boss.core = 1
	g.boss.cool = 99.0
	sc0 = g.score
	g.shots.append({"p": g.core_pos() + Vector2(0, 3), "v": Vector2(0, -330)})
	g.step(ArcadeInput.new())
	var shut: bool = int(g.boss.core) == 1 and g.shots.is_empty()
	g.shots.append({"p": g.pod_pos(-1.0) + Vector2(0, 3), "v": Vector2(0, -330)})
	g.step(ArcadeInput.new())
	g.shots.append({"p": g.pod_pos(1.0) + Vector2(0, 3), "v": Vector2(0, -330)})
	g.step(ArcadeInput.new())
	var pods: bool = g.core_open() and g.score - sc0 == 2000
	check("strafe: the Warden comes at the end; its core is shut until both pods are out (1,000 each)", came and shut and pods)
	var bs: float = g.bullet_speed()
	g.boss.ring = 99.0
	g.shots.append({"p": g.core_pos() + Vector2(0, 3), "v": Vector2(0, -330)})
	g.step(ArcadeInput.new())
	var won: bool = g.state == "clear" and g.boss.is_empty() and g.score - sc0 == 5000 and g.cleared == 1
	_sk_steps(g, 230)
	check("strafe: its core: 3,000, STAGE CLEAR, then the next world, harder", won and g.level == 2 and String(g.STAGES[g.stage()].name) == "FROST SEA" and g.state == "play" and g.sy < 20.0 and g.bullet_speed() > bs)
	# Lives.
	_sk_calm(g)
	g.score = 39990
	g.next_extra = 40000
	_sk_foe(g, "dart", Vector2(120, 150))
	_sk_steps(g, 30, inp)
	check("strafe: 40,000: an extra life", g.lives == 4 and g.next_extra == 80000)
	_sk_calm(g)
	g.lives = 1
	g.ebul.append({"p": g.me + Vector2(0, -8), "v": Vector2(0, 100), "age": 0.0})
	_sk_steps(g, 130)
	check("strafe: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("sky_strafe")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 150 and not g2.over and g2.cleared < 1:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("strafe: bot flies the first stage and downs the Warden", g2.cleared >= 1, "stage %d lives %d sy %d" % [g2.level, g2.lives, int(g2.sy)])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("sky_strafe")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("strafe: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Frost Push
## An empty field (one egg kept in a far corner so the maze isn't cleared),
## you on the start cell facing down, nothing moving.
func _fp_calm(g: ArcadeGame) -> void:
	g.cells.fill(g.EMPTY)
	g.eggs.clear()
	g.grubs.clear()
	g.slides.clear()
	g.cracking.clear()
	g.crumbles.clear()
	g.cells[g.idx(Vector2i(14, 12))] = g.ICE
	g.eggs[g.idx(Vector2i(14, 12))] = true
	g.state = "play"
	g.me = Vector2(6, 6)
	g.me_to = Vector2i(6, 6)
	g.face = Vector2i(0, 1)
	g.queued_t = 0.0
	g.inv = 0.0
	g.hatch_t = 999.0
	g.level_t = 0.0
	g.lined = false
	g.shake_t = 0.0
	g.reveal_t = 0.0


func _fp_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func _fp_grub(g: ArcadeGame, c: Vector2i, stun := 0.0) -> Dictionary:
	var gr := {"p": Vector2(c), "to": c, "d": Vector2i.ZERO, "stun": stun, "chew": 0.0, "carried": false, "dead": false}
	g.grubs.append(gr)
	return gr


## An awake grub half a cell from you, heading your way.
func _fp_near(g: ArcadeGame) -> void:
	var gr := _fp_grub(g, Vector2i(6, 6))
	gr.p = Vector2(6.5, 6)
	gr.d = Vector2i(-1, 0)


## Face d (without moving: the cell that way holds a block) and PUSH.
func _fp_push(g: ArcadeGame, d: Vector2i) -> void:
	g.face = d
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	g.step(inp)


func game_frost_push() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("frost_push")
	g.setup(3, false)
	var crystals := 0
	var far := true
	for y in g.ROWS:
		for x in g.COLS:
			if g.cells[g.idx(Vector2i(x, y))] == g.CRYSTAL:
				crystals += 1
	for key in g.eggs.keys():
		var e := Vector2i(int(key) % g.COLS, int(key) / g.COLS)
		far = far and g.cells[int(key)] == g.ICE and absi(e.x - 6) + absi(e.y - 6) >= 5
	check("frost: maze 1, 3 lives, you on the start cell; 3 crystals and 6 eggs (in ice, away from you)", g.level == 1 and g.lives == 3 and g.me == Vector2(6, 6) and g.at(Vector2i(6, 6)) == g.EMPTY and crystals == 3 and g.eggs.size() == 6 and far)
	var dist: PackedInt32Array = g.walk_field(Vector2i(6, 6))
	var open := 0
	var reach := 0
	for k in g.cells.size():
		if g.cells[k] == g.EMPTY:
			open += 1
			if dist[k] >= 0:
				reach += 1
	check("frost: every open cell of the maze can be walked to", open > 40 and reach == open, "%d of %d" % [reach, open])
	var g1: ArcadeGame = ArcadeCatalog.make("frost_push")
	g1.setup(3, false)
	check("frost: a seed always makes the same maze", g1.cells == g.cells and str(g1.eggs) == str(g.eggs))
	g1.free()
	# Walking.
	_fp_calm(g)
	var inp := ArcadeInput.new()
	inp.dir4 = Vector2i(1, 0)
	inp.dir = Vector2(1, 0)
	_fp_steps(g, 6, inp)
	var mid: bool = g.me.x > 6.3 and g.me.x < 6.7
	_fp_steps(g, 30)
	check("frost: a short press walks one whole cell", mid and g.me.distance_to(Vector2(7, 6)) < 0.001)
	_fp_calm(g)
	var sw := ArcadeInput.new()
	sw.turn = Vector2i(0, -1)
	g.step(sw)
	_fp_steps(g, 30)
	check("frost: a swipe walks one cell too", g.me.distance_to(Vector2(6, 5)) < 0.001 and g.face == Vector2i(0, -1))
	_fp_calm(g)
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	_fp_steps(g, 30, inp)
	check("frost: ice stops you (you turn to face it)", g.me == Vector2(6, 6) and g.face == Vector2i(1, 0))
	# Pushing.
	_fp_push(g, Vector2i(1, 0))
	var going: bool = g.slides.size() == 1 and g.at(Vector2i(7, 6)) == g.EMPTY
	_fp_steps(g, 40)
	check("frost: PUSH slides the block until it hits something (here the fence)", going and g.slides.is_empty() and g.at(Vector2i(14, 6)) == g.ICE and g.at(Vector2i(7, 6)) == g.EMPTY)
	_fp_calm(g)
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	g.cells[g.idx(Vector2i(8, 6))] = g.ICE
	var sc0: int = g.score
	_fp_push(g, Vector2i(1, 0))
	var broke: bool = g.at(Vector2i(7, 6)) == g.EMPTY and g.at(Vector2i(8, 6)) == g.ICE and g.score - sc0 == 30
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	g.eggs[g.idx(Vector2i(7, 6))] = true
	sc0 = g.score
	_fp_push(g, Vector2i(1, 0))
	check("frost: a block that can't move breaks (30; 500 more with an egg in it)", broke and g.at(Vector2i(7, 6)) == g.EMPTY and g.score - sc0 == 530 and g.eggs.size() == 1)
	_fp_calm(g)
	g.cells[g.idx(Vector2i(7, 6))] = g.CRYSTAL
	g.cells[g.idx(Vector2i(8, 6))] = g.ICE
	sc0 = g.score
	_fp_push(g, Vector2i(1, 0))
	check("frost: crystal blocks never break", g.at(Vector2i(7, 6)) == g.CRYSTAL and g.score == sc0)
	# Crushing.
	_fp_calm(g)
	for x in range(8, 15):
		g.cells[g.idx(Vector2i(x, 5))] = g.ICE
		g.cells[g.idx(Vector2i(x, 7))] = g.ICE
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	var gr := _fp_grub(g, Vector2i(11, 6))
	sc0 = g.score
	_fp_push(g, Vector2i(1, 0))
	_fp_steps(g, 40)
	check("frost: a sliding block sweeps a grub along and crushes it (400)", bool(gr.dead) and g.score - sc0 == 400 and g.crushed == 1 and g.grubs.is_empty())
	_fp_calm(g)
	for x in range(8, 15):
		g.cells[g.idx(Vector2i(x, 5))] = g.ICE
		g.cells[g.idx(Vector2i(x, 7))] = g.ICE
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	_fp_grub(g, Vector2i(10, 6), 9.0)
	_fp_grub(g, Vector2i(12, 6), 9.0)
	_fp_grub(g, Vector2i(13, 6), 9.0)
	sc0 = g.score
	_fp_push(g, Vector2i(1, 0))
	_fp_steps(g, 40)
	check("frost: more grubs in one push pay more (three: 3,200)", g.score - sc0 == 3200 and g.grubs.is_empty())
	# The fence.
	_fp_calm(g)
	g.me = Vector2(0, 6)
	g.me_to = Vector2i(0, 6)
	var on := _fp_grub(g, Vector2i(0, 2))
	var off := _fp_grub(g, Vector2i(3, 2))
	_fp_push(g, Vector2i(-1, 0))
	check("frost: PUSH at the fence stuns the grubs along that side only", float(on.stun) > 3.0 and float(off.stun) == 0.0 and g.shake_t > 0.0)
	_fp_calm(g)
	_fp_grub(g, Vector2i(7, 6), 3.0)
	sc0 = g.score
	_fp_steps(g, 20, inp)
	check("frost: walk over a stunned grub to squash it (100)", g.score - sc0 == 100 and g.grubs.is_empty() and g.lives == 3)
	# Crystals.
	_fp_calm(g)
	g.cells[g.idx(Vector2i(5, 3))] = g.CRYSTAL
	g.cells[g.idx(Vector2i(6, 3))] = g.CRYSTAL
	g.cells[g.idx(Vector2i(9, 3))] = g.CRYSTAL
	g.me = Vector2(10, 3)
	g.me_to = Vector2i(10, 3)
	var sleepy := _fp_grub(g, Vector2i(12, 10))
	sc0 = g.score
	_fp_push(g, Vector2i(-1, 0))
	_fp_steps(g, 30)
	check("frost: three crystals in a line: 10,000, and every grub is stunned", g.lined and g.at(Vector2i(7, 3)) == g.CRYSTAL and g.score - sc0 == 10000 and float(sleepy.stun) > 5.0)
	_fp_calm(g)
	g.cells[g.idx(Vector2i(0, 3))] = g.CRYSTAL
	g.cells[g.idx(Vector2i(1, 3))] = g.CRYSTAL
	g.cells[g.idx(Vector2i(3, 3))] = g.CRYSTAL
	g.me = Vector2(4, 3)
	g.me_to = Vector2i(4, 3)
	sc0 = g.score
	_fp_push(g, Vector2i(-1, 0))
	_fp_steps(g, 30)
	var edge: bool = g.lined and g.score - sc0 == 5000
	g.cells[g.idx(Vector2i(2, 3))] = g.EMPTY
	g.cells[g.idx(Vector2i(2, 4))] = g.CRYSTAL
	g.lined = false
	g._check_line()
	check("frost: against the fence it pays 5,000; crystals out of line pay nothing", edge and not g.lined)
	# Eggs hatch.
	_fp_calm(g)
	g.eggs.clear()
	g.cells[g.idx(Vector2i(14, 12))] = g.EMPTY
	g.cells[g.idx(Vector2i(12, 12))] = g.ICE
	g.eggs[g.idx(Vector2i(12, 12))] = true
	g.cells[g.idx(Vector2i(4, 6))] = g.ICE
	g.eggs[g.idx(Vector2i(4, 6))] = true
	g.hatch_t = 0.0
	g.step(ArcadeInput.new())
	var cracking: bool = g.cracking.size() == 1 and (g.cracking[0].c as Vector2i) == Vector2i(12, 12)
	_fp_steps(g, 50)
	check("frost: an egg cracks (one far from you first) and a grub comes out", cracking and g.grubs.size() == 1 and g.at(Vector2i(12, 12)) == g.EMPTY and g.eggs.size() + g.cracking.size() == 1)
	# Angry grubs.
	_fp_calm(g)
	for d in g.DIRS:
		g.cells[g.idx(Vector2i(10, 10) + d)] = g.ICE
	var boxed := _fp_grub(g, Vector2i(10, 10))
	_fp_steps(g, 120)
	var stayed: bool = g.cell_of(boxed.p) == Vector2i(10, 10)
	g.level_t = 99.0
	_fp_steps(g, 240)
	var chewed := 0
	for d in g.DIRS:
		if g.at(Vector2i(10, 10) + d) == g.EMPTY:
			chewed += 1
	check("frost: after a while grubs get angry and chew through ice", stayed and chewed >= 1 and g.angry(boxed))
	# Getting caught.
	_fp_calm(g)
	_fp_near(g)
	_fp_steps(g, 15)
	var caught: bool = g.lives == 2 and g.state == "dead"
	_fp_steps(g, 100)
	check("frost: an awake grub costs a life; you start again on the start cell, flashing", caught and g.state == "play" and g.me == Vector2(6, 6) and g.inv > 1.0)
	# Clearing a maze.
	_fp_calm(g)
	g.eggs.clear()
	g.cells[g.idx(Vector2i(14, 12))] = g.EMPTY
	var spd: float = g.grub_speed()
	var n1: int = g.grubs_total()
	sc0 = g.score
	g.level_t = 10.0
	g.step(ArcadeInput.new())
	var bonus: bool = g.state == "clear" and g.score - sc0 == 5000
	_fp_steps(g, 160)
	check("frost: the last grub gone clears the maze (a quick clear: 5,000); the next is harder", bonus and g.level == 2 and g.state == "play" and g.grub_speed() > spd and g.grubs_total() == n1 + 1 and g.eggs.size() == n1 + 1)
	# Lives.
	_fp_calm(g)
	g.score = 29900
	g.next_extra = 30000
	g.cells[g.idx(Vector2i(7, 6))] = g.ICE
	g.cells[g.idx(Vector2i(8, 6))] = g.ICE
	g.eggs[g.idx(Vector2i(7, 6))] = true
	var lv: int = g.lives
	_fp_push(g, Vector2i(1, 0))
	check("frost: 30,000: an extra life", g.lives == lv + 1 and g.next_extra == 60000)
	_fp_calm(g)
	g.lives = 1
	_fp_near(g)
	_fp_steps(g, 130)
	check("frost: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("frost_push")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 120 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("frost: bot clears the first maze", g2.level >= 2 and g2.crushed >= 3, "maze %d lives %d crushed %d" % [g2.level, g2.lives, g2.crushed])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("frost_push")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("frost: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- Cosmic Cantina
## Empty bars, you at the tap of the top bar, one alien still to come
## (held back) so the round doesn't end.
func _cn_calm(g: ArcadeGame) -> void:
	g._clear_bars()
	g.shards.clear()
	g.to_come = 1
	g.spawn_t = 999.0
	g.state = "play"
	g.level = 1


func _cn_steps(g: ArcadeGame, n: int, inp: ArcadeInput = null) -> void:
	for k in n:
		g.step(inp if inp != null else ArcadeInput.new())


func _cn_alien(g: ArcadeGame, b: int, x: float, kind := "blorb", st := "walk") -> Dictionary:
	var p := {"bar": b, "x": x, "k": kind, "st": st, "t": 99.0, "ph": 0.7, "to": 0.0}
	g.patrons.append(p)
	return p


func _cn_pour(g: ArcadeGame) -> void:
	var inp := ArcadeInput.new()
	inp.a = true
	inp.a_just = true
	g.step(inp)


func _cn_hop(g: ArcadeGame, dy: int) -> void:
	var inp := ArcadeInput.new()
	inp.turn = Vector2i(0, dy)
	g.step(inp)


func game_cosmic_cantina() -> void:
	var g: ArcadeGame = ArcadeCatalog.make("cosmic_cantina")
	g.setup(3, false)
	check("cantina: round 1, 3 lives, 8 aliens to come; you at the tap of the top bar", g.level == 1 and g.lives == 3 and g.to_come == 8 and g.bar == 0 and g.me_x == g.TAP_X and g.patrons.is_empty())
	_cn_steps(g, 90)
	check("cantina: aliens come in through the airlocks at the far end", g.patrons.size() >= 1 and float(g.patrons[0].x) > 250.0 and g.to_come <= 7)
	# Moving.
	_cn_calm(g)
	_cn_hop(g, 1)
	var down: bool = g.bar == 1
	_cn_hop(g, -1)
	_cn_hop(g, -1)
	check("cantina: up and down hop between bars (round from the top to the bottom)", down and g.bar == 3)
	_cn_calm(g)
	var inp := ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_cn_steps(g, 30, inp)
	var walked: bool = absf(g.me_x - (g.TAP_X + 55.0)) < 0.5
	_cn_pour(g)
	check("cantina: you walk along a bar; FIZZ away from the tap takes you back to it (no drink)", walked and g.me_x == g.TAP_X and g.pour_t == 0.0 and g.drinks.is_empty())
	# Pouring and serving.
	_cn_calm(g)
	var al := _cn_alien(g, 0, 200.0)
	_cn_pour(g)
	var pouring: bool = g.pour_t > 0.0 and g.drinks.is_empty()
	_cn_hop(g, 1)
	var stuck: bool = g.bar == 0
	_cn_steps(g, 14)
	var slid: bool = g.drinks.size() == 1 and int(g.drinks[0].bar) == 0
	var sc0: int = g.score
	_cn_steps(g, 60)
	check("cantina: FIZZ pours (you can't move meanwhile), then the drink slides down the bar", pouring and stuck and slid)
	check("cantina: the alien catches it (50) and is pushed back", g.drinks.is_empty() and String(al.st) in ["back", "drink"] and g.score - sc0 == 50 and float(al.x) > 190.0)
	_cn_steps(g, 120)
	var e_ok: bool = g.empties.size() == 1 and String(al.st) == "walk"
	sc0 = g.score
	_cn_steps(g, 300)
	check("cantina: it drinks, slides the empty back and you catch it at the tap (100)", e_ok and g.empties.is_empty() and g.score - sc0 == 100 and g.lives == 3)
	_cn_calm(g)
	_cn_alien(g, 1, 276.0, "zapper")
	g.bar = 1
	sc0 = g.score
	_cn_pour(g)
	_cn_steps(g, 160)
	check("cantina: one pushed out of the airlock is served (50 + 200 for a Zapper)", g.patrons.is_empty() and g.served == 1 and g.score - sc0 == 250 and g.empties.is_empty())
	_cn_calm(g)
	var busy := _cn_alien(g, 0, 120.0, "blorb", "drink")
	var thirsty := _cn_alien(g, 0, 220.0)
	_cn_pour(g)
	_cn_steps(g, 100)
	check("cantina: an alien busy drinking lets a drink pass to the one behind", String(busy.st) == "drink" and String(thirsty.st) in ["back", "drink"])
	# Losing a life.
	_cn_calm(g)
	g.empties.append({"bar": 2, "x": 100.0})
	_cn_steps(g, 70)
	var smash1: bool = g.lives == 2 and g.state == "oops" and g.why == "empty"
	_cn_calm(g)
	g.drinks.append({"bar": 2, "x": 280.0})
	_cn_steps(g, 20)
	var smash2: bool = g.lives == 1 and g.why == "drink"
	check("cantina: an empty nobody catches, or a drink nobody catches, smashes: a life", smash1 and smash2)
	_cn_calm(g)
	g.lives = 3
	_cn_alien(g, 3, g.GRAB_X + 1.0)
	_cn_alien(g, 1, 200.0)
	g.to_come = 2
	_cn_steps(g, 30)
	var grabbed: bool = g.lives == 2 and g.why == "grab" and g.state == "oops"
	_cn_steps(g, 130)
	check("cantina: an alien reaching your end grabs you: a life; then the bars are cleared and they come back later", grabbed and g.state == "play" and g.patrons.is_empty() and g.to_come == 4)
	# Tips and the band.
	_cn_calm(g)
	g.tips.append({"bar": 0, "x": 100.0, "t": 6.0})
	var dancer := _cn_alien(g, 2, 200.0)
	sc0 = g.score
	inp = ArcadeInput.new()
	inp.dir = Vector2(1, 0)
	_cn_steps(g, 40, inp)
	var x0: float = float(dancer.x)
	_cn_steps(g, 120)
	check("cantina: pick up a tip (1,000) and the band plays: nobody comes on for a while", g.score - sc0 == 1000 and g.tips.is_empty() and g.band_t > 0.0 and float(dancer.x) == x0)
	# Rounds.
	_cn_calm(g)
	g.to_come = 0
	var spd: float = g.walk_speed()
	sc0 = g.score
	g.step(ArcadeInput.new())
	var clear: bool = g.state == "clear" and g.score - sc0 == 1000
	_cn_steps(g, 160)
	check("cantina: the last alien served clears the round (1,000); the next has more, faster aliens", clear and g.level == 2 and g.state == "play" and g.to_come == 11 and g.walk_speed() > spd)
	g.level = 1
	var k1: Array = g.kinds_now()
	g.level = 4
	check("cantina: new kinds of alien join in rounds 2 to 4", k1 == ["blorb"] and g.kinds_now().size() == 4)
	# Lives.
	_cn_calm(g)
	g.score = 24990
	g.next_extra = 25000
	var lv: int = g.lives
	g.tips.append({"bar": 0, "x": g.TAP_X, "t": 6.0})
	g.step(ArcadeInput.new())
	check("cantina: 25,000: an extra life", g.lives == lv + 1 and g.next_extra == 50000)
	_cn_calm(g)
	g.lives = 1
	_cn_alien(g, 0, g.GRAB_X + 1.0)
	_cn_steps(g, 160)
	check("cantina: the last life lost ends the game", g.over)
	g.free()
	# Scripted play-through.
	var g2: ArcadeGame = ArcadeCatalog.make("cosmic_cantina")
	g2.setup(4, false)
	var bi := ArcadeInput.new()
	while g2.steps < 60 * 90 and not g2.over and g2.level < 2:
		bi.clear()
		g2.bot(bi)
		g2.step(bi)
	check("cantina: bot serves the whole first round", g2.level >= 2 and g2.served >= 8, "round %d lives %d served %d" % [g2.level, g2.lives, g2.served])
	g2.free()
	var heard := [0]
	var g3: ArcadeGame = ArcadeCatalog.make("cosmic_cantina")
	g3.sound.connect(func(_n: String, _p: float, _v: float) -> void: heard[0] += 1)
	g3.setup(9, true)
	for k in 1800:
		g3.step(ArcadeInput.new())
	check("cantina: attract mode plays itself, silently", g3.score > 0 and heard[0] == 0)
	g3.free()


# ---------------------------------------------------------------- the full-screen player
func _screen_tests() -> void:
	var id := "comet_tail"
	var d := ArcadeCatalog.get_def(id)
	Save.data["arcade"] = {}
	# A phone-sized landscape screen (headless runs have no window).
	var host := Control.new()
	host.size = Vector2(1280, 720)
	t.get_tree().root.add_child(host)
	var sc := ArcadeScreen.new()
	host.add_child(sc)
	var g := ArcadeCatalog.make(id)
	g.setup(3, false)
	sc.open(d, g)
	await t.get_tree().process_frame
	check("screen: how-to card on first play", sc.state == "howto" and sc._card != null)
	sc._close_card()
	ArcadeScores.set_flag(id, "howto_seen")
	check("screen: playing after the card", sc.state == "play")
	# Keys: Up turns the comet.
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_UP
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.get_tree().process_frame
	sc._gather()
	check("screen: Up key turns up", sc._inp.turn == Vector2i(0, -1), str(sc._inp.turn))
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await t.get_tree().process_frame
	# Touch: a swipe left turns left.
	sc.touch_mode = true
	sc._touch_down(3, Vector2(900, 400))
	sc._touch_move(3, Vector2(860, 402))
	sc._gather()
	check("screen: swipe turns", sc._inp.turn == Vector2i(-1, 0), str(sc._inp.turn))
	sc._touch_up(3)
	sc._gather()
	check("screen: a swipe is not a tap", not sc._inp.tap)
	sc._swipe_turn = Vector2i.ZERO
	sc._touch_down(5, Vector2(900, 400))
	sc._touch_move(5, Vector2(905, 403))
	sc._touch_up(5)
	sc._gather()
	check("screen: a short touch on the game is a tap", sc._inp.tap and sc._inp.turn == Vector2i.ZERO)
	sc._tap = false
	# Touch joystick on the left.
	sc._touch_down(4, Vector2(150, 500))
	sc._touch_move(4, Vector2(150, 430))
	sc._gather()
	check("screen: joystick up", sc._inp.dir4 == Vector2i(0, -1), str(sc._inp.dir))
	sc._touch_up(4)
	# Pause hands the game back.
	var got := [null]
	sc.paused.connect(func(pg: ArcadeGame) -> void: got[0] = pg)
	sc.pause_game()
	check("screen: pause hands the game back", got[0] == g)
	sc.queue_free()
	g.queue_free()
	# Quit needs two taps, then records the score once.
	var sc2 := ArcadeScreen.new()
	host.add_child(sc2)
	var g2 := ArcadeCatalog.make(id)
	g2.setup(4, false)
	sc2.open(d, g2)
	var closed := [false]
	sc2.closed.connect(func(_s: int) -> void: closed[0] = true)
	g2.score = 55
	sc2._quit_pressed()
	check("screen: first quit tap asks again", not closed[0] and sc2._quit_armed > 0.0)
	sc2._quit_pressed()
	check("screen: second tap quits", closed[0])
	check("screen: quitting records the score", ArcadeScores.best(id) == 55 and ArcadeScores.plays(id) == 1)
	# Autoplay to game over: the game-over card, then play again.
	var sc3 := ArcadeScreen.new()
	host.add_child(sc3)
	var g3 := ArcadeCatalog.make(id)
	g3.setup(9, false)
	sc3.open(d, g3)
	sc3.autoplay = true
	var f := 0
	while not g3.over and f < 6000:
		var inp := ArcadeInput.new()
		g3.bot(inp)
		g3.step(inp)
		f += 1
	if not g3.over:
		g3.game_over()
	await t.get_tree().process_frame
	check("screen: game over state", sc3.state == "over")
	for k in 70:
		await t.get_tree().process_frame
	check("screen: game-over card", sc3._card != null)
	check("screen: score recorded once", ArcadeScores.plays(id) == 2, str(ArcadeScores.plays(id)))
	sc3.play_again()
	check("screen: play again", sc3.state == "play" and not g3.over and g3.score == 0)
	host.queue_free()
	await t.get_tree().process_frame
	Save.data["arcade"] = {}


func _menu_buttons() -> void:
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	t.get_tree().root.add_child(menu)
	await t.get_tree().process_frame
	menu.show_screen("home")
	await t.get_tree().process_frame
	check("home has Visit the Arcade", menu.find_child("VisitArcade", true, false) != null)
	menu.queue_free()
	await t.get_tree().process_frame


# ---------------------------------------------------------------- the walk-in path
func _walk_in_path() -> void:
	Save.data["arcade"] = {}
	ArcadeScores.set_flag("comet_tail", "howto_seen")
	Game.go_arcade()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var hall := t.get_tree().current_scene as ArcadeHall
	check("walk: the arcade scene loads", hall != null)
	if hall == null:
		return
	check("walk: starts with the landing", hall.state == "intro")
	check("walk: pilot in the craft", hall.pilot.get_parent() != hall)
	# Let the landing, cockpit view and climb-out play through.
	var saw_cockpit := false
	var f := 0
	while hall.state == "intro" and f < 900:
		await t.get_tree().process_frame
		if hall.saucer.cockpit and hall.saucer.cockpit.visible:
			saw_cockpit = true
		f += 1
	check("walk: intro hands over", hall.state == "walk", "frames %d" % f)
	check("walk: saw the HD cockpit", saw_cockpit)
	check("walk: pilot climbed out on legs", hall.pilot.get_parent() == hall and hall._legs != null)
	check("walk: canopy opened", hall.saucer.canopy == null or hall.saucer.canopy.transform.origin.y > hall._canopy_rest.origin.y + 0.5)
	check("walk: first person (pilot hidden)", not hall.pilot.visible)
	check("walk: standing by the craft", hall.player.global_position.distance_to(hall.walk_start) < 0.1)
	var cab: ArcadeCabinet = hall.cabinets[0]
	# Walk in: to the doors, through them, along the aisle, to the cabinet.
	var sp := cab.stand_point()
	var ok := await _walk(hall, [Vector3(0, 0, 3.0), Vector3(0, 0, -2.5), Vector3(sp.x * 0.5, 0, sp.z), sp])
	check("walk: reached the cabinet", ok, str(hall.player.global_position))
	check("walk: doors opened on the way", hall.walked > 10.0)
	# Face it and play.
	var to := cab.screen_center() - (hall.player.global_position + Vector3(0, ArcadeHall.EYE, 0))
	hall.yaw = atan2(-to.x, -to.z)
	hall.pitch = 0.0
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	check("walk: cabinet in focus", hall.focus_cab == cab)
	check("walk: prompt shows Play", hall._prompt.visible and hall._prompt.text.contains("Play"))
	hall.interact()
	await t.get_tree().process_frame
	check("walk: playing", hall.state == "play" and hall.screen != null)
	var g := hall.screen.game
	hall.screen.autoplay = true
	for k in 120:
		await t.get_tree().process_frame
	check("walk: the game runs", g.steps > 60, str(g.steps))
	# Pause: back in front of the cabinet, the game parked on its screen.
	hall.screen.pause_game()
	await t.get_tree().process_frame
	check("walk: pause returns to the cabinet", hall.state == "walk" and cab.held == g)
	check("walk: still facing it", hall.focus_cab == cab or (await _refocus(hall)) == cab)
	check("walk: prompt shows Resume", hall._prompt.text.contains("Resume"))
	var frozen := g.steps
	for k in 30:
		await t.get_tree().process_frame
	check("walk: paused game stays frozen", g.steps == frozen)
	hall.interact()
	await t.get_tree().process_frame
	check("walk: resume continues the same game", hall.state == "play" and hall.screen.game == g and cab.held == null)
	# Quit: the score counts, back in the hall.
	hall.screen.quit_game()
	await t.get_tree().process_frame
	check("walk: quit returns to the hall", hall.state == "walk" and hall.screen == null)
	check("walk: the game counted", ArcadeScores.plays("comet_tail") == 1)
	# Walk back out to the saucer and fly home.
	ok = await _walk(hall, [Vector3(sp.x * 0.5, 0, sp.z), Vector3(0, 0, -2.5), Vector3(0, 0, 3.0), hall.walk_start])
	check("walk: back at the saucer", ok, str(hall.player.global_position))
	hall.yaw = 0.0
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	check("walk: saucer offers Fly home", hall.at_saucer and hall._prompt.text.contains("Fly home"))
	hall.interact()
	for k in 4:
		await t.get_tree().process_frame
	check("walk: home screen after flying home", t.get_tree().current_scene != null and t.get_tree().current_scene.scene_file_path == "res://scenes/main.tscn")
	Save.data["arcade"] = {}


func _refocus(hall: ArcadeHall) -> ArcadeCabinet:
	await t.get_tree().process_frame
	return hall.focus_cab


## Steer the walker through the waypoints (as a player would: face, walk).
func _walk(hall: ArcadeHall, points: Array) -> bool:
	for p: Vector3 in points:
		var f := 0
		while f < 900:
			var here := hall.player.global_position
			var d := Vector2(p.x - here.x, p.z - here.z)
			if d.length() < 0.25:
				break
			hall.yaw = atan2(-d.x, -d.y)
			hall.debug_move = Vector2(0, clampf(d.length() / 0.6, 0.3, 1.0))
			await t.get_tree().physics_frame
			f += 1
		hall.debug_move = Vector2.ZERO
		if f >= 900:
			return false
	return true

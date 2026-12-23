extends ArcadeGame
## Cosmic Cantina (bar serving style). You keep the bar at a space-port
## cantina: four bars, thirsty aliens coming in through the airlocks at
## the far ends. FIZZ pours a fizzy drink and slides it down the bar;
## a drink pushes an alien back (out of the airlock if it's close), then
## the empty comes sliding back and must be caught. A drink nobody
## catches, an empty nobody catches or an alien reaching your end costs a
## life. The barkeep, the aliens and the cantina are this game's own.

const VW := 320.0
const VH := 240.0
const BARS := 4
const BAR_Y := [72.0, 116.0, 160.0, 204.0]    # counter tops
const TAP_X := 46.0                           # where you pour
const END_X := 298.0                          # the airlock end
const GRAB_X := TAP_X + 16.0                  # an alien this far down grabs you
const DRINK_SPEED := 150.0
const POUR := 0.22
const WALK := 110.0
const PUSH_SPEED := 130.0
const TIP_SECS := 6.0
const BAND_SECS := 4.0
const EXTRA_AT := 25000
## name: [speed factor, push back px, drink secs, points out the door]
const KINDS := {
	"blorb": [1.0, 70.0, 1.4, 100],
	"trieye": [1.25, 56.0, 1.1, 150],
	"zapper": [1.6, 46.0, 0.9, 200],
	"grump": [0.8, 30.0, 1.8, 300],
}

var bar := 0                        # which bar you're at
var me_x := TAP_X
var pour_t := 0.0
var hop_t := 0.0
var hop_from := 0
var patrons: Array = []             # {bar, x, k, st: walk/back/drink, t, ph, to}
var drinks: Array = []              # {bar, x}
var empties: Array = []             # {bar, x}
var tips: Array = []                # {bar, x, t}
var shards: Array = []
var to_come := 0                    # aliens still to come in this round
var spawn_t := 0.0
var band_t := 0.0
var state := "play"                 # play / oops / clear
var state_t := 0.0
var why := ""
var oops_at := Vector2.ZERO
var served := 0
var next_extra := EXTRA_AT
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "ROUND %d" % level]


func over_line() -> String:
	return "round %d  ·  %d aliens served" % [level, served]


# ---------------------------------------------------------------- difficulty
func round_size() -> int:
	return mini(5 + 3 * level, 30)


func walk_speed() -> float:
	return minf(9.0 + 2.2 * float(level - 1), 28.0)


func spawn_gap() -> float:
	return maxf(4.0 - 0.45 * float(level - 1), 1.2)


func empty_speed() -> float:
	return minf(60.0 + 6.0 * float(level - 1), 100.0)


func kinds_now() -> Array:
	var out: Array = ["blorb"]
	if level >= 2:
		out.append("trieye")
	if level >= 3:
		out.append("zapper")
	if level >= 4:
		out.append("grump")
	return out


func bar_y(b: int) -> float:
	return float(BAR_Y[b])


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	served = 0
	next_extra = EXTRA_AT
	if art == null:
		art = CantinaArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_round()


func _new_round() -> void:
	to_come = round_size()
	_clear_bars()
	spawn_t = 1.0
	state = "play"


func _clear_bars() -> void:
	patrons.clear()
	drinks.clear()
	empties.clear()
	tips.clear()
	bar = 0
	me_x = TAP_X
	pour_t = 0.0
	hop_t = 0.0
	band_t = 0.0


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_shards(dt)
	hop_t = maxf(hop_t - dt, 0.0)
	match state:
		"oops":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				# Everyone still on a bar comes back later in the round.
				to_come += patrons.size()
				_clear_bars()
				spawn_t = 1.0
				state = "play"
			return
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_round()
			return
	band_t = maxf(band_t - dt, 0.0)
	_control(dt, inp)
	_spawn(dt)
	_move_patrons(dt)
	if state != "play":
		return
	_move_drinks(dt)
	if state != "play":
		return
	_move_empties(dt)
	if state != "play":
		return
	_tips(dt)
	_check_extra()
	if to_come == 0 and patrons.is_empty() and drinks.is_empty() and empties.is_empty():
		_clear_round()


func _control(dt: float, inp: ArcadeInput) -> void:
	if pour_t > 0.0:
		pour_t -= dt
		if pour_t <= 0.0:
			drinks.append({"bar": bar, "x": TAP_X + 10.0})
			sfx("launch", 1.7, -8.0)
		return
	var turn := inp.turn
	if turn.y != 0:
		hop_from = bar
		bar = posmod(bar + turn.y, BARS)
		me_x = TAP_X
		hop_t = 0.12
		sfx("move", 1.2, -12.0)
		return
	if inp.dir.x != 0.0 and absf(inp.dir.x) >= absf(inp.dir.y):
		me_x = clampf(me_x + signf(inp.dir.x) * WALK * dt, TAP_X, END_X - 40.0)
	if inp.a_just or inp.tap:
		if me_x > TAP_X + 1.0:
			me_x = TAP_X
			hop_from = bar
			hop_t = 0.12
		else:
			pour_t = POUR
			sfx("blip", 1.6, -8.0)


func _spawn(dt: float) -> void:
	if to_come <= 0:
		return
	spawn_t -= dt
	if spawn_t > 0.0:
		return
	var open: Array = []
	for b in BARS:
		var clear := true
		for p in patrons:
			if int(p.bar) == b and float(p.x) > END_X - 30.0:
				clear = false
		if clear:
			open.append(b)
	if open.is_empty():
		spawn_t = 0.3
		return
	var b2: int = open[rng.randi_range(0, open.size() - 1)]
	var ks := kinds_now()
	var k: String = ks[rng.randi_range(0, ks.size() - 1)]
	patrons.append({"bar": b2, "x": END_X - 6.0, "k": k, "st": "walk", "t": 0.0, "ph": rng.randf(), "to": 0.0})
	to_come -= 1
	sfx("door", 1.0, -10.0)
	# The first few come in quickly.
	var first := round_size() - to_come <= 3
	spawn_t = (1.2 if first else spawn_gap()) * rng.randf_range(0.75, 1.25)


func patron_speed(p: Dictionary) -> float:
	return walk_speed() * float(KINDS[String(p.k)][0])


func _move_patrons(dt: float) -> void:
	for p in patrons:
		match String(p.st):
			"walk":
				if band_t > 0.0:
					continue
				# They come on in shuffles: move for 60 % of each 1.2 s, wait for the rest.
				p.ph = fmod(float(p.ph) + dt / 1.2, 1.0)
				if float(p.ph) < 0.6:
					p.x = float(p.x) - patron_speed(p) / 0.6 * dt
				if float(p.x) <= GRAB_X:
					_oops("grab", Vector2(TAP_X, bar_y(int(p.bar)) - 10.0))
					return
			"back":
				p.x = float(p.x) + PUSH_SPEED * dt
				if float(p.x) >= END_X:
					p.gone = true
					var pts: int = KINDS[String(p.k)][3]
					add_score(pts, Vector2(END_X - 16.0, bar_y(int(p.bar)) - 24.0), GOLD)
					served += 1
					sfx("door", 1.4, -6.0)
				elif float(p.x) >= float(p.to):
					p.st = "drink"
					p.t = float(KINDS[String(p.k)][2])
			"drink":
				p.t = float(p.t) - dt
				if float(p.t) <= 0.0:
					empties.append({"bar": p.bar, "x": float(p.x) - 8.0})
					p.st = "walk"
					p.ph = 0.6
	patrons = patrons.filter(func(p: Dictionary) -> bool: return not bool(p.get("gone", false)))


func _move_drinks(dt: float) -> void:
	for d in drinks:
		d.x = float(d.x) + DRINK_SPEED * dt
		# The first alien on the bar that's ready for a drink catches it.
		var who: Dictionary = {}
		for p in patrons:
			if int(p.bar) == int(d.bar) and String(p.st) == "walk" and float(d.x) >= float(p.x) - 9.0 and float(d.x) <= float(p.x) + 4.0:
				if who.is_empty() or float(p.x) < float(who.x):
					who = p
		if not who.is_empty():
			d.gone = true
			who.st = "back"
			who.to = float(who.x) + float(KINDS[String(who.k)][1])
			add_score(50, Vector2(float(who.x), bar_y(int(who.bar)) - 30.0), CYAN)
			sfx("pop", 1.2, -6.0)
			if rng.randf() < 0.12:
				tips.append({"bar": who.bar, "x": float(who.x) - 4.0, "t": TIP_SECS})
		elif float(d.x) > END_X:
			_oops("drink", Vector2(END_X, bar_y(int(d.bar)) - 4.0))
			return
	drinks = drinks.filter(func(d: Dictionary) -> bool: return not bool(d.get("gone", false)))


func _move_empties(dt: float) -> void:
	for e in empties:
		e.x = float(e.x) - empty_speed() * dt
		if int(e.bar) == bar and pour_t <= 0.0 and float(e.x) <= me_x + 8.0:
			e.gone = true
			add_score(100, Vector2(me_x + 10.0, bar_y(bar) - 16.0), GREEN)
			sfx("bounce", 1.5, -6.0)
		elif float(e.x) < TAP_X - 8.0:
			_oops("empty", Vector2(TAP_X - 10.0, bar_y(int(e.bar)) + 10.0))
			return
	empties = empties.filter(func(e: Dictionary) -> bool: return not bool(e.get("gone", false)))


func _tips(dt: float) -> void:
	for tp in tips:
		tp.t = float(tp.t) - dt
		if int(tp.bar) == bar and absf(float(tp.x) - me_x) < 9.0:
			tp.t = 0.0
			add_score(1000, Vector2(float(tp.x), bar_y(bar) - 20.0), GOLD)
			band_t = BAND_SECS
			popup("THE BAND PLAYS!", Vector2(VW * 0.5, 40), PINK, 1.6)
			sfx("bonus")
	tips = tips.filter(func(tp: Dictionary) -> bool: return float(tp.t) > 0.0)


func _oops(reason: String, at_pos: Vector2) -> void:
	why = reason
	oops_at = at_pos
	lives -= 1
	state = "oops"
	state_t = 2.0
	if reason == "grab":
		sfx("die")
		popup("GRABBED!", Vector2(VW * 0.5, 40), RED, 1.6)
	else:
		sfx("hit", 0.7, -2.0)
		sfx("die")
		popup("SMASH!", Vector2(VW * 0.5, 40), RED, 1.6)
		_spark(at_pos, Color(0.6, 0.95, 1.0), 12)
	if not reduced:
		shake(2.0, 0.3)


func _clear_round() -> void:
	state = "clear"
	state_t = 2.5
	add_score(1000 + 250 * (level - 1), Vector2(VW * 0.5, 120), GREEN)
	popup("ROUND CLEAR", Vector2(VW * 0.5, 96), GOLD, 2.0)
	sfx("level")


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 60), GREEN, 1.5)


func _spark(p: Vector2, c: Color, n: int) -> void:
	if reduced:
		n = mini(n, 4)
	for k in n:
		shards.append({"p": p, "v": Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-90.0, -20.0)), "life": rng.randf_range(0.5, 0.9), "c": c})


func _move_shards(dt: float) -> void:
	for s in shards:
		s.v = (s.v as Vector2) + Vector2(0, 220.0) * dt
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.life = float(s.life) - dt
	shards = shards.filter(func(s: Dictionary) -> bool: return float(s.life) > 0.0)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Every 0.12 to 0.22 s it looks at the bars: an empty that will reach
## the tap end soon comes first, then the alien nearest its end that no
## drink is already heading for. It collects a tip when nothing is close.
## Now and then it overlooks one thing.
const LAPSE := 0.1
var _think := 0.0
var _goal := 0
var _act := ""
var _tip_x := 0.0


func bot(inp: ArcadeInput) -> void:
	if state != "play":
		return
	_think -= STEP
	if _think <= 0.0:
		_think = rng.randf_range(0.12, 0.22)
		_plan()
	if pour_t > 0.0 or _act == "":
		return
	if _goal != bar:
		var up := posmod(bar - _goal, BARS)
		var down := posmod(_goal - bar, BARS)
		inp.turn = Vector2i(0, -1) if up <= down else Vector2i(0, 1)
		return
	match _act:
		"pour":
			inp.a = true
			inp.a_just = true
			if me_x <= TAP_X + 1.0:
				_act = ""
		"tip":
			if absf(_tip_x - me_x) > 2.0:
				inp.dir = Vector2(signf(_tip_x - me_x), 0)
			else:
				_act = ""
		"wait":
			if me_x > TAP_X + 1.0:
				inp.a_just = true


## How soon each bar needs you.
func _plan() -> void:
	_act = ""
	var skip := rng.randi_range(0, 9) if rng.randf() < LAPSE else -1
	var es := empty_speed()
	var e_bar := -1
	var e_eta := 999.0
	var i := 0
	for e in empties:
		i += 1
		if i == skip:
			continue
		var eta := (float(e.x) - (me_x if int(e.bar) == bar else TAP_X) - 8.0) / es
		if eta < e_eta:
			e_eta = eta
			e_bar = int(e.bar)
	var p_bar := -1
	var p_eta := 999.0
	for b in BARS:
		var walkers: Array = []
		for p in patrons:
			if int(p.bar) == b and String(p.st) == "walk":
				walkers.append(float(p.x))
		walkers.sort()
		var nd := 0
		for d in drinks:
			if int(d.bar) == b:
				nd += 1
		if pour_t > 0.0 and b == bar:
			nd += 1
		if walkers.size() > nd:
			i += 1
			if i == skip:
				continue
			var eta2 := (float(walkers[nd]) - GRAB_X) / (walk_speed() * 1.6)
			if eta2 < p_eta:
				p_eta = eta2
				p_bar = b
	if e_bar >= 0 and e_eta < 0.7:
		_goal = e_bar
		_act = "wait"
	elif p_bar >= 0:
		_goal = p_bar
		_act = "pour"
	elif e_bar >= 0:
		_goal = e_bar
		_act = "wait"
	# A tip, when nothing's close.
	for tp in tips:
		var go := (float(tp.x) - TAP_X) / WALK + 0.6
		if go < minf(e_eta, p_eta) and go < float(tp.t):
			_goal = int(tp.bar)
			_act = "tip"
			_tip_x = float(tp.x)
			break


# ---------------------------------------------------------------- drawing
class CantinaArt extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.05, 0.03, 0.1))
		# The big window onto space behind the bars.
		var win := Rect2(50, 22, 246, 200)
		draw_rect(win, Color(0.01, 0.02, 0.06))
		var r := RandomNumberGenerator.new()
		r.seed = 3030
		for k in 140:
			var p := win.position + Vector2(r.randf() * win.size.x, r.randf() * win.size.y)
			draw_rect(Rect2(p, Vector2.ONE), Color(1, 1, 1, 0.25 + r.randf() * 0.6))
		for k in 60:
			var q := Vector2(70.0 + float(k) * 3.2, 70.0 + sin(float(k) * 0.21) * 22.0 + float(k % 5) * 3.0)
			var nc := Color(0.65, 0.3, 0.85, 0.035) if k % 3 != 0 else Color(0.3, 0.45, 0.95, 0.03)
			draw_circle(q, 14.0 + 7.0 * sin(float(k) * 0.37), nc)
		for k in 40:
			var q2 := Vector2(150.0 + float(k) * 3.0, 170.0 + cos(float(k) * 0.25) * 14.0)
			draw_circle(q2, 10.0 + 5.0 * sin(float(k) * 0.5), Color(0.2, 0.7, 0.8, 0.03))
		var pc := Vector2(252, 52)
		draw_circle(pc, 20.0, Color(0.95, 0.55, 0.3))
		draw_circle(pc + Vector2(5, 4), 17.0, Color(0.8, 0.38, 0.22))
		draw_arc(pc, 30.0, 2.7, 6.9, 32, Color(1.0, 0.85, 0.6, 0.7), 2.0)
		draw_circle(Vector2(120, 44), 5.0, Color(0.6, 0.85, 1.0))
		draw_circle(Vector2(121, 45), 4.0, Color(0.4, 0.65, 0.95))
		for k in 5:
			var x := win.position.x + win.size.x * float(k) / 4.0
			draw_line(Vector2(x, win.position.y), Vector2(x, win.end.y), Color(0.22, 0.2, 0.32), 3.0)
		draw_rect(win, Color(0.32, 0.3, 0.45), false, 2.0)
		# Shelves of bottles behind the barkeep.
		for b in BARS:
			var y := float(BAR_Y[b])
			draw_rect(Rect2(0, y - 32.0, 26, 3), Color(0.3, 0.22, 0.4))
			for k in 4:
				var bc := [Color(0.3, 1.0, 0.6), Color(1.0, 0.4, 0.7), Color(0.4, 0.8, 1.0), Color(1.0, 0.85, 0.3)][(k + b) % 4] as Color
				draw_rect(Rect2(2.0 + float(k) * 6.0, y - 41.0, 4, 9), Color(bc, 0.8))
				draw_rect(Rect2(3.0 + float(k) * 6.0, y - 44.0, 2, 3), bc.darkened(0.3))
			# The fizz dispenser.
			draw_rect(Rect2(28, y - 26.0, 12, 22), Color(0.55, 0.6, 0.7))
			draw_rect(Rect2(30, y - 24.0, 8, 12), Color(0.2, 0.9, 0.85, 0.8))
			draw_rect(Rect2(34, y - 6.0, 8, 3), Color(0.7, 0.72, 0.8))
			# The airlock at the far end.
			var d := Rect2(END_X, y - 30.0, 20, 40)
			draw_rect(d, Color(0.22, 0.24, 0.32))
			draw_rect(d.grow(-2.0), Color(0.3, 0.33, 0.42))
			draw_circle(d.get_center() + Vector2(0, -8), 5.0, Color(0.1, 0.12, 0.2))
			draw_circle(d.get_center() + Vector2(-1, -9), 2.0, Color(0.5, 0.7, 1.0, 0.5))
			for k in 4:
				var sx := d.position.x + 2.0 + float(k) * 4.5
				draw_line(Vector2(sx, d.end.y - 6.0), Vector2(sx + 3.0, d.end.y - 2.0), Color(1.0, 0.8, 0.2), 2.0)
			draw_rect(Rect2(END_X + 4.0, y - 33.0, 12, 2), Color(1.0, 0.3, 0.3) if b % 2 == 0 else Color(0.3, 1.0, 0.5))
		draw_rect(Rect2(0, 222, VW, 18), Color(0.08, 0.06, 0.14))


const NEON := [Color(1.0, 0.35, 0.75), Color(0.3, 0.9, 1.0), Color(0.6, 1.0, 0.4), Color(1.0, 0.7, 0.25)]


func draw_game() -> void:
	for p in patrons:
		_draw_patron(p, bar_y(int(p.bar)))
	_draw_me(bar_y(bar))
	for b in BARS:
		var y := bar_y(b)
		# The counter, over everyone's legs.
		draw_rect(Rect2(TAP_X - 8.0, y, END_X - TAP_X + 8.0, 4), Color(0.62, 0.66, 0.78))
		draw_line(Vector2(TAP_X - 8.0, y), Vector2(END_X, y), Color(0.9, 0.93, 1.0), 1.0)
		draw_rect(Rect2(TAP_X - 8.0, y + 4.0, END_X - TAP_X + 8.0, 11), Color(0.16, 0.12, 0.24))
		glow_line(Vector2(TAP_X - 8.0, y + 13.0), Vector2(END_X, y + 13.0), NEON[b] as Color, 1.0)
		if b == bar and pour_t > 0.0:
			draw_circle(Vector2(38, y - 6.0), 3.0, Color(0.4, 1.0, 0.9))
		for tp in tips:
			if int(tp.bar) == b:
				_draw_tip(Vector2(float(tp.x), y - 3.0), float(tp.t))
		for e in empties:
			if int(e.bar) == b:
				_draw_glass(Vector2(float(e.x), y), false)
		for d in drinks:
			if int(d.bar) == b:
				_draw_glass(Vector2(float(d.x), y), true)
	for s in shards:
		var a := clampf(float(s.life) * 2.0, 0.0, 1.0)
		draw_rect(Rect2((s.p as Vector2) - Vector2(1, 1), Vector2(2, 2)), Color(s.c as Color, a))
	_draw_hud()


func _draw_glass(p: Vector2, full: bool) -> void:
	var r := Rect2(p + Vector2(-3, -9), Vector2(6, 9))
	if full:
		draw_rect(r, Color(0.25, 0.95, 0.85, 0.9))
		draw_rect(Rect2(r.position + Vector2(0, -2), Vector2(6, 3)), Color(0.95, 1.0, 1.0))
		var bub := 0.0 if reduced else fmod(t * 9.0 + p.x * 0.3, 6.0)
		draw_circle(p + Vector2(-1, -2.0 - bub), 0.8, Color(1, 1, 1, 0.9))
		draw_circle(p + Vector2(1.5, -5.0 + bub * 0.5), 0.6, Color(1, 1, 1, 0.8))
	else:
		draw_rect(r, Color(0.7, 0.75, 0.85, 0.35))
		draw_rect(r, Color(0.85, 0.9, 1.0), false, 1.0)
	draw_line(r.position + Vector2(6, 2), r.position + Vector2(8, 2), Color(0.85, 0.9, 1.0), 1.0)
	draw_line(r.position + Vector2(8, 2), r.position + Vector2(8, 6), Color(0.85, 0.9, 1.0), 1.0)


func _draw_tip(p: Vector2, left: float) -> void:
	if left < 1.5 and not reduced and int(t * 8.0) % 2 == 0:
		return
	draw_circle(p, 3.2, Color(1.0, 0.82, 0.25))
	draw_circle(p, 2.0, Color(1.0, 0.92, 0.5))
	var sp := 0.0 if reduced else absf(sin(t * 5.0)) * 2.0
	draw_line(p + Vector2(3, -4 - sp), p + Vector2(3, -8 - sp), WHITE, 1.0)
	draw_line(p + Vector2(1, -6 - sp), p + Vector2(5, -6 - sp), WHITE, 1.0)


## Characters are drawn 25 % larger than their numbers below, through
## these helpers (offsets and sizes from the character's base point).
const SZ := 1.25


func _c(b: Vector2, o: Vector2, r: float, col: Color) -> void:
	draw_circle(b + o * SZ, r * SZ, col)


func _r(b: Vector2, o: Vector2, sz: Vector2, col: Color) -> void:
	draw_rect(Rect2(b + o * SZ, sz * SZ), col)


func _l(b: Vector2, o1: Vector2, o2: Vector2, col: Color, w := 1.0) -> void:
	draw_line(b + o1 * SZ, b + o2 * SZ, col, w * SZ)


func _tri(b: Vector2, o1: Vector2, o2: Vector2, o3: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([b + o1 * SZ, b + o2 * SZ, b + o3 * SZ]), col)


func _draw_me(y: float) -> void:
	var bob := 0.0
	if hop_t > 0.0 and not reduced:
		bob = -6.0 * hop_t / 0.12
	var b := Vector2(me_x - 6.0, y + bob)
	var body := Color(0.6, 0.35, 0.9)
	# A purple barkeep with eye stalks, an apron and a bow tie.
	_c(b, Vector2(0, -9), 8.0, body)
	_r(b, Vector2(-5, -8), Vector2(10, 8), Color(0.95, 0.95, 1.0))
	_r(b, Vector2(-5, -8), Vector2(10, 1.2), Color(0.8, 0.8, 0.9))
	_tri(b, Vector2(-4, -16), Vector2(0, -14), Vector2(-4, -12), Color(1.0, 0.3, 0.5))
	_tri(b, Vector2(4, -16), Vector2(0, -14), Vector2(4, -12), Color(1.0, 0.3, 0.5))
	_c(b, Vector2(0, -14), 1.0, Color(1.0, 0.5, 0.65))
	for sd in [-1.0, 1.0]:
		var top := Vector2(3.0 * sd + 1.0, -21.0)
		_l(b, Vector2(2.0 * sd + 1.0, -15), top, body, 1.3)
		_c(b, top, 2.6, WHITE)
		_c(b, top + Vector2(0.9, 0.2), 1.2, INK)
	# An arm out to the tap while pouring.
	if pour_t > 0.0:
		draw_line(b + Vector2(-6, -11) * SZ, Vector2(36, y - 6.0), body, 2.0 * SZ)
	else:
		_l(b, Vector2(6, -9), Vector2(10, -5), body, 2.0)


func _draw_patron(p: Dictionary, y: float) -> void:
	var st := String(p.st)
	var x := float(p.x)
	var bob := 0.0
	if not reduced:
		if band_t > 0.0:
			bob = -absf(sin(t * 10.0 + x)) * 3.0
		elif st == "walk" and float(p.ph) < 0.6:
			bob = -absf(sin(float(p.ph) * TAU * 2.5)) * 2.0
	var b := Vector2(x, y + bob)
	var l := 3.0 if st == "back" else 0.0
	match String(p.k):
		"blorb":
			_c(b, Vector2(l, -9), 9.0, Color(0.35, 0.85, 0.35))
			_c(b, Vector2(l + 3.0, -14), 3.0, Color(0.5, 0.95, 0.5))
			_c(b, Vector2(l - 2.0, -12), 3.6, WHITE)
			_c(b, Vector2(l - 3.0, -12), 1.6, INK)
			_l(b, Vector2(l - 5.0, -5), Vector2(l + 1.0, -5), Color(0.1, 0.35, 0.1), 1.0)
		"trieye":
			_r(b, Vector2(l - 5.0, -12), Vector2(10, 12), Color(0.6, 0.4, 0.95))
			_c(b, Vector2(l, -17), 6.0, Color(0.68, 0.48, 1.0))
			for k in 3:
				var ep := Vector2(l - 3.6 + 3.3 * float(k), -18.0 - (1.4 if k == 1 else 0.0))
				_c(b, ep, 1.5, WHITE)
				_c(b, ep + Vector2(-0.5, 0), 0.75, INK)
			_l(b, Vector2(l - 2.0, -13.5), Vector2(l + 1.5, -13.5), Color(0.3, 0.15, 0.5), 1.0)
		"zapper":
			_r(b, Vector2(l - 3.0, -12), Vector2(6, 12), Color(0.95, 0.85, 0.25))
			_c(b, Vector2(l, -16), 5.0, Color(1.0, 0.92, 0.35))
			_c(b, Vector2(l - 2.0, -16.5), 1.4, INK)
			for sd in [-1.0, 1.0]:
				var tip := Vector2(l + 4.0 * sd, -24)
				_l(b, Vector2(l + 2.0 * sd, -20), tip, Color(0.9, 0.8, 0.3), 1.0)
				var on := reduced or int(t * 12.0 + x) % 3 != 0
				_c(b, tip, 1.5, Color(0.5, 1.0, 1.0) if on else WHITE)
		"grump":
			_c(b, Vector2(l, -10), 10.5, Color(0.9, 0.3, 0.25))
			_tri(b, Vector2(l - 7.0, -17), Vector2(l - 10.0, -24), Vector2(l - 3.5, -19), Color(0.95, 0.9, 0.75))
			_tri(b, Vector2(l + 7.0, -17), Vector2(l + 10.0, -24), Vector2(l + 3.5, -19), Color(0.95, 0.9, 0.75))
			_c(b, Vector2(l - 4.0, -12), 1.8, WHITE)
			_c(b, Vector2(l + 2.0, -12), 1.8, WHITE)
			_c(b, Vector2(l - 4.5, -12), 0.9, INK)
			_c(b, Vector2(l + 1.5, -12), 0.9, INK)
			_l(b, Vector2(l - 7.0, -16), Vector2(l - 2.0, -14), INK, 1.0)
			_l(b, Vector2(l + 5.0, -16), Vector2(l, -14), INK, 1.0)
			draw_arc(b + Vector2(l - 1.0, -4) * SZ, 3.0 * SZ, PI + 0.3, TAU - 0.3, 8, INK, 1.2)
	# A drink in hand while pushed back or drinking.
	if st == "back" or st == "drink":
		var gp := Vector2(l - 11.0, -8.0 if st == "back" else -13.0)
		_r(b, gp, Vector2(5, 7), Color(0.25, 0.95, 0.85, 0.9 if st == "back" else 0.5))
		draw_rect(Rect2(b + gp * SZ, Vector2(5, 7) * SZ), Color(0.85, 0.9, 1.0), false, 1.0)
	if band_t > 0.0 and not reduced:
		var nt := fmod(t * 1.5 + x * 0.01, 1.0)
		var np := b + Vector2(8, -24.0 - 8.0 * nt) * SZ
		draw_circle(np, 1.8, Color(PINK, 1.0 - nt))
		draw_line(np + Vector2(1.6, 0), np + Vector2(1.6, -6), Color(PINK, 1.0 - nt), 1.0)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(8, 15), 11, CYAN)
	for k in mini(lives, 5):
		var lp := Vector2(118.0 + 13.0 * float(k), 10)
		draw_circle(lp, 4.5, Color(0.6, 0.35, 0.9))
		draw_rect(Rect2(lp + Vector2(-3, 0), Vector2(6, 4)), Color(0.95, 0.95, 1.0))
	var left := to_come + patrons.size()
	text("ALIENS %d" % left, Vector2(250, 15), 8, Color(0.6, 1.0, 0.5), 1.0, false)
	text("R%d" % level, Vector2(VW - 6.0, 15), 8, WHITE, 1.0, false)

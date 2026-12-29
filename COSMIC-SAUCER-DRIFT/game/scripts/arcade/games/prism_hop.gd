extends ArcadeGame
## Prism Hop (pyramid hopper style). Hop diagonally across a pyramid of cubes,
## turning every top to the target colour. Red Bouncers roll down from the
## top, a violet egg hatches into the Springer that chases you, a Frost orb
## stops everything for a moment and a Smudge undoes your work. Lift discs
## at the sides carry you to the top, and a Springer that follows you off the
## edge falls. Bip, the enemies, the boards and the look are this game's own.

const VW := 320.0
const VH := 240.0
const ROWS := 7
const CW := 32.0                  # cube width
const RH := 24.0                  # one row down
const TOP_Y := 52.0               # the top cube's top face centre
const HOP_T := 0.26
const RIDE_T := 1.5
const CK := 1.35                  # drawing size of Bip and the others
const EXTRA_AT := 12000
const STEP_PTS := 25
const LURE_PTS := 500
const FROST_PTS := 100
const SMUDGE_PTS := 300
const DISC_LEFT_PTS := 50
## up-left, up-right, down-left, down-right as (row, column) steps.
const MOVES := [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, 1)]
## start, middle, target, left face, right face, then the board's name.
const PALETTES := [
	[Color(0.25, 0.35, 0.9), Color(0.95, 0.5, 0.2), Color(1.0, 0.86, 0.3), Color(0.16, 0.1, 0.3), Color(0.3, 0.2, 0.5)],
	[Color(0.85, 0.25, 0.45), Color(0.5, 0.3, 0.95), Color(0.35, 1.0, 0.75), Color(0.08, 0.16, 0.24), Color(0.14, 0.3, 0.4)],
	[Color(0.2, 0.7, 0.4), Color(0.3, 0.6, 1.0), Color(1.0, 0.45, 0.85), Color(0.25, 0.12, 0.08), Color(0.45, 0.25, 0.15)],
	[Color(0.95, 0.75, 0.2), Color(0.95, 0.3, 0.25), Color(0.4, 0.9, 1.0), Color(0.12, 0.12, 0.16), Color(0.25, 0.25, 0.32)],
	[Color(0.45, 0.45, 0.55), Color(0.4, 0.95, 0.4), Color(1.0, 0.95, 0.85), Color(0.2, 0.06, 0.18), Color(0.4, 0.12, 0.32)],
]
const RULES := ["ONE HOP TURNS A TOP", "TWO HOPS TURN A TOP", "HOP AGAIN AND IT TURNS BACK", "TWO HOPS, AND A FINISHED TOP SLIPS BACK"]

var tops := PackedInt32Array()    # each cube's stage (0 start ... stages - 1 target)
var discs: Array = []             # off-board cells (Vector2i) holding a lift disc
var hero := Vector2i(0, 0)        # the cell Bip is on (or hopping to)
var hero_from := Vector2i(0, 0)
var hero_u := 1.0                 # hop progress, 1 = landed
var hero_dir := 3
var foes: Array = []              # {kind, cell, prev, p0, u, dur, wait, fall}
var state := "intro"              # intro / play / fall / caught / ride / clear
var state_t := 0.0
var ride_from := Vector2.ZERO
var frozen := 0.0
var spawn_t := 0.0
var egg_done := false             # the Springer's egg has come this life
var next_extra := EXTRA_AT
var board_t := 0.0
var bonus_line := ""
var boards := 0
var _buffer := -1                 # a tap or key press made mid-hop, for the landing


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.02, 0.01, 0.06)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "BOARD %d" % level]


func over_line() -> String:
	return "%d boards turned  ·  reached board %d" % [boards, level]


# ---------------------------------------------------------------- the pyramid
static func idx(c: Vector2i) -> int:
	return c.x * (c.x + 1) / 2 + c.y


static func on_board(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < ROWS and c.y >= 0 and c.y <= c.x


## The centre of a cube's top face (also works for cells off the board).
static func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(VW * 0.5 + (float(c.y) - float(c.x) * 0.5) * CW, TOP_Y + float(c.x) * RH)


func mode() -> int:
	return ((level - 1) / 3) % 4


func stages() -> int:
	return 2 if mode() == 0 or mode() == 2 else 3


func palette() -> Array:
	return PALETTES[(level - 1) % PALETTES.size()]


func top_color(stage: int) -> Color:
	var pal := palette()
	if stage >= stages() - 1:
		return pal[2]
	return pal[stage]


func done() -> bool:
	for s in tops:
		if s != stages() - 1:
			return false
	return true


func left_to_turn() -> int:
	var n := 0
	for s in tops:
		if s != stages() - 1:
			n += 1
	return n


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	boards = 0
	_new_board()


func _new_board() -> void:
	tops = PackedInt32Array()
	tops.resize(ROWS * (ROWS + 1) / 2)
	tops.fill(0)
	discs.clear()
	var rows := [2, 3, 4, 5]
	# Shuffled with the game's own generator (Array.shuffle uses the global one).
	for i in range(rows.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = rows[i]
		rows[i] = rows[j]
		rows[j] = tmp
	var nd := 2 if level < 4 else 3
	for k in nd:
		var r := int(rows[k]) if k < rows.size() else 3
		# A disc sits just off the left or right edge of that row.
		discs.append(Vector2i(r, -1) if rng.randf() < 0.5 else Vector2i(r, r + 1))
	board_t = 0.0
	_place_hero()
	state = "intro"
	state_t = 2.0
	sfx("level")


func _place_hero() -> void:
	hero = Vector2i(0, 0)
	hero_from = hero
	hero_u = 1.0
	foes.clear()
	frozen = 0.0
	spawn_t = 2.0
	egg_done = false


func _hop_secs() -> float:
	return maxf(0.62 - 0.03 * float(level - 1), 0.36)


func _chase_secs() -> float:
	return maxf(0.72 - 0.03 * float(level - 1), 0.42)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	match state:
		"intro":
			state_t -= dt
			if state_t <= 0.0:
				state = "play"
		"play":
			board_t += dt
			_move_hero(dt, inp)
			if state != "play":
				return
			frozen = maxf(frozen - dt, 0.0)
			if frozen <= 0.0:
				_spawn(dt)
				_move_foes(dt)
			_contacts()
		"ride":
			state_t -= dt
			if state_t <= 0.0:
				# A Springer that didn't follow in time stays on the board.
				for f in foes:
					f.lure = Vector2i(-9, -9)
				# Set down on the top cube.
				hero_from = Vector2i(-1, 0)
				hero = Vector2i(0, 0)
				hero_u = 1.0
				state = "play"
				_land()
			else:
				_move_foes(dt)
		"fall":
			hero_u += dt / HOP_T
			state_t -= dt
			if state_t <= 0.0:
				_lose_life(true)
		"caught":
			state_t -= dt
			if state_t <= 0.0:
				_lose_life(false)
		"clear":
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_board()


## The hop (0..3) for a stick or key direction: Up hops up-right and so on
## round clockwise, and two keys together give the diagonal between them.
static func dir_hop(v: Vector2) -> int:
	if v.length() < 0.5:
		return -1
	# (Half a degree of slack so a straight Up isn't read as just past the boundary.)
	var a := fposmod(rad_to_deg(v.angle()) + 90.5, 360.0)
	return [1, 3, 2, 0][int(a / 90.0) % 4]


## The hop towards a point on the screen (the quarter it's in, seen from Bip).
func point_hop(at: Vector2) -> int:
	var v := at - (cell_pos(hero) + Vector2(0, -8))
	if v.length() < 4.0:
		return -1
	if v.y < 0.0:
		return 1 if v.x > 0.0 else 0
	return 3 if v.x > 0.0 else 2


## Which way (0..3) the input asks to hop now, or -1. A fresh tap or click
## hops towards it; a held one keeps Bip hopping only while that gets closer.
func wanted_dir(inp: ArcadeInput) -> int:
	if inp.pointer_down and inp.pointer.x >= 0.0:
		var d := point_hop(inp.pointer)
		if d >= 0:
			if inp.pointer_just:
				return d
			var to: Vector2i = hero + Vector2i(MOVES[d])
			if cell_pos(to).distance_to(inp.pointer) + 2.0 < cell_pos(hero).distance_to(inp.pointer):
				return d
		return -1
	return dir_hop(inp.dir)


func _move_hero(dt: float, inp: ArcadeInput) -> void:
	if hero_u < 1.0:
		if inp.pointer_just and inp.pointer.x >= 0.0:
			_buffer = point_hop(inp.pointer)
		elif inp.turn != Vector2i.ZERO:
			_buffer = dir_hop(Vector2(inp.turn))
		hero_u = minf(hero_u + dt / HOP_T, 1.0)
		if hero_u >= 1.0:
			_arrive()
		return
	var d := wanted_dir(inp)
	if d < 0 and _buffer >= 0:
		d = _buffer
	_buffer = -1
	if d < 0:
		return
	hop(d)


## Start a hop that way (Bip must be standing still).
func hop(d: int) -> void:
	hero_dir = d
	hero_from = hero
	hero = hero + Vector2i(MOVES[d])
	hero_u = 0.0
	sfx("jump", 1.0 + 0.1 * float(hero.x) * 0.2, -6.0)


func _arrive() -> void:
	if on_board(hero):
		_land()
		return
	if discs.has(hero):
		discs.erase(hero)
		state = "ride"
		state_t = RIDE_T
		ride_from = cell_pos(hero)
		sfx("warp")
		# A Springer close behind follows you off the edge.
		for f in foes:
			if String(f.kind) == "springer":
				f.lure = hero
		return
	state = "fall"
	state_t = 1.1
	sfx("die", 0.7)


func _land() -> void:
	var i := idx(hero)
	var s := tops[i]
	var top := stages() - 1
	match mode():
		0, 1:
			if s < top:
				tops[i] = s + 1
				add_score(STEP_PTS)
		2:
			if s < top:
				tops[i] = top
				add_score(STEP_PTS)
			else:
				tops[i] = 0
		3:
			if s < top:
				tops[i] = s + 1
				add_score(STEP_PTS)
			else:
				tops[i] = 1
	_check_extra()
	sfx("step", 0.9 + 0.08 * float(tops[i]), -8.0)
	if done():
		_board_clear()


func _board_clear() -> void:
	boards += 1
	var bonus := mini(1000 + 250 * (level - 1), 5000)
	var spare := discs.size() * DISC_LEFT_PTS
	add_score(bonus + spare)
	_check_extra()
	bonus_line = "BONUS %s" % UiKit.num(bonus) + ("" if spare == 0 else "  +  DISCS %d" % spare)
	foes.clear()
	state = "clear"
	state_t = 2.6
	sfx("win")


func _lose_life(fell: bool) -> void:
	lives -= 1
	if lives <= 0:
		game_over()
		return
	var keep := hero
	_place_hero()
	if not fell and on_board(keep):
		hero = keep
		hero_from = keep
	state = "intro"
	state_t = 1.0


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 34), GREEN, 1.5)


# ---------------------------------------------------------------- the others
func _spawn(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0.0:
		return
	spawn_t = maxf(3.4 - 0.15 * float(level - 1), 1.6) * rng.randf_range(0.8, 1.2)
	var cap := mini(2 + level / 3, 5)
	if foes.size() >= cap:
		return
	var has_springer := false
	for f in foes:
		has_springer = has_springer or String(f.kind) in ["egg", "springer"]
	var kind := "bouncer"
	if not egg_done and not has_springer and board_t > 4.0:
		kind = "egg"
		egg_done = true
	elif level >= 2 and rng.randf() < 0.14:
		kind = "frost"
	elif level >= 3 and rng.randf() < 0.22:
		kind = "smudge"
	drop_in(kind, Vector2i(1, rng.randi_range(0, 1)))


## Something drops onto the board from above.
func drop_in(kind: String, at: Vector2i) -> Dictionary:
	var f := {"kind": kind, "cell": at, "prev": Vector2i(-9, -9), "p0": cell_pos(at) + Vector2(0, -70), "u": 0.0, "dur": 0.5,
		"wait": 0.0, "fall": false, "lure": Vector2i(-9, -9), "t": rng.randf() * 10.0}
	foes.append(f)
	return f


func _move_foes(dt: float) -> void:
	for f in foes.duplicate():
		f.t = float(f.t) + dt
		if float(f.u) < 1.0:
			f.u = minf(float(f.u) + dt / float(f.dur), 1.0)
			if float(f.u) >= 1.0:
				_foe_lands(f)
			continue
		if bool(f.fall):
			continue
		f.wait = float(f.wait) - dt
		if float(f.wait) > 0.0:
			continue
		var c: Vector2i = f.cell
		var to := c
		match String(f.kind):
			"springer":
				to = c + _chase_step(f)
			"egg":
				if c.x == ROWS - 1:
					f.kind = "springer"
					f.wait = 0.7
					sfx("pop", 0.6, -4.0)
					continue
				to = c + Vector2i(MOVES[2 + rng.randi_range(0, 1)])
			_:
				to = c + Vector2i(MOVES[2 + rng.randi_range(0, 1)])
		f.prev = c
		f.p0 = cell_pos(c)
		f.cell = to
		f.u = 0.0
		f.dur = 0.3 if String(f.kind) != "springer" else 0.34
		if not on_board(to):
			f.fall = true
			f.dur = 0.3


func _foe_lands(f: Dictionary) -> void:
	var c: Vector2i = f.cell
	if bool(f.fall):
		if String(f.kind) == "springer" and c == Vector2i(f.lure):
			add_score(LURE_PTS, cell_pos(c) + Vector2(0, -16), GREEN)
			_check_extra()
			popup("LURED OFF!", cell_pos(c) + Vector2(0, -28), GREEN, 1.2)
			sfx("bonus")
		foes.erase(f)
		return
	f.wait = _chase_secs() if String(f.kind) == "springer" else _hop_secs()
	if String(f.kind) == "smudge" and tops[idx(c)] > 0:
		tops[idx(c)] = tops[idx(c)] - 1
	if String(f.kind) != "springer":
		sfx("bounce", 1.6 if String(f.kind) == "bouncer" else 1.2, -16.0)
	else:
		sfx("bounce2", 0.8, -12.0)


## The Springer's next step: towards Bip (or after Bip off the edge onto a disc).
func _chase_step(f: Dictionary) -> Vector2i:
	var c: Vector2i = f.cell
	var lure: Vector2i = f.lure
	var goal := hero_from if hero_u < 0.5 else hero
	if lure.x > -9:
		goal = lure
	var best := Vector2i.ZERO
	var bd := INF
	for m in MOVES:
		var to: Vector2i = c + Vector2i(m)
		if not on_board(to) and to != lure:
			continue
		var d := float(_hops(to, goal)) * 100.0 + cell_pos(to).distance_to(cell_pos(goal))
		if d < bd:
			bd = d
			best = m
	return best


## Where something counts as being for contact: its new cell once it's past halfway.
static func at_cell(cell: Vector2i, prev: Vector2i, u: float) -> Vector2i:
	return cell if u >= 0.5 else prev


func _contacts() -> void:
	if state != "play":
		return
	var me := at_cell(hero, hero_from, hero_u)
	for f in foes.duplicate():
		if bool(f.fall) or float(f.u) < 0.5 and Vector2i(f.prev).x < -1:
			continue
		if at_cell(f.cell, f.prev, f.u) != me:
			continue
		match String(f.kind):
			"frost":
				foes.erase(f)
				frozen = 3.0
				add_score(FROST_PTS, cell_pos(me) + Vector2(0, -16), GREEN)
				_check_extra()
				sfx("powerup")
			"smudge":
				foes.erase(f)
				add_score(SMUDGE_PTS, cell_pos(me) + Vector2(0, -16), GOLD)
				_check_extra()
				sfx("eat")
			_:
				if frozen > 0.0:
					continue
				state = "caught"
				state_t = 1.3
				sfx("die")
				if not reduced:
					shake(2.5, 0.3)
				flash(Color(1.0, 0.4, 0.3), 0.2)
				return


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Picks the safest hop that heads for an unturned top: it keeps off cells a
## Bouncer could land on, stays two hops from the Springer and takes a disc
## when the Springer gets close. It looks again a moment after each landing.
var _bot_wait := 0.0


func bot(inp: ArcadeInput) -> void:
	if state != "play" or hero_u < 1.0:
		_bot_wait = 0.1
		return
	_bot_wait -= STEP
	if _bot_wait > 0.0:
		return
	var d := bot_choice()
	if d >= 0:
		inp.dir = Vector2.from_angle(deg_to_rad([-135.0, -45.0, 135.0, 45.0][d]))
		inp.analog = true
		_bot_wait = 0.06


func bot_choice() -> int:
	var danger := {}
	var springer := Vector2i(-9, -9)
	for f in foes:
		if bool(f.fall) or String(f.kind) in ["frost", "smudge"]:
			continue
		var c: Vector2i = f.cell
		danger[c] = true
		if String(f.kind) == "springer":
			springer = c
			for m in MOVES:
				danger[c + Vector2i(m)] = true
		elif float(f.u) >= 1.0 and float(f.wait) < HOP_T + 0.25:
			danger[c + Vector2i(1, 0)] = true
			danger[c + Vector2i(1, 1)] = true
		elif float(f.u) < 1.0:
			danger[c + Vector2i(1, 0)] = true
			danger[c + Vector2i(1, 1)] = true
	var near := springer.x > -9 and _hops(hero, springer) <= 2
	var chased := springer.x > -9 and _hops(hero, springer) <= 3 and not discs.is_empty()
	var best := -1
	var bs := -INF
	for d in 4:
		var to: Vector2i = hero + Vector2i(MOVES[d])
		var s := 0.0
		if not on_board(to):
			if discs.has(to) and near:
				s = 500.0
			else:
				continue
		else:
			if danger.has(to):
				s -= 1000.0
			if springer.x > -9 and _hops(to, springer) <= 1:
				s -= 600.0
			elif springer.x > -9 and _hops(to, springer) == 2:
				s -= 60.0
			if chased:
				# Head for the nearest disc.
				var dd := 99
				for dc in discs:
					dd = mini(dd, _hops(to, dc))
				s -= 25.0 * float(dd)
			var st := tops[idx(to)]
			if st < stages() - 1:
				s += 40.0
			elif mode() >= 2:
				s -= 30.0
			s -= 6.0 * float(_dist_to_work(to))
			s += rng.randf() * 4.0
		if s > bs:
			bs = s
			best = d
	# Stay put when every hop is worse than where Bip stands.
	if bs < -500.0 and not danger.has(hero):
		return -1
	if rng.randf() < 0.02:
		# Now and then a slip: a random hop (but not off the edge).
		var rd := rng.randi_range(0, 3)
		if on_board(hero + Vector2i(MOVES[rd])):
			return rd
	return best


## Hops between two cells on the pyramid (ignoring the edges).
static func _hops(a: Vector2i, b: Vector2i) -> int:
	# Every hop changes exactly one of (column, row - column) by one.
	var dc := b.y - a.y
	return absi(dc) + absi((b.x - a.x) - dc)


## Hops from a cell to the nearest top still to turn.
func _dist_to_work(from: Vector2i) -> int:
	var best := 99
	for r in ROWS:
		for c in r + 1:
			var cell := Vector2i(r, c)
			if tops[idx(cell)] < stages() - 1:
				best = mini(best, _hops(from, cell))
	return 0 if best == 99 else best


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	stars(50, 18)
	var pal := palette()
	var flashing := state == "clear" and not reduced
	# Characters that are behind the pyramid (falling off the back edges) first.
	if state == "fall" and hero_dir <= 1:
		_draw_hero()
	for r in ROWS:
		for c in r + 1:
			var cell := Vector2i(r, c)
			var p := cell_pos(cell)
			var tc := top_color(tops[idx(cell)])
			if flashing:
				tc = Color.from_hsv(fposmod(t * 2.0 + float(r + c) * 0.08, 1.0), 0.6, 1.0)
			_cube(p, tc, pal[3], pal[4])
	for dc in discs:
		_draw_disc(cell_pos(dc))
	# Everyone else, back to front.
	var order: Array = []
	for f in foes:
		order.append([_foe_pos(f).y, f])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for o in order:
		_draw_foe(o[1])
	if not (state == "fall" and hero_dir <= 1):
		_draw_hero()
	_draw_hud()


func _cube(p: Vector2, top: Color, lf: Color, rf: Color) -> void:
	var hw := CW * 0.5
	var hh := RH / 3.0
	var tp := PackedVector2Array([p + Vector2(0, -hh), p + Vector2(hw, 0), p + Vector2(0, hh), p + Vector2(-hw, 0)])
	draw_colored_polygon(PackedVector2Array([p + Vector2(-hw, 0), p + Vector2(0, hh), p + Vector2(0, hh + RH - hh), p + Vector2(-hw, RH - hh)]), lf)
	draw_colored_polygon(PackedVector2Array([p + Vector2(hw, 0), p + Vector2(0, hh), p + Vector2(0, hh + RH - hh), p + Vector2(hw, RH - hh)]), rf)
	draw_colored_polygon(tp, top)
	tp.append(tp[0])
	draw_polyline(tp, top.lightened(0.45), 0.8)
	draw_line(p + Vector2(0, hh), p + Vector2(0, RH), Color(1, 1, 1, 0.12), 0.8)


func _draw_disc(p: Vector2) -> void:
	var spin := 0.0 if reduced else t * 4.0
	var c := Color.from_hsv(fposmod(spin * 0.1, 1.0), 0.6, 1.0)
	var pts := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		pts.append(p + Vector2(cos(a) * 10.0, sin(a) * 3.5 + 6.0))
	draw_colored_polygon(pts, Color(c, 0.35))
	pts.append(pts[0])
	draw_polyline(pts, c, 1.2)
	draw_circle(p + Vector2(cos(spin) * 7.0, 6.0 + sin(spin) * 2.4), 1.2, WHITE)


func _arc(p0: Vector2, p1: Vector2, u: float, h: float) -> Vector2:
	return p0.lerp(p1, u) + Vector2(0, -h * 4.0 * u * (1.0 - u))


func hero_pos() -> Vector2:
	match state:
		"ride":
			var u := 1.0 - state_t / RIDE_T
			var top := cell_pos(Vector2i(0, 0)) + Vector2(0, -34)
			return ride_from.lerp(top, smoothstep(0.0, 1.0, u)) + Vector2(0, -8)
		"fall":
			var p1 := cell_pos(hero)
			if hero_u <= 1.0:
				return _arc(cell_pos(hero_from), p1, hero_u, 12.0) + Vector2(0, -8)
			return p1 + Vector2(0, -8 + 160.0 * (hero_u - 1.0) * (hero_u - 1.0) + 30.0 * (hero_u - 1.0))
	if hero_u < 1.0:
		var up := hero.x < hero_from.x
		return _arc(cell_pos(hero_from), cell_pos(hero), hero_u, 16.0 if up else 10.0) + Vector2(0, -8)
	return cell_pos(hero) + Vector2(0, -8)


func _foe_pos(f: Dictionary) -> Vector2:
	var c: Vector2i = f.cell
	var u := float(f.u)
	var p := cell_pos(c)
	if u < 1.0:
		p = _arc(Vector2(f.p0), cell_pos(c), u, 9.0 if Vector2i(f.prev).x > -9 else 0.0)
		if bool(f.fall) and u > 0.5:
			p.y += 120.0 * (u - 0.5) * (u - 0.5) * 4.0
	return p + Vector2(0, -7)


func _draw_hero() -> void:
	if state == "caught" and not reduced and fmod(t, 0.2) < 0.1:
		return
	var p := hero_pos()
	if state == "ride":
		_draw_disc(p + Vector2(0, 8))
	var k := CK
	var mv: Vector2i = MOVES[hero_dir]
	var face := Vector2(float(mv.y) - float(mv.x) * 0.5, float(mv.x) * 0.75).normalized()
	# Spring legs.
	var leg := 2.5 if hero_u < 1.0 and state == "play" else 1.6
	var steel := Color(0.75, 0.8, 0.9)
	for sx in [-2.0, 2.0]:
		var a := p + Vector2(sx, 3.0) * k
		var b := p + Vector2(sx * 1.2, 3.0 + leg) * k
		var m := a.lerp(b, 0.5) + Vector2(1.0, 0) * k
		draw_line(a, m, steel, 0.9)
		draw_line(m, b, steel, 0.9)
	draw_circle(p, 5.4 * k, Color(CYAN, 0.25))
	draw_circle(p, 4.4 * k, Color(0.55, 0.95, 1.0))
	draw_circle(p + Vector2(-1.4, -1.6) * k, 1.5 * k, Color(1, 1, 1, 0.5))
	# One big eye looking the way Bip hops.
	var e := p + Vector2(face.x * 1.6, -0.6 + face.y * 1.0) * k
	draw_circle(e, 2.2 * k, WHITE)
	draw_circle(e + face * 0.9 * k, 1.1 * k, INK)
	draw_line(p + Vector2(0, -4.4) * k, p + Vector2(1.2, -7.0) * k, steel, 0.8)
	draw_circle(p + Vector2(1.2, -7.2) * k, 0.9 * k, PINK)


func _draw_foe(f: Dictionary) -> void:
	var p := _foe_pos(f)
	var kd := String(f.kind)
	var ft := float(f.t)
	var k := CK
	var dim := 0.45 if frozen > 0.0 and kd != "frost" and kd != "smudge" else 1.0
	match kd:
		"bouncer":
			draw_circle(p, 5.0 * k, Color(1.0, 0.25, 0.3, 0.25 * dim))
			draw_circle(p, 4.2 * k, Color(1.0, 0.25, 0.3, dim))
			draw_circle(p + Vector2(-1.3, -1.4) * k, 1.3 * k, Color(1.0, 0.8, 0.8, dim))
		"egg":
			draw_circle(p, 4.4 * k, Color(0.6, 0.35, 0.95, dim))
			for i in 3:
				draw_circle(p + Vector2.from_angle(float(i) * 2.1 + 0.4) * 2.2 * k, 0.7 * k, Color(0.9, 0.8, 1.0, dim))
		"springer":
			var bounce := 0.0 if reduced else absf(sin(ft * 6.0)) * 1.5
			var coil := PackedVector2Array()
			for i in 9:
				coil.append(p + Vector2(-2.6 if i % 2 == 0 else 2.6, 5.0 - float(i) * (1.1 + bounce * 0.12)) * k)
			draw_polyline(coil, Color(1.0, 0.8, 0.25, dim), 1.5)
			var hd := coil[coil.size() - 1] + Vector2(0, -2.5) * k
			draw_circle(hd, 3.4 * k, Color(1.0, 0.85, 0.3, dim))
			draw_circle(hd + Vector2(-1.2, -0.4) * k, 1.0 * k, WHITE)
			draw_circle(hd + Vector2(1.2, -0.4) * k, 1.0 * k, WHITE)
			draw_circle(hd + Vector2(-1.0, -0.2) * k, 0.5 * k, INK)
			draw_circle(hd + Vector2(1.4, -0.2) * k, 0.5 * k, INK)
		"frost":
			draw_circle(p, 5.2 * k, Color(0.4, 1.0, 0.55, 0.25))
			draw_circle(p, 4.4 * k, Color(0.4, 1.0, 0.55))
			for a in 3:
				var d := Vector2.from_angle(float(a) * PI / 3.0 + (0.0 if reduced else ft)) * 3.0 * k
				draw_line(p - d, p + d, WHITE, 0.7)
		"smudge":
			var wob := 0.0 if reduced else sin(ft * 9.0) * 0.6
			draw_circle(p + Vector2(0, 0.6) * k, (4.6 + wob) * k, Color(0.55, 0.3, 0.75))
			draw_circle(p + Vector2(-1.3, -0.8) * k, 1.0 * k, WHITE)
			draw_circle(p + Vector2(1.3, -0.8) * k, 1.0 * k, WHITE)
			draw_circle(p + Vector2(-1.3, -0.6) * k, 0.45 * k, INK)
			draw_circle(p + Vector2(1.3, -0.6) * k, 0.45 * k, INK)


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(8, 10), 10, CYAN)
	for k in mini(lives, 6):
		draw_circle(Vector2(12.0 + 9.0 * float(k), 24.0), 3.0, Color(0.55, 0.95, 1.0))
	text("BOARD %d" % level, Vector2(VW - 8.0, 10), 8, WHITE, 1.0, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 8.0, 22), 6, GOLD, 1.0, false)
	# The target: start -> (middle ->) target.
	var x := VW - 60.0
	var pal := palette()
	var steps_c := [pal[0], pal[2]] if stages() == 2 else [pal[0], pal[1], pal[2]]
	for i in steps_c.size():
		var p := Vector2(x + 22.0 * float(i) + (11.0 if stages() == 2 else 0.0), 38.0)
		var tp := PackedVector2Array([p + Vector2(0, -4.5), p + Vector2(8, 0), p + Vector2(0, 4.5), p + Vector2(-8, 0)])
		draw_colored_polygon(tp, steps_c[i])
		tp.append(tp[0])
		draw_polyline(tp, Color(1, 1, 1, 0.6), 0.6)
		if i < steps_c.size() - 1:
			draw_colored_polygon(PackedVector2Array([p + Vector2(10, -2), p + Vector2(13, 0), p + Vector2(10, 2)]), WHITE)
	if frozen > 0.0:
		text("FROZEN", Vector2(8, 38), 7, Color(0.5, 1.0, 0.6), 0.0, false)
	match state:
		"intro":
			if board_t == 0.0:
				_banner("BOARD %d" % level, RULES[mode()], WHITE)
		"clear":
			_banner("BOARD TURNED!", bonus_line, GOLD)


func _banner(big: String, small: String, c: Color) -> void:
	draw_rect(Rect2(0, 108, VW, 36), Color(0.02, 0.01, 0.06, 0.82))
	draw_line(Vector2(0, 108), Vector2(VW, 108), Color(c, 0.6), 1.0)
	draw_line(Vector2(0, 144), Vector2(VW, 144), Color(c, 0.6), 1.0)
	text(big, Vector2(VW * 0.5, 120), 13, c, 0.5)
	text(small, Vector2(VW * 0.5, 135), 7, GOLD, 0.5, false)

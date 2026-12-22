extends ArcadeGame
## Comet's Tail (snake style). Comet the Space Pup runs round a starfield
## grid. Star biscuits make the glowing tail longer; every 5 the run gets
## faster; every 15 a new sector adds drifting rocks. A gold biscuit appears
## now and then and is worth more the sooner it is eaten. The edge, a rock or
## Comet's own tail ends the run (one life).

const W := 32
const H := 21
const CELL := 10.0
const TOP := 30.0                 # the grid starts below the score bar
const START_LEN := 4
const BASE_RATE := 7.0            # moves per second at the start
const RATE_STEP := 0.6            # faster every 5 biscuits
const MAX_RATE := 16.0
const PER_SECTOR := 15            # biscuits per sector
const GOLD_EVERY := 7             # a gold biscuit after every 7th biscuit
const GOLD_SECS := 6.0

var body: Array[Vector2i] = []    # head first
var heading := Vector2i(1, 0)
var queue: Array[Vector2i] = []   # buffered turns (up to 2)
var food := Vector2i(-1, -1)
var gold := Vector2i(-1, -1)
var gold_t := 0.0
var rocks: Array[Vector2i] = []
var eaten := 0
var grow := 0
var rate := BASE_RATE
var _acc := 0.0
var dying := 0.0
var sector_flash := 0.0
var _occupied := {}               # Vector2i -> true for body cells (fast lookups)


func view_size() -> Vector2:
	return Vector2(320, 240)


func reset() -> void:
	lives = 1
	body.clear()
	_occupied.clear()
	var mid := Vector2i(W / 2 - 4, H / 2)
	for k in START_LEN:
		var c := mid - Vector2i(k, 0)
		body.append(c)
		_occupied[c] = true
	heading = Vector2i(1, 0)
	queue.clear()
	rocks.clear()
	eaten = 0
	grow = 0
	rate = BASE_RATE
	_acc = 0.0
	dying = 0.0
	gold = Vector2i(-1, -1)
	gold_t = 0.0
	sector_flash = 1.5
	food = _free_cell(3)


func hud_lines() -> Array:
	return ["LENGTH %d" % body.size(), "SECTOR %d" % level]


## A line for the game-over card.
func over_line() -> String:
	return "%d star biscuits  ·  tail %d long  ·  sector %d" % [eaten, body.size(), level]


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	sector_flash = maxf(sector_flash - dt, 0.0)
	if dying > 0.0:
		dying -= dt
		if dying <= 0.0:
			game_over()
		return
	var want := inp.turn if inp.turn != Vector2i.ZERO else inp.dir4
	if want != Vector2i.ZERO:
		turn_to(want)
	if gold_t > 0.0:
		gold_t -= dt
		if gold_t <= 0.0:
			gold = Vector2i(-1, -1)
	_acc += dt * rate
	while _acc >= 1.0 and dying <= 0.0:
		_acc -= 1.0
		advance()


## Ask to turn. Reversing straight back into the tail is ignored, and at most
## two turns wait for the next moves (so quick taps aren't lost).
func turn_to(d: Vector2i) -> void:
	var last: Vector2i = queue.back() if not queue.is_empty() else heading
	if d == last or d == -last or queue.size() >= 2:
		return
	queue.append(d)


## One move of the head.
func advance() -> void:
	if not queue.is_empty():
		heading = queue.pop_front()
	var head: Vector2i = body[0] + heading
	var tail: Vector2i = body.back()
	var tail_moves := grow == 0
	if head.x < 0 or head.y < 0 or head.x >= W or head.y >= H or head in rocks \
			or (_occupied.has(head) and not (tail_moves and head == tail)):
		_crash()
		return
	body.push_front(head)
	_occupied[head] = true
	if grow > 0:
		grow -= 1
	else:
		var gone: Vector2i = body.pop_back()
		if gone != head:
			_occupied.erase(gone)
	if head == food:
		_eat_food()
	elif head == gold:
		_eat_gold()


func _eat_food() -> void:
	eaten += 1
	grow += 2
	var tier := 1 + eaten / 5
	add_score(10 * tier, _px(food) + Vector2(0, -6))
	sfx("eat", 1.0 + 0.04 * float(eaten % 10))
	rate = minf(BASE_RATE + RATE_STEP * float(eaten / 5), MAX_RATE)
	if eaten % PER_SECTOR == 0:
		_next_sector()
	if eaten % GOLD_EVERY == 0 and gold.x < 0:
		gold = _free_cell(2)
		gold_t = GOLD_SECS
	food = _free_cell(2)


func _eat_gold() -> void:
	var pts := 50 + int(round(gold_t / GOLD_SECS * 100.0))
	add_score(pts, _px(gold) + Vector2(0, -6), GOLD)
	grow += 3
	sfx("bonus")
	flash(GOLD, 0.15)
	gold = Vector2i(-1, -1)
	gold_t = 0.0


func _next_sector() -> void:
	level += 1
	sector_flash = 1.5
	sfx("level")
	add_score(100 * level, Vector2(160, 120), CYAN)
	for k in 3:
		var c := _free_cell(4)
		if c.x >= 0:
			rocks.append(c)


func _crash() -> void:
	dying = 1.0
	sfx("die")
	shake(4.0, 0.4)
	flash(RED, 0.25)


## A random free cell at least `clear` cells from the head (or any free cell).
func _free_cell(clear: int) -> Vector2i:
	var head: Vector2i = body[0] if not body.is_empty() else Vector2i(-99, -99)
	for tries in 400:
		var c := Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		if _occupied.has(c) or c in rocks or c == food or c == gold:
			continue
		if tries < 300 and absi(c.x - head.x) + absi(c.y - head.y) < clear:
			continue
		return c
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			if not _occupied.has(c) and not c in rocks and c != food and c != gold:
				return c
	return Vector2i(-1, -1)


func _px(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL + CELL * 0.5, TOP + c.y * CELL + CELL * 0.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Head for the gold or the biscuit by the shortest safe path; with no path,
## take the move with the most room.
func bot(inp: ArcadeInput) -> void:
	# Decide just before a move (the turn is then used at once).
	if dying > 0.0 or not queue.is_empty() or _acc + STEP * rate < 1.0:
		return
	var goal := gold if gold.x >= 0 else food
	var d := _path_dir(goal)
	if d == Vector2i.ZERO:
		d = _roomiest()
	if d != Vector2i.ZERO and d != heading:
		inp.turn = d


func _blocked(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= W or c.y >= H or c in rocks or (_occupied.has(c) and c != body.back())


func _path_dir(goal: Vector2i) -> Vector2i:
	if goal.x < 0:
		return Vector2i.ZERO
	var head: Vector2i = body[0]
	var from := {head: Vector2i(-999, -999)}
	var frontier: Array[Vector2i] = [head]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		if c == goal:
			var step_c := c
			while from[step_c] != head:
				step_c = from[step_c]
			var d := step_c - head
			# Only take it if there is room left after the meal.
			return d if _room(step_c) > body.size() / 2 else Vector2i.ZERO
		for d: Vector2i in dirs:
			var n := c + d
			if from.has(n) or _blocked(n) or (c == head and d == -heading):
				continue
			from[n] = c
			frontier.append(n)
	return Vector2i.ZERO


func _roomiest() -> Vector2i:
	var best := Vector2i.ZERO
	var most := -1
	for d: Vector2i in [heading, Vector2i(heading.y, -heading.x), Vector2i(-heading.y, heading.x)]:
		var n: Vector2i = body[0] + d
		if _blocked(n):
			continue
		var r := _room(n)
		if r > most:
			most = r
			best = d
	return best


## Free cells reachable from c (counted up to a cap, it's only a hint).
func _room(c: Vector2i) -> int:
	var seen := {c: true}
	var todo: Array[Vector2i] = [c]
	while not todo.is_empty() and seen.size() < 160:
		var p: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := p + d
			if not seen.has(n) and not _blocked(n):
				seen[n] = true
				todo.append(n)
	return seen.size()


# ---------------------------------------------------------------- drawing
func draw_game() -> void:
	stars(60, 11)
	# Score bar.
	text("SCORE %s" % UiKit.num(score), Vector2(8, 13), 11, CYAN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(312, 13), 11, GOLD, 1.0)
	text("SECTOR %d" % level, Vector2(160, 13), 10, VIOLET, 0.5)
	# The field: a soft grid inside a neon border.
	var field := Rect2(0, TOP, W * CELL, H * CELL)
	for x in range(1, W):
		draw_line(Vector2(x * CELL, TOP), Vector2(x * CELL, TOP + H * CELL), Color(0.3, 0.35, 0.8, 0.07), 1.0)
	for y in range(1, H):
		draw_line(Vector2(0, TOP + y * CELL), Vector2(W * CELL, TOP + y * CELL), Color(0.3, 0.35, 0.8, 0.07), 1.0)
	glow_rect(field.grow(-0.5), Color(0.35, 0.5, 1.0), false)
	for r in rocks:
		_rock(_px(r))
	if food.x >= 0:
		_biscuit(_px(food), CYAN, 1.0)
	if gold.x >= 0:
		var blink := gold_t > 1.5 or int(t * 8.0) % 2 == 0
		if blink:
			_biscuit(_px(gold), GOLD, 1.3)
			draw_arc(_px(gold), 7.5, -PI * 0.5, -PI * 0.5 + TAU * gold_t / GOLD_SECS, 20, Color(GOLD, 0.8), 1.0)
	_comet()
	if sector_flash > 0.0 and not over:
		var a := clampf(sector_flash, 0.0, 1.0)
		text("SECTOR %d" % level, Vector2(160, 110), 22, Color(CYAN, a), 0.5)
		if level == 1:
			text("EAT STAR BISCUITS!", Vector2(160, 135), 10, Color(GOLD, a), 0.5)


func _biscuit(at: Vector2, c: Color, k: float) -> void:
	var r := 3.6 * k * (1.0 + 0.12 * sin(t * 6.0))
	draw_circle(at, r * 2.0, Color(c, 0.15))
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0 + t * 1.5
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(at + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, c)


func _rock(at: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 7:
		var a := TAU * float(i) / 7.0
		pts.append(at + Vector2(cos(a), sin(a)) * (4.2 + 0.8 * sin(float(i) * 2.3 + at.x)))
	draw_colored_polygon(pts, Color(0.35, 0.28, 0.42))
	glow_poly(pts, Color(1.0, 0.45, 0.3), 1.0)


## Comet: a pup's head with ears and eyes, and a tail of light that fades
## from cyan to violet.
func _comet() -> void:
	var n := body.size()
	if n == 0:
		return
	var hide := dying > 0.0 and int(dying * 10.0) % 2 == 0
	if hide:
		return
	for k in range(n - 1, 0, -1):
		var f := float(k) / float(maxi(n - 1, 1))
		var c := CYAN.lerp(VIOLET, f)
		var r := 4.2 - 1.8 * f
		var p := _px(body[k])
		draw_circle(p, r * 1.8, Color(c, 0.12))
		draw_circle(p, r, c)
		if k < n - 1:
			draw_line(p, _px(body[k + 1]), Color(c, 0.8), r * 1.3)
	var hp := _px(body[0])
	var fwd := Vector2(heading)
	var side := Vector2(-fwd.y, fwd.x)
	var fur := Color(0.95, 0.82, 0.55)
	draw_circle(hp, 9.0, Color(CYAN, 0.18))
	# ears
	for s: float in [-1.0, 1.0]:
		var ear := PackedVector2Array([hp + side * s * 2.0 - fwd * 1.0, hp + side * s * 6.5 - fwd * 4.0, hp + side * s * 4.5 + fwd * 1.5])
		draw_colored_polygon(ear, Color(0.6, 0.4, 0.25))
	draw_circle(hp, 5.0, fur)
	draw_circle(hp + fwd * 3.2, 2.4, Color(1.0, 0.92, 0.75))
	draw_circle(hp + fwd * 4.8, 1.1, Color(0.15, 0.08, 0.08))
	for s: float in [-1.0, 1.0]:
		var e := hp + side * s * 2.1 + fwd * 1.2
		draw_circle(e, 1.25, Color.WHITE)
		draw_circle(e + fwd * 0.35, 0.7, Color(0.05, 0.05, 0.15))
	# little space helmet ring
	draw_arc(hp, 6.4, 0.0, TAU, 20, Color(CYAN, 0.55), 0.8)

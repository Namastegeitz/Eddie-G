class_name ArcadeGame
extends Node2D
## Base for every cabinet game in the walk-in arcade.
##
## A game is a Node2D that draws in its own units (view_size(), e.g. 320 x 240)
## and is scaled to fit wherever it is shown: full screen (ArcadeScreen) or on
## a cabinet's screen in the hall (ArcadeCabinet). It advances in fixed steps
## of STEP seconds (tick), so a game plays the same on every device and a test
## can replay it exactly. attract = true runs the game's own bot with no sound
## (the cabinet's attract loop). Text uses one crisp, scalable font (MSDF).

signal sound(sound_name: String, pitch: float, vol_db: float)
signal finished(final_score: int)

const STEP := 1.0 / 60.0
const INK := Color(0.02, 0.01, 0.06)          # screen black
const CYAN := Color(0.3, 0.95, 1.0)
const PINK := Color(1.0, 0.35, 0.8)
const GOLD := Color(1.0, 0.84, 0.3)
const GREEN := Color(0.45, 1.0, 0.45)
const RED := Color(1.0, 0.3, 0.3)
const VIOLET := Color(0.65, 0.45, 1.0)
const WHITE := Color(1, 1, 1)

var game_id := ""
var score := 0
var lives := 3
var level := 1
var over := false
var attract := false
var t := 0.0                    # seconds of play (steps x STEP)
var steps := 0
var rng := RandomNumberGenerator.new()
var reduced := false            # Settings > Reduce motion: no shake, softer flashes
var clip_view := false          # full screen clips drawing to the view (games that wrap round the edges)
var _shake := 0.0
var _shake_amt := 0.0
var _flash := 0.0
var _flash_c := Color.WHITE
var _popups: Array = []         # floating score text: {p, text, t, c}

static var _font: FontFile = null


## The crisp font for game text (multichannel SDF scales cleanly at any size).
static func font() -> Font:
	if _font == null:
		var base: FontFile = load("res://assets/fonts/DejaVuSans-Bold.ttf")
		_font = base.duplicate() if base else FontFile.new()
		_font.multichannel_signed_distance_field = true
		_font.msdf_pixel_range = 14
		_font.msdf_size = 48
	return _font


# ---------------------------------------------------------------- set up and stepping
## Start a fresh game. seed makes it repeatable; attract runs the bot, silently.
func setup(seed_v: int, attract_mode := false) -> void:
	rng.seed = seed_v
	attract = attract_mode
	reduced = bool(Save.setting("reduce_motion")) if Save.data.has("settings") else false
	score = 0
	level = 1
	over = false
	t = 0.0
	steps = 0
	_popups.clear()
	_shake = 0.0
	_flash = 0.0
	reset()
	queue_redraw()


## One fixed step. The host collects input; attract mode asks the bot.
func step(inp: ArcadeInput) -> void:
	if over:
		return
	if attract:
		inp.clear()
		bot(inp)
	t += STEP
	steps += 1
	tick(STEP, inp)
	_shake = maxf(_shake - STEP, 0.0)
	_flash = maxf(_flash - STEP, 0.0)
	for k in range(_popups.size() - 1, -1, -1):
		_popups[k].t -= STEP
		_popups[k].p.y -= 18.0 * STEP
		if _popups[k].t <= 0.0:
			_popups.remove_at(k)
	queue_redraw()


func _draw() -> void:
	var off := Vector2.ZERO
	if _shake > 0.0 and not reduced:
		off = Vector2(sin(t * 91.0), cos(t * 73.0)) * _shake_amt * (_shake / 0.3)
	draw_set_transform(off)
	var vs := view_size()
	draw_rect(Rect2(Vector2.ZERO, vs), background())
	draw_game()
	for pp in _popups:
		text(pp.text, pp.p, 9, Color(pp.c, clampf(pp.t * 2.0, 0.0, 1.0)), 0.5)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(_flash_c, (0.18 if reduced else 0.45) * _flash / 0.25))
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- for each game to fill in
## The game's own units. 4:3 (wide) or 3:4 (tall).
func view_size() -> Vector2:
	return Vector2(320, 240)


func background() -> Color:
	return INK


## A new game (score, level and lives are already reset).
func reset() -> void:
	pass


func tick(_dt: float, _inp: ArcadeInput) -> void:
	pass


## The attract-mode / test player: fill inp from the game state.
func bot(_inp: ArcadeInput) -> void:
	pass


func draw_game() -> void:
	pass


## Short lines the host shows beside the score (lives, level...).
func hud_lines() -> Array:
	return ["LIVES %d" % lives, "LEVEL %d" % level]


# ---------------------------------------------------------------- helpers for games
func add_score(n: int, at := Vector2(-1, -1), c := GOLD) -> void:
	score += n
	if at.x >= 0.0:
		_popups.append({"p": at, "text": str(n), "t": 0.8, "c": c})


func popup(text_s: String, at: Vector2, c := GOLD, secs := 1.0) -> void:
	_popups.append({"p": at, "text": text_s, "t": secs, "c": c})


func sfx(sound_name: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not attract:
		sound.emit(sound_name, pitch, vol_db)


func shake(amount := 3.0, secs := 0.3) -> void:
	_shake = secs
	_shake_amt = amount


func flash(c := Color.WHITE, secs := 0.25) -> void:
	_flash = secs
	_flash_c = c


func game_over() -> void:
	if over:
		return
	over = true
	if not attract:
		sfx("gameover")
	finished.emit(score)


# ---------------------------------------------------------------- neon drawing
## A line with a soft glow around it.
func glow_line(a: Vector2, b: Vector2, c: Color, w := 1.5) -> void:
	draw_line(a, b, Color(c, 0.22), w * 3.2)
	draw_line(a, b, c, w)


func glow_poly(pts: PackedVector2Array, c: Color, w := 1.5, closed := true) -> void:
	var p := pts
	if closed and pts.size() > 1:
		p = pts.duplicate()
		p.append(pts[0])
	draw_polyline(p, Color(c, 0.22), w * 3.2)
	draw_polyline(p, c, w)


func glow_circle(at: Vector2, r: float, c: Color, filled := true) -> void:
	draw_circle(at, r * 1.7, Color(c, 0.14))
	if filled:
		draw_circle(at, r, c)
	else:
		draw_arc(at, r, 0.0, TAU, maxi(12, int(r * 2.0)), c, 1.2)


func glow_rect(r: Rect2, c: Color, filled := true) -> void:
	draw_rect(r.grow(1.5), Color(c, 0.18))
	if filled:
		draw_rect(r, c)
	else:
		draw_rect(r, c, false, 1.2)


## Text centred on at.x when align is 0.5 (0 = left, 1 = right), with a glow.
func text(s: String, at: Vector2, size := 10, c := WHITE, align := 0.0, glow := true) -> void:
	var f := font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * align, at.y + size * 0.35)
	if glow:
		draw_string(f, p + Vector2(0.6, 0.6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c, 0.25 * c.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


## A dim starfield for the background (the same stars every frame).
func stars(n: int, seed_v: int, c := Color(0.7, 0.75, 1.0)) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var vs := view_size()
	for k in n:
		var p := Vector2(r.randf() * vs.x, r.randf() * vs.y)
		var tw := 0.35 + 0.35 * sin(t * (1.0 + r.randf() * 2.0) + float(k))
		draw_rect(Rect2(p, Vector2.ONE * (0.6 + r.randf() * 0.8)), Color(c, tw))

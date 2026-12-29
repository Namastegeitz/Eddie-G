extends ArcadeGame
## Sky Strafe (vertical scroller style). Fly a strafer up over four alien
## worlds: guns for what flies, bombs for what sits on the ground, power-ups
## from carriers and depots, and a Warden airship at the end of every stage.
## The craft, worlds, foes and boss are this game's own.

const VW := 240.0
const VH := 320.0
const SCROLL := 40.0               # ground speed, px a second
const LEN := 2600.0                # stage length before the Warden
const ME_SPEED := 100.0
const ME_R := 3.0                  # what bullets can hit (small, as in the style)
const SHOT_SPEED := 330.0
const SHOT_COOL := 0.12
const BOMB_COOL := 0.55
const BOMB_FLIGHT := 0.45
const SIGHT := 78.0                # bomb sight, px ahead of the craft
const TOP_Y := 16.0
const EXTRA_AT := 40000
const STAGES := [
	{"name": "GREEN REACH", "ground": Color(0.11, 0.3, 0.17), "dark": Color(0.06, 0.2, 0.11), "feat": Color(0.17, 0.43, 0.23), "water": Color(0.14, 0.34, 0.58)},
	{"name": "FROST SEA", "ground": Color(0.09, 0.19, 0.36), "dark": Color(0.06, 0.13, 0.27), "feat": Color(0.8, 0.88, 0.97), "water": Color(0.62, 0.72, 0.85)},
	{"name": "RUST DUNES", "ground": Color(0.58, 0.35, 0.2), "dark": Color(0.44, 0.24, 0.13), "feat": Color(0.68, 0.44, 0.26), "water": Color(0.27, 0.13, 0.08)},
	{"name": "GLASS CITY", "ground": Color(0.07, 0.06, 0.14), "dark": Color(0.03, 0.02, 0.08), "feat": Color(0.3, 0.9, 1.0), "water": Color(0.11, 0.09, 0.24)},
]
# Air foes: radius, hit points, points.
const FOES := {
	"dart": [6.0, 1, 100], "spinner": [6.0, 2, 120], "swoop": [6.5, 1, 150],
	"gunship": [12.0, 8, 500], "carrier": [9.0, 4, 300], "riser": [6.0, 1, 130],
}
# Ground targets: hit points (a bomb does 2), points.
const GROUND := {"turret": [1, 200], "tank": [2, 300], "dome": [2, 150], "depot": [2, 250], "radar": [4, 1000]}

var sy := 0.0                      # distance flown this stage
var me := Vector2(120, 285)
var gun := 1                       # 1..3
var big := false                   # big bombs
var shield := false
var inv := 0.0                     # can't be hit while above 0
var shot_t := 0.0
var bomb_t := 0.0
var shots: Array = []              # {p, v}
var bombs: Array = []              # {x, wy, t, from}
var blasts: Array = []             # {x, wy, r, life}
var foes: Array = []               # air: {k, p, v, hp, a, ...}
var ground: Array = []             # {k, x, wy, hp, cool, vx}
var ebul: Array = []               # {p, v}
var items: Array = []              # {k, p, a}
var events: Array = []             # {d, k, n, x, side}
var boss: Dictionary = {}
var state := "play"                # play / boss / dead / clear
var state_t := 0.0
var banner_t := 0.0
var bits: Array = []
var next_extra := EXTRA_AT
var cleared := 0
var why := ""
var _seed := 0
var _drag_from := Vector2(-1, -1)
var _drag_me := Vector2.ZERO
var _fire_held := false


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "STAGE %d" % level, "GUN %d" % gun]


func over_line() -> String:
	return "stage %d (%s)  ·  %d Wardens downed" % [level, String(STAGES[stage()].name).capitalize(), cleared]


func stage() -> int:
	return (level - 1) % STAGES.size()


func tier() -> int:
	return level - 1


# ---------------------------------------------------------------- difficulty
func bullet_speed() -> float:
	return minf(100.0 + 12.0 * float(tier()), 180.0)


## Foes fire this much more often each stage (a multiplier on their waits).
func fire_mult() -> float:
	return maxf(1.0 - 0.12 * float(tier()), 0.45)


func wave_gap() -> float:
	return maxf(125.0 - 10.0 * float(tier()), 75.0)


func boss_hp() -> Vector2i:
	return Vector2i(45 + 10 * tier(), 90 + 20 * tier())


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	gun = 1
	big = false
	shield = false
	next_extra = EXTRA_AT
	cleared = 0
	_seed = rng.randi()
	_new_stage()


func _new_stage() -> void:
	sy = 0.0
	me = Vector2(120, 285)
	inv = 1.0
	shots.clear()
	bombs.clear()
	blasts.clear()
	foes.clear()
	ebul.clear()
	items.clear()
	boss = {}
	state = "play"
	state_t = 0.0
	banner_t = 2.5
	_build()


## The stage's waves and ground targets, the same every time from its seed.
func _build() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = _seed + level * 7919
	events.clear()
	ground.clear()
	var d := 110.0
	var n := 0
	while d < LEN - 160.0:
		var roll := r.randf()
		var k := "dart"
		if n % 6 == 5:
			k = "carrier"
		elif roll < 0.25:
			k = "dart"
		elif roll < 0.47:
			k = "spinner"
		elif roll < 0.67:
			k = "swoop"
		elif roll < 0.82 and (d > 1000.0 or tier() > 0):
			k = "riser"
		elif d > 700.0 or tier() > 0:
			k = "gunship"
		var cnt := 1
		match k:
			"dart":
				cnt = mini(3 + tier() / 2 + r.randi_range(0, 1), 6)
			"spinner", "swoop":
				cnt = mini(4 + tier() / 2, 6)
			"riser":
				cnt = mini(2 + tier() / 2, 4)
		events.append({"d": d, "k": k, "n": cnt, "x": r.randf_range(40.0, 200.0), "side": -1.0 if r.randf() < 0.5 else 1.0})
		d += r.randf_range(0.7, 1.2) * wave_gap()
		n += 1
	var wy := 260.0
	var depots := 0
	var radar := false
	while wy < LEN + 120.0:
		var m := r.randi_range(1, 3 if tier() > 0 else 2)
		for j in m:
			var roll2 := r.randf()
			var gk := "turret"
			if wy > 400.0 * float(depots + 1):
				gk = "depot"
				depots += 1
			elif not radar and wy > LEN * 0.5:
				gk = "radar"
				radar = true
			elif roll2 < 0.4:
				gk = "turret"
			elif roll2 < 0.7:
				gk = "tank"
			else:
				gk = "dome"
			var x := r.randf_range(24.0, 216.0)
			var gwy2 := wy + float(j) * 18.0
			# Not in the river or the canyon.
			if stage() != 1 and stage() != 3:
				var cx := river_x(gwy2)
				var half := river_w(gwy2) * 0.5 + 12.0
				if absf(x - cx) < half:
					x = cx - half - r.randf_range(0.0, 30.0) if cx > 120.0 else cx + half + r.randf_range(0.0, 30.0)
				x = clampf(x, 14.0, VW - 14.0)
			ground.append({"k": gk, "x": x, "wy": gwy2, "hp": int(GROUND[gk][0]), "cool": r.randf_range(0.5, 2.0),
				"vx": (r.randf_range(14.0, 24.0) * (-1.0 if r.randf() < 0.5 else 1.0)) if gk == "tank" else 0.0})
		wy += r.randf_range(70.0, 130.0) - minf(float(tier()) * 6.0, 30.0)


## Screen y of a world point on the ground.
func gsy(wy: float) -> float:
	return VH - (wy - sy)


## The world y on the ground under a screen y.
func gwy(y: float) -> float:
	return sy + VH - y


func sight() -> Vector2:
	return me + Vector2(0, -SIGHT)


func bomb_r() -> float:
	return 22.0 if big else 14.0


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	banner_t = maxf(banner_t - dt, 0.0)
	sy += SCROLL * dt
	inv = maxf(inv - dt, 0.0)
	match state:
		"play", "boss":
			_control(dt, inp)
		"dead":
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				me = Vector2(120, 285)
				inv = 2.5
				ebul.clear()
				state = "play" if boss.is_empty() else "boss"
		"clear":
			state_t -= dt
			_move_shots(dt)
			if state_t <= 0.0:
				level += 1
				_new_stage()
			return
	_spawn_waves()
	_move_shots(dt)
	_move_bombs(dt)
	_move_foes(dt)
	_move_ground(dt)
	_move_boss(dt)
	_move_bullets(dt)
	_move_items(dt)
	if state == "play" and sy >= LEN and boss.is_empty():
		_start_boss()


func _control(dt: float, inp: ArcadeInput) -> void:
	var d := inp.dir
	if d.length() > 1.0:
		d = d.normalized()
	me += d * ME_SPEED * dt
	# A drag on the game moves the craft with the finger (and fires).
	if inp.pointer_just:
		_drag_from = inp.pointer
		_drag_me = me
	var dragging := inp.pointer_down and _drag_from.x >= 0.0
	if dragging:
		var want := _drag_me + (inp.pointer - _drag_from) * 1.2
		me = me.move_toward(want, ME_SPEED * 2.4 * dt)
	elif not inp.pointer_down:
		_drag_from = Vector2(-1, -1)
	me.x = clampf(me.x, 8.0, VW - 8.0)
	me.y = clampf(me.y, 110.0, VH - 12.0)
	shot_t -= dt
	bomb_t -= dt
	_fire_held = inp.a or dragging
	if _fire_held and shot_t <= 0.0:
		_fire()
	if (inp.b_just or inp.b) and bomb_t <= 0.0:
		_drop()


func _fire() -> void:
	shot_t = SHOT_COOL
	if shots.size() > 40:
		return
	var angs: Array = [[-4.0, 0.0], [4.0, 0.0]]
	match gun:
		2:
			angs = [[-4.0, 0.0], [4.0, 0.0], [0.0, -0.14], [0.0, 0.14]]
		3:
			angs = [[-4.0, 0.0], [4.0, 0.0], [-2.0, -0.12], [2.0, 0.12], [-2.0, -0.24], [2.0, 0.24]]
	for a in angs:
		shots.append({"p": me + Vector2(float(a[0]), -8.0), "v": Vector2(0, -SHOT_SPEED).rotated(float(a[1]))})
	sfx("shoot", 1.7, -14.0)


func _drop() -> void:
	bomb_t = BOMB_COOL
	var s := sight()
	bombs.append({"x": s.x, "wy": gwy(s.y), "t": 0.0, "from": me})
	sfx("launch", 1.6, -8.0)


func _move_shots(dt: float) -> void:
	for s in shots:
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		var p: Vector2 = s.p
		var hit := false
		for f in foes:
			if float(f.a) < 0.0 or bool(f.get("dead", false)):
				continue
			var fr: float = FOES[f.k][0]
			if (f.p as Vector2).distance_squared_to(p) < (fr + 2.0) * (fr + 2.0):
				hit = true
				_hurt_foe(f, 1)
				break
		if not hit and not boss.is_empty():
			hit = _shot_boss(p)
		s["dead"] = hit or p.y < -8.0 or p.x < -8.0 or p.x > VW + 8.0
	shots = shots.filter(func(s: Dictionary) -> bool: return not bool(s.dead))
	foes = foes.filter(func(f: Dictionary) -> bool: return not bool(f.get("dead", false)))


func _hurt_foe(f: Dictionary, n: int) -> void:
	f.hp = int(f.hp) - n
	if int(f.hp) > 0:
		_spark(f.p, WHITE, 2)
		sfx("hit", 1.4, -10.0)
		return
	f.dead = true
	var pts: int = FOES[f.k][2]
	add_score(pts, (f.p as Vector2) + Vector2(0, -8), GOLD if pts >= 300 else CYAN)
	_spark(f.p, Color(1.0, 0.6, 0.3), 12 if String(f.k) == "gunship" else 7)
	sfx("boom", 1.4 if float(FOES[f.k][0]) < 10.0 else 0.9, -5.0)
	if String(f.k) == "carrier":
		_drop_item(f.p)
	_check_extra()


func _move_bombs(dt: float) -> void:
	for b in bombs:
		b.t = float(b.t) + dt
		if float(b.t) >= BOMB_FLIGHT:
			b.dead = true
			_blast(float(b.x), float(b.wy))
	bombs = bombs.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))
	for bl in blasts:
		bl.life = float(bl.life) - dt
	blasts = blasts.filter(func(bl: Dictionary) -> bool: return float(bl.life) > 0.0)


func _blast(x: float, wy: float) -> void:
	var r := bomb_r()
	blasts.append({"x": x, "wy": wy, "r": r, "life": 0.4})
	sfx("boom", 1.7, -8.0)
	for g in ground:
		var d := Vector2(float(g.x) - x, float(g.wy) - wy).length()
		if d < r + 6.0:
			g.hp = int(g.hp) - 2
			if int(g.hp) <= 0:
				g.dead = true
				var pts: int = GROUND[g.k][1]
				var at := Vector2(float(g.x), gsy(float(g.wy)))
				add_score(pts, at + Vector2(0, -8), GOLD)
				_spark(at, Color(1.0, 0.55, 0.25), 8)
				if String(g.k) == "depot":
					_drop_item(at)
				_check_extra()
	ground = ground.filter(func(g: Dictionary) -> bool: return not bool(g.get("dead", false)))


## Gun power first, then big bombs; once you have both, mostly gun power
## again (worth 1,000 then) and now and then a shield.
func _drop_item(at: Vector2) -> void:
	var k := "P"
	if gun >= 2 and not big and rng.randf() < 0.5:
		k = "B"
	elif gun >= 3 and big and not shield and rng.randf() < 0.25:
		k = "S"
	items.append({"k": k, "p": at, "a": 0.0})


# ---------------------------------------------------------------- foes
func _spawn_waves() -> void:
	if state == "clear":
		return
	while not events.is_empty() and sy >= float(events[0].d):
		var ev: Dictionary = events.pop_front()
		var k: String = ev.k
		var n: int = ev.n
		var side: float = ev.side
		for i in n:
			var f := {"k": k, "hp": int(FOES[k][1]) + (tier() / 2 if k == "gunship" else 0), "a": 0.0, "v": Vector2.ZERO, "fired": false, "cool": rng.randf_range(0.8, 1.6)}
			match k:
				"dart":
					f.p = Vector2(float(ev.x), -10.0)
					f.a = -0.28 * float(i)
					f.turn = side
					f.ty = rng.randf_range(90.0, 160.0)
				"spinner":
					f.p = Vector2(float(ev.x), -10.0)
					f.a = -0.35 * float(i)
					f.x0 = clampf(float(ev.x), 50.0, 190.0)
				"swoop":
					f.p = Vector2(-12.0 if side > 0.0 else VW + 12.0, 40.0)
					f.a = -0.3 * float(i)
					f.dir = side
					f.y0 = rng.randf_range(40.0, 90.0)
				"gunship":
					f.p = Vector2(clampf(float(ev.x), 50.0, 190.0), -16.0)
				"riser":
					# Comes up from behind, a warning arrow first.
					f.p = Vector2(clampf(float(ev.x) + 26.0 * float(i) * side, 20.0, 220.0), VH + 14.0)
					f.a = -0.9 - 0.4 * float(i)
				"carrier":
					f.p = Vector2(-14.0 if side > 0.0 else VW + 14.0, 50.0)
					f.dir = side
			foes.append(f)


func _move_foes(dt: float) -> void:
	var leaving := state == "clear"
	for f in foes:
		f.a = float(f.a) + dt
		if float(f.a) < 0.0:
			continue
		var p: Vector2 = f.p
		var p0 := p
		var a: float = f.a
		match String(f.k):
			"dart":
				p.y += 95.0 * dt
				if p.y > float(f.ty):
					p.x += float(f.turn) * 75.0 * dt
				if not bool(f.fired) and p.y > 70.0:
					f.fired = true
					if rng.randf() < 0.7 + 0.1 * float(tier()):
						_aimed(p, 0.0)
						if tier() >= 1:
							_aimed(p, 0.18)
			"spinner":
				p.x = float(f.x0) + 42.0 * sin(a * 3.0)
				p.y += 62.0 * dt
				f.cool = float(f.cool) - dt
				if float(f.cool) <= 0.0 and p.y > 30.0 and p.y < 200.0:
					f.cool = rng.randf_range(1.5, 2.4) * fire_mult()
					_aimed(p, 0.0)
					if tier() >= 2:
						_aimed(p, -0.3)
						_aimed(p, 0.3)
			"swoop":
				p.x += float(f.dir) * 100.0 * dt
				p.y = float(f.y0) + 55.0 * sin(a * 1.8)
				if not bool(f.fired) and absf(p.x - me.x) < 30.0:
					f.fired = true
					_aimed(p, 0.0)
			"gunship":
				if a < 3.0:
					p.y = move_toward(p.y, 78.0, 40.0 * dt)
				elif a < 10.0:
					p.x += 22.0 * cos(a * 0.8) * dt
				else:
					p.y += 35.0 * dt
				f.cool = float(f.cool) - dt
				if float(f.cool) <= 0.0 and p.y > 20.0:
					f.cool = 1.4 * fire_mult()
					var nb := 3 if tier() < 1 else (5 if tier() < 3 else 7)
					for k in nb:
						_aimed(p + Vector2(0, 8), (float(k) - float(nb - 1) * 0.5) * 0.26)
					sfx("laser", 0.7, -10.0)
			"carrier":
				p.x += float(f.dir) * 45.0 * dt
				p.y = 50.0 + 8.0 * sin(a * 2.0)
			"riser":
				p.y -= 150.0 * dt
		if leaving:
			p.y -= 80.0 * dt
		f.p = p
		f.v = (p - p0) / dt
		var out := (p.y > VH + 20.0 and String(f.k) != "riser") or p.y < -40.0 or (a > 1.0 and (p.x < -30.0 or p.x > VW + 30.0))
		if out:
			f.dead = true
		elif state != "dead" and inv <= 0.0 and p.distance_to(me) < float(FOES[f.k][0]) + ME_R:
			f.dead = true
			_spark(p, Color(1.0, 0.6, 0.3), 6)
			_hit_me("crash")
	foes = foes.filter(func(f: Dictionary) -> bool: return not bool(f.get("dead", false)))


## An enemy bullet from p at the craft, turned by ang.
func _aimed(p: Vector2, ang: float) -> void:
	if state == "dead" or state == "clear" or ebul.size() > 70:
		return
	var v := (me - p).normalized() * bullet_speed()
	if v == Vector2.ZERO:
		v = Vector2(0, bullet_speed())
	ebul.append({"p": p, "v": v.rotated(ang), "age": 0.0})


func _move_ground(dt: float) -> void:
	for g in ground:
		var y := gsy(float(g.wy))
		if y < -30.0:
			continue
		if y > VH + 20.0:
			g.dead = true
			continue
		if String(g.k) == "tank":
			g.x = float(g.x) + float(g.vx) * dt
			if float(g.x) < 16.0 or float(g.x) > VW - 16.0:
				g.vx = -float(g.vx)
		if String(g.k) in ["turret", "tank"] and y > 10.0 and y < VH * 0.62:
			g.cool = float(g.cool) - dt
			if float(g.cool) <= 0.0:
				g.cool = rng.randf_range(1.3, 2.1) * fire_mult()
				_aimed(Vector2(float(g.x), y), 0.0)
				if tier() >= 3:
					_aimed(Vector2(float(g.x), y), 0.2)
	ground = ground.filter(func(g: Dictionary) -> bool: return not bool(g.get("dead", false)))


func _move_bullets(dt: float) -> void:
	for b in ebul:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.age = float(b.age) + dt
		var p: Vector2 = b.p
		b["dead"] = p.y > VH + 6.0 or p.y < -6.0 or p.x < -6.0 or p.x > VW + 6.0
		if not bool(b.dead) and state != "dead" and inv <= 0.0 and p.distance_squared_to(me) < (ME_R + 2.0) * (ME_R + 2.0):
			b.dead = true
			_hit_me("shot")
	ebul = ebul.filter(func(b: Dictionary) -> bool: return not bool(b.dead))


func _move_items(dt: float) -> void:
	for it in items:
		it.a = float(it.a) + dt
		it.p = (it.p as Vector2) + Vector2(18.0 * cos(float(it.a) * 2.0), 26.0) * dt
		var p: Vector2 = it.p
		if state != "dead" and p.distance_to(me) < 11.0:
			it.dead = true
			match String(it.k):
				"P":
					if gun < 3:
						gun += 1
						popup("GUN UP", p + Vector2(0, -10), CYAN, 1.0)
					else:
						add_score(1000, p + Vector2(0, -10), GOLD)
				"B":
					big = true
					popup("BIG BOMBS", p + Vector2(0, -10), GOLD, 1.0)
				"S":
					shield = true
					popup("SHIELD", p + Vector2(0, -10), GREEN, 1.0)
			sfx("powerup")
			_check_extra()
		elif p.y > VH + 12.0:
			it.dead = true
	items = items.filter(func(it: Dictionary) -> bool: return not bool(it.get("dead", false)))


func _hit_me(reason: String) -> void:
	if shield:
		shield = false
		inv = 1.5
		_spark(me, GREEN, 10)
		sfx("bounce", 0.6, -4.0)
		return
	why = reason
	lives -= 1
	state = "dead"
	state_t = 1.8
	gun = maxi(gun - 1, 1)
	big = false
	_spark(me, CYAN, 16)
	_spark(me, GOLD, 10)
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
		flash(Color(1.0, 0.6, 0.4), 0.2)


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 120), GREEN, 1.5)


# ---------------------------------------------------------------- the Warden
func _start_boss() -> void:
	var hp := boss_hp()
	boss = {"p": Vector2(120, -50), "l": hp.x, "r": hp.x, "core": hp.y, "a": 0.0, "cool": 1.5, "ring": 2.5, "hurt": 0.0}
	state = "boss"
	banner_t = 2.0
	sfx("warp", 0.6, -4.0)


func pod_pos(side: float) -> Vector2:
	return (boss.p as Vector2) + Vector2(48.0 * side, 6.0)


func core_pos() -> Vector2:
	return (boss.p as Vector2) + Vector2(0, 10)


func core_open() -> bool:
	return int(boss.l) <= 0 and int(boss.r) <= 0


func _move_boss(dt: float) -> void:
	if boss.is_empty():
		return
	boss.a = float(boss.a) + dt
	boss.hurt = maxf(float(boss.hurt) - dt, 0.0)
	var p: Vector2 = boss.p
	var a: float = boss.a
	if a < 3.0:
		p.y = move_toward(p.y, 72.0, 45.0 * dt)
	else:
		p.x = 120.0 + 52.0 * sin((a - 3.0) * 0.6)
	boss.p = p
	if state == "dead" or a < 2.5:
		return
	boss.cool = float(boss.cool) - dt
	if float(boss.cool) <= 0.0:
		boss.cool = 1.1 * fire_mult()
		for side in [-1.0, 1.0]:
			if int(boss[("l" if side < 0.0 else "r")]) > 0:
				_aimed(pod_pos(side) + Vector2(0, 10), -0.1)
				_aimed(pod_pos(side) + Vector2(0, 10), 0.1)
	if core_open():
		boss.ring = float(boss.ring) - dt
		if float(boss.ring) <= 0.0:
			boss.ring = 2.0 * fire_mult()
			var gap := rng.randi_range(0, 9)
			for k in 12:
				if k == gap or k == (gap + 1) % 12:
					continue
				var v := Vector2.from_angle(TAU * float(k) / 12.0 + a) * bullet_speed() * 0.8
				if ebul.size() < 70:
					ebul.append({"p": core_pos(), "v": v, "age": 0.0})
			sfx("laser", 0.5, -8.0)
	if state != "dead" and inv <= 0.0:
		var body := Rect2(p + Vector2(-62, -14), Vector2(124, 30))
		if body.has_point(me):
			_hit_me("warden")


## A player shot against the Warden; true if it hit something.
func _shot_boss(p: Vector2) -> bool:
	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		if int(boss[key]) > 0 and pod_pos(side).distance_to(p) < 13.0:
			boss[key] = int(boss[key]) - 1
			boss.hurt = 0.06
			if int(boss[key]) <= 0:
				add_score(1000, pod_pos(side) + Vector2(0, -10), GOLD)
				_spark(pod_pos(side), Color(1.0, 0.6, 0.3), 14)
				sfx("boom", 0.8, -3.0)
				if core_open():
					popup("THE CORE IS OPEN", Vector2(VW * 0.5, 130), PINK, 1.5)
			return true
	if core_pos().distance_to(p) < 14.0:
		if core_open():
			boss.core = int(boss.core) - 1
			boss.hurt = 0.06
			if int(boss.core) <= 0:
				_win_stage()
		else:
			_spark(p, Color(0.6, 0.7, 1.0), 1)
		return true
	return false


func _win_stage() -> void:
	var at := core_pos()
	add_score(3000 + 1000 * tier(), at + Vector2(0, -14), GOLD)
	for k in 4:
		_spark(at + Vector2(rng.randf_range(-50, 50), rng.randf_range(-12, 12)), Color(1.0, 0.6, 0.3), 12)
	boss = {}
	ebul.clear()
	cleared += 1
	state = "clear"
	state_t = 3.5
	popup("STAGE CLEAR", Vector2(VW * 0.5, 140), GOLD, 3.0)
	sfx("win")
	if not reduced:
		shake(4.0, 0.6)
		flash(Color(1.0, 0.85, 0.5), 0.3)
	_check_extra()


func _spark(p: Vector2, c: Color, n: int) -> void:
	if reduced:
		n = mini(n, 4)
	for k in n:
		bits.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0), "life": rng.randf_range(0.3, 0.7), "c": c})


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) * 0.93
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Holds FIRE, keeps under the lowest air foe (or a Warden pod), slides the
## bomb sight over ground targets and drops when one is under it, grabs
## power-ups, and every 0.07 to 0.12 s tries nine moves 0.5 s ahead against
## where bullets and foes will be. Now and then it overlooks a bullet.
var _think := 0.0
var _move := Vector2.ZERO
var _bomb_now := false
const LAPSE := 0.1
const REACT := 0.25                # the bot notices a bullet this long after it's fired


func bot(inp: ArcadeInput) -> void:
	if state != "play" and state != "boss":
		return
	inp.a = true
	_think -= STEP
	if _think <= 0.0:
		_think = rng.randf_range(0.1, 0.16)
		_plan()
	inp.dir = _move
	if _bomb_now and bomb_t <= 0.0:
		inp.b = true
		inp.b_just = true
		_bomb_now = false


func _plan() -> void:
	var tx := me.x
	var ty := 268.0
	var air := false
	var low := -1000.0
	for f in foes:
		var fp: Vector2 = f.p
		if float(f.a) >= 0.0 and fp.y > 0.0 and fp.y < me.y - 24.0 and fp.y > low:
			low = fp.y
			tx = fp.x + (f.v as Vector2).x * 0.3
			air = true
	if not boss.is_empty() and float(boss.a) > 2.0:
		air = true
		if core_open():
			tx = core_pos().x
		else:
			var side := -1.0 if int(boss.l) > 0 else 1.0
			if int(boss.l) > 0 and int(boss.r) > 0 and absf(pod_pos(1.0).x - me.x) < absf(pod_pos(-1.0).x - me.x):
				side = 1.0
			tx = pod_pos(side).x
		ty = 285.0
	# Ground targets: line the sight up with the nearest one ahead.
	var best_d := 9999.0
	_bomb_now = false
	var s := sight()
	for g in ground:
		var gp := Vector2(float(g.x), gsy(float(g.wy)))
		if gp.y < 20.0 or gp.y > me.y - 30.0:
			continue
		# Where it'll be when a bomb dropped now lands: the bomb hits the
		# ground point under the sight, so a target under the sight now is hit.
		if gp.distance_to(s) < bomb_r() + 3.0 and rng.randf() > 0.15:
			_bomb_now = true
		var dd := absf(gp.x - me.x) + absf(gp.y + SIGHT - me.y) * 0.5
		if dd < best_d:
			best_d = dd
			if not air:
				tx = gp.x
				ty = clampf(gp.y + SIGHT, 150.0, 300.0)
	for it in items:
		var ip: Vector2 = it.p
		if ip.y > 90.0:
			tx = ip.x
			ty = clampf(ip.y + 16.0, 150.0, 300.0)
			break
	var best_s := -99999.0
	var best_m := Vector2.ZERO
	# Only what could reach the craft in the next half second, and only
	# bullets it has had time to notice; now and then it overlooks one.
	var near_b: Array = []
	for b in ebul:
		if float(b.age) >= REACT and (b.p as Vector2).distance_to(me) < 50.0 + (b.v as Vector2).length() * 0.5:
			near_b.append(b)
	if not near_b.is_empty() and rng.randf() < LAPSE * float(near_b.size()):
		near_b.remove_at(rng.randi_range(0, near_b.size() - 1))
	var near_f: Array = []
	for f in foes:
		if (f.p as Vector2).distance_to(me) < 50.0 + (f.v as Vector2).length() * 0.5 + 12.0:
			near_f.append(f)
	for m in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-0.71, -0.71), Vector2(0.71, -0.71), Vector2(-0.71, 0.71), Vector2(0.71, 0.71)]:
		var danger := 40.0
		var p := me
		for k in range(1, 7):
			var tt := float(k) * 0.08
			p = me + (m as Vector2) * ME_SPEED * tt
			p.x = clampf(p.x, 8.0, VW - 8.0)
			p.y = clampf(p.y, 110.0, VH - 12.0)
			for b in near_b:
				var q: Vector2 = (b.p as Vector2) + (b.v as Vector2) * tt
				danger = minf(danger, p.distance_to(q) - ME_R - 2.0)
			for f in near_f:
				if float(f.a) + tt >= 0.0:
					var q2: Vector2 = (f.p as Vector2) + (f.v as Vector2) * tt
					danger = minf(danger, p.distance_to(q2) - float(FOES[f.k][0]) - ME_R)
			if not boss.is_empty() and Rect2((boss.p as Vector2) + Vector2(-66, -18), Vector2(132, 38)).has_point(p):
				danger = -5.0
		var sc := minf(danger, 14.0) - absf(p.x - tx) * 0.06 - absf(p.y - ty) * 0.03
		if danger < 3.0:
			sc -= 100.0
		if sc > best_s:
			best_s = sc
			best_m = m
	_move = best_m


# ---------------------------------------------------------------- drawing
func background() -> Color:
	return STAGES[stage()].dark


func _h(a: int, b: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ (_seed & 0xffff)) % 1000


func draw_game() -> void:
	_draw_terrain()
	_draw_ground_things()
	for bl in blasts:
		var f := 1.0 - float(bl.life) / 0.4
		var c := Vector2(float(bl.x), gsy(float(bl.wy)))
		draw_circle(c, float(bl.r) * (0.4 + 0.6 * f), Color(1.0, 0.6, 0.25, 0.45 * (1.0 - f)))
		draw_arc(c, float(bl.r) * (0.5 + 0.5 * f), 0.0, TAU, 20, Color(1.0, 0.85, 0.5, 1.0 - f), 1.5)
	for b in bombs:
		var f2 := clampf(float(b.t) / BOMB_FLIGHT, 0.0, 1.0)
		var to := Vector2(float(b.x), gsy(float(b.wy)))
		var at := (b.from as Vector2).lerp(to, f2)
		draw_circle(at, 2.6 - 1.2 * f2, Color(0.95, 0.9, 0.6))
	for it in items:
		_draw_item(it)
	if state == "play" or state == "boss" or state == "clear":
		_draw_me_shadow()
	for f in foes:
		if float(f.a) >= 0.0:
			_draw_foe(f)
		elif String(f.k) == "riser" and float(f.a) > -0.9 and (reduced or int(t * 8.0) % 2 == 0):
			# A warning at the bottom edge before a riser comes up.
			var wx: float = (f.p as Vector2).x
			draw_colored_polygon(PackedVector2Array([Vector2(wx, VH - 14.0), Vector2(wx - 5.0, VH - 6.0), Vector2(wx + 5.0, VH - 6.0)]), Color(1.0, 0.55, 0.2, 0.9))
	if not boss.is_empty():
		_draw_boss()
	for s in shots:
		var p: Vector2 = s.p
		draw_line(p, p + (s.v as Vector2).normalized() * 6.0, Color(0.6, 1.0, 1.0), 2.0)
	for b in ebul:
		var p2: Vector2 = b.p
		draw_circle(p2, 2.6, Color(1.0, 0.35, 0.5, 0.5))
		draw_circle(p2, 1.5, Color(1.0, 0.85, 0.9))
	if state == "play" or state == "boss" or state == "clear":
		if inv <= 0.0 or reduced or int(t * 12.0) % 2 == 0:
			_draw_me()
		if state != "clear":
			_draw_sight()
	for b in bits:
		var a := clampf(float(b.life) * 2.5, 0.0, 1.0)
		draw_rect(Rect2((b.p as Vector2) - Vector2(1, 1), Vector2(2, 2)), Color(b.c as Color, a))
	if state == "clear" and state_t < 1.6:
		draw_rect(Rect2(0, 0, VW, VH), Color(0, 0, 0, clampf((1.6 - state_t) / 1.2, 0.0, 1.0)))
	_draw_hud()


func _draw_terrain() -> void:
	var st: Dictionary = STAGES[stage()]
	draw_rect(Rect2(0, 0, VW, VH), st.ground)
	match stage():
		0:
			_terrain_reach(st)
		1:
			_terrain_sea(st)
		2:
			_terrain_dunes(st)
		3:
			_terrain_city(st)


func river_x(wy: float) -> float:
	return 120.0 + 58.0 * sin(wy * 0.0045 + 1.3) + 20.0 * sin(wy * 0.013)


func river_w(wy: float) -> float:
	return 30.0 + 8.0 * sin(wy * 0.009)


## A winding band (the Reach's river, the Dunes' canyon).
func _band(c: Color, edge: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var y := -16.0
	while y <= VH + 16.0:
		var wy := gwy(y)
		var cx := river_x(wy)
		var w := river_w(wy)
		left.append(Vector2(cx - w * 0.5, y))
		right.append(Vector2(cx + w * 0.5, y))
		y += 16.0
	var poly := left.duplicate()
	for k in range(right.size() - 1, -1, -1):
		poly.append(right[k])
	draw_colored_polygon(poly, c)
	draw_polyline(left, edge, 2.0)
	draw_polyline(right, edge, 2.0)


func _terrain_reach(st: Dictionary) -> void:
	_band(st.water, Color(0.55, 0.5, 0.32))
	var r0 := int(floor(sy / 20.0))
	for row in range(r0, r0 + 18):
		var y := gsy(float(row) * 20.0)
		for col in 8:
			var h := _h(row, col)
			if h > 380:
				continue
			var x := 15.0 + float(col) * 30.0 + float(h % 13) - 6.0
			var wy := float(row) * 20.0
			if absf(x - river_x(wy)) < river_w(wy) * 0.5 + 8.0:
				continue
			var rr := 4.0 + float(h % 4)
			draw_circle(Vector2(x + 1.5, y + 2.0), rr, st.dark)
			draw_circle(Vector2(x, y), rr, st.feat)


func _terrain_sea(st: Dictionary) -> void:
	var r0 := int(floor(sy / 40.0))
	for row in range(r0, r0 + 10):
		var y := gsy(float(row) * 40.0)
		for col in 4:
			var h := _h(row, col)
			if h > 470:
				draw_line(Vector2(20.0 + float(col) * 60.0 + float(h % 30), y), Vector2(32.0 + float(col) * 60.0 + float(h % 30), y), Color(st.water, 0.25), 1.0)
				continue
			var c := Vector2(30.0 + float(col) * 60.0 + float(h % 21) - 10.0, y)
			var pts := PackedVector2Array()
			for k in 7:
				var rr := 9.0 + float((h / (k + 1)) % 9)
				pts.append(c + Vector2.from_angle(TAU * float(k) / 7.0 + float(h)) * rr)
			draw_colored_polygon(pts, st.feat)
			pts.append(pts[0])
			draw_polyline(pts, st.water, 1.5)


func _terrain_dunes(st: Dictionary) -> void:
	_band(st.water, st.dark)
	var r0 := int(floor(sy / 16.0))
	for row in range(r0, r0 + 22):
		var y := gsy(float(row) * 16.0)
		var pts := PackedVector2Array()
		var x := 0.0
		while x <= VW:
			pts.append(Vector2(x, y + 4.0 * sin(x * 0.045 + float(row) * 1.7)))
			x += 24.0
		draw_polyline(pts, st.feat if row % 2 == 0 else st.dark, 1.5)


func _terrain_city(st: Dictionary) -> void:
	var r0 := int(floor(sy / 40.0))
	for row in range(r0, r0 + 10):
		var y := gsy(float(row) * 40.0)
		draw_line(Vector2(0, y + 20.0), Vector2(VW, y + 20.0), Color(st.feat, 0.18), 3.0)
		for col in 6:
			var h := _h(row, col)
			var rect := Rect2(Vector2(5.0 + float(col) * 40.0, y - 14.0), Vector2(28.0 - float(h % 8), 26.0 - float(h % 6)))
			draw_rect(rect, st.water)
			draw_rect(rect, Color(st.feat, 0.45), false, 1.0)
			if h % 3 == 0:
				draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(4, 3)), Color(1.0, 0.85, 0.5, 0.8))
	for col in 7:
		draw_line(Vector2(float(col) * 40.0 + 1.0, 0), Vector2(float(col) * 40.0 + 1.0, VH), Color(st.feat, 0.15), 2.0)


func _draw_ground_things() -> void:
	for g in ground:
		var y := gsy(float(g.wy))
		if y < -20.0 or y > VH + 20.0:
			continue
		var p := Vector2(float(g.x), y)
		var aim := (me - p).normalized()
		draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), Color(0.2, 0.2, 0.26))
		draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), Color(0.45, 0.45, 0.55), false, 1.0)
		match String(g.k):
			"turret":
				draw_circle(p, 5.0, Color(0.6, 0.62, 0.7))
				draw_line(p, p + aim * 8.0, Color(0.85, 0.85, 0.95), 2.0)
				draw_circle(p, 2.0, RED)
			"tank":
				draw_rect(Rect2(p - Vector2(7, 5), Vector2(14, 10)), Color(0.45, 0.5, 0.35))
				draw_line(p + Vector2(-7, -5), p + Vector2(7, -5), Color(0.2, 0.2, 0.2), 1.5)
				draw_line(p + Vector2(-7, 5), p + Vector2(7, 5), Color(0.2, 0.2, 0.2), 1.5)
				draw_circle(p, 3.5, Color(0.6, 0.66, 0.45))
				draw_line(p, p + aim * 8.0, Color(0.8, 0.85, 0.7), 2.0)
			"dome":
				draw_circle(p, 6.5, Color(0.4, 0.6, 0.8))
				draw_arc(p, 5.0, PI * 1.1, PI * 1.6, 8, Color(0.85, 0.95, 1.0), 1.5)
			"depot":
				draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color(0.75, 0.55, 0.2))
				draw_line(p + Vector2(-4, 0), p + Vector2(4, 0), GOLD, 2.0)
				draw_line(p + Vector2(0, -4), p + Vector2(0, 4), GOLD, 2.0)
			"radar":
				var a := 0.0 if reduced else t * 2.0
				draw_circle(p, 3.0, Color(0.7, 0.7, 0.8))
				draw_arc(p, 7.0, a, a + 2.2, 10, Color(0.9, 0.95, 1.0), 2.0)
				draw_line(p, p + Vector2.from_angle(a + 1.1) * 8.0, GREEN, 1.0)
				if int(g.hp) <= 2:
					draw_line(p + Vector2(-5, -5), p + Vector2(4, 5), Color(0.1, 0.1, 0.12), 1.2)


func _draw_item(it: Dictionary) -> void:
	var p: Vector2 = it.p
	var c := CYAN
	match String(it.k):
		"B":
			c = GOLD
		"S":
			c = GREEN
	var pulse := 1.0 if reduced else 0.75 + 0.25 * sin(float(it.a) * 8.0)
	glow_circle(p, 6.5, Color(c, 0.35 * pulse), true)
	draw_arc(p, 6.5, 0.0, TAU, 16, c, 1.5)
	text(String(it.k), p + Vector2(0, 3.0), 8, WHITE, 0.5, false)


func _draw_foe(f: Dictionary) -> void:
	var p: Vector2 = f.p
	var a: float = f.a
	match String(f.k):
		"dart":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, 8), p + Vector2(-6, -6), p + Vector2(0, -2), p + Vector2(6, -6)]), PINK)
			draw_circle(p + Vector2(0, 1), 1.6, WHITE)
		"spinner":
			var r := 0.0 if reduced else a * 9.0
			for k in 3:
				draw_line(p, p + Vector2.from_angle(r + TAU * float(k) / 3.0) * 7.0, GREEN, 2.0)
			draw_circle(p, 3.0, Color(0.2, 0.6, 0.3))
		"swoop":
			var dx := signf((f.v as Vector2).x) if (f.v as Vector2).x != 0.0 else 1.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(8 * dx, 0), p + Vector2(-6 * dx, -6), p + Vector2(-3 * dx, 0), p + Vector2(-6 * dx, 6)]), VIOLET)
			draw_circle(p, 1.8, WHITE)
		"gunship":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -6), p + Vector2(14, -6), p + Vector2(10, 6), p + Vector2(0, 12), p + Vector2(-10, 6)]), Color(0.5, 0.45, 0.55))
			draw_rect(Rect2(p + Vector2(-18, -2), Vector2(36, 4)), Color(0.35, 0.3, 0.4))
			draw_circle(p + Vector2(0, 2), 4.0, RED if int(f.hp) <= 2 else GOLD)
		"riser":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(-6, 6), p + Vector2(0, 3), p + Vector2(6, 6)]), Color(1.0, 0.55, 0.2))
			draw_circle(p + Vector2(0, -1), 1.6, WHITE)
		"carrier":
			var blink := 1.0 if reduced else 0.6 + 0.4 * sin(a * 10.0)
			draw_circle(p, 8.0, Color(0.85, 0.9, 1.0))
			draw_arc(p, 10.0, 0.0, TAU, 18, Color(CYAN, blink), 2.0)
			draw_circle(p, 3.5, CYAN)


func _draw_boss() -> void:
	var p: Vector2 = boss.p
	var hurt: bool = float(boss.hurt) > 0.0
	var hull := Color(0.36, 0.3, 0.46).lerp(WHITE, 0.3 if hurt else 0.0)
	# Engines at the back (the top), glowing.
	for ex in [-30.0, -12.0, 12.0, 30.0]:
		var fl := 0.0 if reduced else 2.0 * sin(t * 30.0 + ex)
		draw_rect(Rect2(p + Vector2(ex - 4.0, -22.0), Vector2(8, 8)), Color(0.25, 0.22, 0.3))
		draw_colored_polygon(PackedVector2Array([p + Vector2(ex - 3.0, -22.0), p + Vector2(ex + 3.0, -22.0), p + Vector2(ex, -28.0 - fl)]), Color(0.5, 0.8, 1.0, 0.85))
	var hullp := PackedVector2Array([p + Vector2(-62, -6), p + Vector2(-30, -16), p + Vector2(30, -16), p + Vector2(62, -6), p + Vector2(52, 12), p + Vector2(18, 18), p + Vector2(-18, 18), p + Vector2(-52, 12)])
	draw_colored_polygon(hullp, hull)
	hullp.append(hullp[0])
	draw_polyline(hullp, Color(0.7, 0.6, 0.9), 1.5)
	draw_line(p + Vector2(-50, 0), p + Vector2(50, 0), Color(0.2, 0.16, 0.26), 2.0)
	for k in 9:
		var lx := -40.0 + 10.0 * float(k)
		var on := reduced or (int(t * 6.0) + k) % 3 != 0
		draw_rect(Rect2(p + Vector2(lx - 1.0, -9.0), Vector2(2, 2)), GOLD if on else Color(0.4, 0.3, 0.2))
	for side in [-1.0, 1.0]:
		var hp: int = boss[("l" if side < 0.0 else "r")]
		var pp := pod_pos(side)
		if hp > 0:
			draw_circle(pp, 11.0, Color(0.4, 0.35, 0.45))
			draw_circle(pp, 6.0, GOLD if hp > 4 else RED)
			draw_line(pp, pp + Vector2(0, 12), Color(0.8, 0.8, 0.9), 3.0)
		else:
			draw_circle(pp, 9.0, Color(0.15, 0.12, 0.15))
	var cp := core_pos()
	if core_open():
		var pulse := 1.0 if reduced else 0.7 + 0.3 * sin(float(boss.a) * 9.0)
		glow_circle(cp, 9.0, Color(PINK, pulse), true)
	else:
		draw_circle(cp, 10.0, Color(0.32, 0.3, 0.4))
		draw_line(cp + Vector2(-9, 0), cp + Vector2(9, 0), Color(0.6, 0.6, 0.7), 1.5)
		draw_line(cp + Vector2(0, -9), cp + Vector2(0, 9), Color(0.6, 0.6, 0.7), 1.5)
	# Its health along the top.
	var hp2 := boss_hp()
	var full := float(hp2.x * 2 + hp2.y)
	var left := float(maxi(int(boss.l), 0) + maxi(int(boss.r), 0) + int(boss.core))
	draw_rect(Rect2(40, TOP_Y + 3.0, 160, 4), Color(0.2, 0.1, 0.15))
	draw_rect(Rect2(40, TOP_Y + 3.0, 160.0 * left / full, 4), PINK)


func _ship(at: Vector2, c: Color, s: float) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(0, -9), Vector2(-8, 6), Vector2(-2, 4), Vector2(0, 7), Vector2(2, 4), Vector2(8, 6)]:
		pts.append(at + (v as Vector2) * s)
	draw_colored_polygon(pts, c)


func _draw_me_shadow() -> void:
	_ship(me + Vector2(9, 14), Color(0, 0, 0, 0.3), 0.8)


func _draw_me() -> void:
	if not reduced:
		var fl := 3.0 + 2.0 * sin(t * 40.0)
		draw_colored_polygon(PackedVector2Array([me + Vector2(-2, 6), me + Vector2(2, 6), me + Vector2(0, 6.0 + fl)]), Color(1.0, 0.7, 0.3))
	_ship(me, Color(0.85, 0.92, 1.0), 1.0)
	draw_line(me + Vector2(-8, 6), me + Vector2(-2, 4), CYAN, 1.2)
	draw_line(me + Vector2(8, 6), me + Vector2(2, 4), CYAN, 1.2)
	draw_circle(me + Vector2(0, -2), 1.8, CYAN)
	if shield:
		draw_arc(me, 12.0, 0.0, TAU, 20, Color(GREEN, 0.8), 1.5)


func _draw_sight() -> void:
	var s := sight()
	var on := false
	for g in ground:
		if Vector2(float(g.x), gsy(float(g.wy))).distance_to(s) < bomb_r() + 3.0:
			on = true
			break
	var c := Color(1.0, 0.35, 0.35, 0.95) if on else Color(1, 1, 1, 0.45)
	draw_arc(s, 5.0, 0.0, TAU, 14, c, 1.0)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(s + (d as Vector2) * 3.0, s + (d as Vector2) * 7.0, c, 1.0)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, VW, TOP_Y), Color(0, 0, 0, 0.55))
	text(UiKit.num(score), Vector2(5, 11), 9, CYAN)
	for k in mini(lives, 5):
		_ship(Vector2(98.0 + 10.0 * float(k), 8.5), Color(0.85, 0.92, 1.0), 0.45)
	for k in 3:
		draw_rect(Rect2(160.0 + 6.0 * float(k), 5, 4, 6), CYAN if k < gun else Color(0.25, 0.3, 0.4))
	if big:
		draw_circle(Vector2(186, 8), 3.0, GOLD)
	text("S%d" % level, Vector2(VW - 5.0, 11), 7, WHITE, 1.0, false)
	if banner_t > 0.0:
		var a := clampf(banner_t * 2.0, 0.0, 1.0)
		if state == "boss":
			text("WARNING", Vector2(VW * 0.5, 120), 16, Color(RED, a), 0.5)
			text("THE WARDEN APPROACHES", Vector2(VW * 0.5, 138), 8, Color(WHITE, a), 0.5, false)
		else:
			text("STAGE %d" % level, Vector2(VW * 0.5, 130), 16, Color(GOLD, a), 0.5)
			text(String(STAGES[stage()].name), Vector2(VW * 0.5, 148), 9, Color(WHITE, a), 0.5, false)

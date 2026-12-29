extends ArcadeGame
## Swarm Arena (twin-stick arena style). Move with one stick and shoot with
## the other to survive waves of robots in a sealed arena, and pick up the
## stranded space pups for a bonus that grows with each one. The arena,
## robots, pups and look are this game's own.

const VW := 320.0
const VH := 240.0
const ARENA := Rect2(10, 26, 300, 206)    # the walls (inside edge)
const ME_R := 4.0
const SZ := 1.2                           # drawing size of you, drones and zappers
const ME_SPEED := 92.0
const SHOT_SPEED := 340.0
const FIRE_COOL := 0.095
const MAX_SHOTS := 7
const SAFE_R := 62.0                      # no robot starts this close to the middle
const EXTRA_AT := 40000
const PUP_PTS := [1000, 2000, 3000, 4000, 5000]
const KINDS := {
	# r: size, hp, pts, speed
	"drone": {"r": 4.5, "hp": 1, "pts": 100},
	"zapper": {"r": 5.0, "hp": 1, "pts": 150},
	"nest": {"r": 7.0, "hp": 4, "pts": 500},
	"ironhide": {"r": 7.0, "hp": 7, "pts": 300},
	"node": {"r": 3.5, "hp": 1, "pts": 25},
}

var me := Vector2(160, 129)
var aim_dir := Vector2.RIGHT
var walk_dir := Vector2.RIGHT
var bots: Array = []          # robots {kind, p, v, hp, t, think, fire_t, made, id, hit_t}
var pups: Array = []          # {p, v, t, think, kind}
var shots: Array = []         # {p, v}
var sparks: Array = []        # robot shots {p, v, t}
var parts: Array = []
var state := "intro"          # intro / play / dead / clear
var state_t := 0.0
var fire_cool := 0.0
var pup_n := 0                # pups picked up this wave (the bonus grows with it)
var next_extra := EXTRA_AT
var bonus_line := ""
var wave_intro := true        # the intro is a new wave's (not a return after losing a life)
var zapped := 0
var saved := 0
var _id := 0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0.02, 0.01, 0.05)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "WAVE %d" % level]


func over_line() -> String:
	return "%d robots zapped  ·  %d pups saved  ·  wave %d" % [zapped, saved, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	zapped = 0
	saved = 0
	_start_wave()


func wave_counts(w: int) -> Dictionary:
	return {
		"drone": mini(14 + 4 * (w - 1), 46),
		"zapper": 0 if w < 2 else mini(2 + (w - 2), 10),
		"nest": 0 if w < 3 else mini(1 + (w - 3) / 2, 4),
		"ironhide": 0 if w < 3 else mini(1 + (w - 3) / 2, 4),
		"node": mini(5 + w, 14),
		"pup": mini(3 + w / 2, 7),
	}


func _start_wave() -> void:
	bots.clear()
	pups.clear()
	shots.clear()
	sparks.clear()
	pup_n = 0
	me = ARENA.get_center()
	var n := wave_counts(level)
	for k in ["node", "drone", "zapper", "nest", "ironhide"]:
		for i in int(n[k]):
			_add_bot(k, _away_spot(SAFE_R + (25.0 if k == "nest" else 0.0)))
	for i in int(n.pup):
		pups.append({"p": _away_spot(30.0), "v": Vector2.ZERO, "t": rng.randf() * 5.0, "think": 0.0})
	state = "intro"
	state_t = 1.6
	wave_intro = true
	sfx("level")


func _add_bot(kind: String, p: Vector2) -> Dictionary:
	_id += 1
	var b := {"kind": kind, "p": p, "v": Vector2.ZERO, "hp": int(KINDS[kind].hp), "t": rng.randf() * 10.0,
		"think": rng.randf_range(0.0, 0.6), "fire_t": rng.randf_range(1.5, 3.5), "made": 0, "id": _id, "hit_t": 0.0, "born": 0.0}
	if kind == "zapper":
		var a := rng.randf() * TAU
		b.v = Vector2(cos(a), sin(a)) * _zapper_speed()
	bots.append(b)
	return b


## A random spot in the arena at least `gap` from the player.
func _away_spot(gap: float) -> Vector2:
	var p := me
	for k in 60:
		p = Vector2(rng.randf_range(ARENA.position.x + 8.0, ARENA.end.x - 8.0), rng.randf_range(ARENA.position.y + 8.0, ARENA.end.y - 8.0))
		if p.distance_to(me) >= gap:
			return p
	return p


func _drone_speed() -> float:
	return minf(20.0 + 3.0 * float(level - 1), 54.0)


func _zapper_speed() -> float:
	return minf(55.0 + 3.5 * float(level - 1), 92.0)


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	for b in bots:
		b.born = float(b.born) + dt
	match state:
		"intro":
			state_t -= dt
			_move_me(dt, inp)
			if state_t <= 0.0:
				state = "play"
		"play":
			_move_me(dt, inp)
			_fire(dt, inp)
			_move_shots(dt)
			_move_bots(dt)
			_move_pups(dt)
			_hits()
			if state == "play" and _left() == 0:
				_wave_clear()
		"dead":
			_move_shots(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_respawn()
		"clear":
			_move_pups(dt)
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_start_wave()


## Robots still to beat (electro nodes don't count).
func _left() -> int:
	var n := 0
	for b in bots:
		if String(b.kind) != "node":
			n += 1
	return n


func _move_me(dt: float, inp: ArcadeInput) -> void:
	var d := inp.dir.limit_length(1.0)
	if d.length() > 0.2:
		walk_dir = d.normalized()
	me += d * ME_SPEED * dt
	me.x = clampf(me.x, ARENA.position.x + ME_R, ARENA.end.x - ME_R)
	me.y = clampf(me.y, ARENA.position.y + ME_R, ARENA.end.y - ME_R)


## Where the player is shooting this step (zero when not shooting).
func shoot_dir(inp: ArcadeInput) -> Vector2:
	if inp.aim.length() > 0.3:
		return inp.aim.normalized()
	if inp.pointer_down and inp.pointer.x >= 0.0:
		var to := inp.pointer - me
		if to.length() > 2.0:
			return to.normalized()
	if inp.a:
		return walk_dir
	return Vector2.ZERO


func _fire(dt: float, inp: ArcadeInput) -> void:
	fire_cool -= dt
	var d := shoot_dir(inp)
	if d == Vector2.ZERO:
		return
	aim_dir = d
	if fire_cool <= 0.0 and shots.size() < MAX_SHOTS:
		fire_cool = FIRE_COOL
		shots.append({"p": me + d * 5.0, "v": d * SHOT_SPEED})
		sfx("laser", 1.3 + rng.randf_range(-0.05, 0.05), -10.0)


func _move_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var p: Vector2 = Vector2(s.p) + Vector2(s.v) * dt
		s.p = p
		if not ARENA.has_point(p):
			_spark(p, CYAN, 3)
			shots.remove_at(i)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.t = float(s.t) - dt
		var p: Vector2 = Vector2(s.p) + Vector2(s.v) * dt
		s.p = p
		if not ARENA.has_point(p) or float(s.t) <= 0.0:
			sparks.remove_at(i)


func _move_bots(dt: float) -> void:
	var count := {}
	for b in bots:
		count[b.kind] = int(count.get(b.kind, 0)) + 1
	for b in bots.duplicate():
		if not bots.has(b):
			continue
		b.t = float(b.t) + dt
		b.hit_t = maxf(float(b.hit_t) - dt, 0.0)
		var p: Vector2 = b.p
		match String(b.kind):
			"drone":
				# Shuffles towards you, picking a new heading now and then.
				b.think = float(b.think) - dt
				if float(b.think) <= 0.0:
					b.think = rng.randf_range(0.3, 0.9)
					var to := (me - p).normalized().rotated(rng.randf_range(-0.6, 0.6))
					b.v = to * _drone_speed() * rng.randf_range(0.8, 1.15)
			"zapper":
				# Fast and straight, bouncing off the walls, turning your way now and then.
				b.think = float(b.think) - dt
				if float(b.think) <= 0.0:
					b.think = rng.randf_range(1.2, 2.4)
					var to := (me - p).normalized().rotated(rng.randf_range(-0.9, 0.9))
					b.v = to * _zapper_speed()
				b.fire_t = float(b.fire_t) - dt
				if float(b.fire_t) <= 0.0:
					b.fire_t = maxf(2.5 - 0.15 * float(level), 0.9) * rng.randf_range(0.8, 1.3)
					if p.distance_to(me) > 30.0:
						var to := (me - p).normalized().rotated(rng.randf_range(-0.15, 0.15))
						sparks.append({"p": p, "v": to * minf(72.0 + 4.0 * float(level), 120.0), "t": 5.0})
						sfx("shoot", 1.5, -14.0)
			"nest":
				# Builds a drone every few seconds.
				b.fire_t = float(b.fire_t) - dt
				if float(b.fire_t) <= 0.0:
					b.fire_t = rng.randf_range(3.5, 5.0)
					if int(b.made) < 6 and int(count.get("drone", 0)) < 60:
						b.made = int(b.made) + 1
						var a := rng.randf() * TAU
						var nb := _add_bot("drone", p + Vector2(cos(a), sin(a)) * 10.0)
						nb.think = 0.5
						sfx("pop", 0.7, -10.0)
			"ironhide":
				# Plods after the nearest pup (or you), knocked back a little by every hit.
				var goal := me
				var best := INF
				for q in pups:
					var d := Vector2(q.p).distance_to(p)
					if d < best:
						best = d
						goal = q.p
				var want := (goal - p).normalized() * minf(16.0 + 1.0 * float(level), 26.0)
				b.v = Vector2(b.v).lerp(want, 1.0 - exp(-2.0 * dt))
		p += Vector2(b.v) * dt
		var r := float(KINDS[b.kind].r)
		if p.x < ARENA.position.x + r or p.x > ARENA.end.x - r:
			b.v = Vector2(-Vector2(b.v).x, Vector2(b.v).y)
		if p.y < ARENA.position.y + r or p.y > ARENA.end.y - r:
			b.v = Vector2(Vector2(b.v).x, -Vector2(b.v).y)
		p.x = clampf(p.x, ARENA.position.x + r, ARENA.end.x - r)
		p.y = clampf(p.y, ARENA.position.y + r, ARENA.end.y - r)
		b.p = p


func _move_pups(dt: float) -> void:
	for q in pups:
		q.t = float(q.t) + dt
		q.think = float(q.think) - dt
		if float(q.think) <= 0.0:
			q.think = rng.randf_range(0.6, 1.8)
			q.v = Vector2.ZERO if rng.randf() < 0.3 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 20.0)
		var p: Vector2 = Vector2(q.p) + Vector2(q.v) * dt
		if not ARENA.grow(-6.0).has_point(p):
			q.v = -Vector2(q.v)
			p = Vector2(q.p)
		q.p = p


func _hits() -> void:
	# Your shots.
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var sp: Vector2 = s.p
		for b in bots:
			var r := float(KINDS[b.kind].r) + 1.5
			if sp.distance_squared_to(Vector2(b.p)) < r * r:
				shots.remove_at(i)
				_hurt(b, Vector2(s.v).normalized())
				break
	# Pups: picked up by you, flattened by an Ironhide.
	for q in pups.duplicate():
		var qp: Vector2 = q.p
		if qp.distance_to(me) < ME_R + 5.0:
			pups.erase(q)
			var pts := int(PUP_PTS[mini(pup_n, PUP_PTS.size() - 1)])
			pup_n += 1
			saved += 1
			add_score(pts, qp + Vector2(0, -8), GREEN)
			_check_extra()
			_spark(qp, GREEN, 10)
			sfx("powerup")
			continue
		for b in bots:
			if String(b.kind) == "ironhide" and qp.distance_to(Vector2(b.p)) < 9.0:
				pups.erase(q)
				_spark(qp, Color(1.0, 0.5, 0.5), 10)
				popup("PUP LOST", qp + Vector2(0, -8), RED, 0.8)
				sfx("die", 1.7, -8.0)
				break
	# You.
	for b in bots:
		if float(b.born) < 0.6:
			continue
		var r := float(KINDS[b.kind].r) + ME_R - 1.0
		if me.distance_squared_to(Vector2(b.p)) < r * r:
			_die()
			return
	for s in sparks:
		if me.distance_to(Vector2(s.p)) < ME_R:
			_die()
			return


func _hurt(b: Dictionary, push: Vector2) -> void:
	b.hp = int(b.hp) - 1
	b.hit_t = 0.12
	var k := String(b.kind)
	if k == "ironhide":
		b.p = Vector2(b.p) + push * 4.0
		b.v = push * 12.0
	if int(b.hp) > 0:
		sfx("hit", 0.8 if k == "ironhide" else 1.2, -8.0)
		_spark(Vector2(b.p), _color(k), 3)
		return
	bots.erase(b)
	if k != "node":
		zapped += 1
	add_score(int(KINDS[k].pts), Vector2(b.p) + Vector2(0, -7), GOLD if k != "node" else Color(0.7, 0.8, 1.0))
	_check_extra()
	_spark(Vector2(b.p), _color(k), 16 if k in ["nest", "ironhide"] else 9)
	sfx("boom", {"drone": 1.5, "zapper": 1.7, "nest": 0.7, "ironhide": 0.8, "node": 2.0}.get(k, 1.0) as float, -6.0 if k != "node" else -12.0)
	if k in ["nest", "ironhide"] and not reduced:
		shake(1.5, 0.2)


func _die() -> void:
	lives -= 1
	state = "dead"
	state_t = 1.8
	_spark(me, CYAN, 26)
	_spark(me, WHITE, 14)
	sfx("die")
	if not reduced:
		shake(3.5, 0.4)
	flash(Color(1.0, 0.4, 0.3), 0.25)


## Back in the middle, with every robot nearby pushed out to the edge of a clear ring.
func _respawn() -> void:
	me = ARENA.get_center()
	sparks.clear()
	shots.clear()
	for b in bots:
		var p: Vector2 = b.p
		var d := p - me
		if d.length() < SAFE_R + 20.0:
			var out := me + (d.normalized() if d.length() > 0.5 else Vector2.RIGHT.rotated(rng.randf() * TAU)) * (SAFE_R + 20.0)
			b.p = Vector2(clampf(out.x, ARENA.position.x + 8.0, ARENA.end.x - 8.0), clampf(out.y, ARENA.position.y + 8.0, ARENA.end.y - 8.0))
		b.born = 0.0
	state = "intro"
	state_t = 1.2
	wave_intro = false


func _wave_clear() -> void:
	state = "clear"
	state_t = 2.6
	sparks.clear()
	bonus_line = "PUPS SAVED %d" % pup_n
	sfx("win")


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 70), GREEN, 1.5)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Keeps away from what's close (walls a little too), heads for pups when it's
## safe enough, and shoots at the nearest robot with a little lead and some
## wobble. It only looks again every tenth of a second.
var _bot_look := 0.0
var _bot_move := Vector2.ZERO
var _bot_aim := Vector2.ZERO


func bot(inp: ArcadeInput) -> void:
	if state != "play" and state != "intro":
		return
	_bot_look -= STEP
	if _bot_look <= 0.0:
		_bot_look = 0.15
		_bot_think()
	inp.dir = _bot_move
	inp.analog = true
	inp.aim = _bot_aim


func _bot_think() -> void:
	var push := Vector2.ZERO
	for b in bots:
		var d: Vector2 = me - Vector2(b.p)
		var dl := maxf(d.length(), 1.0)
		var reach := 46.0 if String(b.kind) in ["zapper", "ironhide"] else 34.0
		if String(b.kind) == "node":
			reach = 14.0
		if dl < reach:
			push += d / dl * (reach - dl) / reach * (2.0 if String(b.kind) != "node" else 1.2)
	for s in sparks:
		var d: Vector2 = me - Vector2(s.p)
		var dl := maxf(d.length(), 1.0)
		if dl < 40.0 and Vector2(s.v).dot(d) > 0.0:
			# Step sideways off its line.
			var side := Vector2(s.v).normalized().orthogonal()
			push += side * signf(side.dot(d) + 0.01) * 2.0
	# The walls.
	var c := ARENA.get_center()
	var m := 26.0
	if me.x < ARENA.position.x + m or me.x > ARENA.end.x - m or me.y < ARENA.position.y + m or me.y > ARENA.end.y - m:
		push += (c - me).normalized() * 0.8
	# A pup when it's calm enough.
	var pup_pull := Vector2.ZERO
	var best := INF
	for q in pups:
		var d := Vector2(q.p).distance_to(me)
		if d < best:
			best = d
			pup_pull = (Vector2(q.p) - me).normalized()
	var move := push
	if push.length() < 1.0:
		move += pup_pull * 0.9
	if move.length() < 0.15:
		move = (c - me) * 0.01
	_bot_move = move.limit_length(1.0)
	# Aim at the nearest robot that counts (nodes only when in the way).
	var tgt: Dictionary = {}
	var td := INF
	for b in bots:
		var d := Vector2(b.p).distance_to(me)
		if String(b.kind) == "node" and d > 24.0:
			continue
		if String(b.kind) == "ironhide":
			d *= 1.4
		if String(b.kind) == "zapper":
			d *= 0.7
		if d < td:
			td = d
			tgt = b
	if tgt.is_empty():
		_bot_aim = Vector2.ZERO
		return
	var tp: Vector2 = tgt.p
	var lead := tp + Vector2(tgt.v) * (td / SHOT_SPEED)
	_bot_aim = (lead - me).normalized().rotated(rng.randf_range(-0.16, 0.16))


# ---------------------------------------------------------------- sparks
func _spark(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 220:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(15.0, 85.0), "t": rng.randf_range(0.25, 0.7), "c": c})


func _tick_parts(dt: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.93


# ---------------------------------------------------------------- drawing
func _color(kind: String) -> Color:
	match kind:
		"drone":
			return Color(1.0, 0.35, 0.3)
		"zapper":
			return Color(1.0, 0.85, 0.25)
		"nest":
			return Color(0.75, 0.4, 1.0)
		"ironhide":
			return Color(0.4, 0.85, 1.0)
		"node":
			return Color(0.5, 0.6, 1.0)
	return WHITE


func draw_game() -> void:
	# Floor: a faint grid and the arena's glowing walls.
	var r := ARENA
	draw_rect(r, Color(0.04, 0.03, 0.09))
	var g := Color(0.3, 0.25, 0.6, 0.18)
	var x := r.position.x + 15.0
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), g, 0.6)
		x += 15.0
	var y := r.position.y + 13.0
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), g, 0.6)
		y += 13.0
	draw_arc(r.get_center(), 34.0, 0.0, TAU, 40, Color(0.4, 0.35, 0.8, 0.25), 1.0)
	var wc := Color.from_hsv(fposmod(0.78 + float(level) * 0.07, 1.0), 0.7, 1.0)
	if state == "clear" and not reduced:
		wc = wc.lerp(WHITE, 0.5 + 0.5 * sin(t * 18.0))
	glow_rect(r.grow(1.5), wc, false)
	for k in 4:
		var cp := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][k] as Vector2
		draw_circle(cp, 3.0, wc)
	# Nodes under everything else.
	for b in bots:
		if String(b.kind) == "node":
			_draw_bot(b)
	for q in pups:
		_draw_pup(q)
	for b in bots:
		if String(b.kind) != "node":
			_draw_bot(b)
	for s in sparks:
		var sp: Vector2 = s.p
		var fl := 1.0 if reduced else 0.6 + 0.4 * sin(t * 30.0 + sp.x)
		glow_circle(sp, 1.6, Color(1.0, 0.9, 0.4, fl))
	for s in shots:
		var sp: Vector2 = s.p
		var tail: Vector2 = sp - Vector2(s.v).normalized() * 6.0
		draw_line(tail, sp, Color(CYAN, 0.35), 2.6)
		draw_line(tail.lerp(sp, 0.4), sp, WHITE, 1.1)
	for q in parts:
		draw_rect(Rect2(Vector2(q.p) - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(q.c, clampf(float(q.t) * 2.5, 0.0, 1.0)))
	if state != "dead":
		_draw_me()
	_draw_hud()


func _draw_me() -> void:
	var blink := state == "intro" and not reduced and fmod(t, 0.2) < 0.1
	var c := CYAN if not blink else Color(CYAN, 0.4)
	var bob := 0.0 if reduced else sin(t * 12.0) * 0.4
	var p := me + Vector2(0, bob)
	draw_circle(me + Vector2(0, 4.5 * SZ), 3.6 * SZ, Color(0.3, 0.9, 1.0, 0.18))
	draw_circle(p, 4.2 * SZ, Color(c, 0.25))
	draw_circle(p, 3.2 * SZ, c)
	# Visor towards the walk direction, the blaster towards the aim.
	draw_circle(p + (walk_dir * 1.4 + Vector2(0, -0.6)) * SZ, 1.5 * SZ, Color(0.1, 0.15, 0.3))
	draw_circle(p + (walk_dir * 1.8 + Vector2(0.3, -1.0)) * SZ, 0.5 * SZ, WHITE)
	var a := aim_dir
	draw_line(p + a * 2.0 * SZ, p + a * 7.0 * SZ, WHITE, 1.8)
	draw_circle(p + a * 7.0 * SZ, 1.0 * SZ, PINK)


func _draw_pup(q: Dictionary) -> void:
	var p: Vector2 = q.p
	var hop := 0.0 if reduced else absf(sin(float(q.t) * 7.0)) * 1.2
	var face := -1.0 if Vector2(q.v).x < 0.0 else 1.0
	var s := p + Vector2(0, -hop)
	var fur := Color(1.0, 0.8, 0.45)
	draw_circle(p + Vector2(0, 3.5), 2.6, Color(0, 0, 0, 0.3))
	draw_rect(Rect2(s + Vector2(-2.6, -0.5), Vector2(5.2, 3.0)), fur)
	draw_circle(s + Vector2(2.3 * face, -1.6), 2.0, fur)
	draw_circle(s + Vector2(1.8 * face, -3.4), 0.9, Color(0.75, 0.5, 0.25))
	draw_circle(s + Vector2(3.0 * face, -1.8), 0.45, INK)
	var wag := 0.0 if reduced else sin(float(q.t) * 18.0) * 1.2
	draw_line(s + Vector2(-2.6 * face, 0.0), s + Vector2(-4.2 * face, -1.8 + wag), fur, 0.8)
	# A space bubble round its head.
	draw_arc(s + Vector2(2.3 * face, -1.8), 3.0, 0.0, TAU, 12, Color(0.6, 0.9, 1.0, 0.55), 0.6)


func _draw_bot(b: Dictionary) -> void:
	var p: Vector2 = b.p
	var k := String(b.kind)
	var c := _color(k)
	if float(b.hit_t) > 0.0:
		c = WHITE
	var grow := clampf(float(b.born) / 0.6, 0.0, 1.0)
	if grow < 1.0:
		# Beaming in.
		draw_line(p + Vector2(0, -10.0 * (1.0 - grow) - 3.0), p + Vector2(0, 3), Color(c, 0.5 * (1.0 - grow)), 3.0)
		c = Color(c, 0.3 + 0.7 * grow)
	var sz := (0.4 + 0.6 * grow) * (SZ if k == "drone" or k == "zapper" else 1.0)
	match k:
		"drone":
			var w := 0.0 if reduced else sin(float(b.t) * 10.0) * 0.6
			draw_rect(Rect2(p + Vector2(-3.4, -3.0) * sz, Vector2(6.8, 6.0) * sz), c)
			draw_rect(Rect2(p + Vector2(-2.2, -1.6) * sz, Vector2(4.4, 1.6) * sz), INK)
			draw_rect(Rect2(p + Vector2(-1.4 + w, -1.4) * sz, Vector2(1.6, 1.2) * sz), Color(1.0, 0.95, 0.6))
			draw_line(p + Vector2(0, -3.0) * sz, p + Vector2(0, -5.2) * sz, c, 0.7)
			draw_circle(p + Vector2(0, -5.4) * sz, 0.8 * sz, GOLD)
			draw_line(p + Vector2(-2.0, 3.0) * sz, p + Vector2(-2.0 - w, 4.6) * sz, c, 0.8)
			draw_line(p + Vector2(2.0, 3.0) * sz, p + Vector2(2.0 + w, 4.6) * sz, c, 0.8)
		"zapper":
			var spin := 0.0 if reduced else float(b.t) * 8.0
			var pts := PackedVector2Array()
			for i in 4:
				pts.append(p + Vector2.from_angle(spin + TAU * float(i) / 4.0) * 5.0 * sz)
			draw_circle(p, 5.5 * sz, Color(c, 0.2))
			draw_colored_polygon(pts, c)
			draw_circle(p, 1.6 * sz, Color(1.0, 0.4, 0.2))
		"nest":
			var pulse := 0.0 if reduced else 0.6 * sin(float(b.t) * 4.0)
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(p + Vector2.from_angle(TAU * float(i) / 6.0 + 0.5) * (7.0 + pulse) * sz)
			draw_colored_polygon(pts, Color(c, 0.35))
			pts.append(pts[0])
			draw_polyline(pts, c, 1.2)
			for i in int(b.hp):
				draw_circle(p + Vector2.from_angle(TAU * float(i) / 4.0 - PI * 0.5) * 3.0 * sz, 1.0 * sz, Color(1.0, 0.85, 1.0))
		"ironhide":
			var v: Vector2 = b.v
			var a := v.angle() if v.length() > 1.0 else 0.0
			var fw := Vector2.from_angle(a)
			var sd := fw.orthogonal()
			var body := PackedVector2Array([p + (fw * 6.0 + sd * 5.0) * sz, p + (fw * 6.0 - sd * 5.0) * sz, p + (-fw * 6.0 - sd * 5.0) * sz, p + (-fw * 6.0 + sd * 5.0) * sz])
			draw_colored_polygon(body, Color(c, 0.6))
			body.append(body[0])
			draw_polyline(body, c, 1.2)
			draw_line(p + (fw * 6.5 + sd * 6.0) * sz, p + (-fw * 6.5 + sd * 6.0) * sz, Color(0.5, 0.55, 0.6), 1.6)
			draw_line(p + (fw * 6.5 - sd * 6.0) * sz, p + (-fw * 6.5 - sd * 6.0) * sz, Color(0.5, 0.55, 0.6), 1.6)
			draw_circle(p + fw * 3.0 * sz, 1.4 * sz, RED)
			# Its armour left.
			for i in int(b.hp):
				draw_rect(Rect2(p + Vector2(-5.0 + 1.5 * float(i), 8.0), Vector2(1.0, 1.2)), Color(c, 0.8))
		"node":
			var blink := 1.0 if reduced else 0.55 + 0.45 * sin(float(b.t) * 6.0)
			for i in 6:
				var d := Vector2.from_angle(TAU * float(i) / 6.0 + float(b.id))
				draw_line(p + d * 1.5, p + d * 4.2, Color(c, blink), 0.8)
			draw_circle(p, 2.0, Color(c.lerp(WHITE, 0.4), blink))


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(10, 9), 10, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(90.0 + 8.0 * float(k), 11.0)
		draw_circle(p, 2.6, CYAN)
	text("WAVE %d" % level, Vector2(VW * 0.5 + 28.0, 9), 8, WHITE, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 10.0, 9), 7, GOLD, 1.0, false)
	var next := int(PUP_PTS[mini(pup_n, PUP_PTS.size() - 1)])
	if not pups.is_empty():
		text("PUP %s" % UiKit.num(next), Vector2(VW - 10.0, 19), 6, GREEN, 1.0, false)
	match state:
		"intro":
			if wave_intro:
				text("WAVE %d" % level, Vector2(VW * 0.5, 96), 16, WHITE, 0.5)
				text("SAVE THE SPACE PUPS", Vector2(VW * 0.5, 160), 8, GREEN, 0.5, false)
		"clear":
			text("WAVE %d CLEAR" % level, Vector2(VW * 0.5, 100), 14, GOLD, 0.5)
			text(bonus_line, Vector2(VW * 0.5, 118), 8, WHITE, 0.5, false)

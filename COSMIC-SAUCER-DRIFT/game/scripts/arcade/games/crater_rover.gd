extends ArcadeGame
## Crater Rover (moon buggy style). Drive a six-wheeled rover across a moon
## plain to each of five beacons: jump craters and rocks, shoot what's ahead
## with the front gun and what's above with the roof gun. Push forward to go
## faster, back to slow down. The rover, the plain and its raiders are this
## game's own.

const VW := 320.0
const VH := 240.0
const GY := 200.0                  # the ground line
const LEG := 1100.0                # course distance between beacons
const LEGS := 5
const SLOW := 40.0
const CRUISE := 60.0
const FAST := 92.0
const JUMP_V := 165.0
const GRAVITY := 380.0
const SHELL_SPEED := 240.0
const SHELL_RANGE := 130.0
const FLAK_SPEED := 230.0
const HALF_W := 14.0               # the rover's body, either side of its middle
const HIT_W := 10.0                # what rocks can hit (the wheel ends are let off)
const EXTRA_AT := 10000

var camx := 0.0                    # course x of the screen's left edge
var rx := 0.0                      # the rover's middle, course x (it moves at exactly spd)
var me_sx := 70.0                  # the rover's middle, in screen x (further up when faster)
var spd := CRUISE
var hop := 0.0                     # height above the ground (0 on it)
var vy := 0.0
var craters: Array = []            # [x0, x1] gaps in the ground, by course x
var obs: Array = []                # rocks, boulders, rollers: {k, x, hp, w, h}
var saucers: Array = []            # {p (screen), base, ph, drop, hp}
var waves: Array = []              # course x where a saucer wave comes in
var bombs: Array = []              # {p (screen x as course x), v}
var shells: Array = []             # front gun {x (course), y, from}
var flak: Array = []               # roof gun {p (screen)}
var bits: Array = []
var fire_t := 0.0
var leg := 0                       # the leg being driven (beacons passed)
var leg_t := 0.0                   # seconds on this leg
var state := "drive"               # drive / dead / beacon / clear
var state_t := 0.0
var next_extra := EXTRA_AT
var beacons := 0
var why := ""
var _course_seed := 0
var _dust_t := 0.0
var art: Node2D


func view_size() -> Vector2:
	return Vector2(VW, VH)


func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "COURSE %d" % level, "BEACON %d/5" % leg]


func over_line() -> String:
	return "course %d, beacon %d  ·  %d beacons reached" % [level, leg, beacons]


func me_x() -> float:
	return rx


# ---------------------------------------------------------------- difficulty
## Saucer waves, rollers and boulders come in as the course goes on.
func pressure() -> float:
	return float(level - 1) * 5.0 + float(leg)


func par_secs() -> float:
	return LEG / CRUISE + 4.0


## How fast a bomb speeds up as it falls (slow on the first course).
func bomb_fall() -> float:
	return minf(32.0 + 3.0 * pressure(), 70.0)


func saucer_drop() -> float:
	return maxf(3.0 - 0.12 * pressure(), 1.2)


# ---------------------------------------------------------------- set up
func reset() -> void:
	clip_view = true
	lives = 3
	next_extra = EXTRA_AT
	beacons = 0
	if art == null:
		art = SkyArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_course()


func _new_course() -> void:
	_course_seed = rng.randi()
	_start_leg(0)


## Puts the rover at the start of leg n and rebuilds the course from there
## (the same course every time: it comes from the course's own seed).
func _start_leg(n: int) -> void:
	leg = n
	_build(n)
	camx = float(n) * LEG - 40.0
	me_sx = 70.0
	rx = camx + me_sx
	spd = CRUISE
	hop = 0.0
	vy = 0.0
	saucers.clear()
	bombs.clear()
	shells.clear()
	flak.clear()
	leg_t = 0.0
	state = "drive"
	state_t = 0.0


func _build(from_leg: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = _course_seed
	craters.clear()
	obs.clear()
	waves.clear()
	for n in LEGS:
		var x0 := float(n) * LEG
		var x := x0 + 160.0
		var p := float(level - 1) * 5.0 + float(n)
		while x < x0 + LEG - 120.0:
			var roll := r.randf()
			var keep := n >= from_leg
			if roll < 0.38:
				var w := r.randf_range(18.0, 26.0 + minf(p * 1.5, 14.0))
				if keep:
					craters.append([x, x + w])
				x += w
			elif roll < 0.62:
				if keep:
					obs.append({"k": "rock", "x": x, "hp": 1, "w": 10.0, "h": 8.0})
			elif roll < 0.74 and p >= 1.0:
				if keep:
					obs.append({"k": "boulder", "x": x, "hp": 2, "w": 16.0, "h": 15.0})
			elif roll < 0.84 and p >= 2.0:
				if keep:
					obs.append({"k": "roller", "x": x + 120.0, "hp": 1, "w": 11.0, "h": 11.0, "spin": 0.0})
			elif roll < 0.92:
				# A crater with a rock just past it: jump the crater, shoot the rock.
				var w2 := r.randf_range(18.0, 24.0)
				if keep:
					craters.append([x, x + w2])
					obs.append({"k": "rock", "x": x + w2 + r.randf_range(55.0, 75.0), "hp": 1, "w": 10.0, "h": 8.0})
				x += w2 + 70.0
			x += r.randf_range(95.0, 150.0) - minf(p * 2.0, 25.0)
		var nw := mini(1 + int(p / 2.0), 4)
		for k in nw:
			if n >= from_leg and (n > 0 or level > 1 or k > 0):
				waves.append(x0 + 200.0 + float(k) * (LEG - 300.0) / float(nw))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	match state:
		"drive":
			leg_t += dt
			_drive(dt, inp)
			if state != "drive":
				return
			_move_guns(dt)
			_move_obs(dt)
			_move_saucers(dt)
			_move_bombs(dt)
			_hits()
			_beacon_check()
		"dead":
			state_t -= dt
			_move_bombs(dt)
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_start_leg(leg)
		"beacon":
			rx += spd * dt
			camx = rx - me_sx
			_move_saucers(dt)
			state_t -= dt
			if state_t <= 0.0:
				state = "drive"
		"clear":
			rx += spd * dt
			camx = rx - me_sx
			state_t -= dt
			if state_t <= 0.0:
				level += 1
				_new_course()


func _drive(dt: float, inp: ArcadeInput) -> void:
	# Push forward to speed up (the rover moves up the screen), back to slow.
	var want := CRUISE
	if inp.dir.x > 0.3:
		want = FAST
	elif inp.dir.x < -0.3:
		want = SLOW
	# No speeding up or slowing down in mid-air: a jump goes where it looks
	# like it will.
	if hop <= 0.0 and vy == 0.0:
		spd = move_toward(spd, want, 70.0 * dt)
	me_sx = lerpf(me_sx, 50.0 + (spd - SLOW) * 1.6, minf(dt * 3.0, 1.0))
	rx += spd * dt
	camx = rx - me_sx
	fire_t -= dt
	var jump := inp.a_just or inp.turn.y < 0
	if jump and hop <= 0.0 and vy == 0.0:
		vy = JUMP_V
		sfx("jump", 1.0, -4.0)
	if hop > 0.0 or vy > 0.0:
		hop += vy * dt
		vy -= GRAVITY * dt
		if hop <= 0.0:
			hop = 0.0
			vy = 0.0
			sfx("bounce", 0.8, -10.0)
			_dust(4)
	if inp.b and fire_t <= 0.0:
		_fire()
	# A little moon dust kicked up behind the wheels, more at speed.
	_dust_t -= dt * spd / CRUISE
	if hop <= 0.0 and _dust_t <= 0.0:
		_dust_t = 0.12
		_dust(1)
	# Over a crater with the wheels down: in you go.
	if hop <= 0.0 and over_crater(me_x()):
		_crash("crater")


## Whether the rover's middle is over a gap (a little inside its edge).
func over_crater(x: float) -> bool:
	for c in craters:
		if x > float(c[0]) + 4.0 and x < float(c[1]) - 4.0:
			return true
	return false


func _fire() -> void:
	fire_t = 0.32
	var any := false
	if shells.size() < 1:
		shells.append({"x": me_x() + HALF_W, "y": GY - 9.0 - hop, "from": me_x() + HALF_W})
		any = true
	if flak.size() < 2:
		flak.append({"p": Vector2(me_sx - 4.0, GY - 18.0 - hop)})
		any = true
	if any:
		sfx("shoot", 1.3, -7.0)


func _move_guns(dt: float) -> void:
	for s in shells:
		var x0: float = s.x
		s.x = x0 + (SHELL_SPEED + spd) * dt
		var hit := false
		for o in obs:
			var lo := float(o.x) - float(o.w) * 0.5
			if float(s.x) >= lo and x0 < lo + float(o.w) and float(s.y) > GY - float(o.h) - 2.0:
				o.hp = int(o.hp) - 1
				hit = true
				if int(o.hp) <= 0:
					_smash(o)
				else:
					_spark(Vector2(lo - camx, GY - float(o.h) * 0.5), GOLD, 4)
					sfx("hit", 0.8, -6.0)
				break
		s["dead"] = hit or float(s.x) - float(s.from) > SHELL_RANGE
		if not hit and bool(s.dead):
			_spark(Vector2(float(s.x) - camx, float(s.y)), Color(1.0, 0.8, 0.4), 2)
	shells = shells.filter(func(s: Dictionary) -> bool: return not bool(s.dead))
	for f in flak:
		f.p = (f.p as Vector2) + Vector2(0, -FLAK_SPEED * dt)
		var p: Vector2 = f.p
		var hit2 := false
		for sc in saucers:
			if (sc.p as Vector2).distance_to(p) < 9.0:
				sc.hp = int(sc.hp) - 1
				hit2 = true
				if int(sc.hp) <= 0:
					sc.dead = true
					add_score(150, (sc.p as Vector2) + Vector2(0, -8), CYAN)
					_spark(sc.p, CYAN, 10)
					sfx("boom", 1.3, -4.0)
					_check_extra()
				break
		for b in bombs:
			if not hit2 and absf((b.p as Vector2).x - p.x) < 7.0 and absf((b.p as Vector2).y - p.y) < 7.0:
				b.dead = true
				hit2 = true
				add_score(20, p, WHITE)
				_spark(p, WHITE, 4)
		f["dead"] = hit2 or p.y < TOP_Y
	flak = flak.filter(func(f: Dictionary) -> bool: return not bool(f.dead))
	saucers = saucers.filter(func(s: Dictionary) -> bool: return not bool(s.get("dead", false)))
	bombs = bombs.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))

const TOP_Y := 18.0


func _smash(o: Dictionary) -> void:
	o.dead = true
	var pts := 50
	match String(o.k):
		"boulder":
			pts = 100
		"roller":
			pts = 80
	add_score(pts, Vector2(float(o.x) - camx, GY - float(o.h) - 10.0), GOLD)
	_spark(Vector2(float(o.x) - camx, GY - float(o.h) * 0.5), Color(0.75, 0.72, 0.68), 10)
	sfx("boom", 1.5, -5.0)
	_check_extra()


func _move_obs(dt: float) -> void:
	for o in obs:
		if String(o.k) == "roller" and float(o.x) - camx < VW + 20.0:
			o.x = float(o.x) - 26.0 * dt
			o.spin = float(o.spin) - dt * 26.0 / 5.5
			if over_crater(float(o.x)):
				o.dead = true
				_spark(Vector2(float(o.x) - camx, GY), Color(0.6, 0.6, 0.6), 5)
		if float(o.x) - camx < -30.0:
			o.dead = true
	obs = obs.filter(func(o: Dictionary) -> bool: return not bool(o.get("dead", false)))


func _move_saucers(dt: float) -> void:
	# A wave comes in from the right when its spot scrolls on.
	while not waves.is_empty() and float(waves[0]) < camx + VW and state == "drive":
		waves.pop_front()
		var n := mini(2 + (1 if pressure() >= 3.0 else 0), 4 - saucers.size())
		for k in n:
			saucers.append({"p": Vector2(VW + 20.0 + 26.0 * float(k), 50.0 + 14.0 * float(k)), "base": 50.0 + 14.0 * float(k),
				"ph": float(k) * 1.7, "drop": 1.5 + 0.8 * float(k), "hp": 1, "home": rng.randf_range(80.0, 170.0), "life": 14.0})
		sfx("warp", 1.4, -6.0)
	for sc in saucers:
		var p: Vector2 = sc.p
		sc.ph = float(sc.ph) + dt
		sc.life = float(sc.life) - dt
		# Drift to its own spot over the plain, weaving, hang about there a
		# while, then fly off.
		var tx := float(sc.home) + 40.0 * sin(float(sc.ph) * 0.9)
		if float(sc.life) <= 0.0:
			tx = VW + 40.0
			if p.x > VW + 30.0:
				sc.dead = true
		p.x = move_toward(p.x, tx, 70.0 * dt)
		p.y = float(sc.base) + 10.0 * sin(float(sc.ph) * 2.3)
		sc.p = p
		sc.drop = float(sc.drop) - dt
		# It drops its bomb only when it's over or just ahead of the rover.
		if float(sc.drop) <= 0.0 and state == "drive" and float(sc.life) > 0.0 and absf(p.x - me_sx) < 45.0:
			sc.drop = saucer_drop() * rng.randf_range(0.8, 1.3)
			bombs.append({"p": p + Vector2(0, 5), "v": Vector2(0, 36.0)})
			sfx("drain", 1.8, -9.0)
	saucers = saucers.filter(func(s: Dictionary) -> bool: return not bool(s.get("dead", false)))


func _move_bombs(dt: float) -> void:
	# Bombs keep pace with the rover as they fall (they fall straight down the
	# screen): shoot them from below or change speed to get out from under.
	for b in bombs:
		var v: Vector2 = b.v
		v.y += bomb_fall() * dt
		b.v = v
		b.p = (b.p as Vector2) + v * dt
		var p: Vector2 = b.p
		if p.y >= GY:
			b.dead = true
			_spark(Vector2(p.x, GY), Color(1.0, 0.6, 0.3), 6)
			sfx("boom", 1.8, -9.0)
	bombs = bombs.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))


## The rover against rocks, bombs and saucers.
func _hits() -> void:
	var mx := me_x()
	for o in obs:
		var lo := float(o.x) - float(o.w) * 0.5
		if lo < mx + HIT_W and lo + float(o.w) > mx - HIT_W and hop < float(o.h) - 1.0:
			_crash(String(o.k))
			return
	var body := Rect2(Vector2(me_sx - HALF_W, GY - 16.0 - hop), Vector2(HALF_W * 2.0, 14.0))
	for b in bombs:
		if body.grow(1.0).has_point(b.p as Vector2):
			_crash("bomb")
			return


func _beacon_check() -> void:
	var next_at := float(leg + 1) * LEG
	if me_x() < next_at:
		return
	leg += 1
	beacons += 1
	var bonus := 500 + int(maxf(par_secs() - leg_t, 0.0)) * 20
	add_score(bonus, Vector2(VW * 0.5, 100), GREEN)
	leg_t = 0.0
	_check_extra()
	if leg >= LEGS:
		popup("COURSE %d CLEAR" % level, Vector2(VW * 0.5, 80), GOLD, 2.5)
		sfx("win")
		state = "clear"
		state_t = 2.6
		bombs.clear()
		saucers.clear()
	else:
		popup("BEACON %d" % leg, Vector2(VW * 0.5, 80), GREEN, 1.6)
		sfx("level")
		state = "beacon"
		state_t = 0.6


func _crash(reason: String) -> void:
	if state != "drive":
		return
	why = reason
	lives -= 1
	state = "dead"
	state_t = 2.0
	_spark(Vector2(me_sx, GY - 8.0 - hop), CYAN, 14)
	_spark(Vector2(me_sx, GY - 8.0 - hop), GOLD, 10)
	sfx("die")
	if not reduced:
		shake(3.0, 0.45)
		flash(Color(1.0, 0.7, 0.4), 0.2)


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
		bits.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 70.0), "life": rng.randf_range(0.3, 0.7), "c": c})


func _dust(n: int) -> void:
	if reduced:
		return
	for k in n:
		bits.append({"p": Vector2(me_sx - 13.0 + rng.randf() * 4.0, GY - 1.0), "v": Vector2(-spd * 0.3 - rng.randf() * 15.0, -rng.randf_range(8.0, 22.0)),
			"life": rng.randf_range(0.3, 0.5), "c": Color(0.72, 0.7, 0.78)})


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) * 0.94 + Vector2(0, 50.0 * dt)
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Jumps a crater when its near edge is about where a jump takes off (with a
## little error), shoots rocks it can reach and jumps the rest, fires up at
## saucers overhead and slows or speeds up to stay out from under bombs.
## It looks again every 0.06 to 0.1 s.
var _think := 0.0
var _hold := 0.0                   # wanted speed push (-1..1)


func bot(inp: ArcadeInput) -> void:
	if state != "drive":
		return
	_think -= STEP
	if _think > 0.0:
		inp.dir = Vector2(_hold, 0)
		return
	_think = rng.randf_range(0.06, 0.1)
	var mx := me_x()
	_hold = 0.0
	# Speed: cruise, but keep out from under a bomb's landing spot.
	# Bombs fall straight down the screen: pick the speed push (keep,
	# faster, slower) that keeps the rover out from under them all.
	if not bombs.is_empty():
		var best_h := 0.0
		var best_r := bomb_risk(0.0)
		if best_r > 0.0:
			for h in [1.0, -1.0]:
				var r2 := bomb_risk(h)
				if r2 < best_r:
					best_r = r2
					best_h = h
		_hold = best_h
	var busy := false
	for o in obs:
		var d0 := float(o.x) - mx
		if d0 > -20.0 and d0 < 140.0:
			busy = true
	if _hold == 0.0 and not saucers.is_empty() and not busy:
		# Get under the nearest saucer (the rover sits further up the screen
		# the faster it goes).
		var best := 999.0
		for sc in saucers:
			var dx := (sc.p as Vector2).x - me_sx
			if absf(dx) < absf(best):
				best = dx
		if absf(best) > 25.0 and (bombs.is_empty() or bomb_risk(signf(best)) <= 0.0):
			_hold = signf(best)
	inp.dir = Vector2(_hold, 0)
	if hop > 0.0:
		# In the air a forward shell flies over low things: save it for them.
		# A tall rock ahead that's too near to shoot away needs speed.
		for o in obs:
			var d1 := float(o.x) - mx
			if float(o.h) > 12.0 and d1 > 0.0 and d1 < 90.0 and (bombs.is_empty() or bomb_risk(1.0) <= 0.0):
				_hold = 1.0
				inp.dir = Vector2(1, 0)
		_shoot_up(inp, busy)
		return
	# The air time of a jump covers this far at the current speed.
	var reach := spd * 2.0 * JUMP_V / GRAVITY
	for c in craters:
		var edge := float(c[0]) - mx
		if edge > -6.0 and edge < 40.0:
			var w := float(c[1]) - float(c[0])
			# Take off so the jump's middle is over the crater's middle: the
			# rover's middle must leave before it's 4 px past the near edge and
			# land after it's 4 px short of the far one.
			var take := (reach - w) * 0.5 + rng.randf_range(-7.0, 7.0)
			if edge <= take + 4.0:
				inp.a = true
				inp.a_just = true
				return
			break
	for o in obs:
		var d := float(o.x) - float(o.w) * 0.5 - (mx + HALF_W)
		if d < -float(o.w) or d > 160.0:
			continue
		var can_shoot := d > 18.0 and d < SHELL_RANGE - 10.0 and (int(o.hp) == 1 or d > 60.0)
		if can_shoot and not over_crater(float(o.x)):
			inp.b = true
		else:
			# Too close to shoot it all away: jump it. While the jump is
			# higher than the rock, the rover must cover from its front edge
			# to past its back edge; a tall one needs speed for that.
			var win := jump_window(float(o.h), float(o.w))
			var front := float(o.x) - float(o.w) * 0.5 - (mx + HIT_W)
			if float(o.h) > 12.0 and (bombs.is_empty() or bomb_risk(1.0) <= 0.0):
				_hold = 1.0
				inp.dir = Vector2(1, 0)
			if win.y - win.x < 6.0:
				pass
			elif front <= (win.x + win.y) * 0.5 + rng.randf_range(-3.0, 3.0) and front > win.x:
				inp.a = true
				inp.a_just = true
				return
		break
	_shoot_up(inp, busy)


## How near a miss the closest bomb would be (0 = all miss by a safe margin)
## if the rover pushed h (-1, 0 or 1) from now on.
func bomb_risk(h: float) -> float:
	var want := CRUISE + (FAST - CRUISE) * maxf(h, 0.0) + (CRUISE - SLOW) * minf(h, 0.0)
	var risk := 0.0
	for b in bombs:
		var p: Vector2 = b.p
		var vy2: float = (b.v as Vector2).y
		var a := bomb_fall()
		# When it reaches the top of the rover.
		var dy := GY - 17.0 - p.y
		if dy <= 0.0:
			continue
		var tl := (-vy2 + sqrt(vy2 * vy2 + 2.0 * a * dy)) / a
		# Where the rover will be then.
		var sp := spd
		var sx := me_sx
		var tt := 0.0
		while tt < tl:
			var st := minf(0.1, tl - tt)
			if hop <= 0.0:
				sp = move_toward(sp, want, 70.0 * st)
			sx = lerpf(sx, 50.0 + (sp - SLOW) * 1.6, minf(st * 3.0, 1.0))
			tt += st
		var miss := absf(p.x - sx)
		if miss < 24.0:
			risk = maxf(risk, 24.0 - miss + 1.0)
	return risk


## The range of distances (from the rover's hitting edge to a rock's near
## side) at which a jump now clears a rock h high and w wide at this speed.
func jump_window(h: float, w: float) -> Vector2:
	var disc := JUMP_V * JUMP_V - 2.0 * GRAVITY * (h - 1.0)
	if disc <= 0.0:
		return Vector2(0, -1)
	var t1 := (JUMP_V - sqrt(disc)) / GRAVITY
	var t2 := (JUMP_V + sqrt(disc)) / GRAVITY
	return Vector2(spd * t1 + 1.0, spd * t2 - w - HIT_W * 2.0 - 1.0)


## Fires when a bomb is right overhead, or a saucer when nothing on the
## ground needs the front gun.
func _shoot_up(inp: ArcadeInput, busy: bool) -> void:
	for sc in saucers:
		if not busy and absf((sc.p as Vector2).x - me_sx) < 12.0:
			inp.b = true
	for b in bombs:
		var bp2: Vector2 = b.p
		if absf(bp2.x - (me_sx - 4.0)) < 6.0 and bp2.y < GY - 40.0:
			inp.b = true


# ---------------------------------------------------------------- drawing
class SkyArt extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.07))
		var r := RandomNumberGenerator.new()
		r.seed = 2727
		for k in 70:
			var p := Vector2(r.randf() * VW, r.randf() * 150.0)
			draw_rect(Rect2(p, Vector2.ONE * (0.6 + r.randf())), Color(0.85, 0.85, 1.0, 0.2 + r.randf() * 0.5))
		# A ringed planet low in the sky.
		var c := Vector2(250, 62)
		draw_circle(c, 26.0, Color(0.85, 0.5, 0.35))
		draw_circle(c + Vector2(6, 4), 24.0, Color(0.6, 0.3, 0.25))
		for k in 3:
			draw_line(c + Vector2(-26, -8 + k * 9), c + Vector2(26, -4 + k * 9), Color(1.0, 0.7, 0.5, 0.35), 2.0)
		draw_arc(c, 40.0, 0.25, PI - 0.25, 30, Color(1.0, 0.85, 0.6, 0.6), 2.0)


func draw_game() -> void:
	_draw_hills(0.15, 150.0, 18.0, Color(0.16, 0.15, 0.24))
	_draw_domes()
	_draw_hills(0.35, 172.0, 12.0, Color(0.24, 0.23, 0.32))
	_draw_ground()
	_draw_beacons()
	for o in obs:
		_draw_obs(o)
	for sc in saucers:
		_draw_saucer(sc.p as Vector2)
	for b in bombs:
		glow_circle(b.p as Vector2, 2.2, Color(1.0, 0.5, 0.3), true)
	for s in shells:
		var p := Vector2(float(s.x) - camx, float(s.y))
		glow_line(p - Vector2(6, 0), p, GOLD, 1.5)
	for f in flak:
		var p2: Vector2 = f.p
		glow_line(p2, p2 + Vector2(0, 5), CYAN, 1.5)
	if state != "dead":
		_draw_rover()
	for b in bits:
		var a := clampf(float(b.life) * 2.5, 0.0, 1.0)
		draw_rect(Rect2((b.p as Vector2) - Vector2(0.9, 0.9), Vector2(1.8, 1.8)), Color(b.c as Color, a))
	_draw_hud()


func _draw_hills(par: float, base: float, amp: float, c: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(0, GY))
	var k := 0
	while k <= 32:
		var x := float(k) * 10.0
		var wx := camx * par + x
		pts.append(Vector2(x, base - amp * (0.6 * absf(sin(wx * 0.013)) + 0.4 * absf(sin(wx * 0.031 + 1.0)))))
		k += 1
	pts.append(Vector2(VW, GY))
	draw_colored_polygon(pts, c)


## A far-off moon base on the back ridge now and then: glass domes with a
## lit window or two.
func _draw_domes() -> void:
	var span := 300.0
	var base := camx * 0.15
	var k0 := int(floor(base / span))
	for k in range(k0, k0 + 2):
		var x := float(k) * span + 260.0 - base
		if x < -40.0 or x > VW + 40.0:
			continue
		var y := 150.0 - 18.0 * (0.6 * absf(sin((base + x) * 0.013)) + 0.4 * absf(sin((base + x) * 0.031 + 1.0))) + 4.0
		draw_rect(Rect2(x - 22.0, y - 2.0, 44, 4), Color(0.3, 0.3, 0.42))
		for d in 3:
			var c := Vector2(x - 12.0 + 12.0 * float(d), y - 1.0)
			var r := 7.0 if d == 1 else 5.0
			draw_circle(c, r, Color(0.32, 0.45, 0.62, 0.85))
			draw_arc(c, r, PI, TAU, 12, Color(0.6, 0.8, 1.0, 0.7), 1.0)
		draw_rect(Rect2(x - 1.0, y - 5.0, 2, 2), Color(1.0, 0.85, 0.5, 0.9))
		draw_line(Vector2(x + 16.0, y - 1.0), Vector2(x + 16.0, y - 14.0), Color(0.5, 0.5, 0.6), 1.0)
		draw_circle(Vector2(x + 16.0, y - 14.5), 1.0, RED if int(t * 2.0) % 2 == 0 or reduced else Color(0.4, 0.2, 0.2))


func _draw_ground() -> void:
	draw_rect(Rect2(0, GY, VW, VH - GY), Color(0.42, 0.4, 0.46))
	draw_rect(Rect2(0, GY, VW, 2), Color(0.75, 0.73, 0.8))
	# Pebbles and small dimples that scroll with the ground.
	var off := fmod(camx, 23.0)
	var k := 0
	while k < 16:
		var x := float(k) * 23.0 - off
		var wx := int(floor((camx + x) / 23.0))
		var y := GY + 6.0 + float(absi(wx * 7) % 4) * 7.0
		draw_circle(Vector2(x, y), 1.2 + float(absi(wx * 13) % 3) * 0.6, Color(0.33, 0.31, 0.37))
		k += 1
	for c in craters:
		var x0 := float(c[0]) - camx
		var x1 := float(c[1]) - camx
		if x1 < -10.0 or x0 > VW + 10.0:
			continue
		draw_colored_polygon(PackedVector2Array([Vector2(x0, GY), Vector2(x1, GY), Vector2(x1 - 3.0, VH), Vector2(x0 + 3.0, VH)]), Color(0.03, 0.03, 0.07))
		draw_line(Vector2(x0 - 3.0, GY - 1.5), Vector2(x0, GY), Color(0.85, 0.83, 0.9), 2.0)
		draw_line(Vector2(x1, GY), Vector2(x1 + 3.0, GY - 1.5), Color(0.85, 0.83, 0.9), 2.0)


## A beacon mast at the end of each leg: lit once it's been passed.
func _draw_beacons() -> void:
	for n in range(1, LEGS + 1):
		var x := float(n) * LEG - camx
		if x < -30.0 or x > VW + 30.0:
			continue
		var lit := n <= leg
		var c := GREEN if lit else GOLD
		draw_line(Vector2(x, GY), Vector2(x, GY - 54.0), Color(0.7, 0.72, 0.8), 2.0)
		draw_line(Vector2(x - 8, GY), Vector2(x, GY - 30.0), Color(0.55, 0.57, 0.65), 1.0)
		draw_line(Vector2(x + 8, GY), Vector2(x, GY - 30.0), Color(0.55, 0.57, 0.65), 1.0)
		var pulse := 1.0 if reduced else 0.6 + 0.4 * sin(t * 5.0)
		glow_circle(Vector2(x, GY - 57.0), 3.5, Color(c, pulse), true)
		draw_rect(Rect2(x + 2.0, GY - 52.0, 16, 10), Color(c, 0.85))
		text(str(n), Vector2(x + 10.0, GY - 44.5), 8, INK, 0.5, false)


func _draw_obs(o: Dictionary) -> void:
	var x := float(o.x) - camx
	if x < -20.0 or x > VW + 20.0:
		return
	var w: float = o.w
	var h: float = o.h
	match String(o.k):
		"rock":
			draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.5, GY), Vector2(x - w * 0.3, GY - h), Vector2(x + w * 0.2, GY - h * 0.9), Vector2(x + w * 0.5, GY)]), Color(0.6, 0.57, 0.55))
			draw_line(Vector2(x - w * 0.3, GY - h), Vector2(x + w * 0.2, GY - h * 0.9), Color(0.85, 0.82, 0.78), 1.0)
		"boulder":
			draw_circle(Vector2(x, GY - h * 0.5), h * 0.5, Color(0.5, 0.45, 0.42))
			draw_circle(Vector2(x - 2.0, GY - h * 0.6), h * 0.35, Color(0.62, 0.56, 0.52))
			if int(o.hp) == 1:
				draw_line(Vector2(x - 3, GY - h), Vector2(x + 2, GY - h * 0.4), Color(0.2, 0.18, 0.2), 1.2)
		"roller":
			var c := Vector2(x, GY - h * 0.5)
			draw_circle(c, h * 0.5, Color(0.55, 0.38, 0.3))
			for k in 3:
				var a := float(o.spin) + TAU * float(k) / 3.0
				draw_line(c, c + Vector2.from_angle(a) * h * 0.45, Color(0.85, 0.55, 0.35), 1.4)


func _draw_saucer(p: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 1), p + Vector2(-5, -2), p + Vector2(5, -2), p + Vector2(9, 1), p + Vector2(5, 3), p + Vector2(-5, 3)]), Color(0.75, 0.8, 0.95))
	draw_circle(p + Vector2(0, -2.5), 3.5, Color(1.0, 0.4, 0.55, 0.9))
	var blink := 0.0 if reduced else fmod(t * 6.0, 3.0)
	for k in 3:
		draw_circle(p + Vector2(-5.0 + 5.0 * float(k), 1.0), 0.9, GOLD if int(blink) == k else Color(0.4, 0.4, 0.5))


func _draw_rover() -> void:
	var y := GY - hop
	var x := me_sx
	var roll := camx * 0.35
	# Six wheels on springy legs: each bobs with the ground's pebbles.
	for k in 6:
		var wx := x - 12.0 + float(k) * 4.8
		var bob := 0.0 if reduced or hop > 0.0 else 0.6 * sin((camx + wx) * 0.4 + float(k))
		var c := Vector2(wx, y - 3.0 + bob)
		draw_circle(c, 3.0, Color(0.15, 0.15, 0.2))
		draw_arc(c, 3.0, 0.0, TAU, 10, Color(0.7, 0.7, 0.8), 1.0)
		draw_line(c, c + Vector2.from_angle(roll + float(k)) * 2.6, Color(0.8, 0.8, 0.9), 0.8)
		draw_line(c, Vector2(wx, y - 8.0), Color(0.55, 0.55, 0.65), 0.8)
	# The body, the cab bubble, the roof gun and the front gun.
	draw_colored_polygon(PackedVector2Array([Vector2(x - 15, y - 8), Vector2(x + 13, y - 8), Vector2(x + 16, y - 11), Vector2(x + 10, y - 14), Vector2(x - 13, y - 14)]), Color(0.92, 0.75, 0.3))
	draw_rect(Rect2(x - 15, y - 9.5, 31, 1.5), Color(0.75, 0.5, 0.2))
	draw_circle(Vector2(x + 3, y - 15), 4.0, Color(0.45, 0.85, 1.0, 0.85))
	draw_circle(Vector2(x + 2, y - 16), 1.3, Color(1, 1, 1, 0.8))
	draw_rect(Rect2(x - 6, y - 21, 3, 7), Color(0.75, 0.78, 0.85))
	draw_line(Vector2(x + 14, y - 11), Vector2(x + 19, y - 11), Color(0.75, 0.78, 0.85), 1.6)
	draw_line(Vector2(x - 11, y - 14), Vector2(x - 13, y - 20), Color(0.8, 0.8, 0.85), 0.8)
	draw_circle(Vector2(x - 13, y - 20.5), 1.0, RED)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, VW, TOP_Y - 2.0), Color(0, 0, 0, 0.5))
	text(UiKit.num(score), Vector2(6, 12), 10, CYAN)
	for k in mini(lives, 5):
		draw_rect(Rect2(78.0 + 11.0 * float(k), 7, 8, 3), Color(0.92, 0.75, 0.3))
		draw_circle(Vector2(80.0 + 11.0 * float(k), 11), 1.4, Color(0.7, 0.7, 0.8))
		draw_circle(Vector2(84.0 + 11.0 * float(k), 11), 1.4, Color(0.7, 0.7, 0.8))
	# The course: five beacons, and where you are.
	var bx := 150.0
	var bw := 110.0
	draw_line(Vector2(bx, 9), Vector2(bx + bw, 9), Color(0.4, 0.4, 0.5), 1.0)
	for k in LEGS + 1:
		var px := bx + bw * float(k) / float(LEGS)
		var lit := k <= leg
		draw_circle(Vector2(px, 9), 2.4 if k > 0 else 1.5, GREEN if lit else Color(0.35, 0.35, 0.45))
	var f := clampf(me_x() / (LEG * float(LEGS)), 0.0, 1.0)
	draw_circle(Vector2(bx + bw * f, 9), 1.6, Color(0.92, 0.75, 0.3))
	text("TIME %d" % int(leg_t), Vector2(VW - 28.0, 12), 7, Color(0.7, 0.8, 1.0) if leg_t < par_secs() else RED, 1.0, false)
	text("C%d" % level, Vector2(VW - 6.0, 12), 7, WHITE, 1.0, false)

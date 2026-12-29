extends ArcadeGame
## Station Sweep (maze shooter style). Room by room through a space station:
## shoot the sentry drones, keep off the electrified walls and leave by an open
## door. The door you came in by seals behind you. Stay too long and the
## Sweeper, a maintenance drone nothing can stop, bounces in after you. The
## station, the drones and the Sweeper are this game's own.

const VW := 320.0
const VH := 240.0
const RX0 := 10.0                  # the room's outer walls
const RX1 := 310.0
const RY0 := 22.0
const RY1 := 232.0
const CW := 60.0                   # the room is 5 x 3 cells
const CH := 70.0
const WT := 4.0                    # wall thickness
const ME_HALF := Vector2(3.5, 6.5) # your body, for wall and drone contact
const BOT_HALF := Vector2(5.0, 6.0)
const ME_SPEED := 50.0
const SHOT_SPEED := 210.0
const MAX_SHOTS := 2
const FIRE_COOL := 0.22
const DRONE_PTS := 50
const BONUS_EACH := 10
const EXTRA_AT := 5000
const SIDES := ["W", "E", "N", "S"]
const TIER_COLORS := [Color(1.0, 0.75, 0.25), Color(1.0, 0.35, 0.4), Color(0.3, 0.9, 1.0), Color(0.45, 1.0, 0.45),
	Color(0.85, 0.45, 1.0), Color(1.0, 0.55, 0.2), Color(0.95, 0.95, 1.0), Color(1.0, 0.4, 0.85)]

var walls: Array = []              # Rect2s (the electrified walls, the sealed door included)
var seal := Rect2()                # the sealed door (also in walls)
var entry := "W"                   # the side you came in by
var me := Vector2.ZERO
var face := Vector2.RIGHT
var walk := 0.0                    # walk cycle
var shots: Array = []              # yours: {p, v}
var bolts: Array = []              # the drones': {p, v, from}
var drones: Array = []             # {p, v, think, cool, dead}
var bits: Array = []               # sparks and debris {p, v, life, c}
var room_n := 0                    # drones the room started with
var swept := false                 # all of this room's drones are down
var hunter: Dictionary = {}        # the Sweeper once it's in: {p, since}
var room_t := 0.0                  # seconds in this room
var state := "enter"               # enter / play / dead / exit
var state_t := 0.0
var fire_t := 0.0
var next_extra := EXTRA_AT
var rooms_swept := 0
var why := ""
var art: Node2D
var _nav := PackedByteArray()      # the bot's map (1 blocked), NAV px cells
var _nav_ok := false


func view_size() -> Vector2:
	return Vector2(VW, VH)


## Transparent: RoomArt (drawn behind) paints the floor.
func background() -> Color:
	return Color(0, 0, 0, 0)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "ROOM %d" % level]


func over_line() -> String:
	return "room %d  ·  %d rooms swept" % [level, rooms_swept]


# ---------------------------------------------------------------- difficulty
func drone_count() -> int:
	return mini(4 + level, 12)


func drone_speed() -> float:
	return minf(11.0 + 2.0 * float(level - 1), 30.0)


## How many drone bolts can be in the air at once.
func max_bolts() -> int:
	return mini(1 + (level - 1) / 2, 5)


func bolt_speed() -> float:
	return minf(70.0 + 5.0 * float(level - 1), 125.0)


## Seconds a drone waits between its own shots.
func drone_cool() -> float:
	return maxf(2.6 - 0.12 * float(level - 1), 1.1)


## The chance a drone walks into a wall without looking.
func careless() -> float:
	return maxf(0.35 - 0.04 * float(level - 1), 0.05)


## Seconds in a room before the Sweeper comes.
func hunter_secs() -> float:
	return maxf(16.0 - 0.6 * float(level - 1), 9.0)


func hunter_speed() -> float:
	return minf(22.0 + 2.2 * float(hunter.get("since", 0.0)), 58.0)


func tier_color() -> Color:
	return TIER_COLORS[(level - 1) % TIER_COLORS.size()]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	next_extra = EXTRA_AT
	rooms_swept = 0
	if art == null:
		art = RoomArt.new()
		art.show_behind_parent = true
		add_child(art)
	_new_room("W")


## Builds a room entered from side `from`: outer walls with a door in the
## middle of each side (yours sealed), and from each of the eight inner posts a
## wall in a random direction. Rooms where some part can't be reached are
## thrown away.
func _new_room(from: String) -> void:
	entry = from
	for tries in 40:
		walls = _outer_walls()
		for j in 2:
			for i in 4:
				var p := Vector2(RX0 + CW * float(i + 1), RY0 + CH * float(j + 1))
				var d: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][rng.randi() % 4]
				var q := p + d * (CW if d.y == 0.0 else CH)
				walls.append(wall(p, q))
		_build_nav()
		if _all_reachable():
			break
	me = door_spot(from, 12.0)
	face = -door_out(from)
	shots.clear()
	bolts.clear()
	bits.clear()
	hunter = {}
	room_t = 0.0
	fire_t = 0.0
	swept = false
	_place_drones()
	state = "enter"
	state_t = 0.9
	if art:
		(art as RoomArt).game = self
		art.queue_redraw()


func _outer_walls() -> Array:
	var out: Array = []
	var mx0 := RX0 + CW * 2.0
	var mx1 := RX0 + CW * 3.0
	var my0 := RY0 + CH
	var my1 := RY0 + CH * 2.0
	out.append(wall(Vector2(RX0, RY0), Vector2(mx0, RY0)))
	out.append(wall(Vector2(mx1, RY0), Vector2(RX1, RY0)))
	out.append(wall(Vector2(RX0, RY1), Vector2(mx0, RY1)))
	out.append(wall(Vector2(mx1, RY1), Vector2(RX1, RY1)))
	out.append(wall(Vector2(RX0, RY0), Vector2(RX0, my0)))
	out.append(wall(Vector2(RX0, my1), Vector2(RX0, RY1)))
	out.append(wall(Vector2(RX1, RY0), Vector2(RX1, my0)))
	out.append(wall(Vector2(RX1, my1), Vector2(RX1, RY1)))
	match entry:
		"W":
			seal = wall(Vector2(RX0, my0), Vector2(RX0, my1))
		"E":
			seal = wall(Vector2(RX1, my0), Vector2(RX1, my1))
		"N":
			seal = wall(Vector2(mx0, RY0), Vector2(mx1, RY0))
		_:
			seal = wall(Vector2(mx0, RY1), Vector2(mx1, RY1))
	out.append(seal)
	return out


## A wall along a straight line from a to b.
static func wall(a: Vector2, b: Vector2) -> Rect2:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(WT, WT) * 0.5
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(WT, WT) * 0.5
	return Rect2(lo, hi - lo)


static func door_out(side: String) -> Vector2:
	match side:
		"W":
			return Vector2.LEFT
		"E":
			return Vector2.RIGHT
		"N":
			return Vector2.UP
	return Vector2.DOWN


## A spot `inside` px in from the middle of a side's door.
static func door_spot(side: String, inside: float) -> Vector2:
	var mid := Vector2((RX0 + RX1) * 0.5, (RY0 + RY1) * 0.5)
	match side:
		"W":
			return Vector2(RX0 + inside, mid.y)
		"E":
			return Vector2(RX1 - inside, mid.y)
		"N":
			return Vector2(mid.x, RY0 + inside)
	return Vector2(mid.x, RY1 - inside)


static func opposite(side: String) -> String:
	return {"W": "E", "E": "W", "N": "S", "S": "N"}[side]


func _place_drones() -> void:
	drones.clear()
	var cells: Array = []
	var my_cell := Vector2i(int((me.x - RX0) / CW), int((me.y - RY0) / CH))
	for j in 3:
		for i in 5:
			if absi(i - my_cell.x) + absi(j - my_cell.y) >= 2:
				cells.append(Vector2i(i, j))
	# A shuffle with the game's own generator (Array.shuffle uses the global one).
	for k in range(cells.size() - 1, 0, -1):
		var m := rng.randi() % (k + 1)
		var tmp: Vector2i = cells[k]
		cells[k] = cells[m]
		cells[m] = tmp
	var n := mini(drone_count(), cells.size())
	for k in n:
		var cell: Vector2i = cells[k]
		for tries in 20:
			var p := Vector2(RX0 + CW * (float(cell.x) + rng.randf_range(0.25, 0.75)), RY0 + CH * (float(cell.y) + rng.randf_range(0.25, 0.75)))
			if not hits_wall(p, BOT_HALF + Vector2(4, 4)):
				drones.append({"p": p, "v": Vector2.ZERO, "think": rng.randf_range(0.2, 0.8), "cool": rng.randf_range(0.6, drone_cool()), "look": Vector2.ZERO})
				break
	room_n = drones.size()


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_move_bits(dt)
	match state:
		"enter":
			state_t -= dt
			_control(dt, inp, false)
			if state_t <= 0.0:
				state = "play"
		"play":
			room_t += dt
			_control(dt, inp, true)
			if state != "play":
				return
			_move_shots(dt)
			_move_drones(dt)
			_move_bolts(dt)
			_move_hunter(dt)
			_contacts()
		"dead":
			_move_shots(dt)
			_move_bolts(dt)
			state_t -= dt
			if state_t <= 0.0:
				if lives <= 0:
					game_over()
					return
				_new_room("W")
		"exit":
			state_t -= dt
			me += door_out(_exit_side) * ME_SPEED * dt
			if state_t <= 0.0:
				level += 1
				_new_room(opposite(_exit_side))


var _exit_side := "E"


## Moving and shooting. Holding FIRE stands you still and aims with the
## stick (or the arrows), firing as fast as it's allowed; a tap or click on the
## room fires towards that spot.
func _control(dt: float, inp: ArcadeInput, live: bool) -> void:
	fire_t -= dt
	var d := inp.dir
	if d.length() > 1.0:
		d = d.normalized()
	if inp.pointer_just and inp.pointer.x >= 0.0:
		var to := inp.pointer - me
		if to.length() > 3.0:
			face = snap8(to)
			if live:
				_fire()
		return
	if inp.a:
		if d.length() > 0.3:
			face = snap8(d)
		if live and (inp.a_just or fire_t <= 0.0):
			_fire()
		return
	if d.length() < 0.2:
		return
	# Eight ways, like the drones; a stick pushed part way walks slower.
	var step := snap8(d) * ME_SPEED * dt * (minf(d.length() * 1.4, 1.0) if inp.analog else 1.0)
	face = snap8(d)
	me += step
	walk += dt * 9.0
	if live:
		if hits_wall(me, ME_HALF):
			_die("wall")
			return
		var out := _outside()
		if out != "":
			if out == entry:
				me -= step
			else:
				_leave(out)
	else:
		me -= step if hits_wall(me, ME_HALF) or _outside() != "" else Vector2.ZERO


## Turns any direction into the nearest of the eight.
static func snap8(v: Vector2) -> Vector2:
	if v.length() < 0.001:
		return Vector2.RIGHT
	var a := roundf(v.angle() / (PI * 0.25)) * PI * 0.25
	return Vector2.from_angle(a).snapped(Vector2(0.0001, 0.0001)).normalized()


func _fire() -> void:
	if shots.size() >= MAX_SHOTS or fire_t > 0.0:
		return
	shots.append({"p": me + face * 6.0 + Vector2(0, -2), "v": face * SHOT_SPEED})
	fire_t = FIRE_COOL
	sfx("laser", 1.3, -5.0)


## The side whose door you've stepped out through, or "".
func _outside() -> String:
	if me.x < RX0 - 2.0:
		return "W"
	if me.x > RX1 + 2.0:
		return "E"
	if me.y < RY0 - 2.0:
		return "N"
	if me.y > RY1 + 2.0:
		return "S"
	return ""


func _leave(side: String) -> void:
	_exit_side = side
	state = "exit"
	state_t = 0.7
	shots.clear()
	bolts.clear()
	sfx("door", 1.0, -2.0)


func hits_wall(p: Vector2, half: Vector2) -> bool:
	var r := Rect2(p - half, half * 2.0)
	for w in walls:
		if (w as Rect2).intersects(r):
			return true
	return false


func _point_in_wall(p: Vector2) -> bool:
	for w in walls:
		if (w as Rect2).has_point(p):
			return true
	return false


## Whether nothing solid lies on the straight line from a to b.
func clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 4.0) + 1
	for k in range(1, n):
		if _point_in_wall(a.lerp(b, float(k) / float(n))):
			return false
	return true


func _move_shots(dt: float) -> void:
	for s in shots:
		var p: Vector2 = s.p
		var v: Vector2 = s.v
		var hit := false
		for k in 3:
			p += v * dt / 3.0
			if _point_in_wall(p) or not Rect2(0, 0, VW, VH).has_point(p):
				hit = true
				_spark(p, CYAN, 3)
				break
			for b in bolts:
				if (b.p as Vector2).distance_to(p) < 5.0:
					b.dead = true
					hit = true
					_spark(p, WHITE, 4)
					sfx("hit", 1.6, -8.0)
					break
			if hit:
				break
			for dr in drones:
				if Rect2((dr.p as Vector2) - BOT_HALF, BOT_HALF * 2.0).grow(1.0).has_point(p):
					_drone_down(dr, true)
					hit = true
					break
			if hit:
				break
		s.p = p
		s["dead"] = hit
	shots = shots.filter(func(s: Dictionary) -> bool: return not bool(s.get("dead", false)))
	bolts = bolts.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))
	drones = drones.filter(func(d: Dictionary) -> bool: return not bool(d.get("dead", false)))
	_check_swept()


## The 8-way direction from a to b if they line up (across, down or slanting).
static func lined_up(a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	if absf(d.x) < 5.0 or absf(d.y) < 5.0 or absf(absf(d.x) - absf(d.y)) < 6.0:
		return snap8(d)
	return Vector2.ZERO


func _move_drones(dt: float) -> void:
	var live := room_t > 0.9
	for dr in drones:
		if bool(dr.get("dead", false)):
			continue
		var p: Vector2 = dr.p
		dr.cool = float(dr.cool) - dt
		dr.look = (dr.look as Vector2).lerp((me - p).normalized(), minf(dt * 4.0, 1.0))
		if not live:
			continue
		dr.think = float(dr.think) - dt
		if float(dr.think) <= 0.0:
			_drone_think(dr)
		p += (dr.v as Vector2) * dt
		dr.p = p
		if hits_wall(p, BOT_HALF):
			_drone_down(dr, false)
			continue
		if p.x < RX0 + 4.0 or p.x > RX1 - 4.0 or p.y < RY0 + 4.0 or p.y > RY1 - 4.0:
			dr.p = p - (dr.v as Vector2) * dt
			dr.v = Vector2.ZERO
	# Drones that bump into each other both blow up.
	for i in drones.size():
		var a: Dictionary = drones[i]
		if bool(a.get("dead", false)):
			continue
		for j in range(i + 1, drones.size()):
			var b: Dictionary = drones[j]
			if not bool(b.get("dead", false)) and absf((a.p as Vector2).x - (b.p as Vector2).x) < BOT_HALF.x * 2.0 and absf((a.p as Vector2).y - (b.p as Vector2).y) < BOT_HALF.y * 2.0:
				_drone_down(a, false)
				_drone_down(b, false)
	drones = drones.filter(func(d: Dictionary) -> bool: return not bool(d.get("dead", false)))
	_check_swept()


## A drone decides what to do: fire if you're in line and its gun is ready
## (and the air isn't full of bolts), else walk towards you, mostly looking
## where it goes.
func _drone_think(dr: Dictionary) -> void:
	var p: Vector2 = dr.p
	dr.think = rng.randf_range(0.3, 0.7)
	var line := lined_up(p, me)
	if line != Vector2.ZERO and float(dr.cool) <= 0.0 and bolts.size() < max_bolts() and p.distance_to(me) < 300.0 and clear_line(p, me):
		bolts.append({"p": p + line * 7.0, "v": line * bolt_speed(), "from": dr})
		dr.cool = drone_cool()
		dr.v = Vector2.ZERO
		dr.think = 0.35
		sfx("shoot", 0.8, -7.0)
		return
	var dx := me.x - p.x
	var dy := me.y - p.y
	var want := Vector2(signf(dx) if absf(dx) > 4.0 else 0.0, signf(dy) if absf(dy) > 4.0 else 0.0)
	if want == Vector2.ZERO:
		dr.v = Vector2.ZERO
		return
	var choices: Array = [want.normalized(), Vector2(want.x, 0), Vector2(0, want.y)]
	if rng.randf() < 0.3:
		choices = [Vector2(want.x, 0), Vector2(0, want.y), want.normalized()]
	var look := float(dr.think) + 0.15
	if rng.randf() < careless():
		dr.v = (choices[0] as Vector2) * drone_speed()
		return
	for c in choices:
		var v: Vector2 = c
		if v == Vector2.ZERO:
			continue
		if not hits_wall(p + v * drone_speed() * look, BOT_HALF + Vector2(1, 1)) and not _near_drone(dr, p + v * drone_speed() * look):
			dr.v = v * drone_speed()
			return
	dr.v = Vector2.ZERO


func _near_drone(me_dr: Dictionary, at_p: Vector2) -> bool:
	for o in drones:
		if o != me_dr and not bool(o.get("dead", false)) and (o.p as Vector2).distance_to(at_p) < 14.0:
			return true
	return false


func _drone_down(dr: Dictionary, by_you: bool) -> void:
	if bool(dr.get("dead", false)):
		return
	dr.dead = true
	add_score(DRONE_PTS, (dr.p as Vector2) + Vector2(0, -10), GOLD)
	_spark(dr.p, tier_color(), 10)
	sfx("boom", 1.2 if by_you else 1.0, -3.0)
	_check_extra()


func _check_swept() -> void:
	if swept or room_n == 0 or not drones.is_empty() or state != "play":
		return
	swept = true
	rooms_swept += 1
	var bonus := BONUS_EACH * room_n
	add_score(bonus, Vector2(VW * 0.5, 120), GREEN)
	popup("ROOM SWEPT", Vector2(VW * 0.5, 104), WHITE, 1.6)
	sfx("bonus")
	_check_extra()


func _move_bolts(dt: float) -> void:
	for b in bolts:
		var p: Vector2 = b.p
		for k in 2:
			p += (b.v as Vector2) * dt * 0.5
			if _point_in_wall(p) or not Rect2(0, 0, VW, VH).has_point(p):
				b.dead = true
				_spark(p, tier_color(), 2)
				break
			for dr in drones:
				if dr != b.from and not bool(dr.get("dead", false)) and Rect2((dr.p as Vector2) - BOT_HALF, BOT_HALF * 2.0).has_point(p):
					_drone_down(dr, false)
					b.dead = true
					break
			if bool(b.get("dead", false)):
				break
		b.p = p
	bolts = bolts.filter(func(b: Dictionary) -> bool: return not bool(b.get("dead", false)))
	drones = drones.filter(func(d: Dictionary) -> bool: return not bool(d.get("dead", false)))
	_check_swept()


## The Sweeper: comes in by your door after hunter_secs(), straight through
## walls, faster all the time; shots fizzle on it.
func _move_hunter(dt: float) -> void:
	if hunter.is_empty():
		if room_t >= hunter_secs():
			hunter = {"p": door_spot(entry, 4.0), "since": 0.0}
			popup("THE SWEEPER!", Vector2(VW * 0.5, 40), RED, 1.4)
			sfx("warp", 0.6, 0.0)
		return
	hunter.since = float(hunter.since) + dt
	var p: Vector2 = hunter.p
	var to := me - p
	if to.length() > 0.5:
		p += to.normalized() * minf(hunter_speed() * dt, to.length())
	hunter.p = p
	for s in shots:
		if (s.p as Vector2).distance_to(p) < 8.0:
			s.dead = true
			_spark(s.p, GOLD, 4)
			sfx("bounce", 1.6, -6.0)
	shots = shots.filter(func(s: Dictionary) -> bool: return not bool(s.get("dead", false)))


func _contacts() -> void:
	var r := Rect2(me - ME_HALF, ME_HALF * 2.0)
	for dr in drones:
		if r.intersects(Rect2((dr.p as Vector2) - BOT_HALF, BOT_HALF * 2.0)):
			_drone_down(dr, false)
			_die("drone")
			return
	for b in bolts:
		if r.grow(1.0).has_point(b.p as Vector2):
			_die("bolt")
			return
	if not hunter.is_empty() and (hunter.p as Vector2).distance_to(me) < 9.0:
		_die("sweeper")


func _die(reason: String) -> void:
	why = reason
	lives -= 1
	state = "dead"
	state_t = 1.8
	sfx("die")
	_spark(me, CYAN, 14)
	if not reduced:
		shake(3.0, 0.4)
		flash(Color(0.6, 0.9, 1.0), 0.2)


func _check_extra() -> void:
	while score >= next_extra:
		next_extra += EXTRA_AT
		lives += 1
		sfx("extra")
		popup("EXTRA LIFE", Vector2(VW * 0.5, 60), GREEN, 1.5)


func _spark(p: Vector2, c: Color, n: int) -> void:
	if reduced:
		n = mini(n, 3)
	for k in n:
		var a := rng.randf() * TAU
		bits.append({"p": p, "v": Vector2.from_angle(a) * rng.randf_range(20.0, 70.0), "life": rng.randf_range(0.25, 0.6), "c": c})


func _move_bits(dt: float) -> void:
	for b in bits:
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.v = (b.v as Vector2) * 0.92
		b.life = float(b.life) - dt
	bits = bits.filter(func(b: Dictionary) -> bool: return float(b.life) > 0.0)


# ---------------------------------------------------------------- reachability and the bot's map
const NAV := 5.0
const NW := 64                     # covers x 0..320
const NH := 48                     # covers y 0..240


func _build_nav() -> void:
	_nav = PackedByteArray()
	_nav.resize(NW * NH)
	var pad := ME_HALF + Vector2(2.0, 2.0)
	for w in walls:
		var r: Rect2 = (w as Rect2).grow_individual(pad.x, pad.y, pad.x, pad.y)
		for y in range(maxi(int(floor(r.position.y / NAV)), 0), mini(int(ceil(r.end.y / NAV)), NH)):
			for x in range(maxi(int(floor(r.position.x / NAV)), 0), mini(int(ceil(r.end.x / NAV)), NW)):
				var c := Vector2((float(x) + 0.5) * NAV, (float(y) + 0.5) * NAV)
				if r.has_point(c):
					_nav[y * NW + x] = 1
	# Outside the room is off the map except straight out through a door.
	for y in NH:
		for x in NW:
			var c := Vector2((float(x) + 0.5) * NAV, (float(y) + 0.5) * NAV)
			if c.x < RX0 - 6.0 or c.x > RX1 + 6.0 or c.y < RY0 - 6.0 or c.y > RY1 + 6.0:
				_nav[y * NW + x] = 1
	_nav_ok = true


static func ncell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / NAV), 0, NW - 1), clampi(int(p.y / NAV), 0, NH - 1))


static func ncentre(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * NAV, (float(c.y) + 0.5) * NAV)


## Steps from the given cells to every cell (-1 where it can't get).
func nav_field(goals: Array) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(NW * NH)
	dist.fill(-1)
	var q := PackedInt32Array()
	for g in goals:
		var c: Vector2i = g
		var i := c.y * NW + c.x
		if dist[i] < 0:
			dist[i] = 0
			q.append(i)
	var k := 0
	while k < q.size():
		var i := q[k]
		k += 1
		var x := i % NW
		var y := i / NW
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var dd: Vector2i = d
			var nx := x + dd.x
			var ny := y + dd.y
			if nx < 0 or ny < 0 or nx >= NW or ny >= NH:
				continue
			var j := ny * NW + nx
			if dist[j] < 0 and _nav[j] == 0:
				dist[j] = dist[i] + 1
				q.append(j)
	return dist


## Every cell middle and every open door can be reached from your door.
func _all_reachable() -> bool:
	var dist := nav_field([ncell(door_spot(entry, 12.0))])
	for j in 3:
		for i in 5:
			var ok := false
			for oy in [-0.25, 0.0, 0.25]:
				for ox in [-0.25, 0.0, 0.25]:
					var c := ncell(Vector2(RX0 + CW * (float(i) + 0.5 + float(ox)), RY0 + CH * (float(j) + 0.5 + float(oy))))
					if dist[c.y * NW + c.x] >= 0:
						ok = true
			if not ok:
				return false
	for s in SIDES:
		if s != entry:
			var c2 := ncell(door_spot(s, -4.0))
			if dist[c2.y * NW + c2.x] < 0:
				return false
	return true


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Dodges drone bolts heading its way, stops to shoot any drone in line with a
## clear shot, otherwise walks the map towards the nearest drone; once the room
## is swept, the Sweeper is in or time runs short, it heads for the nearest
## open door. It looks again only every 0.15 s or so, and misjudges now and then.
var _plan := Vector2.ZERO
var _plan_fire := false
var _mode := ""                    # "dodge", "fire", "back" or "follow"
var _leaving := false
var _think_t := 0.0
var _field := PackedInt32Array()
var _field_goal := ""
var _field_t := 0.0


func bot(inp: ArcadeInput) -> void:
	if state != "play" and state != "enter":
		return
	_think_t -= STEP
	_field_t -= STEP
	if _think_t <= 0.0:
		_think_t = rng.randf_range(0.1, 0.2)
		_bot_think()
	if _mode == "follow":
		_follow(_leaving)
	elif _mode != "fire" and _plan != Vector2.ZERO and not _free(me + _plan * 3.0):
		_plan = Vector2.ZERO
	if _mode != "fire" and _plan != Vector2.ZERO and hits_wall(me + snap8(_plan) * ME_SPEED * STEP * 2.0, ME_HALF + Vector2(0.5, 0.5)):
		_plan = Vector2.ZERO
	inp.dir = _plan
	if _plan_fire:
		inp.a = true
		inp.a_just = fire_t <= 0.0


func _bot_think() -> void:
	_plan_fire = false
	_plan = Vector2.ZERO
	_mode = "dodge"
	if state == "enter":
		_mode = ""
		return
	# 1. A bolt on its way: step aside.
	for b in bolts:
		var bp: Vector2 = b.p
		var bv: Vector2 = b.v
		var rel := me - bp
		var tt := rel.dot(bv) / maxf(bv.length_squared(), 1.0)
		if tt < 0.0 or tt > 0.7:
			continue
		var miss := (bp + bv * tt).distance_to(me)
		if miss < 9.0 and rng.randf() > 0.12:
			var side := bv.orthogonal().normalized()
			for s in [side, -side]:
				var sv: Vector2 = s
				if (me - (bp + bv * tt)).dot(sv) < -2.0:
					continue
				if _free(me + sv * 10.0):
					_plan = sv
					return
			_plan = -side if _free(me - side * 10.0) else side
			return
	# 2. Leave? Then the nearest open door.
	var leaving := drones.is_empty() or not hunter.is_empty() or room_t > hunter_secs() - 2.5
	if not leaving:
		# 3. A drone in line with a clear shot: shoot it.
		for dr in drones:
			var dp: Vector2 = dr.p
			var line := lined_up(me, dp)
			if line != Vector2.ZERO and me.distance_to(dp) < 230.0 and clear_line(me + line * 6.0, dp):
				_plan = line
				_plan_fire = true
				_mode = "fire"
				return
		# Too close to a drone: back off.
		for dr in drones:
			var dp2: Vector2 = dr.p
			if dp2.distance_to(me) < 20.0:
				var away := (me - dp2).normalized()
				if _free(me + away * 8.0):
					_plan = away
					_mode = "back"
					return
	_mode = "follow"
	_leaving = leaving
	_follow(leaving)


func _free(p: Vector2) -> bool:
	var c := ncell(p)
	return _nav[c.y * NW + c.x] == 0 and not hits_wall(p, ME_HALF + Vector2(1, 1))


## Walks down the map towards drones (or doors when leaving).
func _follow(leaving: bool) -> void:
	var goal := "doors" if leaving else "drones"
	if goal != _field_goal or _field_t <= 0.0:
		var goals: Array = []
		if leaving:
			for s in SIDES:
				if s != entry:
					goals.append(ncell(door_spot(s, -6.0)))
		else:
			for dr in drones:
				# Cells in line with each drone, a fair way off.
				var dp: Vector2 = dr.p
				for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					var dv: Vector2 = (d as Vector2).normalized()
					for k in range(9, 30, 3):
						var c := ncell(dp + dv * NAV * float(k))
						if _nav[c.y * NW + c.x] != 0:
							break
						if k >= 12:
							goals.append(c)
		if goals.is_empty():
			goals.append(ncell(door_spot(opposite(entry), -6.0)))
		_field = nav_field(goals)
		_field_goal = goal
		_field_t = 0.5
	var here := ncell(me)
	var hd := _field[here.y * NW + here.x]
	if hd < 0:
		# Off the map (brushing a wall's margin): step back to the nearest open cell middle.
		_plan = (ncentre(_nearest_open(here)) - me).normalized()
		return
	if hd == 0:
		if leaving:
			for s in SIDES:
				if s != entry and me.distance_to(door_spot(s, -6.0)) < 12.0:
					_plan = door_out(s)
					return
		return
	var best := here
	var bd := hd
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var dd: Vector2i = d
		var n := here + dd
		if n.x < 0 or n.y < 0 or n.x >= NW or n.y >= NH:
			continue
		if dd.x != 0 and dd.y != 0 and (_nav[here.y * NW + n.x] != 0 or _nav[n.y * NW + here.x] != 0):
			continue
		var v := _field[n.y * NW + n.x]
		if v >= 0 and v < bd:
			bd = v
			best = n
	var to := ncentre(best) - me
	_plan = to.normalized() if to.length() > 0.5 else Vector2.ZERO


func _nearest_open(c: Vector2i) -> Vector2i:
	for r in range(1, 6):
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if x >= 0 and y >= 0 and x < NW and y < NH and _nav[y * NW + x] == 0:
					return Vector2i(x, y)
	return c


# ---------------------------------------------------------------- drawing
class RoomArt extends Node2D:
	var game: Node2D

	func _draw() -> void:
		draw_rect(Rect2(0, 0, VW, VH), Color(0.02, 0.02, 0.05))
		# Deck plates with rivets.
		var y := RY0
		while y < RY1:
			var x := RX0
			while x < RX1:
				draw_rect(Rect2(x + 1, y + 1, 18, 18), Color(0.06, 0.06, 0.11))
				draw_circle(Vector2(x + 3, y + 3), 0.6, Color(0.2, 0.22, 0.32))
				draw_circle(Vector2(x + 17, y + 17), 0.6, Color(0.2, 0.22, 0.32))
				x += 20.0
			y += 20.0
		# Hazard stripes at each open door, sealed glow at yours.
		if game == null:
			return
		var g = game
		for s in ["W", "E", "N", "S"]:
			var spot: Vector2 = g.door_spot(s, 0.0)
			var horiz: bool = s == "N" or s == "S"
			var c := Color(1.0, 0.8, 0.25, 0.35) if s != g.entry else Color(1.0, 0.3, 0.35, 0.25)
			for k in 6:
				var o := -25.0 + 10.0 * float(k)
				if horiz:
					draw_line(spot + Vector2(o, -3), spot + Vector2(o + 5, 3), c, 2.0)
				else:
					draw_line(spot + Vector2(-3, o), spot + Vector2(3, o + 5), c, 2.0)


func draw_game() -> void:
	var fade := 1.0
	if state == "exit":
		fade = clampf(state_t / 0.7, 0.0, 1.0)
	_draw_walls(fade)
	for dr in drones:
		_draw_drone(dr.p as Vector2, dr.look as Vector2, (dr.v as Vector2).length() > 0.1, fade)
	for b in bolts:
		var p: Vector2 = b.p
		var v: Vector2 = (b.v as Vector2).normalized()
		glow_line(p - v * 4.0, p + v * 2.0, tier_color().lightened(0.3), 1.6)
	for s in shots:
		var p2: Vector2 = s.p
		var v2: Vector2 = (s.v as Vector2).normalized()
		glow_line(p2 - v2 * 6.0, p2, CYAN, 1.6)
	if state != "dead" or fmod(state_t, 0.2) < 0.1:
		_draw_me(fade)
	if not hunter.is_empty():
		_draw_hunter(hunter.p as Vector2)
	for b in bits:
		var a := clampf(float(b.life) * 3.0, 0.0, 1.0)
		draw_rect(Rect2((b.p as Vector2) - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(b.c as Color, a))
	_draw_hud()


func _draw_walls(fade: float) -> void:
	var pulse := 0.0 if reduced else 0.15 * sin(t * 6.0)
	var wc := Color(0.3, 0.55, 1.0)
	for w in walls:
		var r: Rect2 = w
		var sealed := r == seal
		var c := Color(1.0, 0.3, 0.35) if sealed else wc
		draw_rect(r.grow(1.5), Color(c, (0.22 + pulse) * fade))
		draw_rect(r, Color(c.lightened(0.25), 0.95 * fade))
		draw_rect(r.grow(-1.2), Color(c.lightened(0.7), 0.7 * fade))
	# Crackles along the walls now and then.
	if not reduced and fade > 0.5:
		var k := int(t * 8.0) % walls.size()
		var r2: Rect2 = walls[k]
		var a := r2.position + Vector2(fmod(t * 97.0, maxf(r2.size.x, 1.0)), fmod(t * 61.0, maxf(r2.size.y, 1.0)))
		draw_line(a, a + Vector2(3, -3), Color(0.8, 0.95, 1.0, 0.8), 1.0)
		draw_line(a + Vector2(3, -3), a + Vector2(5, 1), Color(0.8, 0.95, 1.0, 0.8), 1.0)


func _draw_me(fade: float) -> void:
	var p := me
	var flip := -1.0 if face.x < -0.1 else 1.0
	var step_o := 0.0 if state != "play" else sin(walk) * 1.6
	var body := Color(0.85, 0.9, 1.0, fade)
	var visor := Color(CYAN, fade)
	# Legs, backpack, suit, helmet and visor.
	draw_line(p + Vector2(-1.5, 2), p + Vector2(-1.5 + step_o, 6.5), body, 1.6)
	draw_line(p + Vector2(1.5, 2), p + Vector2(1.5 - step_o, 6.5), body, 1.6)
	draw_rect(Rect2(p + Vector2(-3.5 * flip - (1.0 if flip > 0 else 0.0), -3), Vector2(2, 4.5)), Color(0.5, 0.55, 0.7, fade))
	draw_rect(Rect2(p + Vector2(-2.5, -3.5), Vector2(5, 6)), body)
	draw_circle(p + Vector2(0, -5), 3.0, body)
	draw_rect(Rect2(p + Vector2(-0.5 + 0.8 * flip, -6.2), Vector2(2.4, 1.8)), visor)
	# The blaster arm points the way you face.
	draw_line(p + Vector2(0, -1), p + Vector2(0, -1) + face * 4.5, Color(GOLD, fade), 1.4)


func _draw_drone(p: Vector2, look: Vector2, moving: bool, fade: float) -> void:
	var c := tier_color()
	var bob := 0.0 if reduced or not moving else sin(t * 10.0 + p.x) * 0.6
	var q := p + Vector2(0, bob)
	# A boxy body on a hover ring, a dome head with a single scanning eye.
	draw_arc(q + Vector2(0, 6), 4.0, PI, TAU, 10, Color(c, 0.5 * fade), 1.2)
	draw_rect(Rect2(q + Vector2(-4.5, -1), Vector2(9, 6)), Color(c.darkened(0.35), fade))
	draw_rect(Rect2(q + Vector2(-4.5, -1), Vector2(9, 1.4)), Color(c.lightened(0.3), fade))
	draw_circle(q + Vector2(0, -2.5), 4.2, Color(c, fade))
	draw_line(q + Vector2(0, -6.5), q + Vector2(0, -9), Color(c.lightened(0.4), fade), 1.0)
	draw_circle(q + Vector2(0, -9.3), 0.9, Color(1.0, 1.0, 1.0, fade))
	var eye := q + Vector2(0, -2.5) + look.normalized() * 1.8
	draw_circle(eye, 1.6, Color(0.05, 0.02, 0.06, fade))
	draw_circle(eye, 0.9, Color(1.0, 0.25, 0.3, fade))


func _draw_hunter(p: Vector2) -> void:
	var hop := 0.0 if reduced else absf(sin(t * 7.0)) * 7.0
	var q := p - Vector2(0, hop)
	draw_circle(p + Vector2(0, 5), 5.0 - hop * 0.25, Color(0, 0, 0, 0.35))
	glow_circle(q, 6.5, Color(1.0, 0.85, 0.3), true)
	draw_circle(q, 5.0, Color(0.95, 0.65, 0.15))
	# Spinning brushes round the rim.
	var spin := t * (2.0 if reduced else 9.0)
	for k in 8:
		var a := spin + TAU * float(k) / 8.0
		draw_line(q + Vector2.from_angle(a) * 5.5, q + Vector2.from_angle(a) * 8.5, Color(1.0, 0.9, 0.5, 0.9), 1.2)
	draw_circle(q + Vector2(0, -0.5), 2.2, Color(0.1, 0.02, 0.02))
	draw_circle(q + Vector2(0, -0.5), 1.3, Color(1.0, 0.2, 0.2))


func _draw_hud() -> void:
	text(UiKit.num(score), Vector2(8, 13), 11, CYAN)
	for k in mini(lives, 6):
		var p := Vector2(92.0 + 9.0 * float(k), 9.0)
		draw_circle(p, 2.6, Color(0.85, 0.9, 1.0))
		draw_rect(Rect2(p + Vector2(-0.4, -1.2), Vector2(1.8, 1.2)), CYAN)
	text("ROOM %d" % level, Vector2(VW * 0.5 + 10.0, 13), 8, WHITE, 0.5, false)
	if hunter.is_empty() and state == "play" and room_t > hunter_secs() - 4.0 and fmod(t, 0.5) < 0.3:
		text("HURRY", Vector2(VW * 0.5 + 60.0, 13), 7, RED, 0.5, false)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW - 6.0, 13), 7, GOLD, 1.0, false)
	if state == "enter" and level == 1 and room_t == 0.0 and lives == 3 and score == 0:
		text("SWEEP THE STATION", Vector2(VW * 0.5, 74), 11, WHITE, 0.5)
	if state == "dead" and why == "wall":
		text("ZAPPED!", Vector2(VW * 0.5, 74), 12, Color(0.6, 0.9, 1.0), 0.5)

extends ArcadeGame
## Hive Siege (fixed space shooter style). Rows of Hive drones march side to
## side above a moon colony, stepping down each time they reach an edge and
## speeding up as their numbers fall. Bleep-0's hover cannon shoots up at them
## from behind four crumbling asteroid shields. Now and then the Hive Queen
## crosses the top: hit her for a bonus and catch the honey pod she drops for a
## Twin Beam. The drones, the queen, the shields and the waves are this game's own.

const VW := 240.0
const VH := 320.0
const COLS := 9
const ROWS := 5
const DX := 20.0
const DY := 16.0
const DRONE_W := 14.0
const DRONE_H := 10.0
const PY := 300.0                 # the cannon's centre line
const GROUND := 309.0
const LAND_Y := 290.0             # a drone's bottom reaching this has landed
const CANNON_W := 15.0
const CANNON_SPEED := 115.0
const SHOT_SPEED := 290.0
const QUEEN_Y := 32.0
const SHIELD_X := [36.0, 92.0, 148.0, 204.0]
const SHIELD_Y := 250.0
const SH_W := 14                  # shield cells across (2 units each)
const SH_H := 9
const CELL := 2.0
const ROW_PTS := [30, 20, 20, 10, 10]
const QUEEN_PTS := [100, 150, 200, 300, 500]
const EXTRA_FIRST := 5000
const EXTRA_EVERY := 10000
const TWIN_SECS := 12.0

var alive := PackedByteArray()
var alive_n := 0
var fx := 0.0                     # formation's left edge (column 0's centre - DRONE_W/2)
var fy := 0.0                     # row 0's top
var march_dir := 1
var march_t := 0.0
var frame := 0
var _beat := 0
var px := VW * 0.5
var shots: Array = []             # player beams: {p}
var stings: Array = []            # Hive stingers: {p, kind: zig|dart, ph}
var sting_t := 1.5
var queen := {}                   # {x, dir} while crossing
var queen_t := 20.0
var pod := {}                     # {p} while falling
var twin_t := 0.0
var shields: Array = []           # one PackedByteArray of SH_W x SH_H per shield
var parts: Array = []             # explosion sparks: {p, v, t, c}
var dying := 0.0
var clear_t := 0.0
var land_t := 0.0
var ready_t := 0.0
var zapped := 0
var queens_hit := 0
var next_extra := EXTRA_FIRST
var _dragged := false
var _last_ptr := Vector2(-1, -1)
var _bot_hold := 0.0


func view_size() -> Vector2:
	return Vector2(VW, VH)


func hud_lines() -> Array:
	return ["LIVES %d" % lives, "WAVE %d" % level]


func over_line() -> String:
	return "%d drones zapped  ·  %d queens  ·  wave %d" % [zapped, queens_hit, level]


# ---------------------------------------------------------------- set up
func reset() -> void:
	lives = 3
	zapped = 0
	queens_hit = 0
	next_extra = EXTRA_FIRST
	_new_wave()


func _new_wave() -> void:
	alive.resize(ROWS * COLS)
	alive.fill(1)
	alive_n = ROWS * COLS
	fx = (VW - _form_w()) * 0.5
	fy = _start_y()
	march_dir = 1
	march_t = 0.0
	frame = 0
	shots.clear()
	stings.clear()
	sting_t = 1.6
	queen = {}
	queen_t = rng.randf_range(16.0, 24.0)
	pod = {}
	clear_t = 0.0
	ready_t = 1.2
	px = VW * 0.5
	_build_shields()


func _form_w() -> float:
	return DX * float(COLS - 1) + DRONE_W


## Each wave starts a little lower (down to a limit).
func _start_y() -> float:
	return 46.0 + 8.0 * float(mini(level - 1, 5))


func _build_shields() -> void:
	shields.clear()
	for s in SHIELD_X.size():
		var cells := PackedByteArray()
		cells.resize(SH_W * SH_H)
		for j in SH_H:
			for i in SH_W:
				var dx := (float(i) - 6.5) / 7.2
				var dy := (float(j) - 5.5) / 6.0
				var on := dx * dx + dy * dy < 1.0 or (j >= 4 and absf(float(i) - 6.5) < 6.8)
				# A notch underneath, where the cannon shelters.
				if j >= SH_H - 2 and absf(float(i) - 6.5) < 2.0:
					on = false
				# A few pits so the rock looks rough.
				if on and _hash(s, i, j) < 0.05 and j > 0 and j < SH_H - 2:
					on = false
				cells[j * SH_W + i] = 1 if on else 0
		shields.append(cells)


func _hash(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h) % 1000) / 1000.0


# ---------------------------------------------------------------- the swarm
func drone_pos(r: int, c: int) -> Vector2:
	return Vector2(fx + DRONE_W * 0.5 + DX * float(c), fy + DRONE_H * 0.5 + DY * float(r))


func is_alive(r: int, c: int) -> bool:
	return alive[r * COLS + c] == 1


## The live drones' extent: [min x, max x, max y] (centres).
func _bounds() -> Array:
	var lo := INF
	var hi := -INF
	var bottom := -INF
	for r in ROWS:
		for c in COLS:
			if alive[r * COLS + c] == 1:
				var p := drone_pos(r, c)
				lo = minf(lo, p.x)
				hi = maxf(hi, p.x)
				bottom = maxf(bottom, p.y)
	return [lo, hi, bottom]


## Seconds between march steps: slow when the swarm is full, very fast for the last few.
func march_secs() -> float:
	var full := float(ROWS * COLS - 1)
	var k := float(maxi(alive_n - 1, 0)) / full
	return maxf((0.045 + 0.3 * k * k + 0.2 * k) * pow(0.9, float(mini(level - 1, 6))), 0.03)


func _march() -> void:
	var b := _bounds()
	var edge := float(b[1]) + DRONE_W * 0.5 + 3.0 > VW - 3.0 if march_dir > 0 else float(b[0]) - DRONE_W * 0.5 - 3.0 < 3.0
	if edge:
		fy += 8.0
		march_dir = -march_dir
	else:
		fx += 3.0 * float(march_dir)
	frame = 1 - frame
	sfx("step", [1.0, 0.89, 0.79, 0.71][_beat % 4], -5.0)
	_beat += 1
	# Low drones grind through the shields.
	for r in ROWS:
		for c in COLS:
			if alive[r * COLS + c] == 1:
				var p := drone_pos(r, c)
				if p.y + DRONE_H * 0.5 >= SHIELD_Y:
					_erode_rect(Rect2(p - Vector2(DRONE_W, DRONE_H) * 0.5, Vector2(DRONE_W, DRONE_H)))


# ---------------------------------------------------------------- rules
func tick(dt: float, inp: ArcadeInput) -> void:
	_tick_parts(dt)
	if dying > 0.0:
		dying -= dt
		if dying <= 0.0:
			if lives <= 0:
				game_over()
				return
			px = VW * 0.5
			ready_t = 0.8
		return
	if clear_t > 0.0:
		clear_t -= dt
		if clear_t <= 0.0:
			level += 1
			_new_wave()
		return
	if land_t > 0.0:
		land_t -= dt
		if land_t <= 0.0:
			if lives <= 0:
				game_over()
				return
			fy = _start_y()
			ready_t = 0.8
		return
	_move_cannon(dt, inp)
	if ready_t > 0.0:
		ready_t -= dt
		return
	twin_t = maxf(twin_t - dt, 0.0)
	# Fire: one beam in the air at a time (two with the Twin Beam).
	var want := inp.a or inp.pointer_down
	if want and shots.size() < (2 if twin_t > 0.0 else 1):
		var last_y: float = shots[shots.size() - 1].p.y if not shots.is_empty() else INF
		if shots.is_empty() or last_y < PY - 60.0:
			shots.append({"p": Vector2(px, PY - 7.0)})
			sfx("shoot", 1.15 if twin_t > 0.0 else 1.0, -3.0)
	_tick_shots(dt)
	if clear_t > 0.0:
		return
	march_t += dt
	if march_t >= march_secs():
		march_t = 0.0
		_march()
	_tick_stings(dt)
	_tick_queen(dt)
	_tick_pod(dt)
	if score >= next_extra:
		next_extra += EXTRA_EVERY
		lives += 1
		sfx("extra")
		popup("EXTRA CANNON!", Vector2(VW * 0.5, 200), GREEN, 1.5)
	# Landed?
	if dying <= 0.0 and alive_n > 0 and float(_bounds()[2]) + DRONE_H * 0.5 >= LAND_Y:
		lives -= 1
		land_t = 2.0
		stings.clear()
		shots.clear()
		sfx("die", 0.7)
		popup("THE HIVE HAS LANDED!", Vector2(VW * 0.5, 160), RED, 1.8)
		if not reduced:
			shake(3.0, 0.5)


func _move_cannon(dt: float, inp: ArcadeInput) -> void:
	if dying > 0.0:
		return
	px += inp.dir.x * CANNON_SPEED * dt
	if inp.pointer_down:
		# Touch: drag anywhere; the cannon follows the finger's movement.
		if _last_ptr.x >= 0.0 and not inp.pointer_just:
			px += (inp.pointer.x - _last_ptr.x) * 1.25
		_last_ptr = inp.pointer
	elif inp.pointer.x >= 0.0 and inp.pointer != _last_ptr and not inp.pointer_up:
		# Mouse on a computer: the cannon goes where the pointer is.
		px = move_toward(px, inp.pointer.x, CANNON_SPEED * 1.6 * dt)
		_last_ptr = inp.pointer
	if inp.pointer_up:
		_last_ptr = Vector2(-1, -1)
	px = clampf(px, CANNON_W * 0.5 + 2.0, VW - CANNON_W * 0.5 - 2.0)


func _tick_shots(dt: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var s: Dictionary = shots[i]
		var hit := false
		var travel := SHOT_SPEED * dt
		while travel > 0.0 and not hit:
			var stp := minf(travel, 2.5)
			travel -= stp
			s.p = Vector2(s.p.x, s.p.y - stp)
			hit = _shot_hits(s.p)
		if hit or s.p.y < 20.0:
			shots.remove_at(i)
		i -= 1


## What a rising beam at p runs into (true: it's used up).
func _shot_hits(p: Vector2) -> bool:
	if _erode_at(p, 1.7, 2):
		return true
	# A stinger: both burst.
	for k in stings.size():
		var st: Dictionary = stings[k]
		if absf(float(st.p.x) - p.x) < 3.0 and absf(float(st.p.y) - p.y) < 5.0:
			stings.remove_at(k)
			_burst(p, GOLD, 6)
			add_score(5)
			sfx("pop", 1.3, -4.0)
			return true
	# A drone.
	var c := int(floor((p.x - fx) / DX))
	if c >= 0 and c < COLS:
		for r in range(ROWS - 1, -1, -1):
			if alive[r * COLS + c] == 0:
				continue
			var dp := drone_pos(r, c)
			if absf(p.x - dp.x) <= DRONE_W * 0.5 and absf(p.y - dp.y) <= DRONE_H * 0.5:
				_kill(r, c)
				return true
	# The queen.
	if not queen.is_empty() and absf(p.x - float(queen.x)) < 11.0 and absf(p.y - QUEEN_Y) < 6.0:
		var pts: int = QUEEN_PTS[rng.randi() % QUEEN_PTS.size()]
		add_score(pts, Vector2(float(queen.x), QUEEN_Y + 12.0), PINK)
		_burst(Vector2(float(queen.x), QUEEN_Y), PINK, 26)
		pod = {"p": Vector2(float(queen.x), QUEEN_Y + 6.0)}
		queen = {}
		queens_hit += 1
		sfx("bonus")
		if not reduced:
			shake(2.0, 0.25)
		return true
	return false


func _kill(r: int, c: int) -> void:
	alive[r * COLS + c] = 0
	alive_n -= 1
	zapped += 1
	var at := drone_pos(r, c)
	add_score(ROW_PTS[r])
	_burst(at, _row_color(r), 12)
	sfx("hit", 0.9 + 0.05 * float(r))
	if alive_n == 0:
		clear_t = 2.0
		stings.clear()
		sfx("level")
		popup("WAVE %d CLEARED!" % level, Vector2(VW * 0.5, 150), CYAN, 1.8)


func _tick_stings(dt: float) -> void:
	sting_t -= dt
	var cap := 2 + mini(level, 4)
	if sting_t <= 0.0 and stings.size() < cap and alive_n > 0:
		sting_t = rng.randf_range(0.45, 1.25) * pow(0.9, float(mini(level - 1, 6)))
		# Half the time from the column above the cannon, else any column.
		var col := -1
		if rng.randf() < 0.5:
			col = clampi(int(floor((px - fx) / DX)), 0, COLS - 1)
		var cols: Array = []
		for c in COLS:
			for r in ROWS:
				if alive[r * COLS + c] == 1:
					cols.append(c)
					break
		if not cols.has(col):
			col = cols[rng.randi() % cols.size()]
		for r in range(ROWS - 1, -1, -1):
			if alive[r * COLS + col] == 1:
				var at := drone_pos(r, col) + Vector2(0, DRONE_H * 0.5 + 2.0)
				stings.append({"p": at, "kind": "zig" if rng.randf() < 0.6 else "dart", "ph": rng.randf() * TAU})
				break
	var speed_k := 1.0 + 0.06 * float(mini(level - 1, 6))
	var i := stings.size() - 1
	while i >= 0:
		var st: Dictionary = stings[i]
		var v := (85.0 if String(st.kind) == "zig" else 125.0) * speed_k
		st.ph = float(st.ph) + dt * 14.0
		var travel := v * dt
		var gone := false
		while travel > 0.0 and not gone:
			var stp := minf(travel, 2.5)
			travel -= stp
			st.p = Vector2(st.p.x, st.p.y + stp)
			if _erode_at(_sting_tip(st), 2.0, 3):
				gone = true
			elif dying <= 0.0 and absf(_sting_tip(st).x - px) < CANNON_W * 0.5 and _sting_tip(st).y > PY - 5.0 and _sting_tip(st).y < PY + 5.0:
				_hit_cannon()        # clears every stinger
				return
		if gone or st.p.y > GROUND:
			if not gone:
				_burst(Vector2(st.p.x, GROUND - 1.0), Color(1.0, 0.6, 0.3), 3)
			stings.remove_at(i)
		i -= 1


func _sting_tip(st: Dictionary) -> Vector2:
	var p: Vector2 = st.p
	if String(st.kind) == "zig":
		p.x += sin(float(st.ph)) * 1.8
	return p


func _hit_cannon() -> void:
	lives -= 1
	dying = 1.6
	stings.clear()
	shots.clear()
	twin_t = 0.0
	_burst(Vector2(px, PY), CYAN, 30)
	sfx("die")
	if not reduced:
		shake(3.0, 0.4)
	flash(Color(1, 0.4, 0.3), 0.15)


func _tick_queen(dt: float) -> void:
	if queen.is_empty():
		queen_t -= dt
		if queen_t <= 0.0 and alive_n > 6:
			queen_t = rng.randf_range(18.0, 28.0)
			var d := 1 if rng.randf() < 0.5 else -1
			queen = {"x": -14.0 if d > 0 else VW + 14.0, "dir": d}
			sfx("warp", 0.8, -4.0)
		return
	queen.x = float(queen.x) + 42.0 * float(queen.dir) * dt
	if float(queen.x) < -20.0 or float(queen.x) > VW + 20.0:
		queen = {}


func _tick_pod(dt: float) -> void:
	if pod.is_empty():
		return
	pod.p = Vector2(pod.p.x, pod.p.y + 55.0 * dt)
	var p: Vector2 = pod.p
	if dying <= 0.0 and absf(p.x - px) < CANNON_W * 0.5 + 4.0 and absf(p.y - PY) < 7.0:
		twin_t = TWIN_SECS
		pod = {}
		sfx("powerup")
		popup("TWIN BEAM!", Vector2(px, PY - 22.0), GOLD, 1.2)
	elif p.y > GROUND:
		pod = {}


# ---------------------------------------------------------------- shields
func _shield_cell(p: Vector2) -> Vector3i:
	for s in SHIELD_X.size():
		var x0: float = SHIELD_X[s] - SH_W * CELL * 0.5
		var i := int(floor((p.x - x0) / CELL))
		var j := int(floor((p.y - SHIELD_Y) / CELL))
		if i >= 0 and i < SH_W and j >= 0 and j < SH_H:
			return Vector3i(s, i, j)
	return Vector3i(-1, 0, 0)


## Blasts a ragged bite out of a shield if p is on rock.
func _erode_at(p: Vector2, radius: float, extra: int) -> bool:
	var c := _shield_cell(p)
	if c.x < 0:
		return false
	var cells: PackedByteArray = shields[c.x]
	if cells[c.z * SH_W + c.y] == 0:
		return false
	var rr := int(ceil(radius / CELL))
	for j in range(c.z - rr, c.z + rr + 1):
		for i in range(c.y - rr, c.y + rr + 1):
			if i < 0 or i >= SH_W or j < 0 or j >= SH_H:
				continue
			var d := Vector2(i - c.y, j - c.z).length() * CELL
			if d <= radius * 0.7 or (d <= radius + 1.0 and rng.randf() < 0.55):
				cells[j * SH_W + i] = 0
	for k in extra:
		var i2 := c.y + rng.randi_range(-rr - 1, rr + 1)
		var j2 := c.z + rng.randi_range(-rr - 1, rr + 1)
		if i2 >= 0 and i2 < SH_W and j2 >= 0 and j2 < SH_H and rng.randf() < 0.4:
			cells[j2 * SH_W + i2] = 0
	shields[c.x] = cells
	_burst(p, Color(0.75, 0.6, 0.45), 4)
	return true


func _erode_rect(r: Rect2) -> void:
	for s in SHIELD_X.size():
		var x0: float = SHIELD_X[s] - SH_W * CELL * 0.5
		var cells: PackedByteArray = shields[s]
		var changed := false
		for j in SH_H:
			for i in SH_W:
				if cells[j * SH_W + i] == 1 and r.has_point(Vector2(x0 + (i + 0.5) * CELL, SHIELD_Y + (j + 0.5) * CELL)):
					cells[j * SH_W + i] = 0
					changed = true
		if changed:
			shields[s] = cells


func shield_cells(s: int) -> int:
	var n := 0
	for v in shields[s]:
		n += v
	return n


# ---------------------------------------------------------------- sparks
func _burst(at: Vector2, c: Color, n: int) -> void:
	if parts.size() > 160:
		return
	for k in n:
		var a := rng.randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * rng.randf_range(20.0, 80.0), "t": rng.randf_range(0.25, 0.6), "c": c})


func _tick_parts(dt: float) -> void:
	var i := parts.size() - 1
	while i >= 0:
		var q: Dictionary = parts[i]
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			parts.remove_at(i)
		else:
			q.p = Vector2(q.p) + Vector2(q.v) * dt
			q.v = Vector2(q.v) * 0.93
		i -= 1


# ---------------------------------------------------------------- the bot (attract mode and tests)
## Stands under the nearest low drone (leading the march), shoots the queen
## with a lead, catches honey pods, and picks the nearest spot no unshielded
## stinger will reach before (or while) it gets there.
func bot(inp: ArcadeInput) -> void:
	if dying > 0.0 or clear_t > 0.0 or land_t > 0.0:
		return
	var target := px
	var best := INF
	var step_v := 3.0 / maxf(march_secs(), 0.03)
	for c in COLS:
		for r in range(ROWS - 1, -1, -1):
			if alive[r * COLS + c] == 1:
				var dp := drone_pos(r, c)
				var lead := float(march_dir) * step_v * ((PY - dp.y) / SHOT_SPEED)
				var cost := absf(dp.x + lead - px) - dp.y * 0.6
				if cost < best:
					best = cost
					target = clampf(dp.x + lead, 10.0, VW - 10.0)
				break
	if not queen.is_empty():
		var qx := float(queen.x) + 42.0 * float(queen.dir) * ((PY - QUEEN_Y) / SHOT_SPEED)
		if qx > 10.0 and qx < VW - 10.0 and absf(qx - px) < 70.0:
			target = qx
	if not pod.is_empty() and float(pod.p.y) > 150.0:
		target = float(pod.p.x)
	# Threats: stingers no shield will stop, with when they reach the cannon line.
	var threats: Array = []
	for st in stings:
		if _sting_blocked(st):
			continue
		var sp: Vector2 = st.p
		var v := (85.0 if String(st.kind) == "zig" else 125.0) * (1.0 + 0.06 * float(mini(level - 1, 6)))
		# x, when it reaches the cannon's band, when it has passed it.
		threats.append(Vector3(sp.x, (PY - 6.0 - sp.y) / v, (PY + 6.0 - sp.y) / v))
	var go := px
	var go_cost := INF
	for k in range(-12, 13):
		var x := clampf(px + 4.0 * float(k), 10.0, VW - 10.0)
		var cost := absf(x - target) + (14.0 if _rock_above(x) else 0.0)
		for th: Vector3 in threats:
			if th.z < 0.0 or th.y > 1.3:
				continue
			# Standing at x while it passes?
			if absf(th.x - x) < CANNON_W * 0.5 + 4.5 and th.z > absf(x - px) / CANNON_SPEED - 0.1:
				cost += 1000.0 + 100.0 * maxf(th.z, 0.0)
			# Passing under it on the way?
			elif (th.x - px) * (x - th.x) > 0.0:
				var tp := absf(th.x - px) / CANNON_SPEED
				if tp > th.y - 0.12 and tp < th.z + 0.12:
					cost += 1000.0
		if cost < go_cost:
			go_cost = cost
			go = x
	var d := go - px
	inp.dir.x = clampf(d / 4.0, -1.0, 1.0)
	inp.a = (absf(target - px) < 6.0 or not queen.is_empty()) and not _rock_above(px)


## True if the cannon's beam would hit its own shield.
func _rock_above(x: float) -> bool:
	var y := SHIELD_Y
	while y < SHIELD_Y + SH_H * CELL:
		var c := _shield_cell(Vector2(x, y))
		if c.x >= 0 and (shields[c.x] as PackedByteArray)[c.z * SH_W + c.y] == 1:
			return true
		y += CELL
	return false


## True if a shield's rock lies between this stinger and the cannon.
func _sting_blocked(st: Dictionary) -> bool:
	var p: Vector2 = st.p
	if p.y > SHIELD_Y + SH_H * CELL:
		return false
	var y := maxf(p.y, SHIELD_Y)
	while y < SHIELD_Y + SH_H * CELL:
		for dx: float in [-1.8, 0.0, 1.8]:
			var c := _shield_cell(Vector2(p.x + (dx if String(st.kind) == "zig" else 0.0), y))
			if c.x >= 0 and (shields[c.x] as PackedByteArray)[c.z * SH_W + c.y] == 1:
				return true
		y += CELL
	return false


# ---------------------------------------------------------------- drawing
func _row_color(r: int) -> Color:
	return [PINK, GOLD, GOLD, GREEN, GREEN][r]


func draw_game() -> void:
	stars(50, 5)
	# A moon colony on the horizon.
	draw_rect(Rect2(0, GROUND, VW, VH - GROUND), Color(0.1, 0.08, 0.16))
	glow_line(Vector2(0, GROUND), Vector2(VW, GROUND), Color(VIOLET, 0.8), 1.0)
	for dx: float in [112.0, 140.0]:
		draw_circle(Vector2(dx, GROUND + 6.0), 3.0, Color(0.25, 0.2, 0.35))
		draw_circle(Vector2(dx, GROUND + 5.0), 1.0, Color(GOLD, 0.7))
	# Shields.
	for s in shields.size():
		var cells: PackedByteArray = shields[s]
		var x0: float = SHIELD_X[s] - SH_W * CELL * 0.5
		for j in SH_H:
			for i in SH_W:
				if cells[j * SH_W + i] == 1:
					var h := _hash(s, i, j)
					var c := Color(0.55, 0.44, 0.36).lerp(Color(0.78, 0.66, 0.52), h) if j > 0 else Color(0.85, 0.75, 0.6)
					draw_rect(Rect2(x0 + i * CELL - 0.2, SHIELD_Y + j * CELL - 0.2, CELL + 0.4, CELL + 0.4), c)
	# The swarm.
	for r in ROWS:
		for c in COLS:
			if alive[r * COLS + c] == 1:
				_draw_drone(drone_pos(r, c), r)
	# The queen.
	if not queen.is_empty():
		_draw_queen(Vector2(float(queen.x), QUEEN_Y))
	# Honey pod.
	if not pod.is_empty():
		var pp: Vector2 = pod.p
		draw_circle(pp, 5.0, Color(GOLD, 0.25))
		draw_colored_polygon(_hex(pp, 3.6), Color(1.0, 0.78, 0.2))
		text("2", pp + Vector2(0, 0.5), 6, Color(0.4, 0.2, 0.0), 0.5, false)
	# Beams and stingers.
	for s in shots:
		var sp: Vector2 = s.p
		draw_line(sp, sp + Vector2(0, 7), Color(CYAN, 0.3), 3.0)
		draw_line(sp, sp + Vector2(0, 7), Color(0.85, 1.0, 1.0), 1.2)
	for st in stings:
		var tp := _sting_tip(st)
		if String(st.kind) == "zig":
			var pts := PackedVector2Array()
			for k in 5:
				var yy := tp.y - 8.0 + 2.0 * float(k)
				pts.append(Vector2(tp.x + (1.6 if (k + int(float(st.ph))) % 2 == 0 else -1.6), yy))
			draw_polyline(pts, Color(1.0, 0.7, 0.25), 1.2)
		else:
			draw_line(tp + Vector2(0, -7), tp, Color(RED, 0.4), 3.0)
			draw_colored_polygon(PackedVector2Array([tp, tp + Vector2(-1.6, -4), tp + Vector2(1.6, -4)]), Color(1.0, 0.45, 0.4))
			draw_line(tp + Vector2(0, -7), tp + Vector2(0, -3), Color(1.0, 0.7, 0.6), 1.0)
	# The cannon.
	if dying <= 0.0 and (ready_t <= 0.0 or int(ready_t * 8.0) % 2 == 0 or steps < 30):
		_draw_cannon(Vector2(px, PY))
	# Sparks.
	for q in parts:
		var a := clampf(float(q.t) / 0.35, 0.0, 1.0)
		var qp: Vector2 = q.p
		draw_rect(Rect2(qp - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color(q.c, a))
	# Score bar and lives.
	draw_rect(Rect2(0, 0, VW, 18), Color(0, 0, 0, 0.6))
	text(UiKit.num(score), Vector2(6, 9), 11, GREEN)
	text("BEST %s" % UiKit.num(maxi(score, ArcadeScores.best(game_id))), Vector2(VW * 0.5, 9), 9, GOLD, 0.5)
	text("WAVE %d" % level, Vector2(VW - 6, 9), 9, VIOLET, 1.0)
	for k in mini(lives - 1, 6):
		_draw_cannon(Vector2(12.0 + 16.0 * float(k), 315.0), 0.6)
	if twin_t > 0.0:
		var w := 40.0 * twin_t / TWIN_SECS
		draw_rect(Rect2(VW - 50.0, 313.0, w, 3.0), GOLD)
		text("TWIN", Vector2(VW - 54.0, 314.5), 6, GOLD, 1.0, false)
	if ready_t > 0.0 and steps > 30 and clear_t <= 0.0:
		text("GET READY", Vector2(VW * 0.5, 225), 11, CYAN, 0.5)


## Hive drones: a hex body with flapping wings. Royals (top row) wear a crest,
## workers have stripes, grubs are round with little legs.
func _draw_drone(at: Vector2, r: int) -> void:
	var c := _row_color(r)
	var up := frame == 0
	var wing_y := -3.5 if up else 1.5
	for sx: float in [-1.0, 1.0]:
		var base := at + Vector2(sx * 3.0, -1.0)
		var tip := at + Vector2(sx * 7.5, wing_y)
		var tip2 := at + Vector2(sx * 6.0, wing_y + 3.5)
		draw_colored_polygon(PackedVector2Array([base, tip, tip2]), Color(0.75, 0.9, 1.0, 0.55))
	draw_circle(at, 6.5, Color(c, 0.12))
	if r >= 3:
		# Grub: round, with little legs.
		draw_circle(at + Vector2(0, 0.5), 4.2, c)
		for k in 3:
			var lx := -2.5 + 2.5 * float(k)
			draw_line(at + Vector2(lx, 4.0), at + Vector2(lx + (0.8 if up else -0.8), 5.6), c.darkened(0.3), 0.9)
	else:
		draw_colored_polygon(_hex(at, 4.6), c)
		if r == 0:
			# Royal crest and antennae.
			draw_colored_polygon(PackedVector2Array([at + Vector2(-2.5, -3.6), at + Vector2(0, -6.4), at + Vector2(2.5, -3.6)]), Color(1.0, 0.85, 1.0))
			draw_line(at + Vector2(-1.5, -4.0), at + Vector2(-3.8, -7.0 if up else -6.0), c, 0.8)
			draw_line(at + Vector2(1.5, -4.0), at + Vector2(3.8, -7.0 if up else -6.0), c, 0.8)
		else:
			draw_line(at + Vector2(-3.8, 1.6), at + Vector2(3.8, 1.6), c.darkened(0.45), 1.0)
			draw_line(at + Vector2(-3.0, 3.2), at + Vector2(3.0, 3.2), c.darkened(0.45), 0.8)
	# Eyes.
	draw_circle(at + Vector2(-1.7, -0.8), 1.15, Color(0.1, 0.02, 0.15))
	draw_circle(at + Vector2(1.7, -0.8), 1.15, Color(0.1, 0.02, 0.15))
	draw_circle(at + Vector2(-1.4, -1.1), 0.45, Color.WHITE)
	draw_circle(at + Vector2(2.0, -1.1), 0.45, Color.WHITE)


func _hex(at: Vector2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 6:
		var a := TAU * float(k) / 6.0 + PI / 6.0
		pts.append(at + Vector2(cos(a), sin(a)) * rad)
	return pts


func _draw_queen(at: Vector2) -> void:
	var flap := sin(t * 20.0) * (0.0 if reduced else 2.0)
	for sx: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([at + Vector2(sx * 4.0, -2.0), at + Vector2(sx * 14.0, -6.0 + flap), at + Vector2(sx * 12.0, 1.0)]), Color(0.8, 0.9, 1.0, 0.55))
	draw_circle(at, 12.0, Color(PINK, 0.15))
	draw_colored_polygon(_blob(at, 10.0, 5.0), PINK)
	for k in 3:
		var sx2 := -5.0 + 5.0 * float(k)
		draw_line(at + Vector2(sx2, -4.0), at + Vector2(sx2, 4.0), Color(0.45, 0.05, 0.35), 1.4)
	# A gold crown.
	draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -4), at + Vector2(-4, -8), at + Vector2(-2, -6), at + Vector2(0, -9), at + Vector2(2, -6), at + Vector2(4, -8), at + Vector2(4, -4)]), GOLD)
	draw_circle(at + Vector2(-2.5, -0.5), 1.2, Color.WHITE)
	draw_circle(at + Vector2(2.5, -0.5), 1.2, Color.WHITE)


func _blob(at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 18:
		var a := TAU * float(k) / 18.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Bleep-0's hover cannon: a little saucer with a beam turret.
func _draw_cannon(at: Vector2, k := 1.0) -> void:
	var glow := Color(CYAN, 0.18)
	if k >= 1.0:
		draw_circle(at + Vector2(0, 1), 9.0, glow)
		if twin_t > 0.0:
			draw_circle(at + Vector2(0, 1), 11.0, Color(GOLD, 0.15 + 0.1 * sin(t * 10.0)))
	draw_rect(Rect2(at + Vector2(-1.4, -7.0) * k, Vector2(2.8, 4.0) * k), Color(0.85, 0.9, 1.0))
	draw_colored_polygon(_blob(at + Vector2(0, -2.0) * k, 3.6 * k, 3.0 * k), Color(0.4, 0.95, 1.0, 0.9))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-7.5, 1.0) * k, at + Vector2(-4.0, -1.5) * k, at + Vector2(4.0, -1.5) * k, at + Vector2(7.5, 1.0) * k, at + Vector2(5.0, 3.0) * k, at + Vector2(-5.0, 3.0) * k]), Color(0.75, 0.8, 0.95))
	draw_line(at + Vector2(-7.0, 1.0) * k, at + Vector2(7.0, 1.0) * k, Color(0.3, 0.35, 0.55), 0.8)
	if k >= 1.0:
		for i in 3:
			draw_circle(at + Vector2(-4.0 + 4.0 * float(i), 2.0), 0.7, GOLD if int(t * 6.0 + float(i)) % 3 == 0 else Color(GOLD, 0.35))
		draw_rect(Rect2(at + Vector2(-4.0, 4.0), Vector2(8.0, 1.2)), Color(CYAN, 0.35 + 0.2 * sin(t * 14.0)))

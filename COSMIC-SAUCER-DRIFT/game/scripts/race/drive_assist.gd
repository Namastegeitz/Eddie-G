class_name DriveAssist
extends RefCounted
## Driving assists for players (27 Dec 2026), setting "assists": off | light |
## full. They only ever nudge the steering and ease the gas; they never add
## speed, and your own steering always counts:
##   line   - hands off the stick: keeps the nose along the road; while you
##            steer into a bend it adds the bit that's missing
##   edge   - eases you back before you'd scrape a wall (not at shortcut openings)
##   drift  - holds a slide on the bend's curve, and lets go of one that is
##            about to hit the wall on its own side
##   corner - full only: comes off the gas for bends too tight for your speed
## Each has a level 0..1 for the HUD lamps (AssistLamps).

const LEVELS := {
	"light": {"line": 0.45, "cap": 0.34, "bend": 0.28, "edge": 0.7, "edge_t": 0.55, "own": 0.5, "drift": 0.35, "corner": 0.0, "centre": 0.0},
	"full": {"line": 0.95, "cap": 0.8, "bend": 0.6, "edge": 0.9, "edge_t": 0.75, "own": 1.0, "drift": 0.65, "corner": 1.0, "centre": 0.18},
}
const NAMES := ["line", "edge", "drift", "corner"]
const LOOK_T := 0.28              # seconds of road the nose is matched to
const EDGE_MARGIN := 3.2          # metres from the wall where the guard starts

var level := "off"
var steer := 0.0
var throttle := 0.0
var brake := 0.0
var drop_drift := false           # let go of this slide (until DRIFT is pressed again)
var lamps := {"line": 0.0, "edge": 0.0, "drift": 0.0, "corner": 0.0}
var used := {"line": 0.0, "edge": 0.0, "drift": 0.0, "corner": 0.0}   # seconds each has worked (tests, bench)

var _recover := 0.0               # a stronger hand just after a spin or a landing
var _was_down := false
var _path: TrackPath = null       # the road being driven: the main loop or the shortcut
var _i := 0                       # our sample on it
var _merge := false               # leaving a shortcut: follow the road, but its walls aren't ours yet


func apply(r: Racer, p_steer: float, p_throttle: float, p_brake: float, dt: float) -> void:
	steer = p_steer
	throttle = p_throttle
	brake = p_brake
	if not r.in_drift:   # the button itself: PlayerDriver sets it just before
		drop_drift = false
	var now := {"line": 0.0, "edge": 0.0, "drift": 0.0, "corner": 0.0}
	if LEVELS.has(level):
		var down := r.spin_time > 0.0 or not r.grounded
		if _was_down and not down:
			_recover = 0.7
		_was_down = down
		_recover = maxf(0.0, _recover - dt)
		if not (r.frozen or r.finished or r.rescue_time > 0.0 or r.spin_time > 0.0 or r.wrong_way or r.fwd_speed < 8.0):
			_help(r, LEVELS[level], now)
	for k: String in NAMES:
		var on: float = now[k]
		if on > 0.08:
			used[k] += dt
		lamps[k] = move_toward(lamps[k], on, dt * (9.0 if on > float(lamps[k]) else 3.5))


## Yaw rate the craft has at full lock right now (radians a second).
static func full_lock(r: Racer) -> float:
	var ratio := minf(r.fwd_speed / maxf(r.max_speed, 1.0), 1.0)
	var loss: float = r.T.stiff_steer_loss if r.stiff else r.T.high_speed_steer_loss
	var a := r.steer_rate * clampf(r.fwd_speed / 6.0, 0.0, 1.0) * (1.0 - loss * ratio)
	if not r.grounded:
		a *= r.T.air_steer * (r.T.glide_steer if r.gliding else 1.0)
	return maxf(a, 0.05)


func _help(r: Racer, L: Dictionary, now: Dictionary) -> void:
	var td: TrackData = r.race.td
	_path = td.main
	_i = r.track_idx
	if r.on_shortcut and td.short:
		_path = td.short
		_i = td.short.nearest(r.global_position, r._short_i, 16)
	_merge = r.on_shortcut and td.short != null and _i > td.short.n - 8
	if _merge:
		_path = td.main
		_i = td.main.nearest(r.global_position, r.track_idx, 24)
	var path := _path
	var sp := r.fwd_speed
	var raw := steer
	var up := r.up
	var ia := path.wi(_i + int(sp * LOOK_T / path.step) + 1)
	var road := path.tan[ia]
	var land := _jump_landing(r, td)
	if land != Vector3.ZERO:
		road = land - r.global_position
	road = (road - up * road.dot(up)).normalized()
	var right := r.heading.cross(up).normalized()
	var ang := atan2(road.dot(right), road.dot(r.heading))   # + = the road ahead points right of the nose
	var lock := full_lock(r)
	if r.drift_dir != 0:
		_hold_drift(r, road, L, now)
	else:
		# The steering that would follow the road, as a share of full lock.
		var need := clampf(ang / LOOK_T / lock, -1.2, 1.2)
		var free := 1.0 - smoothstep(0.08, 0.3, absf(raw))
		if free > 0.0:
			# A firmer hand after a spin or landing, and on the run-up to a jump.
			var back := 1.5 if land != Vector3.ZERO else _recover / 0.7
			var hold := need * float(L.line) * (1.0 + 0.6 * back)
			if float(L.centre) > 0.0 and r.grounded:
				hold -= clampf(path.lateral(_i, r.global_position) / (path.wid[_i] * 0.5), -1.0, 1.0) * float(L.centre)
			var cap := minf(float(L.cap) + 0.25 * back, 1.0)
			var add := clampf(hold, -cap, cap) * free
			steer += add
			now.line = clampf(absf(add) * 2.5, 0.0, 1.0)
		if free < 1.0 and raw * need > 0.0 and absf(raw) < absf(need):
			# Steering into the bend, but not enough: add part of the rest.
			var more := (clampf(need, -1.0, 1.0) - raw) * float(L.bend) * (1.0 - free)
			steer += more
			now.line = maxf(now.line, clampf(absf(more) * 2.5, 0.0, 1.0))
		elif raw * ang < 0.0:
			# Turning on past the road's direction: ease off before you're sideways.
			steer *= 1.0 - smoothstep(0.55, 1.1, absf(ang)) * float(L.bend)
	if not _merge:
		_guard_edges(r, td, lock, L, now)
	if float(L.corner) > 0.0 and r.grounded and r.drift_dir == 0 and not r.in_drift:
		_ease_gas(r, td, lock, now)
	# Pressing DRIFT with the stick over always starts that slide.
	if r.drift_dir == 0 and r.in_drift and absf(raw) > 0.25:
		steer = signf(raw) * maxf(steer * signf(raw), 0.3)
	steer = clampf(steer, -1.0, 1.0)


## Coming up to a jump you can hardly steer once you're in the air, so the
## nose is lined up with where the road will be when you land (often round a
## bend). Zero when there's no jump right ahead.
func _jump_landing(r: Racer, td: TrackData) -> Vector3:
	if _path != td.main or not r.grounded:
		return Vector3.ZERO
	var s := float(_i) * td.main.step
	for j: Dictionary in td.ramps:
		if float(j.lane) != 0.0 or float(j.get("yaw", 0.0)) != 0.0:
			continue      # a skyway's launch ramp: that's your choice
		var to_lip := td.main.delta(s, float(j.s1))
		if to_lip > -1.0 and to_lip < 34.0:
			return td.main.point_at(float(j.s1) + r.fwd_speed * 0.95, 0.0, 0.0)
	return Vector3.ZERO


## In a slide the stick tightens or widens the arc; move it towards the arc
## that keeps the craft's travel along the road.
func _hold_drift(r: Racer, road: Vector3, L: Dictionary, now: Dictionary) -> void:
	var travel := (r.velocity - r.up * r.velocity.dot(r.up)).normalized()
	if travel.length() < 0.5:
		return
	var side := travel.cross(r.up).normalized()
	var off := atan2(road.dot(side), road.dot(travel))
	var turn := r.steer_rate * clampf(r.fwd_speed / 15.0, 0.4, 1.0)
	var d := float(r.drift_dir)
	var tight := clampf((off / 0.42 * d / turn - 0.72) / 0.5, -1.0, 1.0)
	var add := (tight * d - steer) * float(L.drift)
	steer += add
	now.drift = clampf(absf(add) * 1.6, 0.0, 1.0)


func _guard_edges(r: Racer, td: TrackData, lock: float, L: Dictionary, now: Dictionary) -> void:
	var path := _path
	var short := path == td.short
	var t := float(L.edge_t)
	var ahead := int(r.fwd_speed * t / path.step)
	var j := path.wi(_i + ahead)
	# Where the craft will be, the turn it's making included ("own": Light
	# counts half of it, so a quick flick at full lock stays yours).
	var right := r.heading.cross(r.up).normalized()
	var p := r.global_position + r.velocity * t
	if r.drift_dir == 0:
		p += right * (0.5 * steer * lock * r.fwd_speed * t * t * float(L.own))
	var lat := path.lateral(j, p)
	var over := absf(lat) - (path.wid[j] * 0.5 - minf(EDGE_MARGIN, path.wid[j] * 0.22))
	if over <= 0.0:
		return
	var side := signf(lat)
	# Never keep anyone out of a shortcut, and leave gaps and jumps alone.
	var opening := td.open_r if side > 0.0 else td.open_l
	if short:
		opening = td.short_skip_r if side > 0.0 else td.short_skip_l
	for k in range(-4, ahead + 16, 2):
		var q := path.wi(_i + k)
		if opening[q] == 1 or (not short and td.gap[q] == 1):
			return
	var push := clampf(over / 3.5, 0.0, 1.0) * float(L.edge)
	if absf(lat) <= absf(path.lateral(_i, r.global_position)):
		push *= 0.5   # already coming back
	if side == float(r.drift_dir) and push >= float(L.edge) * 0.6:
		# Sliding straight at the wall (a slide begun the wrong way, or held
		# too long): a drift can't turn back, so let go of it.
		drop_drift = true
		now.drift = 1.0
	steer -= side * push
	now.edge = clampf(push * 1.6, 0.0, 1.0)


## Full assists: off the gas (and a touch of brake) for a bend that can't be
## steered at this speed. Boosts and drifts are left alone.
func _ease_gas(r: Racer, td: TrackData, lock: float, now: Dictionary) -> void:
	if r.boost_time > 0.0:
		return
	var path := _path
	var sp := r.fwd_speed
	var far := int((sp * 0.35 + sp * sp / (2.0 * r.T.brake_decel) * 0.6) / path.step)
	var bend := 0.0
	for k in range(2, maxi(far, 6), 2):
		var q := path.wi(_i + k)
		if path == td.main and td.gap[q] == 1:
			return   # a jump needs the speed
		bend = maxf(bend, absf(path.curv[q]))
	var safe := lock / maxf(bend, 0.0001)
	var too_fast := sp / safe
	if too_fast <= 1.05:
		return
	var ease := clampf((too_fast - 1.05) / 0.25, 0.0, 1.0)
	throttle = minf(throttle, lerpf(1.0, 0.15, ease))
	if too_fast > 1.35:
		brake = maxf(brake, 0.5)
	now.corner = maxf(ease, 0.2)

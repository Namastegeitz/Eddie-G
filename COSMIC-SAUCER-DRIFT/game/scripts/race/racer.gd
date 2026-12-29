class_name Racer
extends CharacterBody3D
## One saucer in a race: arcade hover physics, drifting + Plasma Boost,
## Dark Matter energy, tricks, slipstream, statuses (spin-out, shield,
## tractor, nebula ink), progress along the track and respawning.
##
## A controller (PlayerDriver or AIDriver) fills the in_* inputs every tick.

signal event(kind: String, data: Dictionary)

# Identity
var idx := 0
var display_name := ""
var pilot: Dictionary
var saucer: Dictionary
var look: Dictionary
var is_human := false
## The player's own craft (true on autopilot too): its perks are counted and called out.
var shows_kit := false
## What each perk, mod and upgrade did this race, for the HUD callouts and
## the results (Eddie, 21 Dec 2026: "rendering every aspect of its
## capabilities inside each new match"). Only for shows_kit racers.
## effect key (or "up_speed" / "up_eff") -> {"n": times, "amt": amount}
var perk_totals := {}
var _perk_said := {}             # key -> msec of the last "perk" event
## Hangar upgrades on this craft: stat -> {"lvl", "text"} (loadout card, results).
var upgrade_gains := {}
var _stock_top := 0.0            # top speed without the Top Speed upgrades
var _drain_fx := 1.0             # the effects' share of the core drain
var _eff_up := 0.0               # the Efficiency upgrades' share of it
var slot := -1                 # local player slot (0/1), -1 for AI
var controller: Object = null
var race: Node = null          # Race
var is_ghost := false

# Inputs (set by the controller each tick)
var in_steer := 0.0
var in_throttle := 0.0
var in_brake := 0.0
var in_drift := false
var in_item := false
var in_look_back := false
var in_glide := false          # SHIFT / D-pad up held
var auto_glide := false        # wings unfold by themselves when airborne (touch)
var gliding := false           # energy wings out
var glide_time := 0.0          # seconds on the wings this flight
var _prev_drift := false
var _prev_item := false

# Derived stats
var max_speed := 45.0
var accel := 20.0
var steer_rate := 2.0
var grip := 8.0
var drain_mult := 1.0
var weight := 5.0
var drift_mult := 1.0
var speed_mult := 1.0          # AI class / rubber band
var perk := ""                 # premium craft perk id (kept for stats/tests)
var regen := 0.0               # core refill per second (effects "regen")
var pod_mult := 1.0
# Effect totals (scripts/data/effects.gd) from the pilot, craft and Super
# Upgrades, summed once per race; the multipliers below are cached copies
# read in the hot paths.
var fx := {}
var kit := {}                  # Super Upgrades for this racer: {effects, wonder}
var boost_time_mult := 1.0
var drift_boost_mult := 1.0
var trick_mult := 1.0
var slip_charge_mult := 1.0
var slip_range_mult := 1.0
var pod_magnet_mult := 1.0
var near_energy_mult := 1.0
var spin_mult := 1.0
var wall_keep := 0.0           # share of wall-hit speed loss avoided (0..0.8)
var bump_mult := 1.0
var low_grip_mult := 1.0
var rough_mult := 1.0          # share of the dust/moss/lava slowdown kept
var glide_sink_mult := 1.0
var shield_time_mult := 1.0
var crate_luck := 0
var boost_energy := 0.0
var stardust_mult := 1.0
# Technical Wonder (premium craft with a built Wonder track), or null.
var wonder: Wonder = null
var in_wonder := false         # R / pad right stick / touch WONDER
var _prev_wonder := false
# The drift in progress, for Stardust ("clean" = no wall, hit or long jump).
var grimace_t := 0.0             # pilot grimaces after a hit or a hard scrape
## Stiff handling (setting "handling"; PlayerDriver sets it on players' craft
## only, so computer racers drive as they always did).
var stiff := false
var assist: DriveAssist = null    # the player's driving assists (HUD lamps read it)
var _plant_t := 0.0               # extra grip just after a landing (stiff)
var _drift_t := 0.0
var _drift_m := 0.0
var _drift_clean := true

# Motion state
var heading := Vector3.FORWARD
var up := Vector3.UP
var ground_n := Vector3.UP
var grounded := false
var air_time := 0.0
var fwd_speed := 0.0
var surface := Catalog.S_METAL
var on_shortcut := false
var _hop_cd := 0.0

# Energy
var energy := 100.0
var emergency := false

# Drift / boost
var drift_dir := 0
var drift_charge := 0.0
var drift_tier := 0
var boost_time := 0.0
var boost_kind := ""

# Tricks
var trick_time := 0.0
var trick_kind := 0
var tricks_in_air := 0

# Statuses
var spin_time := 0.0
var invuln_time := 0.0
var shield_time := 0.0
var tractor_time := 0.0
var ink_time := 0.0
var slow_time := 0.0
var slick_time := 0.0          # on comet ice (Frost Trail): grip drops
var flare_time := 0.0          # blinded by a Solar Flare (HUD whiteout, AI wobble)
var cloak_time := 0.0          # Phase Cloak: untouchable, untargetable, passes through traps
var stall_time := 0.0
var wobble_time := 0.0
var rescue_time := 0.0
var slip_charge := 0.0
var slip_cd := 0.0
var near_cd := 0.0
var frozen := true

# Items
var item := ""
var item_uses := 0             # Nitro Rocket can have several uses
var item_roll := 0.0           # > 0 while the roulette spins
var item_power := 0            # comeback power of the held item: 0, 1 Boosted, 2 Super, 3 Mega (Items)

# Progress
var track_idx := 0
var prev_s := 0.0
var race_dist := 0.0
var lateral := 0.0
var place := 1
var lap := 1
var finished := false
var finish_time := 0.0
var wrong_way := false
var _wrong_t := 0.0
var last_safe_idx := 0
var last_safe_lat := 0.0
var _start_press := -1.0
var _stop_t := 0.0            # time spent stopped with the brake held
var _stuck_t := 0.0
var _stuck_ref := 0.0
var _last_respawn_t := -99.0
var _respawn_streak := 0
var _short_i := 0

var stats := {}
static var build_ms: Array = []   # model build time per racer (ms), for tests/loadtime

var model: SaucerModel
var T: Tuning


func setup(p_race: Node, p_idx: int, p_look: Dictionary, upgrades: Dictionary, p_kit := {}) -> void:
	race = p_race
	idx = p_idx
	look = p_look
	kit = p_kit
	T = race.tuning
	pilot = Catalog.pilot(look.get("pilot", "zib"))
	saucer = Catalog.saucer(look.get("saucer", "classic"))
	display_name = pilot.name
	collision_layer = 4
	collision_mask = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	cs.shape = sph
	add_child(cs)
	var tb := Time.get_ticks_usec()
	model = SaucerModel.new()
	model.name = "Model"
	add_child(model)
	model.build(look)
	model.build_wings()
	build_ms.append(snappedf(float(Time.get_ticks_usec() - tb) / 1000.0, 0.1))
	_apply_stats(upgrades)
	stats = {"pods": 0, "tricks": 0, "hits": 0, "hits_taken": 0, "items": 0, "purple": 0, "slips": 0,
		"shortcuts": 0, "hover_count": 0, "drift_dist": 0.0, "near": 0, "dist": 0.0, "top": 0.0,
		"shards": 0, "lead_laps": 0, "boosts": 0, "glides": 0}
	stats["stardust"] = 0
	stats["wonders"] = 0
	if kit.has("wonder") and not Content.wonder_for(String(kit.wonder.get("craft", ""))).is_empty():
		wonder = Wonder.new(self, kit.wonder)
	var start_item := String(fx.get("start_item", ""))
	if start_item != "" and Catalog.ITEMS.has(start_item):
		item = start_item
		item_uses = 1


func _apply_stats(upgrades: Dictionary) -> void:
	var st := {}
	for k in Catalog.STAT_KEYS:
		st[k] = float(saucer[k]) + float(upgrades.get(k, 0)) * Catalog.UPGRADE_STEP
	fx = Effects.sum([pilot.get("effects", {}), saucer.get("effects", {}), kit.get("effects", {})])
	max_speed = (T.top_speed_base + T.top_speed_per_stat * st.speed) * Effects.mult(fx, "top_speed_pct")
	accel = (T.accel_base + T.accel_per_stat * st.accel) * Effects.mult(fx, "accel_pct")
	steer_rate = (T.steer_rate_base + T.steer_rate_per_stat * st.handling) * Effects.mult(fx, "handling_pct")
	grip = (T.grip_base + T.grip_per_stat * st.handling) * Effects.mult(fx, "handling_pct")
	drain_mult = (1.25 - 0.05 * st.efficiency) * Effects.mult(fx, "drain_pct")
	weight = maxf(1.0, float(saucer.weight) + Effects.val(fx, "weight_add"))
	drift_mult = Effects.mult(fx, "drift_charge_pct")
	perk = saucer.get("perk", "")
	regen = Effects.val(fx, "regen")
	pod_mult = Effects.mult(fx, "pod_pct")
	boost_time_mult = Effects.mult(fx, "boost_time_pct")
	drift_boost_mult = Effects.mult(fx, "drift_boost_pct")
	trick_mult = Effects.mult(fx, "trick_pct")
	slip_charge_mult = Effects.mult(fx, "slip_charge_pct")
	slip_range_mult = Effects.mult(fx, "slip_range_pct")
	pod_magnet_mult = Effects.mult(fx, "pod_magnet_pct")
	near_energy_mult = Effects.mult(fx, "near_energy_pct")
	spin_mult = Effects.mult(fx, "spin_time_pct")
	wall_keep = Effects.val(fx, "wall_keep_pct") / 100.0
	bump_mult = Effects.mult(fx, "bump_pct")
	low_grip_mult = Effects.mult(fx, "low_grip_pct")
	rough_mult = Effects.mult(fx, "rough_pct")
	glide_sink_mult = Effects.mult(fx, "glide_sink_pct")
	shield_time_mult = Effects.mult(fx, "shield_time_pct")
	crate_luck = int(Effects.val(fx, "crate_luck"))
	boost_energy = Effects.val(fx, "boost_energy")
	stardust_mult = Effects.mult(fx, "stardust_pct")
	# What the Hangar upgrades add over the stock craft.
	_drain_fx = Effects.mult(fx, "drain_pct")
	_stock_top = (T.top_speed_base + T.top_speed_per_stat * float(saucer.speed)) * Effects.mult(fx, "top_speed_pct")
	upgrade_gains = {}
	for k in Catalog.STAT_KEYS:
		var lvl := int(upgrades.get(k, 0))
		if lvl <= 0:
			continue
		var add := float(lvl) * Catalog.UPGRADE_STEP
		var text := ""
		match k:
			"speed":
				text = "+%d km/h top speed" % roundi((max_speed - _stock_top) * 3.6)
			"accel":
				text = "+%d%% acceleration" % roundi(100.0 * T.accel_per_stat * add / (T.accel_base + T.accel_per_stat * float(saucer.accel)))
			"handling":
				text = "+%d%% steering" % roundi(100.0 * T.steer_rate_per_stat * add / (T.steer_rate_base + T.steer_rate_per_stat * float(saucer.handling)))
			"efficiency":
				_eff_up = 0.05 * add * _drain_fx
				text = "%d%% slower core drain" % roundi(100.0 * 0.05 * add / (1.25 - 0.05 * float(saucer.efficiency)))
		upgrade_gains[k] = {"lvl": lvl, "text": text}


## Counts one use of a perk or upgrade (count) or adds to a running amount
## (count = false: seconds on a surface, energy regenerated), and tells the
## HUD now and then (event "perk").
func perk_used(key: String, amount := 1.0, count := true) -> void:
	if not shows_kit:
		return
	var e: Dictionary = perk_totals.get(key, {"n": 0, "amt": 0.0})
	if count:
		e.n = int(e.n) + 1
	e.amt = float(e.amt) + amount
	perk_totals[key] = e
	var now := Time.get_ticks_msec()
	var last := int(_perk_said.get(key, -100000))
	if now - last > (900 if count else 12000):
		_perk_said[key] = now
		emit_signal("event", "perk", {"key": key})


func place_at(tf: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, tf.origin)
	heading = -tf.basis.z
	up = tf.basis.y
	ground_n = up
	velocity = Vector3.ZERO
	var td: TrackData = race.td
	track_idx = td.main.nearest(tf.origin, 0, -1)
	prev_s = td.main.along(track_idx, tf.origin)
	race_dist = td.main.delta(0.0, prev_s)
	if race_dist > 0.0:
		race_dist -= td.main.length
	last_safe_idx = track_idx
	_orient(1.0)
	reset_physics_interpolation()


# ---------------------------------------------------------------- per tick
static var prof := {"drive": 0, "ground": 0, "steer": 0, "integrate": 0, "progress": 0, "visuals": 0}
## Per-stage timing for tests/bench and tests/sim. Off in normal play: on
## the web every clock read is a call out to JavaScript (about 13 per racer
## per physics tick).
static var profiling := false


func tick(dt: float) -> void:
	# The time-trial ghost is replayed by Race._ghost_tick; simulating it as
	# well made it drain energy and "rescue" itself every few seconds once
	# its recording ended.
	if is_ghost:
		return
	if not profiling:
		_tick_fast(dt)
		return
	var t0 := Time.get_ticks_usec()
	if controller:
		controller.call("drive", self, dt)
	prof.drive += Time.get_ticks_usec() - t0
	if frozen:
		_countdown_input()
		return
	_timers(dt)
	if wonder:
		wonder.tick(dt)
	if rescue_time > 0.0:
		_rescue_tick(dt)
		return
	var t1 := Time.get_ticks_usec()
	_probe_ground(dt)
	_glide(dt)
	var t2 := Time.get_ticks_usec()
	_steer_and_drift(dt)
	_tricks(dt)
	var t3 := Time.get_ticks_usec()
	_integrate(dt)
	_energy(dt)
	var t4 := Time.get_ticks_usec()
	_progress(dt)
	_unstick(dt)
	_items_input()
	var t5 := Time.get_ticks_usec()
	var t6 := Time.get_ticks_usec()
	prof.ground += t2 - t1
	prof.steer += t3 - t2
	prof.integrate += t4 - t3
	prof.progress += t5 - t4
	prof.visuals += t6 - t5


func _rescue_tick(dt: float) -> void:
	rescue_time -= dt
	velocity = Vector3.ZERO
	if rescue_time <= 0.0:
		# Back on the track with a running start, not from a standstill
		# (gentle enough to make the next corner).
		var v0 := minf(max_speed * 0.4, 18.0)
		velocity = heading * v0
		fwd_speed = v0
		emit_signal("event", "rescued", {})


## tick() without the timers (the normal path).
func _tick_fast(dt: float) -> void:
	if controller:
		controller.call("drive", self, dt)
	if frozen:
		_countdown_input()
		return
	_timers(dt)
	if wonder:
		wonder.tick(dt)
	if rescue_time > 0.0:
		_rescue_tick(dt)
		return
	_probe_ground(dt)
	_glide(dt)
	_steer_and_drift(dt)
	_tricks(dt)
	_integrate(dt)
	_energy(dt)
	_progress(dt)
	_unstick(dt)
	_items_input()


func _timers(dt: float) -> void:
	boost_time = maxf(0.0, boost_time - dt)
	spin_time = maxf(0.0, spin_time - dt)
	invuln_time = maxf(0.0, invuln_time - dt)
	shield_time = maxf(0.0, shield_time - dt)
	tractor_time = maxf(0.0, tractor_time - dt)
	ink_time = maxf(0.0, ink_time - dt)
	slow_time = maxf(0.0, slow_time - dt)
	slick_time = maxf(0.0, slick_time - dt)
	flare_time = maxf(0.0, flare_time - dt)
	_plant_t = maxf(0.0, _plant_t - dt)
	cloak_time = maxf(0.0, cloak_time - dt)
	stall_time = maxf(0.0, stall_time - dt)
	wobble_time = maxf(0.0, wobble_time - dt)
	slip_cd = maxf(0.0, slip_cd - dt)
	near_cd = maxf(0.0, near_cd - dt)
	if item_roll > 0.0:
		item_roll -= dt
		if item_roll <= 0.0:
			emit_signal("event", "item_ready", {"item": item})


var _ray: PhysicsRayQueryParameters3D


func _probe_ground(dt: float) -> void:
	var was := grounded
	var space := get_world_3d().direct_space_state
	var ray_up := up if grounded else up.lerp(Vector3.UP, 0.5).normalized()
	var from := global_position + ray_up * 1.2
	var to := global_position - ray_up * (T.hover_height + T.snap_range + 0.4)
	# One query object per racer, reused (was a new one every tick).
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.create(from, to, 1)
	_ray.from = from
	_ray.to = to
	var hit := space.intersect_ray(_ray)
	grounded = false
	if not hit.is_empty():
		var n: Vector3 = hit.normal
		if n.dot(ray_up) < 0.0:
			n = -n
		var hp: Vector3 = hit.position
		var dist := (global_position - hp).dot(n)
		var vn := velocity.dot(n)
		# A surface well above the craft's centre (a skyway bridge crossing
		# overhead) is not ground: never snap up onto it. A fast landing
		# that sank into the road this tick (falling hard) still counts.
		if dist < -0.7 and vn > -4.0:
			hit = {}
		elif dist < T.hover_height + T.snap_range and (vn < 2.5 or dist < T.hover_height * 0.7):
			grounded = true
			ground_n = n
			var err: float = T.hover_height - dist
			if err > 0.0:
				global_position += n * err
			else:
				global_position += n * err * minf(1.0, dt * 14.0)
			var col: Object = hit.collider
			var sid: int = col.get_meta("surface", -1) if col else -1
			on_shortcut = col != null and col.name == "ShortcutGround"
			var tdd: TrackData = race.td
			surface = tdd.surface_at(track_idx) if sid < 0 else sid
	if grounded and not was:
		_land()
	if grounded:
		air_time = 0.0
	else:
		air_time += dt


func _land() -> void:
	# Bouncy moss can throw the craft straight back up: that hop starts its
	# own air time (it used to inherit the previous jump's and allow a
	# trick right on landing, which then landed sloppy).
	air_time = 0.0
	_plant_t = T.stiff_plant_time
	var impact := -velocity.dot(ground_n)
	# Remove the into-ground part of the velocity.
	velocity -= ground_n * minf(0.0, velocity.dot(ground_n))
	if trick_time > 0.0:
		# Landed mid-trick: wobble and lose speed.
		trick_time = 0.0
		tricks_in_air = 0
		wobble_time = 0.6
		velocity *= 0.7
		emit_signal("event", "sloppy", {})
	elif tricks_in_air > 0:
		var mult := trick_mult
		give_boost(T.trick_boost_time * mult, "trick")
		add_energy(T.trick_energy * mult * float(tricks_in_air))
		if mult > 1.0:
			perk_used("trick_pct", T.trick_energy * (mult - 1.0) * float(tricks_in_air))
		stats.tricks += tricks_in_air
		emit_signal("event", "trick", {"count": tricks_in_air})
		tricks_in_air = 0
	if surface == Catalog.S_MOSS and impact > 4.0:
		velocity += ground_n * impact * 0.55
		grounded = false
	emit_signal("event", "land", {"impact": impact})


func _steer_and_drift(dt: float) -> void:
	var steer := in_steer
	if (ink_time > 0.0 or flare_time > 0.0) and not is_human:
		steer += sin(Time.get_ticks_msec() * 0.006 + idx) * 0.35
	var fwd := velocity.dot(heading)
	fwd_speed = fwd
	var ratio := clampf(absf(fwd) / max_speed, 0.0, 1.2)
	var authority := clampf(absf(fwd) / 6.0, 0.0, 1.0) * (1.0 - (T.stiff_steer_loss if stiff else T.high_speed_steer_loss) * minf(ratio, 1.0))
	# Drift start / end.
	if drift_dir == 0:
		if in_drift and grounded and absf(steer) > 0.25 and fwd > T.drift_min_speed and spin_time <= 0.0:
			drift_dir = 1 if steer > 0.0 else -1
			drift_charge = 0.0
			drift_tier = 0
			_drift_t = 0.0
			_drift_m = 0.0
			_drift_clean = true
			emit_signal("event", "drift_start", {})
	else:
		var ends: bool = (not in_drift) or fwd < T.drift_min_speed * 0.7 or air_time > 0.5 or spin_time > 0.0
		if ends:
			_end_drift(spin_time <= 0.0 and air_time <= 0.5)
	var turn := steer * steer_rate * authority
	if drift_dir != 0:
		var tight := clampf(steer * float(drift_dir), -1.0, 1.0)
		turn = float(drift_dir) * steer_rate * (0.72 + 0.5 * tight) * clampf(absf(fwd) / 15.0, 0.4, 1.0)
		var pass_rate := T.drift_charge_rate * drift_mult * (0.55 + 0.45 * maxf(tight, 0.0))
		drift_charge = minf(T.drift_tiers[2], drift_charge + pass_rate * dt)
		var tier := 0
		for k in 3:
			if drift_charge >= T.drift_tiers[k]:
				tier = k + 1
		if tier != drift_tier:
			drift_tier = tier
			emit_signal("event", "drift_tier", {"tier": tier})
			if tier == 1 and drift_mult > 1.0:
				perk_used("drift_charge_pct")
		stats.drift_dist += absf(fwd) * dt
		_drift_t += dt
		_drift_m += absf(fwd) * dt
	# Brake into a corner to turn tighter.
	if in_brake > 0.1 and fwd > 8.0 and drift_dir == 0:
		turn *= 1.3
	if fwd < -0.5:
		turn = -turn
	if wonder:
		turn *= wonder.turn_mult()
	if not grounded:
		turn *= T.air_steer * (T.glide_steer if gliding else 1.0)
	if spin_time > 0.0 or stall_time > 0.0 and fwd < 2.0:
		turn = 0.0
	heading = heading.rotated(up, -turn * dt).normalized()


func _end_drift(award: bool) -> void:
	if drift_dir != 0:
		var clean := award and _drift_clean
		var dust := Upgrades.drift_stardust(_drift_t, _drift_m, drift_tier, clean, stardust_mult)
		if dust > 0:
			stats.stardust = int(stats.stardust) + dust
			if stardust_mult > 1.0:
				perk_used("stardust_pct", float(dust) - float(dust) / stardust_mult)
			if is_human:
				emit_signal("event", "stardust", {"amount": dust})
		if wonder:
			wonder.on_drift_end(_drift_t, clean)
	if award and drift_tier > 0:
		give_boost(T.drift_boost_time[drift_tier - 1] * drift_boost_mult, "drift%d" % drift_tier)
		if drift_boost_mult > 1.0:
			perk_used("drift_boost_pct", T.drift_boost_time[drift_tier - 1] * (drift_boost_mult - 1.0))
		if drift_tier == 3:
			stats.purple += 1
		emit_signal("event", "drift_boost", {"tier": drift_tier})
	drift_dir = 0
	drift_tier = 0
	drift_charge = 0.0


func _tricks(dt: float) -> void:
	var pressed := in_drift and not _prev_drift
	_prev_drift = in_drift
	if not grounded and pressed and air_time > T.trick_min_air and trick_time <= 0.0 and spin_time <= 0.0 and not gliding:
		trick_time = T.trick_time
		trick_kind = (trick_kind + 1 + randi() % 2) % 3
		emit_signal("event", "trick_start", {})
	if trick_time > 0.0:
		trick_time -= dt
		if trick_time <= 0.0:
			tricks_in_air += 1


## Energy wings. Airborne long enough (off a ramp, a geyser, an edge), a
## human unfolds them by holding SHIFT, or automatically on touch; the AI
## always does. On the wings the craft sinks slowly, thrusters hold its
## speed and it steers almost like on the ground, so you can aim back at the
## road. Let go of the key to drop; landing or a spin folds them.
func _glide(dt: float) -> void:
	if grounded or spin_time > 0.0 or trick_time > 0.0 or rescue_time > 0.0 or finished:
		if gliding:
			gliding = false
			emit_signal("event", "glide_off", {})
		return
	var falling := velocity.dot(up) < 1.5
	var want: bool
	if is_human:
		want = in_glide or (auto_glide and air_time > T.glide_min_air and falling)
	else:
		# AI racers don't glide: wings only ever floated them past landings.
		want = false
	if want and not gliding and air_time > 0.1:
		gliding = true
		glide_time = 0.0
		stats.glides += 1
		emit_signal("event", "glide_on", {})
	elif gliding and not want and ((is_human and not auto_glide) or not is_human):
		gliding = false
		emit_signal("event", "glide_off", {})
	if gliding:
		glide_time += dt


func _integrate(dt: float) -> void:
	var surf := Catalog.surface(surface)
	var surf_speed := float(surf.speed)
	if surf_speed < 1.0:
		surf_speed = 1.0 - (1.0 - surf_speed) * rough_mult
		if rough_mult < 1.0 and grounded and shows_kit:
			perk_used("rough_pct", dt, false)
	if shows_kit and _stock_top < max_speed and fwd_speed > _stock_top and race.racing:
		perk_used("up_speed", dt, false)
	var top: float = max_speed * speed_mult * surf_speed * float(race.mod_speed)
	if emergency:
		top *= T.emergency_speed
	var boost_k := 1.0
	if boost_time > 0.0:
		boost_k = T.boost_speed_mult * (1.06 if boost_kind == "nitro" else 1.0)
	var thrust := boost_time > 0.0
	if wonder:
		# A running Wonder and a boost don't stack: the bigger one wins.
		boost_k = maxf(boost_k, wonder.speed_mult())
		thrust = thrust or wonder.thrusting()
		top *= wonder.sputter_mult()
	top *= boost_k
	if tractor_time > 0.0:
		top *= 0.6
	if slow_time > 0.0:
		top *= 0.6
	if spin_time > 0.0:
		top *= 0.35
	var acc := accel * (T.emergency_accel if emergency else 1.0)
	if wonder:
		acc *= wonder.accel_mult()
	if stall_time > 0.0:
		acc *= 0.1
	var td: TrackData = race.td
	var g: float = T.gravity * float(race.mod_gravity) * (0.38 if td.is_lowg(track_idx) else 1.0)
	if grounded:
		up = up.lerp(ground_n, 1.0 - exp(-14.0 * dt)).normalized()
		heading = (heading - up * heading.dot(up)).normalized()
		var right := heading.cross(up).normalized()
		var fwd := velocity.dot(heading)
		var lat := velocity.dot(right)
		var vn := velocity.dot(up)
		var throttle := 0.0 if spin_time > 0.0 else in_throttle
		if thrust:
			fwd = move_toward(fwd, top, T.boost_accel * (wonder.accel_mult() if wonder else 1.0) * dt)
		elif in_brake > 0.1 and spin_time <= 0.0:
			# Brake hard while moving; only once you've come to a stop and
			# kept holding it do you start to reverse.
			if fwd > 0.5:
				_stop_t = 0.0
				fwd = move_toward(fwd, 0.0, T.brake_decel * (T.stiff_brake if stiff else 1.0) * in_brake * dt)
			else:
				_stop_t += dt
				if _stop_t > 0.4:
					fwd = move_toward(fwd, -T.reverse_speed, acc * 0.6 * dt)
				else:
					fwd = move_toward(fwd, 0.0, T.brake_decel * dt)
		elif throttle > 0.05:
			var target: float = top * throttle
			if fwd < target:
				fwd = move_toward(fwd, target, acc * dt * (1.0 - 0.5 * clampf(fwd / maxf(top, 1.0), 0.0, 1.0)))
			else:
				fwd = move_toward(fwd, target, T.coast_decel * 2.0 * dt)
		else:
			fwd = move_toward(fwd, 0.0, T.coast_decel * dt)
		var surf_grip := float(surf.grip)
		if surf_grip < 1.0:
			surf_grip = minf(1.0, surf_grip * low_grip_mult)
			if low_grip_mult > 1.0 and shows_kit:
				perk_used("low_grip_pct", dt, false)
		var g_eff: float = grip * surf_grip * float(race.mod_grip) * (T.drift_grip if drift_dir != 0 else 1.0)
		if stiff:
			g_eff *= T.stiff_drift_grip if drift_dir != 0 else T.stiff_grip
			if _plant_t > 0.0:
				g_eff *= T.stiff_plant
		if wobble_time > 0.0:
			g_eff *= 0.5
		if slick_time > 0.0:
			g_eff *= 0.35
		lat *= exp(-g_eff * dt)
		if surface == Catalog.S_RAIL and not on_shortcut and drift_dir == 0:
			# Magnetic rails nudge you onto the nearest of three lanes, but
			# any steering input overrides them (they used to fight small
			# stick movements, which felt like the craft pulling sideways).
			var lw: float = td.width / 3.0
			var target_lat: float = clampf(roundf(lateral / lw), -1.0, 1.0) * lw
			var hold := clampf(1.0 - absf(in_steer) / 0.2, 0.0, 1.0)
			if hold > 0.0:
				lat = lerpf(lat, (target_lat - lateral) * 1.4, (1.0 - exp(-4.0 * dt)) * hold)
		# Small hops on bouncy moss.
		if surface == Catalog.S_MOSS and fwd > 20.0:
			_hop_cd -= dt
			if _hop_cd <= 0.0:
				vn = 4.6
				_hop_cd = 0.95
		# Only a real upward kick (moss hop, bounce) leaves the ground; the
		# rest of the normal speed is soaked up by the hover.
		if vn > 1.5:
			grounded = false
		else:
			vn = 0.0
		velocity = heading * fwd + right * lat + up * vn
		if surface != Catalog.S_MOSS:
			_hop_cd = 0.4
	else:
		up = up.lerp(Vector3.UP, 1.0 - exp(-2.5 * dt)).normalized()
		heading = (heading - up * heading.dot(up)).normalized()
		if gliding:
			# On the wings: ease down to a gentle sink (brake flares it
			# gentler still) and let the thrusters hold the speed.
			# A fixed glide slope: the faster you fly, the faster you sink, so
			# a jump lands at about the same spot whether or not you were
			# boosting. Brake flares it shallower.
			var hspeed := Vector3(velocity.x, 0, velocity.z).length()
			var sink: float = maxf(T.glide_sink, hspeed / T.glide_ratio) * (0.6 if in_brake > 0.3 else 1.0) * glide_sink_mult
			if glide_sink_mult < 1.0 and shows_kit:
				perk_used("glide_sink_pct", dt, false)
			if velocity.y > 0.0:
				# Wings out: the climb dies quickly, so a jump never turns
				# into a flight; from the top you just float down.
				velocity.y = move_toward(velocity.y, 0.0, g * 1.6 * dt)
			else:
				velocity.y = move_toward(velocity.y, -sink, g * 0.8 * dt)
			# Thrusters only keep a slow glider from stalling; they never add
			# speed beyond what the jump gave, and the wings never climb.
			var hvg := Vector3(velocity.x, 0, velocity.z)
			if hvg.length() < top * 0.6:
				velocity += Vector3(heading.x, 0, heading.z).normalized() * acc * T.glide_thrust * dt
		else:
			velocity += Vector3.DOWN * g * dt
			if boost_time > 0.0:
				var hv := Vector3(velocity.x, 0, velocity.z)
				if hv.length() < top:
					velocity += Vector3(heading.x, 0, heading.z).normalized() * T.boost_accel * 0.4 * dt
		# Swing the travel direction toward the heading in the air: gently
		# in free fall, sharply on the wings.
		var hv2 := Vector3(velocity.x, 0, velocity.z)
		var hd := Vector3(heading.x, 0, heading.z).normalized()
		if hv2.length() > 1.0:
			var nh := hv2.normalized().lerp(hd, 1.0 - exp(-(6.0 if gliding else 1.5) * dt)).normalized() * hv2.length()
			velocity = Vector3(nh.x, velocity.y, nh.z)
	var before := velocity
	move_and_slide()
	for k in get_slide_collision_count():
		var c := get_slide_collision(k)
		var n := c.get_normal()
		var into := -before.dot(n)
		if into > 6.0:
			if drift_dir != 0:
				_drift_clean = false
			# A glancing scrape barely costs speed; only a head-on hit bites.
			var keep := lerpf(0.97, 0.86, clampf((into - 6.0) / 30.0, 0.0, 1.0))
			keep = 1.0 - (1.0 - keep) * (1.0 - wall_keep)
			if wall_keep > 0.0:
				perk_used("wall_keep_pct")
			velocity *= keep
			# Turn the nose along the wall so you don't grind to a stop.
			var along := (heading - n * heading.dot(n)).normalized()
			if along.length() > 0.1:
				heading = heading.lerp(along, 0.6).normalized()
			if into > 12.0:
				grimace_t = 0.7
			emit_signal("event", "wall", {"impact": into, "point": c.get_position(), "normal": n})
	stats.dist += velocity.length() * dt
	stats.top = maxf(stats.top, velocity.length())
	_orient(dt)


func _orient(dt: float) -> void:
	var right := heading.cross(up).normalized()
	if right.length() < 0.5:
		return
	var fwd := up.cross(right).normalized()
	var b := Basis(right, up, -fwd)
	global_transform.basis = global_transform.basis.slerp(b, 1.0 - exp(-20.0 * dt)) if dt < 1.0 else b


func _energy(dt: float) -> void:
	if finished or not race.racing:
		return
	var raw: float = T.energy_drain * float(race.mod_drain) * (T.energy_idle_share + (1.0 - T.energy_idle_share) * in_throttle)
	var drain: float = raw * drain_mult
	energy -= drain * dt
	if regen > 0.0:
		if shows_kit and energy < T.energy_max:
			perk_used("regen", regen * dt, false)
		add_energy(regen * dt)
	if boost_energy > 0.0 and boost_time > 0.0:
		if shows_kit and energy < T.energy_max:
			perk_used("boost_energy", boost_energy * dt, false)
		add_energy(boost_energy * dt)
	if shows_kit:
		if _drain_fx < 1.0:
			perk_used("drain_pct", drain * (1.0 / _drain_fx - 1.0) * dt, false)
		if _eff_up > 0.0:
			perk_used("up_eff", raw * _eff_up * dt, false)
	if energy <= 0.0:
		energy = 0.0
		if not emergency:
			emergency = true
			stats.hover_count += 1
			emit_signal("event", "emergency", {})


func add_energy(amount: float) -> void:
	energy = minf(T.energy_max, energy + amount)
	if emergency and energy > 6.0:
		emergency = false
		emit_signal("event", "recharged", {})


## Dark Matter taken by an Energy Leech (or any drain from outside).
func drain_energy(amount: float) -> float:
	var taken := minf(energy, amount)
	energy -= taken
	if energy <= 0.0 and not emergency:
		emergency = true
		stats.hover_count += 1
		emit_signal("event", "emergency", {})
	return taken


## Warp Jump: carried `metres` down the track in an instant, keeping speed.
## Never lands in a gap; lands near the middle of the road.
func warp_ahead(metres: float) -> void:
	var td: TrackData = race.td
	var path := td.main
	var from := global_position
	var i := path.wi(track_idx + int(metres / path.step))
	var guard := 0
	while td.gap[i] == 1 and guard < 60:
		i = path.wi(i + 1)
		guard += 1
	var lat := clampf(lateral, -td.width * 0.3, td.width * 0.3)
	global_position = path.pts[i] + path.rgt[i] * lat + path.upv[i] * T.hover_height
	heading = path.tan[i]
	up = path.upv[i]
	ground_n = up
	velocity = heading * maxf(fwd_speed, 22.0)
	track_idx = i
	var s := path.along(i, global_position)
	race_dist += path.delta(prev_s, s)
	prev_s = s
	last_safe_idx = i
	invuln_time = maxf(invuln_time, 0.8)
	_end_drift(false)
	# Arrive level and settled: no trick to land, no air time.
	trick_time = 0.0
	tricks_in_air = 0
	grounded = true
	air_time = 0.0
	_orient(2.0)
	reset_physics_interpolation()
	emit_signal("event", "warped", {"from": from, "to": global_position})


func give_boost(time: float, kind: String) -> void:
	boost_time = maxf(boost_time, time * boost_time_mult)
	boost_kind = kind
	if boost_time_mult > 1.0:
		perk_used("boost_time_pct", time * (boost_time_mult - 1.0))
	stats.boosts += 1
	emit_signal("event", "boost", {"kind": kind})


func _progress(dt: float) -> void:
	var td: TrackData = race.td
	var path := td.main
	# Fell off the track or stuck in the air too long: rescue beam.
	if not grounded and (global_position.y < path.pts[track_idx].y - 24.0 or air_time > 6.0):
		respawn("fell" if air_time <= 6.0 else "air", global_position)
		return
	if on_shortcut and not grounded and air_time > 0.6:
		on_shortcut = false
	if on_shortcut and td.short:
		# Map progress along the shortcut onto the main loop so positions
		# keep updating while you're on it.
		_short_i = td.short.nearest(global_position, _short_i, 16)
		var f := float(_short_i) / float(maxi(td.short.n - 1, 1))
		var sm := td.short_a + f * path.delta(td.short_a, td.short_b)
		var im := path.index_at(sm)
		track_idx = im
		race_dist += path.delta(prev_s, sm)
		prev_s = sm
		lateral = 0.0
		_wrong_t = 0.0
		wrong_way = false
		return
	_short_i = 0
	var i := path.nearest(global_position, track_idx, 7)
	if grounded and path.pts[i].distance_to(global_position) > td.width * 1.5 + 12.0:
		# Lost the local match (shortcut, big jump). Only re-sync to another
		# part of the loop once we're actually driving on the road there, so
		# flying over a different section never counts as progress.
		var g := path.nearest(global_position, track_idx, -1)
		if grounded and absf(path.lateral(g, global_position)) < td.width * 0.5 + 3.0 and absf(path.height(g, global_position)) < 3.0:
			i = g
	track_idx = i
	var s := path.along(i, global_position)
	race_dist += path.delta(prev_s, s)
	prev_s = s
	lateral = path.lateral(i, global_position)
	if grounded and not on_shortcut and absf(lateral) < td.width * 0.5 and absf(path.height(i, global_position)) < 3.0 and td.gap[i] == 0:
		last_safe_idx = i
		last_safe_lat = lateral
	if fwd_speed > 6.0 and heading.dot(path.tan[i]) < -0.4 and grounded:
		_wrong_t += dt
	else:
		_wrong_t = 0.0
	wrong_way = _wrong_t > 1.2


## Safety net: a racer making almost no progress for a while (pinned on a
## wall or hazard, or going round in circles) gets the rescue beam. Players
## only if they're holding the throttle, after a longer wait.
func _unstick(dt: float) -> void:
	if not race.racing or finished or rescue_time > 0.0 or spin_time > 0.0:
		_stuck_t = 0.0
		_stuck_ref = race_dist
		return
	_stuck_t += dt
	var window := 4.0 if not is_human else 6.0
	if _stuck_t < window:
		return
	var moved := race_dist - _stuck_ref
	_stuck_t = 0.0
	_stuck_ref = race_dist
	if moved < 10.0 and (not is_human or in_throttle > 0.5):
		respawn("stuck", global_position)


func respawn(reason := "", from := Vector3.ZERO) -> void:
	var td: TrackData = race.td
	var path := td.main
	if OS.has_environment("CSD_FALLDBG"):
		print("FALLDBG %s reason=%s safe_s=%.0f from_ramp=%.0f lat=%.1f short=%s glide=%s air=%.1f" % [display_name, reason, float(last_safe_idx) * path.step, path.delta(td.short_a, float(last_safe_idx) * path.step) if td.short else -1.0, last_safe_lat, on_shortcut, gliding, air_time])
	var i := path.wi(last_safe_idx - 4)
	# Rescued again soon after the last one: put it further along each time
	# so no spot can trap a racer in a loop.
	var now: float = race.time
	_respawn_streak = _respawn_streak + 1 if now - _last_respawn_t < 8.0 else 0
	_last_respawn_t = now
	if _respawn_streak > 0:
		i = path.wi(last_safe_idx + 12 * mini(_respawn_streak, 2))
	while td.gap[i] == 1:
		i = path.wi(i - 3)
	# Never drop a saucer just before a gap with no run-up: put it past it.
	for k in 45:
		if td.gap[path.wi(i + k)] == 1:
			var j := path.wi(i + k)
			while td.gap[j] == 1:
				j = path.wi(j + 1)
			i = path.wi(j + 3)
			break
	var lat := clampf(last_safe_lat, -td.width * 0.25, td.width * 0.25)
	global_position = path.pts[i] + path.rgt[i] * lat + path.upv[i] * T.hover_height
	heading = path.tan[i]
	up = path.upv[i]
	ground_n = up
	velocity = heading * 8.0
	track_idx = i
	var s := path.along(i, global_position)
	race_dist += path.delta(prev_s, s)
	prev_s = s
	# Watch for "stuck" from here on: a rescue off a shortcut takes away hundreds
	# of metres of progress, and measured from the old spot the next few seconds
	# of good driving looked stuck too (rescued two or three times in a row).
	_stuck_t = 0.0
	_stuck_ref = race_dist
	rescue_time = 0.9
	invuln_time = 2.4
	spin_time = 0.0
	trick_time = 0.0
	tricks_in_air = 0
	_end_drift(false)
	_orient(2.0)
	reset_physics_interpolation()
	emit_signal("event", "respawn", {"reason": reason, "from": from})


# ---------------------------------------------------------------- start line
func _countdown_input() -> void:
	var t_to_go: float = race.countdown_left
	if in_throttle > 0.5:
		if _start_press < 0.0:
			_start_press = t_to_go
	else:
		_start_press = -1.0


func on_go() -> void:
	frozen = false
	if String(fx.get("start_item", "")) != "" and item == String(fx.get("start_item", "")):
		perk_used("start_item")
	if _start_press >= 0.0 and _start_press <= T.start_boost_window:
		give_boost(T.start_boost_time, "start")
		emit_signal("event", "start_boost", {})
	elif _start_press > 1.4 and not (is_human and InputRouter.touch.active):
		# Too early on keys or a pad stalls; on a touchscreen it just
		# misses the rocket start (holding GAS through the countdown is an
		# easy mistake on a phone).
		stall_time = T.stall_time
		emit_signal("event", "stall", {})


# ---------------------------------------------------------------- items & hits
func _items_input() -> void:
	var pressed := in_item and not _prev_item and not finished
	_prev_item = in_item
	var wpress := in_wonder and not _prev_wonder
	_prev_wonder = in_wonder
	if wpress and wonder and spin_time <= 0.0 and not finished:
		wonder.activate()
	if pressed and item != "" and item_roll <= 0.0 and spin_time <= 0.0:
		race.items.use_item(self)


func can_be_hit() -> bool:
	return shield_time <= 0.0 and invuln_time <= 0.0 and spin_time <= 0.0 and rescue_time <= 0.0 and cloak_time <= 0.0 and not finished


## Out of phase: items and traps pass straight through.
func phased() -> bool:
	return cloak_time > 0.0


## Returns true when the hit landed.
func hit(by: Racer, kind: String) -> bool:
	if not can_be_hit():
		if shield_time > 0.0:
			emit_signal("event", "blocked", {"kind": kind})
		return false
	# A held (unused) Ion Shield soaks up one power-up hit.
	if by != null and by != self and item == "shield" and item_roll <= 0.0:
		item = ""
		item_uses = 0
		item_power = 0
		invuln_time = 0.6
		emit_signal("event", "blocked", {"kind": kind, "held": true})
		return false
	var spin := T.spin_time * spin_mult
	spin_time = spin
	if spin_mult < 1.0:
		perk_used("spin_time_pct", T.spin_time * (1.0 - spin_mult))
	invuln_time = spin + T.invuln_after_hit
	velocity *= T.spin_speed_keep
	trick_time = 0.0
	tricks_in_air = 0
	_end_drift(false)
	stats.hits_taken += 1
	if by and by != self:
		by.stats.hits += 1
		by.emit_signal("event", "hit_landed", {"target": self, "kind": kind})
	grimace_t = 1.0
	emit_signal("event", "hit", {"kind": kind, "by": by})
	return true


func near_miss() -> void:
	if near_cd > 0.0 or not race.racing:
		return
	near_cd = 1.2
	add_energy(T.near_miss_energy * near_energy_mult)
	stats.near += 1
	if near_energy_mult > 1.0:
		perk_used("near_energy_pct", T.near_miss_energy * (near_energy_mult - 1.0))
	emit_signal("event", "near_miss", {})


## Slipstream: `close` when tucked behind another saucer this tick.
func update_slip(dt: float, close: bool) -> void:
	if slip_cd > 0.0:
		return
	if close and fwd_speed > 25.0 and grounded:
		slip_charge += dt * slip_charge_mult
		if slip_charge >= T.slip_charge_time:
			slip_charge = 0.0
			slip_cd = 2.5
			give_boost(T.slip_boost_time, "slip")
			add_energy(T.slip_energy)
			stats.slips += 1
			if slip_charge_mult > 1.0:
				perk_used("slip_charge_pct")
			if slip_range_mult > 1.0:
				perk_used("slip_range_pct")
			emit_signal("event", "slipstream", {})
	else:
		slip_charge = maxf(0.0, slip_charge - dt * 1.5)


# ---------------------------------------------------------------- visuals
## Once per rendered frame (not per physics tick): on a phone drawing 30-45
## frames a second this halves the animation work, and nothing is animated
## that the player never sees.
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_visuals(minf(dt, 0.1))
	prof.visuals += Time.get_ticks_usec() - t0


## A glowing ring around a craft with a Technical Wonder: faint while
## charging, pulsing when ready to fire, wide and spinning while active.
var _wring: MeshInstance3D
var _wring_mat: StandardMaterial3D


func _wonder_visual(dt: float) -> void:
	if _wring == null:
		var tm := TorusMesh.new()
		tm.inner_radius = model.rim_r + 0.25
		tm.outer_radius = model.rim_r + 0.42
		tm.rings = 40
		tm.ring_segments = 6
		_wring_mat = Gfx.additive(wonder.color)
		_wring_mat.albedo_texture = null
		_wring = MeshInstance3D.new()
		_wring.name = "WonderRing"
		_wring.mesh = tm
		_wring.material_override = _wring_mat
		_wring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.pivot.add_child(_wring)
	var w := wonder
	var a := 0.06 + 0.3 * w.charge / 100.0
	var sc := 1.0
	var spin := 1.2
	if w.burnout > 0.0:
		a = 0.0
	elif w.active > 0.0:
		a = 0.85
		sc = 1.18
		spin = 7.0
	elif w.ready():
		a = 0.5 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
		spin = 3.0
	_wring_mat.albedo_color = Color(w.color, a)
	_wring.visible = a > 0.01
	_wring.scale = _wring.scale.lerp(Vector3(sc, 1.0, sc), 1.0 - exp(-8.0 * dt))
	_wring.rotate_y(dt * spin)


func _visuals(dt: float) -> void:
	if model == null or not is_inside_tree():
		return
	if wonder:
		_wonder_visual(dt)
	var pv := model.pivot
	var t := Time.get_ticks_msec() * 0.001
	var target_yaw := -0.42 * float(drift_dir)
	var settle := 1.0 - exp(-(13.0 if stiff else 8.0) * dt)   # stiff: the hull follows the stick at once
	var yaw := lerp_angle(pv.rotation.y, target_yaw, settle)
	var roll := lerpf(pv.rotation.z, -in_steer * 0.22 - float(drift_dir) * 0.12, settle)
	var pitch := lerpf(pv.rotation.x, 0.0, 1.0 - exp(-8.0 * dt))
	if spin_time > 0.0:
		yaw = pv.rotation.y + 15.0 * dt
	if trick_time > 0.0:
		var k := 1.0 - trick_time / T.trick_time
		match trick_kind:
			0:
				roll = TAU * k
			1:
				yaw = TAU * k
			_:
				pitch = -TAU * k
	if wobble_time > 0.0 or emergency:
		roll += sin(t * 18.0) * (0.12 if wobble_time > 0.0 else 0.05)
	pv.rotation = Vector3(pitch, yaw, roll)
	pv.position.y = sin(t * 3.0 + float(idx)) * 0.07
	model.shield.visible = shield_time > 0.0
	model.visible = rescue_time <= 0.0 and not (invuln_time > 0.0 and spin_time <= 0.0 and int(t * 12.0) % 2 == 0 and invuln_time < 2.0)
	if cloak_time > 0.0 and int(t * 40.0) % 2 == 0:
		model.visible = false   # fast flicker reads as a half-there craft
	model.steer = in_steer
	model.grounded = grounded or air_time < 0.25
	model.set_glide(gliding, dt)
	grimace_t = maxf(0.0, grimace_t - dt)
	model.mood = _mood()
	model.animate(dt, in_throttle, boost_time > 0.0 or (wonder != null and wonder.thrusting()), drift_tier, drift_dir != 0, clampf(fwd_speed / max_speed, 0.0, 1.5))


## The pilot's expression from what is happening to this racer.
func _mood() -> int:
	if finished:
		var n: int = race.racers.size()
		if place <= 3:
			return PilotModel.Mood.CHEER
		return PilotModel.Mood.SAD if place >= n - 1 else PilotModel.Mood.NEUTRAL
	if spin_time > 0.0 and grimace_t > 0.5:
		return PilotModel.Mood.GRIMACE   # the jolt of the hit, then dizzy
	if spin_time > 0.0:
		return PilotModel.Mood.DIZZY
	if grimace_t > 0.0:
		return PilotModel.Mood.GRIMACE
	if emergency or stall_time > 0.0 or rescue_time > 0.0:
		return PilotModel.Mood.SHOCK
	# Grin on boosts, tricks and big drifts (orange spark charge and up).
	if boost_time > 0.0 or trick_time > 0.0 or drift_tier >= 2:
		return PilotModel.Mood.GRIN
	if drift_dir != 0:
		return PilotModel.Mood.FOCUS
	if race and lap >= int(race.td.laps):
		return PilotModel.Mood.FOCUS   # final lap: eyes on the road
	return PilotModel.Mood.NEUTRAL

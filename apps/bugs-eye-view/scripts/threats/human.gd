class_name Human
extends Threat
## A person walking through the room. Each footstep is a telegraphed stomp.
## The escalation chain decides the weapons: stomps at first, the swatter
## from stage 2, a newspaper sweep (if carried) and bug spray at stage 4.
##
## Activities: at chosen points on their route people stop and do something
## (see `activities`): cook and do the dishes with their back to the room,
## snack and drop crumbs, sit and read behind a newspaper (only glancing up
## now and then), nap (can't see, barely hears, snores), water the flowers (the
## spray washes your scent off but knocks you back), kneel to tend the
## vegetables (low and close: sharp-eyed nearby), and throw the ball for the
## dog. Anything suspicious interrupts them. A fly pestering them makes them
## flail and swat at the air: for a few seconds they can't see you.
##
## More of daily life: the cook sweeps the floor (the broom shoves you and the
## crumbs along) and opens the fridge (the door swings out into the room, the
## fridge light comes on and their head is in the fridge: they can't see);
## the reader switches the lamp on to read and draws the curtains (the
## sunbeam goes); the gardener rakes. Pausing on their rounds people check
## their phone (eyes down: they only notice what's close), stretch, scratch
## their head or glance at their watch, and stop to pet a calm pet. Their
## feet knock small things out of the way.
##
## Up on a table, a counter or a shelf you're out of a foot's reach: nobody
## stomps at a table top. Within arm's reach they lean over and slap at you
## with an open hand (or the swatter / newspaper when they have it ready);
## out of reach they throw whatever's handy - a slipper, a sponge, a ball of
## paper - in an arc that lands where a ring warned. They won't walk under
## the furniture to get at you. Low things (a step, a stool) still get a foot.

@export var route: PackedVector3Array = []
@export var stride: float = 9.0
@export var step_time: float = 0.8
@export var foot_spacing: float = 3.4
@export var has_swatter: bool = true
@export var has_newspaper: bool = false
@export var has_spray: bool = true
## Exterminator: heavier, louder stomps.
@export var heavy_boots: bool = false
@export var spray_interval: float = 5.0
## Stops on the route: {route index: {"kind": &"cook", "time": 10.0, "face": Vector3}}.
## Kinds: cook, dishes, snack, read, nap, water, kneel, fetch.
@export var activities: Dictionary = {}
## The room's door: they walk in from here when their routine starts and
## walk out through it when it ends (ZERO = just appear / vanish).
@export var exit_point: Vector3 = Vector3.ZERO

const SIT_OFFSET := Vector3(0, -20.5, 10.5)
const KNEEL_OFFSET := Vector3(0, -15.0, 3.0)
const PEEK_EVERY := 5.0
const PEEK_TIME := 1.8
const FLUSTER_TIME := 3.5
## How far a thrown ball can bounce and roll from the hand (for aiming fetch).
const THROW_RUN := 26.0
## A lob from the hand doesn't come down closer than this.
const THROW_LAND := 6.0

## The activity under way (&"" when walking).
var activity: StringName = &""
var flustered := 0.0
var _act: Dictionary = {}
var _act_t := 0.0
var _act_clock := 0.0
var _act_drops := 0
var _peek := 0.0
var _pester_cd := 0.0
var _stream: WaterStream
var _ball: PhysicsProp
var _thrown := false
var _snore_cd := 0.0
var _torso_base := Vector3.ZERO
var _paper: Node3D

var escalation_stage := 0
var _route_i := 1
var _step_timer := 0.0
var _left_next := true
var _attack_cd := 1.5
var _spray_cd := 2.0
var _voice_cd := 0.0
var _pause := 0.0
var _body_pos := Vector3.ZERO
var left_foot: FootHazard
var right_foot: FootHazard
var newspaper: Newspaper
var _torso: Node3D

# Body pose (visual only): hip sockets, leg bone lengths, arm/head joints.
const HIP_X := 3.6
const HIP_Y := 37.0
const BODY_Z := 2.0
const THIGH := 17.5
const SHIN := 17.0
const ANKLE := Vector3(0, 3.6, 2.2)
const SHOULDER_Y := 59.5
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _head: Node3D
var _legs: Node3D
var _leg_parts: Array = []
var _breath := 0.0
# Lifelike touches: smooth travel, hip sway, blinking, eyes that lead the head.
const BODY_SMOOTH_TIME := 0.16
var _body_vel := Vector3.ZERO
# Each walking step, the body travels at a steady pace from where it was to
# the middle of the new stance (instead of chasing the feet in bursts).
var _glide_from := Vector3.ZERO
var _glide_to := Vector3.ZERO
var _glide_t := 0.0
var _glide_dur := 0.0
var _sway := 0.0
var _lids: Node3D
var _gaze: Node3D
var _blink_cd := 3.0
var _blink_t := 0.0
var _glance := Vector2.ZERO
var _glance_cd := 2.0
var _snap_look := 0.0
var _last_state: int = AlertState.UNAWARE
# Daily life: a gesture while pausing, tools and the things they use.
const GESTURES: Array[StringName] = [&"phone", &"stretch", &"scratch", &"watch"]
const CROUCH_OFFSET := Vector3(0, -11.0, -2.0)
const PHONE_SIGHT := 18.0
var gesture: StringName = &""
## On the way out of the room.
var walking_out := false
var _out_t := 0.0
var _sweeper: Sweeper
var _door: SwingDoor
var _lamp: LightZone
var _curtains_done := false
var _petting: Node3D
var _phone: Node3D

# Up off the floor: slaps and throws instead of stomps.
## Up to this high above the floor a foot can still reach (a step, a stool).
const STOMP_TOP := 14.0
## How far (flat, from where they stand) a leaning slap reaches.
const SLAP_REACH := 21.0
const SLAP_TOP := 72.0
## How far they'll throw, the rest between throws and the wind-up.
const THROW_RANGE := 70.0
const THROW_COOLDOWN := 3.2
const THROW_WINDUP := 0.65
## Right arm: shoulder to elbow, elbow to the middle of the palm.
const UPPER_ARM := 12.0
const FOREARM := 13.3
var _slap: HandSlap
var _reach_point := Vector3.ZERO
var _reach_blend := 0.0
var _lean := 0.0
var _crouch := 0.0
var _lean_shift := Vector3.ZERO
var _shoulder_z: Array[float] = []
var _hand_r: Node3D
var _throw_cd := 1.5
var _held: ThrownObject
var _throw_wind := 0.0
var _follow := 0.0
## Things thrown so far (for tests).
var throws := 0

# Trash lobbed from across the room (Dec 2026).
## Seeing you from across the room, people toss a piece of trash at you - up,
## a float at the top, then down on where you're heading - and sigh. Off = as
## before Dec 2026 (only throws when you're up out of reach).
static var trash_lob_enabled := true
## Closer than this they come at you instead.
const LOB_MIN := 34.0
const LOB_COOLDOWN := 6.5
const LOB_WINDUP := 0.8
## They watch you this long before tossing (taking aim).
const LOB_AIM := 0.9
## Aim ahead of a moving bug: this share of where it'll be when the trash
## comes down, at most LOB_LEAD_MAX away.
const LOB_LEAD := 0.6
const LOB_LEAD_MAX := 10.0
const SIGH_TIME := 1.9
var _lob_cd := 2.5
var _lob_aim := 0.0
var _lob_at := Vector3.ZERO
var _tossing := false
var _sigh := 0.0
var _sigh_delay := 0.0
## Trash tossed and sighs so far (for tests).
var lobs := 0
var sighs := 0


func _setup() -> void:
	add_to_group(Phys.GROUP_HUMAN)
	left_foot = get_node_or_null("LeftFoot") as FootHazard
	right_foot = get_node_or_null("RightFoot") as FootHazard
	newspaper = get_node_or_null("Newspaper") as Newspaper
	_torso = get_node_or_null("Torso")
	_paper = get_node_or_null("Torso/ReadingPaper") as Node3D
	if _torso:
		for side in ["L", "R"]:
			var sh := _torso.get_node_or_null("Shoulder" + side) as Node3D
			if sh:
				_shoulders.append(sh)
				_elbows.append(sh.get_node_or_null("Elbow") as Node3D)
				_shoulder_z.append(sh.rotation.z)
		_head = _torso.get_node_or_null("Head") as Node3D
		if _head:
			_lids = _head.get_node_or_null("Lids") as Node3D
			_gaze = _head.get_node_or_null("Gaze") as Node3D
		_phone = _torso.get_node_or_null("ShoulderR/Elbow/Hand/PhoneHold") as Node3D
		_hand_r = _torso.get_node_or_null("ShoulderR/Elbow/Hand") as Node3D
	_legs = get_node_or_null("Legs") as Node3D
	# Posed every frame: ride on the smoothed body (and feet).
	if _torso:
		_torso.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _legs:
		_legs.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _legs:
		for side in ["L", "R"]:
			_leg_parts.append([_legs.get_node_or_null("Thigh" + side), _legs.get_node_or_null("Knee" + side),
				_legs.get_node_or_null("Shin" + side)])
	for f in [left_foot, right_foot]:
		if f:
			(f as FootHazard).set_owner_threat(self)
			(f as FootHazard).heavy = heavy_boots
	if newspaper:
		newspaper.owner_threat = self
	_slap = HandSlap.new()
	_slap.name = "HandSlap"
	add_child(_slap)
	_body_pos = global_position
	_plant_feet(global_position, rotation.y)


func _plant_feet(center: Vector3, yaw: float) -> void:
	# Standing somewhere new: no step glide carries over.
	_glide_dur = 0.0
	_body_vel = Vector3.ZERO
	var side := Basis(Vector3.UP, yaw).x * foot_spacing * 0.5
	if left_foot:
		left_foot.plant_at(center - side, yaw)
	if right_foot:
		right_foot.plant_at(center + side, yaw)


func _on_presence_changed(now: bool) -> void:
	_cancel_strikes()
	end_activity()
	for f in [left_foot, right_foot]:
		if f:
			(f as FootHazard).visible = now
			var body := (f as FootHazard).get_node_or_null("Body") as AnimatableBody3D
			if body:
				body.collision_layer = Phys.WORLD if now else 0
	walking_out = false
	if now and route.size() > 0 and is_node_ready():
		# Coming on shift: in through the door (when there is one).
		var start := route[0]
		if exit_point != Vector3.ZERO and not _forced_present:
			start = exit_point
		global_position = start
		_body_pos = start
		_route_i = 1 % route.size() if start == route[0] else 0
		_plant_feet(start, rotation.y)
		_body_vel = Vector3.ZERO
		_glide_dur = 0.0
		reset_physics_interpolation()


func _too_busy_to_leave() -> bool:
	return super._too_busy_to_leave() or PerceptionSystem.alarm_active or flustered > 0.0


func _begin_leave() -> void:
	if exit_point == Vector3.ZERO:
		super._begin_leave()
		return
	end_activity()
	set_gesture(&"")
	walking_out = true
	_out_t = 0.0


## Off out of the room through the door (anything suspicious stops them).
func _walk_out(delta: float) -> void:
	_out_t += delta
	if alert.state > AlertState.UNAWARE:
		walking_out = false
		leave_pending = true
		return
	face_towards(exit_point, delta)
	if Vector2(exit_point.x - _body_pos.x, exit_point.z - _body_pos.z).length() < stride * 0.7 or _out_t > 20.0:
		walking_out = false
		_set_present(false)
		return
	_walk_towards(exit_point, delta, step_time)
	_update_torso(delta)


func _think(delta: float) -> void:
	if walking_out:
		_walk_out(delta)
		if walking_out:
			return
	_attack_cd -= delta * speed_mult()
	_throw_cd -= delta * speed_mult()
	_throw_tick(delta)
	_lob_cd -= delta * speed_mult()
	_lob_tick(delta)
	_sigh_tick(delta)
	_spray_cd -= delta
	_voice_cd -= delta
	_pester_cd -= delta
	flustered = maxf(flustered - delta, 0.0)
	if activity != &"" and alert.state > AlertState.UNAWARE:
		if activity == &"nap":
			AudioManager.play_at(&"voice_huh", eye_position(), 0.0, 0.8, &"Muffled")
		end_activity()
	if gesture != &"" and (alert.state > AlertState.UNAWARE or flustered > 0.0):
		set_gesture(&"")
	if _tossing and _held != null:
		# Winding up a toss: stand still and face where it's going.
		face_towards(_lob_at, delta, config.turn_speed * 2.0)
		_update_torso(delta)
		return
	match alert.state:
		AlertState.UNAWARE:
			if activity != &"":
				_activity_tick(delta)
			elif flustered <= 0.0:
				_patrol(delta)
		AlertState.SUSPICIOUS:
			face_towards(alert.last_known, delta)
			if _voice_cd <= 0.0:
				_voice_cd = 6.0
				AudioManager.play_at(&"voice_huh", eye_position(), 0.0, randf_range(0.9, 1.1), &"Muffled")
		AlertState.SEARCHING:
			_search(delta)
		AlertState.ALERT:
			_attack(delta)
	if escalation_stage >= 4 and has_spray and _spray_cd <= 0.0 \
			and alert.state >= AlertState.SEARCHING:
		_spray_cd = spray_interval
		_spray_at(alert.last_known)
	_update_torso(delta)


func _update_torso(delta: float) -> void:
	if _glide_dur > 0.0:
		_glide_t += delta * speed_mult()
		var gk := clampf(_glide_t / _glide_dur, 0.0, 1.0)
		var g := _glide_from.lerp(_glide_to, gk)
		_body_pos = Vector3(g.x, global_position.y, g.z)
		if gk >= 1.0:
			_glide_dur = 0.0
	elif left_foot and right_foot:
		var mid := (left_foot.global_position + right_foot.global_position) * 0.5
		_body_pos = Vector3(mid.x, global_position.y, mid.z)
	# A critically damped follow: the body glides at a steady pace instead of
	# surging with each footfall.
	global_position = smooth_damp(global_position, _body_pos, delta)


func smooth_damp(from: Vector3, to: Vector3, delta: float) -> Vector3:
	var omega := 2.0 / BODY_SMOOTH_TIME
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := from - to
	var temp := (_body_vel + omega * change) * delta
	_body_vel = (_body_vel - omega * temp) * e
	return to + (change + temp) * e


# --- Walking ----------------------------------------------------------------

func _patrol(delta: float) -> void:
	if route.size() < 2:
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			set_gesture(&"")
		return
	var target := route[_route_i]
	face_towards(target, delta)
	if Vector2(target.x - _body_pos.x, target.z - _body_pos.z).length() < stride * 0.6:
		if activities.has(_route_i):
			if left_foot and right_foot and (not left_foot.is_planted() or not right_foot.is_planted()):
				return
			start_activity(activities[_route_i])
			_route_i = (_route_i + 1) % route.size()
			return
		_route_i = (_route_i + 1) % route.size()
		if randf() < 0.45:
			_pause = randf_range(0.8, 2.0)
			if not try_pet_nearby() and randf() < 0.75:
				set_gesture(GESTURES[randi() % GESTURES.size()])
		return
	_walk_towards(target, delta, step_time)


func _walk_towards(target: Vector3, delta: float, cadence: float, avoid_under: bool = false) -> void:
	_step_timer -= delta * speed_mult()
	if _step_timer > 0.0:
		return
	var foot := left_foot if _left_next else right_foot
	if foot == null or not foot.is_planted():
		return
	_step_timer = cadence
	var to := target - _body_pos
	to.y = 0.0
	var dist := to.length()
	if dist < 0.5:
		return
	var dir := to / dist
	var yaw := atan2(-dir.x, -dir.z)
	var side := Basis(Vector3.UP, yaw).x * foot_spacing * 0.5 * (-1.0 if _left_next else 1.0)
	var step := minf(stride, dist + stride * 0.5)
	var land := _body_pos + dir * step * 0.75 + side
	# Feet stay on the floor: walking towards something up on a table
	# doesn't mean stepping up onto it.
	land.y = target.y if absf(target.y - ground_y()) < 3.0 else ground_y()
	if avoid_under and _overhead_blocked(land):
		return
	foot.step_to(land, yaw, cadence * 0.85, true)
	var stance := right_foot if foot == left_foot else left_foot
	_glide_from = _body_pos
	_glide_to = (stance.global_position + land) * 0.5
	_glide_t = 0.0
	_glide_dur = cadence
	_left_next = not _left_next


# --- Searching & attacking ----------------------------------------------------

func _search(delta: float) -> void:
	var target := alert.last_known
	face_towards(target, delta)
	var flat := Vector2(target.x - _body_pos.x, target.z - _body_pos.z).length()
	if is_up_high(target):
		# Searching a table top: pat it down with a hand, never a foot.
		if _busy_striking():
			return
		if can_slap(target):
			if _attack_cd <= 0.0 and not (PerceptionSystem.player and PerceptionSystem.player.is_spared_by_people() \
					and not PerceptionSystem.alarm_active):
				_attack_cd = config.attack_cooldown * 1.1
				var off := Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
				_slap.strike(target + off, config.attack_windup * 1.1, self)
		else:
			_walk_towards(target, delta, step_time * 0.8, true)
		return
	if flat > 10.0:
		_walk_towards(target, delta, step_time * 0.8)
	elif _attack_cd <= 0.0 and not (PerceptionSystem.player and PerceptionSystem.player.is_spared_by_people() \
			and not PerceptionSystem.alarm_active):
		# Stomp around the spot where the noise came from.
		_attack_cd = config.attack_cooldown * 1.1
		var off := Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
		_stomp(target + off, config.attack_windup * 1.1)


func _attack(delta: float) -> void:
	var p := PerceptionSystem.player
	if p == null:
		return
	var target := p.global_position
	if p.is_spared_by_people() and not PerceptionSystem.alarm_active:
		# A ladybug: they watch it, but nobody swats a ladybug... yet.
		face_towards(target, delta)
		return
	face_towards(target, delta, config.turn_speed * 2.0)
	if _busy_striking():
		return
	var flat := Vector2(target.x - _body_pos.x, target.z - _body_pos.z).length()
	if is_up_high(target):
		_attack_high(target, flat, delta)
		return
	if flat > config.attack_range:
		# On the floor but far off, with the house up in arms: something
		# comes flying while they close in.
		if escalation_stage >= 2 and flat > config.attack_range * 2.5 and flat <= THROW_RANGE * 0.6 \
				and _throw_cd <= 0.0 and not (p is Fly and (p as Fly).flying) and _clear_throw_line(target):
			_start_throw(target)
			return
		_walk_towards(target, delta, step_time * 0.7)
		return
	if _attack_cd > 0.0:
		return
	_attack_cd = config.attack_cooldown
	var windup := config.attack_windup / speed_mult()
	if has_newspaper and newspaper and not newspaper.busy and flat < newspaper.length and randf() < 0.5:
		newspaper.sweep_at(_body_pos, target, windup)
	elif has_swatter and escalation_stage >= 2 and Level.current:
		var sw := Level.current.swatter_pool.acquire() as Swatter
		sw.strike(target, windup, self, Level.current.swatter_pool)
	else:
		_stomp(target, windup)


func _stomp(target: Vector3, windup: float) -> void:
	var foot := left_foot if _left_next else right_foot
	if foot == null or not foot.is_planted():
		foot = right_foot if _left_next else left_foot
	if foot == null or not foot.is_planted():
		return
	var to := target - _body_pos
	var yaw := atan2(-to.x, -to.z) if to.length() > 0.5 else foot.yaw
	# On the floor the sole lands on the floor; on something low (a step, a
	# stool) it comes down on top of it.
	var fy := foot.global_position.y
	if target.y - ground_y() > 1.5:
		fy = target.y - 0.4
	foot.step_to(Vector3(target.x, fy, target.z), yaw, windup)
	_glide_dur = 0.0
	_left_next = not _left_next


# --- Up on the furniture: slaps and throws -------------------------------

## The floor this person walks on.
func ground_y() -> float:
	return route[0].y if not route.is_empty() else _body_pos.y


## Up on something (a table, counter, shelf) out of a foot's reach.
func is_up_high(pos: Vector3) -> bool:
	return pos.y - ground_y() > STOMP_TOP


## Close enough to lean over and slap this spot from where they stand.
func can_slap(pos: Vector3) -> bool:
	var flat := Vector2(pos.x - _body_pos.x, pos.z - _body_pos.z).length()
	var h := pos.y - ground_y()
	return flat <= SLAP_REACH and h > STOMP_TOP and h < SLAP_TOP


func _busy_striking() -> bool:
	return (_slap != null and _slap.busy) or _held != null


func _attack_high(target: Vector3, flat: float, delta: float) -> void:
	if can_slap(target):
		if _attack_cd > 0.0:
			return
		_attack_cd = config.attack_cooldown
		var windup := config.attack_windup / speed_mult()
		if has_newspaper and newspaper and not newspaper.busy and flat < newspaper.length and randf() < 0.35:
			newspaper.sweep_at(_body_pos, target, windup)
		elif has_swatter and escalation_stage >= 2 and Level.current and randf() < 0.5:
			var sw := Level.current.swatter_pool.acquire() as Swatter
			sw.strike(target, windup, self, Level.current.swatter_pool)
		else:
			_slap.strike(target, windup, self)
		return
	# Out of arm's reach: throw something, or come closer - but not by
	# walking under the table.
	if _throw_cd <= 0.0 and flat <= THROW_RANGE and _clear_throw_line(target):
		_start_throw(target)
		return
	if flat > SLAP_REACH - 3.0:
		_walk_towards(target, delta, step_time * 0.7, true)


## A clear line from their eyes to just above the spot (nothing in the way).
func _clear_throw_line(target: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye_position(), target + Vector3.UP * 1.5, Phys.WORLD)
	return space.intersect_ray(q).is_empty()


## Furniture overhead at this spot (below hip height): no walking under it.
func _overhead_blocked(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.5, at + Vector3.UP * HIP_Y, Phys.WORLD)
	return not space.intersect_ray(q).is_empty()


## What they grab to throw: a sponge in the kitchen, a slipper in the living
## room, a ball of paper anywhere else.
func _throwable() -> int:
	var lv := Level.current
	var id := String(lv.config.id) if lv and lv.config else ""
	if id.begins_with("kitchen"):
		return ThrownObject.Kind.SPONGE
	if id.begins_with("living"):
		return ThrownObject.Kind.SLIPPER
	return ThrownObject.Kind.PAPER


func _start_throw(target: Vector3) -> void:
	_throw_cd = THROW_COOLDOWN
	_lob_cd = maxf(_lob_cd, 2.5)
	_tossing = false
	_attack_cd = maxf(_attack_cd, THROW_WINDUP + 0.5)
	_held = ThrownObject.make(_throwable())
	var parent: Node = Level.current if Level.current else get_parent()
	parent.add_child(_held)
	_throw_wind = THROW_WINDUP / speed_mult()
	_held.hold(self, target, _throw_wind)


## The wind-up (arm cocked back over the shoulder), the release and the
## follow-through.
func _throw_tick(delta: float) -> void:
	if _held:
		if not is_instance_valid(_held):
			_held = null
			return
		_throw_wind -= delta * speed_mult()
		# A toss starts low and back (underhand); a throw cocks the arm
		# back over the shoulder.
		set_reach(global_transform * (Vector3(8.0, 34.0, 7.0) if _tossing else Vector3(9.0, 74.0, 9.0)), 1.0)
		if _throw_wind <= 0.0:
			_held.release(hand_position())
			_held = null
			throws += 1
			_follow = 0.45 if _tossing else 0.3
			AudioManager.play_at(&"whoosh", eye_position(), -5.0 if _tossing else -2.0, 0.8 if _tossing else 1.1)
	elif _follow > 0.0:
		_follow -= delta
		var through := Vector3(6.0, 66.0, -16.0) if _tossing else Vector3(5.0, 40.0, -20.0)
		set_reach(global_transform * through, clampf(_follow / (0.45 if _tossing else 0.3), 0.0, 1.0))
		if _follow <= 0.0:
			_tossing = false


# --- Trash lobbed from across the room ---------------------------------------

## Seen from across the room: after a moment's aim, toss a piece of trash.
func _lob_tick(delta: float) -> void:
	var p := PerceptionSystem.player
	if not trash_lob_enabled or p == null or p.dead or not player_visible or not present \
			or alert.state < AlertState.SUSPICIOUS or walking_out or stun_time > 0.0:
		_lob_aim = 0.0
		return
	_lob_aim += delta
	if _lob_cd > 0.0 or _lob_aim < LOB_AIM or _busy_striking() or _follow > 0.0:
		return
	# Nobody throws at a ladybug (until the alarm is full), at a fly in the
	# air or at something on a wall.
	if (p.is_spared_by_people() and not PerceptionSystem.alarm_active) \
			or (p is Fly and (p as Fly).flying) or p.up_direction.y < 0.7:
		return
	var flat := Vector2(p.global_position.x - _body_pos.x, p.global_position.z - _body_pos.z).length()
	if flat < LOB_MIN:
		return
	_start_lob(p, flat)


func _start_lob(p: BugBase, flat: float) -> void:
	var flight := clampf(1.25 + flat / 60.0, 1.5, 2.4)
	var target := lob_target(p, flight)
	# Not under the table (it would never get there).
	if _overhead_blocked(target):
		_lob_cd = 1.0
		return
	_lob_cd = LOB_COOLDOWN * randf_range(0.85, 1.2)
	_throw_cd = maxf(_throw_cd, 2.0)
	_attack_cd = maxf(_attack_cd, LOB_WINDUP + 0.5)
	_lob_at = target
	_tossing = true
	_held = ThrownObject.make(_trash_kind())
	_held.lob = true
	_held.lob_time = flight
	var parent: Node = Level.current if Level.current else get_parent()
	parent.add_child(_held)
	_held.landed.connect(_on_trash_landed)
	_throw_wind = LOB_WINDUP / speed_mult()
	_held.hold(self, target, _throw_wind)
	lobs += 1


## Where the trash should come down: a little ahead of a moving bug, on
## whatever is under that spot.
func lob_target(p: BugBase, flight: float) -> Vector3:
	var lead := Vector3(p.velocity.x, 0.0, p.velocity.z) * flight * LOB_LEAD
	if lead.length() > LOB_LEAD_MAX:
		lead = lead.normalized() * LOB_LEAD_MAX
	if lead.length() < 0.5:
		return p.global_position
	var at := p.global_position + lead
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN * 40.0, Phys.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p.global_position


## Trash that's to hand in each room.
func _trash_kind() -> int:
	var lv := Level.current
	var id := String(lv.config.id) if lv and lv.config else ""
	var pool: Array = [ThrownObject.Kind.PAPER, ThrownObject.Kind.CHIPS, ThrownObject.Kind.CAN]
	if id.begins_with("kitchen"):
		pool = [ThrownObject.Kind.CORE, ThrownObject.Kind.BANANA, ThrownObject.Kind.CAN, ThrownObject.Kind.PAPER]
	elif id.begins_with("backyard"):
		pool = [ThrownObject.Kind.CORE, ThrownObject.Kind.BANANA, ThrownObject.Kind.CAN]
	return int(pool[randi() % pool.size()])


func _on_trash_landed(_hit: bool) -> void:
	if not present or stun_time > 0.0:
		return
	_sigh_delay = 0.35


func _sigh_tick(delta: float) -> void:
	if _sigh_delay > 0.0:
		_sigh_delay -= delta
		if _sigh_delay <= 0.0:
			_sigh = SIGH_TIME
			sighs += 1
			AudioManager.play_at(&"voice_sigh", eye_position(), 1.0, randf_range(0.92, 1.05), &"Muffled")
	_sigh = maxf(_sigh - delta, 0.0)


## A sigh: a breath in (shoulders up, chin up a touch), then out - the
## shoulders drop, the head sinks and shakes slowly. x = shoulder lift,
## y = head pitch, z = head shake.
func sigh_pose() -> Vector3:
	if _sigh <= 0.0:
		return Vector3.ZERO
	var u := 1.0 - _sigh / SIGH_TIME
	if u < 0.3:
		var a := sin(u / 0.3 * PI * 0.5)
		return Vector3(1.2 * a, 0.12 * a, 0.0)
	var b := (u - 0.3) / 0.7
	var settle := 1.0 - smoothstep(0.6, 1.0, b)
	var drop := smoothstep(0.0, 0.35, b)
	return Vector3(lerpf(1.2, -0.9, drop) * settle, lerpf(0.12, -0.45, drop) * settle,
		sin(b * TAU) * 0.18 * (1.0 - b))


## Where the right palm is (what a held thing sits in).
func hand_position() -> Vector3:
	if _hand_r:
		return _hand_r.global_transform * Vector3(0, -2.0, -0.6)
	return eye_position()


## Reach the right palm towards `point` (blend 0 = arm back to normal).
## Leans over and dips at the knees as needed (HandSlap, throws).
func set_reach(point: Vector3, blend: float) -> void:
	_reach_point = point
	_reach_blend = clampf(blend, 0.0, 1.0)


func _cancel_strikes() -> void:
	if _slap and _slap.busy:
		_slap.cancel()
	if _held and is_instance_valid(_held):
		_held.drop()
	_held = null
	_throw_wind = 0.0
	_follow = 0.0
	_tossing = false
	_reach_blend = 0.0


func _spray_at(target: Vector3) -> void:
	if Level.current == null:
		return
	var cloud := Level.current.spray_pool.acquire() as SprayCloud
	cloud.spawn(target + Vector3.UP * 1.5, Level.current.spray_pool)
	AudioManager.play_at(&"voice_spray", eye_position(), 0.0, 1.0, &"Muffled")


# --- Escalation hooks -------------------------------------------------------

func shout() -> void:
	AudioManager.play_at(&"voice_shout", eye_position(), 4.0, 1.0, &"Muffled")
	Feedback.rumble(0.3, 0.2)


func call_pet() -> void:
	AudioManager.play_at(&"voice_call", eye_position(), 4.0, 1.0, &"Muffled")


func _on_stunned() -> void:
	_cancel_strikes()
	AudioManager.play_at(&"voice_ow", eye_position(), 2.0, 1.0, &"Muffled")
	_attack_cd = config.stun_duration


func _stunned_tick(delta: float) -> void:
	# Hopping on one foot: a little wobble of the torso.
	if _torso:
		_torso.rotation.z = sin(Time.get_ticks_msec() * 0.012) * 0.15
	_update_torso(delta)


# --- Body pose (visual) -----------------------------------------------------

func _process(delta: float) -> void:
	if present and is_visible_in_tree():
		pose_body(delta)


## Arms swing against the feet, the head turns to whatever it's after, the
## right arm comes up ready to swat when it has spotted you, and the legs bend
## at the knee to reach each foot.
func pose_body(delta: float) -> void:
	if _torso == null:
		return
	_breath += delta
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var swing := 0.0
	if left_foot and right_foot:
		var d := (left_foot.global_position - right_foot.global_position).dot(fwd)
		swing = clampf(d / maxf(stride, 1.0), -1.0, 1.0) * 0.5
	var k := clampf(8.0 * delta, 0.0, 1.0)
	var is_stunned := stun_time > 0.0
	var pose := _activity_pose()
	for i in _shoulders.size():
		var sh := _shoulders[i]
		var arm_x := -swing if i == 0 else swing
		var elbow_x := 0.15 + absf(swing) * 0.35
		if not pose.is_empty() and not is_stunned:
			var arm: Vector2 = pose[1 + i]
			arm_x = arm.x
			elbow_x = arm.y
		elif is_stunned:
			arm_x = 2.5 + sin(_breath * 14.0 + i * 2.0) * 0.35
			elbow_x = 0.4
		elif i == 1 and alert.state == AlertState.ALERT:
			arm_x = 1.9
			elbow_x = 0.9
		elif alert.state == AlertState.SEARCHING:
			arm_x *= 0.5
			elbow_x = 0.5
		sh.rotation.x = lerp_angle(sh.rotation.x, arm_x, k)
		# After a reach, the arm settles back into its usual hang.
		sh.rotation.y = lerp_angle(sh.rotation.y, 0.0, k)
		if i < _shoulder_z.size():
			sh.rotation.z = lerp_angle(sh.rotation.z, _shoulder_z[i], k)
		if _elbows[i]:
			_elbows[i].rotation.x = lerp_angle(_elbows[i].rotation.x, elbow_x, k)
	if _head:
		_pose_head(delta)
	var base: Vector3 = pose[0] if not pose.is_empty() else Vector3.ZERO
	_torso_base = _torso_base.lerp(base, clampf(4.0 * delta, 0.0, 1.0))
	# Weight goes onto the standing foot: the hips sway over it as the other
	# swings; standing still, the weight drifts slowly from foot to foot.
	var sway_t := 0.0
	var lk := left_foot.swing_progress() if left_foot else -1.0
	var rk := right_foot.swing_progress() if right_foot else -1.0
	if lk >= 0.0:
		sway_t = sin(PI * lk)
	elif rk >= 0.0:
		sway_t = -sin(PI * rk)
	elif pose.is_empty() and alert.state == AlertState.UNAWARE:
		sway_t = sin(_breath * 0.45) * 0.35
	_sway = lerpf(_sway, sway_t, clampf(6.0 * delta, 0.0, 1.0))
	_torso.position = _torso_base + Vector3(_sway * 0.8, sin(_breath * 1.7) * 0.15 - absf(swing) * 1.2, 0)
	# The shoulders twist against the stride; a slight lean over the stance foot.
	_torso.rotation.y = lerp_angle(_torso.rotation.y, swing * 0.18 if pose.is_empty() else 0.0, k)
	if not is_stunned:
		_torso.rotation.z = lerp_angle(_torso.rotation.z, -_sway * 0.035, k)
	# Breathing lifts the shoulders a touch.
	var sigh := sigh_pose()
	for sh in _shoulders:
		sh.position.y = SHOULDER_Y + sin(_breath * 1.7) * 0.18 + sigh.x
	_pose_reach(delta)
	_pose_legs(fwd)


## Head and eyes: the eyes jump to what they're after first, the head follows.
## Calm people glance around now and then and blink; a sudden noise gets a
## quick double take.
func _pose_head(delta: float) -> void:
	if alert.state != _last_state:
		if _last_state == AlertState.UNAWARE and alert.state > AlertState.UNAWARE:
			_snap_look = 0.5
		_last_state = alert.state
	_snap_look = maxf(_snap_look - delta, 0.0)
	var yaw_t := 0.0
	var pitch_t := -0.12
	var calm := alert.state == AlertState.UNAWARE and activity == &"" and flustered <= 0.0 and stun_time <= 0.0
	if (alert.state > AlertState.UNAWARE and alert.has_target) or is_staring():
		var local := global_transform.affine_inverse() * (distract_at if is_staring() else alert.last_known)
		var from_head := local - Vector3(0, 70, BODY_Z) - _torso.position
		yaw_t = clampf(atan2(-from_head.x, -from_head.z), -0.9, 0.9)
		pitch_t = clampf(atan2(from_head.y, Vector2(from_head.x, from_head.z).length()), -0.8, 0.3)
	elif activity == &"read":
		pitch_t = -0.3 if _peek <= 0.0 else 0.0
		yaw_t = sin(_breath * 2.5) * 0.8 if _peek > 0.0 else 0.0
	elif activity == &"nap":
		pitch_t = -0.65
		yaw_t = 0.25
	elif activity in [&"cook", &"dishes", &"kneel", &"water", &"sweep", &"rake"]:
		pitch_t = -0.5 + _glance.y * 0.3
		yaw_t = _glance.x * 0.3
	elif activity == &"pet":
		pitch_t = -0.8
	elif activity == &"fridge":
		pitch_t = -0.15
	elif activity == &"curtains":
		pitch_t = 0.25
	elif gesture == &"phone":
		pitch_t = -0.65
	elif gesture == &"watch":
		pitch_t = -0.55
		yaw_t = 0.35
	elif gesture == &"stretch":
		pitch_t = 0.4
	elif flustered > 0.0:
		yaw_t = sin(_breath * 9.0) * 0.7
	elif calm:
		yaw_t = _glance.x
		pitch_t = -0.12 + _glance.y
	# Glances: every few seconds look somewhere else, or back ahead.
	_glance_cd -= delta
	if _glance_cd <= 0.0:
		_glance_cd = randf_range(1.6, 4.0)
		# Look somewhere, then usually back ahead (sometimes straight on to
		# another spot).
		if _glance == Vector2.ZERO or randf() < 0.35:
			var side := -signf(_glance.x) if _glance.x != 0.0 else (1.0 if randf() < 0.5 else -1.0)
			_glance = Vector2(side * randf_range(0.3, 0.8), randf_range(-0.35, 0.08))
		else:
			_glance = Vector2.ZERO
	if _sigh > 0.0:
		var sp := sigh_pose()
		pitch_t += sp.y
		yaw_t += sp.z
	var rate := 14.0 if _snap_look > 0.0 else 4.5
	_head.rotation.y = lerp_angle(_head.rotation.y, yaw_t, clampf(rate * delta, 0.0, 1.0))
	_head.rotation.x = lerp_angle(_head.rotation.x, pitch_t, clampf(rate * delta, 0.0, 1.0))
	if _gaze:
		# Eyes lead: they're already where the head is still turning to.
		var lead := Vector2(wrapf(yaw_t - _head.rotation.y, -PI, PI), pitch_t - _head.rotation.x)
		var eye := Vector3(clampf(-lead.x * 0.5, -0.22, 0.22), clampf(lead.y * 0.4, -0.16, 0.16), 0)
		_gaze.position = _gaze.position.lerp(eye, clampf(24.0 * delta, 0.0, 1.0))
	if _lids:
		var closed := activity == &"nap" or stun_time > 0.0
		_blink_cd -= delta
		if _blink_cd <= 0.0:
			_blink_t = 0.13
			# Sometimes a double blink.
			_blink_cd = 0.25 if randf() < 0.15 else randf_range(2.0, 5.5)
		_blink_t = maxf(_blink_t - delta, 0.0)
		_lids.visible = closed or _blink_t > 0.0


func _pose_legs(fwd: Vector3) -> void:
	if _legs == null or _leg_parts.size() < 2:
		return
	var feet := [left_foot, right_foot]
	var body_xf := get_global_transform_interpolated()
	for i in 2:
		var f := feet[i] as FootHazard
		var parts: Array = _leg_parts[i]
		if f == null or parts[0] == null or parts[2] == null:
			continue
		var hip := body_xf * (Vector3((-1.0 if i == 0 else 1.0) * HIP_X, HIP_Y, BODY_Z) + _torso.position - _lean_shift)
		var ankle := f.get_global_transform_interpolated() * ANKLE
		var knee := knee_point(hip, ankle, fwd)
		# The thigh and shin are built at rest length between joint centres.
		_place_bone(parts[0] as Node3D, hip, knee, THIGH)
		if parts[1]:
			(parts[1] as Node3D).global_position = knee
		_place_bone(parts[2] as Node3D, knee, ankle, SHIN)


## Reaching (a slap, a throw): bend forward at the hips and dip at the knees
## as low as the spot needs, then two-bone IK for the right arm so the palm
## lands on it (elbow up and out, wrist bent so the palm faces down).
func _pose_reach(delta: float) -> void:
	var b := _reach_blend if stun_time <= 0.0 else 0.0
	var h := _reach_point.y - ground_y()
	var k := clampf(10.0 * delta, 0.0, 1.0) if delta > 0.0 else 1.0
	_lean = lerpf(_lean, clampf((52.0 - h) / 38.0, 0.0, 1.0) * b, k)
	_crouch = lerpf(_crouch, clampf((44.0 - h) * 0.5, 0.0, 12.0) * b, k)
	_torso.rotation.x = -_lean
	var pivot := Vector3(0, HIP_Y, BODY_Z)
	_lean_shift = pivot - Basis(Vector3.RIGHT, -_lean) * pivot
	_torso.position += _lean_shift + Vector3(0, -_crouch, 0)
	if _hand_r:
		_hand_r.rotation.x = 0.6 * b
	if b < 0.01 or _shoulders.size() < 2:
		return
	var sh := _shoulders[1]
	var body_xf := get_global_transform_interpolated()
	var s_pos := _torso.transform * sh.position
	var t_pos := body_xf.affine_inverse() * _reach_point
	var d := t_pos - s_pos
	var dist := clampf(d.length(), 1.0, UPPER_ARM + FOREARM - 0.05)
	var dn := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var cos_a := clampf((UPPER_ARM * UPPER_ARM + dist * dist - FOREARM * FOREARM) / (2.0 * UPPER_ARM * dist), -1.0, 1.0)
	var cos_g := clampf((UPPER_ARM * UPPER_ARM + FOREARM * FOREARM - dist * dist) / (2.0 * UPPER_ARM * FOREARM), -1.0, 1.0)
	var alpha := acos(cos_a)
	var elbow_bend := PI - acos(cos_g)
	# The bend plane: elbow up and out to the right.
	var n := Vector3.LEFT - dn * dn.dot(Vector3.LEFT)
	if n.length() < 0.01:
		n = Vector3.FORWARD - dn * dn.dot(Vector3.FORWARD)
	n = n.normalized()
	var w := n.cross(dn).normalized()
	var u := dn * cos(alpha) - w * sin(alpha)
	var ik := Basis(n, -u, n.cross(-u)).orthonormalized()
	var local_ik := (_torso.basis.orthonormalized().inverse() * ik).orthonormalized()
	var q := Quaternion(sh.basis.orthonormalized()).slerp(Quaternion(local_ik), b)
	sh.basis = Basis(q)
	if _elbows.size() > 1 and _elbows[1]:
		_elbows[1].rotation = Vector3(lerpf(_elbows[1].rotation.x, elbow_bend, b), 0, 0)


## Two-bone IK: where the knee goes for a hip and an ankle (bends forward).
static func knee_point(hip: Vector3, ankle: Vector3, fwd: Vector3) -> Vector3:
	var d := ankle - hip
	var dist := clampf(d.length(), 0.5, THIGH + SHIN - 0.01)
	var dn := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var a := (THIGH * THIGH - SHIN * SHIN + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(THIGH * THIGH - a * a, 0.0))
	var bend := fwd - dn * fwd.dot(dn)
	if bend.length() < 0.01:
		bend = Vector3.FORWARD
	return hip + dn * a + bend.normalized() * h


## Stretches a Y-axis mesh (of length `mesh_len`) from a to b.
static func _place_bone(mi: Node3D, a: Vector3, b: Vector3, mesh_len: float) -> void:
	var y := b - a
	var length := y.length()
	if length < 0.01:
		return
	y /= length
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * (length / mesh_len), z), (a + b) * 0.5)


# --- Activities -------------------------------------------------------------------

func start_activity(act: Dictionary) -> void:
	if activity != &"":
		end_activity()
	_act = act
	activity = StringName(act.get("kind", ""))
	_act_t = float(act.get("time", 8.0))
	_act_clock = 0.0
	_act_drops = 0
	_peek = 0.0
	_thrown = false
	_snore_cd = 1.5
	if activity in [&"read", &"nap", &"kneel"] and act.has("face"):
		# Turn to sit down / kneel facing the right way.
		var to: Vector3 = act["face"] - _body_pos
		rotation.y = atan2(-to.x, -to.z)
	_plant_feet(_body_pos, rotation.y)
	if _paper:
		_paper.visible = activity == &"read"
	match activity:
		&"water":
			var face: Vector3 = _act.get("face", global_position)
			var from := global_transform * Vector3(4, 48, -14)
			var to := Vector3(face.x, 0.0, face.z)
			_stream = WaterStream.make(from, to)
			get_parent().add_child(_stream)
			_stream.global_position = to
			AudioManager.play_at(&"sprinkler", to, -6.0)
		&"fetch":
			_ball = _nearest_ball(60.0)
		&"sweep", &"rake":
			_sweeper = Sweeper.make(&"rake" if activity == &"rake" else &"broom", self)
			get_parent().add_child(_sweeper)
		&"fridge":
			_door = _find_in_level("FridgeDoor") as SwingDoor
			if _door:
				_door.open_for(maxf(_act_t - 0.6, 1.0))
		&"read":
			# Click: the reading lamp on.
			_lamp = _find_in_level("ReadingLamp") as LightZone
			if _lamp:
				_lamp.flash(_act_t + 0.5)
				AudioManager.play_at(&"switch", _lamp.global_position + Vector3.UP * 40.0, -4.0)
		&"curtains":
			_curtains_done = false
		&"pet":
			_petting = _act.get("pet", null)
	set_gesture(&"")


func _find_in_level(node_name: String) -> Node:
	var root: Node = Level.current if Level.current and is_instance_valid(Level.current) else get_parent()
	return root.find_child(node_name, true, false) if root else null


## A little something while pausing on the rounds.
func set_gesture(g: StringName) -> void:
	gesture = g
	if g != &"":
		_pause = maxf(_pause, {&"phone": 5.0, &"stretch": 2.6, &"scratch": 2.0, &"watch": 1.8}.get(g, 2.0))
		if g == &"phone":
			AudioManager.play_at(&"phone_buzz", eye_position(), -16.0)
	if _phone:
		_phone.visible = g == &"phone"


## Stop and give a calm pet nearby a pat (it sits and wags).
func try_pet_nearby() -> bool:
	for n in get_tree().get_nodes_in_group(Phys.GROUP_PET):
		var pet := n as Pet
		if pet == null or not pet.present or not get_parent().is_ancestor_of(pet):
			continue
		if not pet.wants_petting():
			continue
		var d := Vector2(pet.global_position.x - _body_pos.x, pet.global_position.z - _body_pos.z).length()
		if d < 20.0:
			start_activity({"kind": &"pet", "time": 4.0, "face": pet.global_position, "pet": pet})
			pet.get_petted(self, 4.0)
			return true
	return false


func end_activity() -> void:
	if activity == &"":
		return
	activity = &""
	_act = {}
	if _paper:
		_paper.visible = false
	if _stream and is_instance_valid(_stream):
		_stream.queue_free()
	_stream = null
	_ball = null
	if _sweeper and is_instance_valid(_sweeper):
		_sweeper.queue_free()
	_sweeper = null
	if _door and is_instance_valid(_door):
		_door.close()
	_door = null
	if _lamp and is_instance_valid(_lamp) and _lamp.is_inside_tree():
		_lamp.flash(0.05)
		AudioManager.play_at(&"switch", _lamp.global_position + Vector3.UP * 40.0, -6.0, 0.9)
	_lamp = null
	_petting = null


func is_sitting() -> bool:
	return activity in [&"read", &"nap"]


## Reading with the paper up: only what's right in front of them, until they
## glance over it.
func is_reading_blind() -> bool:
	return activity == &"read" and _peek <= 0.0


func _activity_tick(delta: float) -> void:
	_act_t -= delta
	_act_clock += delta
	var face: Vector3 = _act.get("face", global_position - global_basis.z * 10.0)
	if not is_sitting() and activity != &"kneel":
		face_towards(face, delta)
	match activity:
		&"cook", &"snack":
			# Crumbs fall from the pan / the plate: grab them under their feet.
			if _act_clock > 2.5 * (_act_drops + 1) and _act_drops < 2 and Level.current:
				_act_drops += 1
				# Behind and beside them (in front is the stove or the table), on
				# open floor: try a few spots.
				for attempt in 8:
					var spot := global_transform * Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(3.0, 8.0))
					spot.y = global_position.y + 0.6
					if Level.current.spawn_crumb(spot):
						break
		&"read":
			_peek -= delta
			if fmod(_act_clock, PEEK_EVERY) > PEEK_EVERY - delta * 1.5 and _peek <= 0.0:
				_peek = PEEK_TIME
		&"nap":
			_snore_cd -= delta
			if _snore_cd <= 0.0:
				_snore_cd = 2.6
				AudioManager.play_at(&"snore", eye_position(), -6.0, randf_range(0.9, 1.05), &"Muffled")
		&"fetch":
			if not _thrown and _act_clock > 1.0:
				_thrown = true
				_throw_ball()
		&"curtains":
			if not _curtains_done and _act_clock > 1.0:
				_curtains_done = true
				var c := _find_in_level("Curtains") as Curtains
				if c:
					c.toggle()
		&"pet":
			if _petting and is_instance_valid(_petting):
				face_towards(_petting.global_position, delta)
	if _act_t <= 0.0:
		end_activity()


func _nearest_ball(radius: float) -> PhysicsProp:
	var best: PhysicsProp = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group(Phys.GROUP_PROP):
		var prop := n as PhysicsProp
		if prop and String(prop.name).begins_with("Ball"):
			var d := prop.global_position.distance_to(global_position)
			if d < best_d:
				best = prop
				best_d = d
	return best


func _throw_ball() -> void:
	if _ball == null or not is_instance_valid(_ball):
		return
	# Fetch is a dog's game: the cat only gets the ball if there's no dog.
	var dog: Pet = null
	for n in get_tree().get_nodes_in_group(Phys.GROUP_PET):
		var pet := n as Pet
		if pet and pet.present and not pet.sleeping and get_parent().is_ancestor_of(pet):
			var doggy := String(pet.name).begins_with("Dog") or pet.is_puppy()
			if dog == null or (doggy and not (String(dog.name).begins_with("Dog") or dog.is_puppy())):
				dog = pet
	var hand := global_transform * Vector3(8, 50, -8)
	_ball.freeze = false
	_ball.global_position = hand
	_ball.linear_velocity = Vector3.ZERO
	# A gentle lob that rolls to a stop, so the dog can catch up with it.
	_ball.linear_damp = 1.2
	_ball.angular_damp = 2.0
	# Aim for open lawn: a ball behind a hedge or under the shed is no game.
	# A few random angles first, then a wider fan; the first one that's open
	# all the way wins, otherwise the one that stays open the longest.
	var dir := -global_basis.z
	var best := -1.0
	var fan := [-0.25, 0.25, -0.9, 0.9, -1.3, 1.3]
	for attempt in 6 + fan.size():
		var ang: float = randf_range(-0.6, 0.6) if attempt < 6 else fan[attempt - 6]
		var tryd := (-global_basis.z).rotated(Vector3.UP, ang)
		tryd.y = 0.0
		tryd = tryd.normalized()
		var run := _clear_run(Vector3(hand.x, global_position.y, hand.z), tryd)
		if run > best:
			best = run
			dir = tryd
		if run >= THROW_RUN:
			break
	dir.y = 0.0
	_ball.apply_central_impulse((dir.normalized() * 13.0 + Vector3.UP * 4.0) * _ball.mass)
	_ball.mark_played(4.0)
	AudioManager.play_at(&"voice_call", eye_position(), 0.0, 1.2, &"Muffled")
	if dog:
		dog.fetch(_ball, self)


## How far the floor stays open along where a thrown ball would roll, from
## where a lob first comes down (THROW_LAND out from under the hand; it
## sails over anything low before that) to where it can bounce and roll to
## (THROW_RUN): open lawn with open sky above.
func _clear_run(ground: Vector3, dir: Vector3) -> float:
	var lvl := Level.current
	if lvl == null or not is_instance_valid(lvl):
		return THROW_RUN
	var space := get_world_3d().direct_space_state
	var d := THROW_LAND
	while d <= THROW_RUN:
		# is_open_floor tests a ball just above the point, so the point sits
		# a little above the ground (at ground level it touches the floor).
		var at: Vector3 = ground + dir * d + Vector3.UP * 0.6
		if not lvl.is_open_floor(at):
			return d - 2.0
		# Open sky above too: a ball can land on top of a hollow flowerpot or
		# a wheelbarrow, out of the dog's reach.
		var up := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.UP * 12.0, Phys.WORLD)
		if not space.intersect_ray(up).is_empty():
			return d - 2.0
		d += 2.0
	return THROW_RUN


## The head is lower when sitting or kneeling.
func eye_position() -> Vector3:
	var off := _torso.position if _torso else Vector3.ZERO
	return global_transform * (Vector3(0, config.eye_height, 0) + off)


func can_see(p: BugBase) -> bool:
	if flustered > 0.0 or activity == &"nap":
		return false
	if activity == &"fridge" and _act_clock > 0.6:
		# Head in the fridge.
		return false
	if gesture == &"phone" and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() > PHONE_SIGHT:
		return false
	if is_reading_blind():
		return global_position.distance_to(p.global_position) < 10.0 and super.can_see(p)
	if activity == &"kneel" and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 14.0:
		# Kneeling close to the ground: anything near is easy to spot, wherever
		# they're looking.
		if not p.is_hidden_safe() and PerceptionSystem.visibility >= config.min_visibility * 0.5 and has_line_of_sight(p):
			return true
	return super.can_see(p)


func _hearing_mult() -> float:
	return 0.4 if activity == &"nap" else 1.0


func _on_dazzled() -> void:
	end_activity()
	AudioManager.play_at(&"voice_huh", eye_position(), 2.0, 1.25, &"Muffled")


## A stink cloud: they cough and splutter, eyes watering - can't see, and
## stop what they're doing.
func stink(_from: Vector3, seconds: float) -> bool:
	if not present or stun_time > 0.0:
		return false
	end_activity()
	stun(seconds, true)
	blind_time = maxf(blind_time, seconds + 1.0)
	AudioManager.play_at(&"voice_huh", eye_position(), 3.0, 1.45, &"Muffled")
	return true


## A fly buzzing at their face: they flail and swat at the air, and can't see
## a thing for a few seconds.
func pestered(by: BugBase) -> bool:
	if _pester_cd > 0.0 or stun_time > 0.0:
		return false
	_pester_cd = 5.0
	end_activity()
	flustered = FLUSTER_TIME
	AudioManager.play_at(&"voice_huh", eye_position(), 2.0, 1.3, &"Muffled")
	var at := by.global_position
	if has_swatter and Level.current and Level.current.swatter_pool:
		var sw := Level.current.swatter_pool.acquire() as Swatter
		sw.strike(at, 0.75, self, Level.current.swatter_pool)
	else:
		get_tree().create_timer(0.6, false).timeout.connect(func() -> void:
			if is_inside_tree():
				Hazard.apply_strike(at, 2.5, &"swatted", self, false))
	return true


## Pose offsets and arm targets for the current activity: [torso offset,
## left arm (shoulder, elbow), right arm (shoulder, elbow)] or empty.
func _activity_pose() -> Array:
	var t := _act_clock
	if flustered > 0.0:
		var wave := sin(_breath * 16.0) * 0.5
		return [Vector3.ZERO, Vector2(2.2 + wave, 1.0), Vector2(2.2 - wave, 1.0)]
	match activity:
		&"cook", &"dishes":
			var stir := sin(t * 6.0) * 0.35
			return [Vector3.ZERO, Vector2(0.8, 1.2), Vector2(0.9, 1.3 + stir)]
		&"snack":
			var bite := 2.3 if fmod(t, 2.4) < 0.7 else 1.0
			return [Vector3.ZERO, Vector2(0.4, 0.6), Vector2(0.6, bite)]
		&"read":
			if _peek > 0.0:
				return [SIT_OFFSET, Vector2(0.6, 1.0), Vector2(0.6, 1.0)]
			return [SIT_OFFSET, Vector2(1.35, 1.5), Vector2(1.35, 1.5)]
		&"nap":
			return [SIT_OFFSET, Vector2(0.15, 0.6), Vector2(0.15, 0.6)]
		&"water":
			return [Vector3.ZERO, Vector2(0.2, 0.3), Vector2(1.0, 0.3)]
		&"kneel":
			return [KNEEL_OFFSET, Vector2(0.9, 0.6), Vector2(1.0, 0.7 + sin(t * 3.0) * 0.3)]
		&"fetch":
			var arm := -0.9 if t < 1.0 else 2.4
			return [Vector3.ZERO, Vector2(0.2, 0.3), Vector2(arm, 0.4)]
		&"sweep", &"rake":
			var sw := sin(t * (2.2 if activity == &"sweep" else 1.6))
			return [Vector3(sw * 1.2, -1.0, -1.0), Vector2(0.9 + sw * 0.2, 0.9), Vector2(1.0 - sw * 0.2, 0.7)]
		&"fridge":
			# Leaning in, one hand on the door, the other reaching for a shelf.
			var reach := 1.5 + sin(t * 2.0) * 0.15
			return [Vector3(0, -1.5, -2.5), Vector2(1.2, 0.4), Vector2(reach, 0.5)]
		&"curtains":
			var pull := 2.5 if t < 1.0 else 2.1
			return [Vector3(0, 0.6, 0), Vector2(pull, 0.3), Vector2(pull, 0.3)]
		&"pet":
			var stroke := sin(t * 4.0) * 0.25
			return [CROUCH_OFFSET, Vector2(0.4, 0.6), Vector2(0.55 + stroke, 0.25)]
	match gesture:
		&"phone":
			return [Vector3.ZERO, Vector2(0.15, 0.4), Vector2(1.15, 2.15)]
		&"stretch":
			return [Vector3(0, 1.0, 0), Vector2(3.0, 0.15), Vector2(3.0, 0.15)]
		&"scratch":
			return [Vector3.ZERO, Vector2(0.1, 0.3), Vector2(2.75, 2.3 + sin(_breath * 12.0) * 0.15)]
		&"watch":
			return [Vector3.ZERO, Vector2(1.3, 2.0), Vector2(0.4, 0.8)]
	return []

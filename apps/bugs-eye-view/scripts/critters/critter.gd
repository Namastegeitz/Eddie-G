class_name Critter
extends Node3D
## Run 4 phase 4: an original animal that lives in a room (critter-motion
## skill). Pure scenery with a life of its own: no collision, no noise, no
## scent and no damage, so it never blocks a crumb, a gem, an exit or a route.
## It keeps its own routine, comes for a look at you, and bolts for its hole
## when a swat is on the way (PerceptionSystem.strike_incoming) or a person or
## pet comes near, so an alert player can read it as an early warning.
##
## One skinned mesh and one material per animal (CritterBodies). The plan
## scripts (LizardCritter, WaveCritter, ...) move it and pose its bones; this
## class senses, keeps the state and writes the pose only while it is on
## screen (half or a third of the frames further out).
##
## Spawned by Level on Medium and up (Critter.enabled, GameManager quality):
## on Low, or with the flag off, there are no critter nodes at all and the
## rooms are exactly as before.

const ROSTER := "res://assets/critters/roster.tres"
const GROUP := &"critter"

## Off: no animals anywhere (Low keeps them off too).
static var enabled := true

enum State { ROUTINE, CURIOUS, BOLT, HIDE }

@export var def: CritterDef

var state := State.ROUTINE
var state_time := 0.0
## How many times it has bolted (tests; phase 5 reads it for cut-ins).
var bolts := 0
## Where the last scare came from.
var danger := Vector3.ZERO
var rng := RandomNumberGenerator.new()
## Reduced motion (the screen shake setting is off): no fast flutter.
var reduced := false
## Frames it was posed (tests: nothing is posed off screen).
var posed_frames := 0
## Off: posed every frame wherever the camera looks (tests and shots).
var lod := true

var _visual: Node3D
var _sk: Skeleton3D
var _bones := {}
var _rest: Array[Transform3D] = []
var _par := PackedInt32Array()
var _pose: Array[Transform3D] = []
var _check := 0.0
var _acc := 0.0
var _curious_cool := 0.0
var _curious_len := 0.0
var _hide_len := 0.0
var _seen := {}
var _player: Node3D
var _view_c := Vector3.ZERO
var _view_r := 4.0


static func is_on() -> bool:
	return enabled and GameManager.quality_at_least("medium")


## Every animal that lives in `level_id`, added under `level` (Medium and up).
## Runs before the static batcher, so the nodes an animal replaces (the
## aquarium's sphere fish) are hidden before they are merged.
static func spawn_for(level: Node, level_id: StringName) -> Array[Critter]:
	var out: Array[Critter] = []
	if not is_on() or not ResourceLoader.exists(ROSTER):
		return out
	var roster := load(ROSTER) as CritterRoster
	if roster == null:
		return out
	for d: CritterDef in roster.for_level(level_id):
		var ps := load(d.scene_path) as PackedScene
		if ps == null:
			continue
		var c := ps.instantiate() as Critter
		if c == null:
			continue
		c.def = d
		c.name = String(d.id).to_pascal_case()
		level.add_child(c)
		for p: String in d.replaces:
			var n := level.get_node_or_null(NodePath(p)) as Node3D
			if n:
				n.visible = false
				n.set_meta(&"replaced_by", d.id)
		out.append(c)
	return out


func _ready() -> void:
	add_to_group(GROUP)
	rng.seed = hash(String(get_path())) ^ get_instance_id()
	_visual = get_node_or_null("Visual") as Node3D
	if _visual:
		_sk = _visual.get_node_or_null("Skeleton") as Skeleton3D
	if _sk == null or def == null:
		set_process(false)
		return
	_bones = _sk.get_meta(&"bones", {})
	var n := _sk.get_bone_count()
	_par.resize(n)
	for i in n:
		_rest.append(_sk.get_bone_rest(i))
		_par[i] = _sk.get_bone_parent(i)
	_pose = _rest.duplicate()
	_view_r = def.size * 1.3
	_view_c = Vector3(0, def.size * 0.15, 0)
	reduced = not bool(SaveSystem.get_setting("screen_shake", true))
	PerceptionSystem.strike_incoming.connect(_on_strike)
	_check = rng.randf() * 0.2
	_setup()


func _exit_tree() -> void:
	if PerceptionSystem.strike_incoming.is_connected(_on_strike):
		PerceptionSystem.strike_incoming.disconnect(_on_strike)


func _process(delta: float) -> void:
	state_time += delta
	_curious_cool = maxf(_curious_cool - delta, 0.0)
	_check -= delta
	if _check <= 0.0:
		_check = 0.2 + rng.randf() * 0.05
		_sense(0.2)
	if state == State.HIDE and state_time > _hide_len:
		_unhide()
	_think(delta)
	_acc += delta
	if _visual.visible and (not lod or _due()):
		var dt := clampf(_acc, 0.0001, 0.1)
		var stale := _acc > 0.25
		_acc = 0.0
		_animate(dt, stale)
		for i in _pose.size():
			_sk.set_bone_pose(i, _pose[i])
		posed_frames += 1


# --- Senses and state ------------------------------------------------------

func _sense(dt: float) -> void:
	_player = get_tree().get_first_node_in_group(Phys.GROUP_PLAYER) as Node3D
	if state == State.BOLT:
		return
	var me := global_position
	for t: Node in get_tree().get_nodes_in_group(Phys.GROUP_THREAT):
		var th := t as Threat
		if th == null or not th.present or not th.is_visible_in_tree():
			continue
		if th is Pet and (th as Pet).sleeping:
			continue
		var at := th.global_position
		var d := at - me
		# People are tall: their hands reach the wall above them.
		if th.is_in_group(Phys.GROUP_HUMAN):
			d.y = 0.0
		var dist := d.length()
		var id := th.get_instance_id()
		var last: Vector3 = _seen.get(id, at)
		_seen[id] = at
		var moving := at.distance_to(last) / dt > 1.5
		# Someone sitting still (reading by the lamp) is only scary up close;
		# anyone on the move is scary from much further away.
		var near := 0.25 if th.is_in_group(Phys.GROUP_HUMAN) and not moving else 0.5
		if dist < def.flee_radius * near or (dist < def.flee_radius and moving):
			bolt(at)
			return
	if state == State.HIDE or _player == null:
		return
	var dp := _player.global_position.distance_to(me)
	if state == State.CURIOUS:
		if dp > def.curious_radius * 1.3 or state_time > _curious_len:
			set_state(State.ROUTINE)
			_curious_cool = 6.0 + rng.randf() * 8.0
	elif _curious_cool <= 0.0 and dp < def.curious_radius and _may_look():
		set_state(State.CURIOUS)
		_curious_len = 5.0 + rng.randf() * 6.0


func _on_strike(pos: Vector3, _time_to_impact: float, radius: float) -> void:
	if def != null and is_inside_tree() and global_position.distance_to(pos) < radius + def.flee_radius * 0.75:
		bolt(pos)


## Run for the nearest hole away from `from`.
func bolt(from: Vector3) -> void:
	danger = from
	if state != State.BOLT:
		bolts += 1
		set_state(State.BOLT)
		_on_bolt()


func set_state(s: State) -> void:
	state = s
	state_time = 0.0


## Reached its hole: stays out of sight for a while.
func hide_now() -> void:
	set_state(State.HIDE)
	_hide_len = 4.0 + rng.randf() * 5.0


func _unhide() -> void:
	set_state(State.ROUTINE)
	_on_return()


func player_pos() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else global_position


## The bolt hole (way in, hidden spot) that is near and away from `from`.
func pick_hide(from: Vector3) -> int:
	var best := -1
	var best_s := INF
	for i in def.hides.size() >> 1:
		var e := def.hides[i * 2]
		var s := e.distance_to(global_position) - 1.5 * e.distance_to(from)
		# Never a hole that means running past the danger.
		var to_e := e - global_position
		var to_d := from - global_position
		if to_d.length() < to_e.length() and to_e.normalized().dot(to_d.normalized()) > 0.5:
			s += 1000.0
		if s < best_s:
			best_s = s
			best = i
	return best


func in_area(p: Vector3) -> bool:
	if not def.area.grow(0.01).has_point(p):
		return false
	for a: AABB in def.avoid:
		if a.has_point(p):
			return false
	return true


func clamp_area(p: Vector3) -> Vector3:
	return p.clamp(def.area.position, def.area.end)


## A random free point in the area (on its surface for wall and floor plans).
func random_spot(flat: bool = true) -> Vector3:
	for _i in 24:
		var p := def.area.position + def.area.size * Vector3(rng.randf(), rng.randf(), rng.randf())
		if flat:
			p -= def.normal * (p - def.home).dot(def.normal)
		if in_area(p):
			return p
	return def.home


## Turns -Z toward `dir` with `up` kept up.
func face(dir: Vector3, up: Vector3, rate: float, dt: float) -> void:
	var d := dir - up * dir.dot(up)
	if d.length_squared() < 0.000001:
		return
	var want := Basis.looking_at(d.normalized(), up)
	var cur := global_basis.orthonormalized()
	global_basis = cur.slerp(want, 1.0 - exp(-rate * dt)).orthonormalized()


# --- Pose helpers (skeleton space = the Visual's space) ----------------------

func bone(n: String) -> int:
	return int(_bones.get(n, -1))


## The bone's rest pose turned by `rot` (in its own frame) and moved by `off`.
func put(i: int, rot: Basis, off: Vector3 = Vector3.ZERO) -> void:
	if i >= 0:
		_pose[i] = Transform3D(_rest[i].basis * rot, _rest[i].origin + off)


func put_xf(i: int, xf: Transform3D) -> void:
	if i >= 0:
		_pose[i] = xf


## A bone's pose in skeleton space, from this frame's poses.
func gx(i: int) -> Transform3D:
	var xf := _pose[i]
	var p := _par[i]
	while p >= 0:
		xf = _pose[p] * xf
		p = _par[p]
	return xf


## A bone's rest pose in skeleton space.
func rest_gx(i: int) -> Transform3D:
	var xf := _rest[i]
	var p := _par[i]
	while p >= 0:
		xf = _rest[p] * xf
		p = _par[p]
	return xf


## Gives bone `i` a wanted skeleton-space basis (keeps its rest offset).
func put_global(i: int, gb: Basis) -> void:
	var pb := gx(_par[i]).basis if _par[i] >= 0 else Basis.IDENTITY
	_pose[i] = Transform3D(pb.inverse() * gb, _rest[i].origin)


## A leg for ik2(): upper bone, lower bone, and the end point (skeleton
## space, at rest) the lower bone carries.
func leg(upper: int, lower: int, end_rest: Vector3, hint: Vector3) -> Dictionary:
	var a := rest_gx(upper).origin
	var b := rest_gx(lower).origin
	var d1 := b - a
	var d2 := end_rest - b
	var n := d1.cross(d2)
	if n.length() < 0.0001:
		n = d1.cross(hint)
	return {"a": upper, "b": lower, "l1": d1.length(), "l2": d2.length(), "d1": d1.normalized(),
		"d2": d2.normalized(), "n": n.normalized(), "end": end_rest}


static func _frame(x: Vector3, n: Vector3) -> Basis:
	var xx := x.normalized()
	var nn := (n - xx * n.dot(xx)).normalized()
	return Basis(xx, nn.cross(xx), nn)


## Two-bone IK: the lower bone's end reaches `target` (skeleton space), the
## joint bending toward `pole`. Returns how far short it fell.
func ik2(L: Dictionary, target: Vector3, pole: Vector3) -> float:
	var a: int = L["a"]
	var b: int = L["b"]
	var l1: float = L["l1"]
	var l2: float = L["l2"]
	_pose[a] = Transform3D(_pose[a].basis, _rest[a].origin)
	var hip := gx(a).origin
	var to := target - hip
	var dist := to.length()
	var short := maxf(dist - (l1 + l2) * 0.999, 0.0)
	var d := clampf(dist, absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
	var dir := to / maxf(dist, 0.0001)
	var perp := pole - dir * pole.dot(dir)
	if perp.length() < 0.0001:
		perp = (L["n"] as Vector3).cross(dir)
	perp = perp.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := hip + (dir * ca + perp * sqrt(1.0 - ca * ca)) * l1
	var foot := hip + dir * d
	var nw := (knee - hip).cross(foot - knee)
	if nw.length() < 0.00001:
		nw = L["n"]
	var r1 := _frame(knee - hip, nw) * _frame(L["d1"], L["n"]).inverse()
	var r2 := _frame(foot - knee, nw) * _frame(L["d2"], L["n"]).inverse()
	put_global(a, r1)
	_pose[b] = Transform3D(r1.inverse() * r2, _rest[b].origin)
	return short


## A spring toward `target`: v.x is the value, v.y its speed.
static func spring(v: Vector2, target: float, k: float, damp: float, dt: float) -> Vector2:
	var n := maxi(int(ceil(dt * k / 0.35)), 1)
	var h := dt / n
	for _i in n:
		v.y += ((target - v.x) * k * k - v.y * 2.0 * damp * k) * h
		v.x += v.y * h
	return v


static func smooth(a: float, b: float, rate: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-rate * dt))


# --- Drawing budget --------------------------------------------------------

## Full rate near the camera, half and a third further out, nothing off screen.
func _due() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var c := global_transform * _view_c
	for pl: Plane in cam.get_frustum():
		if pl.distance_to(c) > _view_r:
			return false
	var d := cam.global_position.distance_to(c)
	var every := 1 if d < 60.0 else (2 if d < 140.0 else 3)
	return every == 1 or (Engine.get_process_frames() + get_instance_id()) % every == 0


# --- For the plans ---------------------------------------------------------

func _setup() -> void:
	pass


## Moves the animal (every frame, on screen or not).
func _think(_dt: float) -> void:
	pass


## Poses the bones into _pose (only while drawn). `stale`: it was not drawn
## for a while, so feet and springs should snap to where they belong.
func _animate(_dt: float, _stale: bool) -> void:
	pass


func _on_bolt() -> void:
	pass


func _on_return() -> void:
	pass


## May it stop what it is doing to come and look?
func _may_look() -> bool:
	return true

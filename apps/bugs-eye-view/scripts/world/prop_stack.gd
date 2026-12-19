class_name PropStack
extends Node3D
## A stack of loose things: a tower of toy blocks, a pyramid of soup cans, a
## pile of coasters, a cairn of pebbles (or a set of them: toy skittles, a
## handful of crayons).
## The pieces are separate rigid bodies that sleep until something disturbs
## them (a bug, a pet, a toy car rolled into it). Knock enough of them out of
## place and the whole thing comes down with a clatter, and everyone in the
## room turns to look (a commotion), like DominoRun. One go: it stays down.
## The pieces are drawn as one multimesh per material (three draw calls for a
## whole pyramid of cans), synced only while something is moving.

## Seconds everyone in the room stares at the fallen stack.
@export var commotion_time: float = 3.5
## How many pieces have to come down before it's a commotion.
@export var needed: int = 3
## How far (units) a piece has to move from where it stood to count as down.
@export var displaced: float = 1.2
## Played once, where it fell, when the stack comes down.
@export var collapse_sound: StringName = &"clatter"
## Paint for each piece in turn (multimeshes that use colours).
@export var colors: PackedColorArray = PackedColorArray()

var fallen := 0
var done := false
var _bodies: Array[PhysicsProp] = []
var _start: Array[Vector3] = []
var _down := {}
var _meshes: Array[MultiMeshInstance3D] = []
## Frames left to keep drawing after everything has gone back to sleep (the
## interpolated pose catches up with the last physics step).
var _tail := 3


func _ready() -> void:
	for c in get_children():
		if c is PhysicsProp:
			_bodies.append(c)
			_start.append((c as PhysicsProp).global_position)
		elif c is MultiMeshInstance3D:
			_meshes.append(c)
	for mmi in _meshes:
		if mmi.multimesh == null:
			continue
		# Instance data isn't kept in the saved scene: set it up here.
		mmi.multimesh.instance_count = _bodies.size()
		if mmi.multimesh.use_colors:
			for i in _bodies.size():
				mmi.multimesh.set_instance_color(i, colors[i % colors.size()] if colors.size() > 0 else Color.WHITE)
	_sync()


func _process(_delta: float) -> void:
	if _any_awake():
		_tail = 3
	elif _tail > 0:
		_tail -= 1
	else:
		return
	_sync()


func _physics_process(_delta: float) -> void:
	if done:
		return
	var sum := Vector3.ZERO
	var by_player := false
	for i in _bodies.size():
		var b := _bodies[i]
		if not is_instance_valid(b):
			continue
		if not _down.has(b) and not b.sleeping and (b.global_position.distance_to(_start[i]) > displaced
				or b.global_basis.y.y < 0.5):
			_down[b] = true
			fallen += 1
		if _down.has(b):
			sum += b.global_position
			by_player = by_player or b.was_touched_by_player()
	if fallen >= needed:
		done = true
		var at := sum / maxf(fallen, 1)
		AudioManager.play_at(collapse_sound, at, 2.0, randf_range(0.92, 1.05))
		PerceptionSystem.emit_world_noise(at, 2.0)
		PerceptionSystem.commotion(at, commotion_time)
		if by_player and Level.current:
			Level.current.note_lure_used()


## Is any piece still moving (awake and not frozen)?
func _any_awake() -> bool:
	for b in _bodies:
		if is_instance_valid(b) and not b.sleeping and not b.freeze:
			return true
	return false


func _sync() -> void:
	for mmi in _meshes:
		if mmi.multimesh == null:
			continue
		var inv := mmi.global_transform.affine_inverse()
		for i in _bodies.size():
			var b := _bodies[i]
			if is_instance_valid(b):
				mmi.multimesh.set_instance_transform(i, inv * b.get_global_transform_interpolated())

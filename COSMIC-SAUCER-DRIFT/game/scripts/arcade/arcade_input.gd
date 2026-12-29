class_name ArcadeInput
extends RefCounted
## What an arcade game sees each step, whatever the player holds: keys, a
## gamepad or the touch controls (ArcadeControls fills it). "just" flags are
## true for one step only.

var dir := Vector2.ZERO        # stick / keys, -1..1 per axis (y down)
var dir4 := Vector2i.ZERO      # the strongest held direction, 4-way
var turn := Vector2i.ZERO      # a 4-way direction newly pressed this step (swipes too)
var a := false                 # main button (fire / jump / launch)
var a_just := false
var b := false                 # second button (bomb / special)
var b_just := false
var left := false              # independent left / right (pinball flippers)
var right := false
var left_just := false
var right_just := false
var aim := Vector2.ZERO        # second stick (twin-stick aim), -1..1
var pointer := Vector2(-1, -1) # touch or mouse position in the game's own units (while down)
var pointer_down := false
var pointer_just := false      # went down this step
var pointer_up := false        # lifted this step (pointer keeps the last position)
var analog := false            # dir came from a touch joystick or an analog stick (not keys / D-pad)
var tap := false               # a short touch on the game that lifted without swiping ("dpad" layout)


func clear() -> void:
	dir = Vector2.ZERO
	dir4 = Vector2i.ZERO
	turn = Vector2i.ZERO
	a = false
	a_just = false
	b = false
	b_just = false
	left = false
	right = false
	left_just = false
	right_just = false
	aim = Vector2.ZERO
	pointer = Vector2(-1, -1)
	pointer_down = false
	pointer_just = false
	pointer_up = false
	analog = false
	tap = false


func copy_from(o: ArcadeInput) -> void:
	dir = o.dir
	dir4 = o.dir4
	turn = o.turn
	a = o.a
	a_just = o.a_just
	b = o.b
	b_just = o.b_just
	left = o.left
	right = o.right
	left_just = o.left_just
	right_just = o.right_just
	aim = o.aim
	pointer = o.pointer
	pointer_down = o.pointer_down
	pointer_just = o.pointer_just
	pointer_up = o.pointer_up
	analog = o.analog
	tap = o.tap


## The 4-way direction a vector points (Vector2i.ZERO inside the dead zone).
static func four(v: Vector2, dead := 0.35) -> Vector2i:
	if v.length() < dead:
		return Vector2i.ZERO
	if absf(v.x) >= absf(v.y):
		return Vector2i(int(signf(v.x)), 0)
	return Vector2i(0, int(signf(v.y)))

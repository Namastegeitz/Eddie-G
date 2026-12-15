class_name ToyCar
extends PhysicsProp
## A die-cast toy car. Its wheels roll it a long way along its length but grip
## sideways, so it keeps a straight line (down a ramp, across the floor) and a
## push from the side barely skids it. Push it from behind and it rolls into
## whatever is ahead: a tower of blocks, a row of dominoes, someone's foot.

## How much sideways speed the wheels can cancel (units/s per second): more
## than the ant can push, less than the cockroach.
@export var side_grip: float = 45.0
## Rolling drag along its length (units/s per second): a long free roll.
@export var roll_drag: float = 0.8


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# Only with its wheels on something, the right way up.
	if state.get_contact_count() == 0:
		return
	var b := state.transform.basis
	if b.y.normalized().y < 0.7:
		return
	var dt := state.step
	var v := state.linear_velocity
	var side := b.z.normalized()
	var fwd := b.x.normalized()
	v -= side * clampf(v.dot(side), -side_grip * dt, side_grip * dt)
	v -= fwd * clampf(v.dot(fwd), -roll_drag * dt, roll_drag * dt)
	state.linear_velocity = v
	# Gripping wheels don't let it spin round on the spot either.
	var w := state.angular_velocity
	var spin := w.dot(b.y.normalized())
	state.angular_velocity = w - b.y.normalized() * spin * minf(1.0, 8.0 * dt)

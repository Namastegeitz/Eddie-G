class_name Splat
extends Node3D
## A broken egg where it landed: a puddle of egg white with the yolk sitting
## in it. It stays a while (a mess people notice), then shrinks away. Just two
## flat meshes: no physics, no processing.

const LIFE := 30.0
const FADE := 1.5


static func spawn(parent: Node, at: Vector3, size: float = 1.0) -> Splat:
	var s := Splat.new()
	s.name = "Splat"
	parent.add_child(s)
	s.global_position = at
	s._build(size)
	return s


func _build(size: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Down onto whatever it broke on (the floor under a counter, a table).
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0, Phys.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = (hit["position"] as Vector3) + Vector3.UP * 0.04
	rotation.y = randf() * TAU
	# The white runs out in an uneven puddle; the yolk is a low dome off-centre.
	_part(_flat_disc(1.7 * size, 0.05, 0.25), "egg_white", Vector3.ZERO, Vector3(1.0, 1.0, randf_range(0.7, 0.9)))
	_part(_flat_disc(0.75 * size, 0.06, 0.0), "egg_white", Vector3(0.9 * size, 0.0, 0.4 * size), Vector3.ONE)
	var yolk := SphereMesh.new()
	yolk.radius = 0.55 * size
	yolk.height = 0.5 * size
	yolk.radial_segments = 16
	yolk.rings = 6
	yolk.is_hemisphere = true
	_part(yolk, "yolk", Vector3(0.25 * size, 0.0, -0.1 * size), Vector3(1.0, 0.7, 1.0))
	var tw := create_tween()
	tw.tween_interval(LIFE)
	tw.tween_property(self, "scale", Vector3(0.05, 1.0, 0.05), FADE)
	tw.tween_callback(queue_free)


func _part(m: Mesh, material: String, pos: Vector3, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = load("res://assets/materials/%s.tres" % material)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = scl
	add_child(mi)


## A thin disc with a wobbly edge (spilt liquid never spreads in a circle).
func _flat_disc(radius: float, height: float, wobble: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var rim: Array[Vector3] = []
	var phase := randf() * TAU
	for i in n:
		var a := TAU * i / n
		var r := radius * (1.0 + wobble * 0.5 * sin(a * 3.0 + phase) + wobble * 0.3 * sin(a * 5.0 + phase * 2.0))
		rim.append(Vector3(cos(a) * r, height, sin(a) * r))
	st.set_normal(Vector3.UP)
	# Clockwise seen from above: Godot's front face, so it shows from above.
	for i in n:
		st.add_vertex(Vector3(0, height, 0))
		st.add_vertex(rim[i])
		st.add_vertex(rim[(i + 1) % n])
	return st.commit()

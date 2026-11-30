class_name DustDevil
extends Node3D
## The Mars dust devil hazard, built from assets/hazards/dust_devil.glb
## (tools/blender/make_dust_devil.py): three see-through swirling shells and
## a dust skirt drawn by shaders/dust_devil.gdshader, plus dust puffs swirling
## up from the base. Origin at ground level; the hazard scales it by its size.
## Low graphics: the core and the skirt only, no puffs.

const SCENE := "res://assets/hazards/dust_devil.glb"
const NOISE := "res://assets/hazards/dust_noise.png"

# per layer: opacity, swirl, rise, spiral, wisp, spin (extra rad/s on top of
# the hazard's own spin), noise repeats up the column
const LAYERS := {
	"Core": [1.0, 0.55, 0.95, 0.5, 0.22, 2.5, 4.0],
	"Mid": [0.8, 0.38, 0.75, 0.4, 0.28, 1.2, 3.0],
	"Outer": [0.55, 0.25, 0.55, 0.3, 0.36, 0.4, 2.0],
	"Skirt": [0.95, 0.12, 0.25, 0.0, 0.2, -0.6, 1.5],
}

var _shells: Array[Node3D] = []
var _spins: Array[float] = []


static func available() -> bool:
	return ResourceLoader.exists(SCENE) and ResourceLoader.exists(NOISE)


func _init(low := false) -> void:
	name = "DustDevil"
	var scene: PackedScene = load(SCENE)
	var noise: Texture2D = load(NOISE)
	var shader: Shader = load("res://shaders/dust_devil.gdshader")
	var src := scene.instantiate()
	var k := 0
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		var key := String(mi.name)
		if not LAYERS.has(key) or (low and key in ["Mid", "Outer"]):
			continue
		var p: Array = LAYERS[key]
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("noise_tex", noise)
		m.set_shader_parameter("opacity", float(p[0]) * (1.25 if low else 1.0))
		m.set_shader_parameter("swirl_speed", float(p[1]))
		m.set_shader_parameter("rise_speed", float(p[2]))
		m.set_shader_parameter("spiral", float(p[3]))
		m.set_shader_parameter("wisp", float(p[4]))
		m.set_shader_parameter("seed", 0.31 * float(k))
		m.set_shader_parameter("v_rep", float(p[6]))
		m.set_shader_parameter("skirt", key == "Skirt")
		# draw order: outer shells over inner ones, the skirt last
		m.render_priority = k
		var shell := MeshInstance3D.new()
		shell.name = key
		shell.mesh = mi.mesh
		shell.material_override = m
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var t := Transform3D()
		var n: Node = mi
		while n != src and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		shell.transform = t
		add_child(shell)
		_shells.append(shell)
		_spins.append(float(p[5]))
		k += 1
	src.free()
	if not low:
		add_child(_puffs())


## Dust puffs swirling up from the base.
func _puffs() -> CPUParticles3D:
	var pc := CPUParticles3D.new()
	pc.name = "Puffs"
	pc.amount = 32
	pc.lifetime = 2.2
	pc.preprocess = 2.0
	pc.local_coords = true
	pc.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	pc.emission_ring_axis = Vector3.UP
	pc.emission_ring_radius = 0.75
	pc.emission_ring_inner_radius = 0.25
	pc.emission_ring_height = 0.1
	pc.direction = Vector3.UP
	pc.spread = 25.0
	pc.initial_velocity_min = 0.4
	pc.initial_velocity_max = 0.9
	pc.gravity = Vector3(0.0, 0.35, 0.0)
	pc.tangential_accel_min = 1.5
	pc.tangential_accel_max = 2.5
	pc.radial_accel_min = -0.3
	pc.radial_accel_max = 0.1
	pc.scale_amount_min = 0.5
	pc.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.4))
	pc.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.78, 0.55, 0.38, 0.0))
	fade.set_color(1, Color(0.78, 0.55, 0.38, 0.0))
	fade.add_point(0.2, Color(0.78, 0.55, 0.38, 0.65))
	fade.add_point(0.7, Color(0.72, 0.5, 0.34, 0.4))
	pc.color_ramp = fade
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	m.albedo_texture = gt
	qm.material = m
	pc.mesh = qm
	pc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return pc


func _process(dt: float) -> void:
	for i in _shells.size():
		_shells[i].rotate_y(_spins[i] * dt)

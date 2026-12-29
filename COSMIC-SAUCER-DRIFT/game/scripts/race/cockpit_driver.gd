class_name CockpitDriver
extends Node3D
## The alien at the controls, as the driver sees themselves in the realistic
## cockpit: two sculpted hands on the yoke's grips (long fingers that press
## the trigger and the thumb button), suit sleeves that follow from the
## elbows, a wrist computer. Models: tools/sculpt/make_hands.py.

const SCENE := "res://assets/cockpit/hand.glb"
const SCENE_LITE := "res://assets/cockpit/hand_lite.scn"
## The grips' middles and lean, in the yoke's space (make_cockpit.py yoke()).
const GRIP_LOW := Vector3(0.366, 0.03, -0.004)
const GRIP_TOP := Vector3(0.392, 0.20, 0.016)
## In the hand's space (make_hands.py): where each finger bends, round what.
const KNUCKLE: Array[Vector3] = [Vector3(0.043, 0.010, 0.076), Vector3(0.049, 0.050, 0.006), Vector3(0.053, 0.020, 0.0), Vector3(0.050, -0.014, 0.004)]
const HINGE: Array[Vector3] = [Vector3(-0.862, -0.507, 0), Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, 1, 0)]
const CUFF := Vector3(0.0435, -0.0345, 0.124)
const WRIST_SCREEN := Vector2(0.0455, 0.0607)
const ELBOW := Vector3(-0.060, -0.290, 0.470)

var skin_mats: Array[ShaderMaterial] = []     # right, left
var suit: ShaderMaterial
var meshes: Array[GeometryInstance3D] = []
var hands: Array[Node3D] = []
var sleeves: Array[Node3D] = []
var wrist: MeshInstance3D            # the wrist computer (its screen faces +y)
var wrist_glass: MeshInstance3D
var _shell: CockpitShell
var _press: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # where the elbows rest, in the deck's space
var _rest := Vector3.FORWARD


static func grip_place() -> Transform3D:
	var y := (GRIP_TOP - GRIP_LOW).normalized()
	var x := y.cross(Vector3(0, 0, 1)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (GRIP_LOW + GRIP_TOP) * 0.5)


## Skin and suit of a pilot, from the same table as the pilot model.
func setup(pilot: Dictionary) -> void:
	var lk: Dictionary = pilot.get("look", PilotModel.LOOKS.get(String(pilot.get("id", "")), PilotModel.LOOKS.zib))
	for k in 2:
		skin_mats.append(skin_material(pilot, lk))
	suit = ShaderMaterial.new()
	CockpitShell.surface(suit, "suit")
	suit.set_shader_parameter("relief", load("res://assets/cockpit/sleeve.png"))
	suit.set_shader_parameter("cloth", AlienHead.suit_colour(lk.suit))
	suit.set_shader_parameter("trim", lk.trim)
	var src: Node3D = (load(SCENE_LITE if CockpitShell.coarse() else SCENE) as PackedScene).instantiate()
	for k in 2:
		var hand := Node3D.new()
		hand.name = "Hand" + ["Right", "Left"][k]
		add_child(hand)
		hands.append(hand)
		_put(src.get_node("Hand"), skin_mats[k], hand)
		var sl := Node3D.new()
		sl.name = "Arm" + ["Right", "Left"][k]
		sl.position = CUFF
		hand.add_child(sl)
		var m := _put(src.get_node("Sleeve"), suit, sl)
		m.position = -CUFF
		sleeves.append(sl)
	src.free()


func _put(from: MeshInstance3D, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = from.mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 0
	parent.add_child(mi)
	meshes.append(mi)
	return mi


static func skin_material(pilot: Dictionary, lk: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	CockpitShell.surface(m, "skin")
	m.set_shader_parameter("relief", load("res://assets/cockpit/hand.png"))
	m.set_shader_parameter("knuckle", KNUCKLE)
	m.set_shader_parameter("hinge", HINGE)
	var sk := AlienHead.skin_params(pilot, lk)
	for k: String in sk:
		m.set_shader_parameter(k, sk[k])
	m.set_shader_parameter("mottle", minf(float(sk.get("mottle", 0.38)), 0.45))
	m.set_shader_parameter("nail_c", (sk.skin2 as Color).lerp(Color(0.05, 0.045, 0.04), 0.65))
	if bool(lk.get("robot", false)):
		m.set_shader_parameter("bump", 0.35)
	return m


## Put the hands on a yoke's grips. shell: whose sun lights them.
func hold(yoke: Node3D, shell: CockpitShell) -> void:
	yoke.add_child(self)
	_shell = shell
	# The cuffs and the wrist computer come with the deck's model.
	var along := (ELBOW - CUFF).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var top := side.cross(along)
	for k in 2:
		var c: MeshInstance3D = shell.nodes["Cuff"]
		if k == 0:
			shell.remove_child(c)
		else:
			c = c.duplicate()
			shell.meshes.append(c)
		c.visible = true
		c.transform = Transform3D(Basis(side, along, side.cross(along)), Vector3.ZERO)
		sleeves[k].add_child(c)
	var pad: MeshInstance3D = shell.nodes["Pad"]
	shell.remove_child(pad)
	pad.visible = true
	# On top of the left arm, a little towards the eye; its +y out of the arm.
	var out := (top * 0.94 - side * 0.34).normalized()
	pad.transform = Transform3D(Basis(along.cross(out) * -1.0, out, along), along * 0.092 + out * 0.0415)
	sleeves[1].add_child(pad)
	wrist = pad
	var glass := MeshInstance3D.new()
	var face := PlaneMesh.new()
	face.size = WRIST_SCREEN
	glass.mesh = face
	glass.position = Vector3(0, 0.0134, -0.008)
	glass.layers = 0
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(glass)
	meshes.append(glass)
	wrist_glass = glass
	var at := grip_place()
	hands[0].transform = at
	hands[1].transform = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * at
	for m in skin_mats:
		shell.sunlit.append(m)
		m.set_shader_parameter("screen_c", shell.solid.get_shader_parameter("screen_c"))
	_rest = along
	plant(yoke.transform)
	shell.sunlit.append(suit)
	suit.set_shader_parameter("screen_c", shell.solid.get_shader_parameter("screen_c"))


## The elbows stay put while the yoke moves. rest: the yoke's resting place.
func plant(rest: Transform3D) -> void:
	for k in 2:
		_elbow[k] = rest * (transform * (hands[k].transform * ELBOW))


## Fingers and arms. press: how far each finger is down (thumb, trigger
## finger, third, fourth; 0..1) for the right and the left hand; jolt: a push
## on the arms in cabin units.
func animate(dt: float, right: Vector4, left: Vector4, jolt: Vector3, grip: float) -> void:
	var to_deck := (get_parent() as Node3D).transform * transform
	var want: Array[Vector4] = [right, left]
	for k in 2:
		# Down fast, up slower, and a tighter fist under stress.
		for f in 4:
			var goal := want[k][f] * (0.16 if f == 0 else 0.20) + grip * (0.0 if f == 0 else 0.035)
			_press[k][f] = lerpf(_press[k][f], goal, 1.0 - exp(-dt * (34.0 if goal > _press[k][f] else 13.0)))
		skin_mats[k].set_shader_parameter("press", _press[k])
		var h := to_deck * hands[k].transform
		var side := 1.0 if k == 0 else -1.0
		var e := h.affine_inverse() * (_elbow[k] + jolt + Vector3(side * absf(jolt.y) * 0.4, 0, 0))
		sleeves[k].basis = Basis(Quaternion(_rest, (e - CUFF).normalized()))


## For tests/part_view.gd: one hand on a plain grip.
func setup_view(id: String) -> void:
	setup(Catalog.pilot(id))
	hands[1].visible = false
	for m in meshes:
		m.layers = 1
	for m: ShaderMaterial in [skin_mats[0], suit]:
		m.set_shader_parameter("to_cabin", Transform3D(Basis.IDENTITY, Vector3(0, 0.6, -0.3)))
		m.set_shader_parameter("sun_in", Vector3(0.3, 0.7, 0.6).normalized())
		m.set_shader_parameter("sun_detail", 0.0)
	var g := CylinderMesh.new()
	g.top_radius = 0.0255
	g.bottom_radius = 0.0255
	g.height = 0.175
	var mi := MeshInstance3D.new()
	mi.mesh = g
	mi.scale = Vector3(1, 1, 1.2)
	mi.material_override = CockpitDash._mat(Color(0.05, 0.05, 0.06), 0.6)
	add_child(mi)

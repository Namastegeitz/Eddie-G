class_name AlienHead
extends Node3D
## A pilot as a realistic alien, from the shoulders up: sculpted head
## (tools/sculpt/make_heads.py), wet eyes that look about, eyelids, a jaw
## and mouth that move, suit and seat. Same moods as PilotModel, which stays
## the pilot everywhere else. Used by the cockpit's pilot camera.
## Head space: the skull is about 1 across; the face looks along -z.

const DIR := "res://assets/pilots/"
const NECK := Vector3(0, -0.95, 0.22)
## mood -> jaw, smile, stretch, brow, knit, upper lid shut, lower lid up, pupil
const POSE := {
	PilotModel.Mood.NEUTRAL: [0.0, 0.22, 0.0, 0.0, 0.0, 0.10, 0.0, 0.42],
	PilotModel.Mood.FOCUS: [0.0, -0.12, 0.1, -0.55, 0.75, 0.34, 0.25, 0.34],
	PilotModel.Mood.GRIN: [0.42, 1.0, 0.55, 0.25, 0.0, 0.18, 0.38, 0.46],
	PilotModel.Mood.DIZZY: [0.45, -0.25, 0.0, 0.5, -0.5, 0.36, 0.1, 0.60],
	PilotModel.Mood.CHEER: [0.95, 0.95, 0.45, 0.85, 0.0, 0.02, 0.28, 0.50],
	PilotModel.Mood.SAD: [0.04, -0.95, 0.0, 0.1, -0.95, 0.36, 0.05, 0.50],
	PilotModel.Mood.SHOCK: [0.85, -0.35, -0.4, 1.0, -0.35, -0.10, -0.05, 0.24],
	PilotModel.Mood.GRIMACE: [0.24, -0.30, 1.0, -0.75, 0.85, 0.52, 0.55, 0.28],
}
## Lips, horns, markings; how much they glow; light threads in the eyes.
const SECOND := {
	"zib": [Color(0.13, 0.27, 0.10), 0.0], "nova": [Color(0.10, 0.24, 0.42), 0.0], "gloop": [Color(0.24, 0.08, 0.38), 0.0],
	"krell": [Color(0.32, 0.09, 0.05), 0.0], "vexa": [Color(0.50, 0.06, 0.24), 0.0], "bleep": [Color(0.02, 0.022, 0.026), 0.0],
	"zorba": [Color(0.52, 0.20, 0.10), 0.0], "comet": [Color(0.055, 0.04, 0.035), 0.0], "imp": [Color(0.075, 0.035, 0.03), 0.0],
	"moth": [Color(0.33, 0.24, 0.15), 0.0], "seer": [Color(0.32, 0.75, 0.95), 0.5], "squid": [Color(0.12, 0.55, 0.48), 0.25],
	"jelly": [Color(0.85, 0.40, 0.75), 0.25], "wraith": [Color(0.13, 0.15, 0.24), 0.0], "troll": [Color(0.20, 0.22, 0.09), 0.0],
	"hive": [Color(0.42, 0.26, 0.06), 0.0],
}

static var _info := {}

var mood := 0
var drift := 0.0
## 0..1: the pilot is talking on the radio.
var talk := 0.0
## Push on the body in g: x sideways, y up and down, z back into the seat.
var push := Vector3.ZERO
var face: ShaderMaterial
var suit: ShaderMaterial
var head: Node3D
var body: Node3D
var _teeth: ShaderMaterial
var _eyes: Array[ShaderMaterial] = []
var _lids: Array[ShaderMaterial] = []
var _open := 0.62
var _robot := false
var _p := PackedFloat32Array([0, 0.2, 0, 0, 0, 0.1, 0, 0.42])
var _t := 0.0
var _blink := 0.0
var _next_blink := 1.6
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_t := 0.6
var _lean := Vector3.ZERO
var _flush := 0.0
var _rng := RandomNumberGenerator.new()


static func has(id: String) -> bool:
	return ResourceLoader.exists(DIR + id + ".glb")


static func info(id: String) -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string("res://content/heads.json"))
	return _info.get(id, {})


## Skin of a pilot, shared by the face and the hands on the yoke.
static func skin_params(pilot: Dictionary, lk: Dictionary) -> Dictionary:
	var c: Color = pilot.color
	var kind := String(lk.get("head", "round"))
	var glow := float(lk.get("skin_glow", 0.0))
	# Real skin is never as pure as a cartoon's: greyer, darker, uneven.
	var base := c.lerp(Color(0.60, 0.52, 0.45), 0.34) * 0.88
	base.a = 1.0
	var deep := Color.from_hsv(fposmod(c.h + 0.035, 1.0), minf(c.s * 0.8 + 0.05, 1.0), c.v * 0.46)
	var out := {"skin": base, "skin2": deep, "under": Color(0.95, 0.42, 0.24).lerp(c, 0.45), "glow": glow * 0.30}
	if bool(lk.get("robot", false)):
		out.merge({"skin": Color(0.52, 0.54, 0.58), "skin2": Color(0.24, 0.25, 0.28), "metal": 0.95, "soft": 0.0, "rough": 0.36, "wet": 0.0, "mottle": 0.55}, true)
	elif bool(lk.get("slime", false)):
		out.merge({"rough": 0.22, "wet": 1.3}, true)
	elif kind == "gem":
		out.merge({"soft": 0.5, "rough": 0.10, "wet": 1.0, "mottle": 0.55}, true)
	elif kind == "insect":
		out.merge({"soft": 0.25, "rough": 0.26, "wet": 0.6}, true)
	elif kind == "dog" or String(lk.get("acc", "")) == "moth":
		out.merge({"rough": 0.78, "wet": 0.0, "mottle": 0.45}, true)
	if bool(lk.get("spots", false)):
		out.merge({"spots": 0.8, "spot_c": lk.get("spot_color", deep), "spot_glow": float(lk.get("spot_glow", 0.0)) * 0.5}, true)
	return out


func build(pilot: Dictionary) -> void:
	var id := String(pilot.get("id", "zib"))
	if not has(id):
		id = "zib"
	_rng.seed = hash(id)
	var lk: Dictionary = pilot.get("look", PilotModel.LOOKS.get(id, PilotModel.LOOKS.zib))
	var inf := info(id)
	_robot = bool(inf.get("robot", false))
	_open = float(inf.get("open", 0.62))
	var sk := skin_params(pilot, lk)
	face = ShaderMaterial.new()
	face.shader = preload("res://shaders/alien_face.gdshader")
	face.set_shader_parameter("relief", load(DIR + id + ".png"))
	for k: String in sk:
		face.set_shader_parameter(k, sk[k])
	var sec: Array = SECOND.get(id, SECOND.zib)
	face.set_shader_parameter("second", sec[0])
	face.set_shader_parameter("second_glow", sec[1])
	# Suit and seat.
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	suit = ShaderMaterial.new()
	suit.shader = preload("res://shaders/driver_suit.gdshader")
	suit.set_shader_parameter("relief", load(DIR + "bust.png"))
	suit.set_shader_parameter("cloth", suit_colour(lk.suit))
	suit.set_shader_parameter("trim", lk.trim)
	suit.set_shader_parameter("sun_in", Vector3.UP)
	suit.set_shader_parameter("sun_detail", 0.0)
	suit.set_shader_parameter("to_cabin", Transform3D(Basis.IDENTITY, Vector3(0, 60, 0)))
	suit.set_shader_parameter("screen_e", 0.3)
	var b: Node3D = (load(DIR + "bust.glb") as PackedScene).instantiate()
	_put(b.get_node("Bust"), suit, body)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.045, 0.043, 0.05)
	leather.roughness = 0.5
	_put(b.get_node("Seat"), leather, self)
	b.free()
	head = Node3D.new()
	head.name = "Head"
	head.position = NECK
	add_child(head)
	var src: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	_put(src.get_node("Head"), face, head).position = -NECK
	if src.has_node("Gear"):
		var gear := ShaderMaterial.new()
		gear.shader = preload("res://shaders/pilot_gear.gdshader")
		gear.set_shader_parameter("trim", lk.trim)
		gear.set_shader_parameter("weave", load("res://assets/cockpit/leather.png"))
		_put(src.get_node("Gear"), gear, head).position = -NECK
	src.free()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 28
	ball.rings = 16
	var iris_c: Color = lk.iris
	for e: Dictionary in inf.get("eyes", []):
		var at := Vector3(e.at[0], e.at[1], e.at[2])
		var r := float(e.r)
		var turn := Basis(Vector3.UP, float(e.yaw)) * Basis(Vector3.BACK, deg_to_rad(float(e.slant)))
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/alien_eye.gdshader")
		var pale: Color = lk.get("sclera", Color(0.95, 0.93, 0.90))
		m.set_shader_parameter("iris", iris_c)
		m.set_shader_parameter("white", pale * Color(0.86, 0.83, 0.80))
		m.set_shader_parameter("glow", float(lk.get("iris_glow", 0.12)) * 0.75)
		m.set_shader_parameter("vein", Color(0.62, 0.16, 0.12).lerp(pilot.color, 0.3))
		m.set_shader_parameter("seed", float(_eyes.size()) * 3.7 + float(_rng.seed % 97))
		m.set_shader_parameter("iris_size", 0.62 if not _robot else 0.80)
		m.set_shader_parameter("slit", 1.0 if id in ["imp", "krell", "troll"] else 0.0)
		m.set_shader_parameter("kind", 1.0 if id == "hive" else 0.0)
		if _robot:
			m.set_shader_parameter("white", Color(0.012, 0.014, 0.018))
			m.set_shader_parameter("vein", Color(0.012, 0.014, 0.018))
			m.set_shader_parameter("glow", 1.6)
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = m
		mi.transform = Transform3D(turn * Basis.from_scale(Vector3.ONE * r), at - NECK)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(mi)
		_eyes.append(m)
		if id == "hive":
			continue
		var l := ShaderMaterial.new()
		l.shader = preload("res://shaders/alien_lid.gdshader")
		for k: String in ["skin", "skin2", "under", "rough", "wet", "metal", "soft"]:
			if sk.has(k):
				l.set_shader_parameter(k, sk[k])
		if _robot:
			l.set_shader_parameter("skin", Color(0.10, 0.10, 0.12))
			l.set_shader_parameter("skin2", Color(0.05, 0.05, 0.06))
		l.set_shader_parameter("lash", 1.0 if bool(lk.get("lashes", false)) else 0.0)
		l.set_meta("side", signf(at.x) if absf(at.x) > 0.05 else 0.0)
		var li := MeshInstance3D.new()
		li.mesh = ball
		li.material_override = l
		li.transform = Transform3D(turn * Basis.from_scale(Vector3.ONE * r * 1.045), at - NECK)
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(li)
		_lids.append(l)
	if not _robot:
		_teeth = ShaderMaterial.new()
		_teeth.shader = preload("res://shaders/alien_teeth.gdshader")
		var mo: Array = inf.mouth
		var w := float(mo[2])
		face.set_shader_parameter("mouth", Vector3(mo[0], mo[1], mo[2]))
		face.set_shader_parameter("snout", 1.0 if bool(inf.get("snout", false)) else 0.0)
		_teeth.set_shader_parameter("at", Vector3(0, float(mo[0]), float(mo[1]) + (0.11 if not bool(inf.get("snout", false)) else -0.16)))
		_teeth.set_shader_parameter("scale", Vector3(w * (0.80 if not bool(inf.get("snout", false)) else 0.55), minf(w, 0.3) * 0.50, w * 0.8))
		if bool(lk.get("slime", false)):
			_teeth.set_shader_parameter("gum", (sk.skin2 as Color).darkened(0.3))
		var ms: Node3D = (load(DIR + "mouth.glb") as PackedScene).instantiate()
		_put(ms.get_node("Mouth"), _teeth, head).position = -NECK
		ms.free()
	_apply()


static func suit_colour(c: Color) -> Color:
	return c.lerp(Color(0.5, 0.5, 0.52), 0.15) * Color(0.72, 0.72, 0.72)


func _put(from: MeshInstance3D, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = from.mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## steer -1..1 (looks into the turn), speed 0..1.5 (nerves: quicker eyes, a shaking head).
func animate(dt: float, p_mood: int, steer: float, speed: float) -> void:
	_t += dt
	if p_mood != mood:
		mood = p_mood
		_glance_t = 0.0
		if _next_blink > 0.4:
			_next_blink = 0.05           # people blink when their face changes
	var want: Array = POSE.get(mood, POSE[PilotModel.Mood.NEUTRAL])
	var quick := 1.0 - exp(-dt * (16.0 if mood in [PilotModel.Mood.SHOCK, PilotModel.Mood.GRIMACE] else 7.0))
	for k in 8:
		_p[k] = lerpf(_p[k], want[k], quick)
	_flush = lerpf(_flush, 1.0 if mood in [PilotModel.Mood.CHEER, PilotModel.Mood.GRIMACE, PilotModel.Mood.SHOCK] else 0.2 * speed, 1.0 - exp(-1.5 * dt))
	# Blinks.
	_next_blink -= dt
	if _next_blink <= 0.0:
		_blink = 1.0
		_next_blink = _rng.randf_range(1.6, 4.8) if _rng.randf() > 0.2 else 0.28
	_blink = maxf(0.0, _blink - dt * 6.5)
	# Eyes: into the turn, then little jumps from thing to thing.
	_glance_t -= dt
	if _glance_t <= 0.0:
		_glance_t = _rng.randf_range(0.35, 1.7) / (1.0 + speed * 0.5)
		_glance = Vector2(_rng.randf_range(-0.22, 0.22), _rng.randf_range(-0.10, 0.12)) if _rng.randf() < 0.75 else Vector2(_rng.randf_range(-0.1, 0.5), -0.30)
	var aim := Vector2(steer * 0.42 + drift * 0.18, 0.0) + _glance
	if mood == PilotModel.Mood.DIZZY:
		aim = Vector2(cos(_t * 7.0), sin(_t * 7.0)) * 0.42
	_look = _look.lerp(aim, 1.0 - exp(-26.0 * dt))
	# Head and shoulders: turn with the steering, thrown by the push, breathing.
	var to := Vector3(-0.05 - push.z * 0.05 + 0.04 * _look.y, -steer * 0.26 - _look.x * 0.22, steer * 0.10 + drift * 0.14 + push.x * 0.10)
	_lean = _lean.lerp(to, 1.0 - exp(-6.5 * dt))
	var buzz := speed * speed * 0.0035
	head.rotation = _lean + Vector3(sin(_t * 41.0), sin(_t * 37.0 + 1.0), sin(_t * 33.0 + 2.0)) * buzz + Vector3(0.012 * sin(_t * 1.3), 0.02 * sin(_t * 0.61), 0.0)
	head.position = NECK + Vector3(_lean.z * -0.25, -absf(push.y) * 0.02, push.z * 0.05)
	body.rotation.z = _lean.z * 0.35
	body.scale = Vector3.ONE * (1.0 + 0.006 * sin(_t * (1.7 + speed)))
	_apply()


func _apply() -> void:
	var say := talk * (0.5 + 0.5 * sin(_t * 23.0)) * (0.6 + 0.4 * sin(_t * 7.3 + 1.0))
	var jaw := clampf(_p[0] + say * 0.42, 0.0, 1.0)
	for m: ShaderMaterial in ([face, _teeth] if _teeth else [face]):
		m.set_shader_parameter("jaw", jaw)
		m.set_shader_parameter("smile", _p[1])
		m.set_shader_parameter("stretch", _p[2] - say * 0.3)
		m.set_shader_parameter("brow", _p[3] + _look.y * 0.4)
		m.set_shader_parameter("knit", _p[4])
	face.set_shader_parameter("flush", _flush)
	var shut := sin(minf(_blink, 1.0) * PI) if _blink < 1.0 else 0.0
	var top := lerpf(_open * (1.08 - _p[5] * 0.95) + _look.y * 0.25, -0.16, shut)
	var low := lerpf(-_open * 0.86 * (1.0 - _p[6] * 0.55) + _look.y * 0.12, -0.16, shut * 0.9)
	for m in _eyes:
		m.set_shader_parameter("look", _look)
		m.set_shader_parameter("pupil", _p[7])
		m.set_shader_parameter("lid_top", minf(top, _open * 0.95))
		m.set_shader_parameter("lid_low", maxf(low, -_open * 0.82))
	for l in _lids:
		l.set_shader_parameter("top", top)
		l.set_shader_parameter("low", low)
		l.set_shader_parameter("tilt", _p[4] * 0.22 * float(l.get_meta("side")))

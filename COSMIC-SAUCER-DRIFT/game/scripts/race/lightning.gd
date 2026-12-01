class_name Lightning
extends Node3D
## Lightning on worlds with a big planet close in the sky (themes with
## "lightning": true): one strike a minute of race time, the first about 20 s
## after GO. It hits the ground beside the road ahead of the racer the main
## camera follows: a jagged, branching bolt, a flash over the whole track that
## flickers like real lightning (the return stroke and two re-strikes), a jolt
## of the camera when it lands close, and thunder that arrives later and
## quieter the further away it is. Looks and sound only: it never touches a
## racer. Settings > Reduce motion keeps the flash gentle.

const PERIOD := 60.0
const FIRST := 20.0
const LIFE := 0.7

var race: Race
var strikes := 0                 # how many so far (tests)
var last_ground := Vector3.ZERO  # where the last one hit (tests)
var _next := FIRST
var _bolt: MeshInstance3D = null
var _light: OmniLight3D
var _age := -1.0
var _rng := RandomNumberGenerator.new()
var _base_ambient := 0.75
var _thunder_in := -1.0
var _thunder_db := 0.0
static var _core_mat: StandardMaterial3D = null
static var _halo_mat: StandardMaterial3D = null


static func wanted(theme: Dictionary) -> bool:
	return bool(theme.get("lightning", false))


## The bolt's two materials: a white-hot core and a blue-violet halo, both
## added on top of the scene and never hidden by fog.
static func core_material() -> StandardMaterial3D:
	if _core_mat == null:
		_core_mat = _make_mat(Color(1.0, 1.0, 1.0), 3.0)
	return _core_mat


static func halo_material() -> StandardMaterial3D:
	if _halo_mat == null:
		_halo_mat = _make_mat(Color(0.55, 0.6, 1.0), 0.55)
	return _halo_mat


static func _make_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.disable_receive_shadows = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy, 1.0)
	return m


func setup(r: Race) -> void:
	race = r
	name = "Lightning"
	_rng.randomize()
	_light = OmniLight3D.new()
	_light.light_color = Color(0.78, 0.84, 1.0)
	_light.omni_range = 280.0
	_light.omni_attenuation = 0.8
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	if race._env:
		_base_ambient = race._env.ambient_light_energy


func _process(dt: float) -> void:
	if race == null:
		return
	if race.racing and not race.done and race.time >= _next:
		_next += PERIOD
		strike()
	if _age >= 0.0:
		_age += dt
		var k := flicker(_age)
		var amp := 0.3 if Save.setting("reduce_motion") else 1.0
		_light.light_energy = 16.0 * k * amp
		if race._env:
			race._env.ambient_light_energy = _base_ambient + 1.5 * k * amp
		if _bolt:
			_bolt.visible = k > 0.05
		if _age > LIFE:
			_age = -1.0
			_light.light_energy = 0.0
			_light.visible = false
			if race._env:
				race._env.ambient_light_energy = _base_ambient
			if _bolt:
				_bolt.queue_free()
				_bolt = null
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in < 0.0:
			Audio.play("thunder", _thunder_db)


## Brightness over the strike's life: the return stroke, a dim gap, two
## re-strikes, then the glow dies away.
static func flicker(t: float) -> float:
	if t < 0.06:
		return 1.0
	if t < 0.11:
		return 0.2
	if t < 0.17:
		return 0.85
	if t < 0.23:
		return 0.15
	if t < 0.3:
		return 0.65
	return 0.65 * exp(-(t - 0.3) * 9.0)


## One strike now, beside the road ahead of the watched racer.
func strike() -> void:
	var path := race.td.main
	var watcher: Racer = race.racers[0]
	if not race.cams.is_empty() and race.cams[0].target:
		watcher = race.cams[0].target
	var s := fposmod(watcher.race_dist + _rng.randf_range(70.0, 140.0), path.length)
	var i := path.index_at(s)
	var hw := race.td.width * 0.5
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var up := path.upv[i]
	var ground := path.pts[i] + path.rgt[i] * side * (hw + _rng.randf_range(16.0, 40.0)) - up * 2.0
	var top := ground + up * _rng.randf_range(130.0, 180.0) + path.rgt[i] * side * _rng.randf_range(-35.0, 35.0) \
		+ path.tan[i] * _rng.randf_range(-25.0, 25.0)
	if _bolt:
		_bolt.queue_free()
	_bolt = MeshInstance3D.new()
	_bolt.mesh = bolt_mesh(top, ground, _rng)
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bolt)
	_light.global_position = ground + up * 25.0
	_light.visible = true
	_age = 0.0
	strikes += 1
	last_ground = ground
	var d := 200.0
	if not race.cams.is_empty():
		d = race.cams[0].global_position.distance_to(ground)
		for c in race.cams:
			if c.global_position.distance_to(ground) < 130.0:
				c.add_shake(0.14)
	# sound is slower than light: a beat later and quieter when far away
	_thunder_in = clampf(d / 340.0 * 0.6, 0.12, 1.6)
	_thunder_db = clampf(-1.0 - d / 25.0, -16.0, -1.0)


## A jagged bolt from top to ground with forking branches, as two crossed
## ribbons per segment so it reads from any side: a thin white core (surface
## 0) and a wide soft halo (surface 1).
static func bolt_mesh(top: Vector3, ground: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	var main := _jagged(top, ground, 6, rng)
	var chains: Array = [[main, 0.9]]
	var n_branch := rng.randi_range(3, 5)
	for b in n_branch:
		var at := rng.randi_range(4, int(main.size() * 0.7))
		var start: Vector3 = main[at]
		var rest := (ground - start)
		var away := Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)).normalized()
		var end := start + rest * rng.randf_range(0.3, 0.55) + away * rest.length() * rng.randf_range(0.2, 0.45)
		chains.append([_jagged(start, end, 4, rng), 0.45])
	var am := ArrayMesh.new()
	for layer in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ch: Array in chains:
			var pts: PackedVector3Array = ch[0]
			var w: float = ch[1] * (1.0 if layer == 0 else 6.0)
			var col := Color(1, 1, 1, 1.0) if layer == 0 else Color(1, 1, 1, 0.35)
			for k in pts.size() - 1:
				_ribbon(st, pts[k], pts[k + 1], w * (1.0 - 0.4 * float(k) / pts.size()), col)
		st.set_material(core_material() if layer == 0 else halo_material())
		st.commit(am)
	return am


## Midpoint displacement: each pass splits every segment and nudges the new
## point sideways by a share of the segment's length.
static func _jagged(a: Vector3, b: Vector3, passes: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var amount := 0.22
	for p in passes:
		var out := PackedVector3Array()
		for k in pts.size() - 1:
			var p0 := pts[k]
			var p1 := pts[k + 1]
			var seg := p1 - p0
			var mid := (p0 + p1) * 0.5
			var side := seg.cross(Vector3.UP if absf(seg.normalized().y) < 0.95 else Vector3.RIGHT).normalized()
			var side2 := seg.cross(side).normalized()
			mid += (side * rng.randf_range(-1, 1) + side2 * rng.randf_range(-1, 1)) * seg.length() * amount
			out.append(p0)
			out.append(mid)
		out.append(pts[pts.size() - 1])
		pts = out
		amount *= 0.62
	return pts


static func _ribbon(st: SurfaceTool, p0: Vector3, p1: Vector3, w: float, col: Color) -> void:
	var d := (p1 - p0).normalized()
	var a := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
	var b := d.cross(a).normalized() * w * 0.5
	for off: Vector3 in [a, b]:
		st.set_color(col)
		st.add_vertex(p0 - off)
		st.set_color(col)
		st.add_vertex(p0 + off)
		st.set_color(col)
		st.add_vertex(p1 + off)
		st.set_color(col)
		st.add_vertex(p0 - off)
		st.set_color(col)
		st.add_vertex(p1 + off)
		st.set_color(col)
		st.add_vertex(p1 - off)

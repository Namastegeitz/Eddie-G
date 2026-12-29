class_name RisingWords
extends Node3D
## The front screen's ground and the words that come up out of it (27 Dec
## 2026): a slab of moon rock round the hangar pad, and 3D letters that break
## through it one after another, throwing up stones and dust, until they spell
## the player's own words (setting "title_words") or a built-in question.
## MenuStage owns it; the text bar is in main_menu.gd.

const GROUND_Y := -1.5            # MenuStage units; the pad's top is at -1.2
const MAX_CHARS := 40
const ROW_GAP := 0.98             # row height (of the letter size)
const MAX_EM := 1.15              # biggest letters (short words)
const ARC_R := 4.75               # the words stand round the front of the pad
const RISE := 0.75                # seconds a letter takes to come up
const STEP := 0.075               # seconds between letters
const SINK := 0.35
const DEPTH := 0.24               # letter thickness (of its height)
const QUESTIONS := ["Ready to drift?", "Who rules the cosmos?", "How fast can you fly?", "Got what it takes?",
	"Where to, pilot?", "Feeling lucky, Earthling?", "Who's next?", "Can you beat your best?"]

static var _fonts := {}
static var _meshes := {}          # style + letter -> TextMesh

var words := ""                   # what is standing (or coming up) now
var style := "hand"
var letters: Array[Dictionary] = []   # {node, at, size, delay, roll, t, up}
var _span := 6.0
var _tall := 1.5
var _facing := 0.0
var _state := "idle"              # idle | wait | rise | stand | sink
var _t := 0.0
var _wait := 0.0
var _next := {}                   # what to raise once the old words are down
var _mat: ShaderMaterial
var _glow: OmniLight3D = null     # firelight on the rock while they break through (not on Low)
var _heat := 0.0
var _sweep := -9.0
var _calm := false
var _rng := RandomNumberGenerator.new()
var _stones: MultiMesh
var _stone: Array[Dictionary] = []
var _stone_i := 0
var _puffs: MultiMesh
var _puff: Array[Dictionary] = []
var _puff_i := 0
var _moving := false              # stones or dust still in the air


## Block letters use DejaVu Sans Bold, not UiKit.bold(): that one is thickened
## in code, its outlines cross, and letters like "p" then get no front face.
static func font(p_style: String) -> Font:
	if not _fonts.has(p_style):
		var f: Font = load("res://assets/fonts/DejaVuSans-Bold.ttf")
		if p_style == "hand":
			var hand := FontVariation.new()
			hand.base_font = load("res://assets/fonts/PermanentMarker-Regular.ttf")
			hand.fallbacks = [f]
			f = hand
		_fonts[p_style] = f
	return _fonts[p_style]


## What the letters can spell: one line of printable characters the font
## has, single spaces, at most MAX_CHARS.
static func clean(text: String) -> String:
	var f := font("hand")
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c == 9 or c == 10 or c == 13 or c == 0xA0:
			c = 32
		if c < 32 or c == 127:
			continue
		if c == 32:
			if out != "" and not out.ends_with(" "):
				out += " "
		elif f.has_char(c):
			out += String.chr(c)
		if out.length() >= MAX_CHARS:
			break
	return out.strip_edges()


static func question(not_this := "") -> String:
	var q := String(QUESTIONS[randi() % QUESTIONS.size()])
	while q == not_this:
		q = String(QUESTIONS[randi() % QUESTIONS.size()])
	return q


## The text on n rows of about the same length, split at spaces (a long word
## is cut if there is no space to split at).
static func split(text: String, n: int) -> PackedStringArray:
	var rows := PackedStringArray()
	var rest := text
	for k in n:
		var left := n - k
		if left == 1 or rest == "":
			break
		var want := float(rest.length()) / float(left)
		var best := -1
		for i in rest.length():
			if rest[i] == " " and (best < 0 or absf(float(i) - want) < absf(float(best) - want)):
				best = i
		if best > 0 and absf(float(best) - want) < maxf(3.0, want * 0.7):
			rows.append(rest.substr(0, best))
			rest = rest.substr(best + 1)
		else:
			rows.append(rest.substr(0, ceili(want)))
			rest = rest.substr(ceili(want)).strip_edges()
	if rest != "":
		rows.append(rest)
	return rows


## Rows and letter size that fill the space best: {"rows", "em"}. More rows
## only when they make the letters clearly bigger.
static func layout(text: String, p_style: String, span: float, tall: float) -> Dictionary:
	var f := font(p_style)
	var best := {"rows": PackedStringArray([text]), "em": 0.0}
	for n in range(1, 4):
		var rows := split(text, n)
		var widest := 0.01
		for r in rows:
			widest = maxf(widest, _width(f, r))
		var em := minf(minf(span / widest, tall / (float(rows.size()) * ROW_GAP)), MAX_EM)
		if em > float(best.em) * 1.12:
			best = {"rows": rows, "em": em}
	return best


func _ready() -> void:
	name = "RisingWords"
	_rng.seed = 27
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rising_word.gdshader")
	_mat.set_shader_parameter("ground_y", GROUND_Y)
	_build_ground()
	_build_debris()
	if int(Gfx.q().detail) > 0:
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.5, 0.35)
		_glow.omni_range = 4.5
		_glow.light_energy = 0.0
		add_child(_glow)


# ---------------------------------------------------------------- the words
## Bring these words up (after sinking the ones that stand there). place says
## how wide and high they may be and the direction (radians) they face:
## {"span", "tall", "facing"}.
func raise(text: String, p_style: String, place: Dictionary, wait := 0.0) -> void:
	_next = {"text": clean(text), "style": p_style, "place": place, "wait": wait}
	if letters.is_empty() or _state == "wait":
		_begin()
	elif _state != "sink":
		_state = "sink"
		_t = 0.0
		for l in letters:
			l.from = (l.node as Node3D).position.y


## Same words, new place (the phone was turned, the window resized): moved
## there at once, without a second show.
func refit(place: Dictionary) -> void:
	if words == "" or (is_equal_approx(float(place.span), _span) and is_equal_approx(float(place.facing), _facing) and is_equal_approx(float(place.tall), _tall)):
		return
	var showing := _state == "wait"
	_next = {"text": words, "style": style, "place": place, "wait": maxf(0.0, _wait - _t) if showing else 0.0}
	_begin()
	if not showing:
		finish()


## Everything up at once (tests, screenshots, refit).
func finish() -> void:
	if _state == "sink":
		_begin()
	for l in letters:
		l.t = RISE
		l.up = true
		_pose(l)
	_state = "stand"
	_heat = 0.0
	_push()


func standing() -> bool:
	return _state == "stand"


## The words that are up, read back from the letters themselves.
func spelled() -> String:
	var s := ""
	for l in letters:
		s += String(l.ch)
	return s


func clear() -> void:
	for l in letters:
		(l.node as Node3D).queue_free()
	letters.clear()
	words = ""
	_state = "idle"


func _begin() -> void:
	for l in letters:
		(l.node as Node3D).queue_free()
	letters.clear()
	_calm = bool(Save.setting("reduce_motion"))
	words = _next.text
	style = _next.style
	_span = _next.place.span
	_tall = _next.place.tall
	_facing = _next.place.facing
	_wait = _next.wait
	_state = "wait"
	_t = 0.0
	_heat = 0.0
	if words == "":
		_state = "idle"
		return
	var f := font(style)
	var lay := layout(words, style, _span, _tall)
	var rows: PackedStringArray = lay.rows
	var em: float = lay.em
	# Tails (g, y, comma) of the bottom row need room above the ground.
	var foot := 0.04
	if style != "hand":
		for ch: String in ["g", "j", "p", "q", "y", ",", ";", "Q", "(", ")"]:
			if rows[rows.size() - 1].contains(ch):
				foot = 0.24
	var n := 0
	for ri in rows.size():
		var row := rows[ri]
		var y := em * (foot + ROW_GAP * float(rows.size() - 1 - ri))
		var x := -_width(f, row) * em * 0.5
		for i in row.length():
			var ch := row[i]
			var adv := _width(f, ch) * em
			if ch != " ":
				_add(ch, f, x + adv * 0.5, y, em, STEP * float(n))
				n += 1
			x += adv
	_mat.set_shader_parameter("tall", em * (0.85 + ROW_GAP * float(rows.size() - 1)))
	_push()


static func _width(f: Font, s: String) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0


func _add(ch: String, f: Font, x: float, y: float, em: float, delay: float) -> void:
	var key := style + ch
	if not _meshes.has(key):
		var tm := TextMesh.new()
		tm.text = ch
		tm.font = f
		tm.font_size = 64
		tm.pixel_size = 1.0 / 64.0
		tm.depth = DEPTH
		tm.curve_step = 2.0
		tm.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_meshes[key] = tm
	var m := MeshInstance3D.new()
	m.mesh = _meshes[key]
	m.material_override = _mat
	m.scale = Vector3.ONE * em
	# x runs along the arc round the pad.
	var a := _facing + x / ARC_R
	add_child(m)
	var l := {"ch": ch, "node": m, "em": em, "delay": delay, "t": -delay, "up": false, "from": 0.0,
		"at": Vector3(sin(a) * ARC_R, GROUND_Y + y - f.get_descent(64) / 64.0 * em, cos(a) * ARC_R),
		"yaw": lerp_angle(_facing, a, 0.75), "low": y + em * 1.25,
		"roll": _rng.randf_range(-0.28, 0.28), "tilt": _rng.randf_range(-0.2, 0.2)}
	letters.append(l)
	_pose(l)


## Where a letter is for its time t: under the ground, then up with a small
## overshoot, shaking itself straight.
func _pose(l: Dictionary) -> void:
	var m: MeshInstance3D = l.node
	var k := clampf(float(l.t) / RISE, 0.0, 1.0)
	m.visible = k > 0.0
	if _calm:
		var e := smoothstep(0.0, 1.0, k)
		m.position = l.at - Vector3(0, float(l.low) * (1.0 - e), 0)
		m.rotation = Vector3(0, l.yaw, 0)
		return
	var q := k - 1.0
	var back := 1.0 + 2.4 * q * q * q + 1.4 * q * q     # ease-out with an overshoot
	var left := 1.0 - k
	var shake := sin(float(l.t) * 70.0 + float(l.delay) * 50.0) * 0.035 * left * float(l.em)
	m.position = l.at + Vector3(shake, -float(l.low) * (1.0 - back), 0)
	m.rotation = Vector3(float(l.tilt) * left, l.yaw, float(l.roll) * left * left)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	dt = minf(dt, 0.1)
	_t += dt
	match _state:
		"wait":
			if _t >= _wait:
				_state = "rise" if not letters.is_empty() else "stand"
				_t = 0.0
				if _state == "rise" and not _calm:
					Audio.play("ground_rumble", -9.0)
		"rise":
			_heat = move_toward(_heat, 1.0, dt * 4.0)
			var all := true
			for l in letters:
				var was: float = l.t
				if was >= RISE:
					continue
				l.t = was + dt
				_pose(l)
				if was <= 0.0 and float(l.t) > 0.0 and not _calm:
					_burst(l, 7, 1.0)
				if float(l.t) >= RISE:
					l.up = true
					Audio.play("letter_thud", -15.0 if not _calm else -22.0, _rng.randf_range(0.85, 1.2))
				else:
					all = false
			if all:
				_state = "stand"
				_t = 0.0
				_sweep = -5.0
		"sink":
			_heat = 0.6
			for l in letters:
				(l.node as Node3D).position.y = lerpf(float(l.from), float(l.at.y) - float(l.low), smoothstep(0.0, 1.0, _t / SINK))
			if _t >= SINK:
				_begin()
		"stand":
			_heat = move_toward(_heat, 0.12, dt * 0.6)
			# a glint runs across every six seconds
			_sweep = -5.0 + fmod(_t, 6.0) * 7.0
	_push()
	if _moving:
		_fly(dt)


func _push() -> void:
	_mat.set_shader_parameter("heat", _heat)
	if _glow:
		_glow.light_energy = _heat * 2.6
		_glow.position = Vector3(sin(_facing) * (ARC_R + 0.8), GROUND_Y + 0.7, cos(_facing) * (ARC_R + 0.8))
	_mat.set_shader_parameter("sweep", _sweep if _state == "stand" and not _calm else -99.0)


# ---------------------------------------------------------------- stones and dust
func _build_debris() -> void:
	var share: float = clampf(float(Gfx.q().particles), 0.25, 1.0)
	_stones = MultiMesh.new()
	_stones.transform_format = MultiMesh.TRANSFORM_3D
	_stones.mesh = TrackDecor.rock_mesh()
	_stones.instance_count = int(220 * share)
	var si := MultiMeshInstance3D.new()
	si.name = "Stones"
	si.multimesh = _stones
	si.material_override = TrackDecor.rock_mat(Color(0.3, 0.25, 0.37), 0.3)
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(si)
	for i in _stones.instance_count:
		_stone.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "life": 0.0, "s": 0.0, "spin": Vector3.ZERO, "r": Vector3.ZERO})
		_stones.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	_puffs = MultiMesh.new()
	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.use_colors = true
	var qm := QuadMesh.new()
	var dot := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 32
	dot.height = 32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = dot
	m.disable_fog = true
	qm.material = m
	_puffs.mesh = qm
	_puffs.instance_count = int(80 * share)
	var pi := MultiMeshInstance3D.new()
	pi.name = "Dust"
	pi.multimesh = _puffs
	pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pi)
	for i in _puffs.instance_count:
		_puff.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "life": 0.0, "s": 0.0})
		_puffs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
		_puffs.set_instance_color(i, Color(0, 0, 0, 0))


## A letter breaks the ground: stones fly, dust puffs, a few stones stay.
func _burst(l: Dictionary, n: int, power: float) -> void:
	_moving = true
	var at := Vector3(l.at.x, GROUND_Y, l.at.z)
	var em: float = l.em
	for k in mini(n, _stone.size()):
		var s := _stone[_stone_i]
		_stone_i = (_stone_i + 1) % _stone.size()
		var a := _rng.randf() * TAU
		var out := Vector3(sin(a), 0, cos(a))
		s.p = at + out * _rng.randf_range(0.05, 0.3) * em
		s.v = (out * _rng.randf_range(0.4, 1.5) + Vector3.UP * _rng.randf_range(1.6, 3.6)) * power
		s.s = _rng.randf_range(0.035, 0.1) * lerpf(0.7, 1.2, em)
		s.life = 1.0
		s.r = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
		s.spin = Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-7, 7), _rng.randf_range(-7, 7))
	for k in 2:
		var p := _puff[_puff_i]
		_puff_i = (_puff_i + 1) % _puff.size()
		p.p = at + Vector3(_rng.randf_range(-0.2, 0.2), 0.05, _rng.randf_range(0.0, 0.25)) * em
		p.v = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.25, 0.6), _rng.randf_range(0.0, 0.3))
		p.s = _rng.randf_range(0.45, 0.8) * em
		p.life = 1.0


func _fly(dt: float) -> void:
	_moving = false
	for i in _stone.size():
		var s := _stone[i]
		if float(s.life) <= 0.0:
			continue
		_moving = true
		s.v += Vector3.DOWN * 7.5 * dt
		s.p += s.v * dt
		s.r += s.spin * dt
		var floor_y := GROUND_Y + float(s.s) * 0.3
		if s.p.y < floor_y and s.v.y < 0.0:
			s.p.y = floor_y
			if absf(s.v.y) < 0.9:
				s.life = 0.0       # lies where it fell
			s.v = Vector3(s.v.x * 0.45, -s.v.y * 0.32, s.v.z * 0.45)
			s.spin *= 0.4
		_stones.set_instance_transform(i, Transform3D(Basis.from_euler(s.r).scaled(Vector3.ONE * float(s.s)), s.p))
	for i in _puff.size():
		var p := _puff[i]
		if float(p.life) <= 0.0:
			continue
		_moving = true
		p.life = maxf(0.0, float(p.life) - dt * 0.85)
		p.p += p.v * dt
		p.v *= 1.0 - 1.2 * dt
		var k := 1.0 - float(p.life)
		_puffs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(p.s) * (0.6 + 1.6 * k)), p.p))
		_puffs.set_instance_color(i, Color(0.62, 0.5, 0.66, 0.42 * float(p.life) * smoothstep(0.0, 0.12, k)))


# ---------------------------------------------------------------- the ground
## A floating slab of moon rock with the pad set into it: bumpy on top, a
## ragged edge that breaks off into space, boulders near the rim.
func _build_ground() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.35
	var fine := Gfx.q().detail as int > 0
	var spokes := 72 if fine else 44
	var radii := [3.3, 3.9, 4.3, 4.8, 5.3, 5.9, 6.6, 7.4, 8.2]   # the pad covers the middle
	var edge := func(a: float) -> float:
		return 1.0 + 0.16 * noise.get_noise_2d(cos(a) * 6.0, sin(a) * 6.0 + 40.0)
	var pt := func(ri: int, si: int) -> Vector3:
		var a := float(si % spokes) / float(spokes) * TAU
		var r: float = radii[ri]
		var out := smoothstep(4.6, 8.2, r)
		r *= lerpf(1.0, edge.call(a), out)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		# Flat where the letters stand, rougher and higher towards the rim.
		var bump := noise.get_noise_2d(p.x * 1.7, p.z * 1.7) * (0.12 + 0.55 * out) + 0.5 * out * maxf(0.0, noise.get_noise_2d(p.x + 90.0, p.z))
		p.y = GROUND_Y + (bump if ri > 0 else -0.05) - 0.35 * smoothstep(7.2, 8.6, r)
		return p
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for v: Vector3 in [a, c, b, c, d, b]:
			st.add_vertex(v)
	for ri in radii.size() - 1:
		for si in spokes:
			quad.call(pt.call(ri, si), pt.call(ri + 1, si), pt.call(ri, si + 1), pt.call(ri + 1, si + 1))
	# The broken-off side, running in underneath.
	var last := radii.size() - 1
	var side := func(si: int, k: int) -> Vector3:
		var p: Vector3 = pt.call(last, si)
		var j := noise.get_noise_2d(float(si % spokes) * 2.1, float(k) * 9.0)
		var shrink := 1.0 - 0.13 * float(k) - 0.09 * j * float(k)
		return Vector3(p.x * shrink, p.y - 0.75 * float(k) * (1.0 + 0.5 * j), p.z * shrink)
	for k in 3:
		for si in spokes:
			quad.call(side.call(si, k), side.call(si, k + 1), side.call(si + 1, k), side.call(si + 1, k + 1))
	st.generate_normals()
	var g := MeshInstance3D.new()
	g.name = "Ground"
	g.mesh = st.commit()
	g.material_override = TrackDecor.rock_mat(Color(0.13, 0.1, 0.19), 0.25, Color(0.2, 0.16, 0.28))
	add_child(g)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = TrackDecor.rock_mesh()
	var spots: Array[Transform3D] = []
	for i in 26:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(6.2, 7.9)
		if absf(angle_difference(a, 0.0)) < 1.1:
			continue     # keep the view of the words clear
		var s := _rng.randf_range(0.12, 0.5)
		spots.append(Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU).scaled(Vector3.ONE * s), Vector3(sin(a) * r, GROUND_Y + s * 0.2, cos(a) * r)))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var b := MultiMeshInstance3D.new()
	b.name = "Boulders"
	b.multimesh = mm
	b.material_override = g.material_override
	add_child(b)

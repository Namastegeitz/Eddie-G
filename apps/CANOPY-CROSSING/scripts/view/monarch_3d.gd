class_name Monarch3D
extends RefCounted
## Monarch butterflies for the 3D views (remote switch "monarch_butterflies"):
## orange wings with black veins and a white-dotted black border
## (assets/world/monarch_wing.png, drawn by tools/make_monarch.py), paler
## underneath, a little glow so they stay vivid in the shade, and about 1.4x
## the size of the butterflies they replace. One mesh and one shared material
## for every butterfly: the wings flap in the vertex shader (beats, then a
## glide now and then), each butterfly on its own beat, so flying adds no
## draw calls. Reduce motion slows the beat.

const WING := "res://assets/world/monarch_wing.png"
## how much bigger than the butterflies they replace
const GROW := 1.4

static var _mat: ShaderMaterial
static var _meshes := {}


static func on() -> bool:
	return RemoteConfig.enabled("monarch_butterflies") and ResourceLoader.exists(WING)


## A monarch `span` wide (wing tip to wing tip), head toward -Z, wings
## spread flat along X; the shader lifts them.
static func mesh(span: float) -> ArrayMesh:
	var key := snappedf(span, 0.001)
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := span * 0.5
	var front := -half * 0.52
	var back := half * 0.48
	# wings: a quad each side, hinge at the body, the picture's front at -Z
	for side in [-1.0, 1.0]:
		var h: float = side * span * 0.018
		var tip: float = side * half
		var quad := [Vector3(h, 0, front), Vector3(tip, 0, front), Vector3(tip, 0, back), Vector3(h, 0, back)]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var order := [0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]
		for i in order:
			st.set_color(Color(1, 1, 1, 1))
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[i])
			st.add_vertex(quad[i])
	# body: a slim dark spindle along Z, head at the front (alpha 0 = no picture)
	var body := Color(0.07, 0.05, 0.04, 0.0)
	var r := span * 0.035
	var rings := [[front * 0.95, r * 0.9], [front * 0.55, r * 1.1], [0.0, r], [back * 0.85, r * 0.6], [back * 1.05, 0.0]]
	var sides := 5
	for k in rings.size() - 1:
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var z0: float = rings[k][0]
			var z1: float = rings[k + 1][0]
			var r0: float = rings[k][1]
			var r1: float = rings[k + 1][1]
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p01 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p10 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			for p in [p00, p10, p11, p00, p11, p01]:
				st.set_color(body)
				st.set_normal(Vector3(p.x, p.y, 0.0).normalized() if Vector2(p.x, p.y).length() > 0.0001 else Vector3.BACK)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(p)
	# antennae: two thin dark slivers forward from the head
	for side2 in [-1.0, 1.0]:
		var a := Vector3(side2 * r * 0.4, r * 0.5, front * 0.95)
		var b := Vector3(side2 * span * 0.12, span * 0.06, front * 1.45)
		var w := Vector3(0, span * 0.006, 0)
		for p2 in [a - w, b - w, b + w, a - w, b + w, a + w]:
			st.set_color(body)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p2)
	var m := st.commit()
	_meshes[key] = m
	return m


## The shared material. Reduce motion is read each time a view is built.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wing_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float flap_rate = 8.5;
uniform float flap_amp = 1.15;
instance uniform float flap_seed = 0.0;

void vertex() {
	// each butterfly beats on its own: a seed per butterfly (per copy in a
	// MultiMesh: its custom data)
	float seed = flap_seed + INSTANCE_CUSTOM.x * 6.2831;
	float ph = TIME * flap_rate * 6.2831 + seed;
	// mostly beating, now and then a glide with the wings held up a little
	float glide = smoothstep(-0.35, 0.35, sin(TIME * 0.55 + seed * 1.7));
	float beat = 0.12 + flap_amp * (0.5 + 0.5 * sin(ph));
	float a = mix(0.28, beat, glide);
	float side = sign(VERTEX.x);
	float d = abs(VERTEX.x);
	if (COLOR.a > 0.5) {
		// the wing turns about the body: up and in
		VERTEX.x = side * d * cos(a);
		VERTEX.y += d * sin(a);
		NORMAL = normalize(vec3(-side * sin(a), cos(a), 0.0));
	}
	// the whole butterfly bobs a touch with each beat
	VERTEX.y += 0.012 * glide * cos(ph);
}

void fragment() {
	if (COLOR.a < 0.5) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.6;
	} else {
		vec4 t = texture(wing_tex, UV);
		vec3 c = t.rgb;
		if (!FRONT_FACING) {
			// a monarch is paler, more yellow, underneath
			c = mix(c, c * vec3(1.05, 1.0, 0.7) + vec3(0.1, 0.08, 0.02), 0.55);
		}
		ALBEDO = c;
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		ROUGHNESS = 0.75;
		SPECULAR = 0.3;
		// a little glow so the orange stays bright in the shade
		EMISSION = c * 0.22;
		// light coming through a thin wing
		BACKLIGHT = c * 0.35;
	}
}
"""
		_mat.shader = sh
		_mat.set_shader_parameter("wing_tex", load(WING))
	var calm := bool(Save.setting("reduce_motion", false))
	_mat.set_shader_parameter("flap_rate", 2.5 if calm else 8.5)
	_mat.set_shader_parameter("flap_amp", 0.6 if calm else 1.15)
	return _mat


## Which way a butterfly at velocity `v` faces (yaw about Y, head toward -Z).
static func heading(v: Vector3) -> float:
	if Vector2(v.x, v.z).length() < 0.0001:
		return 0.0
	return atan2(-v.x, -v.z)

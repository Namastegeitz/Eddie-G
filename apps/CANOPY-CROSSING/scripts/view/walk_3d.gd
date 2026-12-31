class_name Walk3D
extends RefCounted
## Real steps for the detailed animals that cross the lanes (remote switch
## "animal_steps"). The Meshy models are single static meshes with no
## skeleton, so their legs move in a vertex shader: each vertex below the
## hips follows the nearest leg in content/walk.json "rigs" (upright legs
## swing about the hip and fold at the knee; sprawling legs of lizards, ants
## and crabs sweep along the body), and lizards, crocs and caimans bend
## their spine and swing their tail. Swimming crocodiles and caimans
## ("swim" gait) fold their legs back flat against their flanks and send a
## wave from the neck to the tail tip that grows as it goes, with the head
## held steady; their jaws open about a hinge behind the eyes (rig "jaw").
##
## Steps follow distance travelled, not the clock: a foot on the ground
## moves back exactly as fast as the body moves forward, so it stays put
## (pose() takes the distance walked). The stride grows rather than the legs
## blurring when an animal is fast (never more than max_rate cycles a
## second). One material per model surface is shared by every copy; each
## copy's step lives in a per-instance shader value, so walking adds no
## draw calls.

const MAX_LEGS := 8

static var _shader: Shader
static var _fur_shader: Shader
static var _rim_shader: Shader
static var _mats := {}


static func on() -> bool:
	return RemoteConfig.enabled("animal_steps")


## More legs moving (remote switch "animal_legs"): the animals without a
## detailed model get stepping legs, the tiger gallops as it charges, snakes
## and tigers strike out fast and hold, and your own animal's legs step.
static func legs_on() -> bool:
	return RemoteConfig.enabled("animal_legs")


## How a hazard walks: {"gait": {...}, "stride": body lengths per cycle,
## "name": gait id}, or {} when it doesn't step.
static func gait_for(hazard_id: String, painter: String) -> Dictionary:
	var animals: Dictionary = Content.walk.get("animals", {})
	var a: Dictionary = animals.get(hazard_id, animals.get(painter, {}))
	if a.is_empty():
		return {}
	var g: Dictionary = Content.walk.get("gaits", {}).get(String(a.get("gait", "")), {})
	if g.is_empty():
		return {}
	return {"gait": g, "stride": float(a.get("stride", 0.6)), "name": String(a.get("gait", ""))}


static func rig_for(model_id: String) -> Dictionary:
	return Content.walk.get("rigs", {}).get(model_id, {})


## Where a foot is in its step, `u` the share of its cycle (0 = it has just
## landed): x is how far ahead of its middle position it is (shares of the
## stride's sweep, +A forward .. -A back), y how far it is lifted (0..1).
## The same sum as step_of() in the shader.
static func step_of(u: float, duty: float, sweep: float) -> Vector2:
	if u < duty:
		return Vector2(sweep - 2.0 * sweep * u / duty, 0.0)
	var v := (u - duty) / (1.0 - duty)
	return Vector2(-sweep + 2.0 * sweep * smoothstep(0.0, 1.0, v), sin(v * PI))


## Swaps a model's materials (the "Model" node from Models3D.creature) for
## walking ones. Returns what pose() needs, or {} when this animal doesn't
## step (switch off, no gait, no rig, or Low graphics).
static func setup(holder: Node3D, d: Dictionary, hazard_id: String, painter: String, size: float) -> Dictionary:
	if not on() or holder == null:
		return {}
	return _setup(holder, d, gait_for(hazard_id, painter), size, false)


## The same for your own animal when it is a model (PlayerLimbs): the gait
## by name, a soft rim of light on its materials when `rim`.
static func setup_gait(holder: Node3D, model_id: String, gait: String, stride: float, rim: bool) -> Dictionary:
	var g: Dictionary = Content.walk.get("gaits", {}).get(gait, {})
	if holder == null or g.is_empty():
		return {}
	return _setup(holder, {"model": model_id}, {"gait": g, "stride": stride, "name": gait}, 1.0, rim)


static func _setup(holder: Node3D, d: Dictionary, g: Dictionary, size: float, rim: bool) -> Dictionary:
	var model_id := String(d.get("model", ""))
	var rig := rig_for(model_id)
	if g.is_empty() or rig.is_empty():
		return {}
	var meshes: Array[MeshInstance3D] = []
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		if m.material_override != null:
			# a model coloured by Models3D._fur (the kangaroo)
			m.material_override = _material(model_id, -1, d, g, rig, m.material_override, rim)
		else:
			for i in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(i)
				m.set_surface_override_material(i, _material(model_id, i, d, g, rig, src, rim))
		meshes.append(m)
	if meshes.is_empty():
		return {}
	var gait: Dictionary = g.gait
	return {"meshes": meshes, "stride": float(g.stride), "size": size, "gait": gait, "name": g.name, "rig": rig,
		"bobs": float(gait.get("bobs", 2)), "duty": float(gait.get("duty", 0.5))}


## Sets this copy's step. `walked` is the distance it has travelled (tiles),
## `speed` its top speed (tiles a second; Ent.peak_speed, steady so the
## stride doesn't change mid-step). Returns the step cycle
## (whole cycles walked), for the body's bounce.
static func pose(info: Dictionary, walked: float, speed: float, amount := 1.0, jaw := 0.0) -> float:
	var size := maxf(0.05, float(info.size))
	var stride := float(info.stride)
	var rate := float(Content.walk.get("max_rate", 8.0))
	# longer strides first, faster legs second
	stride = maxf(stride, absf(speed) / (rate * size))
	var cycles := walked / (stride * size)
	if String(info.get("name", "")) == "swim":
		# a crocodile drifting under half a body length a second paddles with
		# spread legs; faster, it folds them back and swims with its tail
		set_cycles(info, cycles, amount, jaw, swim_speed(absf(speed) / size))
	else:
		set_cycles(info, cycles, amount, jaw, stride)
	return cycles


## How much a swimming crocodile swims with its tail alone (0 paddling with
## spread legs .. 1 legs folded back), from its speed in body lengths a second.
static func swim_speed(bl_per_s: float) -> float:
	return smoothstep(0.5, 1.2, bl_per_s)


## Sets this copy's step straight from a cycle count (an animal that moves
## in place: a lurking crocodile's tail, a snake's sway), and how wide its
## jaws are open (0..1, models whose rig has a "jaw").
static func set_cycles(info: Dictionary, cycles: float, amount := 1.0, jaw := 0.0, stride := -1.0) -> void:
	var z := float(info.stride) if stride < 0.0 else stride
	if stride < 0.0 and String(info.get("name", "")) == "swim":
		z = 0.0   # a swimmer not told its speed is drifting: legs spread
	var v := Vector4(cycles, amount, z, jaw)
	for m in info.meshes:
		if is_instance_valid(m):
			(m as MeshInstance3D).set_instance_shader_parameter("walk", v)


## Step cycles for an animal built in the game (the giraffe, the simple
## soldier ant), or -1 when it doesn't step by distance.
static func cycles(hazard_id: String, painter: String, walked: float, speed: float, size: float) -> float:
	if not on():
		return -1.0
	var g := gait_for(hazard_id, painter)
	if g.is_empty():
		return -1.0
	return walked / (stride_of(g, speed, size) * maxf(0.05, size))


## The stride it takes at this speed (body lengths a cycle): its own, or
## longer when its legs would otherwise go faster than max_rate.
static func stride_of(g: Dictionary, speed: float, size: float) -> float:
	return maxf(float(g.stride), absf(speed) / (float(Content.walk.get("max_rate", 8.0)) * maxf(0.05, size)))


## Where the shader puts one point of a model (f, y, s in shares of the
## model's length, as in content/walk.json) at step `cycles`: the same sums
## as walk_vertex() below, so tests can measure foot slip without a GPU.
static func deform(rig: Dictionary, gait: Dictionary, stride: float, cycles: float, p: Vector3, amount := 1.0, swim := false, jaw := 0.0) -> Vector3:
	var f := p.x
	var y := p.y
	var s := p.z
	if swim:
		# for swimmers the third number is how fast it swims (walk.z), as in the shader
		return _deform_swim(rig, gait, cycles, p, amount, jaw, stride)
	var order: Dictionary = gait.get("order", {})
	var duty := float(gait.get("duty", 0.5))
	var A := duty * stride * 0.5
	var legs: Array = rig.get("legs", [])
	var type := 3 if swim else (1 if String(rig.get("type", "")) == "legs" else 2)
	if type == 1:
		var hip := float(rig.get("hip", 0.5))
		if y < hip:
			var t := clampf((hip - y) / maxf(hip, 0.0001), 0.0, 1.0)
			var bd := 1e6
			var best: Dictionary = {}
			for lg in legs:
				var c: Vector2 = Vector2(lg.hip[0], lg.hip[1]).lerp(Vector2(lg.foot[0], lg.foot[1]), t)
				var r := lerpf(float(lg.radius), float(lg.get("foot_radius", lg.radius)), t * t)
				var d := Vector2(f, s).distance_to(c) / r
				if d < bd:
					bd = d
					best = lg
			var w := smoothstep(hip, float(rig.get("belly", 0.4)), y) * (1.0 - smoothstep(0.6 + 0.4 * t, 1.0 + 0.8 * t, bd)) * amount
			if w > 0.0:
				var st := step_of(fposmod(cycles + float(order.get(String(best.id), 0.0)), 1.0), duty, A)
				var hf := float(best.hip[0])
				var ff := float(best.foot[0])
				var hp := Vector2(hf, hip)
				var rest := atan2(ff - hf, hip)
				var target := atan2(st.x, hip)
				var q := Vector2(f, y)
				var knee := float(rig.get("knee", 0.5))
				var ky := hip * knee
				var wk := smoothstep(ky + 0.12 * hip, ky - 0.12 * hip, y) * st.y * w
				if wk > 0.0:
					var kp := Vector2(lerpf(hf, ff, 1.0 - knee), ky)
					q = kp + (q - kp).rotated(-float(gait.get("fold", 0.4)) * wk)
				var a := (target - rest) * w
				var k := clampf(cos(rest) / cos(target), 0.85, 1.2)
				var qr := hp + (q - hp).rotated(a) * lerpf(1.0, k, w)
				# a planted foot stays flat (as the shader)
				var fh := 0.16 * hip
				var f0 := Vector2(ff, 0.0)
				var f1 := hp + (f0 - hp).rotated(a) * lerpf(1.0, k, w)
				var flat := smoothstep(fh, fh * 0.4, y) * (1.0 - st.y)
				q = qr.lerp(q + (f1 - f0), flat)
				q.y += float(gait.get("lift", 0.04)) * st.y * w * t
				f = q.x
				y = q.y
	elif type == 2:
		var bd := 1e6
		var bt := 0.0
		var best: Dictionary = {}
		for lg in legs:
			var h := Vector2(lg.hip[0], lg.hip[1])
			var seg := Vector2(lg.foot[0], lg.foot[1]) - h
			var t := clampf((Vector2(f, s) - h).dot(seg) / maxf(seg.length_squared(), 0.000001), 0.0, 1.0)
			var c := h + seg * t
			var top := float(lg.get("top", rig.get("hip", 0.3)))
			var cy := top * (1.0 - t) + float(rig.get("arch", 0.0)) * 4.0 * t * (1.0 - t)
			var r := lerpf(float(lg.radius), float(lg.get("foot_radius", lg.radius)), t)
			var d := Vector3(f - c.x, y - cy, s - c.y).length() / r
			if d < bd:
				bd = d
				bt = t
				best = lg
		var w := smoothstep(0.08, 0.35, bt) * (1.0 - smoothstep(1.0, 1.8, bd)) * amount
		if w > 0.0:
			var st := step_of(fposmod(cycles + float(order.get(String(best.id), 0.0)), 1.0), duty, A)
			f += st.x * w * bt
			y += float(gait.get("lift", 0.04)) * st.y * w * bt
	return Vector3(f, y, s)


## The swimming sums (rig type 3), as swim_vertex() in the shader.
static func _deform_swim(rig: Dictionary, gait: Dictionary, cycles: float, p: Vector3, amount: float, jaw: float, speed01 := 1.0) -> Vector3:
	var f := p.x
	var y := p.y
	var s := p.z
	var tk := float(gait.get("tuck", 0.0)) * clampf(speed01, 0.0, 1.0)
	var legs: Array = rig.get("legs", [])
	if not legs.is_empty():
		var bd := 1e6
		var bt := 0.0
		var best: Dictionary = {}
		for lg in rig.get("legs", []):
			var h := Vector2(lg.hip[0], lg.hip[1])
			var seg := Vector2(lg.foot[0], lg.foot[1]) - h
			var t := clampf((Vector2(f, s) - h).dot(seg) / maxf(seg.length_squared(), 0.000001), 0.0, 1.0)
			var c := h + seg * t
			var top := float(lg.get("top", rig.get("hip", 0.3)))
			var cy := top * (1.0 - t) + float(rig.get("arch", 0.0)) * 4.0 * t * (1.0 - t)
			var r := lerpf(float(lg.radius), float(lg.get("foot_radius", lg.radius)), t)
			var d := Vector3(f - c.x, y - cy, s - c.y).length() / r
			if d < bd:
				bd = d
				bt = t
				best = lg
		var wl := smoothstep(0.05, 0.3, bt) * (1.0 - smoothstep(1.0, 1.8, bd)) * amount
		var w := wl * tk
		if w > 0.0:
			var hs := float(best.hip[1])
			s = lerpf(s, hs + (s - hs) * 0.3, w)
			f -= 0.07 * bt * w
			y = lerpf(y, maxf(y, float(rig.get("hip", 0.1)) * 0.9), w * 0.5)
		var pw := wl * (1.0 - tk)
		if pw > 0.0:
			var hp := Vector2(best.hip[0], best.hip[1])
			var hind := 0.0 if float(best.hip[0]) >= 0.6 else 1.0
			var lph := float(gait.get("order", {}).get(String(best.get("id", "")), 0.0))
			var a := 0.35 * lerpf(0.45, 1.0, hind) * sin(TAU * (cycles + lph)) * pw
			var q := hp + (Vector2(f, s) - hp).rotated(a)
			f = q.x
			s = q.y
	var k := 1.0 - f
	var amp := float(gait.get("head", 0.0)) + (float(gait.get("tail", 0.0)) * lerpf(0.55, 1.0, clampf(speed01, 0.0, 1.0)) - float(gait.get("head", 0.0))) * k * k
	s += amp * sin(TAU * cycles - k * float(gait.get("waves", 1.0)) * TAU) * amount
	var j: Array = rig.get("jaw", [])
	if jaw > 0.001 and j.size() >= 4:
		var wj := smoothstep(float(j[0]) - 0.03, float(j[0]) + 0.03, f) * smoothstep(float(j[1]) - float(j[3]), float(j[1]) + float(j[3]), y)
		if wj > 0.0:
			var hp := Vector2(float(j[0]), float(j[1]))
			var q := hp + (Vector2(f, y) - hp).rotated(float(j[2]) * jaw * wj)
			f = q.x
			y = q.y
	return Vector3(f, y, s)


static func _material(model_id: String, surface: int, d: Dictionary, g: Dictionary, rig: Dictionary, src: Material, rim := false) -> Material:
	var key := "%s|%d|%s|%s|%s|%s" % [model_id, surface, String(d.get("tint", "")), String(g.name), str(d.get("fur", "")), "rim" if rim else ""]
	if _mats.has(key):
		return _mats[key]
	var mat := ShaderMaterial.new()
	if src is StandardMaterial3D:
		var sm := src as StandardMaterial3D
		mat.shader = _pbr(rim)
		var col := sm.albedo_color
		if String(d.get("tint", "")) != "":
			col = col * Color(String(d.tint))
		mat.set_shader_parameter("albedo", col)
		mat.set_shader_parameter("albedo_tex", sm.albedo_texture)
		mat.set_shader_parameter("has_albedo_tex", sm.albedo_texture != null)
		mat.set_shader_parameter("orm_tex", sm.metallic_texture if sm.metallic_texture != null else sm.roughness_texture)
		mat.set_shader_parameter("metallic", sm.metallic)
		mat.set_shader_parameter("roughness", sm.roughness)
		mat.set_shader_parameter("metal_ch", _channel(sm.metallic_texture_channel) if sm.metallic_texture != null else Vector4.ZERO)
		mat.set_shader_parameter("rough_ch", _channel(sm.roughness_texture_channel) if sm.roughness_texture != null else Vector4.ZERO)
		mat.set_shader_parameter("metal_base", 0.0 if sm.metallic_texture != null else sm.metallic)
		mat.set_shader_parameter("rough_base", 0.0 if sm.roughness_texture != null else sm.roughness)
		mat.set_shader_parameter("specular", sm.metallic_specular)
		mat.set_shader_parameter("normal_tex", sm.normal_texture)
		mat.set_shader_parameter("normal_depth", sm.normal_scale if sm.normal_enabled and sm.normal_texture != null else 0.0)
	elif src is ShaderMaterial:
		# the fur coat: same colours, plus the walk
		var fm := src as ShaderMaterial
		mat.shader = _fur()
		for p in ["top_col", "belly_col", "dark_col", "y0", "y1"]:
			mat.set_shader_parameter(p, fm.get_shader_parameter(p))
	else:
		return src
	_set_rig(mat, rig, g)
	_mats[key] = mat
	return mat


static func _channel(ch: int) -> Vector4:
	match ch:
		BaseMaterial3D.TEXTURE_CHANNEL_RED:
			return Vector4(1, 0, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_GREEN:
			return Vector4(0, 1, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_BLUE:
			return Vector4(0, 0, 1, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_ALPHA:
			return Vector4(0, 0, 0, 1)
	return Vector4(0.299, 0.587, 0.114, 0)


static func _set_rig(mat: ShaderMaterial, rig: Dictionary, g: Dictionary) -> void:
	var gait: Dictionary = g.gait
	var order: Dictionary = gait.get("order", {})
	var norm: Array = rig.get("norm", [0, 0, 0, 1])
	var fwd: Array = rig.get("fwd", [0, 0, 1])
	var side: Array = rig.get("side", [1, 0, 0])
	var legs: Array = rig.get("legs", [])
	var type := 1 if String(rig.get("type", "")) == "legs" else 2
	if String(g.name) == "swim":
		type = 3
	var lines := PackedVector4Array()
	var info := PackedVector4Array()
	for i in MAX_LEGS:
		if i < legs.size():
			var lg: Dictionary = legs[i]
			var h: Array = lg.hip
			var f: Array = lg.foot
			lines.append(Vector4(float(h[0]), float(h[1]), float(f[0]), float(f[1])))
			var r := float(lg.get("radius", 0.04))
			info.append(Vector4(float(order.get(String(lg.id), 0.0)), r, float(lg.get("foot_radius", r)), float(lg.get("top", rig.get("hip", 0.3)))))
		else:
			lines.append(Vector4.ZERO)
			info.append(Vector4(0, 0.04, 0.04, 0))
	mat.set_shader_parameter("rig_fwd", Vector3(float(fwd[0]), float(fwd[1]), float(fwd[2])))
	mat.set_shader_parameter("rig_side", Vector3(float(side[0]), float(side[1]), float(side[2])))
	mat.set_shader_parameter("rig_norm", Vector4(float(norm[0]), float(norm[1]), float(norm[2]), float(norm[3])))
	mat.set_shader_parameter("rig_type", type)
	mat.set_shader_parameter("leg_count", mini(legs.size(), MAX_LEGS))
	if type == 1:
		mat.set_shader_parameter("rig_body", Vector4(float(rig.get("hip", 0.5)), float(rig.get("belly", 0.4)), float(rig.get("knee", 0.5)), 0.0))
	else:
		mat.set_shader_parameter("rig_body", Vector4(float(rig.get("hip", 0.12)), float(rig.get("arch", 0.0)), float(rig.get("tail", 0.4)), 0.0))
	mat.set_shader_parameter("gait", Vector4(float(gait.get("duty", 0.5)), float(gait.get("lift", 0.04)), float(gait.get("fold", 0.4)), float(gait.get("spine", 0.0))))
	if type == 3:
		# swimming: tail-tip and head sway (shares of length), waves along the body, how far the legs fold back
		mat.set_shader_parameter("tail_wave", Vector4(float(gait.get("tail", 0.0)), float(gait.get("waves", 1.0)), float(gait.get("head", 0.0)), float(gait.get("tuck", 0.0))))
	else:
		mat.set_shader_parameter("tail_wave", Vector4(float(gait.get("tail", 0.0)), float(gait.get("wave", 5.0)), 0.0, 0.0))
	var jaw: Array = rig.get("jaw", [])
	mat.set_shader_parameter("rig_jaw", Vector4(float(jaw[0]), float(jaw[1]), float(jaw[2]), float(jaw[3])) if jaw.size() >= 4 else Vector4.ZERO)
	mat.set_shader_parameter("leg_line", lines)
	mat.set_shader_parameter("leg_info", info)


const _RIG := """
uniform vec3 rig_fwd = vec3(0.0, 0.0, 1.0);
uniform vec3 rig_side = vec3(-1.0, 0.0, 0.0);
uniform vec4 rig_norm = vec4(0.0, 0.0, 0.0, 1.0);
uniform int rig_type = 0;
uniform int leg_count = 0;
uniform vec4 rig_body = vec4(0.5, 0.4, 0.5, 0.0);
uniform vec4 gait = vec4(0.5, 0.04, 0.4, 0.0);
uniform vec4 tail_wave = vec4(0.0, 5.0, 0.0, 0.0);
uniform vec4 leg_line[8];
uniform vec4 leg_info[8];
uniform vec4 rig_jaw = vec4(0.0);
instance uniform vec4 walk = vec4(0.0);

vec2 rot2(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// where a foot is in its step (u = share of its cycle, 0 = just landed):
// x ahead of its middle position (+A .. -A), y lifted 0..1
vec2 step_of(float u, float duty, float A) {
	if (u < duty) {
		return vec2(A - 2.0 * A * u / duty, 0.0);
	}
	float v = (u - duty) / (1.0 - duty);
	return vec2(-A + 2.0 * A * smoothstep(0.0, 1.0, v), sin(v * PI));
}

void walk_vertex(inout vec3 P, inout vec3 N, inout float gape) {
	if (rig_type == 0 || walk.y < 0.001) {
		return;
	}
	float L = rig_norm.w;
	float f = (dot(P, rig_fwd) - rig_norm.x) / L;
	float y = (P.y - rig_norm.y) / L;
	float s = (dot(P, rig_side) - rig_norm.z) / L;
	float nf = dot(N, rig_fwd);
	float ny = N.y;
	float ns = dot(N, rig_side);
	float amt = walk.y;
	float A = gait.x * walk.z * 0.5;
	if (rig_type == 1) {
		// upright legs: each swings about its hip and folds at the knee
		float hip = rig_body.x;
		if (y < hip) {
			float t = clamp((hip - y) / max(hip, 0.0001), 0.0, 1.0);
			float bd = 1e6;
			vec4 leg = vec4(0.0);
			vec4 leg_i = vec4(0.0);
			for (int i = 0; i < leg_count; i++) {
				vec4 l = leg_line[i];
				vec4 info = leg_info[i];
				vec2 c = mix(l.xy, l.zw, t);
				float r = mix(info.y, info.z, t * t);
				float d = length(vec2(f, s) - c) / r;
				if (d < bd) {
					bd = d;
					leg = l;
					leg_i = info;
				}
			}
			// near the hips only what is well inside the leg moves (so the
			// belly stays put); near the feet the whole foot does
			float w = smoothstep(hip, rig_body.y, y) * (1.0 - smoothstep(0.6 + 0.4 * t, 1.0 + 0.8 * t, bd)) * amt;
			if (w > 0.0) {
				float u = fract(walk.x + leg_i.x);
				vec2 st = step_of(u, gait.x, A);
				vec2 hp = vec2(leg.x, hip);
				float rest = atan(leg.z - leg.x, hip);
				float target = atan(st.x, hip);
				vec2 q = vec2(f, y);
				vec2 n2 = vec2(nf, ny);
				// fold the lower leg back while it swings
				float ky = hip * rig_body.z;
				float wk = smoothstep(ky + 0.12 * hip, ky - 0.12 * hip, y) * st.y * w;
				if (wk > 0.0) {
					vec2 kp = vec2(mix(leg.x, leg.z, 1.0 - rig_body.z), ky);
					q = kp + rot2(q - kp, -gait.z * wk);
					n2 = rot2(n2, -gait.z * wk);
				}
				// swing about the hip, stretched a little so a planted foot stays on the ground
				float a = (target - rest) * w;
				float k = clamp(cos(rest) / cos(target), 0.85, 1.2);
				vec2 qr = hp + rot2(q - hp, a) * mix(1.0, k, w);
				// a planted hoof or paw stays flat: it goes where the foot goes
				// without tipping, so its toe never dips into the ground
				float fh = 0.16 * hip;
				vec2 f0 = vec2(leg.z, 0.0);
				vec2 f1 = hp + rot2(f0 - hp, a) * mix(1.0, k, w);
				float level = smoothstep(fh, fh * 0.4, y) * (1.0 - st.y);
				q = mix(qr, q + (f1 - f0), level);
				q.y += gait.y * st.y * w * t;
				n2 = mix(rot2(n2, a), n2, level);
				f = q.x;
				y = q.y;
				nf = n2.x;
				ny = n2.y;
			}
		}
	} else if (rig_type == 3) {
		// swimming fast, the legs fold back flat against the flanks; drifting
		// slowly they stay spread and paddle, the hind feet most (walk.z: how
		// fast it swims, 0 drifting .. 1 tail only)
		float tk = tail_wave.w * clamp(walk.z, 0.0, 1.0);
		if (leg_count > 0) {
			float bd = 1e6;
			float bt = 0.0;
			vec4 leg = vec4(0.0);
			float lph = 0.0;
			for (int i = 0; i < leg_count; i++) {
				vec4 l = leg_line[i];
				vec4 info = leg_info[i];
				vec2 seg = l.zw - l.xy;
				float t = clamp(dot(vec2(f, s) - l.xy, seg) / max(dot(seg, seg), 0.000001), 0.0, 1.0);
				vec2 c = l.xy + seg * t;
				float cy = info.w * (1.0 - t) + rig_body.y * 4.0 * t * (1.0 - t);
				float r = mix(info.y, info.z, t);
				float d = length(vec3(f - c.x, y - cy, s - c.y)) / r;
				if (d < bd) {
					bd = d;
					bt = t;
					leg = l;
					lph = info.x;
				}
			}
			float wl = smoothstep(0.05, 0.3, bt) * (1.0 - smoothstep(1.0, 1.8, bd)) * amt;
			float w = wl * tk;
			if (w > 0.0) {
				float hs = leg.y;
				s = mix(s, hs + (s - hs) * 0.3, w);
				f -= 0.07 * bt * w;
				y = mix(y, max(y, rig_body.x * 0.9), w * 0.5);
			}
			float pw = wl * (1.0 - tk);
			if (pw > 0.0) {
				float hind = 1.0 - step(0.6, leg.x);
				float a = 0.35 * mix(0.45, 1.0, hind) * sin(TAU * (walk.x + lph)) * pw;
				vec2 q = leg.xy + rot2(vec2(f, s) - leg.xy, a);
				f = q.x;
				s = q.y;
			}
		}
		// ...and a wave runs from the neck to the tail tip, growing as it goes
		float k = 1.0 - f;
		float amp = tail_wave.z + (tail_wave.x * mix(0.55, 1.0, clamp(walk.z, 0.0, 1.0)) - tail_wave.z) * k * k;
		s += amp * sin(TAU * walk.x - k * tail_wave.y * TAU) * amt;
		// the jaws open about the hinge behind the eyes
		if (walk.w > 0.001 && rig_jaw.z > 0.0) {
			float wj = smoothstep(rig_jaw.x - 0.03, rig_jaw.x + 0.03, f) * smoothstep(rig_jaw.y - rig_jaw.w, rig_jaw.y + rig_jaw.w, y);
			if (wj > 0.0) {
				vec2 hp = rig_jaw.xy;
				float a = rig_jaw.z * walk.w * wj;
				vec2 q = hp + rot2(vec2(f, y) - hp, a);
				f = q.x;
				y = q.y;
				vec2 n2 = rot2(vec2(nf, ny), a);
				nf = n2.x;
				ny = n2.y;
				gape = wj;
			}
		}
	} else if (rig_type == 2) {
		// sprawling legs: each sweeps along the body and lifts as it swings
		float bd = 1e6;
		float bt = 0.0;
		vec4 leg_i = vec4(0.0);
		for (int i = 0; i < leg_count; i++) {
			vec4 l = leg_line[i];
			vec4 info = leg_info[i];
			vec2 seg = l.zw - l.xy;
			float t = clamp(dot(vec2(f, s) - l.xy, seg) / max(dot(seg, seg), 0.000001), 0.0, 1.0);
			vec2 c = l.xy + seg * t;
			float cy = info.w * (1.0 - t) + rig_body.y * 4.0 * t * (1.0 - t);
			float r = mix(info.y, info.z, t);
			float d = length(vec3(f - c.x, y - cy, s - c.y)) / r;
			if (d < bd) {
				bd = d;
				bt = t;
				leg_i = info;
			}
		}
		float w = smoothstep(0.08, 0.35, bt) * (1.0 - smoothstep(1.0, 1.8, bd)) * amt;
		if (w > 0.0) {
			vec2 st = step_of(fract(walk.x + leg_i.x), gait.x, A);
			f += st.x * w * bt;
			y += gait.y * st.y * w * bt;
		}
	}
	if (rig_type == 2) {
		// the spine bends side to side with the stride, and the tail follows
		float ph = TAU * walk.x;
		float tail0 = rig_body.z;
		float k = clamp((f - tail0) / max(1.0 - tail0, 0.01), 0.0, 1.0);
		s += gait.w * sin(ph) * cos(PI * k) * amt;
		float tt = clamp((tail0 - f) / max(tail0, 0.01), 0.0, 1.0);
		s += tail_wave.x * tt * tt * sin(ph - tt * tail_wave.y) * amt;
	}
	P = rig_fwd * (f * L + rig_norm.x) + vec3(0.0, y * L + rig_norm.y, 0.0) + rig_side * (s * L + rig_norm.z);
	N = normalize(rig_fwd * nf + vec3(0.0, ny, 0.0) + rig_side * ns);
}
"""


static func _pbr(rim := false) -> Shader:
	if rim:
		if _rim_shader == null:
			_rim_shader = Shader.new()
			# your own animal: a soft rim of light, as Player3D._define gives models
			_rim_shader.code = _pbr().code.replace("	NORMAL_MAP_DEPTH = normal_depth;", "	NORMAL_MAP_DEPTH = normal_depth;\n	RIM = 0.6;\n	RIM_TINT = 0.35;")
		return _rim_shader
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool has_albedo_tex = true;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metallic = 1.0;
uniform float roughness = 1.0;
uniform vec4 metal_ch = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec4 rough_ch = vec4(0.0, 1.0, 0.0, 0.0);
uniform float metal_base = 0.0;
uniform float rough_base = 0.0;
uniform float specular = 0.5;
uniform float normal_depth = 1.0;
varying float gape_v;
""" + _RIG + """
void vertex() {
	float g = 0.0;
	walk_vertex(VERTEX, NORMAL, g);
	gape_v = g;
}
void fragment() {
	vec3 c = albedo.rgb;
	if (has_albedo_tex) {
		c *= texture(albedo_tex, UV).rgb;
	}
	// the skin stretched across an opening mouth shows as its pink inside
	c = mix(c, vec3(0.62, 0.27, 0.27), clamp(gape_v * (1.0 - gape_v) * 4.0, 0.0, 1.0));
	ALBEDO = c;
	vec4 orm = texture(orm_tex, UV);
	METALLIC = metal_base + dot(orm, metal_ch) * metallic;
	ROUGHNESS = rough_base + dot(orm, rough_ch) * roughness;
	SPECULAR = specular;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
"""
	return _shader


static func _fur() -> Shader:
	if _fur_shader == null:
		_fur_shader = Shader.new()
		_fur_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 top_col : source_color = vec4(0.69, 0.38, 0.23, 1.0);
uniform vec4 belly_col : source_color = vec4(0.9, 0.81, 0.66, 1.0);
uniform vec4 dark_col : source_color = vec4(0.35, 0.18, 0.1, 1.0);
uniform float y0 = 0.0;
uniform float y1 = 1.0;
varying vec3 lp;
varying vec3 ln;
""" + _RIG + """
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	float g = 0.0;
	walk_vertex(VERTEX, NORMAL, g);
}
float h3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void fragment() {
	float t = clamp((lp.y - y0) / max(0.0001, y1 - y0), 0.0, 1.0);
	vec3 c = mix(belly_col.rgb, top_col.rgb, smoothstep(0.1, 0.55, t));
	c = mix(dark_col.rgb, c, smoothstep(0.0, 0.08, t));
	c = mix(c, belly_col.rgb, clamp(-ln.y, 0.0, 1.0) * 0.6);
	c *= 0.93 + 0.12 * clamp(ln.y, 0.0, 1.0);
	float g = h3(floor(lp * (90.0 / max(0.0001, y1 - y0))));
	c *= 0.86 + 0.22 * g;
	ALBEDO = c;
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
}
"""
	return _fur_shader

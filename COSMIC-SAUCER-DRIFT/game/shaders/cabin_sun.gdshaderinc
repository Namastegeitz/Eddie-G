// Sunlight inside the cockpit: how much of the sun a point gets past the
// window posts, the bow overhead, the leather cowl and the sills. The shapes
// are the ones tools/blender/make_cockpit.py models (cabin units: x right,
// y up, -z ahead, the pilot's eye at the origin).

uniform mat4 to_cabin;                    // world -> cabin
uniform vec3 sun_in = vec3(0.3, 0.8, 0.5); // towards the sun, in the cabin
uniform float sun_detail = 1.0;           // 0: cowl and sills only (Low graphics); 0.6: the likelier side's posts (Medium)

varying vec3 cabin_p;

// In vertex(): cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
vec3 cabin_pos(mat4 model, vec3 v) {
	return (to_cabin * (model * vec4(v, 1.0))).xyz;
}

float bar_shadow(vec3 p, vec3 s, vec3 a, vec3 b, float r) {
	vec3 ba = b - a;
	vec3 ap = p - a;
	float bb = dot(ba, ba);
	float bs = dot(ba, s);
	float c = dot(ba, ap);
	float d = dot(s, ap);
	float u = clamp((c - bs * d) / max(bb - bs * bs, 1e-4), 0.0, 1.0);
	float t = max(u * bs - d, 0.0);
	u = clamp((c + bs * t) / bb, 0.0, 1.0);
	float w = 0.004 + t * 0.022;
	return smoothstep(r - w, r + w, length(ap + s * t - ba * u));
}

float cabin_sun() {
	vec3 p = cabin_p;
	vec3 s = sun_in;
	float k = smoothstep(-0.03, 0.06, s.y);
	if (k <= 0.0) {
		return 0.0;
	}
	// Under the cowl's edge, or outside the sills, on the way up?
	float t = max((-0.135 - p.y) / max(s.y, 0.03), 0.0);
	vec3 q = p + s * t;
	float w = 0.006 + t * 0.03;
	float edge = 0.985 - 0.40 * q.x * q.x;
	k *= t > 0.0 ? 1.0 - smoothstep(edge - w, edge + w, -q.z) : 1.0;
	k *= t > 0.0 ? 1.0 - smoothstep(0.985 - w, 0.985 + w, abs(q.x)) : 1.0;
	if (sun_detail > 0.5 && k > 0.0) {
		vec3 m = vec3(sign(p.x + s.x * 0.8), 1.0, 1.0);
		vec3 b0 = vec3(1.00, -0.18, -1.22);
		vec3 b1 = vec3(0.90, 0.12, -1.07);
		vec3 b2 = vec3(0.76, 0.42, -0.80);
		vec3 b3 = vec3(0.55, 0.68, -0.42);
		vec3 b4 = vec3(0.36, 0.80, 0.0);
		for (int i = 0; i < (sun_detail > 0.8 ? 2 : 1); i++) {
			k *= bar_shadow(p, s, b0 * m, b1 * m, 0.034);
			k *= bar_shadow(p, s, b1 * m, b2 * m, 0.034);
			k *= bar_shadow(p, s, b2 * m, b3 * m, 0.034);
			k *= bar_shadow(p, s, b3 * m, b4 * m, 0.034);
			m.x = -m.x;
		}
		k *= bar_shadow(p, s, vec3(-0.55, 0.68, -0.42), vec3(0.0, 0.735, -0.42), 0.03);
		k *= bar_shadow(p, s, vec3(0.55, 0.68, -0.42), vec3(0.0, 0.735, -0.42), 0.03);
	}
	return k;
}

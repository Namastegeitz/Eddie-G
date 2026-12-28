shader_type spatial;
// A living eye on a plain ball: the iris lies deeper than the clear cornea
// over it (it shifts as you look from the side), threads and a dark rim in
// the iris, veins in the white, shade under the lids and a wet film with the
// cockpit's window reflected in it. look turns it. kind 1: compound eye.
render_mode shadows_disabled, fog_disabled;

uniform vec2 look = vec2(0.0);          // yaw, pitch (radians)
uniform vec4 iris : source_color = vec4(0.1, 0.45, 0.15, 1.0);
uniform vec4 white : source_color = vec4(0.86, 0.84, 0.80, 1.0);
uniform vec4 vein : source_color = vec4(0.62, 0.16, 0.12, 1.0);
uniform float glow = 0.1;
uniform float pupil = 0.4;               // share of the iris
uniform float slit = 0.0;                // 1: a cat's upright pupil
uniform float iris_size = 0.60;
uniform float kind = 0.0;
uniform float lid_top = 0.62;
uniform float lid_low = -0.5;
uniform float seed = 0.0;
uniform vec4 window_c : source_color = vec4(0.8, 0.9, 1.0, 1.0);

varying vec3 op;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 aim(vec3 p) {
	float c = cos(look.y);
	float s = sin(look.y);
	p = vec3(p.x, p.y * c + p.z * s, p.z * c - p.y * s);
	c = cos(look.x);
	s = sin(look.x);
	return vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
}

void vertex() {
	op = normalize(VERTEX);
}

void fragment() {
	vec3 d = aim(normalize(op));
	vec3 col;
	float e = 0.0;
	float rr = length(d.xy);
	float front = step(d.z, 0.0);
	vec3 v = aim(normalize((inverse(VIEW_MATRIX * MODEL_MATRIX) * vec4(VIEW, 0.0)).xyz));
	float edge = 1.0;
	if (kind > 0.5) {
		// Hundreds of small lenses, each with its own glint.
		vec2 q = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0))) * 15.0;
		vec2 s = vec2(1.0, 1.732);
		vec2 a = mod(q, s) - s * 0.5;
		vec2 b = mod(q - s * 0.5, s) - s * 0.5;
		vec2 g = dot(a, a) < dot(b, b) ? a : b;
		vec2 id = q - g;
		float hexd = max(abs(g.x), abs(g.x) * 0.5 + abs(g.y) * 0.866);
		float lens = smoothstep(0.5, 0.40, hexd);
		float dark = smoothstep(0.55, 0.15, length(d.xy - vec2(0.0, 0.05)));
		col = iris.rgb * mix(0.25, 1.0, lens) * (0.45 + 0.55 * hash(id)) * (1.0 - 0.75 * dark);
		e = lens * 0.25;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(g * lens * 0.5, 0.0, 0.0)).xyz);
	} else {
		// Look through the cornea: the iris sits 0.2 of the radius deeper.
		vec2 p = d.xy - v.xy / max(-v.z, 0.35) * 0.17 * front * smoothstep(iris_size * 1.05, iris_size * 0.4, rr);
		float r = length(p) / iris_size;
		float a = atan(p.y, p.x);
		vec2 pp = p / iris_size;
		float pr = mix(length(pp), length(pp * vec2(2.6 + 1.6 * (1.0 - pupil), 0.62)), slit);
		float th = noise(vec2(a * 9.0 + seed, r * 2.2)) * 0.55 + noise(vec2(a * 26.0 + seed, r * 4.0 + 5.0)) * 0.45;
		float frill = noise(vec2(a * 6.0 + 3.0 + seed, 1.0));
		vec3 ic = iris.rgb * (0.35 + 1.0 * th);
		ic = mix(ic, iris.rgb.gbr * 0.35 + iris.rgb * 0.9 + 0.08, smoothstep(0.16, 0.0, abs(pr - pupil - 0.12 - 0.08 * frill)) * 0.7);
		ic *= mix(1.25, 0.55, smoothstep(-0.7, 0.8, p.y / iris_size));      // light gathers low in the iris
		ic *= smoothstep(1.02, 0.80, r) * 0.9 + 0.1;
		ic = mix(vec3(0.004, 0.004, 0.006), ic, smoothstep(pupil - 0.02, pupil + 0.05, pr));
		e = smoothstep(pupil, pupil + 0.12, pr) * smoothstep(1.0, 0.7, r);
		// The white: warm, veined towards the corners.
		float far = smoothstep(iris_size, 1.0, rr);
		vec2 vq = vec2(atan(d.y, d.x) * 5.0, rr * 7.0);
		float vn = abs(noise(vq * vec2(2.4, 1.0) + seed) + 0.5 * noise(vq * vec2(6.0, 2.2) + 9.0) - 0.75);
		vec3 sc = white.rgb * mix(1.0, 0.80, far);
		sc = mix(sc, vein.rgb, smoothstep(0.045, 0.0, vn) * 0.42 * smoothstep(iris_size + 0.02, 0.95, rr));
		sc = mix(sc, vein.rgb, smoothstep(0.72, 1.0, abs(op.x)) * 0.30);
		edge = smoothstep(iris_size * 1.0, iris_size * 0.93, rr) * front;
		col = mix(sc, ic, edge);
		e *= edge;
	}
	// Shade under the lids.
	float shade = smoothstep(0.0, 0.30, lid_top - op.y + 0.06) * smoothstep(0.0, 0.16, op.y - lid_low + 0.05);
	shade *= smoothstep(1.02, 0.80, abs(op.x));
	shade = mix(0.22, 1.0, shade);
	ALBEDO = col * shade;
	// The window in the wet film: two panes and the glow of the screens below.
	vec3 rf = reflect(-VIEW, NORMAL);
	vec2 w = rf.xy;
	float pane = smoothstep(0.02, 0.07, abs(w.x + 0.03)) * smoothstep(0.52, 0.44, abs(w.x + 0.02)) * smoothstep(0.20, 0.28, w.y) * smoothstep(0.74, 0.62, w.y);
	float low = smoothstep(0.30, 0.10, abs(w.x)) * smoothstep(0.10, 0.03, abs(w.y + 0.50));
	float fr = 0.05 + 0.95 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	EMISSION = window_c.rgb * (pane * 0.62 + low * 0.35) * mix(0.35, 1.0, shade) + window_c.rgb * fr * 0.10 * shade;
	EMISSION += iris.rgb * e * glow * shade;
	ROUGHNESS = 0.05;
	SPECULAR = 0.5;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp((nl + 0.25) / 1.25, 0.0, 1.0) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(clamp(dot(NORMAL, h), 0.0, 1.0), 1400.0) * 9.0 * step(0.0, nl);
}

shader_type spatial;
render_mode cull_back;
// The arcade's carpet: dark with little neon shapes (rings, sparks, planets and
// zigzags) scattered on a grid. All maths, no texture.

uniform float tiles = 1.6;     // shape cells per metre

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 pal(float k) {
	if (k < 0.25) return vec3(0.2, 0.85, 1.0);
	if (k < 0.5) return vec3(1.0, 0.3, 0.75);
	if (k < 0.75) return vec3(1.0, 0.8, 0.25);
	return vec3(0.55, 0.4, 1.0);
}

void fragment() {
	vec2 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * tiles;
	vec2 cell = floor(w);
	vec2 f = fract(w) - 0.5;
	float h = hash(cell);
	float h2 = hash(cell + 17.3);
	vec2 o = vec2(h - 0.5, h2 - 0.5) * 0.35;
	vec2 p = f - o;
	float r = length(p);
	float shape = 0.0;
	float kind = hash(cell + 5.1);
	if (kind < 0.3) {
		shape = smoothstep(0.035, 0.0, abs(r - 0.16));                    // ring
	} else if (kind < 0.55) {
		float a = atan(p.y, p.x);
		float star = 0.11 + 0.06 * cos(a * 4.0);
		shape = smoothstep(0.02, 0.0, r - star * 0.7);                   // spark
	} else if (kind < 0.75) {
		shape = smoothstep(0.02, 0.0, r - 0.07) + smoothstep(0.02, 0.0, abs(length(p * vec2(1.0, 3.2)) - 0.17)) * 0.8; // planet
	} else {
		float z = abs(fract((p.x + 0.5) * 3.0) - 0.5) * 0.28 - 0.07;
		shape = smoothstep(0.025, 0.0, abs(p.y - z)) * step(abs(p.x), 0.3); // zigzag
	}
	vec3 base = vec3(0.025, 0.02, 0.05);
	vec3 col = mix(base, pal(h2) * 0.8, clamp(shape, 0.0, 1.0));
	ALBEDO = col;
	EMISSION = pal(h2) * clamp(shape, 0.0, 1.0) * 0.35;
	ROUGHNESS = 0.95;
}

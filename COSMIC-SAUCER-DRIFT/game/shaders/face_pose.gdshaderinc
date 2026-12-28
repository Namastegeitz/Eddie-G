// The face's movements, shared by the skin and the teeth (head space: the
// skull about 1 across, looking along -z). Colour R jaw, G mouth corner, B brow.

uniform float jaw = 0.0;        // 0 closed .. 1 wide open
uniform float smile = 0.0;      // -1 .. 1
uniform float stretch = 0.0;    // mouth pulled wide
uniform float brow = 0.0;       // -1 down .. 1 up
uniform float knit = 0.0;       // 1 angry .. -1 worried
const vec3 HINGE = vec3(0.0, -0.14, 0.12);

vec3 jaw_turn(vec3 p, float w) {
	float a = (jaw * 0.34 - 0.026) * w;
	vec3 q = p - HINGE;
	float c = cos(a);
	float s = sin(a);
	return HINGE + vec3(q.x, q.y * c + q.z * s, q.z * c - q.y * s);
}

vec3 pose(vec3 p, vec4 w) {
	p = jaw_turn(p, w.r);
	float side = sign(p.x);
	float up = smile > 0.0 ? 0.135 : 0.105;
	p += vec3(side * (0.055 * max(smile, 0.0) + 0.075 * stretch), smile * up, 0.05 * max(smile, 0.0) + 0.02 * stretch) * w.g;
	float in_out = clamp((abs(p.x) - 0.12) / 0.5, 0.0, 1.0);
	p.y += w.b * (brow * 0.085 - knit * mix(0.075, -0.045, in_out));
	p.x -= side * w.b * max(knit, 0.0) * 0.035 * (1.0 - in_out);
	return p;
}

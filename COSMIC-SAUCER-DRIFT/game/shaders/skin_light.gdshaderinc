// Light on living skin, shared by the driver's hands and face: a soft edge
// to the shadow side that turns warm (light scattering under the skin),
// light coming through thin parts, and two highlights (skin and moisture).
// Set these in fragment(): sk_sun, sk_thin, sk_wet, sk_open, sk_sss.

varying float sk_sun;   // sun reaching this spot, 0..1
varying float sk_thin;  // how thin the flesh is, 0..1
varying float sk_wet;   // strength of the wet highlight
varying float sk_open;  // ambient openness
varying vec3 sk_sss;    // colour of light that went through the skin
varying float sk_soft;  // 1 skin, 0 hard (metal, chitin)

float sk_ggx(float nh, float a) {
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

vec3 sk_diffuse(vec3 n, vec3 l) {
	float nl = dot(n, l);
	vec3 wrap = sk_sss * 0.42 * sk_soft;
	vec3 soft = clamp((vec3(nl) + wrap) / (1.0 + wrap), 0.0, 1.0);
	return soft * soft * (3.0 - 2.0 * soft) * 0.35 + soft * 0.65;
}

vec3 sk_spec(vec3 n, vec3 v, vec3 l, float rough, vec3 f0) {
	float nl = clamp(dot(n, l), 0.0, 1.0);
	vec3 h = normalize(l + v);
	float nh = clamp(dot(n, h), 0.0, 1.0);
	float fr = pow(1.0 - clamp(dot(v, h), 0.0, 1.0), 5.0);
	float a = max(rough * rough, 0.01);
	float nv = max(dot(n, v), 0.08);
	float k = a * 0.5;
	float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	vec3 s = sk_ggx(nh, a) * vis * (f0 + (1.0 - f0) * fr);
	s += sk_wet * sk_ggx(nh, 0.045) * 0.25 * (0.03 + 0.97 * fr);
	return s * nl;
}

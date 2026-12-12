shader_type spatial;
// A pilot's iris on a small dome over the eyeball (UV 0..1 across it): radial
// fibres, a warm ring round the pupil, a dark outer ring, and a pupil that
// widens and narrows with the mood. Glossy, so the scene's lights catch it.
render_mode cull_disabled;

uniform vec4 iris : source_color = vec4(0.2, 0.5, 0.9, 1.0);
uniform float glow = 0.15;
uniform float pupil = 0.36;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rr = length(p);
	float a = atan(p.y, p.x);
	float f1 = 0.5 + 0.5 * sin(a * 37.0 + sin(a * 5.0) * 2.0 + rr * 7.0);
	float f2 = 0.5 + 0.5 * sin(a * 83.0 - rr * 11.0 + sin(a * 3.0));
	float fib = mix(f1, f2, 0.45);
	// Little dark pits in the fibres.
	float pits = smoothstep(0.86, 0.98, sin(a * 13.0 + 1.3) * sin(rr * 21.0 + a * 2.0));
	vec3 base = iris.rgb;
	vec3 warm = mix(base, vec3(1.0, 0.86, 0.55), 0.4);
	float collar = smoothstep(pupil + 0.26, pupil + 0.03, rr);
	vec3 c = base * (0.7 + 0.5 * fib);
	c = mix(c, warm * (0.85 + 0.3 * fib), collar * 0.65);
	c *= 1.0 - pits * 0.35;
	c = mix(c, base * 0.22, smoothstep(0.74, 0.97, rr));
	float pu = smoothstep(pupil + 0.02, pupil - 0.02, rr);
	c = mix(c, vec3(0.008, 0.008, 0.014), pu);
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	EMISSION = base * glow * (1.0 - pu) * (0.5 + 0.8 * fib);
}

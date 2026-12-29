shader_type spatial;
// The cabin behind the pilot, far out of focus: dark padding, a strip of
// light round the hatch and a few soft lamps.
render_mode unshaded, fog_disabled;

uniform vec4 glow : source_color = vec4(0.3, 0.9, 1.0, 1.0);

float lamp(vec2 p, vec2 at, float r) { return smoothstep(r, r * 0.55, length(p - at)); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	vec3 c = mix(vec3(0.010, 0.013, 0.020), vec3(0.030, 0.040, 0.058), smoothstep(-0.6, 0.7, p.y));
	float ring = abs(length(p * vec2(1.0, 0.85) - vec2(0.0, 0.05)) - 0.44);
	c += glow.rgb * smoothstep(0.075, 0.0, ring) * 0.22;
	c += vec3(1.0, 0.55, 0.2) * lamp(p, vec2(-0.40, 0.25), 0.035) * 0.30;
	c += vec3(1.0, 0.30, 0.2) * lamp(p, vec2(-0.33, 0.30), 0.030) * 0.22;
	c += glow.rgb * lamp(p, vec2(0.38, -0.02), 0.045) * 0.25;
	c += vec3(0.4, 1.0, 0.5) * lamp(p, vec2(0.41, 0.09), 0.030) * 0.2;
	ALBEDO = c;
}

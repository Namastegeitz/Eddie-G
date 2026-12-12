shader_type spatial;
// Eye white: wet and glossy, a little darker and warmer towards its edges
// where the lids shade it, so the eye reads as a ball set in the face.

uniform vec4 sclera : source_color = vec4(0.98, 0.98, 1.0, 1.0);

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = 1.0 - pow(ndv, 0.7);
	vec3 c = sclera.rgb * (1.0 - edge * 0.32);
	c = mix(c, c * vec3(1.0, 0.84, 0.84), edge * 0.55);
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}

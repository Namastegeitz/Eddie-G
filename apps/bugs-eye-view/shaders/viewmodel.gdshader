shader_type spatial;
// First-person parts (the bug's own antennae): drawn with their view-space
// position pulled toward the camera by `depth_scale`. The screen position is
// unchanged (x/z and y/z stay the same) but they sit in front of everything,
// so they never cut into a wall you're pressed against. Lit by the scene,
// with a soft backlit glow at the silhouette (thin chitin lets light through).
render_mode skip_vertex_transform, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.4, 0.22, 0.1, 1.0);
uniform float depth_scale = 0.25;
uniform float translucency = 0.2;
// Mud flecks (Medium and up): vertex alpha marks where, 1 - alpha = mud.
uniform float mud = 0.0;
uniform vec4 mud_color : source_color = vec4(0.36, 0.28, 0.19, 1.0);

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * depth_scale;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float m = (1.0 - COLOR.a) * mud;
	ALBEDO = mix(COLOR.rgb * base_color.rgb, mud_color.rgb, m * 0.85);
	ROUGHNESS = mix(0.32, 0.85, m);
	SPECULAR = mix(0.55, 0.3, m);
	RIM = 0.25 * (1.0 - m * 0.6);
	RIM_TINT = 0.3;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	EMISSION = ALBEDO * pow(1.0 - facing, 2.0) * translucency;
}

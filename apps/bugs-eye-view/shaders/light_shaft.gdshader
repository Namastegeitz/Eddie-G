shader_type spatial;
// Fake volumetric light: an additive cone that fades toward both ends and
// toward its silhouette, so it reads as a soft beam of sunlight through air.
// (The Compatibility renderer has no volumetric fog.)
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.84, 0.6, 1.0);
uniform float intensity = 0.5;

void fragment() {
	float along = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = facing * facing;
	ALBEDO = beam_color.rgb * intensity * along * edge;
}

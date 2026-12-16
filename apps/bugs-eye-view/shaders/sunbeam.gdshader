shader_type spatial;
// A room's window sunbeam (RoomAtmosphere): like light_shaft.gdshader, an
// additive cone fading toward both ends and its silhouette (the
// Compatibility renderer has no volumetric fog), but front faces only, and
// it fades when seen end-on or up close, so looking along a beam (or
// standing in it) doesn't fog the whole view.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.84, 0.6, 1.0);
uniform float intensity = 0.5;
uniform float near_fade = 18.0;

varying vec3 axis_v;

void vertex() {
	axis_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	float along = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.45, UV.y);
	vec3 v = normalize(VIEW);
	float facing = abs(dot(normalize(NORMAL), v));
	float edge = facing * facing;
	float side_on = 1.0 - abs(dot(axis_v, v));
	float near = smoothstep(near_fade * 0.25, near_fade, length(VERTEX));
	ALBEDO = beam_color.rgb * intensity * along * edge * side_on * near;
}

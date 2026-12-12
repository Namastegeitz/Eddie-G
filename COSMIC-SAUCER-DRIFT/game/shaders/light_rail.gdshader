shader_type spatial;
// Space road guard rail (12 Dec 2026): the rail is invisible, only a faint
// Tron light wall rises off each edge, brightest at the road and gone by the
// top, with pulses of light running along it. UV.x = 0 at the road, 1 at the
// top; UV.y = metres along / 4.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 neon : source_color = vec3(0.3, 0.9, 1.0);
uniform float strength = 0.32;
uniform float flow = 0.9;     // pulses per second past a point (they run with the race)

void fragment() {
	float h = clamp(UV.x, 0.0, 1.0);
	float along = UV.y * 4.0;
	float fade = pow(1.0 - h, 2.4);
	// Fine scan lines, like a hologram.
	float scan = 0.75 + 0.25 * sin(h * 60.0 + TIME * 3.0);
	// A pulse every 40 m running along the rail.
	float p = fract(along / 40.0 - TIME * flow);
	float pulse = smoothstep(0.82, 0.97, p) * (1.0 - smoothstep(0.97, 1.0, p));
	// Softer from the side it is seen edge-on from (so it never turns into a solid band).
	float face = mix(0.35, 1.0, clamp(abs(dot(NORMAL, VIEW)) * 1.6, 0.0, 1.0));
	ALBEDO = neon * (fade * strength * scan + pulse * fade * 1.4) * face;
}

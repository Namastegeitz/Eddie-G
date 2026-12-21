shader_type spatial;
// Neon raceway guard rail (21 Dec 2026): a pane of tinted glass standing on
// the road edge, clearest face-on and brighter at a glancing angle, with a
// coloured glow along its foot and top (vertex COLOR = that stretch's neon)
// and slanted sheen stripes. UV.x = height (0 foot .. 1 top), UV.y = metres / 4.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.85, 1.0);
uniform float alpha = 0.24;

void fragment() {
	float h = UV.x;
	float along = UV.y * 4.0;
	float face = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float foot = 1.0 - smoothstep(0.0, 0.14, h);
	float top = smoothstep(0.86, 1.0, h);
	float sp = fract((along + h * 1.6) / 7.0);
	float sheen = smoothstep(0.0, 0.03, sp) * (1.0 - smoothstep(0.07, 0.12, sp));
	// Each stretch of glass is tinted by its own neon, as if lit from inside.
	vec3 pane = mix(tint, COLOR.rgb, 0.6);
	vec3 c = pane * (0.45 + 0.6 * face) + COLOR.rgb * (foot * 1.8 + top * 0.9) + vec3(0.85, 0.95, 1.0) * sheen * 0.45;
	ALBEDO = c;
	ALPHA = clamp(alpha + face * 0.25 + foot * 0.45 + top * 0.22 + sheen * 0.2, 0.0, 0.9);
}

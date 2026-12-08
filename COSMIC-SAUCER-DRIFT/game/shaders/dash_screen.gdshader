shader_type spatial;
// A cockpit display: shows one region of the dash's screen atlas (or the
// pilot portrait) as a lit screen, with faint scanlines, a glassy vignette
// and a flicker when the craft takes a hit. holo > 0: hologram look for the
// portrait (tinted, scanlines that roll, a glowing frame).
render_mode unshaded, cull_back, fog_disabled;

uniform sampler2D screen_tex : source_color, filter_linear, repeat_disable;
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform vec4 bg : source_color = vec4(0.015, 0.025, 0.04, 1.0);
uniform float energy = 1.25;
uniform float flicker = 0.0;
uniform float holo = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = uv_rect.xy + UV * uv_rect.zw;
	vec4 c = texture(screen_tex, uv);
	vec3 col = mix(bg.rgb, c.rgb, c.a);
	if (holo > 0.0) {
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec3 h = mix(c.rgb, tint.rgb * (lum * 1.5 + 0.08), 0.5 * holo);
		float roll = smoothstep(0.92, 1.0, fract(UV.y * 0.8 - TIME * 0.45));
		col = mix(bg.rgb + tint.rgb * 0.08, h, c.a);
		col *= 0.8 + 0.2 * sin(UV.y * 220.0 - TIME * 14.0);
		col += tint.rgb * roll * 0.25;
		vec2 e = min(UV, 1.0 - UV);
		col += tint.rgb * (1.0 - smoothstep(0.0, 0.035, min(e.x, e.y))) * 0.9;
	}
	col *= 0.94 + 0.06 * sin(UV.y * 420.0);
	float n = hash(floor(TIME * 28.0));
	col *= 1.0 - flicker * (0.3 + 0.7 * step(0.45, n));
	vec2 d = UV - 0.5;
	col *= 1.0 - dot(d, d) * 0.45;
	ALBEDO = col * energy;
}

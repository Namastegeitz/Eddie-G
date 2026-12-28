shader_type spatial;
// screen_glass.gdshader for Low graphics: the picture, its flicker and the
// switch-on, without the glass's reflections, dust and depth.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : source_color, filter_linear, repeat_disable;
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float energy = 1.0;
uniform float flicker = 0.0;
uniform float feed = 0.0;
uniform float power = 1.0;

varying flat float n;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	n = hash(vec2(floor(TIME * 28.0), 3.0));
}

void fragment() {
	vec2 uv = UV;
	if (flicker > 0.0) {
		uv.x += flicker * step(0.8, hash(vec2(floor(uv.y * 14.0), floor(TIME * 22.0)))) * (n - 0.5) * 0.12;
	}
	vec3 col = texture(screen_tex, uv_rect.xy + clamp(uv, 0.002, 0.998) * uv_rect.zw).rgb;
	vec2 d = uv - 0.5;
	col *= 1.0 - dot(d, d) * mix(0.22, 0.75, feed);
	if (power < 1.0) {
		float open = smoothstep(0.0, 1.0, power);
		float edge = abs(d.y) * 2.0;
		col *= step(edge, open * 1.02);
		col += tint.rgb * (1.0 - open) * smoothstep(0.08, 0.0, abs(edge - open)) * step(0.01, power) * 1.5;
	}
	col *= 1.0 - flicker * (0.25 + 0.6 * step(0.5, n));
	ALBEDO = col * energy + 0.006;
}

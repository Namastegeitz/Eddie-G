shader_type spatial;
render_mode unshaded, cull_back;
// A cabinet's screen in the walk-in arcade: the game's picture with soft
// scanlines, a slight curve at the corners and a glass sheen.

uniform sampler2D screen_tex : source_color, filter_linear;
uniform float lines = 240.0;
uniform float bright = 1.35;
uniform float on = 1.0;

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	uv = 0.5 + c * (1.0 + 0.045 * dot(c, c) * 4.0);
	vec3 col = texture(screen_tex, uv).rgb;
	float scan = 0.82 + 0.18 * sin(uv.y * lines * 3.14159);
	float vig = smoothstep(0.75, 0.25, length(c * vec2(1.0, 1.15)));
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	col = col * scan * mix(0.55, 1.0, vig) * bright * on * inside;
	// glass reflection band
	col += vec3(0.05, 0.07, 0.1) * smoothstep(0.35, 0.0, abs(c.x + c.y * 0.6 + 0.18));
	ALBEDO = col;
}

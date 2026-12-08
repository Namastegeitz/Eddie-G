shader_type spatial;
// Cockpit canopy glass seen from the seat: nearly clear, with a soft sheen
// that grows toward the edges (fresnel), a warm reflection of the dash
// lights along the bottom, fine dust specks and a few hairline scratches.
// boost brightens the dash reflection (lights flare on boost).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.65, 0.85, 1.0, 1.0);
uniform vec4 dash_tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float sheen = 1.0;
uniform float dust = 1.0;
uniform float scratches = 1.0;
uniform float boost = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float band = 0.5 + 0.5 * sin((uv.x * 1.4 + uv.y * 0.8) * 7.0 + 1.3);
	float a = sheen * (0.018 + 0.05 * fres + 0.025 * band * fres);
	vec3 col = tint.rgb;
	// warm/accent reflection of the dash along the bottom of the glass
	float low = smoothstep(0.62, 1.0, uv.y) * (0.035 + 0.09 * boost);
	col = mix(col, dash_tint.rgb, clamp(low * 6.0, 0.0, 1.0));
	a += low;
	// dust specks
	vec2 g = uv * vec2(300.0, 170.0);
	float speck = step(0.982, hash(floor(g))) * (1.0 - smoothstep(0.08, 0.45, length(fract(g) - 0.5)));
	speck *= 0.5 + 0.5 * noise(uv * 6.0);
	a += speck * 0.22 * dust;
	col = mix(col, vec3(1.0), speck * dust);
	// hairline scratches in patches
	vec2 r = mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88)) * uv;
	float rowf = r.y * 70.0;
	float row = floor(rowf);
	float on = step(0.86, hash(vec2(row, 4.7)));
	float seg = smoothstep(0.62, 0.75, noise(vec2(r.x * 5.0 + row * 3.1, row * 0.37)));
	float line = 1.0 - smoothstep(0.0, 0.05, abs(fract(rowf) - 0.5));
	float sc = on * seg * line;
	a += sc * 0.1 * scratches;
	col = mix(col, vec3(1.0), sc * scratches * 0.6);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.5);
}

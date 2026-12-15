shader_type canvas_item;
// Each bug's eyes (realism pass, Dec 2026): drawn over the 3D view, under the
// HUD, in first person on Medium and up. Values come from BugStats lens_*.
// Vignette, compound-eye hex facets toward the edges with a clear centre
// (fly), barrel distortion, colour fringe at the edges, night sight (lifted
// darks + fine grain), a tint, and ability states: sensing (scent glow at the
// edges), stink-cloud haze, firefly glow. Nothing flickers faster than 3 Hz;
// motion = 0 (reduced motion) freezes the grain.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.7;
uniform float facets = 0.0;
uniform float fringe = 0.0;
uniform float barrel = 0.0;
uniform float low_light = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sense = 0.0;
uniform vec4 sense_color : source_color = vec4(0.5, 1.0, 0.65, 1.0);
uniform float haze = 0.0;
uniform float glow = 0.0;
uniform float motion = 1.0;
uniform float aspect = 1.0;
uniform float cells = 70.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	vec2 ca = vec2(c.x * aspect, c.y);
	float r = length(ca) / max(length(vec2(0.5 * aspect, 0.5)), 0.001);
	vec2 duv = uv + c * barrel * r * r;
	float edge = smoothstep(0.42, 0.95, r);
	float border = 0.0;
	if (facets > 0.0) {
		// Hex grid in aspect-corrected space; each facet shows one sample.
		vec2 p = vec2(duv.x * aspect, duv.y) * cells;
		vec2 s = vec2(1.0, 1.7320508);
		vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
		vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
		bool first = dot(h.xy, h.xy) < dot(h.zw, h.zw);
		vec2 cell = first ? hc.xy * s : (hc.zw + 0.5) * s;
		float d = first ? length(h.xy) : length(h.zw);
		vec2 cuv = vec2(cell.x / aspect, cell.y) / cells;
		float f = clamp(edge * facets * 1.4, 0.0, 1.0);
		duv = mix(duv, cuv, f);
		border = smoothstep(0.38, 0.5, d) * f;
	}
	vec3 col;
	float o = fringe * r * r * 0.012;
	if (o > 0.0) {
		col.r = texture(screen_tex, duv + c * o).r;
		col.g = texture(screen_tex, duv).g;
		col.b = texture(screen_tex, duv - c * o).b;
	} else {
		col = texture(screen_tex, duv).rgb;
	}
	col *= 1.0 - border * 0.45;
	if (low_light > 0.0) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, col * (1.0 + (1.0 - l) * 0.9), low_light * 0.7);
		float g = hash(floor(uv * vec2(640.0, 360.0)) + floor(TIME * motion * 2.5)) - 0.5;
		col += g * 0.05 * low_light * (1.0 - l);
	}
	col *= tint.rgb;
	// Sensing: a slow scent glow creeping in from the edges (< 1 Hz).
	float pulse = 0.75 + 0.25 * sin(TIME * motion * 4.0);
	col = mix(col, col + sense_color.rgb * 0.35, sense * edge * pulse);
	col = mix(col, vec3(0.52, 0.58, 0.32), haze * 0.38);
	col += vec3(0.24, 0.28, 0.06) * glow * (1.0 - edge) * 0.22;
	float v = smoothstep(0.38, 1.05, r);
	col *= 1.0 - v * vignette;
	COLOR = vec4(col, 1.0);
}

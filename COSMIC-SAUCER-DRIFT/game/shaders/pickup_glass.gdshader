shader_type spatial;
// Glass panels of the item crate: tinted, reflective at grazing angles, a fine
// hex grid, a light sweep and a glowing "?" in the middle of each face.
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
#include "res://shaders/pickup_common.gdshaderinc"

uniform vec4 accent : source_color = vec4(0.85, 0.45, 1.0, 1.0);
uniform vec4 emblem_col : source_color = vec4(1.0, 0.92, 0.45, 1.0);
uniform float energy = 1.3;

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	pk_move(v, n, INSTANCE_ID, COLOR, TIME);
	VERTEX = v;
	NORMAL = n;
}

float seg_d(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// Distance to a question mark centred on the panel (p in -0.5..0.5, y up).
float qmark(vec2 p) {
	vec2 q = p - vec2(0.0, 0.1);
	float ring = abs(length(q) - 0.15);
	float a = atan(q.y, q.x);
	// The hook runs from the left, over the top, down to the bottom.
	if (a < -1.5708 || a > 2.8) {
		ring = 1.0;
	}
	float stem = seg_d(p, vec2(0.0, -0.05), vec2(0.0, -0.13));
	float dot_d = length(p - vec2(0.0, -0.26)) - 0.025;
	return min(min(ring, stem) - 0.045, dot_d);
}

float hex_edge(vec2 p) {
	vec2 s = vec2(1.0, 1.732);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 h = abs(g);
	return 0.5 - max(dot(h, normalize(vec2(1.0, 1.732))), h.x);
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-wv, wn);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 0.08 + 0.92 * pow(1.0 - ndv, 4.0);
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y);
	float d = qmark(p);
	float mark = 1.0 - smoothstep(0.0, 0.012, d);
	float halo = exp(-max(d, 0.0) * 22.0);
	float hex = 1.0 - smoothstep(0.0, 0.05, hex_edge(p * 9.0));
	float sweep = smoothstep(0.08, 0.0, abs(fract(p.x * 0.6 + p.y * 0.4 - TIME * 0.35) - 0.5));
	float edge = 1.0 - smoothstep(0.0, 0.06, 0.5 - max(abs(p.x), abs(p.y)));
	vec3 glass = accent.rgb * (0.45 + 0.25 * hex) * energy;
	vec3 c = mix(glass, pk_env(r) * mix(vec3(1.0), accent.rgb, 0.4), fres * 0.75) + accent.rgb * edge * energy * 1.2 + vec3(sweep * 0.35);
	c = mix(c, emblem_col.rgb * energy * 2.4, mark) + emblem_col.rgb * halo * 0.6 * energy;
	ALBEDO = c;
	ALPHA = clamp(0.58 + fres * 0.5 + mark + halo * 0.3 + edge * 0.4 + sweep * 0.2, 0.0, 1.0);
}

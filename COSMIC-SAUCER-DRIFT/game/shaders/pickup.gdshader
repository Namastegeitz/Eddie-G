shader_type spatial;
// Solid parts of the pickups (item crates, Energy Pods, Star Shards). The part
// is in the vertex colour's red channel (r * 10): 0 chrome, 1 glowing accent,
// 2 energy core, 3 crystal, 4 gold, 5 gunmetal, 6 white-hot light.
render_mode unshaded, cull_back;
#include "res://shaders/pickup_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.25, 1.0, 0.95, 1.0);
uniform vec4 accent : source_color = vec4(0.85, 0.45, 1.0, 1.0);
uniform float energy = 2.2;
uniform float dim = 0.0;

varying float part;
varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	lpos = VERTEX;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	pk_move(v, n, INSTANCE_ID, COLOR, TIME);
	VERTEX = v;
	NORMAL = n;
	lnorm = n;
	part = COLOR.r * 10.0;
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-wv, wn);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	float lit = clamp(dot(wn, normalize(sun_dir)) * 0.5 + 0.55, 0.0, 1.0);
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0 + lpos.y * 3.0);
	int p = int(part + 0.5);
	vec3 c;
	if (p == 0) {
		// Polished chrome: mostly reflection, a little cool tint.
		c = pk_env(r) * vec3(0.86, 0.9, 0.98) * (0.8 + 0.4 * fres);
	} else if (p == 1) {
		c = accent.rgb * energy * pulse * 1.4 + vec3(fres * 0.5);
	} else if (p == 2) {
		// Energy core: white-hot centre fading to the accent at the rim.
		c = mix(vec3(1.0, 0.95, 0.75) * 2.6, accent.rgb * 2.2, 1.0 - ndv) * pulse;
	} else if (p == 3) {
		// Cut crystal: glows from inside, bright facet edges, a sparkle of sun.
		float facet = 0.55 + 0.45 * clamp(normalize(lnorm).y * 0.5 + 0.5 + normalize(lnorm).x * 0.3, 0.0, 1.0);
		vec3 inner = color.rgb * energy * facet * (0.75 + 0.25 * pulse);
		c = inner + color.rgb * fres * 1.6 + pk_env(r) * 0.22 + vec3(fres * 0.55);
		c += sun_col * pow(max(dot(r, normalize(sun_dir)), 0.0), 220.0) * 9.0;
	} else if (p == 4) {
		// Gold (silver once dimmed: a Star Shard already collected).
		vec3 tint = mix(vec3(1.0, 0.74, 0.28), vec3(0.62, 0.64, 0.7), dim);
		c = pk_env(r) * tint * (1.1 + 0.6 * fres) + tint * (0.35 * lit + 0.1);
		c *= mix(1.0, 0.85, dim);
	} else if (p == 5) {
		// Gunmetal with a touch of the accent in its sheen.
		c = vec3(0.13, 0.14, 0.17) * lit + pk_env(r) * 0.32 * mix(vec3(1.0), accent.rgb, 0.25) + vec3(fres * 0.18);
	} else {
		c = mix(vec3(1.0, 0.98, 0.92), accent.rgb, 0.25) * energy * 1.6 * pulse;
	}
	ALBEDO = c;
}

// Dust devil: see-through swirling dust on the shells made by
// tools/blender/make_dust_devil.py. UV.x runs around the funnel; height and
// fade come from the shape itself (local height for the funnels, distance
// from the centre for the skirt), so nothing depends on how a second UV set
// survives the import. Two noise layers spiral around and up at different speeds; the
// silhouette is denser (you look through more dust there) and the scene's
// sun lights it, so it takes the planet's light like real dust.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 dust_color : source_color = vec4(0.93, 0.72, 0.52, 1.0);
uniform vec4 shade_color : source_color = vec4(0.38, 0.22, 0.13, 1.0);
uniform float opacity = 0.5;
uniform float swirl_speed = 0.35;   // around the column (UV.x per second)
uniform float rise_speed = 0.6;     // up the column (UV.y per second)
uniform float spiral = 0.4;         // how much the streaks lean into a spiral
uniform float wisp = 0.45;          // noise level below which there is no dust (higher = wispier)
uniform float edge_boost = 1.6;     // extra density at the silhouette
uniform float seed = 0.0;
uniform float height = 5.0;         // funnel height in local units
uniform float v_rep = 3.0;          // noise repeats up the column
uniform bool skirt = false;         // the low dust skirt around the base

varying float v_fade;
varying float v_h;

void vertex() {
	if (skirt) {
		float t = clamp((length(VERTEX.xz) - 0.25) / (1.35 - 0.25), 0.0, 1.0);
		v_h = 0.02 + 0.1 * (1.0 - t);
		v_fade = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.6, 1.0, t));
	} else {
		v_h = clamp(VERTEX.y / height, 0.0, 1.0);
		v_fade = smoothstep(0.0, 0.10, v_h) * (1.0 - smoothstep(0.72, 1.0, v_h));
	}
}

void fragment() {
	vec2 uv = vec2(UV.x, v_h * v_rep) + vec2(seed, seed * 0.37);
	vec2 a = vec2(uv.x + TIME * swirl_speed + uv.y * spiral, uv.y * 0.7 - TIME * rise_speed);
	vec2 b = vec2(uv.x * 1.7 - TIME * swirl_speed * 1.6 + uv.y * spiral * 1.5, uv.y * 1.2 - TIME * rise_speed * 1.3);
	float fine = texture(noise_tex, a).r;
	float clump = texture(noise_tex, b * 0.5).g;
	float n = fine * 0.55 + clump * 0.45;
	// clumps make some patches thick and others almost clear
	float dust = smoothstep(wisp, wisp + 0.45, n) * (0.45 + 0.9 * clump);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	// thicker toward the sides (a longer path through the dust), but fading
	// away right at the silhouette so the edges stay soft and wispy
	float rim = smoothstep(0.03, 0.4, facing);
	float thick = mix(1.0 + edge_boost, 0.55, facing);
	// denser low down where the dust is picked up, thinner as it spreads out
	float lift = mix(1.25, 0.6, v_h);
	ALBEDO = mix(shade_color.rgb, dust_color.rgb, smoothstep(0.15, 0.85, n + v_h * 0.15));
	ALPHA = clamp(dust * rim * thick * lift * v_fade * opacity, 0.0, 1.0);
}

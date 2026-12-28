shader_type spatial;
// Every solid surface of the realistic cockpit (CockpitShell) in one draw:
// the vertex colour says which material a face is made of, and this shader
// looks up its colour, finish and grain. Light is part live (sun, cabin lamp,
// sky reflections) and part baked by a path tracer into light_map (second
// UV set): R = how open to the sky a spot is, G = glow from the light strips,
// B = glow from the screens, so both glows can still change colour and flare.
// The sun is shadowed by the window posts and the cowl, worked out exactly
// (CockpitShell keeps sun_in and to_cabin up to date).
render_mode fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"

uniform sampler2D light_map : hint_default_white, filter_linear_mipmap, repeat_disable;
// Leather, brushed metal, paint, carbon: RG normal, B roughness, A shade.
uniform sampler2DArray grain : filter_linear_mipmap_anisotropic, repeat_enable;
// Per material: colour; roughness, metal, grain layer, grain size; bump, clear coat, reflection.
uniform vec4 base[10] : source_color;
uniform vec4 finish[10];
uniform vec4 extra[10];
// A craft's own hull pattern (dragon scales, hex plates, stealth seams).
uniform sampler2D pat_shade : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pat_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float pat_size = 5.0;
uniform vec4 strip_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform vec4 screen_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float strip_e = 1.0;
uniform float screen_e = 1.0;
uniform float has_light = 1.0;

varying flat int slot;
varying float sun_k;
varying float coat_v;
varying float sky_v;

void vertex() {
	slot = int(COLOR.r * 15.0 + 0.5);
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
}

void fragment() {
	vec3 lm = mix(vec3(0.6, 0.0, 0.0), texture(light_map, UV2).rgb, has_light);
	lm *= lm;
	vec4 f = finish[slot];
	vec4 x = extra[slot];
	vec4 g = texture(grain, vec3(UV * f.w, f.z));
	vec3 col = base[slot].rgb * (g.a * 2.0);
	vec2 n = (g.rg - 0.5) * 2.0 * x.x;
	float rough = clamp(f.x + (g.b - 0.5) * 0.7, 0.06, 1.0);
	if (x.w > 0.5) {
		vec2 puv = UV * pat_size;
		float s = texture(pat_shade, puv).r;
		n += (texture(pat_normal, puv).rg - 0.5) * 2.2;
		col *= 0.25 + 0.95 * s;
		rough = clamp(rough + (1.0 - s) * 0.3, 0.06, 1.0);
	}
	ALBEDO = col;
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = rough;
	METALLIC = f.y;
	SPECULAR = 0.5;
	AO = lm.r;
	AO_LIGHT_AFFECT = 0.0;
	coat_v = x.y;
	sky_v = lm.r;
	EMISSION = (col * 0.9 + 0.02) * (strip_c.rgb * lm.g * strip_e * 2.8 + screen_c.rgb * lm.b * screen_e * 2.0);
	sun_k = cabin_sun();
}

float ggx(float nh, float a) {
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// The sun stops at posts and cowl; the cabin lamp fades into corners.
	float sh = LIGHT_IS_DIRECTIONAL ? sun_k : 0.25 + 0.75 * sky_v;
	vec3 lc = LIGHT_COLOR * ATTENUATION * sh * nl;
	DIFFUSE_LIGHT += lc / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float nv = max(dot(NORMAL, VIEW), 0.05);
	float vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float fr = pow(1.0 - vh, 5.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float k = a * 0.5;
	float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	SPECULAR_LIGHT += lc * ggx(nh, a) * vis * (f0 + (1.0 - f0) * fr);
	if (coat_v > 0.0) {
		SPECULAR_LIGHT += lc * coat_v * ggx(nh, 0.01) * 0.25 * (0.04 + 0.96 * fr);
	}
}

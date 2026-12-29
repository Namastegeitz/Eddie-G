shader_type spatial;
// deck.gdshader for Low graphics: same materials, same baked light, same sun
// edge; no grain bumps, no engine lights.
render_mode unshaded, fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"
#include "cabin_lite.gdshaderinc"

uniform sampler2D light_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray grain : filter_linear_mipmap, repeat_enable;
uniform vec4 base[10] : source_color;
uniform vec4 finish[10];
uniform vec4 extra[10];
uniform sampler2D pat_shade : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float pat_size = 5.0;
uniform vec4 strip_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform vec4 screen_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float strip_e = 1.0;
uniform float screen_e = 1.0;

varying flat vec3 v_base;
varying flat vec4 v_fin;
varying flat vec2 v_ext;

void vertex() {
	int slot = int(COLOR.r * 15.0 + 0.5);
	v_base = base[slot].rgb;
	v_fin = finish[slot];
	v_ext = extra[slot].yw;
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
	cabin_n = cabin_normal(MODEL_MATRIX, NORMAL);
}

void fragment() {
	vec3 lm = texture(light_map, UV2).rgb;
	lm *= lm;
	vec4 g = texture(grain, vec3(UV * v_fin.w, v_fin.z));
	vec3 col = v_base * (g.a * 2.0);
	float rough = clamp(v_fin.x + (g.b - 0.5) * 0.7, 0.1, 1.0);
	if (v_ext.y > 0.5) {
		col *= 0.25 + 0.95 * texture(pat_shade, UV * pat_size).r;
	}
	vec3 n = normalize(cabin_n);
	vec3 sun = sun_rgb * (clamp(dot(n, sun_in), 0.0, 1.0) * cabin_sun());
	vec3 f0 = mix(vec3(0.04), col, v_fin.y);
	vec3 lamps = lamp_at(n);
	vec3 lit = col * (1.0 - v_fin.y) * (sun + air_rgb * lm.r + lamps * (0.25 + 0.75 * lm.r));
	float hl = shine(n, rough);
	if (v_ext.x > 0.0) {
		hl += v_ext.x * 2.0 * shine(n, 0.32);
	}
	lit += f0 * (sun * hl + (air_rgb * 1.6 + lamps) * lm.r);
	lit += (col * 0.9 + 0.02) * (strip_c.rgb * lm.g * strip_e * 2.8 + screen_c.rgb * lm.b * screen_e * 2.0);
	ALBEDO = lit;
}

shader_type spatial;
// The driver's flight suit in the realistic cockpit: folded cloth with the
// relief from tools/sculpt (RG normal, B open), a soft sheen at grazing
// angles as woven fabric has, sun shadowed by the window posts.
render_mode fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"

uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 cloth : source_color = vec4(0.6, 0.6, 0.65, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform vec4 screen_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float screen_e = 1.0;

varying float sun_k;
varying float open_v;
varying vec3 wn;

void vertex() {
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
	wn = normalize((to_cabin * vec4((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(relief, UV);
	t.a = clamp((t.a - 0.2) / 0.8, 0.0, 1.0);   // see sculpt.py build()
	open_v = t.b;
	vec3 col = cloth.rgb * (0.55 + 0.5 * t.b);
	col = mix(col, trim.rgb * 0.8, t.a);
	ALBEDO = col;
	NORMAL_MAP = vec3(t.rg, 1.0);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	AO = t.b;
	AO_LIGHT_AFFECT = 0.0;
	float to_screen = clamp(dot(wn, normalize(vec3(-cabin_p.x * 0.9, 0.05, -0.5))) * 0.6 + 0.4, 0.0, 1.0);
	EMISSION = col * screen_c.rgb * to_screen * to_screen * t.b * 0.25 * screen_e;
	sun_k = cabin_sun();
}

void light() {
	float sh = LIGHT_IS_DIRECTIONAL ? sun_k : 0.3 + 0.7 * open_v;
	vec3 lc = LIGHT_COLOR * ATTENUATION * sh;
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += lc * clamp(nl * 0.9 + 0.1, 0.0, 1.0) / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	SPECULAR_LIGHT += lc * clamp(nl, 0.0, 1.0) * rim * ALBEDO * 0.6;
}

shader_type spatial;
// The driver's hands and sleeves for Low graphics (driver_skin.gdshader and
// driver_suit.gdshader): the same relief and colours, mottling worked out per
// corner, one simple light.
render_mode unshaded, fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"
#include "cabin_lite.gdshaderinc"

uniform sampler2D relief : filter_linear_mipmap, repeat_disable; // RG normal, B open, A nail or trim
uniform float suit = 0.0;                // 1: a sleeve
uniform vec4 cloth : source_color = vec4(0.6, 0.6, 0.65, 1.0);
uniform vec4 trim : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform vec4 skin : source_color = vec4(0.4, 0.8, 0.35, 1.0);
uniform vec4 skin2 : source_color = vec4(0.2, 0.5, 0.25, 1.0);
uniform vec4 nail_c : source_color = vec4(0.12, 0.1, 0.09, 1.0);
uniform vec4 under : source_color = vec4(1.0, 0.3, 0.15, 1.0);
uniform float mottle = 0.38;
uniform float spots = 0.0;
uniform vec4 spot_c : source_color = vec4(0.1, 0.4, 0.15, 1.0);
uniform float spot_glow = 0.0;
uniform float glow = 0.0;
uniform float rough = 0.40;
uniform float metal = 0.0;
uniform float soft = 1.0;
uniform float bump = 1.7;
uniform vec4 press = vec4(0.0);
uniform vec3 knuckle[4];
uniform vec3 hinge[4];
uniform vec4 screen_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float screen_e = 1.0;

varying vec3 v_col;
varying vec3 v_glow;
varying vec3 cabin_t;
varying vec3 cabin_b;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 turn(vec3 p, vec3 a, float t) {
	return p * cos(t) + cross(a, p) * sin(t) + a * dot(a, p) * (1.0 - cos(t));
}

void vertex() {
	v_glow = vec3(0.0);
	if (suit > 0.5) {
		v_col = cloth.rgb;
	} else {
		vec3 op = VERTEX;
		v_col = mix(skin.rgb, skin2.rgb, smoothstep(0.35, 0.8, noise3(op * 55.0)) * mottle);
		v_col = mix(v_col, v_col * (0.7 + 0.6 * under.rgb), COLOR.b * 0.35 * soft);
		float sp = spots * smoothstep(0.52, 0.70, noise3(op * 95.0 + 3.0));
		v_col = mix(v_col, spot_c.rgb, sp);
		v_glow = v_col * glow + spot_c.rgb * sp * spot_glow;
		int k = int(COLOR.g * 4.0 + 0.5) - 1;
		if (k >= 0) {
			float a = press[k] * COLOR.r;
			VERTEX = knuckle[k] + turn(VERTEX - knuckle[k], hinge[k], a);
			NORMAL = turn(NORMAL, hinge[k], a);
			TANGENT = turn(TANGENT, hinge[k], a);
		}
	}
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
	cabin_n = cabin_normal(MODEL_MATRIX, NORMAL);
	cabin_t = cabin_normal(MODEL_MATRIX, TANGENT);
	cabin_b = cabin_normal(MODEL_MATRIX, BINORMAL);
}

void fragment() {
	vec4 t = texture(relief, UV);
	float a = clamp((t.a - 0.2) / 0.8, 0.0, 1.0);   // see sculpt.py build()
	float open = t.b;
	vec3 col = v_col;
	if (suit > 0.5) {
		col = mix(col * (0.55 + 0.5 * open), trim.rgb * 0.8, a);
	} else {
		col = mix(col, skin2.rgb * 0.75, clamp((1.0 - open) * 0.45, 0.0, 0.5) * soft);
		col = mix(col, nail_c.rgb, a * (1.0 - metal));
	}
	vec2 r = (t.rg - 0.5) * 2.0 * (suit > 0.5 ? 1.0 : bump);
	vec3 n = normalize(cabin_n + cabin_t * r.x + cabin_b * r.y);
	float nl = dot(n, sun_in);
	float s = cabin_sun();
	vec3 wrap = under.rgb * 0.42 * soft * (1.0 - suit);
	vec3 d = clamp((vec3(nl) + wrap) / (1.0 + wrap), 0.0, 1.0);
	vec3 f0 = mix(vec3(0.04), col, metal);
	vec3 lit = col * (1.0 - metal) * (sun_rgb * s * d + air_rgb * open + lamp_at(n) * (0.3 + 0.7 * open));
	lit += f0 * (sun_rgb * s * clamp(nl, 0.0, 1.0) * shine(n, mix(rough, 0.8, suit)) + air_rgb * open);
	float to_screen = clamp(dot(n, normalize(vec3(-cabin_p.x * 0.9, 0.05, -0.4))) * 0.6 + 0.4, 0.0, 1.0);
	lit += (col * 0.8 + 0.02) * screen_c.rgb * to_screen * to_screen * open * mix(0.35, 0.25, suit) * screen_e;
	ALBEDO = lit + v_glow;
}

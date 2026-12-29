shader_type spatial;
// The driver's hand (tools/sculpt/make_hands.py): sculpted relief from the
// texture, skin colours of the pilot, fingers that press and tap (bent here,
// round their knuckles). kind: skin, metal (robots) or chitin, by uniforms.
render_mode fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"
#include "skin_light.gdshaderinc"

uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable; // RG normal, B open, A nail
uniform vec4 skin : source_color = vec4(0.4, 0.8, 0.35, 1.0);
uniform vec4 skin2 : source_color = vec4(0.2, 0.5, 0.25, 1.0);   // mottling, joints
uniform vec4 nail_c : source_color = vec4(0.12, 0.1, 0.09, 1.0);
uniform vec4 under : source_color = vec4(1.0, 0.3, 0.15, 1.0);   // light through flesh
uniform float mottle = 0.38;
uniform float spots = 0.0;
uniform vec4 spot_c : source_color = vec4(0.1, 0.4, 0.15, 1.0);
uniform float spot_glow = 0.0;
uniform float glow = 0.0;
uniform float rough = 0.40;
uniform float metal = 0.0;
uniform float wet = 0.4;
uniform float soft = 1.0;
uniform float bump = 1.7;
uniform vec4 press = vec4(0.0);          // thumb, trigger finger, third, fourth (radians)
uniform vec3 knuckle[4];
uniform vec3 hinge[4];
uniform vec4 screen_c : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float screen_e = 1.0;

varying vec3 op;
varying float thin_v;
varying vec3 wn;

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
	int k = int(COLOR.g * 4.0 + 0.5) - 1;
	op = VERTEX;
	thin_v = COLOR.b;
	if (k >= 0) {
		float a = press[k] * COLOR.r;
		vec3 p0 = knuckle[k];
		VERTEX = p0 + turn(VERTEX - p0, hinge[k], a);
		NORMAL = turn(NORMAL, hinge[k], a);
		TANGENT = turn(TANGENT, hinge[k], a);
	}
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
	wn = normalize((to_cabin * vec4((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(relief, UV);
	t.a = clamp((t.a - 0.2) / 0.8, 0.0, 1.0);   // see sculpt.py build()
	float open = t.b;
	float nail = t.a * (1.0 - metal);
	float n1 = noise3(op * 55.0);
	float n2 = noise3(op * 170.0 + 7.0);
	float m = smoothstep(0.35, 0.8, n1 * 0.65 + n2 * 0.35) * mottle;
	vec3 col = mix(skin.rgb, skin2.rgb, m);
	// Creases hold colour; the flesh is redder where it is thin.
	col = mix(col, skin2.rgb * 0.75, clamp((1.0 - open) * 0.45, 0.0, 0.5) * soft);
	col = mix(col, col * (0.7 + 0.6 * under.rgb), thin_v * 0.35 * soft);
	float sp = spots * smoothstep(0.55, 0.74, noise3(op * 95.0 + 3.0) + (n2 - 0.5) * 0.12);
	col = mix(col, spot_c.rgb, sp);
	col = mix(col, nail_c.rgb, nail);
	ALBEDO = col;
	NORMAL_MAP = vec3((t.rg - 0.5) * bump + 0.5, 1.0);
	ROUGHNESS = mix(clamp(rough + (n2 - 0.5) * 0.16 + (1.0 - open) * 0.12, 0.08, 1.0), 0.22, nail);
	METALLIC = metal;
	SPECULAR = 0.45;
	AO = open;
	AO_LIGHT_AFFECT = 0.0;
	sk_open = open;
	sk_thin = thin_v;
	sk_wet = wet * (1.0 - nail) + nail * 0.7;
	sk_soft = soft;
	sk_sss = under.rgb;
	sk_sun = cabin_sun();
	// The screens light the side turned to them.
	float to_screen = clamp(dot(wn, normalize(vec3(-cabin_p.x * 0.9, 0.05, -0.35))) * 0.6 + 0.4, 0.0, 1.0);
	EMISSION = (col * 0.8 + 0.03) * screen_c.rgb * to_screen * to_screen * open * 0.35 * screen_e;
	EMISSION += col * glow + spot_c.rgb * sp * spot_glow;
}

void light() {
	float sh = LIGHT_IS_DIRECTIONAL ? sk_sun : 0.3 + 0.7 * sk_open;
	vec3 lc = LIGHT_COLOR * ATTENUATION * sh;
	DIFFUSE_LIGHT += lc * sk_diffuse(NORMAL, LIGHT) / PI;
	// Light from behind comes through the fingers.
	float back = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.4)), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * sk_sss * sk_thin * sk_soft * (back + 0.12) * (LIGHT_IS_DIRECTIONAL ? sk_sun * 0.5 : 0.2);
	SPECULAR_LIGHT += lc * sk_spec(NORMAL, VIEW, LIGHT, ROUGHNESS, mix(vec3(0.035), ALBEDO, METALLIC));
}

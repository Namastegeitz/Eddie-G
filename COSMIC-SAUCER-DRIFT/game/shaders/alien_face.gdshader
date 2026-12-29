shader_type spatial;
// A pilot's face (tools/sculpt/make_heads.py): sculpted relief, layered skin
// colour, light that goes a little way in, and a face that moves (face_pose).
render_mode shadows_disabled, fog_disabled;

#include "skin_light.gdshaderinc"
#include "face_pose.gdshaderinc"

uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 skin : source_color = vec4(0.4, 0.8, 0.35, 1.0);
uniform vec4 skin2 : source_color = vec4(0.2, 0.5, 0.25, 1.0);
uniform vec4 second : source_color = vec4(0.3, 0.1, 0.1, 1.0);
uniform vec4 bone : source_color = vec4(0.82, 0.76, 0.62, 1.0);
uniform vec4 under : source_color = vec4(1.0, 0.3, 0.15, 1.0);
uniform float second_glow = 0.0;
uniform float mottle = 0.4;
uniform float spots = 0.0;
uniform vec4 spot_c : source_color = vec4(0.1, 0.4, 0.15, 1.0);
uniform float spot_glow = 0.0;
uniform float glow = 0.0;
uniform float rough = 0.42;
uniform float metal = 0.0;
uniform float wet = 0.35;
uniform float soft = 1.0;
uniform float bump = 1.0;
uniform vec3 mouth = vec3(-0.46, -0.6, 0.3);   // height, depth of the lips, half width
uniform float snout = 0.0;
uniform float flush = 0.0;               // blood in the face: hits, cheering

varying vec3 op;
varying float thin_v;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX;
	thin_v = COLOR.a;
	float a = -(jaw * 0.34 - 0.026) * COLOR.r;
	NORMAL.yz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * NORMAL.yz;
	VERTEX = pose(VERTEX, COLOR);
}

void fragment() {
	vec4 t = texture(relief, UV);
	t.a = clamp((t.a - 0.2) / 0.8, 0.0, 1.0);   // see sculpt.py build()
	float open = t.b;
	float n1 = noise3(op * 5.0);
	float n2 = noise3(op * 21.0 + 7.0);
	float m = smoothstep(0.35, 0.85, n1 * 0.6 + n2 * 0.4 + (1.0 - open) * 0.25 + max(op.y - 0.45, 0.0) * 0.25) * mottle;
	vec3 col = mix(skin.rgb, skin2.rgb, m);
	col = mix(col, skin2.rgb * 0.7, clamp((1.0 - open) * 0.6, 0.0, 0.65) * soft);
	// Warmer on nose, cheeks and chin, where blood is near.
	float warm = smoothstep(-0.2, -0.9, op.z) * smoothstep(0.35, -0.1, op.y) * (0.16 + 0.3 * flush);
	col = mix(col, col * (0.55 + 0.9 * under.rgb), clamp(warm + thin_v * 0.3, 0.0, 0.7) * soft);
	float sp = spots * smoothstep(0.60, 0.72, noise3(op * 6.5 + 3.0) + (n2 - 0.5) * 0.10) * smoothstep(-0.95, -0.25, op.z + abs(op.x) * 0.4 + max(op.y, 0.0) * 0.5);
	col = mix(col, spot_c.rgb, sp);
	float two = clamp(t.a / 0.8, 0.0, 1.0);
	float bn = smoothstep(0.88, 0.97, t.a);
	col = mix(col, second.rgb * (0.75 + 0.5 * n2), two * (1.0 - bn));
	col = mix(col, bone.rgb * (0.7 + 0.45 * open), bn);
	// Inside the mouth: wet, red, dark towards the throat.
	vec3 mq = (op - vec3(0.0, mouth.x + 0.01, mouth.y + mix(0.30, 0.02, snout))) / vec3(mouth.z * 0.88, 0.115, 0.24);
	float inside = smoothstep(1.22, 1.08, length(mq)) * soft;
	col = mix(col, mix(vec3(0.20, 0.035, 0.04), vec3(0.012, 0.003, 0.004), smoothstep(-0.7, 0.4, mq.z)), inside);
	open = mix(open, 0.35, inside);
	ALBEDO = col;
	NORMAL_MAP = vec3((t.rg - 0.5) * bump + 0.5, 1.0);
	ROUGHNESS = clamp(mix(rough + (n2 - 0.5) * 0.18 + (1.0 - open) * 0.10, 0.28, max(two * 0.7, bn)), 0.08, 1.0);
	METALLIC = metal * (1.0 - two * 0.8);
	SPECULAR = 0.45;
	AO = open;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = col * glow * (0.5 + 0.8 * thin_v) + spot_c.rgb * sp * spot_glow + second.rgb * two * (1.0 - bn) * second_glow;
	sk_open = open;
	sk_thin = thin_v;
	sk_wet = wet + 0.5 * two * soft;
	sk_soft = soft * (1.0 - bn);
	sk_sss = under.rgb;
	sk_sun = 1.0;
}

void light() {
	// Hollows keep the light out even from the side.
	float hollow = mix(0.25, 1.0, smoothstep(0.1, 0.65, sk_open));
	vec3 lc = LIGHT_COLOR * ATTENUATION * hollow;
	DIFFUSE_LIGHT += lc * sk_diffuse(NORMAL, LIGHT) / PI;
	float back = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * sk_sss * sk_thin * sk_soft * back * 0.5;
	SPECULAR_LIGHT += lc * sk_spec(NORMAL, VIEW, LIGHT, ROUGHNESS, mix(vec3(0.035), ALBEDO, METALLIC));
}

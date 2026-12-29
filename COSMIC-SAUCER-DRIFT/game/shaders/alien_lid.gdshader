shader_type spatial;
// Both eyelids of one eye: a ball a hair bigger than the eye, cut away
// between the lids. top and low say where their edges are (1 = the top of
// the eye, -1 = its bottom); tilt slants the upper one (angry or worried).
render_mode shadows_disabled, fog_disabled;

#include "skin_light.gdshaderinc"

uniform float top = 0.7;
uniform float low = -0.6;
uniform float tilt = 0.0;
uniform float lash = 0.0;
uniform vec4 skin : source_color = vec4(0.4, 0.8, 0.35, 1.0);
uniform vec4 skin2 : source_color = vec4(0.2, 0.5, 0.25, 1.0);
uniform vec4 under : source_color = vec4(1.0, 0.3, 0.15, 1.0);
uniform float rough = 0.42;
uniform float wet = 0.5;
uniform float metal = 0.0;
uniform float soft = 1.0;

varying vec3 op;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	op = normalize(VERTEX);
}

void fragment() {
	float x = op.x;
	float arch = 1.0 - x * x * 0.75;
	float t = mix(-0.12, top, 1.0) * arch + tilt * x;
	float l = low * arch;
	t = max(t, l);
	float dt = op.y - t;
	float dl = l - op.y;
	if (dt < 0.0 && dl < 0.0) {
		discard;
	}
	float d = dt >= 0.0 ? dt : dl;
	float rim = smoothstep(0.075, 0.0, d);
	float folds = 0.5 + 0.5 * sin(d * 70.0 + x * 5.0 + hash(floor(op.xy * 30.0)) * 0.6);
	vec3 col = mix(skin.rgb * 0.85, skin2.rgb, 0.35 + 0.25 * folds);
	col = mix(col, skin2.rgb * 0.5 + under.rgb * 0.10, rim * 0.8);
	float line = smoothstep(0.035 + 0.05 * lash, 0.0, d) * (dt >= 0.0 ? 0.55 + 0.45 * lash : 0.25);
	col = mix(col, vec3(0.015, 0.012, 0.015), line);
	ALBEDO = col;
	vec3 up = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(NORMAL + normalize(up) * ((dt >= 0.0 ? -1.0 : 1.0) * rim * 0.8 + cos(d * 70.0 + x * 5.0) * 0.16));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	sk_open = 0.8;
	sk_thin = 0.5;
	sk_wet = wet;
	sk_soft = soft;
	sk_sss = under.rgb;
	sk_sun = 1.0;
}

void light() {
	vec3 lc = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += lc * sk_diffuse(NORMAL, LIGHT) / PI;
	SPECULAR_LIGHT += lc * sk_spec(NORMAL, VIEW, LIGHT, ROUGHNESS, mix(vec3(0.035), ALBEDO, METALLIC));
}

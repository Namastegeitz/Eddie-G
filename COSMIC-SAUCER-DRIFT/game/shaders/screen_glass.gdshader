shader_type spatial;
// A display of the realistic cockpit: the picture sits a few millimetres
// behind real glass. The glass mirrors the sky a little, catches the sun
// (shadowed by the window posts), and carries dust and finger marks that
// only show where light crosses them. Hits make the picture tear and flicker.
// feed > 0: the pilot camera: slight noise and lens shading instead of
// drawn instruments.
render_mode fog_disabled, shadows_disabled;

#include "cabin_sun.gdshaderinc"

uniform sampler2D screen_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D marks : filter_linear_mipmap, repeat_enable, hint_default_black; // R smears, G dust
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform vec2 aspect = vec2(1.0, 1.0);     // screen size in the cabin
uniform float energy = 1.0;
uniform float flicker = 0.0;
uniform float feed = 0.0;
uniform float power = 1.0;                // 0 off, 1 on: the switch-on sweep

varying float sun_k;
varying float smear;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	cabin_p = cabin_pos(MODEL_MATRIX, VERTEX);
}

void fragment() {
	// The picture lies 4 mm under the glass.
	vec3 vt = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vec2 uv = UV - vec2(vt.x, -vt.y) / max(vt.z, 0.3) * 0.004 / aspect;
	float n = hash(vec2(floor(TIME * 28.0), 3.0));
	float band = step(0.8, hash(vec2(floor(uv.y * 14.0), floor(TIME * 22.0))));
	uv.x += flicker * band * (n - 0.5) * 0.12;
	vec2 in_glass = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	vec2 tuv = uv_rect.xy + clamp(uv, 0.002, 0.998) * uv_rect.zw;
	vec4 c = texture(screen_tex, tuv);
	vec3 col = c.rgb * in_glass.x * in_glass.y;
	vec2 d = uv - 0.5;
	if (feed > 0.0) {
		float g = hash(floor(uv * 190.0) + floor(TIME * 20.0));
		col += (g - 0.5) * 0.035;
		col *= 1.0 - dot(d, d) * 0.75;
		col += tint.rgb * smoothstep(0.985, 1.0, fract(uv.y * 0.5 - TIME * 0.11)) * 0.05;
	} else {
		col *= 1.0 - dot(d, d) * 0.22;
	}
	// Switching on: a line that opens into the picture.
	float open = smoothstep(0.0, 1.0, power);
	float edge = abs(d.y) * 2.0;
	col *= step(edge, open * 1.02);
	col += tint.rgb * (1.0 - open) * smoothstep(0.08, 0.0, abs(edge - open)) * step(0.01, power) * 1.5;
	col *= 1.0 - flicker * (0.25 + 0.6 * step(0.5, n));
	vec4 mk = texture(marks, UV * aspect * 2.6);
	smear = mk.r;
	ALBEDO = vec3(0.006, 0.007, 0.009) + mk.g * 0.05;
	ROUGHNESS = 0.07 + mk.r * 0.3;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	EMISSION = col * energy;
	sun_k = cabin_sun();
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float sh = LIGHT_IS_DIRECTIONAL ? sun_k : 0.15;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	float tight = pow(nh, 900.0) * 14.0;
	float wide = pow(nh, 22.0) * smear * 0.6;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sh * nl * (tight * fr + wide * 0.035);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * sh * nl / PI;
}

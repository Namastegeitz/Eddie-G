shader_type spatial;
// Teeth, gums and tongue, placed inside a pilot's mouth and moved with the jaw.
render_mode shadows_disabled, fog_disabled;

#include "face_pose.gdshaderinc"

uniform vec3 at = vec3(0.0, -0.46, -0.6);
uniform vec3 scale = vec3(0.3);
uniform vec4 tooth : source_color = vec4(0.80, 0.76, 0.64, 1.0);
uniform vec4 gum : source_color = vec4(0.42, 0.10, 0.12, 1.0);
uniform vec4 tongue : source_color = vec4(0.62, 0.20, 0.22, 1.0);

varying float deep;

void vertex() {
	vec3 p = at + VERTEX * scale;
	deep = VERTEX.z;
	VERTEX = jaw_turn(p, COLOR.r) + vec3(0.0, 0.0, 0.0);
}

void fragment() {
	vec3 c = mix(tooth.rgb, gum.rgb, COLOR.g);
	c = mix(c, tongue.rgb, COLOR.b);
	float dark = smoothstep(1.1, 0.0, deep) * smoothstep(-0.05, 0.35, jaw + 0.18);
	ALBEDO = c * dark;
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	AO = dark;
	AO_LIGHT_AFFECT = 0.6;
}

shader_type spatial;
// The 3D letters that rise out of the front screen's ground (RisingWords):
// a glowing face that runs from one colour at the ground to another at the
// top, darker metal sides, heat where a letter breaks the surface, and a
// glint that sweeps across now and then. Anything below the ground is cut.
render_mode cull_back;

uniform vec3 low_col : source_color = vec3(1.0, 0.2, 0.6);
uniform vec3 top_col : source_color = vec3(1.0, 0.8, 0.14);
uniform float ground_y = -1.5;
uniform float tall = 1.0;       // height of the block of words above the ground
uniform float heat = 1.0;       // 1 while rising, cools to a little
uniform float sweep = -9.0;     // world x of the glint

varying vec3 wpos;
varying vec3 lnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lnrm = NORMAL;
}

void fragment() {
	float up = wpos.y - ground_y;
	if (up < 0.0) {
		discard;
	}
	float face = step(0.7, abs(lnrm.z));
	vec3 col = mix(low_col, top_col, smoothstep(0.05, 0.95, up / max(tall, 0.01)));
	float hot = exp(-up * 7.0) * heat;
	float glint = exp(-pow((wpos.x + wpos.y * 0.5 - sweep) * 2.6, 2.0));
	ALBEDO = mix(col * 0.25, col * 0.3, face);
	METALLIC = 0.35;
	ROUGHNESS = 0.35;
	EMISSION = col * mix(0.14, 1.05, face) + vec3(1.0, 0.45, 0.12) * hot * 1.8 + vec3(1.0) * glint * face * 0.7;
}

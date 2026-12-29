shader_type spatial;
// What a pilot wears (hat, goggles, scarf...): colour per vertex; alpha says
// what it is made of (0 cloth, 0.35 metal, 0.7 glass, 1 light), + half: in
// the pilot's own trim colour. UV.x holds how open the spot is.
render_mode shadows_disabled, fog_disabled;

uniform vec4 trim : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;

varying vec3 op;
varying flat float code;
varying flat vec3 base;

void vertex() {
	op = VERTEX;
	float own = step(0.45, COLOR.a);
	code = (COLOR.a - own * 0.5) * 2.5;
	base = own > 0.5 ? trim.rgb : COLOR.rgb;
}

void fragment() {
	float glass = step(0.6, code) * step(code, 0.8);
	float metal = step(0.25, code) * step(code, 0.5);
	float lamp = step(0.9, code);
	float cloth = 1.0 - max(max(glass, metal), lamp);
	vec4 w = texture(weave, op.xy * 2.2 + op.z * 1.3);
	ALBEDO = base * mix(1.0, w.a * 2.0, cloth * 0.6) * (1.0 - lamp * 0.6);
	NORMAL = normalize(NORMAL + vec3(w.rg - 0.5, 0.0) * cloth * 0.7);
	ROUGHNESS = cloth * 0.85 + metal * 0.28 + glass * 0.06 + lamp * 0.3;
	METALLIC = metal + glass * 0.4;
	AO = UV.x;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = base * lamp * 2.4;
}

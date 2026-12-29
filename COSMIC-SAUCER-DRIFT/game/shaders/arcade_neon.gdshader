shader_type spatial;
render_mode unshaded, cull_back;
// Neon strips and lit signs in the walk-in arcade: the vertex colour, brightened
// so the glow (when on) picks it up.

uniform float boost = 1.5;

void fragment() {
	ALBEDO = COLOR.rgb * boost;
}

// Title logo: a bright glint that sweeps across the letters (on load, then
// every few seconds) and faint moving scanlines, like a hologram sign.
shader_type canvas_item;

uniform float sweep = -1.0;          // glint position across the label, 0..1 (driven by a tween)
uniform float width_px = 900.0;      // label width in its own units
uniform vec4 glint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float scan = 0.10;           // scanline darkness

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec4 c = COLOR * texture(TEXTURE, UV);
	float x = lp.x / width_px - lp.y * 0.0012;
	float band = exp(-pow((x - sweep) * 7.0, 2.0));
	c.rgb += glint.rgb * band * 0.85 * c.a;
	float lines = 0.5 + 0.5 * sin(FRAGCOORD.y * 1.7 - TIME * 6.0);
	c.rgb *= 1.0 - scan * lines;
	COLOR = c;
}

// Menu post effects drawn over the 3D backdrop: a soft vignette and light,
// moving film grain (bloom comes from the scene's glow). No screen read, so
// it costs one cheap full-screen pass.
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform float vignette = 0.45;   // darkness at the corners
uniform float grain = 0.035;     // grain strength (0 = off)
uniform vec2 size = vec2(1280.0, 720.0);

void fragment() {
	vec2 d = (UV - 0.5) * vec2(size.x / max(size.y, 1.0), 1.0);
	float v = smoothstep(0.38, 1.1, length(d)) * vignette;
	float n = fract(sin(dot(floor(FRAGCOORD.xy * 0.75) + fract(TIME * 23.0) * vec2(91.7, 43.1), vec2(12.9898, 78.233))) * 43758.5453);
	float g = (n - 0.5) * grain * 2.0;
	float a = clamp(v + abs(g), 0.0, 1.0);
	COLOR = vec4(vec3(g > 0.0 ? abs(g) / max(a, 1e-4) : 0.0), a);
}

// Light for the Low graphics versions of the cockpit's surfaces: the same sun,
// posts' cowl and baked glow, added up here in one go instead of through the
// engine's full lighting (CockpitShell keeps these up to date).

uniform vec3 sun_rgb = vec3(1.0);         // colour x strength, linear
uniform vec3 air_rgb = vec3(0.1);         // light from all around
uniform vec3 lamp_rgb = vec3(0.0);        // the lamp over the console
uniform vec4 lamp_pos = vec4(0.0, -0.3, -0.7, 1.4);   // place and reach, cabin units
uniform vec3 dome_rgb = vec3(0.0);        // the light behind the pilot's head
uniform vec4 dome_pos = vec4(0.0, 0.25, 0.1, 2.6);
uniform float cabin_scale = 1.0;          // metres per cabin unit

varying vec3 cabin_n;

// In vertex(), after cabin_p.
vec3 cabin_normal(mat4 model, vec3 n) {
	return (to_cabin * vec4((model * vec4(n, 0.0)).xyz, 0.0)).xyz;
}

vec3 one_lamp(vec3 n, vec4 at, vec3 rgb) {
	vec3 d = at.xyz - cabin_p;
	float r = max(length(d), 0.05);
	float q = r / at.w;
	q *= q;
	q = clamp(1.0 - q * q, 0.0, 1.0);
	return rgb * (q * q / (r * cabin_scale)) * clamp(dot(n, d / r), 0.0, 1.0);
}

vec3 lamp_at(vec3 n) {
	return one_lamp(n, lamp_pos, lamp_rgb) + one_lamp(n, dome_pos, dome_rgb);
}

// Highlight strength for a finish; also tells how much sky it mirrors.
float shine(vec3 n, float rough) {
	vec3 v = normalize(-cabin_p);
	float a = max(rough * rough, 0.02);
	float p = 2.0 / (a * a) - 1.0;
	return pow(clamp(dot(n, normalize(v + sun_in)), 0.0, 1.0), min(p, 200.0)) * (min(p, 200.0) + 2.0) * 0.125;
}

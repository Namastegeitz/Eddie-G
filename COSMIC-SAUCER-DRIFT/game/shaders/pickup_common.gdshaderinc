// Shared by pickup.gdshader and pickup_glass.gdshader (item crates, Energy
// Pods, Star Shards). Instances spin and bob on the GPU; parts marked in the
// vertex colour (g != 0.5) also turn on their own, like gyro rings.
// Reflections come from a small studio environment worked out here (the
// track's sky colours, its sun and two soft light bands), so metal and glass
// read the same on every graphics tier, with or without sky reflections.

uniform float spin = 2.0;
uniform float tumble = 0.0;
uniform float bob = 0.25;
uniform float part_spin = 2.5;
uniform vec3 env_top : source_color = vec3(0.10, 0.12, 0.28);
uniform vec3 env_horizon : source_color = vec3(0.55, 0.45, 0.62);
uniform vec3 env_ground : source_color = vec3(0.05, 0.05, 0.08);
uniform vec3 sun_dir = vec3(0.4, 0.75, 0.5);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);

mat3 pk_rot_y(float a) { return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a))); }
mat3 pk_rot_x(float a) { return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a))); }

void pk_move(inout vec3 v, inout vec3 n, int inst, vec4 col, float t) {
	float ph = float(inst) * 1.7;
	float own = (col.g - 0.5) * 2.0 * part_spin;
	if (abs(own) > 0.001) {
		mat3 pr = pk_rot_y(t * own + ph);
		v = pr * v;
		n = pr * n;
	}
	mat3 r = pk_rot_y(t * spin + ph) * pk_rot_x(t * tumble + ph);
	v = r * v + vec3(0.0, sin(t * 3.0 + ph) * bob, 0.0);
	n = r * n;
}

vec3 pk_env(vec3 r) {
	float y = r.y;
	vec3 c = mix(env_horizon, env_top, smoothstep(0.0, 0.7, y));
	c = mix(env_ground, c, smoothstep(-0.3, 0.02, y));
	// Soft studio light: a wide band above, a thin one at the horizon, a side strip.
	float band = smoothstep(0.09, 0.0, abs(y - 0.5)) * 1.1 + smoothstep(0.035, 0.0, abs(y - 0.1)) * 0.6;
	float strip = smoothstep(0.1, 0.0, abs(r.x - 0.6)) * smoothstep(-0.1, 0.35, y) * 0.7;
	c += vec3(band + strip);
	// A soft fill so metal never goes black on a dark sky.
	c += vec3(0.1, 0.1, 0.12) + env_horizon * 0.15;
	c += sun_col * pow(max(dot(r, normalize(sun_dir)), 0.0), 90.0) * 7.0;
	return c;
}

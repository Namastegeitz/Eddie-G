shader_type canvas_item;
// The real Earth, drawn per pixel for free flight, the jump-in dive and the
// home screen: each pixel inside the sphere is turned back into a latitude /
// longitude (the same projection as globe.gdshader and EarthView.project())
// and looked up in NASA's Blue Marble map (assets/world/earth/earth.jpg).
// Close in, a sharper NASA picture of one jungle (detail_tex, covering
// detail_box) fades in over the world map. Light from the upper left, a blue
// haze towards the edge, and an atmosphere glow outside the sphere.

uniform sampler2D earth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : source_color, filter_linear_mipmap;
uniform vec4 detail_box = vec4(-8.0, -8.0, 8.0, 8.0);   // lon min, lat min, lon max, lat max (degrees)
uniform float detail_amount = 0.0;
uniform float lon0 = 0.0;          // longitude at the centre (radians)
uniform float tilt = 0.0;          // latitude at the centre (radians)
uniform vec2 rect_size = vec2(720.0, 720.0);
uniform vec2 centre = vec2(0.5, 0.5);   // the sphere's centre, as a fraction of the rect
uniform float radius_px = 300.0;
uniform float glow = 1.0;


void fragment() {
	vec2 p = UV * rect_size - centre * rect_size;
	float R = max(radius_px, 1.0);
	vec2 q = p / R;
	float d = length(q);
	float px = 1.0 / R;
	float halo = exp(-max(d - 1.0, 0.0) * 9.0) * 0.55 * glow * smoothstep(1.0 - px, 1.0 + px * 2.0, d);
	vec4 outside = vec4(0.43, 0.7, 1.0, halo);
	if (d >= 1.0 + px) {
		COLOR = outside;
	} else {
		float z = sqrt(max(0.0, 1.0 - d * d));
		vec3 v = vec3(q.x, -q.y, z);
		float ct = cos(tilt);
		float st = sin(tilt);
		vec3 w = vec3(v.x, v.y * ct + v.z * st, -v.y * st + v.z * ct);
		float la = asin(clamp(w.y, -1.0, 1.0));
		float lo = atan(w.x, w.z) + lon0;
		vec2 uv_c = vec2(lo / (2.0 * PI) + 0.5, 0.5 - la / PI);
		vec2 uv = vec2(fract(uv_c.x), clamp(uv_c.y, 0.001, 0.999));
		vec3 col = textureGrad(earth_tex, uv, dFdx(uv_c), dFdy(uv_c)).rgb;
		if (detail_amount > 0.0) {
			float lond = mod(degrees(lo) + 180.0, 360.0) - 180.0;
			float latd = degrees(la);
			vec2 duv = vec2((lond - detail_box.x) / (detail_box.z - detail_box.x), (detail_box.w - latd) / (detail_box.w - detail_box.y));
			vec2 e = min(duv, vec2(1.0) - duv);
			float f = smoothstep(0.0, 0.12, min(e.x, e.y)) * detail_amount;
			if (f > 0.0) {
				col = mix(col, texture(detail_tex, clamp(duv, 0.0, 1.0)).rgb, f);
			}
		}
		float edge_t = 1.0 - z;
		float hz = edge_t * edge_t * edge_t * 0.6;
		vec3 L = normalize(vec3(-0.45, 0.5, 0.74));
		float k = (0.42 + 0.58 * sqrt(z)) * (0.78 + 0.32 * max(dot(v, L), 0.0)) * (1.0 - hz);
		col = col * k + vec3(0.47, 0.7, 1.0) * hz;
		float edge = 1.0 - smoothstep(1.0 - px * 1.5, 1.0 + px * 0.5, d);
		COLOR = mix(outside, vec4(col, 1.0), edge);
	}
}

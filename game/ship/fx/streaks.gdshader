shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Motes hanging in the air around the camera. They are fixed in the world (the box wraps), so they show true speed.
// VERTEX: home position in the unit box, UV: quad corner, UV2.x: random.

uniform vec3 tint : source_color = vec3(0.85, 0.8, 1.0);
uniform vec3 offset;      // camera position / box, wrapped
uniform vec3 travel;      // world velocity, m/s
uniform float box = 90.0;
uniform float shutter = 0.012;
uniform float strength = 0.4;

varying float a;
varying vec2 q;

void vertex() {
	vec3 p = (fract(VERTEX - offset) - 0.5) * box;
	float v = length(travel);
	vec3 dir = v > 0.5 ? travel / v : vec3(0.0, 1.0, 0.0);
	float d = length(p);
	vec3 side = cross(dir, p);
	float off_axis = length(side);
	side /= max(off_axis, 0.001);
	float px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = max(0.014, px * 0.75); // never thinner than a pixel, or it breaks up into dashes
	float l = max(v * shutter * (0.6 + 0.8 * UV2.x), w);
	q = UV * 2.0 - 1.0;
	// nothing in your face, nothing popping at the edge of the box
	a = smoothstep(2.5, 7.0, off_axis) * smoothstep(0.5, 0.3, d / box) * (0.3 + 0.7 * UV2.x) * min(0.014 / px + 0.6, 1.0);
	VERTEX = mat3(VIEW_MATRIX) * (p + dir * q.y * l * 0.5 + side * q.x * w);
}

void fragment() {
	float k = (1.0 - q.x * q.x) * (0.5 - 0.5 * q.y) * smoothstep(-1.0, -0.85, q.y); // bright end leads
	ALBEDO = tint * max(a * strength * k * 1.6, 0.0);
	ALPHA = 1.0;
}

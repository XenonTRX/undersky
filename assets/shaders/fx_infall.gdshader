shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Motes spiralling into the Undertow well; gives the flat lens some depth. UV2.y = mote index.
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.55, 1.0, 0.88);
uniform float born;
uniform float life = 3.0;
uniform float radius = 90.0;
varying flat float v_a;

vec3 path(vec3 axis, vec3 start, float q) {
	float r = radius * pow(1.0 - q, 0.7);
	float turn = q * q * 5.5;
	return (start * cos(turn) + cross(axis, start) * sin(turn)) * r;
}

void vertex() {
	float id = UV2.y;
	vec3 h = h3(id * 3.17);
	float age = now - born;
	float q = fract(h.x + age * mix(0.45, 1.0, h.y));
	vec3 up = normalize(vec3(0.25, 1.0, 0.15) + (h3(id * 1.31) - 0.5) * 0.9);
	vec3 start = normalize(cross(up, ball(id)));
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 a = (VIEW_MATRIX * vec4(c + path(up, start, max(q - 0.035 - 0.05 * q, 0.0)), 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(c + path(up, start, q), 1.0)).xyz;
	vec3 p = mix(a, b, UV.x);
	float pixel = 2.0 * max(-p.z, 0.1) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX = p + normalize(cross(b - a, p)) * UV.y * max(0.16, pixel * 0.9) * 2.0;
	v_a = smoothstep(0.0, 0.2, q) * smoothstep(1.0, 0.9, q) * smoothstep(0.0, 0.1, age / life) * (1.0 - smoothstep(0.9, 1.0, age / life)) * through_haze(length(p));
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = (color * exp(-UV.y * UV.y * 4.0) + vec3(0.8) * exp(-UV.y * UV.y * 20.0)) * UV.x * 3.0 * v_a;
	ALPHA = 1.0;
}

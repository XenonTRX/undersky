shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// A whole burst of streaking sparks per instance.
// col0 velocity of what was hit | col1 main direction * speed | col2 spread (0 jet .. 1 all round), size, gravity
// custom: birth, life, seed, drag
#include "res://assets/shaders/fx_common.gdshaderinc"

varying flat vec3 v_col;
varying flat float v_k;

void vertex() {
	float id = UV2.y;
	float seed = INSTANCE_CUSTOM.z * 91.7 + id * 1.731;
	vec3 h = h3(seed + 5.3);
	float life = INSTANCE_CUSTOM.y * mix(0.35, 1.0, h.x);
	float age = now - INSTANCE_CUSTOM.x;
	float k = age / max(life, 0.001);
	float speed = length(MODEL_MATRIX[1].xyz);
	vec3 dir = normalize(MODEL_MATRIX[1].xyz / max(speed, 0.001) + ball(seed) * MODEL_MATRIX[2].x * mix(0.4, 1.6, h.y));
	speed *= mix(0.25, 1.0, h.y * h.y);
	float drag = INSTANCE_CUSTOM.w;
	float t1 = max(age, 0.0);
	float t0 = max(t1 - mix(0.05, 0.02, clamp(k, 0.0, 1.0)), 0.0);
	vec3 g = vec3(0.0, -MODEL_MATRIX[2].z * 0.5, 0.0);
	vec3 org = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * t1;
	vec3 a = org + dir * speed * (1.0 - exp(-drag * t0)) / drag + g * t0 * t0;
	vec3 b = org + dir * speed * (1.0 - exp(-drag * t1)) / drag + g * t1 * t1;
	vec3 va = (VIEW_MATRIX * vec4(a, 1.0)).xyz;
	vec3 vb = (VIEW_MATRIX * vec4(b, 1.0)).xyz;
	vec3 axis = normalize(vb - va + vec3(0.0001, 0.0, 0.0));
	vec3 p = mix(va, vb, UV.x);
	float pixel = 2.0 * max(-p.z, 0.1) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = max(MODEL_MATRIX[2].y * mix(0.5, 1.3, h.z) * (1.0 - k * 0.7), pixel * 1.2);
	VERTEX = p + normalize(cross(axis, p)) * UV.y * w * 2.0 + axis * (UV.x * 2.0 - 1.0) * w;
	v_col = COLOR.rgb * through_haze(length(p));
	v_k = k;
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float y = UV.y * UV.y;
	float x = smoothstep(0.0, 0.7, UV.x) * smoothstep(1.0, 0.85, UV.x);
	float cool = 1.0 - v_k;
	vec3 body = mix(v_col * vec3(1.0, 0.45, 0.25), v_col, cool);
	ALBEDO = (body * exp(-y * 4.0) * (1.0 - y) * 2.4 + mix(v_col, vec3(1.0), 0.8) * exp(-y * 22.0) * 7.0 * cool) * x * sqrt(cool);
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Lightning between two points; re-strikes along a new path several times while it lives.
// origin start | col0 end - start | col1 width, jaggedness in metres, re-strikes per second | custom: birth, life, seed, intensity
#include "res://assets/shaders/fx_common.gdshaderinc"

varying flat vec3 v_col;
varying flat float v_k;

vec3 wander(float u, float seed) {
	vec3 o = vec3(0.0);
	float amp = 1.0;
	float f = 4.0;
	for (int i = 0; i < 4; i++) {
		float x = u * f;
		float s = seed + float(i) * 17.0;
		o += mix(h3(floor(x) + s) - 0.5, h3(floor(x) + 1.0 + s) - 0.5, fract(x)) * amp;
		amp *= 0.55; f *= 2.3;
	}
	return o;
}

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float k = age / max(INSTANCE_CUSTOM.y, 0.001);
	float seed = floor(INSTANCE_CUSTOM.z * 100.0) + floor(max(age, 0.0) * MODEL_MATRIX[1].z) * 7.0 + UV2.x * 31.0;
	vec3 run = MODEL_MATRIX[0].xyz;
	float u = UV.x;
	float pin = smoothstep(0.0, 0.12, u) * (UV2.x < 0.5 ? smoothstep(1.0, 0.88, u) : 1.0);
	float du = 0.012;
	vec3 jag = wander(u, seed) * MODEL_MATRIX[1].y * pin;
	vec3 jag2 = wander(u + du, seed) * MODEL_MATRIX[1].y * pin;
	float reach = u;
	if (UV2.x > 0.5) { // side branches: leave the trunk part way and give up early
		float from = h1(seed) * 0.6;
		vec3 trunk = wander(from, seed - UV2.x * 31.0) * MODEL_MATRIX[1].y;
		vec3 away = ball(seed + 3.0) * length(run) * 0.22;
		vec3 base = run * from + trunk;
		jag = base + away * u + wander(u, seed) * MODEL_MATRIX[1].y * 0.35 * u - run * u;
		jag2 = base + away * (u + du) + wander(u + du, seed) * MODEL_MATRIX[1].y * 0.35 * (u + du) - run * (u + du);
	}
	vec3 p = MODEL_MATRIX[3].xyz + run * u + jag;
	vec3 q = MODEL_MATRIX[3].xyz + run * (u + du) + jag2;
	vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 vq = (VIEW_MATRIX * vec4(q, 1.0)).xyz;
	float pixel = 2.0 * max(-vp.z, 0.1) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = max(MODEL_MATRIX[1].x * (UV2.x > 0.5 ? 0.45 * (1.0 - u) : 1.0), pixel * 0.9);
	VERTEX = vp + normalize(cross(vq - vp, vp)) * UV.y * w * 4.0;
	v_col = COLOR.rgb * INSTANCE_CUSTOM.w * through_haze(length(vp)) * (0.55 + 0.45 * h1(seed + 1.0));
	v_k = k;
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float y = UV.y * 4.0;
	ALBEDO = (v_col * exp(-abs(y) * 1.3) * smoothstep(4.0, 2.0, abs(y)) * 1.6 + mix(v_col, vec3(1.5), 0.6) * exp(-y * y * 5.0) * 7.0) * pow(1.0 - v_k, 0.7);
	ALPHA = 1.0;
}

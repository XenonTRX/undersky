shader_type spatial;
render_mode cull_disabled, shadows_disabled, skip_vertex_transform, diffuse_burley;
// Tumbling wreckage with a closed-form path: drag, gravity, and a few bounces when there is ground under it.
// col0 velocity | col1 scale, ground height, gravity | col2 spin axis * rate
// custom: birth, life, seed, drag | COLOR paint
#include "res://assets/shaders/fx_common.gdshaderinc"

varying flat vec3 v_paint;
varying float v_heat;
varying vec3 v_local;

vec3 turn(vec3 v, vec3 axis, float a) {
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float k = age / max(INSTANCE_CUSTOM.y, 0.001);
	float drag = INSTANCE_CUSTOM.w;
	vec3 h = h3(INSTANCE_CUSTOM.z * 77.0);
	vec3 vel = MODEL_MATRIX[0].xyz;
	float g = MODEL_MATRIX[1].z;
	float ground = MODEL_MATRIX[1].y;
	vec3 at = MODEL_MATRIX[3].xyz;
	float slow = (1.0 - exp(-drag * max(age, 0.0))) / drag;
	at.xz += vel.xz * slow;
	float spin = 1.0;
	if (ground > -9000.0) {
		float y = max(at.y - ground, 0.01);
		float vy = vel.y;
		float left = max(age, 0.0);
		for (int i = 0; i < 4; i++) {
			float hit = (vy + sqrt(vy * vy + 2.0 * g * y)) / g;
			if (left < hit) { y = y + vy * left - 0.5 * g * left * left; left = 0.0; break; }
			left -= hit;
			vy = sqrt(vy * vy + 2.0 * g * y) * 0.42;
			y = 0.001;
			spin *= 0.55;
		}
		at.y = ground + max(y, 0.0) + MODEL_MATRIX[1].x * 0.12;
	} else {
		at.y += vel.y * slow - 0.5 * g * age * age / (1.0 + drag * age * 0.6);
	}
	float rate = length(MODEL_MATRIX[2].xyz);
	vec3 axis = MODEL_MATRIX[2].xyz / max(rate, 0.001);
	float a = rate * (1.0 - exp(-0.35 * max(age, 0.0))) / 0.35 * mix(0.35, 1.0, spin) + h.x * TAU;
	vec3 stretch = mix(vec3(0.55), vec3(1.5), h);
	float s = MODEL_MATRIX[1].x * (1.0 - smoothstep(0.86, 1.0, k));
	if (k < 0.0 || k > 1.0) { s = 0.0; }
	v_local = VERTEX;
	VERTEX = (VIEW_MATRIX * vec4(at + turn(VERTEX * stretch * s, axis, a), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(turn(NORMAL / stretch, axis, a), 0.0)).xyz);
	v_paint = COLOR.rgb;
	v_heat = 1.0 - clamp(k * 2.6, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float n = texture(noise_tex, v_local.xy * 0.35 + v_local.zz * 0.2).r;
	float burnt = smoothstep(0.35, 0.65, n);
	ALBEDO = mix(v_paint, vec3(0.03, 0.028, 0.035), max(burnt * 0.85, UV2.x));
	METALLIC = 0.45;
	ROUGHNESS = 0.5;
	EMISSION = fire(v_heat * v_heat * (0.2 + 0.55 * n) * max(UV2.x * 0.8, burnt)) * 1.4;
}

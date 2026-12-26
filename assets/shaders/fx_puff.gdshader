shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// A cluster of billowing puffs per instance: fireballs that cool into smoke, smoke, dust, spray.
// col0 velocity | col1 spread radius, puff size at birth, puff size at death | col2 blow direction * strength
// custom: birth, life, seed, heat (0 smoke only .. 1.4 white-hot) | COLOR smoke colour, opacity
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform sampler2D puff_tex : filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun_dir = vec3(0.0, 0.5, 0.866);
uniform vec3 sun_col = vec3(1.0, 0.55, 0.42);
uniform vec3 sky_col = vec3(0.20, 0.13, 0.36);
uniform vec3 low_col = vec3(0.30, 0.12, 0.20);

varying flat vec4 v_col;
varying flat vec4 v_info; // k, heat, puff size, cell
varying flat vec2 v_rot;
varying float v_near;
varying flat vec3 v_sun;
varying flat vec3 v_up;

void vertex() {
	float id = UV2.y;
	float seed = INSTANCE_CUSTOM.z * 57.3 + id * 2.917;
	vec3 h = h3(seed + 9.1);
	float life = INSTANCE_CUSTOM.y * mix(0.55, 1.0, h.x);
	float age = now - INSTANCE_CUSTOM.x - h.z * 0.05 * INSTANCE_CUSTOM.y;
	float k = age / max(life, 0.001);
	float ease = 1.0 - exp(-4.5 * max(k, 0.0));
	float drift = (1.0 - exp(-1.6 * max(age, 0.0))) / 1.6;
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * drift
		+ (ball(seed) * mix(0.25, 1.0, h.y) + MODEL_MATRIX[2].xyz) * MODEL_MATRIX[1].x * ease
		+ vec3(0.0, 1.0, 0.0) * age * age * 0.4;
	float size = mix(MODEL_MATRIX[1].y, MODEL_MATRIX[1].z, ease) * mix(0.65, 1.2, h.z);
	vec2 corner = vec2(UV.x * 2.0 - 1.0, UV.y);
	float a = h.y * TAU + (h.x - 0.5) * age * 0.7;
	v_rot = vec2(cos(a), sin(a));
	vec3 va = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	VERTEX = va + vec3(corner * size, 0.0);
	v_near = smoothstep(size * 0.25, size * 1.3, length(va)) * through_haze(length(va));
	v_col = COLOR;
	v_info = vec4(k, INSTANCE_CUSTOM.w * mix(0.75, 1.15, h.x), size, floor(h.x * 3.999));
	v_sun = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	v_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float k = v_info.x;
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	vec2 q = vec2(p.x * v_rot.x + p.y * v_rot.y, p.y * v_rot.x - p.x * v_rot.y);
	if (dot(q, q) > 0.98) { discard; }
	vec2 cell = vec2(mod(v_info.w, 2.0), floor(v_info.w * 0.5)) * 0.5;
	vec4 t = texture(puff_tex, cell + vec2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5) * 0.5);
	vec2 nq = t.rg * 2.0 - 1.0;
	vec2 nxy = vec2(nq.x * v_rot.x - nq.y * v_rot.y, nq.x * v_rot.y + nq.y * v_rot.x);
	vec3 n = normalize(vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.04))));
	float thick = t.b * (0.75 + t.a * 0.5);
	float hole = mix(k * k, k, step(v_info.y, 0.01) * 0.5) * 0.85;
	float a = smoothstep(hole, hole + 0.16 + 0.12 * k, thick) * v_col.a * (1.0 - smoothstep(0.7, 1.0, k));
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	a *= v_near * clamp((VERTEX.z - vp.z / vp.w) / (v_info.z * 0.35), 0.0, 1.0);
	float sun = clamp(dot(n, v_sun) * 0.65 + 0.35, 0.0, 1.0);
	float up = dot(n, v_up) * 0.5 + 0.5;
	vec3 smoke = v_col.rgb * (sun_col * pow(sun, 3.0) * 1.7 + mix(low_col, sky_col, up) * (0.55 + thick * 0.6));
	// Cools from the outside in: the creases stay lit longest.
	float heat = v_info.y * (1.0 - smoothstep(0.08, 0.72, k)) + (0.5 - thick) * 0.55 * step(0.01, v_info.y) - k * 0.35 * step(0.01, v_info.y);
	vec3 hot = v_info.y > 0.01 ? fire(heat + (t.a - 0.5) * 0.35) : vec3(0.0);
	float lit = clamp(dot(hot, vec3(0.12)), 0.0, 1.0);
	ALBEDO = (smoke * (1.0 - lit) + hot) * a;
	ALPHA = a * mix(1.0, 0.55, lit);
}

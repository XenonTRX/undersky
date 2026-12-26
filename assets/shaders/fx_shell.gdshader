shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Expanding (or collapsing) spheres: blast fronts and EMP pulses.
// col0 radius at birth, radius at death, style | col1 velocity | custom: birth, life, seed, intensity
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying flat vec3 v_col;
varying flat vec4 v_info; // style, k, seed, radius
varying vec3 v_n;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float k = age / max(INSTANCE_CUSTOM.y, 0.001);
	float ease = 1.0 - pow(1.0 - clamp(k, 0.0, 1.0), 2.6);
	float r = mix(MODEL_MATRIX[0].x, MODEL_MATRIX[0].y, ease);
	v_n = normalize(VERTEX);
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * age;
	VERTEX = (VIEW_MATRIX * vec4(at + v_n * r, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(v_n, 0.0)).xyz;
	v_col = COLOR.rgb * INSTANCE_CUSTOM.w * through_haze(length(VERTEX));
	v_info = vec4(MODEL_MATRIX[0].z, k, INSTANCE_CUSTOM.z, r);
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float k = v_info.y;
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(-VERTEX)));
	float out_ = pow(1.0 - k, 1.6);
	vec2 uv = vec2(atan(v_n.x, v_n.z) / TAU, v_n.y * 0.5);
	vec3 c;
	if (v_info.x < 0.5) {
		float n = textureLod(noise_tex, uv * vec2(2.0, 1.0) + v_info.z, 0.0).r;
		c = v_col * pow(f, 2.6) * 0.6 * smoothstep(1.0, 0.72, f) * (0.4 + n * 1.1); // no hard rim: a front of hot air, not a bubble
	} else {
		float n = textureLod(noise_tex, uv * vec2(3.0, 1.5) + v_info.z + floor(k * 16.0) * 0.13, 1.5).b;
		float web = smoothstep(0.55, 0.95, n);
		c = v_col * (pow(f, 3.0) * 1.3 * smoothstep(1.0, 0.8, f) + web * (0.5 + f) * 1.7 + 0.02);
	}
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float touch = exp(-max(VERTEX.z - vp.z / vp.w, 0.0) * 1.6 / max(v_info.w * 0.08, 0.2)); // bright line where it cuts through things
	ALBEDO = (c + v_col * touch * 0.8) * out_;
	ALPHA = 1.0;
}

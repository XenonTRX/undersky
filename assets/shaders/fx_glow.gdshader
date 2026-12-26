shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// One-shot light sprites: flashes, stars, shock rings.
// col0 velocity | col1 size at birth, size at death, style | col2 normal for oriented sprites (0 = face the camera)
// custom: birth, life, seed, intensity
#include "res://assets/shaders/fx_common.gdshaderinc"

varying flat vec3 v_col;
varying flat vec4 v_info; // style, k, seed, intensity

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float k = age / max(INSTANCE_CUSTOM.y, 0.001);
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * age;
	float ease = 1.0 - pow(1.0 - clamp(k, 0.0, 1.0), 3.0);
	float size = mix(MODEL_MATRIX[1].x, MODEL_MATRIX[1].y, ease);
	vec2 corner = vec2(UV.x * 2.0 - 1.0, UV.y);
	vec3 va = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 n = MODEL_MATRIX[2].xyz;
	if (dot(n, n) > 0.01) {
		n = normalize(n);
		vec3 a = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		VERTEX = (VIEW_MATRIX * vec4(at + (a * corner.x + cross(n, a) * corner.y) * size, 1.0)).xyz;
	} else {
		VERTEX = va + vec3(corner * size, 0.0) - normalize(va) * min(size * 0.35, length(va) * 0.3);
	}
	v_col = COLOR.rgb * through_haze(length(va));
	v_info = vec4(MODEL_MATRIX[1].z, k, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	if (k < 0.0 || k > 1.0) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	float r = length(p);
	float a = atan(p.y, p.x);
	float k = v_info.y;
	float seed = v_info.z;
	float out_ = pow(max(1.0 - k, 0.0), 1.7);
	float edge = smoothstep(1.0, 0.6, r);
	vec3 c = vec3(0.0);
	if (v_info.x < 0.5) { // soft glow
		c = v_col * exp(-r * r * 6.0) * 2.0 + vec3(1.0) * exp(-r * r * 34.0) * 3.0;
	} else if (v_info.x < 1.5) { // muzzle star: uneven tongues
		float n = texture(noise_tex, vec2(a / TAU * 2.0 + seed, seed * 3.7)).r;
		float tongues = pow(abs(cos(a * 2.5 + seed * 20.0)), 5.0) * (0.45 + n * 0.8);
		c = v_col * (exp(-r * r * 12.0) * 2.0 + smoothstep(0.0, 0.25, tongues * 0.95 - r) * 3.5) + vec3(1.0, 0.95, 0.9) * exp(-r * r * 45.0) * 9.0;
	} else if (v_info.x < 2.5) { // shock ring
		float n = textureLod(noise_tex, vec2(a / TAU * 3.0 + seed, k * 0.3), 0.0).r;
		float w = mix(9.0, 26.0, k);
		float ring = exp(-pow((r - 0.86 - n * 0.05) * w, 2.0)) + exp(-pow(max(0.86 - r, 0.0) * 5.0, 2.0)) * step(r, 0.88) * 0.09;
		c = v_col * ring * 2.6;
	} else if (v_info.x < 3.5) { // anamorphic streak: the frame catching the light
		c = v_col * exp(-abs(p.y) * 46.0) * exp(-abs(p.x) * 3.2) * 3.0 + v_col * exp(-r * r * 26.0) * 1.2 + mix(v_col, vec3(1.0), 0.6) * exp(-r * r * 420.0) * 5.0;
	} else if (v_info.x < 4.5) { // broken electric ring
		float n = textureLod(noise_tex, vec2(a / TAU * 4.0 + seed, floor(k * 14.0) * 0.21), 0.0).b;
		float ring = exp(-pow((r - 0.8 - (n - 0.4) * 0.16) * 30.0, 2.0)) * (0.4 + n * 1.6);
		c = v_col * (ring * 4.0 + exp(-pow((r - 0.7) * 5.0, 2.0)) * 0.35);
	} else { // sparkle: four thin points that twinkle out
		float tw = 0.6 + 0.4 * sin(k * 30.0 + seed * 40.0);
		c = (v_col * exp(-abs(p.x * p.y) * 420.0) * exp(-r * 4.5) * 3.0 + vec3(1.0) * exp(-r * r * 90.0) * 5.0) * tw;
	}
	ALBEDO = c * edge * out_ * v_info.w;
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Undertow's gravity well, drawn on a camera-facing quad: bends the sky behind it and drags light inward.
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.55, 1.0, 0.88);
uniform float born;
uniform float life = 3.0;
uniform float radius = 90.0;
varying flat float v_k;
varying flat vec2 v_centre;
varying flat float v_haze;

void vertex() {
	vec3 c = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(c, 1.0);
	v_centre = clip.xy / clip.w * vec2(0.5, 0.5) + 0.5;
	v_k = (now - born) / life;
	v_haze = through_haze(length(c));
	VERTEX = c + vec3((UV.x * 2.0 - 1.0) * radius, UV.y * radius, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
	float r = length(p);
	if (r > 1.0) { discard; }
	float grow = smoothstep(0.0, 0.1, v_k) * (1.0 - smoothstep(0.93, 1.0, v_k));
	float age = now - born;
	float a = atan(p.y, p.x);
	float hole = 0.115 * grow;
	float bend = grow * 0.055 / max(r + 0.04, 0.05) * smoothstep(1.0, 0.35, r);
	float twist = grow * 1.7 * pow(1.0 - r, 3.0);
	vec2 q = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * p;
	vec2 to_uv = (SCREEN_UV - v_centre) / max(length(vec2(p.x, p.y)), 0.001) * r;
	vec2 rot = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * vec2(to_uv.x * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, to_uv.y);
	rot.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	vec2 suv = v_centre + rot * (1.0 - bend * 2.2);
	vec3 bg = textureLod(screen_tex, clamp(suv, vec2(0.002), vec2(0.998)), 0.0).rgb;
	// Two spirals of light falling in, faster near the centre.
	float swirl = a / TAU + 0.32 * log(max(r, 0.02)) * 1.6;
	float arms = textureLod(noise_tex, vec2(swirl * 2.0 + age * 0.45, log(max(r, 0.02)) * 0.45 + age * 0.9), 0.0).r;
	float fine = textureLod(noise_tex, vec2(swirl * 5.0 + age * 0.9, log(max(r, 0.02)) * 0.9 + age * 1.6), 0.0).b;
	float light = smoothstep(0.52, 0.95, arms) * 1.3 + smoothstep(0.6, 1.0, fine) * 0.9;
	float fall = smoothstep(1.0, 0.45, r) * smoothstep(hole, hole + 0.12, r);
	float ring = exp(-pow((r - hole * 1.12) * 46.0, 2.0)) + exp(-pow((r - hole * 1.6) * 24.0, 2.0)) * 0.35;
	float black = smoothstep(hole, hole * 0.86, r);
	float dim = 1.0 - 0.45 * grow * pow(1.0 - r, 2.0);
	float edge = exp(-pow((r - 0.93) * 30.0, 2.0)) * 0.16;
	vec3 c = bg * dim * (1.0 - black) + color * (light * fall * mix(1.4, 0.25, r) + ring * 5.0 + edge) * grow * v_haze + vec3(1.0) * ring * ring * 2.0 * grow * v_haze;
	float scene = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float front = smoothstep(-radius * 0.15, radius * 0.1, VERTEX.z - vp.z / vp.w); // ships inside the well stay in front of it
	ALBEDO = c;
	ALPHA = smoothstep(1.0, 0.8, r) * front;
}

shader_type spatial;
// Scraps of cloud hanging in open air: soft billboards wrapped round the camera in a big box, so each one
// stays put in the world until it is out of sight. They thin out near islands.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/sky/dusk.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 box = vec3(3200.0, 900.0, 3200.0);
uniform vec4 keep_out[6];                     // island centre xz, y, radius
uniform float amount = 1.0;
varying float fade;
varying vec3 dir;
varying vec3 rnd;

void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz * box;
	vec3 p = mod(base - CAMERA_POSITION_WORLD, box) - box * 0.5;
	vec3 world = p + CAMERA_POSITION_WORLD;
	float d = length(p);
	float s = mix(70.0, 210.0, INSTANCE_CUSTOM.w);
	fade = amount * smoothstep(0.5, 0.32, length(p / box)) * smoothstep(35.0, 190.0, d);
	fade *= smoothstep(-820.0, -560.0, world.y);
	for (int i = 0; i < 6; i++) {
		fade *= smoothstep(keep_out[i].w + 60.0, keep_out[i].w + 420.0, distance(world.xz, keep_out[i].xz));
	}
	rnd = INSTANCE_CUSTOM.zxy;
	dir = p / max(d, 0.01);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
	vec3 up = cross(dir, side);
	vec3 v = p + side * VERTEX.x * s * 2.4 + up * VERTEX.y * s * 0.8;
	VERTEX = fade > 0.002 ? mat3(VIEW_MATRIX) * v : vec3(0.0, 0.0, 1.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * vec2(0.30, 0.13) + rnd.xy).r;
	float n2 = texture(noise_tex, UV * vec2(0.42, 0.20) + rnd.yz * 3.0).g;
	float a = clamp(1.0 - dot(q, q), 0.0, 1.0);
	a *= smoothstep(0.30, 0.95, n * 0.75 + n2 * 0.35 + a * 0.25 - 0.10);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = -vp.z / vp.w + VERTEX.z;
	a *= clamp(gap / 45.0, 0.0, 1.0) * fade * 0.42;
	float s = max(dot(dir, SUN_DIR), 0.0);
	vec3 lit = mix(vec3(0.34, 0.075, 0.23), vec3(1.05, 0.26, 0.16), pow(s, 1.5));
	vec3 shade = vec3(0.075, 0.030, 0.170);
	ALBEDO = mix(shade, lit, clamp(0.45 - q.y * 0.4 + (n2 - 0.4) * 0.8, 0.0, 1.0));
	ALPHA = a;
}

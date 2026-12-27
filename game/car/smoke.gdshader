shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap, ambient_light_disabled;
// Soft puffs: camera facing, spun at random, faded where they meet the ground.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying float age;
varying float seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(27.1, 61.7))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	age = INSTANCE_CUSTOM.y; seed = INSTANCE_CUSTOM.x;
	float s = length(MODEL_MATRIX[0].xyz), an = seed * 6.28 + age * (seed - 0.5) * 2.2;
	mat4 r = mat4(vec4(cos(an), -sin(an), 0, 0), vec4(sin(an), cos(an), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]) * r;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float puff = (1.0 - smoothstep(0.15, 1.0, r + (n(p * 2.4 + seed * 40.0) - 0.5) * 0.85)) * (1.0 - smoothstep(0.7, 1.0, r));   // the noise must never reach the edge of the quad
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) / 0.7, 0.0, 1.0);
	float close = smoothstep(0.6, 2.2, -VERTEX.z);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.16;
	NORMAL = normalize(vec3(p.x, -p.y + 0.5, 0.9));
	ALPHA = COLOR.a * puff * soft * close * smoothstep(0.0, 0.08, age) * pow(1.0 - age, 1.4);
}

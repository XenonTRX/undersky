shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// Soft puff for a hurt ship: starts as a lick of fire, cools to dirty smoke lit by the dusk.

varying vec2 id;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	id = vec2(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y);
	mat4 wm = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float s = length(MODEL_MATRIX[0].xyz);
	float c = cos(id.x * 6.28), n = sin(id.x * 6.28);
	VERTEX.xy = mat2(vec2(c, n), vec2(-n, c)) * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * wm;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float body = noise(UV * 3.5 + id.x * 40.0) * 0.6 + noise(UV * 8.0 + id.x * 90.0) * 0.4;
	float a = 1.0 - smoothstep(0.15, 1.0, length(p) + (0.5 - body) * 0.8);
	float t = id.y;
	vec3 fire = vec3(3.5, 1.1, 0.2) * (1.0 - smoothstep(0.0, 0.07, t));
	ALBEDO = mix(vec3(0.035, 0.025, 0.04), vec3(0.13, 0.09, 0.13), body) + fire * body;
	ALPHA = a * smoothstep(0.0, 0.05, t) * (1.0 - t) * 0.6;
}

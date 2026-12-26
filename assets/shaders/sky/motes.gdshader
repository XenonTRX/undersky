shader_type spatial;
// Dust in the air around the camera, wrapped in a box that travels with it. Each grain is drawn as the
// streak it makes across one exposure, so speed is something you see.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float box = 120.0;
uniform vec3 streak = vec3(0.0);              // metres of apparent travel per exposure
uniform float width = 0.03;
uniform float amount = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.86);
varying float bright;
varying vec2 st;

void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz * box;
	vec3 p = mod(base - CAMERA_POSITION_WORLD, box) - box * 0.5;       // relative to the camera
	float d = length(p);
	float w = max(width, d * 0.0011) * (0.6 + INSTANCE_CUSTOM.w);
	float len = length(streak);
	vec3 along = len > w ? streak : normalize(cross(p + 0.01, vec3(0.3, 1.0, 0.2))) * w;
	vec3 side = normalize(cross(along, p + along * 0.01)) * w;
	vec3 v = p + along * VERTEX.y + side * VERTEX.x * 2.0;
	bright = amount * smoothstep(0.5, 0.34, d / box) * smoothstep(1.5, 6.0, d) * (0.35 + INSTANCE_CUSTOM.w);
	bright *= clamp(w * 6.0 / max(length(along), w) + 0.30, 0.0, 1.0);
	st = UV;
	VERTEX = mat3(VIEW_MATRIX) * v;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = abs(st * 2.0 - 1.0);
	ALBEDO = tint * bright * smoothstep(1.0, 0.0, q.x) * smoothstep(1.0, 0.35, q.y);
}

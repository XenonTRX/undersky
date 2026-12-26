shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Streaks: the process shader leaves the direction of travel in the Y axis.
varying float age;
void vertex() {
	age = INSTANCE_CUSTOM.y;
	vec3 o = MODELVIEW_MATRIX[3].xyz;
	vec3 along = MODELVIEW_MATRIX[1].xyz;
	float l = max(length(along), 0.03);
	vec3 side = normalize(cross(along / l, normalize(o)) + vec3(1e-5));
	VERTEX = o + side * VERTEX.x * INSTANCE_CUSTOM.z * 0.75 + along * VERTEX.y * 2.0;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float glow = pow(max(1.0 - abs(p.x), 0.0), 1.6) * (1.0 - smoothstep(0.4, 1.0, abs(p.y)));
	float heat = 1.0 - age;
	ALBEDO = mix(vec3(1.0, 0.22, 0.03), mix(COLOR.rgb, vec3(1.0, 0.85, 0.6), 0.25), heat * heat) * glow * heat * 4.5;
}

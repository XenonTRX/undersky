shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Neon spill on the road: brightest along the sills, fading outward.
uniform vec4 color : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform vec2 plate = vec2(4.3, 6.7);
uniform vec2 body = vec2(1.9, 4.3);
void vertex() {
	// Nudged toward the eye so the road never swallows it when the car squats.
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= 1.0 - min(0.3 / length(VERTEX), 0.5);
}
void fragment() {
	vec2 p = abs(UV - 0.5) * plate;
	vec2 q = p - body * 0.5 + 0.25;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float a = d > 0.0 ? exp(-d * 3.1) : mix(0.35, 1.0, exp(d * 3.0));
	vec2 e = 1.0 - smoothstep(plate * 0.5 - 0.8, plate * 0.5, p);
	ALBEDO = color.rgb * a * e.x * e.y * 0.7;
}

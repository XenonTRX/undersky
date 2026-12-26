shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Exhaust jet on a quad that turns about its own axis to face the camera. The node's +Z is the way the exhaust points;
// UV.y runs 0 at the nozzle to 1 at the tip. glare = 1 draws the round flare at the nozzle instead.
uniform vec4 color : source_color = vec4(0.25, 0.55, 1.0, 1.0);
uniform float glare = 0.0;
instance uniform float power = 1.0;
instance uniform float seed = 0.0;
float h(float n) { return fract(sin(n * 91.7) * 43758.5); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i.x + i.y * 57.0), h(i.x + 1.0 + i.y * 57.0), f.x), mix(h(i.x + i.y * 57.0 + 57.0), h(i.x + i.y * 57.0 + 58.0), f.x), f.y);
}
void vertex() {
	vec3 o = MODELVIEW_MATRIX[3].xyz;
	vec3 axis = normalize(MODELVIEW_MATRIX[2].xyz);
	float w = 0.8 + 0.2 * h(floor(TIME * 60.0) + seed);
	if (glare > 0.5) {
		VERTEX = o + vec3(VERTEX.xy * (0.35 + 0.65 * power) * w * 0.85, 0.12);
	} else {
		vec3 side = normalize(cross(axis, normalize(o)));
		VERTEX = o + side * VERTEX.x * 0.34 * (0.5 + 0.5 * power) + axis * UV.y * 1.15 * power * w;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (glare > 0.5) {
		float r = length(p);
		ALBEDO = (color.rgb * pow(max(1.0 - r, 0.0), 2.5) + vec3(0.8, 0.9, 1.0) * pow(max(1.0 - r * 2.6, 0.0), 2.0)) * power * 2.4;
	} else {
		float y = UV.y;
		float wob = (vn(vec2(y * 5.0 - TIME * 16.0, seed)) - 0.5) * 0.5 * y;
		float width = 0.34 + 0.45 * sin(min(y * 2.2, 1.0) * 1.6) - 0.62 * y;
		float d = abs(p.x + wob) / max(width, 0.02);
		float body = exp(-d * d * 2.6) * (1.0 - smoothstep(0.35, 1.0, y)) * smoothstep(0.0, 0.03, y);
		float core = exp(-d * d * 14.0) * (1.0 - smoothstep(0.05, 0.5, y));
		float beads = 0.7 + 0.3 * sin(y * 30.0 - TIME * 80.0);
		ALBEDO = (color.rgb * body * 1.7 + vec3(0.8, 0.92, 1.0) * core * 2.4) * beads * power;
	}
}

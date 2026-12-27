shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light over a job's target. A unit cylinder, y 0..1. Never thinner than a few pixels, so it reads from the air,
// and faint up close, so it doesn't blind whoever is parked in it.
uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.3);
uniform float width = 1.6;
uniform float height = 340.0;
uniform float power = 1.0;
varying float h;
varying float dist;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	dist = length(CAMERA_POSITION_WORLD - at);
	h = VERTEX.y;
	VERTEX.xz *= max(width, dist * 0.0032);
	VERTEX.y *= height;
}

void fragment() {
	float rim = abs(dot(normalize(NORMAL), VIEW));
	float core = pow(rim, 5.0) * 1.6 + pow(rim, 1.5) * 0.35;
	float climb = 0.72 + 0.28 * smoothstep(0.35, 0.5, abs(fract(h * height / 26.0 - TIME * 0.7) - 0.5));
	float up = pow(1.0 - h, 1.35);
	ALBEDO = tint * core * climb * up * power * smoothstep(5.0, 70.0, dist) * exp(-dist * 0.00012) * 1.5;
}

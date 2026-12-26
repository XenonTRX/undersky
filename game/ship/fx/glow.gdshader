shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Camera-facing hot spot: nozzles, flares. Never shrinks below a couple of pixels, so far ships still read as lights.

uniform vec3 tint : source_color = vec3(0.2, 0.8, 1.0);
uniform float power = 1.0;
uniform float size = 1.0;
uniform float min_px = 1.6;
uniform float pull = 0.6; // of its size towards the eye, so the hull it sits on does not slice it in half

void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float px = 2.0 * -c.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float s = max(size * (0.55 + 0.45 * power), min_px * px * min(power * 2.0, 1.0));
	c.xyz += normalize(-c.xyz) * min(size * pull, -c.z * 0.5);
	VERTEX = c.xyz + vec3(VERTEX.xy * s, 0.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - r, 0.0), 2.6);
	float core = pow(max(1.0 - r * 2.2, 0.0), 1.5);
	ALBEDO = (tint * halo * 1.1 + mix(tint, vec3(1.0), 0.75 * min(power, 1.0)) * core * 2.4 * min(power, 1.2)) * power;
	ALPHA = 1.0;
}

shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
// Street lamps and beacons as points of light that never get smaller than about a pixel, so an island eight
// kilometres away still glitters. INSTANCE_CUSTOM: x blink rate (0 = steady), y size in metres, z phase.
varying float power;

void vertex() {
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float d = length(c);
	float s = max(INSTANCE_CUSTOM.y, d * 0.0022);
	power = clamp(INSTANCE_CUSTOM.y / s * 1.8, 0.16, 1.0) * exp(-d * 0.00011) * smoothstep(6.0, 40.0, d);
	if (INSTANCE_CUSTOM.x > 0.0) power *= 0.12 + 0.88 * step(0.6, fract(TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.z));
	VERTEX = c * (1.0 - min(1.5 / d, 0.4)) + vec3(VERTEX.xy * s, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = pow(max(1.0 - r, 0.0), 2.2) + 0.8 * smoothstep(0.24, 0.1, r);
	ALBEDO = COLOR.rgb * k * power * 1.6;
}

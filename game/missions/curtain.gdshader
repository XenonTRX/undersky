shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Ground ring: a low wall of light, brightest where it meets the road, with dashes walking round it.
uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.3);
uniform float dashes = 14.0;
uniform float power = 1.0;

void fragment() {
	// The wall starts a metre under the road, so slopes cut it and never hide it.
	float foot = exp(-abs(UV.y - 0.3) * 24.0) * 2.4 + pow(1.0 - UV.y, 2.5) * 0.5;
	float d = smoothstep(0.08, 0.14, abs(fract(UV.x * dashes - TIME * 0.35) - 0.5));
	float pulse = 0.8 + 0.2 * sin(TIME * 3.4);
	ALBEDO = tint * foot * mix(0.35, 1.0, d) * pulse * power;
}

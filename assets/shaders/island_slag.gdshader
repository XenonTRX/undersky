shader_type spatial;
render_mode unshaded;
// Molten slag. UV in metres along the flow (y) and across (x); COLOR.a = heat.
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float flow = 3.0;

void fragment() {
	vec2 p = UV * vec2(0.02, 0.012);
	float a = texture(noise_map, p + vec2(0.0, -TIME * flow * 0.012)).r;
	float b = texture(noise_map, p * 3.1 + vec2(a * 0.12, -TIME * flow * 0.03)).r;
	float crust = smoothstep(0.42, 0.62, a * 0.55 + b * 0.5);
	float heat = COLOR.a * (1.0 - crust * 0.82);
	vec3 hot = mix(vec3(0.5, 0.04, 0.0), vec3(1.0, 0.36, 0.04), smoothstep(0.1, 0.6, heat));
	hot = mix(hot, vec3(1.0, 0.82, 0.42), smoothstep(0.7, 1.05, heat));
	ALBEDO = hot * (0.25 + 2.6 * heat * heat);
}

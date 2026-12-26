shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float fade = 1.0;
uniform float ring = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float arcs = step(0.93, h(floor(UV * vec2(60.0, 26.0)) + floor(TIME * 24.0)));
	float band = sin(UV.y * PI);
	float a = mix(rim * 1.3 + arcs * 0.5 * rim, band * 0.55 + arcs * 0.3, ring);
	ALBEDO = color.rgb * a * fade * fade * 2.2;
}

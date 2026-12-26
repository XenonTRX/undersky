shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.7, 0.8, 1.0, 1.0);

void fragment() {
	float rim = abs(dot(normalize(NORMAL), VIEW));
	float d = length(VERTEX);
	ALBEDO = tint.rgb * tint.a * pow(rim, 1.8) * pow(1.0 - UV.y, 1.4) * smoothstep(4.0, 60.0, d) * exp(-d * 0.00018) * 0.55;
}

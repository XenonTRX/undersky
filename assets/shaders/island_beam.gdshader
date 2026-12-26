shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Searchlights and pad beacons. UV.y = 0 at the source.
uniform float softness = 1.6;

void fragment() {
	float rim = abs(dot(normalize(NORMAL), VIEW));
	float d = length(VERTEX);
	ALBEDO = COLOR.rgb * pow(rim, softness) * pow(1.0 - UV.y, 1.5) * COLOR.a * smoothstep(4.0, 60.0, d) * exp(-d * 0.0002);
}

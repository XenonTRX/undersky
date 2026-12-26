shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Tractor beam cone from a ship to a crate. Mesh: unit cylinder along Y, scaled to length.
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.3);
uniform float strength = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying float v_len;
varying float v_along;

void vertex() {
	v_len = length(MODEL_MATRIX[1].xyz);
	v_along = VERTEX.y + 0.5;
}

void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float bands = pow(0.5 + 0.5 * sin(v_along * v_len * 0.55 + TIME * 16.0), 5.0);
	float n = texture(noise_tex, vec2(UV.x * 3.0 + TIME * 0.4, v_along * v_len * 0.02 + TIME * 0.7)).b;
	float ends = smoothstep(0.0, 0.08, v_along) * smoothstep(1.0, 0.92, v_along);
	float rim = 1.0 - f;
	ALBEDO = color * (rim * rim * 0.25 + bands * 0.35 + n * 0.3) * smoothstep(0.0, 0.4, f) * ends * strength;
	ALPHA = 1.0;
}

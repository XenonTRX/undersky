shader_type canvas_item;
// Dark glass over whatever is behind: blurred, dimmed, tinted, darker towards the left where the text sits.
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount = 1.0;
uniform float blur = 3.2;
uniform vec3 tint : source_color = vec3(0.10, 0.05, 0.19);
void fragment() {
	vec3 c = vec3(0.0);
	vec2 px = SCREEN_PIXEL_SIZE * exp2(blur * amount);
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i & 1) - 0.5, float(i >> 1) - 0.5);
		c += textureLod(behind, SCREEN_UV + o * px, blur * amount).rgb;
	}
	c *= 0.25;
	float side = smoothstep(1.0, 0.0, SCREEN_UV.x);
	vec3 dark = mix(c * 0.42, tint * 0.55, 0.30 + 0.45 * side);
	float grain = fract(sin(dot(floor(SCREEN_UV / SCREEN_PIXEL_SIZE), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	COLOR = vec4(mix(c, dark, amount) + grain * 0.012, 1.0);
}

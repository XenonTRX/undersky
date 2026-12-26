shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// Black puddle with a thin-film sheen.
uniform float grow = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = 0.82 * grow - 0.34 * vn(p * 3.0 + 7.0) - 0.12 * vn(p * 9.0);
	float r = length(p);
	float a = (1.0 - smoothstep(edge - 0.07, edge, r));
	float film = vn(p * 4.0) * 5.0 + r * 5.0 + 3.0 * (1.0 - dot(NORMAL, VIEW));
	vec3 sheen = 0.5 + 0.5 * cos(film + vec3(0.0, 2.1, 4.2));
	ALBEDO = vec3(0.008) + sheen * 0.035;
	METALLIC = 0.6; ROUGHNESS = 0.06; SPECULAR = 0.9;
	ALPHA = a * 0.96;
}

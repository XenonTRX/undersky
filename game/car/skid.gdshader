shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled;
// INSTANCE_CUSTOM: x = birth (GroundFx clock), y = strength
uniform float clock = 0.0;
uniform float life = 28.0;
varying float a;
void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	a = INSTANCE_CUSTOM.y * (1.0 - smoothstep(life * 0.55, life, age));
}
void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float tread = 0.78 + 0.22 * step(0.5, fract(across * 2.5));
	ALBEDO = vec3(0.006, 0.006, 0.009);
	ROUGHNESS = 0.75;                      // rubber dries the wet sheen, which is what makes it read
	SPECULAR = 0.2;
	ALPHA = a * tread * (1.0 - smoothstep(0.75, 1.0, across)) * 0.86;
}

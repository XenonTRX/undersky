shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Pressure ring punched through the air when the burner or cruise lights.

uniform vec3 tint : source_color = vec3(0.6, 0.9, 1.0);
uniform float age = 0.0;
uniform float strength = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float front = mix(0.18, 0.92, 1.0 - pow(1.0 - age, 2.5));
	float inside = smoothstep(front - 0.28 * (1.0 - age * 0.7), front, r);
	float outside = 1.0 - smoothstep(front, front + 0.05, r);
	float a = atan(p.y, p.x);
	float ragged = 0.75 + 0.25 * sin(a * 9.0 + age * 3.0) * sin(a * 5.0 - 1.7);
	float k = pow(inside, 5.0) * outside * pow(1.0 - age, 1.6) * ragged;
	ALBEDO = mix(tint, vec3(1.0), 0.3 * k) * k * strength * 0.4;
	ALPHA = 1.0;
}

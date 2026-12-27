shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// Target hologram: dark body, bright silhouette, scan lines climbing it. Breaks up as the hull goes.
uniform vec4 tint : source_color = vec4(1.0);
uniform float hurt = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.4);
	float lit = 0.5 + 0.5 * dot(NORMAL, normalize(vec3(-0.4, 0.9, 0.3)));
	float line = 0.72 + 0.28 * step(0.5, fract(FRAGCOORD.y * 0.25));
	vec3 c = tint.rgb * (0.05 + 0.5 * lit * lit * lit + 1.6 * rim) * line;
	float gap = step(1.0 - hurt * 0.55, hash(vec2(floor(FRAGCOORD.y / 5.0), 3.0)));
	ALBEDO = mix(c, vec3(1.0) * rim, 0.3) * (1.0 - 0.75 * gap);
}

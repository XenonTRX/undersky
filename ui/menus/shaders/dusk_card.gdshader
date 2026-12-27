shader_type canvas_item;
// A flat, poster version of the Long Dusk: sky gradient, low sun, three banks of cloud.
uniform float aspect = 1.78;
uniform float time = 0.0;
uniform float horizon = 0.60;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float bank(float x, float seed, float scale) {
	float y = 0.0;
	x *= scale;
	for (int k = -1; k <= 1; k++) {
		float c = floor(x) + float(k);
		float r = 0.45 + 0.40 * hash(c + seed);
		float d = (x - c - 0.5 - (hash(c * 1.7 + seed) - 0.5) * 0.5) / r;
		y = max(y, sqrt(max(1.0 - d * d, 0.0)) * r);
	}
	return y / scale;
}
void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec3 top = vec3(0.055, 0.025, 0.13), mid = vec3(0.36, 0.06, 0.32), low = vec3(0.95, 0.30, 0.36), hot = vec3(1.0, 0.62, 0.30);
	float t = clamp(p.y / horizon, 0.0, 1.0);
	vec3 c = mix(top, mid, smoothstep(0.0, 0.62, t));
	c = mix(c, low, smoothstep(0.55, 0.98, t));
	vec2 sun = vec2(aspect * 0.80, horizon - 0.045);
	float d = distance(p, sun);
	c = mix(c, hot, exp(-d * 4.5) * 0.9);
	c = mix(c, vec3(1.0, 0.86, 0.62), smoothstep(0.066, 0.063, d));
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float edge = horizon + 0.02 + fi * 0.085 - bank(p.x + time * (0.004 + 0.004 * fi) + fi * 3.7, fi * 13.0 + 5.0, 6.5 - fi * 1.35);
		float w = fwidth(p.y) * 1.2;
		vec3 face = mix(vec3(0.62, 0.17, 0.36), vec3(0.075, 0.03, 0.14), (fi + 0.4) / 3.6);
		face = mix(face * 1.45, face, smoothstep(0.0, 0.05, p.y - edge));
		c = mix(c, face, smoothstep(edge - w, edge + w, p.y));
	}
	float grain = fract(sin(dot(floor(UV * 900.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	COLOR = vec4(c + grain * 0.012, 1.0);
}

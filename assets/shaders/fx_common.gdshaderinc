// Shared by every combat effect. Instances are written once and animated here from their birth time, so an
// effect costs a handful of buffer writes and nothing per frame. MODEL_MATRIX columns carry data, not a transform:
// see the comment at the top of each shader for what fx.gd puts where.
uniform float now;            // combat clock, seconds, already interpolated between physics ticks
uniform float haze;           // fog density: these materials skip engine fog, which would paint their quads
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

float h1(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }
vec3 h3(float n) { return fract(sin(vec3(n * 127.1 + 3.1, n * 269.5 + 1.3, n * 419.2 + 2.7)) * 43758.5453); }
vec3 ball(float n) {
	vec3 h = h3(n);
	float z = h.x * 2.0 - 1.0;
	float a = h.y * TAU;
	return vec3(sqrt(max(1.0 - z * z, 0.0)) * vec2(cos(a), sin(a)), z);
}
float through_haze(float dist) { return exp(-dist * haze); }
// White-hot to soot. t: 1 hottest, 0 cold.
vec3 fire(float t) {
	t = clamp(t, 0.0, 1.4);
	// Kept fairly dim and saturated: filmic tonemapping turns anything brighter into cream.
	return vec3(1.5, 0.13, 0.015) * smoothstep(0.02, 0.4, t)
		+ vec3(1.3, 0.62, 0.03) * smoothstep(0.35, 0.8, t)
		+ vec3(1.2, 1.5, 0.75) * smoothstep(0.8, 1.3, t);
}

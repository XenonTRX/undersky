// Shared by everything that stands on an island. The glow map is a top-down picture of all the light at street
// level (lamps, signs, shopfronts), baked at build time. Sampling it is how a wet street reflects neon and how
// walls pick up colour without a single real light.
uniform sampler2D glow_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D noise_map : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 isl_pos;
uniform float glow_half = 1000.0;
uniform vec3 key : source_color = vec3(1.0, 0.2, 0.6);
uniform vec3 accent : source_color = vec3(0.2, 0.9, 1.0);

vec3 street_glow(vec2 world_xz) {
	vec2 uv = (world_xz - isl_pos.xz) / (glow_half * 2.0) + 0.5;
	vec3 c = textureLod(glow_map, uv, 0.0).rgb;
	return c * c * 4.0;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float stripe(float d, float w) { // antialiased line of half width w around d = 0
	float f = fwidth(d) + 0.001;
	return (1.0 - smoothstep(w - f * 0.5, w + f, abs(d))) * clamp(w * 2.0 / f, 0.0, 1.0);
}

// Light mirrored in a wet, level surface: walk away from the eye to where sources of several heights would sit.
vec3 wet_reflection(vec3 wpos, vec3 eye, float smear) {
	vec3 v = wpos - eye;
	float dist = length(v);
	v /= dist;
	float slope = length(v.xz) / max(-v.y, 0.025);
	vec2 dir = v.xz / max(length(v.xz), 0.001);
	// ripples: mipmapped, and gone before they are smaller than a pixel, so nothing crawls at speed
	float ripple = 1.0 - smoothstep(0.06, 0.3, max(length(dFdx(wpos.xz)), length(dFdy(wpos.xz))));
	float jitter = (texture(noise_map, wpos.xz * 0.22).g - 0.5) * smear * 1.5 * ripple / (1.0 + slope * 0.12); // the lookup already reaches farther with slope
	vec3 sum = street_glow(wpos.xz + dir * min(2.0 * slope, 40.0) * (1.0 + jitter)) * 0.55;
	sum += street_glow(wpos.xz + dir * min(5.0 * slope, 70.0) * (1.0 + jitter)) * 0.85;
	sum += street_glow(wpos.xz + dir * min(8.5 * slope, 100.0) * (1.0 + jitter)) * 0.75;
	sum += street_glow(wpos.xz + dir * min(14.0 * slope, 130.0) * (1.0 + jitter)) * 0.4;
	float fres = 0.05 + 0.95 * pow(clamp(1.0 + v.y, 0.0, 1.0), 5.0);
	return sum * fres * exp(-dist * 0.0012);
}

// Lighting for wet level surfaces. The low sun meets them at a grazing angle, where a mirror-like puddle would
// return a white-hot column; its highlight is squeezed under a ceiling instead. Neon and lamps are untouched:
// their reflections come from the glow map.
const float SUN_GLINT = 0.42;

vec3 wet_light(vec3 n, vec3 v, vec3 l, float roughness, vec3 light, bool sun) {
	vec3 h = normalize(v + l);
	float nl = max(dot(n, l), 0.0); float nv = max(dot(n, v), 0.001); float nh = max(dot(n, h), 0.0);
	float a = max(roughness * roughness, 0.004); float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float k = a * 0.5;
	float s = a2 / (3.14159 * d * d) * nl / (4.0 * mix(nl, 1.0, k) * mix(nv, 1.0, k)) * (0.04 + 0.96 * pow(1.0 - max(dot(v, h), 0.0), 5.0));
	vec3 c = light * s;
	float top = max(c.r, max(c.g, c.b)); float limit = sun ? SUN_GLINT : 4.0;
	return c / (1.0 + top / limit);
}

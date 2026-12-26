// The Long Dusk's palette, shared by the sky, the cloud sea and the danger clouds so they always agree.
// All colours are linear HDR.
const vec3 SUN_DIR = vec3(-0.6393, 0.0660, -0.7661);   // keep in step with SkyRig.SUN_DIR
const vec3 MOON_DIR = vec3(0.8003, 0.3101, 0.5132);

// Sky colour without sun disc, stars or clouds.
vec3 dusk_gradient(vec3 d) {
	float up = max(d.y, 0.0);
	float toward = dot(normalize(vec3(d.x, 0.0, d.z) + 1e-5), normalize(vec3(SUN_DIR.x, 0.0, SUN_DIR.z))) * 0.5 + 0.5;
	float west = toward * toward;
	vec3 horizon = mix(vec3(0.105, 0.032, 0.185), vec3(0.920, 0.215, 0.060), smoothstep(0.2, 1.0, west));
	vec3 band = mix(vec3(0.330, 0.045, 0.215), vec3(0.760, 0.080, 0.170), west);
	vec3 mid = mix(vec3(0.058, 0.017, 0.140), vec3(0.200, 0.028, 0.190), west);
	vec3 zenith = vec3(0.0075, 0.0060, 0.0400);
	vec3 c = mix(horizon, band, smoothstep(0.0, mix(0.10, 0.15, west), up));
	c = mix(c, mid, smoothstep(0.06, mix(0.26, 0.40, west), up));
	c = mix(c, zenith, smoothstep(0.18, 0.80, up));
	float s = max(dot(d, SUN_DIR), 0.0);
	c += vec3(0.80, 0.17, 0.05) * pow(s, 8.0) * 0.26 + vec3(1.40, 0.42, 0.10) * pow(s, 60.0) * 0.60;
	return c;
}

float dusk_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

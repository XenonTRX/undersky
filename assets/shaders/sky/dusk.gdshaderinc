// The Long Dusk's palette, shared by the sky, the cloud sea and the danger clouds so they always agree.
// All colours are linear HDR.
const vec3 SUN_DIR = vec3(-0.6393, 0.0660, -0.7661);   // keep in step with SkyRig.SUN_DIR
const vec3 MOON_DIR = vec3(0.8003, 0.3101, 0.5132);

// Sky colour without sun disc, stars or clouds.
vec3 dusk_gradient(vec3 d) {
	float up = max(d.y, 0.0);
	float toward = dot(normalize(vec3(d.x, 0.0, d.z) + 1e-5), normalize(vec3(SUN_DIR.x, 0.0, SUN_DIR.z))) * 0.5 + 0.5;
	float west = toward * toward;
	vec3 horizon = mix(vec3(0.200, 0.075, 0.300), vec3(1.150, 0.360, 0.170), smoothstep(0.15, 1.0, west));
	vec3 band = mix(vec3(0.520, 0.110, 0.360), vec3(0.980, 0.170, 0.300), west);
	vec3 mid = mix(vec3(0.130, 0.045, 0.250), vec3(0.330, 0.070, 0.330), west);
	vec3 zenith = vec3(0.020, 0.014, 0.085);
	vec3 c = mix(horizon, band, smoothstep(0.0, mix(0.10, 0.15, west), up));
	c = mix(c, mid, smoothstep(0.06, mix(0.26, 0.40, west), up));
	c = mix(c, zenith, smoothstep(0.18, 0.85, up));
	float s = max(dot(d, SUN_DIR), 0.0);
	c += vec3(1.00, 0.30, 0.10) * pow(s, 7.0) * 0.30 + vec3(1.30, 0.55, 0.20) * pow(s, 48.0) * 0.55;
	return c;
}

float dusk_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

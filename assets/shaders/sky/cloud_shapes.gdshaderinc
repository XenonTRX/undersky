// Silhouettes of the four danger clouds as signed distances in units of the cloud's radius, centred on its heart.
// game/world/clouds/cloud_shapes.gd mirrors these line for line: what you see is what the gameplay queries say.
// SHAPE: 0 weeping_choir, 1 rust_veil, 2 pale_maw, 3 blackglass.

float s_ell(vec3 q, vec3 r) {
	float k0 = length(q / r);
	float k1 = length(q / (r * r));
	return k0 * (k0 - 1.0) / max(k1, 0.0001);
}

float s_min(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

vec2 s_rot(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

float s_oct(vec3 q, vec3 r) {
	return (dot(abs(q), 1.0 / r) - 1.0) * min(r.x, min(r.y, r.z)) * 0.75;
}

const vec3 MAW_AXIS = vec3(-0.3799, 0.0, -0.9250);   // the mouth faces Halcyon

float cloud_sdf(vec3 q) {
#if SHAPE == 0
	float d = s_ell(q - vec3(0.0, 0.42, 0.0), vec3(1.0, 0.17, 1.0));
	d = s_min(d, s_ell(q - vec3(0.0, 0.05, 0.0), vec3(0.60, 0.46, 0.60)), 0.22);
	return s_min(d, s_ell(q - vec3(0.05, -0.48, 0.0), vec3(0.46, 0.50, 0.46)), 0.12);
#elif SHAPE == 1
	q.yz = s_rot(q.yz, 0.24);
	float d = s_ell(q, vec3(1.02, 0.20, 1.02));
	d = s_min(d, s_ell(q - vec3(0.06, 0.10, 0.0), vec3(0.48, 0.36, 0.48)), 0.20);
	return s_min(d, s_ell(q - vec3(-0.42, -0.16, 0.30), vec3(0.34, 0.26, 0.34)), 0.15);
#elif SHAPE == 2
	float z = dot(q, MAW_AXIS);
	float r = length(q - MAW_AXIS * z);
	float d = s_ell(vec3(r, 0.0, z + 0.16), vec3(0.84, 1.0, 0.60));
	d = s_min(d, length(vec2(r - 0.62, z - 0.32)) - 0.25, 0.16);
	float throat = length(vec2(r, max(0.30 - z, 0.0))) - 0.36;   // open at the front, ends just behind the heart
	return -s_min(-d, throat, 0.10);
#else
	vec3 a = q;
	a.xy = s_rot(a.xy, 0.16);
	float d = s_oct(a, vec3(0.52, 1.02, 0.46));
	vec3 b = q - vec3(0.34, -0.10, 0.16);
	b.xy = s_rot(b.xy, 0.72);
	d = min(d, s_oct(b, vec3(0.30, 0.84, 0.30)));
	vec3 c = q - vec3(-0.34, -0.06, -0.20);
	c.xy = s_rot(c.xy, -0.62);
	c.yz = s_rot(c.yz, 0.40);
	d = min(d, s_oct(c, vec3(0.30, 0.80, 0.30)));
	return s_min(d, s_ell(q - vec3(0.0, -0.16, 0.0), vec3(0.80, 0.24, 0.74)), 0.12);
#endif
}

shader_type sky;
// Never seen directly: this is what the paint reflects. Leaning ceiling tubes, a pink wall to the left behind the car,
// a cyan one to the right, and a soft dim front so the side facing the camera is not dead.
uniform vec3 tube : source_color = vec3(0.93, 0.95, 1.0);
uniform vec3 left_wall : source_color = vec3(1.0, 0.20, 0.55);
uniform vec3 right_wall : source_color = vec3(0.12, 0.75, 1.0);
uniform float ceiling = 2.7;
uniform float pitch = 1.9;          // metres between tubes
uniform float wide = 0.16;
uniform float reach = 4.2;
uniform float power = 9.0;
uniform float sides = 1.0;

float box(vec2 p, vec2 c, vec2 h, float s) {
	vec2 q = smoothstep(h + s, h - s, abs(p - c));
	return q.x * q.y;
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.010, 0.007, 0.020), vec3(0.030, 0.020, 0.055), smoothstep(-0.2, 0.7, d.y));
	if (d.y > 0.02) {
		vec2 p = d.xz / d.y * ceiling;
		float x = p.x + p.y * 0.22;
		float k = abs(fract(x / pitch + 0.5) - 0.5) * pitch;
		float n = step(abs(x), pitch * 2.5);
		float a = smoothstep(wide + 0.05, wide - 0.03, k) * n * smoothstep(reach, reach - 0.25, abs(p.y));
		c += tube * a * power;
	}
	float az = atan(d.x, -d.z);                                  // 0 behind the car, + to the right
	c += left_wall * box(vec2(az, d.y), vec2(-0.95, 0.16), vec2(0.32, 0.20), 0.10) * 3.2 * sides;
	c += right_wall * box(vec2(az, d.y), vec2(1.05, 0.14), vec2(0.26, 0.18), 0.10) * 2.8 * sides;
	c += vec3(0.75, 0.72, 0.95) * box(vec2(abs(az), d.y), vec2(3.1416, 0.42), vec2(0.75, 0.10), 0.14) * 0.9;
	c *= mix(0.12, 1.0, smoothstep(-0.12, 0.06, d.y));             // the floor
	COLOR = c;
}

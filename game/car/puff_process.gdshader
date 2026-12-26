shader_type particles;
// Shared by smoke (spark = 0) and sparks (spark = 1). CUSTOM: x random, y age 0..1, z size at birth.
uniform float spark = 0.0;
void start() {
	CUSTOM.y = 0.0;
	TRANSFORM[0] = vec4(0.0); TRANSFORM[1] = vec4(0.0); TRANSFORM[2] = vec4(0.0);
	TRANSFORM[0].x = CUSTOM.z; TRANSFORM[1].y = CUSTOM.z; TRANSFORM[2].z = CUSTOM.z;
}
void process() {
	CUSTOM.y += DELTA / LIFETIME;
	float k = CUSTOM.y;
	if (k >= 1.0) { ACTIVE = false; }
	if (spark > 0.5) {
		VELOCITY.y -= 16.0 * DELTA;
		// The draw shader stretches the spark along this.
		TRANSFORM[1] = vec4(VELOCITY * 0.013, 0.0);
	} else {
		VELOCITY *= exp(-2.6 * DELTA);
		VELOCITY.y += 1.3 * DELTA;
		float s = CUSTOM.z * (1.0 + 5.2 * (1.0 - exp(-2.8 * k)));
		TRANSFORM[0].x = s; TRANSFORM[1].y = s; TRANSFORM[2].z = s;
	}
}

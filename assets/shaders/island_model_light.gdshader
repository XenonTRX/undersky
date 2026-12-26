shader_type spatial;
// Replaces the Windows and Neon materials of the Blender city models. Instance colour tints neon;
// windows switch on and off per bay so two copies of a tower never look alike.
uniform bool windows = false;
varying vec3 lp;
varying flat float seed;

void vertex() {
	lp = VERTEX;
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 id = floor(lp / vec3(2.7, 3.3, 2.7) + 0.5);
	float r = fract(sin(dot(id, vec3(17.1, 31.7, 47.3)) + seed * 91.0) * 24634.63);
	float r2 = fract(r * 57.0 + seed);
	vec3 w = mix(vec3(1.0, 0.66, 0.34), vec3(0.62, 0.8, 1.0), step(0.6, r2));
	float on = step(0.45, r) * (0.4 + 0.9 * r2);
	ALBEDO = windows ? vec3(0.03, 0.035, 0.05) : vec3(0.02);
	ROUGHNESS = windows ? 0.12 : 0.4;
	EMISSION = windows ? w * on * 1.3 : COLOR.rgb * 3.0;
}

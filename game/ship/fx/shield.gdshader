shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// A hit ripples out across the bubble from where it landed; the rest of the bubble only hints that it is there.

uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);
uniform vec3 hit_dir = vec3(0.0, 0.0, -1.0); // object space, unit
uniform float age = 1.0;                     // 0..1
uniform float strength = 1.0;
varying vec3 dir;

float hex(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.5, 0.8660254)), p.x);
}

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	float a = acos(clamp(dot(d, normalize(hit_dir)), -1.0, 1.0));
	float front = age * 2.2;
	float ripple = smoothstep(0.45, 0.0, abs(a - front)) * (1.0 - age);
	float bloom = smoothstep(0.9, 0.0, a) * pow(1.0 - age, 3.0);
	vec2 uv = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0))) * 7.0;
	vec2 s = vec2(1.0, 1.7320508);
	vec2 h1 = mod(uv, s) - s * 0.5;
	vec2 h2 = mod(uv - s * 0.5, s) - s * 0.5;
	float cell = hex(dot(h1, h1) < dot(h2, h2) ? h1 : h2);
	float lines = smoothstep(0.40, 0.5, cell);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float glow = ripple * (0.25 + lines * 1.3) + bloom * (0.5 + lines) + rim * 0.25 * (1.0 - age);
	ALBEDO = mix(tint, vec3(1.0), bloom * 0.6) * glow * strength;
	ALPHA = 1.0;
}

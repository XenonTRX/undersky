shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Air piling up on the nose at cruise and peeling back over the hull. On a unit sphere stretched around the ship.

uniform vec3 tint : source_color = vec3(0.4, 0.85, 1.0);
uniform float strength = 0.0;
varying vec3 dir;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	float around = atan(d.y, d.x) * 2.5464791; // 16 cells, so the seam lines up
	float back = d.z * 0.5 + 0.5;              // 0 at the nose .. 1 astern
	float s1 = noise(vec2(mod(around + 8.0, 16.0) * 1.0, back * 3.0 - TIME * 9.0));
	float s2 = noise(vec2(mod(around + 8.0, 16.0) * 3.0, back * 5.0 - TIME * 17.0));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float peel = smoothstep(0.0, 0.12, back) * smoothstep(0.95, 0.25, back);
	float cap = smoothstep(0.22, 0.0, back);
	float k = (s1 * 0.6 + s2 * 0.6 - 0.35) * peel * rim * 1.5 + cap * (0.4 + 0.6 * s2) * 0.7;
	ALBEDO = tint * max(k, 0.0) * strength * 1.8;
	ALPHA = 1.0;
}

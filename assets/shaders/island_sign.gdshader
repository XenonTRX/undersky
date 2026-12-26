shader_type spatial;
render_mode cull_disabled;
#include "island_common.gdshaderinc"
// Neon signage in an invented script. Unit box instances; instance colour = tube colour, INSTANCE_CUSTOM.x = seed.
varying vec3 lp;
varying flat vec3 size;
varying flat float seed;
varying vec3 ln;
varying vec3 wpos;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * size; ln = NORMAL; seed = INSTANCE_CUSTOM.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool face = abs(ln.z) > 0.5;
	vec2 p = vec2(lp.x * sign(ln.z), lp.y); // y from 0
	vec2 hs = vec2(size.x * 0.5, size.y);
	vec3 tube = COLOR.rgb; vec3 other = hash12(vec2(seed, 9.0)) > 0.5 ? accent : key;
	float edge = min(hs.x - abs(p.x), min(p.y, hs.y - p.y));
	float on = stripe(edge - 0.16, 0.07);
	bool tall = size.y > size.x;
	float pitch = (tall ? size.x : size.y) - 0.7;
	float along = tall ? hs.y - p.y - 0.35 : p.x + hs.x - 0.35;
	float across = tall ? p.x + pitch * 0.5 : p.y - 0.35;
	float gi = floor(along / pitch); float count = floor(((tall ? size.y : size.x) - 0.7) / pitch);
	vec2 q = vec2(along / pitch - gi, across / pitch);
	if (tall) q = vec2(q.y, 1.0 - q.x);
	float glyph = 0.0;
	if (gi >= 0.0 && gi < count && q.x > 0.08 && q.x < 0.92 && q.y > 0.08 && q.y < 0.92) {
		vec2 c = floor((q - 0.08) / 0.84 * 5.0);
		float mirror = hash12(vec2(gi, seed * 31.0)) > 0.4 ? abs(c.x - 2.0) : c.x;
		glyph = step(0.5, hash12(vec2(mirror * 1.7 + gi * 5.3, c.y + seed * 57.0)));
	}
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float soft = smoothstep(80.0, 260.0, dist * 1.4 / pitch);
	glyph = mix(glyph, 0.45, soft);
	float flicker = 1.0;
	if (hash12(vec2(seed, 2.0)) > 0.86) flicker = 0.45 + 0.55 * step(0.25, hash12(vec2(floor(TIME * 11.0), seed * 80.0)));
	vec3 bg = tube * 0.05;
	vec3 e = mix(tube * 3.2, other * 3.0, step(0.75, hash12(vec2(gi, seed * 7.0)))) * glyph + tube * on * 3.4 + bg;
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.4;
	EMISSION = face ? e * flicker : tube * 0.5 * flicker;
}

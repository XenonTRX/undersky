shader_type canvas_item;
// Danger cloud static over the whole HUD: strips of it slip sideways, lines drop out, grain eats the edges.
uniform float amount = 0.0;
uniform float clock = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float tick = floor(clock * 11.0);
	float strip = floor(at.y / 26.0);
	float slip = step(1.0 - 0.12 * amount, hash(vec2(strip, tick)));
	VERTEX.x += (hash(vec2(tick, strip + 7.0)) - 0.5) * 18.0 * slip * amount;
	VERTEX.x += sin(at.y * 0.05 + clock * 9.0) * 0.8 * amount;
}

void fragment() {
	float tick = floor(clock * 18.0);
	float line = hash(vec2(floor(FRAGCOORD.y / 3.0), tick));
	float grain = hash(floor(FRAGCOORD.xy / 2.0) + tick * 1.7);
	float gone = 0.75 * step(1.0 - 0.10 * amount, line) + 0.5 * step(1.0 - 0.20 * amount, grain);
	COLOR.a *= clamp(1.0 - gone, 0.12, 1.0);
	COLOR.rgb += (grain - 0.5) * 0.35 * amount;
}

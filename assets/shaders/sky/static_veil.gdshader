shader_type canvas_item;
// Blackglass getting into the instruments: grain, tearing and a crimson edge. Drawn under the HUD.
uniform float amount = 0.0;                   // 0..1
uniform float surge = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.17, 0.42, 1.0);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float frame = floor(TIME * 24.0);
	float g = hash(floor(FRAGCOORD.xy / 2.0) + frame * 17.0);
	float row = floor(UV.y * 90.0);
	float tear = step(1.0 - 0.03 * amount - 0.30 * surge, hash(vec2(row, frame)));
	float dash = step(0.55, hash(vec2(floor(UV.x * 42.0 + hash(vec2(row, frame + 3.0)) * 40.0), row + frame)));
	float edge = smoothstep(0.35, 0.95, length((UV - 0.5) * vec2(1.25, 1.1)) * 1.4);
	float a = g * (0.035 * amount + 0.16 * surge) + tear * dash * (0.10 * amount + 0.45 * surge) + edge * (0.05 * amount + 0.40 * surge);
	COLOR = vec4(mix(tint.rgb, vec3(1.0, 0.85, 0.92), tear * dash * 0.6), a);
}

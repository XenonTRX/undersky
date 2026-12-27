shader_type spatial;
#include "island_common.gdshaderinc"
// Open ground. COLOR.rgb comes from the plan; COLOR.a = how much of it is hard paving (gets tiles and shine).
uniform vec3 cliff_color : source_color = vec3(0.13, 0.11, 0.14);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 facet = normalize((INV_VIEW_MATRIX * vec4(normalize(cross(dFdy(VERTEX), dFdx(VERTEX))), 0.0)).xyz);
	facet *= sign(facet.y + 0.0001);
	float steep = smoothstep(0.86, 0.66, facet.y);
	vec4 big = texture(noise_map, wpos.xz * 0.009);
	vec4 mid = texture(noise_map, wpos.xz * 0.06);
	vec4 fine = texture(noise_map, wpos.xz * 0.6);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(25.0, 140.0, dist);
	vec3 col = COLOR.rgb * (0.62 + 0.45 * big.r + 0.35 * mid.r) * mix(1.0, 0.7 + 0.6 * fine.r, near);
	float hard = COLOR.a * (1.0 - steep);
	vec2 t = wpos.xz / 7.0;
	col *= 1.0 - 0.3 * hard * near * max(stripe(fract(t.x) - 0.5, 0.008), stripe(fract(t.y) - 0.5, 0.008));
	float strata = texture(noise_map, vec2(wpos.y * 0.021, big.g * 0.25)).r;
	vec3 cliff = cliff_color * (0.5 + 0.9 * strata) * (0.75 + 0.5 * mid.g);
	col = mix(col, cliff, steep);
	float puddle = smoothstep(0.6, 0.72, big.r * 0.5 + mid.r * 0.55) * hard;
	ROUGHNESS = mix(mix(0.92, 0.5, hard), 0.08, puddle);
	col *= mix(1.0, 0.6, puddle);
	ALBEDO = col;
	SPECULAR = mix(0.2, 0.5, hard);
	vec3 pool = street_glow(wpos.xz);
	EMISSION = (col + 0.006) * pool * 1.5 + wet_reflection(wpos, CAMERA_POSITION_WORLD, 0.4) * (hard * 0.12 + puddle * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(n, facet, 0.35 + 0.65 * steep), 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += wet_light(NORMAL, VIEW, LIGHT, ROUGHNESS, LIGHT_COLOR * ATTENUATION, LIGHT_IS_DIRECTIONAL);
}

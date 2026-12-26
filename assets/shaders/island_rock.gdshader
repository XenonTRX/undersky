shader_type spatial;
#include "island_common.gdshaderinc"
// The hanging underside. UV2.x runs 0 at the rim to 1 at the tip; veins of lift rock glow stronger toward the tip.
uniform vec3 rock_color : source_color = vec3(0.11, 0.09, 0.13);
uniform vec3 top_color : source_color = vec3(0.1, 0.12, 0.09);
uniform float vein_power = 1.0;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float tri(vec3 p, vec3 w) {
	return texture(noise_map, p.xz).r * w.y + texture(noise_map, p.xy).r * w.z + texture(noise_map, p.zy).r * w.x;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	n *= sign(dot(n, VIEW));
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 w = abs(wn); w /= w.x + w.y + w.z;
	float depth = UV2.x;
	float mid = tri(wpos * 0.013, w);
	float strata = texture(noise_map, vec2(wpos.y * 0.012, mid * 0.12)).r;
	vec3 col = rock_color * (0.45 + 0.8 * strata) * (0.7 + 0.6 * mid);
	float top = (1.0 - COLOR.r) * smoothstep(0.5, 0.8, wn.y);
	col = mix(col, top_color, top);
	// veins: the zero crossings of two noises at different scales
	float a = tri(wpos * 0.0032 + 0.13, w); float b = tri(wpos * 0.0115 + 0.71, w);
	float va = 1.0 - smoothstep(0.0, 0.017 + 0.022 * depth, abs(a - 0.5));
	float vb = 1.0 - smoothstep(0.0, 0.016, abs(b - 0.5));
	float reach = smoothstep(0.05, 0.75, depth);
	float pulse = 0.72 + 0.28 * sin(TIME * 0.7 - wpos.y * 0.018 + a * 9.0);
	float vein = (va * 1.0 + vb * 0.35 * smoothstep(0.3, 0.9, depth)) * reach * (1.0 - top);
	float halo = (1.0 - smoothstep(0.0, 0.11, abs(a - 0.5))) * reach * 0.16;
	vec3 vc = mix(key, accent, smoothstep(0.55, 1.0, depth) * 0.55);
	ALBEDO = col * (1.0 - vein * 0.6);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	EMISSION = vc * (vein * 2.6 + halo) * pulse * vein_power;
	NORMAL = n;
}

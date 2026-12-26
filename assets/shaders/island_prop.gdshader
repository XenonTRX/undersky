shader_type spatial;
#include "island_common.gdshaderinc"
// Vertex-coloured kit pieces. COLOR.rgb * instance colour; COLOR.a below 1 glows (1 - a = strength).
uniform float glow_energy = 4.0;
uniform float roughness = 0.6;
uniform float metallic = 0.1;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float g = 1.0 - COLOR.a;
	float n = texture(noise_map, wpos.xz * 0.05 + wpos.y * 0.07).r;
	vec3 c = COLOR.rgb * mix(0.75 + 0.5 * n, 1.0, step(0.02, g));
	ALBEDO = c * (1.0 - 0.7 * smoothstep(0.02, 0.2, g));
	EMISSION = COLOR.rgb * g * glow_energy + (c + 0.01) * street_glow(wpos.xz) * 0.9;
	ROUGHNESS = roughness;
	METALLIC = metallic;
}

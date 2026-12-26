shader_type spatial;
render_mode specular_schlick_ggx;
#include "island_common.gdshaderinc"
// Mirrorlake: a hand's depth of still water over dark glass rock. Reflects the sky by itself and the shore's lights.
uniform vec3 deep : source_color = vec3(0.02, 0.05, 0.07);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float calm = exp(-d * 0.004);
	vec2 a = texture(noise_map, wpos.xz * 0.02 + TIME * 0.004).rg - 0.5;
	vec2 b = texture(noise_map, wpos.xz * 0.11 - TIME * 0.011).rg - 0.5;
	vec2 slope = (a * 0.05 + b * 0.035) * calm;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = 0.03;
	METALLIC = 0.55;
	SPECULAR = 0.9;
	EMISSION = wet_reflection(wpos + vec3(slope.x, 0.0, slope.y) * 60.0, CAMERA_POSITION_WORLD, 0.05) * 1.6 + deep * 0.12;
}

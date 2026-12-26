shader_type spatial;
render_mode shadows_disabled;
// Missiles and mines: ordinary lit meshes, carried forward from their last physics tick.
// custom: velocity, time of the last tick | COLOR accent
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform bool crystal = false; // the Stormseed: dark glass lit from within, instead of painted metal
varying flat vec3 v_col;

void vertex() {
	v_col = COLOR.rgb;
	mat3 m = mat3(MODEL_MATRIX);
	vec3 off = INSTANCE_CUSTOM.xyz * clamp(now - INSTANCE_CUSTOM.w, -0.1, 0.1);
	VERTEX += transpose(m) * off / max(dot(m[0], m[0]), 0.0001); // world offset back into model space (uniform scale)
}

void fragment() {
	float band = clamp(UV2.x, 0.0, 1.0); // interpolation can land just below 0, and pow() of that is NaN
	ALBEDO = crystal ? mix(vec3(0.07, 0.03, 0.08), v_col * 0.4, band) : mix(vec3(0.16, 0.16, 0.2), v_col, step(0.4, band) * 0.8);
	METALLIC = crystal ? 0.2 : 0.5;
	ROUGHNESS = crystal ? 0.12 : 0.4;
	EMISSION = crystal ? v_col * (pow(band, 5.0) * 2.6 + pow(band, 1.5) * 0.12) * (1.0 + 0.4 * sin(now * 9.0))
		: v_col * (step(0.9, band) * (2.0 + sin(now * 9.0)) + step(0.4, band) * 0.12);
}

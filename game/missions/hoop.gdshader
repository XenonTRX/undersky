shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A target in open air: a hoop that always faces you, never smaller than something you can steer at.
uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.3);
uniform float size = 60.0;
varying float dist;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	dist = length(CAMERA_POSITION_WORLD - at);
	float s = max(size, dist * 0.022);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float w = fwidth(r) * 1.5 + 0.012;
	float ring = smoothstep(w, 0.0, abs(r - 0.9)) * smoothstep(0.04, 0.09, abs(fract(a * 4.0 + TIME * 0.05) - 0.5));
	float inner = smoothstep(w, 0.0, abs(r - mix(0.85, 0.2, fract(TIME * 0.5)))) * (1.0 - fract(TIME * 0.5)) * 0.5;
	ALBEDO = tint * (ring * 1.6 + inner) * smoothstep(15.0, 120.0, dist);
}

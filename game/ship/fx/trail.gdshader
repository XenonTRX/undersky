shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, skip_vertex_transform;
// Both wingtip ribbons in one mesh. The CPU only records where the tips have been; the ribbon is built here.
// VERTEX.x: which tip (0/1), VERTEX.y: step back in time, VERTEX.z: edge (-1/1).

const int STEPS = 24;
uniform vec3 tint : source_color = vec3(0.6, 0.9, 1.0);
uniform vec4 left[STEPS];   // xyz world, w strength when it was laid
uniform vec4 right[STEPS];
uniform vec3 tip_left;      // in the rig's space, so the live end stays glued to the interpolated wing
uniform vec3 tip_right;
uniform float strength = 0.0;
uniform float width = 0.12;

varying float fade;
varying float edge;

vec4 at(int side, int i, mat4 model) {
	if (i == 0) {
		return vec4((model * vec4(side == 0 ? tip_left : tip_right, 1.0)).xyz, strength);
	}
	return side == 0 ? left[i - 1] : right[i - 1];
}

void vertex() {
	int side = int(VERTEX.x + 0.5);
	int i = int(VERTEX.y + 0.5);
	vec4 here = at(side, i, MODEL_MATRIX);
	vec4 other = i < STEPS ? at(side, i + 1, MODEL_MATRIX) : at(side, i - 1, MODEL_MATRIX);
	vec3 dir = (i < STEPS ? here.xyz - other.xyz : other.xyz - here.xyz);
	vec3 to_eye = CAMERA_POSITION_WORLD - here.xyz;
	vec3 across = cross(dir, to_eye);
	float l = length(across);
	across = l > 0.0001 ? across / l : vec3(0.0);
	float age = float(i) / float(STEPS);
	float eye = length(to_eye);
	float px = 2.0 * eye / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = clamp(width * (0.35 + age), px * 0.6, px * 1.8); // a thread, whether it is far off or in your face
	fade = here.w * pow(1.0 - age, 1.5) * smoothstep(2.0, 22.0, eye);
	edge = VERTEX.z;
	VERTEX = (VIEW_MATRIX * vec4(here.xyz + across * VERTEX.z * w, 1.0)).xyz;
}

void fragment() {
	float soft = 1.0 - edge * edge;
	ALBEDO = tint * (soft * fade);
	ALPHA = 1.0;
}

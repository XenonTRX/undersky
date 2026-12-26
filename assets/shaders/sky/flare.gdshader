shader_type spatial;
// A soft light seen from any distance: billboard that never gets smaller than a few pixels.
// COLOR rgb tint, INSTANCE_CUSTOM: x phase, y flash rate (0 steady), z size multiplier.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec4 tint : source_color = vec4(1.0);
uniform float size = 6.0;
uniform float min_angle = 0.0022;             // radians
uniform float power = 1.0;
uniform float near_fade = 0.0;                // fades out closer than this
uniform float reach = 9000.0;                 // gone by this distance
uniform float extinction = 0.0;               // set inside clouds so flares dim with the murk
uniform bool instanced = true;
global uniform float sky_time;
global uniform vec3 sky_cam;
varying vec3 col;

void vertex() {
	vec4 cu = instanced ? INSTANCE_CUSTOM : vec4(0.0, 0.0, 1.0, 0.0);
	vec3 c = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(c);
	float real = size * cu.z;
	float s = max(real, d * min_angle);
	float beat = 1.0;
	if (cu.y > 0.0) {
		// A pulse running down the lane rather than everything blinking at once.
		float k = fract(sky_time * cu.y - cu.x);
		beat = 0.28 + 1.9 * exp(-k * 7.0);
	}
	float fade = smoothstep(reach, reach * 0.45, d) * mix(1.0, smoothstep(near_fade * 0.4, near_fade, d), step(0.01, near_fade));
	col = tint.rgb * (instanced ? COLOR.rgb : vec3(1.0)) * power * beat * fade * exp(-d * extinction) * min(real / s + 0.25, 1.0);
	c += vec3(VERTEX.xy * s, 0.0);
	VERTEX = c + normalize(-c) * min(real * 0.5, d * 0.5);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = exp(-r * r * 9.0) * 0.55 + 0.9 * exp(-r * r * 90.0);
	a *= smoothstep(1.0, 0.7, r);
	ALBEDO = col * a;
}

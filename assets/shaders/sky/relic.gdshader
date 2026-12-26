shader_type spatial;
// Relic bodies: dark glass with something alive inside. COLOR.g is how much of the surface is crystal.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.6, 0.5, 1.0);
uniform vec3 color2 : source_color = vec3(1.0, 0.6, 0.9);
uniform float power = 2.4;
uniform float prism = 0.0;                    // 1 splits the rim into a spectrum
global uniform float sky_time;
varying vec3 local;

vec3 spectrum(float x) {
	return clamp(abs(fract(x + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float flow = texture(noise_tex, local.xy * 0.045 + vec2(0.0, -sky_time * 0.035)).r * texture(noise_tex, local.zy * 0.06 + vec2(sky_time * 0.02, 0.3)).g;
	float core = smoothstep(0.18, 0.62, flow);
	vec3 rim = mix(color2, spectrum(dot(NORMAL, vec3(0.8, 1.1, 0.3)) * 0.8 + sky_time * 0.05), prism);
	ALBEDO = mix(vec3(0.03, 0.02, 0.05), color * 0.12, COLOR.g);
	ROUGHNESS = mix(0.45, 0.08, COLOR.g);
	SPECULAR = 0.8;
	EMISSION = power * mix(color * 0.02 + rim * fres * 0.25, color * (0.18 + 1.1 * core) + rim * fres * 1.3, COLOR.g);
}

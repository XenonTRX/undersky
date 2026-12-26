shader_type spatial;
// Lift rock: islets, lane beacons, mines. COLOR.r occlusion, .g glowing crystal, .b weathered top.
// INSTANCE_CUSTOM (MultiMesh only): x glow phase, y glow strength, z hue 0..1 between glow_a and glow_b.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 rock_col : source_color = vec3(0.26, 0.20, 0.33);
uniform vec3 dark_col : source_color = vec3(0.11, 0.08, 0.17);
uniform vec3 top_col : source_color = vec3(0.36, 0.23, 0.38);
uniform vec3 glow_a : source_color = vec3(0.16, 0.85, 0.80);
uniform vec3 glow_b : source_color = vec3(0.62, 0.30, 1.0);
uniform float glow_power = 2.2;
uniform float vein_power = 1.0;               // 0 for things that are made, not grown
uniform float vein_scale = 0.35;              // veins per unit of model space
uniform float pulse = 0.35;
uniform float instanced = 1.0;
global uniform float sky_time;
varying vec3 local;
varying vec3 local_n;
varying vec3 custom;

void vertex() {
	local = VERTEX;
	local_n = NORMAL;
	custom = mix(vec3(0.0, 1.0, 0.0), INSTANCE_CUSTOM.xyz, instanced);
}

float tri(vec3 p, vec3 n, int ch) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 a = texture(noise_tex, p.zy) * w.x + texture(noise_tex, p.xz) * w.y + texture(noise_tex, p.xy) * w.z;
	return ch == 0 ? a.r : a.g;
}

void fragment() {
	vec3 n = normalize(local_n);
	vec3 q = local * vein_scale + custom.x * 3.7;
	float broad = tri(q * 0.55, n, 0);
	float grain = tri(q * 1.9, n, 1);
	vec3 c = mix(dark_col, rock_col, broad * 0.75 + grain * 0.35);
	c = mix(c, top_col, COLOR.b * (0.5 + 0.5 * grain));
	c *= COLOR.r;
	// Veins: where a slow noise crosses its middle value.
	float line = abs(tri(q * 0.42 + 0.37, n, 0) - 0.5) + abs(grain - 0.5) * 0.10;
	float width = max(fwidth(line), 0.004);
	float vein = smoothstep(0.026 + width, 0.026 - width, line) * smoothstep(0.25, -0.75, local.y) * vein_power;
	vec3 glow = mix(glow_a, glow_b, custom.z);
	float beat = 1.0 - pulse * (0.5 + 0.5 * sin(sky_time * 0.9 + custom.x * 40.0 + local.y * 1.5));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float crystal = COLOR.g;
	ALBEDO = mix(c, glow * 0.18, crystal);
	ROUGHNESS = mix(0.82, 0.18, crystal);
	METALLIC = 0.0;
	EMISSION = glow * custom.y * beat * (crystal * glow_power * (0.35 + 0.8 * fres + 0.35 * grain) + vein * glow_power * 0.8);
}

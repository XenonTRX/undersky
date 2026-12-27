shader_type spatial;
// Wet concrete with a real mirror image (a second camera under the floor), sharp in the puddles and streaked between them.
render_mode cull_back;
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base : source_color = vec3(0.030, 0.028, 0.040);
uniform vec3 ring : source_color = vec3(1.0, 0.24, 0.60);
uniform float ring_power = 3.0;
uniform float table = 3.0;          // turntable radius
uniform float turn = 0.0;
uniform float wet = 1.0;
uniform float strength = 1.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world.xz;
	float r = length(p);
	float px = fwidth(r) + 0.001;
	float n = texture(noise_tex, p * 0.045).r;
	float n2 = texture(noise_tex, p * 0.21 + 0.3).g;
	float fine = texture(noise_tex, p * 0.9).b;
	float on = smoothstep(table + px, table - px, r);
	float puddle = smoothstep(0.50, 0.60, n + (n2 - 0.5) * 0.22) * wet;
	puddle = mix(puddle, 0.35, on);
	// distance-stable streaks: blur mostly up and down the screen, the way damp ground smears lights
	float rough = mix(1.0, 0.05, puddle);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	vec2 wob = (vec2(texture(noise_tex, p * 0.33 + 7.1).r, texture(noise_tex, p * 0.37 + 2.7).g) - 0.5) * mix(0.030, 0.004, puddle);
	vec3 acc = vec3(0.0);
	float tot = 0.0;
	float spin = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	for (int i = 0; i < 14; i++) {
		float f = (float(i) + spin) / 14.0 * 2.0 - 1.0;
		float g = fract(float(i) * 0.618 + spin) * 2.0 - 1.0;
		vec2 o = vec2(g * 0.010, f * 0.060) * rough;
		float w = exp(-f * f * 2.0);
		acc += min(texture(mirror, clamp(uv + wob + o, vec2(0.002), vec2(0.998))).rgb, vec3(6.0)) * w;
		tot += w;
	}
	vec3 refl = acc / tot;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = mix(0.10, 1.0, pow(1.0 - ndv, 3.2));
	float seam = 0.0;
	vec2 cell = abs(fract(p / 3.0 + 0.5) - 0.5) * 3.0;
	seam = smoothstep(0.030, 0.012, min(cell.x, cell.y)) * (1.0 - on);
	float a = atan(p.y, p.x) + turn;
	float ticks = smoothstep(0.42, 0.46, abs(fract(a * 36.0 / 6.28318) - 0.5)) * step(table - 0.32, r) * step(r, table - 0.16);
	float grooves = smoothstep(0.35, 0.5, abs(fract(r * 9.0) - 0.5)) * 0.35 * step(r, table - 0.4);
	ALBEDO = base * (0.55 + 0.9 * fine) * mix(1.0, 0.55, puddle) * (1.0 - seam * 0.7) * mix(1.0, 0.75 + grooves, on) + vec3(0.10) * ticks * on;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;                 // the mirror image is the specular
	float led = smoothstep(0.034 + px, 0.034 - px, abs(r - table));
	float spill = exp(-abs(r - table) * 7.0) * 0.10;
	EMISSION = refl * fres * mix(0.62, 0.95, puddle) * (1.0 - seam * 0.5) * strength + ring * ring_power * (led + spill);
}

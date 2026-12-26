shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// One stretch of a trail. Neighbouring stretches share an endpoint, its tangent and its birth time, so the
// strip stays seamless while it widens, curls and dissolves.
// origin start | col0 end | col1 tangent at start | col2 tangent at end
// custom: birth of start, birth of end, life, style * 1024 + distance along the trail | COLOR colour, width
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform vec3 sun_col = vec3(1.0, 0.55, 0.42);
uniform vec3 sky_col = vec3(0.20, 0.13, 0.36);

varying flat vec3 v_col;
varying flat float v_style;
varying float v_k;
varying float v_dist;
varying float v_fade;
varying float v_shade;

void vertex() {
	float u = UV.x;
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 b = MODEL_MATRIX[0].xyz;
	vec3 tangent = normalize(mix(MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz, u) + vec3(0.00001));
	float age = now - mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, u);
	float life = max(INSTANCE_CUSTOM.z, 0.001);
	float k = age / life;
	v_style = floor(INSTANCE_CUSTOM.w / 1024.0);
	v_dist = INSTANCE_CUSTOM.w - v_style * 1024.0 + u * distance(a, b);
	vec3 p = mix(a, b, u);
	float width = COLOR.a;
	if (v_style < 0.5) { // smoke swells fast, then hangs and curls
		width *= 0.35 + 1.5 * (1.0 - exp(-2.6 * max(age, 0.0))) + k * 1.4;
		vec3 w = p * 0.05;
		p += (vec3(sin(w.y * 2.1 + w.z * 1.7 + age), sin(w.x * 1.9 + w.z * 1.3 - age * 0.8), sin(w.x * 2.3 - w.y * 1.1 + age * 0.7))) * COLOR.a * k * 1.7;
		p.y += k * COLOR.a * 0.8;
	} else if (v_style > 2.5) {
		width *= 0.12 + 0.9 * (1.0 - exp(-k * 14.0)) + 1.5 * k; // a spark at the tip, smoke behind
		p.y += k * COLOR.a * 1.2;
	}
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 axis = (VIEW_MATRIX * vec4(tangent, 0.0)).xyz;
	vec3 side = cross(axis, normalize(v));
	float facing = length(side);
	side /= max(facing, 0.0001);
	float pixel = 2.0 * max(-v.z, 0.1) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX = v + side * UV.y * max(width, pixel);
	v_shade = clamp((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz.y * side.y * UV.y * 0.5 + 0.5, 0.0, 1.0);
	v_fade = smoothstep(0.03, 0.25, facing) * smoothstep(width * 0.3, width * 1.6 + 1.0, length(v)) * through_haze(length(v));
	v_col = COLOR.rgb;
	v_k = k;
	if (now - INSTANCE_CUSTOM.y > life || now < INSTANCE_CUSTOM.x) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float k = clamp(v_k, 0.0, 1.0);
	float y = abs(UV.y);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (v_style < 0.5) { // smoke, still lit by the motor where it is fresh
		float n = texture(noise_tex, vec2(v_dist / 32.0, UV.y * 0.22 + 0.3 + v_dist / 256.0)).r;
		float m = texture(noise_tex, vec2(v_dist / 12.8, UV.y * 0.5 - k * 0.15)).g;
		float body = (1.0 - y * y) * (0.45 + n * 0.75 + m * 0.3);
		float hole = 0.12 + k * 0.72;
		a = smoothstep(hole, hole + 0.38, body) * (1.0 - k) * 0.62 * v_fade;
		vec3 smoke = mix(vec3(0.20, 0.15, 0.27), vec3(0.82, 0.62, 0.66), v_shade * 0.75 + n * 0.25);
		c = smoke * a + v_col * exp(-k * 26.0) * (1.0 - y) * 3.0 * v_fade;
	} else if (v_style < 1.5) { // singer: a stave with the melody still ringing on it
		float w1 = sin(v_dist * 0.45 - now * 9.0) * 0.55 * (0.4 + k);
		float w2 = sin(v_dist * 0.31 + 2.0 + now * 6.0) * 0.6 * (0.4 + k);
		float l = exp(-pow((UV.y - w1) * 13.0, 2.0)) * 2.4 + exp(-pow((UV.y - w2) * 13.0, 2.0)) * 1.5;
		c = (v_col * (l + exp(-y * 4.0) * 0.35) + vec3(1.0) * l * l * 0.18) * pow(1.0 - k, 1.5) * v_fade;
	} else if (v_style < 2.5) { // disruptor: static crawling along a wire
		float n = texture(noise_tex, vec2(v_dist / 25.6 + floor(now * 24.0) * 0.17, floor(now * 24.0) * 0.31)).r - 0.5;
		float l = exp(-pow((UV.y - n * 1.5 * (0.3 + k)) * 11.0, 2.0));
		c = (v_col * (l * 3.4 + exp(-y * 3.5) * 0.7) + vec3(1.0) * l * l) * pow(1.0 - k, 1.4) * v_fade;
	} else { // burning wreckage
		float n = texture(noise_tex, vec2(v_dist / 25.6 - now * 0.6, UV.y * 0.3)).r;
		float m = texture(noise_tex, vec2(v_dist / 12.8, UV.y * 0.4 + 0.2)).g;
		float body = (1.0 - y * y) * (0.35 + n * 0.8 + m * 0.35);
		float hole = 0.1 + k * 0.8;
		float s = smoothstep(hole, hole + 0.35, body) * (1.0 - k);
		vec3 hot = fire(body * exp(-k * 7.0) * 1.15) * exp(-k * 5.0);
		a = s * 0.6 * v_fade;
		c = (mix(vec3(0.10, 0.07, 0.12), vec3(0.45, 0.32, 0.38), v_shade) * a + hot * s * 0.8 * v_fade);
	}
	ALBEDO = c;
	ALPHA = a;
}

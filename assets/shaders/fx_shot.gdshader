shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Everything that flies: a ribbon along the path plus a camera-facing head, so a bolt reads from any angle.
// col0 velocity | col1 width, style, head size | col2 direction * length | origin position at birth
// custom: birth, life, seed, 1 = flies itself from birth to death. 0 = rewritten every tick: seed is then the real birth
#include "res://assets/shaders/fx_common.gdshaderinc"

varying flat vec3 v_col;
varying flat vec4 v_info; // style, age, seed, age 0..1
varying flat float v_fade;
varying flat float v_len;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	float style = MODEL_MATRIX[1].y;
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 run = MODEL_MATRIX[2].xyz;
	float len = length(run);
	vec3 dir = run / max(len, 0.001);
	if (INSTANCE_CUSTOM.w > 0.5) { len = min(len, length(vel) * max(age, 0.0)); }
	vec3 head = MODEL_MATRIX[3].xyz + vel * age;
	vec3 tail = head - dir * len;
	if (style == 3.0) { tail = head; head = tail + dir * len; }
	vec3 vh = (VIEW_MATRIX * vec4(head, 1.0)).xyz;
	vec3 vt = (VIEW_MATRIX * vec4(tail, 1.0)).xyz;
	v_col = COLOR.rgb;
	v_info = INSTANCE_CUSTOM.w > 0.5 ? vec4(style, age, INSTANCE_CUSTOM.z, age / max(life, 0.001))
		: vec4(style, now - INSTANCE_CUSTOM.z, fract(INSTANCE_CUSTOM.z * 7.31), age / max(life, 0.001));
	v_len = len;
	float dist = length(vh);
	// Shots keep a minimum size on screen, as a share of its height: a fight at 500 m still has to read.
	float view = max(-vh.z, 0.1) / PROJECTION_MATRIX[1][1];
	float width = max(MODEL_MATRIX[1].x, view * 0.005);
	v_fade = through_haze(dist);
	if (UV2.x < 0.5) {
		vec3 axis = normalize(vh - vt + vec3(0.0, 0.0, 0.0001));
		vec3 p = mix(vt, vh, UV.x);
		vec3 side = normalize(cross(axis, p) + vec3(0.0001, 0.0, 0.0));
		if (style == 3.0) { width = max(MODEL_MATRIX[1].x, 0.004 * max(-p.z, 0.1) / PROJECTION_MATRIX[1][1]); }
		else { v_fade *= smoothstep(0.02, 0.3, length(cross(axis, normalize(p)))); } // end-on: let the head do the work
		VERTEX = p + side * (UV.y * width * 4.0);
	} else {
		float size = MODEL_MATRIX[1].z < 0.01 ? 0.0 : max(MODEL_MATRIX[1].z, view * 0.019 * sqrt(MODEL_MATRIX[1].z));
		vec3 at = style == 3.0 ? vt : vh;
		VERTEX = at + vec3((UV.x * 2.0 - 1.0) * size, UV.y * size, 0.0) - normalize(at) * min(size * 0.4, 1.0);
	}
	if (age < 0.0 || age > life) { VERTEX = vec3(0.0); }
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

vec3 spectrum(float t) { return clamp(vec3(1.4, 1.2, 1.5) * (0.5 + 0.5 * cos(TAU * (t + vec3(0.0, 0.36, 0.68)))), 0.0, 2.0); }

void fragment() {
	float style = v_info.x;
	float age = v_info.y;
	float seed = v_info.z;
	float k = v_info.w;
	vec3 c = vec3(0.0);
	if (UV2.x < 0.5) {
		float x = UV.x;
		float y = abs(UV.y) * 4.0; // in half-widths
		float rim = smoothstep(4.0, 2.2, y);
		float core = exp(-y * y * 2.6);
		float glow = exp(-y * 1.15) * rim;
		if (style < 0.5) { // pulse: two linked beads of light
			float beads = smoothstep(0.0, 0.12, x) * smoothstep(0.46, 0.36, x) * 0.75 + smoothstep(0.5, 0.62, x) * smoothstep(1.0, 0.9, x);
			c = v_col * glow * (0.5 + beads) * 2.1 * smoothstep(0.0, 0.3, x) + mix(v_col, vec3(1.0), 0.75) * core * beads * 6.5;
		} else if (style < 1.5) { // slug: hot needle with a long cooling tail
			float heat = pow(x, 2.6);
			c = mix(vec3(1.0, 0.22, 0.03), v_col, x) * glow * heat * 1.5 + mix(vec3(1.0, 0.45, 0.1), vec3(1.0, 0.95, 0.8), x) * core * heat * 9.0;
		} else if (style < 2.5) { // pellet
			c = v_col * glow * x * 1.6 + mix(v_col, vec3(1.0), 0.6) * core * x * x * 6.0;
		} else if (style < 3.5) { // lance
			float m = x * v_len;
			float on = smoothstep(0.0, 0.06, k);
			float off = pow(max(1.0 - k, 0.0), 1.6);
			float thin = mix(0.4, 3.2, k); // the column collapses to a wire as it dies
			float boil = texture(noise_tex, vec2(m * 0.012 - age * 5.0, UV.y * 0.35 + seed)).r;
			float sheath = exp(-pow(max(y - 0.5, 0.0), 2.0) * mix(1.2, 5.0, k)) * (0.4 + boil * 1.2);
			float rings = smoothstep(0.8, 1.0, sin(m * 0.5 - age * 90.0)) * smoothstep(3.0, 0.6, y);
			c = (v_col * vec3(1.0, 0.62, 0.22) * sheath * 2.6 + v_col * rings * 1.4 * (1.0 - k)) * rim * on * off
				+ vec3(1.0, 0.96, 0.85) * exp(-y * y * thin * 3.0) * 16.0 * on * off;
		} else if (style < 4.5) { // singer: the note itself trails behind as a ribbon, only a hint here
			c = v_col * glow * x * x * 1.4;
		} else if (style < 5.5 || (style > 7.5 && style < 8.5)) { // glasswind and its shards: light through a prism
			float off = UV.y * 4.0;
			vec3 r = vec3(exp(-pow(off - 0.9, 2.0) * 2.2), exp(-off * off * 2.2), exp(-pow(off + 0.9, 2.0) * 2.2));
			float a = x * x * (0.7 + 0.3 * sin(x * 40.0 - age * 60.0));
			c = style < 5.5 ? mix(r * vec3(1.6, 1.3, 1.9), v_col, 0.2) * a * 2.6 + vec3(1.0) * core * a * a * 3.5
				: v_col * glow * a * 2.4 + mix(v_col, vec3(1.0), 0.45) * core * a * 5.0;
		} else if (style < 6.5) { // undertow seed: drinks the light behind it
			c = v_col * glow * x * (0.5 + 0.8 * texture(noise_tex, vec2(x * 0.7 - age * 2.0, UV.y * 0.5 + seed)).b) * 1.2;
		} else if (style < 7.5) { // missile flame: shock diamonds in a tapering plume
			float flick = 0.75 + 0.5 * texture(noise_tex, vec2(age * 3.0 + seed, x * 0.4)).r;
			float taper = mix(3.4, 0.9, x);
			float plume = exp(-y * y * taper);
			float diamonds = 0.6 + 0.6 * pow(0.5 + 0.5 * cos((1.0 - x) * 26.0), 3.0);
			c = (v_col * plume * x * 3.6 + vec3(1.0, 0.9, 0.75) * exp(-y * y * taper * 4.0) * x * x * 8.0 * diamonds) * flick;
		}
	} else {
		vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y);
		float r = length(p);
		float edge = smoothstep(1.0, 0.55, r);
		float soft = exp(-r * r * 9.0);
		float hot = exp(-r * r * 70.0);
		if (style < 0.5) {
			float star = exp(-abs(p.x * p.y) * 260.0) * exp(-r * 6.0);
			c = v_col * (soft * 0.9 + star * 0.9) + vec3(1.0) * hot * 5.0;
		} else if (style < 1.5) {
			c = v_col * vec3(1.0, 0.7, 0.4) * soft * 0.55 + vec3(1.0, 0.9, 0.7) * hot * 6.0;
		} else if (style < 2.5) {
			float a = atan(p.y, p.x) + seed;
			float spikes = pow(abs(cos(a * 2.5)), 24.0) * exp(-r * 4.5);
			c = v_col * (soft * 0.8 + spikes * 1.6) + vec3(1.0) * hot * 4.0;
		} else if (style < 3.5) {
			float off = pow(max(1.0 - k, 0.0), 2.0);
			float a = atan(p.y, p.x);
			float rays = pow(abs(sin(a * 4.0 + seed * 9.0)), 12.0) * exp(-r * 3.0);
			c = (v_col * vec3(1.0, 0.75, 0.4) * (soft * 3.0 + rays * 2.0) + vec3(1.0) * exp(-r * r * 40.0) * 10.0) * off;
		} else if (style < 4.5) { // singer: a struck bell, rings ringing outward
			float ring = 0.0;
			for (int i = 0; i < 3; i++) {
				float q = fract(age * 2.2 + float(i) / 3.0);
				ring += exp(-pow((r - q) * 22.0, 2.0)) * (1.0 - q) * (1.0 - q);
			}
			float orb = smoothstep(0.24, 0.18, r);
			float limb = orb * smoothstep(0.06, 0.22, r);
			c = v_col * (soft * 0.9 + ring * 2.2 + limb * 3.0) + vec3(1.0, 0.95, 1.0) * (hot * 4.0 + orb * 0.8);
		} else if (style < 5.5) { // glasswind: a spinning cut crystal
			float s = age * 9.0 + seed;
			vec2 q = mat2(vec2(cos(s), sin(s)), vec2(-sin(s), cos(s))) * p;
			float d = max(abs(q.x) * 1.0 + abs(q.y) * 0.55, abs(q.y) * 0.9);
			float body = smoothstep(0.36, 0.32, d);
			float line = exp(-pow((d - 0.34) * 34.0, 2.0));
			float facet = step(q.x * 0.5 + q.y, 0.0) * 0.6 + step(q.x - q.y * 0.4, 0.0) * 0.4;
			vec3 disp = spectrum(atan(q.y, q.x) / TAU + r * 0.8);
			c = disp * (soft * 1.3 + line * 3.5 + body * facet * 1.5) + vec3(1.0) * hot * 5.0;
		} else if (style < 6.5) { // undertow seed: black heart, bright horizon
			float a = atan(p.y, p.x);
			float sw = texture(noise_tex, vec2(a / TAU * 2.0 + age * 1.3 + r * 1.2, r * 0.7 - age * 0.8)).r;
			float horizon = exp(-pow((r - 0.3) * 16.0, 2.0));
			c = v_col * (horizon * 4.5 + smoothstep(0.28, 0.4, r) * exp(-r * 4.0) * sw * 5.0) + vec3(1.0) * horizon * horizon * 2.0;
		} else if (style < 7.5) { // missile motor
			float flick = 0.8 + 0.4 * h1(floor(age * 50.0) + seed);
			c = (v_col * soft * 1.8 + vec3(1.0, 0.85, 0.65) * hot * 7.0 + v_col * exp(-abs(p.y) * 38.0) * exp(-abs(p.x) * 4.0) * 0.6) * flick;
		} else if (style < 8.5) { // shard
			float d = abs(p.x) * 0.8 + abs(p.y) * 1.3;
			c = v_col * (soft * 0.8 + exp(-pow((d - 0.22) * 30.0, 2.0)) * 2.0) + vec3(1.0) * exp(-d * d * 60.0) * 4.0;
		} else { // stormseed: a slow, accelerating heartbeat
			float beat = pow(0.5 + 0.5 * sin(age * age * 0.7 + age * 5.0), 6.0);
			float a = atan(p.y, p.x);
			float arcs = texture(noise_tex, vec2(a / TAU * 3.0, floor(age * 18.0) * 0.137 + r * 0.25)).b;
			c = v_col * (soft * (0.35 + beat * 0.9) + smoothstep(0.6, 0.95, arcs) * exp(-r * 4.0) * 1.6 + hot * (0.4 + beat * 1.6));
		}
		c *= edge;
	}
	// Slightly opaque where it is bright: colour survives in front of a glowing horizon instead of washing to white.
	ALBEDO = c * v_fade;
	ALPHA = clamp(max(c.r, max(c.g, c.b)) * 0.4, 0.0, 0.75) * v_fade;
}

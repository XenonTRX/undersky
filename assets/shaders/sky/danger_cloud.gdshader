shader_type spatial;
// One danger cloud: a raymarched volume drawn on the inside of a sphere, so it works from outside and within.
// Compiled once per cloud with its own SHAPE (see danger_cloud.gd).
#define SHAPE 0
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled, shadows_disabled;

#include "res://assets/shaders/sky/dusk.gdshaderinc"
#include "res://assets/shaders/sky/cloud_shapes.gdshaderinc"

uniform sampler3D noise3 : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 heart;
uniform float radius = 800.0;
uniform vec3 tint : source_color;
uniform vec3 shade_col = vec3(0.02, 0.01, 0.06);
uniform vec3 lit_col = vec3(0.6, 0.2, 0.4);
uniform vec3 inside_col : source_color;           // air colour in the thick of it
uniform vec3 heart_col : source_color;
uniform float heart_glow = 1.0;
uniform float thickness = 1.0;
uniform int steps = 30;
uniform vec4 flash_at[3];                     // xyz in radii from the heart, w strength
uniform vec3 flash_col : source_color;
global uniform float sky_time;

const float BOUND = 1.22;

// Density before clamping. gap is the distance to the bare silhouette, for skipping empty air.
float field(vec3 q, float lod, bool fine, out vec4 n, out float gap) {
	float d = cloud_sdf(q);
	gap = d;
	if (d > 0.24) {
		n = vec4(0.0);
		return -9.0;
	}
	vec3 m = q * radius;
#if SHAPE == 0
	// Curtains of rain below, boiling tops above.
	float rain = smoothstep(-0.10, -0.45, q.y);
	m.y = mix(m.y, m.y * 0.10 + sky_time * 22.0, rain);
	m += vec3(3.0, 0.0, 2.0) * sky_time;
	float amp = mix(1.0, 1.25, rain);
	const float soft = 0.17;
#elif SHAPE == 1
	// A slow turning disc of dust, dragged out along its spin.
	float r = length(q.xz);
	m.xz = s_rot(m.xz, 1.5 * r - sky_time * 0.012);
	m *= vec3(0.66, 1.45, 0.66);
	float amp = 1.25;
	const float soft = 0.20;
#elif SHAPE == 2
	float ax = dot(q, MAW_AXIS);
	vec3 u = normalize(cross(MAW_AXIS, vec3(0.0, 1.0, 0.0)));
	vec2 pl = s_rot(vec2(dot(q, u), q.y), ax * 0.9 + sky_time * 0.03 + length(q) * 0.5);
	float rr = length(pl);
	m = vec3(pl, ax * 0.9) * radius;
	// Teeth: wisps that lean into the mouth.
	float an = atan(pl.y, pl.x);
	float tooth = pow(0.5 + 0.5 * sin(an * 13.0 + sin(an * 5.0) * 1.3), 3.0) * smoothstep(0.17, 0.36, rr) * smoothstep(0.60, 0.42, rr) * smoothstep(0.12, 0.34, ax) * smoothstep(0.60, 0.44, ax);
	d -= tooth * 0.17;
	float amp = 0.95;
	const float soft = 0.16;
#else
	// Cloud that wants to be glass: faceted, hard, nearly still.
	m += vec3(1.2, -2.5, 0.0) * sky_time;
	m.y *= 0.45;
	float amp = 0.62;
	const float soft = 0.075;
#endif
#if SHAPE == 2
	n = textureLod(noise3, m / 1500.0, lod);
	vec4 n2 = fine ? textureLod(noise3, m.yzx / 520.0 + 0.37, lod) : vec4(0.5);
#else
	n = textureLod(noise3, m / 1050.0, lod);
	vec4 n2 = fine ? textureLod(noise3, m.yzx / 305.0 + 0.37, lod) : vec4(0.5);
#endif
	n.b = n2.r;
	n.a = n2.g;
#if SHAPE == 3
	float ridged = 1.0 - abs(n.r * 2.0 - 1.0);
	float f = (-d - 0.02) / soft + (ridged - 0.55) * amp * 1.6 + (n2.g - 0.5) * amp;
#else
	float f = (-d - 0.010) / soft + (n.r - 0.52) * amp * 2.3 + (n2.g - 0.5) * amp * 0.85;
#endif
	return f;
}

void fragment() {
	vec3 ro = (CAMERA_POSITION_WORLD - heart) / radius;
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd = normalize(world - CAMERA_POSITION_WORLD);

	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene = depth <= 0.0 ? 1e6 : length(vp.xyz / vp.w) / radius;

	float b = dot(ro, rd);
	float c = dot(ro, ro) - BOUND * BOUND;
	float disc = b * b - c;
	if (disc <= 0.0) {
		discard;
	}
	float sq = sqrt(disc);
	float t0 = max(-b - sq, 0.0);
	float t1 = min(-b + sq, scene);
	if (t1 <= t0) {
		discard;
	}
	bool within = t0 <= 0.0;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 sun = normalize(vec3(SUN_DIR.x, 0.22, SUN_DIR.z));
	float mu = dot(rd, SUN_DIR);
	float fwd = 0.55 + 1.9 * pow(max(mu, 0.0), 5.0);
	float base_step = within ? 0.006 : 2.0 * sq / float(steps);
	float max_step = 2.4 / float(steps);

	float t = t0 + base_step * jitter;
	float trans = 1.0;
	vec3 col = vec3(0.0);
	float seen = 0.0, seen_w = 0.0;
	for (int i = 0; i < steps; i++) {
		if (t >= t1 || trans < 0.045) {
			break;
		}
		vec3 q = ro + rd * t;
		// Steps grow with distance, so near wisps are crisp and far ones cheap.
		float st = within ? clamp(t * 0.34, 0.013, max_step) : min(base_step, max_step);
		vec4 n;
		float lod = clamp(log2(st * radius / 24.0), 0.0, 4.0);
		float gap;
		float f = field(q, lod, true, n, gap);
#if SHAPE == 2
		// The open mouth is not empty: dark air, thin enough to see that something glows at the back.
		float zz = dot(q, MAW_AXIS);
		float rz = length(q - MAW_AXIS * zz);
		float gullet = smoothstep(0.44, 0.26, rz) * smoothstep(-0.20, 0.05, zz) * smoothstep(0.62, 0.34, zz);
#else
		const float gullet = 0.0;
#endif
		if (gap > 0.24 && gullet < 0.01) {
			t += max((gap - 0.20) * 0.9, st);
			continue;
		}
		if (f < -0.6 && gullet < 0.01) {
			t += max(st, gap * 0.5);
			continue;
		}
		float eye = smoothstep(0.05, 0.17, length(q));
		float dens = clamp(f, 0.0, 1.0) * mix(0.10, 1.0, eye);
#if SHAPE == 2
		dens = max(dens, gullet * 0.26);
#endif
		float wisp = 0.0;
		if (within) {
			// From inside, the murk itself is the fog's job; this is what drifts through it.
			vec4 w = textureLod(noise3, q * radius / vec3(430.0, 300.0, 430.0) + vec3(0.004, -0.006, 0.0) * sky_time, max(lod - 1.0, 0.0));
			vec4 w2 = textureLod(noise3, q * radius / 118.0 + 0.2, max(lod - 0.5, 0.0));
			wisp = smoothstep(0.34, 0.74, w.r * 0.72 + w2.g * 0.34);
			dens *= 0.10 + 2.3 * wisp * wisp;
		}
		if (dens > 0.004) {
			float s = min(st, t1 - t);
			float a = 1.0 - exp(-dens * s * radius * 0.0125 * thickness);
			if (trans * a < 0.008) {          // too faint to be worth lighting
				trans *= 1.0 - a;
				t += st;
				continue;
			}
			vec4 nn;
			float ng;
			float f2 = field(q + sun * (within ? 0.045 : 0.075), lod + 0.7, !within, nn, ng);
			float relief = clamp(0.42 + (f - f2) * 0.42, 0.0, 1.0);             // puffs lit on the sunward side
			float deep = clamp(-cloud_sdf(q + sun * 0.24) + 0.03, 0.0, 0.5);    // bulk between here and the sun
			float sky_open = within ? 0.5 : clamp(0.40 + cloud_sdf(q + vec3(0.0, 0.17, 0.0)) * 3.4, 0.0, 1.0);
			float lit = exp(-clamp(f2, 0.0, 1.6) * 1.7 - deep * 15.0);
			float crease = smoothstep(0.18, 0.86, n.b * 0.62 + n.a * 0.46);
			vec3 cc = shade_col * (0.55 + crease);
			if (within) {
				float up = smoothstep(-0.75, 0.80, rd.y);          // lighter overhead: a pilot must know which way is up
				cc += inside_col * (0.05 + 2.7 * wisp * relief * (0.35 + 0.9 * crease)) * mix(0.30, 1.75, up);
				cc += lit_col * 0.16 * wisp * relief * pow(max(mu, 0.0), 3.0);
			} else {
#if SHAPE == 3
				const float own = 0.022;
#else
				const float own = 0.115;
#endif
				cc += (tint * own + vec3(0.018, 0.007, 0.035)) * sky_open * (0.25 + 1.1 * relief) * (0.3 + 0.9 * crease);
			}
			cc += lit_col * lit * fwd * (0.40 + 0.85 * crease * relief);
			// Something burns in the middle, and lightning walks around in there.
#if SHAPE == 2
			cc *= mix(1.0, 0.03, gullet);
#endif
			float r2 = dot(q, q);
#if SHAPE == 2
			cc += heart_col * heart_glow * (0.0022 / (r2 + 0.0030)) * (0.5 + crease);
#else
			cc += heart_col * heart_glow * (0.0065 / (r2 + 0.010)) * (0.5 + crease);
#endif
			for (int k = 0; k < 3; k++) {
				if (flash_at[k].w > 0.01) {
					vec3 v = q - flash_at[k].xyz;
					cc += flash_col * flash_at[k].w * (0.020 / (dot(v, v) + 0.010)) * (0.35 + crease);
				}
			}
#if SHAPE == 3
			// Glowing fractures.
			float vein = smoothstep(within ? 0.016 : 0.040, 0.0, abs(n.b - 0.56)) * smoothstep(0.35, 0.8, n.a);
			cc += tint * vein * (within ? 0.30 : 1.0) * (1.5 + 1.3 * sin(sky_time * 0.8 + q.y * 9.0));
#endif
			col += trans * a * cc;
			seen += t * trans * a;
			seen_w += trans * a;
			trans *= 1.0 - a;
		}
		t += st;
	}
	float alpha = min((1.0 - trans) * 1.047, 1.0);   // the march stops at 95.5 %
	if (alpha < 0.004) {
		discard;
	}
	// The same aerial perspective the islands get, eased so the clouds stay landmarks.
	float dist = seen / max(seen_w, 1e-4) * radius;
	float haze = 1.0 - exp(-dist * 0.000062);
	col = mix(col, dusk_gradient(normalize(vec3(rd.x, max(rd.y, 0.02), rd.z))) * alpha, haze);
	ALBEDO = col;
	ALPHA = alpha;
}

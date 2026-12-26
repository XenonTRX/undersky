shader_type sky;
// The Long Dusk. The half-resolution pass raymarches the cloud sea and the high cirrus; the full pass adds
// everything that must stay crisp (sun, moon, stars). Time and camera come from globals, not TIME/POSITION,
// because those would make Godot re-render the reflection cubemap every frame.
render_mode use_half_res_pass;

#include "res://assets/shaders/sky/dusk.gdshaderinc"

global uniform float sky_time;
global uniform vec3 sky_cam;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform int sea_steps : hint_range(8, 64) = 40;
uniform bool rich = true;                       // ribbons, second cirrus layer, fine sea detail

const float SEA_TOP = -905.0;
const float SEA_LOW = -1230.0;

float sea_height(vec2 p, float lod, bool detail) {
	vec2 drift = vec2(9.0, 5.0) * sky_time;
	float big = textureLod(noise_tex, (p + drift * 0.6) / 21000.0, max(lod - 3.0, 0.0)).a;
	float mid = textureLod(noise_tex, (p + drift) / 6100.0, max(lod - 1.0, 0.0)).r;
	float h = big * 0.42 + mid * 0.58;
	if (detail) {
		h += (textureLod(noise_tex, (p + drift * 1.5) / 3300.0 + mid * 0.02, lod).g - 0.5) * 0.17;
	}
	return mix(SEA_LOW, SEA_TOP, clamp(h * 1.18 - 0.12, 0.0, 1.05));
}

vec4 cloud_sea(vec3 ro, vec3 rd) {
	float down = max(-rd.y, 0.0);
	if (down < 0.0015 && ro.y > SEA_TOP) {
		return vec4(0.0);
	}
	vec3 far_col = dusk_gradient(normalize(vec3(rd.x, 0.012, rd.z)));
	float t = ro.y > SEA_TOP ? (ro.y - SEA_TOP) / max(down, 1e-4) : 0.0;
	float t_enter = t;
	if (t > 42000.0) {
		return vec4(far_col, smoothstep(0.0015, 0.012, down));
	}
	vec3 sun_flat = normalize(vec3(SUN_DIR.x, 0.0, SUN_DIR.z));
	float alpha = 0.0;
	vec3 col = vec3(0.0);
	for (int i = 0; i < sea_steps; i++) {
		vec3 p = ro + rd * t;
		if (p.y < SEA_LOW - 60.0 || t > 46000.0) {
			break;
		}
		float lod = log2(1.0 + t * 0.00085);
		bool near = rich && t < 9000.0;
		float h = sea_height(p.xz, lod, near);
		float gap = p.y - h;
		float soft = 26.0 + t * 0.006;
		if (gap < soft) {
			float dens = clamp((soft - gap) / (soft * 2.6), 0.0, 1.0);
			float a = dens * 0.62;
			// Lit by how much lower the cloud is on the sunward side.
			float h1 = sea_height(p.xz + sun_flat.xz * (110.0 + t * 0.02), lod + 0.5, false);
			float h2 = sea_height(p.xz + sun_flat.xz * (460.0 + t * 0.03), lod + 1.0, false);
			float lit = clamp(0.5 + (p.y - h1) / 105.0, 0.0, 1.0) * clamp(0.75 + (p.y - h2) / 190.0, 0.0, 1.0);
			float rise = clamp((p.y - SEA_LOW) / (SEA_TOP - SEA_LOW), 0.0, 1.0);
			vec3 shade = mix(vec3(0.026, 0.016, 0.090), vec3(0.165, 0.070, 0.300), rise);
			vec3 light = mix(vec3(0.55, 0.13, 0.34), vec3(1.05, 0.40, 0.32), rise);
			vec3 c = mix(shade, light, lit * mix(0.35, 0.95, rise));
			float fwd = pow(max(dot(rd, SUN_DIR), 0.0), 6.0);
			c += vec3(1.1, 0.42, 0.16) * fwd * lit * 0.55;
			col += (1.0 - alpha) * a * c;
			alpha += (1.0 - alpha) * a;
			if (alpha > 0.985) {
				break;
			}
		}
		t += max(gap * 0.75, 20.0 + t * 0.0065) / clamp(down * 1.6 + 0.35, 0.35, 1.0);
	}
	// The bottom of everything is dark violet, never a hole.
	col += (1.0 - alpha) * vec3(0.022, 0.014, 0.080);
	float haze = 1.0 - exp(-max(t_enter, t * 0.8) * 0.000068);
	col = mix(col, far_col, haze);
	return vec4(col, smoothstep(0.0015, 0.010, down));
}

// Thin high ice cloud, lit from underneath.
vec4 cirrus(vec3 rd) {
	if (rd.y < 0.015) {
		return vec4(0.0);
	}
	vec2 p = rd.xz / (rd.y + 0.11);
	vec2 flow = vec2(0.0011, 0.0004) * sky_time;
	mat2 r1 = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82));
	vec2 q = r1 * p;
	float bend = texture(noise_tex, p * 0.05).a - 0.5;
	float a = texture(noise_tex, q * vec2(0.115, 0.115) + vec2(bend * 0.16, 0.0) + flow).b;
	float gate = texture(noise_tex, p * 0.037 + 0.31 + flow * 0.5).a;
	float d = smoothstep(0.42, 1.0, a) * smoothstep(0.34, 0.72, gate);
	if (rich) {
		float b = texture(noise_tex, q * vec2(0.33, 0.27) + vec2(bend * 0.3, 0.4) + flow * 1.7).b;
		d = d * (0.62 + 0.6 * b);
	}
	d *= smoothstep(0.015, 0.14, rd.y) * smoothstep(1.0, 0.45, rd.y);
	float s = max(dot(rd, SUN_DIR), 0.0);
	vec3 c = mix(vec3(0.42, 0.13, 0.40), vec3(1.20, 0.36, 0.36), pow(s, 1.6));
	c += vec3(1.3, 0.62, 0.25) * pow(s, 14.0) * 0.7;
	c = mix(c, vec3(0.20, 0.10, 0.38), smoothstep(0.25, 0.75, rd.y));
	return vec4(c, clamp(d * 0.72, 0.0, 1.0));
}

// Billowing banks standing on the horizon, two depths of them.
vec4 banks(vec3 rd) {
	if (rd.y > 0.20 || rd.y < -0.02) {
		return vec4(0.0);
	}
	float az = atan(rd.x, rd.z) / TAU;
	vec4 outc = vec4(0.0);
	float s = max(dot(rd, SUN_DIR), 0.0);
	for (int i = 0; i < 2; i++) {
		float k = float(i);
		vec2 uv = vec2(az * (3.0 + 2.0 * k) + sky_time * 0.00004 * (k + 1.0), 0.13 + 0.37 * k);
		float big = textureLod(noise_tex, uv, 1.0).a;
		float puff = textureLod(noise_tex, uv * vec2(2.0, 1.0) + vec2(0.0, rd.y * (1.6 + k)), 0.0).r;
		float fine = textureLod(noise_tex, uv * vec2(3.0, 1.0) + vec2(0.0, rd.y * (3.4 + k)), 0.0).g;
		float top = (0.012 + 0.125 * smoothstep(0.35, 0.95, big) * (1.0 - 0.45 * k)) * (0.55 + 0.75 * puff) + 0.012 * fine;
		float edge = smoothstep(top, top - 0.010, rd.y);
		float rim = smoothstep(top - 0.030, top, rd.y);
		vec3 body = mix(vec3(0.17, 0.065, 0.28), vec3(0.62, 0.15, 0.27), pow(s, 2.0));
		vec3 rimc = mix(vec3(0.46, 0.13, 0.36), vec3(1.45, 0.52, 0.24), pow(s, 2.5));
		vec3 c = mix(body, rimc, rim * (0.35 + 0.65 * puff));
		c = mix(dusk_gradient(vec3(rd.x, 0.02, rd.z)), c, smoothstep(-0.01, 0.055, rd.y) * (0.45 + 0.35 * k));
		outc.rgb = mix(outc.rgb, c, edge);
		outc.a = max(outc.a, edge);
	}
	return outc;
}

// Ribbons of lift-rock dust caught between altitudes.
vec3 ribbons(vec3 rd) {
	if (rd.y < 0.07) {
		return vec3(0.0);
	}
	vec3 sum = vec3(0.0);
	vec2 base = rd.xz / (rd.y + 0.22);
	for (int i = 0; i < 7; i++) {
		float k = float(i) / 6.0;
		vec2 p = base * (1.0 + k * 0.115);
		vec2 q = vec2(p.x * 0.72 + p.y * 0.69, p.y * 0.72 - p.x * 0.69);
		float wob = textureLod(noise_tex, vec2(q.x * 0.045 + sky_time * 0.0007, 0.21), 1.0).a;
		float wob2 = textureLod(noise_tex, vec2(q.x * 0.11 - sky_time * 0.0011, 0.66), 1.0).a;
		float line = q.y - (wob - 0.5) * 2.8 - (wob2 - 0.5) * 0.55 - 0.25;
		float a = exp(-line * line * 260.0) + 0.55 * exp(-pow(line - 0.62 - wob2 * 0.3, 2.0) * 420.0);
		float curtain = textureLod(noise_tex, vec2(q.x * 0.9, 0.5 + wob * 0.1), 1.0).b;
		vec3 c = mix(vec3(0.10, 0.95, 0.80), vec3(0.55, 0.22, 1.10), k);
		sum += c * a * (0.35 + 0.9 * curtain) * (1.0 - k * 0.75);
	}
	return sum * 0.052 * smoothstep(0.07, 0.30, rd.y);
}

vec3 stars(vec3 rd) {
	vec3 a = abs(rd);
	vec2 uv; float face;
	if (a.x > a.y && a.x > a.z) { uv = rd.yz / a.x; face = rd.x > 0.0 ? 1.0 : 2.0; }
	else if (a.y > a.z) { uv = rd.xz / a.y; face = 3.0; }
	else { uv = rd.xy / a.z; face = rd.z > 0.0 ? 5.0 : 6.0; }
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 g = uv * (i == 0 ? 46.0 : 118.0) + face * 17.3;
		vec2 id = floor(g);
		float h = dusk_hash(id + float(i) * 91.0);
		if (h > (i == 0 ? 0.80 : 0.72)) {
			vec2 c = vec2(dusk_hash(id + 3.1), dusk_hash(id + 7.7)) * 0.7 + 0.15;
			float d = length(fract(g) - c);
			float size = (i == 0 ? 0.050 : 0.085);
			float tw = 0.72 + 0.28 * sin(sky_time * (1.2 + h * 3.0) + h * 400.0);
			vec3 tint = mix(vec3(0.72, 0.82, 1.25), vec3(1.25, 0.86, 0.80), dusk_hash(id + 11.0));
			sum += tint * smoothstep(size, 0.0, d) * tw * (i == 0 ? 1.7 : 0.55) * (0.4 + dusk_hash(id + 5.0));
		}
	}
	return sum;
}

// A broken moon: a third of it has come away and never fallen.
vec4 moon(vec3 rd) {
	float c = dot(rd, MOON_DIR);
	if (c < 0.975) {
		return vec4(0.0);
	}
	vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), MOON_DIR));
	vec3 my = cross(MOON_DIR, mx);
	vec2 q = vec2(dot(rd, mx), dot(rd, my)) / 0.082;
	const vec2 n = vec2(0.74, -0.67);
	float jag = (texture(noise_tex, q * 0.13 + 0.3).r - 0.5) * 0.34 + (texture(noise_tex, q * 0.31).g - 0.5) * 0.10;
	float side = dot(q, n) + jag - 0.40;
	vec2 s = q;
	float gap = 1.0;
	if (side > 0.0) {
		s = q - n * 0.17 - vec2(0.05, 0.035);
		gap = smoothstep(0.155, 0.175, dot(q, n) + (texture(noise_tex, s * 0.13 + 0.3).r - 0.5) * 0.34 - 0.40);
	} else {
		gap = smoothstep(0.0, -0.02, side);
	}
	float r = length(s);
	float disc = smoothstep(1.0, 0.985, r) * gap;
	// chips strung along the fracture
	vec2 along = vec2(dot(q, vec2(-n.y, n.x)), dot(q, n) - 0.49);
	vec2 cell = floor(vec2(along.x * 9.0, along.y * 9.0));
	float ch = dusk_hash(cell + 40.0);
	vec2 cf = fract(vec2(along.x * 9.0, along.y * 9.0)) - 0.5 - (vec2(dusk_hash(cell + 1.0), dusk_hash(cell + 2.0)) - 0.5) * 0.5;
	float chip = step(0.55, ch) * smoothstep(0.24 * ch, 0.16 * ch, abs(cf.x) + abs(cf.y) * 1.3) * smoothstep(0.13, 0.02, abs(along.y)) * smoothstep(1.5, 1.0, abs(along.x));
	float cover = max(disc, chip);
	vec3 nrm = vec3(s, sqrt(max(1.0 - r * r, 0.0)));
	float maria = texture(noise_tex, s * 0.16 + 0.12).r * 0.6 + texture(noise_tex, s * 0.35 + 0.5).g * 0.4;
	float shade = clamp(dot(nrm, normalize(vec3(0.42, -0.10, 0.62))), 0.0, 1.0);
	vec3 col = mix(vec3(0.30, 0.16, 0.36), vec3(1.15, 0.86, 0.90), shade) * mix(0.55, 1.08, smoothstep(0.25, 0.75, maria));
	return vec4(col * 0.95, cover);
}

void sky() {
	vec3 rd = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		if (!AT_HALF_RES_PASS) {
			// Reflections and ambient only need the broad strokes.
			vec3 c = dusk_gradient(rd);
			if (rd.y > 0.0) {
				vec4 ci = cirrus(rd);
				c = mix(c, ci.rgb, ci.a);
				c += vec3(6.0, 2.6, 1.0) * smoothstep(0.9975, 0.9992, dot(rd, SUN_DIR));
			} else {
				float n = texture(noise_tex, rd.xz / (0.12 - rd.y) * 0.12).r;
				vec3 sea = mix(vec3(0.06, 0.03, 0.15), vec3(0.42, 0.15, 0.32), n);
				c = mix(c, sea, smoothstep(0.0, 0.25, -rd.y));
			}
			COLOR = c;
		}
	} else if (AT_HALF_RES_PASS) {
		if (rd.y < 0.012) {
			vec4 sea = cloud_sea(sky_cam, rd);
			COLOR = sea.rgb;
			ALPHA = sea.a;
		} else {
			vec4 ci = cirrus(rd);
			vec3 add = rich ? ribbons(rd) : vec3(0.0);
			COLOR = ci.rgb * ci.a + add;     // premultiplied: the full pass lays it over the stars
			ALPHA = ci.a;
		}
	} else {
		vec3 c = dusk_gradient(rd);
		float dark = 1.0 - clamp(dot(c, vec3(0.3, 0.6, 0.4)) * 2.6, 0.0, 1.0);
		if (rd.y > 0.02) {
			c += stars(rd) * dark * smoothstep(0.02, 0.25, rd.y);
		}
		vec4 m = moon(rd);
		c = mix(c, m.rgb + c * 0.35, m.a);
		c += vec3(0.30, 0.20, 0.42) * pow(max(dot(rd, MOON_DIR), 0.0), 180.0) * 0.45;
		float sd = dot(rd, SUN_DIR);
		float disc = smoothstep(0.99930, 0.99948, sd);
		c = mix(c, mix(vec3(9.0, 3.4, 1.3), vec3(12.0, 6.6, 3.0), smoothstep(0.03, 0.10, rd.y)), disc);
		c += vec3(2.6, 0.95, 0.30) * pow(max(sd, 0.0), 900.0);
		vec4 b = banks(rd);
		c = mix(c, b.rgb, b.a);
		vec4 h = HALF_RES_COLOR;
		if (rd.y < 0.012) {
			c = mix(c, h.rgb, h.a);
		} else {
			c = c * (1.0 - h.a) + h.rgb;
		}
		COLOR = c;
	}
}

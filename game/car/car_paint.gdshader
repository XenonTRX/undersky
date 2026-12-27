shader_type spatial;
// One paint for every car: gloss, metallic flake, pearl, matte, chrome, with clearcoat, and the decals drawn in code.
// Decals run nose to tail. With UVs: U along the length, V the body unrolled from the left sill (0) over the centre line (0.5)
// to the right sill (1), so a pattern flows over the shoulder. Without UVs the same strip is worked out from the body box.
uniform vec3 paint : source_color = vec3(0.5, 0.1, 0.8);
uniform vec3 paint2 : source_color = vec3(0.1, 0.9, 1.0);
uniform float metal = 0.0;
uniform float rough = 0.3;
uniform float coat = 1.0;
uniform float flake = 0.0;
uniform float pearl = 0.0;
uniform bool chrome = false;
uniform int decal = 0;
uniform bool use_uv = false;
uniform vec3 body_min = vec3(-0.95, 0.2, -2.15);
uniform vec3 body_size = vec3(1.9, 1.15, 4.3);
const float SHOULDER = 0.66;     // metres round the body from the centre line to where the side begins
const float SIDE = 1.15;         // and from there down to the sill
const float GIRTH = 4.0;         // metres covered by V 0..1
instance uniform vec3 part_offset = vec3(0.0);

varying vec3 obj;
varying vec3 obj_n;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 hash3(vec3 p) { p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6))); return fract(sin(p) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17; }
float aa(float d) { float w = max(fwidth(d), 0.0005); return 1.0 - smoothstep(-w, w, d); }   // 1 inside (d < 0)

// q: metres, x from the nose back, y round the body from the centre line. u: 0 nose .. 1 tail. v: 0 sill .. 1 shoulder.
// top: 1 on bonnet, roof, boot.
vec2 decal_mask(vec2 q, float u, float v, float top) {
	float m = 0.0, edge = 0.0;
	if (decal == 1) {                                   // twin stripes
		float d = abs(abs(q.y) - 0.17) - 0.105;
		float thin = abs(abs(q.y) - 0.335) - 0.016;
		float side = min(abs(v - 0.30) - 0.030, abs(v - 0.225) - 0.010);
		m = mix(aa(side), max(aa(d), aa(thin)), top);
	} else if (decal == 2) {                            // razorwave: hooked blades sweeping back
		float y = mix(v - 0.42, abs(q.y) * 0.62 - 0.27, top);
		float blade = 1.0;
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float x = u * 1.55 - 0.12 - fi * 0.27;
			float c = 0.17 * sin(x * 4.2 + fi * 1.7) + (fi - 1.5) * 0.055;
			float w = 0.085 * smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.05, 0.80, x));
			blade = min(blade, abs(y - c) - w);
		}
		m = aa(blade); edge = aa(abs(blade) - 0.007);
	} else if (decal == 3) {                            // circuit
		vec2 g = q * 5.2;
		float fade = smoothstep(0.18, 0.75, u);
		vec2 c = floor(g), f = fract(g) - 0.5;
		float r = hash(c), on = step(0.62, hash(c + 7.7) + fade * 0.35);
		float line = r < 0.42 ? abs(f.y) : (r < 0.72 ? abs(f.x) : abs(f.x + (r < 0.86 ? f.y : -f.y)) * 0.707);
		float pad = length(f) - 0.23;
		float d = line - 0.055;
		if (hash(c + 3.1) > 0.80) { d = min(d, abs(pad) - 0.05); }
		m = aa(d) * on * smoothstep(0.02, 0.35, fade);
		edge = m;
	} else if (decal == 4) {                            // splatter thrown from the back wheels
		float push = smoothstep(0.30, 1.0, u);
		float big = fbm(q * 3.1 + 2.0) + push * 0.34 - 0.74;
		float drops = 1.0;
		for (int i = 0; i < 2; i++) {
			float s = 6.0 + 7.0 * float(i);
			vec2 g = q * vec2(s * 0.62, s), c = floor(g);
			vec2 o = vec2(hash(c + 1.3), hash(c + 5.1)) * 0.6 + 0.2;
			float rad = 0.30 * hash(c + 9.2) * step(0.80 - push * 0.55, hash(c));
			drops = min(drops, (length(fract(g) - o) - rad) / s);
		}
		m = max(aa(-big), aa(drops) * step(0.001, push));
	} else if (decal == 5) {                            // scales
		vec2 g = q * vec2(9.0, 10.5);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 f = fract(g) - vec2(0.5, 0.0);
		float d = length(f * vec2(1.0, 0.86));
		float fade = smoothstep(0.12, 0.95, u + (noise(q * 2.0) - 0.5) * 0.25);
		float ring = abs(d - 0.52) - 0.05;
		m = aa(ring) * smoothstep(0.0, 0.25, fade) + (1.0 - smoothstep(0.0, 0.52, d)) * 0.75 * fade;
		edge = aa(ring) * fade * 0.5;
	} else if (decal == 6) {                            // cold flame
		float y = mix(abs(v - 0.40) * 1.7, abs(q.y) * 0.75, top);
		float lick = fbm(vec2(u * 3.2 - y * 0.8, y * 6.5 + 4.0)) * 0.85 + 0.25 * sin(y * 21.0 + u * 5.0) * (0.3 + u);
		float d = u * 1.18 - 0.16 - lick * 0.78 + y * 0.12;
		m = aa(d); edge = aa(abs(d + 0.03) - 0.018);
	}
	return clamp(vec2(m, edge), 0.0, 1.0);
}

void vertex() {
	obj = VERTEX + part_offset;
	obj_n = NORMAL;
}

void fragment() {
	vec3 nrm = normalize(obj_n);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 base = paint;
	float m = metal, r = rough, c = coat, lit = 0.0;

	if (decal > 0) {
		float u, around;
		if (use_uv) {
			u = UV.x; around = (UV.y - 0.5) * GIRTH;
		} else {
			u = (obj.z - body_min.z) / body_size.z;
			float down = 1.0 - clamp((obj.y - body_min.y) / (body_size.y * 0.72), 0.0, 1.0);
			around = nrm.y > 0.6 ? clamp(obj.x, -SHOULDER, SHOULDER) : (obj.x < 0.0 ? -1.0 : 1.0) * (SHOULDER + 0.001 + down * SIDE);
		}
		float v = clamp(1.0 - (abs(around) - SHOULDER) / SIDE, 0.0, 1.0);
		vec2 k = decal_mask(vec2(u * body_size.z, around), u, v, step(abs(around), SHOULDER));
		k *= (1.0 - smoothstep(0.15, 0.35, -nrm.y)) * (1.0 - smoothstep(0.72, 0.88, abs(nrm.z)));
		base = mix(base, paint2, k.x);
		base = mix(base, mix(paint2, vec3(1.0), 0.55), k.y * 0.6);
		m = mix(m, m * 0.6, k.x); r = mix(r, max(r, 0.3), k.x);
		lit = decal == 3 ? k.x * 0.7 : (decal == 6 ? k.y * 0.5 : 0.0);
	}

	if (pearl > 0.0) {
		float f = pow(1.0 - ndv, 1.6);
		vec3 shift = 0.5 + 0.5 * cos(6.2831 * (f * 0.75 + vec3(0.0, 0.33, 0.67)) + dot(paint, vec3(3.0, 5.0, 7.0)));
		base = mix(base, mix(base, shift, 0.75), f * pearl);
	}
	if (flake > 0.0) {
		float dist = length(VERTEX);
		float near = (1.0 - smoothstep(1.8, 6.5, dist));
		if (near > 0.0) {
			vec3 j = hash3(floor(obj * 260.0));
			vec3 t = normalize(NORMAL + (j - 0.5) * 0.55 * flake * near);
			float spark = pow(clamp(dot(t, normalize(VIEW + vec3(0.25, 0.55, 0.1))), 0.0, 1.0), 26.0);
			base += base * spark * flake * near * 1.1 + spark * step(0.95, j.x) * near * 0.2;
			NORMAL = normalize(mix(NORMAL, t, 0.18));
		}
		base *= mix(0.72, 1.12, pow(ndv, 1.4));       // metallics darken as they turn away
	}
	if (chrome) base = mix(vec3(0.92), paint, 0.55);
	ALBEDO = base;
	METALLIC = m;
	ROUGHNESS = r;
	SPECULAR = 0.55;
	CLEARCOAT = c;
	CLEARCOAT_ROUGHNESS = 0.03;
	// The dusk sky is so blue it would turn every shaded panel the same colour; keep a little of the paint's own.
	EMISSION = paint2 * lit + (chrome ? vec3(0.0) : base * 0.14);
}

shader_type spatial;
#include "island_common.gdshaderinc"
// One material for every procedural building. Instances are unit shapes scaled to size, base at y = 0.
// COLOR = wall tint. INSTANCE_CUSTOM: x seed, y foundation depth below street level,
// z window style + share lit, w flags (1 shopfront, 2 crown light, 4 edge light, 8 use accent instead of key).
// Mesh UV.x = 1 marks round shapes.
uniform float night = 1.0;
uniform sampler2D shops_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shops_glow : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 lp;
varying vec3 ln;
varying flat vec3 size;
varying flat vec4 inst;
varying vec3 wpos;
varying flat float round_shape;

float near_fade(float d) { return 1.0 - smoothstep(60.0, 260.0, d); }

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * size; ln = NORMAL; inst = INSTANCE_CUSTOM; round_shape = UV.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(ln);
	float seed = inst.x; float h = lp.y - inst.y; float top = size.y - lp.y;
	float style = floor(inst.z + 0.002); float lit = fract(inst.z + 0.002);
	float flags = floor(inst.w + 0.5);
	bool shop = mod(flags, 2.0) >= 1.0; bool crown = mod(floor(flags / 2.0), 2.0) >= 1.0;
	bool edges = mod(floor(flags / 4.0), 2.0) >= 1.0; bool alt = mod(floor(flags / 8.0), 2.0) >= 1.0;
	vec3 neon = alt ? accent : key;
	float roof = smoothstep(0.55, 0.75, n.y);
	bool side_x = abs(n.x) > abs(n.z);
	float hw = (side_x ? size.z : size.x) * 0.5;
	float u = side_x ? lp.z * sign(n.x) : -lp.x * sign(n.z);
	if (round_shape > 0.5) { u = atan(lp.x, lp.z) * size.x * 0.5; hw = 1e4; }
	float face = side_x ? 1.0 + step(0.0, n.x) : 3.0 + step(0.0, n.z);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec4 grime = texture(noise_map, vec2(u * 0.021 + seed * 7.0, h * 0.011 + face * 0.31));
	vec3 wall = COLOR.rgb * (0.72 + 0.5 * grime.r) * mix(0.75, 1.0, smoothstep(0.0, 14.0, h));
	float rough = 0.62; float metal = 0.0; vec3 emit = vec3(0.0);

	// window grid per style: bay width, floor height, share of the bay and floor that is glass
	vec4 g = vec4(3.2, 3.6, 0.62, 0.52);
	if (style > 0.5) g = vec4(6.0, 3.8, 0.96, 0.46);     // 1 ribbon
	if (style > 1.5) g = vec4(2.4, 4.2, 0.9, 0.88);      // 2 curtain wall
	if (style > 2.5) g = vec4(7.5, 6.5, 0.5, 0.3);       // 3 industrial
	if (style > 3.5) g = vec4(4.2, 3.2, 0.36, 0.44);     // 4 homes
	if (style > 4.5) g = vec4(5.0, 7.0, 0.14, 0.6);      // 5 slits
	float base_h = shop ? 5.2 : 1.2;
	vec2 cell = vec2(u / g.x, (h - base_h) / g.y);
	vec2 id = floor(cell); vec2 f = fract(cell);
	vec2 fw = max(fwidth(cell), vec2(0.0001));
	vec2 m = g.zw * 0.5;
	vec2 e = clamp((m - abs(f - 0.5)) / fw + 0.5, 0.0, 1.0);
	float glass = e.x * e.y;
	float soft = clamp(max(fw.x, fw.y) * 1.6 - 0.55, 0.0, 1.0); // windows smaller than a pixel become their average
	glass = mix(glass, g.z * g.w, soft);
	float inside = step(0.6, h - base_h) * step(1.1, top) * step(abs(u) + 0.4, hw) * (1.0 - roof);
	if (style > 5.5) inside = 0.0;
	glass *= inside;
	float s = seed * 91.7 + face * 13.1;
	float r1 = hash12(id + s); float r2 = hash12(vec2(floor(id.x / 3.0), id.y) + s * 1.7); float r3 = hash12(id * 1.3 + s + 5.0);
	bool curtain = style > 1.5 && style < 2.5; // all glass: fewer and dimmer rooms, or the tower turns into a white slab
	float on = step(1.0 - (curtain ? lit * 0.72 : lit), r1 * 0.55 + r2 * 0.45);
	on = mix(on, lit * 0.8, soft);
	vec3 warm = vec3(1.0, 0.66, 0.34); vec3 cool = vec3(0.62, 0.8, 1.0);
	float cold_share = style > 1.5 && style < 2.5 ? 0.75 : (style > 4.5 ? 0.8 : 0.28);
	vec3 wc = mix(warm, cool, step(1.0 - cold_share, r3));
	wc = mix(wc, neon, step(0.93, fract(r3 * 7.0)));
	wc = mix(wc, mix(warm, cool, cold_share), soft);
	float bright = mix(0.35 + 1.1 * r1 * r3, 0.62, soft);
	// Farther off, whole groups of windows are lit or dark together, sized to stay about two pixels wide: a tower
	// at 3 km still sparkles instead of averaging out to beige.
	float lv = clamp(log2(max(max(fw.x, fw.y) * 2.2, 1.0)), 0.0, 5.0); float l0 = floor(lv); float far_on = 0.0;
	for (int q = 0; q < 2; q++) {
		float l = l0 + float(q); float rr = hash12(floor(cell / exp2(l)) + s + l * 17.0);
		far_on += (q == 0 ? 1.0 - (lv - l0) : lv - l0) * step(1.0 - lit * 0.62, rr) * (0.6 + 1.5 * fract(rr * 37.0));
	}
	on = mix(on, far_on * min(0.22 / (g.z * g.w), 1.0), soft); // all-glass towers would otherwise be white slabs
	if (curtain) on *= mix(0.45, 1.0, soft);
	float detail = near_fade(dist * 1.4) * (1.0 - soft);
	if (detail > 0.01) { // a room behind the pane: ceiling light, back wall, blinds, furniture along the floor
		vec2 q = clamp((f - 0.5) / g.zw + 0.5, 0.0, 1.0);
		float mull = style > 0.5 && style < 1.5 ? stripe(fract(q.x * 4.0) - 0.5, 0.03) : stripe(q.x - 0.5, 0.02) + stripe(q.y - 0.62, 0.02) * step(style, 0.5);
		float room = mix(0.5, 1.25, smoothstep(0.1, 0.95, q.y));
		float things = step(q.y, 0.16 + 0.26 * hash12(floor(vec2(q.x * 7.0, 0.0)) + id * 3.7 + s)) * step(0.35, r3);
		float blind = step(0.62, fract(r1 * 13.0)) * step(0.35 + 0.5 * fract(r3 * 5.0), q.y);
		float slats = 0.55 + 0.45 * step(0.4, fract(q.y * 14.0));
		float k = room * (1.0 - 0.72 * things) * mix(1.0, 0.62 * slats, blind);
		bright *= mix(1.0, k * (1.0 - 0.85 * clamp(mull, 0.0, 1.0)), detail);
		wall *= 1.0 - 0.35 * detail * inside * (clamp((m.y + 0.035 - abs(f.y - 0.5)) / fw.y, 0.0, 1.0) * clamp((m.x + 0.03 - abs(f.x - 0.5)) / fw.x, 0.0, 1.0)); // frame
	}
	emit += wc * glass * on * bright * 1.5 * night;
	wall = mix(wall, vec3(0.03, 0.035, 0.05) + COLOR.rgb * 0.15, glass * 0.9);
	rough = mix(rough, 0.12, glass);
	if (style > 1.5 && style < 2.5) { rough = mix(rough, 0.16, 0.6); metal = 0.35; }
	if (style > 2.5 && style < 3.5) wall *= 0.82 + 0.18 * sin(u * 9.0) * near_fade(dist);
	if (style < 0.5 || (style > 3.5 && style < 4.5)) wall *= 1.0 - 0.25 * stripe(fract(cell.y) - 0.02, 0.03);
	if (roof < 0.5) { // plinth, cornice, piers
		wall *= mix(1.0, 0.6, step(h, 0.7)) * mix(1.0, 1.25, step(top, 0.9));
		if (style < 0.5) wall *= 1.0 + 0.12 * near_fade(dist) * (1.0 - smoothstep(0.1, 0.13, abs(fract(cell.x + 0.5) - 0.5)));
	}

	if (shop && roof < 0.5) {
		float bay = floor(u / 7.0); float bf = fract(u / 7.0);
		float sr = hash12(vec2(bay, s));
		float open = step(0.3, sr);
		float pane = step(0.35, h) * step(h, 3.5) * step(0.05, bf) * step(bf, 0.95) * step(abs(u) + 0.5, hw);
		vec3 sc = sr < 0.5 ? warm : (sr < 0.68 ? key : (sr < 0.86 ? accent : cool));
		vec2 tile = floor(vec2(hash12(vec2(sr, 11.0)), hash12(vec2(sr, 23.0))) * 4.0);
		vec2 suv = (tile + clamp(vec2((bf - 0.05) / 0.9, 1.0 - (h - 0.35) / 3.15), 0.02, 0.98)) / 4.0; // one of 16 painted interiors
		vec2 sx = dFdx(vec2(u / 25.2, -h / 12.6)); vec2 sy = dFdy(vec2(u / 25.2, -h / 12.6));
		emit += textureGrad(shops_glow, suv, sx, sy).rgb * mix(vec3(1.0), sc, 0.35) * pane * open * 1.5 * night;
		wall = mix(wall, textureGrad(shops_color, suv, sx, sy).rgb * 0.4 * open + 0.02, pane);
		rough = mix(rough, 0.1, pane);
		float fascia = step(3.85, h) * step(h, 4.6) * step(0.06, bf) * step(bf, 0.94) * step(abs(u) + 0.5, hw);
		float glyph = step(0.42, hash12(floor(vec2(u * 3.4, h * 5.2)) + sr * 40.0));
		emit += (hash12(vec2(sr, 3.0)) > 0.5 ? key : accent) * fascia * open * (0.35 + 1.5 * glyph * near_fade(dist * 0.6)) * night;
	}
	if (edges && round_shape < 0.5) {
		float ed = hw - abs(u);
		emit += neon * step(ed, max(0.22, dist * 0.0011)) * step(2.0, h) * (1.0 - roof) * 1.9;
	}
	if (crown) emit += neon * step(top, max(0.55, dist * 0.0016)) * (1.0 - roof) * 2.2;
	vec3 roof_col = COLOR.rgb * 0.45 * (0.7 + 0.6 * texture(noise_map, wpos.xz * 0.05).r);
	wall = mix(wall, roof_col, roof);
	rough = mix(rough, 0.8, roof);
	vec2 look = wpos.xz + (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xz * 5.0;
	emit += (wall + 0.015) * street_glow(look) * exp(-max(h, 0.0) * 0.1) * 2.0;
	ALBEDO = wall;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	EMISSION = emit;
}

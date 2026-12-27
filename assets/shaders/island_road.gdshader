shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "island_common.gdshaderinc"
// COLOR.r surface: 0 asphalt, 0.34 pavement, 0.67 concrete, 1 dirt. COLOR.g markings: 0 none, 0.5 street,
// 0.6 bridge, 0.75 highway, 1 mountain road (asphalt) or landing pad (pavement).
// UV = metres (across, along). UV2 = half width, metres to the nearest junction.
uniform vec3 dirt_color : source_color = vec3(0.16, 0.12, 0.09);
uniform vec3 asphalt_color : source_color = vec3(0.052, 0.054, 0.066);
uniform float wetness = 1.0;
varying vec3 wpos;
varying flat vec4 code;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	code = COLOR;
}

void fragment() {
	float u = UV.x; float a = abs(u); float hw = UV2.x; float to_end = UV2.y;
	vec4 big = texture(noise_map, wpos.xz * 0.011);
	vec4 mid = texture(noise_map, wpos.xz * 0.071 + 0.37);
	vec4 fine = texture(noise_map, wpos.xz * 0.9);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float px = max(length(dFdx(wpos.xz)), length(dFdy(wpos.xz)));
	float near = 1.0 - smoothstep(0.08, 0.45, px); // fine detail fades with its size on screen, not just distance
	float grain = mix(0.5, fine.r, near);
	vec3 col; float rough; float paint = 0.0; vec3 paint_col = vec3(0.62, 0.64, 0.66); vec3 emit = vec3(0.0);
	float puddle = 0.0;
	if (code.r < 0.2) {
		col = asphalt_color * (0.72 + 0.5 * grain) * (0.8 + 0.45 * mid.r);
		if (hw < 90.0) { // tyre-polished lanes
			float lane = abs(fract(a / 3.6) - 0.5) * 2.0;
			col *= 0.86 + 0.18 * smoothstep(0.1, 0.8, lane);
		}
		float edge = min(px * 0.16, 0.12); // puddle edges soften as they shrink on screen
		puddle = smoothstep(0.53 - edge, 0.66 + edge, big.r * 0.62 + mid.r * 0.42) * wetness;
		rough = mix(0.36, 0.26, big.g);
		float g = code.g;
		if (g > 0.9) {
			paint = max(stripe(a - 0.2, 0.07), stripe(a - (hw - 0.45), 0.08));
			if (a < 1.0) paint_col = vec3(0.85, 0.6, 0.12);
		} else if (g > 0.7) {
			paint = max(stripe(a - 0.24, 0.08), stripe(a - (hw - 0.8), 0.1));
			float lanes = floor((hw - 1.0) / 3.5);
			float k = clamp(floor(a / 3.5 + 0.5), 1.0, max(lanes - 1.0, 1.0));
			paint = max(paint, stripe(a - k * 3.5, 0.08) * step(fract(UV.y / 13.0), 0.4));
			if (a < 1.0) paint_col = vec3(0.85, 0.62, 0.16);
		} else if (g > 0.55) {
			paint = max(stripe(u, 0.09), stripe(a - (hw - 0.5), 0.09));
		} else if (g > 0.4) {
			paint = stripe(u, 0.08) * step(fract(UV.y / 9.0), 0.45);
			if (hw > 8.5) paint = max(stripe(a - 0.2, 0.07), stripe(a - hw * 0.5, 0.07) * step(fract(UV.y / 9.0), 0.4));
			if (to_end < 12.0) {
				float zebra = step(1.4, to_end) * step(to_end, 5.2) * step(0.45, fract(u / 1.3)) * step(a, hw - 0.4);
				float stop = step(6.4, to_end) * step(to_end, 6.95);
				paint = max(zebra, max(stop, paint * step(7.2, to_end)));
			}
		}
		paint *= 0.42 + 0.58 * smoothstep(0.3, 0.6, mid.g * 0.6 + fine.g * 0.4);
		// seams and patches
		col *= 1.0 - 0.35 * near * stripe(fract(UV.y / 31.0 + 0.5) * 31.0 - 15.5, 0.04) * step(hw, 90.0);
		col *= mix(1.0, 0.8, smoothstep(0.6, 0.66, texture(noise_map, wpos.xz * 0.021 + 0.61).b)); // old repairs
	} else if (code.r < 0.5) {
		col = vec3(0.145, 0.148, 0.17) * (0.75 + 0.5 * mid.r);
		vec2 t = wpos.xz / 1.6;
		col *= 1.0 - 0.4 * near * max(stripe(fract(t.x) - 0.5, 0.012), stripe(fract(t.y) - 0.5, 0.012));
		rough = 0.42; puddle = smoothstep(0.62, 0.72, big.r * 0.5 + mid.b * 0.55) * wetness * 0.8;
		if (code.g > 0.9) { // landing pad, UV is centred on the touchdown point
			float r = length(UV);
			float ring = max(stripe(r - 19.0, 0.35), stripe(r - 6.5, 0.18));
			float ang = atan(UV.x, UV.y);
			float tick = step(0.5, fract(ang / 6.28318 * 36.0)) * step(20.2, r) * step(r, 21.6);
			float bar = step(abs(UV.x), 0.35) * step(6.5, r) * step(r, 19.0) * step(0.0, UV.y);
			float lane = max(stripe(abs(UV.x) - 4.5, 0.16), 0.0) * step(UV.y, -21.0);
			paint = max(max(ring, bar), max(tick, lane));
			paint_col = mix(vec3(0.7), key, 0.65);
			emit += key * max(ring, tick) * 1.6;
			col *= mix(1.0, 0.62, step(r, 19.0));
		}
	} else if (code.r < 0.85) {
		col = vec3(0.15, 0.15, 0.175) * (0.7 + 0.6 * mid.r) * (0.85 + 0.3 * grain);
		rough = 0.62;
	} else {
		col = dirt_color * (0.6 + 0.75 * mid.r) * (0.75 + 0.5 * grain);
		if (hw < 90.0) col *= 1.0 - 0.3 * smoothstep(0.9, 0.2, abs(a - hw * 0.45));
		rough = 0.85; puddle = smoothstep(0.66, 0.74, big.r * 0.55 + mid.r * 0.5) * wetness;
	}
	col = mix(col, paint_col, paint * 0.8);
	rough = mix(rough, 0.07, puddle);
	col *= mix(1.0, 0.55, puddle);
	vec3 pool = street_glow(wpos.xz);
	float afar = smoothstep(150.0, 900.0, dist);
	emit += (col + mix(0.012, 0.16, afar)) * pool * mix(1.7, 1.3, afar); // from the air, lit streets draw the map
	float level = smoothstep(0.75, 0.98, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float shine = (code.r < 0.5 ? mix(0.42, 1.25, puddle) : mix(0.03, 1.0, puddle)) * level * wetness;
	emit += wet_reflection(wpos, CAMERA_POSITION_WORLD, mix(0.55, 0.12, puddle)) * shine;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = emit;
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += wet_light(NORMAL, VIEW, LIGHT, ROUGHNESS, LIGHT_COLOR * ATTENUATION, LIGHT_IS_DIRECTIONAL);
}

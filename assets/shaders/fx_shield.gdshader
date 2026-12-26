shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A shield that is invisible until struck: hex cells light up around each hit and a wave runs out from it.
#include "res://assets/shaders/fx_common.gdshaderinc"
uniform vec4 hits[4];          // xyz: unit direction of the hit in shield space, w: time
uniform vec4 powers;           // strength of each
uniform vec3 color : source_color = vec3(0.3, 0.8, 1.0);
uniform float cells = 9.0;

varying vec3 v_n;

void vertex() { v_n = normalize(VERTEX); }

float hexes(vec2 p) { // 0 in the middle of a cell, 1 on its border
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return smoothstep(0.34, 0.5, max(dot(q, s * 0.5), q.x));
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	float hex = hexes(n.yz * cells) * w.x + hexes(n.xz * cells) * w.y + hexes(n.xy * cells) * w.z;
	float c = 0.0;
	float hot = 0.0;
	for (int i = 0; i < 4; i++) {
		float age = now - hits[i].w;
		if (age < 0.0 || age > 0.7) { continue; }
		float d = distance(n, hits[i].xyz);
		float k = age / 0.7;
		float reach = 0.12 + age * 3.4;
		float wave = exp(-pow((d - reach) * mix(12.0, 5.0, k), 2.0)) * (1.0 - k) * (1.0 - k);
		float patch_ = exp(-d * d * mix(26.0, 5.0, k)) * pow(1.0 - k, 1.5);
		c += (wave * (0.5 + hex * 1.6) + patch_ * (0.3 + hex * 1.7)) * powers[i];
		hot += exp(-d * d * 240.0) * pow(max(1.0 - k * 3.0, 0.0), 2.0) * powers[i];
	}
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float dist = length(VERTEX);
	ALBEDO = (color * c * (0.6 + f * 1.4) * 1.5 + vec3(1.0) * hot * 4.0) * through_haze(dist) * smoothstep(0.5, 4.0, dist);
	ALPHA = 1.0;
}

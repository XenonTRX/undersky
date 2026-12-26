shader_type spatial;
// Everything alive in the clouds. COLOR.r says which part a vertex belongs to (0 hide, .2 fin, .4 tooth,
// .6 eye, .8 gum, 1 lure), .g how strongly it glows, .b how much it flaps. UV2.x: -1 upper jaw, 1 lower jaw, -2 lure stalk.
// SPINED bends the body along a chain of joints sent by the leviathan; without it the body just undulates.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform bool spined = false;
uniform vec4 spine_p[24];
uniform vec4 spine_q[24];
uniform float spine_step = 16.52;
uniform float jaw = 0.0;                      // 0 shut .. 1 wide
uniform float flap_time = 0.0;
uniform float flap_amp = 0.35;                // of the distance from the body
uniform float glow = 0.5;                     // skin lights
uniform float eyes = 1.0;
uniform float throat = 0.0;
uniform float lure = 1.0;
uniform float hurt = 0.0;
uniform vec3 hide_col : source_color = vec3(0.10, 0.17, 0.19);
uniform vec3 belly_col : source_color = vec3(0.42, 0.52, 0.50);
uniform vec3 glow_col : source_color = vec3(0.30, 1.0, 0.86);
uniform vec3 eye_col : source_color = vec3(0.92, 1.0, 0.80);
uniform vec3 throat_col : source_color = vec3(1.0, 0.18, 0.10);
uniform vec3 lure_col : source_color = vec3(0.55, 1.0, 0.88);
uniform float scale_uv = 1.0;
uniform vec3 murk_col = vec3(0.02, 0.07, 0.08);  // linear
uniform float see = 0.0;                      // metres at which it is lost in the murk; 0 = normal fog
global uniform float sky_time;
varying flat float part;
varying float shine;
varying vec3 rest;

vec3 q_rot(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

void vertex() {
	part = floor(COLOR.r * 5.0 + 0.5);
	shine = COLOR.g;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	rest = v;
	if (UV2.x > 0.5) {            // lower jaw swings down and back about the hinge
		float a = -jaw * 0.62;
		vec3 h = v - vec3(0.0, -3.0, 4.0);
		v = vec3(h.x, h.y * cos(a) - h.z * sin(a), h.y * sin(a) + h.z * cos(a)) + vec3(0.0, -3.0, 4.0);
		n = vec3(n.x, n.y * cos(a) - n.z * sin(a), n.y * sin(a) + n.z * cos(a));
	} else if (UV2.x < -0.5) {
		float a = jaw * 0.30;
		vec3 h = v - vec3(0.0, 0.0, 4.0);
		v = vec3(h.x, h.y * cos(a) - h.z * sin(a), h.y * sin(a) + h.z * cos(a)) + vec3(0.0, 0.0, 4.0);
		n = vec3(n.x, n.y * cos(a) - n.z * sin(a), n.y * sin(a) + n.z * cos(a));
		if (UV2.x < -1.5) {       // the stalk nods
			v.x += sin(sky_time * 0.7 + v.z * 0.03) * UV.y * 7.0;
			v.y += sin(sky_time * 0.9 + v.z * 0.02) * UV.y * 4.0;
		}
	}
	float beat = sin(flap_time - v.z * (spined ? 0.012 : 0.35));
	v.y += abs(v.x) * COLOR.b * beat * flap_amp;
	if (spined) {
		float s = clamp(v.z / spine_step, 0.0, 22.999);
		int i = int(s);
		float f = s - float(i);
		vec4 qa = spine_q[i];
		vec4 qb = spine_q[i + 1];
		if (dot(qa, qb) < 0.0) {
			qb = -qb;
		}
		vec4 q = normalize(mix(qa, qb, f));
		vec3 at = v.z < 0.0 ? spine_p[0].xyz + q_rot(spine_q[0], vec3(0.0, 0.0, v.z)) : mix(spine_p[i].xyz, spine_p[i + 1].xyz, f);
		v = at + q_rot(q, vec3(v.x, v.y, 0.0));
		n = q_rot(q, n);
	}
	VERTEX = v;
	NORMAL = n;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec2 suv = rest.xz * 0.011 * scale_uv;
	float blotch = texture(noise_tex, suv + rest.y * 0.004).r;
	float skin = texture(noise_tex, suv * 3.1 + rest.y * 0.02).g;
	vec3 e = vec3(0.0);
	if (part < 1.5) {
		bool is_fin = part > 0.5;
		float under = clamp(-(INV_VIEW_MATRIX * vec4(n, 0.0)).y * 0.8 + 0.2, 0.0, 1.0);
		vec3 c = mix(hide_col, belly_col, under * 0.8) * (0.35 + 0.9 * blotch) * (0.7 + 0.5 * skin);
		ROUGHNESS = 0.32 + 0.35 * skin;
		SPECULAR = 0.6;
		// Lights that run from the skull to the tail.
		float wave = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(rest.z * 0.045 * scale_uv - sky_time * 3.2), 3.0);
		float spots = smoothstep(0.80, 0.96, texture(noise_tex, suv * 1.7 + 0.4).g);
		float lines = smoothstep(0.020, 0.0, abs(blotch - 0.52)) * 0.7;
		if (is_fin) {
			float ray = abs(fract(UV.y * 7.0 + skin * 0.12) - 0.5);
			lines = smoothstep(0.12, 0.0, ray) * (1.0 - UV.x) + spots * 0.4;
			c *= 0.55;
			// Torn trailing edges.
			if (UV.x > 0.62 + 0.36 * texture(noise_tex, vec2(UV.y * 0.9, rest.z * 0.002)).r) {
				discard;
			}
			c += glow_col * 0.03 * (1.0 - UV.x);
		}
		e = glow_col * glow * shine * wave * (spots * 1.8 + lines * 1.1);
		e += glow_col * fres * 0.05 * (0.3 + glow);
		e = mix(e, vec3(1.6, 0.10, 0.06) * (spots + lines + 0.05), hurt);
		ALBEDO = c;
	} else if (part < 2.5) {
		ALBEDO = vec3(0.78, 0.80, 0.68);
		ROUGHNESS = 0.25;
		e = throat_col * throat * 0.10;
	} else if (part < 3.5) {
		ALBEDO = vec3(0.02);
		ROUGHNESS = 0.08;
		float look = clamp(dot(n, VIEW), 0.0, 1.0);
		float pupil = smoothstep(0.955, 0.935, look);
		e = eye_col * eyes * (0.35 + 2.6 * pow(look, 2.0) * pupil);
	} else if (part < 4.5) {
		ALBEDO = vec3(0.10, 0.02, 0.03);
		ROUGHNESS = 0.3;
		float ribs = 0.55 + 0.45 * sin(UV.y * 46.0 - sky_time * 6.0);
		e = throat_col * throat * (0.15 + 2.8 * UV.y * UV.y) * ribs;
	} else {
		ALBEDO = lure_col * 0.2;
		e = lure_col * lure * (2.0 + 1.6 * fres);
	}
	EMISSION = e;
	if (see > 0.0) {
		float d = length(VERTEX);
		float a = 1.0 - exp(-pow(d / see, 1.6) * 2.2);
		// Its own lights carry further than its outline.
		FOG = vec4(murk_col, a * (1.0 - 0.45 * clamp(dot(e, vec3(0.4)), 0.0, 1.0)));
	}
}

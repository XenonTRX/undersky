shader_type spatial;
#include "island_common.gdshaderinc"
// Every Blender city model, baked to one surface by IslandKit so that a model costs one draw call.
// CUSTOM0: rgb own colour (sRGB), a = kind / 15. Kinds: 0 Wall, 1 Wall2, 2 Trim, 3 Metal, 4 Windows (UV in window cells),
// 5 shop Glass (UV in the interior atlas), 6 Neon, 7 LampGlow, 8 Foliage, 9 Rock, 10 plain glass.
// COLOR = instance tint of walls, leaves and rock. INSTANCE_CUSTOM: x seed, yzw neon colour.
uniform sampler2D windows_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D windows_glow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shops_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D shops_glow : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 lamp_tint = vec3(1.0, 0.78, 0.52);
varying flat float kind;
varying flat vec4 inst;
varying vec3 own;
varying vec3 wpos;
varying float base_y;

void vertex() {
	kind = floor(CUSTOM0.a * 15.0 + 0.5);
	own = pow(CUSTOM0.rgb, vec3(2.2));
	inst = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base_y = VERTEX.y;
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 col = own; vec3 emit = vec3(0.0); float rough = 0.7; float metal = 0.0;
	float grime = texture(noise_map, vec2(wpos.x + wpos.z, wpos.y) * 0.03 + inst.x).r;
	if (kind < 0.5) { col *= COLOR.rgb * (0.78 + 0.44 * grime); }
	else if (kind < 1.5) col *= 0.8 + 0.4 * grime;
	else if (kind < 2.5) rough = 0.5;
	else if (kind < 3.5) { rough = 0.36; metal = 0.7; }
	else if (kind < 4.5) { // each building starts in its own corner of the 16 x 16 cell atlas
		vec2 uv = (UV + floor(vec2(inst.x, fract(inst.x * 7.31)) * 16.0)) / 16.0;
		col = texture(windows_color, uv).rgb;
		emit = texture(windows_glow, uv).rgb * 1.7;
		rough = 0.14;
	} else if (kind < 5.5) {
		col = texture(shops_color, UV).rgb * 0.6;
		emit = texture(shops_glow, UV).rgb * 1.7;
		rough = 0.1;
	} else if (kind < 6.5) { emit = inst.yzw * own * 3.4; col = inst.yzw * 0.1; }
	else if (kind < 7.5) { emit = own * mix(vec3(1.0), lamp_tint * 1.3, step(own.b, own.r * 0.8) * step(0.35, own.g)) * 3.2; col = own * 0.1; }
	else if (kind < 9.5) { col *= COLOR.rgb * (0.7 + 0.6 * grime); rough = 0.88; }
	else rough = 0.08;
	vec2 look = wpos.xz + (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xz * 5.0;
	emit += (col + 0.012) * street_glow(look) * exp(-max(base_y, 0.0) * 0.1) * 1.8;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}

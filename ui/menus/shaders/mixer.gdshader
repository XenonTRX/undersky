shader_type canvas_item;
// Colour mixer faces. mode 0: saturation across, value up, at one hue. mode 1: the hue strip. Both leaning.
uniform float hue = 0.0;
uniform int mode = 0;
uniform vec2 size = vec2(300.0, 200.0);
uniform float lean = 0.22;
vec3 hsv(vec3 c) { vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0); return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y); }
void fragment() {
	float shift = (1.0 - UV.y) * size.y * lean;
	float w = size.x - size.y * lean;
	float x = (UV.x * size.x - shift) / w;
	float a = smoothstep(0.0, 1.5 / w, x) * smoothstep(1.0, 1.0 - 1.5 / w, x);
	x = clamp(x, 0.0, 1.0);
	COLOR = vec4(mode == 0 ? hsv(vec3(hue, x, 1.0 - UV.y)) : hsv(vec3(x, 0.92, 1.0)), a);
}

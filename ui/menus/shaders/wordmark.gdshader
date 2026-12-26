shader_type canvas_item;
// The title: type floating above the cloud line. A thin cut runs through the letters and what is below it has sunk.
uniform float cut_y = 74.0;
uniform float gap = 5.0;
uniform float lean = 0.05;
uniform vec4 top_a : source_color = vec4(1.0, 0.97, 1.0, 1.0);
uniform vec4 top_b : source_color = vec4(1.0, 0.62, 0.80, 1.0);
uniform vec4 low_a : source_color = vec4(1.0, 0.24, 0.60, 1.0);
uniform vec4 low_b : source_color = vec4(0.45, 0.10, 0.55, 1.0);
uniform float height = 120.0;
uniform bool below = false;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	float y = at.y + (at.x - 300.0) * lean;
	float a = COLOR.a * texture(TEXTURE, UV).a;
	vec4 c = below ? mix(low_a, low_b, clamp((y - cut_y) / (height - cut_y), 0.0, 1.0)) : mix(top_a, top_b, clamp((y - 20.0) / (cut_y - 20.0), 0.0, 1.0));
	a *= below ? step(cut_y, y) : step(y, cut_y - gap);
	COLOR = vec4(c.rgb, a);
}

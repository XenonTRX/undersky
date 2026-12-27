shader_type canvas_item;
// Keeps the turning street map inside its round glass.
uniform vec2 middle;
uniform float radius = 100.0;
varying vec2 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	float d = distance(at, middle);
	COLOR.a *= 1.0 - smoothstep(radius - 1.5, radius, d);
	COLOR.rgb *= mix(1.0, 0.72, smoothstep(radius * 0.7, radius, d));
}

shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Engine exhaust on a unit open tube (x,y on the circle, UV.y 0 at the nozzle .. 1 at the tip).

uniform vec3 tint : source_color = vec3(0.2, 0.8, 1.0);
uniform float power = 1.0;   // 1 = full throttle, ~1.6 boost, ~2.4 cruise
uniform float heat = 0.0;    // 0..1, how white and shocked the core is
uniform float radius = 0.5;
uniform float len = 6.0;
instance uniform float seed = 0.0;

varying float along;
varying float metres;
varying vec3 axis;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise(float x) { float i = floor(x); return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x))); }

void vertex() {
	along = UV.y;
	float flicker = 0.92 + 0.16 * noise(TIME * 34.0 + seed * 17.0);
	float l = len * power * flicker;
	metres = along * l;
	float belly = 1.0 + (0.15 + 0.5 * heat) * sin(along * 3.1416) * (1.0 - along);
	float r = radius * mix(1.0, 0.06, pow(along, 0.8)) * belly;
	r *= 1.0 + 0.06 * noise(along * 9.0 - TIME * 26.0 + seed * 5.0) * along * 4.0;
	NORMAL = normalize(vec3(VERTEX.xy, 0.0));
	axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	VERTEX = vec3(VERTEX.xy * r, metres);
}

void fragment() {
	// Judge "edge-on" around the axis only, so the flame is as soft from astern as it is from the side.
	vec3 across = VIEW - axis * dot(VIEW, axis);
	float side_on = length(across);
	float facing = abs(dot(normalize(NORMAL), across / max(side_on, 0.001)));
	float body = facing * facing * mix(0.4, 1.0, side_on); // looking down the pipe must not whiteout the ship
	float fade = pow(1.0 - along, 2.3) * smoothstep(0.0, 0.03, along) * smoothstep(radius * 6.0, radius * 24.0, length(VERTEX));
	float beads = pow(0.5 + 0.5 * cos(metres / radius * 1.25), 6.0) * heat * smoothstep(0.7, 0.05, along);
	float core = clamp(pow(facing, 5.0) * pow(1.0 - along, 2.0) * (0.3 + heat) + beads * facing * 0.6, 0.0, 1.0);
	ALBEDO = mix(tint, vec3(1.0, 0.97, 0.92), core) * (body * fade * (1.0 + 1.3 * heat) + beads * facing * facing * fade * 1.4);
	ALPHA = clamp(power * 2.5, 0.0, 1.0);
}

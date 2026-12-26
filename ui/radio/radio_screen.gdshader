shader_type canvas_item;
// The comm tile: a slanted window with the caller in front of it. The caller's ears and hats break out over the top
// edge; the sides and bottom cut them off. Everything a weak signal does to the picture happens here.

uniform sampler2D portrait : filter_linear_mipmap, repeat_disable;
uniform float has_portrait = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.6, 1.0);
uniform vec2 size = vec2(212.0, 208.0);
uniform vec4 tile = vec4(6.0, 46.0, 184.0, 156.0);    // x, y, width, height in pixels
uniform float skew = 16.0;                            // how far the top edge leans right
uniform float opened = 1.0;                           // 0 shut, 0.4 a bright line, 1 full picture
uniform float static_amount = 0.0;
uniform float glitch = 0.0;
uniform float voice = 0.0;
uniform vec2 offset = vec2(0.0);                      // pixels: head bob and signal jitter
uniform float clock = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

vec4 caller(vec2 p, float shift) {
	vec2 uv = (p + vec2(shift, 0.0) - offset - vec2(tile.x + tile.z * 0.5 + skew * 0.35, size.y - 6.0)) / vec2(size.y - 8.0) + vec2(0.5, 1.0);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
	return texture(portrait, uv);
}

void fragment() {
	vec2 p = UV * size;
	float frame = floor(clock * 24.0);

	// signal faults displace whole rows
	float row = floor(p.y / 5.0);
	float tear = step(1.0 - glitch * 0.55, hash(vec2(row, frame))) * (hash(vec2(row + 7.0, frame)) - 0.5) * 46.0 * glitch;
	float wob = sin(p.y * 0.11 + clock * 9.0) * static_amount * 1.6;
	float px = p.x + tear + wob;

	// the window: a leaning box with two corners cut
	float v = (p.y - tile.y) / tile.w;
	float lx = tile.x + skew * (1.0 - v);
	float x = p.x - lx;
	float d = max(max(-x, x - tile.z), max(tile.y - p.y, p.y - tile.y - tile.w));
	d = max(d, (20.0 - (x + (p.y - tile.y))) * 0.7071);
	d = max(d, (20.0 - ((tile.z - x) + (tile.y + tile.w - p.y))) * 0.7071);
	float inside = clamp(0.5 - d, 0.0, 1.0);

	// backdrop: dusk in the caller's colour, with altitude lines drifting down
	vec2 q = vec2((p.x - tile.x - tile.z * 0.5 - skew * 0.5) / tile.z, v);
	vec3 bg = mix(vec3(0.035, 0.022, 0.075), tint.rgb * 0.42 + vec3(0.03, 0.0, 0.05), smoothstep(0.0, 1.15, v));
	bg += tint.rgb * 0.34 * exp(-dot(q - vec2(0.0, 0.42), q - vec2(0.0, 0.42)) * 7.0) * (0.8 + 0.5 * voice);
	float alt = fract(v * 7.0 - clock * 0.16);
	bg += tint.rgb * 0.16 * smoothstep(0.045, 0.0, abs(alt - 0.5)) * (0.4 + abs(q.x) * 1.4);

	// the caller, slightly split into colours when the signal is bad
	float split = 0.5 + glitch * 7.0 + static_amount * 2.5;
	vec4 c = caller(vec2(px, p.y), 0.0);
	vec4 cr = caller(vec2(px, p.y), split), cb = caller(vec2(px, p.y), -split);
	c.rgb = vec3(cr.r * cr.a, c.g * c.a, cb.b * cb.a);
	c.a = max(c.a, max(cr.a, cb.a) * 0.55);
	c *= has_portrait * step(p.y, tile.y + tile.w) * mix(1.0, inside, step(tile.y + 18.0, p.y));

	vec3 rgb = bg * inside * (1.0 - c.a) + c.rgb;
	float a = max(inside * 0.94, c.a);

	// scanlines, a slow bright bar, and snow
	float lines = 0.90 + 0.10 * sin(p.y * 3.14159);
	rgb *= mix(1.0, lines, 0.8);
	float bar = fract(p.y / size.y * 0.8 - clock * 0.23);
	rgb += tint.rgb * 0.10 * smoothstep(0.10, 0.0, abs(bar - 0.5)) * a;
	float n = hash(floor(vec2(p.x * 0.5, p.y * 0.62)) + frame * 1.37);
	float bands = 0.55 + 0.45 * hash(vec2(floor(p.y / 9.0), frame * 0.5));
	float snow = clamp(static_amount * bands * 1.35, 0.0, 1.0);
	rgb = mix(rgb, (vec3(n) * 0.9 + tint.rgb * 0.18) * a, snow * step(0.25, n + snow * 0.6));

	// tube-style opening: a line, then a picture
	float ox = smoothstep(0.0, 0.4, opened), oy = smoothstep(0.35, 1.0, opened);
	vec2 mid = vec2(tile.x + tile.z * 0.5 + skew * 0.5, tile.y + tile.w * 0.5);
	float hx = abs(p.x - mid.x) / (size.x * 0.56), hy = abs(p.y - mid.y);
	float shut = step(hx, ox) * step(hy, 1.5 + oy * size.y * 0.72);
	float edge = smoothstep(9.0, 0.0, abs(hy - 1.5 - oy * size.y * 0.72)) * (1.0 - oy);
	rgb = mix(rgb, mix(tint.rgb, vec3(1.0), 0.6) * max(a, inside), edge);

	COLOR = vec4(rgb / max(a, 0.001), a * shut);
}

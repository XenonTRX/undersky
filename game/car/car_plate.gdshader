shader_type spatial;
// A number plate: a coloured line with the issuer's name on top, up to eight letters below. UV is in plate heights (see
// plate_uv in tools/blender/cars/review.py): x is 0 in the middle, y runs from the top edge down.

uniform sampler2D letters : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;

instance uniform ivec2 plate_text = ivec2(0);
instance uniform vec3 plate_shape = vec3(0.0);                      // letters, row of the caption, how badly painted
instance uniform vec4 plate_ground : source_color = vec4(0.9, 0.9, 0.9, 1.0);
instance uniform vec4 plate_ink : source_color = vec4(0.05, 0.05, 0.1, 1.0);
instance uniform vec4 plate_band : source_color = vec4(0.3, 0.3, 0.4, 1.0);

const vec2 SHEET = vec2(1024.0, 1216.0);
const vec2 CELL = vec2(102.0, 128.0);
const float CAPTIONS_AT = 896.0;
const float BAND = 0.25;            // of the plate's height
const vec2 LETTER = vec2(0.52, 0.86); // a cell on the plate, in plate heights
const float MIDDLE = 0.625;

float hash(float n) { return fract(sin(n * 91.345) * 47453.545); }

void fragment() {
	vec2 at = UV;
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	float n = plate_shape.x;
	vec3 col = plate_ground.rgb;
	float ink = 0.0;
	if (at.y < BAND) {
		// the caption is drawn in the middle of its row
		vec2 k = vec2(32.0 / BAND);
		vec2 px = vec2(512.0 + at.x * k.x, CAPTIONS_AT + 32.0 * plate_shape.y + clamp(at.y * k.y, 1.5, 30.5));
		float on = textureGrad(letters, px / SHEET, dx * k / SHEET, dy * k / SHEET).r * step(abs(at.x * k.x), 510.0);
		col = mix(plate_band.rgb, vec3(1.0), on);
	} else {
		float x = at.x / LETTER.x + n * 0.5;
		float i = floor(x);
		if (i >= 0.0 && i < n) {
			int slot = int(i);
			int code = ((slot < 4 ? plate_text.x : plate_text.y) >> ((slot % 4) * 7)) & 127;
			vec2 q = vec2(x - i, (at.y - MIDDLE) / LETTER.y + 0.5);
			float seed = i + n * 3.7 + float(plate_text.x % 997);
			float turn = (hash(seed) - 0.5) * 0.42 * plate_shape.z;
			q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (q - 0.5) + 0.5;
			q.y += (hash(seed + 5.1) - 0.5) * 0.16 * plate_shape.z;
			vec2 k = CELL / LETTER;
			vec2 px = clamp(q * CELL, vec2(1.5), CELL - 1.5) + CELL * vec2(float(code % 10), float(code / 10));
			ink = textureGrad(letters, px / SHEET, dx * k / SHEET, dy * k / SHEET).r;
		}
		// crisp close by; from the driver's seat a letter is a few pixels, and sharpening those only makes them crawl
		float far = smoothstep(0.02, 0.06, max(length(dx), length(dy)));
		col = mix(col, plate_ink.rgb, mix(smoothstep(0.25, 0.7, ink), min(ink * 1.25, 1.0), far));
	}
	ALBEDO = col;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	EMISSION = col * 0.22; // its little lamp, and paint made to be read at dusk
}

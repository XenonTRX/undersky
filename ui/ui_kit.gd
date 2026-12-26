class_name UiKit
## One look for HUD and menus: slanted heavy caps for titles, dark glass panels, one hot and one cold accent.
## Built from the engine's own font so it renders the same on every machine.

const HOT := Color("ff3d9a")
const COLD := Color("29e0ff")
const GOLD := Color("ffc14d")
const GOOD := Color("6dffb0")
const BAD := Color("ff4d5e")
const LAW := Color("4d8dff")
const TEXT := Color("f2ecff")
const DIM := Color("9a8fb8")
const INK := Color("0d0818")
const GLASS := Color(0.05, 0.03, 0.10, 0.72)

static var _fonts := {}


## style: title (heavy, slanted, wide) | body | mono (tabular feel for numbers)
static func font(style: StringName = &"body") -> Font:
	if not _fonts.has(style):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		match style:
			&"title":
				f.variation_embolden = 1.1
				f.variation_transform = Transform2D(Vector2(1.06, 0.22), Vector2(0.0, 1.0), Vector2.ZERO) # FreeType order: shear sits in x.y
				f.spacing_glyph = 2
			&"mono":
				f.variation_embolden = 0.7
				f.spacing_glyph = 1
			_:
				f.variation_embolden = 0.15
		_fonts[style] = f
	return _fonts[style]


static func label(text: String, size: int = 20, color: Color = TEXT, style: StringName = &"body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font(style))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	return l


## Dark glass with an accent edge on the left.
static func panel(accent: Color = COLD, alpha: float = 0.72) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(GLASS, alpha)
	s.border_color = accent
	s.border_width_left = 3
	s.skew = Vector2(0.06, 0.0)
	s.set_content_margin_all(14)
	s.anti_aliasing = true
	return s


static func money(n: int) -> String:
	var s := str(absi(n)); var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out + " cr"

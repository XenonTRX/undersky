class_name MenuKit
## Drawing and theme shared by every menu screen, on top of UiKit. Everything leans by the same angle as the
## title type, and nothing here uses Godot's stock theme.

const LEAN := 0.22                  ## x per y, the shear of UiKit's title font
const SLAB := Color(0.075, 0.045, 0.135, 0.78)
const SLAB_DEEP := Color(0.035, 0.02, 0.07, 0.86)
const LINE := Color(1, 1, 1, 0.10)
const MOVE_TIME := 0.16             ## s, every transition stays under the 250 ms budget

static var _theme: Theme
static var _quiet_until := 0


## Menus answer to WASD as well as the arrows. Text fields swallow letters before focus navigation sees them.
static func ensure_input() -> void:
	for pair: Array in [["ui_up", KEY_W], ["ui_down", KEY_S], ["ui_left", KEY_A], ["ui_right", KEY_D]]:
		var k := InputEventKey.new()
		k.physical_keycode = pair[1]
		if not InputMap.action_has_event(pair[0], k):
			InputMap.action_add_event(pair[0], k)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = UiKit.font(&"body")
	t.default_font_size = 20
	var nothing := StyleBoxEmpty.new()
	t.set_stylebox(&"panel", &"ScrollContainer", nothing)
	t.set_stylebox(&"focus", &"ScrollContainer", nothing)
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(1, 1, 1, 0.05); track.set_content_margin_all(3)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(UiKit.COLD, 0.45); grab.set_content_margin_all(3)
		var hot := grab.duplicate() as StyleBoxFlat
		hot.bg_color = UiKit.HOT
		t.set_stylebox(&"scroll", bar, track); t.set_stylebox(&"scroll_focus", bar, track)
		t.set_stylebox(&"grabber", bar, grab)
		t.set_stylebox(&"grabber_highlight", bar, hot); t.set_stylebox(&"grabber_pressed", bar, hot)
	var field := StyleBoxFlat.new()
	field.bg_color = SLAB_DEEP; field.border_color = Color(UiKit.COLD, 0.5); field.border_width_bottom = 2
	field.skew = Vector2(LEAN, 0); field.content_margin_left = 22; field.content_margin_right = 22
	field.content_margin_top = 8; field.content_margin_bottom = 8
	var lit := field.duplicate() as StyleBoxFlat
	lit.border_color = UiKit.HOT; lit.bg_color = Color(0.16, 0.05, 0.16, 0.9); lit.border_width_bottom = 3
	t.set_stylebox(&"normal", &"LineEdit", field)
	t.set_stylebox(&"focus", &"LineEdit", lit)
	t.set_stylebox(&"read_only", &"LineEdit", field)
	t.set_font(&"font", &"LineEdit", UiKit.font(&"mono"))
	t.set_font_size(&"font_size", &"LineEdit", 24)
	t.set_color(&"font_color", &"LineEdit", UiKit.TEXT)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(UiKit.DIM, 0.7))
	t.set_color(&"caret_color", &"LineEdit", UiKit.HOT)
	t.set_color(&"selection_color", &"LineEdit", Color(UiKit.HOT, 0.45))
	_theme = t
	return t


# ------------------------------------------------------------------ sound
## Sets of focus changes nobody asked for (a screen opening) should not tick.
static func hush(ms: int = 120) -> void: _quiet_until = Time.get_ticks_msec() + ms


static func tick() -> void:
	if Time.get_ticks_msec() >= _quiet_until:
		Sfx.play(&"ui_move", -9.0)


# ------------------------------------------------------------------ line art
## Corners of a rect leaning right, clockwise from top left. cut slices the bottom right corner.
static func lean_poly(r: Rect2, cut: float = 0.0, lean: float = LEAN) -> PackedVector2Array:
	var k := r.size.y * lean
	var p := PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(r.size.x, 0)])
	if cut > 0.0:
		p.append(Vector2(r.end.x - (r.size.y - cut) * lean, r.end.y - cut))
		p.append(Vector2(r.end.x - k - cut, r.end.y))
	else:
		p.append(Vector2(r.end.x - k, r.end.y))
	p.append(Vector2(r.position.x, r.end.y))
	return p


## A filled leaning slab with smooth edges.
static func slab(ci: CanvasItem, r: Rect2, c: Color, cut: float = 0.0, lean: float = LEAN) -> void:
	if r.size.x <= r.size.y * lean + cut + 1.0 or r.size.y <= 0.5:
		return
	var p := lean_poly(r, cut, lean)
	ci.draw_colored_polygon(p, c)
	edge(ci, p, c, 1.0)


## Slab fading from a to b, left to right.
static func slab_fade(ci: CanvasItem, r: Rect2, a: Color, b: Color, lean: float = LEAN) -> void:
	if r.size.x <= r.size.y * lean + 1.0:
		return
	var p := lean_poly(r, 0.0, lean)
	ci.draw_polygon(p, PackedColorArray([a, b, b, a]))
	ci.draw_line(p[3], p[0], a, 1.0, true)


static func edge(ci: CanvasItem, p: PackedVector2Array, c: Color, w: float = 1.0) -> void:
	var loop := p.duplicate()
	loop.append(p[0])
	ci.draw_polyline(loop, c, w, true)


static func glow_line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, w: float = 2.0) -> void:
	ci.draw_line(a, b, Color(c, c.a * 0.12), w * 6.0, true)
	ci.draw_line(a, b, Color(c, c.a * 0.28), w * 2.8, true)
	ci.draw_line(a, b, c, w, true)


static func text(ci: CanvasItem, at: Vector2, s: String, size: int, c: Color, style: StringName = &"body", width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string(UiKit.font(style), at, s, align, width, size, c, TextServer.JUSTIFICATION_NONE)


static func text_width(s: String, size: int, style: StringName = &"body") -> float:
	return UiKit.font(style).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Baseline that centres capitals of this size in a box h tall.
static func mid(h: float, size: int) -> float: return h * 0.5 + size * 0.36


static func padlock(ci: CanvasItem, at: Vector2, c: Color, s: float = 1.0) -> void:
	ci.draw_rect(Rect2(at + Vector2(-6, -1) * s, Vector2(12, 9) * s), c)
	ci.draw_arc(at + Vector2(0, -1) * s, 4.2 * s, PI, TAU, 12, c, 2.0 * s, true)


## The keycap used in hint bars and the controls sheet. Returns its width.
static func keycap(ci: CanvasItem, at: Vector2, key: String, c: Color = UiKit.TEXT, h: float = 26.0) -> float:
	var size := int(h * 0.58)
	var w := maxf(text_width(key, size, &"mono") + 20.0, h * 1.15)
	var r := Rect2(at, Vector2(w, h))
	slab(ci, r, Color(c, 0.14), 0.0, 0.12)
	edge(ci, lean_poly(r, 0.0, 0.12), Color(c, 0.55), 1.0)
	text(ci, at + Vector2(0, mid(h, size)), key, size, c, &"mono", w, HORIZONTAL_ALIGNMENT_CENTER)
	return w


static func smooth(t: float) -> float: return t * t * (3.0 - 2.0 * t)

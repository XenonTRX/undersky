class_name SlabButton
extends Control
## The one button of every menu: a leaning slab. Pointing at it is the same as focusing it, so there is only ever one
## highlight on screen. Draws itself; tag is the short text on the right (a price, a state, a value).

signal pressed
signal focused

enum Look { ROW, RAIL, BIG, ACTION }

var look := Look.ROW
var text := "": set = _set_text
var sub := "": set = _set_sub
var tag := "": set = _set_tag
var tag_color := UiKit.DIM: set = _set_tag_color
var accent := UiKit.HOT
var marked := false: set = _set_marked      ## the current category, the fitted part
var locked := false: set = _set_locked      ## still focusable, so its reason can be read
var pips := Vector2i(-1, 0): set = _set_pips ## (filled, total) upgrade stages
var swatch := Color.TRANSPARENT: set = _set_swatch
var silent := false                         ## the owner plays its own sound for presses
var by_mouse := false                       ## how the focus got here; sections only follow the keyboard
var _f := 0.0                               ## 0 idle .. 1 focused
var _hit := 0.0                             ## press flash


static func make(p_text: String, p_look: Look = Look.ROW, p_sub: String = "") -> SlabButton:
	var b := SlabButton.new()
	b.setup(p_text, p_look, p_sub)
	return b


func setup(p_text: String, p_look: Look = Look.ROW, p_sub: String = "") -> void:
	text = p_text; look = p_look; sub = p_sub
	custom_minimum_size.y = [50.0, 42.0, 62.0, 56.0][look]
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_entered.connect(_on_focus)
	focus_exited.connect(func() -> void: by_mouse = false; _wake())
	set_process(false)


func _set_text(v: String) -> void: text = v; queue_redraw()
func _set_sub(v: String) -> void: sub = v; queue_redraw()
func _set_tag(v: String) -> void: tag = v; queue_redraw()
func _set_tag_color(v: Color) -> void: tag_color = v; queue_redraw()
func _set_marked(v: bool) -> void: marked = v; queue_redraw()
func _set_locked(v: bool) -> void: locked = v; queue_redraw()
func _set_pips(v: Vector2i) -> void: pips = v; queue_redraw()
func _set_swatch(v: Color) -> void: swatch = v; queue_redraw()


func _on_focus() -> void:
	MenuKit.tick()
	_wake()
	focused.emit()


func _wake() -> void:
	set_process(true)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and not has_focus() and (e as InputEventMouseMotion).relative != Vector2.ZERO:
		by_mouse = true
		grab_focus()                        # only when the mouse moves, not when a list scrolls under it
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		press()
		accept_event()
	elif e.is_action_pressed(&"ui_accept"):
		press()
		accept_event()


func press() -> void:
	_hit = 1.0
	_wake()
	if not silent:
		Sfx.play(&"ui_denied" if locked else &"ui_accept", -4.0)
	pressed.emit()


func _process(delta: float) -> void:
	var goal := 1.0 if has_focus() else 0.0
	_f = move_toward(_f, goal, delta * 9.0)
	_hit = move_toward(_hit, 0.0, delta * 5.0)
	queue_redraw()
	if is_equal_approx(_f, goal) and _hit <= 0.0:
		set_process(false)


func _draw() -> void:
	var f := MenuKit.smooth(_f)
	match look:
		Look.BIG: _draw_big(f)
		Look.RAIL: _draw_rail(f)
		Look.ACTION: _draw_action(f)
		_: _draw_row(f)


func _draw_big(f: float) -> void:
	var h := size.y
	if f > 0.0:
		MenuKit.slab_fade(self, Rect2(-14.0, 3, 30.0 + (size.x - 16.0) * f, h - 6), Color(accent, 0.92 * f), Color(accent, 0.0))
		var x := -20.0
		MenuKit.glow_line(self, Vector2(x + (h - 6) * MenuKit.LEAN, 3), Vector2(x, h - 3), Color(1, 1, 1, f), 2.0)
	var dx := 22.0 * f
	var two := sub != ""
	MenuKit.text(self, Vector2(8 + dx, MenuKit.mid(h, 34) - (13.0 if two else 0.0)), text.to_upper(), 34, UiKit.TEXT if f > 0.0 or not locked else UiKit.DIM, &"title")
	if two:
		MenuKit.text(self, Vector2(4 + dx, h - 9), sub, 18, UiKit.DIM.lerp(UiKit.TEXT, f * 0.9))


func _draw_rail(f: float) -> void:
	var h := size.y
	var c := UiKit.DIM.lerp(UiKit.TEXT, 1.0 if marked else f)
	if marked or f > 0.0:
		MenuKit.slab_fade(self, Rect2(-12, 2, size.x + 8, h - 4), Color(accent if f > 0.0 else UiKit.COLD, 0.85 * f + (0.20 if marked and f < 0.5 else 0.0)), Color(accent, 0.0))
	if marked:
		MenuKit.glow_line(self, Vector2(-12 + (h - 4) * MenuKit.LEAN, 2), Vector2(-12, h - 2), UiKit.TEXT if f > 0.5 else UiKit.COLD, 2.0)
	var fs := 21 if h > 36.0 else 19
	MenuKit.text(self, Vector2(12 + 8 * f, MenuKit.mid(h, fs)), text.to_upper(), fs, c, &"title")


func _draw_row(f: float) -> void:
	var h := size.y
	var r := Rect2(0, 2, size.x, h - 4)
	MenuKit.slab(self, r, MenuKit.SLAB)
	if f > 0.0:
		MenuKit.slab_fade(self, r, Color(accent, 0.95 * f), Color(accent, 0.30 * f))
		MenuKit.edge(self, MenuKit.lean_poly(r), Color(1, 1, 1, 0.55 * f), 1.5)
	if _hit > 0.0:
		MenuKit.slab(self, r, Color(1, 1, 1, 0.35 * _hit))
	if marked:
		MenuKit.glow_line(self, Vector2(r.position.x + r.size.y * MenuKit.LEAN, r.position.y), Vector2(r.position.x, r.end.y), UiKit.COLD, 3.0)
	var x := 24.0 + 6.0 * f
	if swatch.a > 0.0:
		MenuKit.slab(self, Rect2(x - 6, h * 0.5 - 13, 38, 26), Color(0.02, 0.012, 0.04))   # or it drowns in a lit row
		MenuKit.slab(self, Rect2(x - 4, h * 0.5 - 11, 34, 22), swatch)
		x += 42.0
	var dim := locked and f < 0.5
	var two := sub != ""
	MenuKit.text(self, Vector2(x, MenuKit.mid(h, 20) - (9.0 if two else 0.0)), text, 20, UiKit.DIM if dim else UiKit.TEXT, &"mono")
	if two:
		MenuKit.text(self, Vector2(x - 3, h - 10), sub, 16, UiKit.DIM.lerp(UiKit.TEXT, f))
	var right := size.x - 18.0
	if pips.x >= 0:
		for i in pips.y:
			var pr := Rect2(right - 20.0 * (pips.y - i) + 2.0, h * 0.5 - 7, 21, 14)
			MenuKit.slab(self, pr, UiKit.COLD if i < pips.x else Color(1, 1, 1, 0.13))
		right -= 20.0 * pips.y + 8.0
	if locked:
		MenuKit.padlock(self, Vector2(right - 8, h * 0.5), UiKit.TEXT if f > 0.5 else UiKit.DIM)
		right -= 26.0
	if tag != "":
		var w := MenuKit.text_width(tag, 18, &"mono")
		MenuKit.text(self, Vector2(right - w, MenuKit.mid(h, 18)), tag, 18, tag_color.lerp(UiKit.TEXT, f * 0.8), &"mono")


func _draw_action(f: float) -> void:
	var h := size.y
	var r := Rect2(0, 3, size.x, h - 6)
	var base := accent if not locked else Color(0.30, 0.26, 0.40)
	MenuKit.slab(self, r, Color(base, lerpf(0.34, 1.0, f)))
	MenuKit.edge(self, MenuKit.lean_poly(r), Color(base.lerp(Color.WHITE, 0.6 * f), 0.95), 2.0)
	if _hit > 0.0:
		MenuKit.slab(self, r, Color(1, 1, 1, 0.5 * _hit))
	MenuKit.text(self, Vector2(0, MenuKit.mid(h, 24)), text.to_upper(), 24, UiKit.DIM if locked and f <= 0.5 else UiKit.TEXT.lerp(UiKit.INK, f if base.get_luminance() > 0.55 else 0.0), &"title", size.x, HORIZONTAL_ALIGNMENT_CENTER)

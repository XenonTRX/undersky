class_name SlabValue
extends SlabButton
## A row you change in place: a slider when it has a range, otherwise a list of choices. Left and right change it.

signal changed(value: Variant)

var value: Variant
var choices: Array = []            ## [[value, label], ...]
var lo := 0.0
var hi := 1.0
var step := 0.05
var show := func(v: Variant) -> String: return str(v)
const TRACK := 250.0
var _drag := false


static func slider(p_text: String, v: float, p_lo: float, p_hi: float, p_step: float, fmt: Callable) -> SlabValue:
	var s := SlabValue.new()
	s.setup(p_text)
	s.value = v; s.lo = p_lo; s.hi = p_hi; s.step = p_step; s.show = fmt; s.silent = true
	return s


static func choice(p_text: String, v: Variant, p_choices: Array) -> SlabValue:
	var s := SlabValue.new()
	s.setup(p_text)
	s.value = v; s.choices = p_choices; s.silent = true
	return s


func _track() -> Rect2: return Rect2(size.x - TRACK - 24.0, size.y * 0.5 - 9.0, TRACK, 18.0)


func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_left", true): _nudge(-1); accept_event()
	elif e.is_action_pressed(&"ui_right", true): _nudge(1); accept_event()
	elif e.is_action_pressed(&"ui_accept"):
		if not choices.is_empty(): _nudge(1)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if e.pressed:
			grab_focus()
			if choices.is_empty(): _from_mouse(e.position.x)
			else: _nudge(-1 if e.position.x < size.x - TRACK * 0.5 - 24.0 and choices.size() > 2 else 1)
		accept_event()
	elif e is InputEventMouseMotion:
		if _drag and choices.is_empty(): _from_mouse(e.position.x)
		elif not has_focus() and e.relative != Vector2.ZERO: grab_focus()


func _from_mouse(x: float) -> void:
	var t := _track()
	_put(snappedf(lerpf(lo, hi, clampf((x - t.position.x) / t.size.x, 0.0, 1.0)), step))


func _nudge(d: int) -> void:
	if choices.is_empty():
		_put(clampf(snappedf(float(value) + step * d, step), lo, hi))
		return
	var i := 0
	for k in choices.size():
		if choices[k][0] == value: i = k
	_put(choices[posmod(i + d, choices.size())][0])


func _put(v: Variant) -> void:
	if v == value:
		return
	value = v
	Sfx.play(&"ui_move", -7.0, 1.12)
	_wake()
	changed.emit(v)


func _draw_row(f: float) -> void:
	super._draw_row(f)
	var h := size.y
	var t := _track()
	if choices.is_empty():
		var k := inverse_lerp(lo, hi, float(value))
		MenuKit.slab(self, t, Color(0, 0, 0, 0.45))
		MenuKit.slab(self, Rect2(t.position, Vector2(maxf(t.size.x * k, 6.0), t.size.y)), UiKit.COLD if f < 0.5 else UiKit.TEXT)
		var s: String = show.call(value)
		MenuKit.text(self, Vector2(t.position.x - 96, MenuKit.mid(h, 18)), s, 18, UiKit.TEXT, &"mono", 84, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var s := ""
		for c: Array in choices:
			if c[0] == value: s = c[1]
		MenuKit.text(self, Vector2(t.position.x, MenuKit.mid(h, 19)), s, 19, UiKit.COLD.lerp(UiKit.TEXT, f), &"mono", t.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		for d: float in [-1.0, 1.0]:
			var c := Vector2(t.position.x + (6.0 if d < 0 else t.size.x - 6.0), h * 0.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(6 * d, 0), c + Vector2(-4 * d, -7), c + Vector2(-4 * d, 7)]), Color(UiKit.TEXT, lerpf(0.3, 1.0, f)))

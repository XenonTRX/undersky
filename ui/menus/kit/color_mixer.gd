class_name ColorMixer
extends VBoxContainer
## Colour picker: a leaning shade field, a hue strip and a tray of presets. Mouse drags; arrows nudge, Shift+arrows leap.

signal changed(c: Color)

var hue := 0.0
var sat := 1.0
var val := 1.0
var field: Face
var strip: Face
var tray: Tray


static func make(c: Color) -> ColorMixer:
	var m := ColorMixer.new()
	m.hue = c.h; m.sat = c.s; m.val = c.v
	return m


func color() -> Color: return Color.from_hsv(hue, sat, val)


func _ready() -> void:
	add_theme_constant_override(&"separation", 14)
	field = Face.new(); field.mixer = self; field.mode = 0; field.custom_minimum_size.y = 210
	strip = Face.new(); strip.mixer = self; strip.mode = 1; strip.custom_minimum_size.y = 34
	tray = Tray.new(); tray.mixer = self
	for c: Control in [field, strip, tray]: add_child(c)


func set_color(c: Color) -> void:
	if c.s > 0.01 and c.v > 0.01: hue = c.h
	sat = c.s; val = c.v
	_tell()


func _tell() -> void:
	for c: Control in [field, strip, tray]: c.queue_redraw()
	changed.emit(color())


class Face extends Control:
	var mixer: ColorMixer
	var mode := 0
	var _plate: ColorRect
	var _drag := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		_plate = ColorRect.new()
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; _plate.show_behind_parent = true
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/menus/shaders/mixer.gdshader")
		m.set_shader_parameter(&"mode", mode)
		_plate.material = m
		add_child(_plate)
		_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		focus_entered.connect(func() -> void: MenuKit.tick(); queue_redraw())
		focus_exited.connect(queue_redraw)

	func _at() -> Vector2:                 # knob position
		var w := size.x - size.y * MenuKit.LEAN
		var u := mixer.sat if mode == 0 else mixer.hue
		var v := 1.0 - mixer.val if mode == 0 else 0.5
		return Vector2(u * w + (1.0 - v) * size.y * MenuKit.LEAN, v * size.y)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed: grab_focus(); _pick(e.position)
			accept_event()
		elif e is InputEventMouseMotion and _drag:
			_pick(e.position); accept_event()
		else:
			var d := Vector2.ZERO
			if e.is_action_pressed(&"ui_left", true): d.x = -1
			elif e.is_action_pressed(&"ui_right", true): d.x = 1
			elif mode == 0 and e.is_action_pressed(&"ui_up", true): d.y = 1
			elif mode == 0 and e.is_action_pressed(&"ui_down", true): d.y = -1
			if d == Vector2.ZERO: return
			var step := 0.12 if e is InputEventKey and e.shift_pressed else 0.03
			# At the edge of the shade field the arrow moves on to the next control instead of sticking.
			if mode == 0 and ((d.y < 0 and mixer.val <= 0.001) or (d.y > 0 and mixer.val >= 0.999)): return
			if mode == 0:
				mixer.sat = clampf(mixer.sat + d.x * step, 0.0, 1.0); mixer.val = clampf(mixer.val + d.y * step, 0.0, 1.0)
			else: mixer.hue = fposmod(mixer.hue + d.x * step * 0.5, 1.0)
			mixer._tell()
			accept_event()

	func _pick(p: Vector2) -> void:
		var v := clampf(p.y / size.y, 0.0, 1.0)
		var w := size.x - size.y * MenuKit.LEAN
		var u := clampf((p.x - (1.0 - v) * size.y * MenuKit.LEAN) / w, 0.0, 1.0)
		if mode == 0: mixer.sat = u; mixer.val = 1.0 - v
		else: mixer.hue = minf(u, 0.9999)
		mixer._tell()

	func _draw() -> void:
		var m := _plate.material as ShaderMaterial
		m.set_shader_parameter(&"hue", mixer.hue); m.set_shader_parameter(&"size", size)
		MenuKit.edge(self, MenuKit.lean_poly(Rect2(Vector2.ZERO, size).grow(3 if has_focus() else 0)), UiKit.TEXT if has_focus() else Color(1, 1, 1, 0.25), 3.0 if has_focus() else 1.0)
		var p := _at()
		if mode == 0:
			draw_circle(p, 11, Color.BLACK, false, 5.0, true)
			draw_circle(p, 11, Color.WHITE, false, 2.5, true)
			draw_circle(p, 7, mixer.color())
		else:
			var r := Rect2(p.x - 9 , -4, 18, size.y + 8)
			MenuKit.edge(self, MenuKit.lean_poly(r), Color.BLACK, 5.0); MenuKit.edge(self, MenuKit.lean_poly(r), Color.WHITE, 2.5)


class Tray extends Control:
	const COLS := 6
	const CELL := Vector2(0, 38)
	var mixer: ColorMixer
	var _i := 0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size.y = ceilf(PriceList.SWATCHES.size() / float(COLS)) * CELL.y
		focus_entered.connect(func() -> void: MenuKit.tick(); queue_redraw())
		focus_exited.connect(queue_redraw)

	func _rect(i: int) -> Rect2:
		var w := (size.x - 20.0) / COLS
		var row := i / COLS
		return Rect2((i % COLS) * w + (2 - row) * CELL.y * MenuKit.LEAN, row * CELL.y, w - 2.0, CELL.y - 5.0)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			for i in PriceList.SWATCHES.size():
				if _rect(i).has_point(e.position): _choose(i)
			accept_event()
			return
		var to := _i
		if e.is_action_pressed(&"ui_left", true): to -= 1
		elif e.is_action_pressed(&"ui_right", true): to += 1
		elif e.is_action_pressed(&"ui_up", true): to -= COLS
		elif e.is_action_pressed(&"ui_down", true): to += COLS
		else: return
		if to < 0 or to >= PriceList.SWATCHES.size(): return     # let the focus leave
		_choose(to)
		accept_event()

	func _choose(i: int) -> void:
		_i = i
		mixer.set_color(PriceList.SWATCHES[i])

	func _draw() -> void:
		for i in PriceList.SWATCHES.size():
			MenuKit.slab(self, _rect(i), PriceList.SWATCHES[i])
		if has_focus():
			var p := MenuKit.lean_poly(_rect(_i).grow(3))
			MenuKit.edge(self, p, Color.BLACK, 5.0); MenuKit.edge(self, p, UiKit.TEXT, 3.0)

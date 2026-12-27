class_name MenuScreen
extends Control
## One full screen of a menu. Subclasses set the fields below in _init, fill `body` in build(), and may keep Escape to
## themselves by returning true from back(). MenuStack owns the lifecycle.

enum Veil { NONE, GLASS, SOLID }

const PAD := 64.0
const TOP := 132.0
const FOOT := 62.0

var stack: MenuStack
var ctx: Dictionary = {}
var title := ""
var kicker := ""                        ## small line above the title
var accent := UiKit.HOT
var veil := Veil.GLASS
var toggle: StringName = &""            ## the action that opened this screen also closes it
var show_credits := false
var body: Control
var first: Control                      ## what gets focus on opening
var _header: Control
var _hints: HintBar
var _back_to: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	theme = MenuKit.theme()
	if veil == Veil.GLASS:
		var g := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/menus/shaders/glass.gdshader")
		g.material = m; g.name = "Glass"
		_fill(g)
	elif veil == Veil.SOLID:
		var s := ColorRect.new()
		s.color = Color(0.022, 0.014, 0.045)
		_fill(s)
	backdrop()
	body = Control.new()
	body.name = "Body"; body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill(body)
	if title != "":
		_header = Control.new()
		_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_header.draw.connect(_draw_header)
		_fill(_header)
	_hints = HintBar.new()
	add_child(_hints)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hints.offset_top = -FOOT + 8; _hints.offset_left = PAD; _hints.offset_right = -PAD; _hints.offset_bottom = -20
	if show_credits:
		var c := CreditsPlate.new()
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		c.offset_left = -PAD - 360; c.offset_right = -PAD; c.offset_top = 40; c.offset_bottom = 92
	build()
	refresh_hints()


## Anything drawn between the veil and the body (3D stages).
func backdrop() -> void: pass
func build() -> void: pass
## Handle Escape inside the screen; return true to stay open.
func back() -> bool: return false
## Called whenever this screen becomes the top one, first time or not.
func shown() -> void: pass
## [[key, text], ...] or [[key, text, callable], ...]
func hints() -> Array: return [["Enter", "Select", Callable()], ["Esc", "Back", go_back]]


func refresh_hints() -> void:
	if _hints: _hints.set_items(hints())


func go_back() -> void:
	if stack: stack.back()


func close() -> void:
	if stack: stack.pop(self)


func set_title(t: String, k: String = kicker) -> void:
	title = t; kicker = k
	if _header: _header.queue_redraw()


func take_focus() -> void:
	MenuKit.hush()
	if _back_to and is_instance_valid(_back_to) and _back_to.is_visible_in_tree():
		_back_to.grab_focus()
	elif first and is_instance_valid(first):
		first.grab_focus()


func remember_focus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	_back_to = f if f and is_ancestor_of(f) else null


## A child covering the whole screen.
func _fill(c: Control) -> void:
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if c is ColorRect: c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Puts c in body at a fixed rect; negative x or y count from the right or bottom edge.
func put(c: Control, r: Rect2) -> Control:
	body.add_child(c)
	c.anchor_left = 1.0 if r.position.x < 0.0 else 0.0; c.anchor_right = c.anchor_left
	c.anchor_top = 1.0 if r.position.y < 0.0 else 0.0; c.anchor_bottom = c.anchor_top
	c.offset_left = r.position.x; c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x; c.offset_bottom = r.position.y + r.size.y
	return c


## A column of rows, scrolling if there are too many.
func column(r: Rect2, gap: int = 6) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	put(s, r)
	if r.size.y <= 0.0:                 # stretch to the footer
		s.anchor_bottom = 1.0; s.offset_bottom = -FOOT - 14
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override(&"margin_left", 16); m.add_theme_constant_override(&"margin_right", 14)
	m.add_theme_constant_override(&"margin_top", 3); m.add_theme_constant_override(&"margin_bottom", 3)
	s.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", gap)
	m.add_child(v)
	return v


func _draw_header() -> void:
	var x := PAD + 14.0
	if kicker != "":
		MenuKit.text(_header, Vector2(x + 8, 50), kicker.to_upper(), 17, accent.lerp(Color.WHITE, 0.25), &"mono")
	MenuKit.text(_header, Vector2(x - 4, 96), title.to_upper(), 46, UiKit.TEXT, &"title")
	MenuKit.glow_line(_header, Vector2(PAD + 2, 34), Vector2(PAD - 14, 104), accent, 3.0)


func enter(instant: bool = false) -> void:
	shown()
	take_focus()
	if instant:
		return
	modulate.a = 0.0
	body.position.x = -36.0
	var t := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, ^"modulate:a", 1.0, MenuKit.MOVE_TIME)
	t.tween_property(body, ^"position:x", 0.0, MenuKit.MOVE_TIME + 0.05)


func leave() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_DISABLED
	var t := get_tree().create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(self, ^"modulate:a", 0.0, 0.11)
	t.tween_callback(queue_free)

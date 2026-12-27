class_name MenuStack
extends Control
## Screens on top of each other. Escape goes back one, focus returns to where it was, and Events.notify shows up here
## while a menu covers the HUD.

signal emptied
signal changed

var screens: Array[MenuScreen] = []
var _toasts: VBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	MenuKit.ensure_input()
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.offset_left = -300; _toasts.offset_right = 300; _toasts.offset_top = 26
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.z_index = 50
	add_child(_toasts)
	Events.notify.connect(func(t: String, kind: StringName) -> void:
		if not screens.is_empty(): toast(t, kind))


func top() -> MenuScreen: return screens.back() if not screens.is_empty() else null


func push(s: MenuScreen, ctx: Dictionary = {}, instant: bool = false) -> void:
	if top():
		top().remember_focus()
		top().mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		top().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	s.stack = self
	s.ctx = ctx
	screens.append(s)
	add_child(s)
	move_child(_toasts, -1)
	s.enter(instant)
	if screens.size() > 1 and not s is AskScreen: # gone once the new one has faded in over it
		get_tree().create_timer(MenuKit.MOVE_TIME, true, false, true).timeout.connect(_hide_under.bind(screens[-2].get_instance_id(), s.get_instance_id()))
	changed.emit()


## By id, because either screen may be gone before the timer rings.
func _hide_under(under: int, over: int) -> void:
	if is_instance_id_valid(under) and top() and top().get_instance_id() == over:
		(instance_from_id(under) as MenuScreen).visible = false


## Closes s and anything above it.
func pop(s: MenuScreen = top()) -> void:
	var i := screens.find(s)
	if i < 0:
		return
	for k in range(screens.size() - 1, i - 1, -1):
		screens[k].leave()
	screens.resize(i)
	if top():
		top().visible = true
		top().mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		top().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		top().shown()
		top().take_focus()
	else:
		var f := get_viewport().gui_get_focus_owner()
		if f: f.release_focus()
		emptied.emit()
	changed.emit()


func clear() -> void:
	if not screens.is_empty():
		pop(screens[0])


func back() -> void:
	if screens.is_empty():
		return
	Sfx.play(&"ui_back", -4.0)
	if not top().back():
		pop()


func _unhandled_input(e: InputEvent) -> void:
	if screens.is_empty() or not e.is_pressed() or e.is_echo():
		return
	if e.is_action(&"ui_cancel") or e.is_action(&"pause") or (top().toggle != &"" and e.is_action(top().toggle)):
		get_viewport().set_input_as_handled()
		back()


func toast(text: String, kind: StringName = &"info") -> void:
	var t := Toast.new()
	t.text = text
	t.color = {&"good": UiKit.GOOD, &"bad": UiKit.BAD, &"money": UiKit.GOLD}.get(kind, UiKit.COLD)
	_toasts.add_child(t)
	while _toasts.get_child_count() > 2:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old); old.queue_free()


class Toast extends Control:
	var text := ""
	var color := Color.WHITE
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size.y = 44; mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 3.6: queue_free()

	func _draw() -> void:
		var a := smoothstep(0.0, 0.12, _t) * smoothstep(3.6, 3.2, _t)
		var w := MenuKit.text_width(text, 20, &"mono") + 64.0
		var r := Rect2((size.x - w) * 0.5, 2, w, size.y - 4)
		MenuKit.slab(self, r, Color(0.04, 0.02, 0.08, 0.92 * a))
		MenuKit.glow_line(self, Vector2(r.position.x + r.size.y * MenuKit.LEAN, r.position.y), Vector2(r.position.x, r.end.y), Color(color, a), 3.0)
		MenuKit.text(self, Vector2(r.position.x + 32, MenuKit.mid(size.y, 20)), text, 20, Color(UiKit.TEXT, a), &"mono")

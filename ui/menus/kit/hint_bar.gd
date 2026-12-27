class_name HintBar
extends Control
## Key hints along the bottom of a screen. Entries with a callable can also be clicked.

var _items: Array = []
var _spots: Array[Rect2] = []
var _over := -1


func set_items(items: Array) -> void:
	_items = items
	_spots.clear()
	var x := 0.0
	for it: Array in items:
		var w := maxf(MenuKit.text_width(it[0], 15, &"mono") + 20.0, 30.0) + 12.0 + MenuKit.text_width(it[1], 18) + 30.0
		_spots.append(Rect2(x, 0, w - 18.0, 32))
		x += w
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var was := _over
		_over = -1
		for i in _spots.size():
			if _spots[i].has_point(e.position) and _items[i].size() > 2 and (_items[i][2] as Callable).is_valid(): _over = i
		if was != _over: queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _over >= 0 else Control.CURSOR_ARROW
		if _over >= 0 and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			(_items[_over][2] as Callable).call()


func _draw() -> void:
	for i in _items.size():
		var c := UiKit.HOT if i == _over else UiKit.TEXT
		var w := MenuKit.keycap(self, _spots[i].position + Vector2(0, 2), _items[i][0], c)
		MenuKit.text(self, _spots[i].position + Vector2(w + 9, 21), _items[i][1], 18, UiKit.DIM.lerp(UiKit.TEXT, 0.35) if i != _over else UiKit.TEXT)

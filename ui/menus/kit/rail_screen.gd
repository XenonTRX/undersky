class_name RailScreen
extends MenuScreen
## Sections down a leaning rail on the left, the chosen section's rows beside it. The keyboard opens a section by
## moving onto it, the mouse by clicking, so crossing the rail with the pointer changes nothing.

const HEAD_ROW := 27.0
var rail_row := 44.0
var section: StringName = &""
var rail_top := 178.0
var rail_width := 236.0
var column_rect := Rect2(346, 150, 420, 0)
var rail: Array[SlabButton] = []
var rows: VBoxContainer
var _ids: Array[StringName] = []


## [[id, label], ...]. An empty id is a small heading between groups.
func sections() -> Array: return []
## Fill `rows` for a section. The first focusable row is where Enter goes.
func fill(_id: StringName) -> void: pass


func build() -> void:
	rows = column(column_rect)
	var list := sections()
	var tall := 0.0
	for e: Array in list: tall += HEAD_ROW if e[0] == &"" else rail_row
	var y := rail_top
	for e: Array in list:
		var x := PAD + 22.0 + (tall - (y - rail_top)) * MenuKit.LEAN * 0.72
		if e[0] == &"":
			put(UiKit.label(String(e[1]).to_upper(), 15, UiKit.COLD, &"mono"), Rect2(x + 6.0, y + 4.0, 160, HEAD_ROW))
			y += HEAD_ROW
			continue
		var b := SlabButton.make(e[1], SlabButton.Look.RAIL)
		b.silent = true
		put(b, Rect2(x, y, rail_width - 40.0, rail_row - 4.0))
		y += rail_row
		var i := rail.size()
		rail.append(b); _ids.append(StringName(e[0]))
		b.focused.connect(func() -> void:
			if not b.by_mouse: open(_ids[i]))
		b.pressed.connect(func() -> void:
			Sfx.play(&"ui_accept", -4.0)
			open(_ids[i])
			enter_rows())
	first = rail[0]
	open(ctx.get("section", _ids[0]))


func open(id: StringName, force: bool = false) -> void:
	if id == section and not force:
		return
	section = id
	for i in rail.size():
		rail[i].marked = _ids[i] == id
		if _ids[i] == id: first = rail[i]
	clear_rows()
	fill(id)
	_link()
	(rows.get_parent().get_parent() as ScrollContainer).scroll_vertical = 0
	rows.modulate.a = 0.0
	create_tween().tween_property(rows, ^"modulate:a", 1.0, 0.12)
	refresh_hints()


func clear_rows() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()


func in_rows() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and rows.is_ancestor_of(f)


## Moves the focus into the column: to the marked row if there is one.
func enter_rows() -> void:
	var to: Control = null
	for c in rows.get_children():
		if c is Control and (c as Control).focus_mode == Control.FOCUS_ALL:
			if to == null or (c is SlabButton and (c as SlabButton).marked): to = c
	if to: to.grab_focus()


func leave_rows() -> void:
	var i := _ids.find(section)
	if i >= 0: rail[i].grab_focus()


## Escape steps from the column back to the rail before it leaves the screen.
func back() -> bool:
	if in_rows():
		leave_rows()
		return true
	return false


func _link() -> void:
	var i := _ids.find(section)
	if i < 0: return
	var into: Control = null
	for c in rows.get_children():
		if c is SlabButton:
			if into == null: into = c
			if not c is SlabValue: c.focus_neighbor_left = c.get_path_to(rail[i])
	if into: rail[i].focus_neighbor_right = rail[i].get_path_to(into)
	for k in rail.size():
		rail[k].focus_neighbor_left = NodePath(".")
		if k > 0: rail[k].focus_neighbor_top = rail[k].get_path_to(rail[k - 1])
		if k < rail.size() - 1: rail[k].focus_neighbor_bottom = rail[k].get_path_to(rail[k + 1])


func _unhandled_input(e: InputEvent) -> void:
	if stack == null or stack.top() != self or not e is InputEventKey or not e.pressed or e.echo:
		return
	var d := 0
	if e.physical_keycode == KEY_Q or e.is_action(&"ui_page_up"): d = -1
	elif e.physical_keycode == KEY_E or e.is_action(&"ui_page_down"): d = 1
	if d != 0:
		get_viewport().set_input_as_handled()
		rail[posmod(_ids.find(section) + d, rail.size())].grab_focus()


func section_label(text: String) -> Label:
	var l := UiKit.label(text.to_upper(), 16, UiKit.COLD, &"mono")
	l.custom_minimum_size.y = 26
	rows.add_child(l)
	return l


func note(text: String, color: Color = UiKit.DIM) -> Label:
	var l := UiKit.label(text, 18, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(l)
	return l

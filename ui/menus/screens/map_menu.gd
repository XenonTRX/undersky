class_name MapMenu
extends MenuScreen
## Two maps on one tilted table: the sky, with every island on a stem as long as its altitude, and the streets of the
## island you are on. Pick a row or click the map to set the waypoint the HUD points at.

const NONE := Vector3.INF
## World position the player is heading for, or NONE. Set through set_waypoint(); the HUD reads it.
static var waypoint := NONE
static var waypoint_name := ""

const HAZARD := {&"lightning": "Lightning", &"mines": "Drifting mines", &"leviathan": "Something large", &"static": "Static, drains energy"}
const PLACES := {
	&"pad": ["Landing pad", "29e0ff"], &"garage": ["Garage", "ff3d9a"], &"jobs": ["Job board", "ffc14d"], &"race_start": ["Street race", "6dffb0"],
	&"hideout": ["Hideout", "b58cff"], &"police": ["Constabulary", "4d8dff"], &"jump": ["Jump", "ff8a3d"], &"vault": ["Vault", "ffe9a8"],
	&"terminal": ["Terminal", "9fd8ff"], &"stash": ["Stash", "c9a27a"], &"truck_depot": ["Truck depot", "ff9a5c"],
}
var streets := false
var picked: Dictionary = {}              ## the row or map mark that is highlighted: {name, pos, kind, id}
var _rows: VBoxContainer
var _canvas: MapCanvas


static func has_waypoint() -> bool: return waypoint != NONE


static func set_waypoint(pos: Vector3, label: String) -> void:
	waypoint = pos; waypoint_name = label
	Events.notify.emit("Waypoint: %s" % label, &"info")


static func clear_waypoint(say: bool = true) -> void:
	if has_waypoint() and say: Events.notify.emit("Waypoint cleared", &"info")
	waypoint = NONE; waypoint_name = ""


func _init() -> void:
	super()
	title = "Map"; toggle = &"map"; veil = Veil.SOLID


func backdrop() -> void:
	_canvas = MapCanvas.new()
	_canvas.map = self
	_fill(_canvas)


func build() -> void:
	_rows = column(Rect2(PAD + 4, 140, 372, 0), 4)
	var driving := Game.player != null and Game.player.mode in [PlayerController.Mode.DRIVING, PlayerController.Mode.LANDED]
	show_streets(driving and here() != &"")


static func metres(y: float) -> String: return "%+d m" % int(y) if int(y) != 0 else "0 m"


## The island whose streets we can show.
func here() -> StringName:
	if Game.world == null: return &""
	var v := Game.vehicle()
	return Db.island_at(v.global_position) if v and is_instance_valid(v) else Game.world.current_island


func me() -> Vector3:
	var v := Game.vehicle()
	return v.global_position if v and is_instance_valid(v) else Db.ISLANDS[Profile.data.last_island].pos


func show_streets(on: bool) -> void:
	streets = on and here() != &""
	set_title("Streets" if streets else "The sky", String(Db.ISLANDS[here()].name) if streets else "Halcyon archipelago")
	for c in _rows.get_children():
		_rows.remove_child(c); c.queue_free()
	first = null
	picked = {}
	var goal: Variant = Missions.objective.get("pos")
	if goal is Vector3: _row({name = "Objective", pos = goal, kind = &"objective", id = &"objective"}, String(Missions.objective.get("text", "")))
	if streets: _list_places()
	else: _list_sky()
	_canvas.frame(streets)
	refresh_hints()
	if stack and stack.top() == self and first: first.grab_focus()


func _list_sky() -> void:
	_head("Islands")
	var from := me()
	var stats := Db.ship_stats(Profile.ship_build())
	var ids: Array = Db.ISLANDS.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return from.distance_to(Db.ISLANDS[a].pos) < from.distance_to(Db.ISLANDS[b].pos))
	for id: StringName in ids:
		var d: Dictionary = Db.ISLANDS[id]
		var free: bool = absf(d.pos.y - stats.float_altitude) <= stats.float_band
		_row({name = d.name, pos = d.pos, kind = &"island", id = id}, "%s%s" % ["You are here, " if id == here() else "", metres(d.pos.y) + (", floats free" if free else "")])
	_head("Danger clouds")
	for id: StringName in Db.CLOUDS:
		var d: Dictionary = Db.CLOUDS[id]
		_row({name = d.name, pos = d.pos, kind = &"cloud", id = id}, "%s, relic taken" % HAZARD[d.hazard] if d.relic in Profile.data.relics else HAZARD[d.hazard])


func _list_places() -> void:
	_head("Places")
	for p: Dictionary in nearest_places():
		_row(p, "%d on the island" % p.count if p.count > 1 else "")


## One entry per kind of place: the closest of them.
func nearest_places() -> Array:
	var out := []
	var from := me()
	var isl := Game.world.island(here())
	for kind: StringName in PLACES:
		var spots: Array = isl.pads.map(func(p: LandingPad) -> Vector3: return p.global_position) if kind == &"pad" else isl.places(kind).map(func(t: Transform3D) -> Vector3: return t.origin)
		if spots.is_empty(): continue
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
		out.append({name = PLACES[kind][0], pos = spots[0], kind = kind, id = kind, count = spots.size(), spots = spots})
	return out


func _head(t: String) -> void:
	var l := UiKit.label(t.to_upper(), 16, UiKit.COLD, &"mono")
	l.custom_minimum_size.y = 24
	_rows.add_child(l)


func _row(p: Dictionary, sub: String) -> void:
	var b := SlabButton.make(p.name, SlabButton.Look.ROW, sub)
	b.custom_minimum_size.y = 50 if sub != "" else 42
	b.silent = true
	if PLACES.has(p.kind): b.swatch = Color(PLACES[p.kind][1])
	var d := me().distance_to(p.pos)
	b.tag = "%.1f km" % (d / 1000.0) if d > 950.0 else "%d m" % roundi(d)
	b.tag_color = UiKit.TEXT.lerp(UiKit.DIM, 0.3)
	b.marked = has_waypoint() and waypoint.distance_to(p.pos) < 1.0
	b.set_meta(&"place", p)
	b.focused.connect(func() -> void: picked = p; _canvas.queue_redraw())
	b.pressed.connect(func() -> void: choose(p))
	_rows.add_child(b)
	if first == null: first = b


## Sets the waypoint; choosing the same spot again moves on to the next one of its kind, and finally clears it.
func choose(p: Dictionary) -> void:
	var spots: Array = p.get("spots", [p.pos])
	var at := -1
	for i in spots.size():
		if has_waypoint() and waypoint.distance_to(spots[i]) < 1.0: at = i
	Sfx.play(&"ui_accept", -4.0)
	if at == spots.size() - 1:
		clear_waypoint()
	else:
		set_waypoint(spots[at + 1], p.name)
	for c in _rows.get_children():
		if c is SlabButton:
			var q: Dictionary = c.get_meta(&"place")
			c.marked = has_waypoint() and (q.get("spots", [q.pos]) as Array).any(func(s: Vector3) -> bool: return waypoint.distance_to(s) < 1.0)
	_canvas.queue_redraw()


func swap_map() -> void:
	if here() == &"":
		Sfx.play(&"ui_denied", -4.0)
		stack.toast("There are no streets out here", &"info")
		return
	Sfx.play(&"ui_move", -4.0)
	show_streets(not streets)


func _unhandled_input(e: InputEvent) -> void:
	if stack == null or stack.top() != self or not e is InputEventKey or not e.pressed or e.echo: return
	if e.physical_keycode in [KEY_Q, KEY_E]:
		get_viewport().set_input_as_handled()
		swap_map()
	elif e.physical_keycode == KEY_DELETE or e.physical_keycode == KEY_BACKSPACE:
		get_viewport().set_input_as_handled()
		clear_waypoint()
		_canvas.queue_redraw()


func hints() -> Array:
	return [["Enter", "Set waypoint", Callable()], ["Q E", "The sky" if streets else "Streets", swap_map], ["Drag", "Turn", Callable()], ["Wheel", "Zoom", Callable()], ["Esc", "Back", go_back]]
